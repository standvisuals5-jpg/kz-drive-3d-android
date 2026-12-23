extends CanvasLayer

var player_car: Node3D
var player_char: Node3D
var arena_manager: Node3D
var phone_ui: CanvasLayer
var menu_ui: CanvasLayer

var root_ctrl: Control
var money_lbl: Label
var fine_lbl: Label
var stars_lbl: Label
var clock_lbl: Label
var speed_panel: PanelContainer
var speed_lbl: Label
var nitro_bar: ProgressBar
var mission_lbl: Label
var arena_lbl: Label
var toast_panel: PanelContainer
var toast_lbl: Label
var toast_timer: float = 0.0
var flash_rect: ColorRect
var flash_alpha: float = 0.0

var interact_btn: Button
var car_toggle_btn: Button
var foot_controls: Control
var drive_controls: Control

# Virtual joystick for on-foot walking
var joy_base: Control
var joy_knob: Panel
var joy_touch_id: int = -1
var joy_origin: Vector2 = Vector2.ZERO
var joy_radius: float = 52.0

# Camera touch orbit area
var orbit_touch_id: int = -1
var mouse_dragging: bool = false

# Modals
var near_poi: Dictionary = {}
var place_panel: PanelContainer
var place_title: Label
var place_desc: Label
var place_actions: VBoxContainer
var map_panel: PanelContainer
var inv_panel: PanelContainer
var inv_list: VBoxContainer

func _ready() -> void:
	layer = 10
	visible = false
	_build_hud()
	GameState.game_started_changed.connect(func(started): visible = started)
	GameState.mode_changed.connect(_on_mode_changed)
	GameState.money_changed.connect(func(v): money_lbl.text = "%s ₸" % GameState.fmt_kzt(v))
	GameState.fines_changed.connect(func(v):
		fine_lbl.text = "Штраф: %s ₸" % GameState.fmt_kzt(v)
		fine_lbl.visible = v > 0
	)
	GameState.wanted_changed.connect(_update_wanted_ui)
	GameState.mission_changed.connect(_update_mission_ui)
	GameState.toast_requested.connect(_show_toast)
	GameState.flash_requested.connect(func(): flash_alpha = 0.82)
	GameState.arena_updated.connect(_update_arena_ui)
	GameState.inventory_changed.connect(_refresh_inventory)
	_update_mission_ui(GameState.mission_index)
	_on_mode_changed(GameState.in_vehicle)

