extends Node

signal money_changed(value: int)
signal fines_changed(value: int)
signal mission_changed(index: int)
signal wanted_changed(stars: int)
signal toast_requested(message: String, color: Color)
signal flash_requested()
signal arena_updated(active: bool, score: int, time_left: float)
signal game_started_changed(started: bool)
signal mode_changed(in_vehicle: bool)
signal gps_changed(target_poi_id: String)
signal inventory_changed()
signal messages_changed()
signal settings_changed()
signal car_summon_requested(pos: Vector3)

const MRP_KZT: int = 3932
const POLICE_THRESHOLD_KZT: int = 40000
const ARENA_CENTER: Vector3 = Vector3(165.0, 0.0, 145.0)
const ARENA_RADIUS: float = 46.0
const ROAD_COORDS: Array[float] = [-120.0, -60.0, 0.0, 60.0, 120.0]

# Game flow
var game_started: bool = false
var paused: bool = false
var in_vehicle: bool = false # Start ON FOOT like GTA!
var current_save_slot: int = 0

# Economy & Fines
var money_kzt: int = 15000
var fines_kzt: int = 0
var fine_history: Array[Dictionary] = []
var wanted_stars: int = 0
var police_active: bool = false
var god_mode: bool = false

# Vehicle & Player
var owns_car: bool = true # Parked starter car at parking bay near Baiterek
var car_position: Vector3 = Vector3(14.0, 0.0, 36.0)
var car_yaw: float = PI
var car_speed_kmh: float = 0.0
var car_drifting: bool = false
var car_health: float = 100.0
var player_position: Vector3 = Vector3(-6.0, 0.0, 44.0)
var player_yaw: float = PI

var nitro: float = 100.0
var engine_level: int = 1
var has_radar: bool = false
var has_neon: bool = false
var car_color_idx: int = 0
var car_colors: Array[Color] = [
	Color(0.90, 0.22, 0.24),
	Color(0.08, 0.60, 0.94),
	Color(0.98, 0.75, 0.14),
	Color(0.14, 0.78, 0.42),
	Color(0.86, 0.36, 0.96),
	Color(0.94, 0.95, 0.98),
]

# Automatic Day -> Sunset -> Night -> Dawn cycle (0.0..1.0)
var day_progress: float = 0.28 # Start at crisp golden morning/day
var cycle_speed: float = 0.0055 # ~3 min full cycle
var auto_time_cycle: bool = true

# Story, GPS, Arena
var mission_index: int = 0
var gps_target_id: String = "baiterek"
var arena_active: bool = false
var arena_score: int = 0
var arena_time_left: float = 60.0

# Inventory items
var inventory: Array[Dictionary] = [
	{"id": "phone", "name": "Смартфон KZ", "desc": "Навигатор, Сергек, Чит-коды, SMS", "qty": 1, "usable": false},
	{"id": "car_key", "name": "Ключи от авто", "desc": "Твоя машина стоит на парковке у Байтерека", "qty": 1, "usable": true},
	{"id": "energy", "name": "Энергетик Gorilla", "desc": "Пополняет 100% нитро и ускоряет бег", "qty": 2, "usable": true},
	{"id": "repair", "name": "Ремкомплект", "desc": "Восстанавливает кузов машины на 100%", "qty": 1, "usable": true},
]

# SMS Messages in phone
var sms_messages: Array[Dictionary] = [
	{"from": "Арман (ПК-клуб)", "text": "Брат, добро пожаловать! Твоя машина на парковке справа у Байтерека. Как заведёшь — заезжай в CYBER KZ, есть дело.", "time": "09:12"},
	{"from": "Служба Сергек", "text": "Соблюдайте скоростной режим! Оплата штрафов в первые дни со скидкой 50% через телефон или ЦОН.", "time": "09:15"},
]

# Settings (persisted)
var settings: Dictionary = {
	"graphics_quality": 2, # 0=Low, 1=Medium, 2=High
	"camera_sens": 1.0,
	"sound_volume": 0.8,
	"fov": 64.0,
	"invert_y": false,
	"auto_center_cam": true,
}

# Shared touch / keyboard inputs
var input_left: bool = false
var input_right: bool = false
var input_gas: bool = false
var input_brake: bool = false
var input_drift: bool = false
var input_nitro: bool = false
var input_jump: bool = false
var input_sprint: bool = false
var move_joy: Vector2 = Vector2.ZERO # On-foot virtual joystick (-1..1)

