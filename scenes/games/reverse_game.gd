extends "res://scenes/games/game_sheet.gd"
## 거꾸로 놀이(금성). 이웃이 먼저 낸 손을 보고, 시키는 대로 이기거나 지거나 비긴다.
## 처음에는 '져라'만 나오고, 친해지면 세 가지가 섞이고 글자까지 거꾸로 선다.
## 사이사이에 이웃이 고개를 끄덕이거나 젓는다. 금성에서는 그 뜻도 거꾸로라 끄덕이면 '아니요', 저으면 '네'다.

const Hands := preload("res://scenes/games/hands.gd")
const Snapshot := preload("res://scenes/common/snapshot.gd")
const PROMPTS := 10
const ORDERS := {"lose": ["져라!", -1], "win": ["이겨라!", 1], "draw": ["비겨라!", 0]}
const NODS := [[3, 6, 8], [2, 5, 8], [1, 4, 6, 9]]      ## 고갯짓을 묻는 차례(0부터)
const NOD_SWING := 7.5                    ## 고갯짓의 빠르기(라디안/초)

var _hand: Node3D
var _own_hand: Node3D
var _pictures: Array = []
var _marks_now: Array = []
var _number := 0
var _order := "lose"
var _upside := false
var _state := "ask"
var _clock := 0.0
var _limit := 5.0
var _last := -1
const AGAIN := 3.2                         ## 처음 틀린 고갯짓을 천천히 다시 보여 주는 시간(초)
const PICKED := 0.5                        ## 틀린 답에 표시가 남아 있는 시간(초)
var _showed := false
var _again := false
var _missed: Array = []                    ## 마지막에 틀린 것 [시킨 말, 이웃의 손]
var _nod := -1                             ## 이번 고갯짓: 0 끄덕끄덕, 1 도리도리, -1 이번에는 손을 낸다
var _handed := false                       ## 지금 놓인 단추가 가위바위보인가


func info() -> Dictionary:
	return {
		"style": "stage",
		"goal": Say.t("거꾸로 말하는 이웃의 손과 고갯짓을 알아맞혀요."),
		"how": [[["1", "2", "3"], Say.t("가위, 바위, 보")], Say.t("'져라!'라고 하면 일부러 져야 해요. 이기면 틀린 거예요."), Say.t("금성에서는 고갯짓도 거꾸로예요. 끄덕이면 '아니요', 저으면 '네'라는 뜻이에요."), Say.t("시간이 다 되기 전에 골라요. 모두 열 번이에요.")],
		"why_title": Say.t("금성은 왜 거꾸로일까요?"),
		"why": Say.t("태양계 행성은 대부분 같은 쪽으로 돌지만, 금성은 반대로 돌아요. 그래서 금성에서는 해가 서쪽에서 떠서 동쪽으로 져요. 까닭은 아직 연구하고 있어요. 지구에도 거꾸로인 곳이 있어요. 불가리아에서는 고개를 끄덕이면 '아니요'라는 뜻이에요."),
		"lines": {3: Say.t("거꿀이보다 더 거꾸로 생각했어요!"), 2: Say.t("머리가 빙글빙글하지만 잘 해냈어요."), 1: Say.t("거꾸로 생각하기는 어려워요. 낼 손을 소리 내어 말해 보면 쉬워져요.")},
	}


func prepare() -> void:
	if stage.crowd.is_empty():
		stage.gather(-12.5, 23.0)
	stage.put(stage.hero, -9.0, 0.0, -2.0, 9.0)
	stage.put(stage.guest, 9.0, 0.0, 2.0, 9.0)
	stage.view(Vector3(0, 8.6, 27.5), Vector3(0, 5.3, 0))
	_hand = Hands.new()
	stage.props.add_child(_hand)
	_hand.setup(Vector3(3.2, 4.4, 3.5), deg_to_rad(180.0 - 16.0))
	_own_hand = Hands.new()
	stage.props.add_child(_own_hand)
	_own_hand.setup(Vector3(-3.4, 4.4, 3.5), deg_to_rad(180.0 + 16.0))
	_own_hand.visible = false
	if _pictures.is_empty():
		for shape: String in Hands.SHAPES:
			_pictures.append(Snapshot.texture(self, "hands", shape, 1.95, 0.68))


func begin() -> void:
	_marks_now = []
	_number = 0
	_last = -1
	_missed = []
	_showed = false
	_again = false
	pips(PROMPTS, _marks_now)
	_nod = -1
	_handed = false
	_ask()


func _lay_choices(hands: bool) -> void:
	if hands == _handed and is_instance_valid(_choices):
		return
	_handed = hands
	if hands:
		choices([{"words": Say.t("가위"), "icon": _pictures[0]}, {"words": Say.t("바위"), "icon": _pictures[1]}, {"words": Say.t("보"), "icon": _pictures[2]}])
	else:
		# 셈말 "네"와 번역이 겹치지 않게 느낌표를 붙여 적는다
		choices([{"words": Say.t("네!"), "size": 34, "tall": 96.0}, {"words": Say.t("아니요!"), "size": 34, "tall": 96.0}], 260.0)


