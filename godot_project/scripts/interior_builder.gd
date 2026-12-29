extends Node3D

# Detailed 3D interiors for enterable buildings (Duken, Cyber KZ, TRC Mega Park, VIP Club, CSON).
# Each interior sits in its own room node and is hidden whenever the player is not inside it,
# eliminating unnecessary draw calls on Android.

var exit_markers: Array[Dictionary] = []
var room_nodes: Dictionary = {}
var mat_cache: Dictionary = {}

func _ready() -> void:
	_build_duken(Vector3(600, 0, 0))
	_build_pcclub(Vector3(660, 0, 0))
	_build_trc(Vector3(720, 0, 0))
	_build_vipclub(Vector3(780, 0, 0))
	_build_cson(Vector3(840, 0, 0))
	GameState.interior_changed.connect(_on_interior_changed)
	_on_interior_changed(GameState.inside_building_id)

func _on_interior_changed(building_id: String) -> void:
	for bid in room_nodes.keys():
		var rn: Node3D = room_nodes[bid]
		rn.visible = (str(bid) == building_id)

func _new_room(bid: String) -> Node3D:
	var n := Node3D.new()
	n.name = "Interior_" + bid
	n.visible = false
	add_child(n)
	room_nodes[bid] = n
	return n

func _mat(col: Color, rough: float = 0.65, metal: float = 0.08, unshaded: bool = false) -> StandardMaterial3D:
	var key: String = "%s|%.2f|%.2f|%s" % [col.to_html(true), rough, metal, str(unshaded)]
	if mat_cache.has(key):
		return mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = col * 1.45
	mat_cache[key] = m
	return m