# Shared camera orbit delta consumed each frame
var cam_orbit_delta: Vector2 = Vector2.ZERO
var cam_yaw_offset: float = 0.0
var cam_pitch: float = 0.28
var cam_user_timer: float = 0.0

var building_colliders: Array[Dictionary] = []

var pois: Array[Dictionary] = [
	{"id": "baiterek", "name": "Байтерек", "short": "Байтерек", "pos": Vector3(0, 0, 0), "spawn": Vector3(0, 0, 28), "radius": 28.0, "color": Color(0.98, 0.78, 0.16), "desc": "Символ столицы с золотой сферой на площади. Можно сделать фото и получить бонус."},
	{"id": "khanshatyr", "name": "Хан Шатыр", "short": "Хан Шатыр", "pos": Vector3(0, 0, -156), "spawn": Vector3(0, 0, -120), "radius": 32.0, "color": Color(0.22, 0.78, 0.98), "desc": "Знаменитый прозрачный шатёр! Восстанавливает нитро и даёт запас энергетиков."},
	{"id": "pcclub", "name": "ПК-клуб CYBER KZ", "short": "ПК-клуб", "pos": Vector3(-90, 0, -30), "spawn": Vector3(-60, 0, -30), "radius": 24.0, "color": Color(0.10, 0.88, 0.96), "desc": "Неоновый киберклуб 24/7. Играй матчи за ₸ и покупай антирадар (-50% штрафов)."},
	{"id": "trc", "name": "ТРЦ MEGA PARK", "short": "ТРЦ MEGA", "pos": Vector3(90, 0, -30), "spawn": Vector3(60, 0, -30), "radius": 26.0, "color": Color(0.68, 0.56, 1.0), "desc": "Торговый центр: тюнинг мотора, покраска, неоновая подсветка, энергетики и ремкомплекты."},
	{"id": "vipclub", "name": "VIP-клуб ALMATY NIGHT", "short": "VIP-клуб", "pos": Vector3(-90, 0, 90), "spawn": Vector3(-60, 0, 90), "radius": 25.0, "color": Color(0.98, 0.42, 0.72), "desc": "Ночной лаунж и VIP-зона. Контракты на опасную арену и связи для списания штрафов."},
	{"id": "cson", "name": "ЦОН (Оплата штрафов)", "short": "ЦОН", "pos": Vector3(30, 0, 30), "spawn": Vector3(22, 0, 12), "radius": 18.0, "color": Color(0.28, 0.90, 0.52), "desc": "Центр обслуживания: оплачивай штрафы Сергек со скидкой 50% и снимай розыск."},
	{"id": "arena", "name": "Опасная Арена ДАЛА", "short": "Арена ДАЛА", "pos": Vector3(165, 0, 145), "spawn": Vector3(125, 0, 120), "radius": 44.0, "color": Color(1.0, 0.56, 0.22), "desc": "Подпольная боевая арена с огненными ловушками. Собери 8 точек за 60с и забери 150 000 ₸!"},
]

var missions: Array[Dictionary] = [
	{"title": "ГЛАВА 1", "desc": "Сядь в машину у Байтерека и осмотри центр", "poi": "baiterek"},
	{"title": "ГЛАВА 2", "desc": "Доезжай до ПК-клуба CYBER KZ к Арману", "poi": "pcclub"},
	{"title": "ГЛАВА 3", "desc": "Сделай тюнинг авто в ТРЦ MEGA PARK", "poi": "trc"},
	{"title": "ГЛАВА 4", "desc": "Заедь в VIP-клуб ALMATY NIGHT за контрактом", "poi": "vipclub"},
	{"title": "ФИНАЛ", "desc": "Победи на Опасной Арене ДАЛА!", "poi": "arena"},
	{"title": "СВОБОДНАЯ ИГРА", "desc": "Город твой! Гоняй, выполняй трюки и арены.", "poi": "arena"},
]

func _ready() -> void:
	load_settings()

func _process(delta: float) -> void:
	if game_started and not paused and auto_time_cycle:
		day_progress = fmod(day_progress + cycle_speed * delta, 1.0)
	if cam_user_timer > 0.0:
		cam_user_timer = max(0.0, cam_user_timer - delta)

func get_active_position() -> Vector3:
	return car_position if in_vehicle else player_position

