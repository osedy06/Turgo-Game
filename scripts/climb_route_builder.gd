class_name ClimbRouteBuilder
extends RefCounted

## Parkour extremo: "Ascenso mortal".
## Una ruta que sube sin parar hacia el cielo, colgada sobre el vacío y sin barandas:
## rampas empinadas, cornisas angostas, vigas de un carro de ancho y saltos al vacío
## con trampolín. Caerse = volver al último checkpoint.
##
## Usa la misma curva suave que el modo Carreras (RaceTrackBuilder) para el trazado en
## planta, y encima le aplica un perfil de altura por secciones.

enum Kind {FLAT, RAMP, LEDGE, BEAM, KICK, GAP, LAND, CHECKPOINT, SUMMIT, PLANK, PGAP, STEPGAP, DROPGAP, LIFTPAD, LIFTGAP, CONT, IBEAM, LOOPGAP}
# CONT = techo de un contenedor de Edu, IBEAM = viga I de Edu: la superficie que se ve es la
# pieza 3D (build_tower_decor) y la colisión es la de la ruta (invisible).
const EDU_SURFACE: Array[int] = [Kind.CONT]
# Tramos que no se dibujan (vacío): salto con trampolín, hueco entre tablones y escalón
const NODRAW: Array[int] = [Kind.GAP, Kind.PGAP, Kind.STEPGAP, Kind.DROPGAP, Kind.LIFTGAP, Kind.LOOPGAP]
const LOOP_R := 8.4
const LOOP_W := 5.0 # Parte 43: más angosto
const LOOP_SHIFT := 8.8
const LOOP_LEN := 18.5 # de la entrada del bucle a la salida (TrackPiece.add_loop_360)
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
const PAD_W := 19.5 # plataformas de checkpoint anchas: de aquí salen y llegan las rutas alternas
const BRANCH_OFFSET := 7.0
const END_RESERVE := 14
const CAR_HALF_WIDTH := 0.71
const SUPPORT_BOTTOM_Y := -48.0

static var _mats: Dictionary = {}
# Elevadores de viento (ventilador gigante): el carro entra a la plataforma y el chorro de aire
# lo sube hasta el siguiente piso. Cada zona: {c: centro de la plataforma, r, top_y, exit: dirección}
static var lift_zones: Array = []
const LIFT_PAD_W := 7.6
const LIFT_R := 4.6
const LIFT_SPEED := 16.0


static func lift_at(pos: Vector3) -> Dictionary:
	for z in lift_zones:
		var c: Vector3 = z["c"]
		if pos.y > c.y - 1.0 and pos.y < float(z["top_y"]) + 3.0 and Vector2(pos.x - c.x, pos.z - c.z).length() < float(z["r"]):
			return z
	return {}


static func compute_lift_zones(route: Dictionary) -> void:
	lift_zones = []
	var samples: PackedVector3Array = route["samples"]
	var kinds: PackedInt32Array = route["kinds"]
	var i := 0
	while i < kinds.size():
		if kinds[i] == Kind.LIFTPAD:
			var a := i
			while i < kinds.size() and kinds[i] == Kind.LIFTPAD:
				i += 1
			# muestras a .. i forman la plataforma; luego vienen 2 tramos de vacío y el aterrizaje
			var c := (samples[a] + samples[i]) * 0.5
			var land := samples[mini(i + 2, samples.size() - 1)]
			var ex := land - samples[i]
			ex.y = 0.0
			lift_zones.append({"c": c, "r": LIFT_R, "top_y": land.y, "exit": ex.normalized(), "land": land})
		else:
			i += 1
static var pillars := true # en la torre no: atravesarían los pisos de abajo


static func difficulty_for_theme(theme_id: String) -> int:
	# Cada mundo de la campaña es un poco más mortal que el anterior.
	for i in range(ProgressManager.PARKOUR_CAMPAIGN.size()):
		if str(ProgressManager.PARKOUR_CAMPAIGN[i]["id"]) == theme_id:
			return i
	return 2


static func generate(rng: RandomNumberGenerator, difficulty: int) -> Dictionary:
	# Parkour = escalar una torre (subir y bajar). Si por algún motivo no sale, ruta clásica.
	for _t in range(60):
		var tower := generate_tower(rng, difficulty)
		if not tower.is_empty():
			pillars = false
			return tower
	pillars = true
	return generate_classic(rng, difficulty)


static func generate_classic(rng: RandomNumberGenerator, difficulty: int) -> Dictionary:
	# Se prueban varios trazados y se queda el que deja más tramos con ruta alterna.
	var best: Dictionary = {}
	var best_score := -1
	for _attempt in range(8):
		var r := _generate_once(rng, difficulty)
		var covered := {}
		for b in r["branches"]:
			covered[b["cp_from"]] = true
		var sections: int = maxi(1, (r["checkpoints"] as Array).size() - 1)
		var score: int = covered.size() * 10 + (r["branches"] as Array).size()
		if score > best_score:
			best_score = score
			best = r
		if covered.size() >= sections and (r["branches"] as Array).size() >= sections + 1:
			break
	return best


static func _generate_once(rng: RandomNumberGenerator, difficulty: int) -> Dictionary:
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
			_straight(w, CP_SAMPLES, Kind.CHECKPOINT, PAD_W, 0.0)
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
	# Plataformas de checkpoint con bordes rectos (las rutas alternas se conectan en sus costados)
	for c in checkpoints:
		for j in range(c - CP_SAMPLES / 2 + 1, c + CP_SAMPLES / 2):
			smooth[j] = PAD_W

	var route := {"samples": samples, "kinds": kinds, "widths": smooth, "checkpoints": checkpoints, "hops": w["hops"]}
	route["branches"] = _make_branches(rng, route, d)
	return route


# ---------------------------------------------------------------------------
# Rutas alternas: entre dos checkpoints salen caminos por los costados de la plataforma
# (saltos, vigas o escalones) que vuelven a la siguiente plataforma. Mismo objetivo,
# distinto camino. Los bots siguen la ruta principal.
const BRANCH_STYLES := ["saltos", "vigas", "escalones"]
const BRANCH_NAMES := {"saltos": "RUTA DE SALTOS", "vigas": "RUTA DE VIGAS", "escalones": "RUTA DE ESCALONES"}


static func _make_branches(rng: RandomNumberGenerator, route: Dictionary, d: int) -> Array:
	var samples: PackedVector3Array = route["samples"]
	var widths: PackedFloat32Array = route["widths"]
	var cps: Array[int] = route["checkpoints"]
	var out: Array = []
	var built: Array = [] # muestras de ramas ya hechas (para que no se crucen entre sí)
	for ci in range(cps.size() - 1):
		# Las ramas nacen y llegan en la parte ancha (y plana) de cada plataforma
		var a_idx := cps[ci] + CP_SAMPLES / 2 - 1
		var b_idx := cps[ci + 1] - CP_SAMPLES / 2 + 1
		var sides := [1.0, -1.0]
		if rng.randf() < 0.5:
			sides = [-1.0, 1.0]
		var styles := BRANCH_STYLES.duplicate()
		for t in range(styles.size()):
			var j := rng.randi_range(t, styles.size() - 1)
			var tmp = styles[t]
			styles[t] = styles[j]
			styles[j] = tmp
		var made := 0
		for side in sides:
			for style in styles:
				var br := _try_branch(rng, samples, widths, a_idx, b_idx, side, style, d, built)
				if not br.is_empty():
					br["cp_from"] = ci + 1
					out.append(br)
					built.append(br["samples"])
					styles.erase(style)
					made += 1
					break
	return out


static func _try_branch(rng: RandomNumberGenerator, samples: PackedVector3Array, widths: PackedFloat32Array, a_idx: int, b_idx: int, side: float, style: String, d: int, others: Array) -> Dictionary:
	var fa := RaceTrackBuilder.frame_at(samples, a_idx)
	var fb := RaceTrackBuilder.frame_at(samples, b_idx)
	var dir0 := -fa.basis.z
	dir0.y = 0.0
	dir0 = dir0.normalized()
	var dir1 := -fb.basis.z
	dir1.y = 0.0
	dir1 = dir1.normalized()
	var r0 := Vector3(-dir0.z, 0.0, dir0.x)
	var r1 := Vector3(-dir1.z, 0.0, dir1.x)
	var pa := samples[a_idx] + r0 * side * BRANCH_OFFSET
	var pb := samples[b_idx] + r1 * side * BRANCH_OFFSET
	pa.y = samples[a_idx].y
	pb.y = samples[b_idx].y
	var ends := 4
	var ya := pa.y
	var yb := pb.y
	pa.y = 0.0
	pb.y = 0.0
	var a2 := pa + dir0 * STEP * float(ends)
	var b2 := pb - dir1 * STEP * float(ends)
	var chord := b2 - a2
	chord.y = 0.0
	var L := chord.length()
	if L < 30.0:
		return {}
	var perp := Vector3(-chord.z, 0.0, chord.x).normalized()
	for bulge in [6.0, 10.0, 16.0, 23.0, 30.0, 40.0, 52.0]:
		# Curva Bezier con una panza hacia el costado elegido
		var dense: Array[Vector3] = []
		var c1 := a2 + dir0 * L * 0.35
		var c2 := b2 - dir1 * L * 0.35
		for k in range(161):
			var t := float(k) / 160.0
			var u := 1.0 - t
			var p := a2 * (u * u * u) + c1 * (3.0 * u * u * t) + c2 * (3.0 * u * t * t) + b2 * (t * t * t)
			p += perp * side * bulge * pow(sin(PI * t), 2.0)
			p.y = 0.0
			dense.append(p)
		var acc: Array[float] = [0.0]
		for k in range(1, dense.size()):
			acc.append(acc[k - 1] + dense[k].distance_to(dense[k - 1]))
		var total: float = acc.back()
		var nmid := maxi(6, int(round(total / STEP)))
		var pts := PackedVector3Array()
		for k in range(ends + 1):
			pts.append(pa + dir0 * STEP * float(k))
		var di := 0
		for k in range(1, nmid):
			var target := total * float(k) / float(nmid)
			while di < acc.size() - 2 and acc[di + 1] < target:
				di += 1
			var f := (target - acc[di]) / maxf(0.001, acc[di + 1] - acc[di])
			pts.append(dense[di].lerp(dense[di + 1], f))
		for k in range(ends + 1):
			pts.append(b2 + dir1 * STEP * float(k))
		# Curvatura: radio mínimo ~15 m
		var ok := true
		for k in range(1, pts.size() - 1):
			var v0 := pts[k] - pts[k - 1]
			var v1 := pts[k + 1] - pts[k]
			if v0.length() < 0.5 or v1.length() < 0.5 or rad_to_deg(v0.angle_to(v1)) > 9.0:
				ok = false
				break
		if not ok:
			continue
		# Separación de la ruta principal y de otras ramas
		for k in range(ends + 1, pts.size() - ends - 1):
			for m in range(samples.size()):
				if (m >= a_idx - CP_SAMPLES and m <= a_idx) or (m >= b_idx and m <= b_idx + CP_SAMPLES):
					continue # las plataformas de checkpoint (de ahí sale y ahí llega la rama)
				var dd := Vector2(pts[k].x - samples[m].x, pts[k].z - samples[m].z).length()
				var near_end := k < ends + 8 or k > pts.size() - ends - 9
				if dd < widths[m] * 0.5 + (2.9 if near_end else 3.6):
					ok = false
					break
			if not ok:
				break
			for ob in others:
				for q in (ob as PackedVector3Array):
					if Vector2(pts[k].x - q.x, pts[k].z - q.z).length() < 8.0:
						ok = false
						break
				if not ok:
					break
			if not ok:
				break
		if not ok:
			continue
		var br := _fill_branch(pts, ends, style, d, ya, yb)
		if not br.is_empty():
			br["style"] = style
			br["side"] = side
			return br
	return {}


static func _fill_branch(pts: PackedVector3Array, ends: int, style: String, d: int, y0: float, y1: float) -> Dictionary:
	var n := pts.size()
	var segs := n - 1
	var kinds := PackedInt32Array()
	var widths := PackedFloat32Array()
	kinds.resize(segs)
	widths.resize(segs)
	for k in range(segs):
		kinds[k] = Kind.FLAT
		widths[k] = 5.8
	var hops: Array[int] = []
	var k := ends + 2
	var last := segs - ends - 2
	match style:
		"saltos":
			# Los saltos solo van donde la rama es casi recta (en el aire no se dobla)
			var turn := PackedFloat32Array()
			turn.resize(n)
			for q in range(1, n - 1):
				var v0 := pts[q] - pts[q - 1]
				var v1 := pts[q + 1] - pts[q]
				turn[q] = rad_to_deg(v0.angle_to(v1))
			while k + 13 <= last:
				var straight := true
				for q in range(k + 2, k + 15):
					if q < n and turn[q] > 2.2:
						straight = false
						break
				if not straight:
					k += 1
					continue
				for q in range(3):
					widths[k + q] = 6.4
				kinds[k + 3] = Kind.KICK
				kinds[k + 4] = Kind.KICK
				for q in range(3):
					kinds[k + 5 + q] = Kind.GAP
				for q in range(5):
					kinds[k + 8 + q] = Kind.LAND
					widths[k + 8 + q] = 7.4
				widths[k + 3] = 6.4
				widths[k + 4] = 6.4
				k += 13 + 2
		"vigas":
			var bw := 3.5 - 0.08 * float(d)
			var pw := 4.2 - 0.1 * float(d)
			var use_plank := false
			while k + 6 <= last:
				if use_plank:
					for q in range(4):
						kinds[k + q] = Kind.PLANK
						widths[k + q] = pw
					kinds[k + 4] = Kind.PGAP
					k += 5
				else:
					for q in range(6):
						kinds[k + q] = Kind.BEAM
						widths[k + q] = bw
					k += 6
				use_plank = not use_plank
			if k > 0 and kinds[k - 1] == Kind.PGAP:
				kinds[k - 1] = Kind.PLANK
				widths[k - 1] = pw
		"escalones":
			# Escalones separados ~38 m: el mini-salto tiene 1.55 s de recarga
			while k + 19 <= last:
				for q in range(18):
					widths[k + q] = 6.0
				kinds[k + 18] = Kind.STEPGAP
				hops.append(k + 19)
				k += 19
	# ¿Cuánto sube la rama sola (saltos, tablones, escalones)? El resto se reparte en pendiente.
	# Los extremos (sobre las plataformas) quedan planos para empalmar sin escalón
	var graded := 0
	for q in range(ends, segs - ends):
		if kinds[q] in [Kind.FLAT, Kind.BEAM, Kind.PLANK, Kind.LAND]:
			graded += 1
	var ys := _branch_profile(kinds, 0.0, 0.0, ends)
	var g := ((y1 - y0) - ys[n - 1]) / (float(maxi(graded, 1)) * STEP)
	if absf(g) > 0.2:
		return {}
	ys = _branch_profile(kinds, g, y0, ends)
	var out := PackedVector3Array()
	for q in range(n):
		out.append(Vector3(pts[q].x, ys[q], pts[q].z))
	kinds.append(kinds[segs - 1])
	widths.append(5.8)
	for q in range(ends + 1):
		widths[q] = 5.5
		widths[n - 1 - q] = 5.5
	var hop_pts: Array[Vector3] = []
	for h in hops:
		if h < n:
			hop_pts.append(out[h])
	return {"samples": out, "kinds": kinds, "widths": widths, "hop_pts": hop_pts}


