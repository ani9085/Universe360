extends Control
## 친밀도 하트. 한 단계에 하나씩, 점수만큼 아래에서부터 차오른다.

const Settings := preload("res://src/ui/settings.gd")
const SIDE := 40.0

var _count := 4
var _value := 0.0
var _shown := -1.0
var _heart: Texture2D = load("res://assets/things/bond.png")
var _hollow: Texture2D = load("res://assets/things/bond_empty.png")
var _pulse := 0.0
var _place := ""


func setup(count: int) -> Control:
	_count = count
	custom_minimum_size = Vector2(count * (SIDE - 3.0) + 3.0, SIDE)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return self


## value: 다 찬 하트의 수(소수점은 차오르는 하트). 같은 곳에서 늘었으면 참을 돌려준다.
func show_value(value: float, place: String = "") -> bool:
	if place != _place:
		_place = place
		_shown = -1.0
	var up := _shown >= 0.0 and value > _value + 0.001
	if absf(value - _value) > 0.0001 or _shown < 0.0:
		_value = value
		queue_redraw()
	if _shown < 0.0 or Settings.value("calm"):
		_shown = value
	if up:
		_pulse = 1.0
	return up


func _process(delta: float) -> void:
	if absf(_shown - _value) > 0.001 or _pulse > 0.0:
		_shown = lerpf(_shown, _value, 1.0 - exp(-delta * 3.0))
		_pulse = 0.0 if Settings.value("calm") else maxf(_pulse - delta * 0.8, 0.0)
		queue_redraw()


func _draw() -> void:
	var art := _heart.get_size()
	# 그림에서 하트가 실제로 놓인 높이(흰 테 안쪽)
	var top := 0.09
	var low := 0.90
	for index: int in range(_count):
		var part := clampf(_shown - index, 0.0, 1.0)
		var grow := 1.0 + (0.16 * absf(sin(_pulse * PI * 3.0)) if index == int(_value - 0.001) else 0.0)
		var side := SIDE * grow
		var at := Vector2(index * (SIDE - 3.0) + (SIDE - side) * 0.5, (SIDE - side) * 0.5)
		if part < 1.0:
			draw_texture_rect(_hollow, Rect2(at, Vector2(side, side)), false)
		if part > 0.0:
			var cut := 0.0 if part >= 1.0 else lerpf(low, top, part)
			draw_texture_rect_region(_heart, Rect2(at + Vector2(0, side * cut), Vector2(side, side * (1.0 - cut))), Rect2(Vector2(0, art.y * cut), Vector2(art.x, art.y * (1.0 - cut))))
