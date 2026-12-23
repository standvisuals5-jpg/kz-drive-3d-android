extends CanvasLayer

var player_car: Node3D
var arena_manager: Node3D

var money_lbl: Label
var fine_lbl: Label
var speed_lbl: Label
var mission_title_lbl: Label
var mission_desc_lbl: Label
var police_lbl: Label
var arena_lbl: Label
var nitro_bar: ProgressBar
var toast_lbl: Label
var toast_timer: float = 0.0
var flash_rect: ColorRect
var flash_alpha: float = 0.0
var interact_btn: Button
var near_poi: Dictionary = {}

var place_panel: PanelContainer
var place_title: Label
var place_desc: Label
var place_actions: VBoxContainer

var map_panel: PanelContainer

func _ready() -> void:
	_build_hud()
	GameState.money_changed.connect(func(v): money_lbl.text = "₸ %s" % GameState.fmt_kzt(v))
	GameState.fines_changed.connect(func(v): fine_lbl.text = "Штраф: %s" % GameState.fmt_kzt(v))
	GameState.police_state_changed.connect(func(a): police_lbl.visible = a)
	GameState.mission_changed.connect(_update_mission_ui)
	GameState.toast_requested.connect(_show_toast)
	GameState.flash_requested.connect(func(): flash_alpha = 0.85)
	GameState.arena_updated.connect(_update_arena_ui)
	_update_mission_ui(GameState.mission_index)

func _build_hud() -> void:
	# Flash overlay for Sergek speed traps
	flash_rect = ColorRect.new()
	flash_rect.color = Color(1, 1, 1, 0)
	flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(flash_rect)

	# Top bar
	var top := HBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 14
	top.offset_right = -14
	top.offset_top = 12
	top.add_theme_constant_override("separation", 10)
	add_child(top)

	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(left_col)

	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 8)
	left_col.add_child(stats)

	money_lbl = _make_pill_label("₸ %s" % GameState.fmt_kzt(GameState.money_kzt), Color(0.35, 0.95, 0.55))
	fine_lbl = _make_pill_label("Штраф: 0", Color(0.98, 0.42, 0.48))
	police_lbl = _make_pill_label("ПОГОНЯ!", Color(0.35, 0.65, 1.0))
	police_lbl.visible = false
	stats.add_child(money_lbl)
	stats.add_child(fine_lbl)
	stats.add_child(police_lbl)

	var mission_box := PanelContainer.new()
	var m_vb := VBoxContainer.new()
	mission_title_lbl = Label.new()
	mission_title_lbl.add_theme_color_override("font_color", Color(0.98, 0.8, 0.25))
	mission_title_lbl.add_theme_font_size_override("font_size", 15)
	mission_desc_lbl = Label.new()
	mission_desc_lbl.add_theme_font_size_override("font_size", 14)
	arena_lbl = Label.new()
	arena_lbl.add_theme_color_override("font_color", Color(1.0, 0.58, 0.2))
	arena_lbl.visible = false
	m_vb.add_child(mission_title_lbl)
	m_vb.add_child(mission_desc_lbl)
	m_vb.add_child(arena_lbl)
	mission_box.add_child(m_vb)
	left_col.add_child(mission_box)

	var util_row := HBoxContainer.new()
	util_row.add_theme_constant_override("separation", 6)
	left_col.add_child(util_row)
	var time_btn := _make_small_btn("День/Ночь")
	time_btn.pressed.connect(func(): GameState.cycle_time_mode())
	var map_btn := _make_small_btn("Карта")
	map_btn.pressed.connect(func(): map_panel.visible = not map_panel.visible)
	var reset_btn := _make_small_btn("Старт")
	reset_btn.pressed.connect(func():
		if player_car != null:
			player_car.teleport_to(Vector3(0, 0, 42))
			player_car.yaw = PI
	)
	util_row.add_child(time_btn)
	util_row.add_child(map_btn)
	util_row.add_child(reset_btn)

	# Right speed + nitro box
	var speed_box := PanelContainer.new()
	var svb := VBoxContainer.new()
	speed_lbl = Label.new()
	speed_lbl.text = "0 км/ч"
	speed_lbl.add_theme_font_size_override("font_size", 24)
	speed_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	nitro_bar = ProgressBar.new()
	nitro_bar.min_value = 0
	nitro_bar.max_value = 100
	nitro_bar.value = 100
	nitro_bar.custom_minimum_size = Vector2(120, 14)
	nitro_bar.show_percentage = false
	svb.add_child(speed_lbl)
	svb.add_child(nitro_bar)
	speed_box.add_child(svb)
	top.add_child(speed_box)

	# Toast message
	toast_lbl = Label.new()
	toast_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast_lbl.offset_top = 120
	toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_lbl.add_theme_font_size_override("font_size", 18)
	toast_lbl.visible = false
	add_child(toast_lbl)

	# Interact button near building
	interact_btn = Button.new()
	interact_btn.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	interact_btn.offset_bottom = -135
	interact_btn.offset_left = -120
	interact_btn.offset_right = 120
	interact_btn.custom_minimum_size = Vector2(240, 52)
	interact_btn.add_theme_font_size_override("font_size", 18)
	interact_btn.visible = false
	interact_btn.pressed.connect(func(): _open_place(near_poi))
	add_child(interact_btn)

	# Touch Controls: Steering left
	var steer_box := HBoxContainer.new()
	steer_box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	steer_box.offset_left = 18
	steer_box.offset_bottom = -18
	steer_box.offset_top = -110
	steer_box.add_theme_constant_override("separation", 12)
	add_child(steer_box)
	steer_box.add_child(_make_hold_btn("◀", Vector2(90, 90), func(d): GameState.input_left = d))
	steer_box.add_child(_make_hold_btn("▶", Vector2(90, 90), func(d): GameState.input_right = d))

	# Touch Controls: Pedals right
	var pedals_vb := VBoxContainer.new()
	pedals_vb.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	pedals_vb.offset_right = -18
	pedals_vb.offset_bottom = -18
	pedals_vb.offset_left = -230
	pedals_vb.offset_top = -170
	pedals_vb.add_theme_constant_override("separation", 8)
	add_child(pedals_vb)

	var top_pedals := HBoxContainer.new()
	top_pedals.alignment = BoxContainer.ALIGNMENT_END
	top_pedals.add_theme_constant_override("separation", 8)
	top_pedals.add_child(_make_hold_btn("НИТРО", Vector2(92, 48), func(d): GameState.input_nitro = d))
	top_pedals.add_child(_make_hold_btn("ДРИФТ", Vector2(92, 48), func(d): GameState.input_drift = d))
	pedals_vb.add_child(top_pedals)

	var bot_pedals := HBoxContainer.new()
	bot_pedals.alignment = BoxContainer.ALIGNMENT_END
	bot_pedals.add_theme_constant_override("separation", 10)
	bot_pedals.add_child(_make_hold_btn("ТОРМОЗ", Vector2(92, 92), func(d): GameState.input_brake = d))
	bot_pedals.add_child(_make_hold_btn("ГАЗ", Vector2(104, 92), func(d): GameState.input_gas = d))
	pedals_vb.add_child(bot_pedals)

	_build_place_modal()
	_build_map_modal()

