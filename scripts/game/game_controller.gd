class_name GameController
extends Node2D
## Điều phối ván: mỗi lượt 1 từ đích + cá nhiễu, cá boss gõ từ, thuỷ triều vàng, xu/cược/lưới.
## Mỗi lượt ghi đúng 1 sự kiện vào EventQueue; KHÔNG ghi lịch ôn SM-2.

signal quit_requested
signal logout_requested
signal session_expired   # server trả 401 khi tải lại dữ liệu: màn chính đưa về đăng nhập

const VIEW := Vector2(1920, 1080)
const ROUND_DECOYS := 3
const BOSS_EVERY_ROUNDS := 6
const LISTEN_CHANCE := 0.2
const GOLD_TIDE_COMBO := 8
const GOLD_TIDE_SEC := 15.0
const REWARD_BASE := 10
const BOSS_REWARD_BASE := 60
const QUICK_BONUS_MS := 3000
const RELIEF_COINS := 50
const RELIEF_WAIT_SEC := 3.0
const FLUSH_INTERVAL_SEC := 60.0
const AMBIENT_FISH_MAX := 7
const NEXT_ROUND_AFTER_RIGHT := 1.4
const NEXT_ROUND_AFTER_WRONG := 2.4
const BOSS_CROSS_SEC := 30.0
const LIVE_REFRESH_SEC := 120.0      # tải lại lịch ôn định kỳ khi đang chơi
const FOCUS_REFRESH_MIN_SEC := 15.0  # quay lại cửa sổ game (vừa học trên web): tải lại nếu lần trước đã quá mốc này
const TYPING_CROSS_SEC := 22.0   # chế độ gõ chữ: thời gian cá bơi qua màn = thời gian để nhớ và gõ
const TYPING_LANES := [300.0, 420.0, 540.0]
const FIRE_SOUNDS := ["shoot", "torpedo", "laser", "zap"]   # theo thứ tự Weapons.LIST
const IMPACT_SOUNDS := ["net", "boom", "net", "zap"]

var picker: WordPicker
var progress := PlayerProgress.new()
var bet: int = 1
var weapon: int = Weapons.NET
var typing_mode: bool = false   # bật: ván thường thành ván gõ từ (cá mang nghĩa, gõ từ tiếng Anh để bắn)
var combo: int = 0
var gold_left: float = 0.0
var game_time: float = 0.0
var round_info: Dictionary = {}   # {token, target, mode, started_ms, fish: Array, resolved}
var boss: BossTyping = null
var boss_fish: Fish = null

var _world: Node2D
var _bg_material: ShaderMaterial
var _fish_root: Node2D
var _cannon: Cannon
var _fx: EffectsLayer
var _hud: Hud
var _audio: AudioStreamPlayer
var _sfx: SoundSynth
var _fish_materials: Array = Fish.make_materials()
var _layers: Array = []   # lớp môi trường cần cập nhật thời gian + parallax mỗi khung hình
var _rounds_since_boss: int = 0
var _refresh_timer: float = 0.0
var _refreshing := false
var _hit_weapon: int = Weapons.NET   # vũ khí của phát vừa trúng: thưởng nhân theo giá vũ khí
var _round_token: int = 0
var _ambient_timer: float = 0.0
var _flush_timer: float = 0.0
var _broke_time: float = 0.0
var _paused := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # nhận Esc khi đang tạm dừng
	_build_scene()


func start() -> void:
	picker = WordPicker.new(WordStore.words, WordStore.srs, WordStore.weak)
	progress.load_from_disk()
	_hud.set_info(progress, EventQueue.pending.size(), WordStore.offline)
	_hud.fade_in()
	_sfx.start_music()
	next_round()


