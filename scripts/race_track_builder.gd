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
const LONG_SPRINT := 2300.0 # Carrera A → B: largo fijo (varios minutos)
static var gap_flags := PackedByteArray() # por muestra: 0 pista, 1 rampa de salto, 2 hueco (sin pista)
static var jump_points: Array[Vector3] = [] # inicio de cada rampa (para la IA de pruebas)
## Saltos con viento lateral: {a: despegue, b: aterrizaje, dir: lado al que empuja, f: fuerza, ph: fase de ráfaga}
static var wind_zones: Array[Dictionary] = []
static var feature_log: Array = [] # [muestra inicial, tipo] (para depurar)
static var fire_rings: Array = [] # [muestra de despegue, muestra de aterrizaje]
static var boost_pads: Array[int] = [] # muestras con turbo en el piso (antes de una L)
static var tunnels: Array = [] # [desde, hasta]
static var ice_ranges: Array = [] # [desde, hasta] tramos congelados (espirales angostas con hielo)
static var banks := PackedFloat32Array() # Parte 54: peralte por muestra en grados (+ = baja el lado derecho)
static var halfpipe := PackedFloat32Array() # Parte 54: 0..1 cuánto medio tubo hay en cada muestra
const HP_H := 2.3 # altura de las paredes del half-pipe
static var last_samples := PackedVector3Array()

static var _road_mats: Dictionary = {}
## Mundo de la Carrera: cambia el asfalto y los bordillos ("" = estándar)
static var theme: String = ""
static var wind_mult: float = 1.0 # mundo con más o menos viento
const THEMES := {
	"hielo": {"road": Color("#9fd4ec"), "rough": 0.06, "metal": 0.15, "a": Color("#0ea5e9"), "b": Color("#f0f9ff")},
	"nieve": {"road": Color("#55606f"), "rough": 0.85, "metal": 0.0, "a": Color("#1d4ed8"), "b": Color("#f8fafc")},
	"desierto": {"road": Color("#a7814d"), "rough": 0.97, "metal": 0.0, "a": Color("#c2410c"), "b": Color("#fde68a")},
	"lava": {"road": Color("#2a2420"), "rough": 0.85, "metal": 0.0, "a": Color("#f97316"), "b": Color("#1c1917"), "glow": true},
	"agua": {"road": Color("#1b5f6e"), "rough": 0.35, "metal": 0.1, "a": Color("#14b8a6"), "b": Color("#e0f2fe")},
	"espacio": {"road": Color("#221d4f"), "rough": 0.5, "metal": 0.2, "a": Color("#a855f7"), "b": Color("#22d3ee"), "glow": true},
	"futurista": {"road": Color("#0d1220"), "rough": 0.3, "metal": 0.3, "a": Color("#ec4899"), "b": Color("#22d3ee"), "glow": true},
	"cielo": {"road": Color("#48536d"), "rough": 0.6, "metal": 0.0, "a": Color("#3b82f6"), "b": Color("#ffffff")},
}


static func road_material() -> StandardMaterial3D:
	# Asfalto oscuro propio del modo Carreras: contrasta con la nieve, la arena o el pasto
	# en cualquier temporada (el asfalto temático de las otras pistas cambia de color).
	if not _road_mats.has(theme):
		var m := TrackPiece._build_asphalt_material(Color.WHITE, 0.82)
		m.albedo_color = Color("#3d4350")
		if THEMES.has(theme):
			var t: Dictionary = THEMES[theme]
			m.albedo_color = t["road"]
			m.roughness = float(t["rough"])
			m.metallic = float(t["metal"])
		_road_mats[theme] = m
	return _road_mats[theme]


static func generate_centerline(layout: String, length_val: int, rng: RandomNumberGenerator) -> PackedVector3Array:
	# Devuelve los puntos de control (en coordenadas de mundo) de la línea central,
	# empezando en la salida de la pieza "start" (0, 0, -14) mirando hacia -Z.
	custom_widths = PackedFloat32Array()
	gap_flags = PackedByteArray()
	jump_points.clear()
	wind_zones.clear()
	fire_rings.clear()
	boost_pads.clear()
	tunnels.clear()
	ice_ranges.clear()
	banks = PackedFloat32Array()
	halfpipe = PackedFloat32Array()
	if layout == "circuit":
		for attempt in range(10):
			var jitter := lerpf(0.62, 0.16, float(attempt) / 9.0)
			var pts := _circuit_control_points(length_val, rng, jitter)
			var samples := sample_catmull(pts, false)
			if min_turn_radius(samples) >= MIN_TURN_RADIUS:
				return samples
		return sample_catmull(_circuit_control_points(length_val, rng, 0.0), false)
	custom_widths = PackedFloat32Array()
	var tech := _technical_sprint(length_val, rng)
	if not tech.is_empty():
		return tech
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


# ---------------------------------------------------------------------------
# Tramo A → B técnico: horquillas, chicanas, curvas de 90°, curvones, tramos angostos y
# lomas. Se arma muestra por muestra y se descarta cualquier pieza que se cruce con lo
# anterior (salvo que pase muy por encima/debajo).
const TECH_W := 9.5 # Edu: caben 8 carros (antes 8,0)
const TECH_NARROW_W := 7.2 # Edu: hasta 8 carros, que no sea un embudo
const PROP_DIR := "res://assets/props/propio/"
const THIN_W := 7.0 # espirales (antes 4,4): caben 8 carros sin embudo; el hielo sigue siendo el reto


