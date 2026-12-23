extends Node3D

# Detailed sculpted sports sedan with touch camera orbit & enter/exit support.
var vel: Vector3 = Vector3.ZERO
var yaw: float = PI
var steer_visual: float = 0.0
var body_roll: float = 0.0
var body_pitch: float = 0.0

var body_node: Node3D
var body_mat: StandardMaterial3D
var neon_mesh: MeshInstance3D
var flame_mesh: MeshInstance3D
var brake_mat: StandardMaterial3D
var wheels: Array[MeshInstance3D] = []
var world_bound: float = 235.0

func _ready() -> void:
	_build_sculpted_car()
	position = GameState.car_position
	yaw = GameState.car_yaw
	rotation.y = yaw
	GameState.car_summon_requested.connect(teleport_to)
	GameState.game_started_changed.connect(func(_s):
		position = GameState.car_position
		yaw = GameState.car_yaw
		rotation.y = yaw
		vel = Vector3.ZERO
		refresh_appearance()
	)

func _build_sculpted_car() -> void:
	body_node = Node3D.new()
	add_child(body_node)

	body_mat = StandardMaterial3D.new()
	body_mat.albedo_color = GameState.get_current_car_color()
	body_mat.metallic = 0.78
	body_mat.roughness = 0.18
	body_mat.clearcoat_enabled = true
	body_mat.clearcoat = 0.9

	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = Color(0.08, 0.09, 0.12)
	trim_mat.roughness = 0.48
	trim_mat.metallic = 0.35

	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.06, 0.10, 0.16)
	glass_mat.metallic = 0.95
	glass_mat.roughness = 0.06

	var rim_mat := StandardMaterial3D.new()
	rim_mat.albedo_color = Color(0.84, 0.87, 0.92)
	rim_mat.metallic = 0.9
	rim_mat.roughness = 0.18

	# Lower body shell
	_part(Vector3(2.26, 0.62, 4.85), Vector3(0, 0.68, 0), body_mat, true)
	# Sculpted hood slope
	var hood := _part(Vector3(2.04, 0.24, 1.55), Vector3(0, 1.00, 1.48), body_mat)
	hood.rotation.x = 0.10
	# Trunk deck
	_part(Vector3(2.06, 0.22, 1.15), Vector3(0, 1.04, -1.78), body_mat)
	# Roof cabin
	_part(Vector3(1.82, 0.56, 2.15), Vector3(0, 1.46, -0.22), body_mat, true)
	# Sloped Windshield
	var wind_f := _part(Vector3(1.74, 0.58, 0.12), Vector3(0, 1.32, 0.84), glass_mat)
	wind_f.rotation.x = -0.68
	# Sloped Rear glass
	var wind_r := _part(Vector3(1.72, 0.58, 0.12), Vector3(0, 1.32, -1.26), glass_mat)
	wind_r.rotation.x = 0.68
	# Side glass strip
	_part(Vector3(1.85, 0.42, 1.72), Vector3(0, 1.44, -0.22), glass_mat)
	# Front splitter + grille + rear diffuser
	_part(Vector3(2.30, 0.18, 0.35), Vector3(0, 0.38, 2.38), trim_mat)
	_part(Vector3(1.42, 0.30, 0.12), Vector3(0, 0.62, 2.42), trim_mat)
	_part(Vector3(2.28, 0.22, 0.32), Vector3(0, 0.38, -2.36), trim_mat)
	# Mirrors
	for sx in [-1.14, 1.14]:
		_part(Vector3(0.24, 0.14, 0.20), Vector3(sx, 1.12, 0.65), body_mat)
	# Wing spoiler
	_part(Vector3(2.08, 0.08, 0.42), Vector3(0, 1.42, -2.20), trim_mat)
	for sx in [-0.72, 0.72]:
		_part(Vector3(0.10, 0.30, 0.20), Vector3(sx, 1.24, -2.18), trim_mat)
	# Kazakhstan style white plate
	var plate_mat := StandardMaterial3D.new()
	plate_mat.albedo_color = Color(0.95, 0.96, 0.98)
	_part(Vector3(0.58, 0.16, 0.06), Vector3(0, 0.52, -2.44), plate_mat)
	_part(Vector3(0.58, 0.16, 0.06), Vector3(0, 0.52, 2.44), plate_mat)

	# Headlights
	var hl_mat := StandardMaterial3D.new()
	hl_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hl_mat.albedo_color = Color(1.0, 0.97, 0.80) * 1.9
	for sx in [-0.76, 0.76]:
		_part(Vector3(0.46, 0.18, 0.10), Vector3(sx, 0.80, 2.43), hl_mat)

	# Dynamic Taillights / Brake lights
	brake_mat = StandardMaterial3D.new()
	brake_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	brake_mat.albedo_color = Color(0.82, 0.08, 0.10) * 1.4
	_part(Vector3(1.94, 0.14, 0.10), Vector3(0, 0.84, -2.43), brake_mat)

	# Exhaust pipes
	for sx in [-0.56, 0.56]:
		var ex := MeshInstance3D.new()
		var ec := CylinderMesh.new()
		ec.top_radius = 0.09
		ec.bottom_radius = 0.09
		ec.height = 0.24
		ex.mesh = ec
		ex.material_override = rim_mat
		ex.rotation.x = PI * 0.5
		ex.position = Vector3(sx, 0.36, -2.46)
		body_node.add_child(ex)

	# Neon underglow
	var nmat := StandardMaterial3D.new()
	nmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	nmat.albedo_color = Color(0.08, 0.92, 1.0) * 2.0
	neon_mesh = _part(Vector3(2.55, 0.05, 4.95), Vector3(0, 0.14, 0), nmat)
	neon_mesh.visible = GameState.has_neon

	# Nitro flame
	flame_mesh = MeshInstance3D.new()
	var fm := SphereMesh.new()
	fm.radius = 0.38
	fm.height = 1.5
	flame_mesh.mesh = fm
	var fmat := StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.albedo_color = Color(0.16, 0.88, 1.0) * 2.4
	flame_mesh.material_override = fmat
	flame_mesh.rotation.x = PI * 0.5
	flame_mesh.position = Vector3(0, 0.42, -3.1)
	flame_mesh.visible = false
	body_node.add_child(flame_mesh)

	# Detailed wheels + alloy rims
	var tire_mat := StandardMaterial3D.new()
	tire_mat.albedo_color = Color(0.08, 0.08, 0.10)
	tire_mat.roughness = 0.9
	var offsets := [Vector3(-1.12, 0.42, 1.48), Vector3(1.12, 0.42, 1.48), Vector3(-1.12, 0.42, -1.48), Vector3(1.12, 0.42, -1.48)]
	for off in offsets:
		var w_pivot := Node3D.new()
		w_pivot.position = off
		add_child(w_pivot)
		var w := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.42
		cyl.bottom_radius = 0.42
		cyl.height = 0.34
		w.mesh = cyl
		w.material_override = tire_mat
		w.rotation.z = PI * 0.5
		w_pivot.add_child(w)

		var rim := MeshInstance3D.new()
		var rc := CylinderMesh.new()
		rc.top_radius = 0.25
		rc.bottom_radius = 0.25
		rc.height = 0.36
		rim.mesh = rc
		rim.material_override = rim_mat
		rim.rotation.z = PI * 0.5
		w_pivot.add_child(rim)
		wheels.append(w)

