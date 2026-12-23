class_name Hud
extends CanvasLayer
## Giao diện trong ván: đề bài, xu, combo, mức cược, nâng lưới, thẻ từ khi bắt được, ô gõ boss, menu tạm dừng.

signal bet_changed(delta: int)
signal weapon_selected(index: int)
signal typing_mode_toggled
signal upgrade_pressed
signal replay_audio_pressed
signal resume_pressed
signal sync_pressed
signal quit_pressed
signal logout_pressed

var _prompt: Label
var _prompt_sub: Label
var _coins: Label
var _combo: Label
var _bet: Label
var _upgrade: Button
var _weapon_buttons: Array = []
var _typing_button: Button
var _info: Label
var _card: PanelContainer
var _card_text: RichTextLabel
var _typing: Label
var _pause: PanelContainer
var _card_timer: SceneTreeTimer
var _dim: ColorRect
var _warning: Control
var _warning_t := 0.0
var _warning_text := ""


func _ready() -> void:
	_dim = ColorRect.new()
	_dim.color = Color(0.0, 0.0, 0.03, 0.0)
	_dim.size = Vector2(1920, 1080)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dim)
	var top := _panel(Vector2(560, 14), Vector2(800, 120))
	var vb := VBoxContainer.new()
	top.add_child(vb)
	_prompt = _label(40, Color.WHITE)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_prompt)
	_prompt_sub = _label(22, Color("a8dadc"))
	_prompt_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_prompt_sub)

	var left := _panel(Vector2(20, 14), Vector2(300, 120))
	var lv := VBoxContainer.new()
	left.add_child(lv)
	var coin_row := HBoxContainer.new()
	coin_row.add_theme_constant_override("separation", 10)
	lv.add_child(coin_row)
	var coin_icon := Control.new()
	coin_icon.custom_minimum_size = Vector2(40, 40)
	coin_icon.draw.connect(func():
		coin_icon.draw_circle(Vector2(20, 20), 18.0, Color("b86e00"))
		coin_icon.draw_circle(Vector2(20, 20), 16.0, Color("f4a300"))
		coin_icon.draw_circle(Vector2(20, 20), 11.0, Color("ffd60a"))
		coin_icon.draw_circle(Vector2(15, 15), 4.0, Color(1, 1, 1, 0.8)))
	coin_row.add_child(coin_icon)
	_coins = _label(34, Color("ffd60a"))
	coin_row.add_child(_coins)
	_combo = _label(26, Color("f72585"))
	lv.add_child(_combo)

	var right := _panel(Vector2(1560, 14), Vector2(340, 120))
	_info = _label(20, Color("caf0f8"))
	right.add_child(_info)

	var bet_box := HBoxContainer.new()
	bet_box.position = Vector2(560, 1010)
	add_child(bet_box)
	bet_box.add_child(_button("−", func(): bet_changed.emit(-1)))
	_bet = _label(28, Color.WHITE)
	_bet.custom_minimum_size = Vector2(150, 0)
	_bet.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bet_box.add_child(_bet)
	bet_box.add_child(_button("+", func(): bet_changed.emit(1)))
	var weapon_box := HBoxContainer.new()
	weapon_box.position = Vector2(20, 1010)
	weapon_box.add_theme_constant_override("separation", 8)
	add_child(weapon_box)
	for i in Weapons.LIST.size():
		var w: Dictionary = Weapons.LIST[i]
		var b := _button("%s %s" % [w.key, w.name], func(): weapon_selected.emit(i))
		b.add_theme_font_size_override("font_size", 20)
		b.tooltip_text = "Giá x%d, thưởng x%d" % [w.cost, w.cost]
		weapon_box.add_child(b)
		_weapon_buttons.append(b)
	set_weapon(Weapons.NET)
	_typing_button = _button("", func(): typing_mode_toggled.emit())
	_typing_button.add_theme_font_size_override("font_size", 20)
	_typing_button.position = Vector2(20, 950)
	add_child(_typing_button)
	set_typing_mode(false)
	_upgrade = _button("Nâng lưới", func(): upgrade_pressed.emit())
	_upgrade.position = Vector2(1180, 1010)
	add_child(_upgrade)
	var replay := _button("🔊 Nghe lại (Space)", func(): replay_audio_pressed.emit())
	replay.position = Vector2(1430, 1010)
	add_child(replay)

	_typing = _label(54, Color("ffd60a"))
	_typing.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_typing.position = Vector2(460, 700)
	_typing.size = Vector2(1000, 80)
	add_child(_typing)

	_card = _panel(Vector2(1440, 700), Vector2(460, 200))
	_card_text = RichTextLabel.new()
	_card_text.bbcode_enabled = true
	_card_text.fit_content = true
	_card_text.add_theme_font_size_override("normal_font_size", 24)
	_card_text.add_theme_font_size_override("bold_font_size", 40)
	_card.add_child(_card_text)
	_card.visible = false

	_warning = Control.new()
	_warning.position = Vector2(0, 430)
	_warning.size = Vector2(1920, 160)
	_warning.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_warning.visible = false
	_warning.draw.connect(_draw_warning)
	add_child(_warning)

	_pause = _panel(Vector2(710, 300), Vector2(500, 460))
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 18)
	_pause.add_child(pv)
	var title := _label(44, Color.WHITE)
	title.text = "Tạm dừng"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pv.add_child(title)
	pv.add_child(_button("Tiếp tục (Esc)", func(): resume_pressed.emit()))
	pv.add_child(_button("Gửi kết quả lên LingoBrain", func(): sync_pressed.emit()))
	pv.add_child(_button("Đăng xuất", func(): logout_pressed.emit()))
	pv.add_child(_button("Thoát game", func(): quit_pressed.emit()))
	_pause.visible = false
	_pause.process_mode = Node.PROCESS_MODE_ALWAYS


