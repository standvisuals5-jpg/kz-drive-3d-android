extends Node3D

var sun_light: DirectionalLight3D
var world_env: WorldEnvironment
var sky_mat: ShaderMaterial
var glass_mats: Array[ShaderMaterial] = []
var night_lamp_mats: Array[StandardMaterial3D] = []
var flag_meshes: Array[MeshInstance3D] = []
var lamp_lights: Array[OmniLight3D] = []
var gps_beacon: MeshInstance3D
var gps_ring: MeshInstance3D

var sky_shader: Shader
var glass_shader: Shader
var neon_shader: Shader
var asphalt_shader: Shader
var terrain_shader: Shader
var mountain_shader: Shader
var plaza_shader: Shader

var player_car: Node3D
var player_char: Node3D
var arena_manager: Node3D
var audio_mgr: Node
var train_node: Node3D
var radar_dish_node: Node3D
var elapsed: float = 0.0
var _sky_timer: float = 0.0
var _mission_timer: float = 0.0
var _mat_cache: Dictionary = {}

func _ready() -> void:
	sky_shader = load("res://shaders/sky_kazakhstan.gdshader") as Shader
	glass_shader = load("res://shaders/skyscraper_glass.gdshader") as Shader
	neon_shader = load("res://shaders/neon_sign.gdshader") as Shader
	asphalt_shader = load("res://shaders/asphalt_pbr.gdshader") as Shader
	terrain_shader = load("res://shaders/terrain_steppe.gdshader") as Shader
	mountain_shader = load("res://shaders/mountain_alatau.gdshader") as Shader
	plaza_shader = load("res://shaders/plaza_tile.gdshader") as Shader

	GameState.building_colliders.clear()

	_setup_environment()
	_build_terrain_and_roads()
	_build_landmarks()
	_build_skyline()
	_build_trees_and_lamps()
	_build_alatau_mountains()
	_build_gps_beacon()

	audio_mgr = preload("res://scripts/audio_manager.gd").new()
	add_child(audio_mgr)

	var cam_rig := preload("res://scripts/camera_rig.gd").new()
	add_child(cam_rig)

	player_car = preload("res://scripts/player_car.gd").new()
	add_child(player_car)

	player_char = preload("res://scripts/player_character.gd").new()
	add_child(player_char)

	var npc_mgr := preload("res://scripts/npc_manager.gd").new()
	add_child(npc_mgr)

	var interior_mgr := preload("res://scripts/interior_builder.gd").new()
	add_child(interior_mgr)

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
	hud.npc_manager = npc_mgr
	hud.interior_builder = interior_mgr
	menu_ui.hud_controller = hud
	add_child(hud)

	GameState.settings_changed.connect(_apply_graphics_settings)
	_apply_graphics_settings()

func _setup_environment() -> void:
	sun_light = DirectionalLight3D.new()
	sun_light.shadow_enabled = true
	sun_light.shadow_blur = 1.6
	sun_light.shadow_bias = 0.04
	sun_light.directional_shadow_max_distance = 220.0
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
	env.tonemap_exposure = 1.05
	env.glow_enabled = true
	env.glow_intensity = 0.58
	env.glow_bloom = 0.16
	env.glow_hdr_threshold = 0.95
	env.fog_enabled = true
	env.fog_density = 0.0022
	env.fog_aerial_perspective = 0.4
	world_env.environment = env
	add_child(world_env)

func _apply_graphics_settings() -> void:
	var q: int = int(GameState.settings.get("graphics_quality", 2))
	var shadow_q: int = int(GameState.settings.get("shadow_quality", q))
	var msaa_q: int = int(GameState.settings.get("msaa_level", 1 if q >= 2 else 0))
	var r_scale: float = clampf(float(GameState.settings.get("render_scale", 1.0)), 0.6, 1.0)
	var fps_cap: int = int(GameState.settings.get("fps_cap", 60))
	var draw_dist: float = clampf(float(GameState.settings.get("draw_distance", 240.0)), 100.0, 500.0)
	var bloom_on: bool = bool(GameState.settings.get("bloom_enabled", q >= 1))
	var fog_on: bool = bool(GameState.settings.get("fog_enabled", q >= 1))

	sun_light.shadow_enabled = (shadow_q >= 1)
	sun_light.directional_shadow_max_distance = 200.0 if shadow_q >= 3 else (145.0 if shadow_q == 2 else 85.0)
	world_env.environment.glow_enabled = bloom_on
	world_env.environment.fog_enabled = fog_on
	world_env.environment.fog_aerial_perspective = clampf(0.25 + (draw_dist - 100.0) / 800.0, 0.2, 0.6)
	sky_mat.set_shader_parameter("cloud_density", 0.68 if q >= 3 else (0.56 if q == 2 else (0.34 if q == 1 else 0.0)))

	var vp: Viewport = get_viewport()
	if vp != null:
		vp.scaling_3d_scale = r_scale
		match msaa_q:
			0: vp.msaa_3d = Viewport.MSAA_DISABLED
			1: vp.msaa_3d = Viewport.MSAA_2X
			_: vp.msaa_3d = Viewport.MSAA_4X
		var cam: Camera3D = vp.get_camera_3d()
		if cam != null:
			cam.far = maxf(650.0, draw_dist * 2.2)

	Engine.max_fps = fps_cap
	for l in lamp_lights:
		l.visible = (q >= 1) and GameState.is_night_time()

func _process(delta: float) -> void:
	elapsed += delta
	_update_dynamic_day_night()
	_update_gps_beacon()
	for i in range(flag_meshes.size()):
		flag_meshes[i].rotation.y = sin(elapsed * 2.8 + float(i) * 1.4) * 0.22
	if is_instance_valid(train_node):
		train_node.position.x += delta * 26.0
		if train_node.position.x > 250.0:
			train_node.position.x = -250.0
	if is_instance_valid(radar_dish_node):
		radar_dish_node.rotation.y += delta * 0.9

