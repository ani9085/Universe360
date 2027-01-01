extends "res://scenes/games/yard_sheet.gd"
## 투호. 꾹 눌러 힘을 모았다가 떼면 화살이 진짜 중력으로 포물선을 그린다. 항아리 입은 한 점, 목에 달린 귀는 두 점.

const Way := preload("res://scenes/games/tuho_way.gd")

const HAND_X := -6.6                      ## 화살이 손을 떠나는 자리
const LANE := 1.9
const BENCH := Vector2(-13.2, 0.2)        ## 둘이 할 때 차례를 기다리는 자리. 던지는 친구에게 가리지 않게 왼쪽으로 비켜선다
const JAR := 2.45
const DART := 1.65
const LEAST := 0.75                       ## 날아가는 시간은 이 사이로 보여 준다(초)
const MOST := 1.9

var _jar: Node3D
var _jar_x := 0.0
var _from_x := 0.0
var _dart: Node3D
var _released := Vector3.ZERO
var _state := "ready"                     ## ready → draw(힘 모으기) → fly → stay
var _clock := 0.0
var _power := 0.0
var _last_power: Array = [-1.0, -1.0]
var _turn := 0
var _thrown := 0                          ## 지금까지 던진 화살(둘이 할 때는 둘을 더해)
var _points: Array = [0, 0]
var _marks_: Array = [[], []]
var _speed := 0.0
var _pace := 1.0
var _verdict: Dictionary = {}
var _way: RefCounted                      ## 날아가는 화살의 길
var _fallen: Array = []                   ## 무대에 누운 화살
var _arm := 0.0
var _held: Array = [false, false]         ## 누르고 있는가. 일찍 눌러도 화살이 준비되면 바로 힘이 모인다
var _step: Array = [0.0, 1.0]             ## 자리마다 0 던지는 자리 … 1 기다리는 자리


func info() -> Dictionary:
	feel_gravity()
	return {
		"style": "stage",
		"goal": Say.t("화살 여덟 개로 %d점을 모아요.") % Yard.Tuho.GOALS[tier],
		"how": [[["Space"], Say.t("꾹 누르고 있으면 힘이 차고, 떼면 던져요.")], Say.t("점선은 화살이 날아갈 길이에요. 항아리 입으로 내려앉을 때 손을 떼요."), Say.t("항아리 입에 들어가면 1점, 목에 달린 귀에 걸리면 2점이에요.")],
		"keys": [[["Space"], Say.t("꾹 눌렀다 떼기")]],
		"why_title": Say.t("화살은 왜 둥근 길로 날까요?"),
		"why": Say.t("던진 화살은 앞으로 가면서 아래로도 떨어져요. 두 움직임이 더해지면 둥근 길이 되는데, 포물선이라고 불러요. 중력이 약한 별에서는 살살 던져야 같은 자리에 떨어져요.") + here_words(),
		"duo": {
			"goal": Say.t("번갈아 다섯 개씩 던져 점수가 많은 쪽이 이겨요."),
			"how": [Say.t("꾹 누르고 있으면 힘이 차고, 떼면 던져요. 항아리 입은 1점, 목에 달린 귀는 2점이에요.")],
			"moves": [[["act"], Say.t("꾹 눌렀다 떼기")]],
			"judge": Vector2(7.4, -5.0),
		},
		"lines": {3: Say.t("항아리가 화살로 가득 찼어요! 잔치에 불려 다니겠는걸요."), 2: Say.t("항아리가 자꾸 화살을 부르는 것 같죠? 조금만 더요!"), 1: Say.t("멀리 간 화살과 못 미친 화살 사이에 답이 있어요. 지난번 힘을 보고 맞춰 봐요.")},
	}


