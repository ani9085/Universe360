extends Control
## 연료 이름표. 우리 로켓을 눕혀 놓은 유리 연료통이라, 별빛이 꼬리에서 코 쪽으로 차오른다.
## 다음 편지에 드는 만큼에는 종이 깃발을 꽂는다. 모자라면 깃발이 빨강이고, 모자란 만큼을 우체국이 내기로 했으면 소인이 찍힌다.

const Say := preload("res://src/core/say.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Settings := preload("res://src/ui/settings.gd")
const Paid := preload("res://scenes/ui/postage_paid.gd")
const FLOW := preload("res://scenes/ui/shaders/starfuel.gdshader")

const HIGH := 54.0                 ## 유리관의 굵기
const ROOM := 42.0                 ## 깃발이 설 자리

var _wide := 412.0
var _value := 0.0
var _shown := -1.0
var _flag := -1.0
var _words := ""
var _flag_words := ""
var _paid := false              ## 모자란 우표값을 우체국이 낸다
var _tube: ColorRect
var _front: Control
var _tail: Texture2D = load("res://assets/things/tail.png")
var _nose: Texture2D = load("res://assets/things/nose.png")
var _shake := 0.0


func setup(wide: float) -> Control:
	_wide = wide
	custom_minimum_size = Vector2(wide, ROOM + _tail_size().y)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_tube = ColorRect.new()
	_tube.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var paint := ShaderMaterial.new()
	paint.shader = FLOW
	paint.set_shader_parameter("still", 1.0 if Settings.value("calm") else 0.0)
	_tube.material = paint
	add_child(_tube)
	_front = Control.new()
	_front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_front.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	Ui.full(_front)
	_front.draw.connect(_draw_front)
	add_child(_front)
	var area := _area()
	_tube.position = area.position
	_tube.size = area.size
	paint.set_shader_parameter("px", area.size)
	return self


## 모형에서 관을 물고 있는 놋쇠 고리는 지름 1.94, 날개까지는 2.84 다
func _tail_size() -> Vector2:
	var high := HIGH * 1.06 * 2.90 / 1.94
	return Vector2(high * _tail.get_width() / _tail.get_height(), high)


func _nose_size() -> Vector2:
	var high := HIGH * 1.06
	return Vector2(high * _nose.get_width() / _nose.get_height(), high)


func _area() -> Rect2:
	var left := _tail_size().x - 5.0
	return Rect2(left, ROOM + (_tail_size().y - HIGH) * 0.5, _wide - left - _nose_size().x + 5.0, HIGH)


## value, flag: 0~1. flag 가 -1 이면 깃발을 뽑는다. paid: 모자란 만큼은 우체국이 내므로 얼마가 드는지 대신 해결됐다고 적는다.
func show_value(value: float, words: String, flag: float = -1.0, flag_words: String = "", paid: bool = false) -> void:
	var before := _value
	_value = clampf(value, 0.0, 1.0)
	if paid:
		flag_words = Paid.words()
	if words != _words or flag != _flag or flag_words != _flag_words or paid != _paid:
		_front.queue_redraw()
	_words = words
	_flag = flag
	_flag_words = flag_words
	_paid = paid
	if _shown < 0.0 or Settings.value("calm"):
		_shown = _value
		_pour()
	elif _value > before + 0.001:
		_shake = 1.0


func _pour() -> void:
	(_tube.material as ShaderMaterial).set_shader_parameter("fill", _shown)


func _process(delta: float) -> void:
	if absf(_shown - _value) > 0.0005:
		_shown = lerpf(_shown, _value, 1.0 - exp(-delta * 3.0))
		_pour()
	if _shake > 0.0:
		_shake = maxf(_shake - delta * 0.9, 0.0)
		pivot_offset = size * 0.5
		rotation = sin(_shake * 26.0) * 0.022 * _shake


func _draw_front() -> void:
	var area := _area()
	var middle := area.get_center().y
	# 유리에 새긴 눈금
	for step: int in range(1, 10):
		var x := area.position.x + area.size.x * step / 10.0
		var long := 13.0 if step == 5 else 8.0
		_front.draw_line(Vector2(x, area.end.y - long), Vector2(x, area.end.y - 2.0), Color(Ui.INK, 0.62), 2.0)
	_front.draw_line(area.position, Vector2(area.end.x, area.position.y), Color(Ui.INK, 0.55), 2.0, true)
	_front.draw_line(Vector2(area.position.x, area.end.y), area.end, Color(Ui.INK, 0.55), 2.0, true)
	if _flag >= 0.0:
		_draw_flag(area)
	var tail := _tail_size()
	_front.draw_texture_rect(_tail, Rect2(0, middle - tail.y * 0.5, tail.x, tail.y), false)
	var nose := _nose_size()
	_front.draw_texture_rect(_nose, Rect2(_wide - nose.x, middle - nose.y * 0.5, nose.x, nose.y), false)
	# 글씨는 어느 빛깔 위에서도 읽히게 종이빛 테를 두른다
	var font := Ui.font("bold")
	var words := "%s  %s" % [Say.t("연료"), _words]
	var high := Ui.fitted(words, "bold", 24, area.size.x - 24.0)
	var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, high).x
	var at := Vector2(area.get_center().x - wide * 0.5, middle + high * 0.36)
	if _flag >= 0.0:                             # 깃대가 글을 지나가면 넓은 쪽으로 비켜 적는다
		var pole := _pole(area)
		if pole > at.x - 10.0 and pole < at.x + wide + 10.0:
			var after := area.end.x - pole > pole - area.position.x
			var room := (area.end.x - pole if after else pole - area.position.x) - 22.0
			if wide > room:                      # 긴 말은 남은 자리에 맞게 줄인다
				high = maxi(int(high * room / wide), 14)
				wide = font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, high).x
				at.y = middle + high * 0.36
			at.x = pole + 14.0 if after else pole - 14.0 - wide
	_front.draw_string_outline(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, high, 10, Ui.STAMP_PAPER)
	_front.draw_string(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, high, Ui.INK)


