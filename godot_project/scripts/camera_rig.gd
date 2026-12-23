extends Camera3D

# Multi-scene GTA cinematic menu flyover + smooth 360° touch-orbit camera.
var menu_time: float = 0.0
var smooth_pos: Vector3 = Vector3(36, 20, 62)
var smooth_target: Vector3 = Vector3(0, 16, 0)

func _ready() -> void:
	fov = float(GameState.settings.get("fov", 66.0))
	far = 920.0
	current = true
	GameState.settings_changed.connect(func(): fov = float(GameState.settings.get("fov", 66.0)))

func _process(delta: float) -> void:
	if not GameState.game_started:
		menu_time += delta
		var shot: int = int(menu_time / 7.5) % 3
		var a: float = menu_time * 0.16
		var desired_p: Vector3
		var desired_t: Vector3
		if shot == 0:
			# Hero sweep around Baiterek Plaza
			var r: float = 64.0 + sin(a * 0.7) * 10.0
			desired_p = Vector3(cos(a) * r, 22.0 + sin(a * 1.1) * 6.0, sin(a) * r)
			desired_t = Vector3(0.0, 18.0, 0.0)
		elif shot == 1:
			# Khan Shatyr & northern skyline
			desired_p = Vector3(cos(a + 1.2) * 76.0, 28.0, -148.0 + sin(a + 1.2) * 64.0)
			desired_t = Vector3(0.0, 14.0, -156.0)
		else:
			# High panoramic view over city toward Alatau mountains
			desired_p = Vector3(cos(a * 0.6) * 120.0, 54.0, sin(a * 0.6) * 120.0)
			desired_t = Vector3(0.0, 10.0, -10.0)
		smooth_pos = smooth_pos.lerp(desired_p, 1.0 - exp(-1.8 * delta))
		smooth_target = smooth_target.lerp(desired_t, 1.0 - exp(-2.2 * delta))
		position = smooth_pos
		look_at(smooth_target, Vector3.UP)
		return

	# Consume touch/mouse camera orbit drag
	var sens: float = float(GameState.settings.get("camera_sens", 1.0)) * 0.0068
	var inv_y: float = -1.0 if bool(GameState.settings.get("invert_y", false)) else 1.0
	if GameState.cam_orbit_delta.length_squared() > 0.0:
		GameState.cam_yaw_offset -= GameState.cam_orbit_delta.x * sens
		GameState.cam_pitch = clamp(GameState.cam_pitch + GameState.cam_orbit_delta.y * sens * inv_y, -0.52, 1.15)
		GameState.cam_orbit_delta = Vector2.ZERO
		GameState.cam_user_timer = 2.8

	var target_pos: Vector3
	var cam_yaw: float
	var dist: float
	var focus_h: float

	if GameState.in_vehicle:
		target_pos = GameState.car_position
		if bool(GameState.settings.get("auto_center_cam", true)) and GameState.cam_user_timer <= 0.0 and GameState.car_speed_kmh > 8.0:
			GameState.cam_yaw_offset = lerp_angle(GameState.cam_yaw_offset, GameState.car_yaw, min(1.0, 4.0 * delta))
		cam_yaw = GameState.cam_yaw_offset
		dist = 10.8 + clamp((GameState.car_speed_kmh / 3.6) * 0.14, 0.0, 4.5)
		focus_h = 2.0
	else:
		target_pos = GameState.player_position
		cam_yaw = GameState.cam_yaw_offset
		dist = 4.1 if GameState.inside_building_id != "" else 6.8
		focus_h = 1.65 if GameState.inside_building_id != "" else 1.75

	var horiz: float = cos(GameState.cam_pitch) * dist
	var vert: float = sin(GameState.cam_pitch) * dist + focus_h
	var max_h: float = 4.35 if GameState.inside_building_id != "" else 999.0
	var desired := Vector3(
		target_pos.x - sin(cam_yaw) * horiz,
		clamp(target_pos.y + vert, 0.45, max_h),
		target_pos.z - cos(cam_yaw) * horiz
	)
	var look_up_lift: float = max(0.0, -GameState.cam_pitch) * 3.2
	var look_pt := Vector3(target_pos.x, target_pos.y + focus_h + look_up_lift, target_pos.z)

	smooth_pos = smooth_pos.lerp(desired, 1.0 - exp(-11.0 * delta))
	smooth_target = smooth_target.lerp(look_pt, 1.0 - exp(-15.0 * delta))
	position = smooth_pos
	look_at(smooth_target, Vector3.UP)
