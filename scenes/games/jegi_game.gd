extends "res://scenes/games/yard_sheet.gd"
## 제기차기. 세 가지 차기를 한 판씩: 땅강아지(한 발), 어지자지(두 발 번갈아), 헐랭이(발을 땅에 대지 않고 빠르게).
## 둘이 하면 나란히 서서 한꺼번에 찬다. 세 판을 더해 많이 찬 쪽이 이긴다.

const NAMES := ["땅강아지", "어지자지", "헐랭이"]
const WAYS := ["한 발로 차고 딛고, 차고 딛고!", "두 발로 번갈아 차요. 오른발, 왼발!", "발을 땅에 대지 않고 이어서 차요. 점점 빨라져요!"]
const FOOT := Vector3(1.05, 1.5, 1.9)     ## 차는 발이 닿는 자리(인형에서)
const TOY := 2.6
const OUT := 1.7                          ## 얼굴 높이에서 앞으로 나가는 거리

var _toys: Array = []
var _dolls: Array = [Node3D, Node3D]
var _games: Array = []                    ## 자리마다 Yard.Jegi
var _home: Array = [0.0, 0.0]
var _counts: Array = [[0, 0, 0], [0, 0, 0]]
var _foot: Array = [[1.0, 1.0], [1.0, 1.0]]      ## 자리마다 [떠난 발, 떨어질 발] (-1 왼쪽, 1 오른쪽)
var _lift: Array = [0.0, 0.0]             ## 차올린 다리
var _pulse: Array = [0.0, 0.0]
var _fall: Array = [Vector3.ZERO, Vector3.ZERO]
var _slips: Array = [false, false]
var _round := 0
var _state := "wait"                      ## tell → play → rest
var _clock := 0.0


## 공기가 없거나 거의 없는 곳(행성 카드의 "공기")
const NO_AIR: Array = ["sol.earth.moon", "sol.mercury", "sol.jupiter.io", "sol.jupiter.europa", "sol.pluto"]


func info() -> Dictionary:
	feel_gravity()
	return {
		"style": "stage",
		"goal": Say.t("세 가지 차기를 더해 %d번 넘게 차요.") % Yard.Jegi.goal(tier, easy),
		"how": [[["Space"], Say.t("떨어지는 제기가 발에 닿을 때 눌러요. 줄어드는 고리가 겹치는 순간이에요.")], [["←", "→"], Say.t("어지자지에서는 제기가 떨어지는 쪽의 발로 차요.")], Say.t("땅강아지, 어지자지, 헐랭이를 한 판씩 해요.")],
		"keys": [[["Space"], Say.t("차기")], [["←", "→"], Say.t("왼발, 오른발")]],
		"why_title": Say.t("제기는 왜 늘 똑바로 떨어질까요?"),
		"why": Say.t("무거운 엽전은 아래로 가려 하고, 가벼운 종이 술은 공기에 걸려 뒤처져요. 그래서 엽전 쪽이 늘 아래를 보며 떨어져요. 깃털공이 거꾸로 날지 않는 것과 같아요.") + here_words() + (" " + Say.t("이곳에는 공기가 거의 없으니, 진짜 제기라면 술이 걸릴 데가 없어서 아무렇게나 뒤집힐 거예요.") if ground in NO_AIR else ""),
		"duo": {
			"goal": Say.t("나란히 서서 차요. 세 판을 더해 많이 찬 쪽이 이겨요."),
			"how": [Say.t("제기가 발에 닿을 때 눌러요. 어지자지에서는 떨어지는 쪽의 발로 차요.")],
			"moves": [[["act"], Say.t("차기")], [["left", "right"], Say.t("왼발, 오른발")]],
			"judge": Vector2(0, -6.4),
		},
		"lines": {3: Say.t("제기가 발에 붙어 다녔어요! 이웃이 셈을 하다가 숨이 찼대요."), 2: Say.t("발끝에 제법 감이 왔어요. 조금만 더 차면 돼요!"), 1: Say.t("처음에는 누구나 세 번이에요. 고리가 겹칠 때 살짝 들어 올려요.")},
	}


