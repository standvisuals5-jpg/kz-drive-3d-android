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
var gps_dist_lbl: Label
var speed_panel: PanelContainer
var speed_lbl: Label
var car_hp_bar: ProgressBar
var nitro_bar: ProgressBar
var hp_bar: ProgressBar
var stamina_bar: ProgressBar
var mission_lbl: Label
var arena_lbl: Label
var toast_panel: PanelContainer
var toast_lbl: Label
var toast_timer: float = 0.0
var flash_rect: ColorRect
var flash_alpha: float = 0.0
var hint_lbl: Label
var hint_timer: float = 0.0

var interact_btn: Button
var car_toggle_btn: Button
var foot_controls: Control
var drive_controls: Control

# Multi-touch tracked buttons (solves Android GAS + STEER + ORBIT simultaneously!)
var touch_roles: Dictionary = {} # finger_id -> String
var btn_left: PanelContainer
var btn_right: PanelContainer
var btn_gas: PanelContainer
var btn_brake: PanelContainer
var btn_drift: PanelContainer
var btn_nitro: PanelContainer
var btn_jump: PanelContainer
var btn_sprint: PanelContainer

# Dynamic floating joystick
var joy_base: Panel
var joy_knob: Panel
var joy_origin: Vector2 = Vector2.ZERO
var joy_default_pos: Vector2 = Vector2(36, 0)
var joy_radius: float = 52.0

var mouse_dragging: bool = false

# Modals
var near_poi: Dictionary = {}
var place_panel: PanelContainer
var place_title: Label
var place_desc: Label
var place_actions: VBoxContainer
var map_panel: PanelContainer
var big_map_ctrl: Control
var inv_panel: PanelContainer
var inv_grid: GridContainer
var inv_detail_title: Label
var inv_detail_desc: Label
var inv_use_btn: Button
var inv_cat: String = "all"
var selected_item_id: String = ""

func _ready() -> void:
	layer = 10
	visible = false
	_build_hud()
	GameState.game_started_changed.connect(func(started: bool):
		visible = started
		if started and not GameState.control_hint_shown:
			GameState.control_hint_shown = true
			hint_timer = 5.5
			hint_lbl.visible = true
	)
	GameState.mode_changed.connect(_on_mode_changed)
	GameState.money_changed.connect(func(v: int): money_lbl.text = "%s ₸" % GameState.fmt_kzt(v))
	GameState.fines_changed.connect(func(v: int):
		fine_lbl.text = "Штраф: %s ₸" % GameState.fmt_kzt(v)
		fine_lbl.visible = v > 0
	)
	GameState.wanted_changed.connect(_update_wanted_ui)
	GameState.mission_changed.connect(_update_mission_ui)
	GameState.toast_requested.connect(_show_toast)
	GameState.flash_requested.connect(func(): flash_alpha = 0.85)
	GameState.arena_updated.connect(_update_arena_ui)
	GameState.inventory_changed.connect(_refresh_inventory)
	_update_mission_ui(GameState.mission_index)
	_on_mode_changed(GameState.in_vehicle)

