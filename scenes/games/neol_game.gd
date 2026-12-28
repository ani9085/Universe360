extends "res://scenes/games/yard_sheet.gd"
## 널뛰기. 내려앉으며 구른 힘이 널을 타고 건너가 맞은편을 띄운다. 서로 때를 맞출수록 둘 다 점점 높이 오른다.
## 겨루기보다 호흡을 맞추는 놀이다. 둘이 잇달아 맞추면 가락이 한 음씩 이어지고, 어긋나면 처음부터 다시 쌓는다.
## 뛰는 높이는 그 천체의 진짜 중력에서 나온다. 약한 별에서는 둥근 행성이 내려다보일 만큼 오른다.

const BOARD := 2.0
const PIVOT := 1.2                        ## 짚단 위 널의 높이
const END := 4.2                          ## 가운데에서 발 디디는 자리까지
const TILT := 0.235

var see: RefCounted
var _board: Node3D
var _bells: Array = []
var _rung := 0
var _swing: Array = [0.0, 0.0, 0.0]
var _tilt := 0.0
var _eye := 0.0
var _hold := 0.0                          ## 막 내려앉은 사람이 웅크린 만큼
var _started := false
## 둘이 주고받는 가락(오음계). 왼쪽이 한 음 내면 오른쪽이 받는다
const SONG: Array = [523.3, 659.3, 587.3, 784.0, 659.3, 880.0, 784.0, 1046.5, 880.0, 1174.7, 1046.5, 1318.5, 1174.7, 1568.0, 1318.5, 1046.5]
var _breath := 0                          ## 둘이 잇달아 맞춘 횟수. 이을수록 가락이 한 음씩 이어진다
var _longest := 0
var _last := 0.8                          ## 내가 마지막에 구른 맞음새. 이웃은 이것을 따라온다


func info() -> Dictionary:
	feel_gravity()
	return {
		"style": "stage",
		"goal": Say.t("이웃과 번갈아 뛰며 장대의 방울 셋을 모두 울려요."),
		"how": [[["Space"], Say.t("내가 널에 내려앉는 순간 눌러요. 고리가 겹칠 때예요.")], Say.t("내가 잘 구르면 이웃도 신이 나서 나를 더 높이 띄워 줘요."), Say.t("둘이 잇달아 맞추면 호흡이 이어지고 가락이 들려요. 어긋나도 넘어지지 않아요.")],
		"keys": [[["Space"], Say.t("구르기")]],
		"why_title": Say.t("내가 내려앉는데 왜 이웃이 뜰까요?"),
		"why": Say.t("널은 커다란 지렛대예요. 가운데를 받친 짚단이 받침점이 되어, 한쪽을 누르는 힘이 건너편을 밀어 올려요. 뛰어오르는 높이는 중력이 정해요. 중력이 절반이면 같은 힘으로 두 배 높이 올라요.") + here_words(),
		"duo": {
			"goal": Say.t("친구를 더 힘차게 띄워 준 쪽이 이겨요."),
			"how": [Say.t("내가 널에 내려앉는 순간 눌러요. 딱 맞을수록 친구가 높이 뜨고, 내 별이 차요.")],
			"moves": [[["act"], Say.t("구르기")]],
			"judge": Vector2(0, -6.6),
			"team": {
				"usual": true,
				"goal": Say.t("둘이 호흡을 맞춰 장대의 방울 셋을 모두 울려요."),
				"how": [Say.t("내가 널에 내려앉는 순간 눌러 친구를 띄워요. 둘이 잇달아 맞춰야 점점 높이 오르고, 한 사람만 잘해서는 방울에 닿지 않아요.")],
				"lines": {3: Say.t("방울 셋이 다 울렸어요! 둘의 호흡이 꼭 맞았네요."), 2: Say.t("방울이 바로 코앞이었어요. 서로 \"지금!\" 하고 불러 주면 더 높이 올라요."), 1: Say.t("한 번씩 번갈아, 천천히 맞춰 봐요. 널은 둘이 뛰는 놀이예요.")},
			},
		},
		"lines": {3: Say.t("방울 셋이 다 울렸어요! 저 위에서 보니 땅이 참 둥글죠?"), 2: Say.t("몸이 붕 뜨는 기분, 알겠죠? 맨 위의 방울이 바로 코앞이었어요."), 1: Say.t("널은 둘이 마음을 맞춰야 높이 올라요. 발이 닿는 순간에 굴러 봐요.")},
	}


