class_name Cannon
extends Node2D
## Tháp pháo ở đáy màn hình: đế kim loại có đinh tán + đèn cấp cược, vòng xoay, lõi năng lượng phát sáng,
## nòng đổi hình theo vũ khí (lưới loe miệng, thuỷ lôi ống đôi, laser nòng dài có vòng hội tụ, sấm sét chạc đôi).

const LEVEL_COLORS := [Color("4cc9f0"), Color("80ed99"), Color("ffd166"), Color("f77f00"), Color("f72585")]
const METAL_DARK := Color(0.12, 0.16, 0.24)
const METAL := Color(0.32, 0.4, 0.52)
const METAL_LIGHT := Color(0.7, 0.8, 0.9)

var level: int = 1
var weapon: int = Weapons.NET
var aim: float = -PI * 0.5
var _recoil := 0.0
var _flash := 0.0
var _t := 0.0
var _swap := 0.0   # hiệu ứng đổi vũ khí: nòng thu vào rồi trồi ra


func aim_at(target: Vector2) -> void:
	aim = clampf((target - global_position).angle(), -PI + 0.15, -0.15)


func muzzle() -> Vector2:
	return global_position + Vector2.from_angle(aim) * 118.0


func fire() -> void:
	_recoil = 1.0
	_flash = 1.0


func set_weapon(index: int) -> void:
	if index != weapon:
		weapon = index
		_swap = 1.0


func _process(delta: float) -> void:
	_t += delta
	_recoil = move_toward(_recoil, 0.0, delta * 6.0)
	_flash = move_toward(_flash, 0.0, delta * 7.0)
	_swap = move_toward(_swap, 0.0, delta * 4.0)
	queue_redraw()


func _draw() -> void:
	var col: Color = Weapons.get_weapon(weapon).color
	_draw_base()
	var dir := Vector2.from_angle(aim)
	var side := dir.orthogonal()
	var back := dir * (-_recoil * 16.0 - _swap * 50.0)
	match weapon:
		Weapons.TORPEDO:
			for s in [-1.0, 1.0]:
				_barrel(back + side * 15.0 * s, dir, side, 13.0, 100.0, METAL)
				for r in 3:
					var at: Vector2 = back + side * 15.0 * s + dir * (40.0 + r * 22.0)
					draw_line(at - side * 13.0, at + side * 13.0, Color("d62828"), 4.0)
		Weapons.LASER:
			_barrel(back, dir, side, 12.0, 125.0, METAL_DARK)
			for r in 3:
				var at := back + dir * (45.0 + r * 28.0)
				var glow := 0.6 + 0.4 * sin(_t * 8.0 - r)
				draw_line(at - side * 20.0, at + side * 20.0, Color(col, glow), 7.0)
			draw_circle(back + dir * 125.0, 10.0 + 3.0 * sin(_t * 12.0), Color(col, 0.9))
		Weapons.LIGHTNING:
			for s in [-1.0, 1.0]:
				var a: Vector2 = back + side * 16.0 * s
				_barrel(a, dir.rotated(0.08 * s), side, 8.0, 105.0, METAL)
				draw_circle(a + dir.rotated(0.08 * s) * 105.0, 8.0, Color(col, 0.9))
			_arc_spark(back + side * 16.0 + dir * 105.0, back - side * 16.0 + dir * 105.0, col)
		_:
			_barrel(back, dir, side, 20.0, 100.0, METAL)
			var mouth := back + dir * 100.0
			draw_colored_polygon(PackedVector2Array([mouth + side * 20.0, mouth + side * 32.0 + dir * 22.0, mouth - side * 32.0 + dir * 22.0, mouth - side * 20.0]), METAL_LIGHT)
			for i in 4:
				draw_line(mouth + side * (-24.0 + i * 16.0) + dir * 4.0, mouth + side * (-24.0 + i * 16.0) + dir * 20.0, Color(col, 0.8), 2.0)
	# vòng năng lượng xoay quanh khớp
	for i in 8:
		var a0 := _t * 1.5 + i * TAU / 8.0
		draw_arc(back, 54.0, a0, a0 + 0.45, 6, Color(col, 0.75), 4.0)
	# lõi năng lượng ở khớp xoay
	var core_pulse := 0.7 + 0.3 * sin(_t * 5.0)
	draw_circle(back, 40.0, METAL_DARK)
	draw_arc(back, 40.0, 0.0, TAU, 40, METAL_LIGHT, 3.0)
	draw_circle(back, 24.0, Color(col, 0.35 * core_pulse))
	draw_circle(back, 15.0, Color(col.lightened(0.3), core_pulse))
	draw_circle(back + Vector2(-5, -5), 5.0, Color(1, 1, 1, 0.7))
	if _flash > 0.0:
		var m := back + dir * 130.0
		draw_circle(m, 34.0 * _flash, Color(col, 0.5 * _flash))
		draw_circle(m, 18.0 * _flash, Color(1, 1, 0.95, _flash))


