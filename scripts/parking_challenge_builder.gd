class_name ParkingChallengeBuilder
extends RefCounted

## Parqueo de retos: una plaza central rodeada de "sitios" con un puesto difícil de
## alcanzar (techo, isla con salto, túnel, puente angosto, escalón, slalom, laberinto,
## bajo el puente, garaje alto y contenedores). TODOS los carros deben estacionar en
## TODOS los puestos (en cualquier orden); el que termine primero gana.
##
## Cada sitio se arma en su propio marco local: origen en la entrada, -Z = hacia afuera.
## Todos se recorren de punta a punta (entrada → puesto → salida), así nadie tiene que
## dar la vuelta en una plataforma angosta.

const RING_HALF_W := 4.5
const PLAZA_HALF := 12.0
const SPOKE_W := 8.0
const SIDE_OUT := 14.0 # carril de regreso, a la derecha de cada reto
const RETURN_HALF_W := 3.5
const BAY_W := 3.0
const BAY_L := 4.2
const KICK_GRADE := 0.344 # 19°: el carro sale disparado al final
const ALL_SITES: Array[String] = ["techo", "isla", "puente", "escalon", "laberinto", "tunel", "slalom", "bajo_puente", "garaje", "contenedores", "doble_salto", "zigzag"]
# Sitios "de altura/salto" y sitios "a ras": se mezclan para que cada partida tenga de los dos
const AIR_SITES: Array[String] = ["techo", "isla", "puente", "escalon", "garaje", "contenedores", "doble_salto", "zigzag"]
const GROUND_SITES: Array[String] = ["laberinto", "tunel", "slalom", "bajo_puente"]
const SITE_NAMES := {
	"techo": "Techo", "isla": "Isla (salto)", "puente": "Puente angosto", "escalon": "Escalón",
	"laberinto": "Laberinto", "tunel": "Túnel", "slalom": "Slalom", "bajo_puente": "Bajo el puente",
	"garaje": "Garaje alto", "contenedores": "Contenedores", "doble_salto": "Doble salto", "zigzag": "Tablones en zigzag",
}

static var _mats: Dictionary = {}


static var ring_radius := 45.0


static var last_seed := 0
static var next_seed := 0 # para pruebas: fuerza la semilla de la próxima pista


