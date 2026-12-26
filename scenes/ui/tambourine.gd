extends Button
## 춤판의 탬버린. 음악의 박마다 살짝 부풀고, 박자에 맞춰 치면(Space) 방울이 찰랑이며 별이 튄다.

const Ui := preload("res://src/ui/ui_kit.gd")
const Icons := preload("res://src/ui/icons.gd")
const Beat := preload("res://src/ui/beat.gd")
const ART := 124.0
const NAME := 30.0

var _words := ""
var _key := ""
var _shake := 0.0
var _good := 0.0
var _turn := 1.0


func setup(words: String, key: String, callback: Callable) -> Button:
	_words = words
	_key = key
	focus_mode = Control.FOCUS_NONE
	tooltip_text = words if key.is_empty() else "%s (%s)" % [words, key]
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var wide := Ui.font("bold").get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL).x + 12.0 + _key_wide()
	custom_minimum_size = Vector2(maxf(ART + 12.0, ceilf(wide)), ART + NAME)
	for state: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button_down.connect(callback)
	return self


func _key_wide() -> float:
	if _key.is_empty():
		return 0.0
	return Ui.font("bold").get_string_size(_key, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL - 2).x + 14.0


## good: 박자에 딱 맞았는지
func hit(good: bool) -> void:
	_shake = 1.0
	_turn = -_turn
	_good = 1.0 if good else 0.0


func _process(delta: float) -> void:
	_shake = maxf(_shake - delta * 4.5, 0.0)
	_good = maxf(_good - delta * 2.4, 0.0)
	queue_redraw()


func _draw() -> void:
	var calm: bool = Ui.Settings.value("calm")
	var middle := Vector2(size.x * 0.5, ART * 0.5)
	var beat := fposmod(Beat.now(), 1.0)
	var swell := 0.0 if calm else exp(-beat * 5.0) * 0.07
	# 박마다 번지는 고리. 언제 쳐야 할지 눈으로도 보인다
	draw_arc(middle, ART * (0.40 + 0.12 * minf(beat * 1.6, 1.0)), 0.0, TAU, 60, Color(Ui.AIRBLUE, 0.55 * (1.0 - beat)), 3.0, true)
	draw_set_transform(middle, 0.0 if calm else sin(_shake * 16.0) * _shake * 0.22 * _turn, Vector2.ONE * (0.90 + swell - (0.05 * _shake if not calm else 0.0)))
	draw_texture_rect(Icons.thing("dance"), Rect2(Vector2(-ART, -ART) * 0.5, Vector2(ART, ART)), false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _good > 0.0:
		var out := ART * (0.62 - 0.14 * _good)
		for ray: int in range(8):
			var way := Vector2.from_angle(TAU * ray / 8.0 + 0.2)
			_star(middle + way * out, 9.0 * _good + 2.0, Color(Ui.STAR, minf(_good * 2.0, 1.0)))
	var font := Ui.font("bold")
	var wide := font.get_string_size(_words, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL).x
	var cap := _key_wide()
	var left := (size.x - wide - (8.0 + cap if cap > 0.0 else 0.0)) * 0.5
	draw_string(font, Vector2(left, ART + 23.0), _words, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL, Ui.INK)
	if _key.is_empty():
		return
	var box := Rect2(left + wide + 8.0, ART + 4.0, cap, 24.0)
	draw_rect(box, Ui.STAMP_PAPER)
	draw_rect(box, Ui.AIRBLUE, false, 2.0)
	draw_string(font, box.position + Vector2(7.0, 18.0), _key, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL - 2, Ui.AIRBLUE)


func _star(at: Vector2, big: float, color: Color) -> void:
	var points := PackedVector2Array()
	for corner: int in range(10):
		points.append(at + Vector2.from_angle(-PI * 0.5 + TAU * corner / 10.0) * (big if corner % 2 == 0 else big * 0.46))
	draw_colored_polygon(points, color)
