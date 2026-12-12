class_name ParkingSpot
extends Node3D

signal spot_claimed(spot: ParkingSpot, winner: CarController)

@export var spot_name: String = "Parqueo"
@export var is_vip: bool = false
@export var points_value: int = 100
@export var hold_duration: float = 0.72
@export var max_park_speed: float = 3.2
@export var bay_w: float = 3.6
@export var bay_l: float = 5.0

# Modo "Mi puesto": el puesto es de un solo carro, solo cuenta cuando le toca (active)
# y exige quedar bien metido y alineado (strict).
var owner_car: CarController = null
var active: bool = true
var strict: bool = false
var tint: Color = Color(0, 0, 0, 0)
var sequence_idx: int = 0

var claimed: bool = false
var claimed_by: CarController = null
var cars_inside: Array[CarController] = []
var claiming_car: CarController = null
var park_progress: float = 0.0
var is_too_fast: bool = false
var is_contested: bool = false

var _border_meshes: Array[MeshInstance3D] = []
var _beacon: Node3D
var _floor_mesh: MeshInstance3D
var _area: Area3D
var _time: float = 0.0

var _mat_free: StandardMaterial3D
var _mat_locking: StandardMaterial3D
var _mat_contested: StandardMaterial3D
var _mat_claimed: StandardMaterial3D
var _mat_floor_free: StandardMaterial3D
var _mat_floor_claimed: StandardMaterial3D
var _mat_inactive: StandardMaterial3D
var _mat_floor_inactive: StandardMaterial3D


func _ready() -> void:
	_build_visuals_and_trigger()
	_refresh_visual_state()


func reset_spot() -> void:
	claimed = false
	claimed_by = null
	cars_inside.clear()
	claiming_car = null
	park_progress = 0.0
	is_too_fast = false
	is_contested = false
	_refresh_visual_state()


func has_car(car: CarController) -> bool:
	return cars_inside.has(car)


func _process(delta: float) -> void:
	_time += delta

	if is_instance_valid(_beacon) and not claimed and active:
		_beacon.visible = true
		_beacon.position.y = 2.6 + sin(_time * 3.4) * 0.45
		_beacon.rotation.y += delta * 1.8
	elif is_instance_valid(_beacon):
		_beacon.visible = false

	if claimed or not active:
		return

	# Clean any fallen/invalid cars
	var active_cars: Array[CarController] = []
	for c in cars_inside:
		if is_instance_valid(c) and not c.has_fallen:
			active_cars.append(c)
	cars_inside = active_cars

	if cars_inside.size() > 1:
		is_contested = true
		is_too_fast = false
		_set_border_mat(_mat_contested)
		return

	is_contested = false
	if cars_inside.size() == 1:
		var candidate := cars_inside[0]
		if claiming_car != candidate:
			claiming_car = candidate
			park_progress = 0.0

		var speed := Vector2(candidate.velocity.x, candidate.velocity.z).length()
		if speed <= max_park_speed and candidate.is_on_floor() and (not strict or is_well_parked(candidate)):
			is_too_fast = false
			park_progress = minf(1.0, park_progress + delta / hold_duration)
			_set_border_mat(_mat_locking)
			if park_progress >= 1.0:
				claimed = true
				claimed_by = candidate
				_apply_winner_color(candidate.car_color)
				_refresh_visual_state()
				spot_claimed.emit(self, candidate)
		else:
			is_too_fast = true
			park_progress = maxf(0.0, park_progress - delta * 1.4)
			_set_border_mat(_mat_free)
	else:
		claiming_car = null
		is_too_fast = false
		if park_progress > 0.0:
			park_progress = maxf(0.0, park_progress - delta * 2.0)
			if park_progress == 0.0:
				_set_border_mat(_mat_free)


func is_well_parked(car: CarController) -> bool:
	# Centro del carro dentro de la bahía (con un pequeño margen) y alineado con ella
	# (de frente o de reversa).
	var local := global_transform.affine_inverse() * car.global_position
	if absf(local.x) > bay_w * 0.5 - 0.45 or absf(local.z) > bay_l * 0.5 - 0.8:
		return false
	var car_fwd := -car.global_transform.basis.z
	car_fwd.y = 0.0
	var spot_fwd := -global_transform.basis.z
	spot_fwd.y = 0.0
	return absf(car_fwd.normalized().dot(spot_fwd.normalized())) > 0.77


func set_active(v: bool) -> void:
	active = v
	_refresh_visual_state()


func _on_body_entered(body: Node3D) -> void:
	if claimed:
		return
	if owner_car != null and body != owner_car:
		return
	if body is CarController and not cars_inside.has(body):
		cars_inside.append(body)


func _on_body_exited(body: Node3D) -> void:
	if body is CarController:
		cars_inside.erase(body)


func _apply_winner_color(col: Color) -> void:
	if _mat_claimed:
		_mat_claimed.albedo_color = col
		_mat_claimed.emission = col
		_mat_claimed.emission_energy_multiplier = 0.85
	if _mat_floor_claimed:
		_mat_floor_claimed.albedo_color = Color(col.r, col.g, col.b, 0.42)


