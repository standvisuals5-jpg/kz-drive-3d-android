extends CanvasLayer

# GTA-inspired Splash Screen, Main Menu, Save Slots & Settings (works both at launch & pause!).
var root_bg: ColorRect
var splash_box: VBoxContainer
var menu_box: VBoxContainer
var saves_box: VBoxContainer
var settings_box: VBoxContainer
var splash_bar: ProgressBar
var splash_timer: float = 0.0
var in_splash: bool = true
var saves_mode: String = "load" # "load" or "save"
var save_slot_btns: Array[Button] = []
var continue_btn: Button
var save_menu_btn: Button
var resume_btn: Button

func _ready() -> void:
	layer = 20
	_build_ui()

func _build_ui() -> void:
	root_bg = ColorRect.new()
	root_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_bg.color = Color(0.02, 0.04, 0.09, 0.50)
	add_child(root_bg)

	# 1. GTA-STYLE SPLASH / LOADING
	splash_box = VBoxContainer.new()
	splash_box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	splash_box.offset_left = 48
	splash_box.offset_right = -48
	splash_box.offset_bottom = -42
	splash_box.offset_top = -220
	splash_box.add_theme_constant_override("separation", 12)
	add_child(splash_box)

	var brand := Label.new()
	brand.text = "KZ DRIVE 3D"
	brand.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	brand.add_theme_font_size_override("font_size", 56)
	brand.add_theme_color_override("font_color", Color(1.0, 0.85, 0.28))
	brand.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.1, 0.9))
	brand.add_theme_constant_override("outline_size", 8)
	splash_box.add_child(brand)

	var sub := Label.new()
	sub.text = "КАЗАХСТАН  •  АСТАНА  •  АЛМАТЫ  •  СЕРГЕК  •  АРЕНЫ"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 16)
	sub.add_theme_color_override("font_color", Color(0.88, 0.94, 1.0))
	splash_box.add_child(sub)

	splash_bar = ProgressBar.new()
	splash_bar.min_value = 0.0
	splash_bar.max_value = 100.0
	splash_bar.value = 0.0
	splash_bar.show_percentage = false
	splash_bar.custom_minimum_size = Vector2(0, 14)
	UITheme.style_progress(splash_bar, Color(0.98, 0.78, 0.20), Color(1, 1, 1, 0.18), 7)
	splash_box.add_child(splash_bar)

	var tip := Label.new()
	tip.text = "Загрузка города, NPC, шейдеров и камер Сергек..."
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.add_theme_font_size_override("font_size", 14)
	tip.add_theme_color_override("font_color", Color(0.75, 0.82, 0.92))
	splash_box.add_child(tip)

	# 2. MAIN / PAUSE MENU
	menu_box = VBoxContainer.new()
	menu_box.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	menu_box.offset_left = 42
	menu_box.offset_right = 380
	menu_box.offset_top = 80
	menu_box.offset_bottom = -50
	menu_box.alignment = BoxContainer.ALIGNMENT_CENTER
	menu_box.add_theme_constant_override("separation", 10)
	menu_box.visible = false
	add_child(menu_box)

	var m_title := Label.new()
	m_title.text = "KZ DRIVE 3D"
	m_title.add_theme_font_size_override("font_size", 42)
	m_title.add_theme_color_override("font_color", Color(1.0, 0.84, 0.26))
	m_title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	m_title.add_theme_constant_override("outline_size", 6)
	menu_box.add_child(m_title)

	var m_ver := Label.new()
	m_ver.text = "EDITION v0.3  •  Godot 4.3 + C++17 NDK"
	m_ver.add_theme_font_size_override("font_size", 13)
	m_ver.add_theme_color_override("font_color", Color(0.74, 0.86, 0.98))
	menu_box.add_child(m_ver)

	resume_btn = _menu_button("ПРОДОЛЖИТЬ ИГРУ", Color(0.14, 0.56, 0.34, 0.94))
	resume_btn.visible = false
	resume_btn.pressed.connect(func():
		GameState.paused = false
		hide_all()
	)
	menu_box.add_child(resume_btn)

	continue_btn = _menu_button("ПРОДОЛЖИТЬ (СЛОТ 1)", Color(0.12, 0.45, 0.72, 0.92))
	continue_btn.pressed.connect(func():
		if GameState.load_game(0):
			hide_all()
	)
	menu_box.add_child(continue_btn)

	var new_btn := _menu_button("НОВАЯ ИГРА", Color(0.86, 0.54, 0.12, 0.94))
	new_btn.pressed.connect(func():
		GameState.start_new_game(GameState.current_save_slot)
		hide_all()
	)
	menu_box.add_child(new_btn)

	save_menu_btn = _menu_button("СОХРАНИТЬ ИГРУ")
	save_menu_btn.visible = false
	save_menu_btn.pressed.connect(func(): _open_saves("save"))
	menu_box.add_child(save_menu_btn)

	var load_btn := _menu_button("СОХРАНЕНИЯ")
	load_btn.pressed.connect(func(): _open_saves("load"))
	menu_box.add_child(load_btn)

	var set_btn := _menu_button("НАСТРОЙКИ")
	set_btn.pressed.connect(func():
		menu_box.visible = false
		settings_box.visible = true
	)
	menu_box.add_child(set_btn)

	var quit_btn := _menu_button("ВЫХОД", Color(0.42, 0.12, 0.16, 0.88))
	quit_btn.pressed.connect(func(): get_tree().quit())
	menu_box.add_child(quit_btn)

	# 3. SAVE SLOTS PANEL
	saves_box = VBoxContainer.new()
	saves_box.set_anchors_preset(Control.PRESET_CENTER)
	saves_box.offset_left = -220
	saves_box.offset_right = 220
	saves_box.offset_top = -170
	saves_box.offset_bottom = 170
	saves_box.alignment = BoxContainer.ALIGNMENT_CENTER
	saves_box.add_theme_constant_override("separation", 10)
	saves_box.visible = false
	add_child(saves_box)

	var s_head := Label.new()
	s_head.text = "СОХРАНЕНИЯ (3 СЛОТА)"
	s_head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s_head.add_theme_font_size_override("font_size", 24)
	s_head.add_theme_color_override("font_color", Color(1.0, 0.84, 0.28))
	saves_box.add_child(s_head)

	for i in range(3):
		var sb := _menu_button("Слот %d" % (i + 1))
		var idx: int = i
		sb.pressed.connect(func():
			if saves_mode == "save":
				GameState.save_game(idx)
				_refresh_saves()
			else:
				if GameState.load_game(idx):
					hide_all()
				else:
					GameState.start_new_game(idx)
					hide_all()
		)
		saves_box.add_child(sb)
		save_slot_btns.append(sb)

	var s_back := _menu_button("← НАЗАД")
	s_back.pressed.connect(func():
		saves_box.visible = false
		menu_box.visible = true
	)
	saves_box.add_child(s_back)

	# 4. SETTINGS PANEL
	settings_box = VBoxContainer.new()
	settings_box.set_anchors_preset(Control.PRESET_CENTER)
	settings_box.offset_left = -220
	settings_box.offset_right = 220
	settings_box.offset_top = -200
	settings_box.offset_bottom = 200
	settings_box.alignment = BoxContainer.ALIGNMENT_CENTER
	settings_box.add_theme_constant_override("separation", 10)
	settings_box.visible = false
	add_child(settings_box)

	var st_title := Label.new()
	st_title.text = "НАСТРОЙКИ"
	st_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	st_title.add_theme_font_size_override("font_size", 26)
	st_title.add_theme_color_override("font_color", Color(1.0, 0.84, 0.28))
	settings_box.add_child(st_title)

	var gfx_btn := _menu_button(_gfx_label())
	gfx_btn.pressed.connect(func():
		GameState.settings["graphics_quality"] = (int(GameState.settings["graphics_quality"]) + 1) % 3
		gfx_btn.text = _gfx_label()
		GameState.save_settings()
	)
	settings_box.add_child(gfx_btn)

	var sens_lbl := Label.new()
	sens_lbl.text = "Чувствительность камеры: %.1fx" % float(GameState.settings["camera_sens"])
	sens_lbl.add_theme_font_size_override("font_size", 15)
	settings_box.add_child(sens_lbl)

	var sens_slider := HSlider.new()
	sens_slider.min_value = 0.4
	sens_slider.max_value = 2.2
	sens_slider.step = 0.1
	sens_slider.value = float(GameState.settings["camera_sens"])
	sens_slider.value_changed.connect(func(v):
		GameState.settings["camera_sens"] = v
		sens_lbl.text = "Чувствительность камеры: %.1fx" % v
		GameState.save_settings()
	)
	settings_box.add_child(sens_slider)

	var fov_lbl := Label.new()
	fov_lbl.text = "Угол обзора (FOV): %d°" % int(GameState.settings["fov"])
	fov_lbl.add_theme_font_size_override("font_size", 15)
	settings_box.add_child(fov_lbl)

	var fov_slider := HSlider.new()
	fov_slider.min_value = 54.0
	fov_slider.max_value = 82.0
	fov_slider.step = 1.0
	fov_slider.value = float(GameState.settings["fov"])
	fov_slider.value_changed.connect(func(v):
		GameState.settings["fov"] = v
		fov_lbl.text = "Угол обзора (FOV): %d°" % int(v)
		GameState.save_settings()
	)
	settings_box.add_child(fov_slider)

	var auto_btn := _menu_button(_auto_cam_label())
	auto_btn.pressed.connect(func():
		GameState.settings["auto_center_cam"] = not bool(GameState.settings["auto_center_cam"])
		auto_btn.text = _auto_cam_label()
		GameState.save_settings()
	)
	settings_box.add_child(auto_btn)

	var st_back := _menu_button("← ГОТОВО", Color(0.14, 0.56, 0.34, 0.94))
	st_back.pressed.connect(func():
		settings_box.visible = false
		menu_box.visible = true
	)
	settings_box.add_child(st_back)

