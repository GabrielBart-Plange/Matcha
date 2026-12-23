extends Node
## Lightweight procedural audio manager.
## Synthesizes tiny warm café chimes in memory once at startup so zero external
## audio files are needed and low-end devices stay responsive.

signal mute_changed(muted: bool)

const SAMPLE_RATE: int = 22050
const PENTATONIC_RATIOS: Array[float] = [1.0, 1.125, 1.25, 1.5, 1.667, 2.0, 2.25, 2.5]

var is_muted: bool = false
var _players: Array[AudioStreamPlayer] = []
var _player_index: int = 0
var _last_land_ms: int = 0

var _snd_select: AudioStreamWAV
var _snd_swap: AudioStreamWAV
var _snd_invalid: AudioStreamWAV
var _snd_chime: AudioStreamWAV
var _snd_land: AudioStreamWAV
var _snd_power: AudioStreamWAV
var _snd_shuffle: AudioStreamWAV
var _snd_button: AudioStreamWAV


func _ready() -> void:
	# Small fixed pool of players to avoid node allocation spikes
	for _i in range(6):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_players.append(p)

	_snd_select = _make_tone(480.0, 0.06, 0.20, 0.004, 0.055, false)
	_snd_swap = _make_sweep(340.0, 520.0, 0.08, 0.16)
	_snd_invalid = _make_sweep(220.0, 150.0, 0.14, 0.22)
	_snd_chime = _make_tone(523.25, 0.24, 0.26, 0.006, 0.23, true)
	_snd_land = _make_tone(185.0, 0.055, 0.14, 0.003, 0.05, false)
	_snd_power = _make_sweep(320.0, 880.0, 0.26, 0.24)
	_snd_shuffle = _make_sweep(420.0, 680.0, 0.22, 0.18)
	_snd_button = _make_tone(620.0, 0.055, 0.18, 0.004, 0.05, false)


func toggle_mute() -> void:
	is_muted = not is_muted
	mute_changed.emit(is_muted)


func play_select() -> void:
	_play(_snd_select, 1.0, -4.0)


func play_swap() -> void:
	_play(_snd_swap, 1.0, -5.0)


func play_invalid() -> void:
	_play(_snd_invalid, 1.0, -3.0)


func play_match(cascade_step: int) -> void:
	var idx: int = clampi(cascade_step - 1, 0, PENTATONIC_RATIOS.size() - 1)
	var pitch: float = PENTATONIC_RATIOS[idx]
	_play(_snd_chime, pitch, -2.0)


func play_land() -> void:
	# Throttle landing pops so a full column doesn't stack loudly
	var now: int = Time.get_ticks_msec()
	if now - _last_land_ms < 55:
		return
	_last_land_ms = now
	_play(_snd_land, randf_range(0.94, 1.08), -9.0)


func play_power_up(power_up_id: String) -> void:
	var pitch: float = 1.0
	match power_up_id:
		"hammer":
			pitch = 0.85
		"row", "col":
			pitch = 1.15
		"bomb":
			pitch = 0.72
		"rainbow":
			pitch = 1.35
		"shuffle":
			_play(_snd_shuffle, 1.0, -3.0)
			return
	_play(_snd_power, pitch, -1.5)


func play_shuffle() -> void:
	_play(_snd_shuffle, 1.0, -3.0)


func play_button() -> void:
	_play(_snd_button, 1.0, -5.0)


func _play(stream: AudioStreamWAV, pitch: float, volume_db: float) -> void:
	if is_muted or stream == null or _players.is_empty():
		return
	var p: AudioStreamPlayer = _players[_player_index]
	_player_index = (_player_index + 1) % _players.size()
	p.stream = stream
	p.pitch_scale = pitch
	p.volume_db = volume_db
	p.play()


func _make_tone(freq: float, duration: float, amplitude: float, attack: float, decay: float, warm_harmonic: bool) -> AudioStreamWAV:
	var sample_count: int = maxi(1, int(SAMPLE_RATE * duration))
	var data := PackedByteArray()
	data.resize(sample_count * 2)

	for i in range(sample_count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = 1.0
		if attack > 0.0 and t < attack:
			env = t / attack
		else:
			env = exp(-3.6 * (t - attack) / maxf(0.01, decay))
		var s: float = sin(TAU * freq * t)
		if warm_harmonic:
			s = s * 0.78 + sin(TAU * freq * 2.0 * t) * 0.22
		var sample_int: int = clampi(int(s * env * amplitude * 32767.0), -32768, 32767)
		data.encode_s16(i * 2, sample_int)

	return _build_wav(data)


func _make_sweep(freq_start: float, freq_end: float, duration: float, amplitude: float) -> AudioStreamWAV:
	var sample_count: int = maxi(1, int(SAMPLE_RATE * duration))
	var data := PackedByteArray()
	data.resize(sample_count * 2)
	var phase: float = 0.0

	for i in range(sample_count):
		var u: float = float(i) / float(sample_count)
		var f: float = lerpf(freq_start, freq_end, u)
		phase += TAU * f / float(SAMPLE_RATE)
		var env: float = sin(PI * u) * (1.0 - 0.35 * u)
		var sample_int: int = clampi(int(sin(phase) * env * amplitude * 32767.0), -32768, 32767)
		data.encode_s16(i * 2, sample_int)

	return _build_wav(data)


func _build_wav(pcm_data: PackedByteArray) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = pcm_data
	return wav