static func _branch_profile(kinds: PackedInt32Array, g: float, y0: float, flat_ends: int = 0) -> PackedFloat32Array:
	var n := kinds.size() + 1
	var ys := PackedFloat32Array()
	ys.resize(n)
	ys[0] = y0
	var kick_top := 0.0
	for k in range(1, n):
		var prev := kinds[k - 1]
		var cur := kinds[k] if k < kinds.size() else prev
		if prev == Kind.GAP:
			ys[k] = (kick_top - LAND_DROP) if cur == Kind.LAND else ys[k - 1]
		elif prev == Kind.PGAP:
			ys[k] = ys[k - 1] - PLANK_DROP
		elif prev == Kind.STEPGAP:
			ys[k] = ys[k - 1] + STEP_RISE
		elif prev == Kind.KICK:
			ys[k] = ys[k - 1] + KICK_GRADE * STEP
		elif k - 1 < flat_ends or k - 1 >= kinds.size() - flat_ends:
			ys[k] = ys[k - 1]
		else:
			ys[k] = ys[k - 1] + g * STEP
		if cur == Kind.GAP and prev == Kind.KICK:
			kick_top = ys[k]
	return ys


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
	# Marcas por muestra: material especial (kit de pista, hielo) y peralte en grados
	if w.has("tags") and str(w.get("tag_now", "")) != "":
		(w["tags"] as Dictionary)[ss.size() - 1] = w["tag_now"]
	if w.has("banks") and absf(float(w.get("bank_now", 0.0))) > 0.01:
		(w["banks"] as Dictionary)[ss.size() - 1] = w["bank_now"]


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


static var _cur_tags: Dictionary = {}
static var slide_active := false # parkour: el carro resbala en las curvas inclinadas
static var _cur_banks: Dictionary = {}


static func build_pieces(route: Dictionary, theme_id: String) -> Array[TrackPiece]:
	_cur_tags = route.get("tags", {})
	# Peralte suavizado: entra y sale en ~8 m (un cambio brusco lanzaba el carro)
	var raw: Dictionary = route.get("banks", {})
	_cur_banks = {}
	for k in raw.keys():
		for j in range(-2, 3):
			var q: int = int(k) + j
			if _cur_banks.has(q):
				continue
			var sum := 0.0
			for t in range(-2, 3):
				sum += float(raw.get(q + t, 0.0))
			_cur_banks[q] = sum / 5.0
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
		for gm in p._all_meshes:
			# Torre de más de 1 km: los pisos lejanos no se dibujan
			(gm as GeometryInstance3D).visibility_range_end = 520.0
		pieces.append(p)
		if is_cp:
			cp_num += 1
			p.set_meta("climb_cp", cp_num)
			for br in route.get("branches", []):
				if br.has("cp_from") and int(br["cp_from"]) == cp_num:
					_attach_branch(p, br, theme_id)
		for br in route.get("branches", []):
			if br.has("at") and int(br["at"]) >= a and int(br["at"]) < b:
				_attach_branch(p, br, theme_id)
	return pieces


static func _attach_branch(cp_piece: TrackPiece, br: Dictionary, theme_id: String) -> void:
	# La rama es su propia pieza (sin waypoints), colgada de la plataforma donde nace.
	var bs: PackedVector3Array = br["samples"]
	var bk: PackedInt32Array = br["kinds"]
	var bw: PackedFloat32Array = br["widths"]
	var bp := TrackPiece.new()
	bp.piece_id = "climb_branch"
	bp.display_name = "Ruta alterna"
	bp.placement_transform = RaceTrackBuilder.frame_at(bs, 0)
	var n := bs.size()
	var s := 0
	var chunk := 0
	while s < n - 1:
		var e := mini(s + SEG_SAMPLES, n - 1)
		_build_piece_mesh(bp, bs, bk, bw, s, e, theme_id, chunk)
		s = e
		chunk += 1
	var inv := bp.placement_transform.affine_inverse()
	var style: String = br["style"]
	var col: Color = {"saltos": Color("#f59e0b"), "vigas": Color("#ef4444"), "escalones": Color("#a855f7")}.get(style, Color.WHITE)
	var sign := Label3D.new()
	sign.text = BRANCH_NAMES.get(style, "RUTA ALTERNA") + (" ➜" if float(br["side"]) > 0.0 else "")
	if float(br["side"]) < 0.0:
		sign.text = "⬅ " + sign.text
	sign.font_size = 80
	sign.pixel_size = 0.02
	sign.modulate = col
	sign.outline_size = 16
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.position = inv * (bs[0] + Vector3(0.0, 4.2, 0.0))
	bp.add_child(sign)
	for hp in br.get("hop_pts", []):
		var hs := Label3D.new()
		hs.text = "⬆ ¡SALTA! (Shift/F)"
		hs.font_size = 64
		hs.pixel_size = 0.02
		hs.modulate = Color("#facc15")
		hs.outline_size = 14
		hs.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		hs.position = inv * ((hp as Vector3) + Vector3(0.0, 3.4, 0.0))
		bp.add_child(hs)
	bp.transform = cp_piece.placement_transform.affine_inverse() * bp.placement_transform
	bp.set_meta("path", bs)
	bp.set_meta("hops", br.get("hop_pts", []))
	cp_piece.add_child(bp)
	var pts: Array = cp_piece.get_meta("branch_pts", [])
	for q in range(0, n, 2):
		pts.append(bs[q])
	cp_piece.set_meta("branch_pts", pts)
	cp_piece.set_meta("branch_paths", (cp_piece.get_meta("branch_paths", []) as Array) + [bs])


const GRID_KEYS := ["grid_yellow", "grid_blue", "grid_white", "grid_pink", "grid_green"]


static func _grid_mat(base: Color, line: Color) -> StandardMaterial3D:
	# Rejilla: cuadros de ~2 m con líneas brillantes (mapeo triplanar en el mundo)
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	for x in range(64):
		for y in range(64):
			img.set_pixel(x, y, line if (x < 4 or y < 4) else base)
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.5, 0.5, 0.5)
	m.roughness = 0.55
	m.emission_enabled = true
	m.emission_texture = m.albedo_texture
	m.emission = Color(1, 1, 1)
	m.emission_energy_multiplier = 0.25
	return m


static func _stripe_mat(a: Color, b: Color, tile: float) -> StandardMaterial3D:
	# Franjas diagonales con mapeo triplanar en el mundo (no depende de las UV)
	var img := Image.create(32, 32, false, Image.FORMAT_RGB8)
	for x in range(32):
		for y in range(32):
			img.set_pixel(x, y, a if ((x + y) / 8) % 2 == 0 else b)
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(tile, tile, tile)
	m.roughness = 0.7
	return m


static func _mat(key: String) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m: StandardMaterial3D
	match key:
		"kick":
			m = _stripe_mat(Color("#facc15"), Color("#111827"), 0.5)
			m.emission_enabled = true
			m.emission = Color("#f59e0b")
			m.emission_energy_multiplier = 0.2
		"pad":
			# Plataformas naranja con franjas diagonales (estilo obra/acrobacias)
			m = _stripe_mat(Color("#f97316"), Color("#fbbf24"), 0.2)
		"deck":
			m = TrackPiece._make_mat(Color("#78716c"), 0.95, 0.0)
		"beam":
			# Viga de acero oxidado
			m = TrackPiece._make_mat(Color("#8a3b12"), 0.55, 0.55)
		"hazard":
			m = _stripe_mat(Color("#facc15"), Color("#111827"), 0.5)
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
			m = TrackPiece._make_mat(Color("#111827"), 0.6, 0.1)
		"side_white":
			m = TrackPiece._make_mat(Color("#facc15"), 0.5, 0.1)
		"plank":
			m = TrackPiece._make_mat(Color("#b45309"), 0.8, 0.0)
		"kside_r":
			m = TrackPiece._make_mat(Color("#dc2626"), 0.6, 0.05)
		"kside_w":
			m = TrackPiece._make_mat(Color("#f1f5f9"), 0.6, 0.05)
		"ice":
			# Pista congelada: hielo celeste brillante (resbala)
			m = TrackPiece._make_mat(Color("#bae6fd"), 0.08, 0.15)
			m.emission_enabled = true
			m.emission = Color("#7dd3fc")
			m.emission_energy_multiplier = 0.15
		"ice_side":
			m = TrackPiece._make_mat(Color("#e0f2fe"), 0.2, 0.1)
		"grid_yellow":
			m = _grid_mat(Color("#3f3a12"), Color("#facc15"))
		"grid_blue":
			m = _grid_mat(Color("#0b1640"), Color("#3b82f6"))
		"grid_pink":
			m = _grid_mat(Color("#3a0b2e"), Color("#ec4899"))
		"grid_green":
			m = _grid_mat(Color("#0c3320"), Color("#22c55e"))
		"grid_white":
			m = _grid_mat(Color("#cbd5e1"), Color("#475569"))
		"lift":
			# Rejilla del ventilador: cian brillante
			m = _stripe_mat(Color("#0e7490"), Color("#22d3ee"), 0.6)
			m.emission_enabled = true
			m.emission = Color("#22d3ee")
			m.emission_energy_multiplier = 0.5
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
		# El contenedor termina donde termina: el tramo hacia el hueco no se dibuja (antes el
		# piso invisible se estiraba 2 m sobre el vacío y se pasaba "como si nada")
		if kinds[i] == Kind.CONT and kinds[i + 1] == Kind.PGAP:
			continue
		var f0 := RaceTrackBuilder.frame_at(samples, i)
		var f1 := RaceTrackBuilder.frame_at(samples, i + 1)
		var w0 := widths[i] * 0.5
		var w1 := widths[i + 1] * 0.5 if not (kinds[i + 1] in NODRAW) else w0
		var c0 := inv * f0.origin
		var c1 := inv * f1.origin
		var lr0 := inv.basis * f0.basis.x
		var lr1 := inv.basis * f1.basis.x
		# Peralte: el borde de afuera de la curva sube (curva peraltada / horquilla)
		var bk0 := deg_to_rad(float(_cur_banks.get(i, 0.0)))
		var bk1 := deg_to_rad(float(_cur_banks.get(i + 1, 0.0)))
		var lup := inv.basis * Vector3.UP
		if absf(bk0) > 0.001:
			lr0 = lr0 * cos(bk0) - lup * sin(bk0)
		if absf(bk1) > 0.001:
			lr1 = lr1 * cos(bk1) - lup * sin(bk1)
		var tag := str(_cur_tags.get(i, ""))
		# Parte 46 (Edu: el carro quedaba colgando al lado del contenedor): el piso invisible
		# de un contenedor no se ensancha hacia la plataforma siguiente; mide lo mismo que el
		# contenedor que se ve
		if kinds[i] == Kind.CONT or tag in ["bloque", "disco"]:
			w1 = w0
		var l0 := c0 - lr0 * w0
		var l1 := c1 - lr1 * w1
		var rr0 := c0 + lr0 * w0
		var rr1 := c1 + lr1 * w1
		var key := "deck" if not pillars else "road"
		var edu_surf := kinds[i] in EDU_SURFACE or (kinds[i] != Kind.KICK and (tag in ["bloque", "disco"] or str(_cur_tags.get(i + 1, "")) in ["bloque", "disco"]))
		if edu_surf:
			key = "invisible"
		elif kinds[i] == Kind.KICK:
			key = "kick"
		elif kinds[i] == Kind.LIFTPAD:
			key = "lift"
		elif kinds[i] == Kind.CHECKPOINT or kinds[i] == Kind.SUMMIT:
			key = "pad"
		elif kinds[i] == Kind.PLANK:
			key = "plank"
		elif kinds[i] == Kind.BEAM or kinds[i] == Kind.IBEAM:
			key = "beam"
		elif tag == "ice":
			key = "ice"
		elif tag == "kit":
			key = "road"
		elif widths[i] < 4.8:
			# Carretera angosta de rejilla de colores: cambia de color por tramos
			key = GRID_KEYS[(i / 70) % GRID_KEYS.size()]
		if mono_road and key in GRID_KEYS + ["pad", "plank", "deck"]:
			# Un solo tono para toda la pista (menos hielo, trampolines y vigas)
			key = "road"
		if not decks.has(key):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			decks[key] = st
		var road: SurfaceTool = decks[key]
		TrackPiece._add_quad_cw(road, l0, l1, rr1, rr0, Vector3.UP)
		TrackPiece._add_quad_cw(road, rr0 + down, rr1 + down, l1 + down, l0 + down, Vector3.DOWN)
		# Costados a franjas rojas y blancas (estilo estadio de acrobacias)
		var skey := "invisible" if edu_surf else ("side_red" if (i / 2) % 2 == 0 else "side_white")
		if tag == "kit":
			skey = "kside_r" if i % 2 == 0 else "kside_w"
		elif tag == "ice":
			skey = "ice_side"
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
		if edu_surf:
			continue
		var ekey := "edge_safe"
		if kinds[i] == Kind.KICK:
			ekey = "edge_gold"
		elif tag == "kit":
			ekey = "kside_r" if i % 2 == 0 else "kside_w"
		elif tag == "ice":
			ekey = "edge_safe"
		elif widths[i] < 6.0:
			ekey = "edge_red" if i % 2 == 0 else "edge_white"
		if not edges.has(ekey):
			var est := SurfaceTool.new()
			est.begin(Mesh.PRIMITIVE_TRIANGLES)
			edges[ekey] = est
		var et: SurfaceTool = edges[ekey]
		var ew := 0.5 if tag == "kit" else 0.24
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
			if key == "invisible":
				mi.visible = false
			else:
				p._all_meshes.append(mi)
			if str(key).begins_with("kside"):
				continue # costados de las piezas del kit (con peralte se tuercen): sin colisión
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
	if pillars and not (kinds[mid_i] in NODRAW) and samples[mid_i].y > 4.0 and seg_idx % 2 == 0:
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



# ---------------------------------------------------------------------------
# TORRE: tramos rectos que suben (rampas empinadas, saltos, escalones, vigas, tablones)
# o bajan (bajadas, caídas), unidos por plataformas de esquina (90° o vuelta en U) dentro
# de una huella chica: la ruta se apila hacia arriba. Muchos tramos tienen un segundo
# carril al lado (saltos o vigas) que llega a la misma esquina.
const T_HALF := 56.0 # cada torre del campo ocupa como máximo un cuadrado de 92 m
const FIELD_HALF := 290.0 # el campo entero (varias torres unidas) cabe en 480 m
const T_PAD_W := 10.0 # plataformas chicas: hay que frenar y girar con precisión
const T_LANE_W := 3.2 # Parte 43 (Edu): aún más delgadas (el carro mide 1,42 m)
const T_ALT_OFF := 6.0
const T_CORNER_R := 9.5
const T_CLEAR_Y := 7.5 # dos pisos que se tapan deben estar al menos así de separados


