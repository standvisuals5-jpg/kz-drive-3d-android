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
	GameState.sfx_requested.connect(_trigger_sfx)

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

func _process(delta: float) -> void:
	if playback == null:
		return
	var vol: float = float(GameState.settings.get("sound_volume", 0.8))
	if vol <= 0.01 or GameState.paused:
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
			sample += sin(phase) * tone_amp * clamp(tone_time * 10.0, 0.0, 1.0)
		if eng_active:
			engine_phase += eng_freq * TAU / mix_rate
			sample += (sin(engine_phase) * 0.065 + sin(engine_phase * 2.0) * 0.025)
			if drift_on:
				sample += noise_rng.randf_range(-0.04, 0.04)
		sample = clamp(sample * vol, -0.8, 0.8)
		playback.push_frame(Vector2(sample, sample))