static func _technical_sprint(length_val: int, rng: RandomNumberGenerator) -> PackedVector3Array:
	var target: float = LONG_SPRINT
	for _attempt in range(30):
		var w := {"pts": PackedVector3Array([Vector3(0, 0, -START_LEN)]), "wid": PackedFloat32Array([ENTRY_WIDTH]), "grade": PackedFloat32Array([0.0]), "flag": PackedByteArray([0]), "h": 0.0}
		_t_straight(w, 10, ENTRY_WIDTH, 0.0)
		var fails := 0
		var spirals := 0
		feature_log.clear()
		var jumps := 0
		var last_feat := ""
		var winds: Array = [] # [índice de despegue, índice de aterrizaje, lado, fuerza]
		var rings: Array = []
		var pads: Array[int] = []
		var tuns: Array = []
		var ices: Array = []
		var thin_spirals := 0
		var used := {}
		while (w["pts"] as PackedVector3Array).size() * SAMPLE_STEP < target and fails < 40:
			var feats := ["hairpin", "chicane", "ele", "ele_doble", "sweeper", "narrow", "hill", "jump", "viento", "switchback", "drift", "drift", "drift", "hairpin", "espiral", "tunel", "espiral_angosta", "espiral_bajada", "peralte", "peralte", "peralte_s", "halfpipe", "halfpipe"]
			var feat: String = feats[rng.randi_range(0, feats.size() - 1)]
			# Parte 53 (Edu: "se repiten mucho los mismos tramos"): máximo 3 de cada tipo por pista
			if int(used.get(feat, 0)) >= 3:
				fails += 1
				continue
			if feat == "espiral" and (fails > 20 or spirals >= 3):
				continue
			if (feat == "jump" or feat == "viento") and jumps >= 7:
				continue
			if feat == "tunel" and tuns.size() >= 2:
				continue
			if (feat == "espiral_angosta" or feat == "espiral_bajada") and (thin_spirals >= 4 or fails > 25):
				continue
			if feat == last_feat and feat != "ele":
				continue
			var trial := w.duplicate(true)
			var side := 1.0 if rng.randf() < 0.5 else -1.0
			# Evitar alejarse demasiado del rumbo general (que la pista avance)
			var h: float = trial["h"]
			if h > 60.0:
				side = -1.0
			elif h < -60.0:
				side = 1.0
			match feat:
				"hairpin":
					# Parte 53: horquilla de 180° y salida en L hacia el otro lado (así la pista
					# sigue avanzando; antes casi nunca cabía)
					if absf(h) > 5.0:
						side = -signf(h)
					_t_straight(trial, rng.randi_range(6, 10), TECH_W, rng.randf_range(-0.05, 0.08))
					_t_arc(trial, rng.randf_range(9.5, 12.0), 180.0, side, TECH_W + 0.6, 0.0)
					_t_straight(trial, rng.randi_range(7, 11), TECH_W, rng.randf_range(-0.06, 0.08))
					_t_arc(trial, rng.randf_range(8.0, 10.0), 90.0, -side, TECH_W + 0.8, 0.0)
					_t_straight(trial, rng.randi_range(5, 8), TECH_W, 0.0)
				"switchback":
					# Dos horquillas seguidas en sentidos opuestos (zigzag de montaña)
					_t_straight(trial, rng.randi_range(5, 8), TECH_W, 0.06)
					_t_arc(trial, rng.randf_range(9.5, 11.0), 180.0, side, TECH_W + 0.6, 0.0)
					_t_straight(trial, rng.randi_range(9, 13), TECH_W, 0.08)
					_t_arc(trial, rng.randf_range(9.5, 11.0), 180.0, -side, TECH_W + 0.6, 0.0)
					_t_straight(trial, rng.randi_range(4, 7), TECH_W, 0.0)
				"drift":
					# Curva larga de radio constante: para entrar derrapando y sostenerlo largo
					# Parte 53: curva larga y luego otra larga al revés (S de derrape): cabe casi siempre
					var a1 := rng.randf_range(100.0, 150.0)
					_t_straight(trial, rng.randi_range(12, 16), TECH_W, 0.0)
					_t_arc(trial, rng.randf_range(20.0, 28.0), a1, side, TECH_W + 1.2, 0.0)
					_t_straight(trial, rng.randi_range(3, 5), TECH_W, 0.0)
					_t_arc(trial, rng.randf_range(20.0, 28.0), a1 - rng.randf_range(0.0, 40.0), -side, TECH_W + 1.2, 0.0)
					_t_straight(trial, rng.randi_range(4, 7), TECH_W, 0.0)
				"ele":
					# Curva en L: recta rápida y giro seco de 90° (frenar fuerte o entrar derrapando)
					if rng.randf() < 0.4:
						trial["pad"] = (trial["pts"] as PackedVector3Array).size() + 3
					_t_straight(trial, rng.randi_range(12, 18), TECH_W, 0.0)
					_t_arc(trial, rng.randf_range(6.5, 7.8), 90.0, side, TECH_W + 0.8, 0.0)
					_t_straight(trial, rng.randi_range(6, 10), TECH_W, 0.0)
				"ele_doble":
					# Escalera: dos L seguidas en sentidos opuestos con un tramo corto entre medio
					_t_straight(trial, rng.randi_range(12, 16), TECH_W, 0.0)
					_t_arc(trial, rng.randf_range(6.5, 7.8), 90.0, side, TECH_W + 0.8, 0.0)
					_t_straight(trial, rng.randi_range(5, 8), TECH_W, 0.0)
					_t_arc(trial, rng.randf_range(6.5, 7.8), 90.0, -side, TECH_W + 0.8, 0.0)
					_t_straight(trial, rng.randi_range(6, 9), TECH_W, 0.0)
				"espiral":
					# Espiral que sube y pasa por encima de su propia entrada (paso elevado)
					_t_straight(trial, rng.randi_range(8, 12), TECH_W, 0.0)
					var ys0: PackedFloat32Array = trial.get("ys", PackedFloat32Array())
					var cur_y := ys0[ys0.size() - 1] if ys0.size() > 0 else 0.0
					_t_arc(trial, rng.randf_range(17.0, 20.0), rng.randf_range(385.0, 420.0), side, TECH_W + 0.6, 0.15 if cur_y < 14.0 else -0.15)
					trial["h"] = float(trial["h"]) - 360.0 * side
					_t_straight(trial, rng.randi_range(6, 10), TECH_W, 0.0)
				"espiral_angosta":
					# Parte 43 (Edu): sube en espiral por una pista delgada y baja por otra espiral
					# en sentido contrario; a veces congelada para que el carro resbale y se caiga
					var ia := (trial["pts"] as PackedVector3Array).size()
					_t_straight(trial, rng.randi_range(5, 8), TECH_W, 0.0)
					_t_straight(trial, 3, THIN_W + 1.2, 0.0)
					var r_up := rng.randf_range(14.0, 16.5)
					_t_arc(trial, r_up, rng.randf_range(370.0, 400.0), side, THIN_W, 0.17)
					# Puente angosto arriba: separa las dos espirales (no se pisan)
					_t_straight(trial, rng.randi_range(18, 22), THIN_W, 0.0)
					_t_arc(trial, rng.randf_range(14.0, 16.5), rng.randf_range(370.0, 400.0), -side, THIN_W, -0.17)
					_t_straight(trial, 3, THIN_W + 1.2, 0.0)
					_t_straight(trial, rng.randi_range(4, 6), TECH_W, 0.0)
					if rng.randf() < 0.45:
						trial["ice"] = [ia + 9, (trial["pts"] as PackedVector3Array).size() - 6]
				"espiral_bajada":
					# Baja en espiral angosta (solo si la pista ya va alta); a veces con hielo
					var ys1: PackedFloat32Array = trial.get("ys", PackedFloat32Array())
					var cy := ys1[ys1.size() - 1] if ys1.size() > 0 else 0.0
					var ib := (trial["pts"] as PackedVector3Array).size()
					_t_straight(trial, rng.randi_range(5, 8), TECH_W, 0.0)
					_t_straight(trial, 3, THIN_W + 1.2, 0.0)
					_t_arc(trial, rng.randf_range(13.5, 16.0), rng.randf_range(370.0, 420.0), side, THIN_W, -0.17 if cy > 14.0 else 0.17)
					trial["h"] = float(trial["h"]) - 360.0 * side
					_t_straight(trial, 3, THIN_W + 1.2, 0.0)
					_t_straight(trial, rng.randi_range(4, 6), TECH_W, 0.0)
					if rng.randf() < 0.5:
						trial["ice"] = [ib + 9, (trial["pts"] as PackedVector3Array).size() - 6]
				"viento":
					# Salto largo con viento cruzado en ráfagas: hay que apuntar contra el viento
					var land_w2 := rng.randf_range(5.8, 6.8)
					_t_straight(trial, rng.randi_range(24, 30), TECH_W, 0.0)
					var k0 := (trial["pts"] as PackedVector3Array).size()
					_t_straight(trial, 4, TECH_W, 0.0, 1)
					_t_straight(trial, rng.randi_range(6, 7), land_w2, 0.0, 2)
					var k1 := (trial["pts"] as PackedVector3Array).size()
					_t_straight(trial, rng.randi_range(9, 12), land_w2, 0.0)
					_t_straight(trial, 3, TECH_W, 0.0)
					trial["wind"] = [k0, k1, 1.0 if rng.randf() < 0.5 else -1.0, rng.randf_range(17.0, 22.0)]
				"jump":
					# Salto milimétrico: recta larga para tomar velocidad, rampa, hueco y aterrizaje angosto
					var land_w := rng.randf_range(5.4, 6.4)
					_t_straight(trial, rng.randi_range(22, 28), TECH_W, 0.0)
					var j0 := (trial["pts"] as PackedVector3Array).size()
					_t_straight(trial, 3, TECH_W, 0.0, 1)
					_t_straight(trial, rng.randi_range(4, 6), land_w, 0.0, 2)
					trial["ring"] = [j0 + 2, (trial["pts"] as PackedVector3Array).size()]
					_t_straight(trial, rng.randi_range(8, 11), land_w, 0.0)
					_t_straight(trial, 3, TECH_W, 0.0)
				"chicane":
					_t_straight(trial, rng.randi_range(5, 9), TECH_W, 0.0)
					var ang := rng.randf_range(45.0, 70.0)
					_t_arc(trial, rng.randf_range(13.0, 16.0), ang, side, TECH_W, 0.03)
					_t_arc(trial, rng.randf_range(13.0, 16.0), ang, -side, TECH_W, 0.03)
				"ninety":
					_t_straight(trial, rng.randi_range(8, 14), TECH_W, rng.randf_range(-0.06, 0.06))
					_t_arc(trial, rng.randf_range(12.0, 16.0), 90.0, side, TECH_W + 0.6, 0.0)
				"tunel":
					# Túnel: curva larga a oscuras, sin ver la salida
					var t0 := (trial["pts"] as PackedVector3Array).size()
					_t_straight(trial, rng.randi_range(6, 9), TECH_W, 0.0)
					_t_arc(trial, rng.randf_range(22.0, 30.0), rng.randf_range(60.0, 100.0), side, TECH_W, 0.0)
					_t_straight(trial, rng.randi_range(4, 7), TECH_W, 0.0)
					trial["tunel"] = [t0 + 1, (trial["pts"] as PackedVector3Array).size() - 1]
				"peralte":
					# Parte 54 (Edu): curva larga MUY inclinada (28-34°) tipo pared: se toma a fondo
					if absf(h) > 5.0:
						side = -signf(h)
					_t_straight(trial, rng.randi_range(6, 9), TECH_W, 0.0)
					trial["bank_now"] = rng.randf_range(28.0, 34.0) * side
					_t_arc(trial, rng.randf_range(24.0, 34.0), rng.randf_range(80.0, 120.0), side, TECH_W + 1.5, 0.0)
					trial["bank_now"] = 0.0
					_t_straight(trial, rng.randi_range(6, 9), TECH_W, 0.0)
				"peralte_s":
					# Dos curvas peraltadas encadenadas: el peralte cambia de lado en medio
					_t_straight(trial, rng.randi_range(6, 9), TECH_W, 0.0)
					var bs := rng.randf_range(26.0, 32.0)
					var ang := rng.randf_range(70.0, 100.0)
					trial["bank_now"] = bs * side
					_t_arc(trial, rng.randf_range(24.0, 30.0), ang, side, TECH_W + 1.5, 0.0)
					trial["bank_now"] = 0.0
					_t_straight(trial, 4, TECH_W + 1.5, 0.0)
					trial["bank_now"] = -bs * side
					_t_arc(trial, rng.randf_range(24.0, 30.0), ang, -side, TECH_W + 1.5, 0.0)
					trial["bank_now"] = 0.0
					_t_straight(trial, rng.randi_range(6, 9), TECH_W, 0.0)
				"halfpipe":
					# Medio tubo: el piso es una U, puedes subir por las paredes de lado a lado
					_t_straight(trial, 4, 12.0, 0.0)
					trial["hp_now"] = 1.0
					_t_straight(trial, rng.randi_range(8, 12), 12.0, 0.0)
					_t_arc(trial, rng.randf_range(40.0, 60.0), rng.randf_range(25.0, 45.0), side, 12.0, 0.0)
					_t_straight(trial, rng.randi_range(6, 10), 12.0, 0.0)
					trial["hp_now"] = 0.0
					_t_straight(trial, 5, 12.0, 0.0)
					_t_straight(trial, 3, TECH_W, 0.0)
				"sweeper":
					_t_arc(trial, rng.randf_range(26.0, 40.0), rng.randf_range(70.0, 120.0), side, TECH_W, rng.randf_range(-0.07, 0.07))
				"narrow":
					_t_straight(trial, 3, TECH_W, 0.0)
					_t_straight(trial, rng.randi_range(12, 20), TECH_NARROW_W, rng.randf_range(-0.04, 0.04))
					_t_arc(trial, rng.randf_range(20.0, 28.0), rng.randf_range(30.0, 55.0), side, TECH_NARROW_W, 0.0)
					_t_straight(trial, 3, TECH_W, 0.0)
				"hill":
					_t_straight(trial, rng.randi_range(8, 12), TECH_W, rng.randf_range(0.09, 0.13))
					_t_straight(trial, rng.randi_range(3, 5), TECH_W, 0.0)
					_t_straight(trial, rng.randi_range(8, 12), TECH_W, -rng.randf_range(0.09, 0.14))
			if _t_clear(trial, (w["pts"] as PackedVector3Array).size()) and absf(float(trial["h"])) < 100.0:
				for key in ["wind", "ring", "pad", "tunel", "ice"]:
					if trial.has(key):
						match key:
							"wind": winds.append(trial[key])
							"ring": rings.append(trial[key])
							"pad": pads.append(int(trial[key]))
							"tunel": tuns.append(trial[key])
							"ice": ices.append(trial[key])
						trial.erase(key)
				feature_log.append([(w["pts"] as PackedVector3Array).size(), feat])
				used[feat] = int(used.get(feat, 0)) + 1
				if feat == "espiral":
					spirals += 1
				if feat == "espiral_angosta" or feat == "espiral_bajada":
					thin_spirals += 1
				if feat == "jump" or feat == "viento":
					jumps += 1
				w = trial
				last_feat = feat
				fails = 0
			else:
				fails += 1
		if (w["pts"] as PackedVector3Array).size() * SAMPLE_STEP < target * 0.8:
			continue
		var fin := w.duplicate(true)
		_t_straight(fin, 14, TECH_W, 0.0)
		if not _t_clear(fin, (w["pts"] as PackedVector3Array).size()):
			continue
		w = fin
		var pts: PackedVector3Array = w["pts"]
		var grades: PackedFloat32Array = w["grade"]
		var flags: PackedByteArray = w["flag"]
		var n := pts.size()
		# Alturas: integrar pendientes y suavizarlas (sin quiebres bruscos)
		var sm := grades.duplicate()
		for _pass in range(3):
			var tmp := sm.duplicate()
			for i in range(1, n - 1):
				tmp[i] = (sm[i - 1] + sm[i] + sm[i + 1]) / 3.0
			sm = tmp
		var y := 0.0
		for i in range(n):
			if i > 0:
				y += sm[i] * SAMPLE_STEP
			pts[i].y = y
		# Salida plana
		for i in range(mini(10, n)):
			pts[i].y = 0.0 if i < 6 else pts[i].y * float(i - 5) / 5.0
		for j in range(mini(8, n)):
			pts[n - 1 - j].y += 0.02 * (1.0 - float(j) / 8.0)
		# Rampas de salto: suben 0.6 m por muestra (pendiente ~0.3, el carro despega)
		var i2 := 0
		while i2 < n:
			if flags[i2] == 1:
				var base_y := pts[i2 - 1].y if i2 > 0 else 0.0
				jump_points.append(pts[i2])
				var k := 0
				while i2 < n and flags[i2] == 1:
					k += 1
					pts[i2].y = base_y + 0.6 * float(k)
					i2 += 1
				var top := base_y + 0.6 * float(k)
				var gk := 0
				var gn := 0
				while i2 + gn < n and flags[i2 + gn] == 2:
					gn += 1
				while i2 < n and flags[i2] == 2:
					gk += 1
					# La línea de la IA en el aire baja de la rampa al aterrizaje
					pts[i2].y = lerpf(top, base_y, float(gk) / float(gn + 1))
					i2 += 1
			else:
				i2 += 1
		gap_flags = flags
		fire_rings = rings
		boost_pads = pads
		tunnels = tuns
		ice_ranges = ices
		for wd in winds:
			var ka: int = wd[0]
			var kb: int = wd[1]
			if kb >= n:
				continue
			var fa := frame_at(pts, ka)
			wind_zones.append({"a": pts[ka], "b": pts[kb], "dir": fa.basis.x * float(wd[2]), "f": float(wd[3]), "ph": float(ka) * 0.37})
		# Anchos suavizados; los extremos empalman con las piezas de salida/meta
		var wid: PackedFloat32Array = w["wid"]
		var ws := wid.duplicate()
		for _pass in range(2):
			var tmp2 := ws.duplicate()
			for i in range(1, n - 1):
				if flags[i] != 0 or flags[i - 1] != 0 or flags[i + 1] != 0:
					continue # el aterrizaje angosto empieza de golpe
				tmp2[i] = (ws[i - 1] + ws[i] + ws[i + 1]) / 3.0
			ws = tmp2
		for i in range(mini(SAMPLES_PER_SEGMENT, n)):
			var t := float(i) / float(SAMPLES_PER_SEGMENT)
			ws[i] = lerpf(ENTRY_WIDTH, ws[i], t)
			ws[n - 1 - i] = lerpf(ENTRY_WIDTH, ws[n - 1 - i], t)
		custom_widths = ws
		# Peraltes y half-pipe: suavizados para entrar y salir sin escalón
		var bk_raw: PackedFloat32Array = w.get("bk", PackedFloat32Array())
		var hp_raw: PackedFloat32Array = w.get("hp", PackedFloat32Array())
		banks = PackedFloat32Array(); banks.resize(n)
		halfpipe = PackedFloat32Array(); halfpipe.resize(n)
		for i in range(n):
			var sb := 0.0
			var sh := 0.0
			var cnt := 0
			for k in range(-3, 4):
				var q := clampi(i + k, 0, n - 1)
				sb += bk_raw[q] if q < bk_raw.size() else 0.0
				sh += hp_raw[q] if q < hp_raw.size() else 0.0
				cnt += 1
			banks[i] = sb / float(cnt)
			halfpipe[i] = sh / float(cnt)
		last_samples = pts
		return pts
	return PackedVector3Array()


