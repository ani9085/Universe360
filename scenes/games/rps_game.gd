extends "res://scenes/games/game_sheet.gd"
## 가위바위보(지구). 이웃은 이기면 같은 걸 또 내고, 지면 방금 진 손을 이기는 것으로 바꾼다.
## 이 버릇은 실제 실험에서 사람들에게 나타난 경향이다(Wang·Xu·Zhou 2014, Scientific Reports 4:5830).

const Hands := preload("res://scenes/games/hands.gd")
const Snapshot := preload("res://scenes/common/snapshot.gd")
const NEED := 3
const BEAT := 0.42

var _mine: Node3D
var _theirs: Node3D
var _pictures: Array = []
var _own := 0
var _other := 0
var _next := 1                ## 이웃이 다음에 낼 손
var _picked := -1
var _state := "pick"          ## pick → chant → show
var _clock := 0.0
var _beat := 0
var _losses := 0
var _rounds := 0
var _picks: Array = [-1, -1]  ## 둘이 할 때 두 자리가 고른 손. 둘 다 고를 때까지 보여 주지 않는다


func info() -> Dictionary:
	return {
		"style": "stage",
		"goal": Say.t("먼저 세 번 이겨요."),
		"how": [[["1"], Say.t("가위")], [["2"], Say.t("바위")], [["3"], Say.t("보")], Say.t("이웃에게는 버릇이 있어요. 이긴 다음과 진 다음에 무엇을 내는지 잘 봐요.")],
		"why_title": Say.t("사람에게도 버릇이 있을까요?"),
		"why": Say.t("2014년에 발표된 실험에서 대학생 360명이 가위바위보를 300판씩 했어요. 이긴 사람은 같은 것을 또 내고, 진 사람은 바꾸는 일이 많았대요. 버릇을 알아채면 다음 수가 보여요."),
		"lines": {3: Say.t("버릇을 꿰뚫어 봤네요! 우체국에서 소문난 눈썰미예요."), 2: Say.t("아슬아슬하게 이겼어요. 손에 땀이 나요!"), 1: Say.t("이번에는 졌지만 이웃의 버릇은 조금 알게 됐어요.")},
		"duo": {
			"goal": Say.t("먼저 세 번 이겨요."),
			"how": [Say.t("둘 다 고르면 한꺼번에 내요. 그때까지 무엇을 골랐는지는 비밀이에요.")],
			"moves": [[["left"], Say.t("가위")], [["down"], Say.t("바위")], [["right"], Say.t("보")]],
			"judge": Vector2(0, -4.6),
		},
	}


func prepare() -> void:
	if stage.crowd.is_empty():
		stage.gather(-12.5, 23.0)
	stage.put(stage.hero, -8.6, 0.0, -1.0, 9.0)
	stage.put(stage.guest, 8.6, 0.0, 1.0, 9.0)
	stage.view(Vector3(0, 8.6, 27.5), Vector3(0, 5.3, 0))
	_mine = Hands.new()
	stage.props.add_child(_mine)
	_mine.setup(Vector3(-3.3, 4.6, 3.5), deg_to_rad(180.0 + 16.0))
	_theirs = Hands.new()
	stage.props.add_child(_theirs)
	_theirs.setup(Vector3(3.3, 4.6, 3.5), deg_to_rad(180.0 - 16.0))
	if _pictures.is_empty():
		for shape: String in Hands.SHAPES:
			_pictures.append(Snapshot.texture(self, "hands", shape, 1.95, 0.68))


func begin() -> void:
	_own = 0
	_other = 0
	_losses = 0
	_rounds = 0
	_next = rng.randi() % 3
	_wait()


