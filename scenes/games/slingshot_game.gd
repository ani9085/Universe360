extends "res://scenes/games/game_sheet.gd"
## 편지 새총(블랙홀 중계소). 편지 캡슐을 쏘아 블랙홀 곁에서 휘게 하고, 우체통에 넣는다.
##
## 길은 파친스키-비타 위치에너지 -GM/(r - rs) 로 셈한다. 뉴턴 중력을 조금 고쳐, 블랙홀 가까이에서 길이 심하게 휘고
## 지평선에 붙들리는 모습을 흉내 내는 방법이다. 화면의 자는 블랙홀마다 실제 크기에 맞춰 적는다.

const Demo := preload("res://src/core/demo.gd")

const RS := 46.0                          ## 슈바르츠실트 반지름(픽셀)
const LIGHT := 1500.0                     ## 화면 속 빛의 빠르기(픽셀/초)
const PULL := 0.5 * LIGHT * LIGHT * RS    ## GM = c² rs / 2
const HOLE := Vector2(590, 368)
const BASE := Vector2(118, 372)           ## 새총 자리
const WEAK := 430.0
const STRONG := 930.0
const STEP := 1.0 / 480.0
const AREA := Rect2(-160, -160, 1400, 1020)

const DISC := {"gaiabh1": 0.0, "cygx1": 1.0, "sgra": 0.35, "m87": 0.8}   ## 둘레에 도는 뜨거운 가스의 밝기

var _number := 0
var _tries := 0
var _marks_now: Array = []
var _angle := 0.0                         ## 0 = 오른쪽, + = 아래
var _power := 600.0
var _box := Vector2.ZERO
var _roomy := 44.0
var _answer: Array = []                   ## [각도, 힘]
var _state := "aim"                       ## aim → fly → show
var _clock := 0.0
var _at := Vector2.ZERO
var _speed := Vector2.ZERO
var _trail := PackedVector2Array()
var _ghosts: Array = []
var _path := PackedVector2Array()
var _own_clock := 0.0
var _far_clock := 0.0
var _red := 1.0
var _frozen := false
var _swallowed := 0             ## 블랙홀이 삼킨 편지
var _grid: Array = []
var _solar := 10.0
var _head: Label
var _foot: Label
var _facts := ""
var _drag := false


func info() -> Dictionary:
	return {
		"style": "board",
		"goal": Say.t("블랙홀 곁에서 휘게 쏘아 우체통에 편지를 넣어요."),
		"how": [[["↑", "↓"], Say.t("쏘는 방향을 바꿔요.")], [["←", "→"], Say.t("당기는 힘을 바꿔요.")], [["Space"], Say.t("편지를 쏴요.")], Say.t("마우스로 당겨서 쏴도 돼요. 블랙홀에 너무 가까이 가면 편지가 돌아오지 못해요.")],
		"keys": [[["↑", "↓"], Say.t("방향")], [["←", "→"], Say.t("힘")], [["Space"], Say.t("쏘기")]],
		"why_title": Say.t("블랙홀은 진공청소기일까요?"),
		"why": Say.t("아니에요. 멀리서는 무게가 같은 별과 똑같이 끌어당겨요. 해가 갑자기 같은 무게의 블랙홀로 바뀌어도 지구는 지금처럼 돌 거예요. 아주 가까이 갔을 때만 빛도 빠져나오지 못해요. 그 경계를 사건의 지평선이라고 불러요."),
		"lines": {3: Say.t("세 통 모두 멋지게 휘었어요! 중계소가 별 도장을 찍어 줬어요."), 2: Say.t("편지가 블랙홀을 돌아 잘 도착했어요."), 1: Say.t("블랙홀 곁의 길은 까다롭죠. 그래도 편지를 보냈어요.")},
	}


func prepare() -> void:
	if _head == null:
		_head = board_text(Rect2(40, 26, 760, 48), "", 30, Ui.PAPER)
		_head.add_theme_font_override("font", Ui.font("title"))
		_foot = board_text(Rect2(40, 624, 1000, 64), "", Ui.BODY, Ui.PAPER)
		var mass: Variant = _main.session.catalog.get_body(place).get("solar_masses")
		_solar = float(mass) if mass != null else 10.0
	_make_grid()