func prepare() -> void:
	feel_gravity()
	if stage.crowd.is_empty():
		stage.gather(-11.0, 21.0)
	_dolls = [stage.hero, stage.guest]
	_home = [-5.2, 5.2] if duo else [-2.4, 6.0]
	_toys = []
	_games = []
	for who: int in range(_many()):
		var toy := Node3D.new()
		var shape := Clay.part("jegi", "jegi")
		shape.scale = Vector3.ONE * TOY
		toy.add_child(shape)
		stage.props.add_child(toy)
		_toys.append(toy)
		_games.append(Yard.Jegi.new().setup(tier, easy, g))
	_counts = [[0, 0, 0], [0, 0, 0]]
	_lift = [0.0, 0.0]
	_pulse = [0.0, 0.0]
	_round = 0
	_state = "tell"
	_clock = 0.0
	for who: int in range(_many()):
		_games[who].start(0)
		_foot[who] = [1.0, 1.0]
	stage.put(stage.hero, _home[0], 0.0, _home[0], 20.0)
	stage.put(stage.guest, _home[1], 0.0 if duo else -0.8, _home[1] if duo else 0.0, 20.0 if duo else 9.0)
	stage.view(Vector3(0, 7.6, 25.0), Vector3(0, 4.3, 0))
	_pose(0.0)


func _many() -> int:
	return 2 if duo else 1


func begin() -> void:
	for one: RefCounted in _games:
		one.setup(tier, easy, g)
	_start_round(0)


func _start_round(number: int) -> void:
	_round = number
	_state = "tell"
	_clock = 0.0
	for who: int in range(_many()):
		_games[who].start(number)
		_foot[who] = [1.0, 1.0]
		_slips[who] = false
	Sfx.play("count")


func press(name_: String) -> void:
	if not duo:
		_try_kick(0, name_)


func press_by(who: int, name_: String) -> void:
	_try_kick(who, name_)


func touch(at: Vector2, kind: String) -> void:
	if kind in ["down", "right"] and not (duo and both_here()):
		var name_ := "act" if _round != 1 else ("left" if at.x < size.x * 0.5 else "right")
		_try_kick(my_seat() if duo else 0, name_)


func _try_kick(who: int, name_: String) -> void:
	if _state != "play" or name_ not in ["act", "left", "right"]:
		return
	var one: RefCounted = _games[who]
	var foot: int = one.side if _round != 1 else (0 if name_ == "left" else 1)
	if _round == 1 and name_ == "act":
		return
	var gap: float = one.due_in()
	var q: float = one.press(foot)
	if q < 0.0:
		return
	if q <= 0.0:
		pop(Say.t("다른 발이에요!") if foot != one.side else (Say.t("조금 일렀어요") if gap > 0.0 else Say.t("조금 늦었어요")), _over(who), Ui.PAPER, 36)
		deed(who, {"r": _round, "drop": true})
		return
	# 잘 맞출수록 똑바로, 어긋날수록 옆으로 비껴 오른다
	var slide := clampf(float(one.x) + rng.randf_range(0.12, 0.42) * (1.15 - q) * (-1.0 if rng.randf() < 0.5 else 1.0), -0.5, 0.5)
	deed(who, {"r": _round, "kick": snappedf(q, 0.01), "to": snappedf(slide, 0.01)})


func can_take(who: int, what: Dictionary) -> bool:
	return _state == "play" and int(what["r"]) == _round and (not what.has("kick") or _games[who].due_in() < 0.3)


func do_deed(who: int, what: Dictionary) -> void:
	var one: RefCounted = _games[who]
	if what.has("again"):
		one.spared = true
		one.start(_round, true)
		one.toss()
		_foot[who] = [1.0, 1.0]
		_counts[who][_round] = 0
		return
	if what.has("drop"):
		_let_fall(who)
		one.drop()
		return
	var old := -1.0 if one.side == 0 else 1.0
	(_dolls[who] as Node3D).stride_foot = one.side
	one.kick(float(what["kick"]), float(what["to"]))
	_foot[who] = [old, -1.0 if one.side == 0 else 1.0]
	_lift[who] = 1.0
	_pulse[who] = 1.0
	_counts[who][_round] = one.count
	Sfx.play("pop", 0.7, (0.92 + one.count * 0.045) * (1.0 if who == 0 else 0.86))
	if float(what["kick"]) >= 0.98:
		Sfx.note(523.25 * pow(1.0595, [0, 2, 4, 7, 9, 12, 14, 16, 19, 21][mini(one.count - 1, 9)]), 0.3, 0.34)
	if one.state == "done":
		pop(Say.t("%d번 모두 찼어요!") % Yard.Jegi.CAP, _over(who), Ui.STAR, 50)
		Sfx.play("star")
		_dolls[who].cheer(1.3)
	elif not duo and one.count % 5 == 0:
		stage.guest.cheer(0.9)


func _let_fall(who: int) -> void:
	_fall[who] = _toy_at(who)
	Sfx.play("miss", 0.8)
	(_dolls[who] as Node3D).feel("oops", 1.4)


