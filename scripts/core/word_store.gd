extends Node
## Bộ từ + lịch ôn (chỉ đọc) + từ hay sai, cache theo tài khoản (AccountStorage) để chơi offline.
## File phát âm cache chung ở user://cache (tên file là mã băm nội dung, không phải dữ liệu riêng).
## Game KHÔNG ghi lịch ôn SM-2; kết quả chơi đi qua EventQueue.

const CACHE_DIR := "user://cache"   # file phát âm dùng chung
const MIN_LEARNED_WORDS := 8   # giống web: dưới 8 từ đã học thì chưa đủ đáp án nhiễu

var words: Dictionary = {}        # id -> {id, word, ipa, pos, meaning, emoji, ...}
var srs: Dictionary = {}          # id -> {ivl, due, state, reps, lapses}
var weak: Dictionary = {}         # id -> {wrong, correct, lastWrongAt, confusedWith[]}
var audio_index: Dictionary = {}  # text đã chuẩn hoá -> tên file mp3
var offline: bool = false
var last_sync_ms: int = 0         # lần cuối tải lịch ôn thành công (Time.get_ticks_msec)
var _data_dir: String = CACHE_DIR
var _audio_cache: Dictionary = {}


## Đổi thư mục cache json sang tài khoản khác ("" = mặc định); xoá dữ liệu tài khoản cũ khỏi bộ nhớ.
func use_data_dir(dir: String) -> void:
	_data_dir = CACHE_DIR if dir == "" else dir
	words.clear()
	srs = {}
	weak.clear()
	audio_index = {}
	offline = false
	last_sync_ms = 0


## Tải lại lịch ôn + từ hay sai giữa ván (học thêm trên web thì game thấy ngay).
## Trả {ok, status, new_learned}: new_learned = số từ đã học mới xuất hiện so với trước.
func refresh_progress() -> Dictionary:
	var before := learned_ids().size()
	var s := await ApiClient.get_snapshot()
	if not s.ok:
		return {"ok": false, "status": s.status, "new_learned": 0}
	var k := await ApiClient.get_weak_words()
	_save("snapshot", s.data)
	if k.ok:
		_save("weak", k.data)
	apply_payloads({"words": words.values()}, s.data, k.data if k.ok else {"words": weak.values()}, {"items": audio_index})
	offline = false
	last_sync_ms = Time.get_ticks_msec()
	return {"ok": true, "status": s.status, "new_learned": maxi(0, learned_ids().size() - before)}


## Tải mới từ server; lỗi mạng thì dùng cache. Trả "" khi dùng được, hoặc thông báo lỗi.
func refresh() -> String:
	DirAccess.make_dir_recursive_absolute(CACHE_DIR)
	DirAccess.make_dir_recursive_absolute(_data_dir)
	var w := await ApiClient.get_words()
	var s := await ApiClient.get_snapshot()
	if s.status == 401:
		return "Phiên đăng nhập hết hạn, hãy đăng nhập lại"
	var k := await ApiClient.get_weak_words()
	var a := await ApiClient.get_audio_index()
	offline = not (w.ok and s.ok)
	if s.ok:
		last_sync_ms = Time.get_ticks_msec()
	if w.ok:
		_save("words", w.data)
	if s.ok:
		_save("snapshot", s.data)
	if k.ok:
		_save("weak", k.data)
	if a.ok:
		_save("audio_index", a.data)
	apply_payloads(_load("words"), _load("snapshot"), _load("weak"), _load("audio_index"))
	if words.is_empty():
		return "Chưa tải được bộ từ. Kiểm tra địa chỉ server hoặc kết nối mạng."
	if learned_ids().size() < MIN_LEARNED_WORDS:
		return "Cần ít nhất %d từ đã học trên LingoBrain để chơi." % MIN_LEARNED_WORDS
	return ""


## Nạp dữ liệu đã có (từ server, cache hoặc test).
func apply_payloads(words_payload: Dictionary, snapshot_payload: Dictionary, weak_payload: Dictionary, audio_payload: Dictionary) -> void:
	words.clear()
	for w in words_payload.get("words", []):
		if typeof(w) == TYPE_DICTIONARY and w.has("id"):
			words[str(w.id)] = w
	srs = snapshot_payload.get("srs", {})
	weak.clear()
	for x in weak_payload.get("words", []):
		if typeof(x) == TYPE_DICTIONARY and x.has("id"):
			weak[str(x.id)] = x
	audio_index = audio_payload.get("items", {})


## Từ đã học còn trong bộ (giống web: không đưa từ chưa gặp vào game).
func learned_ids() -> Array:
	var out := []
	for id in srs.keys():
		if words.has(id) and str(srs[id].get("state", "new")) != "new":
			out.append(id)
	return out


## Lấy AudioStreamMP3 của một từ; tải về và lưu cache lần đầu. null khi không có.
func get_audio(text: String) -> AudioStreamMP3:
	var key := " ".join(text.strip_edges().split(" ", false))
	if not audio_index.has(key):
		return null
	var file_name := str(audio_index[key])
	if _audio_cache.has(file_name):
		return _audio_cache[file_name]
	var path := CACHE_DIR + "/" + file_name
	var bytes := PackedByteArray()
	if FileAccess.file_exists(path):
		bytes = FileAccess.get_file_as_bytes(path)
	elif not offline:
		bytes = await ApiClient.download_audio(file_name)
		if bytes.size() > 0:
			var f := FileAccess.open(path, FileAccess.WRITE)
			if f:
				f.store_buffer(bytes)
	if bytes.is_empty():
		return null
	var stream := AudioStreamMP3.new()
	stream.data = bytes
	_audio_cache[file_name] = stream
	return stream


func _save(name: String, data: Dictionary) -> void:
	var f := FileAccess.open(_data_dir + "/" + name + ".json", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))


func _load(name: String) -> Dictionary:
	var path := _data_dir + "/" + name + ".json"
	if not FileAccess.file_exists(path):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if typeof(d) == TYPE_DICTIONARY else {}