func begin() -> void:
	_number = 0
	_marks_now = []
	pips(3, _marks_now)
	_next_box()


# ── 길 셈 ──

static func _pull_at(at: Vector2) -> Vector2:
	var away := at - HOLE
	var far := away.length()
	var deep := maxf(far - RS, RS * 0.02)
	return -away / far * (PULL / (deep * deep))


## 시작점에서 seconds 동안의 길. 끝난 까닭도 돌려준다.
static func _trace(angle: float, power: float, seconds: float) -> Dictionary:
	var at := BASE
	var speed := Vector2.from_angle(angle) * power
	var points := PackedVector2Array([at])
	var closest := INF
	var steps := int(seconds / STEP)
	for step: int in range(steps):
		speed += _pull_at(at) * STEP * 0.5
		speed = speed.limit_length(LIGHT * 0.98)
		at += speed * STEP
		speed += _pull_at(at) * STEP * 0.5
		var far := at.distance_to(HOLE)
		closest = minf(closest, far)
		if step % 6 == 0:
			points.append(at)
		if far < RS * 1.06:
			return {"points": points, "end": "hole", "closest": closest}
		if not AREA.has_point(at):
			return {"points": points, "end": "away", "closest": closest}
	return {"points": points, "end": "time", "closest": closest}


## 이 물음에 맞는 길을 먼저 하나 찾아 두고, 그 길 위에 우체통을 놓는다. 그래서 늘 풀 수 있다.
func _next_box() -> void:
	_tries = 0
	_ghosts = []
	_roomy = [46.0, 38.0, 31.0][tier] * (1.3 if easy else 1.0)
	var wanted: Array = [[0.35, 0.95], [1.1, 1.9], [2.2, 3.6]][_number]     # 휜 각도(라디안)
	for _try: int in range(500):
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var angle := side * rng.randf_range(0.10, 0.62)
		var power := rng.randf_range(480.0, 860.0)
		var made := _trace(angle, power, 4.0)
		if made["end"] != "away" or made["closest"] < RS * (2.4 if tier == 0 else 1.9):
			continue
		var points: PackedVector2Array = made["points"]
		var turned := 0.0
		for index_: int in range(1, points.size() - 1):
			turned += (points[index_] - points[index_ - 1]).angle_to(points[index_ + 1] - points[index_])
		if absf(turned) < wanted[0] or absf(turned) > wanted[1]:
			continue
		# 블랙홀을 지난 뒤, 판 안쪽 자리 가운데 하나
		var near := 0
		for index_: int in range(points.size()):
			if points[index_].distance_to(HOLE) < points[near].distance_to(HOLE):
				near = index_
		var free: Array = []
		for index_: int in range(near, points.size()):
			var spot := points[index_]
			if Rect2(80, 120, 920, 460).has_point(spot) and not Rect2(780, 0, 300, 200).has_point(spot) and spot.distance_to(HOLE) > 215.0 and spot.distance_to(BASE) > 170.0:
				free.append(spot)
		if free.is_empty():
			continue
		_box = free[int(free.size() * rng.randf_range(0.55, 0.95))]
		_answer = [angle, power]
		break
	_angle = -signf(_answer[0]) * 0.25
	_power = 600.0
	_state = "aim"
	_head.text = [Say.t("살짝 휘어 넣기"), Say.t("블랙홀 뒤로 돌려 넣기"), Say.t("되돌아오게 넣기")][_number]
	write(_foot, _real_words())
	_preview()