func _build_hud() -> void:
	root_ctrl = Control.new()
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_ctrl)

	# Fullscreen camera/Sergek flash
	flash_rect = ColorRect.new()
	flash_rect.color = Color(1, 1, 1, 0)
	flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(flash_rect)

	# === TOP LEFT: GTA Radar Minimap + HP/Stamina Bars + Mission Pill ===
	var radar_wrap := PanelContainer.new()
	radar_wrap.position = Vector2(14, 14)
	radar_wrap.add_theme_stylebox_override("panel", UITheme.panel(Color(0.04, 0.07, 0.13, 0.90), Color(0.28, 0.86, 1.0, 0.40), 14, 2, 4, 4))
	root_ctrl.add_child(radar_wrap)

	var r_vb := VBoxContainer.new()
	r_vb.add_theme_constant_override("separation", 4)
	radar_wrap.add_child(r_vb)

	var radar_btn := Button.new()
	radar_btn.custom_minimum_size = Vector2(146, 114)
	radar_btn.flat = true
	radar_btn.focus_mode = Control.FOCUS_NONE
	var minimap := preload("res://scripts/map_canvas.gd").new()
	minimap.is_big = false
	minimap.set_anchors_preset(Control.PRESET_FULL_RECT)
	minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	radar_btn.add_child(minimap)
	radar_btn.pressed.connect(func():
		GameState.sfx_requested.emit("click")
		map_panel.visible = not map_panel.visible
	)
	r_vb.add_child(radar_btn)

	# GTA V-style Health & Stamina micro-bars right under minimap
	var bars_hb := HBoxContainer.new()
	bars_hb.add_theme_constant_override("separation", 4)
	hp_bar = ProgressBar.new(); hp_bar.show_percentage = false; hp_bar.max_value = 100; hp_bar.value = 100
	hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL; hp_bar.custom_minimum_size = Vector2(0, 7)
	UITheme.style_progress(hp_bar, Color(0.26, 0.90, 0.48), Color(1, 1, 1, 0.16), 3)
	stamina_bar = ProgressBar.new(); stamina_bar.show_percentage = false; stamina_bar.max_value = 100; stamina_bar.value = 100
	stamina_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL; stamina_bar.custom_minimum_size = Vector2(0, 7)
	UITheme.style_progress(stamina_bar, Color(0.22, 0.80, 1.0), Color(1, 1, 1, 0.16), 3)
	bars_hb.add_child(hp_bar); bars_hb.add_child(stamina_bar)
	r_vb.add_child(bars_hb)

	gps_dist_lbl = Label.new()
	gps_dist_lbl.text = "GPS: Байтерек"
	gps_dist_lbl.add_theme_font_size_override("font_size", 11)
	gps_dist_lbl.add_theme_color_override("font_color", Color(1.0, 0.84, 0.24))
	r_vb.add_child(gps_dist_lbl)

	# Mission + Clock pill
	var m_panel := PanelContainer.new()
	m_panel.position = Vector2(14, 168)
	m_panel.custom_minimum_size = Vector2(218, 0)
	m_panel.add_theme_stylebox_override("panel", UITheme.panel(Color(0.05, 0.08, 0.14, 0.80), Color(1.0, 0.82, 0.22, 0.35), 12, 1, 10, 6))
	root_ctrl.add_child(m_panel)
	var m_vb := VBoxContainer.new()
	m_vb.add_theme_constant_override("separation", 2)
	clock_lbl = Label.new()
	clock_lbl.add_theme_font_size_override("font_size", 11)
	clock_lbl.add_theme_color_override("font_color", Color(0.72, 0.86, 1.0))
	mission_lbl = Label.new()
	mission_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mission_lbl.add_theme_font_size_override("font_size", 12)
	mission_lbl.add_theme_color_override("font_color", Color(0.98, 0.94, 0.78))
	arena_lbl = Label.new()
	arena_lbl.add_theme_font_size_override("font_size", 13)
	arena_lbl.add_theme_color_override("font_color", Color(1.0, 0.56, 0.22))
	arena_lbl.visible = false
	m_vb.add_child(clock_lbl); m_vb.add_child(mission_lbl); m_vb.add_child(arena_lbl)
	m_panel.add_child(m_vb)

	# === TOP RIGHT: Crisp Vector Icon Bar + Money + Stars + Speedometer ===
	var tr_vb := VBoxContainer.new()
	tr_vb.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tr_vb.offset_right = -14; tr_vb.offset_left = -310; tr_vb.offset_top = 14
	tr_vb.add_theme_constant_override("separation", 6)
	root_ctrl.add_child(tr_vb)

	var icon_row := HBoxContainer.new()
	icon_row.alignment = BoxContainer.ALIGNMENT_END
	icon_row.add_theme_constant_override("separation", 8)
	tr_vb.add_child(icon_row)

	icon_row.add_child(_icon_btn("phone", Color(0.08, 0.30, 0.52, 0.92), Color(0.38, 0.86, 1.0, 0.75), func():
		inv_panel.visible = false; map_panel.visible = false
		if phone_ui != null: phone_ui.toggle_phone()
	))
	icon_row.add_child(_icon_btn("bag", Color(0.24, 0.16, 0.38, 0.92), Color(0.76, 0.58, 1.0, 0.7), func():
		if phone_ui != null: phone_ui.visible = false
		map_panel.visible = false
		inv_panel.visible = not inv_panel.visible
		if inv_panel.visible: _refresh_inventory()
	))
	icon_row.add_child(_icon_btn("map", Color(0.10, 0.36, 0.30, 0.92), Color(0.34, 0.92, 0.68, 0.7), func():
		if phone_ui != null: phone_ui.visible = false
		inv_panel.visible = false
		map_panel.visible = not map_panel.visible
	))
	icon_row.add_child(_icon_btn("pause", Color(0.08, 0.12, 0.20, 0.92), Color(1, 1, 1, 0.35), func():
		GameState.sfx_requested.emit("click")
		if menu_ui != null: menu_ui.open_pause()
	))

	var money_panel := PanelContainer.new()
	money_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	money_panel.add_theme_stylebox_override("panel", UITheme.panel(Color(0.04, 0.08, 0.11, 0.84), Color(0.28, 0.90, 0.54, 0.50), 12, 1, 12, 5))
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

	speed_panel = PanelContainer.new()
	speed_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	speed_panel.add_theme_stylebox_override("panel", UITheme.panel(Color(0.05, 0.08, 0.14, 0.84), Color(0.24, 0.84, 1.0, 0.45), 14, 1, 12, 7))
	var svb := VBoxContainer.new()
	svb.add_theme_constant_override("separation", 4)
	speed_lbl = Label.new(); speed_lbl.text = "0 км/ч"; speed_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	speed_lbl.add_theme_font_size_override("font_size", 22)
	nitro_bar = ProgressBar.new(); nitro_bar.show_percentage = false; nitro_bar.max_value = 100; nitro_bar.value = 100
	nitro_bar.custom_minimum_size = Vector2(124, 8)
	UITheme.style_progress(nitro_bar, Color(0.14, 0.88, 1.0), Color(1, 1, 1, 0.16), 4)
	car_hp_bar = ProgressBar.new(); car_hp_bar.show_percentage = false; car_hp_bar.max_value = 100; car_hp_bar.value = 100
	car_hp_bar.custom_minimum_size = Vector2(124, 5)
	UITheme.style_progress(car_hp_bar, Color(0.32, 0.94, 0.56), Color(1, 1, 1, 0.14), 3)
	svb.add_child(speed_lbl); svb.add_child(nitro_bar); svb.add_child(car_hp_bar)
	speed_panel.add_child(svb)
	tr_vb.add_child(speed_panel)

	# === CENTER TOP: Toast Banner ===
	toast_panel = PanelContainer.new()
	toast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast_panel.offset_top = 18; toast_panel.offset_left = -200; toast_panel.offset_right = 200
	toast_panel.add_theme_stylebox_override("panel", UITheme.panel(Color(0.05, 0.08, 0.14, 0.92), Color(1.0, 0.82, 0.24, 0.72), 14, 1, 14, 8))
	toast_panel.visible = false
	toast_lbl = Label.new(); toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; toast_lbl.add_theme_font_size_override("font_size", 14)
	toast_panel.add_child(toast_lbl)
	root_ctrl.add_child(toast_panel)

	# One-time gesture hint for camera rotation
	hint_lbl = Label.new()
	hint_lbl.text = "Свайпай по экрану, чтобы крутить камеру 360°"
	hint_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	hint_lbl.offset_top = 74; hint_lbl.offset_left = -200; hint_lbl.offset_right = 200
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_lbl.add_theme_font_size_override("font_size", 13)
	hint_lbl.add_theme_color_override("font_color", Color(0.86, 0.94, 1.0, 0.92))
	hint_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	hint_lbl.add_theme_constant_override("outline_size", 4)
	hint_lbl.visible = false
	root_ctrl.add_child(hint_lbl)

	# === CONTEXT BUTTONS (Enter/Exit Car + POI Interact) ===
	car_toggle_btn = Button.new()
	car_toggle_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	car_toggle_btn.offset_right = -18; car_toggle_btn.offset_left = -168
	car_toggle_btn.offset_top = -244; car_toggle_btn.offset_bottom = -196
	UITheme.style_btn(car_toggle_btn, Color(0.10, 0.42, 0.72, 0.94), Color(0.16, 0.56, 0.88), Color(0.45, 0.85, 1.0, 0.75), Color.WHITE, 16, 14)
	car_toggle_btn.pressed.connect(_toggle_vehicle)
	root_ctrl.add_child(car_toggle_btn)

	interact_btn = Button.new()
	interact_btn.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	interact_btn.offset_left = -132; interact_btn.offset_right = 132
	interact_btn.offset_top = -136; interact_btn.offset_bottom = -84
	UITheme.style_btn(interact_btn, Color(0.12, 0.56, 0.34, 0.96), Color(0.20, 0.74, 0.44), Color(0.45, 0.96, 0.65, 0.85), Color.WHITE, 16, 15)
	interact_btn.visible = false
	interact_btn.pressed.connect(func(): _open_place(near_poi))
	root_ctrl.add_child(interact_btn)

	# === ON-FOOT CONTROLS (True Multi-Touch!) ===
	foot_controls = Control.new()
	foot_controls.set_anchors_preset(Control.PRESET_FULL_RECT)
	foot_controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(foot_controls)

	joy_base = Panel.new()
	joy_base.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	joy_base.offset_left = 36; joy_base.offset_top = -156; joy_base.offset_right = 156; joy_base.offset_bottom = -36
	joy_base.add_theme_stylebox_override("panel", UITheme.panel(Color(1, 1, 1, 0.08), Color(1, 1, 1, 0.28), 60, 2, 0, 0))
	joy_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot_controls.add_child(joy_base)

	joy_knob = Panel.new()
	joy_knob.size = Vector2(54, 54); joy_knob.position = Vector2(33, 33)
	joy_knob.add_theme_stylebox_override("panel", UITheme.panel(Color(1.0, 0.82, 0.22, 0.82), Color(1, 1, 1, 0.75), 27, 2, 0, 0))
	joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy_base.add_child(joy_knob)

	btn_jump = _touch_pad("ПРЫЖОК", Color(0.11, 0.16, 0.26, 0.84), Color(1, 1, 1, 0.30), 14)
	btn_jump.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn_jump.offset_right = -24; btn_jump.offset_left = -126; btn_jump.offset_top = -112; btn_jump.offset_bottom = -34
	foot_controls.add_child(btn_jump)

	btn_sprint = _touch_pad("БЕГ", Color(0.11, 0.16, 0.26, 0.84), Color(1.0, 0.82, 0.22, 0.55), 14)
	btn_sprint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn_sprint.offset_right = -138; btn_sprint.offset_left = -224; btn_sprint.offset_top = -112; btn_sprint.offset_bottom = -34
	foot_controls.add_child(btn_sprint)

	# === DRIVING CONTROLS (True Multi-Touch Panels!) ===
	drive_controls = Control.new()
	drive_controls.set_anchors_preset(Control.PRESET_FULL_RECT)
	drive_controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(drive_controls)

	btn_left = _touch_pad("◀", Color(0.08, 0.12, 0.21, 0.86), Color(0.32, 0.84, 1.0, 0.42), 28)
	btn_left.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	btn_left.offset_left = 20; btn_left.offset_top = -118; btn_left.offset_right = 112; btn_left.offset_bottom = -22
	drive_controls.add_child(btn_left)

	btn_right = _touch_pad("▶", Color(0.08, 0.12, 0.21, 0.86), Color(0.32, 0.84, 1.0, 0.42), 28)
	btn_right.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	btn_right.offset_left = 124; btn_right.offset_top = -118; btn_right.offset_right = 216; btn_right.offset_bottom = -22
	drive_controls.add_child(btn_right)

	btn_nitro = _touch_pad("НИТРО", Color(0.06, 0.34, 0.52, 0.88), Color(0.24, 0.90, 1.0, 0.65), 13)
	btn_nitro.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn_nitro.offset_right = -126; btn_nitro.offset_left = -226; btn_nitro.offset_top = -174; btn_nitro.offset_bottom = -124
	drive_controls.add_child(btn_nitro)

	btn_drift = _touch_pad("ДРИФТ", Color(0.48, 0.28, 0.06, 0.88), Color(1.0, 0.72, 0.20, 0.65), 13)
	btn_drift.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn_drift.offset_right = -20; btn_drift.offset_left = -118; btn_drift.offset_top = -174; btn_drift.offset_bottom = -124
	drive_controls.add_child(btn_drift)

	btn_brake = _touch_pad("ТОРМОЗ", Color(0.48, 0.12, 0.16, 0.90), Color(1.0, 0.36, 0.40, 0.6), 14)
	btn_brake.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn_brake.offset_right = -134; btn_brake.offset_left = -230; btn_brake.offset_top = -114; btn_brake.offset_bottom = -22
	drive_controls.add_child(btn_brake)

	btn_gas = _touch_pad("ГАЗ", Color(0.10, 0.50, 0.28, 0.92), Color(0.36, 0.96, 0.58, 0.7), 18)
	btn_gas.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn_gas.offset_right = -20; btn_gas.offset_left = -124; btn_gas.offset_top = -114; btn_gas.offset_bottom = -22
	drive_controls.add_child(btn_gas)

	_build_place_modal()
	_build_big_map_modal()
	_build_inventory_modal()

