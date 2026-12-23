class_name WordPicker
extends RefCounted
## Chọn từ cho từng đợt cá. Chỉ ĐỌC lịch ôn SM-2 (snapshot), không ghi.
## Test: tests/test_word_picker.gd + tests/word_picker_vectors.json (đối chiếu được với bản JS nếu có).

const DAY_MS := 86400000.0
const WEAK_R := 0.8                 # độ nhớ dưới mức này coi là sắp quên
const MIX := {"weak": 0.5, "due": 0.3, "new": 0.2}
const RETRY_GAPS_SEC := [30.0, 90.0, 240.0]   # trả lời sai: gặp lại sau 30s → 90s → 4 phút trong ván
const MIN_REPEAT_GAP_SEC := 20.0    # một từ vừa ra không ra lại ngay
const MASTERED_GAP_SEC := 600.0     # đúng 2 lần liên tiếp trong ván: nghỉ 10 phút
const TOP_K := 5

var _words: Dictionary
var _srs: Dictionary
var _weak: Dictionary
var _rng: RandomNumberGenerator
var _state: Dictionary = {}   # id -> {next_ok, wrong_i, right_streak}


func _init(words: Dictionary, srs: Dictionary, weak: Dictionary, rng_seed: int = 0) -> void:
	_words = words
	_srs = srs
	_weak = weak
	_rng = RandomNumberGenerator.new()
	if rng_seed != 0:
		_rng.seed = rng_seed
	else:
		_rng.randomize()


## Nhận lịch ôn + từ hay sai mới tải về giữa phiên; giữ nguyên trạng thái giãn cách trong ván.
func update_data(srs: Dictionary, weak: Dictionary) -> void:
	_srs = srs
	_weak = weak


## Độ nhớ ước lượng tại now_ms. Đường cong quên mũ: R = 0.9^(ngày đã qua / khoảng ôn),
## nên đúng ngày đến hạn R ≈ 0.9 (mốc SM-2 nhắm tới), quá hạn càng lâu R càng thấp.
static func retrievability(rec: Dictionary, now_ms: float) -> float:
	var ivl := maxf(float(rec.get("ivl", 0)), 1.0)
	var last_review_ms := float(rec.get("due", 0)) - ivl * DAY_MS
	var elapsed_days := maxf(0.0, (now_ms - last_review_ms) / DAY_MS)
	return pow(0.9, elapsed_days / ivl)


## Điểm ưu tiên: sắp quên + hay quên (lapses) + hay sai trong game + đang học lại.
static func priority(rec: Dictionary, weak_info: Dictionary, now_ms: float) -> float:
	var r := retrievability(rec, now_ms)
	var lapses := minf(float(rec.get("lapses", 0)), 5.0)
	var wrong := float(weak_info.get("wrong", 0))
	var learning := 1.0 if str(rec.get("state", "")) in ["learning", "relearn"] else 0.0
	return 3.0 * (1.0 - r) + 2.0 * lapses / 5.0 + 2.0 * wrong / (1.0 + wrong) + 1.5 * learning


## Nhóm của từ để trộn đợt: weak (yếu/quên/hay sai), new (mới học), due (còn lại).
static func category(rec: Dictionary, weak_info: Dictionary, now_ms: float) -> String:
	if str(rec.get("state", "")) == "relearn" or float(weak_info.get("wrong", 0)) > 0.0 \
			or retrievability(rec, now_ms) < WEAK_R:
		return "weak"
	if int(rec.get("reps", 0)) <= 2:
		return "new"
	return "due"


## Từ đủ điều kiện làm cá boss: hay quên hoặc hay sai.
func is_boss_worthy(id: String) -> bool:
	var rec: Dictionary = _srs.get(id, {})
	return int(rec.get("lapses", 0)) >= 2 or float(_weak.get(id, {}).get("wrong", 0)) >= 2.0


## Chọn từ đích kế tiếp. now_sec: đồng hồ ván (giây). exclude: id không được chọn. Trả "" khi không còn từ.
func pick_next(now_ms: float, now_sec: float, exclude: Array = [], boss_only: bool = false) -> String:
	var groups := {"weak": [], "due": [], "new": []}
	for id in _srs.keys():
		if not _words.has(id) or str(_srs[id].get("state", "new")) == "new" or id in exclude:
			continue
		if boss_only and not is_boss_worthy(id):
			continue
		if float(_state.get(id, {}).get("next_ok", -1.0e9)) > now_sec:
			continue
		var w: Dictionary = _weak.get(id, {})
		groups[category(_srs[id], w, now_ms)].append({"id": id, "score": priority(_srs[id], w, now_ms)})
	var cat := _roll_category(groups)
	if cat == "":
		return ""
	var list: Array = groups[cat]
	list.sort_custom(func(a, b): return a.score > b.score)
	var top := list.slice(0, TOP_K)
	var id := str(_weighted(top))
	_touch(id).next_ok = now_sec + MIN_REPEAT_GAP_SEC
	return id


