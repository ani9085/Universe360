extends "res://scenes/games/game_sheet.gd"
## 줄다리기(시리우스). 북소리에 맞춰 다 같이 당긴다. 힘이 아니라 박자가 모일 때 줄이 움직인다.
## 시리우스의 두 별도 서로를 당기며 50년에 한 바퀴를 돈다. 베셀은 밝은 별의 비틀걸음만 보고 짝별이 있다는 것을 알아냈다.

const Footprint := preload("res://scenes/common/footprint.gd")
const ROPE := 3.05                        ## 작은 이웃의 손에도 닿는 줄 높이(m)
const DRUM := -8.8                        ## 줄이 끝까지 움직여도 북채가 머리에 닿지 않는 뒤쪽 자리
const SLIDE := 4.6                        ## 한쪽이 이길 때까지 줄이 끌려가는 거리(m)
const LANE := 620.0                       ## 북 장단이 흘러오는 길(px)
const SPEED := 255.0                      ## 1초에 흘러오는 거리(px)
const PATTERNS: Array = [
	[[0.0, 2.0], [0.0, 1.0, 2.0], [0.0, 2.0, 3.0], [0.0, 1.0, 2.0, 3.0]],
	[[0.0, 1.0, 2.0], [0.0, 1.0, 1.5, 2.0], [0.0, 0.5, 1.0, 2.0], [0.0, 1.0, 2.0, 2.5, 3.0]],
	[[0.0, 0.5, 1.5, 2.0, 3.0], [0.0, 1.0, 1.5, 2.0, 3.0, 3.5], [0.0, 0.75, 1.5, 2.0, 3.0], [0.0, 0.5, 1.0, 1.5, 2.0, 3.0]],
]

var _rope: Node3D
var _ribbon: Node3D
var _drum: Node3D
var _stick: Node3D
var _mine: Array = []
var _gaps: Array = [4.3, 4.3]              ## 편마다 앞뒤 사이의 거리. 넓은 이웃이 있으면 더 벌려 선다
var _theirs: Array = []
var _notes: Array = []                    ## [{beat, at, state: [왼쪽, 오른쪽]}]  "" 아직, hit, near, miss
var _written := 0.0                       ## 여기까지 장단을 적어 두었다(초)
var _bars := 0
var _clock := 0.0
var _pull := 0.0                          ## -1 저쪽 승 … 1 우리 승
var _shown := 0.0
var _own := 0
var _other := 0
var _state := "wait"                      ## wait → pull → over
var _wait := 0.0
var _beat := 0.0
var _heave := 0.0                         ## 방금 당긴 힘(몸짓)
var _heave_other := 0.0
var _rows: Array = [0, 0]                 ## 자리마다 잇달아 맞춘 수
var _drummed := 0.0


func info() -> Dictionary:
	return {
		"style": "stage",
		"goal": Say.t("북소리에 맞춰 당겨서 두 판을 먼저 이겨요."),
		"how": [[["Space"], Say.t("북 표시가 동그라미에 들어올 때 당겨요.")], Say.t("힘껏 많이 누르는 것보다 박자를 맞추는 쪽이 세요."), Say.t("두 판을 먼저 이기면 끝나요.")],
		"keys": [[["Space"], Say.t("당기기")]],
		"why_title": Say.t("별도 줄다리기를 할까요?"),
		"why": Say.t("시리우스는 두 별이 서로 당기며 50년에 한 바퀴를 도는 짝이에요. 1844년에 베셀이라는 천문학자가 밝은 별이 비틀비틀 움직이는 것을 보고, 안 보이는 짝이 당기고 있다고 알아냈어요. 그 별은 18년 뒤에 정말로 보였어요."),
		"duo": {
			"goal": Say.t("북소리에 맞춰 당겨서 두 판을 먼저 이겨요."),
			"how": [Say.t("북 표시가 동그라미에 들어올 때 당겨요."), Say.t("힘껏 많이 누르는 것보다 박자를 맞추는 쪽이 세요.")],
			"moves": [[["act"], Say.t("당기기")]],
			"judge": Vector2(11.8, -7.2),
		},
		"lines": {3: Say.t("박자가 딱 맞았어요. 큰불이 꼬리를 흔들며 감탄해요!"), 2: Say.t("마지막 판까지 팽팽했어요. 손바닥이 얼얼하죠?"), 1: Say.t("이번에는 줄이 저쪽으로 갔어요. 북소리를 귀로 세면 다음엔 이길 수 있어요.")},
	}