func _build_hud() -> void:
	root_ctrl = Control.new()
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_ctrl)

	# Fullscreen Sergek flash
	flash_rect = ColorRect.new()
	flash_rect.color = Color(1, 1, 1, 0)
	flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(flash_rect)

	# === TOP LEFT: GTA Radar Minimap ===
	var radar_wrap := PanelContainer.new()
	radar_wrap.position = Vector2(14, 14)
	radar_wrap.add_theme_stylebox_override("panel", UITheme.panel(Color(0.05, 0.08, 0.14, 0.88), Color(1, 1, 1, 0.25), 16, 2, 4, 4))
	root_ctrl.add_child(radar_wrap)

	var radar_btn := Button.new()
	radar_btn.custom_minimum_size = Vector2(138, 118)
	radar_btn.flat = true
	radar_btn.focus_mode = Control.FOCUS_NONE
	var minimap := preload("res://scripts/map_canvas.gd").new()
	minimap.is_big = false
	minimap.custom_minimum_size = Vector2(138, 118)
	minimap.set_anchors_preset(Control.PRESET_FULL_RECT)
	minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	radar_btn.add_child(minimap)
	radar_btn.pressed.connect(func(): map_panel.visible = not map_panel.visible)
	radar_wrap.add_child(radar_btn)

	# Mission + Clock pill directly under radar
	var m_panel := PanelContainer.new()
	m_panel.position = Vector2(14, 142)
	m_panel.custom_minimum_size = Vector2(215, 0)
	m_panel.add_theme_stylebox_override("panel", UITheme.panel(Color(0.06, 0.08, 0.14, 0.78), Color(0.98, 0.80, 0.22, 0.35), 12, 1, 10, 6))
	root_ctrl.add_child(m_panel)
	var m_vb := VBoxContainer.new()
	m_vb.add_theme_constant_override("separation", 2)
	clock_lbl = Label.new()
	clock_lbl.add_theme_font_size_override("font_size", 11)
	clock_lbl.add_theme_color_override("font_color", Color(0.75, 0.86, 1.0))
	mission_lbl = Label.new()
	mission_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mission_lbl.add_theme_font_size_override("font_size", 12)
	mission_lbl.add_theme_color_override("font_color", Color(0.98, 0.92, 0.72))
	arena_lbl = Label.new()
	arena_lbl.add_theme_font_size_override("font_size", 13)
	arena_lbl.add_theme_color_override("font_color", Color(1.0, 0.56, 0.22))
	arena_lbl.visible = false
	m_vb.add_child(clock_lbl)
	m_vb.add_child(mission_lbl)
	m_vb.add_child(arena_lbl)
	m_panel.add_child(m_vb)

	# === TOP RIGHT: Money, Stars, Fines + Phone / Inventory / Menu icons ===
	var tr_vb := VBoxContainer.new()
	tr_vb.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tr_vb.offset_right = -14
	tr_vb.offset_left = -310
	tr_vb.offset_top = 14
	tr_vb.add_theme_constant_override("separation", 6)
	root_ctrl.add_child(tr_vb)

	var icon_row := HBoxContainer.new()
	icon_row.alignment = BoxContainer.ALIGNMENT_END
	icon_row.add_theme_constant_override("separation", 8)
	tr_vb.add_child(icon_row)

	var phone_btn := Button.new()
	phone_btn.text = "📱"
	phone_btn.custom_minimum_size = Vector2(46, 44)
	UITheme.style_btn(phone_btn, Color(0.08, 0.28, 0.48, 0.90), Color(0.14, 0.44, 0.68), Color(0.4, 0.85, 1.0, 0.6), Color.WHITE, 14, 20)
	phone_btn.pressed.connect(func():
		inv_panel.visible = false
		if phone_ui != null: phone_ui.toggle_phone()
	)
	icon_row.add_child(phone_btn)

	var inv_btn := Button.new()
	inv_btn.text = "🎒"
	inv_btn.custom_minimum_size = Vector2(46, 44)
	UITheme.style_btn(inv_btn, Color(0.24, 0.16, 0.36, 0.90), Color(0.36, 0.24, 0.54), Color(0.8, 0.65, 1.0, 0.5), Color.WHITE, 14, 20)
	inv_btn.pressed.connect(func():
		if phone_ui != null: phone_ui.visible = false
		inv_panel.visible = not inv_panel.visible
		if inv_panel.visible: _refresh_inventory()
	)
	icon_row.add_child(inv_btn)

	var menu_btn := Button.new()
	menu_btn.text = "⏸"
	menu_btn.custom_minimum_size = Vector2(46, 44)
	UITheme.style_btn(menu_btn, Color(0.08, 0.11, 0.18, 0.90), Color(0.18, 0.24, 0.36), Color(1, 1, 1, 0.3), Color.WHITE, 14, 20)
	menu_btn.pressed.connect(func():
		if menu_ui != null: menu_ui.open_pause()
	)
	icon_row.add_child(menu_btn)

	var money_panel := PanelContainer.new()
	money_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	money_panel.add_theme_stylebox_override("panel", UITheme.panel(Color(0.04, 0.08, 0.10, 0.80), Color(0.28, 0.88, 0.52, 0.45), 12, 1, 12, 5))
	money_lbl = Label.new()
	money_lbl.text = "%s ₸" % GameState.fmt_kzt(GameState.money_kzt)
	money_lbl.add_theme_font_size_override("font_size", 19)
	money_lbl.add_theme_color_override("font_color", Color(0.36, 0.96, 0.58))
	money_panel.add_child(money_lbl)
	tr_vb.add_child(money_panel)

	fine_lbl = Label.new()
	fine_lbl.text = "Штраф: 0 ₸"
	fine_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	fine_lbl.add_theme_font_size_override("font_size", 13)
	fine_lbl.add_theme_color_override("font_color", Color(1.0, 0.38, 0.42))
	fine_lbl.visible = false
	tr_vb.add_child(fine_lbl)

	stars_lbl = Label.new()
	stars_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	stars_lbl.add_theme_font_size_override("font_size", 20)
	stars_lbl.add_theme_color_override("font_color", Color(1.0, 0.82, 0.18))
	stars_lbl.visible = false
	tr_vb.add_child(stars_lbl)

	# Speedometer (shown only when driving)
	speed_panel = PanelContainer.new()
	speed_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	speed_panel.add_theme_stylebox_override("panel", UITheme.panel(Color(0.05, 0.08, 0.14, 0.82), Color(0.25, 0.82, 1.0, 0.4), 14, 1, 12, 6))
	var svb := VBoxContainer.new()
	svb.add_theme_constant_override("separation", 4)
	speed_lbl = Label.new()
	speed_lbl.text = "0 км/ч"
	speed_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	speed_lbl.add_theme_font_size_override("font_size", 22)
	nitro_bar = ProgressBar.new()
	nitro_bar.min_value = 0
	nitro_bar.max_value = 100
	nitro_bar.value = 100
	nitro_bar.show_percentage = false
	nitro_bar.custom_minimum_size = Vector2(115, 10)
	UITheme.style_progress(nitro_bar, Color(0.14, 0.86, 1.0), Color(1, 1, 1, 0.15), 5)
	svb.add_child(speed_lbl)
	svb.add_child(nitro_bar)
	speed_panel.add_child(svb)
	tr_vb.add_child(speed_panel)

	# === CENTER TOP: Toast Banner ===
	toast_panel = PanelContainer.new()
	toast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast_panel.offset_top = 18
	toast_panel.offset_left = -190
	toast_panel.offset_right = 190
	toast_panel.add_theme_stylebox_override("panel", UITheme.panel(Color(0.06, 0.08, 0.14, 0.90), Color(0.98, 0.80, 0.22, 0.65), 14, 1, 14, 8))
	toast_panel.visible = false
	toast_lbl = Label.new()
	toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast_lbl.add_theme_font_size_override("font_size", 14)
	toast_panel.add_child(toast_lbl)
	root_ctrl.add_child(toast_panel)

	# === ACTION BUTTONS (Enter/Exit Car + POI Interact) ===
	car_toggle_btn = Button.new()
	car_toggle_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	car_toggle_btn.offset_right = -18
	car_toggle_btn.offset_left = -170
	car_toggle_btn.offset_top = -238
	car_toggle_btn.offset_bottom = -190
	UITheme.style_btn(car_toggle_btn, Color(0.10, 0.42, 0.72, 0.92), Color(0.16, 0.56, 0.88), Color(0.45, 0.85, 1.0, 0.75), Color.WHITE, 16, 14)
	car_toggle_btn.pressed.connect(_toggle_vehicle)
	root_ctrl.add_child(car_toggle_btn)

	interact_btn = Button.new()
	interact_btn.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	interact_btn.offset_left = -125
	interact_btn.offset_right = 125
	interact_btn.offset_top = -132
	interact_btn.offset_bottom = -82
	UITheme.style_btn(interact_btn, Color(0.14, 0.58, 0.34, 0.94), Color(0.20, 0.74, 0.44), Color(0.45, 0.96, 0.65, 0.8), Color.WHITE, 16, 15)
	interact_btn.visible = false
	interact_btn.pressed.connect(func(): _open_place(near_poi))
	root_ctrl.add_child(interact_btn)

	# === ON-FOOT CONTROLS ===
	foot_controls = Control.new()
	foot_controls.set_anchors_preset(Control.PRESET_FULL_RECT)
	foot_controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(foot_controls)

	joy_base = Panel.new()
	joy_base.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	joy_base.offset_left = 34
	joy_base.offset_top = -154
	joy_base.offset_right = 154
	joy_base.offset_bottom = -34
	joy_base.add_theme_stylebox_override("panel", UITheme.panel(Color(1, 1, 1, 0.08), Color(1, 1, 1, 0.28), 60, 2, 0, 0))
	joy_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot_controls.add_child(joy_base)

	joy_knob = Panel.new()
	joy_knob.size = Vector2(54, 54)
	joy_knob.position = Vector2(33, 33)
	joy_knob.add_theme_stylebox_override("panel", UITheme.panel(Color(0.98, 0.80, 0.24, 0.75), Color(1, 1, 1, 0.7), 27, 2, 0, 0))
	joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy_base.add_child(joy_knob)

	var jump_btn := Button.new()
	jump_btn.text = "ПРЫЖОК"
	jump_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	jump_btn.offset_right = -24
	jump_btn.offset_left = -126
	jump_btn.offset_top = -108
	jump_btn.offset_bottom = -34
	UITheme.style_btn(jump_btn, Color(0.12, 0.16, 0.26, 0.84), Color(0.22, 0.30, 0.46), Color(1, 1, 1, 0.28), Color.WHITE, 20, 14)
	jump_btn.button_down.connect(func(): GameState.input_jump = true)
	foot_controls.add_child(jump_btn)

	var sprint_btn := Button.new()
	sprint_btn.text = "БЕГ"
	sprint_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	sprint_btn.offset_right = -138
	sprint_btn.offset_left = -222
	sprint_btn.offset_top = -108
	sprint_btn.offset_bottom = -34
	UITheme.style_btn(sprint_btn, Color(0.12, 0.16, 0.26, 0.84), Color(0.22, 0.30, 0.46), Color(0.98, 0.82, 0.24, 0.45), Color.WHITE, 20, 14)
	sprint_btn.button_down.connect(func(): GameState.input_sprint = true)
	sprint_btn.button_up.connect(func(): GameState.input_sprint = false)
	foot_controls.add_child(sprint_btn)

	# === DRIVING CONTROLS ===
	drive_controls = Control.new()
	drive_controls.set_anchors_preset(Control.PRESET_FULL_RECT)
	drive_controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(drive_controls)

	var steer_hb := HBoxContainer.new()
	steer_hb.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	steer_hb.offset_left = 20
	steer_hb.offset_top = -114
	steer_hb.offset_right = 216
	steer_hb.offset_bottom = -20
	steer_hb.add_theme_constant_override("separation", 12)
	drive_controls.add_child(steer_hb)
	steer_hb.add_child(_hold_btn("◀", Vector2(90, 90), Color(0.08, 0.12, 0.20, 0.86), func(d): GameState.input_left = d, 26))
	steer_hb.add_child(_hold_btn("▶", Vector2(90, 90), Color(0.08, 0.12, 0.20, 0.86), func(d): GameState.input_right = d, 26))

	var right_vb := VBoxContainer.new()
	right_vb.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	right_vb.offset_right = -20
	right_vb.offset_left = -236
	right_vb.offset_top = -176
	right_vb.offset_bottom = -20
	right_vb.add_theme_constant_override("separation", 10)
	drive_controls.add_child(right_vb)

	var top_p := HBoxContainer.new()
	top_p.alignment = BoxContainer.ALIGNMENT_END
	top_p.add_theme_constant_override("separation", 8)
	top_p.add_child(_hold_btn("⚡ НИТРО", Vector2(98, 48), Color(0.06, 0.34, 0.50, 0.88), func(d): GameState.input_nitro = d, 13))
	top_p.add_child(_hold_btn("💨 ДРИФТ", Vector2(98, 48), Color(0.46, 0.28, 0.06, 0.88), func(d): GameState.input_drift = d, 13))
	right_vb.add_child(top_p)

	var bot_p := HBoxContainer.new()
	bot_p.alignment = BoxContainer.ALIGNMENT_END
	bot_p.add_theme_constant_override("separation", 10)
	bot_p.add_child(_hold_btn("ТОРМОЗ", Vector2(94, 92), Color(0.46, 0.12, 0.16, 0.88), func(d): GameState.input_brake = d, 14))
	bot_p.add_child(_hold_btn("ГАЗ", Vector2(108, 92), Color(0.10, 0.48, 0.26, 0.90), func(d): GameState.input_gas = d, 18))
	right_vb.add_child(bot_p)

	_build_place_modal()
	_build_big_map_modal()
	_build_inventory_modal()

