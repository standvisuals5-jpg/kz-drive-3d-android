extends Node3D

var sun_light: DirectionalLight3D
var world_env: WorldEnvironment
var sky_mat: ShaderMaterial
var glass_mat: ShaderMaterial
var gps_beacon: MeshInstance3D

var sky_shader: Shader
var glass_shader: Shader
var neon_shader: Shader
var asphalt_shader: Shader
var terrain_shader: Shader

var player_car: Node3D
var player_char: Node3D
var arena_manager: Node3D
var elapsed: float = 0.0

func _ready() -> void:
	sky_shader = load("res://shaders/sky_kazakhstan.gdshader") as Shader
	glass_shader = load("res://shaders/skyscraper_glass.gdshader") as Shader
	neon_shader = load("res://shaders/neon_sign.gdshader") as Shader
	asphalt_shader = load("res://shaders/asphalt_pbr.gdshader") as Shader
	terrain_shader = load("res://shaders/terrain_steppe.gdshader") as Shader

	_setup_environment()
	_build_terrain_and_roads()
	_build_landmarks()
	_build_skyline()
	_build_trees_and_lamps()
	_build_alatau_mountains()
	_build_gps_beacon()

	var cam_rig := preload("res://scripts/camera_rig.gd").new()
	add_child(cam_rig)

	player_car = preload("res://scripts/player_car.gd").new()
	add_child(player_car)

	player_char = preload("res://scripts/player_character.gd").new()
	add_child(player_char)

	var npc_mgr := preload("res://scripts/npc_manager.gd").new()
	add_child(npc_mgr)

	var sergek_mgr := preload("res://scripts/sergek_manager.gd").new()
	add_child(sergek_mgr)

	arena_manager = preload("res://scripts/arena_manager.gd").new()
	arena_manager.player_car = player_car
	add_child(arena_manager)

	var phone_ui := preload("res://scripts/phone_ui.gd").new()
	add_child(phone_ui)

	var menu_ui := preload("res://scripts/main_menu_ui.gd").new()
	add_child(menu_ui)

	var hud := preload("res://scripts/hud_controller.gd").new()
	hud.player_car = player_car
	hud.player_char = player_char
	hud.arena_manager = arena_manager
	hud.phone_ui = phone_ui
	hud.menu_ui = menu_ui
	add_child(hud)

	GameState.settings_changed.connect(_apply_graphics_settings)
	_apply_graphics_settings()

func _setup_environment() -> void:
	sun_light = DirectionalLight3D.new()
	sun_light.shadow_enabled = true
	sun_light.shadow_blur = 1.4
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
	env.glow_intensity = 0.65
	env.glow_bloom = 0.18
	env.fog_enabled = true
	env.fog_density = 0.0028
	world_env.environment = env
	add_child(world_env)

func _apply_graphics_settings() -> void:
	var q: int = int(GameState.settings.get("graphics_quality", 2))
	sun_light.shadow_enabled = (q >= 1)
	world_env.environment.glow_enabled = (q >= 1)
	world_env.environment.fog_enabled = (q >= 1)
	sky_mat.set_shader_parameter("cloud_density", 0.55 if q == 2 else (0.35 if q == 1 else 0.0))

func _process(delta: float) -> void:
	elapsed += delta
	_update_dynamic_day_night()
	_update_gps_beacon()

