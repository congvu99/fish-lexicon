class_name EffectsLayer
extends Node2D
## Hiệu ứng vẽ trực tiếp (nhẹ, không tạo node cho từng hạt): đạn, lưới co giãn, xu xoay lấp lánh, chữ nổi,
## tia nổ, vụ nổ thuỷ quái, mưa xu, chớp sáng toàn màn, rung màn.

signal bullet_hit(bullet: Dictionary, fish: Fish)

const NET_LIFE := 0.9
const COIN_FLY := 0.8
const BEAM_LIFE := 0.4
const RING_LIFE := 0.8

var view_size := Vector2(1920, 1080)
var coin_target := Vector2(150, 60)
var fish_root: Node2D
var shake_target: Node2D

var _bullets: Array = []
var _nets: Array = []
var _coins: Array = []
var _texts: Array = []
var _sparks: Array = []
var _rings: Array = []
var _beams: Array = []
var _bubbles: Array = []
var _shake := 0.0
var _flash := 0.0
var _flash_color := Color.WHITE


## Bắn theo vũ khí. Đạn (lưới, thuỷ lôi): bay, bật tường trái/phải tối đa 2 lần; đạn dẫn (boss) bay thẳng tới cá.
## Tia (laser, sấm sét): trúng ngay con đầu tiên trên đường ngắm (không bật tường).
func fire(weapon: int, from: Vector2, angle: float, color: Color, homing: Fish = null) -> void:
	var w := Weapons.get_weapon(weapon)
	if w.kind == "projectile":
		_bullets.append({"pos": from, "vel": Vector2.from_angle(angle) * float(w.speed), "col": color, "bounces": 0,
			"homing": homing, "life": 3.5, "trail": [], "weapon": weapon, "speed": float(w.speed)})
		return
	var dir := Vector2.from_angle(angle)
	var target: Fish = homing if is_instance_valid(homing) else _ray_hit(from, dir)
	var to := target.global_position if target else _ray_to_edge(from, dir)
	var beam := {"from": from, "to": to, "t": 0.0, "col": color, "weapon": weapon, "chain": []}
	if weapon == Weapons.LIGHTNING and target:
		beam.chain = _chain_targets(target, 3)   # nhánh sét lan sang cá gần: chỉ để nhìn, không tính trúng
	_beams.append(beam)
	if target:
		bullet_hit.emit({"pos": to, "homing": homing, "weapon": weapon}, target)


## Tương thích lối gọi cũ: bắn lưới.
func shoot(from: Vector2, angle: float, color: Color, homing: Fish = null) -> void:
	fire(Weapons.NET, from, angle, color, homing)


## Hiệu ứng trúng đích theo vũ khí; radius là bán kính lưới/vùng nổ.
func impact(weapon: int, at: Vector2, radius: float, color: Color) -> void:
	match weapon:
		Weapons.TORPEDO:
			_rings.append({"pos": at, "t": 0.0, "col": Color("ff9f1c"), "size": radius * 1.4})
			_rings.append({"pos": at, "t": -0.08, "col": Color("ffd166"), "size": radius})
			_burst_sparks(at, 40, Color("ff9f1c"), 700.0)
			_burst_sparks(at, 20, Color("fff3b0"), 450.0)
			_spawn_bubbles(at, 24)
			flash(Color("ff9f1c"), 0.2)
			shake(12.0)
		Weapons.LASER:
			_rings.append({"pos": at, "t": 0.0, "col": Color("ff006e"), "size": radius * 0.9})
			_burst_sparks(at, 30, Color("ff006e"), 600.0)
			_burst_sparks(at, 14, Color.WHITE, 380.0)
			shake(5.0)
		Weapons.LIGHTNING:
			_rings.append({"pos": at, "t": 0.0, "col": Color("9bf6ff"), "size": radius * 1.1})
			_burst_sparks(at, 36, Color("9bf6ff"), 650.0)
			flash(Color("caf0f8"), 0.25)
			shake(8.0)
		_:
			net_burst(at, radius, color)


