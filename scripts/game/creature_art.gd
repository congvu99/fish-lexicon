class_name CreatureArt
extends RefCounted
## Vẽ các loại sinh vật theo kind, chia 3 lớp như Fish: back (sau thân), body (thân có UV cho shader vảy/ánh kim),
## front (chi tiết phía trước). c = {L, H, d, t, swim, sp, boss}: dài, cao, hướng (±1), thời gian, nhịp bơi, loài.
## UV thân: x = 1 ở đầu, 0 ở đuôi; y = 0 lưng, 1 bụng. uv.x > 0.8 thì shader không vẽ vảy (da trơn).

const SMOOTH_SKIN_U := 0.9   # đặt uv.x cố định để shader bỏ vảy (cá mập, cá heo, cá voi, bạch tuộc, sứa)


static func bend(c: Dictionary, xr: float) -> float:
	var tail_weight := clampf(0.5 - xr, 0.0, 1.0)
	return sin(c.t * c.swim - xr * 4.0) * c.H * 0.08 * tail_weight


static func sway(c: Dictionary) -> float:
	return sin(c.t * c.swim) * 0.35


static func _at(c: Dictionary, xr: float, yr: float) -> Vector2:
	return Vector2(c.d * xr * c.L, yr * c.H + bend(c, xr))


# ================= LỚP SAU =================

static func draw_back(ci: CanvasItem, c: Dictionary) -> void:
	match str(c.sp.kind):
		"shark":
			_crescent_tail(ci, c, 0.75, 0.45)
			_fin(ci, c, [Vector2(-0.02, -0.36), Vector2(0.1, -1.05), Vector2(0.2, -0.32)], c.sp.fin)   # vây lưng cao
		"dolphin":
			_flukes(ci, c)
			_fin(ci, c, [Vector2(-0.08, -0.4), Vector2(-0.06, -0.75), Vector2(-0.12, -0.98), Vector2(0.04, -0.7), Vector2(0.12, -0.42)], c.sp.fin)
		"whale":
			_flukes(ci, c)
			_fin(ci, c, [Vector2(-0.25, -0.32), Vector2(-0.2, -0.5), Vector2(-0.12, -0.3)], c.sp.fin)
			_spout(ci, c)
		"octopus":
			_tentacles(ci, c)
		"mermaid":
			MermaidArt.draw_back(ci, c)
		"jelly":
			_jelly_tentacles(ci, c)
		_:
			_fish_tail(ci, c)
			_fin(ci, c, [Vector2(-0.18, -0.4), Vector2(0.02, -0.85 - sway(c) * 0.1), Vector2(0.2, -0.38)], c.sp.fin)


# ================= LỚP THÂN =================

static func draw_body(ci: CanvasItem, c: Dictionary) -> void:
	match str(c.sp.kind):
		"shark":
			_profile(ci, c, func(x): return 0.42 * pow(sin(PI * pow(x + 0.5, 0.85)), 0.9),
				func(x): return 0.36 * pow(sin(PI * pow(x + 0.5, 0.75)), 1.1), SMOOTH_SKIN_U)
		"dolphin":
			# đầu tròn (melon) rồi thu về mõm dài
			_profile(ci, c, func(x): return lerpf(0.42, 0.1, smoothstep(0.28, 0.42, x)) * pow(sin(PI * clampf((x + 0.5) / 0.95, 0.0, 1.0)), 0.6) if x < 0.42 else 0.09,
				func(x): return 0.42 * pow(sin(PI * clampf((x + 0.5) / 1.0, 0.0, 1.0)), 0.9), SMOOTH_SKIN_U)
		"whale":
			_profile(ci, c, func(x): return 0.5 * pow(sin(PI * pow(x + 0.5, 0.6)), 0.7),
				func(x): return 0.55 * pow(sin(PI * pow(x + 0.5, 0.55)), 0.8), SMOOTH_SKIN_U)
		"octopus":
			_mantle(ci, c)
		"mermaid":
			MermaidArt.draw_body(ci, c)
		"jelly":
			_jelly_bell(ci, c)
		_:
			_ellipse_body(ci, c)


# ================= LỚP TRƯỚC =================