func _wait() -> void:
	_state = "pick"
	_clock = 0.0
	_picked = -1
	_picks = [-1, -1]
	if duo:
		stage.hero.mood_home()
		stage.guest.mood_home()
	for hand: Node3D in [_mine, _theirs]:
		hand.rest()
		hand.show_shape(1)
	if duo and both_here():
		return            # 한 화면을 같이 보므로 고른 것이 드러나는 단추는 두지 않는다
	choices([{"words": Say.t("가위"), "icon": _pictures[0]}, {"words": Say.t("바위"), "icon": _pictures[1]}, {"words": Say.t("보"), "icon": _pictures[2]}])


func press(name_: String) -> void:
	if duo:
		press_by(my_seat(), name_)
	elif _state == "pick" and name_ in ["1", "2", "3"]:
		_picked = int(name_) - 1
		mark_choice(_picked)
		_chant()


func press_by(who: int, name_: String) -> void:
	var shape: int = {"left": 0, "down": 1, "right": 2, "1": 0, "2": 1, "3": 2}.get(name_, -1)
	if _state == "pick" and shape >= 0 and _picks[who] < 0:
		if not both_here():
			mark_choice(shape)
		Sfx.play("tock")
		deed(who, {"pick": shape})


func can_take(who: int, _what: Dictionary) -> bool:
	return _state == "pick" and _picks[who] < 0


func do_deed(who: int, what: Dictionary) -> void:
	_picks[who] = int(what["pick"])
	seat_figure(who).hop(0.15)
	if _picks[0] >= 0 and _picks[1] >= 0:
		_chant()


func _chant() -> void:
	_state = "chant"
	_clock = 0.0
	_beat = 0


func play(delta: float) -> void:
	_clock += delta
	var calm: bool = Settings.value("calm")
	_mine.update(delta, calm)
	_theirs.update(delta, calm)
	if _state == "chant":
		if _beat < 3 and _clock >= _beat * BEAT:
			_beat += 1
			_mine.beat()
			_theirs.beat()
			Sfx.play("tock" if _beat < 3 else "pop")
			if _beat == 3:
				_reveal()
	elif _state == "show" and _clock > (1.7 if _other < NEED and _own < NEED else 1.2):
		if duo and maxi(_own, _other) >= NEED:
			finish_duo(0 if _own >= NEED else 1, absi(_own - _other) <= 1)
		elif _own >= NEED:
			finish_play(3 if _other <= 1 else 2)
		elif _other >= NEED:
			finish_play(1)
		else:
			_wait()


func _reveal() -> void:
	_state = "show"
	_clock = 0.0
	_rounds += 1
	if duo:
		_reveal_both()
		return
	var theirs := _next
	if tier == 2 and rng.randf() < 0.25:
		theirs = rng.randi() % 3
	_mine.show_shape(_picked)
	_theirs.show_shape(theirs)
	var result := Hands.judge(_picked, theirs)
	var at: Vector2 = stage.on_screen(Vector3(0, 9.2, 3))
	match result:
		1:
			_own += 1
			_mine.win()
			_theirs.lose()
			stage.hero.cheer(1.0)
			stage.guest.set_mood("sad")
			stage.cheer_crowd()
			pop(Say.t("이겼다!"), at)
			Sfx.play("friend")
			_next = Hands.beats(_picked)
			if tier < 2:
				say([Say.t("이번에는 바꿔야겠다…"), Say.t("아까운걸. 다른 걸 내야지.")][_rounds % 2])
		-1:
			_other += 1
			_losses += 1
			_theirs.win()
			_mine.lose()
			stage.guest.cheer(1.0)
			stage.guest.mood_home()
			stage.hero.set_mood("sad")
			pop(Say.t("졌다!"), at, Ui.PAPER)
			Sfx.play("miss")
			_next = theirs
			if tier < 2:
				say(Say.t("좋아, 이대로 또 갈 거야!") if _losses != 2 else Say.t("비밀인데, 나는 이기면 같은 걸 또 내."))
		_:
			_next = rng.randi() % 3
			pop(Say.t("비겼다!"), at, Ui.PAPER)
			Sfx.play("good")
			say(Say.t("어, 통했네!"))
	if result != -1:
		stage.hero.mood_home()


