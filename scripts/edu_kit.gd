class_name EduKit
extends RefCounted

## Piezas 3D de Edu sacadas de sus .glb (pista.glb → assets/track/edu, parkour.glb → assets/parkour/edu).
## Cada pieza es una malla con el origen abajo al centro; todas comparten una textura (atlas.jpg).

const TRACK := "res://assets/track/edu/"
# Tamaño en el .glb (x ancho, y alto, z fondo) para escalar a metros
const TRACK_SIZES := {
	"portico_inicio": Vector3(0.1579, 0.0751, 0.1085), "portico_meta": Vector3(0.1222, 0.081, 0.1082),
	"loop": Vector3(0.1172, 0.0847, 0.1229), "pilar": Vector3(0.0512, 0.0898, 0.0359),
	"tunel": Vector3(0.1274, 0.0535, 0.1241), "ventilador": Vector3(0.0876, 0.0858, 0.0824),
	"aro_fuego": Vector3(0.0427, 0.102, 0.0638), "puente": Vector3(0.1384, 0.0662, 0.1307),
	"rampa": Vector3(0.1165, 0.0549, 0.1042), "espiral": Vector3(0.0982, 0.0828, 0.0819),
	"paso_elevado": Vector3(0.1243, 0.0706, 0.1071),
}

static var _meshes: Dictionary = {}
static var _mats: Dictionary = {}


static func mesh(dir: String, piece: String) -> Mesh:
	var key := dir + piece
	if _meshes.has(key):
		return _meshes[key]
	var m: Mesh = null
	var packed := load(dir + piece + ".glb") as PackedScene
	if packed:
		var inst := packed.instantiate()
		var mis := inst.find_children("*", "MeshInstance3D", true, false)
		if not mis.is_empty():
			m = (mis[0] as MeshInstance3D).mesh
		inst.free()
	_meshes[key] = m
	return m


static func material(dir: String) -> StandardMaterial3D:
	if not _mats.has(dir):
		var mt := StandardMaterial3D.new()
		mt.albedo_texture = load(dir + "atlas.jpg")
		mt.roughness = 0.6
		mt.metallic = 0.1
		_mats[dir] = mt
	return _mats[dir]


static func size(piece: String) -> Vector3:
	return TRACK_SIZES.get(piece, Vector3.ONE)


# Instancia una pieza de la pista de Edu. xf = posición/rotación de la base; s = escala uniforme.
static func track_piece(parent: Node3D, piece: String, xf: Transform3D, s: float) -> MeshInstance3D:
	var m := mesh(TRACK, piece)
	if m == null:
		return null
	var mi := MeshInstance3D.new()
	mi.name = "Edu_" + piece
	mi.mesh = m
	mi.material_override = material(TRACK)
	mi.transform = xf * Transform3D(Basis.from_scale(Vector3(s, s, s)), Vector3.ZERO)
	parent.add_child(mi)
	return mi
