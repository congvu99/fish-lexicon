class_name Fish
extends Node2D
## Một con cá mang từ, vẽ 3 lớp: sau (bóng đổ, quầng sáng, đuôi, vây lưng) → thân (shader vảy ánh kim, uốn lượn)
## → trước (sọc, vây ngực, mắt). Bơi theo đường cong sin.
## Không tự quyết đúng/sai: GameController đọc word_id khi đạn trúng.

signal left_screen(fish: Fish)

const BOSS_SPECIES := -1

var word_id: String = ""          # "" = cá trang trí, đạn đi xuyên
var label_text: String = ""
var species: int = 0
var base_size: float = 70.0
var speed: float = 120.0
var direction: float = 1.0        # 1 = bơi sang phải
var is_boss: bool = false
var caught: bool = false
var revealed: bool = false        # lộ đáp án: nhấp nháy viền vàng

var _t: float = 0.0
var _wave_amp: float = 30.0
var _wave_freq: float = 1.2
var _base_y: float = 0.0
var _flee: bool = false
var _label: Label
var _view_w: float = 1920.0
var _entry_boost: float = 1.0     # thuỷ quái lao vào nhanh rồi chậm dần
var _body: Node2D
var _front: Node2D
var body_material: ShaderMaterial   # dùng chung giữa các con cá, do GameController tạo (make_materials)


func setup(id: String, text: String, species_index: int, start: Vector2, dir: float, spd: float, size: float, view_width: float) -> void:
	word_id = id
	label_text = text
	species = species_index
	position = start
	_base_y = start.y
	direction = dir
	speed = spd * float(FishSpecies.get_species(species_index).speed)
	var sp := FishSpecies.get_species(species_index)
	base_size = size * float(sp.scale)
	_view_w = view_width
	is_boss = species_index == BOSS_SPECIES
	_wave_amp = randf_range(12.0, 35.0)
	_wave_freq = randf_range(0.6, 1.4)
	_t = randf() * TAU


func _ready() -> void:
	_body = Node2D.new()
	_body.material = body_material
	_body.draw.connect(_draw_body)
	add_child(_body)
	_front = Node2D.new()
	_front.draw.connect(_draw_front)
	add_child(_front)
	if label_text == "":
		return
	_label = Label.new()
	_label.text = label_text
	_label.add_theme_font_size_override("font_size", 34 if is_boss else 26)
	_label.add_theme_color_override("font_color", Color.WHITE)
	_label.add_theme_color_override("font_outline_color", Color(0.02, 0.08, 0.15, 0.95))
	_label.add_theme_constant_override("outline_size", 10)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_label)
	_place_label()


## 2 material thân cá [thường, thuỷ quái]: tạo 1 lần rồi dùng chung, không tạo shader mới mỗi lần sinh cá.
static func make_materials() -> Array:
	var shader: Shader = load("res://shaders/fish_body.gdshader")
	var normal := ShaderMaterial.new()
	normal.shader = shader
	var boss := ShaderMaterial.new()
	boss.shader = shader
	boss.set_shader_parameter("glow_amount", 0.18)
	boss.set_shader_parameter("sheen_speed", 0.7)
	return [normal, boss]


func set_label(text: String, color: Color) -> void:
	if _label:
		_label.text = text
		_label.add_theme_color_override("font_color", color)
		_place_label()


func hit_radius() -> float:
	var sp := FishSpecies.get_species(species)
	return base_size * maxf(float(sp.len), float(sp.h)) * 0.5


func flee() -> void:
	_flee = true
	speed *= 3.0


func set_entry_boost(mult: float) -> void:
	_entry_boost = mult


func _place_label() -> void:
	_label.reset_size()
	var sp := FishSpecies.get_species(species)
	_label.position = Vector2(-_label.size.x * 0.5, -base_size * float(sp.h) * 0.95 - 12.0 - _label.size.y)


func _process(delta: float) -> void:
	_t += delta
	_entry_boost = move_toward(_entry_boost, 1.0, delta * 2.5)
	if not caught:
		position.x += direction * speed * _entry_boost * delta
		position.y = _base_y + sin(_t * _wave_freq) * _wave_amp + (_t * -60.0 if _flee else 0.0)
		var margin := base_size * 2.5
		if (direction > 0.0 and position.x > _view_w + margin) or (direction < 0.0 and position.x < -margin):
			left_screen.emit(self)
			queue_free()
			return
	queue_redraw()
	_body.queue_redraw()
	_front.queue_redraw()


func _swim_rate() -> float:
	return 30.0 if caught else 9.0 + speed * _entry_boost * 0.02


func _ctx() -> Dictionary:
	var sp := FishSpecies.get_species(species)
	return {"L": base_size * float(sp.len), "H": base_size * float(sp.h), "d": direction, "t": _t, "swim": _swim_rate(),
		"sp": sp, "boss": is_boss}


# --- lớp sau: bóng đổ, quầng sáng, phần nằm sau thân (đuôi, vây lưng, xúc tu, tóc...) ---
func _draw() -> void:
	var c := _ctx()
	draw_set_transform(Vector2(0, c.H * 1.6), 0.0, Vector2(1.0, 0.22))
	draw_circle(Vector2.ZERO, c.L * 0.5, Color(0.0, 0.02, 0.06, 0.22))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if is_boss or revealed:
		var pulse := 0.6 + 0.4 * sin(_t * 6.0)
		var glow := Color(1.0, 0.85, 0.3, 0.16 * pulse) if revealed else Color(0.95, 0.2, 0.8, 0.14 * pulse)
		for i in 5:
			draw_circle(Vector2.ZERO, c.L * (0.7 + i * 0.17), glow)
	CreatureArt.draw_back(self, c)


# --- lớp thân: polygon có UV cho shader vảy / ánh kim ---
func _draw_body() -> void:
	CreatureArt.draw_body(_body, _ctx())


# --- lớp trước: mắt, vây ngực, sọc, thân người tiên cá... ---
func _draw_front() -> void:
	CreatureArt.draw_front(_front, _ctx())
