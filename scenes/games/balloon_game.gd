extends "res://scenes/games/game_sheet.gd"
## 별 부풀리기(베텔기우스). 풀무로 별을 키운다. 욕심내면 펑 터진다. 이웃보다 큰 별을 남기면 그 판을 이긴다.
## 눈금은 태양계 크기다. 진짜 베텔기우스를 태양 자리에 놓으면 화성 길을 넘어 소행성대까지 온다(764 R☉ ≒ 3.55 AU).

const BodyStyle := preload("res://scenes/space/body_style.gd")
const Puffs := preload("res://scenes/common/puffs.gd")
const NEED := 3
const ORBITS: Array = [[0.39, "수성 길"], [0.72, "금성 길"], [1.0, "지구 길"], [1.52, "화성 길"], [2.77, "소행성대"], [5.2, "목성 길"]]
const TOP_SIZE := 6.0                     ## 눈금의 끝(AU)

var _mine: Dictionary = {}
var _theirs: Dictionary = {}
var _state := "wait"                      ## wait → blow → judge → next
var _clock := 0.0
var _own := 0
var _other := 0
var _early: Array = [false, false]        ## 불 차례가 되기 조금 전에 눌러 두었는가
var _downs: Array = [false, false]        ## 자리마다 지금 불고 있는가
var _pumps: Array = []                    ## [{lid, bag, stroke, puffed}]  혼자 할 때는 하나
var _sparks: Node3D
var _smoke: Node3D
var _round := 0


func info() -> Dictionary:
	return {
		"style": "stage",
		"goal": Say.t("터뜨리지 않고 이웃보다 크게 부풀려요. 세 판을 먼저 이겨요."),
		"how": [[["Space"], Say.t("누르고 있으면 별이 부풀어요.")], [["↓"], Say.t("이만하면 됐다 싶을 때 끈을 묶어요.")], Say.t("별이 부들부들 떨리면 곧 터져요. 버틸 수 있는 크기는 판마다 다르지만, 두 별은 서로 비슷해요.")],
		"keys": [[["Space"], Say.t("불기")], [["↓"], Say.t("끈 묶기")]],
		"why_title": Say.t("별도 부풀까요?"),
		"why": Say.t("나이 든 무거운 별은 속이 뜨거워지며 크게 부풀어요. 베텔기우스를 태양 자리에 놓으면 화성이 도는 길까지 삼켜요. 언젠가는 초신성으로 터지는데, 앞으로 십만 년 안쪽일 거라고 해요."),
		"duo": {
			"goal": Say.t("터뜨리지 않고 더 크게 부풀려요. 세 판을 먼저 이겨요."),
			"how": [Say.t("별이 부들부들 떨리면 곧 터져요. 버틸 수 있는 크기는 판마다 다르지만, 두 별은 서로 비슷해요.")],
			"moves": [[["act"], Say.t("누르고 있으면 불기")], [["down"], Say.t("끈 묶기")]],
			"judge": Vector2(0, -5.0),
		},
		"lines": {3: Say.t("떨리기 바로 전에 딱 멈췄어요. 숨 고르기의 달인이에요!"), 2: Say.t("아슬아슬하게 이겼어요. 부풀이가 볼을 빵빵하게 부풀렸어요."), 1: Say.t("펑! 별 가루를 뒤집어썼네요. 떨리기 시작하면 욕심을 내려놓아 봐요.")},
	}


func prepare() -> void:
	if stage.crowd.is_empty():
		stage.gather(-12.0, 26.0)
	stage.put(stage.hero, -12.6, 5.0, -6.0, -6.0)
	stage.put(stage.guest, 12.6, 5.0, 6.0, -6.0)
	stage.view(Vector3(0, 9.0, 33), Vector3(0, 6.4, 0))
	_mine = _ball(-6.4)
	_theirs = _ball(6.4)
	_pumps = [_bellows(-9.6)]
	if duo:
		_pumps.append(_bellows(9.6))
	_smoke = Puffs.new().setup(60)
	stage.props.add_child(_smoke)
	_sparks = Puffs.new().setup(120, true)
	stage.props.add_child(_sparks)
	_own = 0
	_other = 0
	_round = 0
	_state = "wait"
	_downs = [false, false]


