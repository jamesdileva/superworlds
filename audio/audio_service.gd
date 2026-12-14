extends Node
## Sprint 12 (M11): procedural audio — every cue is synthesized to PCM at boot (no binary
## assets, nothing to license, ~50 ms gen). Pooled positional players + one flat UI player
## + looping pad music bed. Wired centrally: impacts (thuds), casts per ability, denied
## buzz, level-up chime, slow-mo whoosh. No class_name: autoload identifier IS the API.

const MIX_RATE: int = 22050
const POOL_SIZE: int = 10

var _streams: Dictionary = {} # StringName -> AudioStreamWAV
var _pool: Array[AudioStreamPlayer3D] = []
var _pool_idx: int = 0
var _flat: AudioStreamPlayer
var _music: AudioStreamPlayer
var _runner_wired: bool = false


func _ready() -> void:
	_generate_all()
	for i in POOL_SIZE:
		var p := AudioStreamPlayer3D.new()
		add_child(p)
		_pool.append(p)
	_flat = AudioStreamPlayer.new()
	add_child(_flat)
	_music = AudioStreamPlayer.new()
	_music.stream = _streams.get(&"music") as AudioStream
	_music.volume_db = -24.0
	add_child(_music)
	_music.play()
	EventBus.impact_occurred.connect(_on_impact)
	TimeService.slowmo_changed.connect(_on_slowmo_changed)


func get_stream(sound: StringName) -> AudioStreamWAV:
	return _streams.get(sound, null) as AudioStreamWAV


