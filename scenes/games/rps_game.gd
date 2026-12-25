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


func info() -> Dictionary:
	return {
		"style": "stage",
		"goal": Say.t("먼저 세 번 이겨요."),
		"how": [[["1"], Say.t("가위")], [["2"], Say.t("바위")], [["3"], Say.t("보")], Say.t("이웃에게는 버릇이 있어요. 이긴 다음과 진 다음에 무엇을 내는지 잘 봐요.")],
		"why_title": Say.t("사람에게도 버릇이 있을까요?"),
		"why": Say.t("2014년에 발표된 실험에서 대학생 360명이 가위바위보를 300판씩 했어요. 이긴 사람은 같은 것을 또 내고, 진 사람은 바꾸는 일이 많았대요. 버릇을 알아채면 다음 수가 보여요."),
		"lines": {3: Say.t("버릇을 꿰뚫어 봤네요! 우체국에서 소문난 눈썰미예요."), 2: Say.t("아슬아슬하게 이겼어요. 손에 땀이 나요!"), 1: Say.t("이번에는 졌지만 이웃의 버릇은 조금 알게 됐어요.")},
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
	for hand: Node3D in [_mine, _theirs]:
		hand.rest()
		hand.show_shape(1)
	choices([{"words": Say.t("가위"), "icon": _pictures[0]}, {"words": Say.t("바위"), "icon": _pictures[1]}, {"words": Say.t("보"), "icon": _pictures[2]}])


func press(name_: String) -> void:
	if _state == "pick" and name_ in ["1", "2", "3"]:
		_picked = int(name_) - 1
		mark_choice(_picked)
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
		if _own >= NEED:
			finish_play(3 if _other <= 1 else 2)
		elif _other >= NEED:
			finish_play(1)
		else:
			_wait()


func _reveal() -> void:
	_state = "show"
	_clock = 0.0
	_rounds += 1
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


func paint(c: Control) -> void:
	if phase in ["play", "ready", "result"] and _result == null:
		versus(c, _own, _other, NEED)
	if phase == "play" and _state == "chant" and _beat > 0:
		words_at(c, [Say.t("가위"), Say.t("바위"), Say.t("보!")][_beat - 1], Vector2(size.x * 0.5, 190), 96, Ui.PAPER, "title", Ui.INK, 22)


func auto_play(_delta: float) -> void:
	if _state == "pick" and _clock > 0.5:
		press(str(Hands.beats(_next) + 1))
