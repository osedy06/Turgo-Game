class_name RaceTrackBuilder
extends RefCounted

## Generador de pistas para el modo Carreras (pura conducción):
## una carretera continua hecha con una curva suave (Catmull-Rom), sin obstáculos,
## con pianos (curbs) en las curvas y zonas de escape a los lados que frenan el carro.
## Puede ser un circuito cerrado con vueltas o un tramo de punto A a punto B.
##
## La carretera se corta en segmentos (TrackPiece) para reutilizar todo lo que ya existe:
## reaparecer en pista, waypoints de la IA, progreso, escenografía.

const SAMPLE_STEP := 2.0 # metros entre muestras de la curva
const SAMPLES_PER_SEGMENT := 8 # 16 m por segmento
const ROAD_WIDTH := 10.0
const ENTRY_WIDTH := 9.2 # ancho de la pieza de salida
const RUNOFF_WIDTH := 3.6
const MIN_TURN_RADIUS := 12.0
const START_LEN := 14.0 # largo de la pieza "start" del catálogo

# Largo aproximado por nivel (corta / media / larga)
const CIRCUIT_RADIUS := {16: 52.0, 24: 70.0, 34: 92.0}
const SPRINT_LENGTH := {16: 420.0, 24: 650.0, 34: 900.0}

static var _road_mat: StandardMaterial3D = null


static func road_material() -> StandardMaterial3D:
	# Asfalto oscuro propio del modo Carreras: contrasta con la nieve, la arena o el pasto
	# en cualquier temporada (el asfalto temático de las otras pistas cambia de color).
	if _road_mat == null:
		_road_mat = TrackPiece._build_asphalt_material(Color.WHITE, 0.82)
		_road_mat.albedo_color = Color("#3d4350")
	return _road_mat


static func generate_centerline(layout: String, length_val: int, rng: RandomNumberGenerator) -> PackedVector3Array:
	# Devuelve los puntos de control (en coordenadas de mundo) de la línea central,
	# empezando en la salida de la pieza "start" (0, 0, -14) mirando hacia -Z.
	if layout == "circuit":
		for attempt in range(10):
			var jitter := lerpf(0.62, 0.16, float(attempt) / 9.0)
			var pts := _circuit_control_points(length_val, rng, jitter)
			var samples := sample_catmull(pts, false)
			if min_turn_radius(samples) >= MIN_TURN_RADIUS:
				return samples
		return sample_catmull(_circuit_control_points(length_val, rng, 0.0), false)
	for attempt in range(10):
		var max_turn := lerpf(80.0, 34.0, float(attempt) / 9.0)
		var pts := _sprint_control_points(length_val, rng, max_turn)
		var samples := sample_catmull(pts, false)
		if min_turn_radius(samples) >= MIN_TURN_RADIUS:
			return samples
	return sample_catmull(_sprint_control_points(length_val, rng, 15.0), false)


static func _circuit_control_points(length_val: int, rng: RandomNumberGenerator, jitter: float) -> PackedVector3Array:
	# Circuito en sentido horario alrededor de un centro a la derecha de la recta de salida.
	# Los puntos van ordenados por ángulo alrededor del centro, así la pista nunca se cruza.
	var r0: float = CIRCUIT_RADIUS.get(length_val, 70.0)
	var straight_len := 24.0
	var center := Vector3(r0, 0.0, -START_LEN * 0.5)
	var a := Vector3(0.0, 0.0, -START_LEN)
	var b := Vector3(0.0, 0.0, -START_LEN - straight_len)
	var e := Vector3(0.0, 0.0, straight_len)
	var f := Vector3.ZERO
	var ang_b := _angle_around(center, b)
	var ang_e := _angle_around(center, e) + TAU
	# Radio que ondula suavemente (varias "olas" alrededor del centro): forma de frijol,
	# horquillas y eses en vez de un óvalo. Se apaga cerca de la recta de salida/meta.
	var n := 28
	var k1 := float(rng.randi_range(2, 3))
	var k2 := float(rng.randi_range(4, 6))
	var ph1 := rng.randf_range(0.0, TAU)
	var ph2 := rng.randf_range(0.0, TAU)
	var pts := PackedVector3Array([a + Vector3(0, 0, 8), a, b])
	for i in range(2, n - 1): # sin puntos pegados a las rectas (evita quiebres)
		var t := float(i) / float(n)
		var ang := lerpf(ang_b, ang_e, t)
		var env := smoothstep(0.06, 0.24, t) * smoothstep(0.06, 0.24, 1.0 - t)
		var wave := 0.62 * sin(TAU * k1 * t + ph1) + 0.38 * sin(TAU * k2 * t + ph2)
		var r := r0 * (1.0 + jitter * env * wave)
		pts.append(center + Vector3(-cos(ang), 0.0, -sin(ang)) * r)
	pts.append(e)
	pts.append(f)
	pts.append(f + Vector3(0, 0, -8))
	return pts


