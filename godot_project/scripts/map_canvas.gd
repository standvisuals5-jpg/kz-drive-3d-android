extends Control

# Interactive vector city map & radar minimap with tap-to-pin GPS, zoom & road-grid route line.
@export var is_big: bool = false
var map_zoom: float = 1.0
var map_pan: Vector2 = Vector2.ZERO
var panning: bool = false
var pan_moved: bool = false
var last_pan_pos: Vector2 = Vector2.ZERO

var sergek_positions: Array[Vector2] = [
	Vector2(0, -36), Vector2(0, 36), Vector2(0, -90), Vector2(-60, 30), Vector2(60, 30),
	Vector2(-30, 0), Vector2(30, 0), Vector2(-30, 60), Vector2(90, 60), Vector2(90, 120)
]

func _process(_delta: float) -> void:
	if visible:
		queue_redraw()

func zoom_by(factor: float) -> void:
	map_zoom = clamp(map_zoom * factor, 0.75, 2.6)

func reset_view() -> void:
	map_zoom = 1.0
	map_pan = Vector2.ZERO

func _get_scale_f() -> float:
	var span: float = (430.0 / map_zoom) if is_big else 210.0
	return min(size.x, size.y) / span

func _get_origin() -> Vector2:
	if is_big:
		return map_pan
	var ap: Vector3 = GameState.get_active_position()
	return Vector2(ap.x, ap.z)

func _screen_to_world(local_pos: Vector2) -> Vector3:
	var sf: float = _get_scale_f()
	var origin: Vector2 = _get_origin()
	var delta_p: Vector2 = (local_pos - size * 0.5) / sf
	return Vector3(origin.x + delta_p.x, 0.0, origin.y + delta_p.y)

func _gui_input(event: InputEvent) -> void:
	if not is_big:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			zoom_by(1.18)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			zoom_by(0.85)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				panning = true
				pan_moved = false
				last_pan_pos = mb.position
			else:
				if panning and not pan_moved:
					_handle_tap(mb.position)
				panning = false
	elif event is InputEventMouseMotion and panning:
		var mm := event as InputEventMouseMotion
		if mm.relative.length() > 2.5:
			pan_moved = true
		map_pan -= mm.relative / _get_scale_f()
		map_pan.x = clamp(map_pan.x, -180.0, 180.0)
		map_pan.y = clamp(map_pan.y, -180.0, 180.0)

func _handle_tap(local_pos: Vector2) -> void:
	var wpos: Vector3 = _screen_to_world(local_pos)
	for poi in GameState.pois:
		if wpos.distance_to(poi["pos"]) < 24.0:
			GameState.set_gps(str(poi["id"]))
			return
	GameState.set_custom_gps(wpos)