func net_burst(at: Vector2, radius: float, color: Color) -> void:
	_nets.append({"pos": at, "r": radius, "t": 0.0, "col": color, "spin": randf() * TAU})
	_burst_sparks(at, 18, color, 420.0)


## Vụ nổ lớn (hạ thuỷ quái): vòng sóng xung kích, nhiều tia, chớp trắng.
func explosion(at: Vector2, color: Color) -> void:
	for i in 3:
		_rings.append({"pos": at, "t": -i * 0.12, "col": color, "size": 560.0})
	_burst_sparks(at, 60, color, 900.0)
	_burst_sparks(at, 30, Color.WHITE, 600.0)
	flash(Color.WHITE, 0.7)
	shake(22.0)


func coin_shower(from: Vector2, amount: int) -> void:
	var n := clampi(amount / 5, 3, 24)
	for i in n:
		var mid := from + Vector2(randf_range(-170, 170), randf_range(-240, -60))
		_coins.append({"from": from, "mid": mid, "t": -i * 0.03, "spin": randf() * TAU})


## Mưa xu từ trên trời rơi xuống rồi hút về bộ đếm (thưởng lớn).
func coin_rain(count: int) -> void:
	for i in count:
		var start := Vector2(randf_range(100, view_size.x - 100), randf_range(-300, -40))
		_coins.append({"from": start, "mid": Vector2(start.x + randf_range(-80, 80), randf_range(350, 750)), "t": -i * 0.025,
			"spin": randf() * TAU})


func float_text(at: Vector2, text: String, color: Color, size: int = 40) -> void:
	_texts.append({"pos": at, "text": text, "col": color, "t": 0.0, "size": size})


func shake(strength: float) -> void:
	_shake = maxf(_shake, strength)


func flash(color: Color, strength: float) -> void:
	_flash_color = color
	_flash = maxf(_flash, strength)


func _burst_sparks(at: Vector2, n: int, color: Color, power: float) -> void:
	for i in n:
		_sparks.append({"pos": at, "vel": Vector2.from_angle(randf() * TAU) * randf_range(power * 0.35, power), "t": 0.0,
			"col": color, "size": randf_range(3.0, 7.0)})


func _process(delta: float) -> void:
	_step_bullets(delta)
	for n in _nets:
		n.t += delta
	_nets = _nets.filter(func(n): return n.t < NET_LIFE)
	for r in _rings:
		r.t += delta
	_rings = _rings.filter(func(r): return r.t < RING_LIFE)
	for b in _beams:
		b.t += delta
	_beams = _beams.filter(func(b): return b.t < BEAM_LIFE)
	for u in _bubbles:
		u.t += delta
		u.pos += u.vel * delta
		u.vel.y -= 260.0 * delta
	_bubbles = _bubbles.filter(func(u): return u.t < 1.2)
	for s in _sparks:
		s.t += delta
		s.pos += s.vel * delta
		s.vel *= 0.92
	_sparks = _sparks.filter(func(s): return s.t < 0.7)
	for c in _coins:
		c.t += delta / COIN_FLY
		c.spin += delta * 9.0
	_coins = _coins.filter(func(c): return c.t < 1.0)
	for t in _texts:
		t.t += delta
		t.pos.y -= 70.0 * delta
	_texts = _texts.filter(func(t): return t.t < 1.2)
	_shake = move_toward(_shake, 0.0, delta * 40.0)
	_flash = move_toward(_flash, 0.0, delta * 2.5)
	if shake_target:
		shake_target.position = Vector2(randf_range(-_shake, _shake), randf_range(-_shake, _shake))
	queue_redraw()


