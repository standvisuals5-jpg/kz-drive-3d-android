extends Node

# Lightweight procedural SFX synthesizer (no external audio assets needed!).
var player: AudioStreamPlayer
var playback: AudioStreamGeneratorPlayback
var mix_rate: float = 22050.0
var tone_freq: float = 0.0
var tone_target: float = 0.0
var tone_amp: float = 0.0
var tone_time: float = 0.0
var phase: float = 0.0
var engine_phase: float = 0.0
var music_player: AudioStreamPlayer
var ambient_player: AudioStreamPlayer
var noise_rng := RandomNumberGenerator.new()

func _ready() -> void:
	noise_rng.randomize()
	var stream := AudioStreamGenerator.new()
	stream.mix_rate = mix_rate
	stream.buffer_length = 0.12
	player = AudioStreamPlayer.new()
	player.stream = stream
	add_child(player)
	player.play()
	playback = player.get_stream_playback() as AudioStreamGeneratorPlayback

	_setup_optional_loops()
	GameState.sfx_requested.connect(_trigger_sfx)

func _setup_optional_loops() -> void:
	var music_candidates: Array[String] = [
		"res://assets/hd/audio/music_steppe_dombra_hd.wav",
		"res://assets/core/music_steppe_dombra.wav",
	]
	for p in music_candidates:
		if ResourceLoader.exists(p):
			var st = load(p)
			if st is AudioStream:
				music_player = AudioStreamPlayer.new()
				music_player.stream = st
				music_player.autoplay = true
				add_child(music_player)
				music_player.play()
				break

	var amb_candidates: Array[String] = [
		"res://assets/hd/audio/amb_steppe_wind_hd.wav",
		"res://assets/core/amb_steppe_wind.wav",
	]
	for p in amb_candidates:
		if ResourceLoader.exists(p):
			var st = load(p)
			if st is AudioStream:
				ambient_player = AudioStreamPlayer.new()
				ambient_player.stream = st
				ambient_player.autoplay = true
				add_child(ambient_player)
				ambient_player.play()
				break

func _trigger_sfx(sfx_name: String) -> void:
	match sfx_name:
		"click":
			tone_freq = 640.0; tone_target = 880.0; tone_amp = 0.14; tone_time = 0.06
		"cash":
			tone_freq = 820.0; tone_target = 1320.0; tone_amp = 0.18; tone_time = 0.18
		"camera":
			tone_freq = 1200.0; tone_target = 220.0; tone_amp = 0.22; tone_time = 0.12
		"sms":
			tone_freq = 560.0; tone_target = 940.0; tone_amp = 0.14; tone_time = 0.15
		"powerup":
			tone_freq = 440.0; tone_target = 1080.0; tone_amp = 0.18; tone_time = 0.22
		"jump":
			tone_freq = 180.0; tone_target = 420.0; tone_amp = 0.12; tone_time = 0.10
		"error":
			tone_freq = 220.0; tone_target = 140.0; tone_amp = 0.16; tone_time = 0.16

func _process(_delta: float) -> void:
	var master_vol: float = float(GameState.settings.get("sound_volume", 0.8))
	var sfx_vol: float = float(GameState.settings.get("sfx_volume", 0.85)) * master_vol
	var eng_vol: float = float(GameState.settings.get("engine_volume", 0.75)) * master_vol
	var mus_vol: float = float(GameState.settings.get("music_volume", 0.65)) * master_vol
	var amb_vol: float = float(GameState.settings.get("ambient_volume", 0.70)) * master_vol

	if is_instance_valid(music_player):
		music_player.volume_db = linear_to_db(maxf(mus_vol * 0.45, 0.0001))
		if GameState.paused and music_player.playing:
			music_player.stream_paused = true
		elif not GameState.paused and music_player.stream_paused:
			music_player.stream_paused = false
	if is_instance_valid(ambient_player):
		ambient_player.volume_db = linear_to_db(maxf(amb_vol * 0.35, 0.0001))

	if playback == null:
		return
	if master_vol <= 0.01 or GameState.paused:
		return

	var frames: int = playback.get_frames_available()
	var eng_active: bool = GameState.game_started and GameState.in_vehicle
	var eng_freq: float = 54.0 + clamp(GameState.car_speed_kmh, 0.0, 220.0) * 0.72
	var drift_on: bool = eng_active and GameState.car_drifting

	for i in range(frames):
		var sample: float = 0.0
		if tone_time > 0.0:
			var t_step: float = 1.0 / mix_rate
			tone_time = max(0.0, tone_time - t_step)
			tone_freq = lerp(tone_freq, tone_target, 0.0025)
			phase += tone_freq * TAU / mix_rate
			sample += sin(phase) * tone_amp * sfx_vol * clamp(tone_time * 10.0, 0.0, 1.0)
		if eng_active:
			engine_phase += eng_freq * TAU / mix_rate
			sample += (sin(engine_phase) * 0.065 + sin(engine_phase * 2.0) * 0.025) * eng_vol
			if drift_on:
				sample += noise_rng.randf_range(-0.04, 0.04) * eng_vol
		sample = clamp(sample, -0.8, 0.8)
		playback.push_frame(Vector2(sample, sample))
