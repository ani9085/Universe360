extends "res://scenes/games/game_sheet.gd"
## 윷놀이(북극성). 말 둘을 먼저 내면 이긴다. 던지고, 옮기고, 잡고, 업는다.
## 옛사람들은 윷판을 하늘로 보았다. 가운데가 북극성이고 둘레의 스물여덟 점은 스물여덟 별자리(이십팔수)다.

const Yut := preload("res://src/content/yut_rules.gd")
const FIELD := Rect2(56, 96, 580, 580)
const MAT := Rect2(676, 96, 348, 316)
const LOG := Rect2(676, 436, 348, 200)

var _board: Array = []
var _turn := 0                            ## 0 나, 1 이웃
var _state := "wait"                      ## wait → aim → fly → pick → walk → rest
var _clock := 0.0
var _values: Array = []                   ## 던져서 모아 둔 값
var _sticks: Array = [true, false, true, false]
var _falls: Array = []                    ## 가락마다 떨어지는 자리와 도는 모양
var _power := 0.0
var _choices_now: Array = []              ## [[값 자리, 말], …]
var _cursor := 0
var _walk: Dictionary = {}
var _walk_from := 0
var _bonus := 0
var _calls: Array = []                    ## 이긴 판 셈 대신 적어 두는 말
var _head: Label
var _note: Label
var _last := ""
var _turns := 0


func info() -> Dictionary:
	return {
		"style": "board",
		"goal": Say.t("말 두 마리를 이웃보다 먼저 내보내요."),
		"how": [[["Space"], Say.t("바늘이 노란 칸에 올 때 던져요. 윷이나 모가 나오면 한 번 더 던져요.")], [["←", "→"], Say.t("옮길 말을 고르고")], [["Space"], Say.t("옮겨요. 말을 바로 눌러도 돼요.")], Say.t("모퉁이에 딱 멈추면 지름길로 가요. 이웃 말이 있는 자리에 서면 잡고 한 번 더 던져요.")],
		"keys": [[["Space"], Say.t("던지기, 옮기기")], [["←", "→"], Say.t("말 고르기")]],
		"why_title": Say.t("윷판에 하늘이 들어 있을까요?"),
		"why": Say.t("옛날 사람들은 윷판을 하늘로 보았어요. 한가운데가 북극성이고, 둘레의 스물여덟 점은 하늘을 나눈 스물여덟 별자리예요. 북극성은 늘 북쪽 한자리에 있어서, 밤길을 걷는 사람이 보고 방향을 잡았어요."),
		"duo": {
			"goal": Say.t("말 두 마리를 먼저 내보내요."),
			"how": [Say.t("바늘이 노란 칸에 올 때 던져요. 윷이나 모가 나오면 한 번 더 던져요."), Say.t("모퉁이에 딱 멈추면 지름길로 가요. 상대 말이 있는 자리에 서면 잡고 한 번 더 던져요.")],
			"moves": [[["act"], Say.t("던지기, 옮기기")], [["left", "right"], Say.t("말 고르기")]],
			"judge": Vector2.INF,
		},
		"lines": {3: Say.t("말들이 별자리 사이를 바람처럼 달렸어요. 나침이가 박수를 쳐요!"), 2: Say.t("마지막 한 칸까지 두근두근했어요. 이겼어요!"), 1: Say.t("윷가락이 오늘은 저쪽 편이었네요. 모퉁이 지름길을 노려 봐요.")},
	}


func prepare() -> void:
	sit_beside_board()
	if _head == null:
		_head = board_text(Rect2(56, 30, 960, 50), "", 30)
		_head.add_theme_font_override("font", Ui.font("title"))
		_note = board_text(Rect2(LOG.position + Vector2(0, 0), Vector2(LOG.size.x, 60)), "", Ui.SMALL, Ui.INK_SOFT)
	_board = Yut.fresh(2)
	_values = []
	_turn = 0
	_turns = 0
	_bonus = 0
	_walk = {}
	_last = ""
	_state = "wait"
	_falls = []
	for stick: int in range(4):
		_falls.append({"at": Vector2(MAT.position.x + 66.0 + stick * 72.0, MAT.get_center().y), "turn": 0.0, "spin": 0.0})
	_head.text = Say.t("내 말은 빨강이에요")
	write(_note, "")


