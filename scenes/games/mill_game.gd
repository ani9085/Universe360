extends "res://scenes/games/game_sheet.gd"
## 달방아 찧기(달). 공이는 정말로 달의 중력으로 떨어진다. 바닥에 닿는 순간에 맞춰 누르면 떡이 찰져진다.
## 어려워지면 박자마다 지구·화성·달의 중력이 섞인다. 높이 h 에서 떨어지는 시간은 √(2h/g).

const HEIGHT := 4.2                       ## 공이가 떨어지는 높이(m)
const WORLDS := {"moon": ["달", 1.624], "mars": ["화성", 3.71], "earth": ["지구", 9.8]}
const POUNDS := 12
const BOWL := 3.0
const REST_Y := 2.75                      ## 떡에 닿았을 때 공이 끝의 높이

var _pestle: Node3D
var _dough: Node3D
var _ghosts: Array = []
var _order: Array = []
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
	stage.view(Vector3(0, 9.4, 26.5), Vector3(0, 5.9, 0))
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
	_ghosts = []
	for _slot: int in range(6):
		var ghost := Clay.part("mill", "pestle")
		ghost.scale = _pestle.scale
		var mist := StandardMaterial3D.new()
		mist.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mist.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mist.albedo_color = Color(Ui.PAPER, 0.16)
		ghost.material_override = mist
		ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ghost.visible = false
		stage.props.add_child(ghost)
		_ghosts.append(ghost)
	_pestle.position.y = REST_Y


func begin() -> void:
	_order = []
	for pound: int in range(POUNDS):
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


func play(delta: float) -> void:
	_clock += delta
	match _state:
		"lift":
			# 토끼가 공이를 들어 올린다
			var t := clampf(_clock / 0.75, 0.0, 1.0)
			_pestle.position.y = REST_Y + HEIGHT * (1.0 - pow(1.0 - t, 2.0))
			if t >= 1.0 and _clock > 0.95:
				_state = "fall"
				_clock = 0.0
				_fall = sqrt(2.0 * HEIGHT / _gravity())
				if _order[_number] != "moon" or (_number > 0 and _order[_number - 1] != "moon"):
					say(Say.t("이번에는 %s 중력!") % Say.t(WORLDS[_order[_number]][0]), 1.2)
				for ghost: Node3D in _ghosts:
					ghost.visible = false
		"fall":
			var drop := minf(0.5 * _gravity() * _clock * _clock, HEIGHT)
			_pestle.position.y = REST_Y + HEIGHT - drop
			# 같은 시간 간격으로 남는 자취: 아래로 갈수록 사이가 벌어진다
			for slot: int in range(_ghosts.size()):
				var moment := _fall * (slot + 1) / (_ghosts.size() + 1.0)
				if _clock > moment and not _ghosts[slot].visible:
					_ghosts[slot].visible = true
					_ghosts[slot].position.y = REST_Y + HEIGHT - 0.5 * _gravity() * moment * moment
			if _clock >= _fall:
				_land()
		"rest":
			if _hit == 0 and _clock > _window(0):
				_judge(-1)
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
	stage.shake(0.16)
	Sfx.play("thud")


func press(name_: String) -> void:
	if name_ != "act":
		return
	if _hit != 0:
		return
	var off := INF
	if _state == "fall":
		off = _fall - _clock
	elif _state == "rest":
		off = _clock
	if off > _window(0) * 2.4:
		return        # 너무 이른 누름은 헛손질로 치지 않는다
	_judge(2 if off <= _window(1) else (1 if off <= _window(0) else -1))


func _judge(mark: int) -> void:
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
			pop(Say.t("앗, 박자가!"), at, Ui.PAPER, 40)
			Sfx.play("miss")


func _finish() -> void:
	var ratio := float(_score) / (POUNDS * 2.0)
	finish_play(3 if ratio >= 0.74 else (2 if ratio >= 0.46 else 1))


func touch(_at: Vector2, kind: String) -> void:
	if kind == "down":
		press("act")


func auto_play(_delta: float) -> void:
	if _hit == 0 and (_state == "rest" or (_state == "fall" and _fall - _clock < 0.03)):
		press("act")
