extends Node3D

# Multi-model sculpted vehicles (Lada, Camry, G-Class, GT Coupe).
# Hidden until bought, rented, or cheat-spawned so player starts truly on foot!
var vel: Vector3 = Vector3.ZERO
var yaw: float = -PI * 0.5
var steer_visual: float = 0.0
var body_roll: float = 0.0
var body_pitch: float = 0.0

var body_node: Node3D
var body_mat: StandardMaterial3D
var neon_mesh: MeshInstance3D
var neon_mat: StandardMaterial3D
var flame_mesh: MeshInstance3D
var brake_mat: StandardMaterial3D
var headlight_beam_l: SpotLight3D
var headlight_beam_r: SpotLight3D
var wheels: Array[MeshInstance3D] = []
var current_built_model: String = ""
var world_bound: float = 235.0

func _ready() -> void:
	_rebuild_model(GameState.car_model_id)
	position = GameState.car_position
	yaw = GameState.car_yaw
	rotation.y = yaw
	visible = GameState.has_any_car()
	GameState.car_summon_requested.connect(teleport_to)
	GameState.car_ownership_changed.connect(func(owns: bool, model_id: String):
		visible = owns
		if model_id != current_built_model:
			_rebuild_model(model_id)
		refresh_appearance()
	)
	GameState.car_appearance_changed.connect(func():
		if GameState.car_model_id != current_built_model:
			_rebuild_model(GameState.car_model_id)
		refresh_appearance()
	)
	GameState.game_started_changed.connect(func(_s):
		position = GameState.car_position
		yaw = GameState.car_yaw
		rotation.y = yaw
		vel = Vector3.ZERO
		visible = GameState.has_any_car()
		if GameState.car_model_id != current_built_model:
			_rebuild_model(GameState.car_model_id)
		refresh_appearance()
	)

func _clear_children() -> void:
	for c in get_children():
		c.queue_free()
	wheels.clear()
	body_node = null
	neon_mesh = null
	flame_mesh = null
	headlight_beam_l = null
	headlight_beam_r = null

