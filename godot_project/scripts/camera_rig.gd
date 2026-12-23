extends Camera3D

# Cinematic menu camera + GTA-style touch-orbit camera for on-foot and driving.
var menu_angle: float = 0.35
var smooth_pos: Vector3 = Vector3(45, 22, 55)
var smooth_target: Vector3 = Vector3(0, 14, 0)

func _ready() -> void:
	fov = float(GameState.settings.get("fov", 64.0))
	far = 850.0
	current = true
	GameState.settings_changed.connect(func(): fov = float(GameState.settings.get("fov", 64.0)))

func _process(delta: float) -> void:
	if not GameState.game_started:
		# GTA-style slow cinematic flyover around Baiterek & skyline
		menu_angle += delta * 0.14
		var r: float = 68.0 + sin(menu_angle * 0.6) * 14.0
		var desired_p := Vector3(cos(menu_angle) * r, 24.0 + sin(menu_angle * 0.9) * 8.0, sin(menu_angle) * r)
		var desired_t := Vector3(0.0, 18.0, -8.0)
		smooth_pos = smooth_pos.lerp(desired_p, 1.0 - exp(-2.5 * delta))
		smooth_target = smooth_target.lerp(desired_t, 1.0 - exp(-2.5 * delta))
		position = smooth_pos
		look_at(smooth_target, Vector3.UP)
		return

	# Consume touch/mouse camera orbit drag
	var sens: float = float(GameState.settings.get("camera_sens", 1.0)) * 0.0062
	var inv_y: float = -1.0 if bool(GameState.settings.get("invert_y", false)) else 1.0
	if GameState.cam_orbit_delta.length_squared() > 0.0:
		GameState.cam_yaw_offset -= GameState.cam_orbit_delta.x * sens
		GameState.cam_pitch = clamp(GameState.cam_pitch + GameState.cam_orbit_delta.y * sens * inv_y, 0.10, 0.88)
		GameState.cam_orbit_delta = Vector2.ZERO
		GameState.cam_user_timer = 2.6

	var target_pos: Vector3
	var cam_yaw: float
	var dist: float
	var focus_h: float

	if GameState.in_vehicle:
		target_pos = GameState.car_position
		# Smoothly auto-follow behind the car when player isn't dragging camera
		if bool(GameState.settings.get("auto_center_cam", true)) and GameState.cam_user_timer <= 0.0 and GameState.car_speed_kmh > 6.0:
			GameState.cam_yaw_offset = lerp_angle(GameState.cam_yaw_offset, GameState.car_yaw, min(1.0, 3.8 * delta))
		cam_yaw = GameState.cam_yaw_offset
		dist = 11.5 + (GameState.car_speed_kmh / 3.6) * 0.12
		focus_h = 1.9
	else:
		target_pos = GameState.player_position
		cam_yaw = GameState.cam_yaw_offset
		dist = 7.2
		focus_h = 1.75

	var horiz: float = cos(GameState.cam_pitch) * dist
	var vert: float = sin(GameState.cam_pitch) * dist + focus_h
	var desired := Vector3(
		target_pos.x - sin(cam_yaw) * horiz,
		max(1.4, target_pos.y + vert),
		target_pos.z - cos(cam_yaw) * horiz
	)
	var look_pt := Vector3(target_pos.x, target_pos.y + focus_h, target_pos.z)

	smooth_pos = smooth_pos.lerp(desired, 1.0 - exp(-10.0 * delta))
	smooth_target = smooth_target.lerp(look_pt, 1.0 - exp(-14.0 * delta))
	position = smooth_pos
	look_at(smooth_target, Vector3.UP)
