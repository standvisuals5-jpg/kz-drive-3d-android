extends Node3D

var hazards: Array[Node3D] = []
var checkpoints: Array[Dictionary] = []
var elapsed: float = 0.0
var player_car: Node3D

func _ready() -> void:
	var hazard_shader := load("res://shaders/arena_hazard.gdshader") as Shader
	var hazard_mat := ShaderMaterial.new()
	hazard_mat.shader = hazard_shader

	for h in range(2):
		var bar := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(18.0, 1.5, 1.5)
		bar.mesh = bm
		bar.material_override = hazard_mat
		bar.position = Vector3(GameState.ARENA_CENTER.x, 1.5, GameState.ARENA_CENTER.z)
		add_child(bar)
		hazards.append(bar)

func start_round() -> void:
	clear_checkpoints()
	GameState.arena_active = true
	GameState.arena_score = 0
	GameState.arena_time_left = 60.0
	if player_car != null:
		player_car.teleport_to(GameState.ARENA_CENTER + Vector3(-24.0, 0.0, 0.0))
		player_car.yaw = PI * 0.5
		GameState.in_vehicle = true
		GameState.cam_yaw_offset = PI * 0.5
		GameState.mode_changed.emit(true)

	var orb_mat := StandardMaterial3D.new()
	orb_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	orb_mat.albedo_color = Color(1.0, 0.82, 0.14) * 1.9

	for i in range(8):
		var a: float = (float(i) / 8.0) * TAU + 0.3
		var d: float = 29.0 if (i % 2 == 0) else 19.0
		var pos := Vector3(GameState.ARENA_CENTER.x + cos(a) * d, 2.2, GameState.ARENA_CENTER.z + sin(a) * d)
		var orb := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 1.6
		sm.height = 3.2
		orb.mesh = sm
		orb.material_override = orb_mat
		orb.position = pos
		add_child(orb)
		checkpoints.append({"node": orb, "pos": pos, "collected": false})

	GameState.arena_updated.emit(true, 0, 60.0)
	GameState.toast_requested.emit("АРЕНА ДАЛА! Собери 8 огненных точек за 60с!", Color(1.0, 0.55, 0.15))

func clear_checkpoints() -> void:
	for cp in checkpoints:
		if is_instance_valid(cp["node"]):
			cp["node"].queue_free()
	checkpoints.clear()

func _process(delta: float) -> void:
	elapsed += delta
	for h in range(hazards.size()):
		var ha: float = elapsed * 1.1 + float(h) * PI
		hazards[h].position = Vector3(
			GameState.ARENA_CENTER.x + cos(ha) * 14.0,
			1.5,
			GameState.ARENA_CENTER.z + sin(ha) * 14.0
		)
		hazards[h].rotation.y = -ha

	if not GameState.arena_active:
		return

	# Keep player inside arena ring
	var dx: float = GameState.car_position.x - GameState.ARENA_CENTER.x
	var dz: float = GameState.car_position.z - GameState.ARENA_CENTER.z
	var dist: float = sqrt(dx * dx + dz * dz)
	if dist > GameState.ARENA_RADIUS - 3.5 and player_car != null:
		var ang: float = atan2(dz, dx)
		player_car.position.x = GameState.ARENA_CENTER.x + cos(ang) * (GameState.ARENA_RADIUS - 3.5)
		player_car.position.z = GameState.ARENA_CENTER.z + sin(ang) * (GameState.ARENA_RADIUS - 3.5)
		player_car.vel *= -0.45

	# Rotating hazard knockback
	for h in range(2):
		var ha: float = elapsed * 1.1 + float(h) * PI
		for r in [8.0, 16.0, 24.0]:
			var hx: float = GameState.ARENA_CENTER.x + cos(ha) * r
			var hz: float = GameState.ARENA_CENTER.z + sin(ha) * r
			var hdx: float = GameState.car_position.x - hx
			var hdz: float = GameState.car_position.z - hz
			if hdx * hdx + hdz * hdz < 3.6 * 3.6 and player_car != null:
				player_car.vel = Vector3(hdx * 6.0, 0.0, hdz * 6.0)
				GameState.toast_requested.emit("Удар о ловушку!", Color(0.98, 0.25, 0.25))

	# Checkpoints
	for cp in checkpoints:
		if cp["collected"]:
			continue
		cp["node"].position.y = 2.2 + sin(elapsed * 5.0 + cp["pos"].x) * 0.7
		var cdist: float = Vector2(GameState.car_position.x - cp["pos"].x, GameState.car_position.z - cp["pos"].z).length()
		if cdist < 5.5:
			cp["collected"] = true
			cp["node"].visible = false
			GameState.arena_score += 1
			GameState.add_money(5000)
			if GameState.arena_score >= 8:
				GameState.arena_active = false
				GameState.add_money(150000)
				clear_checkpoints()
				GameState.toast_requested.emit("ПОБЕДА НА АРЕНЕ! +150 000 ₸!", Color(0.25, 0.95, 0.5))
				if GameState.mission_index == 4:
					GameState.advance_mission()
				GameState.arena_updated.emit(false, 8, GameState.arena_time_left)
				return

	GameState.arena_time_left -= delta
	if GameState.arena_time_left <= 0.0:
		GameState.arena_active = false
		clear_checkpoints()
		GameState.toast_requested.emit("Время вышло! Попробуй ещё раз.", Color(0.98, 0.35, 0.35))
	GameState.arena_updated.emit(GameState.arena_active, GameState.arena_score, max(0.0, GameState.arena_time_left))
