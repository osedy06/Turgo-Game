class_name TrackPiece
extends Node3D

const ROAD_THICKNESS := 0.7

static var _cached_asphalt_mat: StandardMaterial3D = null
static var _cached_asphalt_dark_mat: StandardMaterial3D = null
static var _cached_hw_orange_mat: StandardMaterial3D = null
static var _cached_hw_blue_mat: StandardMaterial3D = null
static var _cached_ramp_mat: StandardMaterial3D = null
static var _cached_stripe_mat: StandardMaterial3D = null
static var _cached_curb_a_mat: StandardMaterial3D = null
static var _cached_curb_b_mat: StandardMaterial3D = null
static var _cached_truss_mat: StandardMaterial3D = null
static var _cached_edge_glow_mat: StandardMaterial3D = null
static var current_theme_id: String = "cielo"

var piece_id: String = ""
var display_name: String = ""
var placement_transform: Transform3D = Transform3D.IDENTITY
var exit_transform: Transform3D = Transform3D.IDENTITY
var local_waypoints: Array[Vector3] = []
var is_ghost: bool = false

var _all_meshes: Array[MeshInstance3D] = []
var _all_colliders: Array[CollisionObject3D] = []
var _hazards: Array[HazardMover] = []


static func _make_mat(color: Color, roughness: float = 0.65, metallic: float = 0.05, emission: Color = Color.BLACK, emission_energy: float = 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	if emission_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = emission
		mat.emission_energy_multiplier = emission_energy
	return mat


static func _build_asphalt_material(_tint: Color, rough: float) -> StandardMaterial3D:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.085
	noise.fractal_octaves = 4

	var albedo_tex := NoiseTexture2D.new()
	albedo_tex.width = 256
	albedo_tex.height = 256
	albedo_tex.seamless = true
	albedo_tex.noise = noise
	# Neutral light grain ramp so biome albedo_color shines at 100% true vibrancy (snow stays bright white, grass green, sand gold!)
	var grad := Gradient.new()
	grad.set_color(0, Color(0.80, 0.80, 0.82))
	grad.set_color(1, Color(1.0, 1.0, 1.0))
	albedo_tex.color_ramp = grad

	var bump_tex := NoiseTexture2D.new()
	bump_tex.width = 256
	bump_tex.height = 256
	bump_tex.seamless = true
	bump_tex.as_normal_map = true
	bump_tex.bump_strength = 5.2
	bump_tex.noise = noise

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.WHITE
	mat.albedo_texture = albedo_tex
	mat.normal_enabled = true
	mat.normal_texture = bump_tex
	mat.normal_scale = 0.82
	mat.roughness = rough
	mat.metallic = 0.04
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(0.22, 0.22, 0.22)
	return mat


static func mat_asphalt() -> StandardMaterial3D:
	if _cached_asphalt_mat == null:
		_cached_asphalt_mat = _build_asphalt_material(Color.WHITE, 0.84)
		set_theme_materials(current_theme_id)
	return _cached_asphalt_mat


static func mat_asphalt_dark() -> StandardMaterial3D:
	if _cached_asphalt_dark_mat == null:
		_cached_asphalt_dark_mat = _build_asphalt_material(Color.WHITE, 0.86)
		set_theme_materials(current_theme_id)
	return _cached_asphalt_dark_mat


static func mat_hw_orange() -> StandardMaterial3D:
	if _cached_hw_orange_mat == null:
		_cached_hw_orange_mat = _build_asphalt_material(Color.WHITE, 0.42)
		set_theme_materials(current_theme_id)
	return _cached_hw_orange_mat


static func mat_hw_blue() -> StandardMaterial3D:
	if _cached_hw_blue_mat == null:
		_cached_hw_blue_mat = _build_asphalt_material(Color.WHITE, 0.42)
		set_theme_materials(current_theme_id)
	return _cached_hw_blue_mat


static func mat_truss() -> StandardMaterial3D:
	if _cached_truss_mat == null:
		_cached_truss_mat = _make_mat(Color("#334155"), 0.52, 0.48)
	return _cached_truss_mat


static func mat_edge_glow() -> StandardMaterial3D:
	if _cached_edge_glow_mat == null:
		_cached_edge_glow_mat = _make_mat(Color("#00f5d4"), 0.22, 0.15, Color("#00f5d4"), 2.1)
		set_theme_materials(current_theme_id)
	return _cached_edge_glow_mat


static func set_theme_materials(theme_id: String) -> void:
	current_theme_id = theme_id
	if _cached_asphalt_mat == null:
		_cached_asphalt_mat = _build_asphalt_material(Color.WHITE, 0.84)
	if _cached_asphalt_dark_mat == null:
		_cached_asphalt_dark_mat = _build_asphalt_material(Color.WHITE, 0.86)
	if _cached_hw_orange_mat == null:
		_cached_hw_orange_mat = _build_asphalt_material(Color.WHITE, 0.42)
	if _cached_hw_blue_mat == null:
		_cached_hw_blue_mat = _build_asphalt_material(Color.WHITE, 0.42)
	if _cached_ramp_mat == null:
		_cached_ramp_mat = _make_mat(Color("#fb8500"), 0.45, 0.08)
	if _cached_stripe_mat == null:
		_cached_stripe_mat = _make_mat(Color("#f8fafc"), 0.45, 0.02)
	if _cached_curb_a_mat == null:
		_cached_curb_a_mat = _make_mat(Color("#e63946"), 0.55, 0.05)
	if _cached_curb_b_mat == null:
		_cached_curb_b_mat = _make_mat(Color("#f1f5f9"), 0.55, 0.05)
	if _cached_edge_glow_mat == null:
		_cached_edge_glow_mat = _make_mat(Color("#00f5d4"), 0.22, 0.15, Color("#00f5d4"), 2.1)

	# Full biome surface palette: road, secondary deck, stunt accent A/B, ramps, lane markings & edge stripes!
	var main_col := Color("#e8eef5")
	var dark_col := Color("#cbd5e1")
	var accent_a := Color("#38bdf8")
	var accent_b := Color("#facc15")
	var ramp_col := Color("#fb923c")
	var stripe_col := Color("#ffffff")
	var rough := 0.72
	var metal := 0.06
	var emit_col := Color.BLACK
	var emit_e := 0.0

	match theme_id:
		"nieve":
			# Compacted bright snowfield track (looks like real snow, NOT grey asphalt!)
			main_col = Color("#edf6ff")
			dark_col = Color("#cfe5fc")
			accent_a = Color("#7dd3fc")
			accent_b = Color("#ffffff")
			ramp_col = Color("#38bdf8")
			stripe_col = Color("#93c5fd")
			rough = 0.62
			metal = 0.04
			emit_col = Color("#dbeafe")
			emit_e = 0.14
		"hielo":
			# Crystal translucent glacier ice track!
			main_col = Color("#7ce8ff")
			dark_col = Color("#38bdf8")
			accent_a = Color("#0284c7")
			accent_b = Color("#e0f2fe")
			ramp_col = Color("#22d3ee")
			stripe_col = Color("#ffffff")
			rough = 0.12
			metal = 0.22
			emit_col = Color("#7dd3fc")
			emit_e = 0.26
		"hierba":
			# Lush green meadow & sunlit dirt trail!
			main_col = Color("#58b643")
			dark_col = Color("#3e8f2f")
			accent_a = Color("#84cc16")
			accent_b = Color("#a16207")
			ramp_col = Color("#d97706")
			stripe_col = Color("#fef08a")
			rough = 0.88
			metal = 0.02
		"forestal":
			# Forest dirt path, pine moss & cedar wood ramps!
			main_col = Color("#785c42")
			dark_col = Color("#4d6644")
			accent_a = Color("#92400e")
			accent_b = Color("#3f6212")
			ramp_col = Color("#b45309")
			stripe_col = Color("#fde68a")
			rough = 0.90
			metal = 0.02
		"lava":
			# Volcanic obsidian basalt with glowing molten magma veins!
			main_col = Color("#332224")
			dark_col = Color("#1f1315")
			accent_a = Color("#f97316")
			accent_b = Color("#dc2626")
			ramp_col = Color("#ff5500")
			stripe_col = Color("#fb923c")
			rough = 0.68
			metal = 0.18
			emit_col = Color("#ff4500")
			emit_e = 0.28
		"agua":
			# Shimmering turquoise ocean crystal track!
			main_col = Color("#14b8d4")
			dark_col = Color("#0369a1")
			accent_a = Color("#22d3ee")
			accent_b = Color("#f0fdfa")
			ramp_col = Color("#fb7185")
			stripe_col = Color("#e0f2fe")
			rough = 0.14
			metal = 0.20
			emit_col = Color("#06b6d4")
			emit_e = 0.28
		"futurista":
			# Sleek cyber-circuit dark deck with neon cyan/magenta accents!
			main_col = Color("#1e1b4b")
			dark_col = Color("#0f172a")
			accent_a = Color("#00f5d4")
			accent_b = Color("#ec4899")
			ramp_col = Color("#38bdf8")
			stripe_col = Color("#00f5d4")
			rough = 0.20
			metal = 0.48
			emit_col = Color("#38bdf8")
			emit_e = 0.30
		"desierto":
			# Sun-baked golden canyon sand & sandstone with sculpted tire-rut normal relief!
			main_col = Color("#dda05c")
			dark_col = Color("#b87538")
			accent_a = Color("#ea580c")
			accent_b = Color("#7c2d12")
			ramp_col = Color("#f97316")
			stripe_col = Color("#fef3c7")
			rough = 0.86
			metal = 0.03
		"espacio":
			# Starry cosmic obsidian track with glowing violet nebula!
			main_col = Color("#261a4a")
			dark_col = Color("#140d2b")
			accent_a = Color("#a855f7")
			accent_b = Color("#38bdf8")
			ramp_col = Color("#c084fc")
			stripe_col = Color("#67e8f9")
			rough = 0.24
			metal = 0.38
			emit_col = Color("#a855f7")
			emit_e = 0.32
		_:
			# "cielo": Pearl cloud marble with sky-blue & gold accents!
			main_col = Color("#e8eef6")
			dark_col = Color("#cbd5e1")
			accent_a = Color("#38bdf8")
			accent_b = Color("#f59e0b")
			ramp_col = Color("#f97316")
			stripe_col = Color("#facc15")
			rough = 0.58
			metal = 0.08
			emit_col = Color("#e0f2fe")
			emit_e = 0.08

	_cached_asphalt_mat.albedo_color = main_col
	_cached_asphalt_mat.roughness = rough
	_cached_asphalt_mat.metallic = metal
	_cached_asphalt_mat.normal_scale = 1.28 if theme_id == "desierto" else (1.05 if theme_id in ["nieve", "lava"] else 0.78)
	_cached_asphalt_mat.uv1_scale = Vector3(0.42, 0.22, 0.11) if theme_id == "desierto" else Vector3(0.22, 0.22, 0.22)
	_cached_asphalt_mat.emission_enabled = emit_e > 0.0
	_cached_asphalt_mat.emission = emit_col
	_cached_asphalt_mat.emission_energy_multiplier = emit_e

	_cached_asphalt_dark_mat.albedo_color = dark_col
	_cached_asphalt_dark_mat.roughness = clampf(rough + 0.04, 0.1, 0.95)
	_cached_asphalt_dark_mat.metallic = metal
	_cached_asphalt_dark_mat.normal_scale = 1.28 if theme_id == "desierto" else 0.78
	_cached_asphalt_dark_mat.uv1_scale = Vector3(0.42, 0.22, 0.11) if theme_id == "desierto" else Vector3(0.22, 0.22, 0.22)
	_cached_asphalt_dark_mat.emission_enabled = emit_e > 0.0
	_cached_asphalt_dark_mat.emission = emit_col
	_cached_asphalt_dark_mat.emission_energy_multiplier = emit_e * 0.85

	_cached_hw_orange_mat.albedo_color = accent_a
	_cached_hw_orange_mat.roughness = clampf(rough * 0.8, 0.14, 0.88)
	_cached_hw_orange_mat.metallic = metal
	_cached_hw_orange_mat.emission_enabled = emit_e > 0.0
	_cached_hw_orange_mat.emission = accent_a
	_cached_hw_orange_mat.emission_energy_multiplier = maxf(0.10, emit_e * 0.8)

	_cached_hw_blue_mat.albedo_color = accent_b
	_cached_hw_blue_mat.roughness = clampf(rough * 0.8, 0.14, 0.88)
	_cached_hw_blue_mat.metallic = metal
	_cached_hw_blue_mat.emission_enabled = emit_e > 0.0
	_cached_hw_blue_mat.emission = accent_b
	_cached_hw_blue_mat.emission_energy_multiplier = maxf(0.10, emit_e * 0.8)

	_cached_ramp_mat.albedo_color = ramp_col
	_cached_ramp_mat.roughness = clampf(rough * 0.85, 0.18, 0.85)
	_cached_ramp_mat.emission_enabled = emit_e > 0.0
	_cached_ramp_mat.emission = ramp_col
	_cached_ramp_mat.emission_energy_multiplier = emit_e * 0.7

	_cached_stripe_mat.albedo_color = stripe_col
	_cached_stripe_mat.emission_enabled = (theme_id in ["futurista", "espacio", "lava", "agua"])
	_cached_stripe_mat.emission = stripe_col
	_cached_stripe_mat.emission_energy_multiplier = 1.2 if _cached_stripe_mat.emission_enabled else 0.0

	_cached_curb_a_mat.albedo_color = accent_a
	_cached_curb_b_mat.albedo_color = accent_b

	# Flush neon edge ribbon color per biome (vivid cyan in Desert/Futuristic/Water so road pops against sunset!)
	var edge_col := Color("#00f5d4")
	match theme_id:
		"desierto", "futurista", "agua":
			edge_col = Color("#00f5d4")
		"nieve", "hielo":
			edge_col = Color("#7dd3fc")
		"lava":
			edge_col = Color("#ff5500")
		"hierba", "forestal":
			edge_col = Color("#4ade80")
		"espacio":
			edge_col = Color("#d946ef")
		_:
			edge_col = Color("#facc15")
	_cached_edge_glow_mat.albedo_color = edge_col
	_cached_edge_glow_mat.emission_enabled = true
	_cached_edge_glow_mat.emission = edge_col
	_cached_edge_glow_mat.emission_energy_multiplier = 2.2


static func mat_curb_red() -> StandardMaterial3D:
	if _cached_curb_a_mat == null:
		set_theme_materials(current_theme_id)
	return _cached_curb_a_mat


static func mat_curb_white() -> StandardMaterial3D:
	if _cached_curb_b_mat == null:
		set_theme_materials(current_theme_id)
	return _cached_curb_b_mat


static func mat_stripe() -> StandardMaterial3D:
	if _cached_stripe_mat == null:
		set_theme_materials(current_theme_id)
	return _cached_stripe_mat


static func mat_boost() -> StandardMaterial3D:
	return _make_mat(Color("#00f5d4"), 0.25, 0.1, Color("#00f5d4"), 1.6)


static func mat_hazard_yellow() -> StandardMaterial3D:
	return _make_mat(Color("#ffb703"), 0.4, 0.1, Color("#ffb703"), 0.2)


static func mat_hazard_dark() -> StandardMaterial3D:
	return _make_mat(Color("#1e222b"), 0.5, 0.2)


static func mat_ice() -> StandardMaterial3D:
	return _make_mat(Color("#7bdff2"), 0.12, 0.15, Color("#90e0ef"), 0.25)


static func mat_ramp() -> StandardMaterial3D:
	if _cached_ramp_mat == null:
		set_theme_materials(current_theme_id)
	return _cached_ramp_mat


static func mat_start_green() -> StandardMaterial3D:
	return _make_mat(Color("#2ec4b6"), 0.45, 0.08, Color("#2ec4b6"), 0.35)


static func mat_finish_gold() -> StandardMaterial3D:
	return _make_mat(Color("#ffd166"), 0.35, 0.25, Color("#ffd166"), 0.65)


static func mat_underbelly() -> StandardMaterial3D:
	return _make_mat(Color("#475569"), 0.78, 0.08)


func add_box(pos: Vector3, size: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, with_collision: bool = true, layer: int = 1) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mi)
	_all_meshes.append(mi)

	if with_collision:
		var body := StaticBody3D.new()
		body.collision_layer = layer
		body.collision_mask = 0
		body.position = pos
		body.rotation_degrees = rot_deg
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		col.shape = shape
		body.add_child(col)
		add_child(body)
		_all_colliders.append(body)

	return mi


