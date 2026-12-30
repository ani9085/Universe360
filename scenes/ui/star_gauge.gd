extends Control
## 별 모으기의 눈금. 얼마나 모았는지와, 어디까지 모으면 어느 별이 되는지를 한 줄에 보인다.

const Ui := preload("res://src/ui/ui_kit.gd")
const Own := preload("res://src/content/own_world.gd")
const BodyStyle := preload("res://scenes/space/body_style.gd")

const DOT := 12.0

var heap := 0.0:
	set(now):
		if absf(now - heap) > 0.002 or (now >= 1.0 and heap < 1.0):
			heap = now
			queue_redraw()


func setup(wide: float) -> Control:
	custom_minimum_size = Vector2(wide, 36)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	return self


func _draw() -> void:
	var y := size.y * 0.5
	var from := DOT
	var long := size.x - DOT * 2.0
	draw_line(Vector2(from, y), Vector2(from + long, y), Ui.PAPER_EDGE, 6.0)
	draw_line(Vector2(from, y), Vector2(from + long * clampf(heap, 0.0, 1.0), y), Ui.AIRBLUE, 6.0)
	for star: String in Own.STAR_ORDER:
		var at := Vector2(from + long * float(Own.GATHER[star]), y)
		var got: bool = heap >= float(Own.GATHER[star])
		draw_circle(at, DOT if got else DOT * 0.75, BodyStyle.star_color(float(Own.STARS[star]["kelvin"])) if got else Ui.PAPER, true, -1.0, true)
		draw_circle(at, DOT if got else DOT * 0.75, Ui.INK if got else Ui.INK_SOFT, false, 2.5, true)
