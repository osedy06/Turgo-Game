class_name VisualProps
extends RefCounted

static var _boost_shader: Shader = null
static var _prop_cache: Dictionary = {}


static func spawn_glb(parent: Node3D, prop_name: String, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, scale_vec: Vector3 = Vector3.ONE, register_target: TrackPiece = null) -> Node3D:
	var path := "res://assets/props/%s.glb" % prop_name
	if not _prop_cache.has(path):
		if ResourceLoader.exists(path):
			_prop_cache[path] = load(path)
		else:
			_prop_cache[path] = null

	var packed: PackedScene = _prop_cache[path]
	if packed == null:
		return null

	var inst := packed.instantiate() as Node3D
	if inst == null:
		return null
	inst.position = pos
	inst.rotation_degrees = rot_deg
	inst.scale = scale_vec
	parent.add_child(inst)
	if register_target:
		_register_meshes_recursive(inst, register_target)
	return inst


static func _register_meshes_recursive(node: Node, target: TrackPiece) -> void:
	if node is MeshInstance3D:
		target.register_mesh(node as MeshInstance3D)
	for ch in node.get_children():
		_register_meshes_recursive(ch, target)


static func make_emissive_mat(color: Color, energy: float = 1.6, roughness: float = 0.25) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = 0.1
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m


