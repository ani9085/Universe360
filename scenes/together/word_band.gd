extends Control
## 돌려 맞추는 고무 도장의 띠 하나. 날짜 도장처럼 띠를 위아래로 굴려 낱말을 고른다.
## 위아래 낱말을 누르거나, 끌거나, 휠을 굴리거나, 위아래 글쇠로 돌린다.

signal turned(index: int)

const Ui := preload("res://src/ui/ui_kit.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Touch := preload("res://src/ui/touch.gd")
const ROW := 58.0
const RIM := 16.0                       ## 띠를 감은 바퀴의 톱니가 보이는 폭
const RUBBER := Color("#dfe9ef")

var index := 0
var _count := 1
var _word: Callable                     ## (번호) → 띠에 새긴 낱말
var _slip := 0.0                        ## 아직 덜 돌아간 만큼(칸)
var _drag := 0.0
var _held := false
var _dragged := false
var _tween: Tween


func setup(count: int, start: int, wide: float, word: Callable) -> Control:
	_count = count
	index = start
	_word = word
	custom_minimum_size = Vector2(wide, ROW * 3.0)
	clip_contents = true
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	return self


## 이 번호가 가운데에 오도록 굴린다.
func roll_to(next: int, steps: int = 1) -> void:
	index = posmod(next, _count)
	_slip += float(steps)
	if _tween != null:
		_tween.kill()
	if Ui.Settings.value("calm") or not is_inside_tree():
		_slip = 0.0
		queue_redraw()
		return
	_tween = create_tween()
	_tween.tween_method(func(left: float) -> void:
		_slip = left
		queue_redraw()
	, _slip, 0.0, 0.16 if absf(_slip) < 3.0 else 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)


func turn(step: int) -> void:
	roll_to(index + step, step)
	Sfx.play("tick", 0.6)
	turned.emit(index)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			turn(-1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			turn(1)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_held = true
				_dragged = false
				_drag = 0.0
			elif _held:
				_held = false
				if not _dragged and absf(event.position.y - size.y * 0.5) > ROW * 0.5:
					turn(-1 if event.position.y < size.y * 0.5 else 1)
		else:
			return
		accept_event()
	elif event is InputEventMouseMotion and _held:
		_drag += event.relative.y
		while absf(_drag) >= ROW * 0.6:
			_dragged = true
			turn(-1 if _drag > 0.0 else 1)
			_drag -= signf(_drag) * ROW * 0.6
		accept_event()
	elif event.is_action_pressed("ui_up", true):
		turn(-1)
		accept_event()
	elif event.is_action_pressed("ui_down", true):
		turn(1)
		accept_event()


func _draw() -> void:
	var belt := Rect2(RIM, 0, size.x - RIM * 2.0, size.y)
	draw_rect(Rect2(0, 0, size.x, size.y), Ui.WOOD_DEEP)
	draw_rect(belt, RUBBER)
	# 바퀴의 톱니
	var shift := fposmod(_slip * ROW, ROW * 0.25)
	for tooth: int in range(-1, 14):
		var y := tooth * ROW * 0.25 + shift
		for x: float in [2.0, size.x - RIM + 2.0]:
			draw_rect(Rect2(x, y, RIM - 4.0, ROW * 0.13), Ui.WOOD)
	var font := Ui.font("title")
	var middle := size.y * 0.5
	for step: int in range(-3, 4):
		var y := middle + (step + _slip) * ROW
		if y < -ROW or y > size.y + ROW:
			continue
		var words: String = _word.call(posmod(index + step, _count))
		var near := clampf(1.0 - absf(y - middle) / (ROW * 1.35), 0.0, 1.0)
		var high := Ui.fitted(words, "title", 30, belt.size.x - 24.0)
		var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, high).x
		draw_string(font, Vector2((size.x - wide) * 0.5, y + (font.get_ascent(high) - font.get_descent(high)) * 0.5), words, HORIZONTAL_ALIGNMENT_LEFT, -1, high, Color(Ui.INK, lerpf(0.45, 1.0, smoothstep(0.4, 1.0, near))))
	# 바퀴를 감아 도는 띠라 위아래 끝이 뒤로 말려 어둡다
	for strip: int in range(8):
		var dim := Color(Ui.INK, 0.2 * pow(1.0 - strip / 8.0, 2.0))
		draw_rect(Rect2(0, strip * 5.0, size.x, 5.0), dim)
		draw_rect(Rect2(0, size.y - (strip + 1) * 5.0, size.x, 5.0), dim)
	# 가운데 칸: 종이에 찍히는 줄
	draw_rect(Rect2(RIM - 4.0, middle - ROW * 0.5, belt.size.x + 8.0, ROW), Ui.AIRBLUE if has_focus() else Ui.INK, false, 4.0 if has_focus() else 2.5)
