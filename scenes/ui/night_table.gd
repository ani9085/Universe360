extends Control
## 오늘 밤 시간표. 줄마다 이웃 하나, 가로로는 어두워질 때부터 밝아질 때까지. 푸른 띠가 그 이웃이 하늘에 떠 있는 동안이다.
## 줄을 누르면 그 이웃을 고르고, 띠 위를 끌면 보는 시각이 바뀐다.

signal chosen(id: String)
signal moved(unix: float)

const Say := preload("res://src/core/say.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Cities := preload("res://src/content/cities.gd")

const LABEL := 200.0
const HEAD := 56.0
const FOOT := 24.0

var _rows: Array = []                  ## [{id, name, shows, been}]
var _night: Dictionary = {}
var _city: Dictionary = {}
var _at := 0.0
var _pick := ""
var _now := 0.0
var _held := false
var _moving := false
var _from := 0.0
var _row := 44.0


func setup(wide: float, lines: int, high: float) -> Control:
	_row = high
	custom_minimum_size = Vector2(wide, HEAD + _row * lines + FOOT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	return self


func show_rows(rows: Array, night: Dictionary, city: Dictionary, now: float) -> void:
	_rows = rows
	_night = night
	_city = city
	_now = now
	queue_redraw()


func mark(id: String, unix: float) -> void:
	_pick = id
	_at = unix
	queue_redraw()


func _x(unix: float) -> float:
	return LABEL + (size.x - LABEL - 8.0) * clampf((unix - _night["from"]) / (_night["to"] - _night["from"]), 0.0, 1.0)


func _time(x: float) -> float:
	return lerpf(_night["from"], _night["to"], clampf((x - LABEL) / (size.x - LABEL - 8.0), 0.0, 1.0))


func _draw() -> void:
	if _rows.is_empty() or _night["to"] <= _night["from"]:
		return
	var high := HEAD + _row * _rows.size()
	var text: Font = Ui.font("text")
	var bold: Font = Ui.font("bold")
	draw_rect(Rect2(LABEL, HEAD, size.x - LABEL - 8.0, high - HEAD), Ui.PAPER_SHADE)
	# 정각마다 줄. 세 시간마다 수를 적는다
	var shift := Cities.minutes(_city, _night["from"]) * 60
	var hour := ceili((_night["from"] + shift) / 3600.0)
	while hour * 3600.0 - shift < _night["to"]:
		var x := _x(hour * 3600.0 - shift)
		var big := hour % 3 == 0
		draw_line(Vector2(x, HEAD - (8.0 if big else 0.0)), Vector2(x, high), Color(Ui.PAPER_EDGE, 1.0 if big else 0.45), 1.5)
		if big:
			var words := "%d:00" % posmod(hour, 24)
			draw_string(text, Vector2(x - text.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x * 0.5, HEAD - 12.0), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Ui.INK_SOFT)
		hour += 1
	for index: int in range(_rows.size()):
		var row: Dictionary = _rows[index]
		var top := HEAD + _row * index
		var here: bool = row["id"] == _pick
		if here:
			draw_rect(Rect2(0, top + 1, LABEL, _row - 2), Ui.STAMP_PAPER)
			draw_rect(Rect2(0, top + 1, size.x - 8.0, _row - 2), Ui.AIRBLUE, false, 2.0)
		var font := bold if here else text
		if row["been"]:
			postmark(self, Vector2(17, top + _row * 0.5), 9.0)
		var lines := _lines(row["name"])
		var fit := Ui.BODY
		for line: String in lines:
			fit = mini(fit, Ui.fitted(line, "bold", Ui.BODY if lines.size() == 1 else 17, LABEL - 42.0))
		for number: int in range(lines.size()):
			var middle := top + _row * 0.5 + (number - (lines.size() - 1) * 0.5) * fit * 1.1
			draw_string(font, Vector2(34, middle + fit * 0.36), lines[number], HORIZONTAL_ALIGNMENT_LEFT, LABEL - 36.0, fit, Ui.INK)
		for show_: Dictionary in row["shows"]:
			var bar := Rect2(_x(show_["from"]), top + _row * 0.27, _x(show_["to"]) - _x(show_["from"]), _row * 0.46)
			var style := Ui.box(Ui.AIRBLUE if here else Color(Ui.AIRBLUE, 0.55), 0, 0, 4)
			draw_style_box(style, bar)
			if here:                       # 가장 높이 뜨는 때
				_star(Vector2(_x(show_["best"]), bar.get_center().y), _row * 0.2)
	if _now > _night["from"] and _now < _night["to"] and absf(_now - _at) > 400.0:
		var x := _x(_now)
		draw_dashed_line(Vector2(x, HEAD), Vector2(x, high), Ui.INK_SOFT, 1.5, 5.0)
		var words := Say.t("지금")
		var wide := text.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		draw_string(text, Vector2(clampf(x - wide * 0.5, LABEL, size.x - wide - 8.0), high + 19.0), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Ui.INK_SOFT)
	_paint_hand(high, bold)
	if has_focus(true) and not _held:
		draw_rect(Rect2(-4, HEAD - 4, size.x, high - HEAD + 8), Ui.AIRBLUE_DEEP, false, 2.0)


## 한 줄로 적으면 너무 작아지는 이름은 가운데와 가까운 빈칸에서 두 줄로 나눈다
static func _lines(name: String) -> PackedStringArray:
	if " " not in name or Ui.fitted(name, "bold", Ui.BODY, LABEL - 42.0) >= 17:
		return PackedStringArray([name])
	var cut := -1
	for index: int in range(name.length()):
		if name[index] == " " and (cut < 0 or absi(index * 2 - name.length()) < absi(cut * 2 - name.length())):
			cut = index
	return PackedStringArray([name.left(cut), name.substr(cut + 1)])


## 다녀온 곳에 찍는 작은 소인
static func postmark(to: CanvasItem, at: Vector2, radius: float) -> void:
	to.draw_arc(at, radius, 0.0, TAU, 28, Ui.AIRBLUE, 2.0, true)
	to.draw_circle(at, radius * 0.38, Ui.AIRBLUE, true, -1.0, true)


func _star(at: Vector2, radius: float) -> void:
	var points := PackedVector2Array()
	for index: int in range(10):
		points.append(at + Vector2.from_angle(-PI * 0.5 + index * PI / 5.0) * radius * (1.0 if index % 2 == 0 else 0.45))
	draw_colored_polygon(points, Ui.STAR)


## 보는 시각을 가리키는 바늘과 꼬리표
func _paint_hand(high: float, font: Font) -> void:
	var x := _x(_at)
	var words := Cities.clock(_city, _at)
	var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 20.0
	var tag := Rect2(clampf(x - wide * 0.5, LABEL - 20.0, size.x - wide), 0.0, wide, 28.0)
	draw_line(Vector2(x, 26.0), Vector2(x, high + 2.0), Ui.INK, 2.5)
	draw_style_box(Ui.box(Ui.INK, 0, 0, 4), tag)
	draw_string(font, tag.position + Vector2(10, 20.5), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Ui.STAMP_PAPER)


func _gui_input(event: InputEvent) -> void:
	if _rows.is_empty() or _night["to"] <= _night["from"]:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_held = event.pressed and event.position.x > LABEL - 14.0
		_moving = false
		_from = event.position.x
		if event.pressed:
			grab_focus(true)
			var row := int((event.position.y - HEAD) / _row)
			if event.position.y > HEAD and row < _rows.size() and (_rows[row]["id"] != _pick or not _held):
				chosen.emit(_rows[row]["id"])
			elif _held:
				moved.emit(_time(event.position.x))
	elif event is InputEventMouseMotion and _held:
		_moving = _moving or absf(event.position.x - _from) > 8.0            # 줄을 고르다 손이 조금 흔들린 것은 끈 것으로 치지 않는다
		if _moving:
			moved.emit(_time(event.position.x))
	elif Ui.nudged(event, "ui_left"):
		moved.emit(maxf(_at - 600.0, _night["from"]))
	elif Ui.nudged(event, "ui_right"):
		moved.emit(minf(_at + 600.0, _night["to"]))
	elif Ui.nudged(event, "ui_up") and _place() > 0:
		chosen.emit(_rows[_place() - 1]["id"])
	elif Ui.nudged(event, "ui_down") and _place() < _rows.size() - 1:
		chosen.emit(_rows[_place() + 1]["id"])
	else:
		return
	accept_event()


func _place() -> int:
	for index: int in range(_rows.size()):
		if _rows[index]["id"] == _pick:
			return index
	return 0