func add_center_dashes(length: float, z_start: float = -1.2, dash_len: float = 2.0, gap: float = 2.0) -> void:
	var z := z_start
	var stripe_mat := mat_stripe()
	while z - dash_len > -length + 0.6:
		add_box(Vector3(0.0, 0.015, z - dash_len * 0.5), Vector3(0.32, 0.03, dash_len), stripe_mat, Vector3.ZERO, false)
		z -= (dash_len + gap)


func add_straight_curbs(length: float, width: float, z_from: float = 0.0, z_to: float = -16.0, left_side: bool = true, right_side: bool = true, guardrail_height: float = 0.24) -> void:
	var seg_len := 2.0
	var count := maxi(1, int(round(absf(z_to - z_from) / seg_len)))
	var step := (z_to - z_from) / float(count)
	var red_mat := mat_curb_red()
	var white_mat := mat_curb_white()
	var glow_mat := mat_edge_glow()
	var half_w := width * 0.5

	for i in range(count):
		var zc := z_from + step * (float(i) + 0.5)
		var cmat := red_mat if (i % 2 == 0) else white_mat
		if left_side:
			# Open-edge sky track (no guardrails!): flush neon rim + painted shoulder (100% open for falls!)
			add_box(Vector3(-half_w + 0.14, 0.022, zc), Vector3(0.24, 0.044, absf(step) - 0.02), glow_mat, Vector3.ZERO, false)
			add_box(Vector3(-half_w + 0.42, 0.012, zc), Vector3(0.18, 0.024, absf(step) - 0.02), cmat, Vector3.ZERO, false)
		if right_side:
			add_box(Vector3(half_w - 0.14, 0.022, zc), Vector3(0.24, 0.044, absf(step) - 0.02), glow_mat, Vector3.ZERO, false)
			add_box(Vector3(half_w - 0.42, 0.012, zc), Vector3(0.18, 0.024, absf(step) - 0.02), cmat, Vector3.ZERO, false)