func prepare() -> void:
	feel_gravity()
	if stage.crowd.is_empty():
		# 오른쪽 진행자와 구경꾼 사이에 두 사람의 모자가 들어갈 자리를 둔다.
		stage.gather(-14.6, 21.0)
	_jar = Clay.part("tuho", "jar")
	_jar.scale = Vector3.ONE * JAR
	stage.props.add_child(_jar)
	_turn = first if duo else 0
	_thrown = 0
	_points = [0, 0]
	_marks_ = [[], []]
	_last_power = [-1.0, -1.0]
	_fallen = []
	_jar_x = HAND_X + _far() * SHOW
	_from_x = _jar_x
	_step = [0.0, 1.0] if _turn == 0 else [1.0, 0.0]
	stage.put(stage.hero, HAND_X - 1.3, LANE, 6.0, LANE + 3.0)
	if not duo:
		stage.put(stage.guest, 7.4, -3.4, -3.0, 6.0)
	var middle := -2.2 if duo else -0.8
	stage.view(Vector3(middle, 7.8, 24.5), Vector3(middle, 3.9, 0))
	_state = "ready"
	_clock = 0.0
	_take_dart()
	_pose()


func _shots() -> int:
	return Yard.Tuho.DUO_SPOTS.size() * 2 if duo else Yard.Tuho.SPOTS.size()


## 이번 화살의 거리(m)
func _far() -> float:
	if duo:
		return Yard.Tuho.DUO_SPOTS[mini(_thrown / 2, Yard.Tuho.DUO_SPOTS.size() - 1)]
	return Yard.Tuho.SPOTS[mini(_thrown, Yard.Tuho.SPOTS.size() - 1)]


func _take_dart() -> void:
	_dart = Node3D.new()
	var shape := Clay.part("tuho", "red" if _turn == 0 else "blue")
	shape.scale = Vector3.ONE * DART
	shape.rotation.y = -PI * 0.5            # 촉이 +x 를 본다
	_dart.add_child(shape)
	stage.props.add_child(_dart)


func begin() -> void:
	_turn = first if duo else 0
	_step = [0.0, 1.0] if _turn == 0 else [1.0, 0.0]
	if is_instance_valid(_dart):
		_dart.queue_free()
	_take_dart()
	_state = "ready"
	_clock = 0.0
	_held = [false, false]
	_pose()


func hold_names() -> Array:
	return ["act"]


func press(name_: String) -> void:
	if name_ == "act" and (not duo or not both_here()):
		_draw_back(my_seat() if duo else 0)


func release(name_: String) -> void:
	if name_ == "act" and (not duo or not both_here()):
		_let_fly(my_seat() if duo else 0)


func press_by(who: int, name_: String) -> void:
	if name_ == "act":
		_draw_back(who)


func release_by(who: int, name_: String) -> void:
	if name_ == "act":
		_let_fly(who)


func touch(_at: Vector2, kind: String) -> void:
	var who := _turn if duo else 0
	if is_mine(who):
		if kind == "down":
			_draw_back(who)
		elif kind == "up":
			_let_fly(who)


func _draw_back(who: int) -> void:
	_held[who] = true
	if _state == "ready" and who == _turn and is_mine(who) and absf(_from_x - _jar_x) < 0.05:
		_state = "draw"
		_clock = 0.0
		_power = 0.0
		Sfx.play("tick", 0.6)


func _let_fly(who: int) -> void:
	_held[who] = false
	if _state != "draw" or who != _turn or not is_mine(who):
		return
	if _clock < 0.12:
		# 톡 건드린 것은 던진 것으로 치지 않는다
		_state = "ready"
		pop(Say.t("꾹 누르고 있어요"), _over(), Ui.PAPER, 38)
		return
	deed(who, {"power": snappedf(_power, 0.002), "n": _thrown})


func can_take(who: int, what: Dictionary) -> bool:
	return who == _turn and _state in ["ready", "draw"] and int(what["n"]) == _thrown and absf(_from_x - _jar_x) < 0.05


func do_deed(who: int, what: Dictionary) -> void:
	_power = clampf(float(what["power"]), 0.0, 1.0)
	_last_power[who] = _power
	_speed = Yard.Tuho.speed_of(_power, g)
	var off: float = Yard.Tuho.reach(_speed, g) - _far()
	_verdict = Yard.Tuho.judge(off, tier if not duo else 0, easy)
	var long: float = Yard.Tuho.flight(_speed, g)
	_pace = Yard.pace(long, LEAST, MOST)
	_state = "fly"
	_released = _dart.position
	_clock = 0.0
	_way = Way.new().setup(_far(), _speed, g, _verdict, _thrown, LANE, _pace)
	_arm = 1.0
	Sfx.play("whoosh", 0.7, 1.2)