## 실제 크기로 말해 준다. 슈바르츠실트 반지름은 태양 하나에 2.953 km.
func _real_words() -> String:
	var km := 2.953 * _solar
	var size_ := ""
	if km < 1000.0:
		size_ = Say.t("지름 %d km 정도") % int(round(km * 2.0))
	elif km < 1.0e8:
		size_ = Say.fit(Say.t("지구 지름의 %s배 정도") % Ui.korean_number(km * 2.0 / 12742.0))
	else:
		size_ = Say.t("반지름만 해와 지구 사이의 %d배 정도") % int(round(km / 1.495978707e8))
	var name_: String = _main.session.catalog.short_name(place)
	return Say.fit(Say.t("%s 태양 %s만큼 무거워요. 검은 부분은 %s예요.") % [Korean.josa(name_, "은"), (Ui.korean_number(_solar) + Say.t(" 개")) if _solar > 1000.0 else (Say.t("%.0f개") % _solar), size_])


func _preview() -> void:
	_path = _trace(_angle, _power, [1.5, 0.85, 0.5][tier] * (1.4 if easy else 1.0))["points"]


# ── 놀이 ──

func play(delta: float) -> void:
	_clock += delta
	match _state:
		"aim":
			var turn := (1.0 if held.has("down") else 0.0) - (1.0 if held.has("up") else 0.0)
			var pull := (1.0 if held.has("right") else 0.0) - (1.0 if held.has("left") else 0.0)
			if turn != 0.0 or pull != 0.0:
				_angle = clampf(_angle + turn * delta * 0.55, -1.35, 1.35)
				_power = clampf(_power + pull * delta * 200.0, WEAK, STRONG)
				_preview()
		"fly":
			_fly(delta * 0.62)
		"show":
			if _clock > 1.7:
				_number += 1
				if _number >= 3:
					var good := 0
					for mark: int in _marks_now:
						good += maxi(mark, 0)
					finish_play(3 if good >= 5 else (2 if good >= 3 else 1))
				else:
					_next_box()


func _launch() -> void:
	_state = "fly"
	_clock = 0.0
	_at = BASE
	_speed = Vector2.from_angle(_angle) * _power
	_trail = PackedVector2Array([_at])
	_own_clock = 0.0
	_far_clock = 0.0
	_red = 1.0
	_frozen = false
	Sfx.play("launch")


func _fly(delta: float) -> void:
	if _frozen:
		_red = maxf(_red - delta * 0.9, 0.0)
		if _clock > 2.2:
			var words := Say.t("사건의 지평선에 닿았어요. 밖에서 보면 편지는 거기서 점점 붉고 어두워지며 멈춘 것처럼 보여요.")
			_swallowed += 1
			if _swallowed % 2 == 0 and not Demo.on:
				words = Say.t("또 삼켜졌어요. 그런데 안쪽에서 누가 '고마워요!' 하고 대답한 것 같아요.")
			_miss(words)
		return
	var steps := maxi(int(round(delta / STEP)), 1)
	for _step: int in range(steps):
		_speed += _pull_at(_at) * STEP * 0.5
		_speed = _speed.limit_length(LIGHT * 0.98)
		_at += _speed * STEP
		_speed += _pull_at(_at) * STEP * 0.5
		var far := _at.distance_to(HOLE)
		# 편지가 느끼는 시간: 중력과 빠르기 때문에 우리 시계보다 느리다
		var deep := maxf(1.0 - RS / far, 0.0004)
		var out := (_at - HOLE) / far
		var radial := _speed.dot(out) / LIGHT
		var across := _speed.dot(out.orthogonal()) / LIGHT
		_far_clock += STEP
		_own_clock += STEP * sqrt(maxf(deep - radial * radial / deep - across * across, 0.0))
		_red = sqrt(deep)
		if far < RS * 1.07:
			_frozen = true
			_clock = 0.0
			_at = HOLE + out * RS * 1.05
			Sfx.play("thud")
			break
		if _at.distance_to(_box) < _roomy:
			_arrive()
			return
		if not AREA.has_point(_at) or _far_clock > 7.0:
			_miss(Say.t("너무 세거나 약했나 봐요. 회색 길이 방금 쏜 길이에요.") if _tries == 0 else Say.t("블랙홀에 가까이 지날수록 더 크게 휘어요."))
			return
	_trail.append(_at)


