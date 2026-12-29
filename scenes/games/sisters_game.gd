extends "res://scenes/games/game_sheet.gd"
## 일곱 자매 찾기(플레이아데스). 반짝인 아이한테서 눈을 떼지 않는다. 자리를 바꾸고 나면 어디 있는지 고른다.
## 놓치면 그 아이가 마지막으로 자리를 바꾼 데까지 되감아, 그 한 번을 천천히 다시 보여 준다.
## 맨눈에는 여섯이나 일곱이 보이지만, 이 성단의 별은 천 개가 넘는다.

const ExoLooks := preload("res://scenes/surface/exo_looks.gd")
const Figure := preload("res://scenes/characters/figure.gd")
const BodyStyle := preload("res://scenes/space/body_style.gd")
const NAMES: Array = ["알키오네", "아틀라스", "엘렉트라", "마이아", "메로페", "타이게타", "켈라이노"]
const TINTS: Array = ["#a9d274", "#b8d97a", "#9ccb7c", "#b2d68a", "#a4cf6e", "#bcdc84", "#98c778"]
const GAP := 4.15
const ROUNDS := 5
const BACK := 0.7                         ## 틀렸을 때 되감는 시간(초)
const AGAIN := 1.5                        ## 그 자리 바꾸기를 천천히 다시 보여 주는 시간(초)
const AFTER := 0.55                       ## 그 뒤에 바뀐 다른 아이들이 제자리로 가는 시간(초)

var _dolls: Array = []                    ## 처음 자리 순서의 인형 일곱
var _seats: Array = []                    ## 자리 → 인형 번호
var _targets: Array = []                  ## 찾을 인형 번호
var _state := "wait"                      ## wait → blink → swap → ask → (틀리면 back → again →) show
var _clock := 0.0
var _round := 0
var _moves: Array = []                    ## [[자리, 자리], …]
var _move := 0
var _cursor := 3
var _found: Array = []
var _wrong: Array = []
var _marks_now: Array = []
var _lights: Array = []
var _score := 0
var _lost := -1                           ## 놓친 아이(인형 번호)
var _then: Array = []                     ## 되감은 자리: 자리 → 인형 번호
var _pair: Array = []                     ## 다시 보여 줄 자리 바꾸기 [자리, 자리]


func info() -> Dictionary:
	return {
		"style": "stage",
		"goal": Say.t("반짝인 자매를 다섯 번 찾아요."),
		"how": [Say.t("한 아이가 반짝! 빛나요. 그 아이만 계속 봐요."), Say.t("자매들이 자리를 바꿔요."), [["←", "→"], Say.t("골라서")], [["Space"], Say.t("가리켜요. 아이를 바로 눌러도 돼요.")]],
		"keys": [[["←", "→"], Say.t("옮기기")], [["Space"], Say.t("가리키기")]],
		"why_title": Say.t("일곱 자매는 정말 일곱일까요?"),
		"why": Say.t("좀생이별은 플레이아데스 성단이에요. 맨눈에는 여섯이나 일곱쯤 보이지만, 함께 태어난 별이 천 개도 넘게 모여 있어요. 젊고 뜨거운 별들이라 푸르게 빛나요."),
		"lines": {3: Say.t("눈이 별보다 밝아요! 자매들이 손을 꼭 잡고 인사해요."), 2: Say.t("잘 찾았어요. 두엇은 정말 헷갈렸죠?"), 1: Say.t("자매들이 많이 닮았죠? 한 아이만 보고, 눈은 천천히 깜빡여 봐요.")},
	}