## Tô sáng nút vũ khí đang dùng bằng viền màu của vũ khí đó.
func set_weapon(index: int) -> void:
	for i in _weapon_buttons.size():
		var b: Button = _weapon_buttons[i]
		var style := bubble_style(Color(0.05, 0.3, 0.45, 0.85))
		style.set_content_margin_all(10)
		if i == index:
			style.border_color = Weapons.get_weapon(i).color
			style.set_border_width_all(4)
			style.bg_color = Color(0.1, 0.4, 0.55, 0.95)
		b.add_theme_stylebox_override("normal", style)


func set_typing_mode(on: bool) -> void:
	_typing_button.text = "Gõ chữ: %s (Tab)" % ("BẬT" if on else "TẮT")
	var style := bubble_style(Color(0.1, 0.4, 0.3, 0.95) if on else Color(0.05, 0.3, 0.45, 0.85))
	style.set_content_margin_all(10)
	if on:
		style.border_color = Color("80ed99")
		style.set_border_width_all(4)
	_typing_button.add_theme_stylebox_override("normal", style)


func set_prompt(text: String, sub: String) -> void:
	_prompt.text = text
	_prompt_sub.text = sub


func set_stats(coins: int, combo: int, bet: int, gold_left: float) -> void:
	_coins.text = "%d" % coins
	_combo.text = ("Combo x%d" % combo if combo > 1 else "") + ("   ✨ Thuỷ triều vàng %ds" % ceili(gold_left) if gold_left > 0.0 else "")
	_bet.text = "Cược x%d" % bet


func set_info(progress: PlayerProgress, pending: int, offline: bool) -> void:
	var cost := PlayerProgress.net_upgrade_cost(progress.net_level)
	_upgrade.text = "Lưới cấp tối đa" if progress.net_level >= PlayerProgress.NET_LEVEL_MAX else "Nâng lưới (%d xu)" % cost
	_upgrade.disabled = not progress.can_upgrade_net()
	_info.text = "Lưới cấp %d · Bộ sưu tập %d/%d\nKỷ lục combo %d · Boss %d\n%s" % [progress.net_level,
		progress.collection_count(), FishSpecies.count(), progress.best_combo, progress.bosses_caught,
		("⚠ Offline · %d kết quả chờ gửi" % pending) if offline or pending > 0 else _sync_text()]


## "Đồng bộ HH:MM · tên tài khoản": cho người chơi biết dữ liệu ôn mới tới lúc nào.
func _sync_text() -> String:
	var who := ApiClient.username if ApiClient.is_logged_in() else "chơi thử"
	if WordStore.last_sync_ms == 0:
		return "Tài khoản: " + who
	var ago_sec := (Time.get_ticks_msec() - WordStore.last_sync_ms) / 1000
	var local_unix := int(Time.get_unix_time_from_system()) - ago_sec + int(Time.get_time_zone_from_system().bias) * 60
	var t := Time.get_datetime_dict_from_unix_time(local_unix)
	return "Đồng bộ %02d:%02d · %s" % [t.hour, t.minute, who]


func set_typing(text: String) -> void:
	_typing.text = text


func show_card(word: Dictionary, correct: bool) -> void:
	var head := "[color=#80ed99]✔ Bắt được![/color]" if correct else "[color=#ff6b6b]✘ Đáp án đúng là[/color]"
	_card_text.text = "%s\n[b]%s %s[/b]\n[color=#a8dadc]%s · %s[/color]\n%s" % [head, str(word.get("emoji", "")),
		str(word.get("word", "")), str(word.get("ipa", "")), str(word.get("pos", "")), str(word.get("meaning", ""))]
	_card.visible = true
	_card.modulate.a = 0.0
	create_tween().tween_property(_card, "modulate:a", 1.0, 0.15)
	_card_timer = get_tree().create_timer(2.4)
	var my_timer := _card_timer
	my_timer.timeout.connect(func(): if _card_timer == my_timer: _card.visible = false)