func _arrive() -> void:
	_trail.append(_at)
	_state = "show"
	_clock = 0.0
	_marks_now.append(2 if _tries == 0 else 1)
	pips(3, _marks_now)
	pop(Say.t("쏙!"), on_board(_box + Vector2(0, -50)))
	Sfx.play("stamp")
	Sfx.play("friend")
	write(_foot, Say.fit(Say.t("도착했어요! 우리 시계로 %.2f초 걸렸는데, 편지에 붙인 시계는 %.2f초만 흘렀어요. 블랙홀 곁에서는 시간이 느리게 가요.") % [_far_clock, _own_clock]))


func _miss(words: String) -> void:
	_tries += 1
	_ghosts.append(_trail.duplicate())
	Sfx.play("miss")
	if _tries >= 3:
		_state = "show"
		_clock = -0.8
		_marks_now.append(-1)
		pips(3, _marks_now)
		_angle = _answer[0]
		_power = _answer[1]
		_path = _trace(_angle, _power, 4.0)["points"]
		write(_foot, Say.t("이 길로 쏘면 들어가요. 다음 우체통에 도전해 봐요."))
	else:
		_state = "aim"
		_preview()
		write(_foot, words)


func press(name_: String) -> void:
	if name_ == "act" and _state == "aim":
		_launch()


func touch(at: Vector2, kind: String) -> void:
	if _state != "aim":
		return
	match kind:
		"down":
			_drag = true
			_pull_to(at)
		"move":
			if _drag:
				_pull_to(at)
		"up":
			if _drag:
				_drag = false
				_launch()


## 새총처럼: 뒤로 당긴 만큼 앞으로 나간다. 앞쪽을 누르면 그쪽을 겨눈다.
func _pull_to(at: Vector2) -> void:
	var gap := BASE - at
	if gap.x < 0.0:
		gap = -gap
	if gap.length() < 6.0:
		return
	_angle = clampf(gap.angle(), -1.35, 1.35)
	_power = clampf(WEAK + (minf(gap.length(), 520.0) - 20.0), WEAK, STRONG)
	_preview()


# ── 그림 ──

## 휘어진 공간을 보여 주는 그물. 블랙홀 쪽으로 끌려 들어간다.
func _make_grid() -> void:
	_grid = []
	for line: int in range(-4, 32):
		_grid.append(_bent_line(Vector2(line * 42.0, -60), Vector2(line * 42.0, 760)))
	for line: int in range(-3, 21):
		_grid.append(_bent_line(Vector2(-60, line * 42.0), Vector2(1140, line * 42.0)))


static func _bent_line(from: Vector2, to: Vector2) -> PackedVector2Array:
	var made := PackedVector2Array()
	for step: int in range(57):
		var at := from.lerp(to, step / 56.0)
		var gap := at - HOLE
		var far := gap.length()
		var near := far - minf(far * 0.92, 9000.0 / maxf(far, 24.0))
		made.append(HOLE + gap / maxf(far, 0.01) * maxf(near, RS * 0.8))
	return made


func paint(c: Control) -> void:
	c.draw_rect(Rect2(Vector2.ZERO, board_size), Ui.NIGHT)
	var dust := RandomNumberGenerator.new()
	dust.seed = 7
	for _count: int in range(150):
		var spot := Vector2(dust.randf() * board_size.x, dust.randf() * board_size.y)
		c.draw_circle(spot, dust.randf_range(0.7, 1.7), Color(Ui.PAPER, dust.randf_range(0.2, 0.7)))
	for line: PackedVector2Array in _grid:
		c.draw_polyline(line, Color(0.42, 0.58, 0.82, 0.34), 1.5, true)
	_draw_hole(c)
	if phase == "intro" or _answer.is_empty():
		_draw_launcher(c)
		return
	for ghost: PackedVector2Array in _ghosts:
		_dots(c, ghost, Color(Ui.PAPER, 0.3), 2.5, 2)
	if _state == "aim" or (_state == "show" and _marks_now[-1] == -1):
		_dots(c, _path, Ui.STAR if _state == "show" else Color(Ui.PAPER, 0.9), 3.5, 2)
	_draw_box(c)
	_draw_launcher(c)
	if _state != "aim" and _trail.size() > 1 and not (_state == "show" and _marks_now[-1] == -1):
		c.draw_polyline(_trail, Color(Ui.STAR, 0.8), 3.0, true)
	if _state == "fly":
		_draw_letter(c, _at, _speed.angle(), _red)
		_draw_clocks(c)