func _part(sz: Vector3, pos: Vector3, mat: Material, shadow: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	if shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	body_node.add_child(mi)
	return mi

func refresh_appearance() -> void:
	body_mat.albedo_color = GameState.get_current_car_color()
	neon_mesh.visible = GameState.has_neon

func teleport_to(pos: Vector3) -> void:
	position = Vector3(pos.x, 0.0, pos.z)
	vel = Vector3.ZERO
	GameState.car_position = position

func _physics_process(delta: float) -> void:
	if neon_mesh != null:
		neon_mesh.visible = GameState.has_neon
	if not GameState.game_started or GameState.paused:
		return
	if not GameState.in_vehicle:
		# Friction stop when parked
		vel *= max(0.0, 1.0 - 4.0 * delta)
		position += vel * delta
		GameState.car_position = position
		GameState.car_yaw = yaw
		GameState.car_speed_kmh = vel.length() * 3.6
		flame_mesh.visible = false
		return

	var gas: bool = GameState.input_gas or Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)
	var brake: bool = GameState.input_brake or Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)
	var left: bool = GameState.input_left or Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)
	var right: bool = GameState.input_right or Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)
	var drift: bool = GameState.input_drift or Input.is_key_pressed(KEY_SPACE)
	var nitro: bool = GameState.input_nitro or Input.is_key_pressed(KEY_SHIFT)

	var max_speed: float = 30.0 + GameState.engine_level * 8.5
	var accel: float = 24.0 + GameState.engine_level * 5.5

	var forward := Vector3(sin(yaw), 0.0, cos(yaw))
	var right_v := Vector3(cos(yaw), 0.0, -sin(yaw))

	if gas:
		vel += forward * accel * delta
	if brake:
		vel -= forward * accel * 0.85 * delta
	brake_mat.albedo_color = Color(1.0, 0.10, 0.10) * (2.8 if brake else 1.2)

	var nitro_on: bool = nitro and (GameState.god_mode or GameState.nitro > 0.5) and (gas or vel.length() > 4.0)
	if nitro_on:
		vel += forward * 28.0 * delta
		if not GameState.god_mode:
			GameState.nitro = max(0.0, GameState.nitro - 25.0 * delta)
	else:
		GameState.nitro = min(100.0, GameState.nitro + 10.0 * delta)

	flame_mesh.visible = nitro_on
	if nitro_on:
		flame_mesh.scale = Vector3(1.0, 0.85 + randf() * 0.65, 1.0)

	var fwd_speed: float = vel.dot(forward)
	var lat_speed: float = vel.dot(right_v)
	var steer_in: float = (1.0 if left else 0.0) - (1.0 if right else 0.0)
	var speed_factor: float = min(abs(fwd_speed) / 7.0, 1.0)
	var dir_sign: float = 1.0 if fwd_speed >= -0.5 else -1.0
	var turn_rate: float = 3.25 if drift else 2.35
	yaw += steer_in * turn_rate * speed_factor * dir_sign * delta

	var grip: float = 1.85 if drift else 7.8
	lat_speed *= max(0.0, 1.0 - grip * delta)
	var drag: float = 0.48 if (gas or brake) else 1.9
	fwd_speed *= max(0.0, 1.0 - drag * delta)
	var cap: float = max_speed + (14.0 if nitro_on else 0.0)
	fwd_speed = clamp(fwd_speed, -16.0, cap)

	var n_fwd := Vector3(sin(yaw), 0.0, cos(yaw))
	var n_right := Vector3(cos(yaw), 0.0, -sin(yaw))
	vel = n_fwd * fwd_speed + n_right * lat_speed

	position.x = clamp(position.x + vel.x * delta, -world_bound, world_bound)
	position.z = clamp(position.z + vel.z * delta, -world_bound, world_bound)
	position.y = 0.0

	# Building collisions
	for b in GameState.building_colliders:
		var dx: float = position.x - b["x"]
		var dz: float = position.z - b["z"]
		var ox: float = (b["hx"] + 2.0) - abs(dx)
		var oz: float = (b["hz"] + 2.0) - abs(dz)
		if ox > 0.0 and oz > 0.0:
			if ox < oz:
				position.x += ox if dx > 0.0 else -ox
				vel.x *= -0.35
			else:
				position.z += oz if dz > 0.0 else -oz
				vel.z *= -0.35
			if vel.length() > 12.0:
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
	GameState.car_drifting = drift and abs(lat_speed) > 3.2 and speed_ms > 9.0
	if GameState.car_drifting and randf() < delta * 3.5:
		GameState.add_money(150)

	if GameState.mission_index == 0 and position.distance_to(Vector3.ZERO) < 28.0:
		GameState.add_money(10000)
		GameState.advance_mission()