func _update_dynamic_day_night() -> void:
	var weather_mode: int = int(GameState.settings.get("weather_mode", 0))
	# 0=Auto, 1=Clear Day, 2=Steppe Dust, 3=Rain/Overcast, 4=Sunset, 5=Night
	var t: float = GameState.day_progress
	if weather_mode == 1:
		t = 0.48
	elif weather_mode == 4:
		t = 0.74
	elif weather_mode == 5:
		t = 0.04
	var sun_elev: float = sin((t - 0.25) * TAU) # -1 midnight, +1 noon
	var sun_ang_x: float = clamp(-sun_elev * 68.0, -76.0, 18.0)
	sun_light.rotation_degrees = Vector3(sun_ang_x, t * 360.0 + 38.0, 0.0)
	var sun_dir := Vector3(sin(t * TAU), max(sun_elev, -0.35), cos(t * TAU)).normalized()
	sky_mat.set_shader_parameter("sun_direction", sun_dir)

	var day_f: float = clamp((sun_elev + 0.10) / 0.52, 0.0, 1.0)
	var sunset_f: float = clamp(1.0 - abs(sun_elev - 0.08) / 0.26, 0.0, 1.0)
	var night_f: float = clamp(1.0 - (sun_elev + 0.16) / 0.34, 0.0, 1.0)

	var sky_top: Color = Color(0.04, 0.07, 0.18).lerp(Color(0.06, 0.34, 0.78), day_f).lerp(Color(0.20, 0.11, 0.36), sunset_f * 0.62)
	var sky_hor: Color = Color(0.11, 0.16, 0.34).lerp(Color(0.70, 0.87, 0.99), day_f).lerp(Color(0.99, 0.48, 0.20), sunset_f * 0.85)
	var sun_col: Color = Color(0.64, 0.76, 1.0).lerp(Color(1.0, 0.96, 0.86), day_f).lerp(Color(1.0, 0.58, 0.26), sunset_f * 0.85)
	var extra_fog: float = 0.0

	if weather_mode == 2: # Steppe golden dust
		sky_hor = sky_hor.lerp(Color(0.84, 0.66, 0.38), 0.72)
		sky_top = sky_top.lerp(Color(0.58, 0.46, 0.28), 0.45)
		extra_fog = 0.0042
	elif weather_mode == 3: # Almaty rain / overcast
		sky_hor = sky_hor.lerp(Color(0.42, 0.48, 0.56), 0.78)
		sky_top = sky_top.lerp(Color(0.24, 0.29, 0.38), 0.72)
		day_f *= 0.58
		extra_fog = 0.0032

	sky_mat.set_shader_parameter("sky_top_color", sky_top)
	sky_mat.set_shader_parameter("sky_horizon_color", sky_hor)
	sky_mat.set_shader_parameter("sun_color", sun_col)
	sky_mat.set_shader_parameter("night_factor", night_f)
	sky_mat.set_shader_parameter("sunset_factor", sunset_f)

	sun_light.light_color = sun_col
	sun_light.light_energy = lerp(0.58, 1.38, day_f)
	var env: Environment = world_env.environment
	env.ambient_light_color = Color(0.28, 0.36, 0.58).lerp(Color(0.58, 0.68, 0.82), day_f).lerp(Color(0.68, 0.42, 0.32), sunset_f * 0.35)
	env.ambient_light_energy = lerp(0.82, 0.76, day_f)
	env.tonemap_exposure = lerp(1.18, 1.05, day_f)
	env.fog_light_color = sky_hor
	env.fog_density = lerp(0.0014, 0.0022, sunset_f * 0.5 + night_f * 0.3) + extra_fog

	var win_em: float = lerp(0.22, 1.85, night_f + sunset_f * 0.48)
	for gm in glass_mats:
		gm.set_shader_parameter("emission_strength", win_em)

	var lamp_power: float = lerp(0.55, 2.65, night_f + sunset_f * 0.4)
	for lm in night_lamp_mats:
		lm.albedo_color = Color(1.0, 0.90, 0.62) * lamp_power

	var show_lights: bool = int(GameState.settings.get("graphics_quality", 2)) >= 1 and (night_f > 0.20 or sunset_f > 0.35)
	var active_p: Vector3 = GameState.get_active_position()
	for l in lamp_lights:
		var near_player: bool = active_p.distance_squared_to(l.position) < 9500.0
		l.visible = show_lights and near_player
		l.light_energy = lerp(0.0, 2.6, clamp(night_f + sunset_f * 0.45, 0.0, 1.0))

func _build_gps_beacon() -> void:
	gps_beacon = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.2
	cm.bottom_radius = 1.9
	cm.height = 64.0
	gps_beacon.mesh = cm
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.albedo_color = Color(1.0, 0.82, 0.18, 0.22)
	gps_beacon.material_override = bm
	add_child(gps_beacon)

	gps_ring = MeshInstance3D.new()
	var rm := TorusMesh.new()
	rm.inner_radius = 3.2
	rm.outer_radius = 3.9
	gps_ring.mesh = rm
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.albedo_color = Color(1.0, 0.84, 0.18) * 1.8
	gps_ring.material_override = rmat
	add_child(gps_ring)

func _update_gps_beacon() -> void:
	var target: Vector3 = GameState.get_gps_target_pos()
	var show_b: bool = GameState.game_started and not GameState.arena_active
	gps_beacon.visible = show_b
	gps_ring.visible = show_b
	if show_b:
		gps_beacon.position = Vector3(target.x, 32.0, target.z)
		gps_ring.position = Vector3(target.x, 0.45 + sin(elapsed * 4.0) * 0.18, target.z)
		var pulse_s: float = 1.0 + sin(elapsed * 3.5) * 0.12
		gps_ring.scale = Vector3(pulse_s, 1.0, pulse_s)

func _add_box(pos: Vector3, size: Vector3, col: Color, emissive: bool = false, register_collider: bool = false, mat_override: Material = null, shadow: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	if mat_override != null:
		mi.material_override = mat_override
	else:
		var mkey: String = "%s|%s" % [col.to_html(true), str(emissive)]
		var mat: StandardMaterial3D
		if _mat_cache.has(mkey):
			mat = _mat_cache[mkey]
		else:
			mat = StandardMaterial3D.new()
			mat.albedo_color = col
			mat.roughness = 0.62
			if emissive:
				mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				mat.albedo_color = col * 1.5
			_mat_cache[mkey] = mat
		mi.material_override = mat
	mi.position = pos
	if shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mi)
	if register_collider:
		GameState.building_colliders.append({"x": pos.x, "z": pos.z, "hx": size.x * 0.5 + 0.3, "hz": size.z * 0.5 + 0.3})
	return mi

func _add_sign(pos: Vector3, text_str: String, col: Color, rot_y: float = 0.0, font_sz: int = 56, px_sz: float = 0.045) -> Label3D:
	var lbl := Label3D.new()
	lbl.text = text_str
	lbl.modulate = col
	lbl.font_size = font_sz
	lbl.pixel_size = px_sz
	lbl.outline_size = 10
	lbl.outline_modulate = Color(0.02, 0.04, 0.08, 0.92)
	lbl.position = pos
	lbl.rotation.y = rot_y
	add_child(lbl)
	return lbl

func _neon_mat(col: Color, intensity: float = 1.65) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = neon_shader
	m.set_shader_parameter("neon_color", col)
	m.set_shader_parameter("intensity", intensity)
	return m

func _add_multimesh(mesh: Mesh, mat: Material, transforms: Array[Transform3D], shadow: bool = false) -> MultiMeshInstance3D:
	var mmi := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	return mmi