func play_at(sound: StringName, pos: Vector3, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	var stream: AudioStreamWAV = get_stream(sound)
	if stream == null or _pool.is_empty():
		return
	var p: AudioStreamPlayer3D = _pool[_pool_idx]
	_pool_idx = (_pool_idx + 1) % _pool.size()
	p.stream = stream
	p.global_position = pos
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.stop()
	p.play()


func play_flat(sound: StringName, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	var stream: AudioStreamWAV = get_stream(sound)
	if stream == null or _flat == null:
		return
	_flat.stream = stream
	_flat.volume_db = volume_db
	_flat.pitch_scale = pitch
	_flat.stop()
	_flat.play()


func _ensure_runner_wiring() -> void:
	if _runner_wired:
		return
	var player := GameState.get_first_player() as PlayerController
	if player == null or player.ability_runner == null:
		return
	_runner_wired = true
	player.ability_runner.ability_cast.connect(_on_ability_cast)
	player.ability_runner.cast_denied.connect(_on_cast_denied)
	player.ability_runner.level_changed.connect(_on_level_changed)


func _on_impact(pos: Vector3, force_magnitude: float) -> void:
	_ensure_runner_wiring()
	var vol: float = clampf(-16.0 + force_magnitude * 0.3, -16.0, -3.0)
	var pitch: float = randf_range(0.92, 1.08)
	if force_magnitude >= 22.0:
		pitch *= 0.75
	elif force_magnitude >= 12.0:
		pitch *= 0.88
	play_at(&"thud", pos, vol, pitch)


func _on_slowmo_changed(active: bool, _scale: float) -> void:
	if not active:
		return
	var player := GameState.get_first_player() as Node3D
	var pos: Vector3 = player.global_position if player != null else Vector3.ZERO
	play_at(&"whoosh", pos, -6.0, 0.8)


func _on_ability_cast(def: AbilityDef) -> void:
	var player := GameState.get_first_player() as PlayerController
	if player == null:
		return
	match def.id:
		&"punch":
			play_at(&"swing", player.global_position, -8.0, randf_range(0.95, 1.1))
		&"slam":
			play_at(&"slam", player.global_position, -4.0, 1.0)
		&"laser":
			play_at(&"laser", player.global_position, -8.0, 1.0)
		&"clap":
			play_at(&"clap", player.global_position, -5.0, 1.0)
		&"slowmo":
			play_at(&"whoosh", player.global_position, -7.0, 0.85)


func _on_cast_denied(_def: AbilityDef, _reason: StringName) -> void:
	play_flat(&"denied", -14.0)


func _on_level_changed(_new_level: int) -> void:
	play_flat(&"levelup", -8.0)


# --- Procedural generation (PCM -> AudioStreamWAV) ---

func _generate_all() -> void:
	_streams[&"thud"] = _make_wav(_gen_thud(0.22, 0.9, 95.0, 38.0))
	_streams[&"slam"] = _make_wav(_gen_thud(0.38, 1.0, 72.0, 28.0))
	_streams[&"laser"] = _make_wav(_gen_tone(1500.0, 240.0, 0.18, 1, 0.32, 6.0))
	_streams[&"clap"] = _make_wav(_gen_clap())
	_streams[&"swing"] = _make_wav(_gen_noise(0.09, 0.3, 7.0, 0.35))
	_streams[&"whoosh"] = _make_wav(_gen_whoosh())
	_streams[&"pickup"] = _make_wav(_gen_tone(660.0, 990.0, 0.18, 0, 0.35, 3.0))
	_streams[&"denied"] = _make_wav(_gen_denied())
	_streams[&"telegraph"] = _make_wav(_gen_tone(1180.0, 1180.0, 0.12, 0, 0.25, 5.0))
	_streams[&"levelup"] = _make_wav(_gen_levelup())
	_streams[&"music"] = _make_wav(_gen_music_pad(), true)


func _make_wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	wav.data = data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav


func _gen_tone(freq_from: float, freq_to: float, dur: float, wave: int, amp: float, decay_exp: float) -> PackedFloat32Array:
	var n: int = int(dur * float(MIX_RATE))
	var samples := PackedFloat32Array()
	samples.resize(n)
	var phase: float = 0.0
	for i in n:
		var t: float = float(i) / float(MIX_RATE)
		var frac: float = t / dur
		var freq: float = lerpf(freq_from, freq_to, frac)
		phase += TAU * freq / float(MIX_RATE)
		var env: float = exp(-decay_exp * frac)
		var v: float = 0.0
		match wave:
			1: # square (soft)
				v = clampf(sin(phase) * 3.0, -1.0, 1.0) * 0.6
			2: # saw
				v = 2.0 * (phase / TAU - floorf(phase / TAU + 0.5))
			_:
				v = sin(phase)
		samples[i] = v * amp * env
	return samples


func _gen_noise(dur: float, amp: float, decay_exp: float, smooth_alpha: float) -> PackedFloat32Array:
	var n: int = int(dur * float(MIX_RATE))
	var samples := PackedFloat32Array()
	samples.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var y: float = 0.0
	for i in n:
		var frac: float = float(i) / float(n)
		y += smooth_alpha * (rng.randf_range(-1.0, 1.0) - y)
		samples[i] = y * amp * exp(-decay_exp * frac) * 2.2
	return samples


func _gen_thud(dur: float, amp: float, f0: float, f1: float) -> PackedFloat32Array:
	var n: int = int(dur * float(MIX_RATE))
	var samples := PackedFloat32Array()
	samples.resize(n)
	var phase: float = 0.0
	var noise_y: float = 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	for i in n:
		var frac: float = float(i) / float(n)
		var freq: float = lerpf(f0, f1, frac)
		phase += TAU * freq / float(MIX_RATE)
		noise_y += 0.25 * (rng.randf_range(-1.0, 1.0) - noise_y)
		samples[i] = (sin(phase) * 0.85 + noise_y * 0.5) * amp * exp(-3.0 * frac)
	return samples


func _gen_clap() -> PackedFloat32Array:
	var a: PackedFloat32Array = _gen_noise(0.3, 0.8, 4.0, 0.5)
	var b: PackedFloat32Array = _gen_tone(68.0, 40.0, 0.3, 0, 0.7, 3.0)
	for i in mini(a.size(), b.size()):
		a[i] += b[i]
	return a


func _gen_whoosh() -> PackedFloat32Array:
	var dur: float = 0.55
	var n: int = int(dur * float(MIX_RATE))
	var samples := PackedFloat32Array()
	samples.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var y: float = 0.0
	for i in n:
		var frac: float = float(i) / float(n)
		var alpha: float = lerpf(0.02, 0.3, frac) # filter opens: airy sweep
		y += alpha * (rng.randf_range(-1.0, 1.0) - y)
		samples[i] = y * 2.4 * sin(PI * frac)
	return samples


func _gen_denied() -> PackedFloat32Array:
	var n: int = int(0.18 * float(MIX_RATE))
	var samples := PackedFloat32Array()
	samples.resize(n)
	var phase: float = 0.0
	for i in n:
		var t: float = float(i) / float(MIX_RATE)
		phase += TAU * 135.0 / float(MIX_RATE)
		var gate: float = 1.0 if (t < 0.07 or t > 0.11) else 0.0
		samples[i] = clampf(sin(phase) * 3.0, -1.0, 1.0) * 0.3 * gate
	return samples


func _gen_levelup() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for freq: float in [523.25, 659.25, 783.99, 1046.5]:
		out.append_array(_gen_tone(freq, freq, 0.13, 0, 0.32, 2.0))
	return out


func _gen_music_pad() -> PackedFloat32Array:
	# 8 s loop, Am–F–C–G pads (2 s each), tremolo + edge fades for a click-free loop.
	var chords: Array = [
		[110.0, 164.81, 220.0, 261.63],
		[87.31, 130.81, 174.61, 220.0],
		[130.81, 164.81, 196.0, 261.63],
		[98.0, 146.83, 196.0, 246.94],
	]
	var total_sec: float = 8.0
	var n: int = int(total_sec * float(MIX_RATE))
	var samples := PackedFloat32Array()
	samples.resize(n)
	var lp: float = 0.0
	for i in n:
		var t: float = float(i) / float(MIX_RATE)
		var chord: Array = chords[int(t / 2.0) % 4] as Array
		var v: float = 0.0
		for f: float in chord:
			v += sin(TAU * f * t)
		v /= float(chord.size())
		lp += 0.06 * (v - lp)
		var tremolo: float = 0.85 + 0.15 * sin(TAU * t / 4.0)
		var edge: float = minf(clampf(t / 0.25, 0.0, 1.0), clampf((total_sec - t) / 0.25, 0.0, 1.0))
		samples[i] = lp * tremolo * edge * 1.6
	return samples