func play(delta: float) -> void:
	_clock += delta
	match _state:
		"tell":
			if _clock > 1.9:
				_state = "play"
				_clock = 0.0
				for one: RefCounted in _games:
					one.toss()
		"play":
			for who: int in range(_many()):
				var one: RefCounted = _games[who]
				if one.step(delta, is_mine(who)) and is_mine(who):
					# 발이 닿지 못하고 땅에 떨어졌다
					deed(who, {"r": _round, "drop": true})
				if one.state == "down" and is_mine(who) and one.left > 1.1 and one.spare():
					pop(Say.t("괜찮아요, 한 번 더!"), _over(who), Ui.PAPER, 40)
					deed(who, {"r": _round, "again": true})
			if _games.all(func(one: RefCounted) -> bool: return one.state == "done" or (one.state == "down" and not one.spare() and one.left > 0.9)):
				_state = "rest"
				_clock = 0.0
				if not duo and _counts[0][_round] >= 6:
					stage.cheer_crowd()
		"rest":
			if _clock > 0.9:
				if _round + 1 < Yard.Jegi.ROUNDS:
					_start_round(_round + 1)
				else:
					_finish()
					return
	_pose(delta)


func _sum(who: int) -> int:
	return _counts[who][0] + _counts[who][1] + _counts[who][2]


func result_tip() -> String:
	return Say.t("모두 %d번 찼어요. %d번을 차면 별 셋이에요.") % [_sum(0), Yard.Jegi.goal(tier, easy)] if _earned < 3 else ""


func _finish() -> void:
	for doll: Node3D in _dolls:
		doll.kicking = 0.0
	for who: int in range(_many()):
		_lay_down(who)
	if duo:
		var gap := _sum(0) - _sum(1)
		finish_duo(-1 if gap == 0 else (0 if gap > 0 else 1), absi(gap) <= 3)
		return
	var need := Yard.Jegi.goal(tier, easy)
	finish_play(3 if _sum(0) >= need else (2 if _sum(0) >= need * 0.6 else 1))


## 다 차면 제기를 곁에 내려놓는다. 손에 둔 채로 춤추면 제기만 공중에 남는다.
func _lay_down(who: int) -> void:
	var toy: Node3D = _toys[who]
	if toy.position.y < 0.5:
		return
	var spot := Vector3(float(_dolls[who].position.x) + (2.3 if who == 0 and not duo else (-2.3 if who == 0 else 2.3)), 0.32, 2.4)
	var down := toy.create_tween().set_parallel()
	down.tween_property(toy, "position:x", spot.x, 0.45)
	down.tween_property(toy, "position:z", spot.z, 0.45)
	down.tween_property(toy, "position:y", spot.y, 0.45).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	down.tween_property(toy, "rotation", Vector3(0, 0.6, -1.25), 0.45)


func _doll_x(who: int) -> float:
	var one: RefCounted = _games[who]
	var t := clampf(one.left / maxf(one.air, 0.01), 0.0, 1.0) if one.state == "air" else 1.0
	return float(_home[who]) + lerpf(one.from, one.x, smoothstep(0.1, 0.9, t)) * SHOW


## 제기가 있는 자리(무대 좌표). 인형은 카메라 쪽을 보고 선다.
func _toy_at(who: int) -> Vector3:
	var one: RefCounted = _games[who]
	var base := Vector3(0, 0, 0)
	match str(one.state):
		"hold":
			# 손에 들고 있다가 던져 올린다
			return _clear(Vector3(float(_home[who]) + FOOT.x, FOOT.y + _top_of(one) * 4.0 * Yard.Jegi.HAND * (1.0 - Yard.Jegi.HAND) * SHOW, FOOT.z))
		"down", "done":
			return base
	var t := clampf(one.left / one.air, 0.0, 1.3)
	var x: float = float(_home[who]) + lerpf(one.from, one.x, minf(t, 1.0)) * SHOW + lerpf(_foot[who][0], _foot[who][1], minf(t, 1.0)) * FOOT.x
	return _clear(Vector3(x, maxf(FOOT.y + one.y() * SHOW, 0.15), FOOT.z))


## 두 발로 번갈아 차면 제기가 얼굴 앞을 가로지른다. 발에서 떠오르면 조금 앞으로 나가, 주둥이가 나온 얼굴도 뚫지 않게 한다.
func _clear(at: Vector3) -> Vector3:
	return at + Vector3(0, 0, OUT * smoothstep(FOOT.y + 0.1, FOOT.y + 1.9, at.y))


func _top_of(one: RefCounted) -> float:
	var air: float = one.next_air()
	return g * air * air / 8.0