func _build_terrain_and_roads() -> void:
	# Vast golden-green Kazakh steppe
	var steppe_mat := ShaderMaterial.new()
	steppe_mat.shader = terrain_shader
	steppe_mat.set_shader_parameter("grass_color_a", Color(0.45, 0.43, 0.27))
	steppe_mat.set_shader_parameter("grass_color_b", Color(0.58, 0.52, 0.33))
	steppe_mat.set_shader_parameter("tile_scale", 38.0)
	_add_box(Vector3(0, -0.5, 0), Vector3(1350, 1.0, 1350), Color.WHITE, false, false, steppe_mat)

	# Lush city park turf
	var lawn_mat := ShaderMaterial.new()
	lawn_mat.shader = terrain_shader
	lawn_mat.set_shader_parameter("grass_color_a", Color(0.20, 0.39, 0.18))
	lawn_mat.set_shader_parameter("grass_color_b", Color(0.30, 0.48, 0.22))
	lawn_mat.set_shader_parameter("tile_scale", 24.0)
	_add_box(Vector3(0, -0.44, 0), Vector3(360, 1.0, 360), Color.WHITE, false, false, lawn_mat)

	# Paved city block sidewalks batched via MultiMeshInstance3D
	var plaza_mat := ShaderMaterial.new()
	plaza_mat.shader = plaza_shader
	plaza_mat.set_shader_parameter("scale_uv", Vector2(14.0, 14.0))
	var curb_mat := StandardMaterial3D.new()
	curb_mat.albedo_color = Color(0.44, 0.47, 0.52)
	curb_mat.roughness = 0.85

	var curb_xf: Array[Transform3D] = []
	var plaza_xf: Array[Transform3D] = []
	for bx in [-150, -90, -30, 30, 90, 150]:
		for bz in [-150, -90, -30, 30, 90, 150]:
			curb_xf.append(Transform3D(Basis(), Vector3(bx, 0.04, bz)))
			plaza_xf.append(Transform3D(Basis(), Vector3(bx, 0.095, bz)))
	var curb_mesh := BoxMesh.new(); curb_mesh.size = Vector3(44.2, 0.10, 44.2)
	var plaza_mesh := BoxMesh.new(); plaza_mesh.size = Vector3(42.8, 0.04, 42.8)
	_add_multimesh(curb_mesh, curb_mat, curb_xf)
	_add_multimesh(plaza_mesh, plaza_mat, plaza_xf)

	# Road segments batched via MultiMeshInstance3D (zero Z-fighting, minimal draw calls!)
	var road_mat_z := ShaderMaterial.new()
	road_mat_z.shader = asphalt_shader
	road_mat_z.set_shader_parameter("dashed_z", true)
	road_mat_z.set_shader_parameter("is_intersection", false)

	var road_mat_x := ShaderMaterial.new()
	road_mat_x.shader = asphalt_shader
	road_mat_x.set_shader_parameter("dashed_z", false)
	road_mat_x.set_shader_parameter("is_intersection", false)

	var cross_mat := ShaderMaterial.new()
	cross_mat.shader = asphalt_shader
	cross_mat.set_shader_parameter("is_intersection", true)

	var cross_xf: Array[Transform3D] = []
	var rz_xf: Array[Transform3D] = []
	var rx_xf: Array[Transform3D] = []
	for c in GameState.ROAD_COORDS:
		for d in GameState.ROAD_COORDS:
			cross_xf.append(Transform3D(Basis(), Vector3(c, 0.048, d)))
		for s in [-150.0, -90.0, -30.0, 30.0, 90.0, 150.0]:
			rz_xf.append(Transform3D(Basis(), Vector3(c, 0.046, s)))
			rx_xf.append(Transform3D(Basis(), Vector3(s, 0.046, c)))

	var cross_mesh := BoxMesh.new(); cross_mesh.size = Vector3(16.0, 0.08, 16.0)
	var rz_mesh := BoxMesh.new(); rz_mesh.size = Vector3(16.0, 0.08, 44.0)
	var rx_mesh := BoxMesh.new(); rx_mesh.size = Vector3(44.0, 0.08, 16.0)
	_add_multimesh(cross_mesh, cross_mat, cross_xf)
	_add_multimesh(rz_mesh, road_mat_z, rz_xf)
	_add_multimesh(rx_mesh, road_mat_x, rx_xf)

	# Connector road to Dangerous Arena
	var plain_road := StandardMaterial3D.new()
	plain_road.albedo_color = Color(0.11, 0.13, 0.17)
	plain_road.roughness = 0.72
	_add_box(Vector3(145, 0.044, 120), Vector3(54, 0.08, 16), Color.WHITE, false, false, plain_road)
	_add_box(Vector3(165, 0.044, 132), Vector3(18, 0.08, 48), Color.WHITE, false, false, plain_road)

