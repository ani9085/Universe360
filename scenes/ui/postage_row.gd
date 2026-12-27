extends Control
## 우표값이 모자랄 때 할 일 봉투에 붙는 그림 줄: 놀이 한 판 + 다른 일 하나. 한 일에는 소인 고리가 찍히고, 아직 안 한 일은 점선 고리로 남는다.
## 그 일은 편지를 맡긴 마을에서 해야 한다. 다른 곳에 있으면 줄 앞에 그 마을의 이름이 붙는다.

const Ui := preload("res://src/ui/ui_kit.gd")
const Icons := preload("res://src/ui/icons.gd")
const Stamps := preload("res://scenes/ui/stamps_sheet.gd")

const RING := 21.0
const STEP := 50.0
const PLUS := 30.0
const LEAD := 120.0              ## 마을 이름은 이 폭 안에 적는다. 길면 글자를 줄인다

var _played := false
var _ways: Array = []
var _where := ""
var _lead := 0.0                 ## 마을 이름이 차지하는 폭


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


## played: 놀이 한 판을 했는지. ways: 우표 도움(postage.gd)의 다른 일 [[일, 했는지], …]. where: 다른 곳에 있을 때 그 일을 할 마을의 이름
func show_ways(played: bool, ways: Array, where: String = "") -> void:
	visible = not ways.is_empty()
	if played == _played and ways == _ways and where == _where:
		return
	_played = played
	_ways = ways
	_where = where
	_lead = 0.0 if where.is_empty() else minf(Ui.font("bold").get_string_size(where, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL).x, LEAD) + 14.0
	custom_minimum_size = Vector2(_lead + RING * 2.0 + PLUS + STEP * ways.size(), RING * 2.0 + 6.0)
	queue_redraw()


func _draw() -> void:
	var middle := RING + 4.0
	if not _where.is_empty():
		var high := Ui.fitted(_where, "bold", Ui.SMALL, LEAD)
		draw_string(Ui.font("bold"), Vector2(1.0, middle + high * 0.36), _where, HORIZONTAL_ALIGNMENT_LEFT, -1, high, Ui.AIRBLUE)
	_mark(Vector2(_lead + RING + 1.0, middle), "play", _played)
	var at := _lead + RING * 2.0 + PLUS * 0.5 - 1.0
	draw_line(Vector2(at - 6.0, middle), Vector2(at + 6.0, middle), Ui.INK, 2.5, true)
	draw_line(Vector2(at, middle - 6.0), Vector2(at, middle + 6.0), Ui.INK, 2.5, true)
	for index: int in range(_ways.size()):
		_mark(Vector2(_lead + RING * 2.0 + PLUS + RING + STEP * index, middle), _ways[index][0], _ways[index][1])


func _mark(at: Vector2, kind: String, done: bool) -> void:
	var ink: Color = Ui.AIRBLUE if done else Ui.INK_SOFT
	if done:
		draw_circle(at, RING, Ui.STAMP_PAPER)
		draw_arc(at, RING - 1.0, 0.0, TAU, 40, ink, 2.5, true)
	else:
		for step: int in range(12):
			draw_arc(at, RING - 1.0, TAU * step / 12.0, TAU * (step + 0.55) / 12.0, 5, Ui.PAPER_EDGE, 2.0, true)
	draw_texture_rect(Icons.texture(Stamps.KINDS[kind][1], 44, ink), Rect2(at - Vector2(13, 13), Vector2(26, 26)), false)