func prepare() -> void:
	if stage.crowd.is_empty():
		stage.gather(-9.0, 14.0)
	var crowd: Array = stage.crowd
	_mine = [stage.hero]
	_theirs = [stage.guest]
	if crowd.size() > 1:
		_mine.append(crowd[0])
		_theirs.append(crowd[1])
	_gaps = [_mine, _theirs].map(func(team: Array) -> float:
		var sum := 0.0
		for node: Node3D in team:
			sum += Footprint.girth(node.model) * 3.5
		return clampf(sum, 4.3, 5.8) if team.size() > 1 else 4.3)
	_drum = Clay.part("tugset", "drum")
	_drum.scale = Vector3.ONE * 2.3
	_drum.position = Vector3(0, 0, DRUM)
	_drum.rotation.y = PI
	stage.props.add_child(_drum)
	_stick = Clay.part("tugset", "stick")
	_stick.scale = Vector3.ONE * 2.6
	stage.props.add_child(_stick)
	if crowd.size() > 2:
		stage.put(crowd[2], 5.2, DRUM + 0.8, 0.0, 0.0)
	if crowd.size() > 3:
		stage.put(crowd[3], -5.1, DRUM - 0.6, 0.0, 6.0)
	_rope = Node3D.new()
	var line := Clay.part("tugset", "rope")
	line.scale = Vector3(3.7, 2.7, 2.7)
	_rope.add_child(line)
	_ribbon = Clay.part("tugset", "ribbon")
	_ribbon.scale = Vector3.ONE * 3.0
	_ribbon.rotation.y = PI
	_rope.add_child(_ribbon)
	stage.props.add_child(_rope)
	_own = 0
	_other = 0
	_pull = 0.0
	_shown = 0.0
	_state = "wait"
	_pose(0.0)
	stage.view(Vector3(0, 9.0, 32), Vector3(0, 4.2, 0))


func begin() -> void:
	_new_round()


func _new_round() -> void:
	_beat = [0.66, 0.60, 0.54][tier] * (1.12 if easy else 1.0)
	_notes = []
	_bars = 0
	_clock = -LANE / SPEED - 0.2
	_written = 0.0
	_pull = 0.0
	_rows = [0, 0]
	_state = "pull"
	say([Say.t("하나, 둘, 당겨!"), Say.t("이번엔 안 봐줘!"), Say.t("마지막 판이다!")][mini(_own + _other, 2)], 1.6)


## 두 사람이 같은 힘으로 당기면 줄이 가운데서 움직이지 않는다. 여섯 마디마다 승부를 짓는다.
func _last_bar() -> int:
	return 6 if duo else 18


## 앞으로 흘러올 장단을 미리 적어 둔다.
func _write_notes() -> void:
	while _written < _clock + LANE / SPEED + 0.6 and _bars < _last_bar():
		var list: Array = PATTERNS[tier]
		var pattern: Array = list[0] if _bars == 0 else (list[mini(1, list.size() - 1)] if _bars == 1 else list[deal.randi() % list.size()])
		# 시간이 조금 다르게 흘러도 같은 북을 가리키도록 마디와 그 안의 순서를 보낸다.
		var beat := _bars * 8
		for step: float in pattern:
			_notes.append({"beat": beat, "at": _written + step * _beat, "state": ["", ""]})
			beat += 1
		_written += 4.0 * _beat
		_bars += 1


func press(name_: String) -> void:
	if name_ == "act" and (not duo or not both_here()):
		_heft(my_seat() if duo else 0)


