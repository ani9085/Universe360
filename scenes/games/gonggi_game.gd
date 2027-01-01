extends "res://scenes/games/game_sheet.gd"
## 공기놀이(천왕성). 공깃돌 다섯 알은 천왕성의 큰 달 다섯이다. 한 알을 던지고, 떠 있는 동안 바닥의 돌을 집고, 떨어지는 돌을 받는다.
## 돌은 정말로 천왕성의 중력(8.87 m/s²)으로 오르내린다. 높이 h 까지 던지면 2√(2h/g) 초 동안 떠 있다.

const STONES := [["miranda", "미란다"], ["ariel", "아리엘"], ["umbriel", "움브리엘"], ["titania", "티타니아"], ["oberon", "오베론"]]
const COURSE := [[1, 1, 1, 1], [2, 2], [3, 1], [4]]
const COUNT := ["", "한", "두", "세", "네"]
const GRAVITY := 8.87
const SIZE := 2.7
const HOME := Vector3(0, 2.6, 7.4)         ## 손이 기다리는 자리
const MAT := 0.62                          ## 조각보 위의 높이
const LOW := 2.4
const HIGH := 10.8
const FLIP := 5.6                          ## 꺾기에서 던지는 높이
const TIRED := 9                           ## 이만큼 놓치면 쉬어 간다

var _stones: Array = []                    ## [{node, name, spot, state}] state: mat | hand | air | kept
var _hand: Node3D
var _palm: Node3D
var _hand_goal := HOME
var _hand_up := 1.0                        ## 1 손바닥이 위, 0 손등이 위
var _early := false                       ## 던질 차례가 되기 조금 전에 눌러 두었는가
var _state := "spread"
var _clock := 0.0
var _level := 0
var _step := 0
var _power := 0.0
var _rise := 0.0                           ## 던져 올린 빠르기(m/s)
var _tossed := -1
var _picked: Array = []
var _reach := 0.0
var _misses := 0
var _slips := 0                            ## 이번 단에서 놓친 수
var _marks_now: Array = []
var _caught := 0
var _years := 0
var _off := INF
var _hasty := 0                            ## 집을 돌을 다 집기 전에 떨어진 횟수
var _fumbled := 0                          ## 다 집고도 받는 때를 놓친 횟수


func info() -> Dictionary:
	return {
		"style": "stage",
		"goal": Say.t("한 알을 던지고, 떨어지기 전에 바닥의 돌을 집어요."),
		"how": [[["Space"], Say.t("누르고 있으면 힘이 모여요. 떼면 돌이 올라가요.")], [["Space"], Say.t("돌이 떠 있는 동안 눌러서 바닥의 돌을 집어요.")], [["Space"], Say.t("돌이 손에 닿을 때 한 번 더 눌러 받아요.")], Say.t("높이 던질수록 집을 시간이 넉넉해요.")],
		"keys": [],
		"why_title": Say.t("공깃돌 다섯 알의 이름은 어디서 왔을까요?"),
		"why": Say.t("천왕성의 큰 달 다섯이에요. 다른 행성의 달은 신화에서 이름을 많이 빌렸는데, 천왕성의 달은 셰익스피어와 포프의 작품에서 빌렸어요. 돌이 지구보다 조금 천천히 떨어진 것도 느꼈나요? 천왕성의 중력은 지구의 열 가운데 아홉쯤이에요."),
		"lines": {3: Say.t("손이 보이지 않을 만큼 빨랐어요! 이불 마을의 공기 왕이에요."), 2: Say.t("다섯 알이 손에 착착 붙었어요. 뒹굴이들도 잠이 깼어요."), 1: Say.t("돌이 자꾸 데구루루 굴러갔죠? 뒹굴이들도 처음에는 그랬대요.")},
	}