func _dots(c: Control, line: PackedVector2Array, color: Color, big: float, every: int) -> void:
	for index_: int in range(0, line.size(), every):
		c.draw_circle(line[index_], big, color, true, -1.0, true)


func _draw_hole(c: Control) -> void:
	var gas: float = DISC.get(place, 0.0)
	var turn := 0.0 if Settings.value("calm") else time * 0.9
	if gas > 0.0:
		# 안쪽일수록 뜨겁고 빠른 가스 고리. 가장 안쪽은 마지막 안정 궤도(반지름의 세 배)
		for ring: int in range(26):
			var heat := 1.0 - ring / 26.0
			var color := Color("#ffe3b0").lerp(Color("#c9472a"), 1.0 - heat)
			c.draw_arc(HOLE, RS * 3.0 + ring * 4.6, 0, TAU, 96, Color(color, gas * 0.62 * heat * heat), 5.4, true)
		for arm: int in range(7):
			var streak := PackedVector2Array()
			var shades := PackedColorArray()
			for step: int in range(26):
				var t := step / 25.0
				streak.append(HOLE + Vector2.from_angle(turn + arm * TAU / 7.0 - t * 2.1) * (RS * 3.0 + 112.0 * t))
				shades.append(Color(Color("#fff3da").lerp(Color("#e8793f"), t), gas * 0.75 * (1.0 - t)))
			c.draw_polyline_colors(streak, shades, 3.5, true)
	for dash: int in range(28):
		c.draw_arc(HOLE, RS * 1.5, TAU * dash / 28.0 + turn * 0.4, TAU * (dash + 0.5) / 28.0 + turn * 0.4, 4, Color(Ui.STAR, 0.8), 2.0, true)
	c.draw_circle(HOLE, RS, Color.BLACK, true, -1.0, true)
	c.draw_arc(HOLE, RS, 0, TAU, 64, Color(Ui.PAPER, 0.35), 1.5, true)
	# 조용한 블랙홀은 자고, 가스를 먹는 블랙홀은 오물오물
	var light := Color(Ui.PAPER, 0.85)
	if gas < 0.2:
		for sign_: float in [-1.0, 1.0]:
			c.draw_arc(HOLE + Vector2(sign_ * 15.0, -5.0), 7.0, 0.2, PI - 0.2, 14, light, 3.0, true)
		c.draw_arc(HOLE + Vector2(0, 10), 5.5, 0.3, PI - 0.3, 12, light, 2.5, true)
	else:
		for sign_: float in [-1.0, 1.0]:
			c.draw_circle(HOLE + Vector2(sign_ * 15.0, -7.0), 4.2, light, true, -1.0, true)
		c.draw_circle(HOLE + Vector2(0, 12), 3.5 + 3.0 * absf(sin(turn * 3.0)), light, true, -1.0, true)


func _draw_box(c: Control) -> void:
	c.draw_arc(_box, _roomy, 0, TAU, 48, Color(Ui.STAR, 0.9), 2.5, true)
	Stamp.paint(c, [["oval", 50, 84, 40, 13, 0, 1], ["poly", [32, 78, 32, 34, 38, 22, 50, 17, 62, 22, 68, 34, 68, 78], 2], ["line", 39, 42, 61, 42, 5, 0], ["poly", [40, 52, 60, 52, 60, 66, 40, 66], 0], ["line", 40, 52, 50, 60, 2, 2], ["line", 60, 52, 50, 60, 2, 2]],
			func(index_: int) -> Color: return [Ui.STAMP_PAPER, Color("#8a97a8"), Ui.POSTBOX, Ui.INK][index_], 0.62, _box - Vector2(31, 33))


