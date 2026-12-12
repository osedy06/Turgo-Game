class_name GhostRecorder
extends Node

const SAVE_PATH := "user://seed_records.json"
const SAMPLE_INTERVAL := 0.066 # 15 Hz smooth playback

var _records: Dictionary = {} # String(seed_key) -> { "time": float, "samples": Array }
var _recording: bool = false
var _playing: bool = false
var _active_key: String = ""
var _elapsed: float = 0.0
var _sample_accum: float = 0.0
var _current_samples: Array = []
var _playback_samples: Array = []
var _ghost_node: Node3D = null


func _ready() -> void:
	_load_records()


func setup_ghost_mesh(parent_3d: Node3D) -> void:
	if is_instance_valid(_ghost_node):
		return
	_ghost_node = Node3D.new()
	_ghost_node.name = "SeedGhostHologram"
	_ghost_node.visible = false
	parent_3d.add_child(_ghost_node)

	var holo_mat := StandardMaterial3D.new()
	holo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	holo_mat.albedo_color = Color(0.0, 0.96, 0.84, 0.34)
	holo_mat.emission_enabled = true
	holo_mat.emission = Color("#00f5d4")
	holo_mat.emission_energy_multiplier = 2.4
	holo_mat.roughness = 0.15

	var rim_mat := StandardMaterial3D.new()
	rim_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rim_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.55)
	rim_mat.emission_enabled = true
	rim_mat.emission = Color("#38bdf8")
	rim_mat.emission_energy_multiplier = 2.8

	# Sleek translucent hologram racer silhouette
	var hull := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(1.55, 0.44, 2.75)
	hull.mesh = hm
	hull.position = Vector3(0.0, 0.42, 0.0)
	hull.material_override = holo_mat
	hull.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghost_node.add_child(hull)

	var cab := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(1.12, 0.38, 1.18)
	cab.mesh = cm
	cab.position = Vector3(0.0, 0.80, 0.14)
	cab.material_override = rim_mat
	cab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghost_node.add_child(cab)

	var wing := MeshInstance3D.new()
	var wm := BoxMesh.new()
	wm.size = Vector3(1.64, 0.08, 0.34)
	wing.mesh = wm
	wing.position = Vector3(0.0, 0.95, 1.24)
	wing.material_override = rim_mat
	wing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghost_node.add_child(wing)


func begin_run(seed_key: String) -> float:
	_active_key = seed_key
	_recording = true
	_elapsed = 0.0
	_sample_accum = 0.0
	_current_samples.clear()

	var best_time := get_best_time(seed_key)
	if best_time > 0.0 and _records.has(seed_key):
		var rec: Dictionary = _records[seed_key]
		var s_arr: Variant = rec.get("samples", [])
		if s_arr is Array and not (s_arr as Array).is_empty():
			_playback_samples = s_arr
			_playing = true
			if is_instance_valid(_ghost_node):
				_ghost_node.visible = true
				_apply_playback_at(0.0)
			return best_time

	_playing = false
	_playback_samples = []
	if is_instance_valid(_ghost_node):
		_ghost_node.visible = false
	return -1.0


func stop_all() -> void:
	_recording = false
	_playing = false
	if is_instance_valid(_ghost_node):
		_ghost_node.visible = false


func step(delta: float, car: CarController) -> void:
	if not _recording and not _playing:
		return
	_elapsed += delta

	if _recording and is_instance_valid(car):
		_sample_accum += delta
		if _sample_accum >= SAMPLE_INTERVAL:
			_sample_accum -= SAMPLE_INTERVAL
			var p := car.global_position
			_current_samples.append([snappedf(_elapsed, 0.01), snappedf(p.x, 0.02), snappedf(p.y, 0.02), snappedf(p.z, 0.02), snappedf(car.rotation.y, 0.02)])

	if _playing and is_instance_valid(_ghost_node):
		_apply_playback_at(_elapsed)


func finish_run(final_time: float) -> Dictionary:
	var prev_best := get_best_time(_active_key)
	var is_new := false
	if _recording and not _active_key.is_empty() and final_time > 0.5:
		if prev_best < 0.0 or final_time < prev_best:
			is_new = true
			_records[_active_key] = {
				"time": snappedf(final_time, 0.01),
				"samples": _current_samples.duplicate(),
			}
			_save_records()
	stop_all()
	return {
		"is_new_record": is_new,
		"best_time": get_best_time(_active_key),
		"prev_best": prev_best,
	}


func get_best_time(seed_key: String) -> float:
	if _records.has(seed_key):
		var rec: Dictionary = _records[seed_key]
		return float(rec.get("time", -1.0))
	return -1.0


func _apply_playback_at(t: float) -> void:
	if _playback_samples.is_empty() or not is_instance_valid(_ghost_node):
		return
	var n := _playback_samples.size()
	if t <= float(_playback_samples[0][0]):
		var s0: Array = _playback_samples[0]
		_ghost_node.global_position = Vector3(float(s0[1]), float(s0[2]), float(s0[3]))
		_ghost_node.rotation.y = float(s0[4])
		return
	if t >= float(_playback_samples[n - 1][0]):
		var sl: Array = _playback_samples[n - 1]
		_ghost_node.global_position = Vector3(float(sl[1]), float(sl[2]), float(sl[3]))
		_ghost_node.rotation.y = float(sl[4])
		return

	for i in range(n - 1):
		var a: Array = _playback_samples[i]
		var b: Array = _playback_samples[i + 1]
		var ta := float(a[0])
		var tb := float(b[0])
		if t >= ta and t <= tb:
			var w := clampf((t - ta) / maxf(0.001, tb - ta), 0.0, 1.0)
			var pa := Vector3(float(a[1]), float(a[2]), float(a[3]))
			var pb := Vector3(float(b[1]), float(b[2]), float(b[3]))
			_ghost_node.global_position = pa.lerp(pb, w)
			_ghost_node.rotation.y = lerp_angle(float(a[4]), float(b[4]), w)
			return


func _load_records() -> void:
	_records.clear()
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		_records = parsed


func _save_records() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(_records))
	f.close()