func add_side_rails(_width: float, _z_from: float, _z_to: float, _rail_color: Color, _glow_energy: float = 0.65) -> void:
	# Guardrails intentionally removed for thrilling open-edge racing & fall danger!
	pass


func add_boost_pad(pos: Vector3, width: float = 4.2, length: float = 3.2) -> void:
	var flow_mat := VisualProps.make_boost_flow_material(Color("#00f5d4"), Color("#0a1628"))
	var pad := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(width, length)
	pad.mesh = pm
	pad.position = pos + Vector3(0.0, 0.035, 0.0)
	pad.material_override = flow_mat
	pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pad)
	_all_meshes.append(pad)

	var edge_mat := mat_boost()
	add_box(pos + Vector3(-width * 0.5, 0.04, 0.0), Vector3(0.18, 0.06, length), edge_mat, Vector3.ZERO, false)
	add_box(pos + Vector3(width * 0.5, 0.04, 0.0), Vector3(0.18, 0.06, length), edge_mat, Vector3.ZERO, false)
	add_trigger_area(pos + Vector3(0.0, 0.6, 0.0), Vector3(width, 1.4, length), "boost")


func add_trigger_area(pos: Vector3, size: Vector3, trigger_type: String) -> Area3D:
	var area := Area3D.new()
	area.position = pos
	area.collision_layer = 8 # Layer 4: Triggers
	area.collision_mask = 2  # Layer 2: Cars
	area.set_meta("trigger_type", trigger_type)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	area.add_child(col)
	add_child(area)
	_all_colliders.append(area)
	return area


func add_curved_turn(radius: float, width: float, turn_right: bool, segments: int = 10) -> void:
	var half_w := width * 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	_all_colliders.append(body)

	var red_mat := mat_curb_red()
	var white_mat := mat_curb_white()
	var stripe_mat := mat_stripe()

	for i in range(segments):
		var a0 := (float(i) / float(segments)) * (PI * 0.5)
		var a1 := (float(i + 1) / float(segments)) * (PI * 0.5)
		var am := (a0 + a1) * 0.5

		var p0_l := _arc_point(radius, a0, -half_w, turn_right)
		var p0_r := _arc_point(radius, a0, half_w, turn_right)
		var p1_l := _arc_point(radius, a1, -half_w, turn_right)
		var p1_r := _arc_point(radius, a1, half_w, turn_right)

		var b0_l := p0_l + Vector3(0.0, -ROAD_THICKNESS, 0.0)
		var b0_r := p0_r + Vector3(0.0, -ROAD_THICKNESS, 0.0)
		var b1_l := p1_l + Vector3(0.0, -ROAD_THICKNESS, 0.0)
		var b1_r := p1_r + Vector3(0.0, -ROAD_THICKNESS, 0.0)

		# Top & bottom faces
		_add_quad_cw(st, p0_l, p1_l, p1_r, p0_r, Vector3.UP)
		_add_quad_cw(st, b0_r, b1_r, b1_l, b0_l, Vector3.DOWN)
		# Left & right skirt faces
		var left_n := (p0_l - p0_r).normalized()
		var right_n := -left_n
		_add_quad_cw(st, b0_l, b1_l, p1_l, p0_l, left_n)
		_add_quad_cw(st, p0_r, p1_r, b1_r, b0_r, right_n)
		if i == 0:
			_add_quad_cw(st, b0_l, p0_l, p0_r, b0_r, Vector3.BACK)
		if i == segments - 1:
			var end_n := Vector3.RIGHT if turn_right else Vector3.LEFT
			_add_quad_cw(st, p1_l, b1_l, b1_r, p1_r, end_n)

		# Center dash every other segment
		var cm := _arc_point(radius, am, 0.0, turn_right)
		var yaw := -am if turn_right else am
		if i % 2 == 0:
			var seg_arc := radius * (a1 - a0)
			add_box(cm + Vector3(0.0, 0.015, 0.0), Vector3(0.32, 0.03, seg_arc * 0.72), stripe_mat, Vector3(0.0, rad_to_deg(yaw), 0.0), false)

		# Open-edge turn: flush neon rim on outer edge + biome stripe on inner edge (ZERO guardrails!)
		var outer_lat := -half_w + 0.16 if turn_right else half_w - 0.16
		var inner_lat := half_w - 0.16 if turn_right else -half_w + 0.16
		var curb_mat := mat_edge_glow()
		var inner_mat := red_mat if (i % 2 == 0) else white_mat
		var outer_pos := _arc_point(radius, am, outer_lat, turn_right)
		var inner_pos := _arc_point(radius, am, inner_lat, turn_right)
		var outer_arc := (radius + half_w - 0.16) * (a1 - a0)
		var inner_arc := maxf(0.4, (radius - half_w + 0.16) * (a1 - a0))
		add_box(outer_pos + Vector3(0.0, 0.022, 0.0), Vector3(0.24, 0.044, outer_arc + 0.04), curb_mat, Vector3(0.0, rad_to_deg(yaw), 0.0), false)
		add_box(inner_pos + Vector3(0.0, 0.018, 0.0), Vector3(0.22, 0.036, inner_arc + 0.04), inner_mat, Vector3(0.0, rad_to_deg(yaw), 0.0), false)

		# Glowing chevron turn signs on outer bend at segments 2, 5, 8 (always pointing along curve!)
		if i == 2 or i == 5 or i == 8:
			var sign_lat := -half_w - 0.85 if turn_right else half_w + 0.85
			var sign_pos := _arc_point(radius, am, sign_lat, turn_right)
			var face_yaw := rad_to_deg(yaw) - 90.0
			VisualProps.add_turn_sign(self, sign_pos, face_yaw, Color("#ff6b00") if turn_right else Color("#ffd166"), self)

	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat_asphalt()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mi)
	_all_meshes.append(mi)

	# Single continuous trimesh collider across the entire turn (zero internal wedge seams!)
	var tri_col := CollisionShape3D.new()
	tri_col.shape = mi.mesh.create_trimesh_shape()
	body.add_child(tri_col)

	# Waypoints along the centerline
	for i in range(1, segments + 1):
		var a := (float(i) / float(segments)) * (PI * 0.5)
		local_waypoints.append(_arc_point(radius, a, 0.0, turn_right))

	if turn_right:
		exit_transform = Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(radius, 0.0, -radius))
	else:
		exit_transform = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-radius, 0.0, -radius))