static func build(arena: ParkingArena, cars: Array[CarController], count: int, seed_val: int = 0) -> void:
	RaceTrackBuilder.theme = "" # el parqueo usa la carretera estándar
	var builder := TrackPiece.new()
	builder.name = "ChallengeLot"
	arena.add_child(builder)
	var rng := RandomNumberGenerator.new()
	if seed_val == 0 and next_seed != 0:
		seed_val = next_seed
		next_seed = 0
	if seed_val == 0:
		rng.randomize()
		seed_val = rng.randi_range(1, 999999)
	rng.seed = seed_val
	last_seed = seed_val
	var n := clampi(count, 1, 10)
	# Sitios al azar en cada partida: ~2/3 de altura o salto y el resto a ras, en orden aleatorio
	var air := AIR_SITES.duplicate()
	var ground := GROUND_SITES.duplicate()
	_shuffle(air, rng)
	_shuffle(ground, rng)
	var n_ground := clampi(int(round(float(n) / 3.0)), 1, ground.size())
	var picks: Array[String] = []
	picks.assign(ground.slice(0, n_ground) + air.slice(0, n - n_ground))
	_shuffle(picks, rng)

	# Carretera elevada sinuosa (la misma de Carrera) en circuito cerrado; los retos cuelgan
	# a los lados. Si te caes, vuelves a la carretera (ver ParkingArena.get_fall_respawn).
	# Se prueba con circuitos cada vez más grandes hasta que caben todos los retos
	var road := PackedVector3Array()
	var rn := 0
	var found: Array = [] # [site, def, tmp_b, tmp_a, i]
	var r0 := 64.0 if n <= 5 else 104.0
	for grow in range(4):
		for f in found:
			(f[2] as Node).free()
			(f[3] as Node).free()
		found.clear()
		road = _road_loop(rng, r0)
		rn = road.size()
		var placed: Array = [] # [Transform3D inverso, rect Rect2 (x, z)]
		for i in range(n):
			var base_idx := int((float(i) + 0.5) / float(n) * float(rn)) % rn
			# Primero cerca de su lugar ideal; si no cabe, recorre toda la carretera buscando hueco
			var tries: Array[int] = []
			for attempt in range(22):
				tries.append(posmod(base_idx + (attempt + 1) / 2 * 5 * (1 if attempt % 2 == 1 else -1), rn))
			for k in range(0, rn, 6):
				tries.append(posmod(base_idx + 55 + k, rn))
			for ai in tries:
				var site := _site_frame(road, ai)
				var tmp_b := TrackPiece.new()
				var tmp_a := ParkingArena.new()
				var def := _build_site(tmp_b, tmp_a, site, picks[i], rng)
				var rect := Rect2(-11.0, float(def["far_z"]) - 15.0, SIDE_OUT + RETURN_HALF_W + 12.0, -float(def["far_z"]) + 16.0)
				if _site_fits(road, ai, site, rect, placed):
					placed.append([site.affine_inverse(), rect, site])
					def["attach"] = ai
					found.append([site, def, tmp_b, tmp_a, i])
					break
				tmp_b.free()
				tmp_a.free()
		if found.size() >= n:
			break
		r0 *= 1.22
	found.sort_custom(func(x, y): return int(x[1]["attach"]) < int(y[1]["attach"]))

	arena.road_samples = road
	arena.ring_half_w = RING_HALF_W
	var saved_w := RaceTrackBuilder.custom_widths
	var saved_g := RaceTrackBuilder.gap_flags
	var cw := PackedFloat32Array()
	cw.resize(rn)
	cw.fill(RING_HALF_W * 2.0)
	RaceTrackBuilder.custom_widths = cw
	RaceTrackBuilder.gap_flags = PackedByteArray()
	for seg in RaceTrackBuilder.build_segments(road, true, null):
		arena.add_child(seg)
	RaceTrackBuilder.custom_widths = saved_w
	RaceTrackBuilder.gap_flags = saved_g

	arena._sites.clear()
	arena._hop_points.clear()
	var built := 0
	for f in found:
		var site: Transform3D = f[0]
		var def: Dictionary = f[1]
		var i: int = f[4]
		_adopt(f[2], builder)
		_adopt(f[3], arena)
		built += 1
		var ang := float(def["attach"])
		var far_z: float = def["far_z"]
		var tint := Color.from_hsv(float(i) / float(n), 0.75, 1.0)
		# Piso flotante de las partes a nivel 0 del reto
		for bz in def.get("base", []):
			_slab(builder, site, float(bz[0]), float(bz[1]), float(bz[2]), 0.0)
		# Vuelta en U al final y carril de regreso al anillo
		var tz0: float = def.get("turn_z", far_z + 4.0)
		var tz1 := far_z - 12.0
		_slab(builder, site, tz0, tz1, SIDE_OUT + RETURN_HALF_W + 8.5, (SIDE_OUT + RETURN_HALF_W - 8.5) * 0.5)
		_slab(builder, site, 5.5, tz0 + 0.5, RETURN_HALF_W * 2.0, SIDE_OUT)
		for z in range(int(tz0) + 6, 0, 8):
			_box(builder, site * Transform3D(Basis(Vector3.UP, PI), Vector3(SIDE_OUT, 0.02, float(z))), Vector3(0.6, 0.02, 2.6), VisualProps.make_emissive_mat(tint, 1.0, 0.4), false)
		var back := Label3D.new()
		back.text = "↩ REGRESO"
		back.font_size = 64
		back.pixel_size = 0.02
		back.modulate = tint
		back.outline_size = 14
		back.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		back.position = site * Vector3(SIDE_OUT, 3.0, tz0 - 4.0)
		arena.add_child(back)
		# Puesto
		var sp := ParkingSpot.new()
		sp.spot_name = "%d. %s" % [built, SITE_NAMES.get(picks[i], picks[i])]
		sp.points_value = 0
		sp.bay_w = BAY_W
		sp.bay_l = BAY_L
		sp.multi = true
		sp.strict = true
		sp.tint = tint
		sp.transform = site * (def["spot"] as Transform3D)
		sp.spot_claimed.connect(arena._on_spot_claimed)
		arena.add_child(sp)
		arena.spots.append(sp)
		# Ruta de los bots: del anillo al reto, puesto, vuelta en U y carril de regreso
		var entry: Array = []
		entry.append({"p": site * Vector3(0.0, 0.0, RING_HALF_W), "v": 16.0})
		for e in def["entry"]:
			entry.append({"p": site * (e["p"] as Vector3), "v": float(e.get("v", 26.0))})
		var exit_pts: Array = []
		for e in def["exit"]:
			exit_pts.append({"p": site * (e["p"] as Vector3), "v": float(e.get("v", 26.0))})
		exit_pts.append({"p": site * Vector3(1.0, 0.0, tz1 + 5.0), "v": 8.0})
		exit_pts.append({"p": site * Vector3(SIDE_OUT * 0.5, 0.0, tz1 + 3.5), "v": 7.0})
		exit_pts.append({"p": site * Vector3(SIDE_OUT, 0.0, tz1 + 6.0), "v": 8.0})
		exit_pts.append({"p": site * Vector3(SIDE_OUT, 0.0, tz0 * 0.5), "v": 22.0})
		exit_pts.append({"p": site * Vector3(SIDE_OUT, 0.0, -2.0), "v": 12.0})
		exit_pts.append({"p": site * Vector3(SIDE_OUT, 0.0, RING_HALF_W), "v": 10.0})
		arena._sites.append({"spot": sp, "entry": entry, "exit": exit_pts, "ang": ang, "attach": int(def["attach"])})
		for hp in def.get("hops", []):
			arena._hop_points.append(site * (hp as Vector3))
		# Arco de entrada con el nombre del sitio
		var hw: float = float(def.get("entry_hw", 3.5)) + 0.7
		var arch_mat := VisualProps.make_emissive_mat(tint, 1.4, 0.3)
		for sx in [-hw, hw]:
			_box(builder, site * Transform3D(Basis.IDENTITY, Vector3(sx, -5.0, -0.6)), Vector3(0.5, 15.0, 0.5), _mat("side"), false)
		_box(builder, site * Transform3D(Basis.IDENTITY, Vector3(0.0, 5.6, -0.6)), Vector3(hw * 2.0 + 0.5, 0.5, 0.5), arch_mat, false)
		var lbl := Label3D.new()
		lbl.text = sp.spot_name.to_upper()
		lbl.font_size = 84
		lbl.pixel_size = 0.02
		lbl.modulate = tint
		lbl.outline_size = 16
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.position = site * Vector3(0.0, 7.0, -0.6)
		arena.add_child(lbl)

	arena.spots_per_player = arena.spots.size()
	# Salidas: sobre la carretera, en fila, mirando hacia adelante
	arena._own_spawns.clear()
	for k in range(cars.size()):
		var f := RaceTrackBuilder.frame_at(road, 4 + k * 4)
		var lane := -2.0 if k % 2 == 0 else 2.0
		arena._own_spawns.append(Transform3D(f.basis, f.origin + f.basis.x * lane + Vector3(0.0, 0.65, 0.0)))


