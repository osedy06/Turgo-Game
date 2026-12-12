class_name ClimbRouteBuilder
extends RefCounted

## Parkour extremo: "Ascenso mortal".
## Una ruta que sube sin parar hacia el cielo, colgada sobre el vacío y sin barandas:
## rampas empinadas, cornisas angostas, vigas de un carro de ancho y saltos al vacío
## con trampolín. Caerse = volver al último checkpoint.
##
## Usa la misma curva suave que el modo Carreras (RaceTrackBuilder) para el trazado en
## planta, y encima le aplica un perfil de altura por secciones.

enum Kind {FLAT, RAMP, LEDGE, BEAM, KICK, GAP, LAND, CHECKPOINT, SUMMIT, PLANK, PGAP, STEPGAP}
# Tramos que no se dibujan (vacío): salto con trampolín, hueco entre tablones y escalón
const NODRAW: Array[int] = [Kind.GAP, Kind.PGAP, Kind.STEPGAP]
const PLANK_DROP := 0.25 # cada tablón empieza un poco más abajo que donde terminó el anterior
const STEP_RISE := 1.25 # escalón: muro que solo se pasa con el mini-salto (Shift/F)

const STEP := RaceTrackBuilder.SAMPLE_STEP # 2 m entre muestras
const SEG_SAMPLES := 8
const START_LEN := 14.0
const ENTRY_WIDTH := 9.2
const KICK_GRADE := 0.344 # tan(19°): por encima de 16° el carro sale disparado al final
const KICK_SAMPLES := 2
const GAP_SAMPLES := 3 # 6 m de vacío
const LAND_DROP := 0.8 # el aterrizaje queda un poco más bajo que la punta del trampolín
const CP_SAMPLES := 6
const END_RESERVE := 14
const CAR_HALF_WIDTH := 0.71
const SUPPORT_BOTTOM_Y := -48.0

static var _mats: Dictionary = {}


static func difficulty_for_theme(theme_id: String) -> int:
	# Cada mundo de la campaña es un poco más mortal que el anterior.
	for i in range(ProgressManager.PARKOUR_CAMPAIGN.size()):
		if str(ProgressManager.PARKOUR_CAMPAIGN[i]["id"]) == theme_id:
			return i
	return 2