## Cảnh thuỷ quái xuất hiện: màn tối lại, băng cảnh báo đỏ sọc chéo nhấp nháy ~2,2 giây.
func show_boss_warning(text: String) -> void:
	_warning_text = text
	_warning_t = 0.0
	_warning.visible = true
	var tw := create_tween()
	tw.tween_property(_dim, "color:a", 0.45, 0.4)
	tw.tween_interval(1.4)
	tw.tween_property(_dim, "color:a", 0.15, 0.8)


## Mở màn: từ tối đen sáng dần lên.
func fade_in() -> void:
	_dim.color.a = 1.0
	create_tween().tween_property(_dim, "color:a", 0.0, 1.2)


## Thuỷ quái đã xong (bắt hoặc thoát): trả lại độ sáng.
func clear_boss_dim() -> void:
	create_tween().tween_property(_dim, "color:a", 0.0, 0.5)


func _process(delta: float) -> void:
	if not _warning.visible:
		return
	_warning_t += delta
	if _warning_t > 2.2:
		_warning.visible = false
	_warning.queue_redraw()


func _draw_warning() -> void:
	var w := _warning.size
	var appear := clampf(_warning_t / 0.25, 0.0, 1.0) * clampf((2.2 - _warning_t) / 0.3, 0.0, 1.0)
	var h := w.y * appear
	var top := (w.y - h) * 0.5
	_warning.draw_rect(Rect2(0, top, w.x, h), Color(0.35, 0.0, 0.05, 0.85))
	var shift := fmod(_warning_t * 220.0, 80.0)
	for i in range(-2, 26):
		var x := i * 80.0 + shift
		_warning.draw_colored_polygon(PackedVector2Array([Vector2(x, top), Vector2(x + 40, top), Vector2(x + 40 - h * 0.4, top + h),
			Vector2(x - h * 0.4, top + h)]), Color(1.0, 0.75, 0.0, 0.18))
	_warning.draw_rect(Rect2(0, top, w.x, 6), Color(1, 0.2, 0.2))
	_warning.draw_rect(Rect2(0, top + h - 6, w.x, 6), Color(1, 0.2, 0.2))
	if appear > 0.6:
		var blink := 1.0 if fmod(_warning_t, 0.4) < 0.28 else 0.55
		var font := ThemeDB.fallback_font
		_warning.draw_string_outline(font, Vector2(0, w.y * 0.5 + 26), _warning_text, HORIZONTAL_ALIGNMENT_CENTER, w.x, 72, 14, Color(0, 0, 0, 0.9))
		_warning.draw_string(font, Vector2(0, w.y * 0.5 + 26), _warning_text, HORIZONTAL_ALIGNMENT_CENTER, w.x, 72, Color(1, 0.9, 0.85, blink))


func show_pause(on: bool) -> void:
	_pause.visible = on


func _panel(pos: Vector2, size: Vector2) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", bubble_style())
	p.position = pos
	p.size = size
	add_child(p)
	# vệt bóng loáng nửa trên như mặt bong bóng nước
	var gloss := Panel.new()
	var gs := StyleBoxFlat.new()
	gs.bg_color = Color(1, 1, 1, 0.07)
	gs.set_corner_radius_all(30)
	gs.corner_radius_bottom_left = 60
	gs.corner_radius_bottom_right = 60
	gloss.add_theme_stylebox_override("panel", gs)
	gloss.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gloss.position = pos + Vector2(10, 6)
	gloss.size = Vector2(size.x - 20, size.y * 0.42)
	add_child(gloss)
	p.visibility_changed.connect(func(): gloss.visible = p.visible)
	p.resized.connect(func(): gloss.size.x = p.size.x - 20)
	return p


## Kiểu khung bong bóng nước dùng chung cho panel và nút.
static func bubble_style(bg: Color = Color(0.03, 0.16, 0.27, 0.78)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = Color(0.55, 0.9, 1.0, 0.65)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(30)
	sb.set_content_margin_all(16)
	sb.shadow_color = Color(0, 0.02, 0.06, 0.45)
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(0, 5)
	sb.anti_aliasing = true
	return sb


func _label(size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 6)
	return l


func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 24)
	b.focus_mode = Control.FOCUS_NONE   # Space/Enter không bấm nhầm nút khi đang gõ boss
	var normal := bubble_style(Color(0.05, 0.3, 0.45, 0.85))
	normal.set_content_margin_all(10)
	var hover := bubble_style(Color(0.1, 0.45, 0.6, 0.95))
	hover.set_content_margin_all(10)
	var pressed := bubble_style(Color(0.02, 0.2, 0.3, 0.95))
	pressed.set_content_margin_all(10)
	var disabled := bubble_style(Color(0.1, 0.15, 0.2, 0.6))
	disabled.set_content_margin_all(10)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("disabled", disabled)
	b.pressed.connect(cb)
	return b