static func _road_loop(rng: RandomNumberGenerator, r0: float) -> PackedVector3Array:
	# Circuito cerrado que ondula (horquillas suaves y eses) con lomas bajas
	for attempt in range(12):
		var jit := lerpf(0.26, 0.08, float(attempt) / 11.0)
		var k1 := float(rng.randi_range(2, 3))
		var k2 := float(rng.randi_range(4, 6))
		var p1 := rng.randf_range(0.0, TAU)
		var p2 := rng.randf_range(0.0, TAU)
		var p3 := rng.randf_range(0.0, TAU)
		var dense := PackedVector3Array()
		for q in range(721):
			var th := TAU * float(q) / 720.0
			var r := r0 * (1.0 + jit * (0.6 * sin(k1 * th + p1) + 0.4 * sin(k2 * th + p2)))
			dense.append(Vector3(sin(th) * r, 0.0 * p3, -cos(th) * r)) # plana: los retos se enganchan a nivel
		# Re-muestrear cada 2 m
		var out := PackedVector3Array([dense[0]])
		var acc := 0.0
		for q in range(1, dense.size()):
			var seg := dense[q] - dense[q - 1]
			var l := seg.length()
			var t0 := 0.0
			while acc + (l - t0) >= RaceTrackBuilder.SAMPLE_STEP:
				t0 += RaceTrackBuilder.SAMPLE_STEP - acc
				acc = 0.0
				out.append(dense[q - 1] + seg * (t0 / l))
			acc += l - t0
		if RaceTrackBuilder.min_turn_radius(out) >= 16.0:
			return out
	var fb := PackedVector3Array()
	for q in range(int(TAU * r0 / 2.0) + 1):
		var th := TAU * float(q) / (TAU * r0 / 2.0)
		fb.append(Vector3(sin(th) * r0, 0.0, -cos(th) * r0))
	return fb


static func _site_frame(road: PackedVector3Array, i: int) -> Transform3D:
	# Sitio a la orilla de afuera de la carretera: su -Z apunta hacia afuera del circuito
	var f := RaceTrackBuilder.frame_at(road, i)
	var out := f.basis.x
	var flat := Vector3(f.origin.x, 0.0, f.origin.z)
	if out.dot(flat) < 0.0:
		out = -out
	var z := -out
	var x := Vector3.UP.cross(z).normalized()
	return Transform3D(Basis(x, Vector3.UP, z), f.origin + out * RING_HALF_W)


static func _site_fits(road: PackedVector3Array, ai: int, site: Transform3D, rect: Rect2, placed: Array) -> bool:
	var inv := site.affine_inverse()
	var rn := road.size()
	# La carretera propia corre por z = +RING_HALF_W: solo choca si se mete dentro del reto
	var rr := Rect2(rect.position, Vector2(rect.size.x, minf(rect.end.y, -2.5) - rect.position.y)).grow(RING_HALF_W + 1.5)
	for q in range(rn):
		var dq: int = mini(absi(q - ai), rn - absi(q - ai))
		if dq < 9:
			continue
		var lp := inv * road[q]
		if rr.has_point(Vector2(lp.x, lp.z)):
			return false
	# Contra los sitios ya puestos (en ambos sentidos)
	for pl in placed:
		var pinv: Transform3D = pl[0]
		var prect: Rect2 = pl[1]
		var psite: Transform3D = pl[2]
		for pair in [[site, rect, pinv, prect], [psite, prect, inv, rect]]:
			var sa: Transform3D = pair[0]
			var ra: Rect2 = pair[1]
			var ib: Transform3D = pair[2]
			var rb: Rect2 = (pair[3] as Rect2).grow(2.0)
			var x := ra.position.x
			while x <= ra.end.x:
				var z := ra.position.y
				while z <= ra.end.y:
					var lp2 := ib * (sa * Vector3(x, 0.0, z))
					if rb.has_point(Vector2(lp2.x, lp2.z)):
						return false
					z += 4.0
				x += 4.0
	return true


static func _adopt(from: Node, to: Node) -> void:
	# Pasa los nodos construidos en un sitio de prueba a su lugar definitivo
	for child in from.get_children():
		from.remove_child(child)
		to.add_child(child)
	if from is TrackPiece and to is TrackPiece:
		(to as TrackPiece)._all_meshes.append_array((from as TrackPiece)._all_meshes)
		(to as TrackPiece)._all_colliders.append_array((from as TrackPiece)._all_colliders)
	from.free()


static func _build_ring(b: TrackPiece, r: float, hw: float) -> void:
	# Anillo flotante (corona) con costados a franjas y bordes blancos.
	var top := SurfaceTool.new()
	top.begin(Mesh.PRIMITIVE_TRIANGLES)
	var red := SurfaceTool.new()
	red.begin(Mesh.PRIMITIVE_TRIANGLES)
	var white := SurfaceTool.new()
	white.begin(Mesh.PRIMITIVE_TRIANGLES)
	var edge := SurfaceTool.new()
	edge.begin(Mesh.PRIMITIVE_TRIANGLES)
	var edge_w := SurfaceTool.new()
	edge_w.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := int(TAU * r / 2.0)
	var th := Vector3(0.0, -0.7, 0.0)
	var up := Vector3(0.0, 0.015, 0.0)
	for k in range(segs):
		var a0 := TAU * float(k) / float(segs)
		var a1 := TAU * float(k + 1) / float(segs)
		var d0 := Vector3(sin(a0), 0.0, -cos(a0))
		var d1 := Vector3(sin(a1), 0.0, -cos(a1))
		var i0 := d0 * (r - hw)
		var i1 := d1 * (r - hw)
		var o0 := d0 * (r + hw)
		var o1 := d1 * (r + hw)
		# Al avanzar el ángulo la izquierda del "carril" queda hacia afuera (o) y la derecha hacia adentro (i)
		TrackPiece._add_quad_cw(top, o0, o1, i1, i0, Vector3.UP)
		TrackPiece._add_quad_cw(top, i0 + th, i1 + th, o1 + th, o0 + th, Vector3.DOWN)
		var side: SurfaceTool = red if (k / 2) % 2 == 0 else white
		TrackPiece._add_quad_cw(side, o0 + th, o1 + th, o1, o0, d0)
		TrackPiece._add_quad_cw(side, i0, i1, i1 + th, i0 + th, -d0)
		var ew := 0.7
		var et: SurfaceTool = edge if k % 2 == 0 else edge_w
		TrackPiece._add_quad_cw(et, o0 + up, o1 + up, o1 - d1 * ew + up, o0 - d0 * ew + up, Vector3.UP)
		TrackPiece._add_quad_cw(et, i0 + d0 * ew + up, i1 + d1 * ew + up, i1 + up, i0 + up, Vector3.UP)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	b.add_child(body)
	b._all_colliders.append(body)
	for pair in [[top, "road", true], [red, "side", false], [white, "side", false], [edge, "curb_r", false], [edge_w, "curb_w", false]]:
		var mi := MeshInstance3D.new()
		mi.mesh = (pair[0] as SurfaceTool).commit()
		mi.material_override = _mat(pair[1])
		b.add_child(mi)
		b._all_meshes.append(mi)
		if pair[2]:
			var col := CollisionShape3D.new()
			col.shape = mi.mesh.create_trimesh_shape()
			body.add_child(col)
	# Pilares que se pierden hacia abajo
	for k in range(8):
		var a := TAU * (float(k) + 0.5) / 8.0
		var pil := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 1.0
		cyl.bottom_radius = 1.6
		cyl.height = 40.0
		cyl.radial_segments = 10
		pil.mesh = cyl
		pil.material_override = RaceTrackBuilder.style_mat("concrete_dark")
		pil.position = Vector3(sin(a) * r, -20.7, -cos(a) * r)
		b.add_child(pil)
		b._all_meshes.append(pil)


