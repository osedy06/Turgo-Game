class_name AudioSettings
extends RefCounted

## Volúmenes del juego por canal (General, Música, Ambiente, Efectos, Motor), guardados en user://ajustes.cfg.

const PATH := "user://ajustes.cfg"
const BUSES: Array[String] = ["Master", "Musica", "Ambiente", "Efectos", "Motor"]
const LABELS := {"Master": "🔊  Volumen general", "Musica": "🎵  Música", "Ambiente": "🌬️  Ambiente", "Efectos": "✨  Efectos", "Motor": "🏎️  Motor"}
const DEFAULTS := {"Master": 80, "Musica": 70, "Ambiente": 70, "Efectos": 80, "Motor": 70}

static var values: Dictionary = {}


static func setup() -> void:
	# Crea los canales (si no existen) y aplica lo guardado
	for b in BUSES:
		if b == "Master":
			continue
		if AudioServer.get_bus_index(b) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, b)
			AudioServer.set_bus_send(idx, "Master")
	var cfg := ConfigFile.new()
	var ok := cfg.load(PATH) == OK
	for b in BUSES:
		var v: int = int(cfg.get_value("audio", b, DEFAULTS[b])) if ok else int(DEFAULTS[b])
		set_volume(b, v, false)


static func get_volume(bus: String) -> int:
	return int(values.get(bus, DEFAULTS.get(bus, 80)))


static func set_volume(bus: String, pct: int, persist: bool = true) -> void:
	pct = clampi(pct, 0, 100)
	values[bus] = pct
	var idx := AudioServer.get_bus_index(bus)
	if idx != -1:
		AudioServer.set_bus_mute(idx, pct == 0)
		# Curva perceptual: el 50 % suena a la mitad, no casi igual
		AudioServer.set_bus_volume_db(idx, linear_to_db(pow(float(pct) / 100.0, 2.0)) if pct > 0 else -80.0)
	if persist:
		save()


static func save() -> void:
	var cfg := ConfigFile.new()
	for b in BUSES:
		cfg.set_value("audio", b, get_volume(b))
	cfg.save(PATH)