static func draw_front(ci: CanvasItem, c: Dictionary) -> void:
	var sp: Dictionary = c.sp
	match str(sp.kind):
		"shark":
			for i in 3:   # khe mang
				var x := 0.2 - i * 0.04
				ci.draw_line(_at(c, x, -0.12), _at(c, x - 0.015, 0.12), Color(0.1, 0.15, 0.2, 0.6), 2.0)
			_fin(ci, c, [Vector2(0.08, 0.15), Vector2(-0.12, 0.75 + sway(c) * 0.3), Vector2(0.0, 0.2)], (sp.fin as Color).darkened(0.1))
			ci.draw_line(_at(c, 0.47, 0.12), _at(c, 0.33, 0.2), Color(0.15, 0.1, 0.12, 0.8), 2.5)   # miệng
			_eye(ci, c, Vector2(0.36, -0.1), 0.055, Color(0.05, 0.05, 0.08))
		"dolphin":
			_fin(ci, c, [Vector2(0.18, 0.18), Vector2(0.02, 0.7 + sway(c) * 0.3), Vector2(0.12, 0.22)], sp.fin)
			ci.draw_polyline(PackedVector2Array([_at(c, 0.49, 0.06), _at(c, 0.42, 0.1), _at(c, 0.36, 0.08)]), Color(0.1, 0.2, 0.3, 0.8), 2.5)   # miệng cười
			ci.draw_line(_at(c, 0.3, -0.05), _at(c, -0.3, 0.05), Color(1, 1, 1, 0.18), c.H * 0.12)   # sọc sáng sườn
			_eye(ci, c, Vector2(0.33, -0.06), 0.06, Color(0.04, 0.06, 0.1))
		"whale":
			for i in 6:   # rãnh họng
				var y := 0.18 + i * 0.05
				ci.draw_line(_at(c, 0.4, y), _at(c, 0.05, y + 0.02), Color(sp.stripe, 0.5), 2.0)
			_fin(ci, c, [Vector2(0.15, 0.2), Vector2(-0.1, 0.95 + sway(c) * 0.3), Vector2(0.05, 0.25)], sp.fin)
			_eye(ci, c, Vector2(0.3, 0.08), 0.03, Color(0.03, 0.04, 0.08))
		"octopus":
			var big := 0.075 if c.boss else 0.06
			var pupil := Color(1.0, 0.15, 0.3) if c.boss else Color(0.05, 0.05, 0.1)
			_eye(ci, c, Vector2(0.24, 0.12), big, pupil)
			_eye(ci, c, Vector2(0.36, 0.14), big * 0.85, pupil)
			for i in 5:   # đốm da
				ci.draw_circle(_at(c, -0.05 + i * 0.07, -0.35 + (i % 2) * 0.1), c.H * 0.035, Color(sp.stripe, 0.35))
		"mermaid":
			MermaidArt.draw_front(ci, c)
		"jelly":
			for i in 4:
				ci.draw_arc(_at(c, 0.0, -0.05), c.L * (0.1 + i * 0.06), PI * 1.1, PI * 1.9, 12, Color(1, 1, 1, 0.25), 2.0)
		_:
			for s in int(sp.stripes):
				var xr := 0.25 - 0.2 * s
				ci.draw_line(_at(c, xr, -0.42), _at(c, xr - 0.02, 0.42), Color(sp.stripe, 0.8), maxf(3.0, c.H * 0.12))
			_fin(ci, c, [Vector2(0.05, 0.12), Vector2(-0.15, 0.45 + sway(c) * 0.5), Vector2(0.02, 0.26)], Color(sp.fin, 0.85))
			_eye(ci, c, Vector2(0.31, -0.1), 0.1 * c.H / c.L * 1.8, Color(0.04, 0.05, 0.12))


# ================= Thành phần dùng chung =================

## Thân vẽ theo biên trên/dưới trong khoảng x ∈ [x0, x1]. Đầu mút chung 1 điểm, giữa có độ dày tối thiểu
## để đa giác không suy biến (Godot không tam giác hoá được polygon có điểm trùng).
static func _profile(ci: CanvasItem, c: Dictionary, top: Callable, bottom: Callable, u_fixed: float, x0: float = -0.5, x1: float = 0.5) -> void:
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	var n := 24
	for i in n + 1:
		var x := lerpf(x0, x1, float(i) / n)
		var h: float = 0.0 if i == 0 or i == n else maxf(float(top.call(x)), 0.015)
		_profile_point(c, x, -h, u_fixed, pts, cols, uvs)
	for i in range(n - 1, 0, -1):
		var x := lerpf(x0, x1, float(i) / n)
		_profile_point(c, x, maxf(float(bottom.call(x)), 0.015), u_fixed, pts, cols, uvs)
	ci.draw_polygon(pts, cols, uvs)


