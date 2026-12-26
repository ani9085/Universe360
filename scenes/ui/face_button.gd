extends Button
## 표정 우표 한 장. 주인공의 진짜 인형이 그 표정을 짓고 있고, 고르면 소인이 찍힌다. 올려 두거나 고른 동안에만 살아 움직인다.

const Ui := preload("res://src/ui/ui_kit.gd")
const Stamp := preload("res://scenes/ui/stamp.gd")
const Portrait := preload("res://scenes/ui/portrait.gd")
const WIDE := 96.0
const TALL := 106.0
const NAME := 30.0
const EDGE := 7.0
const RATE := 1.0 / 15.0

var chosen := false:
	set(value):
		chosen = value
		queue_redraw()
		_mark.queue_redraw()

var _words := ""
var _key := ""
var _portrait: SubViewportContainer
var _mark := Control.new()
var _over := 0.0
var _wait := 0.0
var _warm := 4                 ## 처음 몇 장은 그려야 표정이 자리를 잡는다


func setup(hero: String, face: String, words: String, key: String, callback: Callable) -> Button:
	_words = words
	_key = key
	var name_wide := Ui.font("bold").get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL).x
	custom_minimum_size = Vector2(maxf(WIDE, ceilf(name_wide) + 8.0), TALL + NAME)
	focus_mode = Control.FOCUS_NONE
	tooltip_text = words if key.is_empty() else "%s (%s)" % [words, key]
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_portrait = Portrait.new()
	_portrait.setup(hero, {"size": Vector2.ZERO, "look": {"helmet": false, "seed": 0.0}, "yaw": 8.0})
	_portrait.size = Vector2(WIDE, TALL) - Vector2(EDGE, EDGE) * 2.0
	_portrait.frame_face(0.50, WIDE / TALL)
	add_child(_portrait)
	_portrait.figure.feel(face, 1.0e9)
	_portrait.once()
	Ui.full(_mark)
	_mark.draw.connect(_draw_mark)
	add_child(_mark)
	pressed.connect(callback)
	for changed: Signal in [button_down, button_up, mouse_entered, mouse_exited]:
		changed.connect(queue_redraw)
	resized.connect(func() -> void: _portrait.position = Vector2(_left() + EDGE, EDGE))
	return self


func _left() -> float:
	return (size.x - WIDE) * 0.5


func _process(delta: float) -> void:
	var goal := 1.0 if is_hovered() or chosen else 0.0
	if absf(goal - _over) > 0.004:
		_over = lerpf(_over, goal, 1.0 - exp(-delta * 18.0))
		_portrait.position.y = EDGE - _rise()
		queue_redraw()
		_mark.queue_redraw()
	_wait -= delta
	if _wait <= 0.0 and (_warm > 0 or goal > 0.0):
		_wait = RATE
		_warm -= 1
		_portrait.once()


func _rise() -> float:
	return 0.0 if Ui.Settings.value("calm") else _over * 5.0 - (4.0 if is_pressed() else 0.0)


func _draw() -> void:
	var at := Vector2(_left(), -_rise())
	var points := Stamp._perforated(Vector2(WIDE, TALL))
	draw_colored_polygon(Stamp._shifted(points, Vector2(_left() + 1.0, 4.0)), Color(Ui.NIGHT, 0.24))
	draw_colored_polygon(Stamp._shifted(points, at), Ui.STAMP_PAPER)
	draw_rect(Rect2(at + Vector2(EDGE, EDGE), Vector2(WIDE, TALL) - Vector2(EDGE, EDGE) * 2.0), Ui.AIRBLUE.lerp(Ui.PAPER, 0.62) if chosen else Ui.PAPER_SHADE)
	var font := Ui.font("bold")
	var wide := font.get_string_size(_words, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL).x
	draw_string(font, Vector2((size.x - wide) * 0.5, TALL + 22.0), _words, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL, Ui.AIRBLUE if chosen else Ui.INK)


## 모서리의 소인에 숫자 글쇠. 고르면 진하게 찍힌다.
func _draw_mark() -> void:
	if _key.is_empty() and not chosen:
		return
	var at := Vector2(_left() + WIDE - 12.0, TALL - 12.0 - _rise())
	_mark.draw_circle(at, 14.0, Ui.AIRBLUE if chosen else Ui.STAMP_PAPER, true, -1.0, true)
	_mark.draw_arc(at, 14.0, 0, TAU, 40, Ui.AIRBLUE, 2.0, true)
	var font := Ui.font("bold")
	var wide := font.get_string_size(_key, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL).x
	_mark.draw_string(font, at + Vector2(-wide * 0.5, 7.0), _key, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL, Ui.PAPER if chosen else Ui.AIRBLUE)
