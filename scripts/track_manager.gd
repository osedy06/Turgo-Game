class_name TrackManager
extends Node3D

signal track_updated

const MIN_CLEARANCE := 10.6
const JUMP_PIECE_IDS: Array[String] = ["jump_ramp", "split_jump", "stunt_steps", "turbine_launcher", "space_portal_jump", "parkour_megaramp", "calibrated_speed_jump", "side_jump_right", "side_jump_left", "wall_bounce_drop", "wall_bounce_bank_right", "wall_bounce_bank_left"]
const SPIRAL_PIECE_IDS: Array[String] = ["spiral_climb_right", "spiral_climb_left", "spiral_drop_right", "spiral_drop_left"]

var start_piece: TrackPiece
var finish_piece: TrackPiece
var placed_pieces: Array[TrackPiece] = []
var collapsed_pieces: Dictionary = {}
var first_intact_piece_idx: int = 0
var ghost_piece: TrackPiece
var current_tip: Transform3D = Transform3D.IDENTITY
var all_world_waypoints: Array[Vector3] = []
# Cuánto puede separarse un bot de la línea central en cada waypoint (1 = libre, 0 = centro exacto)
var all_waypoint_lane_scales: PackedFloat32Array = PackedFloat32Array()
# Bordes de escalones donde hay que usar el mini-salto (los bots también saltan ahí)
var all_hop_points: Array[Vector3] = []
var extra_clear_points: Array[Vector3] = [] # rutas alternas del parkour (el paisaje no debe taparlas)
var climb_top_y := 0.0 # altura de la cima del parkour (barra de metros)
var tower_scenery := false # parkour en torre: el paisaje va alrededor, no entre pisos

var _pieces_root: Node3D
var _scenery_root: Node3D
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_ensure_pieces_root()


func _ensure_pieces_root() -> void:
	if not is_instance_valid(_pieces_root):
		_pieces_root = Node3D.new()
		_pieces_root.name = "PiecesRoot"
		add_child(_pieces_root)
	if not is_instance_valid(_scenery_root):
		_scenery_root = Node3D.new()
		_scenery_root.name = "BiomeSceneryRoot"
		add_child(_scenery_root)


func clear_all() -> void:
	tower_scenery = false
	ClimbRouteBuilder.lift_zones = []
	ClimbRouteBuilder.slide_active = false
	_ensure_pieces_root()
	clear_ghost()
	for child in _pieces_root.get_children():
		_pieces_root.remove_child(child)
		child.queue_free()
	for child in _scenery_root.get_children():
		_scenery_root.remove_child(child)
		child.queue_free()
	placed_pieces.clear()
	collapsed_pieces.clear()
	is_lap_circuit = false
	first_intact_piece_idx = 0
	all_world_waypoints.clear()
	start_piece = null
	finish_piece = null
	current_tip = Transform3D.IDENTITY


func reset_track() -> void:
	# Start with a lively starter track featuring a 360° Loop, jump, and curve!
	build_preset_circuit(["straight", "loop_360", "long_curve_right", "split_jump"])


func build_preset_circuit(piece_ids: Array[String]) -> void:
	clear_all()
	start_piece = TrackCatalog.create_piece("start")
	start_piece.placement_transform = current_tip
	start_piece.transform = current_tip
	_pieces_root.add_child(start_piece)
	placed_pieces.append(start_piece)
	current_tip = current_tip * start_piece.exit_transform

	for pid in piece_ids:
		var piece := TrackCatalog.create_piece(pid)
		piece.placement_transform = current_tip
		piece.transform = current_tip
		_pieces_root.add_child(piece)
		placed_pieces.append(piece)
		current_tip = current_tip * piece.exit_transform

	finish_piece = TrackCatalog.create_piece("finish")
	finish_piece.placement_transform = current_tip
	finish_piece.transform = current_tip
	_pieces_root.add_child(finish_piece)

	_rebuild_waypoints()
	track_updated.emit()


