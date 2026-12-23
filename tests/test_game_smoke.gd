extends TestBase
## Chạy GameController thật (headless) với bộ từ mẫu: bắn đúng, bắn nhầm, boss gõ từ → đúng sự kiện, xu, không lỗi khung hình.

const NOW_MS := 0.0
var _player_backup = null


func _fixture() -> void:
	var words := []
	var srs := {}
	var now := Time.get_unix_time_from_system() * 1000.0
	var list := ["reckon", "beckon", "record", "stubborn", "figure out", "table", "garden", "ocean", "silver", "random"]
	for i in list.size():
		var id: String = list[i].replace(" ", "-")
		words.append({"id": id, "word": list[i], "meaning": "nghĩa %d" % i, "pos": "verb", "ipa": "/x/", "emoji": "🐟"})
		srs[id] = {"ivl": 2, "due": now - 3 * 86400000.0, "state": "review", "reps": 4, "lapses": 3 if i == 0 else 0}
	WordStore.apply_payloads({"words": words}, {"srs": srs}, {"words": []}, {"items": {}})


func _setup() -> GameController:
	if FileAccess.file_exists(PlayerProgress.save_path):
		_player_backup = FileAccess.get_file_as_string(PlayerProgress.save_path)
	_fixture()
	var g := GameController.new()
	add_child(g)
	g.start()
	return g


func _teardown(g: GameController, pending_before: int) -> void:
	g.queue_free()
	get_tree().paused = false
	EventQueue.pending.resize(pending_before)
	EventQueue._persist()
	if _player_backup == null:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PlayerProgress.save_path))
	else:
		FileAccess.open(PlayerProgress.save_path, FileAccess.WRITE).store_string(_player_backup)


func _last_event() -> Dictionary:
	return EventQueue.pending[EventQueue.pending.size() - 1]


func test_correct_wrong_and_boss_flow() -> void:
	var pending_before := EventQueue.pending.size()
	var g := _setup()
	for i in 30:
		await get_tree().process_frame
	check(g.round_info.fish.size() == 1 + GameController.ROUND_DECOYS, "đủ cá đích + nhiễu")
	var target: String = g.round_info.target
	var coins_before := g.progress.coins
	var target_fish: Fish = g.round_info.fish.filter(func(f): return f.word_id == target)[0]
	g.resolve_hit(target_fish)
	var ev := _last_event()
	check_eq(ev.wordId, target, "sự kiện đúng từ đích")
	check_eq(ev.outcome, EventQueue.Outcome.CORRECT, "bắn đúng → CORRECT")
	check(g.progress.coins > coins_before, "được thưởng xu")
	check_eq(g.combo, 1, "combo tăng")

	g.next_round()
	var t2: String = g.round_info.target
	var decoy: Fish = g.round_info.fish.filter(func(f): return f.word_id != t2)[0]
	g.resolve_hit(decoy)
	ev = _last_event()
	check_eq(ev.outcome, EventQueue.Outcome.WRONG, "bắn nhầm → WRONG")
	check_eq(ev.confusedWith, decoy.word_id, "ghi từ bị nhầm")
	check_eq(g.combo, 0, "mất combo")
	var n_after_wrong := EventQueue.pending.size()
	g.resolve_hit(g.round_info.fish[0])
	check_eq(EventQueue.pending.size(), n_after_wrong, "lượt đã chốt: bắn thêm không ghi sự kiện")

	# từ boss có thể vừa ra ở lượt trước và đang nghỉ giãn cách → dựng lại bộ chọn cho phần boss
	g.picker = WordPicker.new(WordStore.words, WordStore.srs, WordStore.weak)
	g._rounds_since_boss = GameController.BOSS_EVERY_ROUNDS
	g.next_round()
	check(g.boss != null, "có từ lapses ≥ 2 → ra boss")
	check_eq(g.round_info.target, "reckon", "boss là từ hay quên")
	for c in "reckon":
		g.handle_typed_char(c)
	ev = _last_event()
	check_eq(ev.mode, EventQueue.Mode.TYPE_BOSS, "boss ghi mode gõ")
	check_eq(ev.outcome, EventQueue.Outcome.CORRECT, "gõ đúng hết → CORRECT")
	for i in 90:
		await get_tree().process_frame
	_teardown(g, pending_before)


