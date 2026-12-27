extends CanvasLayer

# Modern Smartphone KZ (Dynamic Island bezel, custom vector icons, 8 working apps!).
var phone_frame: PanelContainer
var screen_container: VBoxContainer
var clock_lbl: Label
var period_lbl: Label
var current_app: String = "home"

func _ready() -> void:
	layer = 15
	visible = false
	_build_phone()

func _build_phone() -> void:
	phone_frame = PanelContainer.new()
	phone_frame.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	phone_frame.offset_left = -318
	phone_frame.offset_right = -18
	phone_frame.offset_top = -270
	phone_frame.offset_bottom = 270
	phone_frame.add_theme_stylebox_override("panel", UITheme.panel(Color(0.04, 0.06, 0.11, 0.98), Color(0.75, 0.84, 0.96, 0.48), 32, 3, 14, 12))
	add_child(phone_frame)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	phone_frame.add_child(outer)

	# Status bar + Dynamic Island notch
	var status := HBoxContainer.new()
	clock_lbl = Label.new()
	clock_lbl.text = "07:28"
	clock_lbl.add_theme_font_size_override("font_size", 12)
	var notch := Panel.new()
	notch.custom_minimum_size = Vector2(72, 16)
	notch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	notch.add_theme_stylebox_override("panel", UITheme.panel(Color(0.0, 0.0, 0.0, 0.95), Color(1, 1, 1, 0.08), 8, 1, 0, 0))
	period_lbl = Label.new()
	period_lbl.text = "5G  KZ"
	period_lbl.add_theme_font_size_override("font_size", 11)
	period_lbl.add_theme_color_override("font_color", Color(0.45, 0.88, 1.0))
	status.add_child(clock_lbl)
	status.add_child(notch)
	status.add_child(period_lbl)
	outer.add_child(status)

	# Dynamic app screen
	screen_container = VBoxContainer.new()
	screen_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	screen_container.add_theme_constant_override("separation", 8)
	outer.add_child(screen_container)

	# Home gesture bar
	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 8)
	var home_btn := Button.new()
	home_btn.text = "Домой"
	home_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_btn(home_btn, Color(0.13, 0.17, 0.27), Color(0.22, 0.30, 0.45), Color(1, 1, 1, 0.2), Color.WHITE, 12, 13)
	home_btn.pressed.connect(func():
		GameState.sfx_requested.emit("click")
		_show_app("home")
	)
	var close_btn := Button.new()
	close_btn.text = "Убрать"
	close_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_btn(close_btn, Color(0.36, 0.12, 0.16), Color(0.50, 0.16, 0.22), Color(1, 1, 1, 0.2), Color.WHITE, 12, 13)
	close_btn.pressed.connect(func():
		GameState.sfx_requested.emit("click")
		visible = false
	)
	nav.add_child(home_btn)
	nav.add_child(close_btn)
	outer.add_child(nav)

	_show_app("home")

func toggle_phone() -> void:
	visible = not visible
	GameState.sfx_requested.emit("click")
	if visible:
		_show_app("home")

func _clear_screen() -> void:
	for c in screen_container.get_children():
		c.queue_free()