func add_wedge_ramp(z_start: float, z_end: float, y_start: float, y_end: float, width: float, mat: Material) -> void:
	# Builds a smooth solid ramp wedge from (z_start, y_start) to (z_end, y_end) with flat bottom at -ROAD_THICKNESS
	var hw := width * 0.5
	var y_bot := minf(y_start, y_end) - ROAD_THICKNESS

	var p0_l := Vector3(-hw, y_start, z_start)
	var p0_r := Vector3(hw, y_start, z_start)
	var p1_l := Vector3(-hw, y_end, z_end)
	var p1_r := Vector3(hw, y_end, z_end)

	var b0_l := Vector3(-hw, y_bot, z_start)
	var b0_r := Vector3(hw, y_bot, z_start)
	var b1_l := Vector3(-hw, y_bot, z_end)
	var b1_r := Vector3(hw, y_bot, z_end)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var slope_vec := (p1_l - p0_l).normalized()
	var top_n := slope_vec.cross(Vector3.RIGHT).normalized()
	if top_n.y < 0.0:
		top_n = -top_n

	_add_quad_cw(st, p0_l, p1_l, p1_r, p0_r, top_n)
	_add_quad_cw(st, b0_r, b1_r, b1_l, b0_l, Vector3.DOWN)
	_add_quad_cw(st, b0_l, b1_l, p1_l, p0_l, Vector3.LEFT)
	_add_quad_cw(st, p0_r, p1_r, b1_r, b0_r, Vector3.RIGHT)
	_add_quad_cw(st, b0_l, p0_l, p0_r, b0_r, Vector3.BACK)
	_add_quad_cw(st, p1_l, b1_l, b1_r, p1_r, Vector3.FORWARD)

	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mi)
	_all_meshes.append(mi)

	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	var convex := ConvexPolygonShape3D.new()
	convex.points = PackedVector3Array([p0_l, p0_r, p1_l, p1_r, b0_l, b0_r, b1_l, b1_r])
	col.shape = convex
	body.add_child(col)
	add_child(body)
	_all_colliders.append(body)


func add_truss_tower(top_center: Vector3, height: float, span_x: float = 1.6, accent_col: Color = Color("#1d4ed8")) -> void:
	# Hot Wheels style steel truss support pillar underneath elevated tracks, loops & spirals
	if height <= 0.6:
		return
	var leg_mat := _make_mat(accent_col, 0.42, 0.25)
	var steel_mat := mat_truss()
	var hx := span_x * 0.5
	var hz := 0.55
	var mid_y := top_center.y - height * 0.5

	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			add_box(Vector3(top_center.x + sx * hx, mid_y, top_center.z + sz * hz), Vector3(0.26, height, 0.26), leg_mat, Vector3.ZERO, false)

	# Top cap beam + base feet
	add_box(Vector3(top_center.x, top_center.y - 0.18, top_center.z), Vector3(span_x + 0.5, 0.36, 1.45), steel_mat, Vector3.ZERO, false)
	add_box(Vector3(top_center.x, top_center.y - height + 0.16, top_center.z), Vector3(span_x + 0.7, 0.32, 1.65), steel_mat, Vector3.ZERO, false)

	# Cross braces every ~2.6m
	var rungs := maxi(1, int(floor(height / 2.6)))
	for r in range(1, rungs + 1):
		var ry := top_center.y - (float(r) / float(rungs + 1)) * height
		add_box(Vector3(top_center.x, ry, top_center.z - hz), Vector3(span_x, 0.16, 0.16), steel_mat, Vector3.ZERO, false)
		add_box(Vector3(top_center.x, ry, top_center.z + hz), Vector3(span_x, 0.16, 0.16), steel_mat, Vector3.ZERO, false)


func add_slope_section(length: float, delta_y: float, width: float, accent_col: Color = Color("#f97316")) -> void:
	# Smooth climb (subida) or descent (bajada) with flat entry/exit transition aprons
	var apron := 2.6
	var z_mid0 := -apron
	var z_mid1 := -(length - apron)
	var hw := width * 0.5
	var slope_len := absf(z_mid1 - z_mid0)
	var pitch_deg := rad_to_deg(atan2(delta_y, slope_len))
	var hyp := sqrt(slope_len * slope_len + delta_y * delta_y)

	# Flat entry apron
	add_box(Vector3(0.0, -ROAD_THICKNESS * 0.5, -apron * 0.5), Vector3(width, ROAD_THICKNESS, apron), mat_asphalt())
	add_side_rails(width, 0.0, z_mid0, accent_col, 0.9)

	# Sloped Hot-Wheels style ramp surface
	add_wedge_ramp(z_mid0, z_mid1, 0.0, delta_y, width, mat_asphalt())

	# Open-edge slope (no side guardrails!): center dashes only
	var segs := 6
	for i in range(segs):
		var t0 := float(i) / float(segs)
		var t1 := float(i + 1) / float(segs)
		var tm := (t0 + t1) * 0.5
		var zm := lerpf(z_mid0, z_mid1, tm)
		var ym := lerpf(0.0, delta_y, tm)
		var seg_h := hyp / float(segs)
		if i % 2 == 0:
			add_box(Vector3(0.0, ym + 0.03, zm), Vector3(0.32, 0.03, seg_h * 0.65), mat_stripe(), Vector3(pitch_deg, 0.0, 0.0), false)

	# Flat exit apron at y = delta_y (open edges, no walls!)
	add_box(Vector3(0.0, delta_y - ROAD_THICKNESS * 0.5, z_mid1 - apron * 0.5), Vector3(width, ROAD_THICKNESS, apron), mat_asphalt())

	# Support trusses underneath elevated side
	var high_y := maxf(0.0, delta_y)
	if delta_y > 0.5:
		add_truss_tower(Vector3(0.0, delta_y * 0.55 - ROAD_THICKNESS, lerpf(z_mid0, z_mid1, 0.55)), delta_y * 0.55 + 3.2, width * 0.72, Color("#1d4ed8"))
		add_truss_tower(Vector3(0.0, delta_y - ROAD_THICKNESS, z_mid1 - 1.0), delta_y + 3.4, width * 0.72, Color("#1d4ed8"))
	else:
		add_truss_tower(Vector3(0.0, -ROAD_THICKNESS, z_mid0 - 1.5), absf(delta_y) + 2.8, width * 0.72, Color("#1d4ed8"))
		# No auto-boost at bottom of downhill slope so entering a turn after a drop never launches the car off!

	local_waypoints = [
		Vector3(0.0, delta_y * 0.15, -length * 0.22),
		Vector3(0.0, delta_y * 0.5, -length * 0.5),
		Vector3(0.0, delta_y * 0.85, -length * 0.78),
		Vector3(0.0, delta_y, -length),
	]
	exit_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, delta_y, -length))