func prepare() -> void:
	for node: Node3D in stage.crowd:
		node.visible = false
	stage.put(stage.hero, -16.6, -6.5, 0.0, 6.0)
	stage.put(stage.guest, 16.6, -6.5, 0.0, 6.0)
	var bench := Clay.prop("podbench")
	bench.scale = Vector3(3.15, 2.0, 2.9)
	bench.position = Vector3(0, 0.0, -1.0)
	stage.props.add_child(bench)
	_dolls = []
	_lights = []
	_seats = []
	for number: int in range(7):
		var doll := Figure.new()
		stage.props.add_child(doll)
		doll.setup(_kind(), {"size": 2.5, "tint": TINTS[number], "seed": number * 0.7})
		doll.position = _seat(number)
		doll.rotation.y = PI
		var glow := BodyStyle.glow_quad(6.6, Color("#d6ecff"), 0.0, 2.2)
		glow.position = Vector3(0, 1.75, 0.2)
		doll.add_child(glow)
		_dolls.append(doll)
		_lights.append(glow)
		_seats.append(number)
	stage.view(Vector3(0, 11.5, 31), Vector3(0, 4.4, 0))
	_round = 0
	_score = 0
	_marks_now = []
	_state = "wait"
	_clock = 0.0


func begin() -> void:
	pips(ROUNDS, _marks_now)
	_next_round()


func _seat(slot: int) -> Vector3:
	return Vector3((slot - 3) * GAP, 1.25 + 0.05 * pow(slot - 3, 2.0), -1.0)


func _next_round() -> void:
	var twins: int = [[1, 1, 1, 1, 2], [1, 1, 1, 2, 2], [1, 1, 2, 2, 2]][tier][_round]
	_targets = []
	while _targets.size() < twins:
		var number := rng.randi() % 7
		if number not in _targets:
			_targets.append(number)
	var count: int = [4, 6, 8][tier] + _round
	_moves = []
	var last := [-1, -1]
	while _moves.size() < count:
		var a := rng.randi() % 7
		var reach := 1 + rng.randi() % (2 if _round < 2 else 4)
		var b := a + (reach if rng.randf() < 0.5 else -reach)
		if b < 0 or b > 6 or [mini(a, b), maxi(a, b)] == last:
			continue
		last = [mini(a, b), maxi(a, b)]
		_moves.append([a, b])
	_move = 0
	_found = []
	_wrong = []
	_state = "blink"
	_clock = -0.5
	for number: int in _targets:
		_dolls[number].set_mood("smile")
	say(Say.t("%s 봐!") % (Say.t("이 아이를") if twins == 1 else Say.t("이번엔 두 아이를")), 1.5)


func _swap_seconds() -> float:
	var base: float = [0.56, 0.44, 0.34][tier] * (1.35 if easy else 1.0)
	return base * (1.0 - 0.055 * _round)


func press(name_: String) -> void:
	if _state in ["back", "again"] and name_ == "act" and _clock > 0.2:
		_settle()                          # 다 봤으면 눌러서 넘긴다
	if _state != "ask":
		return
	match name_:
		"left": _cursor = posmod(_cursor - 1, 7)
		"right": _cursor = posmod(_cursor + 1, 7)
		"act": _point(_cursor)
	if name_ in ["left", "right"]:
		Sfx.play("tick", 0.5)
	elif name_.is_valid_int() and int(name_) in range(1, 8):
		_point(int(name_) - 1)


func touch(at: Vector2, kind: String) -> void:
	if _state in ["back", "again"] and kind == "down":
		press("act")
		return
	if _state != "ask":
		return
	for slot: int in range(7):
		var here: Vector2 = stage.on_screen(_seat(slot) + Vector3(0, 2.2, 0))
		if absf(here.x - at.x) < 62.0 and absf(here.y - at.y) < 130.0:
			_cursor = slot
			if kind == "down":
				_point(slot)
			return


func _point(slot: int) -> void:
	var number: int = _seats[slot]
	if number in _found or number in _wrong:
		return
	if number in _targets:
		_found.append(number)
		Sfx.play("star")
		_dolls[number].cheer(1.0)
		pop(Say.t("찾았다!"), stage.on_screen(_seat(slot) + Vector3(0, 5.6, 0)), Ui.STAR, 48)
	else:
		_wrong.append(number)
		Sfx.play("miss")
		_dolls[number].set_mood("oh")
	if _found.size() == _targets.size() or not _wrong.is_empty():
		_state = "show"
		_clock = 0.0
		var good := _wrong.is_empty()
		_score += 1 if good else 0
		_marks_now.append(2 if good else -1)
		pips(ROUNDS, _marks_now)
		if not good:
			_rewind()


