extends CanvasLayer

# In-game Smartphone (GTA-style): GPS Navigator, Sergek Fines, Cheat Codes, SMS, Quick Save.
var phone_frame: PanelContainer
var screen_container: VBoxContainer
var clock_lbl: Label
var current_app: String = "home"

func _ready() -> void:
	layer = 15
	visible = false
	_build_phone()

func _build_phone() -> void:
	phone_frame = PanelContainer.new()
	phone_frame.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	phone_frame.offset_left = -305
	phone_frame.offset_right = -20
	phone_frame.offset_top = -245
	phone_frame.offset_bottom = 245
	phone_frame.add_theme_stylebox_override("panel", UITheme.panel(Color(0.05, 0.07, 0.12, 0.96), Color(0.75, 0.82, 0.95, 0.45), 28, 3, 14, 14))
	add_child(phone_frame)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	phone_frame.add_child(outer)

	# Status bar
	var status := HBoxContainer.new()
	clock_lbl = Label.new()
	clock_lbl.text = "09:15"
	clock_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clock_lbl.add_theme_font_size_override("font_size", 13)
	var net := Label.new()
	net.text = "5G  KZ  100%"
	net.add_theme_font_size_override("font_size", 12)
	net.add_theme_color_override("font_color", Color(0.68, 0.85, 1.0))
	status.add_child(clock_lbl)
	status.add_child(net)
	outer.add_child(status)

	# Dynamic app screen
	screen_container = VBoxContainer.new()
	screen_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	screen_container.add_theme_constant_override("separation", 8)
	outer.add_child(screen_container)

	# Bottom home bar
	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 8)
	var home_btn := Button.new()
	home_btn.text = "⌂ Домой"
	home_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_btn(home_btn, Color(0.14, 0.18, 0.28), Color(0.24, 0.30, 0.45), Color(1,1,1,0.2), Color.WHITE, 12, 13)
	home_btn.pressed.connect(func(): _show_app("home"))
	var close_btn := Button.new()
	close_btn.text = "✕ Убрать"
	close_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_btn(close_btn, Color(0.36, 0.12, 0.16), Color(0.50, 0.16, 0.22), Color(1,1,1,0.2), Color.WHITE, 12, 13)
	close_btn.pressed.connect(func(): visible = false)
	nav.add_child(home_btn)
	nav.add_child(close_btn)
	outer.add_child(nav)

	_show_app("home")

