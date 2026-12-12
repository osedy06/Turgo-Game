class_name ParkingArena
extends Node3D

signal spot_claimed(spot: ParkingSpot, winner: CarController, claimed_count: int, total_spots: int)


var spots: Array[ParkingSpot] = []
var _guide_arrow: Node3D
var _guide_target_car: CarController = null
var _built: bool = false

# Parqueo de retos: todos los carros deben estacionar en todos los puestos.
var own_spots: bool = false
var spots_per_player: int = 3
var _own_spawns: Array[Transform3D] = []
var _sites: Array = [] # {spot, entry:[{p,v}], exit:[{p,v}]}
var _hop_points: Array[Vector3] = []
var ring_radius := 45.0
var ring_half_w := 4.5
var _bot_order: Dictionary = {}



func reset_stage() -> void:
	for s in spots:
		if is_instance_valid(s):
			s.reset_spot()


func set_guide_target(car: CarController) -> void:
	_guide_target_car = car


func get_spawn_transform() -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(0.0, 0.65, 2.5))


func get_spawn_transforms() -> Array[Transform3D]:
	if own_spots and not _own_spawns.is_empty():
		return _own_spawns
	return [
		Transform3D(Basis.IDENTITY, Vector3(-2.4, 0.65, 2.5)),
		Transform3D(Basis.IDENTITY, Vector3(2.4, 0.65, 2.5)),
		Transform3D(Basis(Vector3.UP, PI), Vector3(-2.4, 0.65, -2.5)),
		Transform3D(Basis(Vector3.UP, PI), Vector3(2.4, 0.65, -2.5)),
	]


func get_claimed_count() -> int:
	var c := 0
	for s in spots:
		if is_instance_valid(s) and s.claimed:
			c += 1
	return c


func get_next_spot_for(car: CarController) -> ParkingSpot:
	# Bots: siguiente puesto pendiente en su orden de visita. Humanos: el pendiente más cercano.
	if is_instance_valid(car) and car.control_type == CarController.ControlType.BOT and _bot_order.has(car):
		for k in _bot_order[car]:
			var sp: ParkingSpot = _sites[k]["spot"]
			if is_instance_valid(sp) and not sp.done_cars.has(car):
				return sp
		return null
	var best: ParkingSpot = null
	var best_d := INF
	for sp in spots:
		if is_instance_valid(sp) and not sp.done_cars.has(car):
			var d := car.global_position.distance_squared_to(sp.global_position)
			if d < best_d:
				best_d = d
				best = sp
	return best


func get_done_count(car: CarController) -> int:
	var c := 0
	for sp in spots:
		if is_instance_valid(sp) and sp.done_cars.has(car):
			c += 1
	return c


func get_active_parking_spot_for(car: CarController) -> ParkingSpot:
	for s in spots:
		if is_instance_valid(s) and not s.claimed and s.has_car(car) and not s.done_cars.has(car):
			return s
	return null


func get_active_parking_spot() -> ParkingSpot:
	for s in spots:
		if is_instance_valid(s) and not s.claimed and not s.cars_inside.is_empty():
			return s
	return null


func _process(_delta: float) -> void:
	if not visible or not is_instance_valid(_guide_arrow) or not is_instance_valid(_guide_target_car):
		if is_instance_valid(_guide_arrow):
			_guide_arrow.visible = false
		return

	var nearest: ParkingSpot = null
	var best_d := INF
	var car_pos := _guide_target_car.global_position
	if own_spots:
		nearest = get_next_spot_for(_guide_target_car)
		if nearest != null:
			best_d = car_pos.distance_squared_to(nearest.global_position)
	else:
		for s in spots:
			if is_instance_valid(s) and not s.claimed:
				var d := car_pos.distance_squared_to(s.global_position)
				if d < best_d:
					best_d = d
					nearest = s

	if nearest == null or best_d < 20.0:
		_guide_arrow.visible = false
		return

	_guide_arrow.visible = true
	_guide_arrow.global_position = car_pos + Vector3(0.0, 2.75, 0.0)
	var target_flat := Vector3(nearest.global_position.x, _guide_arrow.global_position.y, nearest.global_position.z)
	if _guide_arrow.global_position.distance_squared_to(target_flat) > 0.1:
		_guide_arrow.look_at(target_flat, Vector3.UP)


func _on_spot_claimed(spot: ParkingSpot, winner: CarController) -> void:
	spot_claimed.emit(spot, winner, get_claimed_count(), spots.size())


func build_challenge_lot(cars: Array[CarController], count: int, seed_val: int = 0) -> void:
	# Parqueo de retos (ver ParkingChallengeBuilder): todos deben estacionar en todos los puestos.
	own_spots = true
	_built = true
	spots_per_player = count
	ParkingChallengeBuilder.build(self, cars, count, seed_val)
	# Orden de visita de cada bot: empiezan en sitios distintos para no amontonarse
	_bot_order.clear()
	for i in range(cars.size()):
		var order: Array[int] = []
		for k in range(_sites.size()):
			order.append((k + i * maxi(1, _sites.size() / maxi(1, cars.size()))) % _sites.size())
		_bot_order[cars[i]] = order
	_build_guide_arrow()


