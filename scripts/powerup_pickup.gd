class_name PowerupPickup
extends Node3D

const ITEMS: Array[String] = ["nitro", "shockwave", "shield"]

@export var respawn_time: float = 7.5

var active: bool = true
var _respawn_timer: float = 0.0
var _time: float = 0.0
var _visual: Node3D
var _area: Area3D


func _ready() -> void:
	_build_visual()


func _process(delta: float) -> void:
	_time += delta
	if not active:
		_respawn_timer -= delta
		if _respawn_timer <= 0.0:
			active = true
			if is_instance_valid(_visual):
				_visual.visible = true
		return

	if is_instance_valid(_visual):
		_visual.position.y = 1.25 + sin(_time * 3.8) * 0.28
		_visual.rotation.y += delta * 2.4
		_visual.rotation.x = sin(_time * 2.1) * 0.35


func disable_for_ghost() -> void:
	active = false
	if is_instance_valid(_area):
		_area.collision_layer = 0
		_area.collision_mask = 0
	if is_instance_valid(_visual):
		_visual.visible = false


func _on_body_entered(body: Node3D) -> void:
	if not active:
		return
	if body is CarController:
		var car := body as CarController
		if car.has_fallen or car.has_finished:
			return
		var chosen: String = ITEMS[randi() % ITEMS.size()]
		if car.give_powerup(chosen):
			active = false
			_respawn_timer = respawn_time
			if is_instance_valid(_visual):
				_visual.visible = false


func _build_visual() -> void:
	_visual = Node3D.new()
	_visual.position = Vector3(0.0, 1.25, 0.0)
	add_child(_visual)

	var cube_mat := VisualProps.make_emissive_mat(Color("#a855f7"), 2.1, 0.15)
	var ring_mat := VisualProps.make_emissive_mat(Color("#ffd166"), 2.2, 0.2)

	var cube := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.95, 0.95, 0.95)
	cube.mesh = bm
	cube.rotation_degrees = Vector3(35.0, 45.0, 0.0)
	cube.material_override = cube_mat
	cube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual.add_child(cube)

	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.72
	tm.outer_radius = 0.86
	tm.rings = 16
	tm.ring_segments = 8
	ring.mesh = tm
	ring.material_override = ring_mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual.add_child(ring)

	_area = Area3D.new()
	_area.collision_layer = 8
	_area.collision_mask = 2
	var col := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 1.45
	col.shape = shape
	col.position = Vector3(0.0, 1.15, 0.0)
	_area.add_child(col)
	_area.body_entered.connect(_on_body_entered)
	add_child(_area)
