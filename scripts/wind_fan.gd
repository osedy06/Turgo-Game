class_name WindFan
extends Node3D

## Ventilador gigante junto a un salto con viento cruzado: gira y lanza estelas según la ráfaga
## del momento, para que el piloto calcule cuánto apuntar contra el viento.

var zone: Dictionary = {}
var rotor: Node3D = null
var streaks: CPUParticles3D = null


func _process(delta: float) -> void:
	if zone.is_empty():
		return
	var g := RaceTrackBuilder.wind_gust(zone)
	if rotor:
		rotor.rotate_object_local(Vector3.FORWARD, delta * (3.0 + 16.0 * g))
	if streaks:
		streaks.speed_scale = 0.35 + 1.3 * g
