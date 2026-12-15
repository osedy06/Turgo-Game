class_name SFXManager
extends Node

const SAMPLE_RATE := 22050

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_player: int = 0


func _ready() -> void:
	for i in range(10):
		var p := AudioStreamPlayer.new()
		p.volume_db = -6.0
		p.bus = "Efectos"
		add_child(p)
		_players.append(p)

	_streams["countdown"] = _synth_tone(520.0, 520.0, 0.14, 0.38, "square")
	_streams["go"] = _synth_chord([523.25, 659.25, 783.99, 1046.5], 0.34, 0.42)
	_streams["place"] = _synth_tone(320.0, 620.0, 0.11, 0.36, "triangle")
	_streams["boost"] = _synth_tone(240.0, 880.0, 0.28, 0.34, "saw")
	_streams["bump"] = _synth_noise_hit(0.14, 150.0, 0.45)
	_streams["pickup"] = _synth_arpeggio([587.33, 880.0, 1174.66], 0.06, 0.36)
	_streams["shockwave"] = _synth_noise_hit(0.32, 95.0, 0.55)
	_streams["drift_tier1"] = _synth_tone(660.0, 880.0, 0.09, 0.30, "triangle")
	_streams["drift_tier2"] = _synth_arpeggio([880.0, 1174.66], 0.06, 0.32)
	_streams["park"] = _synth_arpeggio([523.25, 659.25, 783.99, 1046.5], 0.055, 0.38)
	_streams["fall"] = _synth_tone(540.0, 140.0, 0.38, 0.34, "sine")
	_streams["win"] = _synth_arpeggio([523.25, 659.25, 783.99, 1046.5, 1318.5], 0.075, 0.40)


func play(sfx_name: String, pitch_jitter: float = 0.04) -> void:
	if not _streams.has(sfx_name) or _players.is_empty():
		return
	var p := _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	p.stream = _streams[sfx_name]
	p.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter) if pitch_jitter > 0.0 else 1.0
	p.play()


func _synth_tone(freq_start: float, freq_end: float, duration: float, amp: float, wave: String) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(maxi(1, count))
		var freq := lerpf(freq_start, freq_end, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := minf(1.0, t * 25.0) * (1.0 - t)
		var sample := 0.0
		match wave:
			"square":
				sample = 1.0 if sin(phase) >= 0.0 else -1.0
			"saw":
				sample = 2.0 * (fposmod(phase / TAU, 1.0)) - 1.0
			"triangle":
				sample = asin(sin(phase)) * (2.0 / PI)
			_:
				sample = sin(phase)
		var val := int(clampf(sample * env * amp, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, val)
	return _make_wav(data)


func _synth_chord(freqs: Array[float], duration: float, amp: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in range(count):
		var t := float(i) / float(maxi(1, count))
		var env := minf(1.0, t * 30.0) * pow(1.0 - t, 1.4)
		var acc := 0.0
		for f in freqs:
			acc += sin(TAU * f * (float(i) / float(SAMPLE_RATE)))
		acc /= float(maxi(1, freqs.size()))
		var val := int(clampf(acc * env * amp, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, val)
	return _make_wav(data)


func _synth_arpeggio(freqs: Array[float], note_dur: float, amp: float) -> AudioStreamWAV:
	var note_samples := int(SAMPLE_RATE * note_dur)
	var total := note_samples * freqs.size()
	var data := PackedByteArray()
	data.resize(total * 2)
	for n in range(freqs.size()):
		var f := freqs[n]
		for j in range(note_samples):
			var idx := n * note_samples + j
			var t := float(j) / float(maxi(1, note_samples))
			var env := minf(1.0, t * 20.0) * (1.0 - t * 0.65)
			var s := (sin(TAU * f * (float(j) / float(SAMPLE_RATE))) + 0.35 * sin(TAU * f * 2.0 * (float(j) / float(SAMPLE_RATE)))) * 0.75
			var val := int(clampf(s * env * amp, -1.0, 1.0) * 32767.0)
			data.encode_s16(idx * 2, val)
	return _make_wav(data)


func _synth_noise_hit(duration: float, bass_freq: float, amp: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(maxi(1, count))
		var env := pow(1.0 - t, 1.8)
		phase += TAU * lerpf(bass_freq, bass_freq * 0.35, t) / float(SAMPLE_RATE)
		var s := sin(phase) * 0.65 + rng.randf_range(-1.0, 1.0) * 0.35
		var val := int(clampf(s * env * amp, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, val)
	return _make_wav(data)


func _make_wav(data: PackedByteArray) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav
