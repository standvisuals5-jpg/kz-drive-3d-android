extends Control

# Draws crisp vector radar minimap or expandable interactive big map with GPS route.
@export var is_big: bool = false
var sergek_positions: Array[Vector2] = [
	Vector2(0, -36), Vector2(0, 36), Vector2(0, -90), Vector2(-60, 30), Vector2(60, 30),
	Vector2(-30, 0), Vector2(30, 0), Vector2(-30, 60), Vector2(90, 60), Vector2(90, 120)
]

func _process(_delta: float) -> void:
	if visible:
		queue_redraw()

func _draw() -> void:
	var s: Vector2 = size
	var center := s * 0.5
	var map_span: float = 420.0 if is_big else 220.0
	var scale_f: float = min(s.x, s.y) / map_span

	# Dark slate radar background
	draw_rect(Rect2(Vector2.ZERO, s), Color(0.08, 0.11, 0.16, 0.94), true)
	draw_rect(Rect2(Vector2.ZERO, s), Color(0.98, 0.78, 0.22, 0.55) if is_big else Color(1, 1, 1, 0.28), false, 2.0)

	var origin: Vector3 = Vector3.ZERO if is_big else GameState.get_active_position()
	var to_ui := func(wx: float, wz: float) -> Vector2:
		return center + Vector2((wx - origin.x) * scale_f, (wz - origin.z) * scale_f)

	# City green zone
	var z_tl: Vector2 = to_ui.call(-170.0, -170.0)
	var z_br: Vector2 = to_ui.call(170.0, 170.0)
	draw_rect(Rect2(z_tl, z_br - z_tl), Color(0.14, 0.24, 0.17, 0.65), true)

	# Roads
	var rw: float = max(3.0, 15.0 * scale_f)
	var road_col := Color(0.28, 0.33, 0.42, 0.95)
	for rc in GameState.ROAD_COORDS:
		var a1: Vector2 = to_ui.call(rc, -190.0)
		var a2: Vector2 = to_ui.call(rc, 190.0)
		draw_line(a1, a2, road_col, rw)
		var b1: Vector2 = to_ui.call(-190.0, rc)
		var b2: Vector2 = to_ui.call(190.0, rc)
		draw_line(b1, b2, road_col, rw)

	# Road to Arena
	draw_line(to_ui.call(120.0, 120.0), to_ui.call(165.0, 120.0), road_col, rw)
	draw_line(to_ui.call(165.0, 120.0), to_ui.call(165.0, 145.0), road_col, rw)

	# Arena ring
	var ac: Vector2 = to_ui.call(GameState.ARENA_CENTER.x, GameState.ARENA_CENTER.z)
	draw_arc(ac, GameState.ARENA_RADIUS * scale_f, 0.0, TAU, 32, Color(1.0, 0.52, 0.16, 0.95), 2.5)

	# GPS route line from player to active waypoint
	var active_pos: Vector3 = GameState.get_active_position()
	var gps_poi := GameState.get_poi_by_id(GameState.gps_target_id)
	var gp: Vector2 = to_ui.call(gps_poi["pos"].x, gps_poi["pos"].z)
	var pp: Vector2 = to_ui.call(active_pos.x, active_pos.z)
	draw_line(pp, gp, Color(0.98, 0.80, 0.18, 0.85), 2.2)

	# Sergek speed camera red dots
	for sp in sergek_positions:
		var p: Vector2 = to_ui.call(sp.x, sp.y)
		if Rect2(Vector2.ZERO, s).has_point(p):
			draw_circle(p, 3.8 if is_big else 2.2, Color(0.98, 0.25, 0.35, 0.92))

	# Parked car marker when on foot
	if not GameState.in_vehicle:
		var cp: Vector2 = to_ui.call(GameState.car_position.x, GameState.car_position.z)
		draw_rect(Rect2(cp - Vector2(3.5, 3.5), Vector2(7, 7)), Color(0.22, 0.86, 1.0))

	# POI markers
	var font := ThemeDB.fallback_font
	for poi in GameState.pois:
		var p: Vector2 = to_ui.call(poi["pos"].x, poi["pos"].z)
		if not Rect2(Vector2.ZERO, s).has_point(p):
			continue
		var rad: float = 6.5 if is_big else 4.0
		draw_circle(p, rad, poi["color"])
		draw_arc(p, rad + 1.5, 0, TAU, 16, Color(0, 0, 0, 0.7), 1.5)
		if is_big and font != null:
			draw_string(font, p + Vector2(9, 4), poi["short"], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.96, 0.98, 1.0))

	# Player direction triangle
	var ang: float = -GameState.get_active_yaw() + PI
	var pts := PackedVector2Array([
		pp + Vector2(0, -7).rotated(ang),
		pp + Vector2(5, 6).rotated(ang),
		pp + Vector2(-5, 6).rotated(ang),
	])
	draw_colored_polygon(pts, Color(0.18, 0.96, 1.0))
	draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[0]]), Color(0, 0, 0, 0.8), 1.5)
