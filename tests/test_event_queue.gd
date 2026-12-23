extends TestBase
## EventQueue: UUID v4 đúng định dạng server chấp nhận, sự kiện đủ trường.


func test_uuid_v4_format() -> void:
	var rx := RegEx.create_from_string("^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$")
	var seen := {}
	for i in 200:
		var u := EventQueue.new_uuid_v4()
		check(rx.search(u) != null, "uuid " + u)
		seen[u] = true
	check_eq(seen.size(), 200, "không trùng")


func test_record_shape() -> void:
	var before := EventQueue.pending.size()
	EventQueue.record("reckon", EventQueue.Outcome.WRONG, EventQueue.Mode.AIM_MEANING, "beckon", 1234)
	var ev: Dictionary = EventQueue.pending[EventQueue.pending.size() - 1]
	check_eq(ev.wordId, "reckon", "wordId")
	check_eq(ev.outcome, 2, "outcome WRONG = 2 như server")
	check_eq(ev.mode, 1, "mode AIM_MEANING = 1 như server")
	check_eq(ev.confusedWith, "beckon", "confusedWith")
	check(abs(ev.playedAt - Time.get_unix_time_from_system() * 1000.0) < 5000.0, "playedAt là ms")
	EventQueue.pending.resize(before)
	EventQueue._persist()
