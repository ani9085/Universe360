extends Button
## 화면 아래에 놓인 물건 단추. 이 세계의 모형을 찍은 스티커 한 장이고, 밑에 이름, 모서리에 글쇠가 붙는다.

const Say := preload("res://src/core/say.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Icons := preload("res://src/ui/icons.gd")
const Settings := preload("res://src/ui/settings.gd")
const Touch := preload("res://src/ui/touch.gd")
const ART := 72.0
const LINE := 28.0

var words := "":
	set(value):
		words = Say.tight(value)
		tooltip_text = "" if Touch.on else "%s (%s)" % [words, _key]
		_fit()

var _thing: Texture2D
var _key := ""
var _over := 0.0


func setup(thing: String, name_: String, key: String, callback: Callable) -> Button:
	_thing = Icons.thing(thing)
	_key = key
	words = name_
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	size_flags_vertical = Control.SIZE_SHRINK_END
	for state: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	pressed.connect(func() -> void: Ui.Sfx.play("click"))
	pressed.connect(callback)
	button_down.connect(queue_redraw)
	button_up.connect(queue_redraw)
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	return self


## 같은 자리의 단추를 다른 물건으로 바꾼다(내 행성에서는 기지 대신 꾸미기)
func swap(thing: String, name_: String) -> void:
	if words == Say.tight(name_):
		return
	_thing = Icons.thing(thing)
	words = name_


func _fit() -> void:
	var wide := Ui.font("bold").get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL).x
	custom_minimum_size = Vector2(maxf(ceilf(wide) + 16.0, ART + 8.0), ART + LINE)
	queue_redraw()


func _process(delta: float) -> void:
	var goal := 1.0 if is_hovered() else 0.0
	if absf(goal - _over) > 0.004:
		_over = lerpf(_over, goal, 1.0 - exp(-delta * 18.0))
		queue_redraw()


## 물건이 놓인 자리의 오른쪽 위 모서리. 새 편지 같은 쪽지가 여기 붙는다.
func corner() -> Vector2:
	return Vector2(size.x * 0.5 + ART * 0.5, 0.0)


func _draw() -> void:
	var calm: bool = Settings.value("calm")
	var middle := Vector2(size.x * 0.5, ART * 0.5)
	var lift := 0.0 if calm else _over * 6.0 - (5.0 if button_pressed or is_pressed() else 0.0)
	var grow := 0.96 if is_pressed() and not calm else 1.0
	# 땅에 놓인 그림자
	draw_set_transform(Vector2(middle.x, ART - 4.0), 0.0, Vector2(1.0, 0.2))
	draw_circle(Vector2.ZERO, ART * 0.40, Color(Ui.NIGHT, 0.30), true, -1.0, true)
	draw_set_transform(middle - Vector2(0, lift), -0.07 * (0.0 if calm else _over), Vector2.ONE * grow)
	draw_texture_rect(_thing, Rect2(Vector2(-ART, -ART) * 0.5, Vector2(ART, ART)), false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# 이름. 올려 두면 종이 이름표가 된다
	var font := Ui.font("bold")
	var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL).x
	var at := Vector2(middle.x - wide * 0.5, ART + 20.0)
	if is_hovered():
		draw_style_box(Ui.box(Ui.STAMP_PAPER, 0, 0, 5), Rect2(at.x - 8.0, ART + 1.0, wide + 16.0, 27.0))
		draw_string(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL, Ui.INK)
	else:
		draw_string_outline(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL, 9, Ui.INK)
		draw_string(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL, Ui.PAPER)
	if Touch.on:
		return
	# 글쇠
	var high := 15
	var cap := maxf(font.get_string_size(_key, HORIZONTAL_ALIGNMENT_LEFT, -1, high).x + 12.0, 24.0)
	var place := Rect2(middle.x + ART * 0.5 - cap * 0.62, ART - 27.0, cap, 25.0)
	draw_style_box(Ui.raised(Ui.STAMP_PAPER, Ui.INK, 0, 0, false, 2), place)
	var long := font.get_string_size(_key, HORIZONTAL_ALIGNMENT_LEFT, -1, high).x
	draw_string(font, Vector2(place.get_center().x - long * 0.5, place.position.y + 16.0), _key, HORIZONTAL_ALIGNMENT_LEFT, -1, high, Ui.INK)