static func _profile_point(c: Dictionary, xr: float, yr: float, u_fixed: float, pts: PackedVector2Array, cols: PackedColorArray, uvs: PackedVector2Array) -> void:
	pts.append(_at(c, xr, yr))
	cols.append((c.sp.body as Color).lerp(c.sp.belly, smoothstep(-0.1, 0.35, yr)))
	uvs.append(Vector2(u_fixed if u_fixed > 0.0 else xr + 0.5, clampf(0.5 + yr, 0.0, 1.0)))


static func _ellipse_body(ci: CanvasItem, c: Dictionary) -> void:
	_profile(ci, c, func(x): return 0.5 * sqrt(maxf(0.0, 1.0 - 4.0 * x * x)), func(x): return 0.5 * sqrt(maxf(0.0, 1.0 - 4.0 * x * x)), -1.0)


static func _fin(ci: CanvasItem, c: Dictionary, rel: Array, col: Color) -> void:
	var pts := PackedVector2Array()
	for p in rel:
		pts.append(_at(c, p.x, p.y))
	ci.draw_colored_polygon(pts, col)


static func _eye(ci: CanvasItem, c: Dictionary, rel: Vector2, r_ratio: float, pupil: Color) -> void:
	var e := _at(c, rel.x, rel.y)
	var r: float = c.H * r_ratio * 2.0
	ci.draw_circle(e, r * 1.15, Color(0, 0, 0, 0.3))
	ci.draw_circle(e, r, Color(0.97, 0.98, 1.0))
	ci.draw_circle(e + Vector2(c.d * r * 0.25, 0), r * 0.6, pupil)
	ci.draw_circle(e + Vector2(c.d * r * 0.45, -r * 0.35), r * 0.22, Color.WHITE)


static func _fish_tail(ci: CanvasItem, c: Dictionary) -> void:
	var root := _at(c, -0.45, 0.0)
	var rot: float = sway(c) * c.d
	var tip_a := root + Vector2(-c.d * c.L * 0.38, -c.H * 0.6).rotated(rot)
	var tip_b := root + Vector2(-c.d * c.L * 0.38, c.H * 0.6).rotated(rot)
	var notch := root + Vector2(-c.d * c.L * 0.2, 0).rotated(rot)
	var fin: Color = c.sp.fin
	ci.draw_polygon(PackedVector2Array([root, tip_a, notch, tip_b]),
		PackedColorArray([fin.darkened(0.25), Color(fin, 0.85), fin.lightened(0.1), Color(fin, 0.85)]))
	for k in 4:
		ci.draw_line(root, tip_a.lerp(tip_b, (k + 1) / 5.0), Color(fin.darkened(0.35), 0.5), 1.5)


## Đuôi lưỡi liềm (cá mập): thuỳ trên dài hơn thuỳ dưới.
static func _crescent_tail(ci: CanvasItem, c: Dictionary, upper: float, lower: float) -> void:
	var root := _at(c, -0.47, -0.02)
	var rot: float = sway(c) * c.d * 0.8
	var up := root + Vector2(-c.d * c.L * 0.2, -c.H * upper * 1.6).rotated(rot)
	var low := root + Vector2(-c.d * c.L * 0.14, c.H * lower * 1.6).rotated(rot)
	var mid := root + Vector2(-c.d * c.L * 0.06, 0).rotated(rot)
	ci.draw_colored_polygon(PackedVector2Array([root + Vector2(0, -c.H * 0.08), up, mid, low, root + Vector2(0, c.H * 0.08)]), c.sp.fin)


## Vây đuôi nằm ngang (cá heo, cá voi): nhìn ngang là phiến dẹt chĩa ra sau, đập lên xuống
## (khác đuôi dựng đứng của cá mập).
static func _flukes(ci: CanvasItem, c: Dictionary) -> void:
	var flap: float = sin(c.t * c.swim) * c.H * 0.4
	var root := _at(c, -0.46, 0.0)
	var tip := root + Vector2(-c.d * c.L * 0.2, flap)
	var mid := root.lerp(tip, 0.5)
	var thick: float = c.H * 0.16
	var fin: Color = c.sp.fin
	ci.draw_polygon(PackedVector2Array([root + Vector2(0, -c.H * 0.08), mid + Vector2(0, -thick), tip + Vector2(0, -thick * 0.4),
		tip + Vector2(c.d * c.L * 0.03, 0), tip + Vector2(0, thick * 0.6), mid + Vector2(0, thick * 0.8), root + Vector2(0, c.H * 0.08)]),
		PackedColorArray([fin, fin.lightened(0.15), fin.lightened(0.1), fin, fin.darkened(0.2), fin.darkened(0.25), fin]))