func _make_pill_label(txt: String, col: Color) -> Label:
	var lbl := Label.new()
	lbl.text = txt
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_font_size_override("font_size", 18)
	return lbl

func _make_small_btn(txt: String) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(90, 34)
	return b

func _make_hold_btn(txt: String, min_size: Vector2, setter: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = min_size
	b.add_theme_font_size_override("font_size", 17)
	b.button_down.connect(func(): setter.call(true))
	b.button_up.connect(func(): setter.call(false))
	b.focus_mode = Control.FOCUS_NONE
	return b

func _build_place_modal() -> void:
	place_panel = PanelContainer.new()
	place_panel.set_anchors_preset(Control.PRESET_CENTER)
	place_panel.custom_minimum_size = Vector2(360, 220)
	place_panel.offset_left = -180
	place_panel.offset_right = 180
	place_panel.offset_top = -120
	place_panel.offset_bottom = 120
	place_panel.visible = false
	add_child(place_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	place_title = Label.new()
	place_title.add_theme_font_size_override("font_size", 20)
	place_desc = Label.new()
	place_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	place_actions = VBoxContainer.new()
	place_actions.add_theme_constant_override("separation", 8)
	var close_btn := Button.new()
	close_btn.text = "Закрыть"
	close_btn.pressed.connect(func(): place_panel.visible = false)

	vb.add_child(place_title)
	vb.add_child(place_desc)
	vb.add_child(place_actions)
	vb.add_child(close_btn)
	place_panel.add_child(vb)

func _build_map_modal() -> void:
	map_panel = PanelContainer.new()
	map_panel.set_anchors_preset(Control.PRESET_CENTER)
	map_panel.offset_left = -200
	map_panel.offset_right = 200
	map_panel.offset_top = -190
	map_panel.offset_bottom = 190
	map_panel.visible = false
	add_child(map_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	var title := Label.new()
	title.text = "КАРТА КАЗАХСТАНА — Быстрый переход"
	title.add_theme_font_size_override("font_size", 16)
	vb.add_child(title)

	for p in GameState.pois:
		var btn := Button.new()
		btn.text = "→ %s" % p["name"]
		var target_pos: Vector3 = p["spawn"]
		btn.pressed.connect(func():
			if player_car != null:
				player_car.teleport_to(target_pos)
			map_panel.visible = false
			_show_toast("Телепорт: " + p["name"], p["color"])
		)
		vb.add_child(btn)

	var close := Button.new()
	close.text = "Закрыть карту"
	close.pressed.connect(func(): map_panel.visible = false)
	vb.add_child(close)
	map_panel.add_child(vb)

func _open_place(poi: Dictionary) -> void:
	if poi.is_empty():
		return
	place_title.text = poi["name"]
	place_desc.text = poi["desc"]
	for c in place_actions.get_children():
		c.queue_free()

	var id: String = poi["id"]
	if id == "baiterek":
		_add_action("Сделать фото (+5 000 ₸)", func(): GameState.add_money(5000); _show_toast("Фото у Байтерека! +5 000 ₸", Color(1,0.85,0.2)))
	elif id == "khanshatyr":
		_add_action("Отдохнуть (+нитро 100%, +3 000 ₸)", func(): GameState.nitro = 100.0; GameState.add_money(3000))
	elif id == "pcclub":
		_add_action("Сыграть матч CS (+15 000 ₸)", func():
			GameState.add_money(15000)
			if GameState.mission_index == 1: GameState.advance_mission()
		)
		_add_action("Купить антирадар (30 000 ₸)", func():
			if GameState.spend_money(30000): GameState.has_radar = true; _show_toast("Антирадар установлен!", Color(0.2,0.9,1))
		)
	elif id == "trc":
		_add_action("Турбо-мотор (+скорость) — 25 000 ₸", func():
			if GameState.spend_money(25000):
				GameState.engine_level = min(5, GameState.engine_level + 1)
				if GameState.mission_index == 2: GameState.advance_mission()
		)
		_add_action("Новый цвет и неон — 8 000 ₸", func():
			if GameState.spend_money(8000):
				GameState.car_color_idx += 1
				GameState.has_neon = true
				if player_car != null: player_car.refresh_appearance()
		)
	elif id == "vipclub":
		_add_action("VIP-контракт на арену (+20 000 ₸)", func():
			GameState.add_money(20000)
			if GameState.mission_index == 3: GameState.advance_mission()
		)
		_add_action("Списать штрафы по знакомству (-10 000 ₸)", func():
			if GameState.fines_kzt > 0 and GameState.spend_money(10000):
				GameState.reduce_fines(25000)
		)
	elif id == "cson":
		_add_action("Оплатить все штрафы (скидка 50%)", func(): GameState.pay_fines_discounted())
	elif id == "arena":
		_add_action("НАЧАТЬ ИСПЫТАНИЕ (+150 000 ₸)", func():
			place_panel.visible = false
			if arena_manager != null: arena_manager.start_round()
		)

	place_panel.visible = true

func _add_action(label_txt: String, callback: Callable) -> void:
	var b := Button.new()
	b.text = label_txt
	b.custom_minimum_size = Vector2(0, 42)
	b.pressed.connect(callback)
	place_actions.add_child(b)

func _update_mission_ui(idx: int) -> void:
	var m: Dictionary = GameState.missions[min(idx, GameState.missions.size() - 1)]
	mission_title_lbl.text = m["title"]
	mission_desc_lbl.text = m["desc"]

func _update_arena_ui(active: bool, score: int, time_left: float) -> void:
	arena_lbl.visible = active
	arena_lbl.text = "Арена: %d/8  |  %dс" % [score, int(ceil(time_left))]

func _show_toast(msg: String, col: Color) -> void:
	toast_lbl.text = msg
	toast_lbl.add_theme_color_override("font_color", col)
	toast_lbl.visible = true
	toast_timer = 2.6

func _process(delta: float) -> void:
	speed_lbl.text = "%d км/ч" % int(GameState.car_speed_kmh)
	nitro_bar.value = GameState.nitro

	if toast_timer > 0.0:
		toast_timer -= delta
		if toast_timer <= 0.0:
			toast_lbl.visible = false

	if flash_alpha > 0.0:
		flash_alpha = max(0.0, flash_alpha - delta * 2.8)
		flash_rect.color = Color(1, 1, 1, flash_alpha)

	var found: Dictionary = {}
	for p in GameState.pois:
		if GameState.car_position.distance_to(p["pos"]) < p["radius"]:
			found = p
			break
	near_poi = found
	if not found.is_empty() and not GameState.arena_active:
		interact_btn.visible = true
		interact_btn.text = "ВОЙТИ: " + found["short"]
	else:
		interact_btn.visible = false
