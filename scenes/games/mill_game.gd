extends "res://scenes/games/game_sheet.gd"
## 달방아 찧기(달). 공이는 정말로 달의 중력으로 떨어진다. 바닥에 닿는 순간에 맞춰 누르면 떡이 찰져진다.
## 토끼가 공이를 높이 들기도 하고 낮게 들기도 해서 박자가 달라진다. 어려워지면 지구·화성·달의 중력도 섞인다. 높이 h 에서 떨어지는 시간은 √(2h/g).
## 떡 위에는 고리가 조여 온다. 안쪽 고리에 닿는 때가 공이가 떡에 닿는 때다. 어려움이 오르면 고리가 늦게 나타난다.

const HEIGHT := 4.2                       ## 공이가 떨어지는 가장 높은 높이(m)
const LIFTS := [4.2, 2.4, 1.3]            ## 토끼가 드는 높이(m)
const CUE_FROM := [0.0, 0.45, 0.7]        ## 떨어지는 동안의 이만큼이 지나면 고리가 보인다
const WORLDS := {"moon": ["달", 1.624], "mars": ["화성", 3.71], "earth": ["지구", 9.8]}
const POUNDS := 12
const BOWL := 3.0
const REST_Y := 2.75                      ## 떡에 닿았을 때 공이 끝의 높이

var _pestle: Node3D
var _dough: Node3D
const BEATS := 6                  ## 떨어지는 동안 같은 시간 간격으로 찍는 점의 수
var _order: Array = []
var _tops: Array = []                     ## 박마다 드는 높이(m)
var _ring := 0.0                          ## 닿은 뒤 고리가 사라지기까지
var _marks_now: Array = []
var _number := 0
var _state := "lift"                      ## lift → fall → rest
var _clock := 0.0
var _fall := 1.0
var _hit := 0                             ## 이번 박의 판정(0 = 아직)
var _squash := 0.0
var _score := 0


func info() -> Dictionary:
	return {
		"style": "stage",
		"goal": Say.t("공이가 떡에 닿는 순간에 맞춰 눌러요."),
		"how": [[["Space"], Say.t("공이가 떡에 닿는 바로 그때 눌러요.")], Say.t("달에서는 물건이 지구보다 두 배 반쯤 천천히 떨어져요. 서두르지 말아요."), Say.t("열두 번 찧으면 떡이 완성돼요.")],
		"keys": [[["Space"], Say.t("찧기")]],
		"why_title": Say.t("왜 이렇게 천천히 떨어질까요?"),
		"why": Say.t("달이 끌어당기는 힘은 지구의 6분의 1이에요. 1971년 아폴로 15호의 데이비드 스콧은 달에서 망치와 깃털을 함께 떨어뜨렸고, 둘은 동시에 땅에 닿았어요."),
		"lines": {3: Say.t("떡이 비단처럼 차지게 됐어요. 토끼들이 줄을 섰어요!"), 2: Say.t("쫄깃한 떡이 됐어요. 다 같이 나눠 먹어요."), 1: Say.t("조금 울퉁불퉁하지만 맛은 좋은 떡이에요.")},
	}


func prepare() -> void:
	if stage.crowd.is_empty():
		stage.gather(-12.5, 21.0)
	stage.put(stage.hero, -6.6, 1.0, 1.5, 9.0)
	stage.put(stage.guest, 6.8, 1.0, -1.5, 9.0)
	stage.view(Vector3(0, 14.9, 27.5), Vector3(0, 5.7, 0))
	var bowl := Clay.part("mill", "bowl")
	bowl.scale = Vector3.ONE * BOWL
	stage.props.add_child(bowl)
	_dough = Clay.part("mill", "dough")
	_dough.position.y = REST_Y - 0.25
	_dough.scale = Vector3.ONE * BOWL
	stage.props.add_child(_dough)
	_pestle = Clay.part("mill", "pestle")
	_pestle.scale = Vector3.ONE * BOWL * 0.62
	stage.props.add_child(_pestle)
	_pestle.position.y = REST_Y


