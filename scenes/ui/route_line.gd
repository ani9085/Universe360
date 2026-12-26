extends Control
## 날아가는 길. 떠난 곳에서 닿을 곳까지 점선을 긋고, 지나온 만큼 우리 로켓이 나아간다.

const Ui := preload("res://src/ui/ui_kit.gd")
const Icons := preload("res://src/ui/icons.gd")
const Settings := preload("res://src/ui/settings.gd")
const HIGH := 46.0
const SIDE := 64.0

var _value := 0.0
var _time := 0.0
var _drawn := -1.0


func _init() -> void:
	custom_minimum_size.y = HIGH
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_value(value: float) -> void:
	_value = clampf(value, 0.0, 1.0)


func _process(delta: float) -> void:
	var calm: bool = Settings.value("calm")
	_time += delta
	if absf(_value - _drawn) > 0.0004 or not calm:
		_drawn = _value
		queue_redraw()


## 길은 가운데가 살짝 솟은 활 모양이다.
func _spot(t: float) -> Vector2:
	return Vector2(lerpf(20.0, size.x - 26.0, t), HIGH * 0.70 - sin(t * PI) * 9.0)


func _draw() -> void:
	var here := maxf(_value, 0.0)
	# 지나온 길은 이어진 줄, 갈 길은 점선
	var dashes := int(size.x / 18.0)
	for index: int in range(dashes):
		var a := (index + 0.12) / dashes
		if a >= here:
			draw_line(_spot(a), _spot(minf((index + 0.62) / dashes, 1.0)), Ui.INK_SOFT, 3.0, true)
	if here > 0.004:
		var trail := PackedVector2Array()
		for index: int in range(33):
			trail.append(_spot(here * index / 32.0))
		draw_polyline(trail, Ui.AIRBLUE, 5.0, true)
	# 떠난 곳의 소인과 닿을 곳의 깃발
	var home := _spot(0.0)
	draw_circle(home, 9.0, Ui.PAPER, true, -1.0, true)
	draw_arc(home, 8.5, 0, TAU, 40, Ui.AIRBLUE, 3.0, true)
	draw_circle(home, 4.0, Ui.AIRBLUE, true, -1.0, true)
	var goal := _spot(1.0)
	draw_line(goal + Vector2(0, 4), goal + Vector2(0, -27), Ui.INK, 3.0, true)
	draw_colored_polygon(PackedVector2Array([goal + Vector2(1, -27), goal + Vector2(23, -20), goal + Vector2(1, -13)]), Ui.POSTBOX)
	# 로켓. 그림에서 코가 오른쪽을 본다
	var ahead := _spot(minf(here + 0.01, 1.0)) - _spot(maxf(here - 0.01, 0.0))
	var sway := 0.0 if Settings.value("calm") else sin(_time * 5.0) * 1.6
	draw_set_transform(_spot(here) + Vector2(0, -4.0 + sway), ahead.angle(), Vector2.ONE)
	draw_texture_rect(Icons.thing("rocket"), Rect2(Vector2(-SIDE, -SIDE) * 0.5, Vector2(SIDE, SIDE)), false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