func prepare() -> void:
	if stage.crowd.is_empty():
		stage.gather(-12.0, 22.0)
	stage.put(stage.hero, -9.0, -2.6, 1.0, 6.0)
	stage.put(stage.guest, 9.0, -2.6, -1.0, 6.0)
	stage.view(Vector3(0, 18.5, 24.6), Vector3(0, 5.3, 1.0))
	var mat := Clay.part("gonggi", "mat")
	mat.scale = Vector3.ONE * 2.0
	mat.position = Vector3(0, 0.02, 1.8)
	stage.props.add_child(mat)
	_stones = []
	for entry: Array in STONES:
		var node := Clay.part("gonggi", entry[0])
		node.scale = Vector3.ONE * SIZE
		stage.props.add_child(node)
		_stones.append({"node": node, "name": Say.t(entry[1]), "spot": Vector3.ZERO, "state": "hand"})
	_hand = Node3D.new()
	_palm = Node3D.new()
	var glove := Clay.part("hands", "paper")
	glove.scale = Vector3.ONE * 2.1
	glove.rotation.x = -PI * 0.5               # 손가락은 앞으로, 손바닥은 아래로
	glove.position = Vector3(0, 0, 1.6)
	_palm.add_child(glove)
	_hand.add_child(_palm)
	stage.props.add_child(_hand)
	_level = 0
	_step = 0
	_misses = 0
	_hasty = 0
	_fumbled = 0
	_slips = 0
	_marks_now = []
	_caught = 0
	_years = 0
	_picked = []
	_tossed = -1
	_hand.position = HOME
	_hand_goal = HOME
	_hand_up = 1.0
	_state = "spread"
	_clock = 0.0
	_scatter()
	for stone: Dictionary in _stones:
		stone["node"].position = stone["spot"]
	_turn_hand(1.0)


func begin() -> void:
	pips(COURSE.size() + 1, _marks_now)
	_announce()


## 다섯 알을 겹치지 않게 흩뿌린다.
func _scatter() -> void:
	var taken: Array = []
	for stone: Dictionary in _stones:
		var at := Vector3.ZERO
		for _try: int in range(60):
			at = Vector3(rng.randf_range(-5.4, 5.4), MAT, rng.randf_range(-2.2, 3.6))
			var free := true
			for other: Vector3 in taken:
				if other.distance_to(at) < 2.1:
					free = false
					break
			if free:
				break
		taken.append(at)
		stone["spot"] = at
		stone["state"] = "mat"
		stone["node"].rotation = Vector3(0, rng.randf() * TAU, 0)


func _announce() -> void:
	if _level < COURSE.size():
		var words := Say.t("%d단") % (_level + 1)
		if _level == 2:
			words += Say.t(". 세 알, 그다음 한 알")
		elif _level == 0:
			words += Say.t(". 한 알씩 네 번")
		else:
			words += Say.t(". %s 알을 한꺼번에") % Say.t(COUNT[_need()]) if _level == 3 else Say.t(". 두 알씩 두 번")
		goal(words)
		pop(Say.t("%d단!") % (_level + 1), size * Vector2(0.5, 0.36), Ui.STAR, 72)
	else:
		goal(Say.t("꺾기. 다섯 알을 손등으로 받아요"))
		pop(Say.t("꺾기!"), size * Vector2(0.5, 0.36), Ui.STAR, 72)


func _need() -> int:
	return COURSE[mini(_level, COURSE.size() - 1)][_step]


## 받기의 허용 오차(초)
func _window() -> float:
	return [0.20, 0.165, 0.135][tier] * (1.6 if easy else 1.0)


## 꺾기에서 이만큼 어긋날 때마다 한 알씩 놓친다(초)
func _slack() -> float:
	return [0.060, 0.050, 0.042][tier] * (1.6 if easy else 1.0)


func _flight() -> float:
	return 2.0 * _rise / GRAVITY


# ───────────────────────── 누르고 떼기 ─────────────────────────

func touch(_at: Vector2, kind: String) -> void:
	if kind == "down":
		press("act")
	elif kind == "up":
		release("act")


