class_name EngineAudio
extends AudioStreamPlayer3D

## Sonido de motor sintetizado en tiempo real: el tono sigue las RPM del carro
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


func _ready() -> void:
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = MIX_RATE
	gen.buffer_length = 0.12
	stream = gen
	volume_db = -9.0
	unit_size = 14.0
	max_distance = 80.0
	attenuation_filter_cutoff_hz = 9000.0
	play()
	_playback = get_stream_playback() as AudioStreamGeneratorPlayback


func _process(delta: float) -> void:
	if _playback == null or not is_instance_valid(car):
		return
	var active := car.visible and not car.has_fallen
	# 4 cilindros: frecuencia de explosiones = rpm / 60 * 2
	var target_freq := car.rpm / 30.0
	_freq = lerpf(_freq, target_freq, clampf(delta * 18.0, 0.0, 1.0))
	var target_load := clampf(absf(car.throttle_input), 0.0, 1.0) if active else 0.0
	_load = lerpf(_load, target_load, clampf(delta * 10.0, 0.0, 1.0))
	var vol := (0.16 + 0.22 * _load) if active else 0.0
	if car.is_shifting():
		vol *= 0.55

	var frames := _playback.get_frames_available()
	var inc := _freq / MIX_RATE
	for i in range(frames):
		_phase = fmod(_phase + inc, 1.0)
		_sub_phase = fmod(_sub_phase + inc * 0.5, 1.0)
		var saw := 2.0 * _phase - 1.0
		var pulse := 1.0 if _phase < 0.18 else -0.22
		var sub := sin(_sub_phase * TAU)
		_lp_noise = lerpf(_lp_noise, _rng.randf_range(-1.0, 1.0), 0.18)
		var s := (saw * 0.35 + pulse * 0.35 + sub * 0.3 + _lp_noise * (0.12 + 0.25 * _load)) * vol
		_playback.push_frame(Vector2(s, s))


func _exit_tree() -> void:
	stop()
	_playback = null
