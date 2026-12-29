extends Node3D

# Manages optimized ambient pedestrians/traffic + detailed named Quest & Interior NPCs.
var pedestrians: Array[Dictionary] = []
var vehicles: Array[Dictionary] = []
var named_npcs: Array[Dictionary] = []
var elapsed: float = 0.0

var shared_skin: StandardMaterial3D
var shared_pants: StandardMaterial3D
var shared_hair: StandardMaterial3D
var shared_shoe: StandardMaterial3D

func _ready() -> void:
	shared_skin = StandardMaterial3D.new(); shared_skin.albedo_color = Color(0.92, 0.76, 0.62); shared_skin.roughness = 0.6
	shared_pants = StandardMaterial3D.new(); shared_pants.albedo_color = Color(0.14, 0.18, 0.26); shared_pants.roughness = 0.75
	shared_hair = StandardMaterial3D.new(); shared_hair.albedo_color = Color(0.09, 0.07, 0.07)
	shared_shoe = StandardMaterial3D.new(); shared_shoe.albedo_color = Color(0.92, 0.94, 0.96)

	_spawn_pedestrians()
	_spawn_named_npcs()
	_spawn_traffic_and_police()
	GameState.quests_changed.connect(_refresh_quest_markers)

func _build_npc_body(shirt_col: Color, hat_col: Color, has_hat: bool = false, has_glasses: bool = false) -> Dictionary:
	var root := Node3D.new()
	var tmat := StandardMaterial3D.new(); tmat.albedo_color = shirt_col; tmat.roughness = 0.58

	var torso := MeshInstance3D.new()
	var tm := CapsuleMesh.new(); tm.radius = 0.21; tm.height = 0.78
	torso.mesh = tm; torso.material_override = tmat; torso.position = Vector3(0, 1.15, 0)
	torso.scale = Vector3(1.14, 1.0, 0.76)
	root.add_child(torso)

	var head := MeshInstance3D.new()
	var hm := SphereMesh.new(); hm.radius = 0.20; hm.height = 0.41
	head.mesh = hm; head.material_override = shared_skin; head.position = Vector3(0, 1.76, 0)
	root.add_child(head)

	var hair := MeshInstance3D.new()
	var hrm := SphereMesh.new(); hrm.radius = 0.21; hrm.height = 0.24
	hair.mesh = hrm; hair.material_override = shared_hair; hair.position = Vector3(0, 1.86, -0.02)
	root.add_child(hair)

	if has_hat:
		var hat := MeshInstance3D.new()
		var htm := CylinderMesh.new(); htm.top_radius = 0.16; htm.bottom_radius = 0.22; htm.height = 0.14; htm.radial_segments = 10
		var hat_mat := StandardMaterial3D.new(); hat_mat.albedo_color = hat_col
		hat.mesh = htm; hat.material_override = hat_mat; hat.position = Vector3(0, 1.97, 0)
		root.add_child(hat)

	if has_glasses:
		var sg := MeshInstance3D.new()
		var sgm := BoxMesh.new(); sgm.size = Vector3(0.28, 0.07, 0.05)
		var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.04, 0.05, 0.08); gm.metallic = 0.85
		sg.mesh = sgm; sg.material_override = gm; sg.position = Vector3(0, 1.76, 0.18)
		root.add_child(sg)

	var am := CapsuleMesh.new(); am.radius = 0.075; am.height = 0.56
	var arm_l := Node3D.new(); arm_l.position = Vector3(-0.30, 1.40, 0)
	var alm := MeshInstance3D.new(); alm.mesh = am; alm.material_override = tmat; alm.position = Vector3(0, -0.22, 0)
	arm_l.add_child(alm); root.add_child(arm_l)

	var arm_r := Node3D.new(); arm_r.position = Vector3(0.30, 1.40, 0)
	var arm_m := MeshInstance3D.new(); arm_m.mesh = am; arm_m.material_override = tmat; arm_m.position = Vector3(0, -0.22, 0)
	arm_r.add_child(arm_m); root.add_child(arm_r)

	var lm := CapsuleMesh.new(); lm.radius = 0.09; lm.height = 0.68
	var shm := BoxMesh.new(); shm.size = Vector3(0.18, 0.10, 0.26)
	var leg_l := Node3D.new(); leg_l.position = Vector3(-0.12, 0.74, 0)
	var llm := MeshInstance3D.new(); llm.mesh = lm; llm.material_override = shared_pants; llm.position = Vector3(0, -0.32, 0)
	var shl := MeshInstance3D.new(); shl.mesh = shm; shl.material_override = shared_shoe; shl.position = Vector3(0, -0.66, 0.04)
	leg_l.add_child(llm); leg_l.add_child(shl); root.add_child(leg_l)

	var leg_r := Node3D.new(); leg_r.position = Vector3(0.12, 0.74, 0)
	var lrm := MeshInstance3D.new(); lrm.mesh = lm; lrm.material_override = shared_pants; lrm.position = Vector3(0, -0.32, 0)
	var shr := MeshInstance3D.new(); shr.mesh = shm; shr.material_override = shared_shoe; shr.position = Vector3(0, -0.66, 0.04)
	leg_r.add_child(lrm); leg_r.add_child(shr); root.add_child(leg_r)

	return {"root": root, "leg_l": leg_l, "leg_r": leg_r, "arm_l": arm_l, "arm_r": arm_r}

