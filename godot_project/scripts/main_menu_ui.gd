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

	# === 4. SETTINGS PANEL (M4 Expanded Settings) ===
	settings_panel = PanelContainer.new()
	settings_panel.set_anchors_preset(Control.PRESET_CENTER)
	settings_panel.offset_left = -280; settings_panel.offset_right = 280
	settings_panel.offset_top = -300; settings_panel.offset_bottom = 300
	settings_panel.add_theme_stylebox_override("panel", UITheme.panel(Color(0.04, 0.07, 0.13, 0.97), Color(0.24, 0.82, 1.0, 0.50), 24, 2, 20, 16))
	settings_panel.visible = false
	add_child(settings_panel)

	var settings_outer := VBoxContainer.new()
	settings_outer.add_theme_constant_override("separation", 8)
	settings_panel.add_child(settings_outer)

	var st_title := Label.new()
	st_title.text = "НАСТРОЙКИ • KZ DRIVE 3D"
	st_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	st_title.add_theme_font_size_override("font_size", 22)
	st_title.add_theme_color_override("font_color", Color(1.0, 0.84, 0.24))
	settings_outer.add_child(st_title)

	var st_scroll := ScrollContainer.new()
	st_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	settings_outer.add_child(st_scroll)

	var settings_box := VBoxContainer.new()
	settings_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings_box.add_theme_constant_override("separation", 7)
	st_scroll.add_child(settings_box)

	# --- Section: Graphics ---
	_add_settings_header(settings_box, "ГРАФИКА И ОКРУЖЕНИЕ")
	var gfx_btn := _menu_button(_gfx_label())
	gfx_btn.pressed.connect(func():
		GameState.settings["graphics_quality"] = (int(GameState.settings.get("graphics_quality", 2)) + 1) % 4
		gfx_btn.text = _gfx_label()
		GameState.save_settings()
	)
	settings_box.add_child(gfx_btn)

	_add_settings_slider(settings_box, "Масштаб рендера", "render_scale", 0.65, 1.0, 0.05, func(v): return "%d%%" % int(round(v * 100.0)))
	_add_settings_slider(settings_box, "Дальность прорисовки", "draw_distance", 120.0, 480.0, 20.0, func(v): return "%d м" % int(v))

	var msaa_btn := _menu_button(_msaa_label())
	msaa_btn.pressed.connect(func():
		GameState.settings["msaa_level"] = (int(GameState.settings.get("msaa_level", 1)) + 1) % 3
		msaa_btn.text = _msaa_label()
		GameState.save_settings()
	)
	settings_box.add_child(msaa_btn)

	var sh_btn := _menu_button(_shadow_label())
	sh_btn.pressed.connect(func():
		GameState.settings["shadow_quality"] = (int(GameState.settings.get("shadow_quality", 2)) + 1) % 4
		sh_btn.text = _shadow_label()
		GameState.save_settings()
	)
	settings_box.add_child(sh_btn)

	var fps_btn := _menu_button(_fps_label())
	fps_btn.pressed.connect(func():
		var caps: Array[int] = [30, 60, 120, 0]
		var idx: int = caps.find(int(GameState.settings.get("fps_cap", 60)))
		GameState.settings["fps_cap"] = caps[(idx + 1) % caps.size()]
		fps_btn.text = _fps_label()
		GameState.save_settings()
	)
	settings_box.add_child(fps_btn)

	var w_btn := _menu_button(_weather_label())
	w_btn.pressed.connect(func():
		GameState.settings["weather_mode"] = (int(GameState.settings.get("weather_mode", 0)) + 1) % 6
		w_btn.text = _weather_label()
		GameState.save_settings()
	)
	settings_box.add_child(w_btn)

	var fog_btn := _menu_button("Туман / дымка: " + ("ВКЛ" if bool(GameState.settings.get("fog_enabled", true)) else "ВЫКЛ"))
	fog_btn.pressed.connect(func():
		GameState.settings["fog_enabled"] = not bool(GameState.settings.get("fog_enabled", true))
		fog_btn.text = "Туман / дымка: " + ("ВКЛ" if bool(GameState.settings["fog_enabled"]) else "ВЫКЛ")
		GameState.save_settings()
	)
	settings_box.add_child(fog_btn)

	var bloom_btn := _menu_button("Свечение (Bloom/Glow): " + ("ВКЛ" if bool(GameState.settings.get("bloom_enabled", true)) else "ВЫКЛ"))
	bloom_btn.pressed.connect(func():
		GameState.settings["bloom_enabled"] = not bool(GameState.settings.get("bloom_enabled", true))
		bloom_btn.text = "Свечение (Bloom/Glow): " + ("ВКЛ" if bool(GameState.settings["bloom_enabled"]) else "ВЫКЛ")
		GameState.save_settings()
	)
	settings_box.add_child(bloom_btn)

	# --- Section: Audio ---
	_add_settings_header(settings_box, "ЗВУК И АТМОСФЕРА")
	_add_settings_slider(settings_box, "Общая громкость", "sound_volume", 0.0, 1.0, 0.05, func(v): return "%d%%" % int(round(v * 100.0)))
	_add_settings_slider(settings_box, "Музыка (Домбра/Степь)", "music_volume", 0.0, 1.0, 0.05, func(v): return "%d%%" % int(round(v * 100.0)))
	_add_settings_slider(settings_box, "Эффекты (SFX)", "sfx_volume", 0.0, 1.0, 0.05, func(v): return "%d%%" % int(round(v * 100.0)))
	_add_settings_slider(settings_box, "Амбиент природы", "ambient_volume", 0.0, 1.0, 0.05, func(v): return "%d%%" % int(round(v * 100.0)))
	_add_settings_slider(settings_box, "Двигатель / дрифт", "engine_volume", 0.0, 1.0, 0.05, func(v): return "%d%%" % int(round(v * 100.0)))

	# --- Section: Controls & Camera ---
	_add_settings_header(settings_box, "УПРАВЛЕНИЕ И КАМЕРА")
	_add_settings_slider(settings_box, "Чувствительность камеры", "camera_sens", 0.4, 2.4, 0.1, func(v): return "%.1fx" % v)
	_add_settings_slider(settings_box, "Угол обзора (FOV)", "fov", 54.0, 88.0, 1.0, func(v): return "%d°" % int(v))

	var scheme_btn := _menu_button(_control_scheme_label())
	scheme_btn.pressed.connect(func():
		GameState.settings["control_scheme"] = (int(GameState.settings.get("control_scheme", 0)) + 1) % 3
		scheme_btn.text = _control_scheme_label()
		GameState.save_settings()
	)
	settings_box.add_child(scheme_btn)

	var auto_btn := _menu_button(_auto_cam_label())
	auto_btn.pressed.connect(func():
		GameState.settings["auto_center_cam"] = not bool(GameState.settings.get("auto_center_cam", true))
		auto_btn.text = _auto_cam_label()
		GameState.save_settings()
	)
	settings_box.add_child(auto_btn)

	var inv_btn := _menu_button(_invert_y_label())
	inv_btn.pressed.connect(func():
		GameState.settings["invert_y"] = not bool(GameState.settings.get("invert_y", false))
		inv_btn.text = _invert_y_label()
		GameState.save_settings()
	)
	settings_box.add_child(inv_btn)

	var hud_btn := _menu_button("РАСПОЛОЖЕНИЕ КНОПОК (HUD)", Color(0.14, 0.34, 0.58, 0.94))
	hud_btn.pressed.connect(func():
		GameState.sfx_requested.emit("click")
		if hud_controller != null:
			hide_all()
			hud_controller.start_layout_editor()
	)
	settings_box.add_child(hud_btn)

	# --- Section: Gameplay & Localization ---
	_add_settings_header(settings_box, "ГЕЙМПЛЕЙ И ЯЗЫК")
	var trf_btn := _menu_button(_traffic_label())
	trf_btn.pressed.connect(func():
		GameState.settings["traffic_enabled"] = not bool(GameState.settings.get("traffic_enabled", true))
		trf_btn.text = _traffic_label()
		GameState.save_settings()
	)
	settings_box.add_child(trf_btn)

	_add_settings_slider(settings_box, "Плотность трафика", "traffic_density", 0.0, 1.5, 0.1, func(v): return "%d%%" % int(round(v * 100.0)))
	_add_settings_slider(settings_box, "Плотность камер Сергек", "sergek_density", 0.2, 1.5, 0.1, func(v): return "%d%%" % int(round(v * 100.0)))
	_add_settings_slider(settings_box, "Скорость суток", "cycle_speed_mult", 0.0, 3.0, 0.25, func(v): return "%.2fx" % v)

	var lang_btn := _menu_button(_lang_label())
	lang_btn.pressed.connect(func():
		var langs: Array[String] = ["ru", "kk", "en"]
		var idx: int = langs.find(str(GameState.settings.get("language", "ru")))
		GameState.settings["language"] = langs[(idx + 1) % langs.size()]
		lang_btn.text = _lang_label()
		GameState.save_settings()
	)
	settings_box.add_child(lang_btn)

	var unit_btn := _menu_button(_units_label())
	unit_btn.pressed.connect(func():
		GameState.settings["speed_units"] = "mph" if str(GameState.settings.get("speed_units", "kmh")) == "kmh" else "kmh"
		unit_btn.text = _units_label()
		GameState.save_settings()
	)
	settings_box.add_child(unit_btn)

	var fps_show_btn := _menu_button("Счётчик FPS: " + ("ВКЛ" if bool(GameState.settings.get("show_fps", false)) else "ВЫКЛ"))
	fps_show_btn.pressed.connect(func():
		GameState.settings["show_fps"] = not bool(GameState.settings.get("show_fps", false))
		fps_show_btn.text = "Счётчик FPS: " + ("ВКЛ" if bool(GameState.settings["show_fps"]) else "ВЫКЛ")
		GameState.save_settings()
	)
	settings_box.add_child(fps_show_btn)

	# --- Section: HD Asset Pack Status ---
	_add_settings_header(settings_box, "HD-ПАКЕТ АССЕТОВ (500+ МБ)")
	var hd_info: Dictionary = GameState.get_hd_pack_status()
	var hd_lbl := Label.new()
	var mb_str: String = "%.1f МБ" % float(hd_info.get("total_mb", 0.0)) if float(hd_info.get("total_mb", 0.0)) > 0.0 else "500+ МБ"
	hd_lbl.text = ("Статус: Встроено в приложение ✓ (%d файлов, %s)" % [int(hd_info.get("file_count", 0)), mb_str]) if bool(hd_info.get("installed", false)) else ("Статус: Базовый пакет в APK (HD-пак: %s в GitHub Releases)" % mb_str)
	hd_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hd_lbl.add_theme_font_size_override("font_size", 12)
	hd_lbl.add_theme_color_override("font_color", Color(0.38, 0.96, 0.62) if bool(hd_info.get("installed", false)) else Color(0.75, 0.88, 1.0))
	settings_box.add_child(hd_lbl)

	var hd_dl := preload("res://scripts/hd_downloader.gd").new()
	add_child(hd_dl)

	var hd_bar := ProgressBar.new()
	hd_bar.min_value = 0.0; hd_bar.max_value = 100.0; hd_bar.value = 0.0
	hd_bar.custom_minimum_size = Vector2(0, 18)
	hd_bar.visible = false
	settings_box.add_child(hd_bar)

	var hd_dl_btn := _menu_button("ПЕРЕУСТАНОВИТЬ HD-ПАК (547 МБ)" if bool(hd_info.get("installed", false)) else "СКАЧАТЬ HD-ПАК (547 МБ)", Color(0.10, 0.42, 0.72, 0.96))
	hd_dl_btn.visible = not bool(hd_info.get("installed", false))
	hd_dl_btn.pressed.connect(func():
		GameState.sfx_requested.emit("click")
		if hd_dl.is_downloading:
			hd_dl.cancel_download()
		else:
			hd_bar.visible = true
			hd_dl.start_download()
	)
	settings_box.add_child(hd_dl_btn)

	hd_dl.status_changed.connect(func(txt: String, pct: float, busy: bool):
		hd_lbl.text = txt
		hd_bar.visible = busy or pct >= 99.0
		hd_bar.value = pct
		hd_dl_btn.disabled = hd_dl.is_extracting
		hd_dl_btn.text = "ОТМЕНИТЬ ЗАГРУЗКУ" if hd_dl.is_downloading else ("РАСПАКОВКА..." if hd_dl.is_extracting else "СКАЧАТЬ HD-ПАК (547 МБ)")
	)
	hd_dl.completed.connect(func(success: bool, msg: String):
		hd_lbl.add_theme_color_override("font_color", Color(0.38, 0.96, 0.62) if success else Color(1.0, 0.42, 0.42))
		hd_lbl.text = msg
		if success:
			hd_dl_btn.text = "HD-ПАК УСТАНОВЛЕН ✓"
	)

	var hd_toggle := _menu_button("HD-текстуры: " + ("ВКЛ" if bool(GameState.settings.get("hd_textures_enabled", true)) else "ВЫКЛ"))
	hd_toggle.pressed.connect(func():
		GameState.settings["hd_textures_enabled"] = not bool(GameState.settings.get("hd_textures_enabled", true))
		hd_toggle.text = "HD-текстуры: " + ("ВКЛ" if bool(GameState.settings["hd_textures_enabled"]) else "ВЫКЛ")
		GameState.save_settings()
	)
	settings_box.add_child(hd_toggle)

	var st_back := _menu_button("← ГОТОВО", Color(0.12, 0.54, 0.34, 0.96))
	st_back.pressed.connect(func():
		GameState.sfx_requested.emit("click")
		settings_panel.visible = false
		menu_panel.visible = true
	)
	settings_outer.add_child(st_back)

