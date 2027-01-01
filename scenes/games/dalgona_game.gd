extends "res://scenes/games/game_sheet.gd"
## 달고나 뽑기(이오). 바늘로 모양의 선을 따라 긋는다. 목성이 이오를 주무를 때는 땅이 흔들리므로 바늘을 떼야 한다.
## 마우스는 선을 직접 따라 긋고, 글쇠는 누르는 동안 바늘이 선을 따라간다(모서리에서는 떼었다 다시 누른다).



const CENTER := Vector2(540, 350)
const RADIUS := 304.0
const STEP := 6.0
const CANDY := Color("#d8922f")
const CANDY_LIGHT := Color("#edb556")
const CANDY_DARK := Color("#a4611a")
const CUT := Color("#5a3110")
const SHAPES := {"circle": "동그라미", "triangle": "세모", "star": "별", "umbrella": "우산"}

var _shape := "circle"
var _path := PackedVector2Array()          ## 촘촘히 나눈 닫힌 선
var _corner := PackedByteArray()
var _done := PackedByteArray()
var _left := 0
var _needle := CENTER
var _pressing := false                      ## 마우스로 긋는 중
var _speed := 0.0
var _walk := 0.0                            ## 글쇠로 그을 때 바늘이 있는 자리
var _hold := 0.0
var _parked := -1                           ## 바늘이 멈춰 선 모서리
var _cracks: Array = []                     ## 그림: 한 번 삐끗할 때마다 두 갈래 [점들…]
var _slips := 0                             ## 삐끗한 횟수
var _crack_rest := 0.0
var _limit := 4
var _quake := "calm"                        ## calm → warn → shake
var _clock := 0.0
var _next := 4.0
var _state := "carve"                       ## carve → out / broken
var _pits: Array = []
var _bits: Array = []


func info() -> Dictionary:
	return {
		"style": "board",
		"goal": Say.t("선을 따라 살살 그어서 모양을 떼어 내요."),
		"how": [Say.t("마우스를 누른 채 선을 따라 그어요. 선을 벗어나거나 너무 빠르면 금이 가요."), [["Space"], Say.t("누르고 있으면 바늘이 선을 따라가요. 모서리에서는 뗐다가 다시 눌러요.")], Say.t("땅이 흔들릴 때는 바늘을 떼요.")],
		"keys": [[[Say.t("마우스")], Say.t("선 따라 긋기")], [["Space"], Say.t("누르는 동안 긋기")]],
		"why_title": Say.t("이오의 땅은 왜 흔들릴까요?"),
		"why": Say.t("이오는 목성에 아주 가까이서 돌아요. 목성과 이웃 달들이 번갈아 당기는 바람에 땅이 100미터까지 부풀었다 꺼지고, 그 힘으로 속이 뜨거워져 화산이 뿜어 나와요."),
		"lines": {3: Say.t("금 하나 없이 떼어 냈어요! 달고니들이 숨도 못 쉬고 봤어요."), 2: Say.t("금은 갔지만 모양은 온전해요."), 1: Say.t("부서졌네요. 그래도 달고나는 맛있어요.")},
	}


## 부서졌을 때만. 별 하나여도 지난번보다 얼마나 더 떼었는지 보인다
func result_tip() -> String:
	if _state != "broken" or _path.is_empty():
		return ""
	return Say.t("모양의 %d%%까지 떼어 냈어요.") % int(100.0 * (1.0 - float(_left) / _path.size()))


func prepare() -> void:
	sit_beside_board()
	if _pits.is_empty():
		for _count: int in range(70):
			var way := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * (RADIUS - 24.0)
			_pits.append([way, rng.randf_range(2.0, 7.0)])


func begin() -> void:
	_shape = [["circle", "triangle"][rng.randi() % 2], "star", "umbrella"][tier]
	goal(Say.t("%s 모양을 떼어 내요.") % Say.t(SHAPES[_shape]))
	_make_path(_outline(_shape))
	_left = _path.size()
	_limit = [4, 4, 3][tier] + (2 if easy else 0)
	_cracks = []
	_slips = 0
	_bits = []
	_state = "carve"
	_quake = "calm"
	_clock = 0.0
	_next = 4.0
	_walk = 0.0
	_hold = 0.0
	_parked = -1
	_pressing = false
	_speed = 0.0
	_needle = CENTER + _path[0]
	_show_marks()