func press_by(who: int, name_: String) -> void:
	if name_ == "act":
		_heft(who)


## 한 번 당긴다. 북 표시와 얼마나 맞았는지에 따라 힘이 달라진다.
func _heft(who: int) -> void:
	if _state != "pull":
		return
	var near := INF
	var note: Dictionary = {}
	for entry: Dictionary in _notes:
		if entry["state"][who] == "" and absf(float(entry["at"]) - _clock) < near:
			near = absf(float(entry["at"]) - _clock)
			note = entry
	var loose := 1.35 if easy else 1.0
	var at := _lane_at(_clock)
	if duo:
		at = stage.head_of(seat_figure(who))
	if near <= 0.075 * loose:
		_rows[who] += 1
		var row: int = _rows[who]
		deed(who, {"round": _own + _other, "beat": note["beat"], "pull": 0.10, "heave": 1.0})
		pop(Say.t("영차!") if row < 4 else Say.t("영차 %d번!") % row, at + Vector2(0, -52), Ui.STAR, 40)
		Sfx.play("good", 0.5, (1.0 + minf(row, 10) * 0.03) * (1.0 if who == 0 else 0.84))
	elif near <= 0.16 * loose:
		_rows[who] = 0
		deed(who, {"round": _own + _other, "beat": note["beat"], "pull": 0.05, "heave": 0.6})
		pop(Say.t("조금 %s") % (Say.t("늦었어요") if float(note["at"]) < _clock else Say.t("빨랐어요")), at + Vector2(0, -52), Ui.PAPER, 30)
	else:
		_rows[who] = 0
		deed(who, {"round": _own + _other, "pull": -0.03, "heave": 0.25})
		Sfx.play("rim", 0.6)


func do_deed(who: int, what: Dictionary) -> void:
	if _state != "pull" or what.get("round", _own + _other) != _own + _other:
		return
	if what.has("over"):
		_pull = what["over"]
		_end_round()
		return
	if what.has("beat"):
		for note: Dictionary in _notes:
			if note["beat"] == what["beat"]:
				if note["state"][who] in ["hit", "near"]:
					return
				note["state"][who] = "hit" if what["pull"] > 0.05 else "near"
				break
	_pull += float(what["pull"]) * (1.0 if who == 0 else -1.0)
	if who == 0:
		_heave = what["heave"]
	else:
		_heave_other = what["heave"]


## 판의 끝을 정하는 컴퓨터인가
func _leads() -> bool:
	return not duo or here[0]


func can_take(_who: int, what: Dictionary) -> bool:
	if what.get("round") is int:
		return what["round"] <= _own + _other and (_state == "pull" or what["round"] < _own + _other)
	return _state == "pull" or not what.has("over")


func touch(_at: Vector2, kind: String) -> void:
	if kind == "down" and (not duo or not both_here()):
		press("act")


func play(delta: float) -> void:
	_heave = move_toward(_heave, 0.0, delta * 2.6)
	_heave_other = move_toward(_heave_other, 0.0, delta * 2.6)
	_drummed = move_toward(_drummed, 0.0, delta * 5.0)
	match _state:
		"pull":
			_clock += delta
			_write_notes()
			var drag: float = [0.036, 0.046, 0.055][tier] * (0.75 if easy else 1.0)
			for note: Dictionary in _notes:
				var gap := _clock - float(note["at"])
				if gap >= 0.0 and not note.get("sounded", false):
					# 북이 울릴 때마다 저쪽도 한 번씩 당긴다.
					note["sounded"] = true
					_drummed = 1.0
					Sfx.play("drum", 0.9)
					if not duo:
						_pull -= drag
						_heave_other = 0.8
				if gap > 0.16 * (1.35 if easy else 1.0):
					for who: int in range(2):
						if note["state"][who] == "":
							note["state"][who] = "miss"
							_rows[who] = 0
			_notes = _notes.filter(func(note: Dictionary) -> bool: return _clock - float(note["at"]) < 0.9)
			if _leads() and (_pull >= 1.0 or _pull <= -1.0 or (_bars >= _last_bar() and _notes.is_empty())):
				if duo:
					deed(0, {"round": _own + _other, "over": _pull})
				else:
					_end_round()
		"over":
			_wait -= delta
			if _wait <= 0.0:
				if duo and maxi(_own, _other) >= 2:
					finish_duo(-1 if _own == _other else (0 if _own > _other else 1), absi(_own - _other) <= 1)
					return
				if _own >= 2 or _other >= 2:
					finish_play(1 if _own < 2 else (3 if _other == 0 else 2))
					return
				_new_round()
	_pose(delta)


