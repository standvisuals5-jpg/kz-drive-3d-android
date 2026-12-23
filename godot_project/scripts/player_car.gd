extends Node3D

var vel: Vector3 = Vector3.ZERO
var yaw: float = PI
var steer_visual: float = 0.0
var body_roll: float = 0.0
var body_pitch: float = 0.0

var body_node: Node3D
var body_mesh: MeshInstance3D
var body_mat: StandardMaterial3D
var neon_mesh: MeshInstance3D
var flame_mesh: MeshInstance3D
var wheels: Array[MeshInstance3D] = []
var camera_3d: Camera3D
var cam_pos: Vector3 = Vector3(0.0, 9.0, 58.0)
var world_bound: float = 235.0

func _ready() -> void:
	_build_car_mesh()
	position = GameState.car_position
	rotation.y = yaw

	camera_3d = Camera3D.new()
	camera_3d.fov = 62.0
	camera_3d.far = 700.0
	get_parent().add_child.call_deferred(camera_3d)

func _build_car_mesh() -> void:
	body_node = Node3D.new()
	add_child(body_node)

	body_mat = StandardMaterial3D.new()
	body_mat.albedo_color = GameState.get_current_car_color()
	body_mat.metallic = 0.65
	body_mat.roughness = 0.24

	# Chassis
	body_mesh = MeshInstance3D.new()
	var chassis := BoxMesh.new()
	chassis.size = Vector3(2.25, 0.78, 4.7)
	body_mesh.mesh = chassis
	body_mesh.material_override = body_mat
	body_mesh.position = Vector3(0, 0.85, 0)
	body_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	body_node.add_child(body_mesh)

	# Cabin / tinted glass
	var cabin := MeshInstance3D.new()
	var cab_mesh := BoxMesh.new()
	cab_mesh.size = Vector3(1.85, 0.68, 2.5)
	cabin.mesh = cab_mesh
	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.08, 0.12, 0.2)
	glass_mat.metallic = 0.85
	glass_mat.roughness = 0.1
	cabin.material_override = glass_mat
	cabin.position = Vector3(0, 1.52, -0.25)
	body_node.add_child(cabin)

	# Sport Spoiler
	var spoiler := MeshInstance3D.new()
	var sp_mesh := BoxMesh.new()
	sp_mesh.size = Vector3(2.05, 0.12, 0.52)
	spoiler.mesh = sp_mesh
	spoiler.material_override = glass_mat
	spoiler.position = Vector3(0, 1.48, -2.05)
	body_node.add_child(spoiler)

	# Headlights
	var hl_mat := StandardMaterial3D.new()
	hl_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hl_mat.albedo_color = Color(1.0, 0.96, 0.75) * 1.4
	for sx in [-0.72, 0.72]:
		var hl := MeshInstance3D.new()
		var hm := BoxMesh.new()
		hm.size = Vector3(0.46, 0.24, 0.12)
		hl.mesh = hm
		hl.material_override = hl_mat
		hl.position = Vector3(sx, 0.9, 2.38)
		body_node.add_child(hl)

	# Taillights
	var tl_mat := StandardMaterial3D.new()
	tl_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tl_mat.albedo_color = Color(1.0, 0.12, 0.12) * 1.5
	for sx in [-0.72, 0.72]:
		var tl := MeshInstance3D.new()
		var tm := BoxMesh.new()
		tm.size = Vector3(0.52, 0.22, 0.12)
		tl.mesh = tm
		tl.material_override = tl_mat
		tl.position = Vector3(sx, 0.92, -2.38)
		body_node.add_child(tl)

	# Neon underglow (shown after tuning)
	neon_mesh = MeshInstance3D.new()
	var nm := BoxMesh.new()
	nm.size = Vector3(2.6, 0.06, 4.9)
	neon_mesh.mesh = nm
	var nmat := StandardMaterial3D.new()
	nmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	nmat.albedo_color = Color(0.08, 0.92, 1.0) * 1.8
	neon_mesh.material_override = nmat
	neon_mesh.position = Vector3(0, 0.16, 0)
	neon_mesh.visible = false
	body_node.add_child(neon_mesh)

	# Nitro Flame
	flame_mesh = MeshInstance3D.new()
	var fm := SphereMesh.new()
	fm.radius = 0.42
	fm.height = 1.6
	flame_mesh.mesh = fm
	var fmat := StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.albedo_color = Color(0.15, 0.85, 1.0) * 2.2
	flame_mesh.material_override = fmat
	flame_mesh.rotation.x = PI * 0.5
	flame_mesh.position = Vector3(0, 0.55, -3.0)
	flame_mesh.visible = false
	body_node.add_child(flame_mesh)

	# Wheels
	var wheel_mat := StandardMaterial3D.new()
	wheel_mat.albedo_color = Color(0.09, 0.09, 0.12)
	wheel_mat.roughness = 0.85
	var offsets := [Vector3(-1.14, 0.44, 1.42), Vector3(1.14, 0.44, 1.42), Vector3(-1.14, 0.44, -1.42), Vector3(1.14, 0.44, -1.42)]
	for off in offsets:
		var w := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.42
		cyl.bottom_radius = 0.42
		cyl.height = 0.36
		w.mesh = cyl
		w.material_override = wheel_mat
		w.rotation.z = PI * 0.5
		w.position = off
		add_child(w)
		wheels.append(w)

func refresh_appearance() -> void:
	body_mat.albedo_color = GameState.get_current_car_color()
	neon_mesh.visible = GameState.has_neon

