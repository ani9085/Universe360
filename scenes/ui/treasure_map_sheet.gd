extends "res://scenes/ui/sheet.gd"
## 보물 지도. 착륙장을 한가운데 두고 행성을 납작하게 편 그림이다. 펼칠 때 바라보던 쪽이 지도의 위쪽이 되어서,
## 지도에서 오른쪽에 있는 것은 화면에서도 오른쪽에 있다. 보물 자리는 이 지도에만 X 로 적혀 있다.

signal sets_out                 ## 찾으러 간다. 걷는 이가 보물 쪽을 바라보게 한다

const Treasures := preload("res://src/content/treasures.gd")
const PlanetMap := preload("res://scenes/surface/planet_projection.gd")

const BOARD := 580.0
const SIDE := 300.0
const EDGE := 22.0
const WHOLE := 502.0            ## 착륙장에서 행성 반대편까지(m)

var _facts: Dictionary = {}     ## {spot, hero, turn, homes, landmark, ponds, shore}
var _inks: Array = []
var _reach := 200.0


## facts 는 표면 화면이 준다. 자리는 모두 착륙장을 가운데 둔 평면 좌표(m)이다.
func setup_map(main: Node, place: String, facts: Dictionary) -> void:
	_facts = facts
	var session: RefCounted = main.session
	_inks = Treasures.of(session, place)["inks"]
	setup(Say.t("보물 지도"), BOARD + SIDE + 40.0 + 80.0, {"subtitle": session.worlds.title(place), "whole": true})
	var spot: Vector2 = facts["spot"]
	_reach = clampf(maxf(maxf(spot.length(), (facts["hero"] as Vector2).length()), 110.0) * 1.18, 200.0, WHOLE)
	var line := Ui.row(40)
	body.add_child(line)
	var board := Control.new()
	board.custom_minimum_size = Vector2(BOARD, BOARD)
	board.clip_contents = true
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.draw.connect(func() -> void: _draw_map(board))
	line.add_child(board)
	var side := Ui.column(14)
	side.custom_minimum_size.x = SIDE
	line.add_child(side)
	side.add_child(Ui.para(Say.t("X 표가 있는 곳에 보물이 묻혀 있어요. 착륙장에서 %d미터쯤 떨어져 있어요.") % int(round(spot.length() / 10.0) * 10.0), SIDE))
	side.add_child(Ui.gap(2))
	var marks: Array = [["me", Say.t("지금 서 있는 곳")], ["rocket", Say.t("로켓")], ["house", Say.t("이웃의 집")], ["x", Say.t("보물")]]
	if facts["landmark"] != Vector2.INF:
		marks.insert(3, ["flag", session.worlds.title(place)])
	for mark: Array in marks:
		var entry := Ui.row(12)
		var sign_ := Control.new()
		sign_.custom_minimum_size = Vector2(34, 34)
		sign_.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sign_.draw.connect(func() -> void: _draw_sign(sign_, mark[0], Vector2(17, 17)))
		entry.add_child(sign_)
		var name_ := Ui.para(mark[1], SIDE - 46.0, Ui.BODY)
		name_.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		entry.add_child(name_)
		side.add_child(entry)
	side.add_child(Ui.gap(2))
	side.add_child(Ui.para(Say.t("'찾으러 가기'를 누르면 보물 쪽을 바라보고 출발해요.") + (" " + Say.t("가장자리는 행성 반대편이에요.") if _reach > 360.0 else ""), SIDE, Ui.SMALL, Ui.INK_SOFT))
	side.add_child(Ui.spring())
	var go := Ui.action(Say.t("찾으러 가기"), func() -> void:
		sets_out.emit()
		close()
	)
	go.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	side.add_child(go)
	Ui.focus(go)


func _ink(index: int) -> Color:
	return Color(str(_inks[index]))


func _at(flat: Vector2) -> Vector2:
	return Vector2(BOARD, BOARD) * 0.5 + flat.rotated(float(_facts["turn"])) * (BOARD * 0.5 - EDGE) / _reach


func _draw_map(board: Control) -> void:
	var middle := Vector2(BOARD, BOARD) * 0.5
	var round_ := BOARD * 0.5 - EDGE
	var pale := Color("#f3e6c8").lerp(_ink(1), 0.1)
	board.draw_circle(middle, round_ + 12.0, _ink(0), true, -1.0, true)
	board.draw_circle(middle, round_ + 8.0, Ui.STAMP_PAPER, true, -1.0, true)
	board.draw_circle(middle, round_, pale, true, -1.0, true)
	var unit := round_ / _reach
	var shore: float = float(_facts["shore"])
	var water := Ui.STAMP_PAPER.lerp(Ui.AIRBLUE, 0.34)
	if shore > 0.0 and shore < _reach:
		var wide := (_reach - shore) * unit
		board.draw_arc(middle, round_ - wide * 0.5, 0.0, TAU, 128, water, wide, true)
	for pond: Dictionary in _facts["ponds"]:
		if (pond["flat"] as Vector2).length() + float(pond["radius"]) < _reach:
			board.draw_circle(_at(pond["flat"]), float(pond["radius"]) * unit, water, true, -1.0, true)
	_draw_land(board, unit)
	# 100 m 마다 잔금을 그어 얼마나 먼지 어림하게 한다
	var step := 100.0
	while step < _reach:
		for index: int in range(72):
			board.draw_arc(middle, step * unit, TAU * index / 72.0, TAU * (index + 0.45) / 72.0, 4, Color(_ink(0), 0.42), 1.5, true)
		step += 100.0
	var spot: Vector2 = _at(_facts["spot"])
	_draw_trail(board, _at(_facts["hero"]), spot)
	for home: Vector2 in _facts["homes"]:
		_draw_sign(board, "house", _at(home))
	if _facts["landmark"] != Vector2.INF:
		_draw_sign(board, "flag", _at(_facts["landmark"]))
	_draw_sign(board, "rocket", middle)
	_draw_sign(board, "x", spot)
	_draw_sign(board, "me", _at(_facts["hero"]))