func _icon_btn(icon_id: String, bg: Color, border: Color, cb: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(46, 44)
	UITheme.style_btn(b, bg, bg.lightened(0.16), border, Color.WHITE, 14, 14)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ic := UIIcon.make(icon_id, Color.WHITE, Vector2(22, 22))
	cc.add_child(ic)
	b.add_child(cc)
	b.pressed.connect(cb)
	return b

func _touch_pad(txt: String, bg: Color, border: Color, fsz: int) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", UITheme.panel(bg, border, 20, 2, 4, 4))
	var lbl := Label.new()
	lbl.text = txt
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", fsz)
	lbl.add_theme_color_override("font_color", Color.WHITE)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(lbl)
	return p

func _set_role_state(role: String, pressed: bool) -> void:
	match role:
		"left": GameState.input_left = pressed
		"right": GameState.input_right = pressed
		"gas": GameState.input_gas = pressed
		"brake": GameState.input_brake = pressed
		"drift": GameState.input_drift = pressed
		"nitro": GameState.input_nitro = pressed
		"jump":
			if pressed: GameState.input_jump = true
		"sprint": GameState.input_sprint = pressed

func _hit_pad(pos: Vector2) -> String:
	if GameState.in_vehicle:
		if btn_left.get_global_rect().grow(8).has_point(pos): return "left"
		if btn_right.get_global_rect().grow(8).has_point(pos): return "right"
		if btn_gas.get_global_rect().grow(8).has_point(pos): return "gas"
		if btn_brake.get_global_rect().grow(8).has_point(pos): return "brake"
		if btn_drift.get_global_rect().grow(8).has_point(pos): return "drift"
		if btn_nitro.get_global_rect().grow(8).has_point(pos): return "nitro"
	else:
		if btn_jump.get_global_rect().grow(8).has_point(pos): return "jump"
		if btn_sprint.get_global_rect().grow(8).has_point(pos): return "sprint"
	return ""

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
			var pad: String = _hit_pad(t.position)
			if pad != "":
				touch_roles[t.index] = pad
				_set_role_state(pad, true)
			elif not GameState.in_vehicle and t.position.x < vw * 0.42 and t.position.y > vh * 0.36 and not touch_roles.values().has("joy"):
				touch_roles[t.index] = "joy"
				joy_origin = t.position
				joy_base.position = t.position - joy_base.size * 0.5
				joy_knob.position = Vector2(33, 33)
			elif t.position.y > 62.0:
				touch_roles[t.index] = "orbit"
		else:
			if touch_roles.has(t.index):
				var role: String = str(touch_roles[t.index])
				touch_roles.erase(t.index)
				if role == "joy":
					GameState.move_joy = Vector2.ZERO
					joy_knob.position = Vector2(33, 33)
					joy_base.position = Vector2(36, vh - 156)
				elif role != "orbit":
					_set_role_state(role, false)
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if not touch_roles.has(d.index):
			return
		var role: String = str(touch_roles[d.index])
		if role == "joy":
			var diff: Vector2 = d.position - joy_origin
			if diff.length() > joy_radius:
				diff = diff.normalized() * joy_radius
			GameState.move_joy = diff / joy_radius
			joy_knob.position = Vector2(33, 33) + diff * 0.72
		elif role == "orbit":
			GameState.cam_orbit_delta += d.relative
		elif role == "left" or role == "right":
			# Allow smooth thumb slide between steering pads!
			var new_pad: String = _hit_pad(d.position)
			if (new_pad == "left" or new_pad == "right") and new_pad != role:
				_set_role_state(role, false)
				touch_roles[d.index] = new_pad
				_set_role_state(new_pad, true)
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_LEFT:
			mouse_dragging = mb.pressed
	elif event is InputEventMouseMotion and mouse_dragging and event.device != InputEvent.DEVICE_ID_EMULATION:
		var mm := event as InputEventMouseMotion
		GameState.cam_orbit_delta += mm.relative

func _on_mode_changed(in_veh: bool) -> void:
	drive_controls.visible = in_veh
	foot_controls.visible = not in_veh
	speed_panel.visible = in_veh
	car_toggle_btn.text = "ВЫЙТИ ИЗ АВТО" if in_veh else "СЕСТЬ В АВТО"
	# Clear held touch controls cleanly on mode switch
	touch_roles.clear()
	GameState.input_left = false; GameState.input_right = false
	GameState.input_gas = false; GameState.input_brake = false
	GameState.input_drift = false; GameState.input_nitro = false
	GameState.input_sprint = false; GameState.move_joy = Vector2.ZERO

func _toggle_vehicle() -> void:
	GameState.sfx_requested.emit("click")
	if GameState.in_vehicle:
		GameState.in_vehicle = false
		if player_char != null:
			player_char.position = GameState.car_position + Vector3(-cos(GameState.car_yaw) * 3.0, 0.0, sin(GameState.car_yaw) * 3.0)
			player_char.rotation.y = GameState.car_yaw
			GameState.player_position = player_char.position
		GameState.mode_changed.emit(false)
	else:
		if not GameState.has_any_car():
			_show_toast("У тебя пока нет машины! Зайди в Автосалон или телефон.", Color(1.0, 0.72, 0.24))
			return
		if GameState.player_position.distance_to(GameState.car_position) <= 10.0:
			GameState.in_vehicle = true
			GameState.cam_yaw_offset = GameState.car_yaw
			GameState.mode_changed.emit(true)
		else:
			_show_toast("Подойди ближе к машине или вызови её через телефон!", Color(1.0, 0.78, 0.24))

func _build_place_modal() -> void:
	place_panel = PanelContainer.new()
	place_panel.set_anchors_preset(Control.PRESET_CENTER)
	place_panel.offset_left = -225; place_panel.offset_right = 225
	place_panel.offset_top = -185; place_panel.offset_bottom = 185
	place_panel.add_theme_stylebox_override("panel", UITheme.panel(Color(0.05, 0.08, 0.15, 0.97), Color(1.0, 0.82, 0.24, 0.60), 22, 2, 18, 16))
	place_panel.visible = false
	root_ctrl.add_child(place_panel)

	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 8)
	place_title = Label.new(); place_title.add_theme_font_size_override("font_size", 20)
	place_title.add_theme_color_override("font_color", Color(1.0, 0.84, 0.26))
	place_desc = Label.new(); place_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; place_desc.add_theme_font_size_override("font_size", 13)
	var sc := ScrollContainer.new(); sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	place_actions = VBoxContainer.new(); place_actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	place_actions.add_theme_constant_override("separation", 7)
	sc.add_child(place_actions)
	var close_btn := Button.new(); close_btn.text = "Закрыть"
	UITheme.style_btn(close_btn, Color(0.32, 0.12, 0.16), Color(0.46, 0.18, 0.24), Color(1, 1, 1, 0.2), Color.WHITE, 12, 14)
	close_btn.pressed.connect(func(): place_panel.visible = false)
	vb.add_child(place_title); vb.add_child(place_desc); vb.add_child(sc); vb.add_child(close_btn)
	place_panel.add_child(vb)