func _spawn_pedestrians() -> void:
	var colors: Array[Color] = [
		Color(0.92, 0.25, 0.36), Color(0.18, 0.70, 0.96), Color(0.96, 0.74, 0.14),
		Color(0.14, 0.76, 0.42), Color(0.62, 0.50, 0.96), Color(0.96, 0.54, 0.22), Color(0.86, 0.88, 0.92),
	]
	for i in range(22):
		var road: float = GameState.ROAD_COORDS[i % GameState.ROAD_COORDS.size()]
		var along_x: bool = (i % 2 == 0)
		var pos_a: float = -130.0 + fmod(float(i * 37), 260.0)
		var side: float = (1.0 if (i % 4 < 2) else -1.0) * 10.4
		var rig: Dictionary = _build_npc_body(colors[i % colors.size()], Color(0.15, 0.25, 0.45), i % 3 == 0, i % 5 == 0)
		var root: Node3D = rig["root"]
		root.position = Vector3(pos_a if along_x else road + side, 0.08, road + side if along_x else pos_a)
		add_child(root)
		pedestrians.append({
			"node": root, "leg_l": rig["leg_l"], "leg_r": rig["leg_r"],
			"arm_l": rig["arm_l"], "arm_r": rig["arm_r"],
			"along_x": along_x, "dir": 1.0 if (i % 3 == 0) else -1.0,
			"speed": 2.1 + float(i % 4) * 0.42, "phase": float(i) * 0.9
		})

func _spawn_named_npcs() -> void:
	var defs: Array[Dictionary] = [
		{"id": "npc_serik", "name": "Серик (Гид)", "building": "", "pos": Vector3(8.0, 0.0, 21.0), "yaw": -0.3, "shirt": Color(0.14, 0.58, 0.88), "hat": Color(1.0, 0.82, 0.22), "use_hat": true, "glasses": false, "quest": "q_baiterek_photo"},
		{"id": "npc_askar", "name": "Аскар (Автодилер)", "building": "", "pos": Vector3(22.0, 0.0, 68.0), "yaw": 0.4, "shirt": Color(0.14, 0.16, 0.24), "hat": Color(0.95, 0.95, 0.95), "use_hat": false, "glasses": true, "quest": ""},
		{"id": "npc_aigul", "name": "Айгүл (Продавец)", "building": "duken", "pos": Vector3(597.5, 0.0, -3.8), "yaw": 0.0, "shirt": Color(0.18, 0.72, 0.42), "hat": Color(0.98, 0.84, 0.26), "use_hat": true, "glasses": false, "quest": "q_duken_delivery"},
		{"id": "npc_arman", "name": "Арман (CYBER KZ)", "building": "pcclub", "pos": Vector3(660.0, 0.0, -5.8), "yaw": 0.0, "shirt": Color(0.10, 0.78, 0.94), "hat": Color(0.12, 0.14, 0.20), "use_hat": true, "glasses": true, "quest": "q_cyber_tourney"},
		{"id": "npc_daniyar", "name": "Данияр (Геймер)", "building": "pcclub", "pos": Vector3(665.2, 0.0, 1.8), "yaw": -1.2, "shirt": Color(0.72, 0.24, 0.92), "hat": Color.WHITE, "use_hat": false, "glasses": false, "quest": ""},
		{"id": "npc_bekzat", "name": "Бекзат (Механик)", "building": "trc", "pos": Vector3(720.0, 0.0, -4.8), "yaw": 0.0, "shirt": Color(0.92, 0.46, 0.14), "hat": Color(0.20, 0.26, 0.38), "use_hat": true, "glasses": false, "quest": "q_trc_tune"},
		{"id": "npc_timur", "name": "Тимур (VIP Босс)", "building": "vipclub", "pos": Vector3(775.0, 0.0, -4.2), "yaw": 0.2, "shirt": Color(0.84, 0.14, 0.46), "hat": Color.BLACK, "use_hat": false, "glasses": true, "quest": "q_vip_night"},
		{"id": "npc_madina", "name": "Мадина (ЦОН)", "building": "cson", "pos": Vector3(840.0, 0.0, -3.4), "yaw": 0.0, "shirt": Color(0.14, 0.64, 0.50), "hat": Color(0.95, 0.96, 0.98), "use_hat": false, "glasses": false, "quest": "q_cson_civic"},
	]
	for d in defs:
		var rig: Dictionary = _build_npc_body(d["shirt"], d["hat"], bool(d["use_hat"]), bool(d["glasses"]))
		var root: Node3D = rig["root"]
		root.position = d["pos"]
		root.rotation.y = float(d["yaw"])
		add_child(root)

		var lbl := Label3D.new()
		lbl.text = str(d["name"])
		lbl.position = Vector3(0, 2.38, 0)
		lbl.font_size = 34; lbl.pixel_size = 0.015
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.modulate = Color(0.96, 0.98, 1.0)
		lbl.outline_size = 8; lbl.outline_modulate = Color(0, 0, 0, 0.9)
		root.add_child(lbl)

		var q_lbl := Label3D.new()
		q_lbl.position = Vector3(0, 2.75, 0)
		q_lbl.font_size = 52; q_lbl.pixel_size = 0.018
		q_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		q_lbl.outline_size = 10; q_lbl.outline_modulate = Color(0, 0, 0, 0.95)
		root.add_child(q_lbl)

		named_npcs.append({
			"id": d["id"], "name": d["name"], "building": d["building"],
			"pos": d["pos"], "node": root, "quest": d["quest"], "q_lbl": q_lbl
		})
	_refresh_quest_markers()

