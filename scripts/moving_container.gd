class_name MovingContainer
extends AnimatableBody3D

## Contenedor que cruza la ruta del Parkour de izquierda a derecha (pieza jugable de Edu).
## Empuja al carro fuera de la pista si no se mide bien el paso.

var origin := Vector3.ZERO
var axis := Vector3.RIGHT
var amp := 4.0
var period := 3.0
var phase := 0.0
var _t := 0.0


static func create(info: Dictionary) -> MovingContainer:
	var mc := MovingContainer.new()
	mc.collision_layer = 1
	mc.collision_mask = 0
	var fwd: Vector3 = info["fwd"]
	fwd.y = 0.0
	fwd = fwd.normalized()
	mc.origin = info["pos"]
	mc.axis = Vector3(-fwd.z, 0.0, fwd.x)
	mc.amp = info["amp"]
	mc.period = info["period"]
	mc.phase = info["phase"]
	if str(info.get("kind", "")) == "pendulo":
		return null
	# Contenedor acostado de través (horizontal, 7 m a lo ancho de la ruta), 2,5 m de fondo
	var size := Vector3(7.0, 2.6, 2.5)
	var basis := Basis.looking_at(fwd, Vector3.UP)
	mc.transform = Transform3D(basis, mc.origin)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	col.shape = box
	col.position = Vector3(0.0, size.y * 0.5, 0.0)
	mc.add_child(col)
	var piece := "contenedor_b"
	var mesh := ClimbRouteBuilder.edu_mesh(piece)
	if mesh:
		var csz: Vector3 = ClimbRouteBuilder.EDU_SIZES[piece]
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = ClimbRouteBuilder.edu_material()
		# El modelo tiene el largo en x: queda atravesado en la ruta
		mi.transform = Transform3D(Basis.from_scale(Vector3(size.x / csz.x, size.y / csz.y, size.z / csz.z)), Vector3.ZERO)
		mc.add_child(mi)
	var lbl := Label3D.new()
	lbl.text = "⚠"
	lbl.font_size = 96
	lbl.pixel_size = 0.02
	lbl.modulate = Color("#facc15")
	lbl.outline_size = 16
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = Vector3(0.0, size.y + 1.0, 0.0)
	mc.add_child(lbl)
	return mc


func _physics_process(delta: float) -> void:
	_t += delta
	global_position = origin + axis * amp * sin(TAU * _t / period + phase)