func add_elevated_curve(radius: float, width: float, angle_rad: float, delta_y: float, turn_right: bool, segments: int = 16, solid_outer_wall: bool = true, hotwheels_style: bool = true) -> void:
	# Versatile curved track builder for Long Sweeping Curves, Tight L-Corners, and Elevated Spirals!
	var half_w := width * 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	_all_colliders.append(body)

	var orange_mat := mat_hw_orange()
	var blue_mat := mat_hw_blue()
	var red_mat := mat_curb_red()
	var white_mat := mat_curb_white()
	var stripe_mat := mat_stripe()

	for i in range(segments):
		var t0 := float(i) / float(segments)
		var t1 := float(i + 1) / float(segments)
		var tm := (t0 + t1) * 0.5
		var a0 := t0 * angle_rad
		var a1 := t1 * angle_rad
		var am := tm * angle_rad
		var y0 := t0 * delta_y
		var y1 := t1 * delta_y
		var ym := tm * delta_y

		var p0_l := _arc_point(radius, a0, -half_w, turn_right) + Vector3(0.0, y0, 0.0)
		var p0_r := _arc_point(radius, a0, half_w, turn_right) + Vector3(0.0, y0, 0.0)
		var p1_l := _arc_point(radius, a1, -half_w, turn_right) + Vector3(0.0, y1, 0.0)
		var p1_r := _arc_point(radius, a1, half_w, turn_right) + Vector3(0.0, y1, 0.0)

		var b0_l := p0_l + Vector3(0.0, -ROAD_THICKNESS, 0.0)
		var b0_r := p0_r + Vector3(0.0, -ROAD_THICKNESS, 0.0)
		var b1_l := p1_l + Vector3(0.0, -ROAD_THICKNESS, 0.0)
		var b1_r := p1_r + Vector3(0.0, -ROAD_THICKNESS, 0.0)

		var seg_fwd := ((p1_l + p1_r) * 0.5 - (p0_l + p0_r) * 0.5).normalized()
		var seg_right := (p0_r - p0_l).normalized()
		var top_n := seg_fwd.cross(seg_right).normalized()
		if top_n.y < 0.0:
			top_n = -top_n

		_add_quad_cw(st, p0_l, p1_l, p1_r, p0_r, top_n)
		_add_quad_cw(st, b0_r, b1_r, b1_l, b0_l, Vector3.DOWN)
		var left_n := (p0_l - p0_r).normalized()
		_add_quad_cw(st, b0_l, b1_l, p1_l, p0_l, left_n)
		_add_quad_cw(st, p0_r, p1_r, b1_r, b0_r, -left_n)

		var cm := _arc_point(radius, am, 0.0, turn_right) + Vector3(0.0, ym, 0.0)
		var yaw := -am if turn_right else am
		var seg_arc := radius * (a1 - a0)
		var pitch_deg := rad_to_deg(atan2(y1 - y0, maxf(0.1, seg_arc)))
		if i % 2 == 0:
			add_box(cm + Vector3(0.0, 0.03, 0.0), Vector3(0.34, 0.04, seg_arc * 0.72), stripe_mat, Vector3(pitch_deg, rad_to_deg(yaw), 0.0), false)

		# Open-edge elevated curve / spiral: flush edge stripes only (ZERO side walls!)
		var outer_lat := -half_w + 0.18 if turn_right else half_w - 0.18
		var inner_lat := half_w - 0.18 if turn_right else -half_w + 0.18
		var outer_pos := _arc_point(radius, am, outer_lat, turn_right) + Vector3(0.0, ym, 0.0)
		var inner_pos := _arc_point(radius, am, inner_lat, turn_right) + Vector3(0.0, ym, 0.0)
		var outer_arc := (radius + half_w - 0.18) * (a1 - a0)
		var inner_arc := maxf(0.4, (radius - half_w + 0.18) * (a1 - a0))

		var outer_mat: Material = mat_edge_glow()
		var inner_mat: Material = (orange_mat if (i % 4 < 2) else blue_mat) if hotwheels_style else (red_mat if (i % 2 == 0) else white_mat)
		add_box(outer_pos + Vector3(0.0, 0.022, 0.0), Vector3(0.24, 0.044, outer_arc + 0.06), outer_mat, Vector3(pitch_deg, rad_to_deg(yaw), 0.0), false)
		add_box(inner_pos + Vector3(0.0, 0.018, 0.0), Vector3(0.22, 0.036, inner_arc + 0.06), inner_mat, Vector3(pitch_deg, rad_to_deg(yaw), 0.0), false)

		# Turn arrow signs on key outer points (pointing along curve: >>> right, <<< left!)
		if i == 2 or i == int(segments * 0.5) or i == segments - 2:
			var sign_lat := -half_w - 1.15 if turn_right else half_w + 1.15
			var sign_pos := _arc_point(radius, am, sign_lat, turn_right) + Vector3(0.0, ym, 0.0)
			var face_yaw := rad_to_deg(yaw) - 90.0
			VisualProps.add_turn_sign(self, sign_pos, face_yaw, Color("#ff6b00") if turn_right else Color("#38bdf8"), self)

		# Support trusses cleanly underneath elevated/descending curves (never poking through road!)
		if absf(delta_y) > 0.5 and (i == int(segments * 0.35) or i == int(segments * 0.72)):
			add_truss_tower(cm + Vector3(0.0, -ROAD_THICKNESS - 0.15, 0.0), maxf(3.2, absf(delta_y) + 2.8), 2.4, Color("#1d4ed8"))

	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat_hw_orange() if (hotwheels_style and absf(delta_y) > 0.5) else mat_asphalt()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mi)
	_all_meshes.append(mi)

	# Single continuous trimesh collider across the entire elevated curve / spiral (zero bounce seams!)
	var tri_col := CollisionShape3D.new()
	tri_col.shape = mi.mesh.create_trimesh_shape()
	body.add_child(tri_col)

	for i in range(1, segments + 1):
		var t := float(i) / float(segments)
		local_waypoints.append(_arc_point(radius, t * angle_rad, 0.0, turn_right) + Vector3(0.0, t * delta_y, 0.0))

	var end_pos := _arc_point(radius, angle_rad, 0.0, turn_right) + Vector3(0.0, delta_y, 0.0)
	var exit_yaw := -angle_rad if turn_right else angle_rad
	exit_transform = Transform3D(Basis(Vector3.UP, exit_yaw), end_pos)