func begin() -> void:
	board_heed = MAT                      # 윷가락이 떨어지는 멍석
	_start_turn(first if duo else 0)


## 지금 차례인 사람이 이 컴퓨터에 앉아 있는가
func _ours() -> bool:
	return is_mine(_turn)


## 사람이 던지는 차례인가. 혼자 할 때 오른쪽은 이웃이 던진다
func _human() -> bool:
	return duo or _turn == 0


func _start_turn(side: int) -> void:
	_turn = side
	_turns += 1
	_values = []
	_bonus = 1
	_to_aim()


func _to_aim() -> void:
	_state = "aim"
	_clock = 0.0
	_head.text = Say.t("윷을 던져요") if _turn == 0 and not duo else Say.t("%s 차례예요") % seat_name(_turn)
	write(_note, Say.t("바늘이 노란 칸에 있을 때 던지면 윷이나 모가 더 잘 나와요.") if _ours() else "")


func press(name_: String) -> void:
	if _turn == 0 and not duo:
		_act(name_)


func press_by(who: int, name_: String) -> void:
	if who == _turn:
		_act(name_)


func _act(name_: String) -> void:
	match _state:
		"aim":
			if name_ == "act" and _clock > 0.12:
				_throw()
		"pick":
			match name_:
				"left", "up":
					_cursor = posmod(_cursor - 1, _choices_now.size())
					Sfx.play("tick", 0.5)
				"right", "down":
					_cursor = posmod(_cursor + 1, _choices_now.size())
					Sfx.play("tick", 0.5)
				"act":
					if _clock > 0.12:
						_go(_choices_now[_cursor])


func touch(at: Vector2, kind: String) -> void:
	if not _ours() or kind == "up":
		return
	if _state == "aim" and kind == "down":
		_act("act")
	elif _state == "pick":
		for number: int in range(_choices_now.size()):
			var choice: Array = _choices_now[number]
			if _target_spot(choice).distance_to(at) < 34.0 or _piece_spot(_turn, choice[1]).distance_to(at) < 30.0:
				_cursor = number
				if kind == "down":
					_go(choice)
				return


## 바늘은 오르내린다. 가장자리에서 던지면 멍석 밖으로 나가(낙) 차례가 넘어간다.
func _throw() -> void:
	var wild := absf(_power - 0.5) * 2.0
	var out: bool = tier > 0 and not easy and wild > [2.0, 0.86, 0.76][tier]
	var falls: Array = []                   # 가락마다 떨어질 곳 x·y, 누운 기울기, 도는 빠르기
	for stick: int in range(4):
		var spread := 0.35 + wild * 0.5
		var there := MAT.get_center() + Vector2((stick - 1.5) * 74.0 + rng.randf_range(-12, 12), rng.randf_range(-60, 60) * spread)
		if out and stick == 3:
			there = MAT.get_center() + Vector2(120.0, MAT.size.y * 0.5 + 34.0)
		falls.append_array([there.x, there.y, rng.randf_range(-0.5, 0.5), rng.randf_range(2.0, 4.0) * (1.0 if rng.randf() < 0.5 else -1.0)])
	deed(_turn, {"sticks": Yut.toss(func() -> float: return rng.randf(), _human() and wild < 0.4), "falls": falls, "out": out})


func can_take(who: int, what: Dictionary) -> bool:
	return who == _turn and _state == ("pick" if what.has("go") else "aim")


func do_deed(_who: int, what: Dictionary) -> void:
	if what.has("go"):
		_carry(what["go"])
		return
	_state = "fly"
	_clock = 0.0
	Sfx.play("whoosh", 0.7)
	_sticks = what["sticks"]
	var falls: Array = what["falls"]
	_falls = range(4).map(func(stick: int) -> Dictionary:
		return {"at": Vector2(falls[stick * 4], falls[stick * 4 + 1]), "turn": falls[stick * 4 + 2], "spin": falls[stick * 4 + 3]})
	set_meta("out", what["out"])