func hold_names() -> Array:
	return ["act"]


func press(name_: String) -> void:
	if name_ != "act":
		return
	_early = _state in ["spread", "caught", "missed"]
	match _state:
		"hold":
			_state = "charge"
			_clock = 0.0
			_power = 0.0
		"air":
			if _picked.size() < _need():
				_pick()
			else:
				_try_catch()
		"flip", "back":
			_toss_all()
		"flip_air", "back_air":
			var off := absf(_flight() - _clock)
			if _clock > _flight() - 0.42:
				_off = off
				_land_all()


func release(name_: String) -> void:
	if name_ == "act":
		_early = false
	if name_ != "act" or _state != "charge":
		return
	_state = "air"
	_clock = 0.0
	_rise = sqrt(2.0 * GRAVITY * lerpf(LOW, HIGH, _power))
	_picked = []
	_reach = 0.0
	Sfx.play("hop")


## 가장 가까운 돌로 손을 뻗는다.
func _pick() -> void:
	if _reach > 0.0:
		return
	var best := -1
	var least := INF
	for index: int in range(_stones.size()):
		if _stones[index]["state"] != "mat" or index in _picked:
			continue
		var gap: float = (_stones[index]["spot"] as Vector3).distance_to(_hand.position)
		if gap < least:
			least = gap
			best = index
	if best < 0:
		return
	_picked.append(best)
	_reach = 0.20
	_hand_goal = (_stones[best]["spot"] as Vector3) + Vector3(0, 0.9, 0.4)


func _try_catch() -> void:
	var off := _flight() - _clock
	if off > _window() * 2.4:
		return                                    # 너무 이른 누름은 헛손질로 치지 않는다
	if absf(off) <= _window():
		_catch()
	else:
		_miss()


func _catch() -> void:
	_state = "caught"
	_clock = 0.0
	Sfx.play("tock")
	Sfx.note(523.25 * pow(1.0595, [0, 4, 7, 12][mini(_step + _level, 3)]), 0.5, 0.42)
	_stones[_tossed]["state"] = "hand"
	pop(Say.t("착!"), stage.on_screen(HOME + Vector3(0, 2.2, 0)), Ui.STAR, 50)


func _miss() -> void:
	_state = "missed"
	_clock = 0.0
	_misses += 1
	if _picked.size() < _need():
		_hasty += 1
	else:
		_fumbled += 1
	_slips += 1
	Sfx.play("miss")
	pop(Say.t("데구루루…"), stage.on_screen(HOME + Vector3(0, 2.2, 0)), Ui.PAPER, 44)
	if _misses == 2:
		say(Say.t("더 높이 던져 봐. 시간이 늘어나!"), 2.4)


# ───────────────────────── 매 프레임 ─────────────────────────

func play(delta: float) -> void:
	_clock += delta
	match _state:
		"spread":
			if _clock > 0.75:
				_ready_to_throw()
		"charge":
			_power = 0.5 - 0.5 * cos(_clock * (1.9 if easy else 2.5))
		"air":
			if _reach > 0.0:
				_reach -= delta
				if _reach <= 0.0:
					_grab()
			if _clock > _flight() + _window():
				_miss()
		"caught":
			if _clock > 0.55:
				_next_step()
		"missed":
			if _clock > 1.0:
				if _misses >= TIRED:
					say(Say.t("오늘은 여기까지 하자. 재밌었어!"), 1.6)
					finish_play(1)
					return
				for index: int in _picked:
					_stones[index]["state"] = "mat"
				_ready_to_throw()
		"flip_air", "back_air":
			if _clock > _flight() + 0.42:
				_off = INF
				_land_all()
		"landed":
			if _clock > 1.0:
				_after_landing()
	_move_hand(delta)
	_move_stones(delta)