func add_spiral_tower(radius: float = 12.5, width: float = 8.4, delta_y: float = 6.6, turn_right: bool = true, segments: int = 32) -> void:
	# 360-degree Elevated or Descending Spiral Tower (delta_y > 0 climbs, delta_y < 0 drops!)
	# Wide 6.5m entry apron + >=6.6m vertical separation so cars NEVER hit the upper deck on entry!
	var entry_len := 6.5
	var exit_len := 9.5

	# Entry apron (z: 0 -> -entry_len)
	add_box(Vector3(0.0, -ROAD_THICKNESS * 0.5, -entry_len * 0.5), Vector3(TrackCatalog.STANDARD_WIDTH, ROAD_THICKNESS, entry_len), mat_asphalt())
	add_side_rails(TrackCatalog.STANDARD_WIDTH, 0.0, -entry_len, Color("#f97316") if delta_y >= 0.0 else Color("#22d3ee"), 1.0)

	# Spiral child node offset at z = -entry_len
	var spiral_holder := TrackPiece.new()
	spiral_holder.position = Vector3(0.0, 0.0, -entry_len)
	add_child(spiral_holder)
	spiral_holder.add_elevated_curve(radius, width, TAU, delta_y, turn_right, segments, true, true)
	for m in spiral_holder._all_meshes:
		register_mesh(m)
	for c in spiral_holder._all_colliders:
		register_collider(c)

	# Extra steel truss towers placed strictly UNDERNEATH the spiral road (works for BOTH climb and drop!)
	var cx := radius if turn_right else -radius
	var y_90 := delta_y * 0.25 - ROAD_THICKNESS - 0.15
	var y_180 := delta_y * 0.50 - ROAD_THICKNESS - 0.15
	var t_h := maxf(3.6, absf(delta_y) + 2.4)
	add_truss_tower(Vector3(cx, y_90, -entry_len - radius), t_h, 2.6, Color("#1d4ed8"))
	add_truss_tower(Vector3(cx * 2.0, y_180, -entry_len), t_h, 2.6, Color("#1d4ed8"))

	# Exit straight (at y = +delta_y, open edges — no guardrails and no forced boost before next curve!)
	var z_ex0 := -entry_len
	var z_ex1 := -(entry_len + exit_len)
	add_box(Vector3(0.0, delta_y - ROAD_THICKNESS * 0.5, (z_ex0 + z_ex1) * 0.5), Vector3(TrackCatalog.STANDARD_WIDTH, ROAD_THICKNESS, exit_len), mat_asphalt())
	add_straight_curbs(exit_len, TrackCatalog.STANDARD_WIDTH, z_ex0, z_ex1, true, true, 0.24)

	local_waypoints = [Vector3(0.0, 0.0, -3.2), Vector3(0.0, 0.0, -entry_len)]
	for lp in spiral_holder.local_waypoints:
		local_waypoints.append(lp + Vector3(0.0, 0.0, -entry_len))
	local_waypoints.append(Vector3(0.0, delta_y, z_ex0 - 4.8))
	local_waypoints.append(Vector3(0.0, delta_y, z_ex1))
	exit_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, delta_y, z_ex1))


static func eval_loop_360_frame(angle: float, radius: float, z0: float, side_shift: float) -> Dictionary:
	# Smooth cubic S-shift helical 360-degree vertical loop frame!
	var t := clampf(angle / TAU, 0.0, 1.0)
	var sx := side_shift * (3.0 * t * t - 2.0 * t * t * t)
	var dsx_da := (side_shift / TAU) * (6.0 * t - 6.0 * t * t)
	var pos := Vector3(sx, radius * (1.0 - cos(angle)), z0 - radius * sin(angle))
	var tangent := Vector3(dsx_da, radius * sin(angle), -radius * cos(angle)).normalized()
	var up_n := Vector3(0.0, cos(angle), sin(angle)).normalized()
	var right_v := tangent.cross(up_n).normalized()
	up_n = right_v.cross(tangent).normalized()
	return {"pos": pos, "forward": tangent, "up": up_n, "right": right_v}