func _end_round() -> void:
	if duo and absf(_pull) < 0.04:
		# 끝까지 팽팽했다. 두 편 모두 한 판씩 얻는다
		_state = "over"
		_wait = 1.9
		_notes = []
		_own += 1
		_other += 1
		Sfx.play("good")
		pop(Say.t("비겼다!"), size * Vector2(0.5, 0.30), Ui.PAPER, 64)
		return
	var won := _pull > 0.0
	_pull = 1.0 if won else -1.0
	_state = "over"
	_wait = 1.9
	_notes = []
	if won:
		_own += 1
	else:
		_other += 1
	Sfx.play("build" if won or duo else "miss")
	if duo:
		pop(Say.t("%s 이겼어요!") % Korean.josa(seat_name(0 if won else 1), "이"), size * Vector2(0.5, 0.30), Ui.STAR, 64)
		stage.cheer_crowd()
	else:
		pop(Say.t("우리 편 승!") if won else Say.t("저쪽 편 승"), size * Vector2(0.5, 0.30), Ui.STAR if won else Ui.PAPER, 64)
	for node: Node3D in (_mine if won else _theirs):
		node.tugging = 0.0
		node.arm_pose = []
		node.cheer(1.5)


## 카메라 쪽으로 줄과 잡은 손이 보이게 선다. 줄의 반지름은 약 0.34 m다.
static func _lane(node: Node3D) -> float:
	return -maxf(1.2, node.rope_side() + 0.28)


static func _lean(node: Node3D, amount: float) -> void:
	# 짧은 팔이 발보다 뒤로 가지 않는 데까지만 젖힌다. 더 당길 때는 발을 옮긴다.
	node.tugging = amount * 0.35
	node.grasp(ROPE - node.position.y + 0.16)


func _pose(delta: float) -> void:
	_shown = lerpf(_shown, _pull, 1.0 - exp(-delta * 7.0) if delta > 0.0 else 1.0)
	var slide := -_shown * SLIDE
	var busy := _state == "pull"
	var shiver := sin(time * 34.0) * 0.05 if busy and not Settings.value("calm") else 0.0
	_rope.position = Vector3(slide + shiver, ROPE + absf(shiver) * 0.4, 0)
	_ribbon.rotation.z = -_heave * 0.3 + _heave_other * 0.3
	for side: int in range(2):
		var team: Array = _mine if side == 0 else _theirs
		var way := -1.0 if side == 0 else 1.0
		var strain := _heave if side == 0 else _heave_other
		for row: int in range(team.size()):
			var node: Node3D = team[row]
			var x: float = way * (4.6 + row * float(_gaps[side])) + slide + way * strain * 0.55
			var z := _lane(node)
			stage.put(node, x, z, x - way, z)
			if _state != "over":
				_lean(node, 0.62 + 0.5 * strain if busy else 0.5)
				node.walk_speed = 0.5 if busy and strain > 0.45 else 0.0
			else:
				node.walk_speed = 0.0
	var swing := 1.0 - _drummed
	_stick.position = Vector3(2.55, 3.3 + swing * 0.9, DRUM + 2.3 + swing * 1.1)
	_stick.rotation = Vector3(-0.35 - swing * 0.5, 0.0, 1.0 - swing * 0.3)
	_drum.scale = Vector3.ONE * 2.3 * (1.0 + 0.035 * _drummed)


