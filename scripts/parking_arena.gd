class_name ParkingArena
extends Node3D

signal spot_claimed(spot: ParkingSpot, winner: CarController, claimed_count: int, total_spots: int)

const GOAL_SPOTS := 5

var spots: Array[ParkingSpot] = []
var _guide_arrow: Node3D
var _guide_target_car: CarController = null
var _built: bool = false

# Modo "Mi puesto": cada carro tiene su propio carril con su propia serie de puestos.
var own_spots: bool = false
var spots_per_player: int = 3
var _own_seq: Dictionary = {} # CarController -> Array[ParkingSpot]
var _own_spawns: Array[Transform3D] = []

const OWN_BAY_W := 2.7
const OWN_BAY_L := 3.9
const ARM_HALF_W := 12.0
const ARM_START := 12.0
const ARM_END := 64.0
# Serie de puestos de cada carril (coordenadas locales del carril, -Z = hacia afuera):
# 1) bahía entre dos carros, 2) bahía en diagonal, 3) garaje al fondo.
const OWN_LAYOUT: Array[Dictionary] = [
	{"name": "Bahía", "pos": Vector3(-5.0, 0.0, -25.0), "yaw": 0.0, "kind": "bay"},
	{"name": "Diagonal", "pos": Vector3(3.0, 0.0, -39.0), "yaw": 30.0, "kind": "bay"},
	{"name": "Garaje", "pos": Vector3(-5.0, 0.0, -56.0), "yaw": 0.0, "kind": "garage"},
]