static func make_boost_flow_material(base_col: Color = Color("#00f5d4"), bg_col: Color = Color("#0c1829")) -> ShaderMaterial:
	if _boost_shader == null:
		_boost_shader = Shader.new()
		_boost_shader.code = """
shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_schlick_ggx;

uniform vec4 stripe_color : source_color = vec4(0.0, 0.96, 0.83, 1.0);
uniform vec4 bg_color : source_color = vec4(0.05, 0.09, 0.16, 1.0);
uniform float speed = 3.2;

void fragment() {
	vec2 uv = UV;
	float chev = abs(uv.x - 0.5) * 2.0;
	float wave = fract((uv.y * 3.0) - chev * 0.65 + TIME * speed);
	float band = smoothstep(0.55, 0.62, wave) * (1.0 - smoothstep(0.84, 0.92, wave));
	vec3 col = mix(bg_color.rgb, stripe_color.rgb, band);
	ALBEDO = col;
	EMISSION = stripe_color.rgb * band * 2.2;
	ROUGHNESS = 0.25;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = _boost_shader
	sm.set_shader_parameter("stripe_color", base_col)
	sm.set_shader_parameter("bg_color", bg_col)
	sm.set_shader_parameter("speed", 3.4)
	return sm


static func add_stunt_ring(parent: Node3D, pos: Vector3, radius: float = 4.6, ring_color: Color = Color("#ff6b00"), rot_deg: Vector3 = Vector3.ZERO, register_target: TrackPiece = null) -> Node3D:
	# Iconic Make Way fiery/neon stunt ring floating over jumps!
	var root := Node3D.new()
	root.position = pos
	root.rotation_degrees = rot_deg
	parent.add_child(root)

	var frame_mat := StandardMaterial3D.new()
	frame_mat.albedo_color = Color("#1e293b")
	frame_mat.roughness = 0.35
	frame_mat.metallic = 0.45

	var glow_mat := make_emissive_mat(ring_color, 2.4, 0.2)

	# Outer dark metallic ring
	var outer_mi := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = radius - 0.55
	torus.outer_radius = radius
	torus.rings = 24
	torus.ring_segments = 10
	outer_mi.mesh = torus
	outer_mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	outer_mi.material_override = frame_mat
	outer_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(outer_mi)
	if register_target:
		register_target.register_mesh(outer_mi)

	# Inner glowing neon/fire ring
	var inner_mi := MeshInstance3D.new()
	var inner_torus := TorusMesh.new()
	inner_torus.inner_radius = radius - 0.72
	inner_torus.outer_radius = radius - 0.48
	inner_torus.rings = 24
	inner_torus.ring_segments = 8
	inner_mi.mesh = inner_torus
	inner_mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	inner_mi.material_override = glow_mat
	inner_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(inner_mi)
	if register_target:
		register_target.register_mesh(inner_mi)

	# 4 bright decorative fins around the ring
	for i in range(4):
		var ang := float(i) * (PI * 0.5) + PI * 0.25
		var fin := MeshInstance3D.new()
		var fb := BoxMesh.new()
		fb.size = Vector3(0.45, 1.15, 0.6)
		fin.mesh = fb
		fin.position = Vector3(cos(ang) * radius, sin(ang) * radius, 0.0)
		fin.rotation.z = ang - PI * 0.5
		fin.material_override = glow_mat
		fin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(fin)
		if register_target:
			register_target.register_mesh(fin)

	return root


static func add_canyon_start_arch(parent: Node3D, pos: Vector3, width: float, title_text: String = "START / META", register_target: TrackPiece = null, theme_id: String = "desierto") -> Node3D:
	# Monumental Biome-Themed Start/Finish Arch (Desert Canyon, Mountain, Ice Glacier, Volcanic Magma, Aqua Coral, Space Portal!)
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)

	var col_a := Color("#b86234")
	var col_b := Color("#8f4623")
	var beam_col := Color("#4a2d1b")
	var neon_col := Color("#ff8a3d") if title_text.find("META") >= 0 else Color("#d946ef")
	var emit_rock := Color.BLACK
	var emit_rock_e := 0.0
	var side_prop := "desert_cactus"
	var flag_cols: Array[Color] = [Color("#f97316"), Color("#facc15"), Color("#ec4899"), Color("#38bdf8")]

	match theme_id:
		"forestal", "hierba", "cielo":
			col_a = Color("#64748b")
			col_b = Color("#475569")
			beam_col = Color("#5c381f")
			neon_col = Color("#4ade80") if title_text.find("META") < 0 else Color("#facc15")
			side_prop = "pine_cluster"
			flag_cols = [Color("#22c55e"), Color("#facc15"), Color("#38bdf8"), Color("#f97316")]
		"hielo", "nieve":
			col_a = Color("#7dd3fc")
			col_b = Color("#0284c7")
			beam_col = Color("#1e3a8a")
			neon_col = Color("#e0f2fe") if title_text.find("META") < 0 else Color("#38bdf8")
			emit_rock = Color("#38bdf8")
			emit_rock_e = 0.45
			side_prop = "pine_cluster"
			flag_cols = [Color("#38bdf8"), Color("#e0f2fe"), Color("#818cf8"), Color("#00f5d4")]
		"lava":
			col_a = Color("#292524")
			col_b = Color("#451a1a")
			beam_col = Color("#1c1917")
			neon_col = Color("#ff5500")
			emit_rock = Color("#ff4500")
			emit_rock_e = 0.72
			side_prop = "crystal_spire"
			flag_cols = [Color("#ff4500"), Color("#facc15"), Color("#ef4444"), Color("#fb923c")]
		"agua":
			col_a = Color("#0891b2")
			col_b = Color("#0e7490")
			beam_col = Color("#155e75")
			neon_col = Color("#00f5d4")
			emit_rock = Color("#06b6d4")
			emit_rock_e = 0.42
			side_prop = "crystal_spire"
			flag_cols = [Color("#00f5d4"), Color("#ec4899"), Color("#38bdf8"), Color("#fde047")]
		"espacio", "futurista":
			col_a = Color("#312e81")
			col_b = Color("#1e1b4b")
			beam_col = Color("#0f172a")
			neon_col = Color("#d946ef") if title_text.find("META") < 0 else Color("#00f5d4")
			emit_rock = Color("#8b5cf6")
			emit_rock_e = 0.65
			side_prop = "crystal_spire"
			flag_cols = [Color("#00f5d4"), Color("#d946ef"), Color("#818cf8"), Color("#38bdf8")]

	var rock_a := StandardMaterial3D.new()
	rock_a.albedo_color = col_a
	rock_a.roughness = 0.40 if emit_rock_e > 0.0 else 0.90
	if emit_rock_e > 0.0:
		rock_a.emission_enabled = true
		rock_a.emission = emit_rock
		rock_a.emission_energy_multiplier = emit_rock_e * 0.65
	var rock_b := StandardMaterial3D.new()
	rock_b.albedo_color = col_b
	rock_b.roughness = 0.45 if emit_rock_e > 0.0 else 0.92
	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = beam_col
	wood_mat.roughness = 0.75

	var half_span := width * 0.5 + 1.15
	# Stacked organic biome pillars flanking left & right strictly outside the road!
	for side: float in [-1.0, 1.0]:
		var tiers := [
			[Vector3(side * (half_span + 0.55), 0.75, 0.0), Vector3(2.5, 1.5, 2.3), Vector3(0.0, side * 8.0, 0.0), rock_b],
			[Vector3(side * (half_span + 0.35), 2.15, 0.1), Vector3(2.2, 1.5, 2.0), Vector3(0.0, -side * 6.0, side * 5.0), rock_a],
			[Vector3(side * (half_span + 0.05), 3.55, -0.05), Vector3(2.0, 1.5, 1.9), Vector3(0.0, side * 11.0, side * 12.0), rock_b],
			[Vector3(side * (half_span - 0.55), 4.85, 0.0), Vector3(2.3, 1.4, 1.8), Vector3(0.0, 0.0, side * 22.0), rock_a],
			[Vector3(side * (half_span - 1.55), 5.65, 0.05), Vector3(2.4, 1.3, 1.7), Vector3(0.0, 0.0, side * 12.0), rock_b],
		]
		for td in tiers:
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = td[1]
			mi.mesh = bm
			mi.position = td[0]
			mi.rotation_degrees = td[2]
			mi.material_override = td[3]
			root.add_child(mi)
			if register_target:
				register_target.register_mesh(mi)

		# Biome-matched prop beside each arch pillar outside the track
		var cx := side * (half_span + 2.65)
		spawn_glb(root, side_prop, Vector3(cx, 0.0, 0.45), Vector3(0.0, side * 35.0, 0.0), Vector3(1.1, 1.1, 1.1), register_target)

	# Keystone boulder + lintel sign board
	var keystone := MeshInstance3D.new()
	var kbm := BoxMesh.new()
	kbm.size = Vector3(width * 0.68, 1.35, 1.65)
	keystone.mesh = kbm
	keystone.position = Vector3(0.0, 6.05, 0.0)
	keystone.material_override = rock_a
	root.add_child(keystone)
	if register_target:
		register_target.register_mesh(keystone)

	var board := MeshInstance3D.new()
	var bbm := BoxMesh.new()
	bbm.size = Vector3(width * 0.72, 1.45, 0.26)
	board.mesh = bbm
	board.position = Vector3(0.0, 4.95, 0.78)
	board.material_override = wood_mat
	root.add_child(board)
	if register_target:
		register_target.register_mesh(board)

	# Glowing neon START / META sign (front & rear faces!)
	for face_z: float in [0.95, -0.95]:
		var lbl := Label3D.new()
		lbl.text = title_text
		lbl.font_size = 112
		lbl.pixel_size = 0.009
		lbl.modulate = neon_col
		lbl.outline_modulate = Color("#fff7ed")
		lbl.outline_size = 10
		lbl.shaded = false
		lbl.position = Vector3(0.0, 4.95, face_z)
		if face_z < 0.0:
			lbl.rotation_degrees = Vector3(0.0, 180.0, 0.0)
		root.add_child(lbl)

	# Festive biome pennant flags hanging under the arch
	for i in range(7):
		var t := (float(i) / 6.0) * 2.0 - 1.0
		var fx := t * (width * 0.36)
		var fy := 4.05 - (1.0 - t * t) * 0.38
		var fl := MeshInstance3D.new()
		var fm := PrismMesh.new()
		fm.size = Vector3(0.45, 0.55, 0.06)
		fl.mesh = fm
		fl.position = Vector3(fx, fy, 0.72)
		fl.rotation_degrees = Vector3(0.0, 0.0, 180.0)
		fl.material_override = make_emissive_mat(flag_cols[i % flag_cols.size()], 0.95)
		fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(fl)
		if register_target:
			register_target.register_mesh(fl)

	return root


static func add_turn_sign(parent: Node3D, pos: Vector3, yaw_deg: float, accent: Color = Color("#ffb703"), register_target: TrackPiece = null) -> void:
	var glb := spawn_glb(parent, "neon_arrow_gantry", pos, Vector3(0.0, yaw_deg, 0.0), Vector3(0.82, 0.82, 0.82), register_target)
	if glb != null:
		return
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	parent.add_child(holder)

	var post_mat := StandardMaterial3D.new()
	post_mat.albedo_color = Color("#1e293b")
	var glow_mat := make_emissive_mat(accent, 1.8)

	# Pole
	var pole := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.22, 1.7, 0.22)
	pole.mesh = pm
	pole.position = Vector3(0.0, 0.85, 0.0)
	pole.material_override = post_mat
	holder.add_child(pole)
	if register_target:
		register_target.register_mesh(pole)

	# Bright chevron sign board
	var board := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.5, 0.9, 0.16)
	board.mesh = bm
	board.position = Vector3(0.0, 1.65, 0.0)
	board.material_override = post_mat
	holder.add_child(board)
	if register_target:
		register_target.register_mesh(board)

	var arrow := MeshInstance3D.new()
	var am := BoxMesh.new()
	am.size = Vector3(1.15, 0.45, 0.22)
	arrow.mesh = am
	arrow.position = Vector3(0.0, 1.65, 0.0)
	arrow.material_override = glow_mat
	holder.add_child(arrow)
	if register_target:
		register_target.register_mesh(arrow)


static func add_light_post(parent: Node3D, pos: Vector3, yaw_deg: float, glow_color: Color = Color("#38bdf8"), register_target: TrackPiece = null) -> void:
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	parent.add_child(holder)

	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("#1e293b")
	dark.metallic = 0.4
	var bulb := make_emissive_mat(glow_color, 2.2)

	var mast := MeshInstance3D.new()
	var mm := CylinderMesh.new()
	mm.top_radius = 0.11
	mm.bottom_radius = 0.16
	mm.height = 3.4
	mm.radial_segments = 8
	mast.mesh = mm
	mast.position = Vector3(0.0, 1.7, 0.0)
	mast.material_override = dark
	holder.add_child(mast)
	if register_target:
		register_target.register_mesh(mast)

	var arm := MeshInstance3D.new()
	var am := BoxMesh.new()
	am.size = Vector3(1.2, 0.16, 0.22)
	arm.mesh = am
	arm.position = Vector3(0.55, 3.3, 0.0)
	arm.material_override = dark
	holder.add_child(arm)
	if register_target:
		register_target.register_mesh(arm)

	var lamp := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(0.65, 0.16, 0.34)
	lamp.mesh = lm
	lamp.position = Vector3(0.95, 3.18, 0.0)
	lamp.material_override = bulb
	lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(lamp)
	if register_target:
		register_target.register_mesh(lamp)


static func add_under_thruster(parent: Node3D, pos: Vector3, radius: float = 1.6, glow_color: Color = Color("#38bdf8"), register_target: TrackPiece = null) -> void:
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("#334155")
	dark.metallic = 0.35
	var glow := make_emissive_mat(glow_color, 2.0)

	var body := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius * 0.65
	cyl.height = 1.1
	cyl.radial_segments = 10
	body.mesh = cyl
	body.position = pos
	body.material_override = dark
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(body)
	if register_target:
		register_target.register_mesh(body)

	var core := MeshInstance3D.new()
	var core_cyl := CylinderMesh.new()
	core_cyl.top_radius = radius * 0.52
	core_cyl.bottom_radius = radius * 0.42
	core_cyl.height = 0.35
	core_cyl.radial_segments = 10
	core.mesh = core_cyl
	core.position = pos + Vector3(0.0, -0.58, 0.0)
	core.material_override = glow
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(core)
	if register_target:
		register_target.register_mesh(core)


static func add_traffic_cone(parent: Node3D, pos: Vector3, register_target: TrackPiece = null) -> void:
	var orange := make_emissive_mat(Color("#ff6b00"), 0.35, 0.4)
	var white := StandardMaterial3D.new()
	white.albedo_color = Color("#f8fafc")

	var base := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.65, 0.12, 0.65)
	base.mesh = bm
	base.position = pos + Vector3(0.0, 0.06, 0.0)
	base.material_override = orange
	parent.add_child(base)
	if register_target:
		register_target.register_mesh(base)

	var cone := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.08
	cm.bottom_radius = 0.28
	cm.height = 0.85
	cm.radial_segments = 8
	cone.mesh = cm
	cone.position = pos + Vector3(0.0, 0.5, 0.0)
	cone.material_override = orange
	parent.add_child(cone)
	if register_target:
		register_target.register_mesh(cone)

	var band := MeshInstance3D.new()
	var bcm := CylinderMesh.new()
	bcm.top_radius = 0.18
	bcm.bottom_radius = 0.22
	bcm.height = 0.22
	bcm.radial_segments = 8
	band.mesh = bcm
	band.position = pos + Vector3(0.0, 0.55, 0.0)
	band.material_override = white
	parent.add_child(band)
	if register_target:
		register_target.register_mesh(band)