static func generate(rng: RandomNumberGenerator, difficulty: int) -> Dictionary:
	# El trazado se arma con tramos rectos y arcos: los saltos, vigas y checkpoints van
	# siempre en recta; las cornisas van en curva (más miedo) y las rampas en cualquiera.
	var d := clampi(difficulty, 0, 5)
	var target := 760.0 + 60.0 * float(d)
	var ramp_grade := 0.13 + 0.018 * float(d)
	var ledge_w := 5.2 - 0.22 * float(d)
	var beam_w := 3.9 - 0.12 * float(d)
	var plank_w := 4.8 - 0.15 * float(d)

	var w := {
		"samples": PackedVector3Array([Vector3(0.0, 0.0, -START_LEN)]),
		"kinds": PackedInt32Array(),
		"widths": PackedFloat32Array(),
		"grades": PackedFloat32Array(),
		"heading": 0.0,
		"hops": [],
	}
	var checkpoints: Array[int] = []
	_straight(w, 8, Kind.FLAT, ENTRY_WIDTH, 0.04)
	var since_cp := 0
	var last_kind := -1
	while (w["samples"] as PackedVector3Array).size() * STEP < target:
		if since_cp >= 3:
			var cp_from: int = (w["kinds"] as PackedInt32Array).size()
			_straight(w, CP_SAMPLES, Kind.CHECKPOINT, 10.5, 0.0)
			checkpoints.append(cp_from + CP_SAMPLES / 2)
			since_cp = 0
			last_kind = Kind.CHECKPOINT
			continue
		var pick := _pick_obstacle(rng, d, last_kind)
		match pick:
			Kind.GAP:
				_straight(w, 4, Kind.FLAT, 7.0, 0.0)
				_straight(w, KICK_SAMPLES, Kind.KICK, 7.0, KICK_GRADE)
				_straight(w, GAP_SAMPLES, Kind.GAP, 0.0, 0.0)
				_straight(w, 8, Kind.LAND, 8.6, 0.0)
			Kind.BEAM:
				_straight(w, rng.randi_range(10, 13), Kind.BEAM, beam_w, 0.03)
			Kind.PLANK:
				# Tablones sueltos con huecos de 2 m: no hay que frenar
				for _pl in range(rng.randi_range(4, 5 + d / 2)):
					_straight(w, 4, Kind.PLANK, plank_w, 0.11)
					_straight(w, 1, Kind.PGAP, 0.0, 0.0)
				_straight(w, 4, Kind.PLANK, plank_w, 0.0)
			Kind.STEPGAP:
				# Escalones: muro de 1.25 m tras un hueco; hay que saltar (Shift/F) a tiempo
				for _st in range(2 if d < 3 else 3):
					_straight(w, 12, Kind.FLAT, 6.6, 0.0)
					_straight(w, 1, Kind.STEPGAP, 0.0, 0.0)
					(w["hops"] as Array).append((w["kinds"] as PackedInt32Array).size())
				_straight(w, 6, Kind.FLAT, 6.6, 0.0)
			Kind.LEDGE:
				_arc(w, rng, rng.randf_range(26.0, 40.0), rng.randf_range(40.0, 75.0), Kind.LEDGE, ledge_w, 0.07)
			Kind.RAMP:
				if rng.randf() < 0.6:
					_arc(w, rng, rng.randf_range(30.0, 55.0), rng.randf_range(30.0, 70.0), Kind.RAMP, 7.2, ramp_grade)
				else:
					_straight(w, rng.randi_range(14, 20), Kind.RAMP, 7.2, ramp_grade)
		# Curva de enlace suave entre obstáculos (para que la ruta serpentee)
		if pick != Kind.LEDGE and rng.randf() < 0.55:
			_arc(w, rng, rng.randf_range(34.0, 60.0), rng.randf_range(20.0, 45.0), Kind.RAMP, 7.6, ramp_grade * 0.6)
		last_kind = pick
		since_cp += 1
	_straight(w, END_RESERVE, Kind.SUMMIT, 10.5, 0.0)

	var samples: PackedVector3Array = w["samples"]
	var kinds: PackedInt32Array = w["kinds"]
	var widths: PackedFloat32Array = w["widths"]
	var grades: PackedFloat32Array = w["grades"]
	# Cada muestra i define el tramo i → i+1; la última muestra hereda el tipo del tramo anterior
	var n := samples.size()
	kinds.append(kinds[kinds.size() - 1])
	widths.append(widths[widths.size() - 1])
	grades.append(0.0)
	# Los últimos metros se angostan al ancho de la meta del catálogo
	for j in range(mini(5, n)):
		widths[n - 1 - j] = lerpf(ENTRY_WIDTH, 10.5, float(j) / 5.0)

	# Perfil de altura
	var kick_top := 0.0
	for k in range(1, n):
		var prev := kinds[k - 1]
		if prev == Kind.GAP:
			samples[k].y = (kick_top - LAND_DROP) if kinds[k] == Kind.LAND else samples[k - 1].y
		elif prev == Kind.PGAP:
			samples[k].y = samples[k - 1].y - PLANK_DROP
		elif prev == Kind.STEPGAP:
			samples[k].y = samples[k - 1].y + STEP_RISE
		else:
			samples[k].y = samples[k - 1].y + grades[k - 1] * STEP
		if kinds[k] == Kind.GAP and prev == Kind.KICK:
			kick_top = samples[k].y
	# El final queda 2 cm por encima de la meta (ver RaceTrackBuilder.apply_elevation)
	for j in range(mini(8, n)):
		samples[n - 1 - j].y += 0.02 * (1.0 - float(j) / 8.0)

	# Suavizar anchos (transiciones de ~4 m) sin tocar los huecos
	var smooth := widths.duplicate()
	for k in range(1, n - 1):
		if kinds[k] in NODRAW:
			continue
		var acc := 0.0
		var cnt := 0
		for o in [-1, 0, 1]:
			if not (kinds[k + o] in NODRAW):
				acc += widths[k + o]
				cnt += 1
		smooth[k] = acc / float(cnt)

	return {"samples": samples, "kinds": kinds, "widths": smooth, "checkpoints": checkpoints, "hops": w["hops"]}


static func _dir(heading_deg: float) -> Vector3:
	return Vector3(sin(deg_to_rad(heading_deg)), 0.0, -cos(deg_to_rad(heading_deg)))