func _ask() -> void:
	_again = false
	_state = "ask"
	_clock = 0.0
	_limit = [5.0, 4.0, 3.0][tier] * (1.7 if easy else 1.0) * lerpf(1.0, 0.8, _number / float(PROMPTS))
	var nods: Array = NODS[tier]
	if _number in nods:
		_ask_nod()
		return
	_nod = -1
	_lay_choices(true)
	_hand.visible = true
	stage.guest.look(0.0, 0.0)
	var shape := rng.randi() % 3
	if shape == _last:
		shape = (shape + 1 + rng.randi() % 2) % 3
	_last = shape
	_order = "lose"
	if tier >= 1 and _number >= 2:
		_order = ["lose", "win", "draw"][rng.randi() % 3]
	_upside = tier >= 2 and rng.randf() < 0.5
	_hand.rest()
	_hand.show_shape(shape)
	_hand.beat()
	_own_hand.visible = false
	for slot: int in range(3):
		mark_choice(slot, false)
	Sfx.play("pop")


## 이웃이 고개를 끄덕이거나 젓는다. 처음 물을 때는 이웃이 뜻을 한 번 일러 준다.
func _ask_nod() -> void:
	_nod = rng.randi() % 2
	_limit += 1.0
	_upside = false
	_lay_choices(false)
	_hand.visible = false
	_own_hand.visible = false
	for slot: int in range(2):
		mark_choice(slot, false)
	if _number == (NODS[tier] as Array)[0]:
		_limit += 2.0
		say(Say.t("우리는 고갯짓도 거꾸로야. 내가 뭐라고 하는 걸까?"), 3.0)
	Sfx.play("pop")


func press(name_: String) -> void:
	if _state == "ask" and _nod >= 0:
		if name_ in ["1", "2"]:
			_answer_nod(int(name_) - 1)
	elif _state == "ask" and name_ in ["1", "2", "3"]:
		_answer(int(name_) - 1)


## 0 네, 1 아니요, 시간이 다 됐으면 -1. 끄덕끄덕은 '아니요', 도리도리는 '네'다.
func _answer_nod(picked: int) -> void:
	_state = "show"
	var fast := _clock < _limit * 0.5
	_clock = 0.0
	if picked >= 0:
		mark_choice(picked)
	_score(picked == 1 - _nod, fast, picked < 0)
	if picked != 1 - _nod:
		_missed = ["nod", _nod]
		if not _showed:
			_showed = true
			_again = true
			say(Say.t("이건 '아니요'야. 천천히 다시 볼래?") if _nod == 0 else Say.t("이건 '네'야. 천천히 다시 볼래?"), AGAIN)


func _answer(picked: int) -> void:
	_state = "show"
	var fast := _clock < _limit * 0.45
	_clock = 0.0
	var right := false
	if picked >= 0:
		mark_choice(picked)
		_own_hand.visible = true
		_own_hand.rest()
		_own_hand.show_shape(picked)
		_own_hand.beat()
		right = Hands.judge(picked, _hand.shape) == ORDERS[_order][1]
	if not right:
		_missed = [_order, _hand.shape]
	_score(right, fast, picked < 0)


func _score(right: bool, fast: bool, late: bool) -> void:
	var at: Vector2 = stage.on_screen(Vector3(0, 8.4, 3))
	if right:
		_marks_now.append(2 if fast else 1)
		pop(Say.t("번개같이!") if fast else Say.t("맞았어요!"), at, Ui.STAR if fast else Ui.PAPER)
		Sfx.play("star" if fast else "good")
		stage.hero.hop(0.4)
		stage.cheer_crowd()
	else:
		_marks_now.append(-1)
		pop(Say.t("시간이 다 됐어요") if late else Say.t("앗, 거꾸로!"), at, Ui.PAPER, 44)
		Sfx.play("miss")
		stage.guest.cheer(0.8)
	pips(PROMPTS, _marks_now)


func result_tip() -> String:
	if _missed.is_empty():
		return ""
	if _missed[0] == "nod":
		return Say.t("금성에서 고개를 끄덕이면 '아니요', 좌우로 저으면 '네'예요.")
	for own: int in range(3):
		if Hands.judge(own, int(_missed[1])) == ORDERS[_missed[0]][1]:
			var names := [Say.t("가위"), Say.t("바위"), Say.t("보")]
			return Say.t("이웃의 손이 %s, 시킨 말이 '%s'이면 낼 손은 %s예요.") % [names[int(_missed[1])], Say.t(ORDERS[_missed[0]][0]), names[own]]
	return ""