func prepare() -> void:
	feel_gravity()
	if stage.crowd.is_empty():
		stage.gather(-11.0, 21.0)
	see = Yard.Neol.new().setup(tier if not duo else 0, easy, g)
	var bale := Clay.part("neol", "bale")
	bale.scale = Vector3.ONE * BOARD
	stage.props.add_child(bale)
	_board = Node3D.new()
	var plank := Clay.part("neol", "board")
	plank.scale = Vector3(BOARD * 1.06, BOARD, BOARD * 1.7)
	_board.add_child(plank)
	stage.props.add_child(_board)
	_bells = []
	_rung = 0
	_swing = [0.0, 0.0, 0.0]
	var top := _bell_y(2) + 3.0
	var pole := rod(0.17, 1.0, Color(Ui.WOOD), 0.15)
	stage.props.add_child(pole)
	stretch(pole, Vector3(0, 0, -2.7), Vector3(0, top, -2.7))
	for number: int in range(3):
		var holder := Node3D.new()
		holder.position = Vector3(0, _bell_y(number), -2.7)
		var arm := rod(0.10, 1.0, Color(Ui.WOOD_DEEP), 0.15)
		holder.add_child(arm)
		var fit := clampf((_bell_y(1) - _bell_y(0)) * 1.75, 1.6, 3.6)
		stretch(arm, Vector3(-1.5, 0.3 + fit * 0.21, 0), Vector3(1.5, 0.3 + fit * 0.21, 0))
		for side: float in [-1.0, 1.0]:
			var bell := Clay.part("geune", "bell")
			bell.scale = Vector3.ONE * fit
			bell.position = Vector3(side * 1.3, 0.3, 0)
			holder.add_child(bell)
		stage.props.add_child(holder)
		_bells.append(holder)
	_started = false
	_tilt = TILT
	_eye = 0.0
	_breath = 0
	_longest = 0
	_last = 0.8
	_hold = 0.0
	_pose(0.0)


## 방울은 그 높이로 뛴 사람의 머리께에 달린다
func _bell_y(number: int) -> float:
	return Yard.Neol.high_of(Yard.Neol.mark(number, tier if not duo else 0, easy), g) * SHOW + 2.2 + 6.6


func begin() -> void:
	see.setup(tier if not duo else 0, easy, g)
	see.who = 1 if not duo else 1 - first
	see.power = Yard.Neol.START
	see.turns = 0
	see.given = [0.0, 0.0]
	see.left = 0.0
	see.saved = -1.0
	see.state = "air"
	_started = true
	_rung = 0
	_breath = 0
	_longest = 0
	_last = 0.8
	Sfx.play("hop", 0.8)
	if not duo:
		say(Say.t("내가 먼저 뛸게. 받아 줘!"), 1.8)


func press(name_: String) -> void:
	if name_ == "act" and (not duo or not both_here()):
		_push(my_seat() if duo else 0)


func press_by(who: int, name_: String) -> void:
	if name_ == "act":
		_push(who)


func touch(_at: Vector2, kind: String) -> void:
	if kind == "down" and (not duo or not both_here()):
		press("act")


func _push(who: int) -> void:
	if not is_mine(who):
		return
	var gap: float = see.due_in()
	var q: float = see.press(who)
	if q < 0.0:
		return
	var at: Vector2 = stage.head_of(seat_figure(who)) + Vector2(0, -44)
	if q >= 0.98:
		pop(Say.t("딱 맞았어요!"), at, Ui.STAR, 46)
	elif q >= 0.45:
		pop(Say.t("좋아요!"), at, Ui.PAPER, 40)
	else:
		pop(Say.t("조금 일렀어요") if gap > 0.0 else Say.t("조금 늦었어요"), at, Ui.PAPER, 36)
	deed(who, {"q": snappedf(q, 0.01), "n": see.turns})


func can_take(who: int, what: Dictionary) -> bool:
	return who == see.who and int(what["n"]) == see.turns and see.due_in() < 0.4