func _build_scene() -> void:
	_world = Node2D.new()
	_world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_world)
	var bg := ColorRect.new()
	bg.size = VIEW
	_bg_material = ShaderMaterial.new()
	_bg_material.shader = load("res://shaders/ocean.gdshader")
	bg.material = _bg_material
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_world.add_child(bg)
	_add_layer(BackdropLayers.make_far(VIEW))
	_add_layer(BackdropLayers.make_school(VIEW))
	var seabed := preload("res://scripts/game/seabed.gd").new()
	seabed.setup(VIEW)
	_world.add_child(seabed)
	_add_layer(BackdropLayers.make_fog(VIEW))
	_world.add_child(BackdropLayers.make_dust(VIEW))
	_world.add_child(_make_bubbles())
	_fish_root = Node2D.new()
	_world.add_child(_fish_root)
	_add_layer(BackdropLayers.make_front(VIEW))
	_cannon = Cannon.new()
	_cannon.position = Vector2(VIEW.x * 0.5, VIEW.y - 75.0)
	_world.add_child(_cannon)
	_fx = EffectsLayer.new()
	_fx.view_size = VIEW
	_fx.fish_root = _fish_root
	_fx.shake_target = _world
	_fx.bullet_hit.connect(_on_bullet_hit)
	_world.add_child(_fx)
	_audio = AudioStreamPlayer.new()
	add_child(_audio)
	_sfx = SoundSynth.new()
	add_child(_sfx)
	_hud = Hud.new()
	add_child(_hud)
	_hud.weapon_selected.connect(select_weapon)
	_hud.typing_mode_toggled.connect(toggle_typing_mode)
	_hud.bet_changed.connect(func(d): bet = clampi(bet + d, 1, PlayerProgress.BET_MAX); _cannon.level = bet)
	_hud.upgrade_pressed.connect(_on_upgrade)
	_hud.replay_audio_pressed.connect(func(): if round_info.has("target"): play_word(round_info.target))
	_hud.resume_pressed.connect(func(): set_paused(false))
	_hud.sync_pressed.connect(_flush_events)
	_hud.quit_pressed.connect(func(): quit_requested.emit())
	_hud.logout_pressed.connect(func(): logout_requested.emit())


func _add_layer(layer: Node2D) -> void:
	_world.add_child(layer)
	_layers.append(layer)


func _make_bubbles() -> CPUParticles2D:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var d := Vector2(x - 15.5, y - 15.5).length() / 15.5
			var a := 0.0 if d > 1.0 else (0.25 + 0.75 * smoothstep(0.6, 0.95, d)) * (1.0 - smoothstep(0.95, 1.0, d))
			img.set_pixel(x, y, Color(0.85, 0.97, 1.0, a))
	var p := CPUParticles2D.new()
	p.texture = ImageTexture.create_from_image(img)
	p.amount = 70
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.position = Vector2(VIEW.x * 0.5, VIEW.y + 20.0)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(VIEW.x * 0.5, 10.0)
	p.direction = Vector2(0, -1)
	p.spread = 8.0
	p.gravity = Vector2(0, -15)
	p.initial_velocity_min = 60.0
	p.initial_velocity_max = 140.0
	p.scale_amount_min = 0.2
	p.scale_amount_max = 0.9
	return p


# ---------- lượt chơi ----------

func next_round() -> void:
	_round_token += 1
	for f in _fish_root.get_children():
		if f is Fish and f.word_id != "" and not f.caught:
			f.flee()
	if _rounds_since_boss >= BOSS_EVERY_ROUNDS and _start_boss():
		return
	_rounds_since_boss += 1
	if typing_mode:
		_start_typing()
	else:
		_start_normal()


func _pick_target(boss_only: bool) -> String:
	var id := picker.pick_next(_now_ms(), game_time, [], boss_only)
	if id == "" and not boss_only:
		var all := WordStore.learned_ids()   # mọi từ đang nghỉ giãn cách: lấy ngẫu nhiên để ván không dừng
		id = all[randi() % all.size()]
	return id