func build_stage_1() -> void:
	if _built:
		reset_stage()
		return
	_built = true

	var builder := TrackPiece.new()
	builder.name = "ArenaGeometry"
	add_child(builder)

	var asphalt := TrackPiece.mat_asphalt()
	var asphalt_dark := TrackPiece.mat_asphalt_dark()
	var curb_red := TrackPiece.mat_curb_red()
	var curb_white := TrackPiece.mat_curb_white()
	var yellow := TrackPiece.mat_hazard_yellow()
	var dark := TrackPiece.mat_hazard_dark()
	var ice_mat := TrackPiece.mat_ice()
	var ramp_mat := TrackPiece.mat_ramp()
	var gold_mat := TrackPiece.mat_finish_gold()
	var stripe_mat := TrackPiece.mat_stripe()
	var t := TrackPiece.ROAD_THICKNESS

	# =====================================================================
	# 1. CENTRAL HUB PLAZA (34m x 34m)
	# =====================================================================
	builder.add_box(Vector3(0.0, -t * 0.5, 0.0), Vector3(34.0, t, 34.0), asphalt)

	for i in range(-2, 3):
		builder.add_box(Vector3(0.0, 0.015, float(i) * 5.2), Vector3(0.32, 0.03, 2.2), stripe_mat, Vector3.ZERO, false)
		builder.add_box(Vector3(float(i) * 5.2, 0.015, 0.0), Vector3(2.2, 0.03, 0.32), stripe_mat, Vector3.ZERO, false)

	# 4 Glowing Blender Pinball Bumpers in the plaza (bounce rivals away for pure chaos!)
	for bpos in [
		Vector3(-6.8, 0.0, -5.2),
		Vector3(6.8, 0.0, 5.2),
		Vector3(6.8, 0.0, -5.2),
		Vector3(-6.8, 0.0, 5.2),
	]:
		var mover := HazardMover.new()
		mover.position = bpos
		mover.motion_type = HazardMover.MotionType.STATIC_BUMPER
		mover.push_strength = 25.0
		add_child(mover)
		VisualProps.spawn_glb(mover, "pinball_bumper", Vector3.ZERO, Vector3.ZERO, Vector3(1.15, 1.15, 1.15))
		var b_area := Area3D.new()
		b_area.collision_layer = 8
		b_area.collision_mask = 2
		b_area.set_meta("trigger_type", "hazard_push")
		b_area.set_meta("hazard_mover", mover)
		var b_col := CollisionShape3D.new()
		var b_shape := CylinderShape3D.new()
		b_shape.radius = 1.5
		b_shape.height = 1.4
		b_col.shape = b_shape
		b_col.position = Vector3(0.0, 0.65, 0.0)
		b_area.add_child(b_col)
		mover.add_child(b_area)

	# Pack 2 Festival Props decorating the Arena!
	VisualProps.spawn_glb(self, "inflatable_arch", Vector3(0.0, 0.0, -16.8), Vector3.ZERO, Vector3(0.88, 0.88, 0.88))
	VisualProps.spawn_glb(self, "grandstand", Vector3(14.5, 0.0, -15.5), Vector3(0.0, -135.0, 0.0), Vector3(0.85, 0.85, 0.85))
	VisualProps.spawn_glb(self, "grandstand", Vector3(-14.5, 0.0, 15.5), Vector3(0.0, 45.0, 0.0), Vector3(0.85, 0.85, 0.85))
	VisualProps.spawn_glb(self, "tire_stack", Vector3(-14.8, 0.0, -14.8), Vector3(0.0, 45.0, 0.0), Vector3.ONE)
	VisualProps.spawn_glb(self, "tire_stack", Vector3(14.8, 0.0, 14.8), Vector3(0.0, -135.0, 0.0), Vector3.ONE)

	# Partial safety curbs on corners
	builder.add_box(Vector3(-12.5, 0.28, -16.7), Vector3(6.5, 0.55, 0.6), curb_white, Vector3.ZERO, true)
	builder.add_box(Vector3(12.5, 0.28, -16.7), Vector3(6.5, 0.55, 0.6), curb_white, Vector3.ZERO, true)
	builder.add_box(Vector3(12.5, 0.28, 16.7), Vector3(6.5, 0.55, 0.6), curb_white, Vector3.ZERO, true)
	builder.add_box(Vector3(-12.5, 0.28, 16.7), Vector3(6.5, 0.55, 0.6), curb_white, Vector3.ZERO, true)

	# 2 Classic Hub Spots (tucked behind chicane blocks)
	_add_spot("Plaza Noroeste", Vector3(-11.8, 0.0, -11.0), 0.0, false, 100)
	_add_spot("Plaza Sureste", Vector3(11.8, 0.0, 11.0), 180.0, false, 100)

	# Color-coded neon light posts framing the 4 wings of the Central Plaza
	VisualProps.add_light_post(self, Vector3(-5.2, 0.0, -16.4), 0.0, Color("#ffd166"))
	VisualProps.add_light_post(self, Vector3(5.2, 0.0, -16.4), 180.0, Color("#ffd166"))
	VisualProps.add_light_post(self, Vector3(16.4, 0.0, -5.8), 90.0, Color("#ffb703"))
	VisualProps.add_light_post(self, Vector3(16.4, 0.0, 5.8), -90.0, Color("#ffb703"))
	VisualProps.add_light_post(self, Vector3(-16.4, 0.0, -5.8), 90.0, Color("#7bdff2"))
	VisualProps.add_light_post(self, Vector3(-16.4, 0.0, 5.8), -90.0, Color("#7bdff2"))
	VisualProps.add_light_post(self, Vector3(-6.2, 0.0, 16.4), 0.0, Color("#ec4899"))
	VisualProps.add_light_post(self, Vector3(6.2, 0.0, 16.4), 180.0, Color("#ec4899"))
	VisualProps.add_under_thruster(self, Vector3(0.0, -1.4, 0.0), 4.2, Color("#38bdf8"))

	# =====================================================================
	# 2. NORTH WING: SALTO TÉCNICO AL PARQUEO VIP (+250 pts)
	# =====================================================================
	# Approach runway (no free boost at the lip — must bring real speed from the plaza!)
	builder.add_box(Vector3(0.0, -t * 0.5, -18.8), Vector3(7.4, t, 3.6), asphalt_dark)
	# Narrower launch ramp (Z: -20.6 -> -26.8, rising Y: 0 -> 2.15, W = 5.6m)
	builder.add_wedge_ramp(-20.6, -26.8, 0.0, 2.15, 5.6, ramp_mat)
	builder.add_box(Vector3(0.0, 2.17, -26.6), Vector3(5.6, 0.05, 0.4), yellow, Vector3.ZERO, false)

	# 7.8m Air Gap (Z: -26.8 -> -34.6) — requires speed + straight entry!
	VisualProps.add_stunt_ring(self, Vector3(0.0, 3.6, -30.7), 4.7, Color("#ff6b00"))
	VisualProps.add_traffic_cone(self, Vector3(-3.3, 0.0, -19.8))
	VisualProps.add_traffic_cone(self, Vector3(3.3, 0.0, -19.8))
	VisualProps.add_under_thruster(self, Vector3(0.0, -1.3, -43.5), 2.8, Color("#ffd166"))

	# Elevated VIP Landing Slope (Z: -34.6 -> -37.8, Y: 0.75 -> 0.0) + VIP Deck (Z: -37.8 -> -49.2)
	builder.add_wedge_ramp(-34.6, -37.8, 0.75, 0.0, 12.6, asphalt)
	builder.add_box(Vector3(0.0, -t * 0.5, -43.5), Vector3(13.5, t, 11.4), asphalt_dark)
	# Landing gate pillars forcing straight landing
	builder.add_box(Vector3(-5.5, 1.25, -35.4), Vector3(0.8, 1.2, 0.8), curb_red, Vector3.ZERO, true)
	builder.add_box(Vector3(5.5, 1.25, -35.4), Vector3(0.8, 1.2, 0.8), curb_red, Vector3.ZERO, true)
	# Gold stopper wall behind the spot
	builder.add_box(Vector3(0.0, 0.5, -48.85), Vector3(13.5, 1.0, 0.7), gold_mat, Vector3.ZERO, true)

	# Narrow high-risk return bridge on West side (X = -10.0, W = 4.0m, Z: -41 -> -17)
	builder.add_box(Vector3(-10.0, -t * 0.5, -29.0), Vector3(4.0, t, 24.4), asphalt)
	builder.add_box(Vector3(-8.15, 0.02, -29.0), Vector3(0.22, 0.04, 24.0), yellow, Vector3.ZERO, false)
	builder.add_box(Vector3(-11.85, 0.02, -29.0), Vector3(0.22, 0.04, 24.0), yellow, Vector3.ZERO, false)
	builder.add_box(Vector3(-8.2, -t * 0.5, -41.5), Vector3(4.2, t, 5.4), asphalt)

	_add_spot("Isla VIP Norte", Vector3(0.0, 0.0, -43.4), 0.0, true, 250)

	# =====================================================================
	# 3. EAST WING: PLAZA DE LA BARRERA GIRATORIA
	# =====================================================================
	builder.add_box(Vector3(20.0, -t * 0.5, 0.0), Vector3(6.2, t, 9.6), asphalt)
	builder.add_box(Vector3(33.0, -t * 0.5, 0.0), Vector3(20.0, t, 22.0), asphalt_dark)
	builder.add_box(Vector3(42.65, 0.45, 0.0), Vector3(0.7, 0.9, 12.0), curb_red, Vector3.ZERO, true)

	var sweeper := HazardMover.new()
	sweeper.position = Vector3(31.0, 0.0, 0.0)
	sweeper.motion_type = HazardMover.MotionType.ROTATE_Y
	sweeper.speed = 1.9
	sweeper.push_strength = 22.0
	add_child(sweeper)

	var hub_mi := MeshInstance3D.new()
	var hub_cyl := CylinderMesh.new()
	hub_cyl.top_radius = 0.9
	hub_cyl.bottom_radius = 1.0
	hub_cyl.height = 1.4
	hub_mi.mesh = hub_cyl
	hub_mi.material_override = dark
	hub_mi.position = Vector3(0.0, 0.7, 0.0)
	sweeper.add_child(hub_mi)

	var arm_mi := MeshInstance3D.new()
	var arm_box := BoxMesh.new()
	arm_box.size = Vector3(13.8, 0.85, 0.85)
	arm_mi.mesh = arm_box
	arm_mi.material_override = yellow
	arm_mi.position = Vector3(0.0, 0.72, 0.0)
	sweeper.add_child(arm_mi)

	var sw_area := Area3D.new()
	sw_area.position = Vector3(0.0, 0.72, 0.0)
	sw_area.collision_layer = 8
	sw_area.collision_mask = 2
	sw_area.set_meta("trigger_type", "hazard_push")
	sw_area.set_meta("hazard_mover", sweeper)
	var sw_col := CollisionShape3D.new()
	var sw_shape := BoxShape3D.new()
	sw_shape.size = Vector3(13.8, 1.2, 1.05)
	sw_col.shape = sw_shape
	sw_area.add_child(sw_col)
	sweeper.add_child(sw_area)

	_add_spot("Zona Giratoria Norte", Vector3(38.5, 0.0, -7.4), -90.0, false, 150)
	_add_spot("Zona Giratoria Sur", Vector3(38.5, 0.0, 7.4), -90.0, false, 150)

	# =====================================================================
	# 4. WEST WING: ESTACIONAMIENTO CONGELADO + PISTONES
	# =====================================================================
	builder.add_box(Vector3(-19.5, -t * 0.5, 0.0), Vector3(5.2, t, 9.6), asphalt)
	builder.add_box(Vector3(-33.0, -t * 0.5, 0.0), Vector3(22.0, t, 22.0), ice_mat)
	builder.add_trigger_area(Vector3(-33.0, 0.8, 0.0), Vector3(21.6, 2.0, 21.6), "ice")
	builder.add_box(Vector3(-43.65, 0.45, 0.0), Vector3(0.7, 0.9, 8.0), curb_white, Vector3.ZERO, true)

	for idx in range(2):
		var x_pos := -27.5 if idx == 0 else -34.5
		var holder := Node3D.new()
		holder.position = Vector3(x_pos, 0.65, 0.0)
		holder.rotation_degrees = Vector3(0.0, 90.0, 0.0)
		add_child(holder)

		var mover := HazardMover.new()
		mover.motion_type = HazardMover.MotionType.SLIDE_X
		mover.speed = 2.25
		mover.amplitude = 6.5
		mover.phase = 0.0 if idx == 0 else PI
		mover.push_strength = 19.0
		holder.add_child(mover)

		var p_mi := MeshInstance3D.new()
		var p_box := BoxMesh.new()
		p_box.size = Vector3(4.4, 1.05, 1.4)
		p_mi.mesh = p_box
		p_mi.material_override = curb_red if idx == 0 else yellow
		mover.add_child(p_mi)

		var p_area := Area3D.new()
		p_area.collision_layer = 8
		p_area.collision_mask = 2
		p_area.set_meta("trigger_type", "hazard_push")
		p_area.set_meta("hazard_mover", mover)
		var p_col := CollisionShape3D.new()
		var p_shape := BoxShape3D.new()
		p_shape.size = Vector3(4.6, 1.3, 1.6)
		p_col.shape = p_shape
		p_area.add_child(p_col)
		mover.add_child(p_area)

	_add_spot("Hielo Norte", Vector3(-40.0, 0.0, -7.2), 90.0, false, 150)
	_add_spot("Hielo Sur", Vector3(-40.0, 0.0, 7.2), 90.0, false, 150)

	# =====================================================================
	# 5. SOUTH WING: PUENTE DOBLE + SALTO VIP SUR (+250 pts)
	# =====================================================================
	# Twin narrow bridges (Z: 17 -> 25)
	builder.add_box(Vector3(-3.8, -t * 0.5, 21.0), Vector3(3.3, t, 8.2), asphalt_dark)
	builder.add_box(Vector3(3.8, -t * 0.5, 21.0), Vector3(3.3, t, 8.2), asphalt_dark)
	builder.add_box(Vector3(-2.25, 0.02, 21.0), Vector3(0.22, 0.04, 8.0), yellow, Vector3.ZERO, false)
	builder.add_box(Vector3(2.25, 0.02, 21.0), Vector3(0.22, 0.04, 8.0), yellow, Vector3.ZERO, false)

	# Rejoin launch pad + South-facing jump ramp (built rotated 180 deg around Y)
	var south_jump := TrackPiece.new()
	south_jump.position = Vector3(0.0, 0.0, 25.0)
	south_jump.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	add_child(south_jump)
	south_jump.add_box(Vector3(0.0, -t * 0.5, -1.2), Vector3(9.6, t, 2.4), asphalt)
	# Ramp going toward +Z (which is -Z in rotated south_jump): z = -2.4 -> -8.2, rising y = 0 -> 2.1
	south_jump.add_wedge_ramp(-2.4, -8.2, 0.0, 2.1, 5.8, ramp_mat)
	south_jump.add_box(Vector3(0.0, 2.12, -8.0), Vector3(5.8, 0.05, 0.4), yellow, Vector3.ZERO, false)

	# 7.4m Air Gap (World Z: 33.2 -> 40.6)
	VisualProps.add_stunt_ring(self, Vector3(0.0, 3.6, 36.9), 4.7, Color("#ec4899"))
	VisualProps.add_under_thruster(self, Vector3(0.0, -1.3, 47.0), 2.8, Color("#ec4899"))

	# South VIP Landing Island (World Z: 40.6 -> 52.5)
	var south_land := TrackPiece.new()
	south_land.position = Vector3(0.0, 0.0, 40.6)
	south_land.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	add_child(south_land)
	south_land.add_wedge_ramp(0.0, -3.0, 0.65, 0.0, 13.0, asphalt)
	south_land.add_box(Vector3(0.0, -t * 0.5, -7.5), Vector3(13.5, t, 9.0), asphalt_dark)
	south_land.add_box(Vector3(0.0, 0.5, -11.65), Vector3(13.5, 1.0, 0.7), gold_mat, Vector3.ZERO, true)

	# Narrow return bridge on East side back to Central Hub (X = 10.2, Z: 17 -> 46)
	builder.add_box(Vector3(10.2, -t * 0.5, 31.5), Vector3(4.0, t, 29.2), asphalt)
	builder.add_box(Vector3(8.35, 0.02, 31.5), Vector3(0.22, 0.04, 28.8), yellow, Vector3.ZERO, false)
	builder.add_box(Vector3(12.05, 0.02, 31.5), Vector3(0.22, 0.04, 28.8), yellow, Vector3.ZERO, false)
	builder.add_box(Vector3(8.4, -t * 0.5, 45.8), Vector3(4.2, t, 5.2), asphalt)

	_add_spot("Bahía VIP Sur", Vector3(0.0, 0.0, 47.6), 180.0, true, 250)

	# =====================================================================
	# 6. FLOATING COMPASS ARROW
	# =====================================================================
	_build_guide_arrow()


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
	# Modo "Mi puesto": el siguiente puesto (sin tomar) de la serie de este carro.
	for sp in _own_seq.get(car, []):
		if is_instance_valid(sp) and not sp.claimed:
			return sp
	return null


