extends Control
## 이정표의 판자. 단추 뒤에 깔려서, 한쪽 끝이 뾰족한 나무판 모양을 그린다.

const Ui := preload("res://src/ui/ui_kit.gd")

var _button: Button
var _main_one := false
var _tilt := 0.0


## 단추의 글과 하는 일은 그대로 두고 겉모습만 판자로 바꾼다.
static func dress(button: Button, main_one: bool, index: int) -> void:
	for state: String in ["normal", "hover", "pressed"]:
		var room := StyleBoxEmpty.new()
		room.content_margin_left = 26
		room.content_margin_right = 40
		room.content_margin_top = 12 if state != "pressed" else 15
		room.content_margin_bottom = 16 if state != "pressed" else 13
		button.add_theme_stylebox_override(state, room)
	var plank: Control = load("res://scenes/title/plank.gd").new()
	plank._button = button
	plank._main_one = main_one
	plank._tilt = [0.0, -0.010, 0.012, -0.006, 0.009][index % 5]
	plank.show_behind_parent = true
	Ui.full(plank)
	button.add_child(plank)
	for change: Signal in [button.mouse_entered, button.mouse_exited, button.button_down, button.button_up, button.focus_entered, button.focus_exited]:
		change.connect(plank.queue_redraw)


func _draw() -> void:
	var down := _button.is_pressed()
	var over := _button.is_hovered()
	var face: Color = Ui.POSTBOX if _main_one else Ui.STAMP_PAPER
	if over:
		face = Ui.POSTBOX_PRESS if _main_one else Ui.PAPER_SHADE
	var edge: Color = Ui.POSTBOX_DEEP if _main_one else Ui.WOOD_DEEP
	draw_set_transform(size * 0.5 + Vector2(0, 3.0 if down else 0.0), _tilt, Vector2.ONE)
	var half := size * 0.5 - Vector2(0, 2)
	draw_colored_polygon(_shape(half, Vector2(3, 9)), Color(Ui.NIGHT, 0.22))
	if not down:
		draw_colored_polygon(_shape(half, Vector2(0, 5)), edge)
	draw_colored_polygon(_shape(half, Vector2.ZERO), face)
	var rim := _shape(half, Vector2.ZERO)
	rim.append(rim[0])
	draw_polyline(rim, edge, 2.0, true)
	# 칠 아래로 비치는 나뭇결과 못
	for line: int in range(2):
		var y := half.y * (-0.45 + 0.9 * line)
		draw_line(Vector2(-half.x + 14.0, y), Vector2(half.x - 44.0, y + 2.0), Color(edge, 0.20), 2.0, true)
	for y: float in [-0.42, 0.42]:
		draw_circle(Vector2(-half.x + 58.0, half.y * y), 3.2, Color(Ui.INK, 0.55), true, -1.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _shape(half: Vector2, by: Vector2) -> PackedVector2Array:
	return PackedVector2Array([by + Vector2(-half.x, -half.y + 2.0), by + Vector2(half.x - 26.0, -half.y), by + Vector2(half.x, 0), by + Vector2(half.x - 26.0, half.y), by + Vector2(-half.x + 2.0, half.y - 1.0)])
