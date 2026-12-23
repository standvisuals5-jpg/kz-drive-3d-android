extends Node3D

var pedestrians: Array[Dictionary] = []
var vehicles: Array[Dictionary] = []
var elapsed: float = 0.0

func _ready() -> void:
	_spawn_pedestrians()
	_spawn_traffic_and_police()

func _spawn_pedestrians() -> void:
	var colors: Array[Color] = [
		Color(0.92, 0.25, 0.36),
		Color(0.18, 0.70, 0.96),
		Color(0.96, 0.74, 0.14),
		Color(0.14, 0.76, 0.42),
		Color(0.62, 0.50, 0.96),
		Color(0.96, 0.54, 0.22),
		Color(0.86, 0.88, 0.92),
	]
	var skin_mat := StandardMaterial3D.new()
	skin_mat.albedo_color = Color(0.92, 0.76, 0.64)
	var pants_mat := StandardMaterial3D.new()
	pants_mat.albedo_color = Color(0.14, 0.18, 0.26)
	var hair_mat := StandardMaterial3D.new()
	hair_mat.albedo_color = Color(0.10, 0.08, 0.07)

	for i in range(36):
		var road: float = GameState.ROAD_COORDS[i % GameState.ROAD_COORDS.size()]
		var along_x: bool = (i % 2 == 0)
		var pos_a: float = -130.0 + fmod(float(i * 31), 260.0)
		var side: float = (1.0 if (i % 4 < 2) else -1.0) * 10.4
		var root := Node3D.new()

		var tmat := StandardMaterial3D.new()
		tmat.albedo_color = colors[i % colors.size()]
		var torso := MeshInstance3D.new()
		var tm := CapsuleMesh.new(); tm.radius = 0.20; tm.height = 0.74
		torso.mesh = tm; torso.material_override = tmat; torso.position = Vector3(0, 1.12, 0)
		torso.scale = Vector3(1.12, 1.0, 0.74)
		root.add_child(torso)

		var head := MeshInstance3D.new()
		var hm := SphereMesh.new(); hm.radius = 0.20; hm.height = 0.40
		head.mesh = hm; head.material_override = skin_mat; head.position = Vector3(0, 1.72, 0)
		root.add_child(head)

		var hair := MeshInstance3D.new()
		var hrm := SphereMesh.new(); hrm.radius = 0.21; hrm.height = 0.24
		hair.mesh = hrm; hair.material_override = hair_mat; hair.position = Vector3(0, 1.82, -0.02)
		root.add_child(hair)

		var lm := CapsuleMesh.new(); lm.radius = 0.09; lm.height = 0.68
		var leg_l := Node3D.new(); leg_l.position = Vector3(-0.12, 0.74, 0)
		var llm := MeshInstance3D.new(); llm.mesh = lm; llm.material_override = pants_mat; llm.position = Vector3(0, -0.34, 0)
		leg_l.add_child(llm); root.add_child(leg_l)

		var leg_r := Node3D.new(); leg_r.position = Vector3(0.12, 0.74, 0)
		var lrm := MeshInstance3D.new(); lrm.mesh = lm; lrm.material_override = pants_mat; lrm.position = Vector3(0, -0.34, 0)
		leg_r.add_child(lrm); root.add_child(leg_r)

		root.position = Vector3(pos_a if along_x else road + side, 0.08, road + side if along_x else pos_a)
		add_child(root)
		pedestrians.append({
			"node": root,
			"leg_l": leg_l,
			"leg_r": leg_r,
			"along_x": along_x,
			"dir": 1.0 if (i % 3 == 0) else -1.0,
			"speed": 2.1 + float(i % 4) * 0.45,
			"phase": float(i) * 0.9
		})