func build_gta_parkour_circuit(theme_id: String = "cielo") -> int:
	# Epic Marathon GTA V Car Parkour Course:
	# 123 pieces (~3.1 km!) · EXACTLY 30 Checkpoints spaced 4 tough stages (~105-130m) apart · ZERO overlaps!
	var rng := RandomNumberGenerator.new()
	rng.seed = 77700 + abs(theme_id.hash() % 997)

	clear_all()
	start_piece = TrackCatalog.create_piece("start")
	start_piece.placement_transform = current_tip
	start_piece.transform = current_tip
	_pieces_root.add_child(start_piece)
	placed_pieces.append(start_piece)
	current_tip = current_tip * start_piece.exit_transform

	var hardcore_pool: Array[String] = [
		"parkour_containers",
		"parkour_beams",
		"parkour_log_bridge",
		"parkour_suspension_bridge",
		"parkour_twin_rails",
		"parkour_windmill",
		"parkour_wrecking_balls",
		"parkour_wallride",
		"parkour_tube",
		"calibrated_speed_jump",
		"side_jump_right",
		"side_jump_left",
		"loop_360",
		"split_jump",
		"stunt_steps",
		"narrow_bridge",
		"twin_bridge",
		"chicane_slalom",
		"spiked_drum",
		"crusher_zone",
		"piston_hazard",
		"sweeper_hazard",
		"ice_zone",
		"turbine_launcher",
	]
	if theme_id in ["espacio", "futurista"]:
		hardcore_pool.append("space_portal_jump")
		hardcore_pool.append("space_portal_jump")

	var climb_pool: Array[String] = ["parkour_rainbow_steps", "parkour_seesaw_climb", "narrow_zigzag_climb", "steep_climb_narrow", "ramp_up", "spiral_climb_right", "spiral_climb_left"]
	var drop_pool: Array[String] = ["parkour_megaramp", "wall_bounce_drop", "ramp_down", "spiral_drop_right", "spiral_drop_left"]
	var left_turns: Array[String] = ["sharp_l_left", "narrow_l_left", "danger_drop_l_left", "wall_bounce_bank_left", "long_curve_left", "turn_left", "curve_drop_left"]
	var right_turns: Array[String] = ["sharp_l_right", "narrow_l_right", "danger_drop_l_right", "wall_bounce_bank_right", "long_curve_right", "turn_right", "curve_drop_right"]

	var heading_steps := 0 # -1 (west), 0 (north), +1 (east) — snakes cleanly forward with zero self-intersection!
	var since_last_turn := 2
	var last_id := "start"
	var cp_count := 0
	var pieces_since_cp := 0
	var total_target_pieces := 153 # EXACTLY 30 Checkpoints spaced 5 tough stages (~105m) apart + 3 finale stages!

	for step_idx in range(total_target_pieces):
		var cur_y := current_tip.origin.y
		var candidates: Array[String] = []
		var is_cp_piece := (cp_count < 30 and pieces_since_cp >= 4)

		if step_idx == 0:
			candidates = ["straight"]
		elif is_cp_piece:
			# Checkpoints ALWAYS spawn on a clean, reliable, flat-entry parkour piece (never mid-turn!)
			if cur_y < 4.5:
				candidates = ["parkour_rainbow_steps", "parkour_containers", "parkour_beams", "parkour_windmill", "parkour_wrecking_balls"]
			else:
				candidates = ["parkour_containers", "parkour_beams", "parkour_windmill", "parkour_wallride", "parkour_wrecking_balls", "parkour_tube"]
		else:
			var is_after_fast := last_id in ["loop_360", "turbine_launcher", "parkour_megaramp", "space_portal_jump", "boost_strip", "spiral_climb_right"]
			var wants_turn := (not is_after_fast) and since_last_turn >= 4 and step_idx < total_target_pieces - 3 and rng.randf() < 0.44
			if wants_turn:
				if heading_steps == 0:
					candidates.append_array(left_turns)
					candidates.append_array(right_turns)
				elif heading_steps > 0:
					candidates.append_array(left_turns)
				else:
					candidates.append_array(right_turns)
			elif cur_y >= 13.5 and rng.randf() < 0.65:
				candidates.append_array(drop_pool)
			elif cur_y <= 1.5 and rng.randf() < 0.45:
				candidates.append_array(climb_pool)
			else:
				candidates.append_array(hardcore_pool)
				if cur_y < 14.0:
					candidates.append_array(climb_pool)
				if cur_y > 3.5:
					candidates.append_array(drop_pool)

		# Deterministic shuffle
		var shuffled: Array[String] = []
		var pool_copy := candidates.duplicate()
		while not pool_copy.is_empty():
			var idx := rng.randi_range(0, pool_copy.size() - 1)
			shuffled.append(pool_copy[idx])
			pool_copy.remove_at(idx)

		var chosen := ""
		for cid in shuffled:
			if cid == last_id:
				continue
			if cid in left_turns and heading_steps <= -1:
				continue
			if cid in right_turns and heading_steps >= 1:
				continue
			# Keep spiral towers away from jumps/fast exits & only on straight north segments with extra clearance!
			if cid in SPIRAL_PIECE_IDS and (heading_steps != 0 or since_last_turn < 2 or last_id in JUMP_PIECE_IDS or last_id == "loop_360" or last_id == "boost_strip"):
				continue
			if (cid in drop_pool or cid == "curve_drop_left" or cid == "curve_drop_right" or cid == "danger_drop_l_left" or cid == "danger_drop_l_right") and cur_y < 1.0:
				continue
			if cid in climb_pool and cur_y > 18.0:
				continue
			if can_place_piece(cid):
				chosen = cid
				break

		if chosen == "":
			for fb in ["straight", "parkour_beams", "parkour_containers", "ramp_up", "turn_left", "turn_right"]:
				if fb != last_id and can_place_piece(fb):
					chosen = fb
					break
		if chosen == "":
			chosen = "straight"

		var piece := TrackCatalog.create_piece(chosen)
		piece.placement_transform = current_tip
		piece.transform = current_tip
		_pieces_root.add_child(piece)
		placed_pieces.append(piece)
		current_tip = current_tip * piece.exit_transform

		pieces_since_cp += 1
		if is_cp_piece:
			cp_count += 1
			# Spawn GTA V Checkpoint right on the guaranteed flat entry apron of this piece!
			piece.add_checkpoint_beacon(Vector3(0.0, 0.0, -1.5), cp_count, placed_pieces.size() - 1)
			pieces_since_cp = 0

		last_id = chosen
		if chosen in left_turns:
			heading_steps -= 1
			since_last_turn = 0
		elif chosen in right_turns:
			heading_steps += 1
			since_last_turn = 0
		else:
			since_last_turn += 1

	finish_piece = TrackCatalog.create_piece("finish")
	finish_piece.placement_transform = current_tip
	finish_piece.transform = current_tip
	_pieces_root.add_child(finish_piece)

	_rebuild_waypoints()
	track_updated.emit()
	return cp_count