static func _t_dir(h: float) -> Vector3:
	return Vector3(sin(deg_to_rad(h)), 0.0, -cos(deg_to_rad(h)))


static func _t_push(w: Dictionary, p: Vector3, width: float, grade: float, flag: int = 0) -> void:
	if w.has("flag"):
		var fl: PackedByteArray = w["flag"]
		fl.append(flag)
		w["flag"] = fl
	var pts: PackedVector3Array = w["pts"]
	pts.append(p)
	w["pts"] = pts
	var wid: PackedFloat32Array = w["wid"]
	wid.append(width)
	w["wid"] = wid
	var gr: PackedFloat32Array = w["grade"]
	gr.append(grade)
	w["grade"] = gr
	var bka: PackedFloat32Array = w.get("bk", PackedFloat32Array())
	bka.append(float(w.get("bank_now", 0.0)))
	w["bk"] = bka
	var hpa: PackedFloat32Array = w.get("hp", PackedFloat32Array())
	hpa.append(float(w.get("hp_now", 0.0)))
	w["hp"] = hpa
	# Altura aproximada (sin suavizar) para permitir pasos elevados sobre la pista anterior
	var ys: PackedFloat32Array = w.get("ys", PackedFloat32Array())
	var y_prev := ys[ys.size() - 1] if ys.size() > 0 else 0.0
	ys.append(y_prev + grade * SAMPLE_STEP)
	w["ys"] = ys


