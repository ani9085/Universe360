extends RefCounted
## 검사 창을 --size=1920x1080 으로 부른 크기 그대로 지킨다.
## 윈도우는 테두리 있는 창을 모니터보다 크게 두지 않아서, 모니터가 꺼져 해상도가 낮아지면 검사 화면도 함께 작아진다.
## 테두리 없는 창은 누르지 않는다.


static func hold(window: Window) -> void:
	for word: String in preload("res://src/dev/args.gd").list():
		if word.begins_with("--size="):
			_make(window, Vector2i(int(word.get_slice("=", 1).get_slice("x", 0)), int(word.get_slice("x", 1))))


static func _make(window: Window, wanted: Vector2i) -> void:
	if window.size == wanted:
		return
	window.unresizable = true
	window.borderless = true
	window.size = wanted
	window.position = Vector2i.ZERO
	print("창 크기  ", window.size, "  모니터  ", DisplayServer.screen_get_size())