func _update_dynamic_day_night() -> void:
	# Smooth automatic cycle: 0.0 midnight -> 0.25 dawn -> 0.5 noon -> 0.75 sunset -> 1.0 midnight
	var t: float = GameState.day_progress
	var sun_elev: float = sin((t - 0.25) * TAU) # -1 night, +1 noon
	var sun_ang_x: float = clamp(-sun_elev * 72.0, -78.0, 20.0)
	sun_light.rotation_degrees = Vector3(sun_ang_x, t * 360.0 + 35.0, 0.0)
	var sun_dir := Vector3(sin(t * TAU), max(sun_elev, -0.3), cos(t * TAU)).normalized()
	sky_mat.set_shader_parameter("sun_direction", sun_dir)

	var day_f: float = clamp((sun_elev + 0.12) / 0.55, 0.0, 1.0)
	var sunset_f: float = clamp(1.0 - abs(sun_elev - 0.06) / 0.28, 0.0, 1.0)
	var night_f: float = clamp(1.0 - (sun_elev + 0.18) / 0.36, 0.0, 1.0)

	var sky_top := Color(0.01, 0.02, 0.08).lerp(Color(0.06, 0.36, 0.80), day_f).lerp(Color(0.18, 0.10, 0.34), sunset_f * 0.65)
	var sky_hor := Color(0.05, 0.08, 0.18).lerp(Color(0.68, 0.86, 0.98), day_f).lerp(Color(0.98, 0.46, 0.18), sunset_f * 0.88)
	var sun_col := Color(0.45, 0.55, 0.82).lerp(Color(1.0, 0.96, 0.88), day_f).lerp(Color(1.0, 0.58, 0.28), sunset_f * 0.85)

	sky_mat.set_shader_parameter("sky_top_color", sky_top)
	sky_mat.set_shader_parameter("sky_horizon_color", sky_hor)
	sky_mat.set_shader_parameter("sun_color", sun_col)
	sky_mat.set_shader_parameter("night_factor", night_f)

	sun_light.light_color = sun_col
	sun_light.light_energy = lerp(0.32, 1.32, day_f)
	var env := world_env.environment
	env.ambient_light_color = Color(0.14, 0.18, 0.32).lerp(Color(0.56, 0.66, 0.80), day_f)
	env.ambient_light_energy = lerp(0.45, 0.72, day_f)
	env.fog_light_color = sky_hor
	if glass_mat != null:
		glass_mat.set_shader_parameter("emission_strength", lerp(0.28, 1.35, night_f + sunset_f * 0.5))

func _build_gps_beacon() -> void:
	gps_beacon = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.6
	cm.bottom_radius = 1.6
	cm.height = 55.0
	gps_beacon.mesh = cm
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.albedo_color = Color(1.0, 0.82, 0.18, 0.24)
	gps_beacon.material_override = bm
	add_child(gps_beacon)

func _update_gps_beacon() -> void:
	var p := GameState.get_poi_by_id(GameState.gps_target_id)
	gps_beacon.position = Vector3(p["pos"].x, 27.5, p["pos"].z)
	gps_beacon.visible = GameState.game_started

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
		mat.roughness = 0.65
		if emissive:
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.albedo_color = col * 1.45
		mi.material_override = mat
	mi.position = pos
	add_child(mi)
	if register_collider:
		GameState.building_colliders.append({"x": pos.x, "z": pos.z, "hx": size.x * 0.5 + 0.3, "hz": size.z * 0.5 + 0.3})
	return mi

