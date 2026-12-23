extends Node
## Đăng nhập, đăng xuất và file MP3 lấy từ LingoBrain (cùng tài khoản với web); dữ liệu game đi qua fish-server.
## Token lưu mã hoá theo máy ở user://auth.bin.
## Mọi hàm trả Dictionary {ok, status, data}; ok=false khi mất mạng hoặc HTTP lỗi. Không log token/mật khẩu.

const AUTH_PATH := "user://auth.bin"
const TIMEOUT_SEC := 20.0

var token: String = ""
var username: String = ""


func _ready() -> void:
	_load_auth()


func is_logged_in() -> bool:
	return token != ""


func login(user: String, password: String) -> Dictionary:
	var res := await _request(Config.server_url + "/api/login", HTTPClient.METHOD_POST, {"username": user, "password": password}, false)
	if res.ok:
		token = str(res.data.get("token", ""))
		username = str(res.data.get("username", user))
		_save_auth()
	return res


func logout() -> void:
	if token != "":
		await _request(Config.server_url + "/api/logout", HTTPClient.METHOD_POST, null, true)
	token = ""
	username = ""
	if FileAccess.file_exists(AUTH_PATH):
		DirAccess.remove_absolute(AUTH_PATH)


func get_words() -> Dictionary:
	return await _request(Config.fish_url() + "/api/words", HTTPClient.METHOD_GET, null, true)


func get_audio_index() -> Dictionary:
	return await _request(Config.fish_url() + "/api/audio-index", HTTPClient.METHOD_GET, null, true)


func get_snapshot() -> Dictionary:
	return await _request(Config.fish_url() + "/api/snapshot", HTTPClient.METHOD_GET, null, true)


func get_weak_words(days: int = 14) -> Dictionary:
	return await _request(Config.fish_url() + "/api/weak-words?days=%d" % days, HTTPClient.METHOD_GET, null, true)


func post_events(events: Array) -> Dictionary:
	return await _request(Config.fish_url() + "/api/events", HTTPClient.METHOD_POST, {"events": events}, true)


## Tải MP3 (thư mục audio/ tĩnh của LingoBrain). Trả PackedByteArray rỗng khi lỗi.
func download_audio(file_name: String) -> PackedByteArray:
	var http := _make_http()
	var err := http.request(Config.server_url + "/audio/" + file_name.uri_encode())
	if err != OK:
		http.queue_free()
		return PackedByteArray()
	var out: Array = await http.request_completed
	http.queue_free()
	if out[0] != HTTPRequest.RESULT_SUCCESS or out[1] != 200:
		return PackedByteArray()
	return out[3]


func _make_http() -> HTTPRequest:
	var http := HTTPRequest.new()
	http.timeout = TIMEOUT_SEC
	add_child(http)
	return http


func _request(url: String, method: int, body, auth: bool) -> Dictionary:
	var headers := PackedStringArray(["Accept: application/json"])
	if auth:
		headers.append("Authorization: Bearer " + token)
	var payload := ""
	if body != null:
		headers.append("Content-Type: application/json")
		payload = JSON.stringify(body)
	var http := _make_http()
	var err := http.request(url, headers, method, payload)
	if err != OK:
		http.queue_free()
		return {"ok": false, "status": 0, "data": {}}
	var out: Array = await http.request_completed
	http.queue_free()
	var status: int = out[1]
	if out[0] != HTTPRequest.RESULT_SUCCESS:
		return {"ok": false, "status": 0, "data": {}}
	var data = JSON.parse_string((out[3] as PackedByteArray).get_string_from_utf8()) if (out[3] as PackedByteArray).size() > 0 else {}
	if typeof(data) != TYPE_DICTIONARY:
		data = {}
	if status == 401 and auth:
		token = ""   # phiên hết hạn: màn chính sẽ đưa về đăng nhập
	return {"ok": status >= 200 and status < 300, "status": status, "data": data}


func _key() -> String:
	# Khoá theo máy: copy file auth sang máy khác không dùng được
	return OS.get_unique_id().sha256_text()


func _save_auth() -> void:
	var f := FileAccess.open_encrypted_with_pass(AUTH_PATH, FileAccess.WRITE, _key())
	if f:
		f.store_string(JSON.stringify({"token": token, "username": username}))


func _load_auth() -> void:
	if not FileAccess.file_exists(AUTH_PATH):
		return
	var f := FileAccess.open_encrypted_with_pass(AUTH_PATH, FileAccess.READ, _key())
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) == TYPE_DICTIONARY:
		token = str(d.get("token", ""))
		username = str(d.get("username", ""))
