extends Node3D

# Builds detailed 3D interiors for enterable buildings (Duken, Cyber KZ, TRC Mega Park, VIP Club, CSON).
# Placed at X = 600..840 so transitions from the city are instantaneous with zero scene reload.

var exit_markers: Array[Dictionary] = []

func _ready() -> void:
	_build_duken(Vector3(600, 0, 0))
	_build_pcclub(Vector3(660, 0, 0))
	_build_trc(Vector3(720, 0, 0))
	_build_vipclub(Vector3(780, 0, 0))
	_build_cson(Vector3(840, 0, 0))

func _mat(col: Color, rough: float = 0.65, metal: float = 0.08, unshaded: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = col * 1.45
	return m

func _box(pos: Vector3, sz: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = sz
	mi.mesh = bm; mi.material_override = mat; mi.position = pos
	add_child(mi)
	return mi

func _sign(pos: Vector3, txt: String, col: Color, rot_y: float = 0.0, fsz: int = 44) -> void:
	var lbl := Label3D.new()
	lbl.text = txt; lbl.modulate = col; lbl.font_size = fsz; lbl.pixel_size = 0.025
	lbl.outline_size = 8; lbl.outline_modulate = Color(0, 0, 0, 0.9)
	lbl.position = pos; lbl.rotation.y = rot_y
	add_child(lbl)

func _build_shell(center: Vector3, w: float, d: float, h: float, floor_col: Color, wall_col: Color, accent_col: Color, bid: String) -> void:
	var fmat := _mat(floor_col, 0.55, 0.05)
	var wmat := _mat(wall_col, 0.72, 0.02)
	var cmat := _mat(wall_col.darkened(0.25), 0.85)
	var light_mat := _mat(Color(1.0, 0.97, 0.90), 0.2, 0.0, true)
	var accent_mat := _mat(accent_col, 0.2, 0.0, true)

	# Floor & ceiling
	_box(center + Vector3(0, -0.1, 0), Vector3(w, 0.2, d), fmat)
	_box(center + Vector3(0, h + 0.1, 0), Vector3(w, 0.2, d), cmat)
	# 4 walls
	_box(center + Vector3(0, h * 0.5, -d * 0.5), Vector3(w, h, 0.3), wmat)
	_box(center + Vector3(0, h * 0.5, d * 0.5), Vector3(w, h, 0.3), wmat)
	_box(center + Vector3(-w * 0.5, h * 0.5, 0), Vector3(0.3, h, d), wmat)
	_box(center + Vector3(w * 0.5, h * 0.5, 0), Vector3(0.3, h, d), wmat)
	# Ceiling light panels + accent trim
	for lx in [-w * 0.24, w * 0.24]:
		_box(center + Vector3(lx, h - 0.05, 0), Vector3(2.2, 0.08, d * 0.55), light_mat)
	_box(center + Vector3(0, h - 0.35, -d * 0.5 + 0.2), Vector3(w - 1.0, 0.18, 0.12), accent_mat)

	# Glowing exit door on south wall (+Z)
	var door_pos: Vector3 = center + Vector3(0, 1.5, d * 0.5 - 0.22)
	_box(door_pos, Vector3(2.4, 3.0, 0.15), _mat(Color(0.14, 0.88, 0.52), 0.2, 0.0, true))
	_sign(center + Vector3(0, 3.4, d * 0.5 - 0.25), "ВЫХОД НА УЛИЦУ", Color(0.45, 1.0, 0.68), PI, 38)
	exit_markers.append({"id": bid, "pos": center + Vector3(0, 0, d * 0.5 - 1.0)})

func _build_duken(c: Vector3) -> void:
	_build_shell(c, 18.0, 17.0, 4.8, Color(0.86, 0.84, 0.78), Color(0.92, 0.94, 0.90), Color(0.24, 0.92, 0.44), "duken")
	_sign(c + Vector3(0, 3.8, -8.1), "ДҮКЕН 24/7  •  СВЕЖИЕ ПРОДУКТЫ", Color(0.24, 0.94, 0.48), 0.0, 42)
	var shelf_mat := _mat(Color(0.20, 0.26, 0.34), 0.5, 0.3)
	var counter_mat := _mat(Color(0.16, 0.48, 0.30), 0.45, 0.15)
	# Checkout counter on north-left
	_box(c + Vector3(-2.5, 0.55, -5.2), Vector3(5.6, 1.1, 1.2), counter_mat)
	_box(c + Vector3(-1.2, 1.28, -5.2), Vector3(0.7, 0.36, 0.5), _mat(Color(0.12, 0.14, 0.18)))
	# Food & drink shelves
	var item_cols: Array[Color] = [Color(0.96, 0.74, 0.20), Color(0.20, 0.86, 0.98), Color(0.94, 0.26, 0.32), Color(0.32, 0.92, 0.46)]
	for sx in [-5.8, 0.8, 5.2]:
		_box(c + Vector3(sx, 1.25, -1.0), Vector3(1.1, 2.5, 6.4), shelf_mat)
		for row in range(3):
			_box(c + Vector3(sx, 0.65 + row * 0.65, -1.0), Vector3(1.18, 0.26, 5.6), _mat(item_cols[(row + int(abs(sx))) % item_cols.size()]))
	# Cold drinks fridge on east wall
	_box(c + Vector3(8.1, 1.5, -3.0), Vector3(0.9, 3.0, 5.0), _mat(Color(0.12, 0.72, 0.96), 0.15, 0.2, true))

func _build_pcclub(c: Vector3) -> void:
	_build_shell(c, 22.0, 19.0, 4.8, Color(0.08, 0.10, 0.16), Color(0.10, 0.12, 0.20), Color(0.08, 0.94, 1.0), "pcclub")
	_sign(c + Vector3(0, 3.8, -9.1), "CYBER KZ 24/7  •  GAMING ARENA", Color(0.22, 0.96, 1.0), 0.0, 42)
	var desk_mat := _mat(Color(0.12, 0.14, 0.20), 0.4, 0.3)
	var mon_mat := _mat(Color(0.16, 0.88, 1.0), 0.1, 0.0, true)
	var chair_mat := _mat(Color(0.88, 0.18, 0.36), 0.5)
	for rx in [-5.5, 0.0, 5.5]:
		for rz in [-4.5, 0.5]:
			_box(c + Vector3(rx, 0.42, rz), Vector3(2.8, 0.84, 1.1), desk_mat)
			_box(c + Vector3(rx - 0.6, 1.12, rz - 0.15), Vector3(0.9, 0.52, 0.08), mon_mat)
			_box(c + Vector3(rx + 0.6, 1.12, rz - 0.15), Vector3(0.9, 0.52, 0.08), mon_mat)
			_box(c + Vector3(rx, 0.55, rz + 1.05), Vector3(0.7, 1.1, 0.65), chair_mat)

func _build_trc(c: Vector3) -> void:
	_build_shell(c, 28.0, 23.0, 5.4, Color(0.88, 0.86, 0.82), Color(0.90, 0.92, 0.96), Color(0.68, 0.46, 1.0), "trc")
	_sign(c + Vector3(0, 4.3, -11.1), "ТРЦ MEGA PARK  •  АВТО-ТЮНИНГ", Color(0.84, 0.72, 1.0), 0.0, 44)
	var col_mat := _mat(Color(0.94, 0.95, 0.98), 0.25, 0.15)
	for px in [-9.0, 9.0]:
		for pz in [-6.0, 3.0]:
			_box(c + Vector3(px, 2.7, pz), Vector3(1.1, 5.4, 1.1), col_mat)
	# Tuning & mechanic desk
	_box(c + Vector3(0, 0.6, -6.5), Vector3(6.8, 1.2, 1.4), _mat(Color(0.18, 0.22, 0.34)))
	_box(c + Vector3(0, 0.2, 0.0), Vector3(5.4, 0.4, 5.4), _mat(Color(0.24, 0.26, 0.32)))

func _build_vipclub(c: Vector3) -> void:
	_build_shell(c, 24.0, 20.0, 4.8, Color(0.08, 0.06, 0.12), Color(0.12, 0.08, 0.16), Color(1.0, 0.24, 0.66), "vipclub")
	_sign(c + Vector3(0, 3.8, -9.6), "ALMATY NIGHT  •  VIP LOUNGE", Color(1.0, 0.46, 0.82), 0.0, 42)
	var sofa_mat := _mat(Color(0.66, 0.10, 0.34), 0.55)
	var bar_mat := _mat(Color(0.14, 0.10, 0.20), 0.3, 0.4)
	# Bar counter + DJ booth
	_box(c + Vector3(-5.5, 0.6, -5.8), Vector3(6.4, 1.2, 1.3), bar_mat)
	_box(c + Vector3(5.5, 0.65, -6.5), Vector3(4.2, 1.3, 1.8), _mat(Color(0.86, 0.22, 0.88), 0.2, 0.0, true))
	# VIP lounge booths
	for sx in [-7.5, 7.5]:
		_box(c + Vector3(sx, 0.45, 1.5), Vector3(2.4, 0.9, 4.6), sofa_mat)
		_box(c + Vector3(sx + (-2.0 if sx > 0 else 2.0), 0.35, 1.5), Vector3(1.1, 0.7, 2.2), bar_mat)

func _build_cson(c: Vector3) -> void:
	_build_shell(c, 20.0, 17.0, 4.8, Color(0.88, 0.92, 0.94), Color(0.84, 0.94, 0.90), Color(0.20, 0.88, 0.54), "cson")
	_sign(c + Vector3(0, 3.8, -8.1), "ЦОН  •  ГОСУСЛУГИ И ШТРАФЫ", Color(0.24, 0.94, 0.58), 0.0, 42)
	var desk_mat := _mat(Color(0.16, 0.58, 0.42), 0.4)
	var bench_mat := _mat(Color(0.22, 0.28, 0.36), 0.6)
	for dx in [-5.0, 0.0, 5.0]:
		_box(c + Vector3(dx, 0.55, -5.0), Vector3(3.4, 1.1, 1.2), desk_mat)
		_box(c + Vector3(dx, 1.55, -5.2), Vector3(3.2, 0.9, 0.08), _mat(Color(0.68, 0.92, 0.98), 0.1, 0.2))
	for bz in [-0.5, 2.5]:
		_box(c + Vector3(-4.0, 0.35, bz), Vector3(4.5, 0.7, 0.8), bench_mat)
		_box(c + Vector3(4.0, 0.35, bz), Vector3(4.5, 0.7, 0.8), bench_mat)