static func _slab(b: TrackPiece, site: Transform3D, z0: float, z1: float, w: float, x: float) -> void:
	# Losa flotante a nivel 0 (de z0 a z1, z1 más lejos) con costados rojos y bordes blancos.
	var len := absf(z0 - z1)
	var cz := (z0 + z1) * 0.5
	_box(b, site * Transform3D(Basis.IDENTITY, Vector3(x, -0.35, cz)), Vector3(w, 0.7, len), _mat("road"), true)
	_box(b, site * Transform3D(Basis.IDENTITY, Vector3(x, -0.72, cz)), Vector3(w + 0.1, 0.06, len + 0.1), _mat("side"), false)
	for sx in [-1.0, 1.0]:
		_box(b, site * Transform3D(Basis.IDENTITY, Vector3(x + sx * (w * 0.5 - 0.13), 0.012, cz)), Vector3(0.25, 0.02, len), _mat("edge"), false)


static func _build_site(b: TrackPiece, arena: ParkingArena, site: Transform3D, kind: String, rng: RandomNumberGenerator) -> Dictionary:
	# Cada sitio cambia de forma en cada partida (alturas, anchos, saltos, lado de los muros...)
	var s := 1.0 if rng.randf() < 0.5 else -1.0 # espejo izquierda/derecha
	match kind:
		"techo":
			# Rampa a un techo, puesto arriba, rampa de bajada al otro lado
			var h := snappedf(rng.randf_range(4.5, 7.0), 0.25)
			var top := rng.randf_range(12.0, 18.0)
			var tw := rng.randf_range(8.5, 10.5)
			var up := h * 4.0
			_strip(b, site, 0.0, 0.0, -up, h, 7.0)
			_strip(b, site, -up, h, -up - top, h, tw, "road", false)
			_garage_building(b, arena, site, -up, -up - top, tw, h)
			_strip(b, site, -up - top, h, -up - top - up, 0.0, 7.0)
			var end := -up * 2.0 - top
			return {"spot": _spot_xf(0.0, h, -up - top * 0.5), "far_z": end - 4.0, "turn_z": end,
				"entry": [{"p": Vector3(0, 0, 0)}, {"p": Vector3(0, h, -up - 1.0), "v": 12.0}],
				"exit": [{"p": Vector3(0, h, -up - top - 1.0), "v": 10.0}, {"p": Vector3(0, 0, end - 2.0)}]}
		"isla":
			# Rampa con trampolín, vacío y una isla con el puesto
			var gap := snappedf(rng.randf_range(7.0, 10.5), 0.5)
			var iw := rng.randf_range(7.5, 10.0)
			_strip(b, site, 0.0, 0.0, -18.0, 3.5, 7.0)
			_strip(b, site, -18.0, 3.5, -22.0, 3.5 + 4.0 * KICK_GRADE, 7.0, "kick")
			var z0 := -22.0 - gap
			_strip(b, site, z0, 4.0, z0 - 32.0, 4.0, iw)
			_strip(b, site, z0 - 32.0, 4.0, z0 - 48.0, 0.0, 7.0)
			_hoop(b, site, Vector3(0.0, 6.2, -22.0 - gap * 0.5), 0)
			return {"spot": _spot_xf(0.0, 4.0, z0 - 24.0), "far_z": z0 - 52.0, "turn_z": z0 - 48.0,
				"entry": [{"p": Vector3(0, 0, 0)}, {"p": Vector3(0, 3.5, -18)}, {"p": Vector3(0, 4.0, z0 - 10.0), "v": 30.0}],
				"exit": [{"p": Vector3(0, 4, z0 - 33.0), "v": 10.0}, {"p": Vector3(0, 0, z0 - 50.0)}]}
		"puente":
			# Subida, viga angosta, plataforma con el puesto y bajada
			var bw := snappedf(rng.randf_range(2.7, 3.5), 0.1)
			var bl := rng.randf_range(16.0, 26.0)
			var h := rng.randf_range(4.0, 6.0)
			var up := h * 4.0
			_strip(b, site, 0.0, 0.0, -up, h, 7.0)
			_strip(b, site, -up, h, -up - bl, h, bw, "beam", false)
			var p0 := -up - bl
			_strip(b, site, p0, h, p0 - 14.0, h, 9.0)
			_strip(b, site, p0 - 14.0, h, p0 - 14.0 - up, 0.0, 7.0)
			var end := p0 - 14.0 - up
			return {"spot": _spot_xf(0.0, h, p0 - 7.0), "far_z": end - 4.0, "turn_z": end,
				"entry": [{"p": Vector3(0, 0, 0)}, {"p": Vector3(0, h, -up), "v": 11.0}, {"p": Vector3(0, h, p0 + 1.0), "v": 11.0}],
				"exit": [{"p": Vector3(0, h, p0 - 15.0), "v": 10.0}, {"p": Vector3(0, 0, end - 2.0)}]}
		"escalon":
			# Subida y un escalón que solo se pasa con el mini-salto
			var st := snappedf(rng.randf_range(1.05, 1.25), 0.05)
			var y1 := 3.0 + st
			_strip(b, site, 0.0, 0.0, -14.0, 3.0, 7.0)
			_strip(b, site, -14.0, 3.0, -26.0, 3.0, 7.0)
			_strip(b, site, -28.0, y1, -42.0, y1, 8.0, "road", true, y1)
			_strip(b, site, -42.0, y1, -60.0, 0.0, 7.0)
			var sign := Label3D.new()
			sign.text = "⬆ ¡SALTA! (Shift/F)"
			sign.font_size = 72
			sign.pixel_size = 0.02
			sign.modulate = Color("#facc15")
			sign.outline_size = 16
			sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			sign.position = site * Vector3(0.0, y1 + 3.35, -28.0)
			arena.add_child(sign)
			return {"spot": _spot_xf(0.0, y1, -36.0), "far_z": -64.0, "turn_z": -60.0, "hops": [Vector3(0.0, y1, -28.0)],
				"entry": [{"p": Vector3(0, 0, 0)}, {"p": Vector3(0, 3, -15), "v": 16.0}, {"p": Vector3(0, y1, -29), "v": 12.0}],
				"exit": [{"p": Vector3(0, y1, -43), "v": 10.0}, {"p": Vector3(0, 0, -62)}]}
		"laberinto":
			# Pasaje en zigzag entre 2 o 3 muros; el puesto queda escondido detrás del último
			var nw := 2 if rng.randf() < 0.45 else 3
			var zl := -12.0 * nw
			var len := -zl + 16.0
			for x in [-8.0, 8.0]:
				_box(b, site * Transform3D(Basis.IDENTITY, Vector3(x, 1.2, -len * 0.5)), Vector3(0.5, 2.4, len), _mat("wall"), true)
			var entry: Array = [{"p": Vector3(0, 0, 0), "v": 10.0}]
			var side := s
			for i in range(nw):
				var zw := -12.0 * float(i + 1)
				_box(b, site * Transform3D(Basis.IDENTITY, Vector3(-side * 2.75, 1.2, zw)), Vector3(10.5, 2.4, 0.5), _mat("wall_red" if i % 2 == 0 else "wall"), true)
				entry.append({"p": Vector3(side * 5.2, 0, zw + 5.0), "v": 7.0})
				entry.append({"p": Vector3(side * 5.2, 0, zw - 3.5), "v": 6.0})
				side = -side
			entry.append({"p": Vector3(0, 0, zl - 4.5), "v": 5.0})
			return {"spot": _spot_xf(0.0, 0.0, zl - 8.5), "far_z": -len - 4.0, "turn_z": -len, "base": [[2.0, -len, 17.0]], "entry_hw": 8.5,
				"entry": entry, "exit": [{"p": Vector3(0, 0, -len - 2.0), "v": 10.0}]}
		"tunel":
			# Túnel bajo y oscuro; el puesto está adentro
			var tl := rng.randf_range(26.0, 38.0)
			var hx := snappedf(rng.randf_range(3.0, 3.4), 0.1)
			var end := -4.0 - tl - 4.0
			for x in [-hx, hx]:
				_box(b, site * Transform3D(Basis.IDENTITY, Vector3(x, 1.4, -4.0 - tl * 0.5)), Vector3(0.6, 2.8, tl), _mat("wall"), true)
			_box(b, site * Transform3D(Basis.IDENTITY, Vector3(0.0, 3.0, -4.0 - tl * 0.5)), Vector3(hx * 2.0 + 0.6, 0.4, tl), _mat("roof"), true)
			return {"spot": _spot_xf(0.0, 0.0, -4.0 - tl * rng.randf_range(0.55, 0.75)), "far_z": end - 4.0, "turn_z": end, "base": [[1.0, end, 8.0]], "entry_hw": hx + 0.6,
				"entry": [{"p": Vector3(0, 0, 0)}, {"p": Vector3(0, 0, -6), "v": 12.0}],
				"exit": [{"p": Vector3(0, 0, end - 2.0), "v": 12.0}]}
		"slalom":
			# Postes alternados en un pasillo; el puesto queda al final, entre muros
			var np := rng.randi_range(4, 6)
			var zs := -7.0 * float(np) - 8.5
			var len := -zs + 6.0
			for x in [-6.0, 6.0]:
				_box(b, site * Transform3D(Basis.IDENTITY, Vector3(x, 1.0, -len * 0.5)), Vector3(0.5, 2.0, len), _mat("wall"), true)
			var px := 2.4 * s
			var entry: Array = [{"p": Vector3(0, 0, 0), "v": 12.0}]
			for i in range(np):
				var z := -8.0 - 7.0 * float(i)
				_box(b, site * Transform3D(Basis.IDENTITY, Vector3(px, 1.0, z)), Vector3(2.8, 2.0, 1.2), _mat("wall_red"), true)
				entry.append({"p": Vector3(-px * 1.33, 0, z), "v": 8.0 if i < np - 1 else 7.0})
				px = -px
			entry.append({"p": Vector3(0, 0, zs + 4.5), "v": 5.0})
			return {"spot": _spot_xf(0.0, 0.0, zs), "far_z": -len - 4.0, "turn_z": -len, "base": [[2.0, -len, 13.0]], "entry_hw": 6.5,
				"entry": entry, "exit": [{"p": Vector3(0, 0, -len - 2.0), "v": 10.0}]}
		"bajo_puente":
			# Puesto escondido debajo de una plataforma baja
			var rh := snappedf(rng.randf_range(2.0, 2.4), 0.05)
			_box(b, site * Transform3D(Basis.IDENTITY, Vector3(0.0, rh, -22.0)), Vector3(12.0, 0.5, 18.0), _mat("roof"), true)
			for x in [-5.6, 5.6]:
				for z in [-14.0, -30.0]:
					_box(b, site * Transform3D(Basis.IDENTITY, Vector3(x, (rh - 0.25) * 0.5, z)), Vector3(0.7, rh - 0.25, 0.7), _mat("wall_red"), true)
			# Postes extra en la entrada: hay que entrar por un hueco
			_box(b, site * Transform3D(Basis.IDENTITY, Vector3(s * 2.0, (rh - 0.25) * 0.5, -13.0)), Vector3(5.0, rh - 0.25, 0.7), _mat("wall_red"), true)
			return {"spot": _spot_xf(0.0, 0.0, -22.0), "far_z": -38.0, "turn_z": -34.0, "base": [[2.0, -34.0, 13.0]], "entry_hw": 6.5,
				"entry": [{"p": Vector3(0, 0, 0)}, {"p": Vector3(-s * 2.8, 0, -8), "v": 9.0}, {"p": Vector3(-s * 2.8, 0, -14), "v": 7.0}],
				"exit": [{"p": Vector3(0, 0, -36), "v": 12.0}]}
		"garaje":
			# Rampa larga a un garaje en altura con paredes a los lados
			var h := snappedf(rng.randf_range(5.0, 7.0), 0.25)
			var up := h * 4.0
			var gw := snappedf(rng.randf_range(2.2, 2.4), 0.05)
			_strip(b, site, 0.0, 0.0, -up, h, 7.0)
			_strip(b, site, -up, h, -up - 14.0, h, 9.0, "road", false)
			_garage_building(b, arena, site, -up, -up - 14.0, 9.0, h)
			_strip(b, site, -up - 14.0, h, -up * 2.0 - 14.0, 0.0, 7.0)
			var gz := -up - 7.5
			for x in [-gw, gw]:
				_box(b, site * Transform3D(Basis.IDENTITY, Vector3(x, h + 1.0, gz)), Vector3(0.4, 2.0, 6.0), _mat("wall"), true)
			_box(b, site * Transform3D(Basis.IDENTITY, Vector3(0.0, h + 2.2, gz)), Vector3(gw * 2.0 + 0.4, 0.4, 6.0), _mat("roof"), false)
			var end := -up * 2.0 - 14.0
			return {"spot": _spot_xf(0.0, h, gz), "far_z": end - 4.0, "turn_z": end,
				"entry": [{"p": Vector3(0, 0, 0)}, {"p": Vector3(0, h, -up - 1.0), "v": 9.0}],
				"exit": [{"p": Vector3(0, h, -up - 15.0), "v": 9.0}, {"p": Vector3(0, 0, end - 2.0)}]}
		"contenedores":
			# Rampa empinada a un contenedor angosto; se sale saltando al piso
			var cw := snappedf(rng.randf_range(4.2, 5.0), 0.1)
			_strip(b, site, 0.0, 0.0, -14.0, 3.6, 7.0)
			_strip(b, site, -14.0, 3.6, -32.0, 3.6, cw, "container")
			return {"spot": _spot_xf(0.0, 3.6, -25.0), "far_z": -40.0, "turn_z": -30.0,
				"entry": [{"p": Vector3(0, 0, 0)}, {"p": Vector3(0, 3.6, -15), "v": 10.0}],
				"exit": [{"p": Vector3(0, 3.6, -31), "v": 9.0}, {"p": Vector3(0, 0, -38)}]}
		"doble_salto":
			# Dos trampolines seguidos: isla de paso y luego la isla con el puesto
			var g1 := snappedf(rng.randf_range(6.0, 8.5), 0.5)
			var g2 := snappedf(rng.randf_range(6.0, 8.5), 0.5)
			_strip(b, site, 0.0, 0.0, -18.0, 3.5, 7.0)
			_strip(b, site, -18.0, 3.5, -22.0, 3.5 + 4.0 * KICK_GRADE, 7.0, "kick")
			var a0 := -22.0 - g1
			_strip(b, site, a0, 4.0, a0 - 24.0, 4.0, 7.0)
			_strip(b, site, a0 - 24.0, 4.0, a0 - 28.0, 4.0 + 4.0 * KICK_GRADE, 7.0, "kick")
			var b0 := a0 - 28.0 - g2
			_strip(b, site, b0, 4.5, b0 - 26.0, 4.5, 9.0)
			_strip(b, site, b0 - 26.0, 4.5, b0 - 42.0, 0.0, 7.0)
			_hoop(b, site, Vector3(0.0, 6.2, -22.0 - g1 * 0.5), 0)
			_hoop(b, site, Vector3(0.0, 6.7, a0 - 28.0 - g2 * 0.5), 1)
			return {"spot": _spot_xf(0.0, 4.5, b0 - 19.0), "far_z": b0 - 46.0, "turn_z": b0 - 42.0,
				"entry": [{"p": Vector3(0, 0, 0)}, {"p": Vector3(0, 3.5, -18)}, {"p": Vector3(0, 4.0, a0 - 6.0), "v": 30.0},
					{"p": Vector3(0, 4.0, a0 - 24.0), "v": 30.0}, {"p": Vector3(0, 4.5, b0 - 8.0), "v": 30.0}],
				"exit": [{"p": Vector3(0, 4.5, b0 - 27.0), "v": 10.0}, {"p": Vector3(0, 0, b0 - 44.0)}]}
		"zigzag":
			# Tablones angostos en zigzag a 5 m de altura entre plataformas pequeñas
			var h := 5.0
			var pw := snappedf(rng.randf_range(3.0, 3.6), 0.1)
			var ox := 4.5 * s
			_strip(b, site, 0.0, 0.0, -20.0, h, 7.0)
			_deck(b, site, Vector3(0.0, h, -23.0), 8.0, 6.0)
			_plank(b, site, Vector3(0.0, h, -25.5), Vector3(ox, h, -36.5), pw)
			_deck(b, site, Vector3(ox, h, -39.0), 8.0, 6.0)
			_plank(b, site, Vector3(ox, h, -41.5), Vector3(-ox, h, -53.5), pw)
			_deck(b, site, Vector3(-ox, h, -60.0), 9.0, 14.0)
			var dsite := site * Transform3D(Basis.IDENTITY, Vector3(-ox, 0.0, 0.0))
			_strip(b, dsite, -67.0, h, -87.0, 0.0, 7.0)
			return {"spot": _spot_xf(-ox, h, -60.5), "far_z": -91.0, "turn_z": -87.0, "entry_hw": 3.5,
				"entry": [{"p": Vector3(0, 0, 0)}, {"p": Vector3(0, h, -21.0), "v": 10.0}, {"p": Vector3(0, h, -24.5), "v": 7.0},
					{"p": Vector3(ox, h, -37.5), "v": 7.0}, {"p": Vector3(ox, h, -40.5), "v": 6.0}, {"p": Vector3(-ox, h, -54.5), "v": 6.0}],
				"exit": [{"p": Vector3(-ox, h, -68.0), "v": 9.0}, {"p": Vector3(-ox, 0, -88.0), "v": 14.0}, {"p": Vector3(0, 0, -89.0), "v": 10.0}]}
	return {"spot": _spot_xf(0.0, 0.0, -10.0), "far_z": -16.0, "entry": [], "exit": []}