static func _t_straight(w: Dictionary, count: int, width: float, grade: float, flag: int = 0) -> void:
	for _k in range(count):
		var pts: PackedVector3Array = w["pts"]
		_t_push(w, pts[pts.size() - 1] + _t_dir(w["h"]) * SAMPLE_STEP, width, grade, flag)


static func _t_arc(w: Dictionary, radius: float, angle_deg: float, side: float, width: float, grade: float) -> void:
	var steps := maxi(2, int(round(deg_to_rad(angle_deg) * radius / SAMPLE_STEP)))
	var dh := angle_deg / float(steps) * side
	for _k in range(steps):
		var pts: PackedVector3Array = w["pts"]
		w["h"] = float(w["h"]) + dh * 0.5
		var p := pts[pts.size() - 1] + _t_dir(w["h"]) * SAMPLE_STEP
		w["h"] = float(w["h"]) + dh * 0.5
		_t_push(w, p, width, grade)


static func _t_clear(w: Dictionary, from: int) -> bool:
	# Las muestras nuevas no pueden pisar la pista anterior (ni la pieza de salida).
	var pts: PackedVector3Array = w["pts"]
	var ys: PackedFloat32Array = w.get("ys", PackedFloat32Array())
	var off := pts.size() - ys.size() # la primera muestra no tiene altura registrada
	for i in range(from, pts.size()):
		var p := pts[i]
		if p.z > -START_LEN + 6.0 and absf(p.x) < 12.0:
			return false
		var yi := ys[i - off] if i - off >= 0 else 0.0
		for j in range(0, maxi(0, i - 14)):
			var q := pts[j]
			if Vector2(p.x - q.x, p.z - q.z).length() < 15.0:
				var yj := ys[j - off] if j - off >= 0 else 0.0
				if absf(yi - yj) >= 10.0:
					continue # paso elevado: una pista por encima de la otra
				return false
	return true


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
	var upv := Vector3.UP
	if _is_main(samples) and absf(banks[i]) > 0.01:
		var bk := deg_to_rad(banks[i])
		right = (right * cos(bk) - Vector3.UP * sin(bk)).normalized()
		upv = (-fwd).cross(right).normalized()
	return Transform3D(Basis(right, upv, -fwd), samples[i])


static func _is_main(samples: PackedVector3Array) -> bool:
	var n := samples.size()
	return n > 1 and banks.size() == n and last_samples.size() == n and samples[0] == last_samples[0] and samples[n - 1] == last_samples[n - 1]


static func hp_at(samples: PackedVector3Array, i: int) -> float:
	return halfpipe[i] if _is_main(samples) and halfpipe.size() == samples.size() else 0.0


static var _stud_m: StandardMaterial3D = null
static var _style_mats: Dictionary = {}


# Estilo "autopista elevada": bordillos rojo/blanco fijos, concreto y verde de checkpoint
static func style_mat(key: String) -> StandardMaterial3D:
	# Bordillos según el mundo de la Carrera
	if (key == "curb_r" or key == "curb_w") and THEMES.has(theme):
		var tk := key + "_" + theme
		if not _style_mats.has(tk):
			var t: Dictionary = THEMES[theme]
			var c: Color = t["a"] if key == "curb_r" else t["b"]
			if t.get("glow", false) and c.get_luminance() > 0.3:
				_style_mats[tk] = VisualProps.make_emissive_mat(c, 1.3, 0.4)
			else:
				_style_mats[tk] = TrackPiece._make_mat(c, 0.6, 0.0)
		return _style_mats[tk]
	if _style_mats.has(key):
		return _style_mats[key]
	var m: StandardMaterial3D
	match key:
		"curb_r":
			m = TrackPiece._make_mat(Color("#dc2626"), 0.6, 0.0)
		"curb_w":
			m = TrackPiece._make_mat(Color("#f1f5f9"), 0.6, 0.0)
		"concrete":
			m = TrackPiece._make_mat(Color("#a3a3a3"), 0.92, 0.0)
		"concrete_dark":
			m = TrackPiece._make_mat(Color("#737373"), 0.95, 0.0)
		"steel":
			m = TrackPiece._make_mat(Color("#94a3b8"), 0.45, 0.6)
		"cable":
			m = TrackPiece._make_mat(Color("#e5e7eb"), 0.4, 0.5)
		"cp_green":
			m = VisualProps.make_emissive_mat(Color("#16a34a"), 0.9, 0.3)
		"checker":
			m = StandardMaterial3D.new()
			var img := Image.create(8, 2, false, Image.FORMAT_RGB8)
			for x in range(8):
				for y in range(2):
					img.set_pixel(x, y, Color.WHITE if (x + y) % 2 == 0 else Color("#111111"))
			var tex := ImageTexture.create_from_image(img)
			m.albedo_texture = tex
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			m.roughness = 0.7
	_style_mats[key] = m
	return m


static func _stud_mat() -> StandardMaterial3D:
	if _stud_m == null:
		_stud_m = VisualProps.make_emissive_mat(Color("#fbbf24"), 2.6, 0.3)
	return _stud_m


static var custom_widths := PackedFloat32Array() # ancho por muestra (tramo A → B); vacío = ancho fijo


static func width_at(i: int, n: int, _closed_loop: bool) -> float:
	if custom_widths.size() == n:
		return custom_widths[i]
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
		# No reaparecer en el hueco ni justo antes de una rampa (no daría tiempo de tomar vuelo)
		if gap_flags.size() == n:
			var unsafe := false
			for q in range(s, mini(n, s + 34)):
				if gap_flags[q] != 0:
					unsafe = true
					break
			p.set_meta("unsafe_respawn", unsafe)
		for i in range(s + 2, e + 1, 2):
			p.local_waypoints.append(p.placement_transform.affine_inverse() * samples[i])
		if p.local_waypoints.is_empty():
			p.local_waypoints.append(p.placement_transform.affine_inverse() * samples[e])
		p.exit_transform = p.placement_transform.affine_inverse() * frame_at(samples, e)
		pieces.append(p)
		s = e
		seg_idx += 1
	if runoff_mat == null:
		_add_gates(pieces, samples)
		_add_bridges(pieces, samples, radii)
		if gap_flags.size() == n:
			for z in wind_zones:
				_add_wind_fan(pieces, samples, z)
			for r in fire_rings:
				_add_fire_ring(pieces, samples, int(r[0]), int(r[1]))
			for t in tunnels:
				_add_tunnel(pieces, samples, int(t[0]), int(t[1]))
			for ic in ice_ranges:
				_add_ice(pieces, samples, int(ic[0]), int(ic[1]))
			_add_stands(pieces, samples)
			for pi in boost_pads:
				var hp := pieces[clampi(pi / SAMPLES_PER_SEGMENT, 0, pieces.size() - 1)]
				hp.add_boost_pad(hp.placement_transform.affine_inverse() * samples[pi], 5.0, 3.4)
	return pieces


static func wind_gust(z: Dictionary) -> float:
	# Ráfaga entre 0.1 y 1.0, ciclo de ~4 s distinto en cada salto
	var t := float(Time.get_ticks_msec()) * 0.001
	return 0.55 + 0.45 * sin(t * 1.55 + float(z["ph"]))


