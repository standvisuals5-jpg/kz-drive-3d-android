extends Node3D

var sun_light: DirectionalLight3D
var world_env: WorldEnvironment
var sky_mat: ShaderMaterial
var player_car: Node3D
var arena_manager: Node3D

var sky_shader: Shader
var glass_shader: Shader
var neon_shader: Shader
var asphalt_shader: Shader

func _ready() -> void:
	sky_shader = load("res://shaders/sky_kazakhstan.gdshader") as Shader
	glass_shader = load("res://shaders/skyscraper_glass.gdshader") as Shader
	neon_shader = load("res://shaders/neon_sign.gdshader") as Shader
	asphalt_shader = load("res://shaders/asphalt_pbr.gdshader") as Shader

	_setup_environment()
	_build_terrain_and_roads()
	_build_landmarks()
	_build_skyline()
	_build_alatau_mountains()

	player_car = preload("res://scripts/player_car.gd").new()
	add_child(player_car)

	var npc_mgr := preload("res://scripts/npc_manager.gd").new()
	add_child(npc_mgr)

	var sergek_mgr := preload("res://scripts/sergek_manager.gd").new()
	add_child(sergek_mgr)

	arena_manager = preload("res://scripts/arena_manager.gd").new()
	arena_manager.player_car = player_car
	add_child(arena_manager)

	var hud := preload("res://scripts/hud_controller.gd").new()
	hud.player_car = player_car
	hud.arena_manager = arena_manager
	add_child(hud)

	GameState.time_mode_changed.connect(_apply_time_mode)
	_apply_time_mode(GameState.time_mode)

func _setup_environment() -> void:
	sun_light = DirectionalLight3D.new()
	sun_light.shadow_enabled = true
	sun_light.rotation_degrees = Vector3(-48, 35, 0)
	add_child(sun_light)

	world_env = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = sky_shader
	sky.sky_material = sky_mat
	env.sky = sky
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.15
	env.fog_enabled = true
	env.fog_density = 0.0032
	world_env.environment = env
	add_child(world_env)

func _apply_time_mode(mode: int) -> void:
	var env := world_env.environment
	if mode == 0: # Day
		sky_mat.set_shader_parameter("sky_top_color", Color(0.06, 0.38, 0.80))
		sky_mat.set_shader_parameter("sky_horizon_color", Color(0.68, 0.86, 0.98))
		sky_mat.set_shader_parameter("night_factor", 0.0)
		sun_light.light_color = Color(1.0, 0.96, 0.88)
		sun_light.light_energy = 1.25
		sun_light.rotation_degrees = Vector3(-50, 35, 0)
		env.ambient_light_color = Color(0.55, 0.65, 0.78)
		env.ambient_light_energy = 0.65
		env.fog_light_color = Color(0.72, 0.86, 0.96)
	elif mode == 1: # Sunset
		sky_mat.set_shader_parameter("sky_top_color", Color(0.14, 0.10, 0.32))
		sky_mat.set_shader_parameter("sky_horizon_color", Color(0.95, 0.45, 0.18))
		sky_mat.set_shader_parameter("night_factor", 0.35)
		sun_light.light_color = Color(1.0, 0.60, 0.32)
		sun_light.light_energy = 1.0
		sun_light.rotation_degrees = Vector3(-18, -120, 0)
		env.ambient_light_color = Color(0.45, 0.28, 0.32)
		env.ambient_light_energy = 0.55
		env.fog_light_color = Color(0.84, 0.46, 0.26)
	else: # Night
		sky_mat.set_shader_parameter("sky_top_color", Color(0.01, 0.02, 0.08))
		sky_mat.set_shader_parameter("sky_horizon_color", Color(0.06, 0.08, 0.18))
		sky_mat.set_shader_parameter("night_factor", 1.0)
		sun_light.light_color = Color(0.38, 0.48, 0.78)
		sun_light.light_energy = 0.35
		sun_light.rotation_degrees = Vector3(-60, 15, 0)
		env.ambient_light_color = Color(0.14, 0.18, 0.30)
		env.ambient_light_energy = 0.45
		env.fog_light_color = Color(0.05, 0.07, 0.14)