func _bellows(x: float) -> Dictionary:
	var pump := Node3D.new()
	pump.add_child(Clay.part("bellows", "base"))
	var bag := Clay.part("bellows", "bag")
	bag.position.y = 0.24
	pump.add_child(bag)
	var lid := Clay.part("bellows", "lid")
	pump.add_child(lid)
	pump.scale = Vector3.ONE * 1.9
	pump.position = Vector3(x, 0, 6.2)
	pump.rotation.y = 0.75 * signf(x)
	stage.props.add_child(pump)
	return {"lid": lid, "bag": bag, "stroke": 0.0, "puffed": 0.0}


func _ball(x: float) -> Dictionary:
	var node := Node3D.new()
	var ball := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 48
	mesh.rings = 24
	ball.mesh = mesh
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ball.material_override = BodyStyle.face_material(Looks.of("betelgeuse.isle")["sun"])
	node.add_child(ball)
	var glow := BodyStyle.glow_quad(4.4, Color("#ff9a5c"), 0.5, 2.6)
	glow.position.z = -1.0
	node.add_child(glow)
	node.position = Vector3(x, 1.0, -1.0)
	stage.props.add_child(node)
	return {"node": node, "x": x, "size": 0.25, "shown": 0.25, "limit": 4.0, "state": "on", "goal": 0.0}


func begin() -> void:
	if duo and _pumps.size() < 2:
		_pumps.append(_bellows(9.6))
	_new_round()


func _star(who: int) -> Dictionary:
	return _mine if who == 0 else _theirs


func _new_round() -> void:
	_round += 1
	# 버티는 크기: 작게 터지는 판도, 목성 길까지 가는 판도 있다. 두 별은 거의 같은 크기까지 버틴다.
	var limit := deal.randf_range(1.3, 5.6)
	for ball: Dictionary in [_mine, _theirs]:
		ball["size"] = 0.25
		ball["state"] = "on"
		ball["node"].visible = true
		ball["limit"] = limit * deal.randf_range(0.97, 1.03)
	# 이웃은 자기 별이 떨리기 시작하는 곳을 어림한다. 친해질수록 어림이 좋아진다.
	_theirs["goal"] = float(_theirs["limit"]) * rival_goal(rng, tier, easy)
	_state = "blow"
	_clock = 0.0
	_downs = [false, false]
	say([Say.t("크게, 크게! 그래도 살살!"), Say.t("이번 별은 얼마나 버틸까?"), Say.t("후우, 후우. 숨을 골라.")][(_round - 1) % 3], 1.7)


## 이웃이 멈추려는 크기(버티는 크기의 몇 배인가). 1 을 넘으면 터뜨린다.
static func rival_goal(random: RandomNumberGenerator, level: int, gentle: bool) -> float:
	var nerve: float = [0.62, 0.74, 0.83][level] * (0.9 if gentle else 1.0)
	return clampf(random.randfn(nerve, [0.17, 0.14, 0.11][level]), 0.35, 1.08)


## 떨림이 이만큼 보이는 때의 크기(버티는 크기의 몇 배인가)
static func shake_from(level: int, gentle: bool) -> float:
	return [0.66, 0.74, 0.80][level] - (0.10 if gentle else 0.0)


func hold_names() -> Array:
	return ["act"]


func press(name_: String) -> void:
	press_by(my_seat() if duo else 0, name_)


func release(name_: String) -> void:
	if name_ == "act":
		release_by(my_seat() if duo else 0, name_)


func press_by(who: int, name_: String) -> void:
	_early[who] = name_ == "act" and _state != "blow"
	if _state != "blow" or _star(who)["state"] != "on":
		return
	if name_ == "act":
		deed(who, {"blow": true, "size": _star(who)["size"]})
	elif name_ == "down":
		deed(who, {"tie": _star(who)["size"]})


func release_by(who: int, name_: String) -> void:
	if name_ == "act":
		_early[who] = false
	if name_ == "act" and _state == "blow" and _star(who)["state"] == "on":
		deed(who, {"blow": false, "size": _star(who)["size"]})


func can_take(_who: int, _what: Dictionary) -> bool:
	return _state == "blow"


func do_deed(who: int, what: Dictionary) -> void:
	var ball := _star(who)
	if ball["state"] != "on":
		return
	if what.has("blow"):
		_downs[who] = what["blow"]
		ball["size"] = what["size"]
	elif what.has("tie"):
		ball["size"] = what["tie"]
		_tie(ball)
	elif what.has("burst"):
		ball["size"] = what["burst"]
		_burst(ball)


func touch(at: Vector2, kind: String) -> void:
	if _state != "blow" or (duo and both_here()):
		return
	if kind == "down":
		# 별을 누르고 있으면 불고, 끈 표시를 누르면 묶는다.
		if at.distance_to(_knot_spot()) < 60.0:
			press("down")
		else:
			press("act")
	elif kind == "up":
		release("act")
	elif kind == "right":
		press("down")


