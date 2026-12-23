extends Node
## Phần chạy của tools/play_demo.gd (tách riêng vì autoload chỉ tồn tại lúc chạy).

const DEMO_WORDS := 40
const DEMO_COINS := 3000
const DAY_MS := 86400000.0

var eng_dir := "D:/project/eng"
var _game: GameController
var _pending_before := 0
var _player_backup = null


func _ready() -> void:
	get_tree().auto_accept_quit = false
	_start.call_deferred()


func _start() -> void:
	var deck = JSON.parse_string(FileAccess.get_file_as_string(eng_dir + "/words.json"))
	if typeof(deck) != TYPE_DICTIONARY:
		push_error("Không đọc được %s/words.json" % eng_dir)
		get_tree().quit(1)
		return
	var audio = JSON.parse_string(FileAccess.get_file_as_string(eng_dir + "/audio/index.json"))
	_load_demo_words(deck, audio if typeof(audio) == TYPE_DICTIONARY else {})
	_pending_before = EventQueue.pending.size()
	if FileAccess.file_exists(PlayerProgress.save_path):
		_player_backup = FileAccess.get_file_as_string(PlayerProgress.save_path)
	_game = GameController.new()
	add_child(_game)
	_game.quit_requested.connect(_quit)
	_game.start()
	_game.progress.coins = DEMO_COINS


## Chọn ngẫu nhiên DEMO_WORDS từ có nghĩa, gán lịch ôn giả lập (đa số review, vài từ learning/hay quên/hay sai)
## để chạy đủ các nhánh của thuật toán chọn từ và có thuỷ quái.
func _load_demo_words(deck: Dictionary, audio: Dictionary) -> void:
	var pool: Array = deck.get("words", []).filter(func(w): return typeof(w) == TYPE_DICTIONARY and str(w.get("meaning", "")) != "")
	pool.shuffle()
	var picked := pool.slice(0, DEMO_WORDS)
	var now := Time.get_unix_time_from_system() * 1000.0
	var srs := {}
	var weak := []
	for i in picked.size():
		var id := str(picked[i].id)
		var state := "learning" if i % 5 == 0 else "review"
		srs[id] = {"ivl": randi_range(1, 20), "due": now - randf_range(0.0, 5.0) * DAY_MS, "state": state,
			"reps": randi_range(1, 8), "lapses": 3 if i % 7 == 0 else 0}
		if i % 6 == 0:
			weak.append({"id": id, "wrong": randi_range(1, 4), "correct": 0})
	WordStore.offline = true
	WordStore.apply_payloads({"words": picked}, {"srs": srs}, {"words": weak}, audio)
	_preload_audio(picked)


## Phát âm đọc thẳng từ thư mục audio của repo eng, không ghi vào cache của game.
func _preload_audio(picked: Array) -> void:
	for w in picked:
		var key := " ".join(str(w.word).strip_edges().split(" ", false))
		if not WordStore.audio_index.has(key):
			continue
		var file_name := str(WordStore.audio_index[key])
		var bytes := FileAccess.get_file_as_bytes(eng_dir + "/audio/" + file_name)
		if bytes.size() > 0:
			var stream := AudioStreamMP3.new()
			stream.data = bytes
			WordStore._audio_cache[file_name] = stream


## Xoá ngay sự kiện của ván thử: kể cả game bị tắt ngang, không có sự kiện giả nào chờ gửi lên LingoBrain.
func _process(_delta: float) -> void:
	if EventQueue.pending.size() > _pending_before:
		EventQueue.pending.resize(_pending_before)
		EventQueue._persist()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_quit()


func _quit() -> void:
	EventQueue.pending.resize(_pending_before)
	EventQueue._persist()
	if _game:
		_game.queue_free()
	await get_tree().process_frame
	if _player_backup == null:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PlayerProgress.save_path))
	else:
		FileAccess.open(PlayerProgress.save_path, FileAccess.WRITE).store_string(_player_backup)
	get_tree().paused = false
	get_tree().quit()