func _landed() -> void:
	_bonus -= 1
	Sfx.play("sticks")
	if get_meta("out", false):
		_last = Say.t("낙")
		pop(Say.t("낙!"), _mat_top(), Ui.PAPER, 60)
		write(_note, Say.t("가락 하나가 멍석 밖으로 나갔어요. 이번 던지기는 없는 셈이에요."))
	else:
		var value := Yut.value_of(_sticks)
		_last = Say.t(Yut.MARKS[value])
		_values.append(value)
		if Yut.again(value):
			_bonus += 1
			Sfx.play("star")
		pop("%s!" % _last, _mat_top(), Ui.STAR if value >= 4 else Ui.PAPER, 68)
	_state = "rest"
	_clock = 0.0


func _mat_top() -> Vector2:
	return board.global_position + Vector2(MAT.get_center().x, MAT.position.y + 90.0)


## 던지기를 마쳤으면 옮길 차례
func _next_step() -> void:
	if _bonus > 0:
		_to_aim()
		return
	_choices_now = []
	for slot: int in range(_values.size()):
		if _values.find(_values[slot]) != slot:
			continue
		for index: int in Yut.movable(_board, _turn, _values[slot]):
			_choices_now.append([slot, index])
	if _choices_now.is_empty():
		_values = []
		_start_turn(1 - _turn)
		return
	_state = "pick"
	_clock = 0.0
	_cursor = 0
	if _ours():
		_head.text = Say.t("옮길 말을 골라요") if not duo else Say.t("%s 차례예요") % seat_name(_turn)
		write(_note, Say.t("동그라미가 그 말이 갈 자리예요."))
	else:
		_head.text = Say.t("%s 고르고 있어요") % Korean.josa(seat_name(_turn), "이")


func _go(choice: Array) -> void:
	deed(_turn, {"go": choice})


func _carry(choice: Array) -> void:
	var value: int = _values[choice[0]]
	_walk_from = Yut.spot(_board[_turn][choice[1]])
	_walk = Yut.play(_board, _turn, choice[1], value)
	_walk["index"] = choice[1]
	_values.remove_at(choice[0])
	_state = "walk"
	_clock = 0.0
	_walk["steps"] = 0


func _arrived() -> void:
	_board = _walk["board"]
	var mine := _human()
	var at := board.global_position + _spot(Yut.spot(_board[_turn][_walk["index"]]))
	if _walk["caught"] > 0:
		_bonus += 1
		Sfx.play("slam")
		pop(Say.t("잡았다!") if mine else Say.t("잡혔어요"), at, Ui.STAR if mine else Ui.PAPER, 52)
		if not duo:
			say(Say.t("앗, 내 말!") if mine else Say.t("미안! 한 번 더 던질게."), 1.6)
	elif _walk["done"] > 0:
		Sfx.play("mission" if mine else "arrive")
		pop(Say.t("났다!"), board.global_position + _spot(0), Ui.STAR if mine else Ui.PAPER, 52)
	elif _walk["stacked"]:
		Sfx.play("good")
		pop(Say.t("업었다!"), at, Ui.STAR if mine else Ui.PAPER, 44)
	else:
		Sfx.play("tock")
	_walk = {}
	_state = "rest"
	_clock = 0.0
	for side: int in range(2):
		if Yut.won(_board, side):
			_state = "end"


