class_name EngineAudio
extends AudioStreamPlayer3D

## Sonido de motor sintetizado en tiempo real (grave, con filtro pasa-bajos): el tono sigue las RPM del carro
## (y por lo tanto los cambios de marcha) y el volumen sigue el acelerador.

const MIX_RATE := 22050.0

var car: CarController

var _playback: AudioStreamGeneratorPlayback
var _phase: float = 0.0
var _sub_phase: float = 0.0
var _freq: float = 30.0
var _load: float = 0.0
var _rng := RandomNumberGenerator.new()
var _lp_noise: float = 0.0
var _pulse_amp: float = 1.0
var _t: float = 0.0
var _wobble: float = 0.0
var _lp_wind: float = 0.0


func _ready() -> void:
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = MIX_RATE
	gen.buffer_length = 0.12
	stream = gen
	bus = "Motor"
	volume_db = -15.0 # más bajo: que no canse; la música lleva el ritmo
	unit_size = 14.0
	max_distance = 80.0
	attenuation_filter_cutoff_hz = 9000.0
	play()
	_playback = get_stream_playback() as AudioStreamGeneratorPlayback


func _process(delta: float) -> void:
	if _playback == null or not is_instance_valid(car):
		return
	var active := car.visible and not car.has_fallen
	# Tono grave y comprimido (28–140 Hz): suena a motor grueso, no a zumbido.
	var rpm_t := clampf((car.rpm - CarController.IDLE_RPM) / (CarController.REDLINE_RPM - CarController.IDLE_RPM), 0.0, 1.0)
	# Variación lenta del tono (ralentí irregular, carga) para que no suene siempre igual
	_t += delta
	_wobble = sin(_t * 1.7) * 0.6 + sin(_t * 4.3 + 1.1) * 0.4
	var target_freq := (28.0 + 112.0 * pow(rpm_t, 0.9)) * (1.0 + 0.025 * _wobble * (1.0 - rpm_t * 0.6))
	_freq = lerpf(_freq, target_freq, clampf(delta * 14.0, 0.0, 1.0))
	var target_load := clampf(absf(car.throttle_input), 0.0, 1.0) if active else 0.0
	_load = lerpf(_load, target_load, clampf(delta * 8.0, 0.0, 1.0))
	var vol := (0.13 + 0.17 * _load) if active else 0.0
	# Con velocidad sostenida el motor baja un poco y entra el aire (menos zumbido constante)
	var spd_t := clampf(car.current_speed_kmh / 110.0, 0.0, 1.0)
	vol *= lerpf(1.0, 0.75, spd_t * (1.0 - _load * 0.4))
	var wind_vol := 0.05 * spd_t * spd_t if active else 0.0
	if car.is_shifting():
		vol *= 0.5
	# Filtro pasa-bajos: se abre un poco con el acelerador y las RPM
	var cutoff := 220.0 + 520.0 * _load + 380.0 * rpm_t
	var alpha := 1.0 - exp(-TAU * cutoff / MIX_RATE)

	var frames := _playback.get_frames_available()
	var inc := _freq / MIX_RATE
	for i in range(frames):
		_phase += inc
		if _phase >= 1.0:
			_phase -= 1.0
			# Cada explosión tiene una fuerza un poco distinta: "burbujeo" del motor,
			# más marcado cuando se suelta el acelerador.
			_pulse_amp = 1.0 - _rng.randf() * (0.45 - 0.3 * _load)
		_sub_phase = fmod(_sub_phase + inc * 0.5, 1.0)
		var thump := exp(-_phase * 7.0) * 2.0 - 0.55
		var body := sin(_phase * TAU) * 0.55 + sin(_phase * TAU * 2.0) * 0.18
		var sub := sin(_sub_phase * TAU) * 0.35
		var raw := thump * _pulse_amp * 0.6 + body + sub + _rng.randf_range(-1.0, 1.0) * 0.06 * _load
		_lp_noise = lerpf(_lp_noise, raw, alpha)
		# Aire/rodadura: ruido filtrado que crece con la velocidad
		_lp_wind = lerpf(_lp_wind, _rng.randf_range(-1.0, 1.0), 0.04)
		var smp := tanh(_lp_noise * 1.3) * vol + _lp_wind * wind_vol
		_playback.push_frame(Vector2(smp, smp))


func _exit_tree() -> void:
	stop()
	_playback = null
