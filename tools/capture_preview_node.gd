extends Node
## Phần chạy của tools/capture_preview.gd (tách riêng vì autoload chỉ tồn tại lúc chạy).

var out_dir := "user://"


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var login := LoginScreen.new()
	add_child(login)
	await get_tree().create_timer(1.5).timeout
	_shot(out_dir + "/preview_login.png")
	login.queue_free()
	var words := []
	var srs := {}
	var now := Time.get_unix_time_from_system() * 1000.0
	var list := ["reckon", "beckon", "record", "stubborn", "figure out", "garden", "ocean", "silver", "random", "gentle"]
	for i in list.size():
		var id: String = list[i].replace(" ", "-")
		words.append({"id": id, "word": list[i], "meaning": "nghĩ rằng, cho là" if i == 0 else "nghĩa %d" % i, "pos": "verb", "ipa": "/ˈrek.ən/", "emoji": "🤔"})
		srs[id] = {"ivl": 2, "due": now - 3 * 86400000.0, "state": "review", "reps": 4, "lapses": 3 if i == 0 else 0}
	WordStore.apply_payloads({"words": words}, {"srs": srs}, {"words": []}, {"items": {}})
	var pending_before := EventQueue.pending.size()
	# không đụng tiến trình thật của người chơi: sao lưu rồi trả lại player.json khi chụp xong
	var player_backup = FileAccess.get_file_as_string(PlayerProgress.save_path) if FileAccess.file_exists(PlayerProgress.save_path) else null
	var g := GameController.new()
	add_child(g)
	g.set_process_unhandled_input(false)   # cửa sổ bật lên dưới con trỏ: click lạc không được bắn thay kịch bản
	g.start()
	await get_tree().create_timer(3.5).timeout
	_shot(out_dir + "/preview_round.png")
	var target: String = g.round_info.target
	for f in g.round_info.fish:
		if f.word_id == target:
			f.position.x = 900.0   # kéo cá đích vào giữa màn để chụp hiệu ứng bắt
			g.resolve_hit(f)
	await get_tree().create_timer(0.35).timeout
	_shot(out_dir + "/preview_catch.png")
	g.progress.coins = 99999
	await get_tree().create_timer(1.6).timeout
	await _weapon_shot(g, Weapons.TORPEDO, 0.3, "preview_torpedo.png")
	await get_tree().create_timer(1.6).timeout
	await _weapon_shot(g, Weapons.LASER, 0.06, "preview_laser.png")
	await get_tree().create_timer(1.6).timeout
	await _weapon_shot(g, Weapons.LIGHTNING, 0.06, "preview_lightning.png")
	g.select_weapon(Weapons.NET)
	await get_tree().create_timer(1.6).timeout
	g.toggle_typing_mode()
	await get_tree().create_timer(3.0).timeout
	var typed_word := str(WordStore.words[g.round_info.target].word)
	for ch in typed_word.substr(0, 2):
		g.handle_typed_char(ch)
	await get_tree().create_timer(0.1).timeout
	_shot(out_dir + "/preview_typing.png")
	g.toggle_typing_mode()
	await get_tree().create_timer(1.6).timeout
	g.picker = WordPicker.new(WordStore.words, WordStore.srs, WordStore.weak)   # từ boss có thể đang nghỉ giãn cách
	g._rounds_since_boss = GameController.BOSS_EVERY_ROUNDS
	g.next_round()
	await get_tree().create_timer(0.7).timeout
	_shot(out_dir + "/preview_boss_intro.png")
	await get_tree().create_timer(4.0).timeout
	for c in "rec":
		g.handle_typed_char(c)
	await get_tree().create_timer(0.2).timeout
	_shot(out_dir + "/preview_boss.png")
	for c in "kon":
		g.handle_typed_char(c)
	await get_tree().create_timer(0.35).timeout
	_shot(out_dir + "/preview_boss_defeat.png")
	await get_tree().create_timer(2.0).timeout
	g.combo = 7
	g._start_gold_tide()
	await get_tree().create_timer(1.2).timeout
	_shot(out_dir + "/preview_gold.png")
	await _gallery(g)
	EventQueue.pending.resize(pending_before)
	EventQueue._persist()
	if player_backup == null:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PlayerProgress.save_path))
	else:
		FileAccess.open(PlayerProgress.save_path, FileAccess.WRITE).store_string(player_backup)
	get_tree().quit()


func _shot(path: String) -> void:
	get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)


## Bắn con cá đầu tiên của ván hiện tại bằng vũ khí chỉ định rồi chụp sau wait giây.
func _weapon_shot(g: GameController, weapon: int, wait: float, file: String) -> void:
	g.select_weapon(weapon)
	var fish: Array = g.round_info.get("fish", [])
	var live := fish.filter(func(f): return is_instance_valid(f) and f.position.x > 300.0 and f.position.x < 1620.0)
	var aim: Vector2 = Vector2(960, 400) if live.is_empty() else live[0].global_position
	g._shoot_at(aim)
	await get_tree().create_timer(wait).timeout
	_shot(out_dir + "/" + file)


## Bộ sưu tập: mọi loài + thuỷ quái đứng yên theo lưới, nhãn là tên loài.
func _gallery(g: GameController) -> void:
	g.set_process(false)
	for f in g._fish_root.get_children():
		f.queue_free()
	await get_tree().process_frame
	var n := FishSpecies.count()
	for i in n + 1:
		var sp := i if i < n else Fish.BOSS_SPECIES
		var pos := Vector2(260.0 + (i % 4) * 470.0, 260.0 + (i / 4) * 230.0)
		var f := g._spawn_fish("gallery-%d" % i, FishSpecies.get_species(sp).name, sp, pos, 1.0 if i % 2 == 0 else -1.0, 0.0, 84.0)
		f.speed = 0.0
	await get_tree().create_timer(0.6).timeout
	_shot(out_dir + "/preview_gallery.png")
	for f in g._fish_root.get_children():
		f.queue_free()
	await get_tree().process_frame
	var mermaid_index := FishSpecies.LIST.map(func(x): return x.kind).find("mermaid")
	g._spawn_fish("closeup", FishSpecies.get_species(mermaid_index).name, mermaid_index, Vector2(960, 520), 1.0, 0.0, 230.0).speed = 0.0
	await get_tree().create_timer(0.5).timeout
	_shot(out_dir + "/preview_mermaid.png")
