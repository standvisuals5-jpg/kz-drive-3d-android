extends CanvasLayer

# Cinematic GTA-inspired Splash Screen, Main Menu, Pause Menu, 3 Save Slots & Settings.
var root_bg: ColorRect
var top_stripe: ColorRect
var bot_stripe: ColorRect
var splash_box: VBoxContainer
var menu_panel: PanelContainer
var hud_controller: CanvasLayer
var saves_panel: PanelContainer
var settings_panel: PanelContainer
var splash_bar: ProgressBar
var splash_tip_lbl: Label
var splash_timer: float = 0.0
var in_splash: bool = true
var saves_mode: String = "load"
var save_slot_labels: Array[Label] = []
var save_slot_action_btns: Array[Button] = []
var save_slot_del_btns: Array[Button] = []
var continue_btn: Button
var save_menu_btn: Button
var resume_btn: Button
var to_main_btn: Button

var loading_tips: Array[String] = [
	"Совет: сделай фото у Байтерека в начале игры — получишь +10 000 ₸ на первое авто!",
	"Совет: поворачивай камеру свайпом по свободной части экрана в любой момент.",
	"Совет: нажми на радар в углу, чтобы открыть карту и поставить свою GPS-метку.",
	"Совет: в смартфоне KZ есть чит-коды GTA, штрафы Сергек, Kaspi и каршеринг.",
]

func _ready() -> void:
	layer = 20
	_build_ui()