func do_deed(_who: int, what: Dictionary) -> void:
	_last = float(what["q"])
	_breathe(_last)
	see.take(_last)


## 둘 가운데 누가 구르든, 맞으면 가락이 한 음 이어지고 어긋나면 끊긴다.
func _breathe(q: float) -> void:
	if q < 0.45:
		_breath = 0
		return
	_breath += 1
	_longest = maxi(_longest, _breath)
	Sfx.note(SONG[(_breath - 1) % SONG.size()], 0.5, 0.42)


func _human(who: int) -> bool:
	return who == 0 or duo


func play(delta: float) -> void:
	if not _human(see.who) and see.saved < 0.0 and see.due_in() < 0.05:
		# 이웃은 웬만하면 잘 받아 준다. 내가 잘 구를수록 이웃도 신이 난다
		var q := clampf(lerpf([0.72, 0.60, 0.48][tier], 1.0, _last) + rng.randf_range(-0.10, 0.04), 0.0, 1.0)
		_breathe(q)
		see.take(q)
	var jumper: int = see.who
	match see.step(delta):
		"land":
			_landed(jumper)
			if see.over():
				_finish()
				return
		"late":
			if is_mine(jumper):
				pop(Say.t("조금 늦었어요"), stage.head_of(seat_figure(jumper)) + Vector2(0, -44), Ui.PAPER, 36)
				deed(jumper, {"q": 0.0, "n": see.turns})
	_ring_bells()
	_pose(delta)


func _landed(jumper: int) -> void:
	_hold = 1.0
	Sfx.play("land", 0.8)
	Sfx.play("wood", 0.8, 0.8)
	Sfx.play("hop", 0.7, 0.9 + see.power * 0.25)
	var up: Node3D = seat_figure(1 - jumper)
	if see.power >= 1.0:
		up.feel("wow", 1.2)
	stage.shake(0.12)


## 떠오른 사람이 방울의 높이를 지나면 울린다.
func _ring_bells() -> void:
	if (duo and not team) or _rung >= 3 or see.state != "air":
		return
	if see.height() >= Yard.Neol.high_of(Yard.Neol.mark(_rung, tier if not duo else 0, easy), g) - 0.001:
		_swing[_rung] = 1.0
		Sfx.note([659.3, 784.0, 1046.5][_rung], 0.9, 0.5)
		Sfx.play("star", 0.6)
		pop(Say.t("딸랑! 방울 %d개") % (_rung + 1), stage.on_screen(_bells[_rung].position + Vector3(0, 1.5, 0)), Ui.STAR, 50)
		_rung += 1
		stage.cheer_crowd()


func _finish() -> void:
	for who: int in range(2):
		seat_figure(who).arm_pose = []
		seat_figure(who).crouching = 0.0
	if team:
		finish_team(maxi(_rung, 1))
	elif duo:
		var gap: float = see.given[0] - see.given[1]
		finish_duo(-1 if absf(gap) < 0.05 else (0 if gap > 0.0 else 1), absf(gap) <= 1.2)
	else:
		finish_play(maxi(_rung, 1))


func result_tip() -> String:
	return Say.t("둘의 호흡이 %d번까지 이어졌어요.") % _longest if _longest > 1 else ""


## 널 위의 한 자리 높이
func _deck(x: float) -> float:
	return PIVOT + 0.20 + sin(_tilt) * x