func generate_random_circuit(piece_count: int = 30, style: String = "balanced", seed_val: int = 0, season_id: String = "spring") -> int:
	# Smart procedural track generator: tailored by Season + Style with smooth transitions & zero overlaps!
	var rng := RandomNumberGenerator.new()
	var used_seed := seed_val
	if used_seed == 0:
		used_seed = randi_range(1000, 99999)
	rng.seed = used_seed

	clear_all()
	start_piece = TrackCatalog.create_piece("start")
	start_piece.placement_transform = current_tip
	start_piece.transform = current_tip
	_pieces_root.add_child(start_piece)
	placed_pieces.append(start_piece)
	current_tip = current_tip * start_piece.exit_transform

	# Always begin with a clean straight runway
	var opener := TrackCatalog.create_piece("straight")
	opener.placement_transform = current_tip
	opener.transform = current_tip
	_pieces_root.add_child(opener)
	placed_pieces.append(opener)
	current_tip = current_tip * opener.exit_transform

	var jump_pool: Array[String] = ["jump_ramp", "split_jump", "stunt_steps", "calibrated_speed_jump", "side_jump_right", "side_jump_left", "wall_bounce_drop", "turbine_launcher", "loop_360", "space_portal_jump"]
	var trap_pool: Array[String] = ["pinball_alley", "crusher_zone", "spiked_drum", "sweeper_hazard", "piston_hazard", "chicane_slalom", "steep_climb_narrow", "narrow_zigzag_climb", "parkour_log_bridge", "parkour_seesaw_climb"]
	var tech_pool: Array[String] = ["ice_zone", "twin_bridge", "narrow_bridge", "parkour_suspension_bridge", "parkour_twin_rails", "parkour_log_bridge", "boost_strip", "straight", "loop_360", "ramp_up", "narrow_zigzag_climb", "steep_climb_narrow", "parkour_seesaw_climb", "calibrated_speed_jump", "side_jump_right", "side_jump_left", "wall_bounce_drop", "ramp_down", "spiral_climb_right", "spiral_climb_left", "spiral_drop_right", "spiral_drop_left"]
	var left_turns: Array[String] = ["turn_left", "long_curve_left", "sharp_l_left", "narrow_l_left", "diag_drop_left", "curve_drop_left", "danger_drop_l_left", "wall_bounce_bank_left"]
	var right_turns: Array[String] = ["turn_right", "long_curve_right", "sharp_l_right", "narrow_l_right", "diag_drop_right", "curve_drop_right", "danger_drop_l_right", "wall_bounce_bank_right"]
	var drop_turns_left: Array[String] = ["diag_drop_left", "curve_drop_left", "danger_drop_l_left", "wall_bounce_bank_left"]
	var drop_turns_right: Array[String] = ["diag_drop_right", "curve_drop_right", "danger_drop_l_right", "wall_bounce_bank_right"]

	var season_fav: Array[String] = []
	match season_id:
		"hielo", "winter":
			season_fav = ["ice_zone", "ice_zone", "long_curve_left", "long_curve_right", "diag_drop_left", "diag_drop_right", "loop_360", "narrow_bridge", "split_jump"]
		"hierba", "spring":
			season_fav = ["loop_360", "ramp_up", "ramp_down", "diag_drop_right", "jump_ramp", "split_jump", "boost_strip", "pinball_alley"]
		"nieve":
			season_fav = ["ice_zone", "spiral_climb_right", "spiral_drop_left", "diag_drop_left", "diag_drop_right", "ramp_down", "twin_bridge", "stunt_steps"]
		"forestal", "autumn":
			season_fav = ["ramp_up", "ramp_down", "diag_drop_left", "diag_drop_right", "chicane_slalom", "sweeper_hazard", "narrow_bridge", "curve_drop_left", "curve_drop_right"]
		"lava":
			season_fav = ["loop_360", "spiked_drum", "crusher_zone", "ramp_up", "spiral_drop_right", "diag_drop_left", "turbine_launcher", "stunt_steps"]
		"agua":
			season_fav = ["boost_strip", "twin_bridge", "split_jump", "spiral_drop_left", "diag_drop_right", "loop_360", "long_curve_right", "ice_zone"]
		"cielo", "summer":
			season_fav = ["loop_360", "spiral_climb_right", "spiral_drop_left", "diag_drop_right", "diag_drop_left", "ramp_up", "turbine_launcher", "boost_strip", "split_jump"]
		"futurista":
			season_fav = ["loop_360", "boost_strip", "turbine_launcher", "pinball_alley", "space_portal_jump", "spiral_drop_right", "diag_drop_left", "ramp_up"]
		"desierto":
			season_fav = ["narrow_zigzag_climb", "steep_climb_narrow", "danger_drop_l_right", "narrow_l_left", "diag_drop_right", "diag_drop_left", "jump_ramp", "split_jump", "spiral_drop_right", "sweeper_hazard"]
		"espacio":
			season_fav = ["space_portal_jump", "space_portal_jump", "loop_360", "turbine_launcher", "spiral_climb_right", "spiral_drop_left", "diag_drop_right", "stunt_steps"]
		_:
			season_fav = ["loop_360", "ramp_up", "ramp_down", "diag_drop_right", "diag_drop_left", "jump_ramp", "boost_strip", "pinball_alley"]

	var heading_deg := 0.0 # -90 (west) .. -45 .. 0 (north) .. +45 .. +90 (east) — supports 45° diagonal drops & 90° turns with zero overlaps!
	var elevation_level := 0 # keeps climbs/drops balanced between -2 and +3 levels
	var last_id := "straight"
	var since_last_turn := 1
	var target_total := clampi(piece_count, 10, 44)
	var turn_chance := 0.65 if season_id in ["forestal", "autumn", "desierto"] else (0.52 if season_id in ["cielo", "summer", "espacio"] else 0.58)

	for step in range(1, target_total):
		var candidates: Array[String] = []
		var is_after_fast := (last_id == "turbine_launcher" or last_id == "boost_strip" or last_id == "loop_360" or last_id == "space_portal_jump")
		var is_after_jump := (last_id in JUMP_PIECE_IDS)

		# Decide whether to insert a turn (wide, standard, sharp L, or 45°/90° downward diagonal curve!)
		var wants_turn := (not is_after_fast) and (not is_after_jump) and since_last_turn >= 3 and step < target_total - 2 and rng.randf() < turn_chance
		if wants_turn:
			if absf(heading_deg) < 10.0:
				candidates.append_array(left_turns)
				candidates.append_array(right_turns)
			elif heading_deg > 10.0:
				candidates.append_array(left_turns)
				if heading_deg <= 50.0:
					candidates.append_array(drop_turns_right)
			else:
				candidates.append_array(right_turns)
				if heading_deg >= -50.0:
					candidates.append_array(drop_turns_left)
		else:
			if is_after_fast or is_after_jump:
				candidates.assign(["straight", "chicane_slalom", "boost_strip", "ramp_down", "ramp_up"])
			elif elevation_level >= 2 and rng.randf() < 0.72:
				candidates.assign(["spiral_drop_right", "spiral_drop_left", "diag_drop_right", "diag_drop_left", "curve_drop_right", "curve_drop_left", "ramp_down", "straight"])
			elif elevation_level <= -2 and rng.randf() < 0.65:
				candidates.assign(["ramp_up", "spiral_climb_right", "spiral_climb_left", "straight", "boost_strip"])
			elif style == "jumps":
				candidates.append_array(jump_pool)
				candidates.append_array(season_fav)
			elif style == "traps":
				candidates.append_array(trap_pool)
				candidates.append_array(season_fav)
			else:
				var bucket := step % 3
				if bucket == 1:
					candidates.append_array(season_fav)
				elif bucket == 2:
					candidates.append_array(jump_pool if season_id in ["cielo", "summer", "espacio"] else trap_pool)
					candidates.append_array(season_fav)
				else:
					candidates.append_array(tech_pool)
					candidates.append_array(season_fav)

		# Shuffle deterministically using our seeded RNG
		var shuffled: Array[String] = []
		var pool_copy := candidates.duplicate()
		while not pool_copy.is_empty():
			var idx := rng.randi_range(0, pool_copy.size() - 1)
			shuffled.append(pool_copy[idx])
			pool_copy.remove_at(idx)

		var chosen := ""
		for cid in shuffled:
			if cid == last_id:
				continue
			# CRITICAL: NEVER place any spiral (up or down) immediately after a jump or loop/boost!
			if cid in SPIRAL_PIECE_IDS and (is_after_jump or is_after_fast or since_last_turn < 1):
				continue
			# Check heading bounds for 45° diagonal drops & 90° turns
			var turn_delta := 0.0
			if cid == "diag_drop_left":
				turn_delta = -45.0
			elif cid == "diag_drop_right":
				turn_delta = 45.0
			elif cid in left_turns:
				turn_delta = -90.0
			elif cid in right_turns:
				turn_delta = 90.0
			if absf(heading_deg + turn_delta) > 95.0:
				continue
			if (cid == "ramp_up" or cid == "narrow_zigzag_climb" or cid == "steep_climb_narrow" or cid == "parkour_seesaw_climb" or cid == "spiral_climb_right" or cid == "spiral_climb_left") and elevation_level >= 3:
				continue
			if (cid == "ramp_down" or cid == "wall_bounce_drop" or cid == "spiral_drop_right" or cid == "spiral_drop_left" or cid in drop_turns_left or cid in drop_turns_right) and elevation_level <= -2:
				continue
			# Never put narrow L or dangerous drop L immediately after a boost/loop/jump!
			if cid in ["narrow_l_left", "narrow_l_right", "danger_drop_l_left", "danger_drop_l_right"] and (is_after_fast or is_after_jump):
				continue
			if can_place_piece(cid):
				chosen = cid
				break

		if chosen == "" and can_place_piece("straight"):
			chosen = "straight"
		if chosen == "":
			break

		var piece := TrackCatalog.create_piece(chosen)
		piece.placement_transform = current_tip
		piece.transform = current_tip
		_pieces_root.add_child(piece)
		placed_pieces.append(piece)
		current_tip = current_tip * piece.exit_transform

		last_id = chosen
		if chosen == "diag_drop_left":
			heading_deg -= 45.0
			since_last_turn = 0
		elif chosen == "diag_drop_right":
			heading_deg += 45.0
			since_last_turn = 0
		elif chosen in left_turns:
			heading_deg -= 90.0
			since_last_turn = 0
		elif chosen in right_turns:
			heading_deg += 90.0
			since_last_turn = 0
		else:
			since_last_turn += 1

		if chosen == "ramp_up" or chosen == "narrow_zigzag_climb" or chosen == "steep_climb_narrow" or chosen == "parkour_seesaw_climb" or chosen == "spiral_climb_right" or chosen == "spiral_climb_left":
			elevation_level += 1
		elif chosen == "ramp_down" or chosen == "wall_bounce_drop" or chosen == "spiral_drop_right" or chosen == "spiral_drop_left" or chosen in drop_turns_left or chosen in drop_turns_right:
			elevation_level -= 1

	finish_piece = TrackCatalog.create_piece("finish")
	finish_piece.placement_transform = current_tip
	finish_piece.transform = current_tip
	_pieces_root.add_child(finish_piece)

	_rebuild_waypoints()
	track_updated.emit()
	return used_seed