func _build_landmarks() -> void:
	var marble := StandardMaterial3D.new()
	marble.albedo_color = Color(0.93, 0.94, 0.97)
	marble.roughness = 0.24
	marble.metallic = 0.10

	var granite_plaza := ShaderMaterial.new()
	granite_plaza.shader = plaza_shader
	granite_plaza.set_shader_parameter("tile_a", Color(0.86, 0.84, 0.80))
	granite_plaza.set_shader_parameter("tile_b", Color(0.76, 0.75, 0.72))
	granite_plaza.set_shader_parameter("grout_color", Color(0.50, 0.48, 0.45))
	granite_plaza.set_shader_parameter("scale_uv", Vector2(18.0, 18.0))

	# === 1. BAITEREK MONUMENT & PLAZA (0, 0) ===
	var plaza := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 27.5; pm.bottom_radius = 28.5; pm.height = 0.34; pm.radial_segments = 32
	plaza.mesh = pm; plaza.material_override = granite_plaza; plaza.position = Vector3(0, 0.15, 0)
	add_child(plaza)

	# Glowing turquoise circular fountain ring
	var water := MeshInstance3D.new()
	var wm := CylinderMesh.new()
	wm.top_radius = 12.2; wm.bottom_radius = 12.2; wm.height = 0.18; wm.radial_segments = 32
	water.mesh = wm
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(0.10, 0.68, 0.92, 0.85)
	wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wmat.roughness = 0.06; wmat.metallic = 0.45
	water.material_override = wmat; water.position = Vector3(0, 0.36, 0)
	add_child(water)

	var pedestal := MeshInstance3D.new()
	var pdm := CylinderMesh.new()
	pdm.top_radius = 7.4; pdm.bottom_radius = 9.4; pdm.height = 3.2; pdm.radial_segments = 24
	pedestal.mesh = pdm; pedestal.material_override = marble; pedestal.position = Vector3(0, 1.8, 0)
	pedestal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(pedestal)

	var shaft := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 1.6; sm.bottom_radius = 2.6; sm.height = 35.0; sm.radial_segments = 20
	shaft.mesh = sm; shaft.material_override = marble; shaft.position = Vector3(0, 17.5, 0)
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(shaft)

	# Decorative flared lattice ribs
	var rib_gold := _neon_mat(Color(1.0, 0.82, 0.24), 1.3)
	for i in range(14):
		var a: float = (float(i) / 14.0) * TAU
		var r1 := _add_box(Vector3(cos(a) * 2.9, 13.0, sin(a) * 2.9), Vector3(0.45, 22.0, 0.45), Color.WHITE, false, false, marble, true)
		r1.rotation.y = -a
		var r2 := _add_box(Vector3(cos(a) * 4.9, 29.0, sin(a) * 4.9), Vector3(0.44, 15.0, 0.44), Color.WHITE, false, false, marble)
		r2.rotation.y = -a
		var r3 := _add_box(Vector3(cos(a) * 6.8, 37.5, sin(a) * 6.8), Vector3(0.36, 8.0, 0.36), Color.WHITE, false, false, rib_gold)
		r3.rotation.y = -a

	var orb := MeshInstance3D.new()
	var om := SphereMesh.new()
	om.radius = 6.4; om.height = 12.8; om.radial_segments = 32; om.rings = 20
	orb.mesh = om
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.83, 0.16)
	gold.metallic = 0.96; gold.roughness = 0.08
	gold.emission_enabled = true; gold.emission = Color(0.96, 0.72, 0.10); gold.emission_energy_multiplier = 0.55
	orb.material_override = gold; orb.position = Vector3(0, 39.2, 0)
	add_child(orb)
	_add_sign(Vector3(0, 6.2, 23.0), "БАЙТЕРЕК", Color(1.0, 0.86, 0.30), 0.0, 56, 0.05)

	# Kazakhstani flag poles framing Baiterek entrance
	var kz_blue := StandardMaterial3D.new()
	kz_blue.albedo_color = Color(0.0, 0.68, 0.80)
	kz_blue.cull_mode = BaseMaterial3D.CULL_DISABLED
	var pole_steel := StandardMaterial3D.new()
	pole_steel.albedo_color = Color(0.82, 0.85, 0.90)
	pole_steel.metallic = 0.85; pole_steel.roughness = 0.25
	for fx in [-11.5, 11.5]:
		_add_box(Vector3(fx, 6.5, 22.0), Vector3(0.24, 13.0, 0.24), Color.WHITE, false, false, pole_steel)
		var flag := MeshInstance3D.new()
		var fm := BoxMesh.new()
		fm.size = Vector3(4.2, 2.2, 0.08)
		flag.mesh = fm; flag.material_override = kz_blue
		flag.position = Vector3(fx + 2.1, 11.8, 22.0)
		add_child(flag)
		flag_meshes.append(flag)
	GameState.building_colliders.append({"x": 0.0, "z": 0.0, "hx": 7.6, "hz": 7.6})

	# === 2. AUTOSALON KZ MOTORS (30, 0, 82) ===
	var showroom_glass := StandardMaterial3D.new()
	showroom_glass.albedo_color = Color(0.18, 0.56, 0.82, 0.58)
	showroom_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	showroom_glass.metallic = 0.85; showroom_glass.roughness = 0.08

	_add_box(Vector3(30, 4.8, 88), Vector3(28, 9.6, 16), Color(0.12, 0.16, 0.24), false, true, null, true)
	_add_box(Vector3(30, 3.8, 79.8), Vector3(24, 6.8, 0.3), Color.WHITE, false, false, showroom_glass)
	_add_box(Vector3(30, 9.8, 86), Vector3(30, 0.9, 20), Color.WHITE, false, false, _neon_mat(Color(0.14, 0.88, 1.0), 1.7))
	# Showroom canopy & parking lot stripes
	_add_box(Vector3(30, 6.6, 75), Vector3(26, 0.55, 8.5), Color(0.16, 0.20, 0.28), false, false, null, true)
	for px in [19.0, 26.0, 34.0, 41.0]:
		_add_box(Vector3(px, 0.12, 70.0), Vector3(0.25, 0.04, 6.8), Color(0.95, 0.96, 0.98))
	_add_sign(Vector3(30, 11.4, 79.5), "АВТОСАЛОН KZ MOTORS", Color(0.32, 0.92, 1.0), PI, 52, 0.048)

	# === 3. KHAN SHATYR (0, -156) ===
	var tent := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 2.0; tm.bottom_radius = 25.0; tm.height = 38.0; tm.radial_segments = 28
	tent.mesh = tm
	var tmat := StandardMaterial3D.new()
	tmat.albedo_color = Color(0.76, 0.91, 1.0, 0.90)
	tmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tmat.metallic = 0.28; tmat.roughness = 0.16
	tent.material_override = tmat; tent.position = Vector3(0, 19.0, -156)
	tent.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(tent)
	# Warm glowing inner atrium core
	var core := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.0; cm.bottom_radius = 11.0; cm.height = 24.0
	core.mesh = cm; core.material_override = _neon_mat(Color(1.0, 0.80, 0.36), 1.15)
	core.position = Vector3(0, 12.0, -156)
	add_child(core)
	for ry in [8.5, 19.5, 30.0]:
		var ring := MeshInstance3D.new()
		var rm := TorusMesh.new()
		rm.inner_radius = 19.2 if ry < 12.0 else (12.2 if ry < 24.0 else 5.8)
		rm.outer_radius = rm.inner_radius + 0.55
		ring.mesh = rm; ring.material_override = _neon_mat(Color(0.24, 0.84, 1.0) if ry < 22.0 else Color(1.0, 0.82, 0.22))
		ring.position = Vector3(0, ry, -156)
		add_child(ring)
	_add_sign(Vector3(0, 9.0, -130.0), "ХАН ШАТЫР", Color(0.45, 0.88, 1.0), 0.0, 60, 0.05)
	GameState.building_colliders.append({"x": 0.0, "z": -156.0, "hx": 22.5, "hz": 22.5})

	# === 4. PC CLUB CYBER KZ (-90, -30) ===
	_add_box(Vector3(-90, 5.8, -30), Vector3(26, 11.6, 20), Color(0.08, 0.10, 0.17), false, true, null, true)
	_add_box(Vector3(-90, 11.8, -30), Vector3(27.0, 0.8, 21.0), Color.WHITE, false, false, _neon_mat(Color(0.08, 0.94, 1.0)))
	_add_box(Vector3(-90, 6.2, -19.7), Vector3(20, 2.6, 0.45), Color.WHITE, false, false, _neon_mat(Color(0.92, 0.26, 1.0)))
	_add_box(Vector3(-90, 2.0, -19.6), Vector3(4.2, 3.8, 0.45), Color.WHITE, false, false, showroom_glass)
	_add_box(Vector3(-90, 4.1, -18.4), Vector3(6.0, 0.45, 3.0), Color(0.12, 0.16, 0.24))
	for wx in [-99, -94, -86, -81]:
		_add_box(Vector3(wx, 2.5, -19.8), Vector3(3.2, 3.2, 0.25), Color.WHITE, false, false, _neon_mat(Color(0.08, 0.82, 1.0)))
	_add_sign(Vector3(-90, 13.6, -19.5), "CYBER KZ 24/7 • ВХОД", Color(0.24, 0.96, 1.0), 0.0, 56, 0.048)

	# === 5. TRC MEGA PARK (90, -30) ===
	_add_box(Vector3(90, 9.8, -30), Vector3(32, 19.6, 26), Color(0.86, 0.89, 0.94), false, true, null, true)
	_add_box(Vector3(90, 19.8, -30), Vector3(33.2, 1.2, 27.2), Color.WHITE, false, false, _neon_mat(Color(0.58, 0.34, 1.0)))
	_add_box(Vector3(90, 8.8, -16.7), Vector3(22, 5.2, 0.45), Color.WHITE, false, false, _neon_mat(Color(0.20, 0.80, 1.0)))
	_add_box(Vector3(90, 4.0, -13.2), Vector3(16, 0.6, 7.0), Color(0.14, 0.60, 0.92))
	_add_box(Vector3(90, 2.1, -16.6), Vector3(6.4, 4.2, 0.45), Color.WHITE, false, false, showroom_glass)
	for px in [83.0, 97.0]:
		_add_box(Vector3(px, 2.0, -11.0), Vector3(0.7, 4.0, 0.7), Color(0.92, 0.94, 0.98))
	_add_sign(Vector3(90, 21.8, -16.4), "MEGA PARK • ТЮНИНГ", Color(0.84, 0.72, 1.0), 0.0, 54, 0.048)

	# === 6. VIP CLUB ALMATY NIGHT (-90, 90) ===
	_add_box(Vector3(-90, 6.8, 90), Vector3(26, 13.6, 24), Color(0.07, 0.07, 0.11), false, true, null, true)
	_add_box(Vector3(-90, 13.8, 90), Vector3(27.0, 0.9, 25.0), Color.WHITE, false, false, _neon_mat(Color(1.0, 0.24, 0.64)))
	_add_box(Vector3(-90, 8.6, 77.7), Vector3(16, 2.2, 0.45), Color.WHITE, false, false, _neon_mat(Color(0.72, 0.24, 1.0)))
	_add_box(Vector3(-90, 2.1, 77.6), Vector3(4.6, 4.0, 0.45), Color.WHITE, false, false, showroom_glass)
	_add_box(Vector3(-90, 0.11, 74.5), Vector3(4.8, 0.08, 6.2), Color(0.76, 0.08, 0.16))
	_add_sign(Vector3(-90, 15.6, 77.5), "ALMATY NIGHT VIP • ВХОД", Color(1.0, 0.48, 0.82), PI, 52, 0.048)

	# === 7. CSON FINE TERMINAL (30, 30) ===
	_add_box(Vector3(30, 3.8, 30), Vector3(14, 7.6, 12), Color(0.86, 0.98, 0.90), false, true, null, true)
	_add_box(Vector3(30, 7.8, 30), Vector3(14.8, 0.8, 12.8), Color.WHITE, false, false, _neon_mat(Color(0.18, 0.92, 0.48)))
	_add_box(Vector3(30, 2.0, 23.7), Vector3(4.4, 3.8, 0.4), Color.WHITE, false, false, showroom_glass)
	_add_box(Vector3(30, 4.2, 22.4), Vector3(7.0, 0.45, 2.8), Color(0.12, 0.56, 0.42))
	_add_sign(Vector3(30, 9.6, 23.6), "ЦОН • ШТРАФЫ • ВХОД", Color(0.36, 0.98, 0.60), PI, 50, 0.042)

	# === 7B. DUKEN 24/7 FOOD STORE (-30, 30) ===
	_add_box(Vector3(-30, 3.6, 30), Vector3(16, 7.2, 13), Color(0.92, 0.90, 0.84), false, true, null, true)
	_add_box(Vector3(-30, 7.4, 30), Vector3(16.8, 0.8, 13.8), Color.WHITE, false, false, _neon_mat(Color(0.24, 0.94, 0.46)))
	_add_box(Vector3(-30, 2.0, 23.2), Vector3(5.2, 3.6, 0.4), Color.WHITE, false, false, showroom_glass)
	_add_box(Vector3(-30, 4.1, 21.8), Vector3(11.0, 0.5, 3.2), Color(0.14, 0.64, 0.34))
	_add_box(Vector3(-30, 4.4, 20.3), Vector3(11.0, 0.35, 0.35), Color.WHITE, false, false, _neon_mat(Color(1.0, 0.80, 0.22)))
	_add_sign(Vector3(-30, 9.2, 23.1), "ДҮКЕН 24/7 • ЕДА", Color(0.36, 1.0, 0.54), PI, 50, 0.044)

	# === 8. DANGEROUS ARENA DALA (165, 145) ===
	var floor_a := MeshInstance3D.new()
	var fm := CylinderMesh.new()
	fm.top_radius = GameState.ARENA_RADIUS + 2.5; fm.bottom_radius = GameState.ARENA_RADIUS + 2.5; fm.height = 0.26; fm.radial_segments = 32
	floor_a.mesh = fm
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.11, 0.13, 0.18); fmat.roughness = 0.50
	floor_a.material_override = fmat
	floor_a.position = GameState.ARENA_CENTER + Vector3(0, 0.08, 0)
	add_child(floor_a)

	for i in range(24):
		if i in [13, 14, 15]: continue
		var a: float = (float(i) / 24.0) * TAU
		var wx: float = GameState.ARENA_CENTER.x + cos(a) * GameState.ARENA_RADIUS
		var wz: float = GameState.ARENA_CENTER.z + sin(a) * GameState.ARENA_RADIUS
		var is_org: bool = (i % 2 == 0)
		var wall := _add_box(Vector3(wx, 2.8, wz), Vector3(10.5, 5.6, 3.0), Color(0.98, 0.46, 0.10) if is_org else Color(0.12, 0.12, 0.16), is_org)
		wall.rotation.y = -a + PI * 0.5
		if i % 4 == 0:
			_add_box(Vector3(wx, 10.5, wz), Vector3(1.1, 13.0, 1.1), Color(0.30, 0.34, 0.42))
			_add_box(Vector3(wx, 17.5, wz), Vector3(3.2, 1.6, 1.6), Color.WHITE, false, false, _neon_mat(Color(1.0, 0.65, 0.22)))
	_add_sign(Vector3(165, 16.0, 100.0), "АРЕНА ДАЛА", Color(1.0, 0.58, 0.20), PI, 68, 0.06)