func play(delta: float) -> void:
	_clock += delta
	match _state:
		"aim":
			_power = 0.5 + 0.5 * sin(_clock * [2.6, 3.2, 3.9][tier] * (0.8 if easy else 1.0) - PI * 0.5)
			if not _human() and _clock > 0.9:
				_power = clampf(rng.randfn(0.5, 0.16), 0.0, 1.0)
				_throw()
		"fly":
			if _clock > 0.72:
				_landed()
		"rest":
			if _clock > (0.95 if _last != "" else 0.5):
				_last = ""
				_next_step()
		"pick":
			if not _human() and _clock > 0.7:
				var pick: Array = Yut.choose(_board, 1, _values, Yut.CARE[tier], func() -> float: return rng.randf())
				_go(pick)
		"walk":
			var path: Array = _walk["path"]
			var step := floori(_clock / 0.2)
			if step > int(_walk["steps"]) and step < path.size():
				Sfx.play("pop", 0.5, 0.9 + step * 0.08)
			_walk["steps"] = maxi(step, int(_walk["steps"]))
			if _clock >= 0.2 * path.size() + 0.06:
				_arrived()
		"end":
			if _clock > 1.2:
				if duo:
					var winner := 0 if Yut.won(_board, 0) else 1
					finish_duo(winner, _board[1 - winner].any(func(path: Array) -> bool: return Yut.is_done(path)))
				elif Yut.won(_board, 0):
					var behind := 0
					for path: Array in _board[1]:
						behind += 1 if Yut.is_done(path) else 0
					finish_play(3 if behind == 0 else 2)
				else:
					finish_play(1)


# ───────────────────────── 자리 ─────────────────────────

func _spot(number: int) -> Vector2:
	var area := FIELD.grow(-54.0)
	var corners := [area.end, Vector2(area.end.x, area.position.y), area.position, Vector2(area.position.x, area.end.y)]
	if number == Yut.HOME or number == Yut.DONE:
		return corners[0]
	if number < 20:
		return corners[number / 5].lerp(corners[(number / 5 + 1) % 4], (number % 5) / 5.0)
	var middle := area.get_center()
	match number:
		20, 21: return corners[1].lerp(middle, (number - 19) / 3.0)
		22: return middle
		23, 24: return middle.lerp(corners[3], (number - 22) / 3.0)
		25, 26: return corners[2].lerp(middle, (number - 24) / 3.0)
	return middle.lerp(corners[0], (number - 26) / 3.0)


## 아직 안 나간 말과 난 말은 판 아래에 줄지어 선다.
func _piece_spot(side: int, index: int) -> Vector2:
	var here := Yut.spot(_board[side][index])
	if here == Yut.HOME:
		return Vector2(LOG.position.x + 34.0 + index * 62.0, LOG.position.y + (102.0 if side == 0 else 168.0))
	if here == Yut.DONE:
		return Vector2(LOG.end.x - 34.0 - index * 62.0, LOG.position.y + (102.0 if side == 0 else 168.0))
	var stack := 0
	for other: int in range(index):
		if Yut.spot(_board[side][other]) == here:
			stack += 1
	return _spot(here) - Vector2(0, 15.0 * stack)


func _target_spot(choice: Array) -> Vector2:
	var made := Yut.moved(_board[_turn][choice[1]], _values[choice[0]])
	if Yut.is_done(made):
		return _spot(0) + Vector2(0, 46.0)
	return _spot(Yut.spot(made)) if not made.is_empty() else _piece_spot(_turn, choice[1])


# ───────────────────────── 그리기 ─────────────────────────

func paint(c: Control) -> void:
	_draw_field(c)
	_draw_mat(c)
	_draw_pieces(c)
	_draw_picks(c)


func _draw_field(c: Control) -> void:
	paper_box(c, FIELD, Ui.NIGHT)
	var line := Color(Ui.PAPER, 0.42)
	for pair: Array in [[0, 5], [5, 10], [10, 15], [15, 0], [5, 15], [10, 0]]:
		c.draw_dashed_line(_spot(pair[0]), _spot(pair[1]), line, 2.5, 9.0, true, false)
	for number: int in range(Yut.POINTS):
		var at := _spot(number)
		if number == Yut.CENTER:
			# 북극성
			var glow := 0.75 + 0.25 * sin(time * 2.0)
			for ring: int in range(4):
				c.draw_circle(at, 42.0 - ring * 7.0, Color(Ui.STAR, 0.06 + 0.05 * glow), true, -1.0, true)
			c.draw_colored_polygon(Stamp.star_points(at, 27.0), Ui.STAR)
			continue
		var big := number in [0, 5, 10, 15]
		c.draw_circle(at, 21.0 if big else 14.0, Ui.NIGHT, true, -1.0, true)
		c.draw_circle(at, 17.0 if big else 9.5, Ui.PAPER, true, -1.0, true)
		if big:
			c.draw_arc(at, 23.0, 0, TAU, 48, Ui.PAPER, 2.5, true)
	words_at(c, Say.t("나는 곳"), _spot(0) + Vector2(-62, 34), Ui.SMALL, Ui.PAPER)
	words_at(c, Say.t("북극성"), _spot(Yut.CENTER) + Vector2(0, 50), Ui.SMALL, Ui.PAPER)


