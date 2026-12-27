extends PanelContainer
## 넓이 자. 위로 갈수록 넓게 본다. 지금 넓이를 파란 세모가 가리키고, 줄을 누르면 그 넓이로 간다.
## 오른쪽 숫자는 화면 가운데에서 끝까지의 거리이다.

signal chosen(stop: int)

const Say := preload("res://src/core/say.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Touch := preload("res://src/ui/touch.gd")
const ROW := 42.0
const WIDE := 320.0               ## 이름과 거리가 겹칠 만큼 길면 더 넓어진다(_widen)
const LINE_AT := 20.0

var _lane: Control
var _about: Label
var _rows: Array = []
var _sizes: Array = []
var _level := 1.0
var _stop := -1


func refit() -> void:
	position = Vector2(36 + Touch.side, 32)
	Ui.enlarge(self, Vector2.ZERO, minf(Touch.grow, 1.18))


func setup(count: int) -> Control:
	add_theme_stylebox_override("panel", Ui.paper_style("paper", 22, 16))
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_to_group(Touch.FITS)
	refit()
	var column := Ui.column(6)
	add_child(column)
	var head := Ui.row(8)
	head.add_child(Ui.text(Say.t("넓게 보기"), Ui.SMALL, Ui.INK, true))
	head.add_child(Ui.spring())
	head.add_child(Ui.text(Say.t("가운데에서 끝까지"), Ui.SMALL, Ui.INK_SOFT))
	column.add_child(head)
	_lane = Control.new()
	_lane.custom_minimum_size = Vector2(WIDE, ROW * count)
	_lane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lane.draw.connect(_paint)
	column.add_child(_lane)
	for stop: int in range(count):
		var row := Button.new()
		row.position = Vector2(LINE_AT + 14.0, ROW * (count - 1 - stop) + 2.0)
		row.size = Vector2(WIDE - LINE_AT - 14.0, ROW - 4.0)
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.focus_mode = Control.FOCUS_NONE
		row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		row.clip_text = true
		for state: String in ["normal", "hover", "pressed"]:
			row.add_theme_stylebox_override(state, Ui.box({"normal": Ui.CLEAR, "hover": Ui.PAPER_SHADE, "pressed": Ui.PAPER_EDGE}[state], 8, 2))
			row.add_theme_color_override({"normal": "font_color", "hover": "font_hover_color", "pressed": "font_pressed_color"}[state], Ui.INK)
		row.add_theme_font_size_override("font_size", Ui.BODY)
		row.pressed.connect(func() -> void:
			Ui.Sfx.play("click")
			chosen.emit(stop)
		)
		var far := Ui.text("", Ui.SMALL, Ui.INK_SOFT)
		far.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		far.offset_right = -8
		far.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		far.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(far)
		_lane.add_child(row)
		_rows.append(row)
		_sizes.append(far)
	column.add_child(Ui.gap(2))
	_about = Ui.para("", WIDE, Ui.SMALL, Ui.INK)
	column.add_child(_about)
	return self


func name_row(stop: int, words: String, far: String) -> void:
	words = Say.tight(words)
	if _rows[stop].text != words:
		_rows[stop].text = words
		_widen(stop, words, far)
	if _sizes[stop].text != far:
		_sizes[stop].text = far


func _widen(stop: int, words: String, far: String) -> void:
	var need: float = LINE_AT + 14.0 + 8.0 + Ui.font("bold").get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.BODY).x \
			+ (18.0 + Ui.font().get_string_size(far, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL).x + 8.0 if not far.is_empty() else 8.0)
	if need <= _lane.custom_minimum_size.x:
		return
	_lane.custom_minimum_size.x = need
	_about.custom_minimum_size.x = need
	for row: Button in _rows:
		row.size.x = need - LINE_AT - 14.0


## level: 자 위의 자리(0 맨 아래). stop: 굵게 쓸 줄. about: 그 넓이에서 보이는 것.
func show_level(level: float, stop: int, about: String) -> void:
	if absf(level - _level) > 0.002:
		_level = level
		_lane.queue_redraw()
	if stop != _stop:
		for index: int in range(_rows.size()):
			(_rows[index] as Button).add_theme_font_override("font", Ui.font("bold" if index == stop else "text"))
		_stop = stop
	var kept := Ui.keep(about)
	if _about.text != kept:
		_about.text = kept
		reset_size.call_deferred()


func _paint() -> void:
	var count := _rows.size()
	var bottom := ROW * (count - 0.5)
	# 나무 자. 눈금은 새겨 넣고, 지금 넓이에는 놋쇠 추가 걸려 있다
	var board := Ui.raised(Ui.WOOD, Ui.WOOD_DEEP, 0, 0)
	_lane.draw_style_box(board, Rect2(LINE_AT - 13.0, 4.0, 25.0, ROW * count - 8.0))
	for line: int in range(2):
		_lane.draw_line(Vector2(LINE_AT - 8.0 + line * 5.0, 12.0), Vector2(LINE_AT - 7.0 + line * 5.0, ROW * count - 14.0), Color(Ui.WOOD_DEEP, 0.25), 1.5, true)
	for tick: int in range((count - 1) * 5 + 1):
		var y := bottom - ROW * tick / 5.0
		_lane.draw_line(Vector2(LINE_AT + 12.0 - (14.0 if tick % 5 == 0 else 7.0), y), Vector2(LINE_AT + 11.0, y), Ui.INK, 2.5 if tick % 5 == 0 else 1.5)
	var at := bottom - ROW * clampf(_level, -0.3, count - 0.7)
	for ring: Array in [[13.0, Ui.INK], [11.0, Ui.STAR], [4.5, Ui.INK]]:
		_lane.draw_circle(Vector2(LINE_AT, at), ring[0], ring[1], true, -1.0, true)
	_lane.draw_line(Vector2(LINE_AT - 13.0, at), Vector2(LINE_AT + 13.0, at), Ui.INK, 2.0, true)
	_lane.draw_circle(Vector2(LINE_AT - 4.0, at - 5.5), 2.2, Color("#fff0c2"), true, -1.0, true)
