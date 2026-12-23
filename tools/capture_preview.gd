extends SceneTree
## Chụp ảnh màn chơi để soát đồ hoạ (cần GPU, không chạy headless).
## Godot --path . --script res://tools/capture_preview.gd -- <thư mục ảnh>
## Dùng bộ từ mẫu trong RAM, không gọi server, không ghi sự kiện thật.


func _initialize() -> void:
	var n = load("res://tools/capture_preview_node.gd").new()
	if OS.get_cmdline_user_args().size() > 0:
		n.out_dir = OS.get_cmdline_user_args()[0]
	root.add_child.call_deferred(n)
