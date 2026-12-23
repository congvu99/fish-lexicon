class_name BossTyping
extends RefCounted
## Gõ từ để hạ cá boss: chỉ nhận chữ đúng tiếp theo (không phân biệt hoa thường).
## Sai 3 chữ liên tiếp → tự lộ 1 chữ gợi ý. Từ có dấu cách/gạch nối/nháy thì gõ cả ký tự đó.

const WRONG_FOR_HINT := 3

var target: String = ""
var typed: String = ""
var hints: int = 0
var wrong_total: int = 0
var _wrong_streak: int = 0


func _init(word: String) -> void:
	target = word.strip_edges().to_lower()


func is_done() -> bool:
	return typed.length() >= target.length()


## Trả "ok" | "wrong" | "hint" | "done". "hint" = sai đủ 3 lần, đã tự thêm 1 chữ đúng.
func input_char(c: String) -> String:
	if is_done() or c.length() != 1:
		return "done" if is_done() else "wrong"
	if c.to_lower() == target[typed.length()]:
		typed += target[typed.length()]
		_wrong_streak = 0
		return "done" if is_done() else "ok"
	wrong_total += 1
	_wrong_streak += 1
	if _wrong_streak >= WRONG_FOR_HINT:
		_wrong_streak = 0
		hints += 1
		typed += target[typed.length()]
		return "done" if is_done() else "hint"
	return "wrong"


## Kết quả đủ để tính là nhớ chủ động: gợi ý không quá 1/3 số chữ.
func is_clean_recall() -> bool:
	return hints * 3 <= target.length()


func display() -> String:
	var rest := ""
	for i in range(typed.length(), target.length()):
		rest += " " if target[i] == " " else "_"
	return typed.to_upper() + rest
