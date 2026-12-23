class_name Weapons
extends RefCounted
## Bảng vũ khí. cost: hệ số xu mỗi phát (nhân với mức cược); thưởng khi bắt đúng nhân cùng hệ số → đổi vũ khí
## là đổi cách chơi/hình ảnh, không phải đường tắt kiếm xu.
## kind: projectile = đạn bay (va chạm theo đường bay); beam = tia tức thời (trúng con đầu tiên trên đường ngắm).

const NET := 0
const TORPEDO := 1
const LASER := 2
const LIGHTNING := 3

const LIST := [
	{"id": "net", "name": "Lưới", "key": "1", "cost": 1, "kind": "projectile", "speed": 1100.0, "color": Color("4cc9f0")},
	{"id": "torpedo", "name": "Thuỷ lôi", "key": "2", "cost": 2, "kind": "projectile", "speed": 720.0, "color": Color("ff9f1c")},
	{"id": "laser", "name": "Laser", "key": "3", "cost": 2, "kind": "beam", "speed": 0.0, "color": Color("ff006e")},
	{"id": "lightning", "name": "Sấm sét", "key": "4", "cost": 3, "kind": "beam", "speed": 0.0, "color": Color("9bf6ff")},
]


static func get_weapon(index: int) -> Dictionary:
	return LIST[clampi(index, 0, LIST.size() - 1)]
