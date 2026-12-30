extends PanelContainer
## 깃발 대결의 점수판. 오른쪽 위, 편지 이름표가 있던 자리에 붙는다. 깃발까지 가는 길 위에 저마다의 말이 놓인다.

const Say := preload("res://src/core/say.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Touch := preload("res://src/ui/touch.gd")
const Settings := preload("res://src/ui/settings.gd")
const Duel := preload("res://src/content/duel.gd")
const Crew := preload("res://scenes/surface/crew.gd")
const WIDE := 400.0
const ROW := 46.0

var _run: Node
var _head: Label
var _time: Label
var _road: Control
var _shown: Dictionary = {}


func setup_strip(run: Node) -> void:
	_run = run
	add_theme_stylebox_override("panel", Ui.paper_style("paper", 26, 16))
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	offset_top = 32
	if Touch.on:
		add_to_group(Touch.FITS)
	refit()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var stack := Ui.column(8)
	add_child(stack)
	var line := Ui.row(12)
	_head = Ui.text("", Ui.BODY, Ui.INK, true)
	line.add_child(_head)
	line.add_child(Ui.spring())
	line.add_child(Ui.icon("clock", 22))
	_time = Ui.text("", Ui.BODY, Ui.INK, true)
	line.add_child(_time)
	stack.add_child(line)
	_road = Control.new()
	_road.custom_minimum_size = Vector2(WIDE, ROW * run.rules.seats.size())
	_road.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_road.draw.connect(_draw_road)
	stack.add_child(_road)
	_process(0.0)


func refit() -> void:
	var edge := -36.0 - Touch.side
	offset_left = edge - size.x
	offset_right = edge


func _process(delta: float) -> void:
	visible = _run.phase == "run"
	if not visible:
		return
	var gain: int = _run.rules.gain(_run.me)
	_head.text = Say.t("먼저 %d점을 모아 깃발 꽂기") % Duel.GOAL if gain == 1 else Say.t("먼저 %d점을 모으면 깃발 %d개") % [Duel.GOAL, gain]
	var left := ceili(_run.left)
	_time.text = "%d:%02d" % [left / 60, left % 60]
	_time.add_theme_color_override("font_color", Ui.POSTBOX if left <= 30 else Ui.INK)
	_road.custom_minimum_size.y = ROW * _run.rules.seats.size()
	for seat: int in _run.rules.seats:
		_shown[seat] = lerpf(float(_shown.get(seat, 0.0)), float(_run.rules.points[seat]), 1.0 if Settings.value("calm") else 1.0 - exp(-delta * 5.0))
	_road.queue_redraw()


func _draw_road() -> void:
	var font := Ui.font("bold")
	var from := 118.0
	var till := WIDE - 46.0
	for row: int in range(_run.rules.seats.size()):
		var seat: int = _run.rules.seats[row]
		var ink: Color = Crew.INKS[seat]
		var y := ROW * (row + 0.5)
		var name_: String = _run.hero_name(seat)
		var high := Ui.fitted(name_, "bold", Ui.BODY, 108.0)
		_road.draw_string(font, Vector2(0, y + 7.0), name_, HORIZONTAL_ALIGNMENT_LEFT, -1, high, ink)
		var at := from + (till - from) * clampf(float(_shown.get(seat, 0.0)) / Duel.GOAL, 0.0, 1.0)
		_road.draw_line(Vector2(from, y), Vector2(till, y), Ui.PAPER_EDGE, 6.0, true)
		_road.draw_line(Vector2(from, y), Vector2(at, y), ink, 6.0, true)
		draw_flag(_road, Vector2(till + 8.0, y + 14.0), 30.0, Ui.STAR if _run.rules.points[seat] >= Duel.GOAL else Ui.PAPER_EDGE)
		_road.draw_circle(Vector2(at, y), 16.0, ink, true, -1.0, true)
		var words := str(_run.rules.points[seat])
		var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		_road.draw_string(font, Vector2(at - wide * 0.5, y + 6.0), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Ui.PAPER)


## 바람에 살짝 휜 깃발. foot: 깃대의 아래 끝
static func draw_flag(c: Control, foot: Vector2, tall: float, color: Color) -> void:
	c.draw_line(foot, foot - Vector2(0, tall), Ui.INK, 3.0, true)
	var top := foot - Vector2(0, tall)
	var wide := tall * 0.78
	var high := tall * 0.52
	var cloth := PackedVector2Array()
	for step: int in range(9):
		var part := step / 8.0
		cloth.append(top + Vector2(part * wide, sin(part * TAU * 0.8) * high * 0.16))
	for step: int in range(9):
		var part := 1.0 - step / 8.0
		cloth.append(top + Vector2(part * wide, high + sin(part * TAU * 0.8) * high * 0.16))
	c.draw_colored_polygon(cloth, color)