func _neon_mat(col: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = neon_shader
	m.set_shader_parameter("neon_color", col)
	return m

func _build_terrain_and_roads() -> void:
	var steppe_mat := ShaderMaterial.new()
	steppe_mat.shader = terrain_shader
	steppe_mat.set_shader_parameter("grass_color_a", Color(0.46, 0.44, 0.28))
	steppe_mat.set_shader_parameter("grass_color_b", Color(0.60, 0.54, 0.34))
	steppe_mat.set_shader_parameter("tile_scale", 36.0)
	_add_box(Vector3(0, -0.5, 0), Vector3(1200, 1.0, 1200), Color.WHITE, false, false, steppe_mat)

	var lawn_mat := ShaderMaterial.new()
	lawn_mat.shader = terrain_shader
	lawn_mat.set_shader_parameter("grass_color_a", Color(0.22, 0.38, 0.19))
	lawn_mat.set_shader_parameter("grass_color_b", Color(0.32, 0.48, 0.22))
	lawn_mat.set_shader_parameter("tile_scale", 22.0)
	_add_box(Vector3(0, -0.45, 0), Vector3(340, 1.0, 340), Color.WHITE, false, false, lawn_mat)

	# Sidewalks with curbs
	for bx in [-150, -90, -30, 30, 90, 150]:
		for bz in [-150, -90, -30, 30, 90, 150]:
			_add_box(Vector3(bx, 0.03, bz), Vector3(42, 0.08, 42), Color(0.58, 0.61, 0.66))

	var road_mat_z := ShaderMaterial.new()
	road_mat_z.shader = asphalt_shader
	road_mat_z.set_shader_parameter("dashed_z", true)
	var road_mat_x := ShaderMaterial.new()
	road_mat_x.shader = asphalt_shader
	road_mat_x.set_shader_parameter("dashed_z", false)

	for c in GameState.ROAD_COORDS:
		_add_box(Vector3(c, 0.04, 0), Vector3(16, 0.08, 380), Color.WHITE, false, false, road_mat_z)
		_add_box(Vector3(0, 0.045, c), Vector3(380, 0.08, 16), Color.WHITE, false, false, road_mat_x)

	# Connector road to Dangerous Arena
	_add_box(Vector3(145, 0.042, 120), Vector3(54, 0.08, 16), Color(0.14, 0.16, 0.20))
	_add_box(Vector3(165, 0.042, 132), Vector3(18, 0.08, 48), Color(0.14, 0.16, 0.20))

func _build_landmarks() -> void:
	var marble := StandardMaterial3D.new()
	marble.albedo_color = Color(0.92, 0.94, 0.96)
	marble.roughness = 0.22
	marble.metallic = 0.12

	# 1. Baiterek Plaza & Monument (0, 0)
	var plaza := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 27.0; pm.bottom_radius = 28.0; pm.height = 0.30
	plaza.mesh = pm; plaza.material_override = marble; plaza.position = Vector3(0, 0.14, 0)
	add_child(plaza)

	var pedestal := MeshInstance3D.new()
	var pdm := CylinderMesh.new()
	pdm.top_radius = 7.5; pdm.bottom_radius = 9.5; pdm.height = 3.2
	pedestal.mesh = pdm; pedestal.material_override = marble; pedestal.position = Vector3(0, 1.6, 0)
	add_child(pedestal)

	var shaft := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 1.6; sm.bottom_radius = 2.4; sm.height = 34.0
	shaft.mesh = sm; shaft.material_override = marble; shaft.position = Vector3(0, 17, 0)
	add_child(shaft)

	for i in range(12):
		var a: float = (float(i) / 12.0) * TAU
		_add_box(Vector3(cos(a) * 2.8, 13, sin(a) * 2.8), Vector3(0.55, 22, 0.55), Color(0.94, 0.96, 1.0))
		_add_box(Vector3(cos(a) * 4.8, 30, sin(a) * 4.8), Vector3(0.52, 16, 0.52), Color(0.94, 0.96, 1.0))
		_add_box(Vector3(cos(a) * 6.5, 38, sin(a) * 6.5), Vector3(0.45, 7, 0.45), Color.WHITE, false, false, _neon_mat(Color(0.22, 0.85, 1.0)))

	var orb := MeshInstance3D.new()
	var om := SphereMesh.new()
	om.radius = 6.2; om.height = 12.4
	orb.mesh = om
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.82, 0.14)
	gold.metallic = 0.95; gold.roughness = 0.10
	gold.emission_enabled = true; gold.emission = Color(0.96, 0.72, 0.08); gold.emission_energy_multiplier = 0.55
	orb.material_override = gold; orb.position = Vector3(0, 39, 0)
	add_child(orb)
	GameState.building_colliders.append({"x": 0.0, "z": 0.0, "hx": 7.5, "hz": 7.5})

	# 2. Khan Shatyr (0, -156)
	var tent := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 2.2; tm.bottom_radius = 24.0; tm.height = 35.0
	tent.mesh = tm
	var tmat := StandardMaterial3D.new()
	tmat.albedo_color = Color(0.76, 0.91, 1.0)
	tmat.metallic = 0.3; tmat.roughness = 0.18
	tent.material_override = tmat; tent.position = Vector3(0, 17.5, -156)
	add_child(tent)
	for ry in [9.0, 20.0]:
		var ring := MeshInstance3D.new()
		var rm := CylinderMesh.new()
		rm.top_radius = 18.2 if ry < 12.0 else 11.4
		rm.bottom_radius = rm.top_radius
		rm.height = 0.9
		ring.mesh = rm; ring.material_override = _neon_mat(Color(0.24, 0.80, 1.0) if ry < 12.0 else Color(0.98, 0.80, 0.22))
		ring.position = Vector3(0, ry, -156)
		add_child(ring)
	GameState.building_colliders.append({"x": 0.0, "z": -156.0, "hx": 22.0, "hz": 22.0})

	# 3. PC Club CYBER KZ (-90, -30)
	_add_box(Vector3(-90, 5.5, -30), Vector3(26, 11, 20), Color(0.08, 0.10, 0.18), false, true)
	_add_box(Vector3(-90, 11.2, -30), Vector3(26.8, 0.7, 20.8), Color.WHITE, false, false, _neon_mat(Color(0.06, 0.92, 1.0)))
	_add_box(Vector3(-90, 6.2, -19.7), Vector3(18, 2.2, 0.45), Color.WHITE, false, false, _neon_mat(Color(0.94, 0.32, 1.0)))
	for wx in [-99, -93, -87, -81]:
		_add_box(Vector3(wx, 2.4, -19.8), Vector3(3.6, 3.0, 0.25), Color.WHITE, false, false, _neon_mat(Color(0.06, 0.82, 1.0)))

	# 4. TRC MEGA PARK (90, -30)
	_add_box(Vector3(90, 9.5, -30), Vector3(32, 19, 26), Color(0.86, 0.89, 0.93), false, true)
	_add_box(Vector3(90, 19.2, -30), Vector3(33, 1.2, 27), Color.WHITE, false, false, _neon_mat(Color(0.56, 0.32, 0.98)))
	_add_box(Vector3(90, 8.5, -16.7), Vector3(22, 4.8, 0.45), Color.WHITE, false, false, _neon_mat(Color(0.22, 0.78, 1.0)))
	_add_box(Vector3(90, 3.8, -13.5), Vector3(15, 0.55, 6.5), Color(0.14, 0.62, 0.92))

	# 5. VIP Night Club ALMATY NIGHT (-90, 90)
	_add_box(Vector3(-90, 6.5, 90), Vector3(26, 13, 24), Color(0.07, 0.07, 0.10), false, true)
	_add_box(Vector3(-90, 13.2, 90), Vector3(26.8, 0.85, 24.8), Color.WHITE, false, false, _neon_mat(Color(0.98, 0.24, 0.64)))
	_add_box(Vector3(-90, 8.5, 77.7), Vector3(16, 2.2, 0.45), Color.WHITE, false, false, _neon_mat(Color(0.68, 0.22, 1.0)))
	# Red carpet entrance
	_add_box(Vector3(-73.5, 0.09, 90), Vector3(6.5, 0.08, 4.2), Color(0.76, 0.08, 0.16))

	# 6. CSON Fine Terminal (30, 30)
	_add_box(Vector3(30, 3.6, 30), Vector3(14, 7.2, 12), Color(0.84, 0.98, 0.88), false, true)
	_add_box(Vector3(30, 7.3, 30), Vector3(14.5, 0.75, 12.5), Color.WHITE, false, false, _neon_mat(Color(0.18, 0.92, 0.46)))

	# 7. Dangerous Arena DALA (165, 145)
	var floor_a := MeshInstance3D.new()
	var fm := CylinderMesh.new()
	fm.top_radius = GameState.ARENA_RADIUS + 2.0; fm.bottom_radius = GameState.ARENA_RADIUS + 2.0; fm.height = 0.22
	floor_a.mesh = fm
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.12, 0.14, 0.19); fmat.roughness = 0.55
	floor_a.material_override = fmat
	floor_a.position = GameState.ARENA_CENTER + Vector3(0, 0.06, 0)
	add_child(floor_a)

	for i in range(24):
		if i in [13, 14, 15]: continue
		var a: float = (float(i) / 24.0) * TAU
		var wx: float = GameState.ARENA_CENTER.x + cos(a) * GameState.ARENA_RADIUS
		var wz: float = GameState.ARENA_CENTER.z + sin(a) * GameState.ARENA_RADIUS
		var is_org: bool = (i % 2 == 0)
		_add_box(Vector3(wx, 2.8, wz), Vector3(10.0, 5.6, 3.2), Color(0.98, 0.45, 0.09) if is_org else Color(0.12, 0.12, 0.15), is_org)
		if i % 4 == 0:
			_add_box(Vector3(wx, 10.5, wz), Vector3(1.1, 13.0, 1.1), Color(0.32, 0.36, 0.44))
			_add_box(Vector3(wx, 17.5, wz), Vector3(2.8, 1.6, 1.6), Color.WHITE, false, false, _neon_mat(Color(1.0, 0.65, 0.22)))