func _draw_base() -> void:
	var col: Color = Weapons.get_weapon(weapon).color
	for sd in [-1.0, 1.0]:   # cánh giáp hai bên, có dải đèn theo màu vũ khí
		draw_colored_polygon(PackedVector2Array([Vector2(90 * sd, 70), Vector2(100 * sd, -10), Vector2(165 * sd, 30), Vector2(170 * sd, 70)]), METAL_DARK)
		draw_line(Vector2(104 * sd, 2), Vector2(160 * sd, 34), METAL_LIGHT, 3.0)
		draw_line(Vector2(108 * sd, 22), Vector2(158 * sd, 50), Color(col, 0.6 + 0.4 * sin(_t * 4.0)), 5.0)
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	for i in 21:
		var a := PI + PI * i / 20.0
		pts.append(Vector2(cos(a) * 110.0, sin(a) * 70.0 + 10.0))
		cols.append(METAL.lerp(METAL_DARK, absf(cos(a))))
	pts.append(Vector2(110, 70))
	cols.append(METAL_DARK)
	pts.append(Vector2(-110, 70))
	cols.append(METAL_DARK)
	draw_polygon(pts, cols)
	draw_arc(Vector2(0, 10), 110.0, PI, TAU, 40, METAL_LIGHT, 4.0)
	draw_arc(Vector2(0, 10), 84.0, PI, TAU, 40, Color(METAL_LIGHT, 0.4), 2.0)
	for i in 9:   # đinh tán
		var a := PI + PI * (i + 0.5) / 9.0
		draw_circle(Vector2(cos(a) * 97.0, sin(a) * 60.0 + 10.0), 4.0, METAL_LIGHT)
	var lc: Color = LEVEL_COLORS[clampi(level - 1, 0, LEVEL_COLORS.size() - 1)]
	for i in 5:   # đèn mức cược
		var on := i < level
		var p := Vector2(-48.0 + i * 24.0, 52.0)
		draw_circle(p, 8.0, Color(0.05, 0.05, 0.08))
		draw_circle(p, 6.0, lc if on else Color(0.25, 0.28, 0.32))
		if on:
			draw_circle(p, 11.0, Color(lc, 0.25))


func _barrel(at: Vector2, dir: Vector2, side: Vector2, w: float, length: float, base: Color) -> void:
	var pts := PackedVector2Array([at + side * w, at + side * w * 0.85 + dir * length, at - side * w * 0.85 + dir * length, at - side * w])
	draw_polygon(pts, PackedColorArray([base.lightened(0.35), base.lightened(0.15), base.darkened(0.3), base.darkened(0.45)]))
	draw_line(at + side * w * 0.5 + dir * 8.0, at + side * w * 0.45 + dir * (length - 6.0), Color(1, 1, 1, 0.35), 3.0)


## Tia điện nhảy giữa 2 chạc (vẽ lại ngẫu nhiên mỗi khung hình).
func _arc_spark(a: Vector2, b: Vector2, col: Color) -> void:
	var pts := PackedVector2Array([a])
	for i in range(1, 6):
		pts.append(a.lerp(b, i / 6.0) + Vector2(randf_range(-6, 6), randf_range(-6, 6)))
	pts.append(b)
	draw_polyline(pts, Color(col, 0.9), 2.5)