func _draw_mat(c: Control) -> void:
	paper_box(c, MAT, Color("#e9cf9a"))
	for row: int in range(1, 12):
		c.draw_line(Vector2(MAT.position.x + 4.0, MAT.position.y + MAT.size.y * row / 12.0), Vector2(MAT.end.x - 4.0, MAT.position.y + MAT.size.y * row / 12.0), Color("#cba964"), 2.0)
	var t := clampf(_clock / 0.72, 0.0, 1.0) if _state == "fly" else 1.0
	var order: Array = [0, 1, 2, 3]
	for stick: int in order:
		var fall: Dictionary = _falls[stick]
		var from := Vector2(MAT.get_center().x + (stick - 1.5) * 26.0, MAT.end.y + 40.0)
		var at: Vector2 = from.lerp(fall["at"], t) - Vector2(0, 250.0 * 4.0 * t * (1.0 - t) * 0.42)
		var flips := t * (6.0 + stick)
		var showing: bool = _sticks[stick] if t >= 1.0 else int(flips) % 2 == 0
		var squeeze := 1.0 if t >= 1.0 else maxf(absf(cos(flips * PI)), 0.16)
		_draw_stick(c, at, float(fall["turn"]) + (1.0 - t) * float(fall["spin"]) * TAU * 0.5, showing, squeeze, stick == 0, 1.0 + 0.5 * 4.0 * t * (1.0 - t) * 0.5)
	if _state == "aim" and _ours():
		var area := Rect2(MAT.position + Vector2(24, MAT.size.y - 46.0), Vector2(MAT.size.x - 48.0, 24))
		var edge: float = [0.0, 0.07, 0.12][tier] if not easy else 0.0
		ruler(c, area, _power, Vector2(edge, 1.0 - edge), Vector2(0.3, 0.7))
		if duo:
			key_at(c, cap(_turn, "act"), Vector2(MAT.get_center().x, MAT.end.y - 74.0))
	# 모아 둔 값
	for slot: int in range(_values.size()):
		var spot := Vector2(MAT.position.x + 40.0 + slot * 66.0, MAT.position.y + 34.0)
		var on: bool = _state == "pick" and _ours() and not _choices_now.is_empty() and _choices_now[_cursor][0] == slot
		c.draw_style_box(Ui.outline(Ui.AIRBLUE if on else Ui.INK, 0, 0, 4 if on else 2, Ui.STAMP_PAPER), Rect2(spot - Vector2(30, 22), Vector2(60, 44)))
		words_at(c, Say.t(Yut.MARKS[_values[slot]]), spot, 24)


