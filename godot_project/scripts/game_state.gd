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
signal car_ownership_changed(owns: bool, model_id: String)
signal gps_changed(target_poi_id: String, custom_target: Vector3, has_custom: bool)
signal inventory_changed()
signal messages_changed()
signal settings_changed()
signal car_summon_requested(pos: Vector3)
signal car_appearance_changed()
signal stats_changed()
signal sfx_requested(sfx_name: String)

const MRP_KZT: int = 3932
const POLICE_THRESHOLD_KZT: int = 40000
const ARENA_CENTER: Vector3 = Vector3(165.0, 0.0, 145.0)
const ARENA_RADIUS: float = 46.0
const ROAD_COORDS: Array[float] = [-120.0, -60.0, 0.0, 60.0, 120.0]
const _AC_SECRET: String = "KZ_DRIVE_3D_AC_V1_9F4C7A"

# Anti-cheat integrity state
var _ac_salt: int = 0x5A3C9E21
var _shadow_money: int = 0
var anticheat_strikes: int = 0
var teleport_grace: float = 0.0

# Game flow
var game_started: bool = false
var paused: bool = false
var in_vehicle: bool = false # Always start ON FOOT like GTA
var current_save_slot: int = 0
var control_hint_shown: bool = false

# Economy, Fines & Stats
var money_kzt: int = 12000
var fines_kzt: int = 0
var fine_history: Array[Dictionary] = []
var wanted_stars: int = 0
var police_active: bool = false
var god_mode: bool = false
var super_jump: bool = false
var photos_taken: Array[String] = []
var total_drift_earned: int = 0
var arena_wins: int = 0
var player_health: float = 100.0
var player_stamina: float = 100.0

# Vehicle ownership: player starts WITHOUT a car!
# Buy at Автосалон or rent via carsharing / phone app.
var owns_car: bool = false
var is_rental_car: bool = false
var car_model_id: String = "lada" # "lada", "camry", "gclass", "sport"
var car_position: Vector3 = Vector3(38.0, 0.0, 74.0) # Parked inside Автосалон lot
var car_yaw: float = -PI * 0.5
var car_speed_kmh: float = 0.0
var car_drifting: bool = false
var car_health: float = 100.0
var car_spawned: bool = false # Hidden until bought/rented/cheat-spawned

# Player starts ON FOOT facing directly north toward Baiterek Plaza (0, 0, 0)!
var player_position: Vector3 = Vector3(0.0, 0.0, 44.0)
var player_yaw: float = PI # Facing -Z (toward Baiterek at 0,0,0)

var nitro: float = 100.0
var engine_level: int = 1
var has_radar: bool = false
var has_neon: bool = false
var neon_color_idx: int = 0
var car_color_idx: int = 0
var car_colors: Array[Color] = [
	Color(0.92, 0.19, 0.22), # Racing Red
	Color(0.08, 0.56, 0.94), # Astana Blue
	Color(0.96, 0.76, 0.14), # Steppe Gold
	Color(0.14, 0.76, 0.42), # Emerald
	Color(0.95, 0.96, 0.98), # Pearl White
	Color(0.10, 0.11, 0.14), # Obsidian Black
	Color(0.76, 0.30, 0.92), # Almaty Neon Purple
]
var neon_colors: Array[Color] = [
	Color(0.06, 0.92, 1.0),
	Color(1.0, 0.22, 0.62),
	Color(0.28, 1.0, 0.48),
	Color(1.0, 0.78, 0.14),
	Color(0.72, 0.30, 1.0),
]

var car_catalog: Array[Dictionary] = [
	{
		"id": "lada",
		"name": "ВАЗ 2170 Приора",
		"tag": "Городской",
		"price": 15000,
		"speed_bonus": 0.0,
		"accel_bonus": 0.0,
		"default_color": 4,
		"desc": "Классика для старта. Надёжная, лёгкая, хорошо идёт в занос."
	},
	{
		"id": "camry",
		"name": "Toyota Camry 70",
		"tag": "Бизнес-седан",
		"price": 45000,
		"speed_bonus": 6.5,
		"accel_bonus": 4.0,
		"default_color": 5,
		"desc": "Король дорог Казахстана. Плавный ход и солидный вид."
	},
	{
		"id": "gclass",
		"name": "G-Class 63 AMG",
		"tag": "Внедорожник",
		"price": 95000,
		"speed_bonus": 8.0,
		"accel_bonus": 6.5,
		"default_color": 5,
		"desc": "Брутальный чёрный куб. Высокая посадка и мощный разгон."
	},
	{
		"id": "sport",
		"name": "KZ GT Coupe",
		"tag": "Спорткар",
		"price": 140000,
		"speed_bonus": 15.0,
		"accel_bonus": 11.0,
		"default_color": 0,
		"desc": "Тюнинг-купе для арены ДАЛА и трассы без камер Сергек."
	},
]

# Fully AUTOMATIC Day -> Sunset -> Night -> Dawn cycle (no manual HUD clutter)
var day_progress: float = 0.31 # Crisp golden morning sunlight
var cycle_speed: float = 0.0042 # ~4 min full natural cycle

# Story, GPS, Arena
var mission_index: int = 0
var gps_target_id: String = "baiterek"
var gps_has_custom: bool = false
var gps_custom_pos: Vector3 = Vector3.ZERO
var arena_active: bool = false
var arena_score: int = 0
var arena_time_left: float = 60.0

# Inventory items (categories: "consumable", "vehicle", "doc")
var inventory: Array[Dictionary] = []
var sms_messages: Array[Dictionary] = []
var unread_sms: int = 0

# Interior & Building entry state
var inside_building_id: String = ""
var exterior_return_pos: Vector3 = Vector3.ZERO
var interior_bounds: Rect2 = Rect2() # x, z min/size of active interior room
var active_dialogue_npc_id: String = ""
signal interior_changed(building_id: String)
signal dialogue_requested(npc_id: String)
signal quests_changed()
signal hud_layout_changed()
signal anticheat_triggered(reason: String)

