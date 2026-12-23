extends Node3D

var pedestrians: Array[Dictionary] = []
var vehicles: Array[Dictionary] = []
var elapsed: float = 0.0

func _ready() -> void:
	_spawn_pedestrians()
	_spawn_traffic_and_police()

func _spawn_pedestrians() -> void:
	var colors := [
		Color(0.95, 0.25, 0.37),
		Color(0.22, 0.74, 0.97),
		Color(0.98, 0.75, 0.14),
		Color(0.13, 0.77, 0.37),
		Color(0.65, 0.55, 0.98),
		Color(0.98, 0.57, 0.24),
	]
	var skin_mat := StandardMaterial3D.new()
	skin_mat.albedo_color = Color(0.95, 0.81, 0.70)
	var pants_mat := StandardMaterial3D.new()
	pants_mat.albedo_color = Color(0.14, 0.18, 0.26)

	for i in range(36):
		var road: float = GameState.ROAD_COORDS[i % GameState.ROAD_COORDS.size()]
		var along_x: bool = (i % 2 == 0)
		var pos_a: float = -130.0 + fmod(float(i * 31), 260.0)
		var side: float = (1.0 if (i % 4 < 2) else -1.0) * 10.2
		var root := Node3D.new()

		var torso := MeshInstance3D.new()
		var tm := BoxMesh.new()
		tm.size = Vector3(0.55, 0.95, 0.38)
		torso.mesh = tm
		var tmat := StandardMaterial3D.new()
		tmat.albedo_color = colors[i % colors.size()]
		torso.material_override = tmat
		torso.position = Vector3(0, 1.15, 0)
		root.add_child(torso)

		var head := MeshInstance3D.new()
		var hm := SphereMesh.new()
		hm.radius = 0.24
		hm.height = 0.48
		head.mesh = hm
		head.material_override = skin_mat
		head.position = Vector3(0, 1.9, 0)
		root.add_child(head)

		var legs := MeshInstance3D.new()
		var lm := BoxMesh.new()
		lm.size = Vector3(0.45, 0.7, 0.32)
		legs.mesh = lm
		legs.material_override = pants_mat
		legs.position = Vector3(0, 0.35, 0)
		root.add_child(legs)

		root.position = Vector3(pos_a if along_x else road + side, 0.0, road + side if along_x else pos_a)
		add_child(root)
		pedestrians.append({
			"node": root,
			"along_x": along_x,
			"dir": 1.0 if (i % 3 == 0) else -1.0,
			"speed": 2.0 + float(i % 4) * 0.45,
			"phase": float(i) * 0.9
		})

func _spawn_traffic_and_police() -> void:
	var palette := [
		Color(0.88, 0.90, 0.94),
		Color(0.23, 0.51, 0.96),
		Color(0.93, 0.27, 0.27),
		Color(0.96, 0.62, 0.04),
		Color(0.06, 0.73, 0.51),
		Color(0.39, 0.45, 0.55),
	]
	for i in range(12):
		var is_police: bool = (i >= 10)
		var road: float = GameState.ROAD_COORDS[i % GameState.ROAD_COORDS.size()]
		var along_x: bool = (i % 2 == 0)
		var dir: float = 1.0 if (i % 4 < 2) else -1.0
		var root := Node3D.new()

		var body := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(2.2, 0.78, 4.5)
		body.mesh = bm
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color(0.96, 0.97, 1.0) if is_police else palette[i % palette.size()]
		bmat.metallic = 0.5
		bmat.roughness = 0.3
		body.material_override = bmat
		body.position = Vector3(0, 0.85, 0)
		root.add_child(body)

		var cab := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(1.8, 0.65, 2.3)
		cab.mesh = cm
		var cmat := StandardMaterial3D.new()
		cmat.albedo_color = Color(0.12, 0.16, 0.24)
		cab.material_override = cmat
		cab.position = Vector3(0, 1.5, -0.2)
		root.add_child(cab)

		var light_r: MeshInstance3D = null
		var light_b: MeshInstance3D = null
		if is_police:
			light_r = MeshInstance3D.new()
			var lm := BoxMesh.new()
			lm.size = Vector3(0.6, 0.22, 0.4)
			light_r.mesh = lm
			var rm := StandardMaterial3D.new()
			rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			rm.albedo_color = Color(1.0, 0.1, 0.15) * 2.0
			light_r.material_override = rm
			light_r.position = Vector3(-0.42, 1.96, -0.2)
			root.add_child(light_r)

			light_b = MeshInstance3D.new()
			light_b.mesh = lm
			var bm_l := StandardMaterial3D.new()
			bm_l.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			bm_l.albedo_color = Color(0.1, 0.5, 1.0) * 2.0
			light_b.material_override = bm_l
			light_b.position = Vector3(0.42, 1.96, -0.2)
			root.add_child(light_b)

		var px: float = (-110.0 + float(i * 22)) if along_x else (road + (3.5 if dir > 0.0 else -3.5))
		var pz: float = (road + (-3.5 if dir > 0.0 else 3.5)) if along_x else (-110.0 + float(i * 22))
		root.position = Vector3(px, 0.0, pz)
		add_child(root)

		vehicles.append({
			"node": root,
			"along_x": along_x,
			"dir": dir,
			"speed": 18.0 if is_police else (11.0 + float(i % 4) * 2.5),
			"is_police": is_police,
			"light_r": light_r,
			"light_b": light_b
		})

func _process(delta: float) -> void:
	if GameState.paused:
		return
	elapsed += delta
	for p in pedestrians:
		var node: Node3D = p["node"]
		p["phase"] += delta * 7.0
		var hop: float = abs(sin(p["phase"])) * 0.14
		node.position.y = hop
		if p["along_x"]:
			node.position.x += p["dir"] * p["speed"] * delta
			if abs(node.position.x) > 145.0:
				p["dir"] *= -1.0
		else:
			node.position.z += p["dir"] * p["speed"] * delta
			if abs(node.position.z) > 145.0:
				p["dir"] *= -1.0

	var blink: bool = int(elapsed * 10.0) % 2 == 0
	for v in vehicles:
		var node: Node3D = v["node"]
		if v["is_police"]:
			v["light_r"].visible = blink
			v["light_b"].visible = not blink
			if GameState.police_active and GameState.game_started:
				var to_player: Vector3 = GameState.get_active_position() - node.position
				to_player.y = 0.0
				var dist: float = to_player.length()
				if dist > 0.1:
					var dir_v := to_player / dist
					node.rotation.y = atan2(dir_v.x, dir_v.z)
					node.position += dir_v * (16.0 + float(GameState.wanted_stars) * 3.0) * delta
				if dist < 4.2:
					var bribe: int = min(GameState.money_kzt, 12000)
					GameState.spend_money(bribe)
					GameState.reduce_fines(25000)
					node.position -= (to_player.normalized() * 18.0)
					GameState.toast_requested.emit("Полиция остановила! Списано %s ₸" % GameState.fmt_kzt(bribe), Color(0.28, 0.58, 1.0))
				continue

		if v["along_x"]:
			node.position.x += v["dir"] * v["speed"] * delta
			node.rotation.y = PI * 0.5 if v["dir"] > 0.0 else -PI * 0.5
			if node.position.x > 160.0: node.position.x = -160.0
			if node.position.x < -160.0: node.position.x = 160.0
		else:
			node.position.z += v["dir"] * v["speed"] * delta
			node.rotation.y = 0.0 if v["dir"] > 0.0 else PI
			if node.position.z > 160.0: node.position.z = -160.0
			if node.position.z < -160.0: node.position.z = 160.0