func _gfx_label() -> String:
	var q: int = int(GameState.settings.get("graphics_quality", 2))
	return "Графика: " + (["Низкая", "Средняя", "Высокая (Тени + Свечение)"][clamp(q, 0, 2)])

func _auto_cam_label() -> String:
	return "Авто-возврат камеры за авто: " + ("ВКЛ" if bool(GameState.settings.get("auto_center_cam", true)) else "ВЫКЛ")

func _menu_button(txt: String, bg: Color = Color(0.08, 0.12, 0.20, 0.88)) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(0, 48)
	UITheme.style_btn(b, bg, bg.lightened(0.14), Color(1, 1, 1, 0.24), Color(0.98, 0.98, 1.0), 14, 16)
	return b

func _open_saves(mode: String) -> void:
	saves_mode = mode
	_refresh_saves()
	menu_box.visible = false
	saves_box.visible = true

func _refresh_saves() -> void:
	for i in range(3):
		save_slot_btns[i].text = "Слот %d: %s" % [i + 1, GameState.get_save_summary(i)]

func open_pause() -> void:
	GameState.paused = true
	visible = true
	root_bg.visible = true
	splash_box.visible = false
	saves_box.visible = false
	settings_box.visible = false
	menu_box.visible = true
	resume_btn.visible = GameState.game_started
	save_menu_btn.visible = GameState.game_started
	continue_btn.visible = not GameState.game_started and GameState.has_save(0)

func hide_all() -> void:
	visible = false
	splash_box.visible = false
	menu_box.visible = false
	saves_box.visible = false
	settings_box.visible = false
	root_bg.visible = false

func _process(delta: float) -> void:
	if in_splash:
		splash_timer += delta
		splash_bar.value = clamp(splash_timer / 2.2 * 100.0, 0.0, 100.0)
		if splash_timer >= 2.2:
			in_splash = false
			splash_box.visible = false
			menu_box.visible = true
			continue_btn.visible = GameState.has_save(0)
			resume_btn.visible = false
			save_menu_btn.visible = false