static var tower_height_base := 500.0
# Decorado del Parkour: 0 = limpio (solo pista, cielo y agua), 1 = estructuras ancladas
# (andamios, vigas bajo la pista, columnas de contenedores), 2 = también lo que flota
static var tower_decor_level := 1
# Pista de un solo tono (propuesta a Edu); false = colores por tramo como antes
static var mono_road := false
# Tramos de enlace que pueden repetirse; los obstáculos salen máximo 2 veces por pista
# y las espirales de hielo (subida y bajada) una sola vez (Edu, Parte 48)
const TW_FILLER := ["rampa", "salto", "escalon", "viga", "viga_curva", "empinada", "escalera", "espiral", "salto_arriba"]
const TW_ONCE := ["espiral_torre", "espiral_bajada", "pared_triple", "bucle"]


static func _tw_capped(t: String, used: Array) -> bool:
	if t == "caida" or t == "travesia":
		return false
	if t in TW_FILLER:
		return false
	if t in TW_ONCE:
		return used.count(t) >= 1
	# Máximo 2 por pista; solo cuando ya salieron todos 2 veces se abre una tercera ronda
	return used.count(t) >= 2 + int(used.size() / 110)


static func generate_tower(rng: RandomNumberGenerator, difficulty: int) -> Dictionary:
	var d := clampi(difficulty, 0, 5)
	# Torre gigante (pedido de Edu): de 1000 m a ~1400 m según el mundo. Los elevadores de
	# viento suben los pisos grandes; entre uno y otro, tramos de precisión.
	# Parte 48 (Edu): la mitad de alto (~500 m) para que no se repitan tramos ni aburra
	var target_h := tower_height_base + 10.0 * float(d)
	var w := {
		"samples": PackedVector3Array([Vector3(0.0, 0.0, -START_LEN)]),
		"kinds": PackedInt32Array(),
		"widths": PackedFloat32Array(),
		"grades": PackedFloat32Array(),
		"heading": 0.0,
		"hops": [],
		"movers": [],
		"loops": [],
		"tubes": [],
		"walls": [],
		"boosts": [],
		"spiral_towers": [],
		"phantom": [],
		"recent": [],
		"tags": {},
		"banks": {},
		"tag_now": "",
		"bank_now": 0.0,
		"ice": [],
		"tires": [],
	}
	var checkpoints: Array[int] = []
	var branches: Array = []
	var occ: Array = [] # [Vector3 pos, ancho]
	_tw_seg_run(w, 6, Kind.FLAT, ENTRY_WIDTH, 0.0)
	for q in (w["samples"] as PackedVector3Array):
		occ.append([q, ENTRY_WIDTH])
	var corners := 0
	var stall := 0
	var last_type := ""
	var spin := 1.0 if rng.randf() < 0.5 else -1.0
	var ext_min := Vector2(0.0, -START_LEN)
	var ext_max := Vector2(0.0, -START_LEN)
	var history: Array = [] # para retroceder cuando la torre queda encerrada
	var iters := 0
	# Campo de obra (imagen de Edu): la ruta sube enrollada en una torre unas cuantas esquinas
	# y luego cruza por una viga larga y angosta (con un salto en medio) hasta la siguiente torre.
	var hub_min := Vector2(0.0, -START_LEN)
	var hub_max := Vector2(0.0, -START_LEN)
	var hub_y0 := 0.0
	var hub_corners := 0
	var hub_goal := rng.randi_range(5, 8)
	var hubs: Array = []
	while (w["samples"] as PackedVector3Array)[(w["samples"] as PackedVector3Array).size() - 1].y < target_h and iters < 6000:
		gen_progress = maxf(gen_progress, clampf((w["samples"] as PackedVector3Array)[(w["samples"] as PackedVector3Array).size() - 1].y / target_h, 0.0, 0.99))
		iters += 1
		if stall >= 24:
			if history.is_empty():
				break
			# Callejón sin salida: deshacer los dos últimos tramos y probar otra cosa
			var back: Array = history.pop_back()
			if not history.is_empty() and stall >= 24:
				back = history.pop_back()
			w = back[0]
			occ = back[1]
			ext_min = back[2]
			ext_max = back[3]
			corners = back[4]
			spin = back[5]
			checkpoints = back[6]
			last_type = back[7]
			hub_min = back[8]
			hub_max = back[9]
			hub_y0 = back[10]
			hub_corners = back[11]
			hub_goal = back[12]
			hubs = back[13]
			stall = 0
			continue
		var trial := w.duplicate(true)
		var from := (trial["samples"] as PackedVector3Array).size()
		var m := rng.randi_range(12, 18)
		# Todo se sube manejando (Edu: estilo carreras de parkour personalizadas, sin elevadores)
		var types := ["rampa", "salto", "escalon", "viga", "viga_curva", "empinada", "escalera", "espiral",
			"salto_arriba",
			# Piezas del asset de Edu y del kit de pista como parte de la pista
			"contenedores", "contenedores_diag", "salto_contenedor", "vigas_l", "contenedor_movil",
			"pendulos", "bucle", "tubo", "contenedores_diag", "vigas_l", "pendulos", "bucle", "tubo",
			# Parte 39: más difícil (saltos encadenados, espirales de bajada con hielo)
			"saltos", "saltos", "espiral_bajada", "espiral_bajada",
			# Piezas del kit de pista de Edu: asfalto con bordillos rojo/blanco
			"curva_peraltada", "subida_45", "chicane", "curva_l", "horquilla",
			"curva_peraltada", "chicane", "horquilla",
			# Parte 46 (Edu): tramos de vigas entre plataformas, espiral alta de hielo, pared a 90°
			"vigas_plataformas", "vigas_plataformas", "espiral_torre", "pared_90", "pared_triple",
			"pared_triple", "mega_saltos", "mega_saltos",
			"salto_diagonal", "salto_diagonal", "rejillas", "rejillas", "islas", "islas",
			"bloques", "bloques", "discos", "discos", "cubos_cristal"]
		if (w["spiral_towers"] as Array).size() >= 2:
			types.erase("espiral_torre")
		if not debug_types.is_empty():
			types = debug_types.duplicate()
		var cur_y: float = (trial["samples"] as PackedVector3Array)[from - 1].y
		if cur_y > 12.0 and rng.randf() < 0.35:
			types.append("caida")
		if d >= 2:
			types.append("salto")
			types.append("escalon")
		var t: String = types[rng.randi_range(0, types.size() - 1)]
		# Variedad: no repetir ninguno de los últimos 22 tramos
		var tries_t := 0
		var used: Array = trial.get("run_log", [])
		while ((t in (trial["recent"] as Array) and not t in TW_FILLER) or _tw_capped(t, used) or t == last_type) and tries_t < 80:
			t = types[rng.randi_range(0, types.size() - 1)]
			tries_t += 1
		if _tw_capped(t, used) or t == last_type:
			# El enlace menos usado hasta ahora (que no se repita siempre el mismo)
			var best_n := 99999
			for ft in TW_FILLER:
				var n := used.count(ft) * 10 + rng.randi_range(0, 9 + stall * 20)
				if ft != last_type and n < best_n:
					best_n = n
					t = ft
		if hub_corners >= hub_goal and last_type != "travesia":
			t = "travesia"
		if t == last_type:
			stall += 1
			continue
		var y_start := (trial["samples"] as PackedVector3Array)[from - 1].y
		trial["phantom"] = []
		_tw_run(trial, rng, t, m, d)
		trial["tag_now"] = ""
		trial["bank_now"] = 0.0
		var rec: Array = trial["recent"]
		rec.append(t)
		if not trial.has("run_log"):
			trial["run_log"] = []
		(trial["run_log"] as Array).append(t)
		# Parte 46 (Edu: "que siempre salgan nuevos obstáculos"): ningún tramo se repite hasta
		# que hayan salido casi todos los demás (memoria de 22 de ~40 tipos)
		while rec.size() > 22:
			rec.pop_front()
		var run_end := (trial["samples"] as PackedVector3Array).size()
		# Esquina
		# Casi siempre se gira hacia el mismo lado (espiral); a veces vuelta en U o al revés
		var roll := rng.randf()
		var side := spin
		var ang := 90.0
		if roll > 0.85:
			ang = 180.0
		elif roll > 0.72:
			side = -spin
		_tw_seg_run(trial, 2, Kind.CHECKPOINT, T_PAD_W, 0.0)
		_tw_arc(trial, T_CORNER_R, ang, side, Kind.CHECKPOINT, T_PAD_W)
		_tw_seg_run(trial, 4, Kind.CHECKPOINT, T_PAD_W, 0.0) # salida recta para alinearse
		# Validar: dentro de la huella y sin chocar con pisos anteriores
		var ok := true
		var ss: PackedVector3Array = trial["samples"]
		var ww: PackedFloat32Array = trial["widths"]
		# Solo se comparan los pisos viejos que están a una altura parecida a la del tramo nuevo
		var ty0 := INF
		var ty1 := -INF
		for i in range(from, ss.size()):
			ty0 = minf(ty0, ss[i].y)
			ty1 = maxf(ty1, ss[i].y)
		var near: Array[int] = []
		for k in range(0, maxi(0, occ.size() - 4)):
			var oy: float = (occ[k][0] as Vector3).y
			if oy > ty0 - T_CLEAR_Y and oy < ty1 + T_CLEAR_Y:
				near.append(k)
		for i in range(from, ss.size()):
			# Huella máxima de la torre (y nada detrás de la salida)
			if ss[i].z > -START_LEN + 2.0 or maxf(ext_max.x, ss[i].x) - minf(ext_min.x, ss[i].x) > 2.0 * FIELD_HALF or maxf(ext_max.y, ss[i].z) - minf(ext_min.y, ss[i].z) > 2.0 * FIELD_HALF:
				ok = false
				break
			# Huella de la torre actual (la viga de cruce sale de ella a propósito)
			if t != "travesia" and (maxf(hub_max.x, ss[i].x) - minf(hub_min.x, ss[i].x) > 2.0 * T_HALF or maxf(hub_max.y, ss[i].z) - minf(hub_min.y, ss[i].z) > 2.0 * T_HALF):
				ok = false
				break
			var wi: float = ww[mini(i - 1, ww.size() - 1)]
			var excl := 18 if i - from < 9 else 4
			var klim := occ.size() - excl
			for k in near:
				if k >= klim:
					break
				var o: Array = occ[k]
				var q: Vector3 = o[0]
				if Vector2(ss[i].x - q.x, ss[i].z - q.z).length() < (wi + float(o[1])) * 0.5 + 1.0 and absf(ss[i].y - q.y) < T_CLEAR_Y:
					ok = false
					break
			if not ok:
				break
		if ok:
			for ph in (trial["phantom"] as Array):
				var pq: Vector3 = ph[0]
				for k in near_all(occ, pq, float(ph[1]), occ.size() - 4):
					ok = false
					break
				if not ok:
					break
		if ok and t == "travesia":
			# La viga tiene que llevar lejos: la siguiente torre queda separada de esta
			var hc := (hub_min + hub_max) * 0.5
			var pe := ss[run_end - 1]
			if Vector2(pe.x - hc.x, pe.z - hc.y).length() < T_HALF + 18.0:
				ok = false
		var lift_info := {}
		if ok and t == "elevador":
			# La columna de aire tiene que estar libre de pisos viejos de abajo a arriba
			var kk: PackedInt32Array = trial["kinds"]
			var pa := -1
			for q in range(from - 1, kk.size()):
				if kk[q] == Kind.LIFTPAD:
					pa = q
					break
			if pa >= 0:
				var pc := (ss[pa] + ss[pa + 4]) * 0.5
				var top_y := ss[pa + 6].y
				lift_info = {"c": pc, "top": top_y, "land": pa + 6}
				for o in occ:
					var q: Vector3 = o[0]
					if Vector2(q.x - pc.x, q.z - pc.z).length() < LIFT_R + float(o[1]) * 0.5 + 2.0 and q.y > pc.y + 1.0 and q.y < top_y + T_CLEAR_Y:
						ok = false
						break
		if not ok:
			stall += 1
			continue
		# Segundo carril (opcional) al lado del tramo
		var alt := {}
		if false: # una sola ruta (sin carriles alternos)
			var a_side := 1.0 if rng.randf() < 0.5 else -1.0
			alt = _tw_alt_lane(rng, ss, from - 1, run_end - 1, a_side, d)
			if not alt.is_empty():
				# El carril alterno tampoco puede chocar con pisos anteriores
				var asmp: PackedVector3Array = alt["samples"]
				for q in range(3, asmp.size() - 3):
					for k in range(0, maxi(0, occ.size() - 18)):
						var oq: Vector3 = occ[k][0]
						if Vector2(asmp[q].x - oq.x, asmp[q].z - oq.z).length() < (4.4 + float(occ[k][1])) * 0.5 + 1.0 and absf(asmp[q].y - oq.y) < T_CLEAR_Y:
							alt = {}
							break
					if alt.is_empty():
						break
		history.append([w, occ.duplicate(), ext_min, ext_max, corners, spin, checkpoints.duplicate(), last_type, hub_min, hub_max, hub_y0, hub_corners, hub_goal, hubs.duplicate(true)])
		w = trial
		for i in range(from, ss.size()):
			occ.append([ss[i], float(ww[mini(i - 1, ww.size() - 1)])])
			ext_min = Vector2(minf(ext_min.x, ss[i].x), minf(ext_min.y, ss[i].z))
			ext_max = Vector2(maxf(ext_max.x, ss[i].x), maxf(ext_max.y, ss[i].z))
		# Volumen extra ocupado (bucles, péndulos): va antes del tramo nuevo para no contar como "lo último"
		var ins_ph := occ.size() - (ss.size() - from)
		for ph in (trial["phantom"] as Array):
			occ.insert(ins_ph, ph)
			ins_ph += 1
		if not lift_info.is_empty():
			# Checkpoint en el aterrizaje del elevador y la columna marcada como ocupada
			checkpoints.append(int(lift_info["land"]) + 3)
			var col_c: Vector3 = lift_info["c"]
			var ins := occ.size() - (ss.size() - from)
			var yy := col_c.y + 4.0
			while yy < float(lift_info["top"]) - 8.0:
				occ.insert(ins, [Vector3(col_c.x, yy, col_c.z), LIFT_R * 2.0])
				ins += 1
				yy += 5.0
		if not alt.is_empty():
			alt["at"] = from - 1
			branches.append(alt)
			# Se insertan antes del tramo recién agregado (así no cuentan como "lo último")
			var ins_at := occ.size() - (ss.size() - from)
			for q in (alt["samples"] as PackedVector3Array):
				occ.insert(ins_at, [q, 4.4])
				ins_at += 1
		if t == "travesia":
			hubs.append({"min": hub_min, "max": hub_max, "y0": hub_y0, "y1": y_start})
			var pe2 := ss[run_end - 1]
			hub_min = Vector2(pe2.x, pe2.z)
			hub_max = hub_min
			for i in range(run_end - 1, ss.size()):
				hub_min = Vector2(minf(hub_min.x, ss[i].x), minf(hub_min.y, ss[i].z))
				hub_max = Vector2(maxf(hub_max.x, ss[i].x), maxf(hub_max.y, ss[i].z))
			hub_y0 = pe2.y
			hub_corners = 0
			hub_goal = rng.randi_range(5, 8)
		else:
			for i in range(from, ss.size()):
				hub_min = Vector2(minf(hub_min.x, ss[i].x), minf(hub_min.y, ss[i].z))
				hub_max = Vector2(maxf(hub_max.x, ss[i].x), maxf(hub_max.y, ss[i].z))
			hub_corners += 1
		corners += 1
		if ang > 100.0:
			spin = -spin
		if corners % 2 == 0 or t == "travesia":
			checkpoints.append(run_end + 3)
		last_type = t
		stall = 0
	if (w["samples"] as PackedVector3Array)[(w["samples"] as PackedVector3Array).size() - 1].y < target_h * 0.8:
		if OS.has_environment("TW_DEBUG"):
			print("tower stuck at ", (w["samples"] as PackedVector3Array)[(w["samples"] as PackedVector3Array).size() - 1].y, " corners ", corners)
		return {}
	# Cima: recta final hacia la meta (que no choque con nada)
	var fin := w.duplicate(true)
	var f0 := (fin["samples"] as PackedVector3Array).size()
	_tw_seg_run(fin, END_RESERVE, Kind.SUMMIT, 10.5, 0.0)
	var fs: PackedVector3Array = fin["samples"]
	for i in range(f0, fs.size()):
		for k in range(0, maxi(0, occ.size() - (18 if i - f0 < 9 else 4))):
			var q: Vector3 = occ[k][0]
			if Vector2(fs[i].x - q.x, fs[i].z - q.z).length() < (10.5 + float(occ[k][1])) * 0.5 + 1.0 and absf(fs[i].y - q.y) < T_CLEAR_Y:
				return {}
	w = fin
	var samples: PackedVector3Array = w["samples"]
	var kinds: PackedInt32Array = w["kinds"]
	var widths: PackedFloat32Array = w["widths"]
	var n := samples.size()
	kinds.append(kinds[kinds.size() - 1])
	widths.append(widths[widths.size() - 1])
	for j in range(mini(8, n)):
		samples[n - 1 - j].y += 0.02 * (1.0 - float(j) / 8.0)
	# Checkpoints válidos: con 3 muestras de plataforma a cada lado
	var cps: Array[int] = []
	for c in checkpoints:
		if c + 3 < n - END_RESERVE:
			cps.append(c)
	hubs.append({"min": hub_min, "max": hub_max, "y0": hub_y0, "y1": samples[n - 1].y})
	return {"samples": samples, "kinds": kinds, "widths": widths, "checkpoints": cps, "hops": w["hops"], "branches": branches, "tower": true, "hubs": hubs, "movers": w["movers"], "loops": w["loops"], "tubes": w["tubes"], "walls": w["walls"], "boosts": w["boosts"], "spiral_towers": w["spiral_towers"], "tags": w["tags"], "banks": w["banks"], "ice": w["ice"], "tires": w["tires"], "run_log": w.get("run_log", [])}


