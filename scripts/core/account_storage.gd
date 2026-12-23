class_name AccountStorage
extends RefCounted
## Tách dữ liệu trên máy theo tài khoản (server + tên đăng nhập): cache bộ từ/lịch ôn, tiến trình game,
## hàng đợi sự kiện. Đổi tài khoản không lẫn dữ liệu, và sự kiện chưa gửi của người này không bị gửi dưới tên người khác.
## Thư mục đặt theo mã băm, không chứa tên đăng nhập.

const ROOT := "user://accounts"


static func dir_for(server_url: String, user: String) -> String:
	var key := (server_url.strip_edges().to_lower() + "|" + user.strip_edges().to_lower()).sha256_text().substr(0, 16)
	return ROOT + "/" + key


## Chuyển mọi kho dữ liệu cục bộ sang thư mục của tài khoản đang đăng nhập.
static func activate(server_url: String, user: String) -> void:
	var dir := dir_for(server_url, user)
	DirAccess.make_dir_recursive_absolute(dir)
	WordStore.use_data_dir(dir)
	EventQueue.use_data_dir(dir)
	PlayerProgress.save_path = dir + "/player.json"


## Đăng xuất: bỏ dữ liệu của tài khoản cũ khỏi bộ nhớ (file trên đĩa giữ lại cho lần đăng nhập sau).
static func deactivate() -> void:
	WordStore.use_data_dir("")
	EventQueue.use_data_dir("")
	PlayerProgress.save_path = PlayerProgress.DEFAULT_SAVE_PATH