static func _hoop(b: TrackPiece, site: Transform3D, c: Vector3, idx: int) -> void:
	# Aro luminoso en el aire para pasar saltando (solo decorado)
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 3.3
	tm.outer_radius = 3.8
	tm.rings = 32
	tm.ring_segments = 8
	mi.mesh = tm
	var col := Color("#4ade80") if idx % 2 == 0 else Color("#facc15")
	mi.material_override = VisualProps.make_emissive_mat(col, 1.6, 0.3)
	mi.transform = site * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), c)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.add_child(mi)
	b._all_meshes.append(mi)


static func _garage_building(b: TrackPiece, arena: ParkingArena, site: Transform3D, z0: float, z1: float, w: float, h: float) -> void:
	# Edificio de parqueo bajo la terraza: columnas, pisos y letrero P (sin colisión)
	var cz := (z0 + z1) * 0.5
	var len := absf(z1 - z0)
	var bottom := -22.0
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 0.0, 1.0]:
			var hh := h - 0.7 - bottom
			_box(b, site * Transform3D(Basis.IDENTITY, Vector3(sx * (w * 0.5 - 0.5), bottom + hh * 0.5, cz + sz * (len * 0.5 - 0.5))), Vector3(0.7, hh, 0.7), _mat("side"), false)
	var y := h - 3.4
	while y > -14.0:
		_box(b, site * Transform3D(Basis.IDENTITY, Vector3(0.0, y, cz)), Vector3(w, 0.5, len), RaceTrackBuilder.style_mat("concrete"), false)
		_box(b, site * Transform3D(Basis.IDENTITY, Vector3(0.0, y + 0.55, cz)), Vector3(w + 0.05, 0.6, len + 0.05), _mat("curb_w"), false)
		y -= 3.4
	var p := Label3D.new()
	p.text = "P"
	p.font_size = 220
	p.pixel_size = 0.02
	p.outline_size = 24
	p.modulate = Color("#38bdf8")
	p.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	p.position = site * Vector3(w * 0.5 + 1.0, h - 4.5, cz)
	arena.add_child(p)