func _over(who: int) -> Vector2:
	return stage.head_of(_dolls[who]) + Vector2(0, -40)


func _pose(delta: float) -> void:
	for who: int in range(_many()):
		var one: RefCounted = _games[who]
		var doll: Node3D = _dolls[who]
		var toy: Node3D = _toys[who]
		_lift[who] = move_toward(_lift[who], 0.5 if _round == 2 and one.state == "air" and _state == "play" else 0.0, delta * 3.4)
		_pulse[who] = move_toward(_pulse[who], 0.0, delta * 4.0)
		var x := _doll_x(who)
		stage.put(doll, x, 0.0, x, 20.0)
		doll.kicking = smoothstep(0.0, 1.0, _lift[who])
		if _state == "play" and one.state == "air" and one.due_in() < 0.16:
			# 차기 직전에 그쪽 발을 먼저 들어 올린다
			doll.stride_foot = one.side
			doll.kicking = maxf(doll.kicking, 0.45)
		if one.state == "down":
			# 진짜 중력으로 떨어져 옆으로 눕는다
			var spot: Vector3 = _fall[who]
			var high := maxf(spot.y - 0.5 * g * one.left * one.left * SHOW, 0.32)
			toy.position = Vector3(spot.x + minf(one.left, 0.4) * 0.9, high, spot.z + minf(one.left, 0.4) * 0.8)
			toy.rotation.z = -1.25 * smoothstep(0.0, 0.5, one.left)
		elif one.state == "done":
			toy.position = stage.to_local(doll.global_transform * Vector3(0.86, 0.98, -0.66))
			toy.rotation = Vector3.ZERO
		else:
			toy.position = _toy_at(who)
			toy.rotation = Vector3(0, time * 3.2, sin(time * 9.0) * 0.10)
	if not duo:
		stage.put(stage.guest, _home[1], -0.8, _doll_x(0), 5.0)
		stage.guest.look(0.0, clampf((float(_toys[0].position.y) - 4.0) * 0.07, -0.3, 0.3))


func paint(c: Control) -> void:
	if phase not in ["play", "ready", "result"] or _result != null:
		return
	if duo:
		for who: int in range(2):
			cells_at(c, 26.0 + who * 84.0, _cells(who), 150.0, 76.0, Seats.INKS[who])
	else:
		cells_at(c, 26.0, _cells(0), 160.0)
	if phase != "play":
		return
	if _state == "tell":
		var middle := Vector2(size.x * 0.5, 262.0 if duo else 190.0)
		words_at(c, Say.t(NAMES[_round]), middle, 76, Ui.PAPER, "title", Ui.INK, 20)
		words_at(c, Say.t(WAYS[_round]), middle + Vector2(0, 66), 30, Ui.PAPER, "bold", Ui.INK, 12)
		return
	for who: int in range(_many()):
		var one: RefCounted = _games[who]
		if one.count > 0 and _state == "play":
			words_at(c, str(one.count), _over(who) + Vector2(0, -26), int(58 + 22 * _pulse[who]), Ui.STAR, "title", Ui.INK, 16)
		if one.state == "air" and _state == "play":
			var due: float = one.due_in()
			var foot := -1.0 if one.side == 0 else 1.0
			var middle: Vector2 = stage.on_screen(Vector3(float(_home[who]) + one.x * SHOW + foot * FOOT.x, FOOT.y - 0.3, FOOT.z))
			var name_ := "act" if _round != 1 else ("left" if one.side == 0 else "right")
			timing_ring(c, middle, due, absf(due) <= one.best(), key_name(who, name_) if is_mine(who) else "", 40.0, 0.7)


func _cells(who: int) -> Array:
	var out: Array = []
	for number: int in range(Yard.Jegi.ROUNDS):
		var seen: bool = number < _round or (number == _round and _state != "tell")
		out.append([Say.t(NAMES[number]), str(_counts[who][number]) if seen else "–", number == _round])
	var need := Yard.Jegi.goal(tier, easy)
	out.append([seat_name(who) if duo else Say.t("모두"), str(_sum(who)) if duo else "%d / %d" % [_sum(who), need], false])
	return out


func auto_play(_delta: float) -> void:
	if _state != "play":
		return
	for who: int in range(_many()):
		var one: RefCounted = _games[who]
		if not is_mine(who) or one.state != "air" or one.due_in() > 0.02:
			continue
		if duo and rng.randf() < 0.10 and not _slips[who] and one.count > 2:
			_slips[who] = true
		if _slips[who]:
			continue
		var name_ := "act" if _round != 1 else ("left" if one.side == 0 else "right")
		if duo:
			tap_by(who, name_)
		else:
			tap(name_)
