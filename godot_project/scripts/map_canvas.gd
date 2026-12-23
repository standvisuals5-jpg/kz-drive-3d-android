extends Control

# Interactive Kazakhstan multi-layer map & local city radar minimap.
# Supports both Local City View (3D Astana/Almaty grid) and KZ Overview (20 regions,
# KAZ01-KAZ09 + WE-WC highways, railways, rivers/lakes, 24 airports, landmarks).

signal map_selection_changed(info: Dictionary)

@export var is_big: bool = false
var view_mode: String = "local" # "local" | "kz"
var map_zoom: float = 1.0
var map_pan: Vector2 = Vector2.ZERO
var panning: bool = false
var pan_moved: bool = false
var last_pan_pos: Vector2 = Vector2.ZERO

var layers: Dictionary = {
	"borders": true,
	"highways": true,
	"railways": true,
	"water": true,
	"airports": true,
	"landmarks": true,
	"fuel": true,
	"sergek": true,
	"missions": true,
}

var sergek_positions: Array[Vector2] = [
	Vector2(0, -36), Vector2(0, 36), Vector2(0, -90), Vector2(-60, 30), Vector2(60, 30),
	Vector2(-30, 0), Vector2(30, 0), Vector2(-30, 60), Vector2(90, 60), Vector2(90, 120)
]

var kz_data: Dictionary = {}
var kz_loaded: bool = false
var selected_info: Dictionary = {}
var relief_tex: Texture2D = null

func _ready() -> void:
	_load_kz_map_data()
	_load_relief_texture()

func _load_kz_map_data() -> void:
	var path: String = "res://data/kazakhstan_map.json"
	if not FileAccess.file_exists(path):
		return
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY:
		kz_data = parsed
		kz_loaded = true

func _load_relief_texture() -> void:
	var candidates: Array[String] = [
		"res://assets/hd/maps/kz_topographic_4k.png",
		"res://assets/core/kz_map_relief.png",
	]
	for p in candidates:
		if ResourceLoader.exists(p):
			var t = load(p)
			if t is Texture2D:
				relief_tex = t
				return
		elif FileAccess.file_exists(p):
			var img := Image.load_from_file(p)
			if img != null and not img.is_empty():
				relief_tex = ImageTexture.create_from_image(img)
				return

func _process(_delta: float) -> void:
	if visible:
		queue_redraw()

func set_view_mode(mode: String) -> void:
	view_mode = "kz" if mode == "kz" else "local"
	reset_view()
	selected_info = {}
	map_selection_changed.emit(selected_info)
	queue_redraw()

func toggle_layer(layer_name: String) -> void:
	if layers.has(layer_name):
		layers[layer_name] = not bool(layers[layer_name])
		queue_redraw()

func zoom_by(factor: float) -> void:
	map_zoom = clamp(map_zoom * factor, 0.65, 3.8)
	queue_redraw()

func reset_view() -> void:
	map_zoom = 1.0
	map_pan = Vector2.ZERO
	queue_redraw()

func _wgs84_to_world(lon: float, lat: float) -> Vector2:
	# Matches projection.overview_formula in kazakhstan_map.json
	var wx: float = (lon - 66.90) / 20.41 * 180.0
	var wz: float = -(lat - 48.00) / 7.44 * 118.0
	return Vector2(wx, wz)

func _get_scale_f() -> float:
	if view_mode == "kz" and is_big:
		return min(size.x / 400.0, size.y / 260.0) * map_zoom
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
		map_pan.x = clamp(map_pan.x, -210.0, 210.0)
		map_pan.y = clamp(map_pan.y, -150.0, 150.0)