static func _push(w: Dictionary, pos: Vector3, kind: int, width: float, grade: float) -> void:
	# Agrega el tramo que sale de la última muestra y la nueva muestra al final.
	# (los Packed*Array se copian al leerlos del diccionario: hay que volver a guardarlos)
	var ks: PackedInt32Array = w["kinds"]
	ks.append(kind)
	w["kinds"] = ks
	var ws: PackedFloat32Array = w["widths"]
	ws.append(width)
	w["widths"] = ws
	var gs: PackedFloat32Array = w["grades"]
	gs.append(grade)
	w["grades"] = gs
	var ss: PackedVector3Array = w["samples"]
	ss.append(pos)
	w["samples"] = ss


static func _straight(w: Dictionary, count: int, kind: int, width: float, grade: float) -> void:
	for _k in range(count):
		var smp: PackedVector3Array = w["samples"]
		_push(w, smp[smp.size() - 1] + _dir(w["heading"]) * STEP, kind, width, grade)


static func _arc(w: Dictionary, rng: RandomNumberGenerator, radius: float, angle_deg: float, kind: int, width: float, grade: float) -> void:
	# Curva hacia el lado que mantiene el rumbo "hacia el norte" (±75°): la ruta nunca se cruza.
	var h: float = w["heading"]
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	if h > 30.0:
		side = -1.0
	elif h < -30.0:
		side = 1.0
	var max_ang := (75.0 - h) if side > 0.0 else (75.0 + h)
	var ang := minf(angle_deg, maxf(0.0, max_ang))
	var steps := maxi(2, int(deg_to_rad(ang) * radius / STEP))
	var dh := ang / float(steps) * side
	for _k in range(steps):
		var smp: PackedVector3Array = w["samples"]
		w["heading"] = float(w["heading"]) + dh * 0.5
		var pos := smp[smp.size() - 1] + _dir(w["heading"]) * STEP
		w["heading"] = float(w["heading"]) + dh * 0.5
		_push(w, pos, kind, width, grade)


static func _fill(kinds: PackedInt32Array, widths: PackedFloat32Array, grades: PackedFloat32Array, from: int, count: int, kind: int, width: float, grade: float) -> int:
	var to := mini(from + count, kinds.size())
	for k in range(from, to):
		kinds[k] = kind
		widths[k] = width
		grades[k] = grade
	return to


static func _pick_obstacle(rng: RandomNumberGenerator, d: int, last_kind: int) -> int:
	var pool: Array[int] = [Kind.RAMP, Kind.RAMP, Kind.LEDGE, Kind.LEDGE, Kind.BEAM, Kind.GAP, Kind.GAP, Kind.PLANK, Kind.PLANK]
	if d >= 1:
		pool.append(Kind.STEPGAP)
	if d >= 2:
		pool.append(Kind.BEAM)
		pool.append(Kind.GAP)
	if d >= 4:
		pool.append(Kind.LEDGE)
		pool.append(Kind.GAP)
	for _t in range(6):
		var k: int = pool[rng.randi_range(0, pool.size() - 1)]
		if k != last_kind:
			return k
	return Kind.RAMP


static func lane_scale_for_width(w: float) -> float:
	# Cuánto pueden separarse los bots de la línea central sin caerse.
	return clampf(w * 0.5 - CAR_HALF_WIDTH - 0.55, 0.0, 1.0)


