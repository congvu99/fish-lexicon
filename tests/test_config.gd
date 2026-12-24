extends TestBase
## Địa chỉ fish-server: mặc định theo LingoBrain, ghi đè được khi chạy local, không giữ ghi đè khi đổi server.


func test_fish_url_follows_lingobrain_unless_overridden() -> void:
	check_eq(Config.resolve_fish_url("https://a.test", ""), "https://a.test/fish", "mặc định cùng tên miền")
	check_eq(Config.resolve_fish_url("https://a.test/", " "), "https://a.test/fish", "bỏ dấu / cuối, khoảng trắng coi như trống")
	check_eq(Config.resolve_fish_url("https://a.test", "http://localhost:3190/fish/"), "http://localhost:3190/fish", "ghi đè khi chạy local")


func test_changing_server_drops_the_override() -> void:
	# Hàm đang kiểm ghi vào cấu hình thật của máy: giữ lại nội dung cũ để trả về nguyên trạng.
	var had_settings := FileAccess.file_exists(Config.SETTINGS_PATH)
	var saved_settings := FileAccess.get_file_as_bytes(Config.SETTINGS_PATH) if had_settings else PackedByteArray()
	var saved_url: String = Config.server_url
	var saved_override: String = Config.fish_url_override

	Config.server_url = "https://a.test"
	Config.fish_url_override = "http://localhost:3190/fish"
	Config.set_server_url("https://a.test/")
	check_eq(Config.fish_url(), "http://localhost:3190/fish", "cùng server: giữ địa chỉ ghi đè")
	Config.set_server_url("https://b.test")
	check_eq(Config.fish_url(), "https://b.test/fish", "đổi server: không gửi token mới sang địa chỉ cũ")

	Config.server_url = saved_url
	Config.fish_url_override = saved_override
	if had_settings:
		var f := FileAccess.open(Config.SETTINGS_PATH, FileAccess.WRITE)
		f.store_buffer(saved_settings)
		f.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Config.SETTINGS_PATH))