static func wind_at(pos: Vector3) -> Vector3:
	# Empuje lateral (m/s²) del viento cruzado en esta posición; cero fuera de los saltos con viento
	for z in wind_zones:
		var a: Vector3 = z["a"]
		var b: Vector3 = z["b"]
		if absf(pos.y - a.y) > 9.0:
			continue
		var ab := Vector2(b.x - a.x, b.z - a.z)
		var l := ab.length()
		if l < 0.5:
			continue
		var ap := Vector2(pos.x - a.x, pos.z - a.z)
		var t := ap.dot(ab) / l
		if t < -4.0 or t > l + 3.0:
			continue
		if absf(ap.cross(ab) / l) > 11.0:
			continue
		return (z["dir"] as Vector3) * float(z["f"]) * wind_gust(z) * wind_mult
	return Vector3.ZERO


static func _host_for(pieces: Array[TrackPiece], i: int) -> Node3D:
	# Nodo en coordenadas de mundo colgado de la pieza que contiene la muestra i
	var hp := pieces[clampi(i / SAMPLES_PER_SEGMENT, 0, pieces.size() - 1)]
	var h := Node3D.new()
	h.transform = hp.placement_transform.affine_inverse()
	hp.add_child(h)
	return h


static func _add_fire_ring(pieces: Array[TrackPiece], samples: PackedVector3Array, k0: int, k1: int) -> void:
	# Aro de fuego sobre el hueco del salto (decorado): pasar por el centro
	if k1 >= samples.size():
		return
	var h := _host_for(pieces, k0)
	var f := frame_at(samples, k0)
	var mid := (samples[k0] + samples[k1]) * 0.5
	mid.y = samples[k0].y + 1.9
	var xf := Transform3D(f.basis, mid)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 4.3
	tm.outer_radius = 4.8
	ring.mesh = tm
	ring.material_override = style_mat("steel")
	ring.transform = xf * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	h.add_child(ring)
	var glow := MeshInstance3D.new()
	var gm := TorusMesh.new()
	gm.inner_radius = 4.15
	gm.outer_radius = 4.35
	glow.mesh = gm
	glow.material_override = VisualProps.make_emissive_mat(Color("#ff7a18"), 3.0, 0.2)
	glow.transform = ring.transform
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	h.add_child(glow)
	var fire := CPUParticles3D.new()
	fire.amount = 90
	fire.lifetime = 0.7
	fire.local_coords = false
	fire.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	fire.emission_ring_axis = Vector3(0.0, 0.0, 1.0)
	fire.emission_ring_radius = 4.55
	fire.emission_ring_inner_radius = 4.2
	fire.emission_ring_height = 0.4
	fire.direction = Vector3(0.0, 1.0, 0.0)
	fire.spread = 25.0
	fire.gravity = Vector3(0.0, 3.0, 0.0)
	fire.initial_velocity_min = 0.8
	fire.initial_velocity_max = 2.2
	fire.scale_amount_min = 0.6
	fire.scale_amount_max = 1.2
	var c := Curve.new()
	c.add_point(Vector2(0.0, 1.0))
	c.add_point(Vector2(1.0, 0.1))
	fire.scale_amount_curve = c
	var fm := SphereMesh.new()
	fm.radius = 0.35
	fm.height = 0.7
	fm.radial_segments = 6
	fm.rings = 3
	fm.material = VisualProps.make_emissive_mat(Color("#ffb020"), 4.0, 0.0)
	fire.mesh = fm
	fire.transform = xf
	h.add_child(fire)


static func _add_stands(pieces: Array[TrackPiece], samples: PackedVector3Array) -> void:
	# Tribunas propias (Blender) con torre de luces a la salida, a mitad y antes de la meta
	var n := samples.size()
	var want := [22, n / 2, n - 30]
	for target in want:
		var placed := false
		for tries in range(40):
			var i := clampi(int(target) + (tries / 2) * (1 if tries % 2 == 0 else -1) * 3, 10, n - 12)
			if gap_flags.size() == n and gap_flags[i] != 0:
				continue
			var f := frame_at(samples, i)
			for sd in [1.0, -1.0]:
				var out := f.basis.x * float(sd)
				var c := samples[i] + out * (width_at(i, n, false) * 0.5 + 9.5)
				var ok := true
				for q in range(0, n, 2):
					if absf(q - i) < 8:
						continue
					var d := samples[q] - c
					if absf(d.y) < 18.0 and Vector2(d.x, d.z).length() < 26.0:
						ok = false
						break
				if not ok:
					continue
				var h := _host_for(pieces, i)
				# Mira hacia la pista: +Z del modelo apunta al centro de la carretera
				var zb := -out
				var xb := Vector3.UP.cross(zb).normalized()
				var bas := Basis(xb, Vector3.UP, zb)
				var base_y := samples[i].y - 0.7
				var st := MeshInstance3D.new()
				st.mesh = ClimbRouteBuilder.glb_mesh(PROP_DIR + "tribuna.glb")
				st.transform = Transform3D(bas, Vector3(c.x, base_y, c.z))
				h.add_child(st)
				var col_m := ClimbRouteBuilder.glb_mesh(PROP_DIR + "pilar_columna.glb")
				for lx in [-10.0, 0.0, 10.0]:
					var leg := MeshInstance3D.new()
					leg.mesh = col_m
					leg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					leg.transform = Transform3D(bas * Basis.from_scale(Vector3(1.0, 60.0, 1.0)), Vector3(c.x, base_y - 60.0, c.z) + xb * lx)
					h.add_child(leg)
				var tl := MeshInstance3D.new()
				tl.mesh = ClimbRouteBuilder.glb_mesh(PROP_DIR + "torre_luces.glb")
				tl.transform = Transform3D(bas, Vector3(c.x, base_y, c.z) + xb * 16.5 + zb * 1.0)
				h.add_child(tl)
				var tleg := MeshInstance3D.new()
				tleg.mesh = col_m
				tleg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				tleg.transform = Transform3D(bas * Basis.from_scale(Vector3(1.3, 60.0, 1.6)), Vector3(c.x, base_y - 60.0, c.z) + xb * 16.5 + zb * 1.0)
				h.add_child(tleg)
				placed = true
				break
			if placed:
				break


static func _add_ice(pieces: Array[TrackPiece], samples: PackedVector3Array, a: int, b: int) -> void:
	# Capa de hielo sobre la pista (se ve) y zona que resbala (car_controller: trigger "ice")
	var n := samples.size()
	b = mini(b, n - 2)
	if b - a < 3:
		return
	var h := _host_for(pieces, a)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var area := Area3D.new()
	area.name = "IceZone"
	area.collision_layer = 8
	area.collision_mask = 2
	area.set_meta("trigger_type", "ice")
	for q in range(a, b):
		var f0 := frame_at(samples, q)
		var f1 := frame_at(samples, q + 1)
		var w0 := (custom_widths[q] if q < custom_widths.size() else ROAD_WIDTH) * 0.5 - 0.05
		var w1 := (custom_widths[q + 1] if q + 1 < custom_widths.size() else ROAD_WIDTH) * 0.5 - 0.05
		var up := Vector3(0.0, 0.035, 0.0)
		var l0 := samples[q] - f0.basis.x * w0 + up
		var r0 := samples[q] + f0.basis.x * w0 + up
		var l1 := samples[q + 1] - f1.basis.x * w1 + up
		var r1 := samples[q + 1] + f1.basis.x * w1 + up
		var nrm := (r0 - l0).cross(l1 - l0).normalized()
		if nrm.y < 0.0:
			nrm = -nrm
		st.set_normal(nrm)
		for v in [l0, l1, r1, l0, r1, r0]:
			st.set_uv(Vector2((v as Vector3).x, (v as Vector3).z) * 0.25)
			st.add_vertex(v)
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(w0 * 2.0 + 0.6, 2.2, samples[q].distance_to(samples[q + 1]) + 0.4)
		col.shape = box
		col.transform = Transform3D(f0.basis, (samples[q] + samples[q + 1]) * 0.5 + Vector3(0.0, 0.9, 0.0))
		area.add_child(col)
	st.index()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _ice_mat()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	h.add_child(mi)
	h.add_child(area)


static var _ice_m: StandardMaterial3D = null


static func _ice_mat() -> StandardMaterial3D:
	if _ice_m == null:
		_ice_m = StandardMaterial3D.new()
		_ice_m.albedo_color = Color(0.45, 0.85, 1.0, 0.85)
		_ice_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_ice_m.roughness = 0.04
		_ice_m.metallic = 0.25
		_ice_m.emission_enabled = true
		_ice_m.emission = Color(0.3, 0.75, 1.0)
		_ice_m.emission_energy_multiplier = 0.45
		_ice_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _ice_m