func _draw_stick(c: Control, at: Vector2, turn: float, flat: bool, squeeze: float, marked: bool, grow: float) -> void:
	c.draw_set_transform(at, turn, Vector2(squeeze, 1.0) * grow)
	var points := PackedVector2Array()
	for step: int in range(24):
		var angle := TAU * step / 24.0
		points.append(Vector2(cos(angle) * 21.0, signf(sin(angle)) * pow(absf(sin(angle)), 0.5) * 84.0))
	c.draw_colored_polygon(points, Color("#fbf1da") if flat else Color("#a9764a"))
	var closed := points.duplicate()
	closed.append(points[0])
	c.draw_polyline(closed, Ui.INK, 3.0, true)
	if flat:
		for spot: float in ([0.0] if marked else [-40.0, 0.0, 40.0]):
			c.draw_colored_polygon(Stamp.star_points(Vector2(0, spot), 13.0 if marked else 10.0), Ui.POSTBOX if marked else Ui.AIRBLUE)
	else:
		for spot: float in [-46.0, 46.0]:
			c.draw_line(Vector2(-17, spot), Vector2(17, spot), Color("#7a5138"), 5.0)
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_pieces(c: Control) -> void:
	for side: int in range(2):
		var y := LOG.position.y + (102.0 if side == 0 else 168.0)
		var line := Rect2(LOG.position.x, y - 30.0, LOG.size.x, 60.0)
		if side == _turn:
			c.draw_rect(line, Color(Ui.STAR, 0.22))
		words_at(c, seat_name(side), Vector2(line.get_center().x, y), Ui.SMALL, Ui.INK, "bold", Ui.CLEAR, 0, 110.0)          # 양옆의 말 사이
		for index: int in range(_board[side].size()):
			var at := _piece_spot(side, index)
			if _state == "walk" and side == _turn and index in _walk["moved"]:
				at = _walking_spot(_walk["moved"].find(index))
			_draw_piece(c, at, side)


func _walking_spot(stack: int) -> Vector2:
	var path: Array = _walk["path"]
	var t := _clock / 0.2
	var step := clampi(floori(t), 0, path.size() - 1)
	var from: Vector2 = _spot(path[step - 1]) if step > 0 else (_spot(_walk_from) if _walk_from != Yut.HOME else _piece_spot(_turn, _walk["index"]))
	var part := clampf(t - step, 0.0, 1.0)
	return from.lerp(_spot(path[step]), part) - Vector2(0, 30.0 * 4.0 * part * (1.0 - part) + stack * 15.0)


func _draw_piece(c: Control, at: Vector2, side: int) -> void:
	var fill := Ui.POSTBOX if side == 0 else Ui.AIRBLUE
	c.draw_circle(at + Vector2(0, 5), 21.0, Color(Ui.NIGHT, 0.35), true, -1.0, true)
	c.draw_circle(at, 21.0, Ui.PAPER, true, -1.0, true)
	c.draw_circle(at, 18.0, fill, true, -1.0, true)
	# 색만으로 가르지 않게 무늬도 다르게: 나는 별, 이웃은 바늘
	if side == 0:
		c.draw_colored_polygon(Stamp.star_points(at, 11.0), Ui.PAPER)
	else:
		c.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -12), at + Vector2(6, 0), at + Vector2(0, 12), at + Vector2(-6, 0)]), Ui.PAPER)


func _draw_picks(c: Control) -> void:
	if _state != "pick" or not _ours():
		return
	for number: int in range(_choices_now.size()):
		var choice: Array = _choices_now[number]
		var there := _target_spot(choice)
		var on := number == _cursor
		if on:
			var beat := 27.0 + 3.0 * sin(time * 6.0)
			c.draw_arc(there, beat, 0, TAU, 40, Ui.STAR, 5.0, true)
			c.draw_arc(_piece_spot(_turn, choice[1]), 27.0, 0, TAU, 40, Ui.STAR, 5.0, true)
			key_at(c, cap(_turn, "act") if duo else "Space", there + Vector2(0, -48))
		else:
			c.draw_arc(there, 25.0, 0, TAU, 40, Color(Ui.STAR, 0.6), 2.5, true)


func auto_play(_delta: float) -> void:
	if not _ours():
		return
	if _state == "aim" and _clock > 0.15 and absf(_power - 0.5) < 0.2:
		show_key("act", _turn)
		_act("act")
	elif _state == "pick" and _clock > 0.15:
		var pick: Array = Yut.choose(_board, _turn, _values, 1.0, func() -> float: return 0.0)
		show_key("act", _turn)
		for number: int in range(_choices_now.size()):
			if _values[_choices_now[number][0]] == _values[pick[0]] and _choices_now[number][1] == pick[1]:
				_go(_choices_now[number])
				return
		_go(pick)