func _show_app(app_name: String) -> void:
	current_app = app_name
	_clear_screen()
	if app_name == "home":
		var title := Label.new()
		title.text = "СМАРТФОН KZ"
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.add_theme_font_size_override("font_size", 17)
		title.add_theme_color_override("font_color", Color(1.0, 0.84, 0.24))
		screen_container.add_child(title)

		var sub := Label.new()
		sub.text = "%s  •  %s ₸" % [GameState.get_time_period_label(), GameState.fmt_kzt(GameState.money_kzt)]
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub.add_theme_font_size_override("font_size", 12)
		sub.add_theme_color_override("font_color", Color(0.68, 0.84, 1.0))
		screen_container.add_child(sub)

		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 8)
		screen_container.add_child(grid)

		_add_app_tile(grid, "2ГИС GPS", "gps", Color(0.10, 0.44, 0.72), func(): _show_app("gps"))
		_add_app_tile(grid, "Сергек", "camera", Color(0.72, 0.16, 0.24), func(): _show_app("sergek"))
		_add_app_tile(grid, "Чит-коды", "code", Color(0.46, 0.18, 0.68), func(): _show_app("cheats"))
		var sms_label: String = "SMS (%d)" % GameState.unread_sms if GameState.unread_sms > 0 else "SMS"
		_add_app_tile(grid, sms_label, "sms", Color(0.12, 0.52, 0.34), func():
			GameState.clear_unread_sms()
			_show_app("sms")
		)
		_add_app_tile(grid, "Kaspi KZ", "bank", Color(0.80, 0.22, 0.18), func(): _show_app("kaspi"))
		_add_app_tile(grid, "Авто/Аренда", "car", Color(0.12, 0.42, 0.58), func(): _show_app("taxi"))
		_add_app_tile(grid, "Камера", "camera", Color(0.32, 0.36, 0.48), func(): _take_quick_photo())
		_add_app_tile(grid, "Сохранить", "save", Color(0.66, 0.46, 0.10), func(): GameState.save_game(GameState.current_save_slot))
		var m_btn := Button.new()
		m_btn.text = "Миссии KZ (%d/%d)" % [GameState.completed_missions.size(), GameState.kz_missions.size()]
		m_btn.custom_minimum_size = Vector2(0, 42)
		UITheme.style_btn(m_btn, Color(0.72, 0.42, 0.08), Color(0.90, 0.56, 0.12), Color(1.0, 0.84, 0.30), Color.WHITE, 12, 13)
		m_btn.pressed.connect(func():
			GameState.sfx_requested.emit("click")
			_show_app("missions")
		)
		screen_container.add_child(m_btn)

	elif app_name == "missions":
		_screen_header("МИССИИ KZ (%d/%d)" % [GameState.completed_missions.size(), GameState.kz_missions.size()])
		var scroll := ScrollContainer.new()
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 6)
		for m in GameState.kz_missions:
			var mid: String = str(m.get("id", ""))
			var is_done: bool = mid in GameState.completed_missions
			var is_act: bool = (mid == GameState.active_mission_id)
			var card := PanelContainer.new()
			var bg: Color = Color(0.08, 0.24, 0.16, 0.94) if is_done else (Color(0.24, 0.18, 0.08, 0.96) if is_act else Color(0.09, 0.13, 0.21, 0.94))
			var bd: Color = Color(0.32, 0.96, 0.56) if is_done else (Color(1.0, 0.82, 0.24) if is_act else Color(1, 1, 1, 0.14))
			card.add_theme_stylebox_override("panel", UITheme.panel(bg, bd, 10, 1, 8, 6))
			var mvb := VBoxContainer.new()
			mvb.add_theme_constant_override("separation", 3)
			var t_lbl := Label.new()
			t_lbl.text = "%s%d. %s" % ["✓ " if is_done else "", int(m.get("chapter", 1)), str(m.get("title_ru", ""))]
			t_lbl.add_theme_font_size_override("font_size", 12)
			t_lbl.add_theme_color_override("font_color", Color(0.42, 0.98, 0.64) if is_done else Color(1.0, 0.88, 0.36))
			var meta_lbl := Label.new()
			meta_lbl.text = "%s • %s • +%s ₸" % [str(m.get("region_ru", "")), str(m.get("category", "")).to_upper(), GameState.fmt_kzt(int(m.get("reward_kzt", 0)))]
			meta_lbl.add_theme_font_size_override("font_size", 10)
			meta_lbl.add_theme_color_override("font_color", Color(0.68, 0.86, 1.0))
			var d_lbl := Label.new()
			d_lbl.text = str(m.get("desc_ru", ""))
			d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			d_lbl.add_theme_font_size_override("font_size", 10)
			mvb.add_child(t_lbl); mvb.add_child(meta_lbl); mvb.add_child(d_lbl)
			if not is_done:
				var hb := HBoxContainer.new()
				hb.add_theme_constant_override("separation", 6)
				var go_b := Button.new()
				go_b.text = "GPS"
				go_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				UITheme.style_btn(go_b, Color(0.10, 0.42, 0.72), Color(0.18, 0.56, 0.88), Color(0.38, 0.86, 1.0), Color.WHITE, 8, 11)
				go_b.pressed.connect(func():
					GameState.start_kz_mission(mid)
					visible = false
				)
				hb.add_child(go_b)
				if is_act:
					var t_poi: Dictionary = GameState.get_poi_by_id(str(m.get("poi", "baiterek")))
					var dist_m: int = int(GameState.get_active_position().distance_to(t_poi["pos"]))
					var dst_lbl := Label.new()
					dst_lbl.text = "До цели: %d м" % dist_m
					dst_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
					dst_lbl.add_theme_font_size_override("font_size", 11)
					dst_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.28))
					hb.add_child(dst_lbl)
				mvb.add_child(hb)
			card.add_child(mvb)
			vb.add_child(card)
		scroll.add_child(vb)
		screen_container.add_child(scroll)

	elif app_name == "gps":
		_screen_header("НАВИГАТОР 2ГИС KZ")
		var scroll := ScrollContainer.new()
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 6)
		for p in GameState.pois:
			var b := Button.new()
			var d: int = int(GameState.get_active_position().distance_to(p["pos"]))
			b.text = "%s   •   %d м" % [str(p["short"]), d]
			UITheme.style_btn(b, Color(0.09, 0.15, 0.25), Color(0.16, 0.30, 0.48), p["color"], Color.WHITE, 11, 13)
			var pid: String = str(p["id"])
			b.pressed.connect(func():
				GameState.set_gps(pid)
				visible = false
			)
			vb.add_child(b)
		scroll.add_child(vb)
		screen_container.add_child(scroll)

	elif app_name == "sergek":
		_screen_header("СЕРГЕК И ШТРАФЫ")
		var total_lbl := Label.new()
		total_lbl.text = "Долг: %s ₸   •   Розыск: %d ★" % [GameState.fmt_kzt(GameState.fines_kzt), GameState.wanted_stars]
		total_lbl.add_theme_color_override("font_color", Color(1.0, 0.42, 0.46))
		total_lbl.add_theme_font_size_override("font_size", 13)
		screen_container.add_child(total_lbl)

		var radar_lbl := Label.new()
		radar_lbl.text = "Антирадар: " + ("АКТИВЕН (-50%)" if GameState.has_radar else "Нет (купить в CYBER KZ)")
		radar_lbl.add_theme_font_size_override("font_size", 11)
		radar_lbl.add_theme_color_override("font_color", Color(0.35, 0.94, 0.62) if GameState.has_radar else Color(0.72, 0.80, 0.90))
		screen_container.add_child(radar_lbl)

		var pay_btn := Button.new()
		pay_btn.text = "Оплатить -50% (%s ₸)" % GameState.fmt_kzt(int(GameState.fines_kzt * 0.5))
		UITheme.style_btn(pay_btn, Color(0.12, 0.52, 0.32), Color(0.18, 0.68, 0.42), Color(0.35, 0.95, 0.55), Color.WHITE, 12, 13)
		pay_btn.pressed.connect(func():
			GameState.pay_fines_discounted()
			_show_app("sergek")
		)
		screen_container.add_child(pay_btn)

		var list_vb := VBoxContainer.new()
		list_vb.add_theme_constant_override("separation", 4)
		for r in GameState.fine_history.slice(0, 6):
			var l := Label.new()
			l.text = "%s • %d/%d км/ч  —  %s ₸" % [str(r["time"]), int(r["speed"]), int(r["limit"]), GameState.fmt_kzt(int(r["amount"]))]
			l.add_theme_font_size_override("font_size", 12)
			list_vb.add_child(l)
		if GameState.fine_history.is_empty():
			var ok := Label.new()
			ok.text = "Нарушений нет — чистая история!"
			ok.add_theme_color_override("font_color", Color(0.45, 0.94, 0.62))
			list_vb.add_child(ok)
		screen_container.add_child(list_vb)

	elif app_name == "cheats":
		_screen_header("ЧИТ-КОДЫ (КАК В GTA)")
		var input_edit := LineEdit.new()
		input_edit.placeholder_text = "Введи код: TENGE, GCLASS..."
		input_edit.custom_minimum_size = Vector2(0, 40)
		UITheme.style_input(input_edit)
		screen_container.add_child(input_edit)

		var res_lbl := Label.new()
		res_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		res_lbl.add_theme_font_size_override("font_size", 11)
		res_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.36))
		res_lbl.text = "Вводи вручную или жми кнопки ниже:"

		var run_btn := Button.new()
		run_btn.text = "АКТИВИРОВАТЬ КОД"
		UITheme.style_btn(run_btn, Color(0.46, 0.20, 0.68), Color(0.62, 0.30, 0.88), Color(0.85, 0.55, 1.0), Color.WHITE, 12, 13)
		run_btn.pressed.connect(func():
			res_lbl.text = GameState.apply_cheat(input_edit.text)
			input_edit.text = ""
		)
		screen_container.add_child(run_btn)
		screen_container.add_child(res_lbl)

		var chips := GridContainer.new()
		chips.columns = 2
		chips.add_theme_constant_override("h_separation", 6)
		chips.add_theme_constant_override("v_separation", 6)
		for code in ["TENGE", "CLEAR", "TURBO", "SPORTCAR", "GCLASS", "REPAIR", "GODMODE", "SUPERJUMP", "POLICE", "ARENA"]:
			var cb := Button.new()
			cb.text = code
			UITheme.style_btn(cb, Color(0.13, 0.16, 0.26), Color(0.28, 0.22, 0.46), Color(1, 1, 1, 0.2), Color(0.92, 0.84, 1.0), 8, 11)
			var c_val: String = code
			cb.pressed.connect(func(): res_lbl.text = GameState.apply_cheat(c_val))
			chips.add_child(cb)
		screen_container.add_child(chips)

	elif app_name == "sms":
		_screen_header("СООБЩЕНИЯ")
		var scroll := ScrollContainer.new()
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 6)
		for msg in GameState.sms_messages.slice(0, 8):
			var p := PanelContainer.new()
			p.add_theme_stylebox_override("panel", UITheme.panel(Color(0.09, 0.13, 0.21, 0.94), Color(1, 1, 1, 0.12), 10, 1, 9, 7))
			var mvb := VBoxContainer.new()
			var head := Label.new()
			head.text = "%s  •  %s" % [str(msg["from"]), str(msg["time"])]
			head.add_theme_font_size_override("font_size", 11)
			head.add_theme_color_override("font_color", Color(0.38, 0.88, 1.0))
			var body := Label.new()
			body.text = str(msg["text"])
			body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			body.add_theme_font_size_override("font_size", 11)
			mvb.add_child(head); mvb.add_child(body)
			p.add_child(mvb)
			vb.add_child(p)
		scroll.add_child(vb)
		screen_container.add_child(scroll)

	elif app_name == "kaspi":
		_screen_header("KASPI KZ  •  СЧЁТ")
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UITheme.panel(Color(0.76, 0.18, 0.16, 0.94), Color(1.0, 0.82, 0.34, 0.65), 16, 2, 14, 14))
		var cvb := VBoxContainer.new()
		var ct := Label.new(); ct.text = "KASPI GOLD"; ct.add_theme_font_size_override("font_size", 12)
		var cb := Label.new(); cb.text = "%s ₸" % GameState.fmt_kzt(GameState.money_kzt); cb.add_theme_font_size_override("font_size", 24)
		cvb.add_child(ct); cvb.add_child(cb)
		card.add_child(cvb)
		screen_container.add_child(card)

		var stats := Label.new()
		stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		stats.add_theme_font_size_override("font_size", 12)
		stats.text = "Глава сюжета: %d/%d\nАвто: %s\nДрифт заработок: %s ₸\nПобед на арене: %d\nФото сделано: %d" % [
			GameState.mission_index + 1,
			GameState.missions.size(),
			str(GameState.get_active_car_spec()["name"]) if GameState.has_any_car() else "Нет (пешком)",
			GameState.fmt_kzt(GameState.total_drift_earned),
			GameState.arena_wins,
			GameState.photos_taken.size()
		]
		screen_container.add_child(stats)

	elif app_name == "taxi":
		_screen_header("КАРШЕРИНГ И АВТО")
		var info := Label.new()
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.add_theme_font_size_override("font_size", 12)
		if GameState.owns_car:
			info.text = "Твой транспорт: %s\nМожно подать его прямо к тебе." % str(GameState.get_active_car_spec()["name"])
			screen_container.add_child(info)
			var call_b := Button.new()
			call_b.text = "ПОДАТЬ МОЁ АВТО"
			UITheme.style_btn(call_b, Color(0.12, 0.50, 0.76), Color(0.18, 0.65, 0.92), Color(0.4, 0.9, 1.0), Color.WHITE, 12, 13)
			call_b.pressed.connect(func():
				GameState.summon_car_near_player()
				visible = false
			)
			screen_container.add_child(call_b)
		else:
			info.text = "У тебя пока нет своей машины!\nАрендуй городской седан за 4 000 ₸ или дойди до Автосалона KZ Motors."
			screen_container.add_child(info)
			var rent_b := Button.new()
			rent_b.text = "АРЕНДА КАРШЕРИНГА (4 000 ₸)"
			UITheme.style_btn(rent_b, Color(0.12, 0.54, 0.34), Color(0.18, 0.70, 0.44), Color(0.4, 0.95, 0.6), Color.WHITE, 12, 12)
			rent_b.pressed.connect(func():
				if GameState.rent_car():
					visible = false
			)
			screen_container.add_child(rent_b)
			var nav_b := Button.new()
			nav_b.text = "МАРШРУТ В АВТОСАЛОН"
			UITheme.style_btn(nav_b, Color(0.14, 0.38, 0.62), Color(0.20, 0.52, 0.80), Color(0.4, 0.85, 1.0), Color.WHITE, 12, 12)
			nav_b.pressed.connect(func():
				GameState.set_gps("autosalon")
				visible = false
			)
			screen_container.add_child(nav_b)