func begin() -> void:
	_order = []
	_tops = []
	for pound: int in range(POUNDS):
		# 처음 세 번은 같은 높이로 박자를 익힌다
		_tops.append(HEIGHT if pound < 3 else LIFTS[rng.randi() % LIFTS.size()])
		var where := "moon"
		if tier == 1 and pound >= 4 and pound % 3 == 1:
			where = "mars"
		elif tier >= 2 and pound >= 2:
			where = ["moon", "earth", "mars"][rng.randi() % 3]
		_order.append(where)
	_marks_now = []
	_number = 0
	_score = 0
	_state = "lift"
	_clock = 0.0
	_hit = 0
	pips(POUNDS, _marks_now)


func _gravity() -> float:
	return WORLDS[_order[mini(_number, POUNDS - 1)]][1]


func _top() -> float:
	return _tops[mini(_number, POUNDS - 1)]


func play(delta: float) -> void:
	_clock += delta
	_ring = move_toward(_ring, 0.0, delta * 3.2)
	match _state:
		"lift":
			# 토끼가 공이를 들어 올린다
			var t := clampf(_clock / 0.75, 0.0, 1.0)
			_pestle.position.y = REST_Y + _top() * (1.0 - pow(1.0 - t, 2.0))
			if t >= 1.0 and _clock > 0.95:
				_state = "fall"
				_clock = 0.0
				_fall = sqrt(2.0 * _top() / _gravity())
				if _order[_number] != "moon" or (_number > 0 and _order[_number - 1] != "moon"):
					say(Say.t("이번에는 %s 중력!") % Say.t(WORLDS[_order[_number]][0]), 1.2)
				elif _number > 0 and _top() < _tops[_number - 1]:
					say(Say.t("이번에는 낮게! 더 빨리 닿아."), 1.2)
				elif _number > 0 and _top() > _tops[_number - 1]:
					say(Say.t("이번에는 높이! 천천히 기다려."), 1.2)
		"fall":
			var drop := minf(0.5 * _gravity() * _clock * _clock, _top())
			_pestle.position.y = REST_Y + _top() - drop
			if _clock >= _fall:
				_land()
		"rest":
			if _hit == 0 and _clock > _window(0):
				_judge(-1, Say.t("조금 늦었어요"))
			if _clock > 0.5:
				_number += 1
				if _number >= POUNDS:
					_finish()
					return
				_state = "lift"
				_clock = 0.0
				_hit = 0
	_squash = move_toward(_squash, 0.0, delta * 3.0)
	_dough.scale = Vector3(1.0 + _squash * 0.18, 1.0 - _squash * 0.45, 1.0 + _squash * 0.18) * BOWL


## 허용 오차(초). 0 = 잘함, 1 = 아주 잘함
func _window(level: int) -> float:
	var base := 0.24 if level == 0 else 0.10
	return base * (1.6 if easy else 1.0) * [1.0, 0.9, 0.8][tier]


func _land() -> void:
	_state = "rest"
	_clock = 0.0
	_squash = 1.0
	_ring = 1.0
	stage.shake(0.16)
	Sfx.play("thud")


## 공이가 떡에 닿는 순간까지 남은 시간, 또는 닿은 뒤 지난 시간.
func _gap() -> float:
	if _state == "fall":
		return _fall - _clock
	return _clock if _state == "rest" else INF


func press(name_: String) -> void:
	if name_ != "act":
		return
	if _hit != 0:
		return
	var off := _gap()
	if off > _window(0) * 2.4:
		return        # 너무 이른 누름은 헛손질로 치지 않는다
	_judge(2 if off <= _window(1) else (1 if off <= _window(0) else -1), Say.t("조금 일렀어요") if _state == "fall" else Say.t("조금 늦었어요"))