func _build_big_map_modal() -> void:
	map_panel = PanelContainer.new()
	map_panel.set_anchors_preset(Control.PRESET_CENTER)
	map_panel.offset_left = -310; map_panel.offset_right = 310
	map_panel.offset_top = -238; map_panel.offset_bottom = 238
	map_panel.add_theme_stylebox_override("panel", UITheme.panel(Color(0.04, 0.07, 0.13, 0.97), Color(1.0, 0.80, 0.22, 0.55), 22, 2, 16, 14))
	map_panel.visible = false
	root_ctrl.add_child(map_panel)

	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 8)
	var hdr := HBoxContainer.new(); hdr.add_theme_constant_override("separation", 8)
	var t := Label.new(); t.text = "КАРТА ГОРОДА  •  НАЖМИ ДЛЯ МЕТКИ"
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.add_theme_font_size_override("font_size", 16); t.add_theme_color_override("font_color", Color(1.0, 0.84, 0.24))
	var z_in := Button.new(); z_in.text = "+"
	UITheme.style_btn(z_in, Color(0.14, 0.22, 0.34), Color(0.22, 0.34, 0.52), Color(1, 1, 1, 0.25), Color.WHITE, 10, 14)
	z_in.pressed.connect(func(): big_map_ctrl.zoom_by(1.25))
	var z_out := Button.new(); z_out.text = "-"
	UITheme.style_btn(z_out, Color(0.14, 0.22, 0.34), Color(0.22, 0.34, 0.52), Color(1, 1, 1, 0.25), Color.WHITE, 10, 14)
	z_out.pressed.connect(func(): big_map_ctrl.zoom_by(0.80))
	var close := Button.new(); close.text = "✕"
	UITheme.style_btn(close, Color(0.36, 0.12, 0.16), Color(0.50, 0.18, 0.22), Color(1, 1, 1, 0.2), Color.WHITE, 10, 14)
	close.pressed.connect(func(): map_panel.visible = false)
	hdr.add_child(t); hdr.add_child(z_in); hdr.add_child(z_out); hdr.add_child(close)
	vb.add_child(hdr)

	var hb := HBoxContainer.new(); hb.add_theme_constant_override("separation", 12)
	big_map_ctrl = preload("res://scripts/map_canvas.gd").new()
	big_map_ctrl.is_big = true
	big_map_ctrl.custom_minimum_size = Vector2(360, 360)
	hb.add_child(big_map_ctrl)

	var poi_vb := VBoxContainer.new()
	poi_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	poi_vb.add_theme_constant_override("separation", 5)
	for p in GameState.pois:
		var b := Button.new()
		b.text = str(p["short"])
		UITheme.style_btn(b, Color(0.09, 0.14, 0.23), Color(0.18, 0.28, 0.44), p["color"], Color.WHITE, 10, 12)
		var pid: String = str(p["id"])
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
	inv_panel.offset_left = -280; inv_panel.offset_right = 280
	inv_panel.offset_top = -220; inv_panel.offset_bottom = 220
	inv_panel.add_theme_stylebox_override("panel", UITheme.panel(Color(0.05, 0.07, 0.14, 0.97), Color(0.72, 0.56, 1.0, 0.60), 22, 2, 16, 14))
	inv_panel.visible = false
	root_ctrl.add_child(inv_panel)

	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 10)
	var hdr := HBoxContainer.new()
	var t := Label.new(); t.text = "ИНВЕНТАРЬ И СТАТУС"
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.add_theme_font_size_override("font_size", 19); t.add_theme_color_override("font_color", Color(0.86, 0.74, 1.0))
	var close := Button.new(); close.text = "✕"
	UITheme.style_btn(close, Color(0.36, 0.12, 0.16), Color(0.50, 0.18, 0.22), Color(1, 1, 1, 0.2), Color.WHITE, 10, 14)
	close.pressed.connect(func(): inv_panel.visible = false)
	hdr.add_child(t); hdr.add_child(close)
	vb.add_child(hdr)

	# Category tabs
	var tabs := HBoxContainer.new(); tabs.add_theme_constant_override("separation", 6)
	for td in [["all", "Все"], ["consumable", "Расходники"], ["vehicle", "Транспорт"], ["doc", "Документы"]]:
		var tb := Button.new(); tb.text = str(td[1])
		UITheme.style_btn(tb, Color(0.11, 0.15, 0.24), Color(0.22, 0.28, 0.44), Color(1, 1, 1, 0.2), Color.WHITE, 10, 12)
		var cat_id: String = str(td[0])
		tb.pressed.connect(func():
			inv_cat = cat_id
			_refresh_inventory()
		)
		tabs.add_child(tb)
	vb.add_child(tabs)

	var content := HBoxContainer.new()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 12)
	vb.add_child(content)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(310, 220)
	inv_grid = GridContainer.new()
	inv_grid.columns = 2
	inv_grid.add_theme_constant_override("h_separation", 8)
	inv_grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(inv_grid)
	content.add_child(scroll)

	# Selected item detail panel
	var detail_p := PanelContainer.new()
	detail_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_p.add_theme_stylebox_override("panel", UITheme.panel(Color(0.08, 0.11, 0.19, 0.94), Color(1, 1, 1, 0.14), 14, 1, 12, 12))
	var dvb := VBoxContainer.new(); dvb.add_theme_constant_override("separation", 8)
	inv_detail_title = Label.new(); inv_detail_title.text = "Выбери предмет"
	inv_detail_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inv_detail_title.add_theme_font_size_override("font_size", 15)
	inv_detail_title.add_theme_color_override("font_color", Color(1.0, 0.84, 0.26))
	inv_detail_desc = Label.new(); inv_detail_desc.text = "Нажми на ячейку слева, чтобы увидеть описание и действие."
	inv_detail_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inv_detail_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inv_detail_desc.add_theme_font_size_override("font_size", 12)
	inv_use_btn = Button.new(); inv_use_btn.text = "ИСПОЛЬЗОВАТЬ"
	inv_use_btn.visible = false
	UITheme.style_btn(inv_use_btn, Color(0.12, 0.54, 0.34), Color(0.18, 0.70, 0.44), Color(0.4, 0.95, 0.6), Color.WHITE, 12, 13)
	inv_use_btn.pressed.connect(func():
		if selected_item_id != "":
			GameState.use_item(selected_item_id)
			_refresh_inventory()
	)
	dvb.add_child(inv_detail_title); dvb.add_child(inv_detail_desc); dvb.add_child(inv_use_btn)
	detail_p.add_child(dvb)
	content.add_child(detail_p)

	inv_panel.add_child(vb)