func toggle_phone() -> void:
	visible = not visible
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
		title.add_theme_font_size_override("font_size", 18)
		title.add_theme_color_override("font_color", Color(0.98, 0.82, 0.24))
		screen_container.add_child(title)

		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 8)
		screen_container.add_child(grid)

		_add_app_tile(grid, "📍 Навигатор", Color(0.12, 0.42, 0.68), func(): _show_app("gps"))
		_add_app_tile(grid, "📸 Сергек", Color(0.68, 0.18, 0.24), func(): _show_app("sergek"))
		_add_app_tile(grid, "⌨ Чит-коды", Color(0.46, 0.20, 0.66), func(): _show_app("cheats"))
		_add_app_tile(grid, "💬 SMS", Color(0.14, 0.52, 0.34), func(): _show_app("sms"))
		_add_app_tile(grid, "💾 Сохранить", Color(0.62, 0.44, 0.12), func(): GameState.save_game(GameState.current_save_slot))
		_add_app_tile(grid, "🚗 Вызов авто", Color(0.14, 0.38, 0.54), func():
			GameState.use_item("car_key")
			visible = false
		)
	elif app_name == "gps":
		_screen_header("📍 НАВИГАТОР 2ГИС KZ")
		var scroll := ScrollContainer.new()
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 6)
		for p in GameState.pois:
			var b := Button.new()
			var d: int = int(GameState.get_active_position().distance_to(p["pos"]))
			b.text = "%s  (%d м)" % [p["short"], d]
			UITheme.style_btn(b, Color(0.10, 0.16, 0.26), Color(0.16, 0.32, 0.52), p["color"], Color.WHITE, 10, 14)
			var pid: String = p["id"]
			b.pressed.connect(func():
				GameState.set_gps(pid)
				visible = false
			)
			vb.add_child(b)
		scroll.add_child(vb)
		screen_container.add_child(scroll)
	elif app_name == "sergek":
		_screen_header("📸 СЕРГЕК / ШТРАФЫ")
		var total_lbl := Label.new()
		total_lbl.text = "Долг: %s ₸  (звёзды: %d)" % [GameState.fmt_kzt(GameState.fines_kzt), GameState.wanted_stars]
		total_lbl.add_theme_color_override("font_color", Color(0.98, 0.42, 0.46))
		total_lbl.add_theme_font_size_override("font_size", 15)
		screen_container.add_child(total_lbl)

		var pay_btn := Button.new()
		pay_btn.text = "Оплатить со скидкой 50% (%s ₸)" % GameState.fmt_kzt(int(GameState.fines_kzt * 0.5))
		UITheme.style_btn(pay_btn, Color(0.12, 0.52, 0.32), Color(0.18, 0.68, 0.42), Color(0.35, 0.95, 0.55), Color.WHITE, 12, 13)
		pay_btn.pressed.connect(func():
			GameState.pay_fines_discounted()
			_show_app("sergek")
		)
		screen_container.add_child(pay_btn)

		var list_vb := VBoxContainer.new()
		for r in GameState.fine_history.slice(0, 5):
			var l := Label.new()
			l.text = "%s • %d/%d км/ч  —  %s ₸" % [r["time"], r["speed"], r["limit"], GameState.fmt_kzt(r["amount"])]
			l.add_theme_font_size_override("font_size", 12)
			list_vb.add_child(l)
		if GameState.fine_history.is_empty():
			var ok := Label.new()
			ok.text = "Нарушений нет — чистая история!"
			ok.add_theme_color_override("font_color", Color(0.45, 0.92, 0.60))
			list_vb.add_child(ok)
		screen_container.add_child(list_vb)
	elif app_name == "cheats":
		_screen_header("⌨ ЧИТ-КОДЫ (КАК В GTA)")
		var input_edit := LineEdit.new()
		input_edit.placeholder_text = "Введи код (например TENGE)"
		input_edit.custom_minimum_size = Vector2(0, 40)
		screen_container.add_child(input_edit)

		var res_lbl := Label.new()
		res_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		res_lbl.add_theme_font_size_override("font_size", 12)
		res_lbl.add_theme_color_override("font_color", Color(0.98, 0.85, 0.35))
		res_lbl.text = "Коды: TENGE, CLEAR, TURBO, SPORTCAR, DAY, SUNSET, NIGHT, GODMODE, ARENA"

		var run_btn := Button.new()
		run_btn.text = "АКТИВИРОВАТЬ"
		UITheme.style_btn(run_btn, Color(0.46, 0.22, 0.68), Color(0.62, 0.30, 0.88), Color(0.85, 0.55, 1.0), Color.WHITE, 12, 14)
		run_btn.pressed.connect(func():
			res_lbl.text = GameState.apply_cheat(input_edit.text)
			input_edit.text = ""
		)
		screen_container.add_child(run_btn)
		screen_container.add_child(res_lbl)

		# Quick tap chips so phone users don't even have to type!
		var chips := GridContainer.new()
		chips.columns = 2
		chips.add_theme_constant_override("h_separation", 6)
		chips.add_theme_constant_override("v_separation", 6)
		for code in ["TENGE", "CLEAR", "TURBO", "GODMODE"]:
			var cb := Button.new()
			cb.text = code
			UITheme.style_btn(cb, Color(0.14, 0.16, 0.26), Color(0.28, 0.22, 0.44), Color(1,1,1,0.2), Color(0.9, 0.82, 1.0), 8, 12)
			var c_val: String = code
			cb.pressed.connect(func(): res_lbl.text = GameState.apply_cheat(c_val))
			chips.add_child(cb)
		screen_container.add_child(chips)
	elif app_name == "sms":
		_screen_header("💬 СООБЩЕНИЯ")
		var scroll := ScrollContainer.new()
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 6)
		for msg in GameState.sms_messages.slice(0, 6):
			var p := PanelContainer.new()
			p.add_theme_stylebox_override("panel", UITheme.panel(Color(0.10, 0.14, 0.22, 0.92), Color(1,1,1,0.12), 10, 1, 8, 6))
			var mvb := VBoxContainer.new()
			var head := Label.new()
			head.text = "%s  •  %s" % [msg["from"], msg["time"]]
			head.add_theme_font_size_override("font_size", 11)
			head.add_theme_color_override("font_color", Color(0.42, 0.88, 1.0))
			var body := Label.new()
			body.text = msg["text"]
			body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			body.add_theme_font_size_override("font_size", 12)
			mvb.add_child(head)
			mvb.add_child(body)
			p.add_child(mvb)
			vb.add_child(p)
		scroll.add_child(vb)
		screen_container.add_child(scroll)

func _screen_header(txt: String) -> void:
	var h := Label.new()
	h.text = txt
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_theme_font_size_override("font_size", 15)
	h.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	screen_container.add_child(h)

func _add_app_tile(grid: GridContainer, txt: String, col: Color, cb: Callable) -> void:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(118, 72)
	UITheme.style_btn(b, col, col.lightened(0.16), Color(1, 1, 1, 0.26), Color.WHITE, 16, 13)
	b.pressed.connect(cb)
	grid.add_child(b)

func _process(_delta: float) -> void:
	if visible:
		clock_lbl.text = GameState.get_game_clock_str()
