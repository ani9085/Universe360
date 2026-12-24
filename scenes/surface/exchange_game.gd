extends Control
## 문화교류 미니게임. 행성마다 다른 놀이를 원주민과 함께 한다(자체 제작).
##  - rhythm: 막대 위를 오가는 표시가 빛나는 칸에 들어왔을 때 누른다(8번). 달의 떡방아 박자, 수성의 수정 반짝.
##  - memory: 네 개의 불이 켜지는 순서를 기억했다가 그대로 누른다(3판). 화성의 춤, 금성의 등불.
## 끝나면 finished(별 0~3)를 내보낸다. 게임 규칙(연료·탱크)은 여기서 다루지 않는다.

signal finished(stars: int)

const Ui := preload("res://src/ui/ui_kit.gd")
const Sfx := preload("res://src/ui/sfx.gd")

const ROUNDS := 8
const PAD_COLORS: Array = [Color(1.0, 0.45, 0.45), Color(1.0, 0.82, 0.3), Color(0.4, 0.85, 0.6), Color(0.45, 0.65, 1.0)]
const PAD_KEYS: Array = ["u360_forward", "u360_left", "u360_back", "u360_right"]
const PAD_LABELS: Array = ["W ↑", "A ←", "S ↓", "D →"]
const PAD_SOUNDS: Array = ["good", "click", "hop", "build"]

var _mode := "rhythm"
var _speed := 1.0
var _title := ""
var _text := ""
var _native := ""
var _board: Control
var _status: Label
var _action: Button
var _time := 0.0
var _marker := 0.0
var _zone := 0.5
var _round := 0
var _hits := 0
var _sequence: Array = []
var _input_index := 0
var _lit := -1
var _lit_time := 0.0
var _show_index := -1
var _phase := "intro"   # intro, play, show, input, done
var _stars := 0
var _random := RandomNumberGenerator.new()


func setup(config: Dictionary, native_name: String) -> void:
	_mode = str(config.get("mode", "rhythm"))
	_speed = float(config.get("speed", 1.0))
	_title = str(config.get("name", "문화교류"))
	_text = str(config.get("text", ""))
	_native = native_name
	_random.seed = hash(_title)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.01, 0.06, 0.72)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := Ui.panel(Ui.box(Color(0.1, 0.08, 0.2, 0.98), 22, 30, Ui.WARM, -1, 2))
	center.add_child(panel)
	var column := Ui.vbox(14)
	panel.add_child(column)
	var heading := Ui.label("%s와 문화교류 — %s" % [_native, _title], 30, Ui.WARM)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)
	var guide := Ui.label(_text, 20, Ui.TEXT)
	guide.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(guide)
	_board = Control.new()
	_board.custom_minimum_size = Vector2(820, 250)
	_board.mouse_filter = Control.MOUSE_FILTER_STOP
	_board.draw.connect(_draw_board)
	_board.gui_input.connect(_on_board_input)
	column.add_child(_board)
	_status = Ui.label("", 22, Color.WHITE)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_status)
	_action = Ui.primary_button("시작!", func() -> void: _on_action(), 24)
	_action.custom_minimum_size = Vector2(320, 58)
	_action.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(_action)
	_status.text = "잘할수록 별을 많이 받고, 별만큼 연료가 차요." if _mode == "rhythm" \
			else "불이 켜지는 순서를 잘 보세요. 잘할수록 별을 많이 받아요."


func _process(delta: float) -> void:
	_time += delta
	if _phase == "play":
		# 표시가 막대 위를 왕복한다(삼각파).
		var travel := fposmod(_time * 0.55 * _speed * (1.0 + _round * 0.06), 2.0)
		_marker = travel if travel <= 1.0 else 2.0 - travel
	elif _phase == "show":
		_lit_time -= delta
		if _lit_time <= 0.0:
			_show_index += 1
			if _show_index >= _sequence.size():
				_lit = -1
				_phase = "input"
				_input_index = 0
				_status.text = "이제 같은 순서로 눌러요! (W A S D 또는 클릭)"
			else:
				_light(_sequence[_show_index], 0.55 / _speed)
	elif _lit >= 0:
		_lit_time -= delta
		if _lit_time <= 0.0:
			_lit = -1
	_board.queue_redraw()


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not event.is_pressed() or event.is_echo():
		return
	if _phase == "play" and event.is_action("u360_brake"):
		press()
	elif _phase == "input":
		for pad: int in range(PAD_KEYS.size()):
			if event.is_action(PAD_KEYS[pad]):
				choose(pad)
	get_viewport().set_input_as_handled()