static func _angle_around(center: Vector3, p: Vector3) -> float:
	# Inversa de dir(ang) = (-cos ang, 0, -sin ang)
	var d := p - center
	return atan2(-d.z, -d.x)


static func _sprint_control_points(length_val: int, rng: RandomNumberGenerator, max_turn_deg: float) -> PackedVector3Array:
	# Tramo A → B: avanza siempre "hacia el norte" (rumbo entre -80° y +80°), así no se cruza.
	var target: float = SPRINT_LENGTH.get(length_val, 650.0)
	var pts := PackedVector3Array([Vector3(0, 0, -START_LEN + 8.0), Vector3(0, 0, -START_LEN), Vector3(0, 0, -START_LEN - 26.0)])
	var heading := 0.0
	var dist := 26.0
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	while dist < target:
		var seg := rng.randf_range(20.0, 40.0)
		var turn := rng.randf_range(25.0, max_turn_deg) * side
		if rng.randf() < 0.7:
			side = -side # alterna izquierda/derecha la mayoría de las veces (enlaces y eses)
		heading = clampf(heading + turn, -80.0, 80.0)
		var dir := Vector3(sin(deg_to_rad(heading)), 0.0, -cos(deg_to_rad(heading)))
		pts.append(pts[pts.size() - 1] + dir * seg)
		dist += seg
	# Recta final hacia la meta
	var last := pts[pts.size() - 1]
	var fdir := (last - pts[pts.size() - 2]).normalized()
	pts.append(last + fdir * 22.0)
	pts.append(last + fdir * 30.0)
	return pts


static func sample_catmull(ctrl: PackedVector3Array, _closed: bool) -> PackedVector3Array:
	# ctrl[0] y ctrl[-1] son puntos fantasma que solo definen la tangente de los extremos.
	var dense := PackedVector3Array()
	for i in range(1, ctrl.size() - 2):
		var p0 := ctrl[i - 1]
		var p1 := ctrl[i]
		var p2 := ctrl[i + 1]
		var p3 := ctrl[i + 2]
		var steps := maxi(4, int(p1.distance_to(p2) / 0.5))
		for s in range(steps):
			var t := float(s) / float(steps)
			dense.append(_catmull(p0, p1, p2, p3, t))
	dense.append(ctrl[ctrl.size() - 2])
	# Re-muestreo uniforme por longitud de arco
	var out := PackedVector3Array([dense[0]])
	var acc := 0.0
	for i in range(1, dense.size()):
		var seg := dense[i - 1].distance_to(dense[i])
		acc += seg
		while acc >= SAMPLE_STEP:
			var over := acc - SAMPLE_STEP
			var t := 1.0 - over / maxf(seg, 0.0001)
			out.append(dense[i - 1].lerp(dense[i], t))
			acc = over
	var last := dense[dense.size() - 1]
	if out[out.size() - 1].distance_to(last) > 0.2:
		out.append(last)
	else:
		out[out.size() - 1] = last
	return out


static func _catmull(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)


static func min_turn_radius(samples: PackedVector3Array) -> float:
	var best := INF
	for i in range(2, samples.size() - 2):
		best = minf(best, absf(_turn_radius(samples, i)))
	return best


static func _turn_radius(samples: PackedVector3Array, i: int) -> float:
	# Radio con signo (+ derecha, - izquierda) usando puntos a ±2 muestras.
	var a := samples[maxi(0, i - 2)]
	var b := samples[i]
	var c := samples[mini(samples.size() - 1, i + 2)]
	var d1 := Vector2(b.x - a.x, b.z - a.z)
	var d2 := Vector2(c.x - b.x, c.z - b.z)
	var ang := d1.angle_to(d2)
	if absf(ang) < 0.0001:
		return INF
	var arc := (d1.length() + d2.length()) * 0.5
	return arc / ang


