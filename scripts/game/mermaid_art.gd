class_name MermaidArt
extends RefCounted
## Vẽ tiên cá (tách khỏi CreatureArt vì nhiều chi tiết): tóc dài bồng bềnh, đuôi vảy ánh kim (shader thân),
## vây đuôi dạng voan 2 thuỳ, thân người, áo vỏ sò, chuỗi ngọc, mặt có mắt to long lanh, lấp lánh quanh người.
## Toạ độ theo tỉ lệ (x theo chiều dài L, y theo chiều cao H), giống CreatureArt.

const HAIR_DARK := Color("6a1b9a")
const HAIR_LIGHT := Color("d16ba5")
const HAIR_SHINE := Color("ffc8f0")
const SHELL := Color("ff8fab")
const SHELL_DARK := Color("e05780")
const IRIS := Color("1fb5ad")
const LIPS := Color("e85d75")
const PEARL := Color(0.98, 0.96, 1.0)


static func _at(c: Dictionary, xr: float, yr: float) -> Vector2:
	return Vector2(c.d * xr * c.L, yr * c.H + CreatureArt.bend(c, xr))


static func _ellipse(ci: CanvasItem, center: Vector2, rx: float, ry: float, col: Color, rot: float = 0.0) -> void:
	var pts := PackedVector2Array()
	for i in 20:
		var a := TAU * i / 20.0
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry).rotated(rot))
	ci.draw_colored_polygon(pts, col)


static func _head(c: Dictionary) -> Vector2:
	return _at(c, 0.48, -0.55 + sin(c.t * 2.0) * 0.03)


static func _head_r(c: Dictionary) -> float:
	return c.H * 0.52


# ---------- lớp sau: tóc dài + vây đuôi voan ----------

static func draw_back(ci: CanvasItem, c: Dictionary) -> void:
	_tail_fin(ci, c)
	var head := _head(c)
	var r := _head_r(c)
	for k in 7:   # các lọn tóc dài bay về phía sau
		var pts := PackedVector2Array()
		var len_k: float = c.L * (0.42 + 0.06 * (k % 3))
		for s in 13:
			var f := s / 12.0
			var wave: float = sin(c.t * 2.6 + k * 0.8 - f * 5.0) * c.H * 0.22 * f
			pts.append(head + Vector2(-c.d * (r * 0.3 + len_k * f), -r * 0.7 + k * r * 0.24 + wave + f * c.H * 0.25))
		var col := HAIR_DARK.lerp(HAIR_LIGHT, float(k) / 7.0)
		ci.draw_polyline(pts, col, r * (0.55 - k * 0.04), true)
		if k % 2 == 0:
			ci.draw_polyline(pts.slice(1, 9), Color(HAIR_SHINE, 0.35), 2.0, true)
	_ellipse(ci, head + Vector2(-c.d * r * 0.15, -r * 0.05), r * 1.12, r * 1.08, HAIR_DARK)


## Vây đuôi 2 thuỳ dạng voan mỏng, mép lượn sóng, có gân, trong suốt dần ra mép.
static func _tail_fin(ci: CanvasItem, c: Dictionary) -> void:
	var root := _at(c, -0.4, 0.0)
	var fin: Color = c.sp.fin
	for side in [-1.0, 1.0]:
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		var flap: float = sin(c.t * c.swim + side) * 0.25
		pts.append(root)
		cols.append(Color(fin, 0.95))
		for i in 9:
			var f := i / 8.0
			var ang: float = side * (0.35 + 0.9 * f) + flap
			var reach: float = c.L * (0.2 + 0.08 * sin(f * PI)) * (1.0 + 0.06 * sin(c.t * 5.0 + f * 6.0))
			pts.append(root + Vector2(-c.d * cos(ang) * reach, sin(ang) * reach * 0.9))
			cols.append(Color(fin.lightened(0.35), 0.55))
		ci.draw_polygon(pts, cols)
		for i in range(1, 9, 2):   # gân vây
			ci.draw_line(root, pts[i], Color(fin.lightened(0.6), 0.5), 1.5, true)


# ---------- lớp thân: đuôi cá có UV cho shader vảy ----------

static func draw_body(ci: CanvasItem, c: Dictionary) -> void:
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	var n := 20
	var x0 := -0.42
	var x1 := 0.12
	var half := func(x: float) -> float: return lerpf(0.06, 0.27, smoothstep(x0, 0.0, x)) * (1.0 - 0.3 * smoothstep(0.04, x1, x))
	for i in n + 1:
		var x := lerpf(x0, x1, float(i) / n)
		_tail_point(c, x, -half.call(x), pts, cols, uvs)
	for i in range(n, -1, -1):
		var x := lerpf(x0, x1, float(i) / n)
		_tail_point(c, x, half.call(x), pts, cols, uvs)
	ci.draw_polygon(pts, cols, uvs)


