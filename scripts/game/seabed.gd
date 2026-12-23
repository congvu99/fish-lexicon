extends Node2D
## Đáy biển vẽ bằng code: cát, đá, san hô và rong biển đung đưa (lớp trước nền shader, sau cá).

var _weeds: Array = []
var _corals: Array = []
var _rocks: Array = []
var _t := 0.0
var _size := Vector2(1920, 1080)


func setup(view_size: Vector2) -> void:
	_size = view_size
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	for i in 26:
		_weeds.append({"x": rng.randf() * _size.x, "h": rng.randf_range(90, 260), "phase": rng.randf() * TAU,
			"col": Color(0.08, rng.randf_range(0.35, 0.6), 0.3, 0.9)})
	for i in 9:
		_corals.append({"x": rng.randf() * _size.x, "r": rng.randf_range(18, 40),
			"col": [Color("ff6b6b"), Color("ffa69e"), Color("c77dff"), Color("f9c74f")][i % 4]})
	for i in 7:
		_rocks.append({"x": rng.randf() * _size.x, "w": rng.randf_range(80, 200), "h": rng.randf_range(40, 90)})


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var floor_y := _size.y - 70.0
	for r in _rocks:
		draw_colored_polygon(PackedVector2Array([Vector2(r.x - r.w * 0.5, floor_y + 20), Vector2(r.x - r.w * 0.3, floor_y - r.h),
			Vector2(r.x + r.w * 0.2, floor_y - r.h * 1.1), Vector2(r.x + r.w * 0.5, floor_y + 20)]), Color(0.12, 0.16, 0.22))
	for w in _weeds:
		var pts := PackedVector2Array()
		for k in 9:
			var f := k / 8.0
			pts.append(Vector2(w.x + sin(_t * 1.3 + w.phase + f * 3.0) * 18.0 * f, floor_y + 10 - w.h * f))
		draw_polyline(pts, w.col, 7.0, true)
	for c in _corals:
		for k in 5:
			var a := -PI * 0.5 + (k - 2) * 0.45
			var tip: Vector2 = Vector2(c.x, floor_y) + Vector2(cos(a), sin(a)) * c.r * 2.2
			draw_line(Vector2(c.x, floor_y), tip, c.col, 6.0)
			draw_circle(tip, 7.0, c.col.lightened(0.2))
	var sand := PackedVector2Array([Vector2(0, _size.y)])
	for i in 21:
		var x := _size.x * i / 20.0
		sand.append(Vector2(x, floor_y + sin(i * 1.7) * 10.0))
	sand.append(Vector2(_size.x, _size.y))
	draw_colored_polygon(sand, Color(0.55, 0.48, 0.33))