static func _add_tunnel(pieces: Array[TrackPiece], samples: PackedVector3Array, a: int, b: int) -> void:
	# Túnel de cristal (paredes con colisión, pero se ve a través) sobre un tramo de la pista
	var n := samples.size()
	b = mini(b, n - 1)
	if b - a < 4:
		return
	var h := _host_for(pieces, a)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lights := SurfaceTool.new()
	lights.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 10
	for i in range(a, b):
		var f0 := frame_at(samples, i)
		var f1 := frame_at(samples, i + 1)
		var r0 := width_at(i, n, false) * 0.5 + 0.9
		var r1 := width_at(i + 1, n, false) * 0.5 + 0.9
		for k in range(segs):
			var t0 := PI * float(k) / float(segs)
			var t1 := PI * float(k + 1) / float(segs)
			var p00 := f0.origin + f0.basis.x * cos(t0) * r0 + Vector3.UP * (sin(t0) * r0 * 0.75 - 0.3)
			var p01 := f0.origin + f0.basis.x * cos(t1) * r0 + Vector3.UP * (sin(t1) * r0 * 0.75 - 0.3)
			var p10 := f1.origin + f1.basis.x * cos(t0) * r1 + Vector3.UP * (sin(t0) * r1 * 0.75 - 0.3)
			var p11 := f1.origin + f1.basis.x * cos(t1) * r1 + Vector3.UP * (sin(t1) * r1 * 0.75 - 0.3)
			var nrm := -(f0.basis.x * cos((t0 + t1) * 0.5) + Vector3.UP * sin((t0 + t1) * 0.5)).normalized()
			TrackPiece._add_quad_cw(st, p00, p10, p11, p01, nrm)
		if i % 3 == 0:
			# Parte 52: arcos de neón cada 6 m (la estructura del túnel de cristal)
			var fr := f0.basis.z.normalized()
			for k in range(segs):
				var t0 := PI * float(k) / float(segs)
				var t1 := PI * float(k + 1) / float(segs)
				var q0 := f0.origin + f0.basis.x * cos(t0) * (r0 - 0.06) + Vector3.UP * (sin(t0) * (r0 - 0.06) * 0.75 - 0.3)
				var q1 := f0.origin + f0.basis.x * cos(t1) * (r0 - 0.06) + Vector3.UP * (sin(t1) * (r0 - 0.06) * 0.75 - 0.3)
				var nr := -(f0.basis.x * cos((t0 + t1) * 0.5) + Vector3.UP * sin((t0 + t1) * 0.5)).normalized()
				TrackPiece._add_quad_cw(lights, q0 - fr * 0.18, q0 + fr * 0.18, q1 + fr * 0.18, q1 - fr * 0.18, nr)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	# Parte 52 (Edu: "en los túneles no se ve nada"): túnel de cristal semitransparente
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.55, 0.85, 1.0, 0.16)
	mat.metallic = 0.2
	mat.roughness = 0.05
	mat.rim_enabled = true
	mat.rim = 0.6
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	h.add_child(mi)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	col.shape = mi.mesh.create_trimesh_shape()
	body.add_child(col)
	h.add_child(body)
	var lmi := MeshInstance3D.new()
	lmi.mesh = lights.commit()
	var rib_m := VisualProps.make_emissive_mat(Color("#7dd3fc"), 1.6, 0.2)
	rib_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	lmi.material_override = rib_m
	lmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	h.add_child(lmi)
	# Bocas del túnel con franjas de peligro
	for idx in [a, b]:
		var fe := frame_at(samples, idx)
		var rr := width_at(idx, n, false) * 0.5 + 0.9
		var portal := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(rr * 2.0 + 1.6, 1.2, 0.8)
		portal.mesh = pm
		portal.material_override = ClimbRouteBuilder._mat("hazard")
		portal.transform = Transform3D(fe.basis, fe.origin + Vector3.UP * (rr * 0.75 + 0.2))
		h.add_child(portal)


static func _add_wind_fan(pieces: Array[TrackPiece], samples: PackedVector3Array, z: Dictionary) -> void:
	var a: Vector3 = z["a"]
	var b: Vector3 = z["b"]
	var dir: Vector3 = z["dir"]
	var mid := (a + b) * 0.5
	var host: TrackPiece = null
	var best := 1e9
	for p in pieces:
		var d := p.placement_transform.origin.distance_to(mid)
		if d < best:
			best = d
			host = p
	if host == null:
		return
	var fan := WindFan.new()
	fan.zone = z
	fan.name = "WindFan"
	# El ventilador mira hacia la pista (sopla en la dirección del viento), del lado de donde viene
	var fwd := dir.normalized()
	var up := Vector3.UP
	var basis := Basis(up.cross(-fwd).normalized(), up, -fwd).orthonormalized()
	var origin := mid - fwd * 11.0 + Vector3(0.0, 2.2, 0.0)
	fan.transform = host.placement_transform.affine_inverse() * Transform3D(basis, origin)
	host.add_child(fan)
	# Columna y base a franjas
	var col := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(1.4, 44.0, 1.4)
	col.mesh = cm
	col.material_override = style_mat("concrete_dark")
	col.position = Vector3(0.0, -25.0, 0.6)
	fan.add_child(col)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 2.7
	tm.outer_radius = 3.2
	ring.mesh = tm
	ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	ring.material_override = ClimbRouteBuilder._mat("hazard")
	fan.add_child(ring)
	var hub := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.5
	hm.bottom_radius = 0.5
	hm.height = 1.2
	hub.mesh = hm
	hub.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	hub.material_override = style_mat("steel")
	fan.add_child(hub)
	var rotor := Node3D.new()
	fan.add_child(rotor)
	fan.rotor = rotor
	for k in range(3):
		var blade := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.7, 2.5, 0.12)
		blade.mesh = bm
		blade.material_override = style_mat("curb_w")
		blade.transform = Transform3D(Basis(Vector3.FORWARD, TAU * float(k) / 3.0), Vector3.ZERO) * Transform3D(Basis(Vector3.UP, 0.35), Vector3(0.0, 1.35, 0.0))
		rotor.add_child(blade)
	# Estelas de viento que cruzan el hueco del salto
	var pr := CPUParticles3D.new()
	pr.amount = 70
	pr.lifetime = 1.1
	pr.local_coords = false
	pr.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	pr.emission_box_extents = Vector3(2.6, 2.6, 1.0)
	pr.direction = Vector3(0.0, 0.0, -1.0)
	pr.spread = 4.0
	pr.gravity = Vector3.ZERO
	pr.initial_velocity_min = 18.0
	pr.initial_velocity_max = 24.0
	pr.particle_flag_align_y = true
	var sm := BoxMesh.new()
	sm.size = Vector3(0.06, 1.8, 0.06)
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.albedo_color = Color(1.0, 1.0, 1.0, 0.55)
	sm.material = smat
	pr.mesh = sm
	pr.position = Vector3(0.0, 0.0, -1.0)
	fan.add_child(pr)
	fan.streaks = pr


static func _add_bridges(pieces: Array[TrackPiece], samples: PackedVector3Array, radii: PackedFloat32Array) -> void:
	# Puentes colgantes (solo decorado) en las rectas largas: dos torres, cables y tirantes.
	var n := samples.size()
	var runs: Array = []
	var i := 6
	while i < n - 6:
		var flat_ok := func(q: int) -> bool: return absf(radii[q]) > 140.0 and (gap_flags.size() != n or gap_flags[q] == 0)
		if flat_ok.call(i):
			var j := i
			while j < n - 6 and flat_ok.call(j):
				j += 1
			if j - i >= 22:
				runs.append([i, j])
			i = j + 1
		else:
			i += 1
	runs.sort_custom(func(a, b): return (a[1] - a[0]) > (b[1] - b[0]))
	for r in runs.slice(0, 3):
		_build_bridge(pieces, samples, int(r[0]) + 1, int(r[1]) - 1)