func _item_icon(item_id: String) -> String:
	match item_id:
		"phone": return "phone"
		"kaspi_card", "bus_pass", "vip_pass": return "card"
		"car_key", "rental_key": return "key"
		"energy": return "bolt"
		"doner": return "food"
		"repair": return "wrench"
		"radar": return "camera"
		_: return "bag"

func _rarity_color(r: String) -> Color:
	match r:
		"gold": return Color(1.0, 0.82, 0.22)
		"red": return Color(0.98, 0.34, 0.36)
		"cyan": return Color(0.22, 0.88, 1.0)
		"green": return Color(0.30, 0.92, 0.54)
		_: return Color(0.54, 0.68, 0.98)

func _refresh_inventory() -> void:
	for c in inv_grid.get_children():
		c.queue_free()
	for it in GameState.inventory:
		if int(it["qty"]) <= 0:
			continue
		if inv_cat != "all" and str(it.get("cat", "consumable")) != inv_cat:
			continue
		var rcol: Color = _rarity_color(str(it.get("rarity", "blue")))
		var b := Button.new()
		b.custom_minimum_size = Vector2(142, 74)
		var is_sel: bool = (str(it["id"]) == selected_item_id)
		UITheme.style_btn(b, Color(0.10, 0.14, 0.24) if not is_sel else Color(0.18, 0.24, 0.40), Color(0.20, 0.26, 0.42), rcol, Color.WHITE, 14, 11)
		var hb := HBoxContainer.new()
		hb.set_anchors_preset(Control.PRESET_FULL_RECT)
		hb.offset_left = 8; hb.offset_right = -8
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_theme_constant_override("separation", 6)
		var ic := UIIcon.make(_item_icon(str(it["id"])), rcol, Vector2(26, 26))
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var ivb := VBoxContainer.new(); ivb.alignment = BoxContainer.ALIGNMENT_CENTER
		ivb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ivb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var nl := Label.new(); nl.text = str(it["name"]); nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nl.add_theme_font_size_override("font_size", 11); nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ql := Label.new(); ql.text = "x%d" % int(it["qty"]); ql.add_theme_font_size_override("font_size", 11)
		ql.add_theme_color_override("font_color", rcol); ql.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ivb.add_child(nl); ivb.add_child(ql)
		hb.add_child(ic); hb.add_child(ivb)
		b.add_child(hb)

		var snap: Dictionary = it
		b.pressed.connect(func():
			GameState.sfx_requested.emit("click")
			selected_item_id = str(snap["id"])
			inv_detail_title.text = "%s (x%d)" % [str(snap["name"]), int(snap["qty"])]
			inv_detail_desc.text = str(snap["desc"])
			inv_use_btn.visible = bool(snap.get("usable", false))
			_refresh_inventory()
		)
		inv_grid.add_child(b)