func _hold_btn(txt: String, min_sz: Vector2, bg: Color, setter: Callable, fsz: int) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = min_sz
	UITheme.style_btn(b, bg, bg.lightened(0.18), Color(1, 1, 1, 0.30), Color.WHITE, 20, fsz)
	b.button_down.connect(func(): setter.call(true))
	b.button_up.connect(func(): setter.call(false))
	return b

func _unhandled_input(event: InputEvent) -> void:
	if not GameState.game_started or GameState.paused:
		return
	if place_panel.visible or map_panel.visible or inv_panel.visible or (phone_ui != null and phone_ui.visible):
		return

	var vw: float = get_viewport().get_visible_rect().size.x
	var vh: float = get_viewport().get_visible_rect().size.y
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			# Left-bottom quadrant -> on-foot virtual joystick
			if not GameState.in_vehicle and t.position.x < vw * 0.42 and t.position.y > vh * 0.42 and joy_touch_id == -1:
				joy_touch_id = t.index
				joy_origin = t.position
			# Anywhere else on open 3D view -> GTA camera orbit!
			elif orbit_touch_id == -1 and t.position.y > 70.0:
				orbit_touch_id = t.index
		else:
			if t.index == joy_touch_id:
				joy_touch_id = -1
				GameState.move_joy = Vector2.ZERO
				joy_knob.position = Vector2(33, 33)
			if t.index == orbit_touch_id:
				orbit_touch_id = -1
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == joy_touch_id:
			var diff := d.position - joy_origin
			if diff.length() > joy_radius:
				diff = diff.normalized() * joy_radius
			GameState.move_joy = diff / joy_radius
			joy_knob.position = Vector2(33, 33) + diff * 0.72
		elif d.index == orbit_touch_id:
			GameState.cam_orbit_delta += d.relative
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_LEFT:
			mouse_dragging = mb.pressed
	elif event is InputEventMouseMotion and mouse_dragging:
		var mm := event as InputEventMouseMotion
		if mm.position.x > vw * 0.25:
			GameState.cam_orbit_delta += mm.relative