static func _tail_point(c: Dictionary, x: float, y: float, pts: PackedVector2Array, cols: PackedColorArray, uvs: PackedVector2Array) -> void:
	pts.append(_at(c, x, y))
	# chuyển màu xanh ngọc ở hông sang tím ở chót đuôi
	var base: Color = (c.sp.body as Color).lerp(c.sp.fin, smoothstep(-0.05, -0.42, x))
	cols.append(base.lerp(c.sp.belly, smoothstep(-0.05, 0.3, y)))
	uvs.append(Vector2(clampf(x + 0.5, 0.0, 0.75), clampf(0.5 + y, 0.0, 1.0)))


# ---------- lớp trước: thân người, tay, áo, mặt ----------

static func draw_front(ci: CanvasItem, c: Dictionary) -> void:
	var skin: Color = c.sp.stripe
	var swing: float = sin(c.t * 2.0)
	# tay sau (tối hơn, khuất sau thân)
	_arm(ci, c, _at(c, 0.36, -0.26), 0.3 + swing * 0.25, skin.darkened(0.18))
	_torso(ci, c, skin)
	# đai ngọc trai ở eo che chỗ nối đuôi
	for i in 6:
		var p := _at(c, 0.09 + (i % 2) * 0.01, -0.19 + i * 0.07)
		ci.draw_circle(p, c.H * 0.055, PEARL)
		ci.draw_circle(p + Vector2(-1.5, -1.5), c.H * 0.02, Color.WHITE)
	_shells(ci, c)
	# cổ + chuỗi ngọc
	ci.draw_line(_at(c, 0.4, -0.3), _head(c) + Vector2(0, _head_r(c) * 0.6), skin, c.H * 0.16, true)
	for i in 6:
		ci.draw_circle(_at(c, 0.36 + i * 0.01, -0.34 + i * 0.035), c.H * 0.03, PEARL)
	_face(ci, c, skin)
	# tay trước: sải về phía trước theo nhịp bơi
	_arm(ci, c, _at(c, 0.38, -0.28), -0.35 - swing * 0.35, skin)
	_sparkles(ci, c)


## Thân trên: dải cong theo xương sống từ hông lên vai (nghiêng người lên khi bơi), eo thắt, ngực nở, vai tròn,
## viền da tối nhẹ để tách khỏi nền.
static func _torso(ci: CanvasItem, c: Dictionary, skin: Color) -> void:
	var hip := _at(c, 0.07, 0.0)
	var shoulder := _at(c, 0.38, -0.3)
	var spine := shoulder - hip
	var n := spine.orthogonal().normalized() * (1.0 if c.d > 0 else -1.0)
	var top := PackedVector2Array()
	var bottom := PackedVector2Array()
	for i in 13:
		var f := i / 12.0
		# độ rộng nửa thân: hông 0.19H → eo 0.12H → ngực 0.2H → vai 0.17H
		var w: float = c.H * (0.19 - 0.07 * sin(clampf(f / 0.55, 0.0, 1.0) * PI) * (1.0 if f < 0.55 else 0.0) + 0.06 * sin(clampf((f - 0.45) / 0.55, 0.0, 1.0) * PI))
		var p: Vector2 = hip + spine * f + n * sin(f * PI) * c.H * 0.04   # lưng hơi cong
		top.append(p - n * w)
		bottom.append(p + n * w)
	bottom.reverse()
	var outline := top + bottom
	var cols := PackedColorArray()
	for i in outline.size():
		cols.append(skin.lightened(0.12) if i < top.size() else skin.darkened(0.08))
	ci.draw_polygon(outline, cols)
	ci.draw_polyline(outline + PackedVector2Array([outline[0]]), Color(skin.darkened(0.35), 0.6), 1.5, true)
	ci.draw_circle(shoulder, c.H * 0.17, skin.lightened(0.08))


## Áo 2 vỏ sò có gân toả ra.
static func _shells(ci: CanvasItem, c: Dictionary) -> void:
	for i in 2:
		var center := _at(c, 0.29 + i * 0.04, -0.2 + i * 0.07)
		var r: float = c.H * 0.13
		_ellipse(ci, center, r, r * 0.85, SHELL if i == 0 else SHELL_DARK)
		for k in 5:
			var a := PI * (0.15 + 0.175 * k)
			ci.draw_line(center + Vector2(0, r * 0.6), center + Vector2(cos(a) * r * c.d, -sin(a) * r * 0.85), Color(1, 1, 1, 0.45), 1.2, true)


## Cánh tay thon dần, khuỷu cong nhẹ, bàn tay tròn.
static func _arm(ci: CanvasItem, c: Dictionary, shoulder: Vector2, angle: float, col: Color) -> void:
	var upper: float = c.L * 0.09
	var elbow := shoulder + Vector2(c.d * upper, 0).rotated(angle * c.d + c.d * 0.5)
	var hand := elbow + Vector2(c.d * upper, 0).rotated(angle * c.d - c.d * 0.15)
	ci.draw_line(shoulder, elbow, col, c.H * 0.11, true)
	ci.draw_line(elbow, hand, col, c.H * 0.085, true)
	ci.draw_circle(elbow, c.H * 0.05, col)
	ci.draw_circle(hand, c.H * 0.06, col)


