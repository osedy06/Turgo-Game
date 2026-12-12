class_name CollapseArena
extends Node3D

signal tile_collapsed(remaining_count: int)

const TILE_SIZE := 6.4
const TILE_THICK := 1.4
const GRID_RADIUS := 3 # 7x7 trimmed octagon (~37 sky tiles!)

var tiles: Array[Dictionary] = [] # { "body": StaticBody3D, "mesh": MeshInstance3D, "mat": StandardMaterial3D, "ring": int, "state": int, "pos": Vector3 }
var active: bool = false
var _drop_timer: float = 2.6


func build_island() -> void:
	for ch in get_children():
		ch.queue_free()
	tiles.clear()
	active = false
	_drop_timer = 2.6

	var ring_colors: Array[Color] = [
		Color("#ffd166"), # Ring 0 (Center Crown!)
		Color("#00f5d4"), # Ring 1
		Color("#38bdf8"), # Ring 2
		Color("#a855f7"), # Ring 3 (Outer edge — collapses first!)
	]

	for gx in range(-GRID_RADIUS, GRID_RADIUS + 1):
		for gz in range(-GRID_RADIUS, GRID_RADIUS + 1):
			# Trim extreme corners for an iconic circular/octagonal floating arena
			if absi(gx) + absi(gz) > GRID_RADIUS + 2:
				continue
			var ring_idx := maxi(absi(gx), absi(gz))
			var pos := Vector3(float(gx) * TILE_SIZE, 0.0, float(gz) * TILE_SIZE)

			var body := StaticBody3D.new()
			body.position = pos
			body.collision_layer = 1
			add_child(body)

			var col := CollisionShape3D.new()
			var shape := BoxShape3D.new()
			shape.size = Vector3(TILE_SIZE - 0.14, TILE_THICK, TILE_SIZE - 0.14)
			col.shape = shape
			col.position = Vector3(0.0, -TILE_THICK * 0.5, 0.0)
			body.add_child(col)

			var mat := StandardMaterial3D.new()
			var base_col: Color = ring_colors[clampi(ring_idx, 0, ring_colors.size() - 1)]
			mat.albedo_color = Color("#1e293b").lerp(base_col, 0.24)
			mat.roughness = 0.42
			mat.metallic = 0.22

			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(TILE_SIZE - 0.18, TILE_THICK, TILE_SIZE - 0.18)
			mi.mesh = bm
			mi.position = Vector3(0.0, -TILE_THICK * 0.5, 0.0)
			mi.material_override = mat
			body.add_child(mi)

			# Glowing neon trim cap on top edge of each tile
			var trim := MeshInstance3D.new()
			var tm := BoxMesh.new()
			tm.size = Vector3(TILE_SIZE - 0.42, 0.06, TILE_SIZE - 0.42)
			trim.mesh = tm
			trim.position = Vector3(0.0, 0.02, 0.0)
			var trim_mat := StandardMaterial3D.new()
			trim_mat.albedo_color = base_col
			trim_mat.emission_enabled = true
			trim_mat.emission = base_col
			trim_mat.emission_energy_multiplier = 1.6 if ring_idx == 0 else 0.75
			trim.material_override = trim_mat
			trim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			body.add_child(trim)

			tiles.append({
				"body": body,
				"mesh": mi,
				"mat": mat,
				"trim_mat": trim_mat,
				"ring": ring_idx,
				"state": 0, # 0 = intact, 1 = warning, 2 = dropped
				"pos": pos,
			})

	# Decorative corner festival arches outside the outer rim
	for ang_idx in range(4):
		var a := deg_to_rad(45.0 + float(ang_idx) * 90.0)
		var p_pos := Vector3(cos(a) * 24.5, 0.0, sin(a) * 24.5)
		VisualProps.add_light_post(self, p_pos, rad_to_deg(-a), Color("#ffd166"))


func get_spawn_transforms() -> Array[Transform3D]:
	return [
		Transform3D(Basis.from_euler(Vector3(0.0, deg_to_rad(-135.0), 0.0)), Vector3(-9.5, 0.75, -9.5)),
		Transform3D(Basis.from_euler(Vector3(0.0, deg_to_rad(135.0), 0.0)), Vector3(9.5, 0.75, -9.5)),
		Transform3D(Basis.from_euler(Vector3(0.0, deg_to_rad(-45.0), 0.0)), Vector3(-9.5, 0.75, 9.5)),
		Transform3D(Basis.from_euler(Vector3(0.0, deg_to_rad(45.0), 0.0)), Vector3(9.5, 0.75, 9.5)),
	]


func get_intact_count() -> int:
	var n := 0
	for t in tiles:
		if int(t["state"]) < 2:
			n += 1
	return n


func get_safe_center_pos() -> Vector3:
	# Prefer the centermost intact tile so AI stays safely away from falling outer edges
	var best_pos := Vector3.ZERO
	var best_ring := 99
	for t in tiles:
		if int(t["state"]) == 0:
			var r := int(t["ring"])
			if r < best_ring:
				best_ring = r
				best_pos = t["pos"]
	return best_pos


func _process(delta: float) -> void:
	if not active:
		return
	_drop_timer -= delta
	if _drop_timer > 0.0:
		return

	# Collapse 2 tiles at a time from the outermost intact ring, keeping at least 1 center tile alive!
	var intact_total := get_intact_count()
	if intact_total <= 1:
		return

	var highest_ring := -1
	var candidates: Array[Dictionary] = []
	for t in tiles:
		if int(t["state"]) == 0:
			var r := int(t["ring"])
			if r > highest_ring:
				highest_ring = r
				candidates = [t]
			elif r == highest_ring:
				candidates.append(t)

	if candidates.is_empty():
		return

	candidates.shuffle()
	var batch := mini(2 if highest_ring >= 2 else 1, candidates.size())
	if intact_total - batch < 1:
		batch = maxi(0, intact_total - 1)

	for i in range(batch):
		_trigger_tile_collapse(candidates[i])

	_drop_timer = 1.85 if highest_ring >= 2 else 2.6


func _trigger_tile_collapse(tile: Dictionary) -> void:
	tile["state"] = 1
	var body: StaticBody3D = tile["body"]
	var mat: StandardMaterial3D = tile["mat"]
	var trim_mat: StandardMaterial3D = tile["trim_mat"]
	if not is_instance_valid(body):
		return

	# Bright crimson flashing warning + tremor for 1.35 seconds before dropping!
	mat.albedo_color = Color("#ef4444")
	mat.emission_enabled = true
	mat.emission = Color("#ef4444")
	mat.emission_energy_multiplier = 1.6
	trim_mat.albedo_color = Color("#ffd166")
	trim_mat.emission = Color("#ef4444")
	trim_mat.emission_energy_multiplier = 3.2

	var orig_pos: Vector3 = tile["pos"]
	var tw := body.create_tween()
	for _k in range(5):
		tw.tween_property(body, "position", orig_pos + Vector3(0.20, -0.05, 0.14), 0.11)
		tw.tween_property(body, "position", orig_pos + Vector3(-0.20, -0.05, -0.14), 0.11)
	tw.tween_callback(func():
		tile["state"] = 2
		if is_instance_valid(body):
			body.collision_layer = 0
		tile_collapsed.emit(get_intact_count())
	)
	tw.tween_property(body, "position", orig_pos + Vector3(0.0, -32.0, 0.0), 0.85).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(func():
		if is_instance_valid(body):
			body.visible = false
	)