func _refresh_quest_markers() -> void:
	for n in named_npcs:
		var qid: String = str(n["quest"])
		var ql: Label3D = n["q_lbl"]
		if qid == "":
			ql.visible = false
			continue
		var st: String = str(GameState.npc_quests.get(qid, "available"))
		if st == "available":
			ql.visible = true; ql.text = "!"; ql.modulate = Color(1.0, 0.84, 0.18)
		elif st == "active":
			ql.visible = true; ql.text = "?"; ql.modulate = Color(0.32, 0.94, 1.0)
		else:
			ql.visible = false

func get_nearest_npc(player_pos: Vector3, building_id: String, max_dist: float = 3.8) -> Dictionary:
	var best: Dictionary = {}
	var best_d: float = max_dist
	for n in named_npcs:
		if str(n["building"]) != building_id:
			continue
		var d: float = player_pos.distance_to(n["pos"])
		if d < best_d:
			best_d = d
			best = n
	return best

func _spawn_traffic_and_police() -> void:
	var palette: Array[Color] = [
		Color(0.90, 0.92, 0.96), Color(0.18, 0.48, 0.94), Color(0.90, 0.24, 0.26),
		Color(0.96, 0.62, 0.08), Color(0.08, 0.70, 0.48), Color(0.28, 0.34, 0.44), Color(0.10, 0.11, 0.14),
	]
	var tire_mat := StandardMaterial3D.new(); tire_mat.albedo_color = Color(0.06, 0.06, 0.08); tire_mat.roughness = 0.9
	var rim_mat := StandardMaterial3D.new(); rim_mat.albedo_color = Color(0.80, 0.84, 0.90); rim_mat.metallic = 0.85
	var glass_mat := StandardMaterial3D.new(); glass_mat.albedo_color = Color(0.06, 0.11, 0.18); glass_mat.metallic = 0.92; glass_mat.roughness = 0.08
	var hl_mat := StandardMaterial3D.new(); hl_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; hl_mat.albedo_color = Color(1.0, 0.96, 0.80) * 1.9
	var tl_mat := StandardMaterial3D.new(); tl_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; tl_mat.albedo_color = Color(0.95, 0.10, 0.12) * 1.5
	var police_stripe := StandardMaterial3D.new(); police_stripe.albedo_color = Color(0.05, 0.42, 0.92)

	var shared_body_m := BoxMesh.new(); shared_body_m.size = Vector3(2.12, 0.62, 4.55)
	var shared_cab_m := BoxMesh.new(); shared_cab_m.size = Vector3(1.78, 0.56, 2.25)
	var shared_win_m := BoxMesh.new(); shared_win_m.size = Vector3(1.82, 0.38, 1.92)
	var shared_hl_m := BoxMesh.new(); shared_hl_m.size = Vector3(0.42, 0.16, 0.08)
	var shared_tl_m := BoxMesh.new(); shared_tl_m.size = Vector3(1.84, 0.14, 0.08)
	var shared_wheel_m := CylinderMesh.new(); shared_wheel_m.top_radius = 0.38; shared_wheel_m.bottom_radius = 0.38; shared_wheel_m.height = 0.30; shared_wheel_m.radial_segments = 8
	var shared_stripe_m := BoxMesh.new(); shared_stripe_m.size = Vector3(2.16, 0.18, 4.4)
	var shared_lbar_m := BoxMesh.new(); shared_lbar_m.size = Vector3(0.56, 0.20, 0.36)
	var police_rm := StandardMaterial3D.new(); police_rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; police_rm.albedo_color = Color(1.0, 0.08, 0.14) * 2.2
	var police_bm := StandardMaterial3D.new(); police_bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; police_bm.albedo_color = Color(0.08, 0.52, 1.0) * 2.2
	var mat_by_col: Dictionary = {}

	for i in range(12):
		var is_police: bool = (i >= 9)
		var road: float = GameState.ROAD_COORDS[i % GameState.ROAD_COORDS.size()]
		var along_x: bool = (i % 2 == 0)
		var dir: float = 1.0 if (i % 4 < 2) else -1.0
		var root := Node3D.new()

		var bcol: Color = Color(0.96, 0.97, 1.0) if is_police else palette[i % palette.size()]
		var ckey: String = bcol.to_html(true)
		var bmat: StandardMaterial3D
		if mat_by_col.has(ckey):
			bmat = mat_by_col[ckey]
		else:
			bmat = StandardMaterial3D.new()
			bmat.albedo_color = bcol
			bmat.metallic = 0.62; bmat.roughness = 0.28
			mat_by_col[ckey] = bmat

		var body := MeshInstance3D.new(); body.mesh = shared_body_m; body.material_override = bmat; body.position = Vector3(0, 0.66, 0); root.add_child(body)
		var cab := MeshInstance3D.new(); cab.mesh = shared_cab_m; cab.material_override = bmat; cab.position = Vector3(0, 1.24, -0.22); root.add_child(cab)
		var win := MeshInstance3D.new(); win.mesh = shared_win_m; win.material_override = glass_mat; win.position = Vector3(0, 1.24, -0.22); root.add_child(win)

		for sx in [-0.72, 0.72]:
			var hl := MeshInstance3D.new(); hl.mesh = shared_hl_m; hl.material_override = hl_mat; hl.position = Vector3(sx, 0.72, 2.29); root.add_child(hl)
		var tl := MeshInstance3D.new(); tl.mesh = shared_tl_m; tl.material_override = tl_mat; tl.position = Vector3(0, 0.72, -2.29); root.add_child(tl)

		var car_wheels: Array[MeshInstance3D] = []
		for off in [Vector3(-1.04, 0.38, 1.38), Vector3(1.04, 0.38, 1.38), Vector3(-1.04, 0.38, -1.38), Vector3(1.04, 0.38, -1.38)]:
			var w := MeshInstance3D.new(); w.mesh = shared_wheel_m; w.material_override = tire_mat; w.rotation.z = PI * 0.5; w.position = off; root.add_child(w)
			car_wheels.append(w)

		var light_r: MeshInstance3D = null
		var light_b: MeshInstance3D = null
		if is_police:
			var st := MeshInstance3D.new(); st.mesh = shared_stripe_m; st.material_override = police_stripe; st.position = Vector3(0, 0.68, 0); root.add_child(st)
			light_r = MeshInstance3D.new(); light_r.mesh = shared_lbar_m; light_r.material_override = police_rm; light_r.position = Vector3(-0.40, 1.62, -0.2); root.add_child(light_r)
			light_b = MeshInstance3D.new(); light_b.mesh = shared_lbar_m; light_b.material_override = police_bm; light_b.position = Vector3(0.40, 1.62, -0.2); root.add_child(light_b)

		var px: float = (-110.0 + float(i * 22)) if along_x else (road + (3.6 if dir > 0.0 else -3.6))
		var pz: float = (road + (-3.6 if dir > 0.0 else 3.6)) if along_x else (-110.0 + float(i * 22))
		root.position = Vector3(px, 0.0, pz)
		add_child(root)

		vehicles.append({
			"node": root, "wheels": car_wheels, "along_x": along_x, "dir": dir,
			"speed": 18.0 if is_police else (10.5 + float(i % 4) * 2.6),
			"is_police": is_police, "light_r": light_r, "light_b": light_b
		})