func _add_settings_header(parent: VBoxContainer, txt: String) -> void:
	var h := Label.new()
	h.text = txt
	h.add_theme_font_size_override("font_size", 12)
	h.add_theme_color_override("font_color", Color(0.38, 0.88, 1.0))
	parent.add_child(h)

func _add_settings_slider(parent: VBoxContainer, title_txt: String, key: String, mn: float, mx: float, st: float, fmt_cb: Callable) -> void:
	var cur: float = float(GameState.settings.get(key, mn))
	var lbl := Label.new()
	lbl.text = "%s: %s" % [title_txt, fmt_cb.call(cur)]
	lbl.add_theme_font_size_override("font_size", 13)
	parent.add_child(lbl)
	var sl := HSlider.new()
	sl.min_value = mn; sl.max_value = mx; sl.step = st
	sl.value = cur
	sl.value_changed.connect(func(v: float):
		GameState.settings[key] = v
		lbl.text = "%s: %s" % [title_txt, fmt_cb.call(v)]
		GameState.save_settings()
	)
	parent.add_child(sl)

func _gfx_label() -> String:
	var q: int = clamp(int(GameState.settings.get("graphics_quality", 2)), 0, 3)
	var names: Array[String] = ["Низкая (Макс. FPS)", "Средняя (Тени)", "Высокая (Фонари)", "Ультра (Макс. детали)"]
	return "Графика: " + names[q]