func _on_mode_changed(in_veh: bool) -> void:
	drive_controls.visible = in_veh
	foot_controls.visible = not in_veh
	speed_panel.visible = in_veh
	car_toggle_btn.text = "ВЫЙТИ ИЗ АВТО" if in_veh else "СЕСТЬ В АВТО"

func _toggle_vehicle() -> void:
	if GameState.in_vehicle:
		GameState.in_vehicle = false
		if player_char != null:
			player_char.position = GameState.car_position + Vector3(-cos(GameState.car_yaw) * 3.0, 0.0, sin(GameState.car_yaw) * 3.0)
			player_char.rotation.y = GameState.car_yaw
			GameState.player_position = player_char.position
		GameState.mode_changed.emit(false)
	else:
		if GameState.player_position.distance_to(GameState.car_position) <= 9.0:
			GameState.in_vehicle = true
			GameState.cam_yaw_offset = GameState.car_yaw
			GameState.mode_changed.emit(true)
			if GameState.mission_index == 0:
				GameState.add_money(5000)
				GameState.advance_mission()
		else:
			_show_toast("Подойди ближе к машине или вызови её в телефоне!", Color(0.98, 0.78, 0.22))

func _build_place_modal() -> void:
	place_panel = PanelContainer.new()
	place_panel.set_anchors_preset(Control.PRESET_CENTER)
	place_panel.offset_left = -195
	place_panel.offset_right = 195
	place_panel.offset_top = -140
	place_panel.offset_bottom = 140
	place_panel.add_theme_stylebox_override("panel", UITheme.panel(Color(0.06, 0.09, 0.16, 0.96), Color(0.98, 0.80, 0.24, 0.55), 22, 2, 18, 16))
	place_panel.visible = false
	root_ctrl.add_child(place_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	place_title = Label.new()
	place_title.add_theme_font_size_override("font_size", 21)
	place_title.add_theme_color_override("font_color", Color(1.0, 0.84, 0.28))
	place_desc = Label.new()
	place_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	place_desc.add_theme_font_size_override("font_size", 14)
	place_actions = VBoxContainer.new()
	place_actions.add_theme_constant_override("separation", 8)
	var close_btn := Button.new()
	close_btn.text = "Закрыть"
	UITheme.style_btn(close_btn, Color(0.28, 0.14, 0.18), Color(0.42, 0.18, 0.24), Color(1,1,1,0.2), Color.WHITE, 12, 14)
	close_btn.pressed.connect(func(): place_panel.visible = false)

	vb.add_child(place_title)
	vb.add_child(place_desc)
	vb.add_child(place_actions)
	vb.add_child(close_btn)
	place_panel.add_child(vb)

func _build_big_map_modal() -> void:
	map_panel = PanelContainer.new()
	map_panel.set_anchors_preset(Control.PRESET_CENTER)
	map_panel.offset_left = -280
	map_panel.offset_right = 280
	map_panel.offset_top = -230
	map_panel.offset_bottom = 230
	map_panel.add_theme_stylebox_override("panel", UITheme.panel(Color(0.05, 0.08, 0.14, 0.96), Color(0.98, 0.80, 0.24, 0.5), 22, 2, 16, 14))
	map_panel.visible = false
	root_ctrl.add_child(map_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	var hdr := HBoxContainer.new()
	var t := Label.new()
	t.text = "КАРТА ГОРОДА  •  НАВИГАТОР"
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.add_theme_font_size_override("font_size", 18)
	t.add_theme_color_override("font_color", Color(1.0, 0.84, 0.28))
	var close := Button.new()
	close.text = "✕"
	UITheme.style_btn(close, Color(0.32, 0.12, 0.16), Color(0.48, 0.18, 0.22), Color(1,1,1,0.2), Color.WHITE, 10, 14)
	close.pressed.connect(func(): map_panel.visible = false)
	hdr.add_child(t)
	hdr.add_child(close)
	vb.add_child(hdr)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	var big_map := preload("res://scripts/map_canvas.gd").new()
	big_map.is_big = true
	big_map.custom_minimum_size = Vector2(330, 330)
	hb.add_child(big_map)

	var poi_vb := VBoxContainer.new()
	poi_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	poi_vb.add_theme_constant_override("separation", 6)
	for p in GameState.pois:
		var b := Button.new()
		b.text = p["short"]
		UITheme.style_btn(b, Color(0.10, 0.15, 0.24), Color(0.18, 0.28, 0.44), p["color"], Color.WHITE, 10, 13)
		var pid: String = p["id"]
		b.pressed.connect(func():
			GameState.set_gps(pid)
			map_panel.visible = false
		)
		poi_vb.add_child(b)
	hb.add_child(poi_vb)
	vb.add_child(hb)
	map_panel.add_child(vb)

func _build_inventory_modal() -> void:
	inv_panel = PanelContainer.new()
	inv_panel.set_anchors_preset(Control.PRESET_CENTER)
	inv_panel.offset_left = -210
	inv_panel.offset_right = 210
	inv_panel.offset_top = -180
	inv_panel.offset_bottom = 180
	inv_panel.add_theme_stylebox_override("panel", UITheme.panel(Color(0.06, 0.08, 0.15, 0.96), Color(0.70, 0.56, 1.0, 0.55), 22, 2, 16, 14))
	inv_panel.visible = false
	root_ctrl.add_child(inv_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	var hdr := HBoxContainer.new()
	var t := Label.new()
	t.text = "🎒 ИНВЕНТАРЬ"
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.add_theme_font_size_override("font_size", 20)
	t.add_theme_color_override("font_color", Color(0.84, 0.72, 1.0))
	var close := Button.new()
	close.text = "✕"
	UITheme.style_btn(close, Color(0.32, 0.12, 0.16), Color(0.48, 0.18, 0.22), Color(1,1,1,0.2), Color.WHITE, 10, 14)
	close.pressed.connect(func(): inv_panel.visible = false)
	hdr.add_child(t)
	hdr.add_child(close)
	vb.add_child(hdr)

	inv_list = VBoxContainer.new()
	inv_list.add_theme_constant_override("separation", 8)
	vb.add_child(inv_list)
	inv_panel.add_child(vb)

func _refresh_inventory() -> void:
	for c in inv_list.get_children():
		c.queue_free()
	for it in GameState.inventory:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var name_l := Label.new()
		name_l.text = "%s  (x%d)" % [it["name"], int(it["qty"])]
		name_l.add_theme_font_size_override("font_size", 15)
		var desc_l := Label.new()
		desc_l.text = it["desc"]
		desc_l.add_theme_font_size_override("font_size", 11)
		desc_l.add_theme_color_override("font_color", Color(0.72, 0.80, 0.90))
		info.add_child(name_l)
		info.add_child(desc_l)
		row.add_child(info)
		if bool(it.get("usable", false)) and int(it["qty"]) > 0:
			var use_b := Button.new()
			use_b.text = "ИСП."
			UITheme.style_btn(use_b, Color(0.14, 0.50, 0.34), Color(0.20, 0.68, 0.44), Color(0.4, 0.95, 0.6), Color.WHITE, 10, 12)
			var iid: String = it["id"]
			use_b.pressed.connect(func(): GameState.use_item(iid))
			row.add_child(use_b)
		inv_list.add_child(row)

func _open_place(poi: Dictionary) -> void:
	if poi.is_empty(): return
	place_title.text = poi["name"]
	place_desc.text = poi["desc"]
	for c in place_actions.get_children():
		c.queue_free()

	var id: String = poi["id"]
	if id == "baiterek":
		_add_action("Сделать фото (+5 000 ₸)", func(): GameState.add_money(5000); _show_toast("Фото у Байтерека! +5 000 ₸", Color(1,0.85,0.2)))
	elif id == "khanshatyr":
		_add_action("Отдохнуть (+энергетик, +3 000 ₸)", func():
			GameState.nitro = 100.0
			GameState.add_money(3000)
			GameState.add_item("energy", "Энергетик Gorilla", "100% нитро и бодрость", 1, true)
		)
	elif id == "pcclub":
		_add_action("Сыграть турнир CS (+15 000 ₸)", func():
			GameState.add_money(15000)
			if GameState.mission_index == 1: GameState.advance_mission()
		)
		_add_action("Купить антирадар (30 000 ₸)", func():
			if GameState.spend_money(30000):
				GameState.has_radar = true
				GameState.add_item("radar", "Антирадар Сергек", "Снижает все штрафы на 50%", 1, false)
		)
	elif id == "trc":
		_add_action("Турбо-мотор УР.+1 (25 000 ₸)", func():
			if GameState.spend_money(25000):
				GameState.engine_level = min(5, GameState.engine_level + 1)
				if GameState.mission_index == 2: GameState.advance_mission()
		)
		_add_action("Перекраска + Неон (8 000 ₸)", func():
			if GameState.spend_money(8000):
				GameState.car_color_idx += 1
				GameState.has_neon = true
				if player_car != null: player_car.refresh_appearance()
		)
		_add_action("Купить энергетик + ремкомплект (4 000 ₸)", func():
			if GameState.spend_money(4000):
				GameState.add_item("energy", "Энергетик Gorilla", "100% нитро и бодрость", 1, true)
				GameState.add_item("repair", "Ремкомплект", "Ремонт кузова на 100%", 1, true)
		)
	elif id == "vipclub":
		_add_action("VIP-контракт на арену (+20 000 ₸)", func():
			GameState.add_money(20000)
			GameState.add_item("vip_pass", "VIP Пропуск", "Доступ в лаунж ALMATY NIGHT", 1, false)
			if GameState.mission_index == 3: GameState.advance_mission()
		)
		_add_action("Списать штрафы по связям (-10 000 ₸)", func():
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
	UITheme.style_btn(b, Color(0.12, 0.24, 0.42), Color(0.18, 0.36, 0.62), Color(0.45, 0.78, 1.0, 0.5), Color.WHITE, 12, 14)
	b.pressed.connect(callback)
	place_actions.add_child(b)

func _update_wanted_ui(stars: int) -> void:
	stars_lbl.visible = stars > 0
	stars_lbl.text = "★".repeat(stars)

func _update_mission_ui(idx: int) -> void:
	var m: Dictionary = GameState.missions[min(idx, GameState.missions.size() - 1)]
	mission_lbl.text = m["title"] + ": " + m["desc"]

func _update_arena_ui(active: bool, score: int, time_left: float) -> void:
	arena_lbl.visible = active
	arena_lbl.text = "Арена: %d/8  |  %dс" % [score, int(ceil(time_left))]

func _show_toast(msg: String, col: Color) -> void:
	toast_lbl.text = msg
	toast_lbl.add_theme_color_override("font_color", col)
	toast_panel.visible = true
	toast_timer = 2.8

func _process(delta: float) -> void:
	if not visible: return
	clock_lbl.text = "%s  •  %s" % [GameState.get_game_clock_str(), "За рулём" if GameState.in_vehicle else "Пешком"]
	speed_lbl.text = "%d км/ч" % int(GameState.car_speed_kmh)
	nitro_bar.value = GameState.nitro

	if toast_timer > 0.0:
		toast_timer -= delta
		if toast_timer <= 0.0:
			toast_panel.visible = false

	if flash_alpha > 0.0:
		flash_alpha = max(0.0, flash_alpha - delta * 2.8)
		flash_rect.color = Color(1, 1, 1, flash_alpha)

	# Show Enter Car button smartly when near car on foot, or Exit always when driving
	var dist_car: float = GameState.player_position.distance_to(GameState.car_position)
	car_toggle_btn.visible = GameState.in_vehicle or (dist_car <= 12.0)

	var active_pos: Vector3 = GameState.get_active_position()
	var found: Dictionary = {}
	for p in GameState.pois:
		if active_pos.distance_to(p["pos"]) < p["radius"]:
			found = p
			break
	near_poi = found
	if not found.is_empty() and not GameState.arena_active:
		interact_btn.visible = true
		interact_btn.text = "ВОЙТИ: " + found["short"]
	else:
		interact_btn.visible = false