func _ready_to_throw() -> void:
	_picked = []
	_reach = 0.0
	_hand_goal = HOME
	_clock = 0.0
	if _level >= COURSE.size():
		_state = "flip"
		for stone: Dictionary in _stones:
			stone["state"] = "hand"
		return
	_state = "hold"
	# 손에 든 돌이 없으면 가장 가까운 돌을 하나 쥔다
	if _tossed < 0 or _stones[_tossed]["state"] != "hand":
		if _tossed < 0:
			_tossed = 0
			for index: int in range(_stones.size()):
				if (_stones[index]["spot"] as Vector3).distance_to(HOME) < (_stones[_tossed]["spot"] as Vector3).distance_to(HOME):
					_tossed = index
		_stones[_tossed]["state"] = "hand"
	if _early:
		press("act")


func _grab() -> void:
	var index: int = _picked[-1]
	_stones[index]["state"] = "kept"
	Sfx.play("pop")
	pop(str(_stones[index]["name"]), stage.on_screen((_stones[index]["spot"] as Vector3) + Vector3(0, 1.2, 0)), Ui.PAPER, 32)
	if _picked.size() >= _need():
		_hand_goal = HOME


func _next_step() -> void:
	_step += 1
	if _step < COURSE[_level].size():
		_ready_to_throw()
		return
	_marks_now.append(2 if _slips == 0 else 1)
	pips(COURSE.size() + 1, _marks_now)
	_slips = 0
	_step = 0
	_level += 1
	Sfx.play("good")
	stage.guest.cheer(0.9)
	_announce()
	if _level < COURSE.size():
		_scatter()
		_tossed = -1
		_state = "spread"
		_clock = 0.0
		Sfx.play("pop")
	else:
		say(Say.t("다섯 알을 모두 던져서 손등으로 받는 거야."), 2.6)
		_ready_to_throw()


# ───────────────────────── 꺾기 ─────────────────────────

func _toss_all() -> void:
	_state = "flip_air" if _state == "flip" else "back_air"
	_clock = 0.0
	_off = INF
	_rise = sqrt(2.0 * GRAVITY * FLIP)
	for stone: Dictionary in _stones:
		if stone["state"] == "hand":
			stone["state"] = "air"
			stone["fan"] = Vector3(rng.randf_range(-1.3, 1.3), 0, rng.randf_range(-0.7, 0.5))
	Sfx.play("hop")


func _land_all() -> void:
	var first := _state == "flip_air"
	var airborne: Array = []
	for index: int in range(_stones.size()):
		if _stones[index]["state"] == "air":
			airborne.append(index)
	var lost := airborne.size() if _off == INF else int(_off / (_slack() if first else _slack() * 1.6))
	_caught = maxi(airborne.size() - lost, 0)
	for slot: int in range(airborne.size()):
		var stone: Dictionary = _stones[airborne[slot]]
		if slot < _caught:
			stone["state"] = "hand"
		else:
			stone["state"] = "mat"
			stone["spot"] = Vector3(rng.randf_range(-5.0, 5.0), MAT, rng.randf_range(-1.6, 3.2))
	_state = "landed"
	_clock = 0.0
	set_meta("first", first)
	var at: Vector2 = stage.on_screen(HOME + Vector3(0, 2.4, 0))
	if _caught == 0:
		_misses += 1
		_slips += 1
		Sfx.play("miss")
		pop(Say.t("와르르…"), at, Ui.PAPER)
	elif first:
		Sfx.play("tock")
		pop(Say.t("%s 알!") % ["", Say.t("한"), Say.t("두"), Say.t("세"), Say.t("네"), Say.t("다섯")][_caught], at)
	else:
		_years = _caught
		Sfx.play("friend")
		pop(Say.t("%d년!") % _years, at, Ui.STAR, 84)
		stage.cheer_crowd()