func _over() -> Vector2:
	return stage.head_of(seat_figure(_turn)) + Vector2(0, -50)


func _charge() -> float:
	return Yard.Tuho.CHARGE * (1.25 if easy else 1.0)


func play(delta: float) -> void:
	_clock += delta
	_from_x = move_toward(_from_x, _jar_x, delta * 7.0)
	match _state:
		"ready":
			if _held[_turn]:
				_draw_back(_turn)
		"draw":
			_power = pingpong(_clock / _charge(), 1.0)
		"fly":
			_fly()
		"stay":
			_put_dart(_way.after(_clock))
			if _clock > maxf(1.0, _way.rest_time + 0.3):
				_next()
				return
	_pose()


## 점선도 실제 화살도 손에서 출발한다. 항아리에 닿는지 재기 시작하는 40% 전에 원래 길에 맞춘다.
static func _from_hand(start: Vector3, portion: float) -> Vector3:
	var origin := Vector3(HAND_X, Yard.Tuho.HAND * Way.SHOW, LANE)
	var offset := (start - origin) * (1.0 - smoothstep(0.0, 0.40, portion))
	# 뺨을 지나칠 때까지는 옆으로 꺾지 않는다.
	offset.z = (start.z - origin.z) * (1.0 - smoothstep(0.21, 0.40, portion))
	return offset


func _fly() -> void:
	var t := _clock * _pace
	if t < _way.touch:
		_put_dart(_way.fly(t).translated(_from_hand(_released, t / _way.long)))
	else:
		_settle()


## 화살을 놓는다. 길은 항아리 바닥을 원점으로 셈한다
func _put_dart(at: Transform3D) -> void:
	_dart.transform = at.translated(Vector3(_jar_x, 0, 0))


## 다음 화살은 빠르면 1초 뒤에 든다. 치켜든 손이 내려올 동안 0.3초를 비워 둔다.
static func _celebrate(doll: Node3D, again: bool) -> void:
	doll.cheer(0.7 if again else 1.1)


## 촉이 닿았다. 들어간 화살은 이제부터 미끄러져 내려가고, 빗나간 화살은 튕겨 눕는다
func _settle() -> void:
	_state = "stay"
	_clock = 0.0
	_put_dart(_way.after(0.0))
	var points: int = _verdict["points"]
	_points[_turn] += points
	_marks_[_turn].append(points if points > 0 else -1)
	var at: Vector2 = stage.on_screen(Vector3(_jar_x, 6.2, 0))
	if points > 0:
		Sfx.play("rim", 0.9)
		Sfx.play("star" if points > 1 else "good", 0.7)
		pop(Say.t("귀에 걸렸다! 2점") if points > 1 else Say.t("쏙!"), at, Ui.STAR, 64 if points > 1 else 54)
		_celebrate(seat_figure(_turn), not duo and _thrown + 1 < _shots())
		if points > 1:
			stage.cheer_crowd()
	else:
		Sfx.play("glass" if _way.glass else "thud", 0.8 if _way.glass else 0.5)
		pop(Say.t("조금 짧았어요") if float(_verdict["spot"]) < 0.0 else Say.t("조금 길었어요"), at, Ui.PAPER, 40)
		seat_figure(_turn).feel("oops", 1.2)


func _next() -> void:
	_put_dart(_way.after(9.0))
	if _way.hit:
		_dart.reparent(_jar)                # 항아리가 옮겨 갈 때 같이 간다
	else:
		_fallen.append(_dart)
	_thrown += 1
	if _thrown >= _shots():
		for who: int in range(2):
			seat_figure(who).arm_pose = []
		if duo:
			var gap: int = _points[0] - _points[1]
			finish_duo(-1 if gap == 0 else (0 if gap > 0 else 1), absi(gap) <= 1)
			return
		var need: int = Yard.Tuho.GOALS[tier]
		finish_play(3 if _points[0] >= need else (2 if _points[0] >= need * 0.6 else 1))
		return
	if duo:
		_turn = 1 - _turn
	if not duo and _thrown == 4:
		say(Say.t("항아리를 옮길게. 이번엔 다른 힘으로 던져 봐!"), 2.4)
	_jar_x = HAND_X + _far() * SHOW
	if absf(_jar_x - _from_x) > 0.05:
		Sfx.play("stone", 0.6)
		_tidy()
	_state = "ready"
	_clock = 0.0
	_take_dart()
	_pose()


