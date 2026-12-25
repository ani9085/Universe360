extends "res://scenes/games/game_sheet.gd"
## 스윙바이. 연료 없이, 움직이는 행성의 뒤쪽을 스쳐 지나가며 빠르기를 얻는다. 앞쪽으로 지나가면 오히려 느려진다.
##
## 행성의 힘이 미치는 둥근 자리 안에서만 뉴턴 중력을 셈한다(실제 길 셈에서도 쓰는 '이어 붙인 원뿔 곡선' 방식).
## 그래서 행성에서 볼 때 배의 빠르기는 들어올 때와 나갈 때가 같고, 별에서 볼 때만 달라진다.

const PULL := 5.4e6                       ## GM (픽셀³/초²)
const REACH := 236.0                      ## 행성의 힘이 미치는 반지름
const FLOOR := 652.0                      ## 배가 떠나는 높이
const LINE := 292.0                       ## 행성이 지나는 높이
const PACE := 172.0                       ## 배의 처음 빠르기
const STEP := 1.0 / 240.0
const BodyStyle := preload("res://scenes/space/body_style.gd")
const GRAND: Array = ["sol.jupiter", "sol.saturn", "sol.uranus"]      ## 보이저 2호가 차례로 스쳐 간 행성
const ORDER: Array = ["첫 번째", "두 번째", "세 번째"]

var _planets: Array = []                  ## [{name, colors, ring}]
var _first := ""                          ## 지금 곁에 있는 행성(맨 먼저 스쳐 간다)
var _round := 0
var _tries := 0
var _marks_now: Array = []
var _way := Vector2.RIGHT                 ## 행성이 움직이는 방향과 빠르기
var _start := Vector2.ZERO                ## 떠날 때 행성의 자리
var _body := 46.0
var _x := 540.0
var _best := 1.0                          ## 이번 행성에서 얻을 수 있는 가장 큰 빠르기(처음의 몇 배)
var _best_x := 540.0
var _state := "aim"                       ## aim → fly → show
var _clock := 0.0
var _at := Vector2.ZERO
var _speed := Vector2.ZERO
var _planet := Vector2.ZERO
var _touched := false
var _left := 0.0
var _trail := PackedVector2Array()
var _old := PackedVector2Array()
var _path: Dictionary = {}
var _shown := 1.0
var _head: Label
var _foot: Label


func info() -> Dictionary:
	return {
		"style": "board",
		"goal": Say.t("행성 뒤쪽을 스쳐 지나가며 연료 없이 빨라져요."),
		"how": [[["←", "→"], Say.t("떠날 자리를 옮겨요. 마우스로 옮겨도 돼요.")], [["Space"], Say.t("떠나요.")], Say.t("행성이 움직이는 방향의 뒤쪽으로 지나가면 행성이 끌고 가 줘서 빨라져요. 앞쪽으로 지나가면 느려져요.")],
		"keys": [[["←", "→"], Say.t("자리 옮기기")], [["Space"], Say.t("떠나기")]],
		"why_title": Say.t("행성에게 힘을 빌린다고요?"),
		"why": Say.t("행성은 해를 도느라 아주 빨리 달려요. 그 뒤를 바짝 스쳐 가면 행성이 우주선을 끌고 가 줘서 빨라져요. 행성은 우주선보다 훨씬 무거워서 거의 느려지지 않아요. 보이저 2호는 이 방법으로 목성, 토성, 천왕성을 차례로 스쳐 해왕성까지 갔어요."),
		"lines": {3: Say.t("행성들이 힘껏 밀어 줬어요! 연료 없이도 쌩쌩 날아가요."), 2: Say.t("빠르기를 얻었어요. 이대로 쭉 날아가요."), 1: Say.t("조금 빨라졌어요. 천천히라도 닿을 거예요.")},
	}


func setup_game(main: Node, given: Dictionary) -> void:
	super.setup_game(main, given)
	_first = str(given.get("first", ""))


func prepare() -> void:
	if _head == null:
		_head = board_text(Rect2(40, 26, 700, 48), "", 30, Ui.PAPER)
		_head.add_theme_font_override("font", Ui.font("title"))
		_foot = board_text(Rect2(40, 74, 640, 64), "", Ui.BODY, Ui.PAPER)
		_planets = _near_planets().map(_dress)