func _build_kazakhstan_infrastructure() -> void:
	# Shared materials for mobile performance
	var steel_mat := StandardMaterial3D.new()
	steel_mat.albedo_color = Color(0.55, 0.60, 0.66)
	steel_mat.metallic = 0.72; steel_mat.roughness = 0.38
	var blue_sign := StandardMaterial3D.new()
	blue_sign.albedo_color = Color(0.06, 0.36, 0.72)
	blue_sign.roughness = 0.45
	var green_mat := StandardMaterial3D.new()
	green_mat.albedo_color = Color(0.10, 0.58, 0.38)
	green_mat.roughness = 0.42
	var rail_bed := StandardMaterial3D.new()
	rail_bed.albedo_color = Color(0.32, 0.29, 0.26)
	rail_bed.roughness = 0.94
	var sleeper_mat := StandardMaterial3D.new()
	sleeper_mat.albedo_color = Color(0.24, 0.17, 0.12)
	var canyon_mat := StandardMaterial3D.new()
	canyon_mat.albedo_color = Color(0.72, 0.36, 0.20)
	canyon_mat.roughness = 0.90
	var concrete_mat := StandardMaterial3D.new()
	concrete_mat.albedo_color = Color(0.78, 0.80, 0.84)
	concrete_mat.roughness = 0.72

	# 1. National Highway Gantries (KAZ01 / KAZ02 / KAZ08 / WE-WC) & Extension Roads
	var hwy_mat := StandardMaterial3D.new()
	hwy_mat.albedo_color = Color(0.14, 0.16, 0.20)
	hwy_mat.roughness = 0.76
	_add_box(Vector3(0, 0.044, -225), Vector3(18, 0.08, 76), Color.WHITE, false, false, hwy_mat)
	_add_box(Vector3(-225, 0.044, 0), Vector3(76, 0.08, 18), Color.WHITE, false, false, hwy_mat)
	_add_box(Vector3(225, 0.044, 0), Vector3(76, 0.08, 18), Color.WHITE, false, false, hwy_mat)
	_add_box(Vector3(0, 0.044, 225), Vector3(18, 0.08, 76), Color.WHITE, false, false, hwy_mat)

	var gantries: Array[Dictionary] = [
		{"pos": Vector3(0, 0, -198), "rot": 0.0, "label": "KAZ02  АСТАНА ← → КОКШЕТАУ (M36)"},
		{"pos": Vector3(0, 0, 198), "rot": PI, "label": "KAZ01  АСТАНА – КАРАГАНДА – АЛМАТЫ"},
		{"pos": Vector3(-198, 0, 0), "rot": PI * 0.5, "label": "KAZ06  АКТОБЕ • УРАЛЬСК • АТЫРАУ"},
		{"pos": Vector3(198, 0, 0), "rot": -PI * 0.5, "label": "WE–WC  ШЫМКЕНТ • ТАРАЗ • ХОРГОС"},
	]
	for g in gantries:
		var gp: Vector3 = g["pos"]
		var rot: float = float(g["rot"])
		var basis := Basis(Vector3.UP, rot)
		var left_p: Vector3 = gp + basis * Vector3(-10.5, 4.8, 0)
		var right_p: Vector3 = gp + basis * Vector3(10.5, 4.8, 0)
		_add_box(left_p, Vector3(0.65, 9.6, 0.65), Color.WHITE, false, true, steel_mat)
		_add_box(right_p, Vector3(0.65, 9.6, 0.65), Color.WHITE, false, true, steel_mat)
		var bar := _add_box(gp + Vector3(0, 9.0, 0), Vector3(22.0, 0.65, 0.65), Color.WHITE, false, false, steel_mat)
		bar.rotation.y = rot
		var board := _add_box(gp + Vector3(0, 9.2, 0), Vector3(15.6, 2.3, 0.25), Color.WHITE, false, false, blue_sign)
		board.rotation.y = rot
		var sign_off: Vector3 = basis * Vector3(0, 9.2, 0.28)
		_add_sign(gp + sign_off, str(g["label"]), Color(0.98, 0.99, 1.0), rot, 36, 0.036)

	# 2. Turksib / Trans-Kazakhstan Railway Corridor & Moving Train Prop (Z = -194)
	_add_box(Vector3(0, 0.06, -194), Vector3(540, 0.14, 7.6), Color.WHITE, false, false, rail_bed)
	for rz in [-195.2, -192.8]:
		_add_box(Vector3(0, 0.24, rz), Vector3(540, 0.16, 0.18), Color.WHITE, false, false, steel_mat)
	var sl_xf: Array[Transform3D] = []
	for sx in range(-250, 251, 3):
		sl_xf.append(Transform3D(Basis(), Vector3(float(sx), 0.16, -194.0)))
	var sl_mesh := BoxMesh.new(); sl_mesh.size = Vector3(0.45, 0.10, 4.2)
	_add_multimesh(sl_mesh, sleeper_mat, sl_xf)

	# Stylized Talgo/KZ passenger train cruising along north corridor
	train_node = Node3D.new()
	train_node.position = Vector3(-120.0, 0.0, -194.0)
	add_child(train_node)
	var loco_mat := StandardMaterial3D.new()
	loco_mat.albedo_color = Color(0.06, 0.44, 0.78); loco_mat.metallic = 0.45; loco_mat.roughness = 0.28
	var car_mat := StandardMaterial3D.new()
	car_mat.albedo_color = Color(0.88, 0.91, 0.95); car_mat.roughness = 0.32
	for c_idx in range(5):
		var c_mesh := MeshInstance3D.new()
		var cb := BoxMesh.new(); cb.size = Vector3(13.2 if c_idx == 0 else 12.6, 3.6, 2.8)
		c_mesh.mesh = cb
		c_mesh.material_override = loco_mat if c_idx == 0 else car_mat
		c_mesh.position = Vector3(-float(c_idx) * 14.2, 2.1, 0.0)
		train_node.add_child(c_mesh)
		var stripe := MeshInstance3D.new()
		var sb := BoxMesh.new(); sb.size = Vector3(12.2, 0.48, 2.88)
		stripe.mesh = sb
		stripe.material_override = _neon_mat(Color(1.0, 0.80, 0.18), 1.1)
		stripe.position = Vector3(-float(c_idx) * 14.2, 2.9, 0.0)
		train_node.add_child(stripe)

	# 3. Stylized Fuel & Service Stations (QAZAQ FUEL — original non-trademarked branding)
	var fuel_locs: Array[Vector3] = [
		Vector3(-60, 0, -95), Vector3(60, 0, -95), Vector3(-135, 0, 60), Vector3(125, 0, -90)
	]
	for fl in fuel_locs:
		_add_box(fl + Vector3(0, 4.9, 0), Vector3(14.5, 0.85, 8.2), Color.WHITE, false, false, green_mat, true)
		_add_box(fl + Vector3(0, 5.4, 0), Vector3(14.8, 0.25, 8.5), Color.WHITE, false, false, _neon_mat(Color(0.24, 0.96, 0.62), 1.3))
		for px in [-5.8, 5.8]:
			_add_box(fl + Vector3(px, 2.4, 0), Vector3(0.7, 4.8, 0.7), Color.WHITE, false, true, concrete_mat)
		for bx in [-2.6, 2.6]:
			_add_box(fl + Vector3(bx, 1.1, 0), Vector3(1.1, 2.2, 0.7), Color(0.92, 0.94, 0.96))
		_add_sign(fl + Vector3(0, 6.4, 4.2), "АЗС • QAZAQ FUEL", Color(0.32, 1.0, 0.66), 0.0, 38, 0.036)

	# 4. City Bus Stops ("AYALDAMA") along main boulevards
	var stop_pos: Array[Vector3] = [
		Vector3(-60, 0, 30), Vector3(60, 0, 30), Vector3(0, 0, 90), Vector3(0, 0, -90), Vector3(-60, 0, -30)
	]
	for sp in stop_pos:
		_add_box(sp + Vector3(10.2, 2.6, 0), Vector3(2.8, 0.22, 6.2), Color.WHITE, false, false, blue_sign)
		_add_box(sp + Vector3(11.3, 1.3, 0), Vector3(0.18, 2.5, 5.8), Color(0.18, 0.24, 0.34))
		_add_sign(sp + Vector3(10.2, 3.3, 0), "AYALDAMA", Color(0.95, 0.98, 1.0), -PI * 0.5, 28, 0.03)

	# 5. Regional Airport Silhouette (Control Tower + Rotating Radar + Hangar + Runway)
	var ap_base := Vector3(-265, 0, -145)
	_add_box(ap_base + Vector3(0, 0.08, 0), Vector3(120, 0.16, 18), Color(0.12, 0.14, 0.18))
	for rx in range(-50, 51, 16):
		_add_box(ap_base + Vector3(float(rx), 0.18, 0), Vector3(7.0, 0.04, 0.8), Color(0.95, 0.96, 0.98))
	_add_box(ap_base + Vector3(-28, 11.5, -24), Vector3(5.2, 23.0, 5.2), Color.WHITE, false, true, concrete_mat)
	_add_box(ap_base + Vector3(-28, 24.5, -24), Vector3(8.2, 3.4, 8.2), Color(0.16, 0.52, 0.82))
	_add_box(ap_base + Vector3(18, 6.5, -26), Vector3(34.0, 13.0, 22.0), Color(0.68, 0.74, 0.82), false, true)
	radar_dish_node = Node3D.new()
	radar_dish_node.position = ap_base + Vector3(-28, 28.0, -24)
	add_child(radar_dish_node)
	var dish := MeshInstance3D.new()
	var db := BoxMesh.new(); db.size = Vector3(6.4, 0.9, 0.6)
	dish.mesh = db; dish.material_override = _neon_mat(Color(1.0, 0.56, 0.18), 1.6)
	radar_dish_node.add_child(dish)
	_add_sign(ap_base + Vector3(18, 15.2, -14.5), "NQZ • МЕЖДУНАРОДНЫЙ АЭРОПОРТ", Color(0.45, 0.92, 1.0), 0.0, 44, 0.055)

	# 6. Power Transmission Pylons running across outer Steppe
	var pylon_xf: Array[Transform3D] = []
	for px in range(-280, 281, 70):
		pylon_xf.append(Transform3D(Basis(), Vector3(float(px), 11.0, -240.0)))
	var py_mesh := CylinderMesh.new(); py_mesh.top_radius = 0.25; py_mesh.bottom_radius = 1.6; py_mesh.height = 22.0; py_mesh.radial_segments = 4
	_add_multimesh(py_mesh, steel_mat, pylon_xf)

	# 7. Distant Iconic Kazakhstan Vistas (Charyn Red Cliffs & Baikonur Rocket Silhouette)
	var charyn_pos := Vector3(268, 0, -185)
	for i in range(6):
		var ch_h: float = 18.0 + float((i * 11) % 22)
		_add_box(charyn_pos + Vector3(float(i) * 14.0 - 30.0, ch_h * 0.5, float((i % 2) * 10)), Vector3(13.0, ch_h, 12.0), Color.WHITE, false, false, canyon_mat)
	_add_sign(charyn_pos + Vector3(0, 32, 0), "ЧАРЫНСКИЙ КАНЬОН", Color(1.0, 0.68, 0.36), -PI * 0.75, 48, 0.08)

	# Baikonur launchpad rocket silhouette on southwest horizon
	var bk_pos := Vector3(-255, 0, 205)
	_add_box(bk_pos + Vector3(0, 2.0, 0), Vector3(18, 4, 18), Color.WHITE, false, false, concrete_mat)
	var rocket := MeshInstance3D.new()
	var rm := CylinderMesh.new(); rm.top_radius = 0.6; rm.bottom_radius = 2.6; rm.height = 38.0; rm.radial_segments = 12
	rocket.mesh = rm; rocket.material_override = concrete_mat; rocket.position = bk_pos + Vector3(0, 22.0, 0)
	add_child(rocket)
	_add_box(bk_pos + Vector3(0, 42.0, 0), Vector3(1.2, 4.0, 1.2), Color.WHITE, false, false, _neon_mat(Color(1.0, 0.36, 0.14), 1.8))
	_add_sign(bk_pos + Vector3(0, 47.0, 0), "БАЙКОНУР • СТАРТ №1", Color(0.95, 0.98, 1.0), PI * 0.25, 48, 0.08)