static func build_pieces(route: Dictionary, theme_id: String) -> Array[TrackPiece]:
	var samples: PackedVector3Array = route["samples"]
	var kinds: PackedInt32Array = route["kinds"]
	var widths: PackedFloat32Array = route["widths"]
	var checkpoints: Array[int] = route["checkpoints"]
	var n := samples.size()

	# Cortes de segmento: cada 8 muestras y alrededor de cada checkpoint
	var cuts: Array[int] = [0]
	var cp_starts := {}
	for c in checkpoints:
		cp_starts[c - CP_SAMPLES / 2] = c
	var s := 0
	while s < n - 1:
		var e := mini(s + SEG_SAMPLES, n - 1)
		for cs in cp_starts.keys():
			var cs_i: int = cs
			if cs_i > s and cs_i < e:
				e = cs_i
		if cp_starts.has(s):
			e = mini(s + CP_SAMPLES, n - 1)
		cuts.append(e)
		s = e

	var pieces: Array[TrackPiece] = []
	var cp_num := 0
	for ci in range(cuts.size() - 1):
		var a := cuts[ci]
		var b := cuts[ci + 1]
		var p := TrackPiece.new()
		p.piece_id = "climb_route"
		p.display_name = "Ascenso"
		var is_cp := cp_starts.has(a)
		var frame_idx := (a + b) / 2 if is_cp else a
		p.placement_transform = RaceTrackBuilder.frame_at(samples, frame_idx)
		p.transform = p.placement_transform
		_build_piece_mesh(p, samples, kinds, widths, a, b, theme_id, ci)
		var inv := p.placement_transform.affine_inverse()
		var lane_scales: Array[float] = []
		for k in range(a + 2, b + 1, 2):
			p.local_waypoints.append(inv * samples[k])
			lane_scales.append(lane_scale_for_width(widths[k]) if not (kinds[k] in NODRAW) else 0.0)
		if p.local_waypoints.is_empty():
			p.local_waypoints.append(inv * samples[b])
			lane_scales.append(lane_scale_for_width(widths[b]))
		p.set_meta("wp_lane_scale", lane_scales)
		var hop_pts: Array[Vector3] = []
		for h in route.get("hops", []):
			var hi: int = h
			if hi > a and hi <= b:
				hop_pts.append(samples[hi])
				# Cartel "¡SALTA!" sobre el escalón
				var sign := Label3D.new()
				sign.text = "⬆ ¡SALTA! (Shift/F)"
				sign.font_size = 72
				sign.pixel_size = 0.02
				sign.modulate = Color("#facc15")
				sign.outline_size = 16
				sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				sign.position = inv * (samples[hi] + Vector3(0.0, 3.6, 0.0))
				p.add_child(sign)
		p.set_meta("hop_points", hop_pts)
		p.exit_transform = inv * RaceTrackBuilder.frame_at(samples, b)
		pieces.append(p)
		if is_cp:
			cp_num += 1
			p.set_meta("climb_cp", cp_num)
	return pieces


static func _mat(key: String) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m: StandardMaterial3D
	match key:
		"kick":
			m = TrackPiece._make_mat(Color("#f59e0b"), 0.5, 0.1, Color("#f59e0b"), 0.35)
		"pad":
			m = TrackPiece._make_mat(Color("#334155"), 0.8, 0.05)
		"edge_safe":
			m = VisualProps.make_emissive_mat(Color("#22d3ee"), 1.8, 0.3)
		"edge_red":
			m = VisualProps.make_emissive_mat(Color("#ef4444"), 1.6, 0.3)
		"edge_white":
			m = VisualProps.make_emissive_mat(Color("#f8fafc"), 1.0, 0.3)
		"edge_gold":
			m = VisualProps.make_emissive_mat(Color("#facc15"), 2.0, 0.3)
		"support":
			m = TrackPiece._make_mat(Color("#475569"), 0.9, 0.05)
		"side_red":
			m = TrackPiece._make_mat(Color("#dc2626"), 0.45, 0.1)
		"side_white":
			m = TrackPiece._make_mat(Color("#f1f5f9"), 0.45, 0.1)
		"plank":
			m = TrackPiece._make_mat(Color("#b45309"), 0.8, 0.0)
		_:
			m = RaceTrackBuilder.road_material()
	_mats[key] = m
	return m