func _show_marks() -> void:
	var marks: Array = []
	for _count: int in range(_slips):
		marks.append(-1)
	pips(_limit, marks, "%d%%" % int(round(100.0 * (1.0 - float(_left) / _path.size()))))


# ── 모양 ──

func _outline(shape: String) -> PackedVector2Array:
	var points := PackedVector2Array()
	match shape:
		"circle":
			for turn: int in range(96):
				points.append(Vector2.from_angle(-PI / 2 + TAU * turn / 96.0) * 172.0)
		"triangle":
			for turn: int in range(3):
				points.append(Vector2.from_angle(-PI / 2 + TAU * turn / 3.0) * 214.0 + Vector2(0, 34))
		"star":
			points = Stamp.star_points(Vector2(0, 12), 224.0, 0.5)
		"umbrella":
			for turn: int in range(33):
				points.append(Vector2(0, -6) + Vector2.from_angle(PI + PI * turn / 32.0) * Vector2(204.0, 178.0))
			for scallop: int in [3, 2]:
				_scallop(points, scallop)
			points.append(Vector2(11, -14))
			points.append(Vector2(11, 142))
			for turn: int in range(1, 13):
				points.append(Vector2(-24, 142) + Vector2.from_angle(PI * turn / 12.0) * 35.0)
			for turn: int in range(12, -1, -1):
				points.append(Vector2(-24, 142) + Vector2.from_angle(PI * turn / 12.0) * 13.0)
			points.append(Vector2(-11, -14))
			for scallop: int in [1, 0]:
				_scallop(points, scallop)
			points.remove_at(points.size() - 1)
	return points


## 우산 아랫단의 물결 하나(오른쪽에서 왼쪽으로). number 는 왼쪽부터 0~3
func _scallop(points: PackedVector2Array, number: int) -> void:
	var from := -204.0 + 102.0 * (number + 1)
	for turn: int in range(1, 9):
		var t := turn / 8.0
		var x := from - 102.0 * t
		if absf(x) < 11.0:
			continue
		points.append(Vector2(x, -6.0 - sin(t * PI) * 26.0))


func _make_path(outline_: PackedVector2Array) -> void:
	_path = PackedVector2Array()
	_corner = PackedByteArray()
	var count := outline_.size()
	for index_: int in range(count):
		var from := outline_[index_]
		var to := outline_[(index_ + 1) % count]
		var before := outline_[(index_ + count - 1) % count]
		var parts := maxi(int(round(from.distance_to(to) / STEP)), 1)
		var bend := absf((from - before).angle_to(to - from))
		for part: int in range(parts):
			_path.append(from.lerp(to, part / float(parts)))
			_corner.append(1 if part == 0 and bend > 0.62 and index_ > 0 else 0)
	_done = PackedByteArray()
	_done.resize(_path.size())


# ── 놀이 ──

func play(delta: float) -> void:
	_clock += delta
	if _state != "carve":
		for bit: Array in _bits:
			bit[0] += bit[1] * delta
			bit[1] = (bit[1] as Vector2) * exp(-delta * 2.0) + Vector2(0, 200.0 * delta)
			bit[2] += bit[3] * delta
		if _clock > 1.3:
			finish_play(1 if _state == "broken" else (3 if _slips == 0 else 2))
		return
	_crack_rest = maxf(_crack_rest - delta, 0.0)
	_shake_ground(delta)
	if held.has("act"):
		_walk_needle(delta)
	else:
		_hold = 0.0
		if _parked >= 0:
			_walk = _parked + 1.0
			_parked = -1
	_speed = lerpf(_speed, 0.0, 1.0 - exp(-delta * 6.0))
	if _left <= int(_path.size() * 0.02):
		_state = "out"
		_clock = 0.0
		Sfx.play("friend")
		stage.guest.cheer(1.2)
		stage.cheer_crowd()


func _shake_ground(delta: float) -> void:
	_next -= delta
	match _quake:
		"calm":
			if _next <= 0.0:
				_quake = "warn"
				_next = 1.0 * (1.4 if easy else 1.0)
				Sfx.play("tock")
				say(Say.t("온다! 바늘 떼!"), 1.6)
		"warn":
			if _next <= 0.0:
				_quake = "shake"
				_next = 1.1
				stage.shake(0.3)
				Sfx.play("thud")
		"shake":
			if held.has("act") or _pressing:
				_crack(Say.t("흔들려서 금이 갔어요"))
			if _next <= 0.0:
				_quake = "calm"
				_next = rng.randf_range(3.6, 6.4) * [1.15, 1.0, 0.8][tier]