func _start_normal() -> void:
	var target := _pick_target(false)
	var word: Dictionary = WordStore.words[target]
	var listen := randf() < LISTEN_CHANCE and WordStore.audio_index.has(" ".join(str(word.word).split(" ", false)))
	var mode := EventQueue.Mode.LISTEN if listen else EventQueue.Mode.AIM_MEANING
	var ids := [target] + picker.decoys(target, ROUND_DECOYS)
	ids.shuffle()
	var fish := []
	var speed_k := 1.0 + minf(progress.total_caught, 60) * 0.008
	var lanes := [250.0, 380.0, 510.0, 640.0, 770.0]   # mỗi cá 1 làn: nhãn chữ không đè nhau
	lanes.shuffle()
	for i in ids.size():
		var dir := 1.0 if i % 2 == 0 else -1.0
		var x := (-120.0 - i * 90.0) if dir > 0.0 else (VIEW.x + 120.0 + i * 90.0)
		var f := _spawn_fish(ids[i], str(WordStore.words[ids[i]].word), randi() % FishSpecies.count(),
			Vector2(x, lanes[i % lanes.size()]), dir, randf_range(105.0, 150.0) * speed_k, 84.0)
		fish.append(f)
	round_info = {"token": _round_token, "target": target, "mode": mode, "started_ms": Time.get_ticks_msec(), "fish": fish, "resolved": false}
	if listen:
		_hud.set_prompt("🔊 Nghe và bắn đúng con cá", "Space để nghe lại")
		play_word(target)
	else:
		_hud.set_prompt(str(word.get("meaning", "")), "(%s) — bắn con cá mang từ tiếng Anh đúng nghĩa" % str(word.get("pos", "")))
	_hud.set_typing("")


func _start_boss() -> bool:
	var target := _pick_target(true)
	if target == "":
		return false
	_rounds_since_boss = 0
	var word: Dictionary = WordStore.words[target]
	boss = BossTyping.new(str(word.word))
	var dir := 1.0 if randf() < 0.5 else -1.0
	var x := -260.0 if dir > 0.0 else VIEW.x + 260.0
	boss_fish = _spawn_fish(target, str(word.get("meaning", "")), Fish.BOSS_SPECIES, Vector2(x, 420.0), dir,
		(VIEW.x + 520.0) / BOSS_CROSS_SEC, 120.0)
	round_info = {"token": _round_token, "target": target, "mode": EventQueue.Mode.TYPE_BOSS, "started_ms": Time.get_ticks_msec(), "fish": [boss_fish], "resolved": false, "boss": true}
	boss_fish.set_entry_boost(4.0)
	_hud.set_prompt("⚠ Thuỷ quái Lãng Quên xuất hiện!", "Gõ từ tiếng Anh có nghĩa: %s" % str(word.get("meaning", "")))
	_hud.set_typing(boss.display())
	_hud.show_boss_warning("⚠  THUỶ QUÁI LÃNG QUÊN  ⚠")
	_fx.shake(16.0)
	_sfx.play("boss")
	return true


## Ván gõ chữ: 1 con cá mang nghĩa tiếng Việt bơi qua; mỗi chữ đúng bắn 1 phát, gõ hết từ thì bắt được.
## Dùng chung cơ chế gõ của thuỷ quái (gợi ý sau 3 lần sai, nhờ gợi ý quá nhiều thì tính là chưa nhớ).
func _start_typing() -> void:
	var target := _pick_target(false)
	var word: Dictionary = WordStore.words[target]
	boss = BossTyping.new(str(word.word))
	var dir := 1.0 if randf() < 0.5 else -1.0
	var x := -200.0 if dir > 0.0 else VIEW.x + 200.0
	var lane: float = TYPING_LANES[randi() % TYPING_LANES.size()]
	boss_fish = _spawn_fish(target, str(word.get("meaning", "")), randi() % FishSpecies.count(), Vector2(x, lane), dir,
		(VIEW.x + 400.0) / TYPING_CROSS_SEC, 90.0)
	boss_fish.speed = (VIEW.x + 400.0) / TYPING_CROSS_SEC   # cùng thời gian gõ cho mọi loài (bỏ hệ số tốc độ loài)
	round_info = {"token": _round_token, "target": target, "mode": EventQueue.Mode.TYPE_BOSS, "started_ms": Time.get_ticks_msec(), "fish": [boss_fish], "resolved": false, "boss": false}
	_hud.set_prompt(str(word.get("meaning", "")), "(%s) — gõ từ tiếng Anh, mỗi chữ đúng bắn 1 phát" % str(word.get("pos", "")))
	_hud.set_typing(boss.display())