func _add_box(pos: Vector3, size: Vector3, col: Color, emissive: bool = false, register_collider: bool = false, mat_override: Material = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	if mat_override != null:
		mi.material_override = mat_override
	else:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = col
		if emissive:
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.albedo_color = col * 1.45
		mi.material_override = mat
	mi.position = pos
	add_child(mi)
	if register_collider:
		GameState.building_colliders.append({"x": pos.x, "z": pos.z, "hx": size.x * 0.5 + 0.3, "hz": size.z * 0.5 + 0.3})
	return mi

func _add_neon_mat(col: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = neon_shader
	m.set_shader_parameter("neon_color", col)
	return m

func _build_terrain_and_roads() -> void:
	# Outer Kazakh Steppe
	_add_box(Vector3(0, -0.5, 0), Vector3(1200, 1.0, 1200), Color(0.54, 0.51, 0.34))
	# City green lawn
	_add_box(Vector3(0, -0.45, 0), Vector3(340, 1.0, 340), Color(0.28, 0.46, 0.25))

	var road_mat_z := ShaderMaterial.new()
	road_mat_z.shader = asphalt_shader
	road_mat_z.set_shader_parameter("dashed_z", true)

	var road_mat_x := ShaderMaterial.new()
	road_mat_x.shader = asphalt_shader
	road_mat_x.set_shader_parameter("dashed_z", false)

	for c in GameState.ROAD_COORDS:
		_add_box(Vector3(c, 0.04, 0), Vector3(16, 0.08, 380), Color.WHITE, false, false, road_mat_z)
		_add_box(Vector3(0, 0.045, c), Vector3(380, 0.08, 16), Color.WHITE, false, false, road_mat_x)

	# Road connector to Arena
	_add_box(Vector3(145, 0.042, 120), Vector3(54, 0.08, 16), Color(0.16, 0.18, 0.22))
	_add_box(Vector3(165, 0.042, 132), Vector3(18, 0.08, 48), Color(0.16, 0.18, 0.22))

func _build_landmarks() -> void:
	# 1. Baiterek Monument (0, 0)
	var plaza := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 25.0
	pm.bottom_radius = 26.0
	pm.height = 0.25
	plaza.mesh = pm
	plaza.position = Vector3(0, 0.12, 0)
	add_child(plaza)

	var shaft := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 1.6
	sm.bottom_radius = 2.4
	sm.height = 34.0
	shaft.mesh = sm
	shaft.position = Vector3(0, 17, 0)
	add_child(shaft)

	for i in range(8):
		var a: float = (float(i) / 8.0) * TAU
		_add_box(Vector3(cos(a) * 4.5, 29, sin(a) * 4.5), Vector3(0.6, 15, 0.6), Color(0.95, 0.97, 1.0))

	var orb := MeshInstance3D.new()
	var om := SphereMesh.new()
	om.radius = 6.2
	om.height = 12.4
	orb.mesh = om
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(0.98, 0.80, 0.12)
	gold.metallic = 0.92
	gold.roughness = 0.14
	gold.emission_enabled = true
	gold.emission = Color(0.95, 0.72, 0.08)
	gold.emission_energy_multiplier = 0.45
	orb.material_override = gold
	orb.position = Vector3(0, 39, 0)
	add_child(orb)
	GameState.building_colliders.append({"x": 0.0, "z": 0.0, "hx": 7.0, "hz": 7.0})

	# 2. Khan Shatyr (0, -156)
	var tent := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 2.4
	tm.bottom_radius = 23.0
	tm.height = 34.0
	tent.mesh = tm
	var tmat := StandardMaterial3D.new()
	tmat.albedo_color = Color(0.72, 0.90, 0.99)
	tmat.metallic = 0.25
	tmat.roughness = 0.25
	tent.material_override = tmat
	tent.position = Vector3(0, 17, -156)
	add_child(tent)
	GameState.building_colliders.append({"x": 0.0, "z": -156.0, "hx": 22.0, "hz": 22.0})

	# 3. PC Club CYBER KZ (-90, -30)
	_add_box(Vector3(-90, 5.5, -30), Vector3(26, 11, 20), Color(0.11, 0.14, 0.22), false, true)
	_add_box(Vector3(-90, 11.2, -30), Vector3(26.8, 0.65, 20.8), Color.WHITE, false, false, _add_neon_mat(Color(0.06, 0.92, 1.0)))
	_add_box(Vector3(-90, 6.2, -19.7), Vector3(18, 2.2, 0.4), Color.WHITE, false, false, _add_neon_mat(Color(0.92, 0.35, 0.98)))

	# 4. TRC MEGA PARK (90, -30)
	_add_box(Vector3(90, 9, -30), Vector3(32, 18, 26), Color(0.88, 0.90, 0.94), false, true)
	_add_box(Vector3(90, 18.2, -30), Vector3(33, 1.2, 27), Color.WHITE, false, false, _add_neon_mat(Color(0.56, 0.32, 0.98)))
	_add_box(Vector3(90, 8, -16.7), Vector3(22, 4.8, 0.4), Color.WHITE, false, false, _add_neon_mat(Color(0.22, 0.74, 0.97)))

	# 5. VIP Night Club ALMATY NIGHT (-90, 90)
	_add_box(Vector3(-90, 6.5, 90), Vector3(26, 13, 24), Color(0.09, 0.09, 0.12), false, true)
	_add_box(Vector3(-90, 13.2, 90), Vector3(26.8, 0.85, 24.8), Color.WHITE, false, false, _add_neon_mat(Color(0.96, 0.25, 0.62)))
	_add_box(Vector3(-90, 8.5, 77.7), Vector3(16, 2.2, 0.45), Color.WHITE, false, false, _add_neon_mat(Color(0.65, 0.22, 0.98)))

	# 6. CSON Fine Payment Terminal (30, 30)
	_add_box(Vector3(30, 3.5, 30), Vector3(14, 7, 12), Color(0.85, 0.98, 0.89), false, true)
	_add_box(Vector3(30, 7.2, 30), Vector3(14.5, 0.7, 12.5), Color.WHITE, false, false, _add_neon_mat(Color(0.18, 0.92, 0.44)))

	# 7. Dangerous Arena DALA (165, 145)
	var floor_a := MeshInstance3D.new()
	var fm := CylinderMesh.new()
	fm.top_radius = GameState.ARENA_RADIUS + 2.0
	fm.bottom_radius = GameState.ARENA_RADIUS + 2.0
	fm.height = 0.2
	floor_a.mesh = fm
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.13, 0.16, 0.21)
	floor_a.material_override = fmat
	floor_a.position = GameState.ARENA_CENTER + Vector3(0, 0.05, 0)
	add_child(floor_a)

	for i in range(24):
		if i in [13, 14, 15]:
			continue
		var a: float = (float(i) / 24.0) * TAU
		var wx: float = GameState.ARENA_CENTER.x + cos(a) * GameState.ARENA_RADIUS
		var wz: float = GameState.ARENA_CENTER.z + sin(a) * GameState.ARENA_RADIUS
		var col := Color(0.98, 0.45, 0.09) if (i % 2 == 0) else Color(0.12, 0.12, 0.15)
		_add_box(Vector3(wx, 2.8, wz), Vector3(10.0, 5.6, 3.2), col, i % 2 == 0)

func _build_skyline() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var glass_mat := ShaderMaterial.new()
	glass_mat.shader = glass_shader
	glass_mat.set_shader_parameter("grid_scale", Vector2(5.0, 9.0))

	for bx in [-150, -90, -30, 30, 90, 150]:
		for bz in [-150, -90, -30, 30, 90, 150]:
			var pos := Vector3(bx, 0, bz)
			if pos.distance_to(Vector3.ZERO) < 48.0: continue
			if pos.distance_to(Vector3(0, 0, -156)) < 42.0: continue
			if pos.distance_to(Vector3(-90, 0, -30)) < 32.0: continue
			if pos.distance_to(Vector3(90, 0, -30)) < 36.0: continue
			if pos.distance_to(Vector3(-90, 0, 90)) < 34.0: continue
			if pos.distance_to(Vector3(30, 0, 30)) < 24.0: continue
			if pos.distance_to(GameState.ARENA_CENTER) < 62.0: continue

			var w: float = rng.randf_range(16.0, 24.0)
			var d: float = rng.randf_range(16.0, 24.0)
			var h: float = rng.randf_range(20.0, 62.0)
			_add_box(Vector3(bx, h * 0.5, bz), Vector3(w, h, d), Color.WHITE, false, true, glass_mat)

func _build_alatau_mountains() -> void:
	var rock_mat := StandardMaterial3D.new()
	rock_mat.albedo_color = Color(0.28, 0.33, 0.42)
	rock_mat.roughness = 0.92
	var snow_mat := StandardMaterial3D.new()
	snow_mat.albedo_color = Color(0.92, 0.95, 0.98)
	for i in range(20):
		var a: float = (float(i) / 20.0) * TAU
		var dist: float = 340.0 + float(i % 3) * 38.0
		var h: float = 65.0 + float((i * 37) % 65)
		var r: float = 52.0 + float((i * 23) % 30)
		var m := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 4.0
		cm.bottom_radius = r
		cm.height = h
		cm.radial_segments = 8
		m.mesh = cm
		m.material_override = rock_mat
		m.position = Vector3(cos(a) * dist, h * 0.5 - 2.0, sin(a) * dist)
		add_child(m)

		var cap := MeshInstance3D.new()
		var sm := CylinderMesh.new()
		sm.top_radius = 1.5
		sm.bottom_radius = r * 0.28
		sm.height = 22.0
		sm.radial_segments = 8
		cap.mesh = sm
		cap.material_override = snow_mat
		cap.position = Vector3(cos(a) * dist, h - 10.0, sin(a) * dist)
		add_child(cap)