func _step_bullets(delta: float) -> void:
	var keep := []
	for b in _bullets:
		b.life -= delta
		b.trail.push_front(b.pos)
		if b.trail.size() > 8:
			b.trail.pop_back()
		var homing: Fish = b.homing if is_instance_valid(b.homing) else null
		if homing:
			b.vel = (homing.global_position - b.pos).normalized() * maxf(b.speed, 1100.0)
		if b.weapon == Weapons.TORPEDO and randf() < 0.6:
			_spawn_bubbles(b.pos - b.vel.normalized() * 30.0, 1)
		b.pos += b.vel * delta
		if not homing and (b.pos.x < 0.0 or b.pos.x > view_size.x) and b.bounces < 2:
			b.vel.x = -b.vel.x
			b.bounces += 1
			b.pos.x = clampf(b.pos.x, 0.0, view_size.x)
		var hit := _find_hit(b, homing)
		if hit:
			bullet_hit.emit(b, hit)
		elif b.life > 0.0 and b.pos.y > -40.0 and b.pos.x > -40.0 and b.pos.x < view_size.x + 40.0:
			keep.append(b)
	_bullets = keep


func _find_hit(b: Dictionary, homing: Fish) -> Fish:
	if homing:
		return homing if b.pos.distance_to(homing.global_position) < homing.hit_radius() else null
	if fish_root == null:
		return null
	for f in fish_root.get_children():
		if f is Fish and f.word_id != "" and not f.caught and b.pos.distance_to(f.global_position) < f.hit_radius():
			return f
	return null


func _draw() -> void:
	_draw_bullets()
	_draw_beams()
	_draw_nets()
	for r in _rings:
		if r.t < 0.0:
			continue
		var k: float = r.t / RING_LIFE
		draw_arc(r.pos, 30.0 + (r.size - 30.0) * ease(k, 0.4), 0.0, TAU, 64, Color(r.col, 1.0 - k), 14.0 * (1.0 - k) + 2.0)
	for u in _bubbles:
		var a: float = 1.0 - u.t / 1.2
		draw_arc(u.pos, u.r, 0.0, TAU, 12, Color(0.85, 0.95, 1.0, 0.7 * a), 2.0)
		draw_circle(u.pos + Vector2(-u.r * 0.3, -u.r * 0.3), u.r * 0.25, Color(1, 1, 1, 0.6 * a))
	for s in _sparks:
		var a: float = 1.0 - s.t / 0.7
		draw_line(s.pos, s.pos - s.vel * 0.03, Color(s.col, a), s.size * a)
	_draw_coins()
	_draw_texts()
	if _flash > 0.0:
		draw_rect(Rect2(Vector2(-50, -50), view_size + Vector2(100, 100)), Color(_flash_color, _flash * 0.6))


func _draw_bullets() -> void:
	for b in _bullets:
		if b.weapon == Weapons.TORPEDO:
			_draw_torpedo(b)
			continue
		var n: int = b.trail.size()
		for i in n:
			var k := 1.0 - float(i) / n
			draw_circle(b.trail[i], 10.0 * k, Color(b.col, 0.35 * k))
		draw_circle(b.pos, 24.0, Color(b.col, 0.18))
		draw_circle(b.pos, 11.0, b.col)
		draw_circle(b.pos, 5.0, Color.WHITE)


## Lưới: nở nhanh có nảy (lò xo tắt dần), mắt lưới dạng lưới ô vuông cắt theo vòng tròn, nút thắt ở giao điểm.
func _draw_nets() -> void:
	for n in _nets:
		var k: float = n.t / NET_LIFE
		var grow := 1.0 - exp(-k * 9.0)
		var wobble := 1.0 + 0.12 * sin(k * 28.0) * exp(-k * 5.0)
		var r: float = n.r * grow * wobble
		var alpha := 1.0 - smoothstep(0.55, 1.0, k)
		var col := Color(n.col, alpha)
		var step := maxf(r / 4.0, 8.0)
		var rot := Transform2D(n.spin, Vector2.ZERO)
		draw_circle(n.pos, r, Color(n.col, 0.08 * alpha))
		for i in range(-4, 5):
			var off := i * step
			if absf(off) >= r:
				continue
			var half := sqrt(r * r - off * off)
			draw_line(n.pos + rot * Vector2(off, -half), n.pos + rot * Vector2(off, half), Color(col, alpha * 0.75), 2.0)
			draw_line(n.pos + rot * Vector2(-half, off), n.pos + rot * Vector2(half, off), Color(col, alpha * 0.75), 2.0)
			for j in range(-4, 5):
				var knot := Vector2(off, j * step)
				if knot.length() < r:
					draw_circle(n.pos + rot * knot, 2.6, col)
		draw_arc(n.pos, r, 0.0, TAU, 48, col, 5.0)
		draw_arc(n.pos, r + 4.0, 0.0, TAU, 48, Color(1, 1, 1, 0.35 * alpha), 2.0)


