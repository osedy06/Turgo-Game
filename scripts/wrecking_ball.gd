class_name WreckingBall
extends Node3D

## Péndulo (bola de demolición) que cruza la ruta del Parkour de lado a lado.

var ball: AnimatableBody3D
var chain: MeshInstance3D
var axis_fwd := Vector3.FORWARD
var length := 9.0
var amp := 0.95
var period := 3.2
var phase := 0.0
var _t := 0.0
var _pivot := Vector3.ZERO
var _right := Vector3.RIGHT


static func create(info: Dictionary) -> WreckingBall:
	var wb := WreckingBall.new()
	var fwd: Vector3 = info["fwd"]
	fwd.y = 0.0
	fwd = fwd.normalized()
	wb.axis_fwd = fwd
	wb._right = Vector3(-fwd.z, 0.0, fwd.x)
	wb.length = float(info.get("len", 9.0))
	wb.amp = float(info["amp"])
	wb.period = float(info["period"])
	wb.phase = float(info["phase"])
	wb._pivot = (info["pos"] as Vector3) + Vector3(0.0, wb.length + 1.4, 0.0)
	# Viga de la que cuelga (sin colisión), con dos patas de andamio
	var beam := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.5, 0.5, 14.0)
	beam.mesh = bm
	beam.material_override = TrackPiece._make_mat(Color("#8a3b12"), 0.55, 0.55)
	beam.transform = Transform3D(Basis.looking_at(wb._right, Vector3.UP), wb._pivot)
	wb.add_child(beam)
	wb.chain = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.12
	cm.bottom_radius = 0.12
	cm.height = wb.length
	cm.radial_segments = 6
	wb.chain.mesh = cm
	wb.chain.material_override = TrackPiece._make_mat(Color("#334155"), 0.4, 0.8)
	wb.add_child(wb.chain)
	wb.ball = AnimatableBody3D.new()
	wb.ball.collision_layer = 1
	wb.ball.collision_mask = 0
	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 1.5
	col.shape = sph
	wb.ball.add_child(col)
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.5
	sm.height = 3.0
	mi.mesh = sm
	mi.material_override = TrackPiece._make_mat(Color("#1f2937"), 0.35, 0.85)
	wb.ball.add_child(mi)
	wb.add_child(wb.ball)
	wb._place()
	return wb


func _place() -> void:
	var a := amp * sin(TAU * _t / period + phase)
	var dir := (_right * sin(a) - Vector3.UP * cos(a)).normalized()
	var bpos := _pivot + dir * length
	# El nodo raíz queda en el origen del mundo: posiciones locales = mundo
	ball.position = bpos
	var mid := (_pivot + bpos) * 0.5
	var up := -dir
	var side := axis_fwd.cross(up).normalized()
	chain.transform = Transform3D(Basis(side, up, side.cross(up)), mid)


func _physics_process(delta: float) -> void:
	_t += delta
	_place()