func _open_place(poi: Dictionary) -> void:
	if poi.is_empty(): return
	GameState.sfx_requested.emit("click")
	place_title.text = str(poi["name"])
	place_desc.text = str(poi["desc"])
	for c in place_actions.get_children():
		c.queue_free()

	var id: String = str(poi["id"])
	if id == "baiterek":
		_add_action("Сделать фото (+10 000 ₸)", func(): GameState.take_landmark_photo("baiterek", 10000); place_panel.visible = false)
	elif id == "autosalon":
		for spec in GameState.car_catalog:
			var mid: String = str(spec["id"])
			var price: int = int(spec["price"])
			_add_action("%s — %s ₸ (%s)" % [str(spec["name"]), GameState.fmt_kzt(price), str(spec["tag"])], func():
				if GameState.buy_car(mid):
					place_panel.visible = false
			)
		_add_action("Аренда каршеринга — 4 000 ₸", func():
			if GameState.rent_car():
				place_panel.visible = false
		)
	elif id == "khanshatyr":
		_add_action("Отдохнуть (Здоровье + Gorilla + 4 000 ₸)", func():
			GameState.player_health = 100.0; GameState.player_stamina = 100.0; GameState.nitro = 100.0
			GameState.add_money(4000)
			GameState.add_item("energy", "Gorilla Energy", "Восстанавливает 100% стамины и нитро", 1, true, "consumable", "cyan")
			GameState.take_landmark_photo("khanshatyr", 4000)
		)
	elif id == "pcclub":
		_add_action("Сыграть турнир CS2 (+18 000 ₸)", func():
			GameState.add_money(18000)
			if GameState.mission_index == 2: GameState.advance_mission()
		)
		_add_action("Купить антирадар Сергек (30 000 ₸)", func():
			if GameState.spend_money(30000):
				GameState.has_radar = true
				GameState.add_item("radar", "Антирадар Сергек", "Снижает все штрафы на 50%", 1, false, "vehicle", "gold")
		)
	elif id == "trc":
		_add_action("Турбо-мотор УР.+1 (25 000 ₸)", func():
			if GameState.spend_money(25000):
				GameState.engine_level = min(5, GameState.engine_level + 1)
				if GameState.mission_index == 3: GameState.advance_mission()
		)
		_add_action("Перекрасить кузов (5 000 ₸)", func():
			if GameState.spend_money(5000):
				GameState.car_color_idx = (GameState.car_color_idx + 1) % GameState.car_colors.size()
				GameState.car_appearance_changed.emit()
		)
		_add_action("Неоновая подсветка + смена цвета (8 000 ₸)", func():
			if GameState.spend_money(8000):
				GameState.has_neon = true
				GameState.neon_color_idx = (GameState.neon_color_idx + 1) % GameState.neon_colors.size()
				GameState.car_appearance_changed.emit()
		)
		_add_action("Набор: Донер + Gorilla + Ремкомплект (4 000 ₸)", func():
			if GameState.spend_money(4000):
				GameState.add_item("doner", "Донер классический", "Восстанавливает 50% здоровья", 1, true, "consumable", "green")
				GameState.add_item("energy", "Gorilla Energy", "100% стамины и нитро", 1, true, "consumable", "cyan")
				GameState.add_item("repair", "Ремкомплект", "Ремонт кузова на 100%", 1, true, "consumable", "blue")
		)
	elif id == "vipclub":
		_add_action("VIP-контракт на арену (+25 000 ₸)", func():
			GameState.add_money(25000)
			GameState.add_item("vip_pass", "VIP Пропуск", "Доступ в лаунж ALMATY NIGHT", 1, false, "doc", "gold")
			if GameState.mission_index == 4: GameState.advance_mission()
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
	UITheme.style_btn(b, Color(0.11, 0.22, 0.38), Color(0.18, 0.36, 0.60), Color(0.42, 0.78, 1.0, 0.5), Color.WHITE, 12, 13)
	b.pressed.connect(callback)
	place_actions.add_child(b)

func _update_wanted_ui(stars: int) -> void:
	stars_lbl.visible = stars > 0
	stars_lbl.text = "★".repeat(stars)

func _update_mission_ui(idx: int) -> void:
	var m: Dictionary = GameState.missions[min(idx, GameState.missions.size() - 1)]
	mission_lbl.text = str(m["title"]) + ": " + str(m["desc"])

func _update_arena_ui(active: bool, score: int, time_left: float) -> void:
	arena_lbl.visible = active
	arena_lbl.text = "Арена: %d/8  |  %dс" % [score, int(ceil(time_left))]

func _show_toast(msg: String, col: Color) -> void:
	toast_lbl.text = msg
	toast_lbl.add_theme_color_override("font_color", col)
	toast_panel.visible = true
	toast_timer = 3.0

func _process(delta: float) -> void:
	if not visible:
		return
	var mode_str: String = "За рулём" if GameState.in_vehicle else "Пешком"
	clock_lbl.text = "%s (%s) • %s" % [GameState.get_game_clock_str(), GameState.get_time_period_label(), mode_str]
	speed_lbl.text = "%d км/ч" % int(GameState.car_speed_kmh)
	nitro_bar.value = GameState.nitro
	car_hp_bar.value = GameState.car_health
	hp_bar.value = GameState.player_health
	stamina_bar.value = GameState.player_stamina

	var target: Vector3 = GameState.get_gps_target_pos()
	var dist_gps: int = int(GameState.get_active_position().distance_to(target))
	gps_dist_lbl.text = "GPS: %s (%d м)" % [GameState.get_gps_target_name(), dist_gps]

	if toast_timer > 0.0:
		toast_timer -= delta
		if toast_timer <= 0.0:
			toast_panel.visible = false
	if hint_timer > 0.0:
		hint_timer -= delta
		if hint_timer <= 0.0:
			hint_lbl.visible = false
	if flash_alpha > 0.0:
		flash_alpha = max(0.0, flash_alpha - delta * 2.8)
		flash_rect.color = Color(1, 1, 1, flash_alpha)

	# Smart Enter/Exit button (hidden when player has no car!)
	var dist_car: float = GameState.player_position.distance_to(GameState.car_position)
	car_toggle_btn.visible = GameState.in_vehicle or (GameState.has_any_car() and dist_car <= 12.0)

	var active_pos: Vector3 = GameState.get_active_position()
	var found: Dictionary = {}
	for p in GameState.pois:
		if active_pos.distance_to(p["pos"]) < float(p["radius"]):
			found = p
			break
	near_poi = found
	if not found.is_empty() and not GameState.arena_active:
		interact_btn.visible = true
		interact_btn.text = "ВОЙТИ: " + str(found["short"])
	else:
		interact_btn.visible = false
