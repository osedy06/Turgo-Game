class_name FallingGrate
extends AnimatableBody3D

## Parte 46: rejilla de metal o panel de cristal del Parkour que se cae poco después de
## pisarla y vuelve a su sitio a los pocos segundos.

const RESET_TIME := 4.0

var origin := Transform3D.IDENTITY
var delay := 0.5
var _state := 0 # 0 = quieta, 1 = temblando, 2 = cayendo
var _t := 0.0
var _vy := 0.0
var _col: CollisionShape3D
var _mesh_root: Node3D


static func create(info: Dictionary) -> FallingGrate:
	var g := FallingGrate.new()
	g.collision_layer = 1
	g.collision_mask = 0
	g.sync_to_physics = false
	var fwd: Vector3 = info["fwd"]
	fwd.y = 0.0
	fwd = fwd.normalized()
	var p0: Vector3 = info["pos"]
	var gw: float = info["w"]
	var gl: float = info["len"]
	g.delay = float(info.get("delay", 0.5))
	# La rejilla va del inicio de su tramo (p0) 4 m hacia adelante
	g.origin = Transform3D(Basis.looking_at(fwd, Vector3.UP), p0 + fwd * 2.0)
	g.transform = g.origin
	var style := str(info.get("kind", "rejilla"))
	g._col = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(gw, 0.3, gl)
	g._col.shape = box
	g._col.position = Vector3(0.0, -0.15, 0.0)
	g.add_child(g._col)
	g._mesh_root = Node3D.new()
	g.add_child(g._mesh_root)
	var even := int(info.get("idx", 0)) % 2 == 0
	if style == "cristal":
		var gm := StandardMaterial3D.new()
		gm.albedo_color = Color(0.35, 0.85, 1.0, 0.55) if even else Color(0.95, 0.4, 1.0, 0.55)
		gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gm.emission_enabled = true
		gm.emission = gm.albedo_color * 0.6
		gm.roughness = 0.05
		gm.metallic = 0.3
		g._add_box(Vector3(gw - 0.1, 0.12, gl - 0.1), Vector3(0.0, -0.06, 0.0), gm)
		var em := StandardMaterial3D.new()
		em.albedo_color = Color(0.6, 1.0, 1.0) if even else Color(1.0, 0.6, 1.0)
		em.emission_enabled = true
		em.emission = em.albedo_color * 2.2
		for sx in [-1.0, 1.0]:
			g._add_box(Vector3(0.12, 0.16, gl), Vector3(sx * (gw * 0.5 - 0.06), -0.04, 0.0), em)
		for sz in [-1.0, 1.0]:
			g._add_box(Vector3(gw, 0.16, 0.12), Vector3(0.0, -0.04, sz * (gl * 0.5 - 0.06)), em)
	else:
		var fm := StandardMaterial3D.new()
		fm.albedo_color = Color(0.95, 0.5, 0.08)
		fm.roughness = 0.55
		fm.metallic = 0.4
		var bm := StandardMaterial3D.new()
		bm.albedo_color = Color(0.16, 0.17, 0.19)
		bm.roughness = 0.4
		bm.metallic = 0.8
		for sx in [-1.0, 1.0]:
			g._add_box(Vector3(0.22, 0.3, gl), Vector3(sx * (gw * 0.5 - 0.11), -0.15, 0.0), fm)
		for sz in [-1.0, 1.0]:
			g._add_box(Vector3(gw, 0.3, 0.22), Vector3(0.0, -0.15, sz * (gl * 0.5 - 0.11)), fm)
		var nb := int(gw / 0.32)
		for k in range(nb):
			var x := -gw * 0.5 + 0.22 + (gw - 0.44) * (float(k) + 0.5) / float(nb)
			g._add_box(Vector3(0.06, 0.12, gl - 0.3), Vector3(x, -0.08, 0.0), bm)
		for k in range(4):
			var z := -gl * 0.5 + gl * (float(k) + 0.5) / 4.0
			g._add_box(Vector3(gw - 0.3, 0.1, 0.07), Vector3(0.0, -0.12, z), bm)
	# Sensor encima: al pisarla empieza a temblar
	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = 2
	area.monitorable = false
	var acol := CollisionShape3D.new()
	var abox := BoxShape3D.new()
	abox.size = Vector3(gw, 1.6, gl)
	acol.shape = abox
	acol.position = Vector3(0.0, 0.8, 0.0)
	area.add_child(acol)
	g.add_child(area)
	area.body_entered.connect(g._on_body)
	return g


func _add_box(size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	_mesh_root.add_child(mi)


func _on_body(body: Node3D) -> void:
	if _state == 0 and body is CharacterBody3D:
		_state = 1
		_t = 0.0


func _physics_process(delta: float) -> void:
	if _state == 0:
		return
	_t += delta
	if _state == 1:
		# Tiembla antes de caer
		_mesh_root.position = Vector3(randf_range(-0.04, 0.04), randf_range(-0.03, 0.03), 0.0)
		if _t >= delay:
			_state = 2
			_vy = 0.0
			_col.disabled = true
	elif _state == 2:
		_vy += 30.0 * delta
		var tr := transform
		tr.origin.y -= _vy * delta
		tr.basis = tr.basis.rotated(tr.basis.x.normalized(), 0.6 * delta)
		transform = tr
		if _t >= delay + RESET_TIME:
			_state = 0
			transform = origin
			_mesh_root.position = Vector3.ZERO
			_col.disabled = false
