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
		var bm := BoxMesh.new(); bm.size = Vector3(18.0, 1.5, 1.5)
		bar.mesh = bm; bar.material_override = hazard_mat
		bar.position = Vector3(GameState.ARENA_CENTER.x, 1.5, GameState.ARENA_CENTER.z)
		add_child(bar)
		hazards.append(bar)

func start_round() -> void:
	clear_checkpoints()
	if not GameState.has_any_car():
		GameState.toast_requested.emit("Сначала купи или арендуй машину в Автосалоне!", Color(1.0, 0.62, 0.22))
		return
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
	orb_mat.albedo_color = Color(1.0, 0.84, 0.16) * 2.0

	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.albedo_color = Color(1.0, 0.44, 0.10) * 1.8

	for i in range(8):
		var a: float = (float(i) / 8.0) * TAU + 0.3
		var d: float = 29.0 if (i % 2 == 0) else 19.0
		var pos := Vector3(GameState.ARENA_CENTER.x + cos(a) * d, 2.2, GameState.ARENA_CENTER.z + sin(a) * d)
		var holder := Node3D.new()
		holder.position = pos
		var orb := MeshInstance3D.new()
		var sm := SphereMesh.new(); sm.radius = 1.45; sm.height = 2.9
		orb.mesh = sm; orb.material_override = orb_mat
		holder.add_child(orb)
		var ring := MeshInstance3D.new()
		var rm := TorusMesh.new(); rm.inner_radius = 2.0; rm.outer_radius = 2.28
		ring.mesh = rm; ring.material_override = ring_mat; ring.rotation.x = PI * 0.35
		holder.add_child(ring)
		add_child(holder)
		checkpoints.append({"node": holder, "pos": pos, "collected": false})

	GameState.arena_updated.emit(true, 0, 60.0)
	GameState.toast_requested.emit("АРЕНА ДАЛА! Собери 8 огненных сфер за 60с!", Color(1.0, 0.56, 0.18))

func clear_checkpoints() -> void:
	for cp in checkpoints:
		var n = cp["node"]
		if is_instance_valid(n):
			n.queue_free()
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

	var dx: float = GameState.car_position.x - GameState.ARENA_CENTER.x
	var dz: float = GameState.car_position.z - GameState.ARENA_CENTER.z
	var dist: float = sqrt(dx * dx + dz * dz)
	if dist > GameState.ARENA_RADIUS - 3.5 and player_car != null:
		var ang: float = atan2(dz, dx)
		player_car.position.x = GameState.ARENA_CENTER.x + cos(ang) * (GameState.ARENA_RADIUS - 3.5)
		player_car.position.z = GameState.ARENA_CENTER.z + sin(ang) * (GameState.ARENA_RADIUS - 3.5)
		player_car.vel *= -0.45

	for h in range(2):
		var ha: float = elapsed * 1.1 + float(h) * PI
		for r in [8.0, 16.0, 24.0]:
			var hx: float = GameState.ARENA_CENTER.x + cos(ha) * r
			var hz: float = GameState.ARENA_CENTER.z + sin(ha) * r
			var hdx: float = GameState.car_position.x - hx
			var hdz: float = GameState.car_position.z - hz
			if hdx * hdx + hdz * hdz < 3.6 * 3.6 and player_car != null:
				player_car.vel = Vector3(hdx * 6.0, 0.0, hdz * 6.0)
				GameState.sfx_requested.emit("error")
				GameState.toast_requested.emit("Удар о ловушку!", Color(0.98, 0.25, 0.25))

	for cp in checkpoints:
		if bool(cp["collected"]):
			continue
		var node: Node3D = cp["node"]
		var cp_pos: Vector3 = cp["pos"]
		node.position.y = 2.2 + sin(elapsed * 4.5 + cp_pos.x) * 0.65
		node.rotation.y = elapsed * 2.2
		var cdist: float = Vector2(GameState.car_position.x - cp_pos.x, GameState.car_position.z - cp_pos.z).length()
		if cdist < 5.8:
			cp["collected"] = true
			node.visible = false
			GameState.arena_score += 1
			GameState.add_money(5000)
			if GameState.arena_score >= 8:
				GameState.arena_active = false
				GameState.arena_wins += 1
				GameState.add_money(150000)
				clear_checkpoints()
				GameState.toast_requested.emit("ПОБЕДА НА АРЕНЕ! +150 000 ₸!", Color(0.25, 0.96, 0.52))
				if GameState.mission_index == 5:
					GameState.advance_mission()
				GameState.arena_updated.emit(false, 8, GameState.arena_time_left)
				return

	GameState.arena_time_left -= delta
	if GameState.arena_time_left <= 0.0:
		GameState.arena_active = false
		clear_checkpoints()
		GameState.toast_requested.emit("Время вышло! Попробуй ещё раз.", Color(0.98, 0.35, 0.35))
	GameState.arena_updated.emit(GameState.arena_active, GameState.arena_score, max(0.0, GameState.arena_time_left))