func _judge(mark: int, sorry: String = "") -> void:
	_hit = mark
	_marks_now.append(mark)
	pips(POUNDS, _marks_now)
	var at: Vector2 = stage.on_screen(Vector3(0, 7.6, 3))
	match mark:
		2:
			_score += 2
			pop(Say.t("찰떡!"), at)
			Sfx.play("star")
			stage.cheer_crowd()
			stage.hero.hop(0.4)
		1:
			_score += 1
			pop(Say.t("쿵덕!"), at, Ui.PAPER)
			Sfx.play("good")
		_:
			pop(sorry, at, Ui.PAPER, 40)
			Sfx.play("miss")


## 공이 옆에 같은 시간 간격으로 찍히는 점. 아래로 갈수록 사이가 벌어져서, 떨어질수록 빨라지는 것이 눈에 보인다.
func _draw_beats(c: Control) -> void:
	var fade := 1.0 if _state == "fall" else clampf(1.0 - _clock / 0.45, 0.0, 1.0)
	if fade <= 0.0:
		return
	var aside: Vector3 = _pestle.position * Vector3(1, 0, 1) + Vector3(1.9, 0, 0)
	for slot: int in range(BEATS):
		var moment := _fall * (slot + 1) / (BEATS + 1.0)
		if _state == "fall" and _clock < moment:
			break
		var at: Vector2 = stage.on_screen(aside + Vector3(0, REST_Y + _top() - 0.5 * _gravity() * moment * moment, 0))
		var fresh := 1.0 if _state != "fall" else 1.0 + 0.7 * clampf(1.0 - (_clock - moment) / 0.16, 0.0, 1.0)
		c.draw_circle(at, 9.0 * fresh, Color(Ui.NIGHT, 0.5 * fade), true, -1.0, true)
		c.draw_circle(at, 6.0 * fresh, Color(Ui.PAPER, fade), true, -1.0, true)


## 떡 위의 고리. 두 고리가 겹치는 때에 누른다.
func _gold_ring() -> bool:
	# 일찍 눌러 이미 판정이 난 박에는 공이가 내려와도 다시 누르라는 빛을 내지 않는다.
	return _hit == 2 if _hit != 0 else _gap() <= _window(1)


func paint(c: Control) -> void:
	if phase != "play" or _state == "lift":
		return
	_draw_beats(c)
	var at: Vector2 = stage.on_screen(Vector3(0, REST_Y + 0.4, 0))
	var wide: float = at.distance_to(stage.on_screen(Vector3(2.5, REST_Y + 0.4, 0)))
	var flat := 0.46                       # 위에서 비스듬히 내려다본 둥근 떡
	var part := clampf(_clock / _fall, 0.0, 1.0) if _state == "fall" else 1.0
	var from: float = CUE_FROM[tier]
	var shown := smoothstep(from, from + 0.12, part) if _state == "fall" else _ring
	if shown <= 0.01:
		return
	var near := _gold_ring()
	var ink := Color(Ui.STAR if near else Ui.PAPER, shown)
	var back := Color(Ui.NIGHT, 0.5 * shown)
	for ring: Array in [[wide, 6.0], [wide * (1.0 + 2.4 * (1.0 - part)), 4.0]]:
		var points := PackedVector2Array()
		for step: int in range(65):
			points.append(at + Vector2.from_angle(TAU * step / 64.0) * Vector2(ring[0], float(ring[0]) * flat))
		c.draw_polyline(points, back, float(ring[1]) + 5.0, true)
		c.draw_polyline(points, ink, ring[1], true)


func _finish() -> void:
	var ratio := float(_score) / (POUNDS * 2.0)
	finish_play(3 if ratio >= 0.74 else (2 if ratio >= 0.46 else 1))


func touch(_at: Vector2, kind: String) -> void:
	if kind == "down":
		press("act")


func auto_play(_delta: float) -> void:
	if _hit == 0 and (_state == "rest" or (_state == "fall" and _fall - _clock < 0.03)):
		tap("act")