func _rebuild_model(model_id: String) -> void:
	_clear_children()
	current_built_model = model_id
	body_node = Node3D.new()
	add_child(body_node)

	var is_suv: bool = (model_id == "gclass")
	var is_sport: bool = (model_id == "sport")
	var is_camry: bool = (model_id == "camry")

	body_mat = StandardMaterial3D.new()
	body_mat.albedo_color = GameState.get_current_car_color()
	body_mat.metallic = 0.80 if not is_suv else 0.68
	body_mat.roughness = 0.16 if is_sport else 0.22
	body_mat.clearcoat_enabled = true
	body_mat.clearcoat = 0.92

	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = Color(0.07, 0.08, 0.11)
	trim_mat.roughness = 0.48; trim_mat.metallic = 0.32

	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.05, 0.09, 0.15)
	glass_mat.metallic = 0.96; glass_mat.roughness = 0.06

	var rim_mat := StandardMaterial3D.new()
	rim_mat.albedo_color = Color(0.86, 0.89, 0.94)
	rim_mat.metallic = 0.92; rim_mat.roughness = 0.16

	var w_width: float = 2.34 if is_suv else (2.30 if is_sport else (2.22 if is_camry else 2.08))
	var w_len: float = 4.95 if (is_camry or is_sport) else (4.75 if is_suv else 4.55)
	var hull_h: float = 0.86 if is_suv else (0.56 if is_sport else 0.64)
	var hull_y: float = 0.88 if is_suv else 0.68

	# Lower shell
	_part(Vector3(w_width, hull_h, w_len), Vector3(0, hull_y, 0), body_mat, true)
	# Hood
	var hood := _part(Vector3(w_width - 0.18, 0.22, 1.55), Vector3(0, hull_y + hull_h * 0.52, w_len * 0.30), body_mat)
	hood.rotation.x = 0.04 if is_suv else 0.12
	# Cabin / greenhouse
	var cab_h: float = 0.92 if is_suv else (0.50 if is_sport else 0.58)
	var cab_len: float = 2.75 if is_suv else (1.98 if is_sport else 2.24)
	var cab_z: float = -0.52 if is_suv else -0.22
	var cab_y: float = hull_y + hull_h * 0.5 + cab_h * 0.48
	_part(Vector3(w_width - 0.32, cab_h, cab_len), Vector3(0, cab_y, cab_z), body_mat, true)

	# Windshield & Rear window
	var wf_angle: float = -0.18 if is_suv else -0.68
	var wf := _part(Vector3(w_width - 0.42, cab_h + 0.06, 0.12), Vector3(0, cab_y - 0.06, cab_z + cab_len * 0.52), glass_mat)
	wf.rotation.x = wf_angle
	var wr := _part(Vector3(w_width - 0.44, cab_h + 0.04, 0.12), Vector3(0, cab_y - 0.06, cab_z - cab_len * 0.52), glass_mat)
	wr.rotation.x = -wf_angle
	# Side windows
	_part(Vector3(w_width - 0.28, cab_h * 0.68, cab_len * 0.80), Vector3(0, cab_y + 0.02, cab_z), glass_mat)

	# Bumpers / diffuser / grille
	_part(Vector3(w_width + 0.06, 0.18, 0.32), Vector3(0, 0.38 if not is_suv else 0.48, w_len * 0.5 - 0.04), trim_mat)
	_part(Vector3(w_width * 0.62, 0.30, 0.12), Vector3(0, hull_y - 0.04, w_len * 0.5 + 0.02), trim_mat)
	_part(Vector3(w_width + 0.04, 0.22, 0.30), Vector3(0, 0.38 if not is_suv else 0.48, -w_len * 0.5 + 0.04), trim_mat)

	# Side mirrors
	for sx in [-(w_width * 0.52), w_width * 0.52]:
		_part(Vector3(0.24, 0.14, 0.18), Vector3(sx, hull_y + 0.46, 0.65), body_mat)

	# Spoiler for sport & Camry TRD feel
	if is_sport or is_camry:
		_part(Vector3(w_width - 0.18, 0.07, 0.42), Vector3(0, hull_y + 0.72 if is_sport else hull_y + 0.52, -w_len * 0.46), trim_mat)
		for sx in [-0.68, 0.68]:
			_part(Vector3(0.09, 0.26 if is_sport else 0.14, 0.18), Vector3(sx, hull_y + 0.56 if is_sport else hull_y + 0.44, -w_len * 0.46), trim_mat)
	if is_suv:
		# Spare tire on rear door (classic G-Class silhouette!)
		var spare := MeshInstance3D.new()
		var spm := CylinderMesh.new()
		spm.top_radius = 0.42; spm.bottom_radius = 0.42; spm.height = 0.26
		spare.mesh = spm; spare.material_override = trim_mat
		spare.rotation.x = PI * 0.5
		spare.position = Vector3(0, 1.15, -w_len * 0.5 - 0.14)
		body_node.add_child(spare)

	# Kazakhstan license plate (white + cyan KZ strip)
	var plate_mat := StandardMaterial3D.new()
	plate_mat.albedo_color = Color(0.95, 0.96, 0.98)
	var kz_strip := StandardMaterial3D.new()
	kz_strip.albedo_color = Color(0.0, 0.68, 0.84)
	for pz in [-w_len * 0.5 - 0.04, w_len * 0.5 + 0.04]:
		_part(Vector3(0.58, 0.16, 0.05), Vector3(0, 0.52, pz), plate_mat)
		_part(Vector3(0.10, 0.16, 0.06), Vector3(-0.24, 0.52, pz), kz_strip)

	# Headlights
	var hl_mat := StandardMaterial3D.new()
	hl_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hl_mat.albedo_color = Color(1.0, 0.97, 0.82) * 2.0
	for sx in [-(w_width * 0.34), w_width * 0.34]:
		_part(Vector3(0.46, 0.18 if not is_suv else 0.24, 0.10), Vector3(sx, hull_y + 0.10, w_len * 0.5 + 0.02), hl_mat)

	# Real headlight beams (enabled at dusk/night)
	headlight_beam_l = SpotLight3D.new()
	headlight_beam_l.position = Vector3(-0.7, hull_y + 0.1, w_len * 0.5 + 0.2)
	headlight_beam_l.rotation_degrees = Vector3(-6, 180, 0)
	headlight_beam_l.spot_range = 32.0; headlight_beam_l.spot_angle = 36.0
	headlight_beam_l.light_color = Color(1.0, 0.95, 0.80); headlight_beam_l.light_energy = 3.2
	headlight_beam_l.visible = false
	body_node.add_child(headlight_beam_l)

	headlight_beam_r = headlight_beam_l.duplicate() as SpotLight3D
	headlight_beam_r.position.x = 0.7
	body_node.add_child(headlight_beam_r)

	# Taillights / dynamic brake bar
	brake_mat = StandardMaterial3D.new()
	brake_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	brake_mat.albedo_color = Color(0.84, 0.08, 0.10) * 1.4
	_part(Vector3(w_width - 0.30, 0.14, 0.10), Vector3(0, hull_y + 0.14, -w_len * 0.5 - 0.02), brake_mat)

	# Exhaust pipes
	for sx in [-0.56, 0.56]:
		var ex := MeshInstance3D.new()
		var ec := CylinderMesh.new()
		ec.top_radius = 0.08; ec.bottom_radius = 0.08; ec.height = 0.26
		ex.mesh = ec; ex.material_override = rim_mat
		ex.rotation.x = PI * 0.5
		ex.position = Vector3(sx, 0.36, -w_len * 0.5 - 0.08)
		body_node.add_child(ex)

	# Customizable Neon Underglow
	neon_mat = StandardMaterial3D.new()
	neon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	neon_mat.albedo_color = GameState.get_current_neon_color() * 2.1
	neon_mesh = _part(Vector3(w_width + 0.28, 0.05, w_len + 0.12), Vector3(0, 0.14, 0), neon_mat)
	neon_mesh.visible = GameState.has_neon

	# Nitro Flame
	flame_mesh = MeshInstance3D.new()
	var fm := SphereMesh.new()
	fm.radius = 0.36; fm.height = 1.4
	flame_mesh.mesh = fm
	var fmat := StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.albedo_color = Color(0.16, 0.88, 1.0) * 2.5
	flame_mesh.material_override = fmat
	flame_mesh.rotation.x = PI * 0.5
	flame_mesh.position = Vector3(0, 0.42, -w_len * 0.5 - 0.72)
	flame_mesh.visible = false
	body_node.add_child(flame_mesh)

	# Sculpted wheels + alloy rims
	var tire_mat := StandardMaterial3D.new()
	tire_mat.albedo_color = Color(0.07, 0.07, 0.09); tire_mat.roughness = 0.88
	var w_rad: float = 0.49 if is_suv else 0.42
	var wx: float = w_width * 0.48
	var wz: float = w_len * 0.30
	var offsets: Array[Vector3] = [Vector3(-wx, w_rad, wz), Vector3(wx, w_rad, wz), Vector3(-wx, w_rad, -wz), Vector3(wx, w_rad, -wz)]
	for off in offsets:
		var w_pivot := Node3D.new()
		w_pivot.position = off
		add_child(w_pivot)
		var w := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = w_rad; cyl.bottom_radius = w_rad; cyl.height = 0.34; cyl.radial_segments = 18
		w.mesh = cyl; w.material_override = tire_mat; w.rotation.z = PI * 0.5
		w_pivot.add_child(w)

		var rim := MeshInstance3D.new()
		var rc := CylinderMesh.new()
		rc.top_radius = w_rad * 0.62; rc.bottom_radius = w_rad * 0.62; rc.height = 0.37; rc.radial_segments = 12
		rim.mesh = rc; rim.material_override = rim_mat; rim.rotation.z = PI * 0.5
		w_pivot.add_child(rim)
		wheels.append(w)

