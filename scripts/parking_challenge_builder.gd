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
const ALL_SITES: Array[String] = ["techo", "isla", "puente", "escalon", "laberinto", "tunel", "slalom", "bajo_puente", "garaje", "contenedores"]
const SITE_NAMES := {
	"techo": "Techo", "isla": "Isla (salto)", "puente": "Puente angosto", "escalon": "Escalón",
	"laberinto": "Laberinto", "tunel": "Túnel", "slalom": "Slalom", "bajo_puente": "Bajo el puente",
	"garaje": "Garaje alto", "contenedores": "Contenedores",
}

static var _mats: Dictionary = {}


static var ring_radius := 45.0


static func build(arena: ParkingArena, cars: Array[CarController], count: int) -> void:
	var builder := TrackPiece.new()
	builder.name = "ChallengeLot"
	arena.add_child(builder)
	var n := clampi(count, 1, ALL_SITES.size())
	# Con pocos puestos se eligen sitios variados
	var picks: Array[String] = []
	if n <= 5:
		picks.assign(["techo", "isla", "puente", "escalon", "laberinto"].slice(0, n))
	else:
		picks.assign(ALL_SITES.slice(0, n))

	# Todo flota en el vacío: plaza central, 4 puentes, un anillo y los retos colgando del anillo.
	# Si te caes, vuelves al anillo (ver ParkingArena.get_fall_respawn).
	ring_radius = 32.0 if n <= 5 else 45.0
	arena.ring_radius = ring_radius
	arena.ring_half_w = RING_HALF_W
	var plaza := _mat("plaza")
	_box(builder, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.35, 0.0)), Vector3(PLAZA_HALF * 2.0, 0.7, PLAZA_HALF * 2.0), plaza, true)
	_box(builder, Transform3D(Basis(Vector3.UP, PI / 4.0), Vector3(0.0, -0.36, 0.0)), Vector3(PLAZA_HALF * 2.0, 0.7, PLAZA_HALF * 2.0), plaza, true)
	_box(builder, Transform3D(Basis.IDENTITY, Vector3(0.0, -2.2, 0.0)), Vector3(PLAZA_HALF * 1.6, 3.0, PLAZA_HALF * 1.6), _mat("side"), false)
	VisualProps.spawn_glb(arena, "inflatable_arch", Vector3.ZERO, Vector3.ZERO, Vector3(0.7, 0.7, 0.7))
	var spoke_len := ring_radius - RING_HALF_W + 1.0 - (PLAZA_HALF - 1.0)
	for k in range(4):
		var b := Basis(Vector3.UP, deg_to_rad(45.0 + 90.0 * k))
		var mid := PLAZA_HALF - 1.0 + spoke_len * 0.5
		_box(builder, Transform3D(b, b * Vector3(0.0, -0.35, -mid)), Vector3(SPOKE_W, 0.7, spoke_len), _mat("road"), true)
		for sx in [-1.0, 1.0]:
			_box(builder, Transform3D(b, b * Vector3(sx * (SPOKE_W * 0.5 - 0.15), 0.012, -mid)), Vector3(0.25, 0.02, spoke_len), _mat("edge"), false)
	_build_ring(builder, ring_radius, RING_HALF_W)

	arena._sites.clear()
	arena._hop_points.clear()
	var ro := ring_radius + RING_HALF_W
	for i in range(n):
		var ang := TAU * float(i) / float(n)
		var site := Transform3D(Basis(Vector3.UP, -ang), Vector3.ZERO)
		site = site * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -ro))
		var def := _build_site(builder, arena, site, picks[i])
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
		sp.spot_name = "%d. %s" % [i + 1, SITE_NAMES.get(picks[i], picks[i])]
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
		arena._sites.append({"spot": sp, "entry": entry, "exit": exit_pts, "ang": ang})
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

	# Salidas: en la plaza, mirando hacia los 4 puentes
	arena._own_spawns.clear()
	for k in range(cars.size()):
		var b := Basis(Vector3.UP, deg_to_rad(45.0 + 90.0 * k))
		arena._own_spawns.append(Transform3D(b, b * Vector3(0.0, 0.65, -7.0)))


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
	var segs := 120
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
		var ew := 0.25
		TrackPiece._add_quad_cw(edge, o0 + up, o1 + up, o1 - d1 * ew + up, o0 - d0 * ew + up, Vector3.UP)
		TrackPiece._add_quad_cw(edge, i0 + d0 * ew + up, i1 + d1 * ew + up, i1 + up, i0 + up, Vector3.UP)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	b.add_child(body)
	b._all_colliders.append(body)
	for pair in [[top, "road", true], [red, "side", false], [white, "wall", false], [edge, "edge", false]]:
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
		pil.material_override = _mat("side" if k % 2 == 0 else "roof")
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