func _draw() -> void:
	var s: Vector2 = size
	var center: Vector2 = s * 0.5
	var sf: float = _get_scale_f()
	var origin: Vector2 = _get_origin()

	var to_ui := func(wx: float, wz: float) -> Vector2:
		return center + Vector2((wx - origin.x) * sf, (wz - origin.y) * sf)

	# Sleek radar slate base
	draw_rect(Rect2(Vector2.ZERO, s), Color(0.06, 0.09, 0.14, 0.96), true)

	# Steppe + city green boundary
	var z_tl: Vector2 = to_ui.call(-175.0, -175.0)
	var z_br: Vector2 = to_ui.call(175.0, 175.0)
	draw_rect(Rect2(z_tl, z_br - z_tl), Color(0.12, 0.21, 0.16, 0.80), true)

	# City blocks shading
	for bx in [-150, -90, -30, 30, 90, 150]:
		for bz in [-150, -90, -30, 30, 90, 150]:
			var btl: Vector2 = to_ui.call(float(bx) - 21.0, float(bz) - 21.0)
			var bsz: Vector2 = Vector2(42.0 * sf, 42.0 * sf)
			if Rect2(Vector2(-30, -30), s + Vector2(60, 60)).intersects(Rect2(btl, bsz)):
				draw_rect(Rect2(btl, bsz), Color(0.16, 0.20, 0.28, 0.85), true)

	# Roads & center lines
	var rw: float = max(3.5, 16.0 * sf)
	var road_col := Color(0.28, 0.34, 0.44, 0.98)
	for rc in GameState.ROAD_COORDS:
		draw_line(to_ui.call(rc, -190.0), to_ui.call(rc, 190.0), road_col, rw)
		draw_line(to_ui.call(-190.0, rc), to_ui.call(190.0, rc), road_col, rw)
	draw_line(to_ui.call(120.0, 120.0), to_ui.call(165.0, 120.0), road_col, rw)
	draw_line(to_ui.call(165.0, 120.0), to_ui.call(165.0, 145.0), road_col, rw)

	# Arena ring
	var ac: Vector2 = to_ui.call(GameState.ARENA_CENTER.x, GameState.ARENA_CENTER.z)
	draw_arc(ac, GameState.ARENA_RADIUS * sf, 0.0, TAU, 36, Color(1.0, 0.54, 0.18, 0.96), 2.5)

	# Orthogonal L-shaped GPS route along road grid!
	var active_pos: Vector3 = GameState.get_active_position()
	var target: Vector3 = GameState.get_gps_target_pos()
	var p_ui: Vector2 = to_ui.call(active_pos.x, active_pos.z)
	var corner_ui: Vector2 = to_ui.call(target.x, active_pos.z)
	var t_ui: Vector2 = to_ui.call(target.x, target.z)
	var route_col := Color(1.0, 0.82, 0.20, 0.92)
	draw_line(p_ui, corner_ui, route_col, 3.0 if is_big else 2.2)
	draw_line(corner_ui, t_ui, route_col, 3.0 if is_big else 2.2)
	if GameState.gps_has_custom:
		draw_circle(t_ui, 6.0 if is_big else 4.0, Color(1.0, 0.82, 0.20))

	# Sergek camera dots
	for sp in sergek_positions:
		var p: Vector2 = to_ui.call(sp.x, sp.y)
		if Rect2(Vector2.ZERO, s).has_point(p):
			draw_circle(p, 4.0 if is_big else 2.4, Color(1.0, 0.24, 0.34, 0.94))

	# Player owned/rented car icon on foot
	if not GameState.in_vehicle and GameState.has_any_car():
		var cp: Vector2 = to_ui.call(GameState.car_position.x, GameState.car_position.z)
		if Rect2(Vector2.ZERO, s).has_point(cp):
			draw_rect(Rect2(cp - Vector2(4.0, 4.0), Vector2(8, 8)), Color(0.20, 0.90, 1.0))

	# POI markers
	var font: Font = ThemeDB.fallback_font
	for poi in GameState.pois:
		var pp_vec: Vector3 = poi["pos"]
		var p: Vector2 = to_ui.call(pp_vec.x, pp_vec.z)
		if not Rect2(Vector2.ZERO, s).has_point(p):
			continue
		var rad: float = (7.5 if is_big else 4.2)
		var is_sel: bool = (not GameState.gps_has_custom and str(poi["id"]) == GameState.gps_target_id)
		if is_sel:
			draw_arc(p, rad + 4.0, 0.0, TAU, 20, Color(1.0, 0.86, 0.24), 2.0)
		draw_circle(p, rad, poi["color"])
		draw_arc(p, rad + 1.2, 0.0, TAU, 16, Color(0, 0, 0, 0.8), 1.5)
		if is_big and font != null:
			var label_txt: String = str(poi["short"])
			draw_string(font, p + Vector2(10, 5), label_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.96, 0.98, 1.0))

	# Player arrow
	var ang: float = -GameState.get_active_yaw() + PI
	var pts := PackedVector2Array([
		p_ui + Vector2(0, -8).rotated(ang),
		p_ui + Vector2(5.5, 6.5).rotated(ang),
		p_ui + Vector2(-5.5, 6.5).rotated(ang),
	])
	draw_colored_polygon(pts, Color(0.18, 0.96, 1.0))
	draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[0]]), Color(0, 0, 0, 0.85), 1.6)

	# Outer border frame
	draw_rect(Rect2(Vector2.ZERO, s), Color(1.0, 0.80, 0.22, 0.55) if is_big else Color(0.28, 0.86, 1.0, 0.45), false, 2.0)