## 강은 빛깔대로 굽이치게, 산은 손으로 그린 봉우리로
func _draw_land(board: Control, unit: float) -> void:
	for stream: Dictionary in _facts["streams"]:
		var inks: Array = _facts["scenery"].get(stream["kind"], ["#2f7596", "#8fcbd6"])
		var tint := Ui.STAMP_PAPER.lerp(Color(str(inks[0])).lerp(Color(str(inks[1])), 0.35), 0.62)
		var line := PackedVector2Array()
		for flat: Vector2 in stream["flats"]:
			if flat.length() < _reach - 4.0:
				line.append(_at(flat))
		if line.size() > 2:
			board.draw_polyline(line, tint, maxf(float(stream["wide"]) * unit * 1.15, 4.0), true)
		var lake: Dictionary = stream["lake"]
		if not lake.is_empty() and (lake["flat"] as Vector2).length() + float(lake["radius"]) < _reach:
			board.draw_circle(_at(lake["flat"]), float(lake["radius"]) * unit * 1.1, tint, true, -1.0, true)
	for hill: Dictionary in _facts["hills"]:
		var flat: Vector2 = hill["flat"]
		if flat.length() + float(hill["radius"]) * 0.7 > _reach:
			continue
		var at := _at(flat)
		var half := maxf(float(hill["radius"]) * unit * 0.82, 11.0)
		var peak := PackedVector2Array([at + Vector2(-half, half * 0.5), at + Vector2(-half * 0.30, -half * 0.62), at + Vector2(0, -half * 0.82), at + Vector2(half * 0.32, -half * 0.56), at + Vector2(half, half * 0.5)])
		board.draw_colored_polygon(peak, Ui.STAMP_PAPER.lerp(Color(str(_facts["scenery"]["hill"][0])), 0.42))
		board.draw_polyline(peak, Color(_ink(0), 0.7), 2.0, true)


## 서 있는 곳에서 X 까지, 손으로 그은 듯 조금 휜 점선
func _draw_trail(board: Control, from: Vector2, to: Vector2) -> void:
	var gap := from.distance_to(to)
	if gap < 60.0:
		return
	var bend := (to - from).orthogonal().normalized() * minf(gap * 0.14, 46.0)
	var middle := (from + to) * 0.5 + bend
	var dashes := int(gap / 15.0)
	for index: int in range(1, dashes - 1):
		var points := PackedVector2Array()
		for part: int in range(4):
			var t := (index + part * 0.18) / float(dashes)
			points.append(from.lerp(middle, t).lerp(middle.lerp(to, t), t))
		board.draw_polyline(points, _ink(0), 3.0, true)


func _draw_sign(board: Control, kind: String, at: Vector2) -> void:
	var ink := _ink(0)
	match kind:
		"x":
			for side: int in [-1, 1]:
				board.draw_line(at + Vector2(-11 * side, -11), at + Vector2(11 * side, 11), Ui.STAMP_PAPER, 11.0, true)
			for side: int in [-1, 1]:
				board.draw_line(at + Vector2(-11 * side, -11), at + Vector2(11 * side, 11), Ui.POSTBOX, 6.0, true)
		"me":
			var arrow := PackedVector2Array([at + Vector2(0, -15), at + Vector2(11, 11), at + Vector2(0, 5), at + Vector2(-11, 11)])
			board.draw_colored_polygon(arrow, Ui.AIRBLUE)
			arrow.append(arrow[0])
			board.draw_polyline(arrow, Ui.STAMP_PAPER, 2.5, true)
		"house":
			board.draw_colored_polygon(PackedVector2Array([at + Vector2(-10, -1), at + Vector2(0, -11), at + Vector2(10, -1)]), ink)
			board.draw_rect(Rect2(at + Vector2(-7, -2), Vector2(14, 11)), ink)
			board.draw_rect(Rect2(at + Vector2(-2.5, 2), Vector2(5, 7)), Ui.STAMP_PAPER)
		"flag":
			board.draw_line(at + Vector2(-6, 12), at + Vector2(-6, -13), ink, 3.0, true)
			board.draw_colored_polygon(PackedVector2Array([at + Vector2(-5, -13), at + Vector2(12, -7), at + Vector2(-5, -1)]), ink)
		"rocket":
			board.draw_circle(at, 15.0, Ui.STAMP_PAPER, true, -1.0, true)
			board.draw_arc(at, 15.0, 0, TAU, 48, ink, 2.0, true)
			board.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -11), at + Vector2(5, -3), at + Vector2(5, 5), at + Vector2(-5, 5), at + Vector2(-5, -3)]), ink)
			board.draw_colored_polygon(PackedVector2Array([at + Vector2(-5, 1), at + Vector2(-9, 8), at + Vector2(-5, 6)]), ink)
			board.draw_colored_polygon(PackedVector2Array([at + Vector2(5, 1), at + Vector2(9, 8), at + Vector2(5, 6)]), ink)