func _part(sz: Vector3, pos: Vector3, mat: Material, shadow: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm; mi.material_override = mat; mi.position = pos
	if shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	body_node.add_child(mi)
	return mi

func refresh_appearance() -> void:
	if body_mat != null:
		body_mat.albedo_color = GameState.get_current_car_color()
	if neon_mesh != null:
		neon_mesh.visible = GameState.has_neon
	if neon_mat != null:
		neon_mat.albedo_color = GameState.get_current_neon_color() * 2.1

func teleport_to(pos: Vector3) -> void:
	visible = GameState.has_any_car()
	position = Vector3(pos.x, 0.0, pos.z)
	vel = Vector3.ZERO
	GameState.car_position = position

func _physics_process(delta: float) -> void:
	visible = GameState.has_any_car()
	if not visible:
		return
	var night_on: bool = GameState.is_night_time() and int(GameState.settings.get("graphics_quality", 2)) >= 1
	if headlight_beam_l != null:
		headlight_beam_l.visible = night_on and GameState.in_vehicle
		headlight_beam_r.visible = night_on and GameState.in_vehicle
	if neon_mesh != null:
		neon_mesh.visible = GameState.has_neon
	if not GameState.game_started or GameState.paused:
		return
	if not GameState.in_vehicle:
		vel *= max(0.0, 1.0 - 4.5 * delta)
		position += vel * delta
		GameState.car_position = position
		GameState.car_yaw = yaw
		GameState.car_speed_kmh = vel.length() * 3.6
		if flame_mesh != null:
			flame_mesh.visible = false
		return

	var spec: Dictionary = GameState.get_active_car_spec()
	var spd_bonus: float = float(spec["speed_bonus"])
	var acc_bonus: float = float(spec["accel_bonus"])

	var gas: bool = GameState.input_gas or Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)
	var brake: bool = GameState.input_brake or Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)
	var left: bool = GameState.input_left or Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)
	var right: bool = GameState.input_right or Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)
	var drift: bool = GameState.input_drift or Input.is_key_pressed(KEY_SPACE)
	var nitro: bool = GameState.input_nitro or Input.is_key_pressed(KEY_SHIFT)

	var max_speed: float = 28.0 + spd_bonus + GameState.engine_level * 7.5
	var accel: float = 22.0 + acc_bonus + GameState.engine_level * 5.0

	var forward := Vector3(sin(yaw), 0.0, cos(yaw))
	var right_v := Vector3(cos(yaw), 0.0, -sin(yaw))

	if gas:
		vel += forward * accel * delta
	if brake:
		vel -= forward * accel * 0.85 * delta
	if brake_mat != null:
		brake_mat.albedo_color = Color(1.0, 0.10, 0.10) * (2.8 if brake else 1.2)

	var nitro_on: bool = nitro and (GameState.god_mode or GameState.nitro > 0.5) and (gas or vel.length() > 3.5)
	if nitro_on:
		vel += forward * 28.0 * delta
		if not GameState.god_mode:
			GameState.nitro = max(0.0, GameState.nitro - 24.0 * delta)
	else:
		GameState.nitro = min(100.0, GameState.nitro + 10.0 * delta)

	if flame_mesh != null:
		flame_mesh.visible = nitro_on
		if nitro_on:
			flame_mesh.scale = Vector3(1.0, 0.85 + randf() * 0.65, 1.0)

	var fwd_speed: float = vel.dot(forward)
	var lat_speed: float = vel.dot(right_v)
	var steer_in: float = (1.0 if left else 0.0) - (1.0 if right else 0.0)
	var speed_factor: float = min(abs(fwd_speed) / 6.5, 1.0)
	var dir_sign: float = 1.0 if fwd_speed >= -0.5 else -1.0
	var turn_rate: float = 3.25 if drift else 2.35
	yaw += steer_in * turn_rate * speed_factor * dir_sign * delta

	var grip: float = 1.85 if drift else 7.8
	lat_speed *= max(0.0, 1.0 - grip * delta)
	var drag: float = 0.45 if (gas or brake) else 1.85
	fwd_speed *= max(0.0, 1.0 - drag * delta)
	var cap: float = max_speed + (15.0 if nitro_on else 0.0)
	fwd_speed = clamp(fwd_speed, -16.0, cap)

	var n_fwd := Vector3(sin(yaw), 0.0, cos(yaw))
	var n_right := Vector3(cos(yaw), 0.0, -sin(yaw))
	vel = n_fwd * fwd_speed + n_right * lat_speed

	position.x = clamp(position.x + vel.x * delta, -world_bound, world_bound)
	position.z = clamp(position.z + vel.z * delta, -world_bound, world_bound)
	position.y = 0.0

	for b in GameState.building_colliders:
		var dx: float = position.x - float(b["x"])
		var dz: float = position.z - float(b["z"])
		var ox: float = (float(b["hx"]) + 2.0) - abs(dx)
		var oz: float = (float(b["hz"]) + 2.0) - abs(dz)
		if ox > 0.0 and oz > 0.0:
			if ox < oz:
				position.x += ox if dx > 0.0 else -ox
				vel.x *= -0.35
			else:
				position.z += oz if dz > 0.0 else -oz
				vel.z *= -0.35
			if vel.length() > 11.0 and not GameState.god_mode:
				GameState.car_health = max(20.0, GameState.car_health - 4.0)

	rotation.y = yaw

	var target_roll: float = clamp(-lat_speed * 0.014 - steer_in * speed_factor * 0.04, -0.10, 0.10)
	var target_pitch: float = clamp(((1.0 if brake else 0.0) - (1.0 if gas else 0.0)) * 0.048, -0.06, 0.06)
	body_roll = lerp(body_roll, target_roll, min(1.0, 8.0 * delta))
	body_pitch = lerp(body_pitch, target_pitch, min(1.0, 8.0 * delta))
	body_node.rotation.z = body_roll
	body_node.rotation.x = body_pitch

	steer_visual = lerp(steer_visual, steer_in * 0.42, min(1.0, 10.0 * delta))
	for i in range(wheels.size()):
		if i < 2:
			wheels[i].get_parent().rotation.y = steer_visual
		wheels[i].rotation.x += fwd_speed * delta * 2.4

	var speed_ms: float = vel.length()
	GameState.car_position = position
	GameState.car_yaw = yaw
	GameState.car_speed_kmh = speed_ms * 3.6
	GameState.player_position = position
	GameState.car_drifting = drift and abs(lat_speed) > 3.0 and speed_ms > 8.5
	if GameState.car_drifting and randf() < delta * 3.8:
		GameState.total_drift_earned += 200
		GameState.add_money(200)