func get_active_yaw() -> float:
	return car_yaw if in_vehicle else player_yaw

func fmt_kzt(val: int) -> String:
	var s: String = str(abs(val))
	var out: String = ""
	var c: int = 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		c += 1
		if c % 3 == 0 and i != 0:
			out = " " + out
	return ("-" if val < 0 else "") + out

func get_game_clock_str() -> String:
	var total_min: int = int(day_progress * 1440.0) % 1440
	var hh: int = total_min / 60
	var mm: int = total_min % 60
	return "%02d:%02d" % [hh, mm]

func add_money(amount: int) -> void:
	money_kzt += amount
	money_changed.emit(money_kzt)

func spend_money(amount: int) -> bool:
	if money_kzt < amount:
		toast_requested.emit("Недостаточно средств! Нужно %s ₸" % fmt_kzt(amount), Color(0.98, 0.35, 0.38))
		return false
	money_kzt -= amount
	money_changed.emit(money_kzt)
	return true

func add_fine(amount: int, recorded_kmh: float, limit_kmh: float) -> void:
	if god_mode:
		toast_requested.emit("СЕРГЕК: защита (GODMODE)", Color(0.35, 0.92, 0.58))
		return
	fines_kzt += amount
	fine_history.push_front({
		"amount": amount,
		"speed": int(recorded_kmh),
		"limit": int(limit_kmh),
		"time": get_game_clock_str()
	})
	if fine_history.size() > 15:
		fine_history.pop_back()
	fines_changed.emit(fines_kzt)
	flash_requested.emit()
	_update_wanted_stars()
	add_sms("СЕРГЕК", "Зафиксировано превышение: %d км/ч (лимит %d). Штраф %s ₸." % [int(recorded_kmh), int(limit_kmh), fmt_kzt(amount)])
	toast_requested.emit("СЕРГЕК! %d/%d км/ч  +%s ₸" % [int(recorded_kmh), int(limit_kmh), fmt_kzt(amount)], Color(0.98, 0.32, 0.38))

func _update_wanted_stars() -> void:
	var new_stars: int = 0
	if fines_kzt >= 120000:
		new_stars = 3
	elif fines_kzt >= 75000:
		new_stars = 2
	elif fines_kzt >= POLICE_THRESHOLD_KZT:
		new_stars = 1
	police_active = new_stars > 0
	if new_stars != wanted_stars:
		wanted_stars = new_stars
		wanted_changed.emit(wanted_stars)

func pay_fines_discounted() -> void:
	if fines_kzt <= 0:
		toast_requested.emit("Штрафов нет — ты чист!", Color(0.35, 0.92, 0.55))
		return
	var cost: int = int(fines_kzt * 0.5)
	if spend_money(cost):
		fines_kzt = 0
		fine_history.clear()
		fines_changed.emit(0)
		_update_wanted_stars()
		toast_requested.emit("Штрафы закрыты за %s ₸!" % fmt_kzt(cost), Color(0.35, 0.92, 0.55))

func reduce_fines(amount: int) -> void:
	fines_kzt = max(0, fines_kzt - amount)
	if fines_kzt == 0:
		fine_history.clear()
	fines_changed.emit(fines_kzt)
	_update_wanted_stars()

func advance_mission() -> void:
	if mission_index < missions.size() - 1:
		mission_index += 1
		gps_target_id = missions[mission_index]["poi"]
		gps_changed.emit(gps_target_id)
		mission_changed.emit(mission_index)
		add_sms("СЮЖЕТ", missions[mission_index]["desc"])
		toast_requested.emit("Новая цель: " + missions[mission_index]["desc"], Color(0.98, 0.80, 0.22))
		save_game(current_save_slot, true)

func set_gps(poi_id: String) -> void:
	gps_target_id = poi_id
	gps_changed.emit(poi_id)
	var p := get_poi_by_id(poi_id)
	toast_requested.emit("GPS маршрут: " + p["name"], p["color"])

func add_sms(sender: String, txt: String) -> void:
	sms_messages.push_front({"from": sender, "text": txt, "time": get_game_clock_str()})
	if sms_messages.size() > 20:
		sms_messages.pop_back()
	messages_changed.emit()

