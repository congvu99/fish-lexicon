extends Node
## Điều phối: màn đăng nhập (LoginScreen) → chuyển kho dữ liệu sang tài khoản (AccountStorage) → tải bộ từ + lịch ôn
## → vào ván. Đăng xuất / phiên hết hạn: lưu tiến trình, gửi nốt kết quả rồi quay lại màn đăng nhập.
## Đóng cửa sổ: lưu tiến trình và gửi nốt kết quả (tối đa vài giây) rồi mới thoát.

const FLUSH_TIMEOUT_SEC := 4.0

var _login: LoginScreen
var _game: GameController


func _ready() -> void:
	get_tree().auto_accept_quit = false
	_show_login("")
	if ApiClient.is_logged_in():
		AccountStorage.activate(Config.server_url, ApiClient.username)
		_enter_game()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_quit()


func _show_login(message: String, is_error: bool = false) -> void:
	_login = LoginScreen.new()
	add_child(_login)
	_login.login_submitted.connect(_on_login)
	if message != "":
		_login.set_status(message, is_error)


func _on_login(server_url: String, user: String, password: String) -> void:
	_login.set_busy("Đang đăng nhập")
	Config.set_server_url(server_url)
	var res := await ApiClient.login(user, password)
	if res.ok:
		AccountStorage.activate(Config.server_url, ApiClient.username)
		_enter_game()
	elif res.status == 0:
		_login.set_status("Không kết nối được server. Kiểm tra địa chỉ máy chủ hoặc mạng.", true)
	else:
		_login.set_status(str(res.data.get("error", "Đăng nhập thất bại (%d)" % res.status)), true)


func _enter_game() -> void:
	_login.set_busy("Đang tải bộ từ và lịch ôn")
	var err := await WordStore.refresh()
	if err != "":
		if not ApiClient.is_logged_in():
			AccountStorage.deactivate()
			err += "\nHãy đăng nhập lại."
		_login.set_status(err, true)
		return
	EventQueue.flush()   # gửi nốt kết quả lần chơi trước của tài khoản này (nếu có), chạy nền
	_login.queue_free()
	_login = null
	_game = GameController.new()
	_game.quit_requested.connect(_quit)
	_game.logout_requested.connect(_logout)
	_game.session_expired.connect(_on_session_expired)
	add_child(_game)
	_game.start()


func _logout() -> void:
	await _leave_game()
	await ApiClient.logout()
	AccountStorage.deactivate()
	_show_login("Đã đăng xuất.")


## Phiên hết hạn giữa ván: kết quả chưa gửi vẫn nằm trong hàng đợi của tài khoản, đăng nhập lại sẽ gửi tiếp.
func _on_session_expired() -> void:
	await _leave_game()
	AccountStorage.deactivate()
	_show_login("Phiên đăng nhập hết hạn, hãy đăng nhập lại.", true)


func _leave_game() -> void:
	if _game == null:
		return
	_game.progress.save()
	get_tree().paused = false
	_game.queue_free()
	_game = null
	await _flush_with_timeout()


func _quit() -> void:
	if _game:
		_game.progress.save()
	get_tree().paused = false
	await _flush_with_timeout()
	get_tree().quit()


func _flush_with_timeout() -> void:
	var done := [false]
	var flush := func():
		await EventQueue.flush()
		done[0] = true
	flush.call()
	var waited := 0.0
	while not done[0] and waited < FLUSH_TIMEOUT_SEC:
		await get_tree().create_timer(0.1).timeout
		waited += 0.1
