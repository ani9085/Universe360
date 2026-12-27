extends Button
## 화면 말 하나를 담은 우표. 그 말의 인사와 이름이 그 말로 적혀 있어서, 지금 말을 못 읽는 사람도 제 말을 알아본다.
## 지금 쓰는 말에는 소인이 찍힌다.

const Say := preload("res://src/core/say.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Settings := preload("res://src/ui/settings.gd")
const Stamp := preload("res://scenes/ui/stamp.gd")

## 우표의 잉크. 이웃한 우표끼리 색이 갈리게 돌려 쓴다
const INKS: Array = [Color("#285b9a"), Color("#a4472c"), Color("#2f6f5b"), Color("#6a4a8c"), Color("#8a5a14"), Color("#2b6a80")]

var _tongue := ""
var _marked := false
var _over := 0.0


func setup(tongue: String, wide: float, marked: bool, callback: Callable) -> Button:
	_tongue = tongue
	_marked = marked
	custom_minimum_size = Vector2(wide, roundf(wide * 1.16))
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	add_theme_stylebox_override("focus", Ui.outline(Ui.AIRBLUE, 4, 2, 3))
	pressed.connect(func() -> void: Ui.Sfx.play("click"))
	pressed.connect(callback)
	for changed: Signal in [button_down, button_up, mouse_entered, mouse_exited]:
		changed.connect(queue_redraw)
	return self


func _process(delta: float) -> void:
	var goal := 1.0 if is_hovered() or has_focus() else 0.0
	if absf(goal - _over) > 0.004:
		_over = lerpf(_over, goal, 1.0 - exp(-delta * 18.0))
		queue_redraw()


func _draw() -> void:
	var calm: bool = Settings.value("calm")
	var lift := 0.0 if calm else _over
	var grow := 0.96 if is_pressed() and not calm else 1.0
	draw_set_transform(size * 0.5 - Vector2(0, lift * 4.0), lift * -0.02, Vector2.ONE * grow)
	var corner := -size * 0.5
	var points := Stamp._shifted(Stamp._perforated(size), corner)
	draw_colored_polygon(Stamp._shifted(points, Vector2(0, 3.0 + _over * 3.0)), Color(Ui.NIGHT, 0.22))
	draw_colored_polygon(points, Ui.STAMP_PAPER)
	var ink: Color = INKS[Say.TONGUES.keys().find(_tongue) % INKS.size()]
	var edge := size.x * 0.085
	var art := Rect2(corner + Vector2(edge, edge), Vector2(size.x - edge * 2.0, size.x * 0.70))
	draw_rect(art, ink)
	# 둥근 지평선 위로 뜬 별 하나와 인사
	var low := art.end.y
	var hill := PackedVector2Array([Vector2(art.position.x, low)])
	for step: int in range(17):
		var x := step / 16.0
		hill.append(Vector2(lerpf(art.position.x, art.end.x, x), low - art.size.y * (0.16 + 0.14 * sin(x * PI))))
	hill.append(Vector2(art.end.x, low))
	draw_colored_polygon(hill, ink.darkened(0.32))
	draw_colored_polygon(Stamp.star_points(Vector2(art.position.x + art.size.x * 0.16, art.position.y + art.size.y * 0.20), size.x * 0.05), Ui.STAR)
	_words(Say.HELLOS[_tongue], art.position.y + art.size.y * 0.60, size.x * 0.21, Ui.STAMP_PAPER, art.size.x * 0.90)
	_words(Say.TONGUES[_tongue], corner.y + size.y - size.x * 0.115, size.x * 0.135, Ui.INK, size.x * 0.84)
	if _marked:
		var unit := size.x / 100.0
		var at := Vector2(art.end.x - 13.0 * unit, art.position.y + 13.0 * unit)
		var red := Color(Ui.POSTBOX, 0.95)
		draw_circle(at, 15.0 * unit, Ui.STAMP_PAPER, true, -1.0, true)
		draw_arc(at, 14.0 * unit, 0, TAU, 48, red, 2.2 * unit, true)
		draw_colored_polygon(Stamp.star_points(at, 8.0 * unit), red)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 가운데에 맞춰 적는다. 넘치면 글자를 줄인다
func _words(words: String, line: float, high: float, color: Color, most: float) -> void:
	var font: Font = Ui.polish_font() if _tongue == "pl" else Ui.font("bold")
	var fit := int(high)
	while fit > 10 and font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, fit).x > most:
		fit -= 1
	var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, fit).x
	draw_string(font, Vector2(-wide * 0.5, line), words, HORIZONTAL_ALIGNMENT_LEFT, -1, fit, color)


## 지금 말의 우표 한 장과, 그 뒤로 비어져 나온 다른 말의 우표 둘. 첫 화면에 놓는다.
static func pile(callback: Callable) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(182, 142)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var others: Array = ["en", "ja", "ko"].filter(func(tongue: String) -> bool: return tongue != Say.tongue).slice(0, 2)
	for index: int in range(2):
		var back := new() as Button
		back.setup(others[index], 92.0, false, callback)
		back.focus_mode = Control.FOCUS_NONE
		back.position = Vector2(30 - index * 26, 16 + index * 14)
		back.rotation = -0.16 - index * 0.13
		holder.add_child(back)
		holder.move_child(back, 0)
	var top := new() as Button
	top.setup(Say.tongue, 112.0, false, callback)
	top.position = Vector2(66, 4)
	top.rotation = 0.04
	holder.add_child(top)
	return holder