## 글쇠: 바늘이 선을 따라간다. 모서리에 닿으면 서고, 계속 누르고 있으면 금이 간다.
func _walk_needle(delta: float) -> void:
	if _parked >= 0:
		_hold += delta
		if _hold > 0.55 * (1.6 if easy else 1.0):
			_crack(Say.t("모서리에서는 뗐다가 다시 눌러요"))
			_hold = 0.0
		return
	_walk += delta * [138.0, 150.0, 165.0][tier] / STEP
	while true:
		var spot := _first_left()
		if spot < 0 or spot > int(_walk):
			break
		_mark(spot)
		_needle = CENTER + _path[spot]
		if _corner[spot] == 1:
			_parked = spot
			_hold = 0.0
			Sfx.play("tick")
			break


func _first_left() -> int:
	for spot: int in range(_path.size()):
		if _done[spot] == 0:
			return spot
	return -1


func press(name_: String) -> void:
	if name_ == "act" and _state == "carve":
		var spot := _first_left()
		_walk = maxf(spot, 0.0)
		_parked = -1
		_hold = 0.0


func touch(at: Vector2, kind: String) -> void:
	if _state != "carve":
		return
	match kind:
		"down":
			_pressing = true
			_needle = at
			_carve(at, at)
		"move":
			if _pressing:
				_speed = lerpf(_speed, _needle.distance_to(at) / maxf(get_process_delta_time(), 0.004), 0.25)
				_carve(_needle, at)
			_needle = at
		"up":
			_pressing = false


func _carve(from: Vector2, to: Vector2) -> void:
	var near := INF
	for spot: int in range(_path.size()):
		var gap := (CENTER + _path[spot]).distance_to(Geometry2D.get_closest_point_to_segment(CENTER + _path[spot], from, to))
		near = minf(near, (CENTER + _path[spot]).distance_to(to))
		if gap < 13.0:
			_mark(spot)
	if to.distance_to(CENTER) < RADIUS and near > (34.0 if easy else 25.0):
		_crack(Say.t("선을 벗어났어요"))
	elif _speed > ([1050.0, 900.0, 800.0][tier] * (1.5 if easy else 1.0)):
		_crack(Say.t("너무 빨라요. 살살 그어요"))


func _mark(spot: int) -> void:
	if _done[spot] == 0:
		_done[spot] = 1
		_left -= 1
		if _left % 14 == 0:
			Sfx.play("tick")
		_show_marks()


func _crack(why: String) -> void:
	if _crack_rest > 0.0 or _state != "carve":
		return
	_crack_rest = 0.9
	_speed = 0.0
	var way := (_needle - CENTER).normalized() if _needle.distance_to(CENTER) > 4.0 else Vector2.RIGHT
	for turn: float in [-0.35, 0.3]:
		var line := PackedVector2Array([_needle])
		var at := _needle
		while at.distance_to(CENTER) < RADIUS - 6.0 and line.size() < 24:
			at += way.rotated(turn + rng.randf_range(-0.55, 0.55)) * 26.0
			line.append(at)
		_cracks.append(line)
	_slips += 1
	_count_crack(why)


func _count_crack(why: String) -> void:
	pop(why, on_board(Vector2(540, 196)), Ui.PAPER, 36)      # 빨간 '바늘을 떼요!' 아래
	Sfx.play("error")
	stage.guest.hop(0.3)
	if _slips >= _limit:
		_state = "broken"
		_clock = 0.0
		_break_apart()
		Sfx.play("miss")
	_show_marks()


func _break_apart() -> void:
	for slice: int in range(9):
		var from := TAU * slice / 9.0
		var way := Vector2.from_angle(from + TAU / 18.0)
		_bits.append([CENTER + way * 12.0, way * rng.randf_range(90.0, 210.0), 0.0, rng.randf_range(-1.4, 1.4), slice])


# ── 그림 ──