func set_viewer(car: CarController) -> void:
	for sp in spots:
		if is_instance_valid(sp):
			sp.viewer = car


func get_bot_route(car: CarController, from_spot: ParkingSpot, to_spot: ParkingSpot) -> Array:
	# Ruta de puntos {p, v}: salida del sitio anterior (o desde donde está el carro),
	# vuelta por el anillo flotante y entrada al siguiente reto.
	var route: Array = []
	var start := car.global_position if is_instance_valid(car) else Vector3.ZERO
	var from_site: Dictionary = {}
	var to_site: Dictionary = {}
	for st in _sites:
		if st["spot"] == from_spot:
			from_site = st
		if st["spot"] == to_spot:
			to_site = st
	if not from_site.is_empty():
		route.append_array(from_site["exit"])
		start = (from_site["exit"].back() as Dictionary)["p"]
	else:
		var flat := Vector2(start.x, start.z).length()
		if flat < ring_radius - ring_half_w - 0.5:
			# En la plaza o en un puente: salir por el puente más cercano
			var a0 := _angle_of(start)
			var best := 0.0
			var best_d := 999.0
			for k in range(4):
				var sa := deg_to_rad(-45.0 - 90.0 * float(k))
				var dd := absf(wrapf(sa - a0, -PI, PI))
				if dd < best_d:
					best_d = dd
					best = sa
			if flat < 10.0:
				route.append({"p": _ring_point(best, 8.0), "v": 12.0})
			route.append({"p": _ring_point(best, ring_radius - ring_half_w - 3.0), "v": 18.0})
			route.append({"p": _ring_point(best, ring_radius), "v": 12.0})
			start = _ring_point(best, ring_radius)
	if to_site.is_empty():
		return route
	var target: Vector3 = (to_site["entry"][0] as Dictionary)["p"]
	var a_s := _angle_of(start)
	var a_t := _angle_of(target)
	var da := wrapf(a_t - a_s, -PI, PI)
	var steps := int(absf(da) / deg_to_rad(11.0))
	for k in range(1, steps + 1):
		route.append({"p": _ring_point(a_s + da * float(k) / float(steps + 1), ring_radius), "v": 20.0})
	route.append_array(to_site["entry"])
	return route


func _angle_of(p: Vector3) -> float:
	return atan2(p.x, -p.z)


func _ring_point(a: float, r: float) -> Vector3:
	return Vector3(sin(a) * r, 0.0, -cos(a) * r)


func get_fall_respawn(car: CarController) -> Transform3D:
	# Si te caes, vuelves al anillo a la altura de donde caíste, mirando hacia tu próximo puesto.
	var a := _angle_of(car.global_position)
	var p := _ring_point(a, ring_radius) + Vector3(0.0, 0.65, 0.0)
	var tangent := Vector3(cos(a), 0.0, sin(a))
	var nxt := get_next_spot_for(car)
	if is_instance_valid(nxt):
		var da := wrapf(_angle_of(nxt.global_position) - a, -PI, PI)
		if da < 0.0:
			tangent = -tangent
	return Transform3D(Basis.looking_at(tangent, Vector3.UP), p)


func _box_at(builder: TrackPiece, xf: Transform3D, size: Vector3, mat: Material, collide: bool) -> void:
	# add_box crea la malla (y su colisión) en el origen: luego se coloca con la transformación completa.
	var mi := builder.add_box(Vector3.ZERO, size, mat, Vector3.ZERO, collide)
	mi.transform = xf
	if collide:
		(builder._all_colliders.back() as Node3D).transform = xf


func _build_guide_arrow() -> void:
	_guide_arrow = Node3D.new()
	_guide_arrow.name = "CompassArrow"
	add_child(_guide_arrow)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#ffd166")
	mat.emission_enabled = true
	mat.emission = Color("#ffd166")
	mat.emission_energy_multiplier = 1.6

	var shaft := MeshInstance3D.new()
	var s_box := BoxMesh.new()
	s_box.size = Vector3(0.28, 0.14, 0.95)
	shaft.mesh = s_box
	shaft.position = Vector3(0.0, 0.0, 0.15)
	shaft.material_override = mat
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_guide_arrow.add_child(shaft)

	var head_l := MeshInstance3D.new()
	var h_box := BoxMesh.new()
	h_box.size = Vector3(0.24, 0.14, 0.72)
	head_l.mesh = h_box
	head_l.position = Vector3(-0.22, 0.0, -0.35)
	head_l.rotation_degrees = Vector3(0.0, -38.0, 0.0)
	head_l.material_override = mat
	head_l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_guide_arrow.add_child(head_l)

	var head_r := MeshInstance3D.new()
	head_r.mesh = h_box
	head_r.position = Vector3(0.22, 0.0, -0.35)
	head_r.rotation_degrees = Vector3(0.0, 38.0, 0.0)
	head_r.material_override = mat
	head_r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_guide_arrow.add_child(head_r)
