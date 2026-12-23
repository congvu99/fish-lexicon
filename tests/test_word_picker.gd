extends TestBase
## WordPicker: công thức (vector JSON), tỉ lệ ưu tiên, giãn cách trong ván, đáp án nhiễu.

const NOW_MS := 1000000000000.0
const DAY := 86400000.0


func _vectors() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://tests/word_picker_vectors.json"))


func test_retrievability_vectors() -> void:
	var v := _vectors()
	for c in v.retrievability:
		var r := WordPicker.retrievability(c.rec, float(v.now_ms))
		if c.has("expect"):
			check_near(r, float(c.expect), 0.0001, "R " + str(c.rec))
		else:
			check(r < float(c.expect_below), "R thấp " + str(c.rec))


func test_priority_vectors() -> void:
	var v := _vectors()
	for c in v.priority:
		check_near(WordPicker.priority(c.rec, c.weak, float(v.now_ms)), float(c.expect), 0.0001, "priority " + str(c.rec))


func _fixture() -> Dictionary:
	var words := {}
	var srs := {}
	for i in 20:
		var id := "w%d" % i
		words[id] = {"id": id, "word": "word%d" % i, "meaning": "nghĩa %d" % i, "pos": "noun"}
		# w0..w4: quá hạn lâu + học lại (yếu); còn lại: vừa ôn, còn nhớ tốt
		if i < 5:
			srs[id] = {"ivl": 1, "due": NOW_MS - 10 * DAY, "state": "relearn", "reps": 5, "lapses": 3}
		else:
			srs[id] = {"ivl": 10, "due": NOW_MS + 9 * DAY, "state": "review", "reps": 5, "lapses": 0}
	words["fresh"] = {"id": "fresh", "word": "fresh", "meaning": "tươi", "pos": "adj"}
	srs["fresh"] = {"ivl": 0, "due": 0, "state": "new", "reps": 0, "lapses": 0}
	return {"words": words, "srs": srs}


func test_weak_words_picked_more_often() -> void:
	var f := _fixture()
	var counts := {}
	for i in 400:
		var p := WordPicker.new(f.words, f.srs, {}, i + 1)
		var id := p.pick_next(NOW_MS, 0.0)
		counts[id] = counts.get(id, 0) + 1
	var weak := 0
	for i in 5:
		weak += counts.get("w%d" % i, 0)
	# 5/20 từ là yếu nhưng chiếm nhóm "weak" 50% + không có nhóm "new" → phải vượt hẳn tỉ lệ 25% nếu chọn đều
	check(weak > 400 * 0.5, "từ yếu ra %d/400" % weak)
	check(not counts.has("fresh"), "không chọn từ chưa học")


func test_no_immediate_repeat_and_retry_gap() -> void:
	var f := _fixture()
	var p := WordPicker.new(f.words, f.srs, {}, 7)
	var first := p.pick_next(NOW_MS, 0.0)
	for t in range(1, 20):
		check(p.pick_next(NOW_MS, float(t)) != first, "từ vừa ra không lặp trong 20s (t=%d)" % t)
	p.report(first, false, 20.0)
	var seen_before := false
	for t in range(21, 50):
		if p.pick_next(NOW_MS, float(t)) == first:
			seen_before = true
	check(not seen_before, "sai lần 1: chờ 30s mới ra lại")


func test_mastered_rests() -> void:
	var f := _fixture()
	var p := WordPicker.new(f.words, f.srs, {}, 3)
	p.report("w0", true, 0.0)
	p.report("w0", true, 1.0)
	for t in range(2, 500, 7):
		check(p.pick_next(NOW_MS, float(t)) != "w0", "đúng 2 lần liên tiếp: nghỉ 10 phút")


func test_decoys_prefer_confusions_then_lookalikes() -> void:
	var words := {
		"stubborn": {"id": "stubborn", "word": "stubborn", "meaning": "bướng", "pos": "adj"},
		"reckon": {"id": "reckon", "word": "reckon", "meaning": "nghĩ rằng", "pos": "verb"},
		"beckon": {"id": "beckon", "word": "beckon", "meaning": "vẫy gọi", "pos": "verb"},
		"record": {"id": "record", "word": "record", "meaning": "ghi lại", "pos": "verb"},
		"table": {"id": "table", "word": "table", "meaning": "cái bàn", "pos": "noun"},
		"think": {"id": "think", "word": "think", "meaning": "nghĩ rằng", "pos": "verb"},
	}
	var p := WordPicker.new(words, {}, {"reckon": {"confusedWith": ["stubborn"]}}, 1)
	var d := p.decoys("reckon", 3)
	check_eq(d[0], "stubborn", "nhầm thật đứng đầu")
	check_eq(d[1], "beckon", "na ná chữ kế tiếp")
	check(not d.has("think"), "không lấy từ trùng nghĩa làm nhiễu")
	check(not d.has("reckon"), "không lấy chính đích")


func test_levenshtein() -> void:
	check_eq(WordPicker.levenshtein("reckon", "beckon"), 1, "1 chữ")
	check_eq(WordPicker.levenshtein("", "abc"), 3, "rỗng")
	check_eq(WordPicker.levenshtein("kitten", "sitting"), 3, "cổ điển")
