extends Control
## 깃발 돌림판. 도착한 행성에 깃발이 몇 개 걸리는지 정한다. 거는 것도 꽝도 없이 하나, 둘, 셋 가운데 하나가 나온다.
## 멈출 칸은 규칙(duel.gd)이 정해 두었으므로 여러 컴퓨터에서 같은 칸에 멈춘다.

signal stopped

const Ui := preload("res://src/ui/ui_kit.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Strip := preload("res://scenes/together/duel_strip.gd")
const INKS := {1: Color("#f7eedb"), 2: Color("#8fc3d6"), 3: Color("#efb93f")}
const PEGS := 16

var angle := 0.0
var spinning := false
var done := false

var _slots: Array = []
var _stop := 0
var _way := 1.0
var _peg := 0
var _flick := 0.0


func setup_flags(slots: Array, stop: int, side: float, backward: bool) -> void:
	_slots = slots
	_stop = stop
	_way = 1.0 if backward else -1.0
	custom_minimum_size = Vector2(side, side)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		spin()


func spin() -> void:
	if spinning or done:
		return
	spinning = true
	var sector := TAU / _slots.size()
	var end := angle + _way * (fposmod((-sector * (_stop + randf_range(-0.3, 0.3)) - angle) * _way, TAU) + TAU * 3.0)
	if Ui.Settings.value("calm"):
		_turn(end)
		_settle()
		return
	var tween := create_tween()
	tween.tween_method(_turn, angle, end, 3.2).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tween.tween_interval(0.2)
	tween.tween_callback(_settle)


func _settle() -> void:
	spinning = false
	done = true
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	Sfx.play("star")
	queue_redraw()
	stopped.emit()


func _turn(to: float) -> void:
	angle = to
	var peg := floori(angle / TAU * PEGS)
	if peg != _peg:
		_peg = peg
		_flick = 1.0
		Sfx.play("tick", 0.5, 1.1)
	queue_redraw()


func _process(delta: float) -> void:
	if _flick > 0.01:
		_flick = lerpf(_flick, 0.0, 1.0 - exp(-delta * 16.0))
		queue_redraw()


func _draw() -> void:
	var side := custom_minimum_size.x
	var middle := Vector2(side, side) * 0.5 + Vector2(0, 10)
	var rim := side * 0.5 - 18.0
	var wide := rim - 22.0
	var sector := TAU / maxi(_slots.size(), 1)
	draw_circle(middle + Vector2(0, 5), rim, Color(Ui.NIGHT, 0.2), true, -1.0, true)
	draw_circle(middle, rim, Color("#8a5a36"), true, -1.0, true)
	draw_circle(middle, wide + 5.0, Color("#6b4327"), true, -1.0, true)
	for index: int in range(_slots.size()):
		var count: int = _slots[index]
		draw_set_transform(middle, angle + sector * index, Vector2.ONE)
		var slice := PackedVector2Array([Vector2.ZERO])
		for part: int in range(17):
			slice.append(Vector2.from_angle(-PI * 0.5 + sector * (part / 16.0 - 0.5)) * wide)
		draw_colored_polygon(slice, INKS[count])
		draw_line(Vector2.ZERO, Vector2.from_angle(-PI * 0.5 - sector * 0.5) * wide, Ui.STAMP_PAPER, 3.0, true)
		for flag: int in range(count):
			var gap := 30.0
			Strip.draw_flag(self, Vector2((flag - (count - 1) * 0.5) * gap - 9.0, -wide + (64.0 if count < 3 else 62.0)), 42.0, Ui.POSTBOX)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if done:
		var up := angle + sector * _stop - PI * 0.5
		var rest := PackedVector2Array([middle])
		for part: int in range(57):
			rest.append(middle + Vector2.from_angle(up + sector * 0.5 + (TAU - sector) * part / 56.0) * wide)
		draw_colored_polygon(rest, Color(Ui.NIGHT, 0.4))
	for index: int in range(PEGS):
		var peg := middle + Vector2.from_angle(angle - PI * 0.5 + TAU * (index + 0.5) / PEGS) * (rim - 9.0)
		draw_circle(peg, 6.0, Color("#6b4327"), true, -1.0, true)
		draw_circle(peg - Vector2(0, 1), 4.6, Color("#e9c35c"), true, -1.0, true)
	draw_circle(middle, 36.0, Color("#8a5a36"), true, -1.0, true)
	draw_circle(middle, 28.0, Color("#e9c35c"), true, -1.0, true)
	draw_set_transform(Vector2(middle.x, middle.y - rim - 4.0), _flick * 0.26 * _way, Vector2.ONE)
	draw_colored_polygon(PackedVector2Array([Vector2(-14, -6), Vector2(14, -6), Vector2(0, 38)]), Ui.INK)
	draw_circle(Vector2(0, -4), 14.0, Ui.INK, true, -1.0, true)
	draw_circle(Vector2(0, -4), 5.0, Ui.STAMP_PAPER, true, -1.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