func _box(parent: Node3D, pos: Vector3, sz: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = sz
	mi.mesh = bm; mi.material_override = mat; mi.position = pos
	parent.add_child(mi)
	return mi

func _cyl(parent: Node3D, pos: Vector3, r_top: float, r_bot: float, h: float, mat: Material, segs: int = 12) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = r_top; cm.bottom_radius = r_bot; cm.height = h; cm.radial_segments = segs
	mi.mesh = cm; mi.material_override = mat; mi.position = pos
	parent.add_child(mi)
	return mi

func _sign(parent: Node3D, pos: Vector3, txt: String, col: Color, rot_y: float = 0.0, fsz: int = 44) -> void:
	var lbl := Label3D.new()
	lbl.text = txt; lbl.modulate = col; lbl.font_size = fsz; lbl.pixel_size = 0.025
	lbl.outline_size = 8; lbl.outline_modulate = Color(0, 0, 0, 0.9)
	lbl.position = pos; lbl.rotation.y = rot_y
	parent.add_child(lbl)

func _add_plant(parent: Node3D, pos: Vector3) -> void:
	_cyl(parent, pos + Vector3(0, 0.35, 0), 0.36, 0.28, 0.7, _mat(Color(0.62, 0.38, 0.22), 0.8), 8)
	_cyl(parent, pos + Vector3(0, 1.05, 0), 0.08, 0.08, 0.9, _mat(Color(0.32, 0.22, 0.14), 0.9), 6)
	_cyl(parent, pos + Vector3(0, 1.65, 0), 0.12, 0.68, 1.1, _mat(Color(0.14, 0.48, 0.22), 0.8), 7)

func _build_shell(room: Node3D, center: Vector3, w: float, d: float, h: float, floor_col: Color, wall_col: Color, accent_col: Color, bid: String) -> void:
	var fmat := _mat(floor_col, 0.48, 0.06)
	var wmat := _mat(wall_col, 0.72, 0.02)
	var base_mat := _mat(wall_col.darkened(0.18), 0.65, 0.05)
	var cmat := _mat(wall_col.darkened(0.28), 0.85)
	var light_mat := _mat(Color(1.0, 0.97, 0.90), 0.2, 0.0, true)
	var accent_mat := _mat(accent_col, 0.2, 0.0, true)

	_box(room, center + Vector3(0, -0.1, 0), Vector3(w, 0.2, d), fmat)
	_box(room, center + Vector3(0, h + 0.1, 0), Vector3(w, 0.2, d), cmat)
	_box(room, center + Vector3(0, h * 0.5, -d * 0.5), Vector3(w, h, 0.3), wmat)
	_box(room, center + Vector3(0, h * 0.5, d * 0.5), Vector3(w, h, 0.3), wmat)
	_box(room, center + Vector3(-w * 0.5, h * 0.5, 0), Vector3(0.3, h, d), wmat)
	_box(room, center + Vector3(w * 0.5, h * 0.5, 0), Vector3(0.3, h, d), wmat)
	# Wall wainscoting / baseboard trim
	_box(room, center + Vector3(0, 0.35, -d * 0.5 + 0.18), Vector3(w, 0.7, 0.08), base_mat)
	_box(room, center + Vector3(-w * 0.5 + 0.18, 0.35, 0), Vector3(0.08, 0.7, d), base_mat)
	_box(room, center + Vector3(w * 0.5 - 0.18, 0.35, 0), Vector3(0.08, 0.7, d), base_mat)
	# Ceiling light panels + accent strips
	for lx in [-w * 0.26, 0.0, w * 0.26]:
		_box(room, center + Vector3(lx, h - 0.05, 0), Vector3(1.8, 0.08, d * 0.62), light_mat)
	# Warm/accent real interior light (culled automatically when room is hidden)
	var room_light := OmniLight3D.new()
	room_light.position = center + Vector3(0, h - 0.65, -0.5)
	room_light.omni_range = maxf(w, d) * 1.15
	room_light.light_energy = 1.65
	room_light.light_color = Color(1.0, 0.96, 0.88).lerp(accent_col, 0.25)
	room_light.shadow_enabled = false
	room.add_child(room_light)
	_box(room, center + Vector3(0, h - 0.35, -d * 0.5 + 0.2), Vector3(w - 1.0, 0.18, 0.12), accent_mat)
	_box(room, center + Vector3(0, 0.12, -d * 0.5 + 0.22), Vector3(w - 1.0, 0.10, 0.10), accent_mat)

	# Glowing exit door on south wall (+Z)
	var door_pos: Vector3 = center + Vector3(0, 1.5, d * 0.5 - 0.22)
	_box(room, door_pos, Vector3(2.4, 3.0, 0.15), _mat(Color(0.14, 0.88, 0.52), 0.2, 0.0, true))
	_box(room, door_pos + Vector3(0, 1.55, 0), Vector3(2.9, 0.22, 0.28), _mat(Color(0.16, 0.20, 0.26), 0.4, 0.5))
	_sign(room, center + Vector3(0, 3.45, d * 0.5 - 0.25), "ВЫХОД НА УЛИЦУ", Color(0.45, 1.0, 0.68), PI, 38)
	exit_markers.append({"id": bid, "pos": center + Vector3(0, 0, d * 0.5 - 1.0)})

func _build_duken(c: Vector3) -> void:
	var r := _new_room("duken")
	_build_shell(r, c, 18.0, 17.0, 4.8, Color(0.86, 0.84, 0.78), Color(0.93, 0.95, 0.91), Color(0.24, 0.92, 0.44), "duken")
	_sign(r, c + Vector3(0, 3.9, -8.1), "ДҮКЕН 24/7  •  БАУЫРСАҚ • САМСА • НАПИТКИ", Color(0.24, 0.94, 0.48), 0.0, 36)
	var shelf_mat := _mat(Color(0.20, 0.26, 0.34), 0.5, 0.3)
	var counter_mat := _mat(Color(0.16, 0.48, 0.30), 0.45, 0.15)
	var belt_mat := _mat(Color(0.10, 0.11, 0.14), 0.7)
	# Checkout counter + belt + POS screen
	_box(r, c + Vector3(-2.5, 0.55, -5.2), Vector3(6.2, 1.1, 1.3), counter_mat)
	_box(r, c + Vector3(-4.2, 1.12, -5.2), Vector3(2.4, 0.08, 0.85), belt_mat)
	_box(r, c + Vector3(-1.2, 1.35, -5.2), Vector3(0.75, 0.45, 0.12), _mat(Color(0.20, 0.86, 1.0), 0.1, 0.0, true))
	_box(r, c + Vector3(-1.2, 1.18, -5.2), Vector3(0.25, 0.16, 0.25), belt_mat)
	# Warm bakery showcase next to checkout
	_box(r, c + Vector3(3.2, 0.65, -5.4), Vector3(3.6, 1.3, 1.2), _mat(Color(0.56, 0.36, 0.18), 0.4))
	_box(r, c + Vector3(3.2, 1.55, -5.4), Vector3(3.5, 0.6, 1.1), _mat(Color(0.98, 0.82, 0.40), 0.15, 0.0, true))
	_sign(r, c + Vector3(3.2, 2.35, -5.8), "ПЕКАРНЯ • САМСА", Color(1.0, 0.84, 0.28), 0.0, 28)
	# Shopping baskets by door
	_box(r, c + Vector3(-6.2, 0.35, 6.2), Vector3(1.2, 0.7, 0.9), _mat(Color(0.88, 0.26, 0.22), 0.5))
	# Aisles with stocked product shelves
	var item_cols: Array[Color] = [Color(0.96, 0.74, 0.20), Color(0.20, 0.86, 0.98), Color(0.94, 0.26, 0.32), Color(0.32, 0.92, 0.46)]
	for sx in [-5.8, -1.0, 4.4]:
		_box(r, c + Vector3(sx, 1.25, -0.4), Vector3(1.1, 2.5, 6.2), shelf_mat)
		for row in range(4):
			_box(r, c + Vector3(sx, 0.52 + row * 0.55, -0.4), Vector3(1.18, 0.24, 5.5), _mat(item_cols[(row + int(abs(sx))) % item_cols.size()]))
	# Dual glowing cold drinks refrigerators on east wall
	_box(r, c + Vector3(8.2, 1.5, -2.5), Vector3(0.9, 3.0, 6.4), _mat(Color(0.14, 0.78, 0.98), 0.15, 0.2, true))
	_sign(r, c + Vector3(7.6, 3.3, -2.5), "ҚЫМЫЗ • НАПИТКИ", Color(0.55, 0.94, 1.0), -PI * 0.5, 28)
	_add_plant(r, c + Vector3(6.8, 0.0, 6.4))

func _build_pcclub(c: Vector3) -> void:
	var r := _new_room("pcclub")
	_build_shell(r, c, 22.0, 19.0, 4.8, Color(0.07, 0.09, 0.15), Color(0.09, 0.11, 0.19), Color(0.08, 0.94, 1.0), "pcclub")
	_sign(r, c + Vector3(0, 4.0, -9.1), "CYBER KZ 24/7  •  RTX 4090 • CS2 ARENA", Color(0.22, 0.96, 1.0), 0.0, 38)
	var desk_mat := _mat(Color(0.12, 0.14, 0.20), 0.35, 0.35)
	var mon_mat := _mat(Color(0.16, 0.88, 1.0), 0.1, 0.0, true)
	var rgb_mat := _mat(Color(0.88, 0.24, 1.0), 0.1, 0.0, true)
	var chair_mat := _mat(Color(0.88, 0.18, 0.36), 0.45)
	# Giant tournament backdrop screen
	_box(r, c + Vector3(0, 2.3, -9.05), Vector3(11.5, 2.8, 0.18), _mat(Color(0.08, 0.42, 0.88), 0.1, 0.0, true))
	_sign(r, c + Vector3(0, 2.3, -8.85), "CYBER KZ MAJOR  •  LIVE", Color(1.0, 0.94, 0.36), 0.0, 36)
	# 6 dual-monitor pro gaming stations with RGB strips & PC towers
	for rx in [-6.2, 0.0, 6.2]:
		for rz in [-4.5, 0.8]:
			_box(r, c + Vector3(rx, 0.42, rz), Vector3(3.2, 0.84, 1.15), desk_mat)
			_box(r, c + Vector3(rx, 0.86, rz + 0.56), Vector3(3.2, 0.06, 0.06), rgb_mat)
			_box(r, c + Vector3(rx - 0.65, 1.14, rz - 0.15), Vector3(0.95, 0.54, 0.08), mon_mat)
			_box(r, c + Vector3(rx + 0.65, 1.14, rz - 0.15), Vector3(0.95, 0.54, 0.08), mon_mat)
			_box(r, c + Vector3(rx + 1.32, 0.52, rz - 0.15), Vector3(0.32, 0.62, 0.58), desk_mat)
			_box(r, c + Vector3(rx + 1.32, 0.52, rz + 0.16), Vector3(0.24, 0.46, 0.04), mon_mat)
			_box(r, c + Vector3(rx, 0.55, rz + 1.05), Vector3(0.72, 1.12, 0.66), chair_mat)
	# Energy drink fridge
	_box(r, c + Vector3(-10.1, 1.4, 4.5), Vector3(0.9, 2.8, 3.2), _mat(Color(0.20, 0.96, 0.58), 0.15, 0.0, true))

func _build_trc(c: Vector3) -> void:
	var r := _new_room("trc")
	_build_shell(r, c, 28.0, 23.0, 5.4, Color(0.88, 0.86, 0.82), Color(0.91, 0.93, 0.96), Color(0.68, 0.46, 1.0), "trc")
	_sign(r, c + Vector3(0, 4.4, -11.1), "ТРЦ MEGA PARK  •  ТЮНИНГ И СЕРВИС", Color(0.84, 0.72, 1.0), 0.0, 42)
	var col_mat := _mat(Color(0.95, 0.96, 0.98), 0.22, 0.18)
	var gold_mat := _mat(Color(0.96, 0.76, 0.20), 0.25, 0.8)
	for px in [-9.2, 9.2]:
		for pz in [-6.5, 3.5]:
			_box(r, c + Vector3(px, 2.7, pz), Vector3(1.1, 5.4, 1.1), col_mat)
			_box(r, c + Vector3(px, 0.35, pz), Vector3(1.3, 0.7, 1.3), gold_mat)
	# Glass shopfront boutiques along east/west walls
	for side_x in [-13.4, 13.4]:
		for sz in [-4.5, 2.5]:
			_box(r, c + Vector3(side_x, 1.8, sz), Vector3(0.25, 3.6, 5.2), _mat(Color(0.24, 0.62, 0.88), 0.12, 0.5))
	# Central car display turntable podium
	_cyl(r, c + Vector3(0, 0.22, 0.5), 3.6, 3.9, 0.44, _mat(Color(0.20, 0.24, 0.32), 0.35, 0.45), 24)
	_cyl(r, c + Vector3(0, 0.45, 0.5), 3.7, 3.7, 0.08, _mat(Color(0.68, 0.42, 1.0), 0.1, 0.0, true), 24)
	# Mechanic & tuning desk
	_box(r, c + Vector3(0, 0.6, -7.2), Vector3(7.6, 1.2, 1.4), _mat(Color(0.18, 0.22, 0.34), 0.45, 0.3))
	_box(r, c + Vector3(0, 1.45, -7.5), Vector3(2.8, 0.8, 0.12), _mat(Color(0.24, 0.86, 1.0), 0.1, 0.0, true))
	# Indoor palms
	for pl in [Vector3(-10.5, 0, -9.0), Vector3(10.5, 0, -9.0), Vector3(-10.5, 0, 8.5), Vector3(10.5, 0, 8.5)]:
		_add_plant(r, c + pl)

func _build_vipclub(c: Vector3) -> void:
	var r := _new_room("vipclub")
	_build_shell(r, c, 24.0, 20.0, 4.8, Color(0.08, 0.06, 0.12), Color(0.11, 0.08, 0.16), Color(1.0, 0.24, 0.66), "vipclub")
	_sign(r, c + Vector3(0, 3.9, -9.6), "ALMATY NIGHT  •  VIP LOUNGE", Color(1.0, 0.46, 0.82), 0.0, 40)
	var sofa_mat := _mat(Color(0.66, 0.10, 0.34), 0.55)
	var bar_mat := _mat(Color(0.14, 0.10, 0.20), 0.28, 0.45)
	# LED dance floor grid in center
	for fx in [-2.4, 0.0, 2.4]:
		for fz in [-1.2, 1.2, 3.6]:
			var tile_col: Color = Color(0.95, 0.20, 0.68) if (int(fx + fz) % 2 == 0) else Color(0.24, 0.82, 1.0)
			_box(r, c + Vector3(fx, 0.03, fz), Vector3(2.2, 0.06, 2.2), _mat(tile_col, 0.15, 0.0, true))
	# Bar counter + glowing bottle wall + stools
	_box(r, c + Vector3(-5.8, 0.6, -5.8), Vector3(6.8, 1.2, 1.3), bar_mat)
	_box(r, c + Vector3(-5.8, 2.2, -9.2), Vector3(6.2, 2.2, 0.45), _mat(Color(0.96, 0.68, 0.18), 0.15, 0.0, true))
	for sx in [-8.0, -6.2, -4.4]:
		_cyl(r, c + Vector3(sx, 0.38, -4.2), 0.28, 0.22, 0.76, _mat(Color(0.22, 0.24, 0.30), 0.3, 0.7), 8)
	# DJ booth + tall speakers
	_box(r, c + Vector3(5.8, 0.65, -6.8), Vector3(4.6, 1.3, 1.8), _mat(Color(0.86, 0.22, 0.88), 0.2, 0.0, true))
	for spx in [2.6, 9.0]:
		_box(r, c + Vector3(spx, 1.5, -7.2), Vector3(1.1, 3.0, 1.1), bar_mat)
	# VIP lounge booths
	for sx in [-8.2, 8.2]:
		_box(r, c + Vector3(sx, 0.45, 1.5), Vector3(2.5, 0.9, 5.2), sofa_mat)
		_box(r, c + Vector3(sx + (-2.1 if sx > 0 else 2.1), 0.35, 1.5), Vector3(1.1, 0.7, 2.6), bar_mat)

func _build_cson(c: Vector3) -> void:
	var r := _new_room("cson")
	_build_shell(r, c, 20.0, 17.0, 4.8, Color(0.88, 0.92, 0.94), Color(0.84, 0.94, 0.90), Color(0.20, 0.88, 0.54), "cson")
	_sign(r, c + Vector3(0, 3.9, -8.1), "ЦОН  •  ГОСУСЛУГИ И ШТРАФЫ СЕРГЕК", Color(0.24, 0.94, 0.58), 0.0, 36)
	var desk_mat := _mat(Color(0.16, 0.58, 0.42), 0.4)
	var bench_mat := _mat(Color(0.22, 0.28, 0.36), 0.6)
	# Electronic queue board
	_box(r, c + Vector3(0, 2.9, -8.15), Vector3(6.8, 1.2, 0.16), _mat(Color(0.08, 0.14, 0.18), 0.3))
	_sign(r, c + Vector3(0, 2.9, -8.02), "ТАЛОН A-104 → ОКНО 2", Color(1.0, 0.84, 0.22), 0.0, 32)
	# Service windows with glass partitions & operator monitors
	for dx in [-5.4, 0.0, 5.4]:
		_box(r, c + Vector3(dx, 0.55, -5.0), Vector3(3.6, 1.1, 1.2), desk_mat)
		_box(r, c + Vector3(dx, 1.55, -5.2), Vector3(3.3, 0.9, 0.08), _mat(Color(0.68, 0.92, 0.98), 0.1, 0.2))
		_box(r, c + Vector3(dx, 1.35, -5.5), Vector3(0.7, 0.45, 0.1), _mat(Color(0.18, 0.78, 1.0), 0.1, 0.0, true))
	# Ticket kiosk near entrance
	_box(r, c + Vector3(-6.8, 0.85, 5.2), Vector3(0.85, 1.7, 0.75), desk_mat)
	_box(r, c + Vector3(-6.8, 1.25, 5.58), Vector3(0.62, 0.55, 0.06), _mat(Color(0.22, 0.92, 0.64), 0.1, 0.0, true))
	# Waiting benches & plants
	for bz in [-0.5, 2.5]:
		_box(r, c + Vector3(-4.0, 0.35, bz), Vector3(4.5, 0.7, 0.8), bench_mat)
		_box(r, c + Vector3(4.0, 0.35, bz), Vector3(4.5, 0.7, 0.8), bench_mat)
	_add_plant(r, c + Vector3(7.8, 0.0, 6.2))
	_add_plant(r, c + Vector3(-8.2, 0.0, -6.5))
