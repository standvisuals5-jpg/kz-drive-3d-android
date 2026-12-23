extends Node3D

var cameras: Array[Dictionary] = [
	{"pos": Vector3(0, 0, -36), "limit": 60.0, "along_z": true, "cd": 0.0},
	{"pos": Vector3(0, 0, 36), "limit": 60.0, "along_z": true, "cd": 0.0},
	{"pos": Vector3(0, 0, -90), "limit": 80.0, "along_z": true, "cd": 0.0},
	{"pos": Vector3(-60, 0, 30), "limit": 60.0, "along_z": true, "cd": 0.0},
	{"pos": Vector3(60, 0, 30), "limit": 60.0, "along_z": true, "cd": 0.0},
	{"pos": Vector3(-30, 0, 0), "limit": 60.0, "along_z": false, "cd": 0.0},
	{"pos": Vector3(30, 0, 0), "limit": 60.0, "along_z": false, "cd": 0.0},
	{"pos": Vector3(-30, 0, 60), "limit": 80.0, "along_z": false, "cd": 0.0},
	{"pos": Vector3(90, 0, 60), "limit": 80.0, "along_z": false, "cd": 0.0},
	{"pos": Vector3(90, 0, 120), "limit": 90.0, "along_z": false, "cd": 0.0},
]

func _ready() -> void:
	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.28, 0.33, 0.42)
	pole_mat.metallic = 0.78; pole_mat.roughness = 0.32

	var red_mat := StandardMaterial3D.new()
	red_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	red_mat.albedo_color = Color(1.0, 0.16, 0.22) * 1.9

	var blue_mat := StandardMaterial3D.new()
	blue_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	blue_mat.albedo_color = Color(0.18, 0.78, 1.0) * 1.9

	for cam in cameras:
		var gantry := Node3D.new()
		gantry.position = cam["pos"]
		if not bool(cam["along_z"]):
			gantry.rotation.y = PI * 0.5

		for sx in [-9.2, 9.2]:
			var post := MeshInstance3D.new()
			var pm := BoxMesh.new(); pm.size = Vector3(0.55, 9.2, 0.55)
			post.mesh = pm; post.material_override = pole_mat; post.position = Vector3(sx, 4.6, 0)
			gantry.add_child(post)

		var beam := MeshInstance3D.new()
		var bm := BoxMesh.new(); bm.size = Vector3(19.0, 0.55, 0.65)
		beam.mesh = bm; beam.material_override = pole_mat; beam.position = Vector3(0, 9.0, 0)
		gantry.add_child(beam)

		var cm := BoxMesh.new(); cm.size = Vector3(1.25, 0.80, 0.90)
		var box_l := MeshInstance3D.new(); box_l.mesh = cm; box_l.material_override = red_mat; box_l.position = Vector3(-3.0, 8.2, 0)
		gantry.add_child(box_l)
		var box_r := MeshInstance3D.new(); box_r.mesh = cm; box_r.material_override = blue_mat; box_r.position = Vector3(3.0, 8.2, 0)
		gantry.add_child(box_r)

		# Overhead limit sign readable from both directions
		for ry in [0.0, PI]:
			var lbl := Label3D.new()
			lbl.text = "СЕРГЕК  %d" % int(cam["limit"])
			lbl.font_size = 42
			lbl.pixel_size = 0.032
			lbl.modulate = Color(1.0, 0.94, 0.94)
			lbl.outline_size = 8
			lbl.outline_modulate = Color(0.75, 0.08, 0.12)
			lbl.position = Vector3(0, 9.0, 0.45 if ry == 0.0 else -0.45)
			lbl.rotation.y = ry
			gantry.add_child(lbl)

		add_child(gantry)

func _calculate_fine_kzt(recorded_kmh: float, limit_kmh: float) -> int:
	var excess: float = recorded_kmh - limit_kmh
	var mult: int = 5
	if excess >= 40.0:
		mult = 20
	elif excess >= 20.0:
		mult = 10
	var fine: int = GameState.MRP_KZT * mult
	if GameState.has_radar:
		fine = int(fine * 0.5)
	return fine

func _process(delta: float) -> void:
	if not GameState.game_started or GameState.paused or not GameState.in_vehicle:
		return
	var density: float = clampf(float(GameState.settings.get("sergek_density", 1.0)), 0.0, 1.5)
	var active_count: int = int(round(float(cameras.size()) * minf(density, 1.0)))
	var idx: int = 0
	for cam in cameras:
		idx += 1
		if idx > active_count:
			continue
		if float(cam["cd"]) > 0.0:
			cam["cd"] = float(cam["cd"]) - delta
		var dist: float = GameState.car_position.distance_to(cam["pos"])
		var limit: float = float(cam["limit"])
		if dist < 11.0 and float(cam["cd"]) <= 0.0 and GameState.car_speed_kmh > (limit + 10.0):
			cam["cd"] = 4.0 / maxf(density, 0.5)
			var fine: int = _calculate_fine_kzt(GameState.car_speed_kmh, limit)
			GameState.add_fine(fine, GameState.car_speed_kmh, limit)