## 둘레에 행성이 셋 있으면 그 행성들을, 아니면 보이저 2호가 스쳐 간 세 행성을 차례로 만난다. 곁에 있는 행성이 맨 먼저다.
func _near_planets() -> Array:
	var catalog: RefCounted = _main.session.catalog
	var out: Array = []
	for id: String in catalog.system_bodies(catalog.system_of(place)):
		var body: Dictionary = catalog.get_body(id)
		if body["kind"] == "planet" and id != place:
			out.append([-float(body["radius_km"]) if body.get("radius_km") != null else 0.0, id])
	out.sort()
	var found: Array = out.slice(0, 3).map(func(entry: Array) -> String: return entry[1]) if out.size() >= 3 else GRAND.duplicate()
	if not _first.is_empty():
		found.erase(_first)
		found.push_front(_first)
	return found.slice(0, 3)


func _dress(id: String) -> Dictionary:
	var look: Dictionary = BodyStyle.style(id)
	return {"name": _main.session.catalog.short_name(id), "colors": [Color(str(look["a"])), Color(str(look["b"])), Color(str(look["c"]))], "ring": look.has("ring")}


func begin() -> void:
	_round = 0
	_marks_now = []
	pips(3, _marks_now)
	_next_planet()


# ── 길 셈 ──

## 떠나는 자리에서 seconds 동안. {points, gain 처음의 몇 배, hit, planet 끝났을 때 행성의 자리}
func _trace(x: float, seconds: float) -> Dictionary:
	var at := Vector2(x, FLOOR)
	var speed := Vector2(0, -PACE)
	var planet := _start
	var points := PackedVector2Array([at])
	var touched := false
	for step: int in range(int(seconds / STEP)):
		var gap := planet - at
		var far := gap.length()
		if far < _body * 1.12:
			return {"points": points, "gain": 0.0, "hit": true, "planet": planet}
		if far < REACH:
			touched = true
			speed += gap / far * (PULL / (far * far)) * STEP
		elif touched:
			break
		at += speed * STEP
		planet += _way * STEP
		if step % 10 == 0:
			points.append(at)
	return {"points": points, "gain": speed.length() / PACE, "hit": false, "planet": planet}


func _next_planet() -> void:
	_tries = 0
	_old = PackedVector2Array()
	_body = [58.0, 50.0, 40.0][_round]
	var side: float = [1.0, -1.0, 1.0 if rng.randf() < 0.5 else -1.0][_round]
	var quick: float = [104.0, 116.0, 128.0][_round] * [0.9, 1.0, 1.1][tier]
	_way = Vector2(side * quick, 0.0).rotated(side * [0.0, 0.10, 0.22][mini(_round, tier)])
	var meet := (FLOOR - LINE) / PACE
	_start = Vector2(540.0 + rng.randf_range(-70.0, 70.0), LINE) - _way * meet
	_best = 1.0
	for spot: int in range(60, 1024, 6):
		var made := _trace(spot, 6.0)
		if not made["hit"] and made["gain"] > _best:
			_best = made["gain"]
			_best_x = spot
	_x = clampf(_start.x + _way.x * meet + side * rng.randf_range(60.0, 130.0), 80.0, 1000.0)      # 느려지는 쪽에서 시작한다
	_state = "aim"
	_clock = 0.0
	_shown = 1.0
	_planet = _start
	_trail = PackedVector2Array()
	_head.text = Say.t("%s 행성, %s") % [Say.t(ORDER[_round]), _planets[_round]["name"]]
	write(_foot, Say.t("화살표는 행성이 달리는 방향이에요. 어느 쪽으로 스쳐야 빨라질까요?"))
	_preview()


func _preview() -> void:
	_path = _trace(_x, [9.0, 2.5, 1.75][tier] * (1.25 if easy else 1.0))


# ── 놀이 ──

func play(delta: float) -> void:
	_clock += delta
	match _state:
		"aim":
			var move := (1.0 if held.has("right") else 0.0) - (1.0 if held.has("left") else 0.0)
			if move != 0.0:
				_x = clampf(_x + move * delta * 230.0, 60.0, 1020.0)
				_preview()
		"fly":
			_fly(delta)
		"show":
			if _clock > 2.2:
				_round += 1
				if _round >= 3:
					var good := 0
					for mark: int in _marks_now:
						good += maxi(mark, 0)
					finish_play(3 if good >= 5 else (2 if good >= 3 else 1))
				else:
					_next_planet()


func _launch() -> void:
	_state = "fly"
	_clock = 0.0
	_at = Vector2(_x, FLOOR)
	_speed = Vector2(0, -PACE)
	_planet = _start
	_touched = false
	_left = 1.1
	_trail = PackedVector2Array([_at])
	Sfx.play("whoosh")