static func _build_piece_mesh(p: TrackPiece, samples: PackedVector3Array, kinds: PackedInt32Array, widths: PackedFloat32Array, s: int, e: int, _theme_id: String, seg_idx: int) -> void:
	var inv := p.placement_transform.affine_inverse()
	var down := Vector3(0.0, -TrackPiece.ROAD_THICKNESS, 0.0)
	var decks := {} # material key -> SurfaceTool
	var edges := {}
	var any_deck := false

	for i in range(s, e):
		if kinds[i] in NODRAW:
			continue
		var f0 := RaceTrackBuilder.frame_at(samples, i)
		var f1 := RaceTrackBuilder.frame_at(samples, i + 1)
		var w0 := widths[i] * 0.5
		var w1 := widths[i + 1] * 0.5 if not (kinds[i + 1] in NODRAW) else w0
		var c0 := inv * f0.origin
		var c1 := inv * f1.origin
		var lr0 := inv.basis * f0.basis.x
		var lr1 := inv.basis * f1.basis.x
		var l0 := c0 - lr0 * w0
		var l1 := c1 - lr1 * w1
		var rr0 := c0 + lr0 * w0
		var rr1 := c1 + lr1 * w1
		var key := "road"
		if kinds[i] == Kind.KICK:
			key = "kick"
		elif kinds[i] == Kind.CHECKPOINT or kinds[i] == Kind.SUMMIT:
			key = "pad"
		elif kinds[i] == Kind.PLANK:
			key = "plank"
		if not decks.has(key):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			decks[key] = st
		var road: SurfaceTool = decks[key]
		TrackPiece._add_quad_cw(road, l0, l1, rr1, rr0, Vector3.UP)
		TrackPiece._add_quad_cw(road, rr0 + down, rr1 + down, l1 + down, l0 + down, Vector3.DOWN)
		# Costados a franjas rojas y blancas (estilo estadio de acrobacias)
		var skey := "side_red" if (i / 2) % 2 == 0 else "side_white"
		if not decks.has(skey):
			var sst := SurfaceTool.new()
			sst.begin(Mesh.PRIMITIVE_TRIANGLES)
			decks[skey] = sst
		var side: SurfaceTool = decks[skey]
		TrackPiece._add_quad_cw(side, l0 + down, l1 + down, l1, l0, -lr0)
		TrackPiece._add_quad_cw(side, rr0, rr1, rr1 + down, rr0 + down, lr0)
		# Tapa frontal/trasera en los bordes del vacío (el escalón tiene un muro completo)
		if kinds[i + 1] in NODRAW:
			TrackPiece._add_quad_cw(side, rr1, l1, l1 + down, rr1 + down, inv.basis * -f1.basis.z)
		if i > 0 and kinds[i - 1] in NODRAW:
			var riser := down
			if kinds[i - 1] == Kind.STEPGAP:
				riser = Vector3(0.0, -(STEP_RISE + TrackPiece.ROAD_THICKNESS), 0.0)
			TrackPiece._add_quad_cw(side, l0, rr0, rr0 + riser, l0 + riser, inv.basis * f0.basis.z)
		any_deck = true

		# Bordes luminosos: cian = seguro, rojo/blanco = angosto (cornisa/viga), dorado = trampolín
		var ekey := "edge_safe"
		if kinds[i] == Kind.KICK:
			ekey = "edge_gold"
		elif widths[i] < 6.0:
			ekey = "edge_red" if i % 2 == 0 else "edge_white"
		if not edges.has(ekey):
			var est := SurfaceTool.new()
			est.begin(Mesh.PRIMITIVE_TRIANGLES)
			edges[ekey] = est
		var et: SurfaceTool = edges[ekey]
		var ew := 0.24
		var eup := Vector3(0.0, 0.015, 0.0)
		TrackPiece._add_quad_cw(et, l0 + eup, l1 + eup, l1 + lr1 * ew + eup, l0 + lr0 * ew + eup, Vector3.UP)
		TrackPiece._add_quad_cw(et, rr0 - lr0 * ew + eup, rr1 - lr1 * ew + eup, rr1 + eup, rr0 + eup, Vector3.UP)

	if any_deck:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		p.add_child(body)
		p._all_colliders.append(body)
		for key in decks.keys():
			var mi := MeshInstance3D.new()
			mi.mesh = (decks[key] as SurfaceTool).commit()
			mi.material_override = _mat(key)
			p.add_child(mi)
			p._all_meshes.append(mi)
			var col := CollisionShape3D.new()
			col.shape = mi.mesh.create_trimesh_shape()
			body.add_child(col)
		for ekey in edges.keys():
			var emi := MeshInstance3D.new()
			emi.mesh = (edges[ekey] as SurfaceTool).commit()
			emi.material_override = _mat(ekey)
			emi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			p.add_child(emi)
			p._all_meshes.append(emi)

	# Pilar de soporte bajo la ruta (sin colisión): se pierde hacia el vacío
	var mid_i := (s + e) / 2
	if not (kinds[mid_i] in NODRAW) and samples[mid_i].y > 4.0 and seg_idx % 2 == 0:
		var top := samples[mid_i].y - TrackPiece.ROAD_THICKNESS
		var h := top - SUPPORT_BOTTOM_Y
		var pillar := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		var r := clampf(widths[mid_i] * 0.11, 0.45, 1.1)
		cyl.top_radius = r
		cyl.bottom_radius = r * 1.6
		cyl.height = h
		cyl.radial_segments = 10
		cyl.rings = 1
		pillar.mesh = cyl
		pillar.material_override = _mat("side_red" if seg_idx % 4 == 0 else "support")
		pillar.position = inv * Vector3(samples[mid_i].x, top - h * 0.5, samples[mid_i].z)
		p.add_child(pillar)
		p._all_meshes.append(pillar)