func _handle_tap(local_pos: Vector2) -> void:
	var wpos: Vector3 = _screen_to_world(local_pos)
	if view_mode == "kz" and kz_loaded:
		var hit_r: float = 14.0 / map_zoom
		for lm in kz_data.get("landmarks", []):
			var wp: Vector2 = _wgs84_to_world(float(lm["lon"]), float(lm["lat"]))
			if Vector2(wpos.x, wpos.z).distance_to(wp) < hit_r:
				selected_info = {
					"type": "landmark",
					"title": str(lm.get("name_ru", lm.get("name_en", ""))),
					"subtitle": "%s • %s" % [str(lm.get("city", "")), str(lm.get("cat", "landmark")).to_upper()],
					"pos": wp,
				}
				if lm.has("in_game_poi_id") and str(lm["in_game_poi_id"]) != "":
					GameState.set_gps(str(lm["in_game_poi_id"]))
				else:
					GameState.set_custom_gps(Vector3(wp.x, 0.0, wp.y))
				map_selection_changed.emit(selected_info)
				return
		for city in kz_data.get("cities", []):
			var cp: Vector2 = _wgs84_to_world(float(city["lon"]), float(city["lat"]))
			if Vector2(wpos.x, wpos.z).distance_to(cp) < hit_r:
				var pop_m: String = "%.2f млн" % (float(city.get("approx_population", 0)) / 1000000.0)
				selected_info = {
					"type": "city",
					"title": str(city.get("name_ru", city.get("name_en", ""))),
					"subtitle": "%s • Нас. ~%s • %s" % [str(city.get("name_kk", "")), pop_m, str(city.get("population_tier", ""))],
					"pos": cp,
				}
				if city.has("in_game_poi_id") and str(city["in_game_poi_id"]) != "":
					GameState.set_gps(str(city["in_game_poi_id"]))
				else:
					GameState.set_custom_gps(Vector3(cp.x, 0.0, cp.y))
				map_selection_changed.emit(selected_info)
				return
		for ap in kz_data.get("airports", []):
			var app: Vector2 = _wgs84_to_world(float(ap["lon"]), float(ap["lat"]))
			if Vector2(wpos.x, wpos.z).distance_to(app) < hit_r:
				selected_info = {
					"type": "airport",
					"title": "Аэропорт %s (%s)" % [str(ap.get("city", "")), str(ap.get("iata", ""))],
					"subtitle": "ICAO: %s • %s" % [str(ap.get("icao", "")), str(ap.get("name", ""))],
					"pos": app,
				}
				GameState.set_custom_gps(Vector3(app.x, 0.0, app.y))
				map_selection_changed.emit(selected_info)
				return
		selected_info = {}
		map_selection_changed.emit(selected_info)
		GameState.set_custom_gps(wpos)
		return

	# Local city mode
	for poi in GameState.pois:
		if wpos.distance_to(poi["pos"]) < 24.0:
			GameState.set_gps(str(poi["id"]))
			selected_info = {
				"type": "poi",
				"title": str(poi["name"]),
				"subtitle": str(poi.get("desc", "")),
				"pos": Vector2(poi["pos"].x, poi["pos"].z),
			}
			map_selection_changed.emit(selected_info)
			return
	GameState.set_custom_gps(wpos)

func _hex_col(hex_str: String, alpha: float = 1.0) -> Color:
	var c := Color.from_string(hex_str, Color(0.35, 0.65, 0.90))
	c.a = alpha
	return c

func _draw() -> void:
	if view_mode == "kz" and is_big and kz_loaded:
		_draw_kazakhstan_overview()
	else:
		_draw_local_city()

