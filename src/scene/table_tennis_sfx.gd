class_name TableTennisSfx
extends Node

const _MIX_RATE: int = 44100
const _VOICE_COUNT: int = 8

var _initialized: bool = false
var _muted: bool = false
var _voices: Array[AudioStreamPlayer] = []
var _next_voice: int = 0
var _streams: Dictionary = {}


func _ready() -> void:
	_ensure_initialized()


func _ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true
	for _i: int in range(_VOICE_COUNT):
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.bus = &"Master"
		add_child(p)
		_voices.append(p)

	_streams["table_bounce"] = _synth_table_bounce()
	_streams["edge_clack"] = _synth_edge_clack()
	_streams["racket_sweet"] = _synth_racket_sweet()
	_streams["racket_brush"] = _synth_racket_brush()
	_streams["racket_soft"] = _synth_racket_soft()
	_streams["racket_clunk"] = _synth_racket_clunk()
	_streams["net_cord"] = _synth_net_cord()
	_streams["shoe_squeak"] = _synth_shoe_squeak()
	_streams["point_player"] = _synth_chime(880.0, 1174.66, 0.16)
	_streams["point_opponent"] = _synth_chime(659.25, 493.88, 0.16)
	_streams["let_serve"] = _synth_chime(1046.5, 1046.5, 0.14)


func set_muted(muted: bool) -> void:
	_muted = muted


func is_muted() -> bool:
	return _muted


func get_stream_names() -> PackedStringArray:
	_ensure_initialized()
	var names: PackedStringArray = []
	for k: String in _streams.keys():
		names.append(k)
	return names


func get_stream(sound_name: String) -> AudioStreamWAV:
	_ensure_initialized()
	return _streams.get(sound_name, null) as AudioStreamWAV


func play_table_bounce(impact_speed: float, is_edge: bool = false) -> void:
	_ensure_initialized()
	var norm: float = clampf(impact_speed / 10.0, 0.15, 1.0)
	var pitch: float = lerpf(0.92, 1.14, norm)
	var vol_db: float = linear_to_db(lerpf(0.22, 0.85, norm))
	_play_voice("edge_clack" if is_edge else "table_bounce", pitch, vol_db)


func play_racket_hit(req: ShotRequest, res: ShotResult) -> void:
	_ensure_initialized()
	var speed_norm: float = clampf(res.launch_velocity.length() / 18.0, 0.2, 1.0)
	var spin_norm: float = clampf(res.launch_spin.length() / 360.0, 0.0, 1.0)
	var key: String = "racket_sweet"
	if res.quality == TableSpec.ShotQuality.OFF_BALANCE_POPUP or res.quality == TableSpec.ShotQuality.SPIN_MISMATCH:
		key = "racket_clunk"
	elif req.mode == TableSpec.ShotMode.PUSH and req.stroke_distance < 0.45:
		key = "racket_soft"
	elif res.is_smash or res.quality == TableSpec.ShotQuality.SWEET_SPOT:
		key = "racket_sweet"
	elif spin_norm >= 0.45 or req.mode == TableSpec.ShotMode.CHOP:
		key = "racket_brush"
	var pitch: float = lerpf(0.90, 1.16, speed_norm)
	var vol_db: float = linear_to_db(lerpf(0.32, 0.92, speed_norm))
	_play_voice(key, pitch, vol_db)


func play_net_hit(is_cord: bool) -> void:
	_ensure_initialized()
	_play_voice("net_cord", 1.12 if is_cord else 0.84, -7.0 if is_cord else -11.0)


func play_shoe_squeak(intensity: float = 0.7) -> void:
	_ensure_initialized()
	var norm: float = clampf(intensity, 0.2, 1.0)
	_play_voice("shoe_squeak", lerpf(0.92, 1.18, norm), linear_to_db(lerpf(0.08, 0.22, norm)))


func play_point_cue(player_won: bool) -> void:
	_ensure_initialized()
	_play_voice("point_player" if player_won else "point_opponent", 1.0, -10.0)


