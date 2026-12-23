class_name TestBase
extends Node
## Assert tối giản cho tests/run_tests.gd (không phụ thuộc addon).

var errors: Array = []


func check(cond: bool, msg: String) -> void:
	if not cond:
		errors.append(msg)


func check_eq(a, b, msg: String) -> void:
	if a != b:
		errors.append("%s: expected %s, got %s" % [msg, str(b), str(a)])


func check_near(a: float, b: float, eps: float, msg: String) -> void:
	if absf(a - b) > eps:
		errors.append("%s: expected ~%s, got %s" % [msg, str(b), str(a)])