func _pole(area: Rect2) -> float:
	return area.position.x + clampf(area.size.x * _flag, 3.0, area.size.x - 3.0)


func _draw_flag(area: Rect2) -> void:
	var enough := _paid or _value >= _flag - 0.0001
	var mark := 34.0 if _paid else 0.0           # 소인이 찍힐 자리
	var x := _pole(area)
	var top := 4.0
	_front.draw_line(Vector2(x, area.end.y - 2.0), Vector2(x, top), Ui.INK, 5.0, true)
	_front.draw_line(Vector2(x, area.end.y - 3.0), Vector2(x, top + 1.0), Ui.STAMP_PAPER if enough else Ui.POSTBOX, 2.0, true)
	var font := Ui.font("bold")
	var high := Ui.fitted(_flag_words, "bold", Ui.SMALL, _wide - 60.0 - mark)
	var wide := font.get_string_size(_flag_words, HORIZONTAL_ALIGNMENT_LEFT, -1, high).x + 26.0 + mark
	var side := 1.0 if x + wide < _wide else -1.0
	var points := PackedVector2Array([Vector2(x, top), Vector2(x + side * wide, top), Vector2(x + side * (wide - 9.0), top + 15.0), Vector2(x + side * wide, top + 30.0), Vector2(x, top + 30.0)])
	_front.draw_colored_polygon(points, Ui.STAMP_PAPER if enough else Ui.POSTBOX)
	points.append(points[0])
	_front.draw_polyline(points, Ui.INK, 2.0, true)
	var left := x + 9.0 if side > 0.0 else x - wide + 17.0
	if _paid:
		Paid.draw_mark(_front, Vector2(left + 13.0, top + 15.0), 12.0, Ui.AIRBLUE, 0.0)
	_front.draw_string(font, Vector2(left + mark, top + 15.0 + high * 0.36), _flag_words, HORIZONTAL_ALIGNMENT_LEFT, -1, high, Ui.AIRBLUE if _paid else (Ui.INK if enough else Ui.PAPER))
