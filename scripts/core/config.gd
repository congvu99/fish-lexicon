extends Node
## Cấu hình máy: địa chỉ server LingoBrain. Lưu ở user://settings.cfg, sửa được trên màn đăng nhập.

const SETTINGS_PATH := "user://settings.cfg"
const DEFAULT_SERVER_URL := "http://localhost:3000"

var server_url: String = DEFAULT_SERVER_URL


func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		server_url = str(cfg.get_value("server", "url", DEFAULT_SERVER_URL))


func set_server_url(url: String) -> void:
	server_url = url.strip_edges().trim_suffix("/")
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value("server", "url", server_url)
	cfg.save(SETTINGS_PATH)
