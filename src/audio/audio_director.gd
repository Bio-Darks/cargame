extends Node
## All audio is synthesised at runtime, so the project needs no external assets.

const SAMPLE_RATE := 22050

var _engine: AudioStreamPlayer
var _rain: AudioStreamPlayer
var _skid: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _sounds: Dictionary = {}
var _engine_target_db := -60.0
var _engine_target_pitch := 0.8
var _skid_target_db := -60.0
var _skid_target_pitch := 1.0
var _ambience_started := false
var _engine_running := false


func _ready() -> void:
	_build_sounds()

	_engine = AudioStreamPlayer.new()
	_engine.name = "Engine"
	_engine.stream = _sounds["engine"]
	_engine.volume_db = -60.0
	_engine.pitch_scale = 0.8
	add_child(_engine)
	_engine.play()

	_rain = AudioStreamPlayer.new()
	_rain.name = "RainAmbience"
	_rain.stream = _sounds["rain"]
	_rain.volume_db = -26.0
	add_child(_rain)

	_skid = AudioStreamPlayer.new()
	_skid.name = "TyreSkid"
	_skid.stream = _sounds["skid"]
	_skid.volume_db = -60.0
	add_child(_skid)
	_skid.play()

	for i in 6:
		var p := AudioStreamPlayer.new()
		p.volume_db = -8.0
		add_child(p)
		_sfx_players.append(p)


func _process(delta: float) -> void:
	if _engine == null:
		return
	var smoothing := 1.0 - exp(-3.5 * delta)
	_engine.volume_db = lerpf(_engine.volume_db, _engine_target_db, smoothing)
	_engine.pitch_scale = lerpf(_engine.pitch_scale, _engine_target_pitch, smoothing)
	if _skid != null:
		_skid.volume_db = lerpf(_skid.volume_db, _skid_target_db, 1.0 - exp(-10.0 * delta))
		_skid.pitch_scale = lerpf(_skid.pitch_scale, _skid_target_pitch, 1.0 - exp(-8.0 * delta))
	if _ambience_started and not _rain.playing:
		_rain.play()


func start_ambience() -> void:
	_ambience_started = true
	_engine_running = true
	if not _rain.playing:
		_rain.volume_db = -26.0
		_rain.play()
	_engine_target_db = -19.0


func set_engine(engine_speed: float, speed_ratio: float, running: bool) -> void:
	_engine_running = running
	if not running:
		_engine_target_db = -60.0
		_engine_target_pitch = 0.8
		return
	_engine_target_db = -21.0 + speed_ratio * 7.0 + engine_speed * 2.0
	_engine_target_pitch = 0.78 + speed_ratio * 1.45 + engine_speed * 0.22


func set_skid(active: bool, intensity: float) -> void:
	if active:
		_skid_target_db = -17.0 + intensity * 5.0
		_skid_target_pitch = 0.92 + intensity * 0.22
	else:
		_skid_target_db = -60.0


func pickup() -> void:
	_play("pickup")


func fare_complete() -> void:
	_play("fare")


func crash() -> void:
	_play("crash")


func warning() -> void:
	_play("warning")


func ui_click() -> void:
	_play("click")


func shift_end() -> void:
	_play("shift_end")


func _play(sound: String) -> void:
	if not _sounds.has(sound):
		return
	for p in _sfx_players:
		if not p.playing:
			p.stream = _sounds[sound]
			p.play()
			return
	var first := _sfx_players[0]
	first.stream = _sounds[sound]
	first.play()


# ---------------------------------------------------------------------------
# Synthesis
# ---------------------------------------------------------------------------

func _build_sounds() -> void:
	_sounds["engine"] = _make_engine()
	_sounds["rain"] = _make_rain()
	_sounds["pickup"] = _make_sequence([660.0, 880.0, 1320.0], 0.085, 0.55)
	_sounds["fare"] = _make_sequence([523.25, 659.25, 783.99, 1046.5], 0.10, 0.5)
	_sounds["warning"] = _make_sequence([880.0, 660.0], 0.16, 0.45, "square")
	_sounds["click"] = _make_sequence([1250.0], 0.035, 0.35)
	_sounds["shift_end"] = _make_sequence([392.0, 329.63, 261.63], 0.19, 0.5)
	_sounds["crash"] = _make_crash()
	_sounds["skid"] = _make_skid()