var is_lap_circuit: bool = false


func generate_driving_track(layout: String, length_val: int, seed_val: int, season_id: String) -> int:
	# Modo Carreras: carretera continua sin obstáculos (ver RaceTrackBuilder).
	var rng := RandomNumberGenerator.new()
	var used_seed := seed_val if seed_val != 0 else randi_range(1000, 99999)
	rng.seed = used_seed
	clear_all()
	is_lap_circuit = (layout == "circuit")

	start_piece = TrackCatalog.create_piece("start")
	start_piece.placement_transform = Transform3D.IDENTITY
	start_piece.transform = Transform3D.IDENTITY
	_pieces_root.add_child(start_piece)
	placed_pieces.append(start_piece)

	RaceTrackBuilder.theme = season_id
	_restyle_drive_endpiece(start_piece, 14.0)
	RaceTrackBuilder.add_gantry(start_piece, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -12.0)), "INICIO", 5.0)
	var samples := RaceTrackBuilder.generate_centerline(layout, length_val, rng)
	if RaceTrackBuilder.custom_widths.size() != samples.size():
		RaceTrackBuilder.apply_elevation(samples, rng, 3.2 if length_val >= 24 else 2.2)
	# Sin zonas de escape: la pista es solo la pista y salirse = caerse
	for seg in RaceTrackBuilder.build_segments(samples, is_lap_circuit, null):
		_pieces_root.add_child(seg)
		placed_pieces.append(seg)

	if is_lap_circuit:
		# En circuito se llega a la salida por detrás: quitar el muro trasero de la pieza "start".
		for n in start_piece.get_children():
			if n is Node3D and (n as Node3D).position.distance_to(Vector3(0.0, 0.45, 0.35)) < 0.05:
				n.queue_free()
		# La línea de salida es también la de meta: se cruza una vez por vuelta.
		start_piece.add_trigger_area(Vector3(0.0, 1.6, -11.0), Vector3(9.6, 3.6, 1.2), "finish")
		finish_piece = null
		current_tip = Transform3D.IDENTITY
	else:
		current_tip = RaceTrackBuilder.frame_at(samples, samples.size() - 1)
		finish_piece = TrackCatalog.create_piece("finish")
		finish_piece.placement_transform = current_tip
		finish_piece.transform = current_tip
		_pieces_root.add_child(finish_piece)
		_restyle_drive_endpiece(finish_piece, 12.0)
		RaceTrackBuilder.add_gantry(finish_piece, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -6.0)), "🏁 META", 5.0)
		RaceTrackBuilder.add_checker_line(finish_piece, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -5.0)), RaceTrackBuilder.ENTRY_WIDTH, 3.4)

	_rebuild_waypoints()
	track_updated.emit()
	return used_seed


# Salida y meta de Carrera con la misma carretera elevada (bordillos, viga y pilares)
# en vez de las piezas temáticas del catálogo: así todo encaja. Se conservan los gatillos.
func _restyle_drive_endpiece(piece: TrackPiece, length: float) -> void:
	for child in piece.get_children():
		if child is Area3D:
			continue
		piece.remove_child(child)
		child.queue_free()
	piece._all_meshes.clear()
	piece._all_colliders.clear()
	var pts := PackedVector3Array()
	var z := 0.0
	while z >= -length - 0.01:
		pts.append(piece.placement_transform * Vector3(0.0, 0.0, z))
		z -= RaceTrackBuilder.SAMPLE_STEP
	var saved := RaceTrackBuilder.custom_widths
	RaceTrackBuilder.custom_widths = PackedFloat32Array()
	for seg in RaceTrackBuilder.build_segments(pts, false, null):
		seg.transform = piece.placement_transform.affine_inverse() * seg.placement_transform
		piece.add_child(seg)
	RaceTrackBuilder.custom_widths = saved


static func climb_rng(theme_id: String, seed_val: int = 0) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val if seed_val != 0 else 91300 + abs(theme_id.hash() % 997)
	return rng