func _msaa_label() -> String:
	var m: int = clamp(int(GameState.settings.get("msaa_level", 1)), 0, 2)
	var names: Array[String] = ["ВЫКЛ", "2x MSAA", "4x MSAA"]
	return "Сглаживание: " + names[m]

func _shadow_label() -> String:
	var s: int = clamp(int(GameState.settings.get("shadow_quality", 2)), 0, 3)
	var names: Array[String] = ["ВЫКЛ", "Низкие", "Высокие", "Ультра"]
	return "Качество теней: " + names[s]

func _fps_label() -> String:
	var f: int = int(GameState.settings.get("fps_cap", 60))
	return "Лимит FPS: " + ("Без лимита" if f <= 0 else str(f))

func _weather_label() -> String:
	var w: int = clamp(int(GameState.settings.get("weather_mode", 0)), 0, 5)
	var names: Array[String] = ["Авто-цикл", "Ясный день", "Степная пыль", "Дождь/облачно", "Закат", "Ночь"]
	return "Погода и время: " + names[w]

func _control_scheme_label() -> String:
	var c: int = clamp(int(GameState.settings.get("control_scheme", 0)), 0, 2)
	var names: Array[String] = ["Кнопки", "Джойстик", "Наклон (Гироскоп)"]
	return "Схема управления: " + names[c]

func _lang_label() -> String:
	var l: String = str(GameState.settings.get("language", "ru"))
	return "Язык: " + ("Қазақша" if l == "kk" else ("English" if l == "en" else "Русский"))

func _units_label() -> String:
	return "Единицы скорости: " + ("mph" if str(GameState.settings.get("speed_units", "kmh")) == "mph" else "км/ч")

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