static func build_tube(samples: PackedVector3Array, a: int, b: int) -> Node3D:
	# Tubo cerrado alrededor de la ruta (anillos cada muestra). Colisión por dentro.
	var root := StaticBody3D.new()
	root.collision_layer = 1
	root.collision_mask = 0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 14
	var r := 3.6
	var rings := []
	for i in range(a, b + 1):
		var f := RaceTrackBuilder.frame_at(samples, i)
		var c := f.origin + f.basis.y * (r - 0.6)
		var ring := []
		for k in range(seg):
			var ang := TAU * float(k) / float(seg)
			ring.append(c + f.basis.x * cos(ang) * r * 1.05 + f.basis.y * sin(ang) * r)
		rings.append(ring)
	for i in range(rings.size() - 1):
		for k in range(seg):
			var p00: Vector3 = rings[i][k]
			var p01: Vector3 = rings[i][(k + 1) % seg]
			var p10: Vector3 = rings[i + 1][k]
			var p11: Vector3 = rings[i + 1][(k + 1) % seg]
			# Solo la parte de arriba y los lados (el piso es la ruta)
			var ang2 := TAU * (float(k) + 0.5) / float(seg)
			if sin(ang2) < -0.55:
				continue
			for v in [p00, p10, p11, p00, p11, p01]:
				st.add_vertex(v)
	st.generate_normals()
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var m := _stripe_mat(Color(1.0, 0.55, 0.1), Color(0.95, 0.95, 0.95), 0.25)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1, 1, 1, 0.55)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	var col := CollisionShape3D.new()
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(mesh.get_faces())
	col.shape = sh
	root.add_child(col)
	return root


static func near_all(occ: Array, q: Vector3, wq: float, limit: int) -> Array:
	# Entradas de occ (hasta limit) que chocan con el punto q de ancho wq
	var out := []
	for k in range(0, maxi(0, limit)):
		var o: Array = occ[k]
		var p: Vector3 = o[0]
		if absf(p.y - q.y) < T_CLEAR_Y and Vector2(p.x - q.x, p.z - q.z).length() < (wq + float(o[1])) * 0.5 + 1.0:
			out.append(k)
			break
	return out


static func _tw_push(w: Dictionary, kind: int, width: float, dy: float) -> void:
	var smp: PackedVector3Array = w["samples"]
	var p := smp[smp.size() - 1] + _dir(w["heading"]) * STEP
	p.y = smp[smp.size() - 1].y + dy
	_push(w, p, kind, width, 0.0)


static func _tw_wall(w: Dictionary, sdw: float, rw: float) -> void:
	# Media vuelta (180°) sobre una pared que se inclina hasta 90° (TrackPiece.add_wall_ride)
	var smp_w: PackedVector3Array = w["samples"]
	var w0 := smp_w[smp_w.size() - 1]
	var dir_w := _dir(w["heading"])
	var right_w := Vector3(-dir_w.z, 0.0, dir_w.x)
	(w["walls"] as Array).append({"pos": w0, "fwd": dir_w, "side": sdw, "r": rw, "w": 6.0})
	var cw := w0 + right_w * sdw * rw
	var nseg := int(round(PI * rw / STEP))
	for q in range(1, nseg + 1):
		var ph := PI * float(q) / float(nseg)
		var o := -right_w * sdw * cos(ph) + dir_w * sin(ph)
		_push(w, cw + o * rw, Kind.LOOPGAP, 0.0, 0.0)
	w["heading"] = float(w["heading"]) + 180.0


static func _tw_boost(w: Dictionary, back: int) -> void:
	# Turbo en el piso, "back" muestras antes de la última
	var smp: PackedVector3Array = w["samples"]
	var bi := smp.size() - 1 - back
	var fb := RaceTrackBuilder.frame_at(smp, bi)
	var fv := -fb.basis.z
	fv.y = 0.0
	(w["boosts"] as Array).append({"pos": smp[bi], "fwd": fv.normalized()})


static func _tw_seg_run(w: Dictionary, count: int, kind: int, width: float, grade: float) -> void:
	for _k in range(count):
		_tw_push(w, kind, width, grade * STEP)


static func _tw_arc(w: Dictionary, radius: float, angle_deg: float, side: float, kind: int, width: float) -> void:
	var steps := maxi(2, int(round(deg_to_rad(angle_deg) * radius / STEP)))
	var dh := angle_deg / float(steps) * side
	for _k in range(steps):
		var smp: PackedVector3Array = w["samples"]
		w["heading"] = float(w["heading"]) + dh * 0.5
		var p := smp[smp.size() - 1] + _dir(w["heading"]) * STEP
		p.y = smp[smp.size() - 1].y
		w["heading"] = float(w["heading"]) + dh * 0.5
		_push(w, p, kind, width, 0.0)


static func _tw_arc_grade(w: Dictionary, radius: float, angle_deg: float, side: float, kind: int, width: float, grade: float) -> void:
	var steps := maxi(2, int(round(deg_to_rad(angle_deg) * radius / STEP)))
	var dh := angle_deg / float(steps) * side
	for _k in range(steps):
		var smp: PackedVector3Array = w["samples"]
		w["heading"] = float(w["heading"]) + dh * 0.5
		var p := smp[smp.size() - 1] + _dir(w["heading"]) * STEP
		p.y = smp[smp.size() - 1].y + grade * STEP
		w["heading"] = float(w["heading"]) + dh * 0.5
		_push(w, p, kind, width, 0.0)