static func _deck(b: TrackPiece, site: Transform3D, top: Vector3, w: float, l: float) -> void:
	# Plataforma flotante rectangular con el techo en top.y
	_box(b, site * Transform3D(Basis.IDENTITY, top + Vector3(0.0, -0.35, 0.0)), Vector3(w, 0.7, l), _mat("road"), true)
	_box(b, site * Transform3D(Basis.IDENTITY, top + Vector3(0.0, -0.72, 0.0)), Vector3(w + 0.1, 0.06, l + 0.1), _mat("side"), false)
	for sx in [-1.0, 1.0]:
		_box(b, site * Transform3D(Basis.IDENTITY, top + Vector3(sx * (w * 0.5 - 0.13), 0.012, 0.0)), Vector3(0.25, 0.02, l), _mat("edge"), false)


static func _plank(b: TrackPiece, site: Transform3D, p0: Vector3, p1: Vector3, w: float) -> void:
	# Tablón recto (plano) de p0 a p1, angosto y sin barandas
	var d := p1 - p0
	var yaw := atan2(-d.x, -d.z)
	var bas := Basis(Vector3.UP, yaw)
	var mid := (p0 + p1) * 0.5
	var len := Vector2(d.x, d.z).length() + 1.0
	_box(b, site * Transform3D(bas, mid + Vector3(0.0, -0.35, 0.0)), Vector3(w, 0.7, len), _mat("beam"), true)
	for sx in [-1.0, 1.0]:
		_box(b, site * Transform3D(bas, mid + Vector3(0.0, 0.012, 0.0) + bas * Vector3(sx * (w * 0.5 - 0.13), 0.0, 0.0)), Vector3(0.25, 0.02, len), _mat("edge"), false)