func toggle_typing_mode() -> void:
	typing_mode = not typing_mode
	_hud.set_typing_mode(typing_mode)
	_fx.float_text(Vector2(VIEW.x * 0.5, 420.0), "Chế độ gõ chữ: " + ("BẬT" if typing_mode else "TẮT"), Color("80ed99"), 52)
	if round_info.get("boss", false) or picker == null:
		return   # đang đánh thuỷ quái: đổi chế độ từ ván sau
	_end_boss()
	_schedule_next(0.3)   # bỏ ván dở (không ghi sự kiện), mở ván mới theo chế độ vừa chọn


func _spawn_fish(id: String, text: String, species: int, pos: Vector2, dir: float, speed: float, size: float) -> Fish:
	var f := Fish.new()
	f.setup(id, text, species, pos, dir, speed, size, VIEW.x)
	f.body_material = _fish_materials[1 if species == Fish.BOSS_SPECIES else 0]
	f.left_screen.connect(_on_fish_left)
	_fish_root.add_child(f)
	return f


# ---------- kết quả ----------

func _on_bullet_hit(bullet: Dictionary, fish: Fish) -> void:
	if bullet.homing != null:
		_fx.impact(bullet.weapon, bullet.pos, 60.0, Color("f72585"))
		_sfx.play(IMPACT_SOUNDS[bullet.weapon], -8.0)
		return
	resolve_hit(fish, bullet.weapon)


## Đạn trúng một con cá mang từ (public để test gọi trực tiếp). used_weapon < 0: vũ khí đang chọn.
func resolve_hit(fish: Fish, used_weapon: int = -1) -> void:
	_hit_weapon = weapon if used_weapon < 0 else used_weapon
	_fx.impact(_hit_weapon, fish.global_position, PlayerProgress.net_radius(progress.net_level), Color("caf0f8"))
	_sfx.play(IMPACT_SOUNDS[_hit_weapon])
	if round_info.is_empty() or round_info.resolved or boss != null or not round_info.fish.has(fish):
		return
	if fish.word_id == round_info.target:
		_on_correct(fish)
	else:
		_on_wrong(fish.word_id, fish)


func _elapsed_ms() -> int:
	return Time.get_ticks_msec() - int(round_info.started_ms)


func _on_correct(fish: Fish) -> void:
	round_info.resolved = true
	var ms := _elapsed_ms()
	EventQueue.record(round_info.target, EventQueue.Outcome.CORRECT, round_info.mode, "", ms)
	picker.report(round_info.target, true, game_time)
	combo += 1
	var weapon_mult := int(Weapons.get_weapon(_hit_weapon).cost)
	var reward := REWARD_BASE * bet * weapon_mult * (1 + mini(combo, 10) / 2) * (2 if gold_left > 0.0 else 1)
	if ms < QUICK_BONUS_MS:
		reward += 5 * bet * weapon_mult
	_award(fish, reward, "+%d" % reward)
	if combo % GOLD_TIDE_COMBO == 0:
		_start_gold_tide()
	elif combo >= 3:
		_fx.float_text(Vector2(VIEW.x * 0.5, 300.0), "COMBO x%d" % combo, Color("f72585"), 64)
		_sfx.play("combo")
		if combo >= 5:
			_fx.flash(Color("f72585"), 0.25)
	_hud.show_card(WordStore.words[round_info.target], true)
	play_word(round_info.target)
	_schedule_next(NEXT_ROUND_AFTER_RIGHT)


func _on_wrong(confused_id: String, chosen: Fish) -> void:
	round_info.resolved = true
	EventQueue.record(round_info.target, EventQueue.Outcome.WRONG, round_info.mode, confused_id, _elapsed_ms())
	picker.report(round_info.target, false, game_time)
	combo = 0
	_sfx.play("wrong")
	if chosen:
		_fx.float_text(chosen.global_position, "✘", Color("ff6b6b"), 56)
		chosen.flee()
	_fx.shake(6.0)
	for f in round_info.fish:
		if is_instance_valid(f) and f.word_id == round_info.target:
			f.revealed = true
			f.set_label(str(WordStore.words[round_info.target].word), Color("ffd60a"))
	_hud.show_card(WordStore.words[round_info.target], false)
	play_word(round_info.target)
	_schedule_next(NEXT_ROUND_AFTER_WRONG)