## 항아리가 지나갈 자리에 누운 화살을 치운다
func result_tip() -> String:
	return Say.t("모두 %d점이에요. %d점이면 별 셋이에요.") % [_points[0], Yard.Tuho.GOALS[tier]] if _earned < 3 else ""


func _tidy() -> void:
	for dart: Node3D in _fallen:
		var gone := dart.create_tween()
		gone.tween_property(dart, "scale", Vector3.ONE * 0.01, 0.25)
		gone.tween_callback(dart.queue_free)
	_fallen = []


## 두 자리 사이에서 서로를 통과하지 않게 반원씩 돈다. 던지려는 쪽이 앞길을 쓴다.
static func _spot(step: float, coming: bool) -> Vector2:
	var line := Vector2(HAND_X - 1.3, LANE)
	var middle := (line + BENCH) * 0.5
	var arc := PI * smoothstep(0.0, 1.0, step)
	return middle + (line - middle).rotated(arc if coming else -arc)


func _pose() -> void:
	_jar.position = Vector3(_from_x, 0, 0)
	_arm = move_toward(_arm, 0.0, get_process_delta_time() * 1.4)
	var doll: Node3D = seat_figure(_turn)
	for who: int in range(2 if duo else 1):
		var one: Node3D = seat_figure(who)
		if duo:
			var before: float = _step[who]
			_step[who] = move_toward(before, 0.0 if who == _turn else 1.0, get_process_delta_time() * 2.6)
			var spot := _spot(_step[who], who == _turn)
			stage.put(one, spot.x, spot.y, 6.0, spot.y + 3.0)
			one.walk_speed = 1.0 if _step[who] != before else 0.0
		if who != _turn or _state == "stay":
			one.arm_pose = []
		elif _state == "draw":
			one.arm_pose = [Vector3(1.1 + 0.4 * _power, 0, 0.09), Vector3(-0.2, 0, -0.5)]
		elif _state == "ready":
			one.arm_pose = [Vector3(1.05, 0, 0.09), Vector3.ZERO]
		else:
			one.arm_pose = [Vector3(1.9 * _arm, 0, -0.2), Vector3(-0.2, 0, -0.5)]
	if _state in ["ready", "draw"] and is_instance_valid(_dart):
		_dart.position = stage.to_local(doll.hand_point())
		_dart.rotation = Vector3(0, 0, lerpf(0.25, Yard.Tuho.RISE * 0.8, 1.0 if _state == "draw" else 0.0))


func paint(c: Control) -> void:
	if phase not in ["play", "ready", "result"] or _result != null:
		return
	if duo:
		_draw_score(c)
	else:
		_draw_darts(c)
	if phase != "play":
		return
	if duo and _state in ["ready", "draw"]:
		turn_tag(c, _turn)
	if _state == "draw":
		_draw_way(c)
		# 지난번에 던진 힘을 작은 세모로 남겨 두면 다음 힘을 맞추기 쉽다
		var area := Rect2((size.x - 520.0) * 0.5, size.y - 176.0, 520, 40)
		ruler(c, area, _power, Vector2.ZERO, Vector2.ZERO)
		if _last_power[_turn] >= 0.0:
			var x := area.position.x + area.size.x * float(_last_power[_turn])
			c.draw_colored_polygon(PackedVector2Array([Vector2(x - 11, area.end.y + 26), Vector2(x + 11, area.end.y + 26), Vector2(x, area.end.y + 8)]), Ui.AIRBLUE)
			words_at(c, Say.t("지난번"), Vector2(x, area.end.y + 42.0), Ui.SMALL, Ui.PAPER, "bold", Ui.INK, 8)
	elif _state == "ready" and _clock > 0.5 and is_mine(_turn):
		key_at(c, key_name(_turn, "act"), _over() + Vector2(0, 8), fmod(time, 0.9) < 0.45)
	var words: Array = [Say.t("항아리까지 %s") % meters_of(_far())]
	if _state == "fly":
		words.append(pace_words(_pace))
	slip(c, words)