func _refresh_visual_state() -> void:
	if not _mat_free:
		return
	if claimed:
		_set_border_mat(_mat_claimed)
		if is_instance_valid(_floor_mesh):
			_floor_mesh.material_override = _mat_floor_claimed
	elif not active:
		_set_border_mat(_mat_inactive)
		if is_instance_valid(_floor_mesh):
			_floor_mesh.material_override = _mat_floor_inactive
	else:
		_set_border_mat(_mat_free)
		if is_instance_valid(_floor_mesh):
			_floor_mesh.material_override = _mat_floor_free


func _set_border_mat(mat: StandardMaterial3D) -> void:
	for m in _border_meshes:
		if is_instance_valid(m):
			m.material_override = mat


func _build_visuals_and_trigger() -> void:
	var free_col := Color("#ffd166") if is_vip else Color("#2ec4b6")
	if tint.a > 0.0:
		free_col = tint
	_mat_free = _make_mat(free_col, free_col, 1.4)
	_mat_inactive = _make_mat(free_col.darkened(0.55), free_col, 0.12)
	_mat_floor_inactive = StandardMaterial3D.new()
	_mat_floor_inactive.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_floor_inactive.albedo_color = Color(free_col.r, free_col.g, free_col.b, 0.08)
	_mat_locking = _make_mat(Color("#00f5d4"), Color("#00f5d4"), 2.4)
	_mat_contested = _make_mat(Color("#ef4444"), Color("#ef4444"), 2.4)
	_mat_claimed = _make_mat(Color("#475569"), Color("#22c55e"), 0.4)

	_mat_floor_free = StandardMaterial3D.new()
	_mat_floor_free.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_floor_free.albedo_color = Color(free_col.r, free_col.g, free_col.b, 0.24)
	_mat_floor_free.emission_enabled = true
	_mat_floor_free.emission = free_col
	_mat_floor_free.emission_energy_multiplier = 0.45

	_mat_floor_claimed = StandardMaterial3D.new()
	_mat_floor_claimed.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_floor_claimed.albedo_color = Color(0.15, 0.85, 0.4, 0.35)

	_floor_mesh = MeshInstance3D.new()
	var f_box := BoxMesh.new()
	f_box.size = Vector3(bay_w - 0.2, 0.04, bay_l - 0.2)
	_floor_mesh.mesh = f_box
	_floor_mesh.position = Vector3(0.0, 0.03, 0.0)
	_floor_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_floor_mesh)

	_add_border_bar(Vector3(-bay_w * 0.5, 0.06, 0.0), Vector3(0.24, 0.08, bay_l + 0.24))
	_add_border_bar(Vector3(bay_w * 0.5, 0.06, 0.0), Vector3(0.24, 0.08, bay_l + 0.24))
	_add_border_bar(Vector3(0.0, 0.06, -bay_l * 0.5), Vector3(bay_w + 0.24, 0.08, 0.24))
	_add_border_bar(Vector3(0.0, 0.06, bay_l * 0.5), Vector3(bay_w + 0.24, 0.08, 0.24))

	var p_mat := _make_mat(Color.WHITE, free_col, 0.6)
	_add_static_bar(Vector3(-0.35, 0.05, 0.0), Vector3(0.26, 0.04, 1.5), p_mat)
	_add_static_bar(Vector3(0.12, 0.05, -0.62), Vector3(0.82, 0.04, 0.26), p_mat)
	_add_static_bar(Vector3(0.12, 0.05, 0.05), Vector3(0.82, 0.04, 0.26), p_mat)
	_add_static_bar(Vector3(0.42, 0.05, -0.28), Vector3(0.26, 0.04, 0.78), p_mat)

	_beacon = Node3D.new()
	_beacon.position = Vector3(0.0, 2.6, 0.0)
	add_child(_beacon)

	var diamond := MeshInstance3D.new()
	var d_mesh := BoxMesh.new()
	d_mesh.size = Vector3(0.88, 0.88, 0.88) if is_vip else Vector3(0.7, 0.7, 0.7)
	diamond.mesh = d_mesh
	diamond.rotation_degrees = Vector3(45.0, 0.0, 45.0)
	diamond.material_override = _mat_free
	diamond.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beacon.add_child(diamond)

	_area = Area3D.new()
	_area.collision_layer = 8
	_area.collision_mask = 2
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(bay_w + 0.35, 2.2, bay_l + 0.35)
	col.shape = shape
	col.position = Vector3(0.0, 1.0, 0.0)
	_area.add_child(col)
	_area.body_entered.connect(_on_body_entered)
	_area.body_exited.connect(_on_body_exited)
	add_child(_area)


func _add_border_bar(pos: Vector3, size: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_border_meshes.append(mi)


func _add_static_bar(pos: Vector3, size: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _make_mat(albedo: Color, emission: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = 0.3
	m.emission_enabled = true
	m.emission = emission
	m.emission_energy_multiplier = energy
	return m
