extends Control
## 별 하나와 그 둘레의 행성을 안쪽부터 한 줄로 그린다. 크기 순서는 실제이고(차이는 줄였다), 색은 온도이다.

signal picked(planet: Array)

const Say := preload("res://src/core/say.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const BodyStyle := preload("res://scenes/space/body_style.gd")
const HEAT := [[60.0, "#7fa3c7"], [200.0, "#a9c6d6"], [290.0, "#93b48a"], [420.0, "#dcb878"], [900.0, "#cf7a4a"], [2200.0, "#9c3b2c"]]

var _temperature := 5700.0
var _planets: Array = []
var _over := -1


## planets: [[이름, 주기(일), 반지름(지구=1) 또는 null, 온도(K) 또는 null, 찾은 해]…]
func setup(temperature: float, planets: Array, wide: float) -> Control:
	_temperature = temperature
	_planets = planets.duplicate()
	_planets.sort_custom(func(a: Array, b: Array) -> bool: return (float(a[1]) if a[1] != null else 1.0e9) < (float(b[1]) if b[1] != null else 1.0e9))
	custom_minimum_size = Vector2(wide, 92)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	return self


static func warmth(kelvin: float) -> Color:
	if kelvin <= HEAT[0][0]:
		return Color(HEAT[0][1])
	for index: int in range(1, HEAT.size()):
		if kelvin <= HEAT[index][0]:
			return Color(HEAT[index - 1][1]).lerp(Color(HEAT[index][1]), (kelvin - HEAT[index - 1][0]) / (HEAT[index][0] - HEAT[index - 1][0]))
	return Color(HEAT[-1][1])


## 행성을 누르면 고른 순서(안쪽부터)를 알려 준다.
func pickable() -> Control:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tooltip_text = Say.t("행성을 누르면 그곳을 보여 줘요")
	return self


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var over := _at(event.position.x)
		if over != _over:
			_over = over
			queue_redraw()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _at(event.position.x) >= 0:
		accept_event()
		picked.emit(_planets[_at(event.position.x)])


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		_over = -1
		queue_redraw()


func _at(x: float) -> int:
	return clampi(int((x - 62.0) / ((size.x - 92.0) / maxf(_planets.size(), 1.0))), 0, _planets.size() - 1) if x > 50.0 and not _planets.is_empty() else -1


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Ui.NIGHT)
	var middle := size.y * 0.42
	var star := BodyStyle.star_color(_temperature)
	draw_circle(Vector2(-34, middle), 74.0, Color(star, 0.28), true, -1.0, true)
	draw_circle(Vector2(-34, middle), 62.0, star, true, -1.0, true)
	var from := 62.0
	var step := (size.x - from - 30.0) / maxf(_planets.size(), 1.0)
	draw_line(Vector2(32, middle), Vector2(size.x - 12, middle), Color(Ui.PAPER, 0.25), 1.0)
	for index: int in range(_planets.size()):
		var planet: Array = _planets[index]
		var at := Vector2(from + step * (index + 0.5), middle)
		var radius: float = clampf(6.4 * pow(float(planet[2]) if planet[2] != null else 1.0, 0.52), 3.5, minf(step * 0.48, 28.0))
		var color := warmth(float(planet[3])) if planet[3] != null else Color("#9aa6b2")
		if index == _over:
			draw_circle(at, radius + 5.0, Ui.STAR, true, -1.0, true)
		draw_circle(at, radius, color, true, -1.0, true)
		# 별 반대쪽은 그늘
		draw_arc(at, radius * 0.78, -PI * 0.42, PI * 0.42, 20, color.darkened(0.38), radius * 0.42, true)
		var letter: String = str(planet[0]).get_slice(" ", str(planet[0]).get_slice_count(" ") - 1)
		var wide := Ui.font("text").get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL).x
		if wide < step + 6.0:
			draw_string(Ui.font("text"), Vector2(at.x - wide * 0.5, size.y - 9), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL, Ui.PAPER)
