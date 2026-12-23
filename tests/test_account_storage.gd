extends TestBase
## Dữ liệu cục bộ tách theo tài khoản: hàng đợi sự kiện, tiến trình game, cache không lẫn khi đổi tài khoản.

const SERVER := "http://test.local"


func _cleanup(dir: String) -> void:
	for f in ["events_pending.json", "player.json"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(dir + "/" + f))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(dir))


func _loaded_coins() -> int:
	var p := PlayerProgress.new()
	p.load_from_disk()
	return p.coins


func test_accounts_do_not_share_queue_or_progress() -> void:
	var dir_a := AccountStorage.dir_for(SERVER, "alice-test")
	var dir_b := AccountStorage.dir_for(SERVER, "bob-test")
	check(dir_a != dir_b, "mỗi tài khoản 1 thư mục")
	check(not dir_a.contains("alice"), "tên thư mục không lộ tên đăng nhập")
	check(AccountStorage.dir_for(SERVER + " ", "Alice-Test") == dir_a, "chuẩn hoá hoa/thường, khoảng trắng")

	AccountStorage.activate(SERVER, "alice-test")
	EventQueue.record("reckon", EventQueue.Outcome.CORRECT, EventQueue.Mode.AIM_MEANING)
	var p := PlayerProgress.new()
	p.coins = 777
	p.save()
	AccountStorage.activate(SERVER, "bob-test")
	check(EventQueue.pending.is_empty(), "tài khoản khác không thấy sự kiện chờ gửi của người trước")
	check(_loaded_coins() != 777, "tài khoản khác không dùng chung xu")
	AccountStorage.activate(SERVER, "alice-test")
	check(EventQueue.pending.size() == 1, "đăng nhập lại: sự kiện chờ gửi còn nguyên")
	check(_loaded_coins() == 777, "đăng nhập lại: tiến trình còn nguyên")

	AccountStorage.deactivate()
	check(EventQueue.pending_path == EventQueue.DEFAULT_PENDING_PATH, "đăng xuất trả về đường dẫn mặc định")
	_cleanup(dir_a)
	_cleanup(dir_b)