func _make_engine() -> AudioStreamWAV:
	var frames := SAMPLE_RATE
	var samples := PackedFloat32Array()
	samples.resize(frames)
	for i in frames:
		var t := float(i) / float(SAMPLE_RATE)
		var v := sin(TAU * 55.0 * t) * 0.5
		v += sin(TAU * 110.0 * t) * 0.26
		v += sin(TAU * 165.0 * t) * 0.13
		v += sin(TAU * 220.0 * t) * 0.07
		v *= 0.65 + 0.35 * sin(TAU * 3.0 * t)
		samples[i] = v * 0.55
	return _pcm_to_wav(samples, true)


func _make_rain() -> AudioStreamWAV:
	var seconds := 2
	var frames := SAMPLE_RATE * seconds
	var fade := 2205
	var total := frames + fade
	var raw := PackedFloat32Array()
	raw.resize(total)
	var lp := 0.0
	for i in total:
		var white := randf() * 2.0 - 1.0
		lp = lp * 0.86 + white * 0.14
		raw[i] = white * 0.22 + lp * 0.78
	# Crossfade the tail into the head for a seamless loop.
	for i in fade:
		var mix := float(i) / float(fade)
		raw[i] = raw[i] * mix + raw[frames + i] * (1.0 - mix)
	var out := PackedFloat32Array()
	out.resize(frames)
	for i in frames:
		out[i] = raw[i] * 0.5
	return _pcm_to_wav(out, true)


func _make_sequence(freqs: Array, note_time: float, gain := 0.5, wave := "sine") -> AudioStreamWAV:
	var total_time := note_time * freqs.size() + 0.12
	var frames := int(total_time * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(frames)
	for n in freqs.size():
		var freq: float = freqs[n]
		var start := int(n * note_time * SAMPLE_RATE)
		var length := int(note_time * SAMPLE_RATE * 1.35)
		for k in length:
			var idx := start + k
			if idx >= frames:
				break
			var t := float(k) / float(SAMPLE_RATE)
			var progress := float(k) / float(maxi(1, length))
			var env := minf(1.0, t / 0.006)
			env *= exp(-t * 9.0)
			env *= 1.0 - smoothstep(0.68, 1.0, progress)
			var phase := TAU * freq * t
			var value := sin(phase)
			if wave == "square":
				value = 1.0 if sin(phase) >= 0.0 else -1.0
			elif wave == "triangle":
				value = 2.0 * absf(2.0 * (phase / TAU - floor(phase / TAU + 0.5))) - 1.0
			samples[idx] += value * env * gain * 0.6
	return _pcm_to_wav(samples, false)


func _make_skid() -> AudioStreamWAV:
	var seconds := 2
	var frames := SAMPLE_RATE * seconds
	var fade := 2205
	var total := frames + fade
	var raw := PackedFloat32Array()
	raw.resize(total)
	var low := 0.0
	var band := 0.0
	for i in total:
		var white := randf() * 2.0 - 1.0
		low = low * 0.93 + white * 0.07
		band = band * 0.62 + white * 0.38
		var squeal := sin(TAU * 780.0 * float(i) / float(SAMPLE_RATE)) * 0.05
		raw[i] = (band - low) * 0.6 + squeal
	for i in fade:
		var mix := float(i) / float(fade)
		raw[i] = raw[i] * mix + raw[frames + i] * (1.0 - mix)
	var out := PackedFloat32Array()
	out.resize(frames)
	for i in frames:
		out[i] = raw[i] * 0.55
	return _pcm_to_wav(out, true)


func _make_crash() -> AudioStreamWAV:
	var frames := int(0.45 * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(frames)
	var lp := 0.0
	for i in frames:
		var t := float(i) / float(SAMPLE_RATE)
		var white := randf() * 2.0 - 1.0
		lp = lp * 0.72 + white * 0.28
		var env := exp(-t * 7.5)
		var thud := sin(TAU * 58.0 * t) * exp(-t * 10.0)
		samples[i] = (lp * 0.8 + thud * 0.9) * env * 0.8
	return _pcm_to_wav(samples, false)


func _pcm_to_wav(samples: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var frames := samples.size()
	var data := PackedByteArray()
	data.resize(frames * 2)
	for i in frames:
		var s := clampf(samples[i], -1.0, 1.0)
		data.encode_s16(i * 2, int(round(s * 32767.0)))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = frames
	return wav
