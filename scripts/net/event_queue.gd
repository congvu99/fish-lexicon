extends Node
## Hàng đợi sự kiện chơi, lưu đĩa theo tài khoản (AccountStorage) để mất mạng/tắt game không mất.
## Mỗi sự kiện có id UUID v4 → server bỏ qua bản gửi lại (idempotent).

const DEFAULT_PENDING_PATH := "user://events_pending.json"   # chỉ dùng khi chưa đăng nhập
const BATCH_MAX := 200
const PENDING_MAX := 5000   # trần đĩa: quá thì bỏ sự kiện cũ nhất

# Khớp GAME_OUTCOME / GAME_MODE ở server/game-event-routes.js của LingoBrain (giá trị lưu DB, không đổi số cũ)
enum Outcome { CORRECT = 1, WRONG = 2, ESCAPED = 3 }
enum Mode { AIM_MEANING = 1, TYPE_BOSS = 2, LISTEN = 3, TYPE_WORD = 4 }

var pending: Array = []
var pending_path: String = DEFAULT_PENDING_PATH
var _flushing := false


func _ready() -> void:
	_load()


## Đổi sang hàng đợi của tài khoản khác ("" = mặc định khi chưa đăng nhập).
func use_data_dir(dir: String) -> void:
	pending_path = DEFAULT_PENDING_PATH if dir == "" else dir + "/events_pending.json"
	_load()


func _load() -> void:
	pending = []
	if FileAccess.file_exists(pending_path):
		var d = JSON.parse_string(FileAccess.get_file_as_string(pending_path))
		if typeof(d) == TYPE_ARRAY:
			pending = d


func record(word_id: String, outcome: int, mode: int, confused_with: String = "", response_ms: int = -1) -> void:
	var ev := {
		"id": new_uuid_v4(), "wordId": word_id, "outcome": outcome, "mode": mode,
		"playedAt": int(Time.get_unix_time_from_system() * 1000.0),
	}
	if confused_with != "":
		ev["confusedWith"] = confused_with
	if response_ms >= 0:
		ev["responseMs"] = clampi(response_ms, 0, 600000)
	pending.append(ev)
	if pending.size() > PENDING_MAX:
		pending = pending.slice(pending.size() - PENDING_MAX)
	_persist()


## Gửi theo lô; lỗi mạng giữ nguyên để lần sau gửi lại. Trả số sự kiện còn chờ.
func flush() -> int:
	if _flushing or not ApiClient.is_logged_in():
		return pending.size()
	_flushing = true
	while not pending.is_empty():
		var batch := pending.slice(0, BATCH_MAX)
		var res: Dictionary = await ApiClient.post_events(batch)
		if res.ok or res.status == 400:
			# 400 = lô sai định dạng (lỗi phía game): bỏ để không kẹt hàng đợi mãi
			pending = pending.slice(batch.size())
			_persist()
		else:
			break
	_flushing = false
	return pending.size()


func _persist() -> void:
	var f := FileAccess.open(pending_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(pending))


static func new_uuid_v4() -> String:
	var b := PackedByteArray()
	var crypto := Crypto.new()
	b = crypto.generate_random_bytes(16)
	b[6] = (b[6] & 0x0f) | 0x40
	b[8] = (b[8] & 0x3f) | 0x80
	var h := b.hex_encode()
	return "%s-%s-%s-%s-%s" % [h.substr(0, 8), h.substr(8, 4), h.substr(12, 4), h.substr(16, 4), h.substr(20, 12)]
