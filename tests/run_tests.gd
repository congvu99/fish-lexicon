extends SceneTree
## Chạy: Godot --headless --path . --script res://tests/run_tests.gd   (mã thoát 1 nếu có test hỏng)

const SUITES := ["res://tests/test_word_picker.gd", "res://tests/test_event_queue.gd", "res://tests/test_game_smoke.gd", "res://tests/test_account_storage.gd", "res://tests/test_config.gd"]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var failed := 0
	var passed := 0
	for path in SUITES:
		var script = load(path)
		if script == null or not script.can_instantiate():
			failed += 1
			print("FAIL ", path, " không biên dịch được")
			continue
		var suite = script.new()
		if suite is Node:
			root.add_child(suite)
		for m in suite.get_method_list():
			var name: String = m.name
			if not name.begins_with("test_"):
				continue
			suite.errors = []
			await suite.call(name)
			if suite.errors.is_empty():
				passed += 1
				print("PASS ", path.get_file(), " › ", name)
			else:
				failed += 1
				print("FAIL ", path.get_file(), " › ", name, "\n      ", "\n      ".join(suite.errors))
		if suite is Node:
			suite.queue_free()
	# chờ vài khung hình cho node đã queue_free và luồng âm thanh dọn xong trước khi thoát
	for i in 5:
		await process_frame
	await create_timer(0.3).timeout   # luồng trộn âm thanh nhả playback theo chu kỳ riêng, không theo khung hình
	print("\n%d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)
