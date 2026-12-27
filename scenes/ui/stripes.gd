extends Control
## 항공 봉투 가장자리 줄무늬. 펼친 종이의 윗변에만 쓴다.

const Ui := preload("res://src/ui/ui_kit.gd")
const STEP := 26.0


func _init() -> void:
	custom_minimum_size.y = 10
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func _draw() -> void:
	var high := size.y
	draw_rect(Rect2(Vector2.ZERO, size), Ui.STAMP_PAPER)
	var x := -high
	var turn := 0
	while x < size.x:
		var ink := Ui.POSTBOX if turn % 2 == 0 else Ui.AIRBLUE
		draw_colored_polygon(PackedVector2Array([Vector2(x + high, 0), Vector2(x + high + STEP * 0.62, 0), Vector2(x + STEP * 0.62, high), Vector2(x, high)]), ink)
		x += STEP
		turn += 1