func teleport_to(pos: Vector3) -> void:
	position = Vector3(pos.x, 0.0, pos.z)
	vel = Vector3.ZERO
	GameState.car_position = position

func _physics_process(delta: float) -> void:
	var gas: bool = GameState.input_gas or Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)
	var brake: bool = GameState.input_brake or Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)
	var left: bool = GameState.input_left or Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)
	var right: bool = GameState.input_right or Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)
	var drift: bool = GameState.input_drift or Input.is_key_pressed(KEY_SPACE)
	var nitro: bool = GameState.input_nitro or Input.is_key_pressed(KEY_SHIFT)

	var max_speed: float = 30.0 + GameState.engine_level * 9.0
	var accel: float = 24.0 + GameState.engine_level * 6.0

	var forward := Vector3(sin(yaw), 0.0, cos(yaw))
	var right_v := Vector3(cos(yaw), 0.0, -sin(yaw))

	if gas:
		vel += forward * accel * delta
	if brake:
		vel -= forward * accel * 0.85 * delta

	var nitro_on: bool = nitro and GameState.nitro > 0.5 and (gas or vel.length() > 4.0)
	if nitro_on:
		vel += forward * 28.0 * delta
		GameState.nitro = max(0.0, GameState.nitro - 26.0 * delta)
	else:
		GameState.nitro = min(100.0, GameState.nitro + 10.0 * delta)

	flame_mesh.visible = nitro_on
	if nitro_on:
		flame_mesh.scale = Vector3(1.0, 0.8 + randf() * 0.7, 1.0)

	var fwd_speed: float = vel.dot(forward)
	var lat_speed: float = vel.dot(right_v)
	var steer_in: float = (1.0 if left else 0.0) - (1.0 if right else 0.0)
	var speed_factor: float = min(abs(fwd_speed) / 8.0, 1.0)
	var dir_sign: float = 1.0 if fwd_speed >= -0.5 else -1.0
	var turn_rate: float = 3.2 if drift else 2.35
	yaw += steer_in * turn_rate * speed_factor * dir_sign * delta

	var grip: float = 1.8 if drift else 7.6
	lat_speed *= max(0.0, 1.0 - grip * delta)
	var drag: float = 0.52 if (gas or brake) else 1.9
	fwd_speed *= max(0.0, 1.0 - drag * delta)
	var cap: float = max_speed + (14.0 if nitro_on else 0.0)
	fwd_speed = clamp(fwd_speed, -16.0, cap)

	var n_fwd := Vector3(sin(yaw), 0.0, cos(yaw))
	var n_right := Vector3(cos(yaw), 0.0, -sin(yaw))
	vel = n_fwd * fwd_speed + n_right * lat_speed

	position.x = clamp(position.x + vel.x * delta, -world_bound, world_bound)
	position.z = clamp(position.z + vel.z * delta, -world_bound, world_bound)
	position.y = 0.0

	# Building AABB collisions
	var car_r: float = 2.0
	for b in GameState.building_colliders:
		var dx: float = position.x - b["x"]
		var dz: float = position.z - b["z"]
		var ox: float = (b["hx"] + car_r) - abs(dx)
		var oz: float = (b["hz"] + car_r) - abs(dz)
		if ox > 0.0 and oz > 0.0:
			if ox < oz:
				position.x += ox if dx > 0.0 else -ox
				vel.x *= -0.35
			else:
				position.z += oz if dz > 0.0 else -oz
				vel.z *= -0.35

	rotation.y = yaw

	# Suspension body roll/pitch + front wheel turn
	var target_roll: float = clamp(-lat_speed * 0.015 - steer_in * speed_factor * 0.045, -0.12, 0.12)
	var target_pitch: float = clamp(((1.0 if brake else 0.0) - (1.0 if gas else 0.0)) * 0.055, -0.07, 0.07)
	body_roll = lerp(body_roll, target_roll, min(1.0, 8.0 * delta))
	body_pitch = lerp(body_pitch, target_pitch, min(1.0, 8.0 * delta))
	body_node.rotation.z = body_roll
	body_node.rotation.x = body_pitch

	steer_visual = lerp(steer_visual, steer_in * 0.45, min(1.0, 10.0 * delta))
	for i in range(wheels.size()):
		if i < 2:
			wheels[i].rotation.y = steer_visual
		wheels[i].rotation.x += fwd_speed * delta * 2.2

	var speed_ms: float = vel.length()
	GameState.car_position = position
	GameState.car_yaw = yaw
	GameState.car_speed_kmh = speed_ms * 3.6
	GameState.car_drifting = drift and abs(lat_speed) > 3.2 and speed_ms > 9.0
	if GameState.car_drifting and randf() < delta * 3.5:
		GameState.add_money(150)

	# Story trigger: visit Baiterek
	if GameState.mission_index == 0 and position.distance_to(Vector3.ZERO) < 28.0:
		GameState.add_money(10000)
		GameState.advance_mission()

	# Smooth chase camera
	if camera_3d != null:
		var dist: float = 13.5 + speed_ms * 0.15
		var desired := Vector3(position.x - sin(yaw) * dist, 6.2 + speed_ms * 0.05, position.z - cos(yaw) * dist)
		cam_pos = cam_pos.lerp(desired, 1.0 - exp(-7.5 * delta))
		camera_3d.position = cam_pos
		camera_3d.look_at(position + Vector3(sin(yaw) * 4.0, 1.8, cos(yaw) * 4.0), Vector3.UP)