static func _build_bridge(pieces: Array[TrackPiece], samples: PackedVector3Array, a: int, b: int) -> void:
	var n := samples.size()
	var p := pieces[clampi(((a + b) / 2) / SAMPLES_PER_SEGMENT, 0, pieces.size() - 1)]
	var inv := p.placement_transform.affine_inverse()
	var parts: Array[Transform3D] = []
	var span := float(b - a)
	var t0 := 0.18
	var t1 := 0.82
	var top := 17.5
	var low := 2.6
	var cable_h := func(t: float) -> float:
		if t < t0:
			return lerpf(0.8, top, t / t0)
		if t > t1:
			return lerpf(top, 0.8, (t - t1) / (1.0 - t1))
		var u := (t - t0) / (t1 - t0) * 2.0 - 1.0
		return low + (top - low) * u * u
	# Torres
	for tt in [t0, t1]:
		var k := a + int(round(span * tt))
		var f := frame_at(samples, k)
		var hw := width_at(k, n, false) * 0.5 + 1.1
		for sx in [-hw, hw]:
			parts.append(Transform3D(f.basis * Basis.from_scale(Vector3(1.3, 40.0, 1.6)), f.origin + f.basis.x * sx + Vector3(0.0, top + 1.0 - 20.0, 0.0)))
		for hy in [top + 0.6, 9.0]:
			parts.append(Transform3D(f.basis * Basis.from_scale(Vector3(hw * 2.0 + 1.3, 0.9, 1.2)), f.origin + Vector3(0.0, hy, 0.0)))
	# Cables principales y tirantes
	var k := a
	while k < b:
		var k2 := mini(k + 2, b)
		var fa := frame_at(samples, k)
		var fb := frame_at(samples, k2)
		var ha: float = cable_h.call(float(k - a) / span)
		var hb: float = cable_h.call(float(k2 - a) / span)
		var hw := width_at(k, n, false) * 0.5 + 1.1
		for sx in [-hw, hw]:
			var pa: Vector3 = fa.origin + fa.basis.x * sx + Vector3(0.0, ha, 0.0)
			var pb: Vector3 = fb.origin + fb.basis.x * sx + Vector3(0.0, hb, 0.0)
			parts.append(_beam_xf(pa, pb, 0.28))
			var t := float(k - a) / span
			if t > t0 + 0.01 and t < t1 - 0.01:
				var base: Vector3 = fa.origin + fa.basis.x * sx
				parts.append(Transform3D(Basis.from_scale(Vector3(0.12, ha, 0.12)), base + Vector3(0.0, ha * 0.5, 0.0)))
		k = k2
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = BoxMesh.new()
	mm.instance_count = parts.size()
	for q in range(parts.size()):
		mm.set_instance_transform(q, inv * parts[q])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = style_mat("cable")
	p.add_child(mmi)


static func _beam_xf(pa: Vector3, pb: Vector3, thick: float) -> Transform3D:
	# Caja unitaria estirada de pa a pb (eje Z local a lo largo)
	var d := pb - pa
	var len := d.length()
	if len < 0.001:
		return Transform3D(Basis.from_scale(Vector3(thick, thick, thick)), pa)
	var z := d / len
	var up := Vector3.UP if absf(z.y) < 0.95 else Vector3.RIGHT
	var x := up.cross(z).normalized()
	var y := z.cross(x)
	return Transform3D(Basis(x, y, z) * Basis.from_scale(Vector3(thick, thick, len)), (pa + pb) * 0.5)


static func add_checker_line(parent: Node3D, xf: Transform3D, width: float, depth: float = 3.0) -> void:
	# Meta pintada en la carretera: cuadros blanco y negro de lado a lado
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(width, depth)
	mi.mesh = pm
	var m := StandardMaterial3D.new()
	var cols := maxi(4, int(round(width / 1.15)))
	var rows := maxi(2, int(round(depth / 1.15)))
	var img := Image.create(cols, rows, false, Image.FORMAT_RGB8)
	for x in range(cols):
		for y in range(rows):
			img.set_pixel(x, y, Color.WHITE if (x + y) % 2 == 0 else Color("#111111"))
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.roughness = 0.7
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.transform = xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.035, 0.0))
	parent.add_child(mi)


static func add_gantry(parent: Node3D, xf: Transform3D, text: String, half_w: float) -> void:
	# Pórtico de salida/meta con banda a cuadros y letrero (sin colisión)
	for sx in [-half_w - 0.6, half_w + 0.6]:
		var post := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.6, 8.0, 0.6)
		post.mesh = pm
		post.material_override = style_mat("steel")
		post.transform = xf * Transform3D(Basis.IDENTITY, Vector3(sx, 3.0, 0.0))
		parent.add_child(post)
	var band := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(half_w * 2.0 + 1.8, 1.5, 0.4)
	band.mesh = bm
	band.material_override = style_mat("checker")
	band.transform = xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 6.4, 0.0))
	parent.add_child(band)
	var lbl := Label3D.new()
	lbl.text = text
	lbl.font_size = 96
	lbl.pixel_size = 0.02
	lbl.outline_size = 18
	lbl.modulate = Color("#facc15")
	lbl.position = (xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 8.4, 0.0))).origin
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	parent.add_child(lbl)


static func _add_gates(pieces: Array[TrackPiece], samples: PackedVector3Array) -> void:
	# Arcos de neón sobre la pista cada ~120 m (sin colisión): dan ritmo y sensación de velocidad.
	var n := samples.size()
	var k := 30
	var idx := 0
	while k < n - 20:
		var p := pieces[clampi(k / SAMPLES_PER_SEGMENT, 0, pieces.size() - 1)]
		var f := frame_at(samples, k)
		var hw := width_at(k, n, false) * 0.5 + 0.5
		var inv := p.placement_transform.affine_inverse()
		var mat := style_mat("cp_green")
		for sx in [-hw, hw]:
			var post := MeshInstance3D.new()
			var pm := BoxMesh.new()
			pm.size = Vector3(0.3, 6.2, 0.3)
			post.mesh = pm
			post.material_override = mat
			post.transform = inv * Transform3D(f.basis, f.origin + f.basis.x * sx + Vector3(0.0, 3.0, 0.0))
			post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			p.add_child(post)
			p._all_meshes.append(post)
		var bar := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(hw * 2.0 + 0.3, 0.3, 0.3)
		bar.mesh = bm
		bar.material_override = mat
		bar.transform = inv * Transform3D(f.basis, f.origin + Vector3(0.0, 6.0, 0.0))
		bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.add_child(bar)
		p._all_meshes.append(bar)
		k += 60
		idx += 1