func add_item(item_id: String, name_str: String, desc_str: String, qty: int = 1, usable: bool = true) -> void:
	for it in inventory:
		if it["id"] == item_id:
			it["qty"] = int(it["qty"]) + qty
			inventory_changed.emit()
			return
	inventory.append({"id": item_id, "name": name_str, "desc": desc_str, "qty": qty, "usable": usable})
	inventory_changed.emit()

func use_item(item_id: String) -> void:
	if item_id == "energy":
		for it in inventory:
			if it["id"] == "energy" and int(it["qty"]) > 0:
				it["qty"] = int(it["qty"]) - 1
				nitro = 100.0
				toast_requested.emit("Энергетик! Нитро восстановлено на 100%", Color(0.22, 0.88, 1.0))
				inventory_changed.emit()
				return
	elif item_id == "repair":
		for it in inventory:
			if it["id"] == "repair" and int(it["qty"]) > 0:
				it["qty"] = int(it["qty"]) - 1
				car_health = 100.0
				toast_requested.emit("Машина отремонтирована на 100%!", Color(0.35, 0.92, 0.55))
				inventory_changed.emit()
				return
	elif item_id == "car_key":
		var target := get_active_position() + Vector3(sin(get_active_yaw() + 1.1) * 6.0, 0.0, cos(get_active_yaw() + 1.1) * 6.0)
		car_summon_requested.emit(target)
		toast_requested.emit("Машина подана рядом!", Color(0.98, 0.82, 0.22))

func apply_cheat(raw_code: String) -> String:
	var code: String = raw_code.strip_edges().to_upper()
	match code:
		"TENGE":
			add_money(100000)
			return "Активировано: +100 000 ₸!"
		"CLEAR":
			fines_kzt = 0
			fine_history.clear()
			fines_changed.emit(0)
			_update_wanted_stars()
			return "Активировано: все штрафы и звёзды сняты!"
		"TURBO":
			engine_level = 5
			has_neon = true
			nitro = 100.0
			return "Активировано: турбо МАКС + неон + нитро!"
		"SPORTCAR":
			var sp := player_position + Vector3(sin(player_yaw) * 6.0, 0.0, cos(player_yaw) * 6.0)
			car_summon_requested.emit(sp)
			return "Активировано: машина доставлена!"
		"NIGHT":
			day_progress = 0.04
			return "Активировано: ночь!"
		"DAY":
			day_progress = 0.45
			return "Активировано: солнечный день!"
		"SUNSET":
			day_progress = 0.78
			return "Активировано: золотой закат!"
		"GODMODE":
			god_mode = not god_mode
			return "GODMODE: " + ("ВКЛ (без штрафов)" if god_mode else "ВЫКЛ")
		"ARENA":
			car_summon_requested.emit(Vector3(128, 0, 120))
			player_position = Vector3(124, 0, 120)
			return "Активировано: перенос к Опасной Арене!"
		_:
			return "Неизвестный код. Доступны: TENGE, CLEAR, TURBO, SPORTCAR, DAY, SUNSET, NIGHT, GODMODE, ARENA"

func get_current_car_color() -> Color:
	return car_colors[car_color_idx % car_colors.size()]

func get_poi_by_id(id: String) -> Dictionary:
	for p in pois:
		if p["id"] == id:
			return p
	return pois[0]

func start_new_game(slot: int = 0) -> void:
	current_save_slot = slot
	money_kzt = 15000
	fines_kzt = 0
	fine_history.clear()
	wanted_stars = 0
	police_active = false
	god_mode = false
	in_vehicle = false
	player_position = Vector3(-6.0, 0.0, 44.0)
	player_yaw = PI
	car_position = Vector3(14.0, 0.0, 36.0)
	car_yaw = PI
	nitro = 100.0
	engine_level = 1
	has_radar = false
	has_neon = false
	car_color_idx = 0
	day_progress = 0.30
	mission_index = 0
	gps_target_id = "baiterek"
	arena_active = false
	inventory = [
		{"id": "phone", "name": "Смартфон KZ", "desc": "Навигатор, Сергек, Чит-коды, SMS", "qty": 1, "usable": false},
		{"id": "car_key", "name": "Ключи от авто", "desc": "Парковка рядом с Байтереком", "qty": 1, "usable": true},
		{"id": "energy", "name": "Энергетик Gorilla", "desc": "100% нитро и бодрость", "qty": 2, "usable": true},
		{"id": "repair", "name": "Ремкомплект", "desc": "Ремонт кузова на 100%", "qty": 1, "usable": true},
	]
	game_started = true
	paused = false
	game_started_changed.emit(true)
	mode_changed.emit(false)
	money_changed.emit(money_kzt)
	fines_changed.emit(fines_kzt)
	wanted_changed.emit(0)
	mission_changed.emit(0)
	inventory_changed.emit()
	save_game(slot, true)

