class_name BackdropLayers
extends RefCounted
## Dựng các lớp môi trường có chiều sâu (parallax theo chuột): xa (núi đá, rừng tảo mờ), đàn cá nền,
## bụi biển trôi, sương nước, tiền cảnh (lá tảo tối sát mép màn). Mỗi lớp là 1 Node2D tự vẽ.

const FAR_PARALLAX := 0.015
const SCHOOL_PARALLAX := 0.03
const FRONT_PARALLAX := 0.06


static func make_far(view: Vector2) -> Node2D:
	var n := _layer(FAR_PARALLAX)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var ridge := PackedVector2Array([Vector2(-100, view.y)])
	for i in 25:
		ridge.append(Vector2(-100 + i * (view.x + 200) / 24.0, view.y - 260 - rng.randf_range(0, 220) - sin(i * 0.7) * 60))
	ridge.append(Vector2(view.x + 100, view.y))
	var kelp := []
	for i in 30:
		kelp.append({"x": rng.randf_range(-60, view.x + 60), "h": rng.randf_range(250, 520), "ph": rng.randf() * TAU})
	n.set_meta("t", 0.0)
	n.draw.connect(func():
		var t: float = n.get_meta("t")
		n.draw_colored_polygon(ridge, Color(0.02, 0.1, 0.2, 0.75))
		for k in kelp:
			var pts := PackedVector2Array()
			for s in 10:
				var f := s / 9.0
				pts.append(Vector2(k.x + sin(t * 0.6 + k.ph + f * 2.5) * 22.0 * f, view.y - 60 - k.h * f))
			n.draw_polyline(pts, Color(0.03, 0.2, 0.25, 0.45), 10.0, true)
	)
	return n


## Đàn cá nhỏ bơi theo bầy ở hậu cảnh: mỗi con bám một điểm lệch quanh tâm đàn, tâm đàn đi theo đường cong.
static func make_school(view: Vector2) -> Node2D:
	var n := _layer(SCHOOL_PARALLAX)
	var members := []
	for i in 26:
		members.append({"off": Vector2(randf_range(-140, 140), randf_range(-60, 60)), "ph": randf() * TAU, "s": randf_range(0.7, 1.2)})
	n.set_meta("t", 0.0)
	n.draw.connect(func():
		var t: float = n.get_meta("t")
		var cycle := fmod(t * 0.045, 1.0)
		var dir := 1.0 if fmod(floor(t * 0.045), 2.0) == 0.0 else -1.0
		var cx := lerpf(-300.0, view.x + 300.0, cycle) if dir > 0.0 else lerpf(view.x + 300.0, -300.0, cycle)
		var center := Vector2(cx, view.y * 0.42 + sin(t * 0.3) * 120.0)
		for m in members:
			var p: Vector2 = center + m.off + Vector2(sin(t * 1.3 + m.ph) * 14.0, cos(t * 1.1 + m.ph) * 10.0)
			var L: float = 18.0 * m.s
			var col := Color(0.55, 0.75, 0.85, 0.35)
			n.draw_set_transform(p, 0.0, Vector2(dir, 1.0))
			n.draw_colored_polygon(PackedVector2Array([Vector2(L * 0.5, 0), Vector2(0, -L * 0.22), Vector2(-L * 0.4, 0), Vector2(0, L * 0.22)]), col)
			n.draw_colored_polygon(PackedVector2Array([Vector2(-L * 0.35, 0), Vector2(-L * 0.7, -L * 0.2 * (1.0 + sin(t * 10.0 + m.ph) * 0.3)), Vector2(-L * 0.7, L * 0.2)]), col)
		n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	)
	return n


## Bụi biển (marine snow): hạt nhỏ trôi xuống chậm, lắc ngang.
static func make_dust(view: Vector2) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.amount = 120
	p.lifetime = 16.0
	p.preprocess = 16.0
	p.position = Vector2(view.x * 0.5, -10.0)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(view.x * 0.55, 10.0)
	p.direction = Vector2(0.2, 1)
	p.spread = 25.0
	p.gravity = Vector2(0, 4)
	p.initial_velocity_min = 15.0
	p.initial_velocity_max = 40.0
	p.scale_amount_min = 1.0
	p.scale_amount_max = 3.0
	p.color = Color(0.85, 0.95, 1.0, 0.35)
	return p


## Sương nước: dải mờ ở đáy và chân trời làm dịu tương phản, tạo cảm giác nước sâu.
static func make_fog(view: Vector2) -> Node2D:
	var n := Node2D.new()
	n.draw.connect(func():
		var steps := 12
		for i in steps:
			var y := view.y * (0.55 + 0.45 * i / steps)
			n.draw_rect(Rect2(0, y, view.x, view.y * 0.45 / steps + 1.0), Color(0.05, 0.2, 0.3, 0.025 * i))
	)
	return n


## Tiền cảnh: lá tảo to, tối, sát hai mép dưới — che bớt cá khi bơi qua tạo chiều sâu.
static func make_front(view: Vector2) -> Node2D:
	var n := _layer(FRONT_PARALLAX)
	var blades := []
	for side in [0.0, 1.0]:
		for i in 5:
			blades.append({"x": (side * view.x) + (1.0 - side * 2.0) * (i * 55.0 + 10.0), "h": randf_range(220, 380),
				"w": randf_range(26, 44), "ph": randf() * TAU})
	n.set_meta("t", 0.0)
	n.draw.connect(func():
		var t: float = n.get_meta("t")
		for b in blades:
			var pts := PackedVector2Array()
			var segs := 8
			for s in segs + 1:
				var f := float(s) / segs
				pts.append(Vector2(b.x + sin(t * 0.9 + b.ph + f * 2.0) * 30.0 * f - b.w * 0.5 * (1.0 - f), view.y + 20 - b.h * f))
			for s in range(segs, -1, -1):
				var f := float(s) / segs
				pts.append(Vector2(b.x + sin(t * 0.9 + b.ph + f * 2.0) * 30.0 * f + b.w * 0.5 * (1.0 - f), view.y + 20 - b.h * f))
			n.draw_colored_polygon(pts, Color(0.01, 0.08, 0.07, 0.92))
	)
	return n


## Cập nhật thời gian + dịch parallax theo vị trí chuột (lệch khỏi tâm màn hình).
static func step(layer: Node2D, delta: float, mouse_offset: Vector2) -> void:
	if layer.has_meta("t"):
		layer.set_meta("t", float(layer.get_meta("t")) + delta)
	if layer.has_meta("parallax"):
		var k: float = layer.get_meta("parallax")
		layer.position = layer.position.lerp(-mouse_offset * k, 0.08)
	layer.queue_redraw()


static func _layer(parallax: float) -> Node2D:
	var n := Node2D.new()
	n.set_meta("parallax", parallax)
	return n