func _take_quick_photo() -> void:
	var ap: Vector3 = GameState.get_active_position()
	for p in GameState.pois:
		if ap.distance_to(p["pos"]) < float(p["radius"]) + 10.0:
			GameState.take_landmark_photo(str(p["id"]), 10000 if str(p["id"]) == "baiterek" else 5000)
			visible = false
			return
	GameState.flash_requested.emit()
	GameState.sfx_requested.emit("camera")
	GameState.toast_requested.emit("Фото сделано! Подойди к достопримечательности для бонуса.", Color(0.65, 0.85, 1.0))
	visible = false

func _screen_header(txt: String) -> void:
	var h := Label.new()
	h.text = txt
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_theme_font_size_override("font_size", 14)
	h.add_theme_color_override("font_color", Color(1.0, 0.84, 0.24))
	screen_container.add_child(h)

func _add_app_tile(grid: GridContainer, txt: String, icon_id: String, col: Color, cb: Callable) -> void:
	var b := Button.new()
	b.custom_minimum_size = Vector2(126, 68)
	UITheme.style_btn(b, col, col.lightened(0.16), Color(1, 1, 1, 0.26), Color.WHITE, 16, 12)
	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 3)
	var ic := UIIcon.make(icon_id, Color.WHITE, Vector2(26, 26))
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var lbl := Label.new()
	lbl.text = txt
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(ic); vb.add_child(lbl)
	b.add_child(vb)
	b.pressed.connect(func():
		GameState.sfx_requested.emit("click")
		cb.call()
	)
	grid.add_child(b)

func _process(_delta: float) -> void:
	if visible:
		clock_lbl.text = GameState.get_game_clock_str()
		period_lbl.text = GameState.get_time_period_label() + " • 5G"