## 박자 놀이: 지금 누른다.
func press() -> void:
	if _phase != "play":
		return
	var hit := absf(_marker - _zone) <= _zone_half()
	if hit:
		_hits += 1
		Sfx.play("good")
	else:
		Sfx.play("error")
	_round += 1
	_zone = _random.randf_range(0.15, 0.85)
	_status.text = "%s  %d / %d  (맞춘 횟수 %d)" % ["좋아요!" if hit else "아쉬워요!", _round, ROUNDS, _hits]
	if _round >= ROUNDS:
		_finish(3 if _hits >= 7 else (2 if _hits >= 5 else (1 if _hits >= 3 else 0)))


## 순서 놀이: pad 번 불을 누른다.
func choose(pad: int) -> void:
	if _phase != "input":
		return
	_light(pad, 0.25)
	if pad != _sequence[_input_index]:
		Sfx.play("error")
		_finish(_round)
		return
	_input_index += 1
	if _input_index >= _sequence.size():
		_round += 1
		if _round >= 3:
			_finish(3)
		else:
			_status.text = "잘했어요! 다음은 조금 더 길어요."
			_start_sequence()


func result() -> int:
	return _stars


func _on_action() -> void:
	if _phase == "intro":
		if _mode == "rhythm":
			_phase = "play"
			_action.text = "지금! (Space)"
			_status.text = "표시가 빛나는 칸에 들어오면 눌러요.  0 / %d" % ROUNDS
		else:
			_action.visible = false
			_start_sequence()
	elif _phase == "play":
		press()
	elif _phase == "done":
		finished.emit(_stars)


func _start_sequence() -> void:
	_sequence.clear()
	for _index: int in range(3 + _round):
		_sequence.append(_random.randi_range(0, 3))
	_phase = "show"
	_show_index = -1
	_lit_time = 0.7
	_status.text = "잘 보세요…  (%d판 / 3판)" % (_round + 1)


func _light(pad: int, seconds: float) -> void:
	_lit = pad
	_lit_time = seconds
	Sfx.play(PAD_SOUNDS[pad])


func _finish(stars: int) -> void:
	_stars = clampi(stars, 0, 3)
	_phase = "done"
	_action.visible = true
	_action.text = "별 받기" if _stars > 0 else "닫기"
	_status.text = "%s  %s" % ["★".repeat(_stars) + "☆".repeat(3 - _stars),
			["아쉬워요. 다시 도전해 봐요!", "좋아요! 조금만 더!", "잘했어요!", "최고예요! 친구들이 신났어요!"][_stars]]
	if _stars > 0:
		Sfx.play("mission")


func _zone_half() -> float:
	return 0.085 / sqrt(_speed)


func _on_board_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if _phase == "play":
		press()
	elif _phase == "input":
		var width := _board.size.x / 4.0
		choose(clampi(int(event.position.x / width), 0, 3))


func _draw_board() -> void:
	var area := _board.size
	if _mode == "rhythm":
		var track := Rect2(40, area.y * 0.5 - 26, area.x - 80, 52)
		_board.draw_rect(track, Color(0.16, 0.14, 0.3), true)
		_board.draw_rect(track, Color(0.5, 0.5, 0.75), false, 2.0)
		var half := _zone_half() * track.size.x
		var zone_x := track.position.x + _zone * track.size.x
		var glow := 0.75 + 0.25 * sin(_time * 8.0)
		_board.draw_rect(Rect2(zone_x - half, track.position.y, half * 2.0, track.size.y), Color(1.0, 0.82, 0.3, 0.55 * glow), true)
		var marker_x := track.position.x + _marker * track.size.x
		_board.draw_circle(Vector2(marker_x, area.y * 0.5), 24.0, Color(0.98, 0.98, 1.0))
		_board.draw_circle(Vector2(marker_x - 8, area.y * 0.5 - 4), 4.0, Color(0.1, 0.1, 0.2))
		_board.draw_circle(Vector2(marker_x + 8, area.y * 0.5 - 4), 4.0, Color(0.1, 0.1, 0.2))
		for index: int in range(ROUNDS):
			_board.draw_circle(Vector2(area.x * 0.5 + (index - ROUNDS * 0.5 + 0.5) * 34.0, area.y - 26),
					11.0, Color(1.0, 0.82, 0.3) if index < _hits else Color(0.3, 0.3, 0.45))
	else:
		var width := area.x / 4.0
		for pad: int in range(4):
			var rect := Rect2(pad * width + 16, 20, width - 32, area.y - 60)
			var color: Color = PAD_COLORS[pad]
			var lit := pad == _lit
			_board.draw_style_box(Ui.box(color if lit else color.darkened(0.62), 26, 0, Color.WHITE if lit else color.darkened(0.2), -1, 3), rect)
			_board.draw_string(Ui.font(), rect.position + Vector2(rect.size.x * 0.5 - 30, rect.size.y * 0.5 + 10), PAD_LABELS[pad],
					HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color.WHITE if lit else Color(1, 1, 1, 0.6))