func _tie(ball: Dictionary) -> void:
	ball["state"] = "tied"
	_downs[0 if ball == _mine else 1] = false
	Sfx.play("rim", 0.8)
	pop(Say.t("꽉!"), stage.on_screen(_center(ball)), Ui.PAPER, 44)


func _burst(ball: Dictionary) -> void:
	ball["state"] = "burst"
	ball["node"].visible = false
	var at: Vector3 = _center(ball)
	Sfx.play("burst")
	stage.shake(0.7)
	for index: int in range(46):
		var way := Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)).normalized()
		_sparks.puff(at + way * 0.6, way * randf_range(5.0, 17.0), randf_range(0.10, 0.32), randf_range(0.6, 1.4), [Color("#ffcf6b"), Color("#ff9450"), Color("#fff3cf"), Color("#8fd0e8")][index % 4], 1.4, -5.0)
	for index: int in range(16):
		var way := Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 0.6)).normalized()
		_smoke.puff(at, way * randf_range(4.0, 8.0), randf_range(0.8, 1.7), randf_range(0.7, 1.2), Color("#f6d8c4"), 2.0, 0.6)
	pop(Say.t("펑!"), stage.on_screen(at), Ui.STAR, 84)
	var doll: Node3D = stage.hero if ball == _mine else stage.guest
	doll.set_mood("oh")
	doll.skip()


## 눈금(AU) → 무대에서의 반지름(m). 처음에는 빨리, 나중에는 천천히 커지게 보인다.
static func _radius(size_: float) -> float:
	return 0.75 + 4.6 * pow(size_ / TOP_SIZE, 0.62)


func _center(ball: Dictionary) -> Vector3:
	return Vector3(float(ball["x"]), 1.0 + _radius(ball["shown"]), -1.0)


func play(delta: float) -> void:
	_clock += delta
	match _state:
		"blow":
			for who: int in range(2 if duo else 1):
				if _early[who] and (not duo or is_mine(who)):
					press_by(who, "act")
				if _star(who)["state"] == "on" and _downs[who]:
					_star(who)["size"] += _speed(_star(who)) * delta
					_blowing(who, delta)
			if not duo and _theirs["state"] == "on":
				# 이웃은 숨을 고르며 분다
				var breath := sin(_clock * 3.1) > -0.35
				if breath:
					_theirs["size"] += _speed(_theirs) * delta * 0.92
				stage.guest.swell = move_toward(stage.guest.swell, 0.22 if breath else 0.0, delta * 0.9)
				if _theirs["size"] >= float(_theirs["goal"]) and _theirs["size"] < float(_theirs["limit"]):
					_tie(_theirs)
			for ball: Dictionary in [_mine, _theirs]:
				var who := 0 if ball == _mine else 1
				if ball["state"] == "on" and float(ball["size"]) >= float(ball["limit"]) and (not duo or is_mine(who)):
					deed(who, {"burst": ball["size"]})
			if _mine["state"] != "on" and _theirs["state"] != "on":
				_state = "judge"
				_clock = 0.0
		"judge":
			if _clock > 0.7 and _clock - delta <= 0.7:
				_judge()
			if _clock > 2.6:
				stage.hero.mood_home()
				stage.guest.mood_home()
				if duo and maxi(_own, _other) >= NEED:
					finish_duo(0 if _own >= NEED else 1, absi(_own - _other) <= 1)
					return
				if _own >= NEED or _other >= NEED:
					finish_play(1 if _own < NEED else (3 if _other <= 1 else 2))
					return
				_new_round()
	if _state != "blow":
		stage.guest.swell = move_toward(stage.guest.swell, 0.0, delta)
	_show(delta)


func _speed(ball: Dictionary) -> float:
	return (0.55 + 0.16 * float(ball["size"])) * (0.85 if easy else 1.0)


func _blowing(who: int, delta: float) -> void:
	var pump: Dictionary = _pumps[who]
	pump["puffed"] -= delta
	if pump["puffed"] <= 0.0:
		pump["puffed"] = 0.42
		pump["stroke"] = 1.0
		Sfx.play("puffing", 0.7, 1.25 - 0.09 * float(_star(who)["size"]))