func _fly(delta: float) -> void:
	for _step: int in range(maxi(int(round(delta / STEP)), 1)):
		var gap := _planet - _at
		var far := gap.length()
		if far < _body * 1.12:
			_settle(0.0, true)
			return
		if far < REACH:
			_touched = true
			_speed += gap / far * (PULL / (far * far)) * STEP
		elif _touched:
			_left -= STEP
		_at += _speed * STEP
		_planet += _way * STEP
	_shown = _speed.length() / PACE
	_trail.append(_at)
	if _left <= 0.0 or not Rect2(-120, -160, 1320, 1000).has_point(_at) or _clock > 9.0:
		_settle(_speed.length() / PACE, false)


func _settle(gain: float, hit: bool) -> void:
	var share := (gain - 1.0) / maxf(_best - 1.0, 0.05)
	var mark := 2 if share >= [0.55, 0.65, 0.72][tier] * (0.8 if easy else 1.0) else (1 if share >= 0.25 else -1)
	if mark < 0 and _tries == 0:
		_tries += 1
		_old = _trail.duplicate()
		_state = "aim"
		_clock = 0.0
		_shown = 1.0
		_planet = _start
		Sfx.play("miss")
		write(_foot, Say.t("너무 가까워서 행성의 공기에 닿을 뻔했어요. 조금만 비켜서 지나가요.") if hit
				else (Say.t("행성 앞쪽으로 지나가서 느려졌어요. 이번에는 뒤쪽으로 지나가 봐요.") if gain < 1.0 else Say.t("행성에서 너무 멀었어요. 뒤쪽으로 조금 더 바짝 붙어 봐요.")))
		_preview()
		return
	if _tries > 0:
		mark = mini(mark, 1)
	_state = "show"
	_clock = 0.0
	_marks_now.append(mark)
	pips(3, _marks_now)
	_shown = maxf(gain, 0.0)
	if mark > 0:
		pop(Say.t("쌩!"), board.position + Vector2(540, 250))
		Sfx.play("good" if mark == 2 else "friend")
		write(_foot, Say.fit(Say.t("빠르기가 %.1f배가 됐어요. 연료는 한 방울도 쓰지 않았어요.") % gain))
	else:
		_x = _best_x
		_path = _trace(_x, 9.0)
		Sfx.play("miss")
		write(_foot, Say.t("노란 길처럼 뒤쪽을 바짝 스치면 빨라져요. 다음 행성에서 해 봐요."))


func press(name_: String) -> void:
	if name_ == "act" and _state == "aim" and _clock > 0.15:
		_launch()


func touch(at: Vector2, kind: String) -> void:
	if _state != "aim":
		return
	if kind in ["down", "move"]:
		_x = clampf(at.x, 60.0, 1020.0)
		_preview()
	elif kind == "up":
		_launch()


func auto_play(_delta: float) -> void:
	if _state == "aim" and _clock > 0.6:
		_x = _best_x
		_preview()
		_launch()


# ── 그림 ──

func paint(c: Control) -> void:
	c.draw_rect(Rect2(Vector2.ZERO, board_size), Ui.NIGHT)
	var dust := RandomNumberGenerator.new()
	dust.seed = 11
	for _count: int in range(150):
		c.draw_circle(Vector2(dust.randf() * board_size.x, dust.randf() * board_size.y), dust.randf_range(0.7, 1.7), Color(Ui.PAPER, dust.randf_range(0.2, 0.7)))
	if phase == "intro" or _path.is_empty():
		_way = Vector2(100, 0)
		_draw_planet(c, Vector2(600, LINE), 1.0)
		_draw_ship(c, Vector2(470, 520), -PI * 0.5)
		return
	if _old.size() > 1:
		c.draw_polyline(_old, Color(Ui.PAPER, 0.25), 2.5, true)
	# 행성이 갈 길
	c.draw_dashed_line(_start - _way * 4.0, _start + _way * 9.0, Color(Ui.PAPER, 0.16), 2.0, 9.0, true)
	if _state == "aim" or (_state == "show" and _marks_now[-1] < 0):
		var line: PackedVector2Array = _path["points"]
		for index_: int in range(0, line.size(), 3):
			c.draw_circle(line[index_], 3.4, Ui.STAR if _state == "show" else Color(Ui.PAPER, 0.85), true, -1.0, true)
		if line.size() > 20:
			# 그때쯤 행성이 와 있을 자리
			c.draw_arc(_path["planet"], _body, 0, TAU, 48, Color(Ui.PAPER, 0.5), 2.5, true)
	_draw_planet(c, _planet, 1.0)
	if _state != "aim" and _trail.size() > 1 and not (_state == "show" and _marks_now[-1] < 0):
		c.draw_polyline(_trail, Color(Ui.STAR, 0.85), 4.0, true)
	if _state == "aim":
		_draw_ship(c, Vector2(_x, FLOOR), -PI * 0.5)
		key_at(c, "←", Vector2(_x - 62, FLOOR), held.has("left"))
		key_at(c, "→", Vector2(_x + 62, FLOOR), held.has("right"))
	elif _state == "fly" or _marks_now[-1] > 0:
		_draw_ship(c, _at, _speed.angle())
	_draw_speed(c)


