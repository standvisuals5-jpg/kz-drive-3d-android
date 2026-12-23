extends Node3D

# Stylized 3D protagonist walking on foot around Kazakhstan landmarks.
var body_root: Node3D
var leg_l: MeshInstance3D
var leg_r: MeshInstance3D
var arm_l: MeshInstance3D
var arm_r: MeshInstance3D
var walk_phase: float = 0.0
var vy: float = 0.0
var grounded: bool = true
var world_bound: float = 232.0

func _ready() -> void:
	_build_character_mesh()
	position = GameState.player_position
	rotation.y = GameState.player_yaw
	visible = not GameState.in_vehicle
	GameState.game_started_changed.connect(func(_s):
		position = GameState.player_position
		rotation.y = GameState.player_yaw
		visible = not GameState.in_vehicle
	)

func _build_character_mesh() -> void:
	body_root = Node3D.new()
	add_child(body_root)

	var jacket_mat := StandardMaterial3D.new()
	jacket_mat.albedo_color = Color(0.10, 0.14, 0.22) # Sleek dark bomber jacket
	jacket_mat.roughness = 0.65

	var accent_mat := StandardMaterial3D.new()
	accent_mat.albedo_color = Color(0.95, 0.72, 0.16) # KZ gold trim

	var pants_mat := StandardMaterial3D.new()
	pants_mat.albedo_color = Color(0.16, 0.20, 0.28)

	var skin_mat := StandardMaterial3D.new()
	skin_mat.albedo_color = Color(0.90, 0.74, 0.60)

	var shoe_mat := StandardMaterial3D.new()
	shoe_mat.albedo_color = Color(0.92, 0.94, 0.96)

	# Torso
	var torso := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(0.56, 0.78, 0.34)
	torso.mesh = tm
	torso.material_override = jacket_mat
	torso.position = Vector3(0, 1.18, 0)
	torso.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	body_root.add_child(torso)

	# Stripe accent
	var stripe := MeshInstance3D.new()
	var stm := BoxMesh.new()
	stm.size = Vector3(0.58, 0.10, 0.36)
	stripe.mesh = stm
	stripe.material_override = accent_mat
	stripe.position = Vector3(0, 1.02, 0)
	body_root.add_child(stripe)

	# Head
	var head := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.22
	hm.height = 0.44
	head.mesh = hm
	head.material_override = skin_mat
	head.position = Vector3(0, 1.82, 0)
	body_root.add_child(head)

	# Hair / cap
	var hair := MeshInstance3D.new()
	var hrm := BoxMesh.new()
	hrm.size = Vector3(0.40, 0.16, 0.42)
	hair.mesh = hrm
	hair.material_override = jacket_mat
	hair.position = Vector3(0, 1.98, -0.02)
	body_root.add_child(hair)

	# Arms
	var am := BoxMesh.new()
	am.size = Vector3(0.18, 0.64, 0.18)
	arm_l = MeshInstance3D.new()
	arm_l.mesh = am
	arm_l.material_override = jacket_mat
	arm_l.position = Vector3(-0.38, 1.22, 0)
	body_root.add_child(arm_l)

	arm_r = MeshInstance3D.new()
	arm_r.mesh = am
	arm_r.material_override = jacket_mat
	arm_r.position = Vector3(0.38, 1.22, 0)
	body_root.add_child(arm_r)

	# Legs
	var lm := BoxMesh.new()
	lm.size = Vector3(0.22, 0.72, 0.22)
	leg_l = MeshInstance3D.new()
	leg_l.mesh = lm
	leg_l.material_override = pants_mat
	leg_l.position = Vector3(-0.14, 0.44, 0)
	body_root.add_child(leg_l)

	leg_r = MeshInstance3D.new()
	leg_r.mesh = lm
	leg_r.material_override = pants_mat
	leg_r.position = Vector3(0.14, 0.44, 0)
	body_root.add_child(leg_r)

	# Sneakers
	var shm := BoxMesh.new()
	shm.size = Vector3(0.23, 0.14, 0.34)
	for lx in [-0.14, 0.14]:
		var sh := MeshInstance3D.new()
		sh.mesh = shm
		sh.material_override = shoe_mat
		sh.position = Vector3(lx, 0.08, 0.04)
		body_root.add_child(sh)

func _physics_process(delta: float) -> void:
	visible = not GameState.in_vehicle
	if not GameState.game_started or GameState.paused or GameState.in_vehicle:
		return

	# Build movement input relative to camera yaw
	var move_2d: Vector2 = GameState.move_joy
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): move_2d.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): move_2d.y += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): move_2d.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): move_2d.x += 1.0
	if move_2d.length() > 1.0:
		move_2d = move_2d.normalized()

	var cam_basis_yaw: float = GameState.cam_yaw_offset
	var fwd := Vector3(sin(cam_basis_yaw), 0.0, cos(cam_basis_yaw))
	var right_v := Vector3(-cos(cam_basis_yaw), 0.0, sin(cam_basis_yaw))
	var wish := fwd * (-move_2d.y) + right_v * move_2d.x

	var sprint: bool = GameState.input_sprint or Input.is_key_pressed(KEY_SHIFT)
	var move_speed: float = 11.5 if sprint else 6.8

	if wish.length() > 0.08:
		var dir := wish.normalized()
		position.x = clamp(position.x + dir.x * move_speed * delta, -world_bound, world_bound)
		position.z = clamp(position.z + dir.z * move_speed * delta, -world_bound, world_bound)
		var target_yaw: float = atan2(dir.x, dir.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, min(1.0, 11.0 * delta))

		walk_phase += delta * (13.0 if sprint else 8.5)
		var swing: float = sin(walk_phase) * 0.55
		leg_l.rotation.x = swing
		leg_r.rotation.x = -swing
		arm_l.rotation.x = -swing * 0.8
		arm_r.rotation.x = swing * 0.8
		body_root.position.y = abs(sin(walk_phase * 2.0)) * 0.05
	else:
		leg_l.rotation.x = lerp(leg_l.rotation.x, 0.0, 10.0 * delta)
		leg_r.rotation.x = lerp(leg_r.rotation.x, 0.0, 10.0 * delta)
		arm_l.rotation.x = lerp(arm_l.rotation.x, 0.0, 10.0 * delta)
		arm_r.rotation.x = lerp(arm_r.rotation.x, 0.0, 10.0 * delta)
		body_root.position.y = lerp(body_root.position.y, 0.0, 10.0 * delta)

	# Jump physics
	if (GameState.input_jump or Input.is_key_pressed(KEY_SPACE)) and grounded:
		vy = 7.8
		grounded = false
		GameState.input_jump = false
	if not grounded:
		vy -= 21.0 * delta
		position.y += vy * delta
		if position.y <= 0.0:
			position.y = 0.0
			vy = 0.0
			grounded = true

	# Building collisions
	for b in GameState.building_colliders:
		var dx: float = position.x - b["x"]
		var dz: float = position.z - b["z"]
		var ox: float = (b["hx"] + 0.65) - abs(dx)
		var oz: float = (b["hz"] + 0.65) - abs(dz)
		if ox > 0.0 and oz > 0.0:
			if ox < oz:
				position.x += ox if dx > 0.0 else -ox
			else:
				position.z += oz if dz > 0.0 else -oz

	GameState.player_position = position
	GameState.player_yaw = rotation.y