func build_extreme_climb(theme_id: String, seed_val: int = 0, pre_route: Dictionary = {}, pre_rng: RandomNumberGenerator = null) -> int:
	# Parkour extremo "Ascenso mortal" (ver ClimbRouteBuilder). Devuelve el número de checkpoints.
	# pre_route/pre_rng: ruta ya generada en otro hilo (pantalla de carga, Parte 46)
	RaceTrackBuilder.theme = ""
	var rng := pre_rng if pre_rng != null else climb_rng(theme_id, seed_val)
	clear_all()
	start_piece = TrackCatalog.create_piece("start")
	start_piece.placement_transform = Transform3D.IDENTITY
	start_piece.transform = Transform3D.IDENTITY
	_pieces_root.add_child(start_piece)
	placed_pieces.append(start_piece)

	var route := pre_route if not pre_route.is_empty() else ClimbRouteBuilder.generate(rng, ClimbRouteBuilder.difficulty_for_theme(theme_id))
	tower_scenery = bool(route.get("tower", false))
	if tower_scenery:
		var decor := ClimbRouteBuilder.build_tower_decor(route, rng)
		var holder := Node3D.new()
		holder.name = "TowerDecorHolder"
		holder.add_child(decor)
		_pieces_root.add_child(holder)
	ClimbRouteBuilder.compute_lift_zones(route)
	if not ClimbRouteBuilder.lift_zones.is_empty():
		var lifts := ClimbRouteBuilder.build_lift_decor()
		lifts.name = "LiftDecor"
		_pieces_root.add_child(lifts)
	# Contenedores que se mueven de lado a lado sobre la ruta
	if not (route.get("movers", []) as Array).is_empty():
		var mv_root := Node3D.new()
		mv_root.name = "MovingContainers"
		_pieces_root.add_child(mv_root)
		for info in route["movers"]:
			if str(info.get("kind", "")) == "pendulo":
				mv_root.add_child(WreckingBall.create(info))
			elif str(info.get("kind", "")) in ["rejilla", "cristal"]:
				mv_root.add_child(FallingGrate.create(info))
			else:
				mv_root.add_child(MovingContainer.create(info))
	# Bucles verticales (pieza 19 del kit) y tubos cerrados (pieza 16)
	for lp in route.get("loops", []):
		var loop := TrackPiece.new()
		loop.piece_id = "climb_loop"
		var lf: Vector3 = lp["fwd"]
		loop.transform = Transform3D(Basis.looking_at(lf, Vector3.UP), lp["pos"])
		loop.placement_transform = loop.transform
		_pieces_root.add_child(loop)
		loop.add_loop_360(ClimbRouteBuilder.LOOP_R, ClimbRouteBuilder.LOOP_W, ClimbRouteBuilder.LOOP_SHIFT, 36)
		# Parte 39 (Edu): bucle "a mano" (más gravedad, se va de lado, angosto)
		loop.set_meta("loop_hard", true)
		loop.set_meta("loop_half_w", ClimbRouteBuilder.LOOP_W * 0.5)
	# Parte 46: paredes a 90° (media vuelta por una pared vertical)
	for wl in route.get("walls", []):
		var wall := TrackPiece.new()
		wall.piece_id = "climb_wall"
		var wf: Vector3 = wl["fwd"]
		wall.transform = Transform3D(Basis.looking_at(wf, Vector3.UP), wl["pos"])
		wall.placement_transform = wall.transform
		_pieces_root.add_child(wall)
		wall.add_wall_ride(float(wl["r"]), float(wl["w"]), float(wl["side"]))
	# Turbos en el piso (antes de paredes y mega saltos)
	for bp in route.get("boosts", []):
		var bpc := TrackPiece.new()
		bpc.piece_id = "climb_boost"
		var bf: Vector3 = bp["fwd"]
		bpc.transform = Transform3D(Basis.looking_at(bf, Vector3.UP), bp["pos"])
		bpc.placement_transform = bpc.transform
		_pieces_root.add_child(bpc)
		bpc.add_boost_pad(Vector3.ZERO, 4.0, 4.0)
	# Tramos congelados (espirales con hielo): zona que resbala
	var rs: PackedVector3Array = route["samples"]
	var rw: PackedFloat32Array = route["widths"]
	for rg in route.get("ice", []):
		var ice_root := Area3D.new()
		ice_root.name = "IceZone"
		ice_root.collision_layer = 8
		ice_root.collision_mask = 2
		ice_root.set_meta("trigger_type", "ice")
		for q in range(int(rg[0]), int(rg[1])):
			var fa := RaceTrackBuilder.frame_at(rs, q)
			var mid := (rs[q] + rs[q + 1]) * 0.5
			var col := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(rw[mini(q, rw.size() - 1)] + 0.6, 2.2, rs[q].distance_to(rs[q + 1]) + 0.4)
			col.shape = box
			col.transform = Transform3D(fa.basis, mid + fa.basis.y * 0.9)
			ice_root.add_child(col)
		_pieces_root.add_child(ice_root)
	climb_top_y = rs[rs.size() - 1].y
	ClimbRouteBuilder.slide_active = true
	for tb in route.get("tubes", []):
		_pieces_root.add_child(ClimbRouteBuilder.build_tube(route["samples"], int(tb[0]), int(tb[1])))
	var cp_total := 0
	for seg in ClimbRouteBuilder.build_pieces(route, theme_id):
		_pieces_root.add_child(seg)
		placed_pieces.append(seg)
		if seg.has_meta("climb_cp"):
			cp_total += 1
			seg.add_checkpoint_beacon(Vector3.ZERO, int(seg.get_meta("climb_cp")), placed_pieces.size() - 1)

	var samples: PackedVector3Array = route["samples"]
	current_tip = RaceTrackBuilder.frame_at(samples, samples.size() - 1)
	finish_piece = TrackCatalog.create_piece("finish")
	finish_piece.placement_transform = current_tip
	finish_piece.transform = current_tip
	_pieces_root.add_child(finish_piece)

	_rebuild_waypoints()
	track_updated.emit()
	return cp_total


func _runoff_material(season_id: String) -> StandardMaterial3D:
	var col := Color("#4d7c3a") # pasto
	match season_id:
		"desierto", "agua":
			col = Color("#d9b26f") # arena
		"hielo", "nieve":
			col = Color("#e2ecf5") # nieve
		"lava":
			col = Color("#3b2a2a") # basalto
		"espacio", "futurista":
			col = Color("#3b3360")
		"forestal":
			col = Color("#5c6b2e")
	return TrackPiece._make_mat(col, 0.95, 0.0)