## Ghi kết quả trong ván (chỉ ảnh hưởng nhịp lặp trong ván, không ghi lịch ôn).
func report(id: String, correct: bool, now_sec: float) -> void:
	var st := _touch(id)
	if correct:
		st.right_streak += 1
		if st.right_streak >= 2:
			st.next_ok = now_sec + MASTERED_GAP_SEC
	else:
		st.right_streak = 0
		st.next_ok = now_sec + RETRY_GAPS_SEC[mini(st.wrong_i, RETRY_GAPS_SEC.size() - 1)]
		st.wrong_i += 1


## Đáp án nhiễu: ưu tiên từ người chơi hay nhầm, rồi từ na ná chữ (Levenshtein / chung 3 chữ đầu), rồi cùng loại từ.
func decoys(target_id: String, count: int) -> Array:
	var target: Dictionary = _words[target_id]
	var t_word := str(target.get("word", "")).to_lower()
	var t_meaning := str(target.get("meaning", ""))
	var used := {target_id: true}
	var out := []
	for c in _weak.get(target_id, {}).get("confusedWith", []):
		if out.size() < count and _usable_decoy(str(c), t_word, t_meaning, used):
			out.append(str(c))
			used[str(c)] = true
	if out.size() >= count:
		return out
	var limit := maxi(2, int(floor(t_word.length() * 0.4)))
	var near := []
	var same_pos := []
	var rest := []
	for id in _words.keys():
		if not _usable_decoy(id, t_word, t_meaning, used):
			continue
		var w := str(_words[id].get("word", "")).to_lower()
		var d := levenshtein(t_word, w)
		if d <= limit or (t_word.length() >= 3 and w.begins_with(t_word.substr(0, 3))):
			near.append({"id": id, "d": d})
		elif str(_words[id].get("pos", "")) == str(target.get("pos", "")):
			same_pos.append(id)
		else:
			rest.append(id)
	near.sort_custom(func(a, b): return a.d < b.d)
	for x in near:
		if out.size() < count:
			out.append(x.id)
	same_pos.shuffle()
	rest.shuffle()
	for id in same_pos + rest:
		if out.size() >= count:
			break
		out.append(id)
	return out


func _usable_decoy(id: String, t_word: String, t_meaning: String, used: Dictionary) -> bool:
	if used.has(id) or not _words.has(id):
		return false
	var w: Dictionary = _words[id]
	return str(w.get("word", "")).to_lower() != t_word and str(w.get("meaning", "")) != t_meaning


static func levenshtein(a: String, b: String) -> int:
	var prev := PackedInt32Array()
	prev.resize(b.length() + 1)
	for j in b.length() + 1:
		prev[j] = j
	for i in range(1, a.length() + 1):
		var cur := PackedInt32Array()
		cur.resize(b.length() + 1)
		cur[0] = i
		for j in range(1, b.length() + 1):
			var cost := 0 if a[i - 1] == b[j - 1] else 1
			cur[j] = mini(mini(prev[j] + 1, cur[j - 1] + 1), prev[j - 1] + cost)
		prev = cur
	return prev[b.length()]


func _touch(id: String) -> Dictionary:
	if not _state.has(id):
		_state[id] = {"next_ok": -1.0e9, "wrong_i": 0, "right_streak": 0}
	return _state[id]


## Chọn nhóm theo tỉ lệ MIX; nhóm rỗng thì chia phần của nó cho nhóm còn lại.
func _roll_category(groups: Dictionary) -> String:
	var total := 0.0
	for k in MIX.keys():
		if not groups[k].is_empty():
			total += MIX[k]
	if total <= 0.0:
		return ""
	var roll := _rng.randf() * total
	for k in MIX.keys():
		if groups[k].is_empty():
			continue
		roll -= MIX[k]
		if roll <= 0.0:
			return k
	for k in MIX.keys():
		if not groups[k].is_empty():
			return k
	return ""


func _weighted(items: Array) -> String:
	var total := 0.0
	for x in items:
		total += maxf(x.score, 0.05)
	var roll := _rng.randf() * total
	for x in items:
		roll -= maxf(x.score, 0.05)
		if roll <= 0.0:
			return x.id
	return items[items.size() - 1].id
