extends Node

signal money_changed(value: int)
signal fines_changed(value: int)
signal mission_changed(index: int)
signal police_state_changed(active: bool)
signal toast_requested(message: String, color: Color)
signal flash_requested()
signal arena_updated(active: bool, score: int, time_left: float)
signal time_mode_changed(mode: int)

const MRP_KZT: int = 3932
const POLICE_THRESHOLD_KZT: int = 40000
const ARENA_CENTER: Vector3 = Vector3(165.0, 0.0, 145.0)
const ARENA_RADIUS: float = 46.0
const ROAD_COORDS: Array[float] = [-120.0, -60.0, 0.0, 60.0, 120.0]

var money_kzt: int = 25000
var fines_kzt: int = 0
var nitro: float = 100.0
var engine_level: int = 1
var has_radar: bool = false
var has_neon: bool = false
var car_color_idx: int = 0
var car_colors: Array[Color] = [
	Color(0.92, 0.24, 0.24),
	Color(0.06, 0.65, 0.91),
	Color(0.98, 0.75, 0.14),
	Color(0.13, 0.77, 0.37),
	Color(0.91, 0.47, 0.98),
	Color(0.96, 0.97, 0.99),
]
var police_active: bool = false
var time_mode: int = 0 # 0=Day, 1=Sunset, 2=Night
var mission_index: int = 0
var arena_active: bool = false
var arena_score: int = 0
var arena_time_left: float = 60.0

var car_position: Vector3 = Vector3(0.0, 0.0, 42.0)
var car_yaw: float = PI
var car_speed_kmh: float = 0.0
var car_drifting: bool = false

# Touch / keyboard shared input
var input_left: bool = false
var input_right: bool = false
var input_gas: bool = false
var input_brake: bool = false
var input_drift: bool = false
var input_nitro: bool = false

var pois: Array[Dictionary] = [
	{
		"id": "baiterek",
		"name": "Байтерек",
		"short": "Байтерек",
		"pos": Vector3(0, 0, 0),
		"spawn": Vector3(0, 0, 28),
		"radius": 30.0,
		"color": Color(0.98, 0.75, 0.14),
		"desc": "Главный символ столицы. Сделай фото на смотровой площадке и забери туристический бонус."
	},
	{
		"id": "khanshatyr",
		"name": "Хан Шатыр",
		"short": "Хан Шатыр",
		"pos": Vector3(0, 0, -156),
		"spawn": Vector3(0, 0, -120),
		"radius": 32.0,
		"color": Color(0.22, 0.74, 0.97),
		"desc": "Прозрачный шатёр-курорт! Восстанови нитро до 100% и получи бонус."
	},
	{
		"id": "pcclub",
		"name": "ПК-клуб CYBER KZ",
		"short": "ПК-клуб",
		"pos": Vector3(-90, 0, -30),
		"spawn": Vector3(-60, 0, -30),
		"radius": 24.0,
		"color": Color(0.13, 0.83, 0.93),
		"desc": "Неоновый киберклуб 24/7. Турниры по CS и продажа антирадара (-50% штрафов)."
	},
	{
		"id": "trc",
		"name": "ТРЦ MEGA PARK",
		"short": "ТРЦ MEGA",
		"pos": Vector3(90, 0, -30),
		"spawn": Vector3(60, 0, -30),
		"radius": 26.0,
		"color": Color(0.65, 0.55, 0.98),
		"desc": "Крупный торговый центр и тюнинг-сервис: турбо-мотор, перекраска и неоновая подсветка."
	},
	{
		"id": "vipclub",
		"name": "VIP-клуб ALMATY NIGHT",
		"short": "VIP-клуб",
		"pos": Vector3(-90, 0, 90),
		"spawn": Vector3(-60, 0, 90),
		"radius": 25.0,
		"color": Color(0.96, 0.45, 0.71),
		"desc": "Стильный ночной клуб и VIP-лаунж. Здесь дают контракты на арену и помогают со штрафами."
	},
	{
		"id": "cson",
		"name": "ЦОН (Оплата штрафов)",
		"short": "Оплата штрафов",
		"pos": Vector3(30, 0, 30),
		"spawn": Vector3(22, 0, 12),
		"radius": 20.0,
		"color": Color(0.29, 0.87, 0.50),
		"desc": "Пост оплаты камер Сергек. Закрывай все штрафы со скидкой 50%, чтобы снять погоню полиции."
	},
	{
		"id": "arena",
		"name": "Опасная Арена ДАЛА",
		"short": "Опасная Арена",
		"pos": Vector3(165, 0, 145),
		"spawn": Vector3(125, 0, 120),
		"radius": 44.0,
		"color": Color(0.98, 0.57, 0.24),
		"desc": "Закрытая боевая дрифт-арена с огненными ловушками. Собери 8 точек за 60 секунд!"
	},
]