static func _build_site(b: TrackPiece, arena: ParkingArena, site: Transform3D, kind: String) -> Dictionary:
	match kind:
		"techo":
			# Rampa a un techo, puesto arriba, rampa de bajada al otro lado
			_strip(b, site, 0.0, 0.0, -20.0, 5.0, 7.0)
			_strip(b, site, -20.0, 5.0, -36.0, 5.0, 11.0)
			_strip(b, site, -36.0, 5.0, -56.0, 0.0, 7.0)
			return {"spot": _spot_xf(0.0, 5.0, -28.0), "far_z": -60.0, "turn_z": -56.0,
				"entry": [{"p": Vector3(0, 0, 0)}, {"p": Vector3(0, 5, -21), "v": 12.0}],
				"exit": [{"p": Vector3(0, 5, -37), "v": 10.0}, {"p": Vector3(0, 0, -58)}]}
		"isla":
			# Rampa con trampolín, 8 m de vacío y una isla con el puesto
			_strip(b, site, 0.0, 0.0, -18.0, 3.5, 7.0)
			_strip(b, site, -18.0, 3.5, -22.0, 3.5 + 4.0 * KICK_GRADE, 7.0, "kick")
			_strip(b, site, -30.0, 4.0, -62.0, 4.0, 10.0)
			_strip(b, site, -62.0, 4.0, -78.0, 0.0, 7.0)
			return {"spot": _spot_xf(0.0, 4.0, -54.0), "far_z": -82.0, "turn_z": -78.0,
				"entry": [{"p": Vector3(0, 0, 0)}, {"p": Vector3(0, 3.5, -18)}, {"p": Vector3(0, 4.0, -40), "v": 30.0}],
				"exit": [{"p": Vector3(0, 4, -63), "v": 10.0}, {"p": Vector3(0, 0, -80)}]}
		"puente":
			# Subida, viga de 3.4 m de ancho, plataforma con el puesto y bajada
			_strip(b, site, 0.0, 0.0, -16.0, 4.0, 7.0)
			_strip(b, site, -16.0, 4.0, -34.0, 4.0, 3.4, "beam", false)
			_strip(b, site, -34.0, 4.0, -48.0, 4.0, 9.0)
			_strip(b, site, -48.0, 4.0, -64.0, 0.0, 7.0)
			return {"spot": _spot_xf(0.0, 4.0, -41.0), "far_z": -68.0, "turn_z": -64.0,
				"entry": [{"p": Vector3(0, 0, 0)}, {"p": Vector3(0, 4, -16), "v": 11.0}, {"p": Vector3(0, 4, -33), "v": 11.0}],
				"exit": [{"p": Vector3(0, 4, -49), "v": 10.0}, {"p": Vector3(0, 0, -66)}]}
		"escalon":
			# Subida y un escalón de 1.25 m que solo se pasa con el mini-salto
			_strip(b, site, 0.0, 0.0, -14.0, 3.0, 7.0)
			_strip(b, site, -14.0, 3.0, -26.0, 3.0, 7.0)
			_strip(b, site, -28.0, 4.25, -42.0, 4.25, 8.0, "road", true, 4.25)
			_strip(b, site, -42.0, 4.25, -60.0, 0.0, 7.0)
			var sign := Label3D.new()
			sign.text = "⬆ ¡SALTA! (Shift/F)"
			sign.font_size = 72
			sign.pixel_size = 0.02
			sign.modulate = Color("#facc15")
			sign.outline_size = 16
			sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			sign.position = site * Vector3(0.0, 7.6, -28.0)
			arena.add_child(sign)
			return {"spot": _spot_xf(0.0, 4.25, -36.0), "far_z": -64.0, "turn_z": -60.0, "hops": [Vector3(0.0, 4.25, -28.0)],
				"entry": [{"p": Vector3(0, 0, 0)}, {"p": Vector3(0, 3, -15), "v": 16.0}, {"p": Vector3(0, 4.25, -29), "v": 12.0}],
				"exit": [{"p": Vector3(0, 4.25, -43), "v": 10.0}, {"p": Vector3(0, 0, -62)}]}
		"laberinto":
			# Pasaje en zigzag entre muros; el puesto queda escondido detrás del segundo muro
			for x in [-8.0, 8.0]:
				_box(b, site * Transform3D(Basis.IDENTITY, Vector3(x, 1.2, -20.0)), Vector3(0.5, 2.4, 40.0), _mat("wall"), true)
			_box(b, site * Transform3D(Basis.IDENTITY, Vector3(-2.75, 1.2, -12.0)), Vector3(10.5, 2.4, 0.5), _mat("wall_red"), true)
			_box(b, site * Transform3D(Basis.IDENTITY, Vector3(2.75, 1.2, -24.0)), Vector3(10.5, 2.4, 0.5), _mat("wall_red"), true)
			return {"spot": _spot_xf(0.0, 0.0, -32.5), "far_z": -44.0, "turn_z": -40.0, "base": [[2.0, -40.0, 17.0]], "entry_hw": 8.5,
				"entry": [{"p": Vector3(0, 0, 0), "v": 10.0}, {"p": Vector3(5.2, 0, -7), "v": 7.0}, {"p": Vector3(5.2, 0, -16), "v": 7.0},
					{"p": Vector3(-5.2, 0, -20), "v": 6.0}, {"p": Vector3(-5.2, 0, -26), "v": 6.0}, {"p": Vector3(0, 0, -28.5), "v": 5.0}],
				"exit": [{"p": Vector3(0, 0, -42), "v": 10.0}]}
		"tunel":
			# Túnel bajo y oscuro; el puesto está adentro
			for x in [-3.4, 3.4]:
				_box(b, site * Transform3D(Basis.IDENTITY, Vector3(x, 1.4, -20.0)), Vector3(0.6, 2.8, 32.0), _mat("wall"), true)
			_box(b, site * Transform3D(Basis.IDENTITY, Vector3(0.0, 3.0, -20.0)), Vector3(7.4, 0.4, 32.0), _mat("roof"), true)
			return {"spot": _spot_xf(0.0, 0.0, -27.0), "far_z": -40.0, "turn_z": -36.0, "base": [[1.0, -36.0, 8.0]], "entry_hw": 4.0,
				"entry": [{"p": Vector3(0, 0, 0)}, {"p": Vector3(0, 0, -6), "v": 12.0}],
				"exit": [{"p": Vector3(0, 0, -38), "v": 12.0}]}
		"slalom":
			# Postes alternados en un pasillo; el puesto queda al final, entre muros
			for x in [-6.0, 6.0]:
				_box(b, site * Transform3D(Basis.IDENTITY, Vector3(x, 1.0, -22.0)), Vector3(0.5, 2.0, 40.0), _mat("wall"), true)
			var px := 2.4
			for z in [-8.0, -15.0, -22.0, -29.0]:
				_box(b, site * Transform3D(Basis.IDENTITY, Vector3(px, 1.0, z)), Vector3(2.8, 2.0, 1.2), _mat("wall_red"), true)
				px = -px
			return {"spot": _spot_xf(0.0, 0.0, -37.5), "far_z": -46.0, "turn_z": -42.0, "base": [[2.0, -42.0, 13.0]], "entry_hw": 6.5,
				"entry": [{"p": Vector3(0, 0, 0), "v": 12.0}, {"p": Vector3(-3.2, 0, -8), "v": 8.0}, {"p": Vector3(3.2, 0, -15), "v": 8.0},
					{"p": Vector3(-3.2, 0, -22), "v": 8.0}, {"p": Vector3(3.2, 0, -29), "v": 7.0}, {"p": Vector3(0, 0, -33), "v": 5.0}],
				"exit": [{"p": Vector3(0, 0, -44), "v": 10.0}]}
		"bajo_puente":
			# Puesto escondido debajo de una plataforma baja
			_box(b, site * Transform3D(Basis.IDENTITY, Vector3(0.0, 2.3, -22.0)), Vector3(12.0, 0.5, 18.0), _mat("roof"), true)
			for x in [-5.6, 5.6]:
				for z in [-14.0, -30.0]:
					_box(b, site * Transform3D(Basis.IDENTITY, Vector3(x, 1.1, z)), Vector3(0.7, 2.2, 0.7), _mat("wall_red"), true)
			return {"spot": _spot_xf(0.0, 0.0, -22.0), "far_z": -38.0, "turn_z": -34.0, "base": [[2.0, -34.0, 13.0]], "entry_hw": 6.5,
				"entry": [{"p": Vector3(0, 0, 0)}, {"p": Vector3(0, 0, -12), "v": 10.0}],
				"exit": [{"p": Vector3(0, 0, -36), "v": 12.0}]}
		"garaje":
			# Rampa larga a un garaje en altura con paredes a los lados
			_strip(b, site, 0.0, 0.0, -22.0, 5.5, 7.0)
			_strip(b, site, -22.0, 5.5, -36.0, 5.5, 9.0)
			_strip(b, site, -36.0, 5.5, -58.0, 0.0, 7.0)
			for x in [-2.3, 2.3]:
				_box(b, site * Transform3D(Basis.IDENTITY, Vector3(x, 6.5, -29.5)), Vector3(0.4, 2.0, 6.0), _mat("wall"), true)
			_box(b, site * Transform3D(Basis.IDENTITY, Vector3(0.0, 7.7, -29.5)), Vector3(5.0, 0.4, 6.0), _mat("roof"), false)
			return {"spot": _spot_xf(0.0, 5.5, -29.5), "far_z": -62.0, "turn_z": -58.0,
				"entry": [{"p": Vector3(0, 0, 0)}, {"p": Vector3(0, 5.5, -23), "v": 9.0}],
				"exit": [{"p": Vector3(0, 5.5, -37), "v": 9.0}, {"p": Vector3(0, 0, -60)}]}
		"contenedores":
			# Rampa empinada a un contenedor angosto; se sale saltando al piso
			_strip(b, site, 0.0, 0.0, -14.0, 3.6, 7.0)
			_strip(b, site, -14.0, 3.6, -32.0, 3.6, 5.0, "container")
			return {"spot": _spot_xf(0.0, 3.6, -25.0), "far_z": -40.0, "turn_z": -30.0,
				"entry": [{"p": Vector3(0, 0, 0)}, {"p": Vector3(0, 3.6, -15), "v": 10.0}],
				"exit": [{"p": Vector3(0, 3.6, -31), "v": 9.0}, {"p": Vector3(0, 0, -38)}]}
	return {"spot": _spot_xf(0.0, 0.0, -10.0), "far_z": -16.0, "entry": [], "exit": []}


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
	var edge := MeshInstance3D.new()
	var est := SurfaceTool.new()
	est.begin(Mesh.PRIMITIVE_TRIANGLES)
	var up := Vector3(0.0, 0.02, 0.0)
	TrackPiece._add_quad_cw(est, l0 + up, l1 + up, l1 + Vector3(0.25, 0.0, 0.0) + up, l0 + Vector3(0.25, 0.0, 0.0) + up, Vector3.UP)
	TrackPiece._add_quad_cw(est, r0 - Vector3(0.25, 0.0, 0.0) + up, r1 - Vector3(0.25, 0.0, 0.0) + up, r1 + up, r0 + up, Vector3.UP)
	edge.mesh = est.commit()
	edge.material_override = _mat("edge")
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
			m = TrackPiece._make_mat(Color("#b91c1c"), 0.6, 0.05)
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