static func apply_elevation(samples: PackedVector3Array, rng: RandomNumberGenerator, amp: float) -> void:
	# Lomas suaves: cero en los extremos para que salida y meta queden planas.
	var n := samples.size()
	var k1 := float(rng.randi_range(2, 4))
	var k2 := float(rng.randi_range(5, 7))
	var ph := rng.randf_range(0.0, TAU)
	for i in range(n):
		var t := float(i) / float(maxi(1, n - 1))
		var env := sin(PI * t)
		env = env * env
		samples[i].y = amp * env * (0.7 * sin(k1 * PI * t + ph) + 0.3 * sin(k2 * PI * t))
	# El final queda 2 cm por encima de la pieza siguiente (meta/salida): así el carro "cae"
	# sobre ella en lugar de rozar su borde (con Jolt rozar el borde exacto lo deja atravesarla).
	for j in range(mini(8, n)):
		var idx := n - 1 - j
		samples[idx].y += 0.02 * (1.0 - float(j) / 8.0)


static func frame_at(samples: PackedVector3Array, i: int) -> Transform3D:
	var a := samples[maxi(0, i - 1)]
	var b := samples[mini(samples.size() - 1, i + 1)]
	var fwd := b - a
	fwd.y = 0.0
	if fwd.length_squared() < 0.0001:
		fwd = Vector3.FORWARD
	fwd = fwd.normalized()
	var right := fwd.cross(Vector3.UP).normalized()
	return Transform3D(Basis(right, Vector3.UP, -fwd), samples[i])


static func width_at(i: int, n: int, _closed_loop: bool) -> float:
	# Transición suave entre el ancho de las piezas de salida/meta (9.2 m) y el de carrera.
	var ramp := float(SAMPLES_PER_SEGMENT)
	var from_start := clampf(float(i) / ramp, 0.0, 1.0)
	var to_end := clampf(float(n - 1 - i) / ramp, 0.0, 1.0)
	return lerpf(ENTRY_WIDTH, ROAD_WIDTH, minf(from_start, to_end))


static func build_segments(samples: PackedVector3Array, closed_loop: bool, runoff_mat: Material) -> Array[TrackPiece]:
	var pieces: Array[TrackPiece] = []
	var n := samples.size()
	var radii := PackedFloat32Array()
	radii.resize(n)
	for i in range(n):
		radii[i] = _turn_radius(samples, i)
	var s := 0
	var seg_idx := 0
	while s < n - 1:
		var e := mini(s + SAMPLES_PER_SEGMENT, n - 1)
		var p := TrackPiece.new()
		p.piece_id = "drive_road"
		p.display_name = "Carretera"
		p.placement_transform = frame_at(samples, s)
		p.transform = p.placement_transform
		_build_segment_mesh(p, samples, radii, s, e, n, closed_loop, runoff_mat, seg_idx)
		for i in range(s + 2, e + 1, 2):
			p.local_waypoints.append(p.placement_transform.affine_inverse() * samples[i])
		if p.local_waypoints.is_empty():
			p.local_waypoints.append(p.placement_transform.affine_inverse() * samples[e])
		p.exit_transform = p.placement_transform.affine_inverse() * frame_at(samples, e)
		pieces.append(p)
		s = e
		seg_idx += 1
	if runoff_mat == null:
		_add_corner_signs(pieces, samples, radii, closed_loop)
	return pieces


static func _add_corner_signs(pieces: Array[TrackPiece], samples: PackedVector3Array, radii: PackedFloat32Array, closed_loop: bool) -> void:
	# Curvas cerradas: chevrones flotando por fuera de la curva y carteles de frenada antes.
	var n := samples.size()
	var i := 6
	while i < n - 6:
		if absf(radii[i]) >= 30.0:
			i += 1
			continue
		var j := i
		var apex := i
		while j < n - 1 and absf(radii[j]) < 30.0:
			if absf(radii[j]) < absf(radii[apex]):
				apex = j
			j += 1
		var right_turn := radii[apex] > 0.0
		for off in [-5, -1, 3]:
			var k := clampi(apex + off, 1, n - 2)
			_corner_board(pieces, samples, k, right_turn, closed_loop)
		# Cartel de frenada ~30 m antes de la curva, en el lado de afuera
		var b := i - 15
		if b > 4:
			_brake_board(pieces, samples, b, right_turn, closed_loop)
		i = j + 8