var missions: Array[Dictionary] = [
	{"title": "МИССИЯ 1/5", "desc": "Доберись до Байтерека в центре", "poi": "baiterek"},
	{"title": "МИССИЯ 2/5", "desc": "ПК-клуб CYBER KZ: сыграй матч", "poi": "pcclub"},
	{"title": "МИССИЯ 3/5", "desc": "ТРЦ MEGA: сделай тюнинг авто", "poi": "trc"},
	{"title": "МИССИЯ 4/5", "desc": "VIP-клуб: возьми контракт на арену", "poi": "vipclub"},
	{"title": "МИССИЯ 5/5", "desc": "Победи на Опасной Арене ДАЛА!", "poi": "arena"},
	{"title": "СВОБОДНАЯ ИГРА", "desc": "Все миссии выполнены! Гоняй без границ.", "poi": "arena"},
]

var building_colliders: Array[Dictionary] = []

func fmt_kzt(val: int) -> String:
	var s: String = str(abs(val))
	var out: String = ""
	var count: int = 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		count += 1
		if count % 3 == 0 and i != 0:
			out = " " + out
	return ("-" if val < 0 else "") + out

func add_money(amount: int) -> void:
	money_kzt += amount
	money_changed.emit(money_kzt)

func spend_money(amount: int) -> bool:
	if money_kzt < amount:
		toast_requested.emit("Недостаточно средств! Нужно %s ₸" % fmt_kzt(amount), Color(0.96, 0.35, 0.35))
		return false
	money_kzt -= amount
	money_changed.emit(money_kzt)
	return true

func add_fine(amount: int, recorded_kmh: float, limit_kmh: float) -> void:
	fines_kzt += amount
	fines_changed.emit(fines_kzt)
	flash_requested.emit()
	toast_requested.emit("СЕРГЕК! %d км/ч (лимит %d) +%s ₸" % [int(recorded_kmh), int(limit_kmh), fmt_kzt(amount)], Color(0.98, 0.32, 0.38))
	if fines_kzt >= POLICE_THRESHOLD_KZT and not police_active:
		police_active = true
		police_state_changed.emit(true)

func pay_fines_discounted() -> void:
	if fines_kzt <= 0:
		toast_requested.emit("Штрафов нет — ты чист!", Color(0.35, 0.9, 0.55))
		return
	var cost: int = int(fines_kzt * 0.5)
	if spend_money(cost):
		fines_kzt = 0
		police_active = false
		fines_changed.emit(0)
		police_state_changed.emit(false)
		toast_requested.emit("Штрафы оплачены за %s ₸!" % fmt_kzt(cost), Color(0.35, 0.9, 0.55))

func reduce_fines(amount: int) -> void:
	fines_kzt = max(0, fines_kzt - amount)
	fines_changed.emit(fines_kzt)
	if fines_kzt < POLICE_THRESHOLD_KZT and police_active:
		police_active = false
		police_state_changed.emit(false)

func advance_mission() -> void:
	if mission_index < missions.size() - 1:
		mission_index += 1
		mission_changed.emit(mission_index)
		toast_requested.emit("Новая цель: " + missions[mission_index]["desc"], Color(0.35, 0.9, 0.55))

func get_current_car_color() -> Color:
	return car_colors[car_color_idx % car_colors.size()]

func get_poi_by_id(id: String) -> Dictionary:
	for p in pois:
		if p["id"] == id:
			return p
	return pois[0]

func cycle_time_mode() -> void:
	time_mode = (time_mode + 1) % 3
	time_mode_changed.emit(time_mode)
