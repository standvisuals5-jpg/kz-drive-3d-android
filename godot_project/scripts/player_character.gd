extends Node3D

# Stylized rounded 3D protagonist walking on foot around Kazakhstan.
var body_root: Node3D
var leg_l: Node3D
var leg_r: Node3D
var arm_l: Node3D
var arm_r: Node3D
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
	GameState.interior_changed.connect(func(_bid):
		position = GameState.player_position
		rotation.y = GameState.player_yaw
		vy = 0.0
		grounded = true
	)

func _build_character_mesh() -> void:
	body_root = Node3D.new()
	add_child(body_root)

	var jacket_mat := StandardMaterial3D.new()
	jacket_mat.albedo_color = Color(0.09, 0.13, 0.22)
	jacket_mat.roughness = 0.62

	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color(0.96, 0.76, 0.18)
	gold_mat.metallic = 0.45; gold_mat.roughness = 0.35

	var pants_mat := StandardMaterial3D.new()
	pants_mat.albedo_color = Color(0.14, 0.18, 0.26)
	pants_mat.roughness = 0.75

	var skin_mat := StandardMaterial3D.new()
	skin_mat.albedo_color = Color(0.90, 0.74, 0.60)
	skin_mat.roughness = 0.58

	var hair_mat := StandardMaterial3D.new()
	hair_mat.albedo_color = Color(0.08, 0.07, 0.07)

	var shoe_mat := StandardMaterial3D.new()
	shoe_mat.albedo_color = Color(0.94, 0.96, 0.98)
	shoe_mat.roughness = 0.42

	var glasses_mat := StandardMaterial3D.new()
	glasses_mat.albedo_color = Color(0.03, 0.04, 0.06)
	glasses_mat.metallic = 0.85; glasses_mat.roughness = 0.1

	# Soft ground contact shadow blob
	var sh_blob := MeshInstance3D.new()
	var sh_cyl := CylinderMesh.new()
	sh_cyl.top_radius = 0.46; sh_cyl.bottom_radius = 0.46; sh_cyl.height = 0.02
	sh_blob.mesh = sh_cyl
	var sh_mat := StandardMaterial3D.new()
	sh_mat.albedo_color = Color(0, 0, 0, 0.34)
	sh_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sh_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sh_blob.material_override = sh_mat
	sh_blob.position = Vector3(0, 0.02, 0)
	add_child(sh_blob)

	# Rounded bomber jacket torso
	var torso := MeshInstance3D.new()
	var tm := CapsuleMesh.new()
	tm.radius = 0.24; tm.height = 0.84
	torso.mesh = tm; torso.material_override = jacket_mat
	torso.position = Vector3(0, 1.18, 0)
	torso.scale = Vector3(1.16, 1.0, 0.76)
	torso.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	body_root.add_child(torso)

	# Gold Kazakh trim belt / stripe
	var stripe := MeshInstance3D.new()
	var stm := CylinderMesh.new()
	stm.top_radius = 0.27; stm.bottom_radius = 0.27; stm.height = 0.08
	stripe.mesh = stm; stripe.material_override = gold_mat
	stripe.scale = Vector3(1.06, 1.0, 0.72)
	stripe.position = Vector3(0, 0.90, 0)
	body_root.add_child(stripe)

	# Sleek backpack
	var pack := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.38, 0.48, 0.18)
	pack.mesh = pm; pack.material_override = pants_mat
	pack.position = Vector3(0, 1.24, -0.24)
	body_root.add_child(pack)

	# Neck + Head
	var head := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.22; hm.height = 0.45
	head.mesh = hm; head.material_override = skin_mat
	head.position = Vector3(0, 1.82, 0)
	body_root.add_child(head)

	# Stylized baseball cap / hair
	var cap := MeshInstance3D.new()
	var cm := SphereMesh.new()
	cm.radius = 0.23; cm.height = 0.28
	cap.mesh = cm; cap.material_override = hair_mat
	cap.position = Vector3(0, 1.92, -0.02)
	body_root.add_child(cap)
	var brim := MeshInstance3D.new()
	var brm := BoxMesh.new()
	brm.size = Vector3(0.32, 0.04, 0.20)
	brim.mesh = brm; brim.material_override = gold_mat
	brim.position = Vector3(0, 1.88, 0.22)
	body_root.add_child(brim)

	# Sunglasses
	var sg := MeshInstance3D.new()
	var sgm := BoxMesh.new()
	sgm.size = Vector3(0.30, 0.08, 0.06)
	sg.mesh = sgm; sg.material_override = glasses_mat
	sg.position = Vector3(0, 1.81, 0.19)
	body_root.add_child(sg)

	# Pivoted arms
	var am := CapsuleMesh.new()
	am.radius = 0.085; am.height = 0.62
	arm_l = Node3D.new()
	arm_l.position = Vector3(-0.34, 1.44, 0)
	var alm := MeshInstance3D.new(); alm.mesh = am; alm.material_override = jacket_mat; alm.position = Vector3(0, -0.24, 0)
	arm_l.add_child(alm)
	body_root.add_child(arm_l)

	arm_r = Node3D.new()
	arm_r.position = Vector3(0.34, 1.44, 0)
	var arm_m := MeshInstance3D.new(); arm_m.mesh = am; arm_m.material_override = jacket_mat; arm_m.position = Vector3(0, -0.24, 0)
	arm_r.add_child(arm_m)
	body_root.add_child(arm_r)

	# Pivoted legs + white sneakers
	var lm := CapsuleMesh.new()
	lm.radius = 0.10; lm.height = 0.72
	var shm := BoxMesh.new(); shm.size = Vector3(0.20, 0.12, 0.30)

	leg_l = Node3D.new()
	leg_l.position = Vector3(-0.14, 0.78, 0)
	var llm := MeshInstance3D.new(); llm.mesh = lm; llm.material_override = pants_mat; llm.position = Vector3(0, -0.34, 0)
	var shl := MeshInstance3D.new(); shl.mesh = shm; shl.material_override = shoe_mat; shl.position = Vector3(0, -0.70, 0.05)
	leg_l.add_child(llm); leg_l.add_child(shl)
	body_root.add_child(leg_l)

	leg_r = Node3D.new()
	leg_r.position = Vector3(0.14, 0.78, 0)
	var lrm := MeshInstance3D.new(); lrm.mesh = lm; lrm.material_override = pants_mat; lrm.position = Vector3(0, -0.34, 0)
	var shr := MeshInstance3D.new(); shr.mesh = shm; shr.material_override = shoe_mat; shr.position = Vector3(0, -0.70, 0.05)
	leg_r.add_child(lrm); leg_r.add_child(shr)
	body_root.add_child(leg_r)