static func _shuffle(arr: Array, rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = arr[i]
		arr[i] = arr[j]
		arr[j] = t


static func _spot_xf(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, y, z))


static func _strip(b: TrackPiece, site: Transform3D, z0: float, y0: float, z1: float, y1: float, w: float, mat_key: String = "road", skirt: bool = true, front_wall: float = 0.0) -> void:
	# Tramo recto (con pendiente) de piso sólido. Con skirt los costados bajan hasta el
	# suelo: se ve como un edificio/terraplén en vez de una tabla flotando.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := w * 0.5
	var l0 := Vector3(-hw, y0, z0)
	var r0 := Vector3(hw, y0, z0)
	var l1 := Vector3(-hw, y1, z1)
	var r1 := Vector3(hw, y1, z1)
	var bot0 := 0.0 if skirt else y0 - 0.5
	var bot1 := 0.0 if skirt else y1 - 0.5
	TrackPiece._add_quad_cw(st, l0, l1, r1, r0, Vector3.UP)
	var sides := SurfaceTool.new()
	sides.begin(Mesh.PRIMITIVE_TRIANGLES)
	TrackPiece._add_quad_cw(sides, Vector3(-hw, bot0, z0), Vector3(-hw, bot1, z1), l1, l0, Vector3.LEFT)
	TrackPiece._add_quad_cw(sides, r0, r1, Vector3(hw, bot1, z1), Vector3(hw, bot0, z0), Vector3.RIGHT)
	var fb := minf(bot0, y0 - front_wall) if front_wall > 0.0 else bot0
	TrackPiece._add_quad_cw(sides, l0, r0, Vector3(hw, fb, z0), Vector3(-hw, fb, z0), Vector3.BACK)
	TrackPiece._add_quad_cw(sides, r1, l1, Vector3(-hw, bot1, z1), Vector3(hw, bot1, z1), Vector3.FORWARD)
	if not skirt:
		TrackPiece._add_quad_cw(sides, Vector3(hw, bot0, z0), Vector3(hw, bot1, z1), Vector3(-hw, bot1, z1), Vector3(-hw, bot0, z0), Vector3.DOWN)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.transform = site
	b.add_child(body)
	b._all_colliders.append(body)
	for pair in [[st, mat_key], [sides, "side"]]:
		var mi := MeshInstance3D.new()
		mi.mesh = (pair[0] as SurfaceTool).commit()
		mi.material_override = _mat(pair[1])
		mi.transform = site
		b.add_child(mi)
		b._all_meshes.append(mi)
		var col := CollisionShape3D.new()
		col.shape = mi.mesh.create_trimesh_shape()
		body.add_child(col)
	# Bordes blancos para ver dónde termina
	# Bordillos rojo/blanco cada 2 m (más angostos en vigas)
	var cw := 0.25 if w < 4.0 else 0.6
	var up := Vector3(0.0, 0.02, 0.0)
	var nseg := maxi(1, int(absf(z1 - z0) / 2.0))
	var ests := [SurfaceTool.new(), SurfaceTool.new()]
	for st2 in ests:
		(st2 as SurfaceTool).begin(Mesh.PRIMITIVE_TRIANGLES)
	for q in range(nseg):
		var ta := float(q) / float(nseg)
		var tb := float(q + 1) / float(nseg)
		var et: SurfaceTool = ests[q % 2]
		var la := l0.lerp(l1, ta) + up
		var lb := l0.lerp(l1, tb) + up
		var ra := r0.lerp(r1, ta) + up
		var rb := r0.lerp(r1, tb) + up
		TrackPiece._add_quad_cw(et, la, lb, lb + Vector3(cw, 0.0, 0.0), la + Vector3(cw, 0.0, 0.0), Vector3.UP)
		TrackPiece._add_quad_cw(et, ra - Vector3(cw, 0.0, 0.0), rb - Vector3(cw, 0.0, 0.0), rb, ra, Vector3.UP)
	for q in range(2):
		var edge := MeshInstance3D.new()
		edge.mesh = (ests[q] as SurfaceTool).commit()
		if edge.mesh == null:
			continue
		edge.material_override = _mat("curb_r" if q == 0 else "curb_w")
		edge.transform = site
		edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.add_child(edge)
		b._all_meshes.append(edge)