func add_loop_360(radius: float = 8.4, width: float = 7.4, side_shift: float = 8.8, segments: int = 36) -> void:
	# Iconic Hot Wheels 360° Vertical Loop (inspired by Image 1!)
	var entry_len := 6.5
	var exit_len := 12.0
	var z0 := -entry_len
	var hw := width * 0.5
	var orange_mat := mat_hw_orange()
	var blue_mat := mat_hw_blue()
	var silver_mat := _make_mat(Color("#cbd5e1"), 0.35, 0.6)

	# 1. Open Entry runway (NO automatic boost pad — player controls speed manually into the 360° loop!)
	add_box(Vector3(0.0, -ROAD_THICKNESS * 0.5, -entry_len * 0.5), Vector3(TrackCatalog.STANDARD_WIDTH, ROAD_THICKNESS, entry_len), mat_asphalt())

	# 2. Full 360° Vertical Helical Track Mesh (biome-themed open-edge ring, no side walls!)
	var st_orange := SurfaceTool.new()
	st_orange.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_blue := SurfaceTool.new()
	st_blue.begin(Mesh.PRIMITIVE_TRIANGLES)

	var thick := 0.55

	for i in range(segments):
		var a0 := (float(i) / float(segments)) * TAU
		var a1 := (float(i + 1) / float(segments)) * TAU
		var f0 := eval_loop_360_frame(a0, radius, z0, side_shift)
		var f1 := eval_loop_360_frame(a1, radius, z0, side_shift)

		var p0_l: Vector3 = f0["pos"] - f0["right"] * hw
		var p0_r: Vector3 = f0["pos"] + f0["right"] * hw
		var p1_l: Vector3 = f1["pos"] - f1["right"] * hw
		var p1_r: Vector3 = f1["pos"] + f1["right"] * hw

		var b0_l: Vector3 = p0_l - f0["up"] * thick
		var b0_r: Vector3 = p0_r - f0["up"] * thick
		var b1_l: Vector3 = p1_l - f1["up"] * thick
		var b1_r: Vector3 = p1_r - f1["up"] * thick

		var use_orange := (i < 10) or (i >= 18 and i < 28)
		var st_bed := st_orange if use_orange else st_blue

		var up_m: Vector3 = (f0["up"] + f1["up"]).normalized()
		var right_m: Vector3 = (f0["right"] + f1["right"]).normalized()

		# Road inner surface + outer underside (NO raised walls — stay centered or fall!)
		_add_quad_cw(st_bed, p0_l, p1_l, p1_r, p0_r, up_m)
		_add_quad_cw(st_bed, b0_r, b1_r, b1_l, b0_l, -up_m)
		_add_quad_cw(st_bed, b0_l, b1_l, p1_l, p0_l, -right_m)
		_add_quad_cw(st_bed, p0_r, p1_r, b1_r, b0_r, right_m)

		# Metallic track connector clips at quarter points
		if i == 0 or i == 10 or i == 18 or i == 28:
			var fm := eval_loop_360_frame(a0, radius, z0, side_shift)
			var clip := MeshInstance3D.new()
			var cm := BoxMesh.new()
			cm.size = Vector3(1.5, 0.35, 1.1)
			clip.mesh = cm
			clip.material_override = silver_mat
			var c_basis := Basis(fm["right"], fm["up"], -fm["forward"])
			clip.transform = Transform3D(c_basis, fm["pos"] - fm["up"] * 0.25)
			add_child(clip)
			register_mesh(clip)

	for pair in [[st_orange, mat_asphalt()], [st_blue, orange_mat]]:
		var mi := MeshInstance3D.new()
		mi.mesh = (pair[0] as SurfaceTool).commit()
		mi.material_override = pair[1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(mi)
		register_mesh(mi)

	# 3. Steel Support Truss Towers flanking the 360° Loop
	add_truss_tower(Vector3(-hw - 0.8, radius * 0.92, z0 + radius * 0.92), radius * 0.92 + 1.2, 1.8, Color("#1d4ed8"))
	add_truss_tower(Vector3(side_shift + hw + 0.8, radius * 0.92, z0 - radius * 0.92), radius * 0.92 + 1.2, 1.8, Color("#1d4ed8"))
	# Base anchor beam tying the loop bottom cleanly
	add_box(Vector3(side_shift * 0.5, -ROAD_THICKNESS - 0.25, z0), Vector3(side_shift + width + 2.0, 0.5, 2.6), mat_truss(), Vector3.ZERO, false)

	# 4. Open Exit Straight Runway (NO walls, NO auto-boost!)
	var z_ex0 := z0
	var z_ex1 := z0 - exit_len
	add_box(Vector3(side_shift, -ROAD_THICKNESS * 0.5, (z_ex0 + z_ex1) * 0.5), Vector3(TrackCatalog.STANDARD_WIDTH, ROAD_THICKNESS, exit_len), mat_asphalt())

	# 5. Guided Anti-Gravity Loop Trigger at loop entrance
	var trig := add_trigger_area(Vector3(0.0, 1.3, z0 + 0.4), Vector3(width + 1.4, 2.8, 2.8), "loop_360")
	trig.set_meta("loop_piece", self)
	trig.set_meta("loop_radius", radius)
	trig.set_meta("loop_z0", z0)
	trig.set_meta("loop_shift", side_shift)

	local_waypoints = [
		Vector3(0.0, 0.0, -3.2),
		Vector3(0.0, 0.2, z0),
		Vector3(side_shift * 0.5, radius * 2.0, z0),
		Vector3(side_shift, 0.0, z0 - 4.5),
		Vector3(side_shift, 0.0, z_ex1),
	]
	exit_transform = Transform3D(Basis.IDENTITY, Vector3(side_shift, 0.0, z_ex1))


# ---- Parte 46 (Edu: "una curva que se pase a 90°"): pared vertical en U ----
# Media vuelta de radio r: el piso se va inclinando hasta quedar vertical (90°) y se maneja
# por la pared; al final vuelve a quedar plano. Origen = entrada, mirando a -Z.
# s = posición a lo ancho (centro 0); side = 1 gira a la derecha, -1 a la izquierda.
static func wall_bank(phi: float) -> float:
	var ramp := 0.55
	var t := minf(clampf(phi / ramp, 0.0, 1.0), clampf((PI - phi) / ramp, 0.0, 1.0))
	return deg_to_rad(90.0) * t * t * (3.0 - 2.0 * t)


static func eval_wall_frame(phi: float, r: float, side: float) -> Dictionary:
	var c := Vector3(side * r, 0.0, 0.0)
	var o := Vector3(-side * cos(phi), 0.0, -sin(phi))
	var pos := c + o * r
	var fwd := Vector3(side * sin(phi), 0.0, -cos(phi)).normalized()
	var b := wall_bank(phi)
	var d := (o * cos(b) + Vector3.UP * sin(b)).normalized()
	var up_n := (Vector3.UP * cos(b) - o * sin(b)).normalized()
	return {"pos": pos, "forward": fwd, "up": up_n, "across": d, "bank": b}


func add_wall_ride(r: float, width: float, side: float, segments: int = 48) -> void:
	var hw := width * 0.5
	var thick := 0.45
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stc := SurfaceTool.new()
	stc.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(segments):
		var f0 := eval_wall_frame(PI * float(i) / float(segments), r, side)
		var f1 := eval_wall_frame(PI * float(i + 1) / float(segments), r, side)
		var a0: Vector3 = f0["pos"] - f0["across"] * hw
		var b0: Vector3 = f0["pos"] + f0["across"] * hw
		var a1: Vector3 = f1["pos"] - f1["across"] * hw
		var b1: Vector3 = f1["pos"] + f1["across"] * hw
		var u0: Vector3 = f0["up"]
		var u1: Vector3 = f1["up"]
		var um := (u0 + u1).normalized()
		_add_quad_cw(st, a0, a1, b1, b0, um)
		_add_quad_cw(st, b0 - u0 * thick, b1 - u1 * thick, a1 - u1 * thick, a0 - u0 * thick, -um)
		# Bordillos rojo/blanco en las dos orillas
		var stb := stc
		for e in [[a0, a1, -1.0], [b0, b1, 1.0]]:
			var acr0: Vector3 = f0["across"] * float(e[2])
			var acr1: Vector3 = f1["across"] * float(e[2])
			var p0: Vector3 = e[0]
			var p1: Vector3 = e[1]
			_add_quad_cw(stb, p0, p1, p1 + u1 * 0.18 + acr1 * 0.05, p0 + u0 * 0.18 + acr0 * 0.05, um)
			_add_quad_cw(stb, p0 + u0 * 0.18 + acr0 * 0.05, p1 + u1 * 0.18 + acr1 * 0.05, p1 + acr1 * 0.4 - u1 * thick, p0 + acr0 * 0.4 - u0 * thick, acr0)
		# Costillas de acero por detrás de la pared cada 4 tramos
		if i % 4 == 0:
			var back: Vector3 = f0["pos"] - u0 * (thick + 0.05)
			var col := MeshInstance3D.new()
			var cm := BoxMesh.new()
			cm.size = Vector3(0.35, width + 0.6, 0.35)
			col.mesh = cm
			col.material_override = mat_truss()
			col.transform = Transform3D(Basis(u0.cross(f0["across"]).normalized(), f0["across"], u0), back - u0 * 0.2)
			add_child(col)
			register_mesh(col)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat_asphalt()
	add_child(mi)
	register_mesh(mi)
	var mc := MeshInstance3D.new()
	mc.mesh = stc.commit()
	mc.material_override = mat_hw_orange()
	add_child(mc)
	register_mesh(mc)
	var trig := add_trigger_area(Vector3(0.0, 1.3, 0.6), Vector3(width + 1.0, 2.8, 2.4), "wall_ride")
	trig.set_meta("wall_piece", self)
	trig.set_meta("wall_r", r)
	trig.set_meta("wall_w", width)
	trig.set_meta("wall_side", side)
	exit_transform = Transform3D(Basis(Vector3.UP, PI), Vector3(2.0 * side * r, 0.0, 0.0))


func add_checkpoint_beacon(pos: Vector3, cp_index: int, piece_index: int = -1) -> void:
	# Iconic GTA V glowing yellow/cyan vertical checkpoint cylinder + floating chevron
	var beam := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 2.8
	cyl.bottom_radius = 2.8
	cyl.height = 5.5
	cyl.radial_segments = 24
	beam.mesh = cyl
	beam.position = pos + Vector3(0.0, 2.75, 0.0)
	var bmat := StandardMaterial3D.new()
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.albedo_color = Color(1.0, 0.84, 0.15, 0.24)
	bmat.emission_enabled = true
	bmat.emission = Color("#facc15")
	bmat.emission_energy_multiplier = 1.8
	bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam.material_override = bmat
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beam)
	register_mesh(beam)

	var ring := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 2.55
	tor.outer_radius = 2.95
	tor.rings = 24
	tor.ring_segments = 8
	ring.mesh = tor
	ring.position = pos + Vector3(0.0, 0.18, 0.0)
	ring.material_override = VisualProps.make_emissive_mat(Color("#facc15"), 2.4, 0.2)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	register_mesh(ring)

	var trig := add_trigger_area(pos + Vector3(0.0, 2.8, 0.0), Vector3(19.5, 6.5, 4.2), "checkpoint")
	trig.set_meta("cp_index", cp_index)
	trig.set_meta("cp_piece", self)
	trig.set_meta("cp_piece_idx", piece_index)
	trig.set_meta("cp_local_pos", pos + Vector3(0.0, 0.85, 0.0))
	trig.set_meta("cp_beam", beam)
	trig.set_meta("cp_ring", ring)


func add_shipping_container(pos: Vector3, size: Vector3, color: Color, rot_deg: Vector3 = Vector3.ZERO) -> void:
	# Clean flat-top corrugated shipping container (side trim stripes ONLY — zero top rails or z-fighting!)
	var mat := _make_mat(color, 0.52, 0.18)
	var trim := _make_mat(color.darkened(0.32), 0.45, 0.35)
	add_box(pos, size, mat, rot_deg, true)
	# Side steel trim bands recessed cleanly along the flanks (below driving deck)
	add_box(Vector3(pos.x - size.x * 0.5 - 0.03, pos.y + size.y * 0.34, pos.z), Vector3(0.06, 0.18, size.z * 0.96), trim, rot_deg, false)
	add_box(Vector3(pos.x + size.x * 0.5 + 0.03, pos.y + size.y * 0.34, pos.z), Vector3(0.06, 0.18, size.z * 0.96), trim, rot_deg, false)