static func _piece_for_sample(pieces: Array[TrackPiece], k: int) -> TrackPiece:
	return pieces[clampi(k / SAMPLES_PER_SEGMENT, 0, pieces.size() - 1)]


static func _corner_board(pieces: Array[TrackPiece], samples: PackedVector3Array, k: int, right_turn: bool, closed_loop: bool) -> void:
	var p := _piece_for_sample(pieces, k)
	var f := frame_at(samples, k)
	var side := -1.0 if right_turn else 1.0 # por fuera de la curva
	var hw := width_at(k, samples.size(), closed_loop) * 0.5
	var pos := f.origin + f.basis.x * side * (hw + 1.4) + Vector3(0.0, 0.9, 0.0)
	# El cartel mira hacia el carro que llega (hacia atrás de la pista)
	var face := Transform3D(Basis.looking_at(f.basis.z, Vector3.UP), pos)
	var board := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(2.6, 1.3, 0.14)
	board.mesh = bm
	board.material_override = TrackPiece.mat_curb_red()
	board.transform = p.placement_transform.affine_inverse() * face
	board.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.add_child(board)
	p._all_meshes.append(board)
	var arrows := Label3D.new()
	arrows.text = "❯❯❯" if right_turn else "❮❮❮"
	arrows.font_size = 96
	arrows.pixel_size = 0.012
	arrows.modulate = Color.WHITE
	arrows.outline_size = 0
	arrows.double_sided = false
	arrows.transform = p.placement_transform.affine_inverse() * face * Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.0, -0.08))
	p.add_child(arrows)
	var leg := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(0.18, 2.2, 0.18)
	leg.mesh = lm
	leg.material_override = TrackPiece.mat_curb_white()
	leg.transform = p.placement_transform.affine_inverse() * Transform3D(face.basis, pos + Vector3(0.0, -1.5, 0.0))
	p.add_child(leg)
	p._all_meshes.append(leg)


static func _brake_board(pieces: Array[TrackPiece], samples: PackedVector3Array, k: int, right_turn: bool, closed_loop: bool) -> void:
	var p := _piece_for_sample(pieces, k)
	var f := frame_at(samples, k)
	var side := -1.0 if right_turn else 1.0
	var hw := width_at(k, samples.size(), closed_loop) * 0.5
	var pos := f.origin + f.basis.x * side * (hw + 1.2) + Vector3(0.0, 1.4, 0.0)
	var lbl := Label3D.new()
	lbl.text = "⚠ FRENA\n" + ("CURVA ➜" if right_turn else "⬅ CURVA")
	lbl.font_size = 64
	lbl.pixel_size = 0.011
	lbl.modulate = Color("#facc15")
	lbl.outline_size = 14
	lbl.outline_modulate = Color("#111827")
	lbl.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	lbl.position = p.placement_transform.affine_inverse() * pos
	p.add_child(lbl)