func _build_skyline() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026

	var palettes: Array[Dictionary] = [
		{"facade": Color(0.15, 0.20, 0.30), "warm": Color(1.0, 0.84, 0.52), "cool": Color(0.45, 0.82, 1.0)},
		{"facade": Color(0.22, 0.24, 0.30), "warm": Color(1.0, 0.78, 0.46), "cool": Color(0.56, 0.76, 1.0)},
		{"facade": Color(0.12, 0.18, 0.26), "warm": Color(0.98, 0.86, 0.62), "cool": Color(0.34, 0.88, 0.96)},
	]
	for p in palettes:
		var gm := ShaderMaterial.new()
		gm.shader = glass_shader
		gm.set_shader_parameter("facade_color", p["facade"])
		gm.set_shader_parameter("window_glow_color", p["warm"])
		gm.set_shader_parameter("cool_glow_color", p["cool"])
		gm.set_shader_parameter("grid_scale", Vector2(5.0, 11.0))
		glass_mats.append(gm)

	var podium_mat := StandardMaterial3D.new()
	podium_mat.albedo_color = Color(0.20, 0.23, 0.29)
	podium_mat.roughness = 0.72

	for bx in [-150, -90, -30, 30, 90, 150]:
		for bz in [-150, -90, -30, 30, 90, 150]:
			var pos := Vector3(bx, 0, bz)
			if pos.distance_to(Vector3.ZERO) < 48.0: continue
			if pos.distance_to(Vector3(0, 0, -156)) < 44.0: continue
			if pos.distance_to(Vector3(-90, 0, -30)) < 32.0: continue
			if pos.distance_to(Vector3(90, 0, -30)) < 36.0: continue
			if pos.distance_to(Vector3(-90, 0, 90)) < 34.0: continue
			if pos.distance_to(Vector3(30, 0, 30)) < 24.0: continue
			if pos.distance_to(Vector3(30, 0, 82)) < 34.0: continue
			if pos.distance_to(GameState.ARENA_CENTER) < 64.0: continue

			var w: float = rng.randf_range(16.0, 23.0)
			var d: float = rng.randf_range(16.0, 23.0)
			var h: float = rng.randf_range(24.0, 72.0)
			var gm: ShaderMaterial = glass_mats[rng.randi() % glass_mats.size()]

			# Podium base
			_add_box(Vector3(bx, 2.5, bz), Vector3(w + 2.4, 5.0, d + 2.4), Color.WHITE, false, true, podium_mat, true)
			# Main glass tower
			_add_box(Vector3(bx, h * 0.5, bz), Vector3(w, h, d), Color.WHITE, false, false, gm, true)
			# Stepped architectural crown on taller towers
			if h > 40.0:
				var cw: float = w * 0.68
				var cd: float = d * 0.68
				_add_box(Vector3(bx, h + 4.0, bz), Vector3(cw, 8.0, cd), Color.WHITE, false, false, gm)
				var trim: Color = Color(0.14, 0.88, 1.0) if rng.randf() > 0.45 else Color(1.0, 0.80, 0.22)
				_add_box(Vector3(bx, h + 8.3, bz), Vector3(cw + 0.6, 0.7, cd + 0.6), Color.WHITE, false, false, _neon_mat(trim, 1.5))
			else:
				_add_box(Vector3(bx, h + 0.4, bz), Vector3(w + 0.6, 0.8, d + 0.6), Color.WHITE, false, false, podium_mat)

	# Outer Kazakhstan microdistrict ring batched via MultiMeshInstance3D (minimal draw calls!)
	var outer_tower_xf: Array[Transform3D] = []
	var outer_roof_xf: Array[Transform3D] = []
	var ring_coords: Array[float] = [-215.0, -155.0, -95.0, -35.0, 35.0, 95.0, 155.0, 215.0]
	for ox in ring_coords:
		for oz in ring_coords:
			if abs(ox) < 190.0 and abs(oz) < 190.0:
				continue
			# Keep highway corridors, railway (Z=-194), airport (-265,-145), and arena (165,145) clear
			if abs(ox) < 28.0 or abs(oz) < 28.0:
				continue
			if abs(oz + 194.0) < 18.0:
				continue
			if Vector2(ox - GameState.ARENA_CENTER.x, oz - GameState.ARENA_CENTER.z).length() < 64.0:
				continue
			var bh: float = rng.randf_range(18.0, 48.0)
			var bw: float = rng.randf_range(16.0, 24.0)
			var bd: float = rng.randf_range(14.0, 22.0)
			outer_tower_xf.append(Transform3D(Basis().scaled(Vector3(bw, bh, bd)), Vector3(ox, bh * 0.5, oz)))
			outer_roof_xf.append(Transform3D(Basis().scaled(Vector3(bw + 0.8, 1.0, bd + 0.8)), Vector3(ox, bh + 0.5, oz)))
	if not outer_tower_xf.is_empty():
		var unit_box := BoxMesh.new(); unit_box.size = Vector3(1.0, 1.0, 1.0)
		_add_multimesh(unit_box, glass_mats[0], outer_tower_xf, false)
		_add_multimesh(unit_box, podium_mat, outer_roof_xf, false)