func paint(c: Control) -> void:
	var jolt := Vector2.ZERO
	if _quake == "shake" and phase == "play" and _state == "carve" and not Settings.value("calm"):
		jolt = Vector2(rng.randf_range(-5, 5), rng.randf_range(-5, 5))
	var middle := CENTER + jolt
	# 쇠판
	c.draw_rect(Rect2(150, 26, 780, 648), Color(ink_a, 0.14))
	if _state == "broken":
		for bit: Array in _bits:
			var wedge := PackedVector2Array([Vector2.ZERO])
			for turn: int in range(7):
				wedge.append(Vector2.from_angle(TAU * (int(bit[4]) + turn / 6.0) / 9.0) * RADIUS)
			c.draw_set_transform(bit[0], bit[2], Vector2.ONE)
			c.draw_colored_polygon(wedge, CANDY)
			wedge.append(wedge[0])
			c.draw_polyline(wedge, CANDY_DARK, 5.0, true)
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	c.draw_circle(middle + Vector2(0, 12), RADIUS, Color(Ui.NIGHT, 0.22), true, -1.0, true)
	c.draw_circle(middle, RADIUS, CANDY_DARK, true, -1.0, true)
	c.draw_circle(middle + Vector2(-2, -4), RADIUS - 7.0, CANDY, true, -1.0, true)
	c.draw_arc(middle, RADIUS - 26.0, PI * 1.05, PI * 1.6, 48, Color(CANDY_LIGHT, 0.75), 11.0, true)
	for pit: Array in _pits:
		c.draw_circle(middle + pit[0], pit[1], Color(CANDY_DARK, 0.4), true, -1.0, true)
		c.draw_circle(middle + pit[0] + Vector2(1, 1.5), pit[1] * 0.6, Color(CANDY_LIGHT, 0.6), true, -1.0, true)
	if _path.is_empty():
		return
	if _state == "out":
		var grow := 1.0 if Settings.value("calm") else 1.0 + 0.16 * sin(minf(_clock / 0.5, 1.0) * PI * 0.62)
		var shape := PackedVector2Array()
		for point: Vector2 in _path:
			shape.append(point)
		c.draw_set_transform(middle, 0.0, Vector2.ONE)
		c.draw_colored_polygon(shape, CUT)
		c.draw_set_transform(middle + Vector2(0, -26.0 * minf(_clock / 0.4, 1.0)), 0.0, Vector2.ONE * grow)
		c.draw_colored_polygon(_moved(shape, Vector2(0, 9)), CANDY_DARK)
		c.draw_colored_polygon(shape, CANDY_LIGHT)
		shape.append(shape[0])
		c.draw_polyline(shape, CANDY_DARK, 4.0, true)
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	# 눌러 찍힌 모양 선
	var loop := _moved(_path, middle)
	loop.append(loop[0])
	c.draw_polyline(_moved(loop, Vector2(0, 3)), CANDY_LIGHT, 17.0, true)
	c.draw_polyline(loop, Color("#b87322"), 14.0, true)
	# 그은 자리
	var run := PackedVector2Array()
	for spot: int in range(_path.size() + 1):
		var number := spot % _path.size()
		if spot <= _path.size() and _done[number] == 1:
			run.append(middle + _path[number])
		else:
			if run.size() > 1:
				c.draw_polyline(run, CUT, 7.0, true)
			run = PackedVector2Array()
	if run.size() > 1:
		c.draw_polyline(run, CUT, 7.0, true)
	for spot: int in range(_path.size()):
		if _corner[spot] == 1 and _done[spot] == 0:
			c.draw_circle(middle + _path[spot], 8.0, CANDY_LIGHT, true, -1.0, true)
	for line: PackedVector2Array in _cracks:
		c.draw_polyline(_moved(line, jolt), CUT, 4.0, true)
	if phase == "play":
		_draw_needle(c, _needle + jolt)
	if _quake != "calm" and phase == "play":
		var sign_ := Rect2(CENTER.x - 170, 40, 340, 64)
		c.draw_rect(sign_, Ui.POSTBOX)
		words_at(c, Say.t("바늘을 떼요!"), sign_.get_center(), 36, Ui.PAPER, "title", Ui.CLEAR, 0, sign_.size.x - 40.0)


func _draw_needle(c: Control, at: Vector2) -> void:
	var lift := Vector2.ZERO if _pressing or held.has("act") else Vector2(6, -16)
	var tip := at + lift
	c.draw_line(tip, tip + Vector2(66, -108), Color("#6b7f93"), 6.0, true)
	c.draw_line(tip + Vector2(66, -108), tip + Vector2(104, -170), Ui.POSTBOX, 17.0, true)
	c.draw_circle(tip, 3.5, Ui.INK, true, -1.0, true)


func auto_play(_delta: float) -> void:
	if _state != "carve":
		held.erase("act")
		return
	if _quake != "calm" or _parked >= 0:
		held.erase("act")
	elif not held.has("act"):
		held["act"] = true
		tap("act")