func _on_fish_left(fish: Fish) -> void:
	if round_info.is_empty() or round_info.resolved or not round_info.fish.has(fish) or fish.word_id != round_info.target:
		return
	if fish == boss_fish:
		round_info.resolved = true
		EventQueue.record(round_info.target, EventQueue.Outcome.ESCAPED, EventQueue.Mode.TYPE_BOSS, "", _elapsed_ms())
		picker.report(round_info.target, false, game_time)
		combo = 0
		_hud.show_card(WordStore.words[round_info.target], false)
		_sfx.play("wrong")
		_end_boss()
		_schedule_next(NEXT_ROUND_AFTER_WRONG)
	else:
		_on_wrong("", null)


## Gõ 1 ký tự khi đang có boss (public để test gọi trực tiếp).
func handle_typed_char(c: String) -> void:
	if boss == null or round_info.resolved or not is_instance_valid(boss_fish):
		return
	var r := boss.input_char(c)
	_hud.set_typing(boss.display())
	if r == "wrong":
		_fx.shake(4.0)
		_fx.float_text(_cannon.global_position + Vector2(0, -160), c.to_upper(), Color("ff6b6b"), 48)
		return
	_cannon.aim_at(boss_fish.global_position)
	_cannon.fire()
	_fx.fire(weapon, _cannon.muzzle(), _cannon.aim, Color("f72585"), boss_fish)
	_sfx.play(FIRE_SOUNDS[weapon], -6.0)
	if r == "hint":
		_fx.float_text(Vector2(VIEW.x * 0.5, 820.0), "Gợi ý 1 chữ", Color("a8dadc"), 32)
	if r == "done":
		_finish_boss()


func _finish_boss() -> void:
	if not round_info.get("boss", false):
		_finish_typing()
		return
	round_info.resolved = true
	var clean := boss.is_clean_recall()
	# Phải nhờ gợi ý quá nhiều → chưa nhớ chủ động: ghi là sai để web đẩy từ lên ôn
	var outcome := EventQueue.Outcome.CORRECT if clean else EventQueue.Outcome.WRONG
	EventQueue.record(round_info.target, outcome, EventQueue.Mode.TYPE_BOSS, "", _elapsed_ms())
	picker.report(round_info.target, clean, game_time)
	combo = combo + 1 if clean else 0
	var reward := 10 * bet
	if clean:
		reward = BOSS_REWARD_BASE * bet * (2 if gold_left > 0.0 else 1)
	_fx.net_burst(boss_fish.global_position, 260.0, Color("ffd60a"))
	_fx.explosion(boss_fish.global_position, Color("f72585"))
	_sfx.play("explode")
	if clean:
		_fx.coin_rain(40)
	_award(boss_fish, reward, "BOSS! +%d" % reward)
	_hud.show_card(WordStore.words[round_info.target], clean)
	play_word(round_info.target)
	_end_boss()
	_schedule_next(NEXT_ROUND_AFTER_RIGHT + 0.6)


func _finish_typing() -> void:
	round_info.resolved = true
	var clean := boss.is_clean_recall()
	EventQueue.record(round_info.target, EventQueue.Outcome.CORRECT if clean else EventQueue.Outcome.WRONG,
		EventQueue.Mode.TYPE_BOSS, "", _elapsed_ms())
	picker.report(round_info.target, clean, game_time)
	combo = combo + 1 if clean else 0
	var reward := 5 * bet
	if clean:
		reward = REWARD_BASE * 2 * bet * (1 + mini(combo, 10) / 2) * (2 if gold_left > 0.0 else 1)
	_fx.impact(weapon, boss_fish.global_position, PlayerProgress.net_radius(progress.net_level) + 40.0, Color("caf0f8"))
	_sfx.play(IMPACT_SOUNDS[weapon])
	_award(boss_fish, reward, "+%d" % reward)
	if clean and combo > 0 and combo % GOLD_TIDE_COMBO == 0:
		_start_gold_tide()
	_hud.show_card(WordStore.words[round_info.target], clean)
	play_word(round_info.target)
	_end_boss()
	_schedule_next(NEXT_ROUND_AFTER_RIGHT)