## 순서대로 자리를 바꾼 다음, 이 인형이 마지막으로 움직인 것이 몇 번째인가. 한 번도 안 움직였으면 -1
static func last_move(moves: Array, seat: int) -> int:
	for index: int in range(moves.size() - 1, -1, -1):
		if seat in moves[index]:
			return index                   # 뒤에서부터 보므로 처음 만나는 것이 마지막 움직임이다
	return -1


func _rewind() -> void:
	_lost = _targets.filter(func(number: int) -> bool: return number not in _found)[0]
	var index := last_move(_moves, _seats.find(_lost))
	if index < 0:
		say(Say.t("꼼짝도 안 하고 여기 있었지!"), 1.8)
		return
	_then = _seats.duplicate()
	for back: int in range(_moves.size() - 1, index - 1, -1):
		_swap_in(_then, _moves[back])
	_pair = _moves[index]
	_state = "back"
	say(Say.t("여기서 바꿨지! 다시 봐."), BACK + AGAIN)
	Sfx.play("swap", 0.7, 0.7)


static func _swap_in(seats: Array, pair: Array) -> void:
	var kept: int = seats[pair[0]]
	seats[pair[0]] = seats[pair[1]]
	seats[pair[1]] = kept


## 되감기를 마치고 모두 지금 자리에 세운다
func _settle() -> void:
	for slot: int in range(7):
		_dolls[_seats[slot]].position = _seat(slot)
	_state = "show"
	_clock = 0.0
	Sfx.play("good", 0.6)


## 되감기: 모두 그때 자리로 → 그 한 번을 천천히 → 그 뒤의 자리 바꾸기는 한꺼번에
func _replay() -> void:
	if _state == "back":
		var t := smoothstep(0.0, 1.0, _clock / BACK)
		for slot: int in range(7):
			var number: int = _then[slot]
			_dolls[number].position = _seat(_seats.find(number)).lerp(_seat(slot), t)
		if _clock >= BACK + 0.25:
			_state = "again"
			_clock = 0.0
			Sfx.play("swap", 0.8, 0.8)
		return
	if _clock < AGAIN:
		_carry(_pair[0], _pair[1], minf(_clock / (AGAIN - 0.2), 1.0), 1.0, _then)
		_carry(_pair[1], _pair[0], minf(_clock / (AGAIN - 0.2), 1.0), -1.0, _then)
		return
	var after := _then.duplicate()
	_swap_in(after, _pair)
	if after == _seats or _clock >= AGAIN + AFTER:
		_settle()
		return
	var way := smoothstep(0.0, 1.0, (_clock - AGAIN) / AFTER)
	for slot: int in range(7):
		var number: int = after[slot]
		_dolls[number].position = _seat(slot).lerp(_seat(_seats.find(number)), way)


func play(delta: float) -> void:
	_clock += delta
	match _state:
		"blink":
			if _clock >= 0.0 and _clock - delta < 0.0:
				Sfx.play("star", 0.8)
			if _clock > (1.7 if not easy else 2.3):
				_state = "swap"
				_clock = 0.0
				Sfx.play("swap")
		"swap":
			var pace := _swap_seconds()
			var t := minf(_clock / pace, 1.0)
			var pair: Array = _moves[_move]
			_carry(pair[0], pair[1], t, 1.0)
			_carry(pair[1], pair[0], t, -1.0)
			if t >= 1.0:
				_swap_in(_seats, pair)
				_move += 1
				_clock = -0.05
				if _move >= _moves.size():
					_state = "ask"
					_clock = 0.0
					say(Say.t("누구였지?") if _targets.size() == 1 else Say.t("두 아이를 다 찾아 봐."), 1.6)
				else:
					Sfx.play("swap", 0.8, randf_range(0.9, 1.15))
		"back", "again":
			_replay()
		"show":
			if _clock > 1.8:
				for doll: Node3D in _dolls:
					doll.mood_home()
				_round += 1
				if _round >= ROUNDS:
					finish_play(3 if _score >= ROUNDS else (2 if _score >= 3 else 1))
					return
				_next_round()
	_shine(delta)