func get_done_count(car: CarController) -> int:
	var c := 0
	for sp in _own_seq.get(car, []):
		if is_instance_valid(sp) and sp.claimed:
			c += 1
	return c


func get_active_parking_spot_for(car: CarController) -> ParkingSpot:
	for s in spots:
		if is_instance_valid(s) and not s.claimed and s.has_car(car):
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


func _add_spot(label_name: String, pos: Vector3, yaw_deg: float, vip: bool, pts: int) -> void:
	var spot := ParkingSpot.new()
	spot.spot_name = label_name
	spot.is_vip = vip
	spot.points_value = pts
	spot.position = pos
	spot.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	spot.spot_claimed.connect(_on_spot_claimed)
	add_child(spot)
	spots.append(spot)


func _on_spot_claimed(spot: ParkingSpot, winner: CarController) -> void:
	if own_spots:
		var nxt := get_next_spot_for(winner)
		if nxt != null:
			nxt.set_active(true)
	spot_claimed.emit(spot, winner, get_claimed_count(), spots.size())


func build_own_spots(cars: Array[CarController]) -> void:
	# Estacionamiento en cruz: un carril por carro (girado 90° cada uno), con su propia
	# serie de puestos que solo ese carro puede tomar. Nadie le quita el puesto a nadie:
	# gana el que termine su serie primero.
	own_spots = true
	_built = true
	_own_seq.clear()
	_own_spawns.clear()
	var builder := TrackPiece.new()
	builder.name = "OwnLotGeometry"
	add_child(builder)
	var t := TrackPiece.ROAD_THICKNESS
	var asphalt := RaceTrackBuilder.road_material()
	var wall_mat := TrackPiece.mat_curb_white()
	var line_mat := VisualProps.make_emissive_mat(Color("#f8fafc"), 0.35, 0.6)

	# Plaza central
	var plaza := ARM_START + 1.0
	builder.add_box(Vector3(0.0, -t * 0.5, 0.0), Vector3(plaza * 2.0, t, plaza * 2.0), asphalt)
	for c in [Vector3(1, 0, 1), Vector3(-1, 0, 1), Vector3(1, 0, -1), Vector3(-1, 0, -1)]:
		VisualProps.add_traffic_cone(self, c * (plaza - 0.6))
	VisualProps.spawn_glb(self, "inflatable_arch", Vector3.ZERO, Vector3.ZERO, Vector3(0.7, 0.7, 0.7))

	for i in range(cars.size()):
		var car := cars[i]
		var yaw := deg_to_rad(90.0 * float(i))
		var arm := Transform3D(Basis(Vector3.UP, yaw), Vector3.ZERO)
		var owner_col: Color = car.car_color if is_instance_valid(car) else Color("#2ec4b6")
		var arm_len := ARM_END - ARM_START
		var mid_z := -(ARM_START + arm_len * 0.5)
		# Piso y muros bajos del carril
		_arm_box(builder, arm, Vector3(0.0, -t * 0.5, mid_z), Vector3(ARM_HALF_W * 2.0, t, arm_len), asphalt, true)
		_arm_box(builder, arm, Vector3(-ARM_HALF_W - 0.3, 0.45, mid_z), Vector3(0.6, 0.9, arm_len), wall_mat, true)
		_arm_box(builder, arm, Vector3(ARM_HALF_W + 0.3, 0.45, mid_z), Vector3(0.6, 0.9, arm_len), wall_mat, true)
		_arm_box(builder, arm, Vector3(0.0, 0.45, -ARM_END - 0.3), Vector3(ARM_HALF_W * 2.0 + 1.2, 0.9, 0.6), wall_mat, true)
		# Franja de color del dueño en la entrada del carril + nombre
		var band := VisualProps.make_emissive_mat(owner_col, 1.2, 0.4)
		_arm_box(builder, arm, Vector3(0.0, 0.02, -ARM_START - 0.8), Vector3(ARM_HALF_W * 2.0, 0.04, 0.8), band, false)
		_arm_box(builder, arm, Vector3(-ARM_HALF_W - 0.3, 0.92, mid_z), Vector3(0.62, 0.06, arm_len), band, false)
		_arm_box(builder, arm, Vector3(ARM_HALF_W + 0.3, 0.92, mid_z), Vector3(0.62, 0.06, arm_len), band, false)
		var lbl := Label3D.new()
		lbl.text = "CARRIL DE %s" % (car.player_name.to_upper() if is_instance_valid(car) else "JUGADOR")
		lbl.font_size = 96
		lbl.pixel_size = 0.02
		lbl.modulate = owner_col.lightened(0.25)
		lbl.outline_size = 18
		lbl.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		lbl.transform = arm * Transform3D(Basis.IDENTITY, Vector3(0.0, 3.4, -ARM_END + 0.2))
		add_child(lbl)
		# Postes de luz a los lados
		for z in [-24.0, -44.0]:
			VisualProps.add_light_post(self, arm * Vector3(-ARM_HALF_W + 0.4, 0.0, z), rad_to_deg(yaw), owner_col)
			VisualProps.add_light_post(self, arm * Vector3(ARM_HALF_W - 0.4, 0.0, z), rad_to_deg(yaw) + 180.0, owner_col)

		# Salida: dentro de la plaza, mirando hacia su carril
		_own_spawns.append(arm * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.65, -ARM_START + 3.0)))

		var seq: Array[ParkingSpot] = []
		for k in range(OWN_LAYOUT.size()):
			var def: Dictionary = OWN_LAYOUT[k]
			var sxf := arm * Transform3D(Basis(Vector3.UP, deg_to_rad(float(def["yaw"]))), def["pos"])
			var sp := ParkingSpot.new()
			sp.spot_name = "%s %d/%d" % [def["name"], k + 1, OWN_LAYOUT.size()]
			sp.points_value = 0
			sp.bay_w = OWN_BAY_W
			sp.bay_l = OWN_BAY_L
			sp.owner_car = car
			sp.strict = true
			sp.tint = owner_col
			sp.sequence_idx = k
			sp.active = (k == 0)
			sp.transform = sxf
			sp.spot_claimed.connect(_on_spot_claimed)
			add_child(sp)
			spots.append(sp)
			seq.append(sp)
			# Líneas pintadas de la bahía y de las bahías vecinas
			for off in [-1.0, 0.0, 1.0, 2.0]:
				var lx: float = (float(off) - 0.5) * (OWN_BAY_W + 0.3)
				_box_at(builder, sxf * Transform3D(Basis.IDENTITY, Vector3(lx, 0.012, 0.0)), Vector3(0.12, 0.02, OWN_BAY_L), line_mat, false)
			if str(def["kind"]) == "garage":
				var gw := OWN_BAY_W * 0.5 + 0.55
				_box_at(builder, sxf * Transform3D(Basis.IDENTITY, Vector3(-gw, 1.0, -0.4)), Vector3(0.4, 2.0, OWN_BAY_L + 0.8), wall_mat, true)
				_box_at(builder, sxf * Transform3D(Basis.IDENTITY, Vector3(gw, 1.0, -0.4)), Vector3(0.4, 2.0, OWN_BAY_L + 0.8), wall_mat, true)
				_box_at(builder, sxf * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.0, -OWN_BAY_L * 0.5 - 0.8)), Vector3(gw * 2.0 + 0.4, 2.0, 0.4), wall_mat, true)
				_box_at(builder, sxf * Transform3D(Basis.IDENTITY, Vector3(0.0, 2.15, OWN_BAY_L * 0.5)), Vector3(gw * 2.0 + 0.4, 0.3, 0.4), band, false)
			else:
				# Carros estacionados a ambos lados
				for side in [-1.0, 1.0]:
					_add_parked_car(builder, sxf * Transform3D(Basis.IDENTITY, Vector3(side * (OWN_BAY_W + 0.3), 0.0, 0.0)), i * 7 + k * 2 + int(side > 0.0))
		_own_seq[car] = seq
	_build_guide_arrow()