func _end_boss() -> void:
	boss = null
	boss_fish = null
	_hud.set_typing("")
	_hud.clear_boss_dim()


func _award(fish: Fish, reward: int, text: String) -> void:
	progress.coins += reward
	progress.record_catch(fish.species, combo)
	progress.save()
	_fx.coin_shower(fish.global_position, reward)
	_sfx.play("coin")
	_fx.float_text(fish.global_position + Vector2(0, -fish.hit_radius() - 90.0), text, Color("ffd60a"), 46)
	fish.caught = true
	var tw := fish.create_tween()
	tw.tween_property(fish, "scale", Vector2(1.25, 1.25), 0.12)
	tw.tween_property(fish, "scale", Vector2.ZERO, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(fish.queue_free)
	for f in round_info.fish:
		if is_instance_valid(f) and f != fish:
			f.flee()


func _start_gold_tide() -> void:
	gold_left = GOLD_TIDE_SEC
	_fx.float_text(Vector2(VIEW.x * 0.5, 320.0), "✨ THUỶ TRIỀU VÀNG x2 ✨", Color("ffd60a"), 64)
	_fx.shake(8.0)
	_fx.flash(Color("ffd60a"), 0.5)
	_fx.coin_rain(25)
	_sfx.play("tide")
	create_tween().tween_method(func(v): _bg_material.set_shader_parameter("gold_tide", v), 0.0, 1.0, 0.8)


func _schedule_next(delay: float) -> void:
	var token := _round_token
	get_tree().create_timer(delay, false).timeout.connect(func(): if token == _round_token: next_round())


func play_word(word_id: String) -> void:
	if not WordStore.words.has(word_id):
		return
	var stream := await WordStore.get_audio(str(WordStore.words[word_id].word))
	if stream and is_inside_tree():
		_audio.stream = stream
		_audio.play()


# ---------- vòng lặp, nhập liệu ----------

func _process(delta: float) -> void:
	if _paused or picker == null:
		return
	game_time += delta
	_refresh_timer += delta
	if _refresh_timer >= LIVE_REFRESH_SEC:
		refresh_from_server()
	var mouse_offset := get_viewport().get_mouse_position() - VIEW * 0.5
	for layer in _layers:
		BackdropLayers.step(layer, delta, mouse_offset)
	if gold_left > 0.0:
		gold_left -= delta
		if gold_left <= 0.0:
			create_tween().tween_method(func(v): _bg_material.set_shader_parameter("gold_tide", v), 1.0, 0.0, 0.8)
	_ambient_timer -= delta
	if _ambient_timer <= 0.0:
		_ambient_timer = 1.6
		_spawn_ambient()
	_check_relief(delta)
	_flush_timer += delta
	if _flush_timer >= FLUSH_INTERVAL_SEC:
		_flush_timer = 0.0
		_flush_events()
	_hud.set_stats(progress.coins, combo, bet, gold_left)


func _spawn_ambient() -> void:
	var n := 0
	for f in _fish_root.get_children():
		if f is Fish and f.word_id == "":
			n += 1
	if n >= AMBIENT_FISH_MAX:
		return
	var dir := 1.0 if randf() < 0.5 else -1.0
	var f := _spawn_fish("", "", randi() % FishSpecies.count(), Vector2(-80.0 if dir > 0.0 else VIEW.x + 80.0,
		randf_range(160.0, 900.0)), dir, randf_range(50.0, 90.0), randf_range(26.0, 40.0))
	f.modulate = Color(1, 1, 1, 0.75)


func _check_relief(delta: float) -> void:
	if progress.coins >= 1:   # còn xu thì tự hạ cược được, chỉ cứu khi hết hẳn
		_broke_time = 0.0
		return
	_broke_time += delta
	if _broke_time >= RELIEF_WAIT_SEC:
		_broke_time = 0.0
		progress.coins += RELIEF_COINS
		progress.save()
		_fx.float_text(Vector2(VIEW.x * 0.5, 600.0), "Cứu trợ +%d xu" % RELIEF_COINS, Color("80ed99"), 44)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		set_paused(not _paused)
		return
	if _paused or picker == null:
		return
	if event is InputEventMouseMotion and boss == null:
		_cannon.aim_at(event.position)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and boss == null:
		_shoot_at(event.position)
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		bet = clampi(bet + (1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1), 1, PlayerProgress.BET_MAX)
		_cannon.level = bet
	elif event is InputEventKey and event.pressed and not event.echo:
		if boss != null and event.unicode > 0:
			handle_typed_char(char(event.unicode))
		elif event.keycode == KEY_TAB:
			toggle_typing_mode()
		elif boss == null and event.keycode >= KEY_1 and event.keycode < KEY_1 + Weapons.LIST.size():
			select_weapon(event.keycode - KEY_1)
		elif event.keycode == KEY_SPACE and round_info.has("target"):
			play_word(round_info.target)


func _shoot_at(pos: Vector2) -> void:
	var cost := bet * int(Weapons.get_weapon(weapon).cost)
	if progress.coins < cost:
		_fx.float_text(pos, "Hết xu", Color("ff6b6b"), 36)
		return
	progress.coins -= cost
	_cannon.aim_at(pos)
	_cannon.fire()
	var col: Color = Cannon.LEVEL_COLORS[bet - 1] if weapon == Weapons.NET else Weapons.get_weapon(weapon).color
	_fx.fire(weapon, _cannon.muzzle(), _cannon.aim, col)
	_sfx.play(FIRE_SOUNDS[weapon], -4.0)


func select_weapon(index: int) -> void:
	weapon = clampi(index, 0, Weapons.LIST.size() - 1)
	_cannon.set_weapon(weapon)
	_hud.set_weapon(weapon)


func _on_upgrade() -> void:
	if progress.upgrade_net():
		_fx.float_text(Vector2(VIEW.x * 0.5, 500.0), "Lưới cấp %d!" % progress.net_level, Color("80ed99"), 56)
	_hud.set_info(progress, EventQueue.pending.size(), WordStore.offline)


func set_paused(on: bool) -> void:
	_paused = on
	get_tree().paused = on
	_hud.show_pause(on)
	if on:
		progress.save()
		_flush_events()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN and picker != null \
			and Time.get_ticks_msec() - WordStore.last_sync_ms > FOCUS_REFRESH_MIN_SEC * 1000.0:
		refresh_from_server()


## Gửi kết quả chờ rồi tải lại lịch ôn + từ hay sai của tài khoản; không làm gián đoạn ván đang chơi.
func refresh_from_server() -> void:
	_refresh_timer = 0.0
	if _refreshing or not ApiClient.is_logged_in():
		return
	_refreshing = true
	await EventQueue.flush()   # gửi trước để danh sách từ hay sai trên server tính cả các ván vừa chơi
	var res: Dictionary = await WordStore.refresh_progress()
	_refreshing = false
	if not is_inside_tree():
		return
	if res.status == 401:
		session_expired.emit()
		return
	if res.ok:
		picker.update_data(WordStore.srs, WordStore.weak)
		if res.new_learned > 0:
			_fx.float_text(Vector2(VIEW.x * 0.5, 380.0), "+%d từ mới học từ LingoBrain" % res.new_learned, Color("80ed99"), 44)
	_hud.set_info(progress, EventQueue.pending.size(), WordStore.offline)


func _flush_events() -> void:
	await EventQueue.flush()
	if is_inside_tree():
		_hud.set_info(progress, EventQueue.pending.size(), WordStore.offline)


func _now_ms() -> float:
	return Time.get_unix_time_from_system() * 1000.0