func _build_skyline() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	glass_mat = ShaderMaterial.new()
	glass_mat.shader = glass_shader
	glass_mat.set_shader_parameter("grid_scale", Vector2(5.0, 10.0))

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
			var h: float = rng.randf_range(22.0, 66.0)
			_add_box(Vector3(bx, h * 0.5, bz), Vector3(w, h, d), Color.WHITE, false, true, glass_mat)
			if h > 38.0:
				var trim := Color(0.14, 0.88, 1.0) if rng.randf() > 0.5 else Color(1.0, 0.80, 0.22)
				_add_box(Vector3(bx, h + 0.4, bz), Vector3(w + 0.6, 0.8, d + 0.6), Color.WHITE, false, false, _neon_mat(trim))

func _build_trees_and_lamps() -> void:
	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.36, 0.22, 0.12)
	var leaf_mat := StandardMaterial3D.new()
	leaf_mat.albedo_color = Color(0.18, 0.42, 0.20)
	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.28, 0.32, 0.38)
	pole_mat.metallic = 0.7
	var lamp_mat := _neon_mat(Color(1.0, 0.90, 0.62))

	for rc in GameState.ROAD_COORDS:
		for i in range(-140, 141, 44):
			if Vector2(rc, i).length() < 34.0: continue
			if Vector2(rc - GameState.ARENA_CENTER.x, i - GameState.ARENA_CENTER.z).length() < 54.0: continue
			if GameState.ROAD_COORDS.any(func(r): return abs(i - r) < 12.0): continue

			# Tree
			var tx: float = rc + 11.4
			var trunk := MeshInstance3D.new()
			var trm := CylinderMesh.new()
			trm.top_radius = 0.28; trm.bottom_radius = 0.42; trm.height = 3.2
			trunk.mesh = trm; trunk.material_override = trunk_mat; trunk.position = Vector3(tx, 1.6, i)
			add_child(trunk)

			var crown := MeshInstance3D.new()
			var cm := SphereMesh.new()
			cm.radius = 2.1; cm.height = 4.2
			crown.mesh = cm; crown.material_override = leaf_mat; crown.position = Vector3(tx, 4.4, i)
			add_child(crown)

			# Street lamp
			var lx: float = rc - 9.4
			_add_box(Vector3(lx, 4.0, i + 12), Vector3(0.32, 8.0, 0.32), Color.WHITE, false, false, pole_mat)
			_add_box(Vector3(lx + 1.0, 7.9, i + 12), Vector3(2.2, 0.28, 0.38), Color.WHITE, false, false, pole_mat)
			_add_box(Vector3(lx + 1.9, 7.7, i + 12), Vector3(0.75, 0.24, 0.55), Color.WHITE, false, false, lamp_mat)

func _build_alatau_mountains() -> void:
	var rock_mat := StandardMaterial3D.new()
	rock_mat.albedo_color = Color(0.26, 0.31, 0.40)
	rock_mat.roughness = 0.94
	var snow_mat := StandardMaterial3D.new()
	snow_mat.albedo_color = Color(0.92, 0.95, 0.98)
	for i in range(22):
		var a: float = (float(i) / 22.0) * TAU
		var dist: float = 350.0 + float(i % 3) * 38.0
		var h: float = 70.0 + float((i * 37) % 68)
		var r: float = 54.0 + float((i * 23) % 30)
		var m := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 4.0; cm.bottom_radius = r; cm.height = h; cm.radial_segments = 8
		m.mesh = cm; m.material_override = rock_mat; m.position = Vector3(cos(a) * dist, h * 0.5 - 2.0, sin(a) * dist)
		add_child(m)

		var cap := MeshInstance3D.new()
		var sm := CylinderMesh.new()
		sm.top_radius = 1.5; sm.bottom_radius = r * 0.28; sm.height = 24.0; sm.radial_segments = 8
		cap.mesh = sm; cap.material_override = snow_mat; cap.position = Vector3(cos(a) * dist, h - 10.0, sin(a) * dist)
		add_child(cap)