func _build_trees_and_lamps() -> void:
	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.32, 0.20, 0.11)
	trunk_mat.roughness = 0.92
	var pine_a := StandardMaterial3D.new()
	pine_a.albedo_color = Color(0.14, 0.34, 0.16)
	pine_a.roughness = 0.84
	var pine_b := StandardMaterial3D.new()
	pine_b.albedo_color = Color(0.20, 0.44, 0.20)
	pine_b.roughness = 0.80
	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.24, 0.28, 0.34)
	pole_mat.metallic = 0.76; pole_mat.roughness = 0.35

	var lamp_mat := StandardMaterial3D.new()
	lamp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lamp_mat.albedo_color = Color(1.0, 0.90, 0.60)
	night_lamp_mats.append(lamp_mat)

	var trunk_xf: Array[Transform3D] = []
	var cone_a_xf: Array[Transform3D] = []
	var cone_b_xf: Array[Transform3D] = []
	var pole_xf: Array[Transform3D] = []
	var arm_xf: Array[Transform3D] = []
	var head_xf: Array[Transform3D] = []

	var light_count: int = 0
	for rc in GameState.ROAD_COORDS:
		for i in range(-140, 141, 44):
			if Vector2(rc, i).length() < 34.0: continue
			if Vector2(rc - GameState.ARENA_CENTER.x, i - GameState.ARENA_CENTER.z).length() < 56.0: continue
			if Vector2(rc - 30.0, i - 82.0).length() < 26.0: continue
			if GameState.ROAD_COORDS.any(func(r): return abs(i - r) < 12.0): continue

			var tx: float = rc + 11.4
			trunk_xf.append(Transform3D(Basis(), Vector3(tx, 1.3, i)))
			cone_a_xf.append(Transform3D(Basis(), Vector3(tx, 3.2, i)))
			cone_b_xf.append(Transform3D(Basis().scaled(Vector3(0.78, 0.88, 0.78)), Vector3(tx, 4.9, i)))
			cone_a_xf.append(Transform3D(Basis().scaled(Vector3(0.50, 0.68, 0.50)), Vector3(tx, 6.4, i)))

			var lx: float = rc - 9.4
			pole_xf.append(Transform3D(Basis(), Vector3(lx, 4.1, i + 12)))
			arm_xf.append(Transform3D(Basis(), Vector3(lx + 1.0, 8.0, i + 12)))
			head_xf.append(Transform3D(Basis(), Vector3(lx + 1.9, 7.82, i + 12)))

			# Night light pools on central boulevards (auto-culled by distance in _process)
			if abs(rc) <= 60.0 and light_count < 8 and (abs(i) % 88 < 45):
				var om := OmniLight3D.new()
				om.position = Vector3(lx + 1.9, 7.4, i + 12)
				om.light_color = Color(1.0, 0.88, 0.64)
				om.omni_range = 28.0
				om.light_energy = 2.4
				om.visible = false
				add_child(om)
				lamp_lights.append(om)
				light_count += 1

	var trm := CylinderMesh.new(); trm.top_radius = 0.20; trm.bottom_radius = 0.34; trm.height = 2.6; trm.radial_segments = 6
	var cm := CylinderMesh.new(); cm.top_radius = 0.08; cm.bottom_radius = 2.1; cm.height = 3.2; cm.radial_segments = 6
	var pole_m := BoxMesh.new(); pole_m.size = Vector3(0.28, 8.2, 0.28)
	var arm_m := BoxMesh.new(); arm_m.size = Vector3(2.2, 0.24, 0.34)
	var head_m := BoxMesh.new(); head_m.size = Vector3(0.75, 0.22, 0.50)

	_add_multimesh(trm, trunk_mat, trunk_xf)
	_add_multimesh(cm, pine_a, cone_a_xf)
	_add_multimesh(cm, pine_b, cone_b_xf)
	_add_multimesh(pole_m, pole_mat, pole_xf)
	_add_multimesh(arm_m, pole_mat, arm_xf)
	_add_multimesh(head_m, lamp_mat, head_xf)