func _draw_planet(c: Control, at: Vector2, alpha: float) -> void:
	for dash: int in range(40):
		c.draw_arc(at, REACH, TAU * dash / 40.0, TAU * (dash + 0.5) / 40.0, 4, Color(Ui.PAPER, 0.2 * alpha), 2.0, true)
	var made: Dictionary = _planets[_round % 3]
	var paint_: Color = made["colors"][0]
	c.draw_circle(at, _body, paint_, true, -1.0, true)
	for band: int in range(3):
		var high := _body * (-0.45 + band * 0.42)
		var half := sqrt(maxf(_body * _body - high * high, 0.0)) * 0.93
		c.draw_line(at + Vector2(-half, high), at + Vector2(half, high), made["colors"][1 + band % 2], _body * 0.13, true)
	if made["ring"]:
		c.draw_set_transform(at, -0.25, Vector2(1.0, 0.28))
		c.draw_arc(Vector2.ZERO, _body * 1.65, -0.12 * PI, 1.12 * PI, 48, paint_.lerp(Ui.PAPER, 0.4), 9.0, true)
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for sign_: float in [-1.0, 1.0]:
		c.draw_circle(at + Vector2(sign_ * _body * 0.26, -_body * 0.05), _body * 0.085, Ui.INK, true, -1.0, true)
	c.draw_arc(at + Vector2(0, _body * 0.1), _body * 0.16, 0.25, PI - 0.25, 14, Ui.INK, 3.0, true)
	# 달리는 방향
	var way := _way.normalized()
	var tip := at + way * (_body + 74.0)
	c.draw_line(at + way * (_body + 16.0), tip - way * 14.0, Ui.PAPER, 7.0, true)
	c.draw_colored_polygon(PackedVector2Array([tip, tip - way * 24.0 + way.orthogonal() * 15.0, tip - way * 24.0 - way.orthogonal() * 15.0]), Ui.PAPER)
	if phase != "intro":
		words_at(c, made["name"], at + Vector2(0, _body + 26.0), 20, Ui.PAPER)


func _draw_ship(c: Control, at: Vector2, angle: float) -> void:
	c.draw_set_transform(at, angle, Vector2.ONE)
	c.draw_colored_polygon(PackedVector2Array([Vector2(-20, -8), Vector2(-32, -19), Vector2(-8, -12)]), Ui.POSTBOX)
	c.draw_colored_polygon(PackedVector2Array([Vector2(-20, 8), Vector2(-32, 19), Vector2(-8, 12)]), Ui.POSTBOX)
	var hull := PackedVector2Array()
	for step: int in range(21):
		var t := step / 20.0
		hull.append(Vector2(lerpf(-22.0, 28.0, t), -13.0 * sqrt(maxf(1.0 - pow(maxf(t * 1.5 - 0.5, 0.0), 2.0), 0.0))))
	for step: int in range(20, -1, -1):
		hull.append(Vector2(hull[step].x, -hull[step].y))
	c.draw_colored_polygon(hull, Ui.STAMP_PAPER)
	c.draw_circle(Vector2(6, 0), 6.0, Ui.AIRBLUE, true, -1.0, true)
	c.draw_line(Vector2(-14, -12), Vector2(-14, 12), Ui.POSTBOX, 5.0, true)
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 처음을 1 로 본 빠르기 자
func _draw_speed(c: Control) -> void:
	var area := Rect2(772, 34, 268, 16)
	var top := maxf(_best, 1.2) * 1.05
	c.draw_rect(area, Color(Ui.PAPER, 0.22))
	c.draw_rect(Rect2(area.position, Vector2(area.size.x * clampf(_shown / top, 0.0, 1.0), area.size.y)), Ui.STAR if _shown >= 1.0 else Ui.PAPER_EDGE)
	var first := area.position.x + area.size.x / top
	c.draw_line(Vector2(first, area.position.y - 5), Vector2(first, area.end.y + 5), Ui.PAPER, 2.5, true)
	words_at(c, Say.t("떠날 때"), Vector2(first, area.end.y + 20), 18, Ui.PAPER)
	words_beside(c, Say.fit(Say.t("빠르기 %.1f배") % _shown), Vector2(area.position.x - 14, area.position.y + 8), -1, 20, Ui.PAPER)