func _draw_kazakhstan_overview() -> void:
	var s: Vector2 = size
	var center: Vector2 = s * 0.5
	var sf: float = _get_scale_f()
	var origin: Vector2 = _get_origin()
	var font: Font = ThemeDB.fallback_font

	var to_ui := func(wx: float, wz: float) -> Vector2:
		return center + Vector2((wx - origin.x) * sf, (wz - origin.y) * sf)

	var geo_ui := func(lon: float, lat: float) -> Vector2:
		var w: Vector2 = _wgs84_to_world(lon, lat)
		return to_ui.call(w.x, w.y)

	# Deep cartographic background
	draw_rect(Rect2(Vector2.ZERO, s), Color(0.05, 0.08, 0.13, 0.98), true)

	# Subtle lat/lon graticule grid
	for lon in [50, 55, 60, 65, 70, 75, 80, 85]:
		draw_line(geo_ui.call(float(lon), 40.0), geo_ui.call(float(lon), 56.0), Color(0.22, 0.34, 0.48, 0.22), 1.0)
	for lat in [42, 44, 46, 48, 50, 52, 54]:
		draw_line(geo_ui.call(46.0, float(lat)), geo_ui.call(88.0, float(lat)), Color(0.22, 0.34, 0.48, 0.22), 1.0)

	# Optional topographic relief texture underneath vector layers
	if relief_tex != null:
		var tl: Vector2 = geo_ui.call(46.49, 55.44)
		var br: Vector2 = geo_ui.call(87.31, 40.56)
		draw_texture_rect(relief_tex, Rect2(tl, br - tl), false, Color(1, 1, 1, 0.42))

	# Country base silhouette
	var country: Dictionary = kz_data.get("country", {})
	var outline: Array = country.get("outline_wgs84", [])
	if outline.size() >= 3:
		var cpts := PackedVector2Array()
		for pt in outline:
			cpts.append(geo_ui.call(float(pt[0]), float(pt[1])))
		draw_colored_polygon(cpts, Color(0.11, 0.20, 0.24, 0.56))
		cpts.append(cpts[0])
		draw_polyline(cpts, Color(0.32, 0.88, 1.0, 0.88), 2.2)

	# 20 Administrative Regions
	if bool(layers.get("borders", true)):
		for reg in kz_data.get("regions", []):
			var poly: Array = reg.get("polygon", [])
			if poly.size() < 3:
				continue
			var rpts := PackedVector2Array()
			for pt in poly:
				rpts.append(geo_ui.call(float(pt[0]), float(pt[1])))
			var rcol: Color = _hex_col(str(reg.get("color", "#38bdf8")), 0.22)
			draw_colored_polygon(rpts, rcol)
			rpts.append(rpts[0])
			draw_polyline(rpts, _hex_col(str(reg.get("color", "#38bdf8")), 0.65), 1.2)
			if map_zoom >= 1.15 and font != null:
				var ctr: Dictionary = reg.get("center", {})
				var rp: Vector2 = geo_ui.call(float(ctr.get("lon", 0)), float(ctr.get("lat", 0)))
				draw_string(font, rp + Vector2(-14, 14), str(reg.get("plate_code", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.88, 0.94, 1.0, 0.72))

	# Rivers, Lakes & Seas
	if bool(layers.get("water", true)):
		for wb in kz_data.get("water_bodies", []):
			var wtype: String = str(wb.get("type", "river"))
			if wtype == "river":
				var wpts := PackedVector2Array()
				for pt in wb.get("waypoints", []):
					wpts.append(geo_ui.call(float(pt[0]), float(pt[1])))
				if wpts.size() >= 2:
					draw_polyline(wpts, Color(0.18, 0.64, 0.94, 0.82), 1.8)
			else:
				var ppts := PackedVector2Array()
				for pt in wb.get("polygon", []):
					ppts.append(geo_ui.call(float(pt[0]), float(pt[1])))
				if ppts.size() >= 3:
					draw_colored_polygon(ppts, Color(0.08, 0.42, 0.72, 0.62))
					ppts.append(ppts[0])
					draw_polyline(ppts, Color(0.32, 0.76, 1.0, 0.85), 1.4)

	# Railways
	if bool(layers.get("railways", true)):
		for rl in kz_data.get("railways", []):
			var rpts := PackedVector2Array()
			for pt in rl.get("waypoints", []):
				rpts.append(geo_ui.call(float(pt[0]), float(pt[1])))
			if rpts.size() >= 2:
				draw_polyline(rpts, Color(0.95, 0.96, 0.98, 0.50), 1.4)

	# National Highways (KAZ01-KAZ09 + WE-WC)
	if bool(layers.get("highways", true)):
		for hw in kz_data.get("highways", []):
			var hpts := PackedVector2Array()
			for pt in hw.get("waypoints", []):
				hpts.append(geo_ui.call(float(pt[0]), float(pt[1])))
			if hpts.size() >= 2:
				var hcol: Color = _hex_col(str(hw.get("color", "#facc15")), 0.92)
				draw_polyline(hpts, hcol, 2.3 if map_zoom < 1.8 else 3.0)
				if font != null and hpts.size() >= 2:
					var mid: Vector2 = hpts[hpts.size() / 2]
					draw_string(font, mid + Vector2(3, -3), str(hw.get("code", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, hcol)

	# Airports (24)
	if bool(layers.get("airports", true)):
		for ap in kz_data.get("airports", []):
			var ap_ui: Vector2 = geo_ui.call(float(ap["lon"]), float(ap["lat"]))
			var is_intl: bool = (str(ap.get("type", "")) == "international")
			draw_rect(Rect2(ap_ui - Vector2(3, 3), Vector2(6, 6)), Color(0.45, 0.95, 1.0) if is_intl else Color(0.60, 0.80, 0.92))
			if font != null and map_zoom >= 1.35:
				draw_string(font, ap_ui + Vector2(5, 3), str(ap.get("iata", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.68, 0.95, 1.0, 0.88))

	# Cities (24)
	for city in kz_data.get("cities", []):
		var cp: Vector2 = geo_ui.call(float(city["lon"]), float(city["lat"]))
		var tier: String = str(city.get("population_tier", "regional"))
		var rad: float = 6.2 if tier == "megacity" else (4.4 if tier == "major" else 3.2)
		var col: Color = Color(1.0, 0.84, 0.22) if tier == "megacity" else Color(0.95, 0.97, 1.0)
		draw_circle(cp, rad, col)
		draw_arc(cp, rad + 1.0, 0.0, TAU, 14, Color(0, 0, 0, 0.85), 1.2)
		if font != null and (tier == "megacity" or map_zoom >= 1.05):
			draw_string(font, cp + Vector2(rad + 3.0, 4.0), str(city.get("name_ru", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 11 if tier == "megacity" else 9, Color(0.98, 0.98, 1.0))

	# Iconic Landmarks (13)
	if bool(layers.get("landmarks", true)):
		for lm in kz_data.get("landmarks", []):
			var lp: Vector2 = geo_ui.call(float(lm["lon"]), float(lm["lat"]))
			var d := PackedVector2Array([lp + Vector2(0, -5), lp + Vector2(4, 0), lp + Vector2(0, 5), lp + Vector2(-4, 0)])
			draw_colored_polygon(d, Color(1.0, 0.45, 0.72))

	# Mission Markers mapped onto KZ overview
	if bool(layers.get("missions", true)):
		var active_id: String = GameState.active_mission_id
		for m in GameState.kz_missions:
			if m.has("lon") and m.has("lat"):
				var mp: Vector2 = geo_ui.call(float(m["lon"]), float(m["lat"]))
				var is_done: bool = str(m["id"]) in GameState.completed_missions
				var is_act: bool = str(m["id"]) == active_id
				if is_act:
					draw_arc(mp, 9.5, 0.0, TAU, 18, Color(1.0, 0.85, 0.20), 2.2)
				draw_circle(mp, 3.8 if not is_act else 5.0, Color(0.24, 0.92, 0.48) if is_done else Color(1.0, 0.56, 0.14))

	# Selection reticle
	if not selected_info.is_empty() and selected_info.has("pos"):
		var sp_w: Vector2 = selected_info["pos"]
		var sp_ui: Vector2 = to_ui.call(sp_w.x, sp_w.y)
		draw_arc(sp_ui, 12.0, 0.0, TAU, 24, Color(1.0, 0.88, 0.24), 2.5)

	# Title badge & scale hint
	if font != null:
		draw_string(font, Vector2(12, 22), "ҚАЗАҚСТАН • 20 РЕГИОНОВ • KAZ01–KAZ09 • 24 АЭРОПОРТА", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.88, 0.36))
		if not selected_info.is_empty():
			draw_rect(Rect2(10, s.y - 54, s.x - 20, 44), Color(0.05, 0.08, 0.14, 0.90), true)
			draw_string(font, Vector2(20, s.y - 34), str(selected_info.get("title", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1.0, 0.86, 0.28))
			draw_string(font, Vector2(20, s.y - 17), str(selected_info.get("subtitle", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.84, 0.92, 1.0))

	draw_rect(Rect2(Vector2.ZERO, s), Color(1.0, 0.80, 0.22, 0.65), false, 2.0)

func _draw_local_city() -> void:
	var s: Vector2 = size
	var center: Vector2 = s * 0.5
	var sf: float = _get_scale_f()
	var origin: Vector2 = _get_origin()

	var to_ui := func(wx: float, wz: float) -> Vector2:
		return center + Vector2((wx - origin.x) * sf, (wz - origin.y) * sf)

	# Sleek radar slate base
	draw_rect(Rect2(Vector2.ZERO, s), Color(0.06, 0.09, 0.14, 0.96), true)

	# Steppe + city green boundary
	var z_tl: Vector2 = to_ui.call(-185.0, -185.0)
	var z_br: Vector2 = to_ui.call(185.0, 185.0)
	draw_rect(Rect2(z_tl, z_br - z_tl), Color(0.12, 0.21, 0.16, 0.80), true)

	# City blocks shading
	for bx in [-150, -90, -30, 30, 90, 150]:
		for bz in [-150, -90, -30, 30, 90, 150]:
			var btl: Vector2 = to_ui.call(float(bx) - 21.0, float(bz) - 21.0)
			var bsz: Vector2 = Vector2(42.0 * sf, 42.0 * sf)
			if Rect2(Vector2(-30, -30), s + Vector2(60, 60)).intersects(Rect2(btl, bsz)):
				draw_rect(Rect2(btl, bsz), Color(0.16, 0.20, 0.28, 0.85), true)

	# Railway corridor along north-west edge
	if bool(layers.get("railways", true)):
		draw_line(to_ui.call(-210.0, -192.0), to_ui.call(210.0, -192.0), Color(0.76, 0.80, 0.88, 0.78), max(2.0, 3.6 * sf))
		draw_line(to_ui.call(-210.0, -196.0), to_ui.call(210.0, -196.0), Color(0.76, 0.80, 0.88, 0.78), max(1.5, 2.2 * sf))

	# Roads & highway connectors
	var rw: float = max(3.5, 16.0 * sf)
	var road_col := Color(0.28, 0.34, 0.44, 0.98)
	for rc in GameState.ROAD_COORDS:
		draw_line(to_ui.call(rc, -190.0), to_ui.call(rc, 190.0), road_col, rw)
		draw_line(to_ui.call(-190.0, rc), to_ui.call(190.0, rc), road_col, rw)
	# Highway extensions out to steppe ring & airport
	draw_line(to_ui.call(0.0, -190.0), to_ui.call(0.0, -260.0), Color(0.42, 0.46, 0.54, 0.95), rw * 0.9)
	draw_line(to_ui.call(-190.0, 0.0), to_ui.call(-260.0, 0.0), Color(0.42, 0.46, 0.54, 0.95), rw * 0.9)
	draw_line(to_ui.call(120.0, 120.0), to_ui.call(165.0, 120.0), road_col, rw)
	draw_line(to_ui.call(165.0, 120.0), to_ui.call(165.0, 145.0), road_col, rw)

	# Arena ring
	var ac: Vector2 = to_ui.call(GameState.ARENA_CENTER.x, GameState.ARENA_CENTER.z)
	draw_arc(ac, GameState.ARENA_RADIUS * sf, 0.0, TAU, 36, Color(1.0, 0.54, 0.18, 0.96), 2.5)

	# Orthogonal L-shaped GPS route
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

	# Fuel & service stations from kazakhstan_map.json
	if bool(layers.get("fuel", true)) and kz_loaded:
		for fs in kz_data.get("fuel_service_stations", []):
			var wp: Dictionary = fs.get("world_pos", {})
			var fp: Vector2 = to_ui.call(float(wp.get("x", 0.0)), float(wp.get("z", 0.0)))
			if Rect2(Vector2.ZERO, s).has_point(fp):
				draw_rect(Rect2(fp - Vector2(4, 4), Vector2(8, 8)), Color(0.20, 0.95, 0.56))

	# Sergek camera dots
	if bool(layers.get("sergek", true)):
		for sp in sergek_positions:
			var p: Vector2 = to_ui.call(sp.x, sp.y)
			if Rect2(Vector2.ZERO, s).has_point(p):
				draw_circle(p, 4.0 if is_big else 2.4, Color(1.0, 0.24, 0.34, 0.94))

	# Player car icon on foot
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

	draw_rect(Rect2(Vector2.ZERO, s), Color(1.0, 0.80, 0.22, 0.55) if is_big else Color(0.28, 0.86, 1.0, 0.45), false, 2.0)