func _after_landing() -> void:
	if _caught == 0:
		if _misses >= TIRED:
			finish_play(1)
			return
		_tossed = 0
		_ready_to_throw()
	elif get_meta("first"):
		_state = "back"
		_clock = 0.0
		say(Say.t("손등의 돌을 다시 던져서 움켜쥐어!"), 2.2)
	else:
		_marks_now.append(2 if _years >= 4 else 1)
		pips(COURSE.size() + 1, _marks_now)
		finish_play(3 if _misses <= 2 and _years >= 4 else (2 if _misses <= 5 else 1))


## 어디까지 갔고, 다음에는 무엇 하나를 바꿔 보면 되는지.
## 첫 판과 네 알 집기까지 간 판의 결과가 똑같이 적혀서 나아진 줄 몰랐다(2027-01-01, 아홉 번째 심사)
func result_tip() -> String:
	var reached := Say.t("이번에는 %d단까지 갔어요.") % (_level + 1)
	if _level >= COURSE.size():
		reached = Say.t("꺾기에서 %d년을 얻었어요.") % _years if _years > 0 else Say.t("이번에는 마지막 꺾기까지 갔어요.")
	if _earned >= 3:
		return reached
	if _years > 0:
		return Say.tight(reached + " " + (Say.t("두 번까지만 놓치면 별 셋이에요.") if _misses > 2 else Say.t("꺾기에서 네 알을 받으면 별 셋이에요.")))
	if _hasty >= _fumbled and _level < COURSE.size():
		return Say.tight(reached + " " + Say.t("다음에는 힘을 더 모아 높이 던져 봐요."))
	return Say.tight(reached + " " + Say.t("다음에는 돌이 손에 닿는 순간에 눌러 봐요."))


# ───────────────────────── 손과 돌 ─────────────────────────

func _move_hand(delta: float) -> void:
	var goal := _hand_goal
	if _state == "charge":
		goal = HOME + Vector3(0, -0.9 * _power, 0)
	elif _state == "air" and _clock < 0.12:
		goal = HOME + Vector3(0, 0.8, 0)
	_hand.position = _hand.position.lerp(goal, 1.0 - exp(-delta * 20.0))
	# 집을 때는 손바닥이 아래, 받을 때는 위. 꺾기에서는 손등이 위
	var up := 1.0
	if _state == "air" and (_reach > 0.0 or _picked.size() < _need()):
		up = 0.0 if _clock > 0.12 else 1.0
	elif _state in ["flip_air", "back"] or (_state == "landed" and get_meta("first")):
		up = 0.0
	_turn_hand(move_toward(_hand_up, up, delta * 7.0))


func _turn_hand(up: float) -> void:
	_hand_up = up
	_palm.rotation.z = PI * smoothstep(0.0, 1.0, up)


func _move_stones(delta: float) -> void:
	var soft := 1.0 - exp(-delta * 16.0)
	var slot := 0
	var kept := 0
	for index: int in range(_stones.size()):
		var stone: Dictionary = _stones[index]
		var node: Node3D = stone["node"]
		match str(stone["state"]):
			"mat":
				var spot: Vector3 = stone["spot"]
				node.position = node.position.lerp(spot, soft * 0.6)
			"kept":
				# 집은 돌은 손목 옆에 모인다
				node.position = node.position.lerp(_hand.position + Vector3(-2.3 - 0.8 * (kept % 2), -0.5 + 0.3 * (kept / 2), 1.0 - 1.1 * int(kept / 2)), soft)
				kept += 1
			"hand":
				if index == _tossed and _state in ["air", "missed"]:
					var y := HOME.y + 0.7 + _rise * _clock - 0.5 * GRAVITY * _clock * _clock
					if _state == "missed":
						y = lerpf(node.position.y, MAT, soft * 0.5)
						node.position = Vector3(lerpf(node.position.x, 2.6, soft * 0.12), y, node.position.z)
					else:
						node.position = Vector3(HOME.x, y, HOME.z - 0.4)
					node.rotation += Vector3(3.2, 1.4, 2.0) * delta * (0.4 if _state == "missed" else 1.0)
				else:
					var place_ := Vector3(0, 0.75, -0.4)
					if _level >= COURSE.size():
						var turn := TAU * slot / 5.0
						place_ = Vector3(cos(turn) * 0.95, 0.72 + 0.2 * (slot % 2), sin(turn) * 0.75 - 0.3)
					node.position = node.position.lerp(_hand.position + place_, 1.0 - exp(-delta * 30.0))
				slot += 1
			"air":
				var fan: Vector3 = stone.get("fan", Vector3.ZERO)
				var t := clampf(_clock / maxf(_flight(), 0.1), 0.0, 1.2)
				node.position = HOME + Vector3(0, 0.7 + _rise * _clock - 0.5 * GRAVITY * _clock * _clock, -0.3) + fan * sin(minf(t, 1.0) * PI) * 1.6 + fan * 0.5
				node.rotation += Vector3(3.0, 1.0 + index, 2.0) * delta