static func _over_road(samples: PackedVector3Array, i: int) -> bool:
	# ¿Hay otro tramo de pista debajo de esta muestra? (paso elevado: sin pilar que lo atraviese)
	var p := samples[i]
	for j in range(samples.size()):
		if absi(j - i) < 14:
			continue
		var q := samples[j]
		if q.y < p.y - 3.0 and Vector2(p.x - q.x, p.z - q.z).length() < 10.0:
			return true
	return false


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
	var kick_st := SurfaceTool.new()
	kick_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var down := Vector3(0.0, -TrackPiece.ROAD_THICKNESS, 0.0)
	# Faldón a franjas bajo el borde (solo visual): la cinta flotante se lee mejor a velocidad
	var skirt_a := SurfaceTool.new()
	skirt_a.begin(Mesh.PRIMITIVE_TRIANGLES)
	var skirt_b := SurfaceTool.new()
	skirt_b.begin(Mesh.PRIMITIVE_TRIANGLES)
	var skirt := Vector3(0.0, -(TrackPiece.ROAD_THICKNESS + 1.5), 0.0)

	var gaps := gap_flags.size() == n
	for i in range(s, e):
		if gaps and (gap_flags[i] == 2 or gap_flags[i + 1] == 2):
			# Hueco del salto: sin pista. Tapas verticales en el borde de la rampa y del aterrizaje
			var fc := frame_at(samples, i + 1 if gap_flags[i] != 2 else i)
			if gap_flags[i] != 2 or gap_flags[i + 1] != 2:
				var wc := width_at(i if gap_flags[i] != 2 else i + 1, n, closed_loop) * 0.5
				var cc := inv * fc.origin
				var lrc := inv.basis * fc.basis.x
				var dn := Vector3(0.0, -(TrackPiece.ROAD_THICKNESS + 1.5), 0.0)
				var face := inv.basis * (-fc.basis.z if gap_flags[i] != 2 else fc.basis.z)
				TrackPiece._add_quad_cw(skirt_a, cc + lrc * wc, cc - lrc * wc, cc - lrc * wc + dn, cc + lrc * wc + dn, face)
				TrackPiece._add_quad_cw(skirt_a, cc - lrc * wc, cc + lrc * wc, cc + lrc * wc + dn, cc - lrc * wc + dn, -face)
			continue
		var is_kick := gaps and gap_flags[i] == 1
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
		# Parte 54: half-pipe (sección en U con paredes que se pueden subir)
		var hp0 := hp_at(samples, i)
		var hp1 := hp_at(samples, i + 1)
		if hp0 > 0.01 or hp1 > 0.01:
			var K := 14
			for k in range(K):
				var u0 := -1.0 + 2.0 * float(k) / float(K)
				var u1 := -1.0 + 2.0 * float(k + 1) / float(K)
				var a0 := c0 + lr0 * (u0 * w0) + Vector3.UP * (HP_H * hp0 * pow(absf(u0), 2.4))
				var b0 := c0 + lr0 * (u1 * w0) + Vector3.UP * (HP_H * hp0 * pow(absf(u1), 2.4))
				var a1 := c1 + lr1 * (u0 * w1) + Vector3.UP * (HP_H * hp1 * pow(absf(u0), 2.4))
				var b1 := c1 + lr1 * (u1 * w1) + Vector3.UP * (HP_H * hp1 * pow(absf(u1), 2.4))
				TrackPiece._add_quad_cw(road, a0, a1, b1, b0, Vector3.UP)
				# franjas de color en las paredes para leer la curva
				if absf(u0) > 0.55 and (i / 2) % 2 == 0:
					var lift := Vector3(0.0, 0.02, 0.0)
					TrackPiece._add_quad_cw(curb_red, a0 + lift, a1 + lift, b1 + lift, b0 + lift, Vector3.UP)
					has_curb = true
			# Borde: labio casi vertical arriba de cada pared (te mantiene adentro)
			for sd: float in [-1.0, 1.0]:
				var e0 := c0 + lr0 * (sd * w0) + Vector3.UP * (HP_H * hp0)
				var e1 := c1 + lr1 * (sd * w1) + Vector3.UP * (HP_H * hp1)
				var t0 := e0 + lr0 * (sd * 0.5) + Vector3.UP * (1.3 * hp0 + 0.05)
				var t1 := e1 + lr1 * (sd * 0.5) + Vector3.UP * (1.3 * hp1 + 0.05)
				if sd < 0.0:
					TrackPiece._add_quad_cw(road, t0, t1, e1, e0, lr0)
				else:
					TrackPiece._add_quad_cw(road, e0, e1, t1, t0, -lr0)
				TrackPiece._add_quad_cw(curb_white, t0 + Vector3(0, -0.01, 0), t1 + Vector3(0, -0.01, 0), t1 + down, t0 + down, lr0 * sd)
				has_curb = true
			# Fondo
			TrackPiece._add_quad_cw(road, rr0 + down, rr1 + down, l1 + down, l0 + down, Vector3.DOWN)
			if i % 4 < 2:
				var up2 := Vector3(0.0, 0.012, 0.0)
				TrackPiece._add_quad_cw(lines, c0 - lr0 * 0.16 + up2, c1 - lr1 * 0.16 + up2, c1 + lr1 * 0.16 + up2, c0 + lr0 * 0.16 + up2, Vector3.UP)
			continue
		# Calzada: superficie, fondo y laterales
		if is_kick:
			TrackPiece._add_quad_cw(kick_st, l0 + Vector3(0, 0.01, 0), l1 + Vector3(0, 0.01, 0), rr1 + Vector3(0, 0.01, 0), rr0 + Vector3(0, 0.01, 0), Vector3.UP)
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
		var ew := 0.2
		var eo := 0.95 if runoff_mat == null else 0.35
		var eup := Vector3(0.0, 0.01, 0.0)
		TrackPiece._add_quad_cw(lines, l0 + lr0 * eo + eup, l1 + lr1 * eo + eup, l1 + lr1 * (eo + ew) + eup, l0 + lr0 * (eo + ew) + eup, Vector3.UP)
		TrackPiece._add_quad_cw(lines, rr0 - lr0 * (eo + ew) + eup, rr1 - lr1 * (eo + ew) + eup, rr1 - lr1 * eo + eup, rr0 - lr0 * eo + eup, Vector3.UP)
		# Pianos rojo/blanco en el interior (y exterior) de las curvas cerradas
		var rad := radii[i]
		if runoff_mat == null:
			# Bordillo rojo/blanco continuo en ambas orillas (más ancho por dentro de las curvas)
			has_curb = true
			var cup2 := Vector3(0.0, 0.03, 0.0)
			var stc := curb_red if ((i / 2) % 2 == 0) else curb_white
			var cin := 1.3 if absf(rad) < 40.0 else 0.75
			var cl := cin if rad < 0.0 else 0.75
			var cr := cin if rad > 0.0 else 0.75
			TrackPiece._add_quad_cw(stc, l0 + cup2, l1 + cup2, l1 + lr1 * cl + cup2, l0 + lr0 * cl + cup2, Vector3.UP)
			TrackPiece._add_quad_cw(stc, rr0 - lr0 * cr + cup2, rr1 - lr1 * cr + cup2, rr1 + cup2, rr0 + cup2, Vector3.UP)
		elif absf(rad) < 45.0:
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

	var kick_mesh := kick_st.commit()
	if kick_mesh != null and kick_mesh.get_surface_count() > 0:
		var kmi := MeshInstance3D.new()
		kmi.mesh = kick_mesh
		kmi.material_override = ClimbRouteBuilder._mat("kick")
		p.add_child(kmi)
		p._all_meshes.append(kmi)
	var line_mi := MeshInstance3D.new()
	line_mi.mesh = lines.commit()
	line_mi.material_override = TrackPiece.mat_curb_white() if runoff_mat != null else style_mat("curb_w")
	line_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.add_child(line_mi)
	p._all_meshes.append(line_mi)

	if has_curb:
		var cmats := [TrackPiece.mat_curb_red(), TrackPiece.mat_curb_white()] if runoff_mat != null else [style_mat("curb_r"), style_mat("curb_w")]
		for pair in [[curb_red, cmats[0]], [curb_white, cmats[1]]]:
			var cm := MeshInstance3D.new()
			cm.mesh = (pair[0] as SurfaceTool).commit()
			if cm.mesh == null or cm.mesh.get_surface_count() == 0:
				continue
			cm.material_override = pair[1]
			cm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			p.add_child(cm)
			p._all_meshes.append(cm)

	if runoff_mat == null:
		for pair in [[skirt_a, style_mat("concrete")], [skirt_b, style_mat("concrete")]]:
			var smi := MeshInstance3D.new()
			smi.mesh = (pair[0] as SurfaceTool).commit()
			if smi.mesh == null or smi.mesh.get_surface_count() == 0:
				continue
			smi.material_override = pair[1]
			smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			p.add_child(smi)
			p._all_meshes.append(smi)
		# Ojos de gato en los bordes cada 6 m (sin colisión): marcan la orilla de noche y a velocidad
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var stud := BoxMesh.new()
		stud.size = Vector3(0.28, 0.1, 0.5)
		mm.mesh = stud
		var studs: Array[Transform3D] = []
		for i in range(s, e):
			if i % 3 != 0 or (gaps and gap_flags[i] == 2):
				continue
			var fs := frame_at(samples, i)
			var hws := width_at(i, n, closed_loop) * 0.5 - 0.12
			for sx in [-hws, hws]:
				studs.append(inv * Transform3D(fs.basis, fs.origin + fs.basis.x * sx + Vector3(0.0, 0.04, 0.0)))
		mm.instance_count = studs.size()
		for q in range(studs.size()):
			mm.set_instance_transform(q, studs[q])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = _stud_mat()
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.add_child(mmi)
		# Pilar de concreto con cabezal (sin colisión) que baja hasta el agua
		if seg_idx % 2 == 0 and not (gaps and gap_flags[(s + e) / 2] != 0) and not _over_road(samples, (s + e) / 2):
			var mid_p := (s + e) / 2
			var fp := frame_at(samples, mid_p)
			var pil_h := 40.0 + maxf(0.0, fp.origin.y)
			var top_y := -TrackPiece.ROAD_THICKNESS - 1.5
			# Pilar propio (Blender): cabezal tipo martillo + columna estirada hasta el agua
			var cap := MeshInstance3D.new()
			cap.mesh = ClimbRouteBuilder.glb_mesh(PROP_DIR + "pilar_cabezal.glb")
			var cap_w := width_at(mid_p, n, closed_loop) * 0.8 / 7.0
			cap.transform = inv * Transform3D(fp.basis * Basis.from_scale(Vector3(cap_w, 1.0, 1.0)), fp.origin + Vector3(0.0, top_y - 1.36, 0.0))
			cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			p.add_child(cap)
			p._all_meshes.append(cap)
			var pil := MeshInstance3D.new()
			pil.mesh = ClimbRouteBuilder.glb_mesh(PROP_DIR + "pilar_columna.glb")
			pil.transform = inv * Transform3D(fp.basis * Basis.from_scale(Vector3(1.0, pil_h, 1.0)), fp.origin + Vector3(0.0, top_y - 1.36 - pil_h, 0.0))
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