func get_save_path(slot: int) -> String:
	return "user://save_slot_%d.json" % slot

func has_save(slot: int) -> bool:
	return FileAccess.file_exists(get_save_path(slot))

func get_save_summary(slot: int) -> String:
	if not has_save(slot):
		return "Пусто"
	var f := FileAccess.open(get_save_path(slot), FileAccess.READ)
	if f == null:
		return "Ошибка"
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return "Повреждено"
	var m_idx: int = int(parsed.get("mission_index", 0))
	var money: int = int(parsed.get("money_kzt", 0))
	return "Глава %d  |  %s ₸  |  %s" % [m_idx + 1, fmt_kzt(money), parsed.get("saved_at", "")]

func save_game(slot: int, silent: bool = false) -> void:
	current_save_slot = slot
	var dt := Time.get_datetime_dict_from_system()
	var data := {
		"saved_at": "%02d.%02d %02d:%02d" % [dt["day"], dt["month"], dt["hour"], dt["minute"]],
		"money_kzt": money_kzt,
		"fines_kzt": fines_kzt,
		"mission_index": mission_index,
		"gps_target_id": gps_target_id,
		"engine_level": engine_level,
		"has_radar": has_radar,
		"has_neon": has_neon,
		"car_color_idx": car_color_idx,
		"nitro": nitro,
		"day_progress": day_progress,
		"in_vehicle": in_vehicle,
		"px": player_position.x, "pz": player_position.z, "pyaw": player_yaw,
		"cx": car_position.x, "cz": car_position.z, "cyaw": car_yaw,
		"inventory": inventory,
	}
	var f := FileAccess.open(get_save_path(slot), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data))
		if not silent:
			toast_requested.emit("Сохранено в слот %d!" % (slot + 1), Color(0.35, 0.92, 0.55))

func load_game(slot: int) -> bool:
	if not has_save(slot):
		return false
	var f := FileAccess.open(get_save_path(slot), FileAccess.READ)
	if f == null:
		return false
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY:
		return false
	current_save_slot = slot
	money_kzt = int(d.get("money_kzt", 15000))
	fines_kzt = int(d.get("fines_kzt", 0))
	mission_index = int(d.get("mission_index", 0))
	gps_target_id = str(d.get("gps_target_id", "baiterek"))
	engine_level = int(d.get("engine_level", 1))
	has_radar = bool(d.get("has_radar", false))
	has_neon = bool(d.get("has_neon", false))
	car_color_idx = int(d.get("car_color_idx", 0))
	nitro = float(d.get("nitro", 100.0))
	day_progress = float(d.get("day_progress", 0.30))
	in_vehicle = bool(d.get("in_vehicle", false))
	player_position = Vector3(float(d.get("px", -6.0)), 0.0, float(d.get("pz", 44.0)))
	player_yaw = float(d.get("pyaw", PI))
	car_position = Vector3(float(d.get("cx", 14.0)), 0.0, float(d.get("cz", 36.0)))
	car_yaw = float(d.get("cyaw", PI))
	if d.has("inventory") and typeof(d["inventory"]) == TYPE_ARRAY:
		inventory.clear()
		for item in d["inventory"]:
			inventory.append(item)
	_update_wanted_stars()
	game_started = true
	paused = false
	game_started_changed.emit(true)
	mode_changed.emit(in_vehicle)
	money_changed.emit(money_kzt)
	fines_changed.emit(fines_kzt)
	mission_changed.emit(mission_index)
	inventory_changed.emit()
	toast_requested.emit("Слот %d загружен!" % (slot + 1), Color(0.35, 0.90, 1.0))
	return true

func save_settings() -> void:
	var f := FileAccess.open("user://settings.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(settings))
	settings_changed.emit()

func load_settings() -> void:
	if not FileAccess.file_exists("user://settings.json"):
		return
	var f := FileAccess.open("user://settings.json", FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) == TYPE_DICTIONARY:
		for k in d.keys():
			settings[k] = d[k]