func play_let_cue() -> void:
	_ensure_initialized()
	_play_voice("let_serve", 1.0, -9.0)


func _play_voice(sound_name: String, pitch_scale: float, volume_db: float) -> void:
	if _muted or not _streams.has(sound_name):
		return
	var voice: AudioStreamPlayer = _voices[_next_voice]
	_next_voice = (_next_voice + 1) % _voices.size()
	voice.stream = _streams[sound_name]
	voice.pitch_scale = clampf(pitch_scale, 0.5, 2.0)
	voice.volume_db = clampf(volume_db, -36.0, 0.0)
	voice.play()


func _make_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i: int in range(samples.size()):
		var s: int = int(roundf(clampf(samples[i], -1.0, 1.0) * 32767.0))
		bytes.encode_s16(i * 2, s)
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = _MIX_RATE
	wav.stereo = false
	wav.data = bytes
	return wav


func _synth_table_bounce() -> AudioStreamWAV:
	var n: int = int(_MIX_RATE * 0.065)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(n)
	var seed_val: int = 1337
	for i: int in range(n):
		var t: float = float(i) / float(_MIX_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7fffffff
		var noise: float = (float(seed_val) / 1073741824.0) - 1.0
		var click: float = noise * exp(-t * 950.0) * 0.35
		var wood: float = sin(TAU * 465.0 * t) * exp(-t * 95.0) * 0.32
		var shell1: float = sin(TAU * 1440.0 * t) * exp(-t * 110.0) * 0.48
		var shell2: float = sin(TAU * 2720.0 * t) * exp(-t * 165.0) * 0.26
		var shell3: float = sin(TAU * 4120.0 * t) * exp(-t * 240.0) * 0.14
		var atk: float = minf(1.0, t / 0.0006)
		buf[i] = atk * (click + wood + shell1 + shell2 + shell3) * 0.85
	return _make_wav(buf)


func _synth_edge_clack() -> AudioStreamWAV:
	var n: int = int(_MIX_RATE * 0.050)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(n)
	var seed_val: int = 4242
	for i: int in range(n):
		var t: float = float(i) / float(_MIX_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7fffffff
		var noise: float = (float(seed_val) / 1073741824.0) - 1.0
		var click: float = noise * exp(-t * 1400.0) * 0.45
		var ring1: float = sin(TAU * 2280.0 * t) * exp(-t * 135.0) * 0.50
		var ring2: float = sin(TAU * 3920.0 * t) * exp(-t * 190.0) * 0.32
		buf[i] = (click + ring1 + ring2) * 0.90
	return _make_wav(buf)


func _synth_racket_sweet() -> AudioStreamWAV:
	var n: int = int(_MIX_RATE * 0.075)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(n)
	var seed_val: int = 9001
	for i: int in range(n):
		var t: float = float(i) / float(_MIX_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7fffffff
		var noise: float = (float(seed_val) / 1073741824.0) - 1.0
		var snap: float = noise * exp(-t * 520.0) * 0.38
		var blade1: float = sin(TAU * 690.0 * t) * exp(-t * 80.0) * 0.42
		var blade2: float = sin(TAU * 1210.0 * t) * exp(-t * 105.0) * 0.34
		var pop: float = sin(TAU * 1880.0 * t) * exp(-t * 140.0) * 0.32
		var bright: float = sin(TAU * 3240.0 * t) * exp(-t * 220.0) * 0.16
		var atk: float = minf(1.0, t / 0.0005)
		buf[i] = atk * (snap + blade1 + blade2 + pop + bright) * 0.86
	return _make_wav(buf)


func _synth_racket_brush() -> AudioStreamWAV:
	var n: int = int(_MIX_RATE * 0.085)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(n)
	var seed_val: int = 7777
	var prev_noise: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / float(_MIX_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7fffffff
		var raw: float = (float(seed_val) / 1073741824.0) - 1.0
		var hp_noise: float = raw - prev_noise * 0.72
		prev_noise = raw
		var brush_env: float = sin(PI * clampf(t / 0.026, 0.0, 1.0)) * exp(-t * 85.0)
		var hiss: float = hp_noise * brush_env * 0.42
		var t_pop: float = maxf(0.0, t - 0.004)
		var pop: float = (
			sin(TAU * 920.0 * t_pop) * exp(-t_pop * 110.0) * 0.34
			+ sin(TAU * 1620.0 * t_pop) * exp(-t_pop * 145.0) * 0.28
		) * (1.0 if t >= 0.004 else 0.0)
		buf[i] = (hiss + pop) * 0.88
	return _make_wav(buf)


func _synth_racket_soft() -> AudioStreamWAV:
	var n: int = int(_MIX_RATE * 0.055)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(n)
	for i: int in range(n):
		var t: float = float(i) / float(_MIX_RATE)
		var atk: float = minf(1.0, t / 0.0018)
		var body: float = sin(TAU * 520.0 * t) * exp(-t * 115.0) * 0.46
		var shell: float = sin(TAU * 1290.0 * t) * exp(-t * 160.0) * 0.26
		buf[i] = atk * (body + shell) * 0.72
	return _make_wav(buf)


func _synth_racket_clunk() -> AudioStreamWAV:
	var n: int = int(_MIX_RATE * 0.090)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(n)
	for i: int in range(n):
		var t: float = float(i) / float(_MIX_RATE)
		var atk: float = minf(1.0, t / 0.0012)
		var low1: float = sin(TAU * 310.0 * t) * exp(-t * 58.0) * 0.48
		var low2: float = sin(TAU * 352.0 * t) * exp(-t * 64.0) * 0.34
		var mid: float = sin(TAU * 790.0 * t) * exp(-t * 120.0) * 0.22
		buf[i] = atk * (low1 + low2 + mid) * 0.80
	return _make_wav(buf)


func _synth_net_cord() -> AudioStreamWAV:
	var n: int = int(_MIX_RATE * 0.090)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(n)
	var seed_val: int = 5555
	for i: int in range(n):
		var t: float = float(i) / float(_MIX_RATE)
		seed_val = (seed_val * 1103515245 + 12345) & 0x7fffffff
		var noise: float = (float(seed_val) / 1073741824.0) - 1.0
		var twang: float = (sin(TAU * 185.0 * t) * 0.45 + sin(TAU * 372.0 * t) * 0.25) * exp(-t * 42.0)
		var mesh_rattle: float = noise * exp(-t * 90.0) * 0.26
		buf[i] = (twang + mesh_rattle) * 0.78
	return _make_wav(buf)


func _synth_shoe_squeak() -> AudioStreamWAV:
	var n: int = int(_MIX_RATE * 0.085)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(n)
	var phase: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / float(_MIX_RATE)
		var u: float = clampf(t / 0.085, 0.0, 1.0)
		var freq: float = lerpf(2100.0, 2950.0, sin(PI * u))
		phase += TAU * freq / float(_MIX_RATE)
		var env: float = sin(PI * u) * exp(-u * 1.4)
		buf[i] = (sin(phase) * 0.72 + sin(phase * 1.98) * 0.18) * env * 0.55
	return _make_wav(buf)


func _synth_chime(freq_a: float, freq_b: float, dur: float) -> AudioStreamWAV:
	var n: int = int(_MIX_RATE * dur)
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(n)
	var half: float = dur * 0.45
	for i: int in range(n):
		var t: float = float(i) / float(_MIX_RATE)
		var sig: float = 0.0
		if t < half:
			sig = sin(TAU * freq_a * t) * exp(-t * 22.0)
		else:
			var t2: float = t - half
			sig = sin(TAU * freq_b * t2) * exp(-t2 * 18.0)
		buf[i] = sig * 0.45
	return _make_wav(buf)