func play(delta: float) -> void:
	_clock += delta
	var calm: bool = Settings.value("calm")
	_hand.update(delta, calm)
	_own_hand.update(delta, calm)
	if _nod >= 0:
		var swing := sin(_clock * NOD_SWING) if _state == "ask" else (sin(_clock * NOD_SWING * 0.5) if _again else 0.0)
		stage.guest.look(swing * 1.0 if _nod == 1 else 0.0, swing * 0.5 if _nod == 0 else 0.0)
	if _again and _clock > PICKED and is_instance_valid(_choices):
		clear_choices()
	if _state == "ask" and _clock >= _limit:
		if _nod >= 0:
			_answer_nod(-1)
		else:
			_answer(-1)
	elif _state == "show" and _clock > (AGAIN if _again else 1.0):
		_number += 1
		if _number >= PROMPTS:
			var good := _marks_now.filter(func(mark: int) -> bool: return mark > 0).size()
			finish_play(3 if good >= 9 else (2 if good >= 6 else 1))
		else:
			_ask()


## 다시 보여 주는 동안에는 답 단추를 치우고 그 자리에 적어 둔다. 눌러도 안 듣는 단추가 남아 있으면 답을 다시 고르라는 줄 안다.
func _draw_again(c: Control) -> void:
	var words := Say.t("다시 보는 중")
	var wide := Ui.font("title").get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x + 84.0
	var area := Rect2(size.x * 0.5 - wide * 0.5, size.y - 130.0, wide, 92.0)
	c.draw_style_box(_pip_paper(), area)
	words_at(c, words, area.get_center() + Vector2(0, -9), 38, Ui.INK, "title")
	var from := Vector2(area.position.x + 30.0, area.end.y - 19.0)
	var long := wide - 60.0
	c.draw_line(from, from + Vector2(long, 0), Ui.PAPER_EDGE, 5.0, true)
	c.draw_line(from, from + Vector2(long * clampf(_clock / AGAIN, 0.0, 1.0), 0), Ui.AIRBLUE, 5.0, true)


func paint(c: Control) -> void:
	if phase != "play":
		return
	if _again and _clock > PICKED:
		_draw_again(c)
	var at := Vector2(size.x * 0.5, 196)
	var area := Rect2(at - Vector2(210, 70), Vector2(420, 140))
	c.draw_style_box(_pip_paper(), area)
	if _nod >= 0:
		words_at(c, Say.t("네? 아니요?") if not _again else (Say.t("아니요!") if _nod == 0 else Say.t("네!")), at + Vector2(0, -8), 60, Ui.INK, "title", Ui.CLEAR, 0, area.size.x - 48.0)
		_draw_swing(c)
	elif _upside:
		c.draw_set_transform(at, PI, Vector2.ONE)
		words_at(c, Say.t(ORDERS[_order][0]), Vector2.ZERO, 82, Ui.INK, "title", Ui.CLEAR, 0, area.size.x - 48.0)
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		words_at(c, Say.t(ORDERS[_order][0]), at, 82, Ui.INK, "title", Ui.CLEAR, 0, area.size.x - 48.0)
	if _state == "ask":
		var left := 1.0 - _clock / _limit
		# 남은 시간만큼 타들어 가는 심지
		var from := area.position + Vector2(20, area.size.y - 14)
		var tip := from + Vector2((area.size.x - 40) * left, 0)
		c.draw_line(from, tip, Ui.WOOD_DEEP, 6.0, true)
		c.draw_dashed_line(from, tip, Ui.STAMP_PAPER, 2.0, 7.0)
		var glow := 1.0 + 0.18 * sin(time * 22.0)
		c.draw_circle(tip, 10.0 * glow, Ui.STAR, true, -1.0, true)
		c.draw_circle(tip, 5.5 * glow, Ui.POSTBOX, true, -1.0, true)


## 이웃의 머리 곁에 고갯짓의 방향을 화살표로 그려 준다. 작은 화면에서도 끄덕임과 도리질이 헷갈리지 않는다.
func _draw_swing(c: Control) -> void:
	if _state != "ask" and not _again:
		return
	var head: Vector2 = stage.head_of(stage.guest)
	var way := Vector2(0, 1) if _nod == 0 else Vector2(1, 0)
	# 도리질은 얼굴 양옆에 하나씩. 머리 위에 두면 말풍선에 가린다
	var at := head + (Vector2(150, 70) if _nod == 0 else Vector2(0, 150))
	var far := 46.0 if _nod == 0 else 200.0
	var push := way * 16.0 * sin(_clock * NOD_SWING * (0.5 if _again else 1.0))
	for side: float in [-1.0, 1.0]:
		var tip := at + way * far * side + push
		var back := tip - way * 24.0 * side
		var points := PackedVector2Array([tip, back + way.orthogonal() * 19.0, back - way.orthogonal() * 19.0])
		c.draw_polyline(points + PackedVector2Array([points[0]]), Ui.INK, 9.0, true)
		c.draw_colored_polygon(points, Ui.STAR)


func auto_play(_delta: float) -> void:
	if _nod >= 0:
		if _state == "ask" and _clock > 0.8:
			tap(str(2 - _nod))
		return
	if _state == "ask" and _clock > 0.5:
		for shape: int in range(3):
			if Hands.judge(shape, _hand.shape) == ORDERS[_order][1]:
				tap(str(shape + 1))
				return