func can_place_piece(piece_id: String) -> bool:
	var probe := TrackCatalog.create_piece(piece_id)
	var candidate_pts: Array[Vector3] = []
	for lp in probe.local_waypoints:
		candidate_pts.append(current_tip * lp)

	# Also check where the relocated finish gate would land
	var next_tip := current_tip * probe.exit_transform
	candidate_pts.append(next_tip * Vector3(0.0, 0.0, -5.0))
	candidate_pts.append(next_tip * Vector3(0.0, 0.0, -10.5))
	probe.free()

	# Compare against all placed pieces EXCEPT the immediately preceding piece we attach onto
	var existing_pts: Array[Vector3] = []
	var prev_count := maxi(0, placed_pieces.size() - 1)
	for i in range(prev_count):
		for wp in placed_pieces[i].get_world_waypoints():
			existing_pts.append(wp)

	for c_pt in candidate_pts:
		for e_pt in existing_pts:
			var horiz_dist := Vector2(c_pt.x - e_pt.x, c_pt.z - e_pt.z).length()
			if horiz_dist < MIN_CLEARANCE and absf(c_pt.y - e_pt.y) < 6.2:
				return false
	return true


func get_draft_options(count: int = 3) -> Array[Dictionary]:
	var valid_pool: Array[Dictionary] = []
	var invalid_pool: Array[Dictionary] = []

	for info in TrackCatalog.BUILDABLE_PIECES:
		var item := info.duplicate()
		var ok := can_place_piece(item["id"])
		item["valid"] = ok
		if ok:
			valid_pool.append(item)
		else:
			invalid_pool.append(item)

	valid_pool.shuffle()
	invalid_pool.shuffle()

	var result: Array[Dictionary] = []
	for item in valid_pool:
		if result.size() >= count:
			break
		result.append(item)

	# Fallback if almost surrounded
	for item in invalid_pool:
		if result.size() >= count:
			break
		result.append(item)

	return result


func show_ghost(piece_id: String) -> bool:
	clear_ghost()
	var valid := can_place_piece(piece_id)
	ghost_piece = TrackCatalog.create_piece(piece_id)
	ghost_piece.transform = current_tip
	_pieces_root.add_child(ghost_piece)
	ghost_piece.set_ghost_mode(valid)

	# Preview finish gate shifted ahead of the ghost
	if is_instance_valid(finish_piece):
		finish_piece.transform = current_tip * ghost_piece.exit_transform
	return valid


func clear_ghost() -> void:
	if is_instance_valid(ghost_piece):
		ghost_piece.queue_free()
		ghost_piece = null
	if is_instance_valid(finish_piece):
		finish_piece.transform = current_tip


func commit_piece(piece_id: String) -> bool:
	if not can_place_piece(piece_id):
		return false
	clear_ghost()

	var piece := TrackCatalog.create_piece(piece_id)
	piece.placement_transform = current_tip
	piece.transform = current_tip
	_pieces_root.add_child(piece)
	placed_pieces.append(piece)

	# Juicy pop-in animation
	piece.scale = Vector3(0.05, 0.05, 0.05)
	var tw := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_property(piece, "scale", Vector3.ONE, 0.28)

	current_tip = current_tip * piece.exit_transform
	if is_instance_valid(finish_piece):
		finish_piece.placement_transform = current_tip
		finish_piece.transform = current_tip

	_rebuild_waypoints()
	track_updated.emit()
	return true


func get_spawn_transform() -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(0.0, 0.65, -6.5))


func get_spawn_transforms() -> Array[Transform3D]:
	return [
		Transform3D(Basis.IDENTITY, Vector3(-2.4, 0.65, -8.2)),
		Transform3D(Basis.IDENTITY, Vector3(2.4, 0.65, -8.2)),
		Transform3D(Basis.IDENTITY, Vector3(-2.4, 0.65, -4.6)),
		Transform3D(Basis.IDENTITY, Vector3(2.4, 0.65, -4.6)),
		# Jugadores 5 a 8 (salas online de hasta 8)
		Transform3D(Basis.IDENTITY, Vector3(-2.4, 0.65, -1.0)),
		Transform3D(Basis.IDENTITY, Vector3(2.4, 0.65, -1.0)),
		Transform3D(Basis.IDENTITY, Vector3(-2.4, 0.65, -11.8)),
		Transform3D(Basis.IDENTITY, Vector3(2.4, 0.65, -11.8)),
	]


func get_nearest_piece_index_near(world_pos: Vector3, center_idx: int, back: int = 1, ahead: int = 3, max_dist: float = 14.0) -> int:
	# Búsqueda acotada alrededor de la pieza actual (barata para llamar cada frame).
	# Devuelve -1 si ninguna pieza de la ventana está suficientemente cerca.
	if placed_pieces.is_empty():
		return -1
	var lo := clampi(center_idx - back, 0, placed_pieces.size() - 1)
	var hi := clampi(center_idx + ahead, 0, placed_pieces.size() - 1)
	var best_idx := -1
	var best_dist := max_dist * max_dist
	for i in range(lo, hi + 1):
		for wp in placed_pieces[i].get_world_waypoints():
			var d := world_pos.distance_squared_to(wp)
			if d < best_dist:
				best_dist = d
				best_idx = i
	return best_idx


func get_progress_index(world_pos: Vector3, hint_idx: int) -> int:
	# Índice del waypoint global más cercano, buscando primero cerca del último conocido.
	var n := all_world_waypoints.size()
	if n == 0:
		return 0
	var lo := clampi(hint_idx - 6, 0, n - 1)
	var hi := clampi(hint_idx + 24, 0, n - 1)
	var best_idx := hint_idx
	var best_dist := INF
	for i in range(lo, hi + 1):
		var d := world_pos.distance_squared_to(all_world_waypoints[i])
		if d < best_dist:
			best_dist = d
			best_idx = i
	if best_dist > 18.0 * 18.0:
		# Lejos de la ventana (portal, respawn, atajo): búsqueda completa.
		for i in range(n):
			var d := world_pos.distance_squared_to(all_world_waypoints[i])
			if d < best_dist:
				best_dist = d
				best_idx = i
	return clampi(best_idx, 0, n - 1)


func get_progress_ratio_for_index(wp_idx: int) -> float:
	if all_world_waypoints.size() < 2:
		return 0.0
	return clampf(float(wp_idx) / float(all_world_waypoints.size() - 1), 0.0, 1.0)


func get_nearest_piece_index(world_pos: Vector3) -> int:
	if placed_pieces.is_empty():
		return 0
	var best_idx := 0
	var best_dist := INF
	for i in range(placed_pieces.size()):
		var p := placed_pieces[i]
		for wp in p.get_world_waypoints():
			var d := world_pos.distance_squared_to(wp)
			if d < best_dist:
				best_dist = d
				best_idx = i
	return best_idx


