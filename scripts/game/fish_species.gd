class_name FishSpecies
extends RefCounted
## Bảng sinh vật vẽ bằng code (hình gốc của dự án, không dùng hình của game khác).
## kind quyết định cách vẽ (CreatureArt): fish, shark, dolphin, whale, octopus, mermaid, jelly.
## len/h: tỉ lệ dài/cao so với kích thước gốc; scale: cỡ con vật; speed: hệ số tốc độ bơi.

const LIST := [
	{"name": "Cá hề san hô", "kind": "fish", "body": Color("ff7a1a"), "belly": Color("ffd2a1"), "fin": Color("ffffff"), "stripe": Color("ffffff"), "len": 1.0, "h": 0.55, "stripes": 3, "scale": 1.0, "speed": 1.0},
	{"name": "Cá đuôi gai xanh", "kind": "fish", "body": Color("1f5fd6"), "belly": Color("6fb6ff"), "fin": Color("ffd23f"), "stripe": Color("0b1f55"), "len": 1.15, "h": 0.6, "stripes": 1, "scale": 1.0, "speed": 1.0},
	{"name": "Cá thần tiên", "kind": "fish", "body": Color("f2e94e"), "belly": Color("fff7b8"), "fin": Color("2a2a2a"), "stripe": Color("2a2a2a"), "len": 0.9, "h": 0.85, "stripes": 3, "scale": 1.0, "speed": 0.9},
	{"name": "Cá hồng ngọc", "kind": "fish", "body": Color("e63462"), "belly": Color("ffb3c6"), "fin": Color("ff8fab"), "stripe": Color("9e1b3f"), "len": 1.0, "h": 0.5, "stripes": 2, "scale": 1.0, "speed": 1.05},
	{"name": "Cá lục bảo", "kind": "fish", "body": Color("17b890"), "belly": Color("b8f2e6"), "fin": Color("0b6e4f"), "stripe": Color("0b6e4f"), "len": 1.1, "h": 0.5, "stripes": 2, "scale": 1.0, "speed": 1.0},
	{"name": "Cá mặt trời", "kind": "fish", "body": Color("ffb703"), "belly": Color("fff1c1"), "fin": Color("fb8500"), "stripe": Color("e85d04"), "len": 0.95, "h": 0.65, "stripes": 4, "scale": 1.0, "speed": 0.95},
	{"name": "Cá mập xám", "kind": "shark", "body": Color("5f7d95"), "belly": Color("eef3f7"), "fin": Color("4a6378"), "stripe": Color("2f4252"), "len": 1.9, "h": 0.42, "stripes": 0, "scale": 1.35, "speed": 1.2},
	{"name": "Cá heo xanh", "kind": "dolphin", "body": Color("4f8fc0"), "belly": Color("dbeefc"), "fin": Color("3d76a3"), "stripe": Color("2b5a80"), "len": 1.7, "h": 0.45, "stripes": 0, "scale": 1.25, "speed": 1.3},
	{"name": "Cá voi xanh", "kind": "whale", "body": Color("2f4f7a"), "belly": Color("a9c3dd"), "fin": Color("27426a"), "stripe": Color("8fb0d0"), "len": 2.4, "h": 0.55, "stripes": 0, "scale": 1.8, "speed": 0.55},
	{"name": "Bạch tuộc đỏ", "kind": "octopus", "body": Color("e4572e"), "belly": Color("ffb199"), "fin": Color("c43e1a"), "stripe": Color("fff0e6"), "len": 1.2, "h": 0.9, "stripes": 0, "scale": 1.15, "speed": 0.8},
	{"name": "Tiên cá biển sâu", "kind": "mermaid", "body": Color("16a3a0"), "belly": Color("8ff0e0"), "fin": Color("b388ff"), "stripe": Color("f4c7a1"), "len": 1.8, "h": 0.45, "stripes": 0, "scale": 1.25, "speed": 0.9},
	{"name": "Sứa phát quang", "kind": "jelly", "body": Color("c77dff"), "belly": Color("f3d9ff"), "fin": Color("e0aaff"), "stripe": Color("ffffff"), "len": 0.9, "h": 1.0, "stripes": 0, "scale": 1.0, "speed": 0.6},
]
## Thuỷ quái (từ hay quên): bạch tuộc khổng lồ mắt phát sáng
const BOSS := {"name": "Thuỷ quái Lãng Quên", "kind": "octopus", "body": Color("5a189a"), "belly": Color("c77dff"), "fin": Color("3c096c"), "stripe": Color("f72585"), "len": 1.4, "h": 1.0, "stripes": 0, "scale": 1.0, "speed": 1.0}


static func count() -> int:
	return LIST.size()


static func get_species(index: int) -> Dictionary:
	return BOSS if index < 0 else LIST[index % LIST.size()]