# Kazakhstan 28-mission catalog state
var kz_missions: Array[Dictionary] = []
var active_mission_id: String = "kz_01"
var completed_missions: Array[String] = []
signal kz_missions_changed()

# Settings (persisted)
var settings: Dictionary = {
	"graphics_quality": 2, # 0=Low, 1=Medium, 2=High, 3=Ultra
	"render_scale": 1.0,
	"msaa_level": 1, # 0=Off, 1=2x, 2=4x
	"shadow_quality": 2, # 0=Off, 1=Low, 2=High, 3=Ultra
	"draw_distance": 260.0,
	"fps_cap": 60, # 30 / 60 / 120 / 0=Unlimited
	"weather_mode": 0, # 0=Auto, 1=Clear, 2=SteppeDust, 3=Rain, 4=Sunset, 5=Night
	"fog_enabled": true,
	"bloom_enabled": true,
	"hd_textures_enabled": true,
	"sound_volume": 0.8,
	"music_volume": 0.65,
	"sfx_volume": 0.85,
	"ambient_volume": 0.70,
	"engine_volume": 0.75,
	"camera_sens": 1.0,
	"fov": 66.0,
	"invert_y": false,
	"auto_center_cam": true,
	"control_scheme": 0, # 0=Buttons, 1=Joystick, 2=Tilt
	"steering_assist": true,
	"traffic_enabled": true,
	"traffic_density": 1.0,
	"sergek_density": 1.0,
	"cycle_speed_mult": 1.0,
	"language": "ru", # "ru" | "kk" | "en"
	"speed_units": "kmh", # "kmh" | "mph"
	"show_minimap": true,
	"show_fps": false,
	"show_speedometer": true,
	"hud_opacity": 0.92,
	"hud_offsets": {}, # control_id -> {"x": float, "y": float}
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
var move_joy: Vector2 = Vector2.ZERO

# Shared camera orbit state (starts at PI so player looks at Baiterek!)
var cam_orbit_delta: Vector2 = Vector2.ZERO
var cam_yaw_offset: float = PI
var cam_pitch: float = 0.24
var cam_user_timer: float = 0.0

var building_colliders: Array[Dictionary] = []

var food_catalog: Array[Dictionary] = [
	{"id": "baursak", "name": "Бауырсақ (порция)", "price": 600, "hp": 25.0, "stam": 25.0, "nitro": 0.0, "rarity": "green", "desc": "Свежие горячие бауырсаки. +25% здоровья и бодрости."},
	{"id": "samsa", "name": "Самса с мясом", "price": 900, "hp": 40.0, "stam": 35.0, "nitro": 0.0, "rarity": "green", "desc": "Хрустящая самса из тандыра. +40% здоровья и +35% стамины."},
	{"id": "tea_kymyz", "name": "Шай / Қымыз", "price": 700, "hp": 25.0, "stam": 70.0, "nitro": 0.0, "rarity": "cyan", "desc": "Освежающий қымыз или горячий чай. +25% здоровья, +70% стамины."},
	{"id": "doner", "name": "Донер классический", "price": 1500, "hp": 55.0, "stam": 45.0, "nitro": 0.0, "rarity": "green", "desc": "Сочный донер с мясом. +55% здоровья и +45% стамины."},
	{"id": "beshbarmak", "name": "Бешбармақ", "price": 2800, "hp": 100.0, "stam": 65.0, "nitro": 0.0, "rarity": "gold", "desc": "Национальное блюдо! Восстанавливает 100% здоровья и 65% сил."},
	{"id": "energy", "name": "Gorilla Energy", "price": 1100, "hp": 0.0, "stam": 100.0, "nitro": 100.0, "rarity": "cyan", "desc": "Восстанавливает 100% стамины и нитро."},
]

var pois: Array[Dictionary] = [
	{"id": "baiterek", "name": "Байтерек", "short": "Байтерек", "cat": "landmark", "pos": Vector3(0, 0, 0), "spawn": Vector3(0, 0, 28), "radius": 28.0, "color": Color(0.98, 0.78, 0.16), "enterable": false, "desc": "Символ столицы с золотой сферой и фонтанами. Сделай фото для соцсетей и получи бонус ₸."},
	{"id": "duken", "name": "Магазин «Дүкен 24/7»", "short": "Дүкен (Еда)", "cat": "shop", "pos": Vector3(-30, 0, 30), "spawn": Vector3(-16, 0, 30), "radius": 17.0, "color": Color(0.32, 0.94, 0.46), "enterable": true, "desc": "Продуктовый магазин: свежие бауырсаки, самса, бешбармақ, донеры и напитки."},
	{"id": "autosalon", "name": "Автосалон KZ Motors", "short": "Автосалон", "cat": "shop", "pos": Vector3(30, 0, 82), "spawn": Vector3(30, 0, 64), "radius": 26.0, "color": Color(0.22, 0.88, 0.98), "enterable": false, "desc": "Покупка первого авто (Приора, Camry 70, G-Class, GT Coupe) или аренда каршеринга."},
	{"id": "khanshatyr", "name": "Хан Шатыр", "short": "Хан Шатыр", "cat": "landmark", "pos": Vector3(0, 0, -156), "spawn": Vector3(0, 0, -120), "radius": 34.0, "color": Color(0.28, 0.74, 1.0), "enterable": false, "desc": "Знаменитый прозрачный шатёр! Фото-точка и отдых на площади."},
	{"id": "pcclub", "name": "ПК-клуб CYBER KZ", "short": "ПК-клуб", "cat": "club", "pos": Vector3(-90, 0, -30), "spawn": Vector3(-60, 0, -30), "radius": 24.0, "color": Color(0.08, 0.92, 0.96), "enterable": true, "desc": "Неоновый киберклуб 24/7. Внутри Арман и Данияр: турниры CS2, задания и антирадар."},
	{"id": "trc", "name": "ТРЦ MEGA PARK", "short": "ТРЦ MEGA", "cat": "shop", "pos": Vector3(90, 0, -30), "spawn": Vector3(60, 0, -30), "radius": 26.0, "color": Color(0.68, 0.56, 1.0), "enterable": true, "desc": "Торговый центр: тюнинг двигателя, перекраска, неон, ремкомплекты и квесты механика."},
	{"id": "vipclub", "name": "VIP-клуб ALMATY NIGHT", "short": "VIP-клуб", "cat": "club", "pos": Vector3(-90, 0, 90), "spawn": Vector3(-60, 0, 90), "radius": 25.0, "color": Color(0.98, 0.36, 0.72), "enterable": true, "desc": "Ночной лаунж. Внутри Тимур: VIP-контракты и снятие штрафов по связям."},
	{"id": "cson", "name": "ЦОН (Госуслуги)", "short": "ЦОН", "cat": "service", "pos": Vector3(30, 0, 30), "spawn": Vector3(22, 0, 12), "radius": 18.0, "color": Color(0.28, 0.92, 0.54), "enterable": true, "desc": "Госуслуги: оплачивай штрафы Сергек со скидкой 50% и бери городские поручения."},
	{"id": "arena", "name": "Опасная Арена ДАЛА", "short": "Арена ДАЛА", "cat": "arena", "pos": Vector3(165, 0, 145), "spawn": Vector3(125, 0, 120), "radius": 44.0, "color": Color(1.0, 0.54, 0.18), "enterable": false, "desc": "Подпольная арена с огненными ловушками. Собери 8 сфер за 60 сек и забери 150 000 ₸!"},
]

var missions: Array[Dictionary] = [
	{"title": "ГЛАВА 1", "desc": "Сделай фото у Байтерека (+10 000 ₸)", "poi": "baiterek"},
	{"title": "ГЛАВА 2", "desc": "Купи или арендуй авто в Автосалоне", "poi": "autosalon"},
	{"title": "ГЛАВА 3", "desc": "Зайди в ПК-клуб CYBER KZ к Арману", "poi": "pcclub"},
	{"title": "ГЛАВА 4", "desc": "Зайди в ТРЦ MEGA PARK к механику", "poi": "trc"},
	{"title": "ГЛАВА 5", "desc": "Зайди в VIP-клуб ALMATY NIGHT к Тимуру", "poi": "vipclub"},
	{"title": "ФИНАЛ", "desc": "Победи на Опасной Арене ДАЛА!", "poi": "arena"},
	{"title": "СВОБОДНАЯ ИГРА", "desc": "Весь город твой! Выполняй квесты разных НПС и гоняй.", "poi": "arena"},
]

func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var salt: int = int(rng.randi())
	_ac_salt = salt if salt != 0 else 0x5A3C9E21
	_sync_shadow()
	_init_defaults()
	_load_kz_missions()
	load_settings()

func _load_kz_missions() -> void:
	kz_missions.clear()
	var path: String = "res://data/missions_kz.json"
	if FileAccess.file_exists(path):
		var f: FileAccess = FileAccess.open(path, FileAccess.READ)
		if f != null:
			var parsed = JSON.parse_string(f.get_as_text())
			if typeof(parsed) == TYPE_DICTIONARY and parsed.has("missions"):
				for m in parsed["missions"]:
					if typeof(m) == TYPE_DICTIONARY:
						kz_missions.append(m)
	if kz_missions.is_empty():
		for i in range(missions.size()):
			var sm: Dictionary = missions[i]
			kz_missions.append({
				"id": "kz_%02d" % (i + 1),
				"chapter": i + 1,
				"title_ru": str(sm["title"]),
				"title_kk": str(sm["title"]),
				"title_en": str(sm["title"]),
				"region_ru": "г. Астана",
				"category": "story",
				"difficulty": 1,
				"reward_kzt": 15000 + i * 5000,
				"distance_km": 2.5,
				"poi": str(sm["poi"]),
				"desc_ru": str(sm["desc"]),
			})
	if active_mission_id == "" and kz_missions.size() > 0:
		active_mission_id = str(kz_missions[0]["id"])
	kz_missions_changed.emit()

func get_kz_mission_by_id(mid: String) -> Dictionary:
	for m in kz_missions:
		if str(m.get("id", "")) == mid:
			return m
	return kz_missions[0] if not kz_missions.is_empty() else {}

func start_kz_mission(mid: String) -> void:
	var m: Dictionary = get_kz_mission_by_id(mid)
	if m.is_empty():
		return
	active_mission_id = mid
	var target_poi: String = str(m.get("poi", "baiterek"))
	set_gps(target_poi)
	add_sms("МИССИЯ • " + str(m.get("region_ru", "KZ")), "%s — награда %s ₸. %s" % [str(m.get("title_ru", "")), fmt_kzt(int(m.get("reward_kzt", 0))), str(m.get("desc_ru", ""))])
	toast_requested.emit("Миссия активна: %s" % str(m.get("title_ru", "")), Color(1.0, 0.84, 0.24))
	kz_missions_changed.emit()

func complete_kz_mission(mid: String, require_proximity: bool = true) -> bool:
	if mid in completed_missions:
		toast_requested.emit("Миссия уже выполнена!", Color(0.65, 0.85, 1.0))
		return false
	var m: Dictionary = get_kz_mission_by_id(mid)
	if m.is_empty():
		return false
	if require_proximity:
		var target_poi: Dictionary = get_poi_by_id(str(m.get("poi", "baiterek")))
		var dist: float = get_active_position().distance_to(target_poi["pos"])
		var max_r: float = float(target_poi.get("radius", 24.0)) + 16.0
		if dist > max_r:
			toast_requested.emit("Доедь до цели на карте (осталось %d м)!" % int(dist), Color(1.0, 0.72, 0.24))
			return false
	completed_missions.append(mid)
	var reward: int = int(m.get("reward_kzt", 15000))
	add_money(reward)
	sfx_requested.emit("powerup")
	toast_requested.emit("Миссия «%s» выполнена! +%s ₸" % [str(m.get("title_ru", "")), fmt_kzt(reward)], Color(0.32, 0.96, 0.58))
	add_sms("НАГРАДА KZ", "Вы завершили миссию «%s» (%s). Зачислено %s ₸." % [str(m.get("title_ru", "")), str(m.get("region_ru", "")), fmt_kzt(reward)])
	# Select next unfinished mission automatically
	for nm in kz_missions:
		if not (str(nm["id"]) in completed_missions):
			active_mission_id = str(nm["id"])
			gps_has_custom = false
			gps_target_id = str(nm.get("poi", "baiterek"))
			gps_changed.emit(gps_target_id, Vector3.ZERO, false)
			break
	kz_missions_changed.emit()
	save_game(current_save_slot, true)
	return true

func get_hd_pack_status() -> Dictionary:
	var hd_dir: bool = DirAccess.dir_exists_absolute("res://assets/hd") or DirAccess.dir_exists_absolute("user://hd_assets")
	var manifest_ok: bool = FileAccess.file_exists("res://data/asset_manifest.json")
	var total_mb: float = 0.0
	var count: int = 0
	if manifest_ok:
		var f: FileAccess = FileAccess.open("res://data/asset_manifest.json", FileAccess.READ)
		if f != null:
			var parsed = JSON.parse_string(f.get_as_text())
			if typeof(parsed) == TYPE_DICTIONARY:
				total_mb = float(parsed.get("total_hd_bytes", 0)) / (1024.0 * 1024.0)
				count = int(parsed.get("total_files", 0))
	return {"installed": hd_dir, "manifest_ok": manifest_ok, "total_mb": total_mb, "file_count": count}

func _sync_shadow() -> void:
	_shadow_money = money_kzt ^ _ac_salt

func grant_teleport_grace(seconds: float = 2.0) -> void:
	teleport_grace = maxf(teleport_grace, seconds)

func verify_money_integrity() -> bool:
	if (_shadow_money ^ _ac_salt) != money_kzt:
		anticheat_strikes += 1
		money_kzt = _shadow_money ^ _ac_salt
		money_changed.emit(money_kzt)
		anticheat_triggered.emit("money_tamper")
		toast_requested.emit("Античит: обнаружено изменение баланса!", Color(1.0, 0.25, 0.30))
		return false
	return true

func _init_defaults() -> void:
	inventory = [
		{"id": "phone", "name": "Смартфон KZ", "cat": "doc", "desc": "Навигатор 2ГИС, Сергек, Чит-коды, SMS, Kaspi", "qty": 1, "usable": false, "rarity": "gold"},
		{"id": "kaspi_card", "name": "Карта Kaspi Gold", "cat": "doc", "desc": "Основной счёт в тенге для покупок и оплаты штрафов", "qty": 1, "usable": false, "rarity": "red"},
		{"id": "energy", "name": "Gorilla Energy", "cat": "consumable", "desc": "Восстанавливает 100% стамины и нитро", "qty": 1, "usable": true, "rarity": "cyan"},
		{"id": "baursak", "name": "Бауырсақ (порция)", "cat": "consumable", "desc": "Свежие бауырсаки. +25% здоровья и бодрости.", "qty": 1, "usable": true, "rarity": "green"},
		{"id": "bus_pass", "name": "Проездной ONAY", "cat": "doc", "desc": "Помогает добраться по городу, пока нет своей машины", "qty": 1, "usable": false, "rarity": "blue"},
	]
	sms_messages = [
		{"from": "Арман (CYBER KZ)", "text": "Брат, салам! Ты в центре у Байтерека. Машины пока нет — сделай фото на площади для бонуса 10 000 ₸, загляни в магазин Дүкен за едой и в Автосалон за тачкой!", "time": "07:28"},
		{"from": "KZ Motors", "text": "Акция для новичков! ВАЗ 2170 Приора всего 15 000 ₸, или аренда каршеринга через телефон от 4 000 ₸.", "time": "07:30"},
		{"from": "Служба Сергек", "text": "Соблюдайте скоростной режим! Оплата штрафов в первые дни со скидкой 50% в приложении или ЦОН.", "time": "07:32"},
	]
	unread_sms = 1

func _process(delta: float) -> void:
	if game_started and not paused:
		var mult: float = float(settings.get("cycle_speed_mult", 1.0))
		day_progress = fmod(day_progress + cycle_speed * mult * delta, 1.0)
	if cam_user_timer > 0.0:
		cam_user_timer = max(0.0, cam_user_timer - delta)
	if teleport_grace > 0.0:
		teleport_grace = maxf(0.0, teleport_grace - delta)

func get_active_position() -> Vector3:
	return car_position if in_vehicle else player_position

func get_active_yaw() -> float:
	return car_yaw if in_vehicle else player_yaw

func get_active_car_spec() -> Dictionary:
	for spec in car_catalog:
		if str(spec["id"]) == car_model_id:
			return spec
	return car_catalog[0]

func has_any_car() -> bool:
	return owns_car or is_rental_car or car_spawned

func get_gps_target_pos() -> Vector3:
	if gps_has_custom:
		return gps_custom_pos
	var p: Dictionary = get_poi_by_id(gps_target_id)
	return p["pos"]

func get_gps_target_name() -> String:
	if gps_has_custom:
		return "Метка"
	var p: Dictionary = get_poi_by_id(gps_target_id)
	return str(p["short"])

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

func is_night_time() -> bool:
	var sun_elev: float = sin((day_progress - 0.25) * TAU)
	return sun_elev < 0.08

func get_time_period_label() -> String:
	if day_progress < 0.20 or day_progress >= 0.86:
		return "Ночь"
	elif day_progress < 0.30:
		return "Рассвет"
	elif day_progress < 0.68:
		return "День"
	else:
		return "Закат"

func add_money(amount: int) -> void:
	money_kzt += amount
	_sync_shadow()
	money_changed.emit(money_kzt)
	if amount > 0:
		sfx_requested.emit("cash")

func spend_money(amount: int) -> bool:
	if money_kzt < amount:
		toast_requested.emit("Недостаточно средств! Нужно %s ₸" % fmt_kzt(amount), Color(1.0, 0.36, 0.40))
		sfx_requested.emit("error")
		return false
	money_kzt -= amount
	_sync_shadow()
	money_changed.emit(money_kzt)
	sfx_requested.emit("cash")
	return true

func add_fine(amount: int, recorded_kmh: float, limit_kmh: float) -> void:
	if god_mode:
		toast_requested.emit("СЕРГЕК: защита активна (GODMODE)", Color(0.35, 0.94, 0.60))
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
	sfx_requested.emit("camera")
	_update_wanted_stars()
	add_sms("Служба Сергек", "Штраф за превышение: %d км/ч при лимите %d км/ч. Сумма: %s ₸." % [int(recorded_kmh), int(limit_kmh), fmt_kzt(amount)])
	toast_requested.emit("СЕРГЕК! %d/%d км/ч  +%s ₸" % [int(recorded_kmh), int(limit_kmh), fmt_kzt(amount)], Color(1.0, 0.34, 0.40))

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
		toast_requested.emit("Штрафов нет — ты чист!", Color(0.35, 0.94, 0.58))
		return
	var cost: int = int(fines_kzt * 0.5)
	if spend_money(cost):
		fines_kzt = 0
		fine_history.clear()
		fines_changed.emit(0)
		_update_wanted_stars()
		toast_requested.emit("Все штрафы закрыты за %s ₸!" % fmt_kzt(cost), Color(0.35, 0.94, 0.58))

func reduce_fines(amount: int) -> void:
	fines_kzt = max(0, fines_kzt - amount)
	if fines_kzt == 0:
		fine_history.clear()
	fines_changed.emit(fines_kzt)
	_update_wanted_stars()

func buy_car(model_id: String) -> bool:
	var spec: Dictionary = {}
	for s in car_catalog:
		if str(s["id"]) == model_id:
			spec = s
			break
	if spec.is_empty():
		return false
	var price: int = int(spec["price"])
	if not spend_money(price):
		return false
	owns_car = true
	is_rental_car = false
	car_spawned = true
	car_model_id = model_id
	car_color_idx = int(spec["default_color"])
	car_health = 100.0
	nitro = 100.0
	add_item("car_key", "Ключи: " + str(spec["name"]), "Вызов твоего авто к ближайшей дороге", 1, true, "vehicle", "gold")
	var spawn_p: Vector3 = Vector3(24.0, 0.0, 74.0)
	if player_position.distance_to(Vector3(30.0, 0.0, 82.0)) < 40.0:
		spawn_p = Vector3(18.0, 0.0, 68.0)
	else:
		spawn_p = player_position + Vector3(sin(player_yaw + 1.0) * 6.0, 0.0, cos(player_yaw + 1.0) * 6.0)
	car_position = spawn_p
	car_summon_requested.emit(spawn_p)
	car_ownership_changed.emit(true, model_id)
	car_appearance_changed.emit()
	toast_requested.emit("Поздравляем! Куплена %s" % str(spec["name"]), Color(0.32, 0.96, 0.62))
	if mission_index == 1:
		advance_mission()
	return true

func rent_car() -> bool:
	if owns_car:
		summon_car_near_player()
		return true
	var fee: int = 4000
	if not spend_money(fee):
		return false
	is_rental_car = true
	car_spawned = true
	car_model_id = "lada"
	car_color_idx = 4
	car_health = 100.0
	nitro = 100.0
	add_item("rental_key", "Каршеринг KZ", "Арендованный седан. Можно вызвать рядом.", 1, true, "vehicle", "cyan")
	summon_car_near_player()
	car_ownership_changed.emit(true, car_model_id)
	car_appearance_changed.emit()
	toast_requested.emit("Каршеринг подан рядом! (-4 000 ₸)", Color(0.24, 0.88, 1.0))
	if mission_index == 1:
		advance_mission()
	return true

func summon_car_near_player() -> void:
	var target: Vector3 = get_active_position() + Vector3(sin(cam_yaw_offset + 0.9) * 6.5, 0.0, cos(cam_yaw_offset + 0.9) * 6.5)
	car_spawned = true
	car_summon_requested.emit(target)
	toast_requested.emit("Авто подано рядом!", Color(0.98, 0.82, 0.24))

func advance_mission() -> void:
	if mission_index < missions.size() - 1:
		mission_index += 1
		gps_has_custom = false
		gps_target_id = str(missions[mission_index]["poi"])
		gps_changed.emit(gps_target_id, Vector3.ZERO, false)
		mission_changed.emit(mission_index)
		add_sms("СЮЖЕТ", str(missions[mission_index]["desc"]))
		toast_requested.emit("Новая цель: " + str(missions[mission_index]["desc"]), Color(1.0, 0.82, 0.24))
		save_game(current_save_slot, true)

func set_gps(poi_id: String) -> void:
	gps_has_custom = false
	gps_target_id = poi_id
	gps_changed.emit(poi_id, Vector3.ZERO, false)
	var p: Dictionary = get_poi_by_id(poi_id)
	sfx_requested.emit("click")
	toast_requested.emit("GPS маршрут: " + str(p["name"]), p["color"])

func set_custom_gps(world_pos: Vector3) -> void:
	gps_has_custom = true
	gps_custom_pos = Vector3(clamp(world_pos.x, -210.0, 210.0), 0.0, clamp(world_pos.z, -210.0, 210.0))
	gps_changed.emit("", gps_custom_pos, true)
	sfx_requested.emit("click")
	toast_requested.emit("Метка поставлена на карте!", Color(1.0, 0.82, 0.24))

func clear_unread_sms() -> void:
	unread_sms = 0
	messages_changed.emit()

func add_sms(sender: String, txt: String) -> void:
	sms_messages.push_front({"from": sender, "text": txt, "time": get_game_clock_str()})
	if sms_messages.size() > 24:
		sms_messages.pop_back()
	unread_sms += 1
	sfx_requested.emit("sms")
	messages_changed.emit()

func add_item(item_id: String, name_str: String, desc_str: String, qty: int = 1, usable: bool = true, cat: String = "consumable", rarity: String = "blue") -> void:
	for it in inventory:
		if str(it["id"]) == item_id:
			it["qty"] = int(it["qty"]) + qty
			it["name"] = name_str
			it["desc"] = desc_str
			inventory_changed.emit()
			return
	inventory.append({
		"id": item_id,
		"name": name_str,
		"desc": desc_str,
		"qty": qty,
		"usable": usable,
		"cat": cat,
		"rarity": rarity
	})
	inventory_changed.emit()

func buy_food(food_id: String) -> bool:
	for f in food_catalog:
		if str(f["id"]) == food_id:
			var price: int = int(f["price"])
			if not spend_money(price):
				return false
			add_item(food_id, str(f["name"]), str(f["desc"]), 1, true, "consumable", str(f["rarity"]))
			toast_requested.emit("Куплено: %s (-%s ₸)" % [str(f["name"]), fmt_kzt(price)], Color(0.32, 0.96, 0.56))
			return true
	return false

func use_item(item_id: String) -> void:
	for f in food_catalog:
		if str(f["id"]) == item_id:
			for it in inventory:
				if str(it["id"]) == item_id and int(it["qty"]) > 0:
					it["qty"] = int(it["qty"]) - 1
					player_health = min(100.0, player_health + float(f["hp"]))
					player_stamina = min(100.0, player_stamina + float(f["stam"]))
					if float(f["nitro"]) > 0.0:
						nitro = min(100.0, nitro + float(f["nitro"]))
					sfx_requested.emit("powerup")
					toast_requested.emit("%s использован!" % str(f["name"]), Color(0.32, 0.96, 0.56))
					inventory_changed.emit()
					stats_changed.emit()
					return
	if item_id == "repair":
		if not has_any_car():
			toast_requested.emit("Сначала купи или арендуй машину!", Color(1.0, 0.65, 0.25))
			return
		for it in inventory:
			if str(it["id"]) == "repair" and int(it["qty"]) > 0:
				it["qty"] = int(it["qty"]) - 1
				car_health = 100.0
				sfx_requested.emit("powerup")
				toast_requested.emit("Кузов восстановлен на 100%!", Color(0.35, 0.94, 0.58))
				inventory_changed.emit()
				stats_changed.emit()
				return
	elif item_id == "car_key" or item_id == "rental_key":
		summon_car_near_player()

var interior_spawns: Dictionary = {
	"duken": {"pos": Vector3(600.0, 0.0, 6.5), "bounds": Rect2(591.0, -8.5, 18.0, 17.0)},
	"pcclub": {"pos": Vector3(660.0, 0.0, 7.5), "bounds": Rect2(649.0, -9.5, 22.0, 19.0)},
	"trc": {"pos": Vector3(720.0, 0.0, 9.5), "bounds": Rect2(706.0, -11.5, 28.0, 23.0)},
	"vipclub": {"pos": Vector3(780.0, 0.0, 8.0), "bounds": Rect2(768.0, -10.0, 24.0, 20.0)},
	"cson": {"pos": Vector3(840.0, 0.0, 6.5), "bounds": Rect2(830.0, -8.5, 20.0, 17.0)},
}

# Multi-NPC quest state: quest_id -> "available" | "active" | "done"
var npc_quests: Dictionary = {
	"q_duken_delivery": "available",
	"q_cyber_tourney": "available",
	"q_trc_tune": "available",
	"q_vip_night": "available",
	"q_cson_civic": "available",
	"q_baiterek_photo": "available",
}

func enter_building(building_id: String) -> bool:
	if not interior_spawns.has(building_id):
		return false
	if in_vehicle:
		in_vehicle = false
		mode_changed.emit(false)
	exterior_return_pos = player_position
	inside_building_id = building_id
	var cfg: Dictionary = interior_spawns[building_id]
	interior_bounds = cfg["bounds"]
	player_position = cfg["pos"]
	player_yaw = PI
	cam_yaw_offset = PI
	cam_pitch = 0.22
	grant_teleport_grace(1.5)
	interior_changed.emit(building_id)
	sfx_requested.emit("click")
	var p: Dictionary = get_poi_by_id(building_id)
	toast_requested.emit("Вы вошли: %s" % str(p["name"]), Color(0.38, 0.90, 1.0))
	return true

func exit_building() -> void:
	if inside_building_id == "":
		return
	inside_building_id = ""
	player_position = exterior_return_pos
	cam_yaw_offset = player_yaw
	grant_teleport_grace(1.5)
	interior_changed.emit("")
	sfx_requested.emit("click")
	toast_requested.emit("Вы вышли на улицу", Color(0.84, 0.92, 1.0))

func take_landmark_photo(poi_id: String, reward: int = 10000) -> void:
	if poi_id in photos_taken:
		toast_requested.emit("Крутой кадр! (Бонус за это место уже получен)", Color(0.65, 0.85, 1.0))
		flash_requested.emit()
		sfx_requested.emit("camera")
		return
	photos_taken.append(poi_id)
	flash_requested.emit()
	sfx_requested.emit("camera")
	add_money(reward)
	toast_requested.emit("Фото сохранено! +%s ₸" % fmt_kzt(reward), Color(1.0, 0.84, 0.22))
	if poi_id == "baiterek" and mission_index == 0:
		advance_mission()

func apply_cheat(raw_code: String) -> String:
	var code: String = raw_code.strip_edges().to_upper()
	match code:
		"TENGE":
			add_money(100000)
			return "Чит активен: +100 000 ₸!"
		"CLEAR":
			fines_kzt = 0
			fine_history.clear()
			fines_changed.emit(0)
			_update_wanted_stars()
			sfx_requested.emit("powerup")
			return "Чит активен: все штрафы и розыск сняты!"
		"TURBO":
			engine_level = 5
			has_neon = true
			nitro = 100.0
			car_appearance_changed.emit()
			sfx_requested.emit("powerup")
			return "Чит активен: МАКС турбо + неон + нитро!"
		"SPORTCAR":
			owns_car = true
			car_spawned = true
			car_model_id = "sport"
			car_color_idx = 0
			has_neon = true
			add_item("car_key", "Ключи: KZ GT Coupe", "Вызов твоего спорткара", 1, true, "vehicle", "gold")
			summon_car_near_player()
			car_ownership_changed.emit(true, "sport")
			car_appearance_changed.emit()
			sfx_requested.emit("powerup")
			return "Чит активен: спорткар KZ GT Coupe подан!"
		"GCLASS":
			owns_car = true
			car_spawned = true
			car_model_id = "gclass"
			car_color_idx = 5
			add_item("car_key", "Ключи: G-Class 63 AMG", "Вызов твоего внедорожника", 1, true, "vehicle", "gold")
			summon_car_near_player()
			car_ownership_changed.emit(true, "gclass")
			car_appearance_changed.emit()
			sfx_requested.emit("powerup")
			return "Чит активен: G-Class 63 AMG подан!"
		"REPAIR":
			car_health = 100.0
			player_health = 100.0
			player_stamina = 100.0
			nitro = 100.0
			sfx_requested.emit("powerup")
			return "Чит активен: полное восстановление!"
		"GODMODE":
			god_mode = not god_mode
			sfx_requested.emit("powerup")
			return "GODMODE: " + ("ВКЛ (без штрафов и урона)" if god_mode else "ВЫКЛ")
		"SUPERJUMP":
			super_jump = not super_jump
			sfx_requested.emit("powerup")
			return "Супер-прыжок: " + ("ВКЛ" if super_jump else "ВЫКЛ")
		"POLICE":
			fines_kzt = max(fines_kzt, 85000)
			fines_changed.emit(fines_kzt)
			_update_wanted_stars()
			return "Чит активен: погоня полиции включена!"
		"ARENA":
			grant_teleport_grace(2.0)
			if has_any_car():
				car_summon_requested.emit(Vector3(128, 0, 120))
			player_position = Vector3(124, 0, 120)
			set_gps("arena")
			return "Чит активен: перенос к Арене ДАЛА!"
		_:
			sfx_requested.emit("error")
			return "Неверный код. Доступны: TENGE, CLEAR, TURBO, SPORTCAR, GCLASS, REPAIR, GODMODE, SUPERJUMP, POLICE, ARENA"

func get_current_car_color() -> Color:
	return car_colors[car_color_idx % car_colors.size()]

func get_current_neon_color() -> Color:
	return neon_colors[neon_color_idx % neon_colors.size()]

func get_poi_by_id(id: String) -> Dictionary:
	for p in pois:
		if str(p["id"]) == id:
			return p
	return pois[0]

func start_new_game(slot: int = 0) -> void:
	current_save_slot = slot
	money_kzt = 12000
	_sync_shadow()
	grant_teleport_grace(2.5)
	fines_kzt = 0
	fine_history.clear()
	wanted_stars = 0
	police_active = false
	god_mode = false
	super_jump = false
	photos_taken.clear()
	total_drift_earned = 0
	arena_wins = 0
	player_health = 100.0
	player_stamina = 100.0

	# NO free car at game start!
	in_vehicle = false
	owns_car = false
	is_rental_car = false
	car_spawned = false
	car_model_id = "lada"
	car_position = Vector3(38.0, 0.0, 74.0)
	car_yaw = -PI * 0.5
	car_health = 100.0
	car_speed_kmh = 0.0

	# Start on foot looking directly at Baiterek
	player_position = Vector3(0.0, 0.0, 44.0)
	player_yaw = PI
	cam_yaw_offset = PI
	cam_pitch = 0.24
	cam_user_timer = 0.0

	nitro = 100.0
	engine_level = 1
	has_radar = false
	has_neon = false
	car_color_idx = 4
	neon_color_idx = 0
	day_progress = 0.31
	mission_index = 0
	active_mission_id = "kz_01"
	completed_missions.clear()
	for qk in npc_quests.keys():
		npc_quests[qk] = "available"
	gps_target_id = "baiterek"
	gps_has_custom = false
	arena_active = false
	control_hint_shown = false
	_init_defaults()

	game_started = true
	paused = false
	game_started_changed.emit(true)
	mode_changed.emit(false)
	car_ownership_changed.emit(false, car_model_id)
	money_changed.emit(money_kzt)
	fines_changed.emit(fines_kzt)
	wanted_changed.emit(0)
	mission_changed.emit(0)
	inventory_changed.emit()
	messages_changed.emit()
	gps_changed.emit(gps_target_id, Vector3.ZERO, false)
	save_game(slot, true)

func get_save_path(slot: int) -> String:
	return "user://save_slot_%d.json" % slot

func has_save(slot: int) -> bool:
	return FileAccess.file_exists(get_save_path(slot))

func delete_save(slot: int) -> void:
	if has_save(slot):
		DirAccess.remove_absolute(get_save_path(slot))

func get_save_summary(slot: int) -> String:
	if not has_save(slot):
		return "Пустой слот"
	var f: FileAccess = FileAccess.open(get_save_path(slot), FileAccess.READ)
	if f == null:
		return "Ошибка чтения"
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return "Повреждено"
	var m_idx: int = int(parsed.get("mission_index", 0))
	var money: int = int(parsed.get("money_kzt", 0))
	var car_lbl: String = "Есть авто" if bool(parsed.get("owns_car", false)) else ("Каршеринг" if bool(parsed.get("is_rental_car", false)) else "Пешком")
	return "Глава %d  •  %s ₸  •  %s  •  %s" % [m_idx + 1, fmt_kzt(money), car_lbl, str(parsed.get("saved_at", ""))]

func _compute_save_sig(d: Dictionary) -> String:
	var payload: String = "%d|%d|%d|%s|%d|%d|%s" % [
		int(d.get("money_kzt", 0)),
		int(d.get("fines_kzt", 0)),
		int(d.get("mission_index", 0)),
		str(d.get("car_model_id", "")),
		int(d.get("engine_level", 1)),
		int(d.get("arena_wins", 0)),
		_AC_SECRET
	]
	return payload.sha256_text()

func save_game(slot: int, silent: bool = false) -> void:
	current_save_slot = slot
	verify_money_integrity()
	var dt: Dictionary = Time.get_datetime_dict_from_system()
	var data: Dictionary = {
		"saved_at": "%02d.%02d %02d:%02d" % [int(dt["day"]), int(dt["month"]), int(dt["hour"]), int(dt["minute"])],
		"money_kzt": _shadow_money ^ _ac_salt,
		"fines_kzt": fines_kzt,
		"mission_index": mission_index,
		"gps_target_id": gps_target_id,
		"owns_car": owns_car,
		"is_rental_car": is_rental_car,
		"car_spawned": car_spawned,
		"car_model_id": car_model_id,
		"engine_level": engine_level,
		"has_radar": has_radar,
		"has_neon": has_neon,
		"car_color_idx": car_color_idx,
		"neon_color_idx": neon_color_idx,
		"nitro": nitro,
		"car_health": car_health,
		"player_health": player_health,
		"photos_taken": photos_taken,
		"arena_wins": arena_wins,
		"total_drift_earned": total_drift_earned,
		"day_progress": day_progress,
		"in_vehicle": in_vehicle,
		"px": player_position.x, "pz": player_position.z, "pyaw": player_yaw,
		"cx": car_position.x, "cz": car_position.z, "cyaw": car_yaw,
		"inventory": inventory,
		"npc_quests": npc_quests,
	}
	data["_sig"] = _compute_save_sig(data)
	var f: FileAccess = FileAccess.open(get_save_path(slot), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data))
		if not silent:
			sfx_requested.emit("click")
			toast_requested.emit("Сохранено в слот %d!" % (slot + 1), Color(0.32, 0.96, 0.58))