func _build_ui() -> void:
	root_bg = ColorRect.new()
	root_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_bg.color = Color(0.02, 0.04, 0.09, 0.48)
	add_child(root_bg)

	# Cinematic Kazakhstan gold-cyan accent framing bars
	top_stripe = ColorRect.new()
	top_stripe.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_stripe.offset_bottom = 6
	top_stripe.color = Color(0.02, 0.72, 0.88, 0.92)
	add_child(top_stripe)

	bot_stripe = ColorRect.new()
	bot_stripe.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_stripe.offset_top = -6
	bot_stripe.color = Color(1.0, 0.80, 0.20, 0.92)
	add_child(bot_stripe)

	# === 1. GTA-STYLE SPLASH / LOADING SCREEN ===
	splash_box = VBoxContainer.new()
	splash_box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	splash_box.offset_left = 54
	splash_box.offset_right = -54
	splash_box.offset_top = -238
	splash_box.offset_bottom = -38
	splash_box.add_theme_constant_override("separation", 10)
	add_child(splash_box)

	var badge := Label.new()
	badge.text = "ASTANA  •  ALMATY  •  OPEN WORLD"
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.add_theme_font_size_override("font_size", 13)
	badge.add_theme_color_override("font_color", Color(0.28, 0.88, 1.0))
	splash_box.add_child(badge)

	var brand := Label.new()
	brand.text = "KZ DRIVE 3D"
	brand.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	brand.add_theme_font_size_override("font_size", 62)
	brand.add_theme_color_override("font_color", Color(1.0, 0.84, 0.24))
	brand.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.09, 0.95))
	brand.add_theme_constant_override("outline_size", 10)
	splash_box.add_child(brand)

	var sub := Label.new()
	sub.text = "КАЗАХСТАН  •  БАЙТЕРЕК  •  СЕРГЕК  •  АВТОСАЛОН  •  АРЕНА ДАЛА"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 14)
	sub.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	sub.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	sub.add_theme_constant_override("outline_size", 4)
	splash_box.add_child(sub)

	splash_bar = ProgressBar.new()
	splash_bar.min_value = 0.0; splash_bar.max_value = 100.0; splash_bar.value = 0.0
	splash_bar.show_percentage = false
	splash_bar.custom_minimum_size = Vector2(0, 14)
	UITheme.style_progress(splash_bar, Color(1.0, 0.80, 0.20), Color(1, 1, 1, 0.16), 7)
	splash_box.add_child(splash_bar)

	splash_tip_lbl = Label.new()
	splash_tip_lbl.text = loading_tips[0]
	splash_tip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	splash_tip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	splash_tip_lbl.add_theme_font_size_override("font_size", 13)
	splash_tip_lbl.add_theme_color_override("font_color", Color(0.84, 0.90, 0.98))
	splash_box.add_child(splash_tip_lbl)

	# === 2. MAIN / PAUSE MENU (Sleek Glassmorphic Sidebar) ===
	menu_panel = PanelContainer.new()
	menu_panel.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	menu_panel.offset_left = 36
	menu_panel.offset_right = 378
	menu_panel.offset_top = 48
	menu_panel.offset_bottom = -48
	menu_panel.add_theme_stylebox_override("panel", UITheme.panel(Color(0.04, 0.07, 0.13, 0.86), Color(0.24, 0.82, 1.0, 0.35), 24, 2, 22, 20))
	menu_panel.visible = false
	add_child(menu_panel)

	var menu_box := VBoxContainer.new()
	menu_box.alignment = BoxContainer.ALIGNMENT_CENTER
	menu_box.add_theme_constant_override("separation", 10)
	menu_panel.add_child(menu_box)

	var m_tag := Label.new()
	m_tag.text = "EDITION v0.4  •  OPEN WORLD"
	m_tag.add_theme_font_size_override("font_size", 12)
	m_tag.add_theme_color_override("font_color", Color(0.26, 0.88, 1.0))
	menu_box.add_child(m_tag)

	var m_title := Label.new()
	m_title.text = "KZ DRIVE 3D"
	m_title.add_theme_font_size_override("font_size", 40)
	m_title.add_theme_color_override("font_color", Color(1.0, 0.84, 0.24))
	m_title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	m_title.add_theme_constant_override("outline_size", 6)
	menu_box.add_child(m_title)

	var m_line := ColorRect.new()
	m_line.custom_minimum_size = Vector2(0, 2)
	m_line.color = Color(1.0, 0.80, 0.22, 0.55)
	menu_box.add_child(m_line)

	resume_btn = _menu_button("ПРОДОЛЖИТЬ ИГРУ", Color(0.12, 0.54, 0.34, 0.96))
	resume_btn.visible = false
	resume_btn.pressed.connect(func():
		GameState.sfx_requested.emit("click")
		GameState.paused = false
		hide_all()
	)
	menu_box.add_child(resume_btn)

	continue_btn = _menu_button("ПРОДОЛЖИТЬ (СЛОТ 1)", Color(0.10, 0.44, 0.72, 0.95))
	continue_btn.pressed.connect(func():
		GameState.sfx_requested.emit("click")
		if GameState.load_game(0):
			hide_all()
	)
	menu_box.add_child(continue_btn)

	var new_btn := _menu_button("НОВАЯ ИГРА", Color(0.84, 0.52, 0.10, 0.96))
	new_btn.pressed.connect(func():
		GameState.sfx_requested.emit("click")
		GameState.start_new_game(GameState.current_save_slot)
		hide_all()
	)
	menu_box.add_child(new_btn)

	save_menu_btn = _menu_button("СОХРАНИТЬ ИГРУ")
	save_menu_btn.visible = false
	save_menu_btn.pressed.connect(func(): _open_saves("save"))
	menu_box.add_child(save_menu_btn)

	var load_btn := _menu_button("ЗАГРУЗИТЬ / СЛОТЫ")
	load_btn.pressed.connect(func(): _open_saves("load"))
	menu_box.add_child(load_btn)

	var set_btn := _menu_button("НАСТРОЙКИ")
	set_btn.pressed.connect(func():
		GameState.sfx_requested.emit("click")
		menu_panel.visible = false
		settings_panel.visible = true
	)
	menu_box.add_child(set_btn)

	to_main_btn = _menu_button("ГЛАВНОЕ МЕНЮ", Color(0.22, 0.18, 0.34, 0.92))
	to_main_btn.visible = false
	to_main_btn.pressed.connect(func():
		GameState.sfx_requested.emit("click")
		GameState.game_started = false
		GameState.paused = false
		GameState.game_started_changed.emit(false)
		open_main_menu()
	)
	menu_box.add_child(to_main_btn)

	var quit_btn := _menu_button("ВЫХОД", Color(0.42, 0.12, 0.16, 0.90))
	quit_btn.pressed.connect(func(): get_tree().quit())
	menu_box.add_child(quit_btn)

	# === 3. SAVE SLOTS PANEL ===
	saves_panel = PanelContainer.new()
	saves_panel.set_anchors_preset(Control.PRESET_CENTER)
	saves_panel.offset_left = -270; saves_panel.offset_right = 270
	saves_panel.offset_top = -195; saves_panel.offset_bottom = 195
	saves_panel.add_theme_stylebox_override("panel", UITheme.panel(Color(0.04, 0.07, 0.13, 0.96), Color(1.0, 0.80, 0.22, 0.55), 24, 2, 20, 18))
	saves_panel.visible = false
	add_child(saves_panel)

	var saves_box := VBoxContainer.new()
	saves_box.add_theme_constant_override("separation", 10)
	saves_panel.add_child(saves_box)

	var s_head := Label.new()
	s_head.text = "СОХРАНЕНИЯ ИГРЫ (3 СЛОТА)"
	s_head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s_head.add_theme_font_size_override("font_size", 22)
	s_head.add_theme_color_override("font_color", Color(1.0, 0.84, 0.26))
	saves_box.add_child(s_head)

	for i in range(3):
		var slot_card := PanelContainer.new()
		slot_card.add_theme_stylebox_override("panel", UITheme.panel(Color(0.08, 0.12, 0.20, 0.92), Color(1, 1, 1, 0.18), 14, 1, 12, 10))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var info_vb := VBoxContainer.new()
		info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var st := Label.new()
		st.text = "СЛОТ %d" % (i + 1)
		st.add_theme_font_size_override("font_size", 15)
		st.add_theme_color_override("font_color", Color(0.28, 0.88, 1.0))
		var sum_l := Label.new()
		sum_l.text = "Пустой слот"
		sum_l.add_theme_font_size_override("font_size", 12)
		sum_l.add_theme_color_override("font_color", Color(0.84, 0.88, 0.95))
		info_vb.add_child(st); info_vb.add_child(sum_l)
		row.add_child(info_vb)

		var idx: int = i
		var act_b := _menu_button("ОТКРЫТЬ", Color(0.12, 0.44, 0.72))
		act_b.custom_minimum_size = Vector2(108, 42)
		act_b.pressed.connect(func():
			GameState.sfx_requested.emit("click")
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
		row.add_child(act_b)

		var del_b := _menu_button("✕", Color(0.46, 0.12, 0.16))
		del_b.custom_minimum_size = Vector2(44, 42)
		del_b.pressed.connect(func():
			GameState.sfx_requested.emit("click")
			GameState.delete_save(idx)
			_refresh_saves()
		)
		row.add_child(del_b)

		slot_card.add_child(row)
		saves_box.add_child(slot_card)
		save_slot_labels.append(sum_l)
		save_slot_action_btns.append(act_b)
		save_slot_del_btns.append(del_b)

	var s_back := _menu_button("← НАЗАД")
	s_back.pressed.connect(func():
		GameState.sfx_requested.emit("click")
		saves_panel.visible = false
		menu_panel.visible = true
	)
	saves_box.add_child(s_back)

	# === 4. SETTINGS PANEL ===
	settings_panel = PanelContainer.new()
	settings_panel.set_anchors_preset(Control.PRESET_CENTER)
	settings_panel.offset_left = -245; settings_panel.offset_right = 245
	settings_panel.offset_top = -270; settings_panel.offset_bottom = 270
	settings_panel.add_theme_stylebox_override("panel", UITheme.panel(Color(0.04, 0.07, 0.13, 0.96), Color(0.24, 0.82, 1.0, 0.45), 24, 2, 22, 18))
	settings_panel.visible = false
	add_child(settings_panel)

	var settings_box := VBoxContainer.new()
	settings_box.add_theme_constant_override("separation", 8)
	settings_panel.add_child(settings_box)

	var st_title := Label.new()
	st_title.text = "НАСТРОЙКИ"
	st_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	st_title.add_theme_font_size_override("font_size", 24)
	st_title.add_theme_color_override("font_color", Color(1.0, 0.84, 0.24))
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
	sens_lbl.add_theme_font_size_override("font_size", 14)
	settings_box.add_child(sens_lbl)
	var sens_slider := HSlider.new()
	sens_slider.min_value = 0.4; sens_slider.max_value = 2.4; sens_slider.step = 0.1
	sens_slider.value = float(GameState.settings["camera_sens"])
	sens_slider.value_changed.connect(func(v: float):
		GameState.settings["camera_sens"] = v
		sens_lbl.text = "Чувствительность камеры: %.1fx" % v
		GameState.save_settings()
	)
	settings_box.add_child(sens_slider)

	var fov_lbl := Label.new()
	fov_lbl.text = "Угол обзора (FOV): %d°" % int(GameState.settings["fov"])
	fov_lbl.add_theme_font_size_override("font_size", 14)
	settings_box.add_child(fov_lbl)
	var fov_slider := HSlider.new()
	fov_slider.min_value = 54.0; fov_slider.max_value = 84.0; fov_slider.step = 1.0
	fov_slider.value = float(GameState.settings["fov"])
	fov_slider.value_changed.connect(func(v: float):
		GameState.settings["fov"] = v
		fov_lbl.text = "Угол обзора (FOV): %d°" % int(v)
		GameState.save_settings()
	)
	settings_box.add_child(fov_slider)

	var vol_lbl := Label.new()
	vol_lbl.text = "Громкость звука: %d%%" % int(float(GameState.settings["sound_volume"]) * 100.0)
	vol_lbl.add_theme_font_size_override("font_size", 14)
	settings_box.add_child(vol_lbl)
	var vol_slider := HSlider.new()
	vol_slider.min_value = 0.0; vol_slider.max_value = 1.0; vol_slider.step = 0.05
	vol_slider.value = float(GameState.settings["sound_volume"])
	vol_slider.value_changed.connect(func(v: float):
		GameState.settings["sound_volume"] = v
		vol_lbl.text = "Громкость звука: %d%%" % int(v * 100.0)
		GameState.save_settings()
	)
	settings_box.add_child(vol_slider)

	var auto_btn := _menu_button(_auto_cam_label())
	auto_btn.pressed.connect(func():
		GameState.settings["auto_center_cam"] = not bool(GameState.settings["auto_center_cam"])
		auto_btn.text = _auto_cam_label()
		GameState.save_settings()
	)
	settings_box.add_child(auto_btn)

	var inv_btn := _menu_button(_invert_y_label())
	inv_btn.pressed.connect(func():
		GameState.settings["invert_y"] = not bool(GameState.settings["invert_y"])
		inv_btn.text = _invert_y_label()
		GameState.save_settings()
	)
	settings_box.add_child(inv_btn)

	var trf_btn := _menu_button(_traffic_label())
	trf_btn.pressed.connect(func():
		GameState.settings["traffic_enabled"] = not bool(GameState.settings["traffic_enabled"])
		trf_btn.text = _traffic_label()
		GameState.save_settings()
	)
	settings_box.add_child(trf_btn)

	var hud_btn := _menu_button("РАСПОЛОЖЕНИЕ КНОПОК (HUD)", Color(0.14, 0.34, 0.58, 0.94))
	hud_btn.pressed.connect(func():
		GameState.sfx_requested.emit("click")
		if hud_controller != null:
			hide_all()
			hud_controller.start_layout_editor()
	)
	settings_box.add_child(hud_btn)

	var st_back := _menu_button("← ГОТОВО", Color(0.12, 0.54, 0.34, 0.96))
	st_back.pressed.connect(func():
		GameState.sfx_requested.emit("click")
		settings_panel.visible = false
		menu_panel.visible = true
	)
	settings_box.add_child(st_back)

func _gfx_label() -> String:
	var q: int = clamp(int(GameState.settings.get("graphics_quality", 2)), 0, 2)
	var names: Array[String] = ["Низкая (Макс. FPS)", "Средняя (Тени)", "Высокая (Тени + Фонари)"]
	return "Графика: " + names[q]

func _auto_cam_label() -> String:
	return "Авто-камера за авто: " + ("ВКЛ" if bool(GameState.settings.get("auto_center_cam", true)) else "ВЫКЛ")

func _invert_y_label() -> String:
	return "Инверсия Y камеры: " + ("ВКЛ" if bool(GameState.settings.get("invert_y", false)) else "ВЫКЛ")

func _traffic_label() -> String:
	return "Трафик и пешеходы: " + ("ВКЛ" if bool(GameState.settings.get("traffic_enabled", true)) else "ВЫКЛ")

func _menu_button(txt: String, bg: Color = Color(0.09, 0.14, 0.23, 0.90)) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(0, 44)
	UITheme.style_btn(b, bg, bg.lightened(0.15), Color(1, 1, 1, 0.22), Color(0.98, 0.98, 1.0), 13, 15)
	return b

func _open_saves(mode: String) -> void:
	GameState.sfx_requested.emit("click")
	saves_mode = mode
	_refresh_saves()
	menu_panel.visible = false
	saves_panel.visible = true

func _refresh_saves() -> void:
	for i in range(3):
		var exists: bool = GameState.has_save(i)
		save_slot_labels[i].text = GameState.get_save_summary(i)
		save_slot_action_btns[i].text = "СОХР." if saves_mode == "save" else ("ЗАГРУЗ." if exists else "НОВАЯ")
		save_slot_del_btns[i].visible = exists

func open_main_menu() -> void:
	visible = true
	root_bg.visible = true
	top_stripe.visible = true
	bot_stripe.visible = true
	splash_box.visible = false
	saves_panel.visible = false
	settings_panel.visible = false
	menu_panel.visible = true
	resume_btn.visible = false
	save_menu_btn.visible = false
	to_main_btn.visible = false
	continue_btn.visible = GameState.has_save(0)

func open_pause() -> void:
	GameState.paused = true
	visible = true
	root_bg.visible = true
	top_stripe.visible = true
	bot_stripe.visible = true
	splash_box.visible = false
	saves_panel.visible = false
	settings_panel.visible = false
	menu_panel.visible = true
	resume_btn.visible = GameState.game_started
	save_menu_btn.visible = GameState.game_started
	to_main_btn.visible = GameState.game_started
	continue_btn.visible = not GameState.game_started and GameState.has_save(0)

func hide_all() -> void:
	visible = false
	splash_box.visible = false
	menu_panel.visible = false
	saves_panel.visible = false
	settings_panel.visible = false
	root_bg.visible = false
	top_stripe.visible = false
	bot_stripe.visible = false

func _process(delta: float) -> void:
	if in_splash:
		splash_timer += delta
		splash_bar.value = clamp(splash_timer / 3.0 * 100.0, 0.0, 100.0)
		var tip_idx: int = int(splash_timer / 1.5) % loading_tips.size()
		splash_tip_lbl.text = loading_tips[tip_idx]
		if splash_timer >= 3.0:
			in_splash = false
			open_main_menu()
