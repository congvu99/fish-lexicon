extends Node
## Cấu hình máy, lưu ở user://settings.cfg. Địa chỉ LingoBrain sửa được trên màn đăng nhập.
## Địa chỉ fish-server mặc định nằm cùng tên miền (<LingoBrain>/fish); khoá fish_url trong mục [server] ghi đè khi chạy local.

const SETTINGS_PATH := "user://settings.cfg"
const DEFAULT_SERVER_URL := "http://localhost:3000"
const FISH_PATH := "/fish"

var server_url: String = DEFAULT_SERVER_URL
var fish_url_override: String = ""


func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		server_url = str(cfg.get_value("server", "url", DEFAULT_SERVER_URL))
		fish_url_override = str(cfg.get_value("server", "fish_url", ""))


func fish_url() -> String:
	return resolve_fish_url(server_url, fish_url_override)


static func resolve_fish_url(lingobrain_url: String, override_url: String) -> String:
	var custom := override_url.strip_edges().trim_suffix("/")
	return custom if custom != "" else lingobrain_url.trim_suffix("/") + FISH_PATH


func set_server_url(url: String) -> void:
	var new_url := url.strip_edges().trim_suffix("/")
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	if new_url != server_url:
		# Địa chỉ ghi đè thuộc về server cũ: giữ lại sẽ gửi token của server mới sang nơi khác.
		fish_url_override = ""
		if cfg.has_section_key("server", "fish_url"):
			cfg.erase_section_key("server", "fish_url")
	server_url = new_url
	cfg.set_value("server", "url", server_url)
	cfg.save(SETTINGS_PATH)
