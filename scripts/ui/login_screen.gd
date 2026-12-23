class_name LoginScreen
extends Node
## Màn đăng nhập phong cách game: đáy biển động (cùng lớp nền với ván chơi), sinh vật bơi qua, tiêu đề vàng nhấp nhô,
## khung bong bóng, ô nhập bo tròn, nút "VÀO CHƠI" phát sáng. Chỉ hiển thị + phát tín hiệu; main.gd lo đăng nhập.

signal login_submitted(server_url: String, user: String, password: String)

const VIEW := Vector2(1920, 1080)
const AMBIENT_COUNT := 7
const FIELD_FONT := 28

var _layers: Array = []
var _fish_root: Node2D
var _fish_materials: Array = Fish.make_materials()
var _title: Label
var _server: LineEdit
var _server_link: Button
var _user: LineEdit
var _pass: LineEdit
var _play: Button
var _status: Label
var _busy_text := ""
var _t := 0.0


func _ready() -> void:
	_build_world()
	_build_ui()


func set_status(text: String, is_error: bool = false) -> void:
	_busy_text = ""
	_status.text = text
	_status.add_theme_color_override("font_color", Color("ff8fa3") if is_error else Color("caf0f8"))
	_play.disabled = false


## Đang chờ server: khoá nút, chữ trạng thái có dấu chấm chạy.
func set_busy(text: String) -> void:
	_busy_text = text
	_status.add_theme_color_override("font_color", Color("ffd166"))
	_play.disabled = true


func _process(delta: float) -> void:
	_t += delta
	var mouse_offset := get_viewport().get_mouse_position() - VIEW * 0.5
	for layer in _layers:
		BackdropLayers.step(layer, delta, mouse_offset)
	_title.position.y = 120.0 + sin(_t * 1.6) * 8.0
	_play.scale = Vector2.ONE * (1.0 + 0.03 * sin(_t * 4.0)) if not _play.disabled else Vector2.ONE
	if _busy_text != "":
		_status.text = _busy_text + ".".repeat(int(_t * 3.0) % 4)
	if _fish_root.get_child_count() < AMBIENT_COUNT:
		_spawn_creature(false)


# ---------- nền ----------

func _build_world() -> void:
	var world := Node2D.new()
	add_child(world)
	var bg := ColorRect.new()
	bg.size = VIEW
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/ocean.gdshader")
	bg.material = mat
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	world.add_child(bg)
	for layer in [BackdropLayers.make_far(VIEW), BackdropLayers.make_school(VIEW)]:
		world.add_child(layer)
		_layers.append(layer)
	var seabed := preload("res://scripts/game/seabed.gd").new()
	seabed.setup(VIEW)
	world.add_child(seabed)
	world.add_child(BackdropLayers.make_dust(VIEW))
	_fish_root = Node2D.new()
	world.add_child(_fish_root)
	var front := BackdropLayers.make_front(VIEW)
	world.add_child(front)
	_layers.append(front)
	for i in AMBIENT_COUNT:
		_spawn_creature(true)


## Sinh vật bơi ngang (không mang từ). scatter: rải sẵn trên màn lúc mở, còn lại vào từ mép.
func _spawn_creature(scatter: bool) -> void:
	var dir := 1.0 if randf() < 0.5 else -1.0
	var x := randf_range(100.0, VIEW.x - 100.0) if scatter else (-250.0 if dir > 0.0 else VIEW.x + 250.0)
	var f := Fish.new()
	f.setup("", "", randi() % FishSpecies.count(), Vector2(x, randf_range(160.0, 820.0)), dir, randf_range(50.0, 110.0),
		randf_range(55.0, 85.0), VIEW.x)
	f.body_material = _fish_materials[0]
	_fish_root.add_child(f)


# ---------- giao diện ----------