func _build_alatau_mountains() -> void:
	var mtn_mat := ShaderMaterial.new()
	mtn_mat.shader = mountain_shader
	mtn_mat.set_shader_parameter("snow_height", 44.0)
	mtn_mat.set_shader_parameter("snow_blend", 22.0)

	# Outer dramatic jagged peaks
	for i in range(28):
		var a: float = (float(i) / 28.0) * TAU
		var dist: float = 360.0 + float(i % 3) * 42.0
		var h: float = 78.0 + float((i * 41) % 86)
		var r: float = 58.0 + float((i * 29) % 38)
		var m := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 1.6; cm.bottom_radius = r; cm.height = h; cm.radial_segments = 6
		m.mesh = cm; m.material_override = mtn_mat
		m.rotation.y = float(i) * 0.7
		m.position = Vector3(cos(a) * dist, h * 0.5 - 3.0, sin(a) * dist)
		add_child(m)

	# Closer foothills for depth parallax
	for i in range(18):
		var a: float = (float(i) / 18.0) * TAU + 0.18
		var dist: float = 295.0 + float(i % 2) * 26.0
		var h: float = 34.0 + float((i * 23) % 28)
		var r: float = 48.0 + float((i * 19) % 22)
		var m := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 3.5; cm.bottom_radius = r; cm.height = h; cm.radial_segments = 7
		m.mesh = cm; m.material_override = mtn_mat
		m.position = Vector3(cos(a) * dist, h * 0.5 - 2.0, sin(a) * dist)
		add_child(m)