static func _build_segment_mesh(p: TrackPiece, samples: PackedVector3Array, radii: PackedFloat32Array, s: int, e: int, n: int, closed_loop: bool, runoff_mat: Material, seg_idx: int) -> void:
	var inv := p.placement_transform.affine_inverse()
	var road := SurfaceTool.new()
	road.begin(Mesh.PRIMITIVE_TRIANGLES)
	var runoff := SurfaceTool.new()
	runoff.begin(Mesh.PRIMITIVE_TRIANGLES)
	var curb_red := SurfaceTool.new()
	curb_red.begin(Mesh.PRIMITIVE_TRIANGLES)
	var curb_white := SurfaceTool.new()
	curb_white.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lines := SurfaceTool.new()
	lines.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_curb := false
	var down := Vector3(0.0, -TrackPiece.ROAD_THICKNESS, 0.0)
	# Faldón a franjas bajo el borde (solo visual): la cinta flotante se lee mejor a velocidad
	var skirt_a := SurfaceTool.new()
	skirt_a.begin(Mesh.PRIMITIVE_TRIANGLES)
	var skirt_b := SurfaceTool.new()
	skirt_b.begin(Mesh.PRIMITIVE_TRIANGLES)
	var skirt := Vector3(0.0, -(TrackPiece.ROAD_THICKNESS + 0.9), 0.0)

	for i in range(s, e):
		var f0 := frame_at(samples, i)
		var f1 := frame_at(samples, i + 1)
		var w0 := width_at(i, n, closed_loop) * 0.5
		var w1 := width_at(i + 1, n, closed_loop) * 0.5
		var r0 := f0.basis.x
		var r1 := f1.basis.x
		var c0 := inv * f0.origin
		var c1 := inv * f1.origin
		var lr0 := inv.basis * r0
		var lr1 := inv.basis * r1
		var l0 := c0 - lr0 * w0
		var l1 := c1 - lr1 * w1
		var rr0 := c0 + lr0 * w0
		var rr1 := c1 + lr1 * w1
		# Calzada: superficie, fondo y laterales
		TrackPiece._add_quad_cw(road, l0, l1, rr1, rr0, Vector3.UP)
		TrackPiece._add_quad_cw(road, rr0 + down, rr1 + down, l1 + down, l0 + down, Vector3.DOWN)
		TrackPiece._add_quad_cw(road, l0 + down, l1 + down, l1, l0, -lr0)
		TrackPiece._add_quad_cw(road, rr0, rr1, rr1 + down, rr0 + down, lr0)
		if runoff_mat == null:
			var sk: SurfaceTool = skirt_a if (i / 2) % 2 == 0 else skirt_b
			var ins := 0.05
			TrackPiece._add_quad_cw(sk, l0 + skirt + lr0 * ins, l1 + skirt + lr1 * ins, l1 + down + lr1 * ins, l0 + down + lr0 * ins, -lr0)
			TrackPiece._add_quad_cw(sk, rr0 + down - lr0 * ins, rr1 + down - lr1 * ins, rr1 + skirt - lr1 * ins, rr0 + skirt - lr0 * ins, lr0)
			TrackPiece._add_quad_cw(sk, rr0 + skirt - lr0 * ins, rr1 + skirt - lr1 * ins, l1 + skirt + lr1 * ins, l0 + skirt + lr0 * ins, Vector3.DOWN)
		# Zonas de escape (solo si se pidieron; en Carreras la pista es solo la pista)
		if runoff_mat != null:
			var drop := Vector3(0.0, -0.06, 0.0)
			var ol0 := l0 - lr0 * RUNOFF_WIDTH + drop
			var ol1 := l1 - lr1 * RUNOFF_WIDTH + drop
			var or0 := rr0 + lr0 * RUNOFF_WIDTH + drop
			var or1 := rr1 + lr1 * RUNOFF_WIDTH + drop
			TrackPiece._add_quad_cw(runoff, ol0, ol1, l1 + drop, l0 + drop, Vector3.UP)
			TrackPiece._add_quad_cw(runoff, rr0 + drop, rr1 + drop, or1, or0, Vector3.UP)
			TrackPiece._add_quad_cw(runoff, ol0 + down, ol1 + down, ol1, ol0, -lr0)
			TrackPiece._add_quad_cw(runoff, or0, or1, or1 + down, or0 + down, lr0)
			TrackPiece._add_quad_cw(runoff, or0 + down, or1 + down, ol1 + down, ol0 + down, Vector3.DOWN)
		# Línea central discontinua
		if i % 4 < 2:
			var lw := 0.16
			var up := Vector3(0.0, 0.012, 0.0)
			TrackPiece._add_quad_cw(lines, c0 - lr0 * lw + up, c1 - lr1 * lw + up, c1 + lr1 * lw + up, c0 + lr0 * lw + up, Vector3.UP)
		# Líneas de borde blancas continuas
		var ew := 0.22
		var eup := Vector3(0.0, 0.01, 0.0)
		TrackPiece._add_quad_cw(lines, l0 + lr0 * 0.35 + eup, l1 + lr1 * 0.35 + eup, l1 + lr1 * (0.35 + ew) + eup, l0 + lr0 * (0.35 + ew) + eup, Vector3.UP)
		TrackPiece._add_quad_cw(lines, rr0 - lr0 * (0.35 + ew) + eup, rr1 - lr1 * (0.35 + ew) + eup, rr1 - lr1 * 0.35 + eup, rr0 - lr0 * 0.35 + eup, Vector3.UP)
		# Pianos rojo/blanco en el interior (y exterior) de las curvas cerradas
		var rad := radii[i]
		if absf(rad) < 45.0:
			has_curb = true
			var cw := 1.0
			var cup := Vector3(0.0, 0.035, 0.0)
			var st := curb_red if (i % 2 == 0) else curb_white
			# rad > 0: curva a la derecha → interior a la derecha
			if rad > 0.0:
				TrackPiece._add_quad_cw(st, rr0 - lr0 * cw + cup, rr1 - lr1 * cw + cup, rr1 + cup, rr0 + cup, Vector3.UP)
				TrackPiece._add_quad_cw(st, l0 + cup, l1 + cup, l1 + lr1 * cw * 0.7 + cup, l0 + lr0 * cw * 0.7 + cup, Vector3.UP)
			else:
				TrackPiece._add_quad_cw(st, l0 + cup, l1 + cup, l1 + lr1 * cw + cup, l0 + lr0 * cw + cup, Vector3.UP)
				TrackPiece._add_quad_cw(st, rr0 - lr0 * cw * 0.7 + cup, rr1 - lr1 * cw * 0.7 + cup, rr1 + cup, rr0 + cup, Vector3.UP)

	var road_body := StaticBody3D.new()
	road_body.collision_layer = 1
	road_body.collision_mask = 0
	p.add_child(road_body)
	p._all_colliders.append(road_body)
	var road_mi := MeshInstance3D.new()
	road_mi.mesh = road.commit()
	road_mi.material_override = road_material()
	p.add_child(road_mi)
	p._all_meshes.append(road_mi)
	var road_col := CollisionShape3D.new()
	road_col.shape = road_mi.mesh.create_trimesh_shape()
	road_body.add_child(road_col)

	if runoff_mat != null:
		var run_body := StaticBody3D.new()
		run_body.collision_layer = 1
		run_body.collision_mask = 0
		run_body.set_meta("surface", "runoff")
		p.add_child(run_body)
		p._all_colliders.append(run_body)
		var run_mi := MeshInstance3D.new()
		run_mi.mesh = runoff.commit()
		run_mi.material_override = runoff_mat
		p.add_child(run_mi)
		p._all_meshes.append(run_mi)
		var run_col := CollisionShape3D.new()
		run_col.shape = run_mi.mesh.create_trimesh_shape()
		run_body.add_child(run_col)

	var line_mi := MeshInstance3D.new()
	line_mi.mesh = lines.commit()
	line_mi.material_override = TrackPiece.mat_curb_white()
	line_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.add_child(line_mi)
	p._all_meshes.append(line_mi)

	if has_curb:
		for pair in [[curb_red, TrackPiece.mat_curb_red()], [curb_white, TrackPiece.mat_curb_white()]]:
			var cm := MeshInstance3D.new()
			cm.mesh = (pair[0] as SurfaceTool).commit()
			if cm.mesh == null or cm.mesh.get_surface_count() == 0:
				continue
			cm.material_override = pair[1]
			cm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			p.add_child(cm)
			p._all_meshes.append(cm)

	if runoff_mat == null:
		for pair in [[skirt_a, TrackPiece.mat_curb_red()], [skirt_b, TrackPiece.mat_curb_white()]]:
			var smi := MeshInstance3D.new()
			smi.mesh = (pair[0] as SurfaceTool).commit()
			if smi.mesh == null or smi.mesh.get_surface_count() == 0:
				continue
			smi.material_override = pair[1]
			smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			p.add_child(smi)
			p._all_meshes.append(smi)
		# Pilar de soporte que se pierde hacia abajo (sin colisión)
		if seg_idx % 2 == 0:
			var mid_p := (s + e) / 2
			var pil := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.7
			cyl.bottom_radius = 1.2
			cyl.height = 45.0
			cyl.radial_segments = 10
			cyl.rings = 1
			pil.mesh = cyl
			pil.material_override = TrackPiece.mat_curb_red() if seg_idx % 4 == 0 else TrackPiece._make_mat(Color("#475569"), 0.9, 0.05)
			pil.position = inv * (samples[mid_p] + Vector3(0.0, -TrackPiece.ROAD_THICKNESS - 0.9 - 22.5, 0.0))
			pil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			p.add_child(pil)
			p._all_meshes.append(pil)

	# Postes de luz en el exterior de la pista cada 3 segmentos (solo con zonas de escape)
	if runoff_mat != null and seg_idx % 3 == 1:
		var mid := (s + e) / 2
		var fm := frame_at(samples, mid)
		var side := -1.0 if radii[mid] > 0.0 else 1.0
		var lpos := inv * (fm.origin + fm.basis.x * side * (width_at(mid, n, closed_loop) * 0.5 + RUNOFF_WIDTH + 0.6))
		VisualProps.add_light_post(p, lpos, 0.0 if side < 0.0 else 180.0, Color("#38bdf8"), p)