static func _tw_run(w: Dictionary, rng: RandomNumberGenerator, t: String, m: int, d: int) -> void:
	var lw := T_LANE_W - 0.15 * float(d)
	match t:
		"rampa":
			_tw_seg_run(w, m, Kind.RAMP, lw, rng.randf_range(0.19, 0.23 + 0.006 * float(d)))
		"salto":
			_tw_seg_run(w, 6, Kind.FLAT, lw + 0.8, 0.04)
			_tw_seg_run(w, 2, Kind.KICK, lw + 0.8, KICK_GRADE)
			var top: float = (w["samples"] as PackedVector3Array)[(w["samples"] as PackedVector3Array).size() - 1].y
			_tw_push(w, Kind.GAP, 0.0, 0.0)
			_tw_push(w, Kind.GAP, 0.0, -LAND_DROP)
			_tw_seg_run(w, 4, Kind.LAND, lw + 0.3, 0.0)
			_tw_seg_run(w, maxi(2, m - 14), Kind.RAMP, lw, 0.14)
		"escalon":
			_tw_seg_run(w, 6, Kind.RAMP, lw, 0.1)
			_tw_push(w, Kind.STEPGAP, 0.0, STEP_RISE)
			(w["hops"] as Array).append((w["kinds"] as PackedInt32Array).size())
			_tw_seg_run(w, maxi(3, m - 7), Kind.RAMP, lw, 0.12)
		"viga":
			_tw_seg_run(w, 5, Kind.RAMP, lw, 0.06) # entrada para alinearse después de la esquina
			_tw_seg_run(w, m - 5, Kind.BEAM, 2.8 - 0.05 * float(d), 0.12)
		"viga_curva":
			# Viga angosta que dobla: hay que girar sin salirse
			var bw := 2.9 - 0.05 * float(d)
			_tw_seg_run(w, 3, Kind.RAMP, lw, 0.06)
			_tw_seg_run(w, 4, Kind.BEAM, bw, 0.1)
			var sd := 1.0 if rng.randf() < 0.5 else -1.0
			_tw_arc_grade(w, rng.randf_range(12.0, 16.0), rng.randf_range(35.0, 55.0), sd, Kind.BEAM, bw, 0.08)
			_tw_arc_grade(w, rng.randf_range(12.0, 16.0), rng.randf_range(35.0, 55.0), -sd, Kind.BEAM, bw, 0.08)
			_tw_seg_run(w, 3, Kind.BEAM, bw, 0.08)
		"tablones":
			var k := 0
			while k + 5 <= m:
				_tw_seg_run(w, 4, Kind.PLANK, 3.3 - 0.06 * float(d), 0.17)
				_tw_push(w, Kind.PGAP, 0.0, -PLANK_DROP)
				k += 5
			_tw_seg_run(w, maxi(2, m - k), Kind.PLANK, 3.3 - 0.06 * float(d), 0.12)
		"contenedores":
			# Cruzar de contenedor en contenedor (Parte 39: más separados y angostos, pasada milimétrica)
			var cw := 2.8 - 0.04 * float(d)
			_tw_seg_run(w, 3, Kind.RAMP, lw, 0.1)
			var k2 := 0
			while k2 + 6 <= m + 4:
				_tw_seg_run(w, 5, Kind.CONT, cw, 0.12)
				_tw_push(w, Kind.PGAP, 0.0, -0.5) # 4 m de vacío entre contenedores
				k2 += 6
			_tw_seg_run(w, 3, Kind.CONT, cw, 0.1)
		"salto_contenedor":
			# Salto calculado: trampolín a un contenedor (Parte 39: 12 m de vacío); de ahí a otro más abajo
			_tw_seg_run(w, 8, Kind.FLAT, lw + 0.6, 0.03)
			_tw_seg_run(w, 2, Kind.KICK, lw + 0.6, KICK_GRADE)
			# Parte 46 (Edu: "más lejos, ya tenemos un salto adicional"): 20 m de vacío; con el
			# mini-salto (Shift/F) justo en la punta del trampolín se llega con margen
			for gy in [0.0, -0.2, -0.3, -0.4, -0.4, -0.4, -0.4, -0.4, -0.5, -0.5]:
				_tw_push(w, Kind.GAP, 0.0, gy)
			_tw_seg_run(w, 6, Kind.CONT, 3.6 - 0.05 * float(d), 0.0)
			# Parte 46 (Edu: "más containers para saltar entre ellos, 4 o 5"): cadena de
			# contenedores separados por 4 m de vacío, cada uno un poco más abajo; se pasan con velocidad o con el mini-salto
			var ncs := rng.randi_range(3, 4)
			for q in range(ncs):
				_tw_push(w, Kind.PGAP, 0.0, -0.4)
				_tw_push(w, Kind.PGAP, 0.0, -0.4)
				var cwq := 3.3 - 0.05 * float(d) - 0.1 * float(q % 2)
				_tw_seg_run(w, 4, Kind.CONT, cwq, 0.04)
			_tw_seg_run(w, 3, Kind.RAMP, lw, 0.1)
		"vigas_l":
			# Vigas I con cruces en L: curvas de 90° muy cerradas, sin plataforma
			var iw := 3.2 - 0.05 * float(d)
			var sd3 := 1.0 if rng.randf() < 0.5 else -1.0
			_tw_seg_run(w, 4, Kind.RAMP, lw, 0.06)
			_tw_seg_run(w, 5, Kind.IBEAM, iw, 0.1)
			_tw_arc_grade(w, 6.5, 90.0, sd3, Kind.IBEAM, iw + 0.7, 0.02)
			_tw_seg_run(w, 8, Kind.IBEAM, iw, 0.08)
			_tw_arc_grade(w, 6.5, 90.0, -sd3, Kind.IBEAM, iw + 0.7, 0.02)
			_tw_seg_run(w, 10, Kind.IBEAM, iw + 0.3, 0.06)
			_tw_seg_run(w, 4, Kind.RAMP, lw, 0.05) # respiro antes de la esquina
		"contenedor_movil":
			# Contenedores que cruzan la ruta de izquierda a derecha: hay que medir el paso
			var mw := lw + 0.6
			_tw_seg_run(w, 4, Kind.RAMP, lw, 0.08)
			var smp0: PackedVector3Array = w["samples"]
			var start_i := smp0.size()
			_tw_seg_run(w, 18, Kind.FLAT, mw, 0.05)
			var smp1: PackedVector3Array = w["samples"]
			for q in [start_i + 5, start_i + 13]:
				var fq := RaceTrackBuilder.frame_at(smp1, q)
				(w["movers"] as Array).append({"pos": smp1[q], "right": fq.basis.x, "fwd": -fq.basis.z,
					"amp": mw * 0.5 + 4.2, "period": rng.randf_range(3.2, 4.0) - 0.08 * float(d), "phase": rng.randf() * TAU})
		"contenedores_diag":
			# Parte 46 (Edu: "en zigzag pero esquinados en forma de L"): cada contenedor arranca
			# en la punta del anterior a 90°, alternando lado (escalera ┐└┐└). Hay que frenar
			# casi del todo en cada esquina y girar encima del contenedor.
			var cw2 := 3.0 - 0.05 * float(d)
			_tw_seg_run(w, 4, Kind.RAMP, lw, 0.08)
			var zz := 1.0 if rng.randf() < 0.5 else -1.0
			for q in range(5 + mini(2, d / 2)):
				_tw_seg_run(w, 5, Kind.CONT, cw2, 0.07)
				w["tag_now"] = "lcorner"
				_tw_arc_grade(w, 2.0, 90.0, zz, Kind.CONT, cw2 + 1.0, 0.0)
				w["tag_now"] = ""
				zz = -zz
			_tw_seg_run(w, 4, Kind.CONT, cw2, 0.06)
			_tw_seg_run(w, 3, Kind.RAMP, lw, 0.06)
		"vigas_plataformas":
			# Varias vigas angostas entre plataformas elevadas; en algunas plataformas hay que
			# girar 90° (frenar, girar y apuntar a la siguiente viga)
			var vb := 2.3 - 0.04 * float(d)
			var sdv := 1.0 if rng.randf() < 0.5 else -1.0
			_tw_seg_run(w, 3, Kind.RAMP, lw, 0.06)
			var nv := rng.randi_range(4, 5)
			for q in range(nv):
				w["tag_now"] = "vplat"
				_tw_seg_run(w, 3, Kind.FLAT, 6.5, 0.0)
				if q > 0 and rng.randf() < 0.6:
					_tw_arc_grade(w, 3.0, 90.0, sdv, Kind.FLAT, 7.5, 0.0)
					sdv = -sdv
				w["tag_now"] = ""
				_tw_seg_run(w, rng.randi_range(5, 7), Kind.BEAM, vb, 0.1)
			w["tag_now"] = "vplat"
			_tw_seg_run(w, 3, Kind.FLAT, 6.5, 0.0)
			w["tag_now"] = ""
			_tw_seg_run(w, 3, Kind.RAMP, lw, 0.06)
		"espiral_torre":
			# Espiral alta de 3 vueltas, angosta y congelada, alrededor de una torre de andamio
			var sdt := 1.0 if rng.randf() < 0.5 else -1.0
			var rt := 11.0
			_tw_seg_run(w, 3, Kind.RAMP, lw, 0.05)
			var smp_t: PackedVector3Array = w["samples"]
			var st0 := smp_t[smp_t.size() - 1]
			var dir_t := _dir(w["heading"])
			var right_t := Vector3(-dir_t.z, 0.0, dir_t.x)
			var ctr := st0 + right_t * sdt * rt
			var ice_t := smp_t.size() - 1
			w["tag_now"] = "ice"
			_tw_arc_grade(w, rt, rng.randf_range(1000.0, 1100.0), sdt, Kind.RAMP, lw + 0.3, 0.125)
			w["tag_now"] = ""
			var smp_t2: PackedVector3Array = w["samples"]
			(w["ice"] as Array).append([ice_t, smp_t2.size() - 1])
			(w["spiral_towers"] as Array).append({"c": ctr, "y0": st0.y, "y1": smp_t2[smp_t2.size() - 1].y})
			_tw_seg_run(w, 6, Kind.RAMP, lw + 1.0, 0.02)
		"pared_90":
			# Media vuelta por una pared vertical (90°): llegar rápido y sostenerse con el volante
			_tw_seg_run(w, 12, Kind.FLAT, lw + 0.8, 0.0)
			_tw_boost(w, 5)
			_tw_wall(w, 1.0 if rng.randf() < 0.5 else -1.0, 12.0)
			_tw_seg_run(w, 6, Kind.FLAT, lw + 0.8, 0.0)
		"pared_triple":
			# Parte 46 (Edu: "3 seguidas"): tres paredes a 90° encadenadas en serpentina; entre
			# una y otra hay un turbo corto para volver a tener velocidad
			var sdw3 := 1.0 if rng.randf() < 0.5 else -1.0
			_tw_seg_run(w, 12, Kind.FLAT, lw + 0.8, 0.0)
			_tw_boost(w, 5)
			for q in range(3):
				_tw_wall(w, sdw3, 11.0)
				if q < 2:
					_tw_seg_run(w, 7, Kind.FLAT, lw + 0.8, 0.0)
					_tw_boost(w, 4)
				sdw3 = -sdw3
			_tw_seg_run(w, 6, Kind.FLAT, lw + 0.8, 0.0)
		"mega_saltos":
			# Parte 46 (Edu: "mega saltos así en subida"): rampas curvas que lanzan el carro a una
			# plataforma 3 m más alta que la punta de la rampa. Sin turbo apenas se llega;
			# con turbo se vuela casi toda la plataforma. 2 o 3 encadenados.
			var mw := lw + 2.2
			var nj := 2 if d < 3 else rng.randi_range(2, 3)
			var sdj := 1.0 if rng.randf() < 0.5 else -1.0
			_tw_seg_run(w, 6, Kind.FLAT, mw, 0.0)
			for q in range(nj):
				_tw_boost(w, 3)
				# Rampa curva de 7° a 31° (más empinada el carro choca con el quiebre)
				for gk in [0.12, 0.24, 0.36, 0.48, 0.6]:
					_tw_push(w, Kind.KICK, mw, gk * STEP)
				for _g in range(8):
					_tw_push(w, Kind.GAP, 0.0, 3.0 / 8.0)
				_tw_seg_run(w, 11, Kind.LAND, mw + 1.0, 0.0)
				if q < nj - 1:
					# Giro de 90° sobre la plataforma para la siguiente rampa
					_tw_arc_grade(w, 7.0, 90.0, sdj, Kind.FLAT, mw + 1.5, 0.0)
					sdj = -sdj
					_tw_seg_run(w, 5, Kind.FLAT, mw, 0.0)
			_tw_seg_run(w, 3, Kind.RAMP, lw, 0.06)
		"salto_diagonal":
			# Parte 46 (Edu: "salto en diagonal y caer preciso"): la rampa dobla mientras sube y
			# lanza el carro de lado hacia una plataforma pequeña. Con turbo se pasa de largo:
			# hay que llegar a 70-90 km/h y apuntar.
			var dw := lw + 0.6
			var sdd := 1.0 if rng.randf() < 0.5 else -1.0
			var ndj := 1 if d < 2 else 2
			_tw_seg_run(w, 8, Kind.FLAT, dw, 0.0)
			for q in range(ndj):
				for gk in [0.12, 0.24, 0.36]:
					_tw_arc_grade(w, 18.0, 10.0, sdd, Kind.KICK, dw + 0.4, gk)
				for _g in range(5):
					_tw_push(w, Kind.GAP, 0.0, 0.0)
				w["tag_now"] = "dplat"
				_tw_seg_run(w, 5, Kind.LAND, 5.0, 0.0)
				w["tag_now"] = ""
				sdd = -sdd
				if q < ndj - 1:
					_tw_arc_grade(w, 5.0, 60.0, sdd, Kind.FLAT, 5.0, 0.0)
					_tw_seg_run(w, 5, Kind.FLAT, dw, 0.0)
			_tw_arc_grade(w, 5.0, 30.0, sdd, Kind.FLAT, 5.0, 0.0)
			_tw_seg_run(w, 3, Kind.RAMP, lw, 0.06)
		"rejillas":
			# Parte 46: rejillas de metal o paneles de cristal que se caen medio segundo después
			# de pisarlas (vuelven a los 4 s). No hay que frenar encima.
			var gw := lw + 0.4
			var style := "cristal" if rng.randf() < 0.5 else "rejilla"
			_tw_seg_run(w, 4, Kind.FLAT, gw, 0.0)
			var smp_g: PackedVector3Array = w["samples"]
			var g0 := smp_g.size()
			var ng := rng.randi_range(7, 11)
			for _g in range(ng * 2):
				_tw_push(w, Kind.GAP, 0.0, 0.0)
			_tw_seg_run(w, 4, Kind.FLAT, gw, 0.0)
			var smp_g2: PackedVector3Array = w["samples"]
			for j in range(ng):
				var ci := g0 - 1 + 2 * j # la muestra antes del primer hueco es donde termina el piso
				var fg := RaceTrackBuilder.frame_at(smp_g2, ci)
				(w["movers"] as Array).append({"kind": style, "pos": smp_g2[ci], "fwd": -fg.basis.z,
					"w": gw, "len": 3.92, "delay": 0.55 - 0.03 * float(d), "idx": j,
					"amp": 0.0, "period": 1.0, "phase": 0.0})
		"islas":
			# Parte 46: la carretera cruza islas flotantes de roca con cascada; entre isla e isla
			# hay un salto corto (trampolín y aterrizaje sobre la siguiente)
			var iw2 := lw + 1.0
			var nis := rng.randi_range(3, 4)
			for q in range(nis):
				w["tag_now"] = "isla"
				if q > 0 and rng.randf() < 0.5:
					_tw_arc_grade(w, 9.0, 45.0, 1.0 if rng.randf() < 0.5 else -1.0, Kind.FLAT, iw2, 0.04)
				_tw_seg_run(w, 4, Kind.FLAT, iw2, 0.04)
				w["tag_now"] = ""
				if q < nis - 1:
					_tw_seg_run(w, 2, Kind.KICK, iw2, KICK_GRADE)
					for gy in [0.0, -0.2, -0.3, -0.4]:
						_tw_push(w, Kind.GAP, 0.0, gy)
					w["tag_now"] = "isla"
					_tw_seg_run(w, 3, Kind.LAND, iw2 + 0.6, 0.0)
					w["tag_now"] = ""
			_tw_seg_run(w, 3, Kind.RAMP, lw, 0.06)
		"bloques":
			# Parte 46 (imágenes de Edu): bloques a cuadros de colores flotando a distintas
			# alturas; de uno a otro se baja, se sube con el mini-salto o se salta con trampolín
			var bw2 := 5.0 - 0.1 * float(d)
			_tw_seg_run(w, 3, Kind.FLAT, lw, 0.0)
			var nbk := rng.randi_range(6, 8)
			var last_how := -1
			for q in range(nbk):
				w["tag_now"] = "bloque"
				_tw_seg_run(w, 3, Kind.FLAT, bw2, 0.0)
				w["tag_now"] = ""
				if q == nbk - 1:
					break
				# Parte 46b (Edu se quedó trabado contra un bloque más alto): ya no hay bloques
				# más altos que haya que subir con el mini-salto; se baja o se salta con trampolín
				var how := 0 if rng.randf() < 0.45 else 2
				last_how = how
				if how == 0:
					_tw_push(w, Kind.GAP, 0.0, -0.7)
				elif how == 1:
					_tw_push(w, Kind.STEPGAP, 0.0, STEP_RISE)
					(w["hops"] as Array).append((w["kinds"] as PackedInt32Array).size())
				else:
					_tw_push(w, Kind.KICK, bw2, KICK_GRADE * STEP)
					_tw_push(w, Kind.GAP, 0.0, 0.0)
					_tw_push(w, Kind.GAP, 0.0, -0.3)
			_tw_seg_run(w, 3, Kind.RAMP, lw, 0.06)
		"discos":
			# Discos a cuadros colgando de cables: saltar de disco en disco y caer en la diana
			var nds := rng.randi_range(3, 5)
			_tw_seg_run(w, 8, Kind.FLAT, lw + 0.4, 0.0)
			for q in range(nds):
				_tw_seg_run(w, 2, Kind.KICK, lw + 0.4 if q == 0 else 4.0, KICK_GRADE)
				for gy in [0.0, -0.2, -0.4]:
					_tw_push(w, Kind.GAP, 0.0, gy)
				if q < nds - 1:
					w["tag_now"] = "disco"
					_tw_seg_run(w, 2, Kind.LAND, 4.0, 0.0)
					w["tag_now"] = ""
			w["tag_now"] = "dplat"
			_tw_seg_run(w, 4, Kind.LAND, 6.0, 0.0)
			w["tag_now"] = ""
			_tw_seg_run(w, 3, Kind.RAMP, lw, 0.06)
		"cubos_cristal":
			# Túnel de cubos de cristal con neón, con una chicana adentro
			var cwd := lw + 0.6
			w["tag_now"] = "cubos"
			_tw_seg_run(w, 5, Kind.FLAT, cwd, 0.05)
			var sdc := 1.0 if rng.randf() < 0.5 else -1.0
			_tw_arc_grade(w, 10.0, 35.0, sdc, Kind.FLAT, cwd, 0.05)
			_tw_arc_grade(w, 10.0, 35.0, -sdc, Kind.FLAT, cwd, 0.05)
			_tw_seg_run(w, 5, Kind.FLAT, cwd, 0.05)
			w["tag_now"] = ""
			_tw_seg_run(w, 2, Kind.RAMP, lw, 0.06)
		"pendulos":
			# Sección de 6 a 10 bolas de demolición rápidas: medir cada paso
			var pw := lw + 0.4
			_tw_seg_run(w, 4, Kind.RAMP, lw, 0.08)
			var smp2: PackedVector3Array = w["samples"]
			var p0i := smp2.size()
			var np := rng.randi_range(6, 10)
			# Dos filas de péndulos con una curva en medio (una sola fila no cabe en la torre)
			var n1 := np / 2
			_tw_seg_run(w, 4 * n1 + 2, Kind.FLAT, pw, 0.07)
			var smp_a: PackedVector3Array = w["samples"]
			var p1i := smp_a.size()
			_tw_arc_grade(w, 8.0, 90.0, 1.0 if rng.randf() < 0.5 else -1.0, Kind.FLAT, pw + 0.6, 0.03)
			var smp_b: PackedVector3Array = w["samples"]
			var p2i := smp_b.size()
			_tw_seg_run(w, 4 * (np - n1) + 2, Kind.FLAT, pw, 0.07)
			var smp3: PackedVector3Array = w["samples"]
			for j in range(np):
				var q := p0i + 2 + 4 * j if j < n1 else p2i + 2 + 4 * (j - n1)
				var fq2 := RaceTrackBuilder.frame_at(smp3, q)
				(w["movers"] as Array).append({"kind": "pendulo", "pos": smp3[q], "fwd": -fq2.basis.z,
					"amp": 0.95, "period": rng.randf_range(1.8, 2.4) - 0.04 * float(d), "phase": rng.randf() * TAU, "len": 9.0})
				(w["phantom"] as Array).append([smp3[q] + Vector3(0.0, 9.0, 0.0), 14.0])
		"bucle":
			# Bucle vertical (pieza 19 del kit): llegar con velocidad y mantenerse centrado
			_tw_seg_run(w, 14, Kind.FLAT, LOOP_W, 0.0)
			var smp4: PackedVector3Array = w["samples"]
			var e0 := smp4[smp4.size() - 1]
			var dir := _dir(w["heading"])
			var right := Vector3(-dir.z, 0.0, dir.x)
			(w["loops"] as Array).append({"pos": e0, "fwd": dir})
			var nq := 9
			for q in range(1, nq + 1):
				var tt := float(q) / float(nq)
				var sx := LOOP_SHIFT * (3.0 * tt * tt - 2.0 * tt * tt * tt)
				_push(w, e0 + dir * LOOP_LEN * tt + right * sx, Kind.LOOPGAP, 0.0, 0.0)
			# Pista de salida a la altura del bucle
			_tw_seg_run(w, 5, Kind.FLAT, LOOP_W, 0.0)
			for q in range(4):
				(w["phantom"] as Array).append([e0 + dir * 9.0 + right * 4.4 + Vector3(0.0, 4.0 + 4.5 * float(q), 0.0), 18.0])
		"tubo":
			# Tubo cerrado en S (pieza 16 del kit): no te caes, pero hay que salir derecho
			var tw2 := lw + 0.8
			_tw_seg_run(w, 3, Kind.RAMP, lw, 0.08)
			var smp5: PackedVector3Array = w["samples"]
			var ta := smp5.size() - 1
			var sd4 := 1.0 if rng.randf() < 0.5 else -1.0
			_tw_arc_grade(w, 12.0, 70.0, sd4, Kind.RAMP, tw2, 0.14)
			_tw_arc_grade(w, 12.0, 70.0, -sd4, Kind.RAMP, tw2, 0.14)
			var smp6: PackedVector3Array = w["samples"]
			(w["tubes"] as Array).append([ta, smp6.size() - 1])
			_tw_seg_run(w, 3, Kind.RAMP, lw, 0.06)
		"bajada":
			_tw_seg_run(w, m, Kind.RAMP, lw, -rng.randf_range(0.1, 0.16))
		"elevador":
			# Entrada, plataforma con ventilador gigante, columna de aire y aterrizaje arriba
			_tw_seg_run(w, 3, Kind.RAMP, lw + 1.0, 0.05)
			_tw_seg_run(w, 4, Kind.LIFTPAD, LIFT_PAD_W, 0.0)
			_tw_push(w, Kind.LIFTGAP, 0.0, rng.randf_range(32.0, 46.0))
			_tw_push(w, Kind.LIFTGAP, 0.0, 0.0)
			_tw_seg_run(w, 6, Kind.CHECKPOINT, 9.0, 0.0)
			_tw_seg_run(w, maxi(2, m - 15), Kind.RAMP, lw, 0.1)
		"travesia":
			# Viga I angosta entre dos torres, con un salto en medio
			var bw := 2.8 - 0.05 * float(d)
			_tw_seg_run(w, 5, Kind.RAMP, lw, 0.05) # entrada para alinearse después de la esquina
			_tw_seg_run(w, 9, Kind.BEAM, bw, 0.05)
			# Pista de impulso (después de la viga hay que volver a tomar velocidad)
			_tw_seg_run(w, 8, Kind.FLAT, lw + 1.0, 0.02)
			_tw_seg_run(w, 2, Kind.KICK, lw + 1.0, KICK_GRADE)
			_tw_push(w, Kind.GAP, 0.0, 0.0)
			_tw_push(w, Kind.GAP, 0.0, -LAND_DROP)
			_tw_seg_run(w, 5, Kind.LAND, lw + 1.0, 0.0)
			_tw_seg_run(w, 8, Kind.BEAM, bw, 0.05)
		"empinada":
			# Rampa muy inclinada sobre contenedores: hay que llegar con velocidad
			_tw_seg_run(w, 5, Kind.RAMP, lw, 0.12)
			_tw_seg_run(w, m - 5, Kind.RAMP, lw, rng.randf_range(0.22, 0.24 + 0.004 * float(d)))
		"escalera":
			# Escalones de contenedor: cada uno se pasa con el mini-salto
			_tw_seg_run(w, 4, Kind.RAMP, lw, 0.12)
			var steps := 2 + mini(1, d / 3)
			for _q in range(steps):
				_tw_push(w, Kind.STEPGAP, 0.0, STEP_RISE)
				(w["hops"] as Array).append((w["kinds"] as PackedInt32Array).size())
				# 34 m entre escalones: a toda velocidad el mini-salto vuela ~25 m
				_tw_seg_run(w, 17, Kind.RAMP, lw, 0.08)
		"espiral":
			# Espiral subiendo pegada a la torre (a veces congelada: resbala)
			var sd2 := 1.0 if rng.randf() < 0.5 else -1.0
			_tw_seg_run(w, 2, Kind.RAMP, lw, 0.14)
			var ice_a := (w["samples"] as PackedVector3Array).size() - 1
			var icy := false # Parte 48: el hielo queda solo en espiral_torre (sube) y espiral_bajada
			if icy:
				w["tag_now"] = "ice"
			_tw_arc_grade(w, rng.randf_range(14.0, 18.0), rng.randf_range(200.0, 290.0), sd2, Kind.RAMP, lw + 0.3, 0.2)
			w["tag_now"] = ""
			if icy:
				(w["ice"] as Array).append([ice_a, (w["samples"] as PackedVector3Array).size() - 1])
			_tw_seg_run(w, 2, Kind.RAMP, lw, 0.12)
		"espiral_bajada":
			# Espiral de bajada, más angosta; la mitad congeladas (Edu: "para que se resbalen")
			var sd5 := 1.0 if rng.randf() < 0.5 else -1.0
			_tw_seg_run(w, 3, Kind.RAMP, lw, 0.04)
			var ice_b := (w["samples"] as PackedVector3Array).size() - 1
			var icy2 := true # Parte 48 (Edu): una espiral de hielo bajando por pista
			if icy2:
				w["tag_now"] = "ice"
			_tw_arc_grade(w, rng.randf_range(15.0, 19.0), rng.randf_range(200.0, 300.0), sd5, Kind.RAMP, (lw + 0.2) if icy2 else (lw - 0.3), -0.13)
			w["tag_now"] = ""
			if icy2:
				(w["ice"] as Array).append([ice_b, (w["samples"] as PackedVector3Array).size() - 1])
			# Tramo para frenar al salir del hielo (si no, de bajada se sale derecho de la esquina)
			_tw_seg_run(w, 9 if icy2 else 4, Kind.RAMP, (lw + 1.0) if icy2 else lw, 0.02 if icy2 else 0.06)
		"saltos":
			# 4 saltos seguidos de rampa en rampa, separados y a distintos niveles: hay que calcular
			var lv := [-1.6, 0.3, -0.9, -0.2]
			for j in range(lv.size()):
				var jj := rng.randi_range(j, lv.size() - 1)
				var tmp: float = lv[j]
				lv[j] = lv[jj]
				lv[jj] = tmp
			_tw_seg_run(w, 8, Kind.FLAT, lw + 0.6, 0.03)
			var sdj := 1.0 if rng.randf() < 0.5 else -1.0
			for j in range(4):
				_tw_seg_run(w, 2, Kind.KICK, lw + 0.6, KICK_GRADE)
				var ng := rng.randi_range(4, 5)
				var lvl: float = lv[j]
				for g in range(ng):
					_tw_push(w, Kind.GAP, 0.0, lvl / float(ng))
				# Aterrizaje de 12 m: a toda velocidad te pasas, hay que llegar medido (~45-55 km/h)
				_tw_seg_run(w, 6, Kind.LAND, lw + 1.0, 0.0)
				if j == 1:
					# Después del 2º salto la ruta dobla (así los 4 saltos caben en la torre)
					_tw_arc_grade(w, 8.0, 90.0, sdj, Kind.FLAT, lw + 1.0, 0.03)
				_tw_seg_run(w, 4 if j < 3 else 3, Kind.FLAT, lw + 0.6, 0.1)
		"curva_peraltada":
			# Kit 21: curva peraltada de asfalto con bordillos (se puede tomar rápido si sigues el peralte)
			var sd6 := 1.0 if rng.randf() < 0.5 else -1.0
			w["tag_now"] = "kit"
			_tw_seg_run(w, 4, Kind.FLAT, lw + 1.0, 0.1)
			# Peralte fuerte (32°) o contraperalte (inclinada hacia afuera): resbala
			var bank := 32.0 if rng.randf() < 0.6 else -14.0
			w["bank_now"] = bank * 0.45 * sd6
			_tw_arc_grade(w, 2.0, 1.0, sd6, Kind.FLAT, lw + 1.0, 0.1)
			w["bank_now"] = bank * sd6
			_tw_arc_grade(w, rng.randf_range(13.0, 16.0), rng.randf_range(120.0, 170.0), sd6, Kind.FLAT, lw + 1.0, 0.1)
			w["bank_now"] = bank * 0.45 * sd6
			_tw_seg_run(w, 1, Kind.FLAT, lw + 1.0, 0.1)
			w["bank_now"] = 0.0
			_tw_seg_run(w, 4, Kind.FLAT, lw + 1.0, 0.1)
		"subida_45":
			# Kit 17: subida muy empinada (llegar con todo). Parte 46 (Edu: "algo no me deja
			# subir"): a 39° el carro se quedaba parado; ahora máximo 29° y más recta de impulso
			w["tag_now"] = "kit"
			_tw_seg_run(w, 12, Kind.FLAT, lw + 0.6, 0.0)
			for g in [0.12, 0.2, 0.3, 0.4, 0.48, 0.55, 0.55, 0.5, 0.4, 0.28, 0.15]:
				_tw_push(w, Kind.RAMP, lw + 0.6, g * STEP)
			_tw_seg_run(w, 4, Kind.FLAT, lw + 0.6, 0.03)
		"chicane":
			# Kit 18: chicana en S cerrada con llantas a los lados
			var sd7 := 1.0 if rng.randf() < 0.5 else -1.0
			w["tag_now"] = "kit"
			_tw_seg_run(w, 4, Kind.FLAT, lw + 0.4, 0.1)
			var c0 := (w["samples"] as PackedVector3Array).size()
			w["bank_now"] = 18.0 * sd7
			_tw_arc_grade(w, 7.0, 55.0, sd7, Kind.FLAT, lw + 0.4, 0.09)
			w["bank_now"] = -18.0 * sd7
			_tw_arc_grade(w, 7.0, 110.0, -sd7, Kind.FLAT, lw + 0.4, 0.09)
			w["bank_now"] = 18.0 * sd7
			_tw_arc_grade(w, 7.0, 55.0, sd7, Kind.FLAT, lw + 0.4, 0.09)
			w["bank_now"] = 0.0
			var cs: PackedVector3Array = w["samples"]
			for q in range(c0, cs.size(), 3):
				var fq3 := RaceTrackBuilder.frame_at(cs, q)
				(w["tires"] as Array).append(cs[q] + fq3.basis.x * ((lw + 0.4) * 0.5 + 0.9))
				(w["tires"] as Array).append(cs[q] - fq3.basis.x * ((lw + 0.4) * 0.5 + 0.9))
			_tw_seg_run(w, 4, Kind.FLAT, lw + 0.4, 0.09)
		"curva_l":
			# Kit 02: curva en L de asfalto, cerrada
			var sd8 := 1.0 if rng.randf() < 0.5 else -1.0
			w["tag_now"] = "kit"
			_tw_seg_run(w, 7, Kind.FLAT, lw + 0.4, 0.12)
			w["bank_now"] = (26.0 if rng.randf() < 0.6 else -12.0) * sd8
			_tw_arc_grade(w, 7.0, 90.0, sd8, Kind.FLAT, lw + 0.8, 0.06)
			w["bank_now"] = 0.0
			_tw_seg_run(w, 7, Kind.FLAT, lw + 0.4, 0.12)
		"horquilla":
			# Kit 03: horquilla de 180° con algo de peralte
			var sd9 := 1.0 if rng.randf() < 0.5 else -1.0
			w["tag_now"] = "kit"
			_tw_seg_run(w, 6, Kind.FLAT, lw + 0.6, 0.12)
			w["bank_now"] = (24.0 if rng.randf() < 0.6 else -12.0) * sd9
			_tw_arc_grade(w, rng.randf_range(8.0, 10.0), 180.0, sd9, Kind.FLAT, lw + 0.8, 0.1)
			w["bank_now"] = 0.0
			_tw_seg_run(w, 6, Kind.FLAT, lw + 0.6, 0.12)
		"salto_arriba":
			# Trampolín a una plataforma más alta (aterriza por encima de donde despegó)
			_tw_seg_run(w, 7, Kind.RAMP, lw + 0.8, 0.14)
			_tw_seg_run(w, 2, Kind.KICK, lw + 0.8, KICK_GRADE)
			_tw_push(w, Kind.GAP, 0.0, 0.0)
			_tw_push(w, Kind.GAP, 0.0, -0.2)
			_tw_seg_run(w, 4, Kind.LAND, lw + 0.6, 0.0)
			_tw_seg_run(w, maxi(2, m - 15), Kind.RAMP, lw, 0.18)
		"caida":
			_tw_seg_run(w, 6, Kind.RAMP, lw, 0.18)
			_tw_push(w, Kind.DROPGAP, 0.0, -2.4)
			_tw_seg_run(w, maxi(3, m - 7), Kind.RAMP, lw, 0.06)