## 화살이 날아갈 길을 점선으로. 어려울수록 앞부분만 보인다
func _draw_way(c: Control) -> void:
	var speed: float = Yard.Tuho.speed_of(_power, g)
	var long: float = Yard.Tuho.flight(speed, g) * (1.0 if easy else [0.80, 0.62, 0.45][tier])
	var way := Way.new().aim(_far(), speed, g, LANE)
	var edge: float = stage.shape_of(seat_figure(_turn)).end.x
	for step: int in range(1, 17):
		var t := long * step / 16.0
		var at: Vector2 = stage.on_screen(way.point(t) + Vector3(_jar_x, 0, 0) + _from_hand(_dart.position, t / way.long))
		if at.x < edge:
			continue     # 점선을 눈 위에 덧그리지 않는다
		c.draw_circle(at, 7.5, Ui.INK, true, -1.0, true)
		c.draw_circle(at, 5.0, Ui.STAR if step % 2 == 0 else Ui.PAPER, true, -1.0, true)


func _draw_darts(c: Control) -> void:
	var need: int = Yard.Tuho.GOALS[tier]
	var step := 40.0
	var words := Say.t("%d / %d점") % [_points[0], need]
	var wide := Ui.font("bold").get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
	var area := Rect2((c.size.x - step * 8 - wide - 70.0) * 0.5, 30, step * 8 + wide + 70.0, 60)
	c.draw_style_box(_pip_paper(), area)
	for slot: int in range(8):
		_draw_mark(c, Vector2(area.position.x + 20.0 + step * (slot + 0.5), area.get_center().y), _marks_[0][slot] if slot < _marks_[0].size() else 0, Seats.INKS[0])
	words_at(c, words, Vector2(area.end.x - wide * 0.5 - 22.0, area.get_center().y), 30)


## 화살 하나: 아직이면 빈 살, 들어갔으면 색을 칠하고, 귀에 걸렸으면 별
func _draw_mark(c: Control, at: Vector2, mark: int, color: Color) -> void:
	match mark:
		2:
			thing_at(c, "star", at, 38.0)
		-1:
			c.draw_line(at + Vector2(-7, -7), at + Vector2(7, 7), Ui.INK_SOFT, 4.5, true)
			c.draw_line(at + Vector2(7, -7), at + Vector2(-7, 7), Ui.INK_SOFT, 4.5, true)
		_:
			var ink_ := color if mark == 1 else Ui.PAPER_EDGE
			c.draw_line(at + Vector2(-8, 13), at + Vector2(6, -9), ink_, 5.0, true)
			c.draw_colored_polygon(PackedVector2Array([at + Vector2(11, -17), at + Vector2(10, -4), at + Vector2(0, -10)]), ink_)


func _draw_score(c: Control) -> void:
	var half := 300.0
	var area := Rect2(c.size.x * 0.5 - half, 26, half * 2.0, 72)
	c.draw_style_box(_pip_paper(), area)
	seat_edges(c, area)
	c.draw_line(Vector2(c.size.x * 0.5, area.position.y + 12), Vector2(c.size.x * 0.5, area.end.y - 12), Ui.PAPER_EDGE, 2.0)
	for who: int in range(2):
		var from := area.position.x + 22.0 + who * half
		words_at(c, seat_name(who), Vector2(from + 46.0, area.get_center().y - 1.0), Ui.BODY, Ui.INK, "bold", Ui.CLEAR, 0, 90.0)
		for slot: int in range(5):
			_draw_mark(c, Vector2(from + 112.0 + slot * 28.0, area.get_center().y), _marks_[who][slot] if slot < _marks_[who].size() else 0, Seats.INKS[who])
		words_at(c, str(_points[who]), Vector2(from + half - 48.0, area.get_center().y - 1.0), 36)


func auto_play(_delta: float) -> void:
	if not is_mine(_turn):
		return
	if _state == "ready" and _clock > 0.5 and absf(_from_x - _jar_x) < 0.05:
		show_key("act", _turn)
		_draw_back(_turn)
	elif _state == "draw":
		show_key("act", _turn)
		var miss: float = 0.0 if not duo else [0.0, 0.05, -0.012, 0.0, -0.06][(_thrown * 3 + _turn) % 5]
		if _power >= Yard.Tuho.power_for(_far(), g) + miss - 0.006:
			_let_fly(_turn)