func _draw_launcher(c: Control) -> void:
	# Y자 새총과 고무줄. 당긴 만큼 편지가 뒤로 간다.
	var back := Vector2.from_angle(_angle + PI) * (0.0 if _state == "fly" else lerpf(34.0, 78.0, (_power - WEAK) / (STRONG - WEAK)))
	var tip_a := BASE + Vector2(-2, -34)
	var tip_b := BASE + Vector2(-2, 34)
	var wood := Color("#b98d5a")
	c.draw_line(BASE + Vector2(-64, 0), BASE + Vector2(-30, 0), wood, 13.0, true)
	c.draw_line(BASE + Vector2(-34, 0), tip_a, wood, 11.0, true)
	c.draw_line(BASE + Vector2(-34, 0), tip_b, wood, 11.0, true)
	c.draw_circle(BASE + Vector2(-34, 0), 7.0, wood, true, -1.0, true)
	for tip: Vector2 in [tip_a, tip_b]:
		c.draw_circle(tip, 8.0, Ui.POSTBOX, true, -1.0, true)
		c.draw_line(tip, BASE + back, Ui.PAPER, 4.0, true)
	if _state == "aim":
		_draw_letter(c, BASE + back, _angle, 1.0)


## 항공 봉투. 중력에서 멀어지는 빛은 붉어지므로 지평선 곁에서 붉고 어둡게 물든다.
func _draw_letter(c: Control, at: Vector2, angle: float, red: float) -> void:
	var shade := Color.WHITE.lerp(Color("#b3221a"), clampf((1.0 - red) * 1.5, 0.0, 1.0))
	shade = Color(shade.r * clampf(red * 1.6, 0.05, 1.0), shade.g * clampf(red * 1.6, 0.05, 1.0), shade.b * clampf(red * 1.6, 0.05, 1.0))
	c.draw_set_transform(at, angle, Vector2.ONE)
	c.draw_rect(Rect2(-19, -12, 38, 24), Ui.STAMP_PAPER * shade)
	for stripe: int in range(6):
		var x := -19.0 + stripe * 6.6
		for y: float in [-12.0, 8.5]:
			c.draw_rect(Rect2(x, y, 3.8, 3.5), (Ui.POSTBOX if stripe % 2 == 0 else Ui.AIRBLUE) * shade)
	c.draw_line(Vector2(-19, -8), Vector2(0, 3), Ui.INK * shade, 1.5, true)
	c.draw_line(Vector2(19, -8), Vector2(0, 3), Ui.INK * shade, 1.5, true)
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 우리 시계와 편지 시계. 바늘이 어긋나는 것이 보인다.
func _draw_clocks(c: Control) -> void:
	var list := [[Say.t("우리 시계"), _far_clock], [Say.t("편지 시계"), _own_clock]]
	for slot: int in range(2):
		var at := Vector2(884 + slot * 118, 84)
		c.draw_circle(at, 38.0, Ui.STAMP_PAPER, true, -1.0, true)
		c.draw_arc(at, 38.0, 0, TAU, 64, Ui.POSTBOX if slot == 1 else Ui.AIRBLUE, 5.0, true)
		for hour: int in range(12):
			var way := Vector2.from_angle(TAU * hour / 12.0)
			c.draw_line(at + way * 28.0, at + way * 32.0, Ui.INK_SOFT, 2.0, true)
		c.draw_line(at, at + Vector2.from_angle(float(list[slot][1]) * TAU * 0.5 - PI * 0.5) * 26.0, Ui.INK, 4.0, true)
		c.draw_circle(at, 4.0, Ui.INK, true, -1.0, true)
		words_at(c, list[slot][0], at + Vector2(0, 56), 18, Ui.PAPER)


func auto_play(_delta: float) -> void:
	if _state == "aim" and _clock > 0.5:
		_clock = 0.0
		_angle = _answer[0]
		_power = _answer[1]
		_preview()
		show_key("act")
		_launch()