func test_boss_typing_hints() -> void:
	var b := BossTyping.new("Figure out")
	check_eq(b.input_char("F"), "ok", "không phân biệt hoa thường")
	check_eq(b.input_char("x"), "wrong", "sai 1")
	b.input_char("x")
	check_eq(b.input_char("x"), "hint", "sai 3 lần → gợi ý")
	check_eq(b.display().substr(0, 2), "FI", "gợi ý thêm chữ đúng")
	for c in "gure out":
		b.input_char(c)
	check(b.is_done(), "gõ cả dấu cách")
	check(b.is_clean_recall(), "1 gợi ý / 10 chữ vẫn tính nhớ")


## Vũ khí: giá mỗi phát = cược × hệ số vũ khí; tia laser trúng ngay con cá nằm trên đường ngắm;
## thưởng khi bắt đúng nhân cùng hệ số.
func test_weapons_cost_and_beam_hit() -> void:
	var pending_before := EventQueue.pending.size()
	var g := _setup()
	for i in 30:
		await get_tree().process_frame
	g.progress.coins = 1000
	g.bet = 2
	g.select_weapon(Weapons.TORPEDO)
	g._shoot_at(Vector2(960, 300))
	check(g.progress.coins == 1000 - 2 * int(Weapons.get_weapon(Weapons.TORPEDO).cost), "thuỷ lôi trừ xu theo hệ số")
	var target_fish: Fish = null
	for f in g.round_info.fish:
		if f.word_id == g.round_info.target:
			target_fish = f
	target_fish.position = Vector2(960, 400)   # đặt cá đích thẳng trên nòng súng
	for f in g.round_info.fish:
		if f != target_fish:
			f.position = Vector2(200, 900)
	g.select_weapon(Weapons.LASER)
	g.combo = 0
	var coins_before: int = g.progress.coins
	g._shoot_at(Vector2(960, 400))
	check(g.round_info.resolved, "laser trúng cá đích ngay lập tức")
	check(_last_event().outcome == EventQueue.Outcome.CORRECT, "laser ghi sự kiện đúng")
	var paid := 2 * int(Weapons.get_weapon(Weapons.LASER).cost)
	var min_reward := GameController.REWARD_BASE * 2 * int(Weapons.get_weapon(Weapons.LASER).cost)
	check(g.progress.coins >= coins_before - paid + min_reward, "thưởng nhân hệ số laser")
	_teardown(g, pending_before)


## Chế độ gõ chữ: ván mới là 1 cá mang nghĩa; gõ đúng cả từ → bắt được, ghi sự kiện gõ từ CORRECT;
## gõ sai không ghi sự kiện.
func test_typing_mode_round() -> void:
	var pending_before := EventQueue.pending.size()
	var g := _setup()
	for i in 30:
		await get_tree().process_frame
	g.picker = WordPicker.new(WordStore.words, WordStore.srs, WordStore.weak)
	g.toggle_typing_mode()
	check(g.typing_mode, "bật chế độ gõ chữ")
	await get_tree().create_timer(0.5).timeout
	check(g.boss != null and not g.round_info.get("boss", true), "ván gõ chữ (không phải thuỷ quái)")
	check(g.round_info.fish.size() == 1, "1 con cá mang nghĩa")
	var n := EventQueue.pending.size()
	g.handle_typed_char("#")
	check(EventQueue.pending.size() == n, "gõ sai chữ không ghi sự kiện")
	var word := str(WordStore.words[g.round_info.target].word)
	for ch in word:
		g.handle_typed_char(ch)
	check(g.round_info.resolved, "gõ đủ từ thì bắt được cá")
	check(_last_event().outcome == EventQueue.Outcome.CORRECT and _last_event().mode == EventQueue.Mode.TYPE_WORD, "ghi sự kiện gõ từ đúng")
	g.next_round()
	g._on_fish_left(g.boss_fish)
	check(_last_event().outcome == EventQueue.Outcome.ESCAPED and _last_event().mode == EventQueue.Mode.TYPE_WORD, "cá thoát ở chế độ gõ chữ ghi TYPE_WORD")
	_teardown(g, pending_before)