## Cá voi phun nước định kỳ từ lỗ thở.
static func _spout(ci: CanvasItem, c: Dictionary) -> void:
	var phase := fmod(c.t, 7.0)
	if phase > 1.6:
		return
	var base := _at(c, 0.2, -0.5)
	for i in 14:
		var k := float(i) / 14.0
		var h := phase / 1.6
		var p := base + Vector2(sin(i * 2.3) * c.H * 0.35 * k * h, -c.H * 1.4 * h * (0.4 + k))
		ci.draw_circle(p, c.H * 0.06 * (1.0 - k * 0.5), Color(0.85, 0.95, 1.0, 0.55 * (1.0 - h * 0.6)))


## Thân bạch tuộc (đầu túi) ở phía trước, xúc tu kéo theo phía sau.
static func _mantle(ci: CanvasItem, c: Dictionary) -> void:
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	var pulse := 1.0 + 0.05 * sin(c.t * 3.0)
	for i in 32:
		var a := TAU * i / 32.0
		var rx := 0.34 * pulse * (1.0 + 0.3 * maxf(0.0, -cos(a)))   # túi phình về phía sau-trên
		var xr := 0.12 + cos(a) * rx
		var yr := -0.1 + sin(a) * 0.42 * pulse - 0.12 * maxf(0.0, -cos(a))
		pts.append(Vector2(c.d * xr * c.L, yr * c.H))
		cols.append((c.sp.body as Color).lerp(c.sp.belly, smoothstep(-0.3, 0.4, yr)))
		uvs.append(Vector2(SMOOTH_SKIN_U, clampf(0.5 + yr, 0.0, 1.0)))
	ci.draw_polygon(pts, cols, uvs)


static func _tentacles(ci: CanvasItem, c: Dictionary) -> void:
	for k in 8:
		var base := Vector2(c.d * c.L * (0.05 + (k % 4) * 0.04), c.H * (0.15 + (k / 4) * 0.06))
		var pts := PackedVector2Array()
		var segs := 12
		var length: float = c.L * (0.75 + (k % 3) * 0.12)
		for s in segs + 1:
			var f := float(s) / segs
			var wave: float = sin(c.t * 4.0 + k * 0.9 - f * 5.0) * c.H * 0.18 * f
			pts.append(base + Vector2(-c.d * length * f, (k - 3.5) * c.H * 0.06 * f + wave + c.H * 0.25 * f))
		var col: Color = (c.sp.fin as Color).lerp(c.sp.body, float(k) / 8.0)
		for s in segs:
			var w: float = c.H * 0.17 * (1.0 - float(s) / segs) + 2.5
			ci.draw_line(pts[s], pts[s + 1], col, w, true)
			if s % 2 == 0:
				ci.draw_circle(pts[s] + Vector2(0, w * 0.35), w * 0.22, Color(c.sp.belly, 0.8))   # giác hút


static func _jelly_bell(ci: CanvasItem, c: Dictionary) -> void:
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	var pulse := 1.0 + 0.12 * sin(c.t * 3.5)
	for i in 25:
		var a := PI + PI * i / 24.0
		var xr := cos(a) * 0.5 * pulse
		var yr := sin(a) * 0.45 / pulse
		pts.append(Vector2(xr * c.L, yr * c.H))
		cols.append(Color(c.sp.body, 0.75).lerp(Color(c.sp.belly, 0.55), -yr))
		uvs.append(Vector2(SMOOTH_SKIN_U, 0.5 + yr))
	for i in 9:   # mép chuông lượn sóng
		var xr := 0.5 * pulse - i * pulse / 8.0
		pts.append(Vector2(xr * c.L, c.H * (0.04 + 0.04 * sin(i * 1.7 + c.t * 5.0))))
		cols.append(Color(c.sp.belly, 0.6))
		uvs.append(Vector2(SMOOTH_SKIN_U, 0.55))
	ci.draw_polygon(pts, cols, uvs)


static func _jelly_tentacles(ci: CanvasItem, c: Dictionary) -> void:
	ci.draw_circle(Vector2(0, -c.H * 0.15), c.L * 0.7, Color(c.sp.body, 0.08))   # quầng phát quang
	for k in 7:
		var x: float = (k - 3) * c.L * 0.12
		var pts := PackedVector2Array()
		for s in 11:
			var f := s / 10.0
			pts.append(Vector2(x + sin(c.t * 2.5 + k + f * 5.0) * c.L * 0.08 * f - c.d * c.L * 0.25 * f, c.H * (0.05 + 1.1 * f)))
		ci.draw_polyline(pts, Color(c.sp.fin, 0.6), 3.0 if k % 2 == 0 else 1.6, true)