## Xu: bay theo đường cong bezier về bộ đếm, xoay quanh trục đứng (co bề ngang), có viền và tia lấp lánh.
func _draw_coins() -> void:
	for c in _coins:
		if c.t < 0.0:
			continue
		var t: float = c.t
		var p: Vector2 = c.from.lerp(c.mid, t).lerp(c.mid.lerp(coin_target, t), t)
		var face := cos(c.spin)
		var w := maxf(absf(face), 0.12)
		draw_set_transform(p, 0.0, Vector2(w, 1.0))
		draw_circle(Vector2.ZERO, 15.0, Color("b86e00"))
		draw_circle(Vector2.ZERO, 13.0, Color("f4a300") if face > 0.0 else Color("e09000"))
		draw_circle(Vector2.ZERO, 9.0, Color("ffd60a"))
		draw_circle(Vector2(-4, -4), 3.5, Color(1, 1, 1, 0.8))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var tw := 0.5 + 0.5 * sin(c.spin * 1.7)
		if tw > 0.85:
			var s := 14.0 * (tw - 0.85) / 0.15
			draw_line(p + Vector2(-s, 0), p + Vector2(s, 0), Color(1, 1, 0.9, 0.9), 2.0)
			draw_line(p + Vector2(0, -s), p + Vector2(0, s), Color(1, 1, 0.9, 0.9), 2.0)


func _draw_texts() -> void:
	var font := ThemeDB.fallback_font
	for t in _texts:
		var a: float = 1.0 - t.t / 1.2
		var scale := 1.0 + 2.0 * maxf(0.0, 0.2 - t.t)
		draw_set_transform(t.pos, 0.0, Vector2(scale, scale))
		draw_string_outline(font, Vector2(-200, 0), t.text, HORIZONTAL_ALIGNMENT_CENTER, 400, t.size, 10, Color(0, 0, 0, a * 0.8))
		draw_string(font, Vector2(-200, 0), t.text, HORIZONTAL_ALIGNMENT_CENTER, 400, t.size, Color(t.col, a))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Thuỷ lôi: thân trụ kim loại, mũi đỏ, cánh đuôi, chân vịt xoay và lửa đẩy phía sau.
func _draw_torpedo(b: Dictionary) -> void:
	var dir: Vector2 = b.vel.normalized() * 1.5   # thuỷ lôi vẽ to gấp rưỡi kích thước gốc
	var side := dir.orthogonal()
	var p: Vector2 = b.pos
	draw_circle(p, 50.0, Color(b.col, 0.14))
	for i in b.trail.size():   # vệt lửa nóng phía sau
		var k: float = 1.0 - float(i) / b.trail.size()
		draw_circle(b.trail[i] - dir * 40.0, 12.0 * k, Color(b.col, 0.4 * k))
	var body := PackedVector2Array([p + dir * 26.0 + side * 9.0, p - dir * 26.0 + side * 9.0, p - dir * 26.0 - side * 9.0, p + dir * 26.0 - side * 9.0])
	draw_polygon(body, PackedColorArray([Color(0.75, 0.8, 0.88), Color(0.45, 0.5, 0.6), Color(0.25, 0.3, 0.38), Color(0.55, 0.6, 0.7)]))
	draw_circle(p + dir * 26.0, 13.5, Color("d62828"))
	draw_line(p + dir * 6.0 + side * 9.0, p + dir * 6.0 - side * 9.0, Color("ffd166"), 3.0)
	for s in [-1.0, 1.0]:
		draw_colored_polygon(PackedVector2Array([p - dir * 18.0 + side * 9.0 * s, p - dir * 30.0 + side * 18.0 * s, p - dir * 30.0 + side * 9.0 * s]), Color(0.3, 0.35, 0.45))
	var spin := sin(Time.get_ticks_msec() * 0.05)
	draw_line(p - dir * 31.0 + side * 8.0 * spin, p - dir * 31.0 - side * 8.0 * spin, Color(0.9, 0.9, 1.0), 3.0)
	var flame := p - dir * (38.0 + randf() * 8.0)
	draw_circle(flame, 14.0, Color(b.col, 0.8))
	draw_circle(flame, 7.0, Color(1, 1, 0.85, 0.95))