static func _tw_alt_lane(rng: RandomNumberGenerator, ss: PackedVector3Array, a: int, b: int, side: float, d: int) -> Dictionary:
	# Carril paralelo de la esquina a la esquina, a T_ALT_OFF del centro.
	var fa := RaceTrackBuilder.frame_at(ss, a)
	var dir := -fa.basis.z
	dir.y = 0.0
	dir = dir.normalized()
	var right := Vector3(-dir.z, 0.0, dir.x)
	var n := b - a + 1
	if n < 12:
		return {}
	var pts := PackedVector3Array()
	for k in range(n):
		var p := ss[a] + dir * STEP * float(k) + right * side * T_ALT_OFF
		p.y = 0.0
		pts.append(p)
	var style := "saltos" if rng.randf() < 0.5 else "vigas"
	var br := _fill_branch(pts, 2, style, d, ss[a].y, ss[b].y)
	if br.is_empty():
		br = _fill_branch(pts, 2, "vigas" if style == "saltos" else "saltos", d, ss[a].y, ss[b].y)
		style = "vigas" if style == "saltos" else "saltos"
	if br.is_empty():
		return {}
	var bw: PackedFloat32Array = br["widths"]
	for k in range(bw.size()):
		bw[k] = minf(bw[k], 4.4)
	br["widths"] = bw
	br["style"] = style
	br["side"] = side
	return br


# ---------------------------------------------------------------------------
# DECORADO DE LA TORRE (sin colisión): andamios bajo las plataformas, columnas de
# contenedores y una grúa torre. Nada se cruza con la ruta: todo se coloca donde la
# columna vertical está libre hasta el agua.
const DECOR_BASE_Y := -30.0
const CONTAINER_COLORS: Array[Color] = [Color("#dc2626"), Color("#2563eb"), Color("#16a34a"), Color("#f97316"), Color("#0d9488"), Color("#ca8a04"), Color("#7c3aed"), Color("#e5e7eb")]


