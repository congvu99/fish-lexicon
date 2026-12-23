class_name PlayerProgress
extends RefCounted
## Tiến trình riêng của game (xu, cấp lưới, bộ sưu tập loài cá, kỷ lục) — lưu trên máy, không đụng dữ liệu ôn.

const DEFAULT_SAVE_PATH := "user://player.json"   # chỉ dùng khi chưa đăng nhập (chạy thử, test)
static var save_path: String = DEFAULT_SAVE_PATH   # AccountStorage đổi sang thư mục của tài khoản
const START_COINS := 300
const NET_LEVEL_MAX := 5
const BET_MAX := 5

var coins: int = START_COINS
var net_level: int = 1
var best_combo: int = 0
var total_caught: int = 0
var species_caught: Dictionary = {}   # "index" -> số lần bắt (khoá chuỗi để JSON giữ nguyên)
var bosses_caught: int = 0


static func net_upgrade_cost(level: int) -> int:
	return 250 * level


## Bán kính lưới theo cấp: lưới to bắt dễ trúng hơn (cộng vào bán kính va chạm).
static func net_radius(level: int) -> float:
	return 90.0 + 25.0 * (level - 1)


func can_upgrade_net() -> bool:
	return net_level < NET_LEVEL_MAX and coins >= net_upgrade_cost(net_level)


func upgrade_net() -> bool:
	if not can_upgrade_net():
		return false
	coins -= net_upgrade_cost(net_level)
	net_level += 1
	save()
	return true


func record_catch(species: int, combo: int) -> void:
	total_caught += 1
	best_combo = maxi(best_combo, combo)
	if species < 0:
		bosses_caught += 1
	else:
		var key := str(species)
		species_caught[key] = int(species_caught.get(key, 0)) + 1


func collection_count() -> int:
	return species_caught.size()


func load_from_disk() -> void:
	if not FileAccess.file_exists(save_path):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if typeof(d) != TYPE_DICTIONARY:
		return
	coins = maxi(0, int(d.get("coins", START_COINS)))
	net_level = clampi(int(d.get("net_level", 1)), 1, NET_LEVEL_MAX)
	best_combo = int(d.get("best_combo", 0))
	total_caught = int(d.get("total_caught", 0))
	bosses_caught = int(d.get("bosses_caught", 0))
	var sc = d.get("species_caught", {})
	species_caught = sc if typeof(sc) == TYPE_DICTIONARY else {}


func save() -> void:
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"coins": coins, "net_level": net_level, "best_combo": best_combo,
			"total_caught": total_caught, "bosses_caught": bosses_caught, "species_caught": species_caught}))