static func _face(ci: CanvasItem, c: Dictionary, skin: Color) -> void:
	var head := _head(c)
	var r := _head_r(c)
	var d: float = c.d
	_ellipse(ci, head, r * 0.9, r, skin)
	_ellipse(ci, head + Vector2(-d * r * 0.1, r * 0.25), r * 0.75, r * 0.6, Color(skin.darkened(0.06), 0.5))
	# mắt to: tròng trắng, mống mắt màu ngọc, đồng tử, 2 đốm sáng, hàng mi
	var eye := head + Vector2(d * r * 0.38, r * 0.05)
	_ellipse(ci, eye, r * 0.24, r * 0.3, Color.WHITE)
	_ellipse(ci, eye + Vector2(d * r * 0.05, r * 0.03), r * 0.17, r * 0.24, IRIS)
	_ellipse(ci, eye + Vector2(d * r * 0.06, r * 0.05), r * 0.09, r * 0.13, Color(0.05, 0.1, 0.18))
	ci.draw_circle(eye + Vector2(d * r * 0.0, -r * 0.08), r * 0.07, Color.WHITE)
	ci.draw_circle(eye + Vector2(d * r * 0.12, r * 0.12), r * 0.035, Color.WHITE)
	var lash_from := PI + 0.2 if d > 0 else -0.2
	ci.draw_arc(eye + Vector2(0, r * 0.04), r * 0.28, lash_from, lash_from + PI - 0.4, 10, Color(0.15, 0.05, 0.2), 2.5, true)
	ci.draw_line(eye + Vector2(d * r * 0.26, -r * 0.18), eye + Vector2(d * r * 0.36, -r * 0.26), Color(0.15, 0.05, 0.2), 2.0, true)
	# lông mày, má hồng, môi cười
	ci.draw_arc(eye + Vector2(-d * r * 0.02, -r * 0.42), r * 0.22, PI + 0.5, TAU - 0.5, 8, Color(HAIR_DARK, 0.8), 2.0, true)
	_ellipse(ci, head + Vector2(d * r * 0.42, r * 0.42), r * 0.16, r * 0.09, Color(1.0, 0.5, 0.6, 0.45))
	ci.draw_arc(head + Vector2(d * r * 0.62, r * 0.5), r * 0.13, 0.3, PI - 0.3, 8, LIPS, 2.2, true)
	# tóc mái phủ trán + đỉnh đầu
	var bangs := PackedVector2Array()
	for i in 11:
		var a := PI + PI * i / 10.0
		bangs.append(head + Vector2(cos(a) * r * 0.98, sin(a) * r * 1.02 - r * 0.05))
	for i in 5:   # mép tóc mái răng cưa mềm
		var f := 1.0 - i / 4.0
		bangs.append(head + Vector2(lerpf(-r * 0.9, r * 0.9, f), -r * 0.2 + (r * 0.22 if i % 2 == 0 else 0.0)))
	ci.draw_colored_polygon(bangs, HAIR_LIGHT)
	ci.draw_arc(head + Vector2(-d * r * 0.2, -r * 0.3), r * 0.55, PI * 1.2, PI * 1.6, 8, Color(HAIR_SHINE, 0.6), 3.0, true)
	# hoa sao biển cài tóc
	_star(ci, head + Vector2(-d * r * 0.55, -r * 0.75), r * 0.32, Color("ffd166"), c.t * 0.5)
	ci.draw_circle(head + Vector2(-d * r * 0.55, -r * 0.75), r * 0.1, Color("ff70a6"))


static func _star(ci: CanvasItem, center: Vector2, r: float, col: Color, rot: float) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := rot + TAU * i / 10.0 - PI * 0.5
		pts.append(center + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.45))
	ci.draw_colored_polygon(pts, col)


## Lấp lánh 4 cánh nhấp nháy quanh tiên cá.
static func _sparkles(ci: CanvasItem, c: Dictionary) -> void:
	for i in 4:
		var phase: float = fmod(c.t * 0.8 + i * 0.27, 1.0)
		var a := sin(phase * PI)
		var p := _at(c, -0.2 + i * 0.22, -0.7 + (i % 2) * 1.2) + Vector2(0, -phase * c.H * 0.5)
		var s: float = c.H * 0.14 * a
		ci.draw_line(p - Vector2(s, 0), p + Vector2(s, 0), Color(1, 1, 0.9, a), 2.0, true)
		ci.draw_line(p - Vector2(0, s), p + Vector2(0, s), Color(1, 1, 0.9, a), 2.0, true)