func _spawn_traffic_and_police() -> void:
	var palette: Array[Color] = [
		Color(0.90, 0.92, 0.96),
		Color(0.18, 0.48, 0.94),
		Color(0.90, 0.24, 0.26),
		Color(0.96, 0.62, 0.08),
		Color(0.08, 0.70, 0.48),
		Color(0.28, 0.34, 0.44),
		Color(0.10, 0.11, 0.14),
	]
	var tire_mat := StandardMaterial3D.new()
	tire_mat.albedo_color = Color(0.06, 0.06, 0.08); tire_mat.roughness = 0.9
	var rim_mat := StandardMaterial3D.new()
	rim_mat.albedo_color = Color(0.80, 0.84, 0.90); rim_mat.metallic = 0.85
	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.06, 0.11, 0.18); glass_mat.metallic = 0.92; glass_mat.roughness = 0.08
	var hl_mat := StandardMaterial3D.new()
	hl_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hl_mat.albedo_color = Color(1.0, 0.96, 0.80) * 1.9
	var tl_mat := StandardMaterial3D.new()
	tl_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tl_mat.albedo_color = Color(0.95, 0.10, 0.12) * 1.5
	var police_stripe := StandardMaterial3D.new()
	police_stripe.albedo_color = Color(0.05, 0.42, 0.92)

	for i in range(14):
		var is_police: bool = (i >= 11)
		var road: float = GameState.ROAD_COORDS[i % GameState.ROAD_COORDS.size()]
		var along_x: bool = (i % 2 == 0)
		var dir: float = 1.0 if (i % 4 < 2) else -1.0
		var root := Node3D.new()

		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color(0.96, 0.97, 1.0) if is_police else palette[i % palette.size()]
		bmat.metallic = 0.65; bmat.roughness = 0.25

		# Lower body
		var body := MeshInstance3D.new()
		var bm := BoxMesh.new(); bm.size = Vector3(2.12, 0.62, 4.55)
		body.mesh = bm; body.material_override = bmat; body.position = Vector3(0, 0.66, 0)
		root.add_child(body)

		# Cabin
		var cab := MeshInstance3D.new()
		var cm := BoxMesh.new(); cm.size = Vector3(1.78, 0.56, 2.25)
		cab.mesh = cm; cab.material_override = bmat; cab.position = Vector3(0, 1.24, -0.22)
		root.add_child(cab)

		# Windows
		var win := MeshInstance3D.new()
		var wm := BoxMesh.new(); wm.size = Vector3(1.82, 0.38, 1.92)
		win.mesh = wm; win.material_override = glass_mat; win.position = Vector3(0, 1.24, -0.22)
		root.add_child(win)

		# Headlights & taillights
		for sx in [-0.72, 0.72]:
			var hl := MeshInstance3D.new()
			var hlm := BoxMesh.new(); hlm.size = Vector3(0.42, 0.16, 0.08)
			hl.mesh = hlm; hl.material_override = hl_mat; hl.position = Vector3(sx, 0.72, 2.29)
			root.add_child(hl)
		var tl := MeshInstance3D.new()
		var tlm := BoxMesh.new(); tlm.size = Vector3(1.84, 0.14, 0.08)
		tl.mesh = tlm; tl.material_override = tl_mat; tl.position = Vector3(0, 0.72, -2.29)
		root.add_child(tl)

		# 4 real spinning wheels!
		var car_wheels: Array[MeshInstance3D] = []
		for off in [Vector3(-1.04, 0.38, 1.38), Vector3(1.04, 0.38, 1.38), Vector3(-1.04, 0.38, -1.38), Vector3(1.04, 0.38, -1.38)]:
			var w := MeshInstance3D.new()
			var cyl := CylinderMesh.new(); cyl.top_radius = 0.38; cyl.bottom_radius = 0.38; cyl.height = 0.30; cyl.radial_segments = 12
			w.mesh = cyl; w.material_override = tire_mat; w.rotation.z = PI * 0.5; w.position = off
			root.add_child(w)
			var r := MeshInstance3D.new()
			var rc := CylinderMesh.new(); rc.top_radius = 0.22; rc.bottom_radius = 0.22; rc.height = 0.33; rc.radial_segments = 8
			r.mesh = rc; r.material_override = rim_mat; r.rotation.z = PI * 0.5; r.position = off
			root.add_child(r)
			car_wheels.append(w)

		var light_r: MeshInstance3D = null
		var light_b: MeshInstance3D = null
		if is_police:
			# Blue KZ Police side stripe
			var st := MeshInstance3D.new()
			var stm := BoxMesh.new(); stm.size = Vector3(2.16, 0.18, 4.4)
			st.mesh = stm; st.material_override = police_stripe; st.position = Vector3(0, 0.68, 0)
			root.add_child(st)

			var lm := BoxMesh.new(); lm.size = Vector3(0.56, 0.20, 0.36)
			light_r = MeshInstance3D.new(); light_r.mesh = lm
			var rm := StandardMaterial3D.new()
			rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			rm.albedo_color = Color(1.0, 0.08, 0.14) * 2.2
			light_r.material_override = rm; light_r.position = Vector3(-0.40, 1.62, -0.2)
			root.add_child(light_r)

			light_b = MeshInstance3D.new(); light_b.mesh = lm
			var bm_l := StandardMaterial3D.new()
			bm_l.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			bm_l.albedo_color = Color(0.08, 0.52, 1.0) * 2.2
			light_b.material_override = bm_l; light_b.position = Vector3(0.40, 1.62, -0.2)
			root.add_child(light_b)

		var px: float = (-110.0 + float(i * 22)) if along_x else (road + (3.6 if dir > 0.0 else -3.6))
		var pz: float = (road + (-3.6 if dir > 0.0 else 3.6)) if along_x else (-110.0 + float(i * 22))
		root.position = Vector3(px, 0.0, pz)
		add_child(root)

		vehicles.append({
			"node": root,
			"wheels": car_wheels,
			"along_x": along_x,
			"dir": dir,
			"speed": 18.0 if is_police else (10.5 + float(i % 4) * 2.6),
			"is_police": is_police,
			"light_r": light_r,
			"light_b": light_b
		})