func _arm_box(builder: TrackPiece, arm: Transform3D, pos: Vector3, size: Vector3, mat: Material, collide: bool) -> void:
	_box_at(builder, arm * Transform3D(Basis.IDENTITY, pos), size, mat, collide)


func _box_at(builder: TrackPiece, xf: Transform3D, size: Vector3, mat: Material, collide: bool) -> void:
	# add_box crea la malla (y su colisión) en el origen: luego se coloca con la transformación completa.
	var mi := builder.add_box(Vector3.ZERO, size, mat, Vector3.ZERO, collide)
	mi.transform = xf
	if collide:
		(builder._all_colliders.back() as Node3D).transform = xf


func _add_parked_car(builder: TrackPiece, xf: Transform3D, variant: int) -> void:
	var palette := [Color("#94a3b8"), Color("#1e3a8a"), Color("#b91c1c"), Color("#f8fafc"), Color("#065f46"), Color("#a16207"), Color("#334155")]
	var body_mat := TrackPiece._make_mat(palette[variant % palette.size()], 0.35, 0.35)
	var glass := TrackPiece._make_mat(Color("#0f172a"), 0.15, 0.6)
	_box_at(builder, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.5, 0.0)), Vector3(1.6, 0.6, 2.7), body_mat, true)
	_box_at(builder, xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.02, 0.15)), Vector3(1.4, 0.46, 1.4), glass, false)
	var tire := TrackPiece._make_mat(Color("#111827"), 0.9, 0.0)
	for wx in [-0.78, 0.78]:
		for wz in [-0.85, 0.85]:
			_box_at(builder, xf * Transform3D(Basis.IDENTITY, Vector3(wx, 0.3, wz)), Vector3(0.22, 0.6, 0.6), tire, false)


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
