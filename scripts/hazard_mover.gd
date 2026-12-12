class_name HazardMover
extends Node3D

enum MotionType {
	ROTATE_Y,
	ROTATE_X,
	ROTATE_Z,
	SLIDE_X,
	SLIDE_Y,
	STATIC_BUMPER,
}

@export var motion_type: MotionType = MotionType.ROTATE_Y
@export var speed: float = 2.0
@export var amplitude: float = 3.2
@export var phase: float = 0.0
@export var push_strength: float = 19.0
@export var active: bool = true

var _base_pos: Vector3 = Vector3.ZERO
var _time: float = 0.0


func _ready() -> void:
	_base_pos = position


func _physics_process(delta: float) -> void:
	if not active:
		return
	_time += delta
	match motion_type:
		MotionType.ROTATE_Y:
			rotation.y = phase + _time * speed
		MotionType.ROTATE_X:
			rotation.x = phase + _time * speed
		MotionType.ROTATE_Z:
			rotation.z = phase + _time * speed
		MotionType.SLIDE_X:
			position.x = _base_pos.x + sin(_time * speed + phase) * amplitude
		MotionType.SLIDE_Y:
			position.y = _base_pos.y + sin(_time * speed + phase) * amplitude
		MotionType.STATIC_BUMPER:
			pass


func trigger_pop() -> void:
	if motion_type != MotionType.STATIC_BUMPER:
		return
	scale = Vector3(1.28, 0.82, 1.28)
	var tw := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC)
	tw.tween_property(self, "scale", Vector3.ONE, 0.35)


func get_push_vector(target_global_pos: Vector3, hit_origin: Vector3 = Vector3.INF) -> Vector3:
	trigger_pop()
	var origin := global_position if hit_origin == Vector3.INF else hit_origin
	var dir := target_global_pos - origin
	dir.y = 0.0

	match motion_type:
		MotionType.ROTATE_Y:
			# Sweeping bar: combine tangential sweep direction with outward push
			var rel := target_global_pos - global_position
			rel.y = 0.0
			var tang := Vector3.UP.cross(rel) * signf(speed if absf(speed) > 0.01 else 1.0)
			tang.y = 0.0
			if tang.length_squared() > 0.01:
				var out_d := rel.normalized() if rel.length_squared() > 0.01 else global_transform.basis.x
				dir = (tang.normalized() * 0.72 + out_d * 0.28).normalized()
		MotionType.ROTATE_Z:
			# Giant windmill blade: push sideways in the blade's exact spin sweep direction!
			var rel_z := target_global_pos - global_position
			var spin_axis := global_transform.basis.z.normalized()
			var tang_z := spin_axis.cross(rel_z) * signf(speed if absf(speed) > 0.01 else 1.0)
			tang_z.y = 0.0
			if tang_z.length_squared() > 0.01:
				dir = tang_z.normalized()
			else:
				dir = global_transform.basis.x * signf(speed if absf(speed) > 0.01 else 1.0)
				dir.y = 0.0
		MotionType.SLIDE_X:
			# Sliding piston / wrecking ball: blend away vector with current slide direction
			var vel_x := cos(_time * speed + phase) * speed
			var slide_dir := global_transform.basis.x * signf(vel_x if absf(vel_x) > 0.05 else 1.0)
			slide_dir.y = 0.0
			var away := dir.normalized() if dir.length_squared() > 0.01 else slide_dir.normalized()
			dir = (away * 0.55 + slide_dir.normalized() * 0.45).normalized()
		MotionType.SLIDE_Y:
			# Hydraulic crusher hammer: bounce car out horizontally with controlled pop
			if dir.length_squared() < 0.04:
				dir = global_transform.basis.z
				dir.y = 0.0
			dir = dir.normalized()
			return dir * (push_strength * 0.85) + Vector3(0.0, 2.2, 0.0)

	if dir.length_squared() < 0.01:
		dir = global_transform.basis.x
		dir.y = 0.0
	dir = dir.normalized()
	return dir * push_strength + Vector3(0.0, 4.5, 0.0)