func add_stunt_halfpipe(length: float, radius: float = 5.4, segs_u: int = 10, segs_z: int = 10) -> void:
	# Smooth single-trimesh striped U-channel stunt tube (zero convex seams or bounce snags!)
	var st_a := SurfaceTool.new()
	st_a.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_b := SurfaceTool.new()
	st_b.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_col := SurfaceTool.new()
	st_col.begin(Mesh.PRIMITIVE_TRIANGLES)

	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	_all_colliders.append(body)

	var mat_a := _make_mat(Color("#22c55e"), 0.38, 0.08, Color("#16a34a"), 0.12)
	var mat_b := _make_mat(Color("#e2e8f0"), 0.42, 0.05)
	var thick := 0.55
	var max_ang := deg_to_rad(52.0)

	for iz in range(segs_z):
		var z0 := -(float(iz) / float(segs_z)) * length
		var z1 := -(float(iz + 1) / float(segs_z)) * length
		var st_cur := st_a if (iz % 2 == 0) else st_b

		for iu in range(segs_u):
			var a0 := lerpf(-max_ang, max_ang, float(iu) / float(segs_u))
			var a1 := lerpf(-max_ang, max_ang, float(iu + 1) / float(segs_u))

			var p00 := Vector3(sin(a0) * radius, radius * (1.0 - cos(a0)), z0)
			var p10 := Vector3(sin(a1) * radius, radius * (1.0 - cos(a1)), z0)
			var p01 := Vector3(sin(a0) * radius, radius * (1.0 - cos(a0)), z1)
			var p11 := Vector3(sin(a1) * radius, radius * (1.0 - cos(a1)), z1)

			var n0 := Vector3(-sin(a0), cos(a0), 0.0).normalized()
			var n1 := Vector3(-sin(a1), cos(a1), 0.0).normalized()
			var nm := (n0 + n1).normalized()

			var b00 := p00 - n0 * thick
			var b10 := p10 - n1 * thick
			var b01 := p01 - n0 * thick
			var b11 := p11 - n1 * thick

			_add_quad_cw(st_cur, p00, p01, p11, p10, nm)
			_add_quad_cw(st_cur, b10, b11, b01, b00, -nm)
			_add_quad_cw(st_col, p00, p01, p11, p10, nm)

	for pair in [[st_a, mat_a], [st_b, mat_b]]:
		var mi := MeshInstance3D.new()
		mi.mesh = (pair[0] as SurfaceTool).commit()
		mi.material_override = pair[1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(mi)
		register_mesh(mi)

	var col_mesh := st_col.commit()
	var tri_col := CollisionShape3D.new()
	tri_col.shape = col_mesh.create_trimesh_shape()
	body.add_child(tri_col)


func add_twisted_wallride(z_start: float, z_end: float, width: float, max_bank_deg: float = 22.0, segments: int = 18) -> void:
	# Ultra-smooth single-trimesh banked wallride: zero upward launch hump, zero seams, smooth C1 sin^2 twist!
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	_all_colliders.append(body)

	var hw := width * 0.5
	var wall_mat := mat_asphalt_dark()

	for i in range(segments):
		var t0 := float(i) / float(segments)
		var t1 := float(i + 1) / float(segments)
		var z0 := lerpf(z_start, z_end, t0)
		var z1 := lerpf(z_start, z_end, t1)

		# Smooth C1 sin^2 envelope: 0° slope at entry & exit so cars NEVER jump or bounce!
		var s0 := sin(t0 * PI)
		var s1 := sin(t1 * PI)
		var b0 := deg_to_rad(max_bank_deg) * (s0 * s0)
		var b1 := deg_to_rad(max_bank_deg) * (s1 * s1)

		var r0 := Vector3(cos(b0), sin(b0), 0.0)
		var u0 := Vector3(-sin(b0), cos(b0), 0.0)
		var r1 := Vector3(cos(b1), sin(b1), 0.0)
		var u1 := Vector3(-sin(b1), cos(b1), 0.0)

		# Keep centerline strictly at Y = 0.0 so driving straight onto the bank never creates a jump ramp!
		var c0 := Vector3(0.0, 0.0, z0)
		var c1 := Vector3(0.0, 0.0, z1)

		var p0_l := c0 - r0 * hw
		var p0_r := c0 + r0 * hw
		var p1_l := c1 - r1 * hw
		var p1_r := c1 + r1 * hw

		var d0_l := p0_l - u0 * ROAD_THICKNESS
		var d0_r := p0_r - u0 * ROAD_THICKNESS
		var d1_l := p1_l - u1 * ROAD_THICKNESS
		var d1_r := p1_r - u1 * ROAD_THICKNESS

		var um := (u0 + u1).normalized()
		var rm := (r0 + r1).normalized()
		_add_quad_cw(st, p0_l, p1_l, p1_r, p0_r, um)
		_add_quad_cw(st, d0_r, d1_r, d1_l, d0_l, -um)
		_add_quad_cw(st, d0_l, d1_l, p1_l, p0_l, -rm)
		_add_quad_cw(st, p0_r, p1_r, d1_r, d0_r, rm)

	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = wall_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mi)
	register_mesh(mi)

	var tri_col := CollisionShape3D.new()
	tri_col.shape = mi.mesh.create_trimesh_shape()
	body.add_child(tri_col)


func register_hazard(mover: HazardMover) -> void:
	_hazards.append(mover)


func register_mesh(mi: MeshInstance3D) -> void:
	_all_meshes.append(mi)


func register_collider(col_obj: CollisionObject3D) -> void:
	_all_colliders.append(col_obj)


func set_ghost_mode(valid: bool) -> void:
	is_ghost = true
	var ghost_mat := StandardMaterial3D.new()
	ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ghost_mat.albedo_color = Color(0.15, 0.95, 0.65, 0.45) if valid else Color(1.0, 0.22, 0.25, 0.5)
	ghost_mat.emission_enabled = true
	ghost_mat.emission = Color(0.15, 0.95, 0.65) if valid else Color(1.0, 0.2, 0.2)
	ghost_mat.emission_energy_multiplier = 0.9
	ghost_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	for mi in _all_meshes:
		if is_instance_valid(mi):
			mi.material_override = ghost_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	for col_obj in _all_colliders:
		if is_instance_valid(col_obj):
			col_obj.collision_layer = 0
			col_obj.collision_mask = 0

	for h in _hazards:
		if is_instance_valid(h):
			h.active = false


var _wp_cache: Array[Vector3] = []
var _wp_cache_xf: Transform3D = Transform3D()
var _wp_cache_count: int = -1


func get_world_waypoints() -> Array[Vector3]:
	# Cacheado: se recalcula solo si cambia la colocación o la lista de waypoints.
	if _wp_cache_count != local_waypoints.size() or _wp_cache_xf != placement_transform:
		_wp_cache.clear()
		for lp in local_waypoints:
			_wp_cache.append(placement_transform * lp)
		_wp_cache_xf = placement_transform
		_wp_cache_count = local_waypoints.size()
	return _wp_cache


static func _arc_point(radius: float, angle: float, lat: float, turn_right: bool) -> Vector3:
	if turn_right:
		return Vector3(radius - (radius - lat) * cos(angle), 0.0, -(radius - lat) * sin(angle))
	return Vector3(-radius + (radius + lat) * cos(angle), 0.0, -(radius + lat) * sin(angle))


static func _add_quad_cw(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3) -> void:
	st.set_normal(normal)
	st.add_vertex(a)
	st.set_normal(normal)
	st.add_vertex(b)
	st.set_normal(normal)
	st.add_vertex(c)

	st.set_normal(normal)
	st.add_vertex(a)
	st.set_normal(normal)
	st.add_vertex(c)
	st.set_normal(normal)
	st.add_vertex(d)