func _judge() -> void:
	var a := float(_mine["size"]) if _mine["state"] == "tied" else 0.0
	var b := float(_theirs["size"]) if _theirs["state"] == "tied" else 0.0
	var at := size * Vector2(0.5, 0.24)
	if duo and a != b:
		var winner := 0 if a > b else 1
		_own += 1 - winner
		_other += winner
		Sfx.play("build")
		seat_figure(winner).cheer(1.4)
		stage.cheer_crowd()
		pop(Say.t("%s의 별이 더 커요") % seat_name(winner), at, Ui.STAR, 56)
	elif a > b:
		_own += 1
		Sfx.play("build")
		stage.hero.cheer(1.4)
		pop(Say.t("내 별이 더 커요!"), at, Ui.STAR, 56)
	elif b > a:
		_other += 1
		Sfx.play("miss")
		stage.guest.cheer(1.4)
		pop(Say.t("%s의 별이 더 커요") % str(person.get("name", Say.t("이웃"))), at, Ui.PAPER, 48)
	else:
		Sfx.play("miss")
		pop(Say.t("둘 다 펑! 다시 해요"), at, Ui.PAPER, 52)


## 얼마나 위태로운가(0 멀쩡 → 1 터지기 직전)
func _danger(ball: Dictionary) -> float:
	return smoothstep(shake_from(tier, easy), 1.0, float(ball["size"]) / float(ball["limit"]))


func _show(delta: float) -> void:
	for ball: Dictionary in [_mine, _theirs]:
		ball["shown"] = lerpf(float(ball["shown"]), float(ball["size"]), 1.0 - exp(-delta * 10.0))
		var danger := _danger(ball) if ball["state"] == "on" else 0.0
		var radius := _radius(ball["shown"])
		var wide := 1.0 + 0.045 * danger * sin(time * 38.0)
		var node: Node3D = ball["node"]
		node.scale = Vector3(radius * wide, radius * (2.0 - wide), radius * wide)
		node.position = _center(ball) + Vector3(sin(time * 47.0) * 0.13 * danger, 0.12 * sin(time * 1.8 + float(ball["x"])), 0)
	for who: int in range(_pumps.size()):
		var pump: Dictionary = _pumps[who]
		pump["stroke"] = move_toward(pump["stroke"], 0.0, delta * 2.6)
		var open: float = 0.42 + 0.58 * (1.0 - pump["stroke"]) if _state == "blow" and _downs[who] else 0.8
		pump["bag"].scale = Vector3(1, open * 0.9, 1)
		pump["lid"].position.y = 0.24 + open * 0.9
		seat_figure(who).tugging = 0.35 * pump["stroke"]


func _knot_spot(who: int = -1) -> Vector2:
	return stage.on_screen(Vector3(float(_star(who if who >= 0 else (my_seat() if duo else 0))["x"]), -0.2, 1.4)) + Vector2(0, 34)


## 별 옆 눈금: 지금 어느 행성 길까지 왔는지
func paint(c: Control) -> void:
	if phase != "play":
		return
	versus(c, _own, _other, NEED)
	for ball: Dictionary in [_mine, _theirs]:
		if ball["state"] == "burst":
			continue
		var reached := Say.t("아직 콩알만 해요")
		for orbit: Array in Say.over(ORBITS):
			if float(ball["size"]) >= orbit[0]:
				reached = Say.t("%s까지") % orbit[1]
		var top: Vector2 = stage.on_screen(_center(ball) + Vector3(0, _radius(ball["shown"]), 0)) - Vector2(0, 44)
		top.y = maxf(top.y, 134.0)
		var wide := Ui.font("bold").get_string_size(reached, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x + 36.0
		c.draw_style_box(_pip_paper(), Rect2(top - Vector2(wide * 0.5, 22), Vector2(wide, 44)))
		words_at(c, reached, top, 24)
	for who: int in range(2 if duo else 1):
		if _state != "blow" or _star(who)["state"] != "on" or not is_mine(who):
			continue
		var at := _knot_spot(who)
		if float(_star(who)["size"]) > 0.5:
			key_at(c, cap(who, "down") if duo else "↓", at, _danger(_star(who)) > 0.15 and fmod(time, 0.3) < 0.15)
		else:
			key_at(c, cap(who, "act") if duo else "Space", at, fmod(time, 0.9) < 0.45)


func auto_play(_delta: float) -> void:
	for who: int in range(2 if duo else 1):
		if _state != "blow" or _star(who)["state"] != "on" or not is_mine(who):
			continue
		if _danger(_star(who)) > (0.12 if not duo else 0.05 + 0.3 * absf(sin(_round * 2.1 + who * 1.3))):
			tap_by(who, "down")
		elif not _downs[who]:
			tap_by(who, "act")