func _process(delta: float) -> void:
	if GameState.paused:
		return
	var show_traffic: bool = bool(GameState.settings.get("traffic_enabled", true))
	elapsed += delta

	for p in pedestrians:
		var node: Node3D = p["node"]
		node.visible = show_traffic
		if not show_traffic:
			continue
		p["phase"] = float(p["phase"]) + delta * 7.5
		var swing: float = sin(float(p["phase"])) * 0.42
		(p["leg_l"] as Node3D).rotation.x = swing
		(p["leg_r"] as Node3D).rotation.x = -swing
		if bool(p["along_x"]):
			node.position.x += float(p["dir"]) * float(p["speed"]) * delta
			node.rotation.y = PI * 0.5 if float(p["dir"]) > 0.0 else -PI * 0.5
			if abs(node.position.x) > 145.0:
				p["dir"] = -float(p["dir"])
		else:
			node.position.z += float(p["dir"]) * float(p["speed"]) * delta
			node.rotation.y = 0.0 if float(p["dir"]) > 0.0 else PI
			if abs(node.position.z) > 145.0:
				p["dir"] = -float(p["dir"])

	var blink: bool = int(elapsed * 10.0) % 2 == 0
	for v in vehicles:
		var node: Node3D = v["node"]
		var is_pol: bool = bool(v["is_police"])
		node.visible = show_traffic or (is_pol and GameState.police_active)
		if not node.visible:
			continue

		var spd: float = float(v["speed"])
		for w in v["wheels"]:
			(w as MeshInstance3D).rotation.x += spd * delta * 2.2

		if is_pol:
			(v["light_r"] as MeshInstance3D).visible = blink
			(v["light_b"] as MeshInstance3D).visible = not blink
			if GameState.police_active and GameState.game_started:
				var to_player: Vector3 = GameState.get_active_position() - node.position
				to_player.y = 0.0
				var dist: float = to_player.length()
				if dist > 0.1:
					var dir_v: Vector3 = to_player / dist
					node.rotation.y = atan2(dir_v.x, dir_v.z)
					node.position += dir_v * (15.0 + float(GameState.wanted_stars) * 3.0) * delta
				if dist < 4.2 and not GameState.god_mode:
					var bribe: int = min(GameState.money_kzt, 10000)
					if bribe > 0:
						GameState.spend_money(bribe)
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
