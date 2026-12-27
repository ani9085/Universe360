extends "res://scenes/games/game_sheet.gd"
## 거꾸로 놀이(금성). 이웃이 먼저 낸 손을 보고, 시키는 대로 이기거나 지거나 비긴다.
## 처음에는 '져라'만 나오고, 친해지면 세 가지가 섞이고 글자까지 거꾸로 선다.

const Hands := preload("res://scenes/games/hands.gd")
const Snapshot := preload("res://scenes/common/snapshot.gd")
const PROMPTS := 10
const ORDERS := {"lose": ["져라!", -1], "win": ["이겨라!", 1], "draw": ["비겨라!", 0]}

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
var _missed: Array = []                    ## 마지막에 틀린 것 [시킨 말, 이웃의 손]


func info() -> Dictionary:
	return {
		"style": "stage",
		"goal": Say.t("이웃이 낸 손을 보고, 시키는 대로 내요."),
		"how": [[["1", "2", "3"], Say.t("가위, 바위, 보")], Say.t("'져라!'라고 하면 일부러 져야 해요. 이기면 틀린 거예요."), Say.t("시간이 다 되기 전에 골라요. 모두 열 번이에요.")],
		"why_title": Say.t("금성은 왜 거꾸로일까요?"),
		"why": Say.t("태양계 행성은 대부분 같은 쪽으로 돌지만, 금성은 반대로 돌아요. 그래서 금성에서는 해가 서쪽에서 떠서 동쪽으로 져요. 까닭은 아직 연구하고 있어요."),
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
	pips(PROMPTS, _marks_now)
	choices([{"words": Say.t("가위"), "icon": _pictures[0]}, {"words": Say.t("바위"), "icon": _pictures[1]}, {"words": Say.t("보"), "icon": _pictures[2]}])
	_ask()


func _ask() -> void:
	_state = "ask"
	_clock = 0.0
	_limit = [5.0, 4.0, 3.0][tier] * (1.7 if easy else 1.0) * lerpf(1.0, 0.8, _number / float(PROMPTS))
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


func press(name_: String) -> void:
	if _state == "ask" and name_ in ["1", "2", "3"]:
		_answer(int(name_) - 1)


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
	var at: Vector2 = stage.on_screen(Vector3(0, 8.4, 3))
	if right:
		_marks_now.append(2 if fast else 1)
		pop(Say.t("번개같이!") if fast else Say.t("맞았어요!"), at, Ui.STAR if fast else Ui.PAPER)
		Sfx.play("star" if fast else "good")
		stage.hero.hop(0.4)
		stage.cheer_crowd()
	else:
		_marks_now.append(-1)
		_missed = [_order, _hand.shape]
		pop(Say.t("시간이 다 됐어요") if picked < 0 else Say.t("앗, 거꾸로!"), at, Ui.PAPER, 44)
		Sfx.play("miss")
		stage.guest.cheer(0.8)
	pips(PROMPTS, _marks_now)


func result_tip() -> String:
	if _missed.is_empty():
		return ""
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
	if _state == "ask" and _clock >= _limit:
		_answer(-1)
	elif _state == "show" and _clock > 1.0:
		_number += 1
		if _number >= PROMPTS:
			var good := _marks_now.filter(func(mark: int) -> bool: return mark > 0).size()
			finish_play(3 if good >= 9 else (2 if good >= 6 else 1))
		else:
			_ask()


func paint(c: Control) -> void:
	if phase != "play":
		return
	var at := Vector2(size.x * 0.5, 196)
	var area := Rect2(at - Vector2(210, 70), Vector2(420, 140))
	c.draw_style_box(_pip_paper(), area)
	if _upside:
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


func auto_play(_delta: float) -> void:
	if _state == "ask" and _clock > 0.5:
		for shape: int in range(3):
			if Hands.judge(shape, _hand.shape) == ORDERS[_order][1]:
				tap(str(shape + 1))
				return