func _physics_process(delta: float) -> void:
	visible = not GameState.in_vehicle
	if not GameState.game_started or GameState.paused or GameState.in_vehicle:
		return

	# Movement input relative to camera yaw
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

	var wants_sprint: bool = GameState.input_sprint or Input.is_key_pressed(KEY_SHIFT)
	var sprinting: bool = wants_sprint and wish.length() > 0.1 and (GameState.god_mode or GameState.player_stamina > 2.0)
	if sprinting and not GameState.god_mode:
		GameState.player_stamina = max(0.0, GameState.player_stamina - 20.0 * delta)
	else:
		GameState.player_stamina = min(100.0, GameState.player_stamina + 14.0 * delta)

	var move_speed: float = 12.2 if sprinting else 7.2

	if wish.length() > 0.08:
		var dir := wish.normalized()
		if GameState.inside_building_id != "":
			var b: Rect2 = GameState.interior_bounds
			position.x = clamp(position.x + dir.x * move_speed * delta, b.position.x + 0.7, b.end.x - 0.7)
			position.z = clamp(position.z + dir.z * move_speed * delta, b.position.y + 0.7, b.end.y - 0.7)
		else:
			position.x = clamp(position.x + dir.x * move_speed * delta, -world_bound, world_bound)
			position.z = clamp(position.z + dir.z * move_speed * delta, -world_bound, world_bound)
		var target_yaw: float = atan2(dir.x, dir.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, min(1.0, 12.0 * delta))

		walk_phase += delta * (13.5 if sprinting else 9.0)
		var swing: float = sin(walk_phase) * (0.68 if sprinting else 0.48)
		leg_l.rotation.x = swing
		leg_r.rotation.x = -swing
		arm_l.rotation.x = -swing * 0.82
		arm_r.rotation.x = swing * 0.82
		body_root.position.y = abs(sin(walk_phase * 2.0)) * 0.06
		body_root.rotation.x = 0.08 if sprinting else 0.02
	else:
		leg_l.rotation.x = lerp(leg_l.rotation.x, 0.0, 10.0 * delta)
		leg_r.rotation.x = lerp(leg_r.rotation.x, 0.0, 10.0 * delta)
		arm_l.rotation.x = lerp(arm_l.rotation.x, 0.0, 10.0 * delta)
		arm_r.rotation.x = lerp(arm_r.rotation.x, 0.0, 10.0 * delta)
		body_root.position.y = lerp(body_root.position.y, sin(Time.get_ticks_msec() * 0.003) * 0.015, 6.0 * delta)
		body_root.rotation.x = lerp(body_root.rotation.x, 0.0, 8.0 * delta)

	# Jump physics (with optional SUPERJUMP cheat)
	if (GameState.input_jump or Input.is_key_pressed(KEY_SPACE)) and grounded:
		vy = 14.5 if GameState.super_jump else 8.2
		grounded = false
		GameState.input_jump = false
		GameState.sfx_requested.emit("jump")
	if not grounded:
		vy -= 21.0 * delta
		position.y += vy * delta
		if position.y <= 0.0:
			position.y = 0.0
			vy = 0.0
			grounded = true

	# Building collisions (exterior only)
	if GameState.inside_building_id == "":
		for b in GameState.building_colliders:
			var dx: float = position.x - float(b["x"])
			var dz: float = position.z - float(b["z"])
			var ox: float = (float(b["hx"]) + 0.65) - abs(dx)
			var oz: float = (float(b["hz"]) + 0.65) - abs(dz)
			if ox > 0.0 and oz > 0.0:
				if ox < oz:
					position.x += ox if dx > 0.0 else -ox
				else:
					position.z += oz if dz > 0.0 else -oz

	GameState.player_position = position
	GameState.player_yaw = rotation.y