func _reveal_both() -> void:
	_mine.show_shape(_picks[0])
	_theirs.show_shape(_picks[1])
	var at: Vector2 = stage.on_screen(Vector3(0, 9.2, 3))
	var result := Hands.judge(_picks[0], _picks[1])
	if result == 0:
		pop(Say.t("비겼다!"), at, Ui.PAPER)
		Sfx.play("good")
		say(Say.t("어, 통했네!"))
		return
	var winner := 0 if result == 1 else 1
	_own += 1 - winner
	_other += winner
	(_mine if winner == 0 else _theirs).win()
	(_theirs if winner == 0 else _mine).lose()
	seat_figure(winner).cheer(1.0)
	seat_figure(1 - winner).set_mood("sad")
	stage.cheer_crowd()
	pop(Say.t("%s 이겼어요!") % Korean.josa(seat_name(winner), "이"), at)
	Sfx.play("friend")


func thumb_faces() -> Array:
	return _pictures


## 자리마다 손 셋과 글쇠를 늘어놓는다. 고르고 나면 무엇을 골랐는지 가린다.
func _draw_seat(c: Control, who: int) -> void:
	var step := 124.0
	var area := Rect2(40.0 if who == 0 else size.x - 40.0 - step * 3.0, size.y - 172.0, step * 3.0, 132.0)
	var under := 27.0 * Touch.grow if Touch.on or cap(who, "act") == "pad_act" else 20.0          # 글쇠 그림의 반지름
	area.size.y = 92.0 + under * 2.0
	area.position.y = size.y - 40.0 - area.size.y
	if by_finger(who):                 # 손은 엄지 단추에 그려져 있다. 고른 다음에만 그 위에 알려 준다
		if _picks[who] < 0 and is_mine(who):
			return
		area.size.y = 74.0
		area.position = Vector2(Touch.side + Touch.mm(4.0) if who == 0 else size.x - Touch.side - Touch.mm(4.0) - area.size.x, size.y - Touch.mm(21.0) - area.size.y)
	c.draw_style_box(_pip_paper(), area)
	c.draw_rect(Rect2(area.position, Vector2(area.size.x, 8)), Seats.INKS[who])
	if _picks[who] >= 0:
		words_at(c, Say.t("골랐어요!"), area.get_center() + Vector2(0, 4), 34, Ui.INK, "title", Ui.CLEAR, 0, area.size.x - 32.0)
		return
	if not is_mine(who):
		words_at(c, Say.t("고르고 있어요"), area.get_center() + Vector2(0, 4), Ui.BODY, Ui.INK_SOFT, "bold", Ui.CLEAR, 0, area.size.x - 32.0)
		return
	for shape: int in range(3):
		var middle := area.position + Vector2(step * (shape + 0.5), 0)
		c.draw_texture_rect(_pictures[shape], Rect2(middle + Vector2(-36, 12), Vector2(72, 72)), false)
		key_at(c, cap(who, ["left", "down", "right"][shape]), middle + Vector2(0, 84.0 + under))


func paint(c: Control) -> void:
	if duo and phase in ["play", "ready"]:
		for who: int in range(2):
			if both_here() or not is_mine(who):
				_draw_seat(c, who)
	if phase in ["play", "ready", "result"] and _result == null:
		versus(c, _own, _other, NEED)
	if phase == "play" and _state == "chant" and _beat > 0:
		words_at(c, [Say.t("가위"), Say.t("바위"), Say.t("보!")][_beat - 1], Vector2(size.x * 0.5, 190), 96, Ui.PAPER, "title", Ui.INK, 22)


func auto_play(_delta: float) -> void:
	if duo:
		for who: int in range(2):
			if is_mine(who) and _state == "pick" and _picks[who] < 0 and _clock > 0.4 + who * 0.2:
				tap_by(who, str(rng.randi_range(1, 3)))
	elif _state == "pick" and _clock > 0.5:
		tap(str(Hands.beats(_next) + 1))