func get_piece_respawn_transform(piece_idx: int, lane_x: float = 0.0) -> Transform3D:
	if placed_pieces.is_empty():
		return get_spawn_transform()
	var idx := clampi(maxi(piece_idx, first_intact_piece_idx), 0, placed_pieces.size() - 1)
	if idx == 0:
		return Transform3D(Basis.IDENTITY, Vector3(clampf(lane_x, -2.0, 2.0), 0.75, -6.5))
	while idx > 1 and bool(placed_pieces[idx].get_meta("unsafe_respawn", false)):
		idx -= 1
	var p := placed_pieces[idx]
	# Spawn right at the solid flat entry apron of that piece (never over a jump gap!)
	var local_offset := Transform3D(Basis.IDENTITY, Vector3(clampf(lane_x, -1.6, 1.6), 0.85, -1.5))
	return p.placement_transform * local_offset


func collapse_piece_at(piece_idx: int) -> void:
	if piece_idx < 0 or piece_idx >= placed_pieces.size() - 1:
		return
	if collapsed_pieces.get(piece_idx, false):
		return
	var p := placed_pieces[piece_idx]
	if not is_instance_valid(p):
		return
	collapsed_pieces[piece_idx] = true
	first_intact_piece_idx = maxi(first_intact_piece_idx, mini(piece_idx + 1, placed_pieces.size() - 1))

	# Dramatic warning tremble then drop into the cloud abyss!
	var orig_pos := p.position
	var tw := p.create_tween()
	tw.tween_property(p, "position", orig_pos + Vector3(0.28, -0.1, 0.0), 0.08)
	tw.tween_property(p, "position", orig_pos + Vector3(-0.28, -0.1, 0.0), 0.08)
	tw.tween_property(p, "position", orig_pos + Vector3(0.22, -0.15, 0.0), 0.08)
	tw.tween_property(p, "position", orig_pos + Vector3(0.0, -28.0, 0.0), 0.75).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(p, "rotation:x", deg_to_rad(-28.0), 0.75)
	tw.tween_callback(func():
		if is_instance_valid(p):
			p.visible = false
	)


func get_waypoint_index_for_piece(piece_idx: int) -> int:
	var wp_idx := 0
	var limit := clampi(piece_idx, 0, placed_pieces.size() - 1)
	for i in range(limit):
		wp_idx += placed_pieces[i].local_waypoints.size()
	return wp_idx


func get_build_focus_position() -> Vector3:
	if is_instance_valid(ghost_piece):
		var mid := current_tip * (ghost_piece.exit_transform.origin * 0.55)
		return mid
	return current_tip.origin + (-current_tip.basis.z * 7.0)


func get_track_piece_count() -> int:
	# Exclude start piece
	return maxi(0, placed_pieces.size() - 1)


func get_progress_ratio(world_pos: Vector3) -> float:
	if all_world_waypoints.size() < 2:
		return 0.0
	var best_idx := 0
	var best_dist := INF
	for i in range(all_world_waypoints.size()):
		var d := world_pos.distance_squared_to(all_world_waypoints[i])
		if d < best_dist:
			best_dist = d
			best_idx = i
	return clampf(float(best_idx) / float(all_world_waypoints.size() - 1), 0.0, 1.0)


func get_min_track_y() -> float:
	var min_y := 0.0
	for wp in all_world_waypoints:
		if wp.y < min_y:
			min_y = wp.y
	return min_y


func _rebuild_waypoints() -> void:
	all_world_waypoints.clear()
	all_waypoint_lane_scales.clear()
	all_hop_points.clear()
	extra_clear_points.clear()
	for p in placed_pieces:
		for hp in p.get_meta("hop_points", []):
			all_hop_points.append(hp)
		for bp in p.get_meta("branch_pts", []):
			extra_clear_points.append(bp)
		var scales: Array = p.get_meta("wp_lane_scale", [])
		var wps := p.get_world_waypoints()
		for wi in range(wps.size()):
			all_world_waypoints.append(wps[wi])
			all_waypoint_lane_scales.append(float(scales[wi]) if wi < scales.size() else 1.0)
	if is_instance_valid(finish_piece):
		for wp in finish_piece.get_world_waypoints():
			all_world_waypoints.append(wp)
			all_waypoint_lane_scales.append(1.0)
	if is_lap_circuit and is_instance_valid(start_piece):
		# Circuito: repetir los waypoints de la recta de salida al final para que la IA
		# y el progreso "vean" la línea de meta (z = -11) por delante al cerrar la vuelta.
		for wp in start_piece.get_world_waypoints():
			all_world_waypoints.append(wp)
			all_waypoint_lane_scales.append(1.0)
	refresh_biome_scenery()


