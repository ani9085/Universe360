extends Control
## 가느다란 눈금 막대. 채운 만큼 색을 칠하고, 필요한 곳에는 눈금 하나를 세운다.

const Ui := preload("res://src/ui/ui_kit.gd")
const Settings := preload("res://src/ui/settings.gd")

var _color := Ui.INK
var _value := 0.0
var _shown := -1.0
var _tick := -1.0


func setup(color: Color, thick: float = 10.0) -> Control:
	_color = color
	custom_minimum_size.y = thick + 6.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	return self


## tick: 0~1 자리에 세울 눈금(없으면 -1)
func show_value(value: float, tick: float = -1.0) -> void:
	_value = clampf(value, 0.0, 1.0)
	_tick = tick
	if _shown < 0.0 or Settings.value("calm"):
		_shown = _value
	queue_redraw()


func _process(delta: float) -> void:
	if absf(_shown - _value) > 0.001:
		_shown = lerpf(_shown, _value, 1.0 - exp(-delta * 6.0))
		queue_redraw()


func _draw() -> void:
	var thick := size.y - 6.0
	var line := Rect2(0, 3, size.x, thick)
	draw_rect(line, Ui.PAPER_SHADE)
	draw_rect(Rect2(0, 3, size.x * maxf(_shown, 0.0), thick), _color)
	draw_rect(line, Ui.INK, false, 1.5)
	if _tick >= 0.0:
		var x := clampf(size.x * _tick, 2.0, size.x - 2.0)
		draw_line(Vector2(x, 0), Vector2(x, size.y), Ui.POSTBOX, 3.0)