# ---- Piezas 3D propias del parkour (assets/parkour/propio, hechas con
#      assets/blender/build_parkour_propio.py; en metros, origen abajo, largo en x) ----
# Avance de la generación (0..1) para la pantalla de carga (se lee desde el hilo principal)
static var gen_progress := 0.0
# Solo para pruebas: si no está vacío, el generador elige tramos solo de esta lista
static var debug_types: Array = []
const EDU_DIR := "res://assets/parkour/propio/"
# Tamaño real (x ancho, y alto, z fondo) de cada pieza en metros
const EDU_SIZES := {
	"plataforma": Vector3(11.0, 4.23, 9.52), "plataforma_baranda": Vector3(12.3, 7.31, 9.92),
	"viga_reticulada": Vector3(10.2, 1.68, 1.0), "viga_i": Vector3(4.0, 0.6, 0.36),
	"andamio": Vector3(1.4, 4.05, 1.26), "grua": Vector3(5.77, 17.83, 18.63),
	"contenedor_a": Vector3(12.28, 2.6, 2.45), "contenedor_b": Vector3(12.28, 2.6, 2.45),
	"contenedor_c": Vector3(12.28, 2.6, 2.45),
	# versiones livianas (núcleos de las torres y relleno lejano: hay miles)
	"contenedor_a_lp": Vector3(12.28, 2.6, 2.45), "contenedor_b_lp": Vector3(12.28, 2.6, 2.45),
	"contenedor_c_lp": Vector3(12.28, 2.6, 2.45), "pila_contenedores": Vector3(6.33, 12.95, 3.17),
	"prop_torre_luces": Vector3(4.21, 18.2, 2.45), "prop_barril": Vector3(1.34, 0.99, 1.23),
	"prop_barrera_jersey": Vector3(3.0, 0.87, 0.6),
	"loop": Vector3(14.43, 12.46, 12.8), "kicker": Vector3(13.81, 7.71, 8.18),
	# Parte 46: y = altura del pasto sobre el origen; x = diámetro de la roca
	"isla_flotante": Vector3(16.6, 21.95, 16.6),
	"bloque_cuadros_a": Vector3(1.0, 1.0, 1.0), "bloque_cuadros_b": Vector3(1.0, 1.0, 1.0),
	"bloque_cuadros_c": Vector3(1.0, 1.0, 1.0), "bloque_cuadros_d": Vector3(1.0, 1.0, 1.0),
	"disco_colgante": Vector3(2.0, 10.78, 2.0), "diana": Vector3(2.0, 0.04, 2.0),
	"arco_roca": Vector3(18.49, 9.73, 7.03), "cubo_cristal": Vector3(1.06, 1.06, 1.06),
}
static var _edu_meshes: Dictionary = {}


# Malla de cualquier .glb propio (utilería de assets/props/propio, etc.), con caché
static var _glb_meshes: Dictionary = {}


static func glb_mesh(path: String) -> Mesh:
	if _glb_meshes.has(path):
		return _glb_meshes[path]
	var mesh: Mesh = null
	var packed := load(path) as PackedScene
	if packed:
		var inst := packed.instantiate()
		var mis := inst.find_children("*", "MeshInstance3D", true, false)
		if not mis.is_empty():
			mesh = (mis[0] as MeshInstance3D).mesh
		inst.free()
	_glb_meshes[path] = mesh
	return mesh


static func edu_mesh(piece: String) -> Mesh:
	if _edu_meshes.has(piece):
		return _edu_meshes[piece]
	var mesh: Mesh = null
	var packed := load(("res://assets/props/propio/" + piece.substr(5) if piece.begins_with("prop_") else EDU_DIR + piece) + ".glb") as PackedScene
	if packed:
		var inst := packed.instantiate()
		var mis := inst.find_children("*", "MeshInstance3D", true, false)
		if not mis.is_empty():
			var mi := mis[0] as MeshInstance3D
			mesh = mi.mesh
		inst.free()
	_edu_meshes[piece] = mesh
	return mesh


# Las piezas propias traen sus propios materiales (sin textura de atlas)
static func edu_material() -> StandardMaterial3D:
	return null


# Escala para que la pieza mida `length` metros a lo largo (eje x del modelo)
static func edu_scale(piece: String, length: float) -> float:
	var sz: Vector3 = EDU_SIZES.get(piece, Vector3.ONE)
	return length / maxf(0.0001, sz.x)


# Agrupa muchas copias de cada pieza en un solo MultiMesh (rápido de dibujar)
static func _edu_multimesh(root: Node3D, by_piece: Dictionary) -> void:
	# Se agrupan por pieza y por franjas de 60 m de altura: cada franja se deja de dibujar
	# cuando la cámara está lejos (la torre mide más de 1 km).
	for piece in by_piece.keys():
		var list: Array = by_piece[piece]
		var mesh := edu_mesh(piece)
		if list.is_empty() or mesh == null:
			continue
		var bands := {}
		for xf in list:
			var bnd := int(floor((xf as Transform3D).origin.y / 60.0))
			if not bands.has(bnd):
				bands[bnd] = []
			(bands[bnd] as Array).append(xf)
		for bnd in bands.keys():
			var bl: Array = bands[bnd]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mesh
			mm.instance_count = bl.size()
			for q in range(bl.size()):
				mm.set_instance_transform(q, bl[q])
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "Edu_%s_%d" % [piece, bnd]
			mmi.multimesh = mm
			mmi.material_override = edu_material()
			mmi.visibility_range_end = 340.0 if piece != "grua" else 700.0
			mmi.visibility_range_end_margin = 30.0
			mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			root.add_child(mmi)


static func _put(by_piece: Dictionary, piece: String, xf: Transform3D) -> void:
	if not by_piece.has(piece):
		by_piece[piece] = []
	(by_piece[piece] as Array).append(xf)


# Plataformas de los elevadores: la plataforma naranja de Edu debajo, columna de luz y
# corrientes de aire subiendo hasta el siguiente piso.
static func build_lift_decor() -> Node3D:
	var root := Node3D.new()
	var by_piece := {}
	var beam_mat := StandardMaterial3D.new()
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.albedo_color = Color(0.35, 0.95, 1.0, 0.13)
	beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for z in lift_zones:
		var c: Vector3 = z["c"]
		var ex: Vector3 = z["exit"]
		var yaw := atan2(ex.x, ex.z) + PI * 0.5
		var sc := edu_scale("plataforma", 9.4)
		var pad_h: float = (EDU_SIZES["plataforma"] as Vector3).y * sc
		_put(by_piece, "plataforma", Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(sc, sc, sc)), c + Vector3(0.0, -TrackPiece.ROAD_THICKNESS - pad_h, 0.0)))
		var h := float(z["top_y"]) - c.y + 2.0
		var beam := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = LIFT_R * 0.8
		cyl.bottom_radius = LIFT_R * 0.8
		cyl.height = h
		cyl.radial_segments = 20
		cyl.rings = 1
		cyl.cap_top = false
		cyl.cap_bottom = false
		beam.mesh = cyl
		beam.material_override = beam_mat
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.position = c + Vector3(0.0, h * 0.5, 0.0)
		root.add_child(beam)
		var air := CPUParticles3D.new()
		air.amount = 36
		air.lifetime = h / 14.0
		air.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		air.emission_sphere_radius = LIFT_R * 0.7
		air.direction = Vector3.UP
		air.spread = 4.0
		air.gravity = Vector3.ZERO
		air.initial_velocity_min = 13.0
		air.initial_velocity_max = 16.0
		air.scale_amount_min = 0.25
		air.scale_amount_max = 0.45
		var qm := QuadMesh.new()
		qm.size = Vector2(0.16, 1.6)
		var pm := StandardMaterial3D.new()
		pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pm.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
		pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pm.albedo_color = Color(0.85, 1.0, 1.0, 0.7)
		qm.material = pm
		air.mesh = qm
		air.position = c + Vector3(0.0, 0.6, 0.0)
		root.add_child(air)
		var lbl := Label3D.new()
		lbl.text = "⬆ ELEVADOR DE VIENTO  +%d m" % int(round(float(z["top_y"]) - c.y))
		lbl.font_size = 64
		lbl.pixel_size = 0.02
		lbl.outline_size = 14
		lbl.modulate = Color("#67e8f9")
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.position = c + Vector3(0.0, 4.2, 0.0)
		root.add_child(lbl)
	_edu_multimesh(root, by_piece)
	return root