func refresh_biome_scenery() -> void:
	_ensure_pieces_root()
	for child in _scenery_root.get_children():
		_scenery_root.remove_child(child)
		child.queue_free()
	if placed_pieces.is_empty():
		return

	var theme_id: String = TrackPiece.current_theme_id
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242 + placed_pieces.size() * 17 + abs(theme_id.hash() % 997)

	# Pick biome-matched floating island + roadside accent prop for all 6 major worlds!
	var island_prop := "canyon_mesa_island"
	var accent_prop := "desert_cactus"
	match theme_id:
		"desierto":
			island_prop = "canyon_mesa_island"
			accent_prop = "desert_cactus"
		"forestal", "hierba", "cielo":
			island_prop = "mountain_peak_island"
			accent_prop = "pine_cluster"
		"hielo", "nieve":
			island_prop = "ice_glacier_island"
			accent_prop = "pine_cluster"
		"lava":
			island_prop = "volcanic_island"
			accent_prop = "crystal_spire"
		"agua":
			island_prop = "aqua_coral_island"
			accent_prop = "crystal_spire"
		"espacio", "futurista":
			island_prop = "space_asteroid_island"
			accent_prop = "crystal_spire"

	if tower_scenery:
		# Torre del parkour: islas alrededor de la torre (nunca entre sus pisos)
		var bmin := Vector3(INF, INF, INF)
		var bmax := Vector3(-INF, -INF, -INF)
		for wp in all_world_waypoints + extra_clear_points:
			bmin = bmin.min(wp)
			bmax = bmax.max(wp)
		var center := (bmin + bmax) * 0.5
		var half := maxf(bmax.x - bmin.x, bmax.z - bmin.z) * 0.5
		# Parte 48d (Edu: "las montañas atravesaron la pista"): Parkour limpio, sin islas
		for k in range(16 if ClimbRouteBuilder.tower_decor_level >= 2 else 0):
			var a := TAU * float(k) / 16.0 + rng.randf_range(-0.15, 0.15)
			var r := half * 1.42 + rng.randf_range(18.0, 40.0)
			var pos := Vector3(center.x + sin(a) * r, lerpf(bmin.y - 8.0, bmax.y + 4.0, rng.randf()), center.z - cos(a) * r)
			var sc := rng.randf_range(1.6, 2.8)
			VisualProps.spawn_glb(_scenery_root, island_prop, pos, Vector3(0.0, rng.randf_range(0.0, 360.0), 0.0), Vector3(sc, sc * rng.randf_range(0.85, 1.3), sc))
		return

	var warn_ids: Array[String] = [
		"sharp_l_left", "sharp_l_right", "narrow_l_left", "narrow_l_right",
		"danger_drop_l_left", "danger_drop_l_right", "calibrated_speed_jump",
		"side_jump_left", "side_jump_right", "wall_bounce_drop",
		"wall_bounce_bank_left", "wall_bounce_bank_right",
		"parkour_suspension_bridge", "parkour_twin_rails",
	]

	for i in range(1, placed_pieces.size()):
		var p: TrackPiece = placed_pieces[i]
		var xf: Transform3D = p.placement_transform
		var right_v: Vector3 = xf.basis.x.normalized()
		var fwd_v: Vector3 = (-xf.basis.z).normalized()
		var base_yaw: float = rad_to_deg(xf.basis.get_euler().y)

		# 1. Triangular yellow ⚠️ Warning Sign outside entry of dangerous turns / jumps / narrow sections!
		if p.piece_id in warn_ids:
			var side_w: float = -1.0 if (i % 2 == 0) else 1.0
			var sign_pos: Vector3 = xf.origin + right_v * (side_w * 5.25) + fwd_v * 1.4
			if _is_clear_of_track(sign_pos, 4.7):
				VisualProps.spawn_glb(_scenery_root, "warning_sign_3d", sign_pos, Vector3(0.0, base_yaw, 0.0), Vector3(0.92, 0.92, 0.92))

		# 2. Floating Canyon Mesa Islands flanking the track at safe abyss distance (open-edge falls preserved!)
		if i % 2 == 0:
			var side_m: float = 1.0 if ((i / 2) % 2 == 0) else -1.0
			var dist_m: float = rng.randf_range(17.5, 29.0)
			var mesa_pos: Vector3 = xf.origin + right_v * (side_m * dist_m) + fwd_v * rng.randf_range(2.0, 10.0) + Vector3(0.0, rng.randf_range(-2.2, 2.8), 0.0)
			if _is_clear_of_track(mesa_pos, 17.0, 45.0):
				var m_scale: float = rng.randf_range(1.15, 1.95)
				VisualProps.spawn_glb(_scenery_root, island_prop, mesa_pos, Vector3(0.0, rng.randf_range(0.0, 360.0), 0.0), Vector3(m_scale, m_scale * rng.randf_range(0.85, 1.25), m_scale))

		# 3. Close-range biome roadside props (Cacti / Pines / Crystals + Boulders) strictly outside road edge!
		if i % 3 != 0:
			for s_dir: float in [-1.0, 1.0]:
				if rng.randf() > 0.62:
					continue
				var edge_dist: float = rng.randf_range(6.4, 8.2)
				var prop_pos: Vector3 = xf.origin + right_v * (s_dir * edge_dist) + fwd_v * rng.randf_range(2.0, 9.0) + Vector3(0.0, -0.55, 0.0)
				if _is_clear_of_track(prop_pos, 5.6):
					var p_sc: float = rng.randf_range(0.85, 1.35)
					VisualProps.spawn_glb(_scenery_root, accent_prop, prop_pos, Vector3(0.0, rng.randf_range(0.0, 360.0), 0.0), Vector3.ONE * p_sc)
					if rng.randf() < 0.55:
						var rock_pos: Vector3 = prop_pos + right_v * (s_dir * 1.3) + fwd_v * 0.9
						VisualProps.spawn_glb(_scenery_root, "boulder_cluster", rock_pos, Vector3(0.0, rng.randf_range(0.0, 360.0), 0.0), Vector3.ONE * rng.randf_range(0.7, 1.2))
	hide_children_touching_track(_scenery_root, 0.0)


# Edu (Carrera en agua): rocas/islas/nubes de adorno atravesaban la carretera.
# Oculta cada hijo de root cuya caja toque el corredor de la pista (ancho + altura del carro).
func hide_children_touching_track(root: Node, margin: float = 2.5) -> int:
	if root == null or all_world_waypoints.size() < 2:
		return 0
	var pts: Array[Vector3] = []
	var tb := AABB(all_world_waypoints[0], Vector3.ZERO)
	for i in range(all_world_waypoints.size() - 1):
		var a: Vector3 = all_world_waypoints[i]
		var b: Vector3 = all_world_waypoints[i + 1]
		var steps := maxi(1, int(ceil(a.distance_to(b) / 2.0)))
		for k in range(steps):
			pts.append(a.lerp(b, float(k) / float(steps)))
		tb = tb.expand(b)
	tb = tb.grow(12.0)
	var hidden := 0
	for child in root.get_children():
		if not (child is Node3D):
			continue
		var box := _geometry_aabb(child as Node3D)
		if box.size == Vector3.ZERO:
			continue
		box = box.grow(margin)
		var touching := false
		if box.intersects(tb):
			for p in pts:
				# corredor: ancho de la carretera (10 m), desde 1,5 m bajo la pista hasta 7 m encima
				if box.intersects(AABB(p + Vector3(-5.0, -1.5, -5.0), Vector3(10.0, 8.5, 10.0))):
					touching = true
					break
		(child as Node3D).visible = not touching
		if touching:
			hidden += 1
	return hidden


static func _geometry_aabb(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	var stack: Array[Node] = [n]
	while not stack.is_empty():
		var c: Node = stack.pop_back()
		stack.append_array(c.get_children())
		if c is GeometryInstance3D:
			var g := c as GeometryInstance3D
			var bb: AABB = g.global_transform * g.get_aabb()
			if first:
				out = bb
				first = false
			else:
				out = out.merge(bb)
	return out


func _is_clear_of_track(world_pos: Vector3, min_horiz_dist: float, max_dy: float = 7.5) -> bool:
	# max_dy: las mesas son muy altas; con pistas que suben y bajan hay que revisar todos los niveles
	var min_sq := min_horiz_dist * min_horiz_dist
	for wp in all_world_waypoints:
		if absf(wp.y - world_pos.y) > max_dy:
			continue
		var dx := wp.x - world_pos.x
		var dz := wp.z - world_pos.z
		if (dx * dx + dz * dz) < min_sq:
			return false
	return true
