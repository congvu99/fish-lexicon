extends SceneTree
## Chơi thử trên máy dev không cần server LingoBrain: nạp words.json + audio thật của repo eng,
## lịch ôn giả lập trong RAM. Không ghi sự kiện, không gửi gì lên server, trả lại tiến trình thật khi thoát.
## Godot --path . --script res://tools/play_demo.gd -- [đường dẫn repo eng, mặc định D:/project/eng]


func _initialize() -> void:
	var n = load("res://tools/play_demo_node.gd").new()
	if OS.get_cmdline_user_args().size() > 0:
		n.eng_dir = OS.get_cmdline_user_args()[0]
	root.add_child.call_deferred(n)