func _draw_beams() -> void:
	for b in _beams:
		var k: float = b.t / BEAM_LIFE
		var a := 1.0 - k
		if b.weapon == Weapons.LIGHTNING:
			_draw_bolt(b.from, b.to, b.col, a, 7.0)
			for c in b.chain:
				if is_instance_valid(c):
					_draw_bolt(b.to, c.global_position, b.col, a * 0.8, 3.5)
			continue
		var w := 26.0 * (1.0 - k * 0.7)
		draw_line(b.from, b.to, Color(b.col, 0.18 * a), w * 2.2)
		draw_line(b.from, b.to, Color(b.col, 0.6 * a), w)
		draw_line(b.from, b.to, Color(1, 1, 1, 0.95 * a), w * 0.35)
		draw_circle(b.to, w * 1.3, Color(b.col, 0.5 * a))
		draw_circle(b.from, w * 0.9, Color(1, 1, 1, 0.8 * a))


## Tia sét zíc zắc, vẽ lại ngẫu nhiên mỗi khung hình nên trông như đang giật.
func _draw_bolt(from: Vector2, to: Vector2, col: Color, a: float, width: float) -> void:
	var dir := to - from
	var side := dir.orthogonal().normalized()
	var pts := PackedVector2Array([from])
	var n := maxi(4, int(dir.length() / 40.0))
	for i in range(1, n):
		pts.append(from + dir * (float(i) / n) + side * randf_range(-28.0, 28.0))
	pts.append(to)
	draw_polyline(pts, Color(col, 0.25 * a), width * 3.0)
	draw_polyline(pts, Color(col, 0.85 * a), width)
	draw_polyline(pts, Color(1, 1, 1, a), width * 0.35)


func _spawn_bubbles(at: Vector2, n: int) -> void:
	for i in n:
		_bubbles.append({"pos": at + Vector2(randf_range(-10, 10), randf_range(-10, 10)), "t": 0.0, "r": randf_range(3.0, 9.0),
			"vel": Vector2(randf_range(-160, 160), randf_range(-200, 60))})


func _catchable(f: Node) -> bool:
	return f is Fish and f.word_id != "" and not f.caught


## Con cá mang từ đầu tiên nằm trên tia (khoảng cách vuông góc < bán kính trúng).
func _ray_hit(from: Vector2, dir: Vector2) -> Fish:
	if fish_root == null:
		return null
	var best: Fish = null
	var best_t := INF
	for f in fish_root.get_children():
		if not _catchable(f):
			continue
		var rel: Vector2 = f.global_position - from
		var t := rel.dot(dir)
		if t > 0.0 and t < best_t and absf(rel.cross(dir)) < f.hit_radius():
			best = f
			best_t = t
	return best


func _ray_to_edge(from: Vector2, dir: Vector2) -> Vector2:
	var t := INF
	if dir.y < 0.0:
		t = minf(t, -from.y / dir.y)
	if dir.x > 0.0:
		t = minf(t, (view_size.x - from.x) / dir.x)
	elif dir.x < 0.0:
		t = minf(t, -from.x / dir.x)
	return from + dir * minf(t, 3000.0)


func _chain_targets(origin: Fish, n: int) -> Array:
	var others := fish_root.get_children().filter(func(f): return f != origin and f is Fish and not f.caught)
	others.sort_custom(func(a, b): return a.global_position.distance_to(origin.global_position) < b.global_position.distance_to(origin.global_position))
	return others.slice(0, n).filter(func(f): return f.global_position.distance_to(origin.global_position) < 600.0)