# ───────────────────────── 화면 위 그림 ─────────────────────────

func paint(c: Control) -> void:
	if phase != "play":
		return
	var at: Vector2 = stage.on_screen(HOME + Vector3(0, 0.6, 0))
	# 떨어질 때 좁아지는 고리: 안쪽 고리와 겹치는 순간이 받을 때다
	if _state in ["air", "flip_air", "back_air"]:
		var left := _flight() - _clock
		if left < 0.9 and left > -0.25 and (_state != "air" or _picked.size() >= _need()):
			c.draw_arc(at, 62.0, 0, TAU, 64, Color(Ui.PAPER, 0.95), 5.0, true)
			c.draw_arc(at, 62.0 + maxf(left, 0.0) * 190.0, 0, TAU, 72, Ui.STAR, 7.0, true)
	if _state == "charge":
		var good := [Vector2(0.10, 0.95), Vector2(0.10, 0.95), Vector2(0.28, 0.98), Vector2(0.45, 1.0), Vector2(0.62, 1.0)][_need()] as Vector2
		ruler(c, Rect2((size.x - 460.0) * 0.5, size.y - 196.0, 460, 36), _power, good, Vector2(lerpf(good.x, good.y, 0.45), good.y))
	_prompt(c)


## 지금 할 일을 글쇠와 함께 한 줄로.
func _prompt(c: Control) -> void:
	var words := ""
	match _state:
		"hold": words = Say.t("꾹 눌렀다 떼면 던져요")
		"charge": words = Say.t("떼면 던져요")
		"air": words = Say.t("바닥의 돌 집기 %d / %d") % [_picked.size(), _need()] if _picked.size() < _need() else Say.t("떨어지는 돌 받기")
		"flip": words = Say.t("다섯 알 모두 던지기")
		"flip_air": words = Say.t("손등으로 받기")
		"back": words = Say.t("손등의 돌 던지기")
		"back_air": words = Say.t("움켜쥐기")
	if words.is_empty():
		return
	var font := Ui.font("bold")
	var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	var area := Rect2((size.x - wide - 130.0) * 0.5, size.y - 96.0, wide + 130.0, 62)
	c.draw_style_box(_pip_paper(), area)
	key_at(c, "Space", Vector2(area.position.x + 58.0, area.get_center().y), _state == "charge")
	words_at(c, words, Vector2(area.position.x + 106.0 + wide * 0.5, area.get_center().y), 24)


func auto_play(_delta: float) -> void:
	match _state:
		"hold":
			if _clock > 0.15:
				tap("act")
		"charge":
			if _power > [0.3, 0.45, 0.6, 0.78, 0.94][_need()]:
				release("act")
		"air":
			if _picked.size() < _need():
				if _clock > 0.15:
					tap("act")
			elif _reach <= 0.0 and _clock > _flight() - 0.03:
				tap("act")
		"flip", "back":
			if _clock > 0.3:
				tap("act")
		"flip_air", "back_air":
			if _clock > _flight() - 0.02:
				tap("act")