func load_game(slot: int) -> bool:
	if not has_save(slot):
		return false
	var f: FileAccess = FileAccess.open(get_save_path(slot), FileAccess.READ)
	if f == null:
		return false
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY:
		return false
	if d.has("_sig") and str(d["_sig"]) != _compute_save_sig(d):
		anticheat_strikes += 1
		anticheat_triggered.emit("save_tamper")
		toast_requested.emit("Античит: сохранение повреждено или изменено!", Color(1.0, 0.25, 0.30))
		return false
	current_save_slot = slot
	money_kzt = int(d.get("money_kzt", 12000))
	_sync_shadow()
	grant_teleport_grace(2.5)
	fines_kzt = int(d.get("fines_kzt", 0))
	mission_index = int(d.get("mission_index", 0))
	gps_target_id = str(d.get("gps_target_id", "baiterek"))
	gps_has_custom = false
	owns_car = bool(d.get("owns_car", false))
	is_rental_car = bool(d.get("is_rental_car", false))
	car_spawned = bool(d.get("car_spawned", owns_car or is_rental_car))
	car_model_id = str(d.get("car_model_id", "lada"))
	engine_level = int(d.get("engine_level", 1))
	has_radar = bool(d.get("has_radar", false))
	has_neon = bool(d.get("has_neon", false))
	car_color_idx = int(d.get("car_color_idx", 4))
	neon_color_idx = int(d.get("neon_color_idx", 0))
	nitro = float(d.get("nitro", 100.0))
	car_health = float(d.get("car_health", 100.0))
	player_health = float(d.get("player_health", 100.0))
	arena_wins = int(d.get("arena_wins", 0))
	total_drift_earned = int(d.get("total_drift_earned", 0))
	photos_taken.clear()
	if d.has("photos_taken") and typeof(d["photos_taken"]) == TYPE_ARRAY:
		for ph in d["photos_taken"]:
			photos_taken.append(str(ph))
	day_progress = float(d.get("day_progress", 0.31))
	in_vehicle = bool(d.get("in_vehicle", false)) and has_any_car()
	player_position = Vector3(float(d.get("px", 0.0)), 0.0, float(d.get("pz", 44.0)))
	player_yaw = float(d.get("pyaw", PI))
	cam_yaw_offset = player_yaw if not in_vehicle else float(d.get("cyaw", PI))
	cam_pitch = 0.24
	car_position = Vector3(float(d.get("cx", 38.0)), 0.0, float(d.get("cz", 74.0)))
	car_yaw = float(d.get("cyaw", -PI * 0.5))
	if d.has("inventory") and typeof(d["inventory"]) == TYPE_ARRAY:
		inventory.clear()
		for item in d["inventory"]:
			if typeof(item) == TYPE_DICTIONARY:
				inventory.append(item)
	active_mission_id = str(d.get("active_mission_id", "kz_01"))
	completed_missions.clear()
	if d.has("completed_missions") and typeof(d["completed_missions"]) == TYPE_ARRAY:
		for mid in d["completed_missions"]:
			completed_missions.append(str(mid))
	if d.has("npc_quests") and typeof(d["npc_quests"]) == TYPE_DICTIONARY:
		for qk in d["npc_quests"].keys():
			npc_quests[str(qk)] = str(d["npc_quests"][qk])
	quests_changed.emit()
	kz_missions_changed.emit()
	_update_wanted_stars()
	game_started = true
	paused = false
	game_started_changed.emit(true)
	mode_changed.emit(in_vehicle)
	car_ownership_changed.emit(has_any_car(), car_model_id)
	car_appearance_changed.emit()
	money_changed.emit(money_kzt)
	fines_changed.emit(fines_kzt)
	mission_changed.emit(mission_index)
	inventory_changed.emit()
	gps_changed.emit(gps_target_id, Vector3.ZERO, false)
	toast_requested.emit("Слот %d загружен!" % (slot + 1), Color(0.32, 0.90, 1.0))
	return true

func save_settings() -> void:
	var f: FileAccess = FileAccess.open("user://settings.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(settings))
	settings_changed.emit()

func load_settings() -> void:
	if not FileAccess.file_exists("user://settings.json"):
		return
	var f: FileAccess = FileAccess.open("user://settings.json", FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) == TYPE_DICTIONARY:
		for k in d.keys():
			settings[k] = d[k]