# Decorado de la torre con las piezas de Edu (sin colisión): andamios colgando bajo las
# plataformas, vigas reticuladas bajo las vigas angostas, contenedores bajo los tablones,
# grúas y pilas de contenedores flotando alrededor de la torre en toda la subida.
static func build_tower_decor(route: Dictionary, rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	root.name = "TowerDecor"
	var samples: PackedVector3Array = route["samples"]
	var kinds: PackedInt32Array = route["kinds"]
	var widths: PackedFloat32Array = route["widths"]
	var pts: Array[Vector3] = []
	for q in range(samples.size()):
		pts.append(samples[q])
	var bmin := Vector3(INF, INF, INF)
	var bmax := Vector3(-INF, -INF, -INF)
	for q in pts:
		bmin = bmin.min(q)
		bmax = bmax.max(q)
	var by_piece := {}
	var thick := TrackPiece.ROAD_THICKNESS

	# 1. Andamios colgando bajo las plataformas (hasta 2 tramos o hasta el piso de abajo)
	var last_sc := -99
	var a_sc := edu_scale("andamio", 3.6)
	var a_h: float = (EDU_SIZES["andamio"] as Vector3).y * a_sc
	for i in range(samples.size() - 1 if tower_decor_level >= 1 else 0):
		if kinds[i] != Kind.CHECKPOINT or i - last_sc < 10:
			continue
		var c := samples[i]
		var below := _lowest_clear(pts, c, 7.0, c.y - 1.5)
		var room := c.y - thick - (below + 2.0 if below > -INF else c.y - 200.0)
		var n_st := mini(1, int(room / a_h))
		if n_st < 1:
			continue
		last_sc = i
		for k in range(n_st):
			for sx in [-1.0, 1.0]:
				var side: Vector3 = RaceTrackBuilder.frame_at(samples, i).basis.x * float(sx) * (widths[i] * 0.5 - 2.2)
				_put(by_piece, "andamio", Transform3D(Basis.from_scale(Vector3(a_sc, a_sc, a_sc)), c + side + Vector3(0.0, -thick - a_h * float(k + 1), 0.0)))

	# 2a. Superficies jugables hechas con piezas de Edu: contenedores (cada tramo seguido de
	#     CONT es un contenedor) y vigas I (una pieza cada 2 m, así siguen las curvas en L)
	var cont_names := ["contenedor_a", "contenedor_b", "contenedor_c"]
	var rtags: Dictionary = route.get("tags", {})
	var ci := 0
	var i0 := 0
	while i0 < samples.size() - 1:
		if kinds[i0] == Kind.CONT and str(rtags.get(i0, "")) == "lcorner":
			i0 += 1
			continue
		if kinds[i0] == Kind.CONT:
			var i1 := i0
			while i1 + 1 < samples.size() - 1 and kinds[i1 + 1] == Kind.CONT and str(rtags.get(i1 + 1, "")) != "lcorner":
				i1 += 1
			var pa := samples[i0]
			var pb := samples[i1 + 1] if kinds[i1 + 1] != Kind.PGAP else samples[i1]
			# Esquinas en L: cada tramo se alarga hasta cubrir la esquina (el giro va encima)
			var dd0 := pb - pa
			var ext := 2.0 + widths[i0] * 0.5
			if str(rtags.get(i1 + 1, "")) == "lcorner":
				pb += Vector3(dd0.x, 0.0, dd0.z).normalized() * ext
			if i0 > 0 and str(rtags.get(i0 - 1, "")) == "lcorner":
				pa -= Vector3(dd0.x, 0.0, dd0.z).normalized() * ext
			var dd := pb - pa
			var cn2: String = cont_names[ci % 3]
			ci += 1
			var csz: Vector3 = EDU_SIZES[cn2]
			var hh := 2.6
			var bas2 := Basis(Vector3.UP, atan2(-dd.z, dd.x)) * Basis(Vector3.BACK, atan2(dd.y, Vector2(dd.x, dd.z).length()))
			bas2 = bas2 * Basis.from_scale(Vector3(dd.length() / csz.x, hh / csz.y, widths[i0] / csz.z))
			_put(by_piece, cn2, Transform3D(bas2, (pa + pb) * 0.5 + bas2.y.normalized() * -hh))
			i0 = i1 + 1
			continue
		if kinds[i0] == Kind.IBEAM:
			var pa2 := samples[i0]
			var pb2 := samples[i0 + 1]
			var d2 := pb2 - pa2
			var vsz: Vector3 = EDU_SIZES["viga_i"]
			# Viga I de Edu colgando bajo la viga (la superficie es la viga oxidada de la ruta)
			var bh := 0.7
			var bas3 := Basis(Vector3.UP, atan2(-d2.z, d2.x)) * Basis(Vector3.BACK, atan2(d2.y, Vector2(d2.x, d2.z).length()))
			bas3 = bas3 * Basis.from_scale(Vector3((d2.length() + 0.3) / vsz.x, bh / vsz.y, widths[i0] * 0.55 / vsz.z))
			_put(by_piece, "viga_i", Transform3D(bas3, (pa2 + pb2) * 0.5 + bas3.y.normalized() * -(bh + thick)))
		i0 += 1

	# 2. Vigas reticuladas bajo las vigas angostas y contenedores bajo los tablones
	for i in range(0, samples.size() - 4 if tower_decor_level >= 1 else 0, 4):
		var k := kinds[i]
		if k != Kind.BEAM and k != Kind.PLANK:
			continue
		var p0 := samples[i]
		var p1 := samples[i + 4] if not (kinds[i + 3] in NODRAW) else samples[i + 2]
		var d := p1 - p0
		var yaw := atan2(-d.z, d.x)
		var mid := (p0 + p1) * 0.5
		if k == Kind.BEAM:
			var sc := edu_scale("viga_reticulada", d.length() + 0.4)
			var h: float = (EDU_SIZES["viga_reticulada"] as Vector3).y * sc
			var tilt := atan2(d.y, Vector2(d.x, d.z).length())
			var bas := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, tilt)
			_put(by_piece, "viga_reticulada", Transform3D(bas.scaled(Vector3(sc, minf(sc, 60.0), minf(sc, 55.0))), mid + Vector3(0.0, -thick - h * 0.95, 0.0)))
		else:
			var cn: String = ["contenedor_a_lp", "contenedor_b_lp", "contenedor_c_lp"][(i / 4) % 3]
			var sc2 := edu_scale(cn, 7.8)
			var ch: float = (EDU_SIZES[cn] as Vector3).y * sc2
			_put(by_piece, cn, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(sc2, sc2, sc2 * 0.85)), mid + Vector3(0.0, -thick - ch, 0.0)))

	# 3. Grúas y pilas de contenedores flotando alrededor de la torre, piso tras piso
	var ring := maxf(bmax.x - bmin.x, bmax.z - bmin.z) * 0.5 + 22.0
	var ctr := Vector3((bmin.x + bmax.x) * 0.5, 0.0, (bmin.z + bmax.z) * 0.5)
	var y := bmin.y + 10.0
	var turn := rng.randf() * TAU
	# Parte 48 (Edu: "hay cosas divagando en el aire"): ya no se ponen (nivel 2 = como antes)
	while tower_decor_level >= 2 and y < bmax.y + 10.0:
		turn += rng.randf_range(1.2, 2.4)
		var pos := ctr + Vector3(cos(turn), 0.0, sin(turn)) * (ring + rng.randf_range(0.0, 14.0))
		pos.y = y
		var piece: String = ["grua", "pila_contenedores", "contenedor_a", "grua", "contenedor_b", "pila_contenedores"][rng.randi_range(0, 5)]
		var length := 9.5 if piece == "grua" else (8.0 if piece == "pila_contenedores" else 12.0)
		var sc3 := edu_scale(piece, length)
		var face := atan2(ctr.x - pos.x, ctr.z - pos.z)
		var over_road := false
		for q in pts:
			if Vector2(q.x - pos.x, q.z - pos.z).length() < 16.0 and pos.y > q.y - 12.0 and pos.y < q.y + 18.0:
				over_road = true
				break
		if over_road:
			y += rng.randf_range(26.0, 40.0)
			continue
		_put(by_piece, piece, Transform3D(Basis(Vector3.UP, face).scaled(Vector3(sc3, sc3, sc3)), pos))
		if piece != "grua":
			# Base de andamio para que no parezca flotando
			_put(by_piece, "andamio", Transform3D(Basis.from_scale(Vector3(a_sc * 1.4, a_sc * 1.4, a_sc * 1.4)), pos + Vector3(0.0, -a_h * 1.4, 0.0)))
		y += rng.randf_range(26.0, 40.0)

	# 3b. Parte 46: torre de andamio en el centro de cada espiral de hielo y estructuras bajo las
	#     plataformas de las vigas
	for stw in route.get("spiral_towers", []):
		var cpos: Vector3 = stw["c"]
		var t_sc := 2.6
		var t_h: float = (EDU_SIZES["andamio"] as Vector3).y * t_sc
		var yy3: float = float(stw["y0"]) - 30.0
		while yy3 < float(stw["y1"]) + 4.0:
			_put(by_piece, "andamio", Transform3D(Basis.from_scale(Vector3(t_sc, t_sc, t_sc)), Vector3(cpos.x, yy3, cpos.z)))
			yy3 += t_h
		_put(by_piece, "prop_torre_luces", Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 1.0)), Vector3(cpos.x, yy3, cpos.z)))
	var last_vp := -99
	for i in range(samples.size()):
		if str(rtags.get(i, "")) != "vplat" or i - last_vp < 3:
			continue
		last_vp = i
		var fv := RaceTrackBuilder.frame_at(samples, i)
		var vsc := 0.62
		var vh: float = (EDU_SIZES["plataforma"] as Vector3).y * vsc
		var vyaw := atan2(-fv.basis.z.x, -fv.basis.z.z)
		_put(by_piece, "plataforma", Transform3D(Basis(Vector3.UP, vyaw).scaled(Vector3(vsc, vsc, vsc)), samples[i] + Vector3(0.0, -thick - vh, 0.0)))

	# 3c. Islas flotantes bajo cada grupo de muestras "isla" y bases bajo las plataformas
	#     pequeñas del salto en diagonal
	var groups := {"isla": [], "dplat": [], "bloque": [], "disco": [], "cubos": []}
	var cur_tag := ""
	for i in range(samples.size() + 1):
		var tg := str(rtags.get(i, "")) if i < samples.size() else ""
		if tg != cur_tag:
			cur_tag = tg
			if groups.has(tg):
				(groups[tg] as Array).append([])
		if groups.has(tg):
			((groups[tg] as Array).back() as Array).append(i)
	var isz: Vector3 = EDU_SIZES["isla_flotante"]
	for grp in groups["isla"]:
		var cc := Vector3.ZERO
		var ylo := INF
		for i in grp:
			cc += samples[i]
			ylo = minf(ylo, samples[i].y)
		cc /= float((grp as Array).size())
		var need := 0.0
		for i in grp:
			need = maxf(need, Vector2(samples[i].x - cc.x, samples[i].z - cc.z).length() + 0.5 * widths[mini(i, widths.size() - 1)])
		var isc := clampf((need + 1.5) / (isz.x * 0.5), 0.8, 2.2)
		var top := ylo - thick + 0.05
		_put(by_piece, "isla_flotante", Transform3D(Basis(Vector3.UP, float(grp[0]) * 1.7).scaled(Vector3(isc, isc, isc)), Vector3(cc.x, top - isz.y * isc, cc.z)))
		# Arco de roca natural sobre la carretera en algunas islas
		if (grp as Array).size() >= 6 and int(grp[0]) % 2 == 0:
			# Parte 46c (Edu: la carretera atravesaba el arco): solo donde la carretera va
			# recta y con un arco más ancho (las patas quedan a ~6 m del centro)
			var am := -1
			var ga: Array = grp
			for gk in range(2, ga.size() - 2):
				var cand: int = ga[gk]
				var fa0 := RaceTrackBuilder.frame_at(samples, cand)
				var dfw := -fa0.basis.z
				dfw.y = 0.0
				dfw = dfw.normalized()
				var rgt := Vector3(-dfw.z, 0.0, dfw.x)
				var straight := true
				for off in range(-4, 5):
					var q := clampi(cand + off, 0, samples.size() - 1)
					if absf((samples[q] - samples[cand]).dot(rgt)) > 0.8:
						straight = false
						break
				if straight:
					am = cand
					break
			if am >= 0:
				var fa := RaceTrackBuilder.frame_at(samples, am)
				# El eje X del modelo (donde están las patas) va de lado a lado de la carretera
				var ayaw := atan2(-fa.basis.z.x, -fa.basis.z.z)
				_put(by_piece, "arco_roca", Transform3D(Basis(Vector3.UP, ayaw).scaled(Vector3(1.25, 1.1, 0.9)), Vector3(samples[am].x, top - 0.4, samples[am].z)))
	for grp in groups["dplat"]:
		var dp0: int = grp[0]
		var dp1: int = grp[(grp as Array).size() - 1]
		var fd := RaceTrackBuilder.frame_at(samples, dp0)
		var pyaw := atan2(-fd.basis.z.x, -fd.basis.z.z) + PI * 0.5
		var psz: Vector3 = EDU_SIZES["plataforma"]
		var psc := 6.0 / psz.x
		_put(by_piece, "plataforma", Transform3D(Basis(Vector3.UP, pyaw).scaled(Vector3(psc, psc, psc)), (samples[dp0] + samples[dp1]) * 0.5 + Vector3(0.0, -thick - psz.y * psc, 0.0)))
		# Diana para caer justo en el centro
		_put(by_piece, "diana", Transform3D(Basis.from_scale(Vector3(2.2, 1.0, 2.2)), (samples[dp0] + samples[dp1]) * 0.5 + Vector3(0.0, 0.02, 0.0)))
	# Bloques a cuadros: la cara de arriba es la pista (colisión invisible de la ruta)
	var bk_n := 0
	for grp in groups["bloque"]:
		var b0: int = maxi(0, int(grp[0]) - 1)
		var b1: int = b0
		for i in grp:
			if not (kinds[i] in NODRAW):
				b1 = i
		if b1 <= b0:
			continue
		var fb := RaceTrackBuilder.frame_at(samples, b0)
		var fwb := (samples[b1] - samples[b0])
		fwb.y = 0.0
		var blen := fwb.length() + 0.6
		var byaw := atan2(-fwb.x, -fwb.z)
		var bwid: float = widths[b0] + 0.3
		var bh := 3.0 + float(bk_n % 3)
		var btop := maxf(samples[b0].y, samples[b1].y)
		var bpos := (samples[b0] + samples[b1]) * 0.5
		var piece_b: String = "bloque_cuadros_" + str(["a", "b", "c", "d"][bk_n % 4])
		_put(by_piece, piece_b, Transform3D(Basis(Vector3.UP, byaw).scaled(Vector3(bwid, bh, blen)), Vector3(bpos.x, btop - bh, bpos.z)))
		bk_n += 1

	# Discos colgantes
	for grp in groups["disco"]:
		var c0: int = maxi(0, int(grp[0]) - 1)
		var c1: int = grp[(grp as Array).size() - 1]
		var dc := (samples[c0] + samples[c1]) * 0.5
		_put(by_piece, "disco_colgante", Transform3D(Basis.from_scale(Vector3(3.0, 1.0, 3.0)), dc + Vector3(0.0, -0.18, 0.0)))
	# Túnel de cubos de cristal
	for grp in groups["cubos"]:
		var gi := 0
		for i in grp:
			if gi % 2 == 0 and i + 1 < samples.size():
				var fc := RaceTrackBuilder.frame_at(samples, i)
				var cyaw := atan2(-fc.basis.z.x, -fc.basis.z.z)
				var cwid: float = widths[mini(i, widths.size() - 1)] + 1.4
				_put(by_piece, "cubo_cristal", Transform3D(Basis(Vector3.UP, cyaw + PI * 0.5).scaled(Vector3(1.9, 4.2, cwid)), samples[i] + Vector3(0.0, -0.05, 0.0)))
			gi += 1

	# 4. Núcleo de cada torre del campo de obra: columna de contenedores apilados desde el
	#    agua hasta arriba (girando un cuarto por piso) y una grúa en la punta
	var cn_list := ["contenedor_a_lp", "contenedor_b_lp", "contenedor_c_lp"]
	var c_sc := edu_scale("contenedor_a", 13.0)
	var c_h: float = (EDU_SIZES["contenedor_a"] as Vector3).y * c_sc
	for hb in (route.get("hubs", []) if tower_decor_level >= 1 else []):
		var hmin: Vector2 = hb["min"]
		var hmax: Vector2 = hb["max"]
		var hc := Vector3((hmin.x + hmax.x) * 0.5, 0.0, (hmin.y + hmax.y) * 0.5)
		var top := float(hb["y1"]) + 6.0
		var yy := DECOR_BASE_Y
		var lvl := 0
		var last_ok := -INF
		while yy < top:
			var free := true
			for q in pts:
				# Nada encima de la carretera hasta 16 m (la cámara de persecución queda libre)
				var hd := Vector2(q.x - hc.x, q.z - hc.z).length()
				if hd < 13.0 and yy + c_h > q.y - 2.0 and yy < q.y + 16.0:
					free = false
					break
			if free:
				var cn: String = cn_list[(lvl + int(absf(hc.x))) % 3]
				_put(by_piece, cn, Transform3D(Basis(Vector3.UP, PI * 0.5 * float(lvl % 2) + 0.08 * float(lvl % 3)).scaled(Vector3(c_sc, c_sc, c_sc)), hc + Vector3(0.0, yy, 0.0)))
				last_ok = yy
			yy += c_h
			lvl += 1
		if last_ok > -INF:
			var g_sc := edu_scale("grua", 10.5)
			var gy := last_ok + c_h
			var g_free := true
			for q in pts:
				if q.y > gy - 2.0 and q.y < gy + 40.0 and Vector2(q.x - hc.x, q.z - hc.z).length() < 16.0:
					g_free = false
					break
			if g_free and int(absf(hc.x + hc.z)) % 3 == 0:
				# Torre de luces propia en vez de grúa (una de cada tres torres)
				_put(by_piece, "prop_torre_luces", Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1.6, 1.6, 1.6)), hc + Vector3(0.0, gy, 0.0)))
			elif g_free:
				_put(by_piece, "grua", Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(g_sc, g_sc, g_sc)), hc + Vector3(0.0, gy, 0.0)))

	# 5. Loops y rampas flotando entre las torres (como en su imagen)
	var deco_n := int(route.get("hubs", []).size()) * 2 if tower_decor_level >= 2 else 0
	for _k in range(deco_n):
		var pos := Vector3(rng.randf_range(bmin.x - 30.0, bmax.x + 30.0), rng.randf_range(bmin.y, bmax.y), rng.randf_range(bmin.z - 30.0, bmax.z + 30.0))
		var clear := true
		for q in pts:
			if (q - pos).length() < 34.0:
				clear = false
				break
		if not clear:
			continue
		var piece: String = ["loop", "kicker", "loop", "plataforma_baranda"][rng.randi_range(0, 3)]
		var sc5 := edu_scale(piece, 30.0 if piece == "loop" else 14.0)
		var yaw5 := rng.randf() * TAU
		_put(by_piece, piece, Transform3D(Basis(Vector3.UP, yaw5).scaled(Vector3(sc5, sc5, sc5)), pos))
		if piece == "plataforma_baranda":
			# Utilería propia encima: tambores y barreras de concreto
			var bp := Basis(Vector3.UP, yaw5)
			var top5: float = (EDU_SIZES["plataforma_baranda"] as Vector3).y * sc5 * (4.25 / 7.31)
			for k in range(3):
				var off := bp * Vector3(rng.randf_range(-4.0, 4.0), 0.0, rng.randf_range(-3.0, 3.0)) * sc5
				_put(by_piece, "prop_barril", Transform3D(Basis(Vector3.UP, rng.randf() * TAU), pos + off + Vector3(0.0, top5, 0.0)))
			for k in range(2):
				var offj := bp * Vector3(-3.0 + 6.0 * float(k), 0.0, -3.2) * sc5
				_put(by_piece, "prop_barrera_jersey", Transform3D(bp, pos + offj + Vector3(0.0, top5, 0.0)))

	_edu_multimesh(root, by_piece)
	_tire_stacks(root, route.get("tires", []))
	return root


static func _tire_stacks(root: Node3D, tires: Array) -> void:
	# Pilas de llantas de la chicana (kit 18), sobre una base de madera al lado de la pista
	if tires.is_empty():
		return
	var tire := CylinderMesh.new()
	tire.top_radius = 0.45
	tire.bottom_radius = 0.45
	tire.height = 0.32
	tire.radial_segments = 12
	tire.rings = 1
	var tmat := TrackPiece._make_mat(Color("#111827"), 0.85, 0.0)
	var base := BoxMesh.new()
	base.size = Vector3(1.4, 0.3, 1.4)
	var bmat := TrackPiece._make_mat(Color("#92400e"), 0.9, 0.0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = tire
	mm.instance_count = tires.size() * 3
	var mb := MultiMesh.new()
	mb.transform_format = MultiMesh.TRANSFORM_3D
	mb.mesh = base
	mb.instance_count = tires.size()
	for k in range(tires.size()):
		var c: Vector3 = tires[k]
		mb.set_instance_transform(k, Transform3D(Basis.IDENTITY, c + Vector3(0.0, -0.3, 0.0)))
		for h in range(3):
			mm.set_instance_transform(k * 3 + h, Transform3D(Basis.IDENTITY, c + Vector3(0.0, -0.05 + 0.33 * float(h), 0.0)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = tmat
	root.add_child(mi)
	var mi2 := MultiMeshInstance3D.new()
	mi2.multimesh = mb
	mi2.material_override = bmat
	root.add_child(mi2)


static func _lowest_clear(pts: Array[Vector3], c: Vector3, r: float, below_y: float) -> float:
	# Devuelve la y más alta de un punto de la ruta debajo de c (dentro de r), o -INF si no hay
	var best := -INF
	for q in pts:
		if q.y < below_y and Vector2(q.x - c.x, q.z - c.z).length() < r:
			best = maxf(best, q.y)
	return best


static func _scaffold(list: Array, top: Vector3, bottom_y: float, col: Color, half: float = 1.8) -> void:
	# Torre de andamio: 4 postes, anillos cada 3 m y diagonales alternadas
	var h := top.y - bottom_y
	if h < 2.0:
		return
	var corners := [Vector3(-half, 0, -half), Vector3(half, 0, -half), Vector3(half, 0, half), Vector3(-half, 0, half)]
	for cc in corners:
		list.append([Transform3D(Basis.from_scale(Vector3(0.22, h, 0.22)), Vector3(top.x, bottom_y + h * 0.5, top.z) + cc), col])
	var y := top.y - 0.4
	var lvl := 0
	while y > maxf(bottom_y, -16.0):
		for k in range(4):
			var a: Vector3 = Vector3(top.x, y, top.z) + corners[k]
			var b: Vector3 = Vector3(top.x, y, top.z) + corners[(k + 1) % 4]
			list.append([RaceTrackBuilder._beam_xf(a, b, 0.14), col])
			if y - 3.0 > bottom_y:
				var lo := Vector3(0.0, -3.0, 0.0)
				list.append([RaceTrackBuilder._beam_xf(a if lvl % 2 == 0 else b, (b if lvl % 2 == 0 else a) + lo, 0.1), col])
		y -= 3.0
		lvl += 1