static func _box(b: TrackPiece, xf: Transform3D, size: Vector3, mat: Material, collide: bool) -> void:
	var mi := b.add_box(Vector3.ZERO, size, mat, Vector3.ZERO, collide)
	mi.transform = xf
	if collide:
		(b._all_colliders.back() as Node3D).transform = xf


static func _mat(key: String) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m: StandardMaterial3D
	match key:
		"floor":
			m = TrackPiece._make_mat(Color("#4b5563"), 0.9, 0.0)
		"plaza":
			m = TrackPiece._make_mat(Color("#3b4457"), 0.85, 0.0)
		"wall":
			m = TrackPiece._make_mat(Color("#e2e8f0"), 0.6, 0.05)
		"wall_red":
			m = TrackPiece._make_mat(Color("#dc2626"), 0.5, 0.05)
		"roof":
			m = TrackPiece._make_mat(Color("#475569"), 0.7, 0.1)
		"side":
			m = TrackPiece._make_mat(Color("#a3a3a3"), 0.92, 0.0)
		"curb_r":
			m = RaceTrackBuilder.style_mat("curb_r")
		"curb_w":
			m = RaceTrackBuilder.style_mat("curb_w")
		"kick":
			m = TrackPiece._make_mat(Color("#f59e0b"), 0.5, 0.1, Color("#f59e0b"), 0.35)
		"beam":
			m = TrackPiece._make_mat(Color("#dc2626"), 0.5, 0.1)
		"container":
			m = TrackPiece._make_mat(Color("#0e7490"), 0.5, 0.3)
		"edge":
			m = VisualProps.make_emissive_mat(Color("#f8fafc"), 0.9, 0.4)
		_:
			m = RaceTrackBuilder.road_material()
	_mats[key] = m
	return m
