extends Node

@export var pickup_stream: AudioStream
@export var switch_stream: AudioStream
@export var alert_stream: AudioStream
@export var caught_stream: AudioStream
@export var win_stream: AudioStream
@export var ui_stream: AudioStream
@export var footstep_stream: AudioStream
@export var torch_stream: AudioStream

var _sfx_players: Array[AudioStreamPlayer] = []
var _next_player: int = 0
var _last_alert_time: float = -10.0
var _win_player: AudioStreamPlayer = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in range(8):
		var p := AudioStreamPlayer.new()
		p.bus = &"Master"
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(p)
		_sfx_players.append(p)

func _get_player() -> AudioStreamPlayer:
	var p := _sfx_players[_next_player]
	_next_player = (_next_player + 1) % _sfx_players.size()
	return p

func _make_tone(freq_start: float, freq_end: float, duration: float, volume: float = 0.25, wave_type: int = 0) -> AudioStreamWAV:
	var mix_rate := 22050
	var sample_count := maxi(1, int(mix_rate * duration))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false

	var data := PackedByteArray()
	data.resize(sample_count * 2)

	var phase := 0.0
	for i in range(sample_count):
		var t := float(i) / float(sample_count)
		var freq := lerpf(freq_start, freq_end, t)
		phase += freq / float(mix_rate)
		var frac := phase - floorf(phase)

		var raw := 0.0
		if wave_type == 0:
			raw = sin(TAU * phase)
		elif wave_type == 1:
			raw = 1.0 if frac < 0.5 else -1.0
		else:
			raw = 4.0 * absf(frac - 0.5) - 1.0

		var env := minf(1.0, float(i) / (mix_rate * 0.01)) * (1.0 - t)
		var sample := int(clampf(raw * env * volume, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, sample)

	wav.data = data
	return wav

func _play(custom_stream: AudioStream, fallback: AudioStreamWAV, pitch_scale: float = 1.0, volume_db: float = 0.0) -> void:
	var p := _get_player()
	p.stream = custom_stream if custom_stream != null else fallback
	p.pitch_scale = pitch_scale
	p.volume_db = volume_db
	p.play()

func play_pickup(is_terminal: bool = false) -> void:
	var tone := _make_tone(660.0, 990.0, 0.12, 0.28, 0) if not is_terminal else _make_tone(520.0, 1040.0, 0.16, 0.26, 2)
	_play(pickup_stream, tone, 1.0, -2.0)

func play_switch(active: bool) -> void:
	var tone := _make_tone(320.0, 540.0, 0.09, 0.22, 1) if active else _make_tone(440.0, 260.0, 0.09, 0.2, 1)
	_play(switch_stream, tone, 1.0, -4.0)

func play_alert() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_alert_time < 1.2:
		return
	_last_alert_time = now
	var tone := _make_tone(240.0, 620.0, 0.22, 0.26, 1)
	_play(alert_stream, tone, 1.0, -3.0)

func play_caught() -> void:
	var tone := _make_tone(280.0, 95.0, 0.35, 0.32, 2)
	_play(caught_stream, tone, 1.0, 0.0)

func play_win() -> void:
	if win_stream == null:
		for path in [
			"res://assets/audio/level_win.wav",
			"res://assets/audio/level_win.ogg",
		]:
			if ResourceLoader.exists(path):
				win_stream = load(path) as AudioStream
				break

	var tone := _make_tone(523.25, 783.99, 0.28, 0.28, 0)
	_play(win_stream, tone, 1.0, -1.0)

func play_ui() -> void:
	var tone := _make_tone(740.0, 740.0, 0.05, 0.16, 0)
	_play(ui_stream, tone, 1.0, -6.0)
	
func _make_footstep_tone(is_sprint: bool) -> AudioStreamWAV:
	var mix_rate := 22050
	var duration := 0.055 if is_sprint else 0.075
	var sample_count := maxi(1, int(mix_rate * duration))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false

	var data := PackedByteArray()
	data.resize(sample_count * 2)

	var phase := 0.0
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var start_freq := 145.0 if is_sprint else 115.0
	var end_freq := 55.0 if is_sprint else 45.0

	for i in range(sample_count):
		var t := float(i) / float(sample_count)
		var freq := lerpf(start_freq, end_freq, t)
		phase += freq / float(mix_rate)
		var thud := sin(TAU * phase) * 0.75
		var grit := rng.randf_range(-0.25, 0.25) * (1.0 - t)
		var env := minf(1.0, float(i) / (mix_rate * 0.004)) * pow(1.0 - t, 1.6)
		var amp := 0.14 if is_sprint else 0.08
		var sample := int(clampf((thud + grit) * env * amp, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, sample)

	wav.data = data
	return wav

func play_footstep(is_sprint: bool = false, volume_scale: float = 1.0) -> void:
	var clamped_scale := clampf(volume_scale, 0.05, 1.25)
	var tone := _make_footstep_tone(is_sprint)
	var pitch_jitter := randf_range(0.92, 1.08) + (0.08 if is_sprint else 0.0)
	var db_offset := linear_to_db(clamped_scale) - (12.0 if not is_sprint else 8.0)
	_play(footstep_stream, tone, pitch_jitter, db_offset)

func play_torch(is_on: bool) -> void:
	var tone := _make_tone(480.0, 820.0, 0.045, 0.2, 1) if is_on else _make_tone(620.0, 310.0, 0.045, 0.16, 1)
	_play(torch_stream, tone, 1.0, -5.0)

func _ensure_win_player() -> AudioStreamPlayer:
	if _win_player == null or not is_instance_valid(_win_player):
		_win_player = AudioStreamPlayer.new()
		_win_player.bus = &"Master"
		_win_player.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(_win_player)
	return _win_player

func play_win_persistent(stream: AudioStream, loop_audio: bool = false) -> void:
	if stream == null:
		return
	var player := _ensure_win_player()
	if stream is AudioStreamWAV:
		(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD if loop_audio else AudioStreamWAV.LOOP_DISABLED
	elif stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = loop_audio
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = loop_audio
	if player.stream == stream and player.playing:
		return
	player.stream = stream
	player.play()

func stop_win_persistent() -> void:
	if _win_player != null and is_instance_valid(_win_player) and _win_player.playing:
		_win_player.stop()