func _process(delta: float) -> void:
	if GameState.paused:
		return
	var show_traffic: bool = bool(GameState.settings.get("traffic_enabled", true)) and GameState.inside_building_id == ""
	var active_pos: Vector3 = GameState.get_active_position()
	elapsed += delta

	for p in pedestrians:
		var node: Node3D = p["node"]
		if not show_traffic:
			node.visible = false
			continue
		if bool(p["along_x"]):
			node.position.x += float(p["dir"]) * float(p["speed"]) * delta
			node.rotation.y = PI * 0.5 if float(p["dir"]) > 0.0 else -PI * 0.5
			if abs(node.position.x) > 145.0: p["dir"] = -float(p["dir"])
		else:
			node.position.z += float(p["dir"]) * float(p["speed"]) * delta
			node.rotation.y = 0.0 if float(p["dir"]) > 0.0 else PI
			if abs(node.position.z) > 145.0: p["dir"] = -float(p["dir"])
		var near: bool = active_pos.distance_squared_to(node.position) < 16900.0
		node.visible = near
		if near:
			p["phase"] = float(p["phase"]) + delta * 7.5
			var swing: float = sin(float(p["phase"])) * 0.42
			(p["leg_l"] as Node3D).rotation.x = swing
			(p["leg_r"] as Node3D).rotation.x = -swing
			(p["arm_l"] as Node3D).rotation.x = -swing * 0.7
			(p["arm_r"] as Node3D).rotation.x = swing * 0.7

	var blink: bool = int(elapsed * 10.0) % 2 == 0
	var density: float = clampf(float(GameState.settings.get("traffic_density", 1.0)), 0.0, 1.5)
	var max_cars: int = int(round(9.0 * minf(density, 1.0)))
	var cull_sq: float = 14400.0 if int(GameState.settings.get("graphics_quality", 2)) <= 1 else 22500.0
	var car_idx: int = 0
	for v in vehicles:
		var node: Node3D = v["node"]
		var is_pol: bool = bool(v["is_police"])
		car_idx += 1
		var allow_by_density: bool = is_pol or (car_idx <= max_cars)
		var should_show: bool = (show_traffic and allow_by_density) or (is_pol and GameState.police_active and GameState.inside_building_id == "")
		if not should_show:
			node.visible = false
			continue
		var spd: float = float(v["speed"])
		if is_pol:
			node.visible = true
			(v["light_r"] as MeshInstance3D).visible = blink
			(v["light_b"] as MeshInstance3D).visible = not blink
			if GameState.police_active and GameState.game_started:
				var to_player: Vector3 = active_pos - node.position; to_player.y = 0.0
				var dist: float = to_player.length()
				if dist > 0.1:
					var dir_v: Vector3 = to_player / dist
					node.rotation.y = atan2(dir_v.x, dir_v.z)
					node.position += dir_v * (15.0 + float(GameState.wanted_stars) * 3.0) * delta
				if dist < 4.2 and not GameState.god_mode:
					var bribe: int = min(GameState.money_kzt, 10000)
					if bribe > 0: GameState.spend_money(bribe)
					GameState.reduce_fines(25000)
					node.position -= (to_player.normalized() * 20.0)
					GameState.toast_requested.emit("Полиция остановила! Списано %s ₸" % GameState.fmt_kzt(bribe), Color(0.28, 0.58, 1.0))
				continue
		if bool(v["along_x"]):
			node.position.x += float(v["dir"]) * spd * delta
			node.rotation.y = PI * 0.5 if float(v["dir"]) > 0.0 else -PI * 0.5
			if node.position.x > 160.0: node.position.x = -160.0
			if node.position.x < -160.0: node.position.x = 160.0
		else:
			node.position.z += float(v["dir"]) * spd * delta
			node.rotation.y = 0.0 if float(v["dir"]) > 0.0 else PI
			if node.position.z > 160.0: node.position.z = -160.0
			if node.position.z < -160.0: node.position.z = 160.0
		var near_v: bool = active_pos.distance_squared_to(node.position) < cull_sq
		node.visible = near_v
		if near_v:
			for w in v["wheels"]:
				(w as MeshInstance3D).rotation.x += spd * delta * 2.2
