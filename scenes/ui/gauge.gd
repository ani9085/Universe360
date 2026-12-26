extends Control
## 색 물이 차오르는 가로 유리관. 채운 만큼 색을 채우고, 필요한 곳에는 눈금 하나를 세운다.

const Ui := preload("res://src/ui/ui_kit.gd")
const Settings := preload("res://src/ui/settings.gd")

var _color := Ui.INK
var _value := 0.0
var _shown := -1.0
var _tick := -1.0


func setup(color: Color, thick: float = 10.0) -> Control:
	_color = color
	custom_minimum_size.y = thick + 12.0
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
	tube(self, Rect2(1, 2, size.x - 2.0, size.y - 4.0), _shown, _color)
	if _tick >= 0.0:
		var x := clampf(size.x * _tick, 2.0, size.x - 2.0)
		draw_line(Vector2(x, 0), Vector2(x, size.y), Ui.POSTBOX, 3.0)


## 유리관 한 개. 놀이판 위에도 같은 관을 그린다(game_sheet.gd 의 tube).
static func tube(c: CanvasItem, area: Rect2, value: float, color: Color) -> void:
	var round_ := int(area.size.y * 0.5)
	c.draw_style_box(Ui.box(Ui.INK, 0, 0, round_), area)
	var inside := area.grow(-2.5)
	round_ = int(inside.size.y * 0.5)
	c.draw_style_box(Ui.box(Ui.STAMP_PAPER, 0, 0, round_), inside)
	if value > 0.002:
		var long := maxf(inside.size.x * minf(value, 1.0), inside.size.y)
		c.draw_style_box(Ui.box(color, 0, 0, round_), Rect2(inside.position, Vector2(long, inside.size.y)))
		var low := Rect2(inside.position + Vector2(round_, inside.size.y * 0.66), Vector2(maxf(long - round_ * 2.0, 0.0), inside.size.y * 0.18))
		c.draw_style_box(Ui.box(Color(Ui.INK, 0.20), 0, 0, 2), low)
	# 유리의 윤
	c.draw_style_box(Ui.box(Color(1, 1, 1, 0.62), 0, 0, 2), Rect2(inside.position + Vector2(round_, inside.size.y * 0.16), Vector2(inside.size.x - round_ * 2.0, maxf(inside.size.y * 0.17, 2.0))))
	for step: int in range(1, 4):
		var x := inside.position.x + inside.size.x * step * 0.25
		c.draw_line(Vector2(x, inside.end.y - inside.size.y * 0.36), Vector2(x, inside.end.y - 1.0), Color(Ui.INK, 0.55), 1.5)
