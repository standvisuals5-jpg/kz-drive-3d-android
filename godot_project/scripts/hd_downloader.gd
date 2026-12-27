extends Node

# In-game HD Asset Pack downloader & streaming tar.gz extractor for Android/Desktop.
# Downloads kz-hd-assets-v1.0.0.tar.gz directly to disk (user://) and extracts it
# into user://hd_assets/ without needing a PC.

signal status_changed(text: String, progress: float, busy: bool)
signal completed(success: bool, message: String)

const HD_PACK_URL: String = "https://github.com/standvisuals5-jpg/kz-drive-3d-android/releases/download/v0.5.0-hd-assets/kz-hd-assets-v1.0.0.tar.gz"
const ARCHIVE_PATH: String = "user://kz-hd-assets-v1.0.0.tar.gz"
const DEST_DIR: String = "user://hd_assets"

var http: HTTPRequest
var is_downloading: bool = false
var is_extracting: bool = false
var extract_thread: Thread

func _ready() -> void:
	http = HTTPRequest.new()
	http.download_file = ARCHIVE_PATH
	http.use_threads = true
	http.max_redirects = 8
	http.request_completed.connect(_on_request_completed)
	add_child(http)

func start_download() -> void:
	if is_downloading or is_extracting:
		return
	is_downloading = true
	status_changed.emit("Подключение к GitHub Releases...", 0.0, true)
	var err: Error = http.request(HD_PACK_URL, PackedStringArray(["User-Agent: KZ-Drive-3D-Android/0.5"]))
	if err != OK:
		is_downloading = false
		var msg: String = "Ошибка запуска загрузки (код %d)" % err
		status_changed.emit(msg, 0.0, false)
		completed.emit(false, msg)

func cancel_download() -> void:
	if is_downloading:
		http.cancel_request()
		is_downloading = false
		if FileAccess.file_exists(ARCHIVE_PATH):
			DirAccess.remove_absolute(ARCHIVE_PATH)
		status_changed.emit("Загрузка отменена", 0.0, false)

func _process(_delta: float) -> void:
	if is_downloading:
		var got: int = http.get_downloaded_bytes()
		var total: int = http.get_body_size()
		if total > 0:
			var pct: float = clampf(float(got) / float(total) * 100.0, 0.0, 100.0)
			status_changed.emit("Скачивание: %.1f / %.1f МБ" % [got / 1048576.0, total / 1048576.0], pct, true)
		else:
			status_changed.emit("Скачивание: %.1f МБ..." % (got / 1048576.0), 0.0, true)

func _on_request_completed(result: int, response_code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	is_downloading = false
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		var msg: String = "Ошибка загрузки (HTTP %d, res %d)" % [response_code, result]
		status_changed.emit(msg, 0.0, false)
		completed.emit(false, msg)
		return
	is_extracting = true
	status_changed.emit("Распаковка HD-пакета в память игры...", 100.0, true)
	extract_thread = Thread.new()
	extract_thread.start(_extract_tar_gz)

func _extract_tar_gz() -> void:
	var f: FileAccess = FileAccess.open_compressed(ARCHIVE_PATH, FileAccess.READ, FileAccess.COMPRESSION_GZIP)
	if f == null:
		call_deferred("_finish_extract", false, "Не удалось открыть архив tar.gz")
		return
	DirAccess.make_dir_recursive_absolute(DEST_DIR)
	var files_ok: int = 0
	var zero_blocks: int = 0
	while not f.eof_reached():
		var header: PackedByteArray = f.get_buffer(512)
		if header.size() < 512:
			break
		var all_zero: bool = true
		for b in header:
			if b != 0:
				all_zero = false
				break
		if all_zero:
			zero_blocks += 1
			if zero_blocks >= 2:
				break
			continue
		zero_blocks = 0
		var raw_name: String = header.slice(0, 100).get_string_from_ascii().strip_edges().trim_prefix("./")
		var null_pos: int = raw_name.find(char(0))
		if null_pos != -1:
			raw_name = raw_name.substr(0, null_pos)
		var size_str: String = header.slice(124, 136).get_string_from_ascii().strip_edges()
		var sz_null: int = size_str.find(char(0))
		if sz_null != -1:
			size_str = size_str.substr(0, sz_null)
		var file_size: int = _parse_octal(size_str)
		var type_flag: int = header[156]
		var safe_name: String = raw_name.replace("..", "").trim_prefix("/")
		var target_path: String = DEST_DIR.path_join(safe_name)

		if type_flag == 53: # '5' directory
			if safe_name != "":
				DirAccess.make_dir_recursive_absolute(target_path)
		elif (type_flag == 48 or type_flag == 0) and safe_name != "": # '0' or '\0' regular file
			var dir_path: String = target_path.get_base_dir()
			DirAccess.make_dir_recursive_absolute(dir_path)
			var out_f: FileAccess = FileAccess.open(target_path, FileAccess.WRITE)
			var remaining: int = file_size
			while remaining > 0 and not f.eof_reached():
				var take: int = mini(remaining, 65536)
				var chunk: PackedByteArray = f.get_buffer(take)
				if chunk.is_empty():
					break
				if out_f != null:
					out_f.store_buffer(chunk)
				remaining -= chunk.size()
			if out_f != null:
				out_f.close()
				files_ok += 1
			var pad: int = (512 - (file_size % 512)) % 512
			if pad > 0:
				f.get_buffer(pad)
		else:
			var skip: int = file_size + ((512 - (file_size % 512)) % 512)
			while skip > 0 and not f.eof_reached():
				var s_take: int = mini(skip, 65536)
				f.get_buffer(s_take)
				skip -= s_take
	f.close()
	if FileAccess.file_exists(ARCHIVE_PATH):
		DirAccess.remove_absolute(ARCHIVE_PATH)
	call_deferred("_finish_extract", files_ok > 0, "HD-пакет установлен! Распаковано файлов: %d" % files_ok if files_ok > 0 else "Архив оказался пустым")

func _finish_extract(success: bool, msg: String) -> void:
	if extract_thread != null and extract_thread.is_started():
		extract_thread.wait_to_finish()
	is_extracting = false
	status_changed.emit(msg, 100.0 if success else 0.0, false)
	completed.emit(success, msg)

func _parse_octal(s: String) -> int:
	var val: int = 0
	for i in range(s.length()):
		var ch: String = s[i]
		if ch >= "0" and ch <= "7":
			val = val * 8 + int(ch)
	return val