func _build_ui() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)
	_title = Label.new()
	_title.text = "FISH LEXICON"
	_title.add_theme_font_size_override("font_size", 120)
	_title.add_theme_color_override("font_color", Color("ffd166"))
	_title.add_theme_color_override("font_outline_color", Color("10264a"))
	_title.add_theme_constant_override("outline_size", 22)
	_title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45))
	_title.add_theme_constant_override("shadow_offset_y", 8)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.size = Vector2(VIEW.x, 150)
	_title.position = Vector2(0, 120)
	ui.add_child(_title)
	var sub := _text("BẮN CÁ  ·  ÔN TỪ VỰNG", 34, Color("90e0ef"))
	sub.add_theme_color_override("font_outline_color", Color("10264a"))
	sub.add_theme_constant_override("outline_size", 10)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.size = Vector2(VIEW.x, 50)
	sub.position = Vector2(0, 280)
	ui.add_child(sub)

	var panel := PanelContainer.new()
	var style := Hud.bubble_style(Color(0.02, 0.12, 0.22, 0.82))
	style.set_content_margin_all(40)
	panel.add_theme_stylebox_override("panel", style)
	panel.custom_minimum_size = Vector2(640, 0)
	panel.position = Vector2((VIEW.x - 640.0) * 0.5, 370)
	ui.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)
	vb.add_child(_text("Đăng nhập bằng tài khoản LingoBrain", 26, Color.WHITE))
	vb.add_child(_text("Tên đăng nhập", 20, Color("90e0ef")))
	_user = _field(ApiClient.username, false)
	vb.add_child(_user)
	vb.add_child(_text("Mật khẩu", 20, Color("90e0ef")))
	_pass = _field("", true)
	_pass.text_submitted.connect(func(_t): _submit())
	vb.add_child(_pass)
	_build_server_row(vb)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 8)
	vb.add_child(spacer)
	_play = _play_button()
	vb.add_child(_play)
	_status = _text("", 22, Color("caf0f8"))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_status)

	var foot := _text("Học trên LingoBrain rồi vào đây bắn cá ôn lại. Quay lại cửa sổ game là dữ liệu tự cập nhật.", 22, Color(0.8, 0.92, 1.0, 0.85))
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.size = Vector2(VIEW.x, 40)
	foot.position = Vector2(0, 1010)
	ui.add_child(foot)
	if _user.text == "":
		_user.grab_focus.call_deferred()
	else:
		_pass.grab_focus.call_deferred()


## Địa chỉ server ít khi đổi: thu gọn thành 1 dòng, bấm "đổi" mới hiện ô nhập (chưa có địa chỉ thì hiện sẵn).
func _build_server_row(vb: VBoxContainer) -> void:
	_server_link = Button.new()
	_server_link.flat = true
	_server_link.focus_mode = Control.FOCUS_NONE
	_server_link.add_theme_font_size_override("font_size", 18)
	_server_link.add_theme_color_override("font_color", Color(0.7, 0.85, 0.95, 0.8))
	_server_link.text = "Máy chủ: %s  (đổi)" % Config.server_url
	vb.add_child(_server_link)
	_server = _field(Config.server_url, false)
	_server.placeholder_text = "https://<tên miền LingoBrain>"
	vb.add_child(_server)
	_server.visible = Config.server_url == ""
	_server_link.visible = not _server.visible
	_server_link.pressed.connect(func():
		_server.visible = true
		_server_link.visible = false
		_server.grab_focus())


func _submit() -> void:
	if _play.disabled:
		return
	if _user.text.strip_edges() == "" or _pass.text == "":
		set_status("Nhập tên đăng nhập và mật khẩu", true)
		return
	var password := _pass.text
	_pass.text = ""
	login_submitted.emit(_server.text.strip_edges(), _user.text.strip_edges(), password)


func _text(value: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = value
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _field(value: String, secret: bool) -> LineEdit:
	var e := LineEdit.new()
	e.text = value
	e.secret = secret
	e.custom_minimum_size = Vector2(0, 62)
	e.add_theme_font_size_override("font_size", FIELD_FONT)
	e.add_theme_color_override("font_color", Color.WHITE)
	e.add_theme_color_override("caret_color", Color("ffd166"))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.0, 0.05, 0.12, 0.75)
	normal.set_corner_radius_all(20)
	normal.set_border_width_all(2)
	normal.border_color = Color(0.35, 0.75, 0.9, 0.6)
	normal.content_margin_left = 22
	normal.content_margin_right = 22
	var focus := normal.duplicate()
	focus.border_color = Color("ffd166")
	focus.set_border_width_all(3)
	e.add_theme_stylebox_override("normal", normal)
	e.add_theme_stylebox_override("focus", focus)
	return e


func _play_button() -> Button:
	var b := Button.new()
	b.text = "VÀO CHƠI"
	b.custom_minimum_size = Vector2(0, 84)
	b.pivot_offset = Vector2(280, 42)
	b.add_theme_font_size_override("font_size", 40)
	b.add_theme_color_override("font_color", Color("3d1d00"))
	b.add_theme_color_override("font_hover_color", Color("3d1d00"))
	b.add_theme_color_override("font_pressed_color", Color("3d1d00"))
	b.add_theme_color_override("font_disabled_color", Color(0.25, 0.2, 0.15))
	for state in ["normal", "hover", "pressed", "disabled"]:
		var s := StyleBoxFlat.new()
		s.bg_color = {"normal": Color("ffb703"), "hover": Color("ffc93c"), "pressed": Color("f59e00"), "disabled": Color(0.55, 0.5, 0.4)}[state]
		s.set_corner_radius_all(42)
		s.set_border_width_all(4)
		s.border_color = Color("fff3b0")
		s.shadow_color = Color(1.0, 0.7, 0.1, 0.45) if state != "disabled" else Color(0, 0, 0, 0.3)
		s.shadow_size = 18
		b.add_theme_stylebox_override(state, s)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(_submit)
	return b