func _pose(delta: float) -> void:
	var up: int = see.who
	var down := 1 - up
	# 서 있는 쪽이 아래로 기운다. 오른쪽(1)이 뜨면 왼쪽(-x)이 내려간다
	var goal := TILT if up == 1 else -TILT
	_tilt = move_toward(_tilt, goal, delta * 4.2) if delta > 0.0 else goal
	_board.position = Vector3(0, PIVOT + 0.02, 0)
	_board.rotation.z = _tilt
	_hold = move_toward(_hold, 0.0, delta * 3.0)
	for who: int in range(2):
		var doll: Node3D = seat_figure(who)
		var x := -END if who == 0 else END
		stage.put(doll, x, 0.0, x * 0.2, 9.0)
		var deck := _deck(x)
		if who == up and _started:
			var high: float = see.height() * SHOW
			doll.position.y = maxf(deck, PIVOT + 0.2 + sin(TILT) * END + high) if see.state == "air" else deck
			var t: float = clampf(see.left / see.shown(), 0.0, 1.0) if see.state == "air" else 1.0
			var open := sin(t * PI) if see.state == "air" else 0.0
			doll.arm_pose = [Vector3(-0.15, 0, 0.5 + 1.5 * open), Vector3(-0.15, 0, -0.5 - 1.5 * open)]
			doll.crouching = 0.0 if t < 0.93 else 0.3
		else:
			doll.position.y = deck
			doll.arm_pose = [Vector3(-0.1, 0, 0.55), Vector3(-0.1, 0, -0.55)]
			doll.crouching = 0.75 * _hold
	for number: int in range(_bells.size()):
		_swing[number] = move_toward(_swing[number], 0.0, delta * 0.5)
		_bells[number].rotation.x = sin(time * 13.0) * 0.4 * _swing[number]
	# 뛰어오른 사람을 따라 카메라도 오른다
	var top: float = see.high() * SHOW if _started else 0.0
	_eye = lerpf(_eye, top, 1.0 - exp(-delta * 2.6)) if delta > 0.0 else top
	# 널과 꼭대기가 한 화면에 들어오게 물러서고, 뛰는 이를 조금만 따라간다
	var follow: float = _eye * 0.5 + ((see.height() * SHOW - _eye * 0.5) * 0.16 if _started else 0.0)
	var back := 25.5 + _eye * 0.76
	stage.view(Vector3(0, 7.6 + follow * 1.10, back), Vector3(0, 4.9 + follow, 0))


func paint(c: Control) -> void:
	if phase not in ["play", "ready", "result"] or _result != null:
		return
	if duo and not team:
		_draw_score(c)
	else:
		var left := maxi(Yard.Neol.HOPS * 2 - int(see.turns), 0)
		cells_at(c, 26.0, [[Say.t("울린 방울"), "%d / 3" % _rung, false], [Say.t("이어진 호흡"), str(_breath), _breath >= 4], [Say.t("남은 구르기"), str((left + 1) / 2), false]], 176.0)
	if phase != "play":
		return
	var who: int = see.who
	var x := -END if who == 0 else END
	if _human(who):
		var due: float = see.due_in()
		timing_ring(c, stage.on_screen(Vector3(x, PIVOT + sin(TILT) * END, 0.6)), due, absf(due) <= see.best(), key_name(who, "act") if is_mine(who) else "", 44.0, 0.75)
	var words: Array = [Say.t("지금 높이 %s") % meters_of(see.height())]
	if known and absf(g / Yard.EARTH - 1.0) > 0.05:
		words.append(Say.t("지구에서 같은 힘이면 %s") % meters_of(see.on_earth()))
	words.append(pace_words(see.real() / see.shown()))
	slip(c, words)


func _draw_score(c: Control) -> void:
	var half := 270.0
	var area := Rect2(c.size.x * 0.5 - half, 26, half * 2.0, 72)
	c.draw_style_box(_pip_paper(), area)
	seat_edges(c, area)
	c.draw_line(Vector2(c.size.x * 0.5, area.position.y + 12), Vector2(c.size.x * 0.5, area.end.y - 12), Ui.PAPER_EDGE, 2.0)
	for who: int in range(2):
		var from := area.position.x + 22.0 + who * half
		words_at(c, seat_name(who), Vector2(from + 46.0, area.get_center().y - 1.0), Ui.BODY, Ui.INK, "bold", Ui.CLEAR, 0, 90.0)
		var bar := Rect2(from + 100.0, area.get_center().y - 9.0, 130.0, 18.0)
		c.draw_rect(bar, Ui.PAPER_EDGE)
		c.draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(float(see.given[who]) / Yard.Neol.HOPS, 0.0, 1.0), bar.size.y)), Seats.INKS[who])


func auto_play(_delta: float) -> void:
	var who: int = see.who
	if not _human(who) or not is_mine(who) or see.saved >= 0.0:
		return
	var miss := 0.0
	if duo:
		miss = [0.0, 0.14, -0.05, 0.0, 0.16, -0.10][(int(see.turns) * 5 + who + int(deal.seed % 6)) % 6]
	if see.due_in() <= 0.015 + miss:
		show_key("act", who)
		_push(who)