## 두 아이가 반원을 그리며 앞뒤로 엇갈린다.
func _carry(from: int, to: int, t: float, side: float, seats: Array = _seats) -> void:
	var smooth := smoothstep(0.0, 1.0, maxf(t, 0.0))
	var a := _seat(from)
	var b := _seat(to)
	var doll: Node3D = _dolls[seats[from]]
	# 나란히 선 자매들과 몸이 겹치지 않게 넉넉히 앞뒤로 비켜 돈다
	doll.position = a.lerp(b, smooth) + Vector3(0, sin(smooth * PI) * 0.8, pow(maxf(sin(smooth * PI), 0.0), 0.6) * side * 3.9)


func _shine(delta: float) -> void:
	for number: int in range(7):
		var on := 0.0
		if number in _targets:
			if _state == "blink" and _clock > 0.0:
				on = 0.65 + 0.35 * sin(_clock * 11.0)
			elif _state == "show" or (_state in ["back", "again"] and number == _lost):
				on = 1.0
		if number in _found:
			on = 1.0
		var glow: MeshInstance3D = _lights[number]
		var now := lerpf(float(glow.get_meta("on", 0.0)), on, 1.0 - exp(-delta * 9.0))
		glow.set_meta("on", now)
		glow.visible = now > 0.02
		(glow.material_override as ShaderMaterial).set_shader_parameter("strength", now * 1.1)


func paint(c: Control) -> void:
	if phase != "play":
		return
	if (_state == "blink" and _clock > 0.0) or _state in ["back", "again"]:
		# 머리 위에서 톡톡 튀는 별. 빛 번짐만으로는 누구인지 헷갈릴 수 있다.
		for number: int in (_targets if _state == "blink" else [_lost]):
			var head: Vector2 = stage.on_screen(_dolls[number].position + Vector3(0, 6.0, 0))
			for spark: int in range(3):
				var beat := sin(_clock * 9.0 + spark * 1.3)
				c.draw_colored_polygon(Stamp.star_points(head + Vector2((spark - 1) * 34.0, -8.0 - 10.0 * absf(beat) - (14.0 if spark == 1 else 0.0)), 14.0 if spark == 1 else 10.0), Ui.STAR)
	if _state == "ask":
		var at: Vector2 = stage.on_screen(_seat(_cursor) + Vector3(0, 5.4, 0)) + Vector2(0, 6.0 * sin(time * 5.0))
		c.draw_colored_polygon(PackedVector2Array([at + Vector2(-24, -30), at + Vector2(24, -30), at + Vector2(0, 8)]), Ui.POSTBOX)
		c.draw_polyline(PackedVector2Array([at + Vector2(-24, -30), at + Vector2(24, -30), at + Vector2(0, 8), at + Vector2(-24, -30)]), Ui.INK, 3.0, true)
	elif _state == "show":
		# 찾은 자매의 이름표
		for number: int in _targets:
			var slot := _seats.find(number)
			var spot: Vector2 = stage.on_screen(_seat(slot) + Vector3(0, -0.6, 2.0)) + Vector2(0, 30)
			var wide := Ui.font("bold").get_string_size(Say.t(NAMES[number]), HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x + 36.0
			c.draw_style_box(_pip_paper(), Rect2(spot - Vector2(wide * 0.5, 22), Vector2(wide, 44)))
			words_at(c, Say.t(NAMES[number]), spot, 24)


func auto_play(_delta: float) -> void:
	if _state == "ask" and _clock > 0.15:
		for number: int in _targets:
			if number not in _found:
				show_key("act")
				_point(_seats.find(number))
				return


## 놀이에 나오는 아이들. 외계행성에서는 그곳 이웃을 닮았다.
func _kind() -> String:
	return ExoLooks.folk(place, 0, 1.0)[0] if _main.session.worlds.is_exo(place) else "seedling"
