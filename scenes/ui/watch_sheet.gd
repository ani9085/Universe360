extends "res://scenes/ui/sheet.gd"
## 가만히 보기의 쪽지. 처음 몇 초만 보이고 걷힌다. 화면을 누르거나 마우스나 글쇠를 건드리면 다시 나온다.
## Esc(휴대폰은 뒤로)는 걷혀 있을 때에도 바로 돌아간다.

signal wants_next

const WIDE := 900.0
const FIRST := 5.0                 ## 처음에 보이는 시간(초)
const AGAIN := 3.5
const FADE := 0.5

var stops_walk := true
var quiet_toasts := true
var shown := true
var _left := FIRST
var _next: Button
var _fade: Tween


func setup_watch() -> void:
	setup("", WIDE, {"side": "bottom", "shade": false, "head": false})
	var line := Ui.row(24)
	body.add_child(line)
	var told := Ui.para(Say.t("가만히 구경해요. 화면을 누르면 이 쪽지가 다시 나와요."), 0.0)
	told.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	told.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(told)
	_next = Ui.button(Say.t("다음 장면"), func() -> void:
		_left = AGAIN
		wants_next.emit()
	)
	_next.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(_next)
	var back := Ui.action(Say.t("돌아가기"), close)
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(back)
	Ui.focus(_next)


func _process(delta: float) -> void:
	if not shown:
		return
	_left -= delta
	if _left <= 0.0:
		tuck()


## 쪽지를 걷는다
func tuck() -> void:
	shown = false
	if _fade != null:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(panel, "modulate:a", 0.0, FADE)
	_fade.tween_callback(func() -> void: panel.visible = false)
	if not Touch.on:
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


func wake() -> void:
	_left = AGAIN
	if shown:
		return
	shown = true
	if _fade != null:
		_fade.kill()
	panel.visible = true
	_fade = create_tween()
	_fade.tween_property(panel, "modulate:a", 1.0, 0.15)
	Ui.focus(_next)
	_show_cursor()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		return
	var pressed: bool = (event is InputEventMouseButton or event is InputEventKey or event is InputEventJoypadButton) and event.is_pressed()
	var moved: bool = (event is InputEventMouseMotion and event.relative.length() > 2.0) or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5)
	if not (pressed or moved):
		return
	var slept := not shown
	wake()
	if slept and pressed:
		get_viewport().set_input_as_handled()      # 쪽지를 부른 누름이 그 밑의 단추까지 누르지 않게


func _exit_tree() -> void:
	_show_cursor()


func _show_cursor() -> void:
	if Input.mouse_mode == Input.MOUSE_MODE_HIDDEN:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