func _lane_at(moment: float) -> Vector2:
	return Vector2((size.x - LANE) * 0.5 + (moment - _clock) * SPEED, size.y - 150.0)


func paint(c: Control) -> void:
	if phase != "play":
		return
	versus(c, _own, _other, 2)
	var home := _lane_at(_clock)
	var area := Rect2(home.x - 62.0, home.y - 46.0, LANE + 104.0, 92.0)
	c.draw_style_box(_pip_paper(), area)
	c.draw_line(home, Vector2(area.end.x - 22.0, home.y), Ui.PAPER_EDGE, 6.0, true)
	c.draw_circle(home, 34.0, Color(Ui.STAR, 0.35 + 0.5 * _drummed), true, -1.0, true)
	c.draw_arc(home, 34.0, 0, TAU, 48, Ui.INK, 4.0, true)
	for note: Dictionary in _notes:
		var at := _lane_at(note["at"])
		if at.x > area.end.x - 26.0 or at.x < area.position.x + 8.0:
			continue
		if duo:
			_draw_shared_note(c, at, note["state"])
			continue
		match str(note["state"][0]):
			"":
				c.draw_circle(at, 22.0, Ui.POSTBOX, true, -1.0, true)
				c.draw_circle(at, 13.0, Ui.PAPER, true, -1.0, true)
			"miss":
				c.draw_arc(at, 18.0, 0, TAU, 32, Ui.INK_SOFT, 3.0, true)
	if duo:
		for who: int in range(2):
			if is_mine(who):
				key_at(c, cap(who, "act"), stage.on_screen(seat_figure(who).position) + Vector2(0, 26.0), _drummed > 0.4)
	# 줄이 어디까지 왔는지: 가운데 띠가 왼쪽 별까지 오면 우리 편이 이긴다
	var line := Rect2((size.x - 420.0) * 0.5, 108, 420, 20)
	c.draw_style_box(_pip_paper(), line.grow(12))
	c.draw_line(Vector2(line.position.x, line.get_center().y), Vector2(line.end.x, line.get_center().y), Ui.PAPER_EDGE, 8.0, true)
	for side: int in [-1, 1]:
		c.draw_colored_polygon(Stamp.star_points(line.get_center() + Vector2(side * 210.0, 0), 13.0), Seats.INKS[(side + 1) / 2] if duo else (Ui.STAR if side < 0 else Ui.PAPER_EDGE))
	c.draw_circle(line.get_center() - Vector2(_shown * 196.0, 0), 13.0, Ui.STAR if duo else Ui.POSTBOX, true, -1.0, true)


## 둘이 함께 보는 북 표시: 왼쪽 반은 왼쪽 자리, 오른쪽 반은 오른쪽 자리의 것. 맞추면 제 반쪽이 사라진다.
func _draw_shared_note(c: Control, at: Vector2, states: Array) -> void:
	for who: int in range(2):
		var from := PI * 0.5 if who == 0 else -PI * 0.5
		if states[who] == "":
			var half := PackedVector2Array()
			for step: int in range(17):
				half.append(at + Vector2.from_angle(from + PI * step / 16.0) * 22.0)
			c.draw_colored_polygon(half, Seats.INKS[who])
		elif states[who] == "miss":
			c.draw_arc(at, 18.0, from, from + PI, 20, Ui.INK_SOFT, 3.0, true)
	if "" in states:
		c.draw_circle(at, 12.0, Ui.PAPER, true, -1.0, true)


func auto_play(_delta: float) -> void:
	for note: Dictionary in _notes:
		for who: int in range(2 if duo else 1):
			if note["state"][who] == "" and is_mine(who) and _clock >= float(note["at"]) - 0.004 and not note.has("slip%d" % who):
				if duo and rng.randf() < 0.12:
					note["slip%d" % who] = true        # 자동 놀이끼리는 가끔 놓쳐야 승부가 난다
				else:
					show_key("act", who)
					_heft(who)
				return
