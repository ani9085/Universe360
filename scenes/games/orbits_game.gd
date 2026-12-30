extends "res://scenes/games/game_sheet.gd"
## 일곱 행성 연주(TRAPPIST-1e). 행성이 줄을 지나는 순간 그 행성의 종을 울린다.
## 궤도 크기와 도는 시간은 실제 비율 그대로다. 주기가 짧은 행성일수록 높은 소리가 난다.

const Exo := preload("res://src/catalog/exo_catalog.gd")
const STAR_AT := Vector2(372, 350)
const REACH := 306.0
const LENGTH := 34.0
const BASE := 130.8                          ## 가장 바깥 h 의 소리(도)
const SETS := [["e", "f", "g"], ["d", "e", "f", "g"], ["d", "e", "f", "g", "h"]]
const PACE := [2.5, 2.2, 2.0]                ## e 가 한 바퀴 도는 데 걸리는 초

var _planets: Array = []                     ## [{letter, days, period, radius, start, hits, rung, glow}]
var _score := 0.0
var _all := 0
var _marks_now: Array = []
var _note: Label


func info() -> Dictionary:
	return {
		"style": "board",
		"goal": Say.t("행성이 줄을 지날 때 그 행성의 종을 울려요."),
		"how": [[["1", "2", "3"], Say.t("행성마다 종이 하나씩 있어요.")], Say.t("안쪽부터 1번이에요. 행성이 가로줄에 닿는 순간에 눌러요."), Say.t("이번에는 세 행성부터 해요. 하나씩 늘어나니 소리를 들으며 박자를 타 봐요.") if tier == 0 else Say.t("행성은 하나씩 늘어나요. 소리를 들으며 박자를 타 봐요.")],
		"why_title": Say.t("행성이 정말 박자를 맞출까요?"),
		"why": Say.t("트라피스트-1의 일곱 행성은 서로 박자를 맞춰 돌아요. e가 세 바퀴 도는 동안 f는 두 바퀴, f가 네 바퀴 도는 동안 g는 세 바퀴를 돌아요. 이 놀이의 빠르기는 실제 주기의 비율 그대로예요."),
		"lines": {3: Say.t("행성들과 한 몸처럼 연주했어요!"), 2: Say.t("멋진 합주였어요. 방울이들이 손뼉을 쳐요."), 1: Say.t("박자가 조금씩 엇갈렸지만 재미있는 노래가 됐어요.")},
	}


func prepare() -> void:
	sit_beside_board()
	if _note == null:
		_note = board_text(Rect2(744, 604, 312, 70), Say.t("궤도의 크기와 도는 빠르기는 실제 비율이에요. 별과 행성은 크게 그렸어요."), Ui.SMALL, Ui.INK_SOFT)


func begin() -> void:
	_planets = []
	var band := _band()
	var far := float(band[-1]["away"])
	var slow := float(band[-1]["days"]) if _abroad() else float(_main.session.catalog.get_body("trappist1.h")["orbital_period_days"])
	# e 를 기준으로 빠르기를 정한다. 다른 집안에서는 한가운데 행성이 기준이고, 가장 빠른 행성도 칠 수 있을 만큼만 빠르다.
	var beat: float = PACE[tier] / float(band[band.size() / 2]["days"])
	if _abroad():
		beat = maxf(beat, 1.55 / float(band[0]["days"]))
	else:
		beat = PACE[tier] / float(_main.session.catalog.get_body("trappist1.e")["orbital_period_days"])
	for number: int in range(band.size()):
		var days := float(band[number]["days"])
		_planets.append({
			"letter": band[number]["letter"], "days": days, "period": days * beat * (1.35 if easy else 1.0),
			"radius": float(band[number]["away"]) / far * REACH,
			"start": 1.4 + [0.0, 7.0, 14.0, 19.0, 23.0][_order(number, band.size())],
			"judged": 0, "rung": -9.0, "reply": "", "pitch": BASE * slow / days, "glow": 0.0,
		})
	_score = 0.0
	_all = 0
	_marks_now = []
	pips(10, _marks_now)


func _abroad() -> bool:
	return Exo.has(place)


## 연주할 행성들 [{letter, days, away}] 안쪽부터
func _band() -> Array:
	if not _abroad():
		return (SETS[tier] as Array).map(func(letter: String) -> Dictionary:
			var body: Dictionary = _main.session.catalog.get_body("trappist1.%s" % letter)
			return {"letter": letter, "days": body["orbital_period_days"], "away": body["orbit_radius_km"]})
	var all: Array = ExoWorlds.players(place)
	var want := mini([3, 4, 5][tier], all.size())
	var from := clampi(all.find(place) - want / 2, 0, all.size() - want)
	return all.slice(from, from + want).map(func(id: String) -> Dictionary:
		var row: Array = Exo.row_of(id)
		return {"letter": str(row[Exo.NAME]).right(1), "days": row[Exo.PERIOD], "away": row[Exo.AWAY]})


## 가운데 행성부터 하나씩 끼어든다.
func _order(number: int, count: int) -> int:
	return [[0, 1, 2], [1, 0, 2, 3], [1, 0, 2, 3, 4]][count - 3][number]


## 이 행성이 줄을 지나는 n 번째 순간
func _crossing(planet: Dictionary, count: int) -> float:
	return float(planet["start"]) + float(planet["period"]) * count


func _window() -> float:
	return 0.21 * (1.4 if easy else 1.0)


## 종을 치라는 표시와 실제 판정은 같은 순간에 켜지고 꺼진다.
func _can_ring(planet: Dictionary) -> bool:
	var moment := _crossing(planet, planet["judged"])
	return moment < LENGTH and absf(time - moment) <= _window()


func play(_delta: float) -> void:
	for planet: Dictionary in _planets:
		planet["glow"] = move_toward(planet["glow"], 0.0, _delta * 3.0)
		var moment := _crossing(planet, planet["judged"])
		if moment < LENGTH and time > moment + _window():
			_mark(planet, 0.0)
	# 마지막 종을 제때 맞히면 34초가 지난 뒤에는 새 판정이 없다. 그때도 마지막 칸을 찍는다.
	var part := mini(int(time / LENGTH * 10.0), 10 if time >= LENGTH + _window() else 9)
	if part > _marks_now.size():
		var so_far := _score / maxf(_all, 1.0)
		while _marks_now.size() < part:
			_marks_now.append(2 if so_far >= 0.78 else (1 if so_far >= 0.5 else -1))
		pips(10, _marks_now)
	if time > LENGTH + 0.6:
		var ratio := _score / maxf(_all, 1.0)
		finish_play(3 if ratio >= 0.78 else (2 if ratio >= 0.5 else 1))


func press(name_: String) -> void:
	var number := int(name_) - 1 if name_.is_valid_int() else -1
	if number < 0 or number >= _planets.size():
		return
	var planet: Dictionary = _planets[number]
	planet["glow"] = 1.0
	planet["rung"] = time
	Sfx.note(planet["pitch"], 0.55, 0.5)
	var next := _crossing(planet, planet["judged"])
	if next >= LENGTH:
		return
	if _can_ring(planet):
		var exact := absf(time - next) <= _window() * 0.45
		planet["reply"] = Say.t("딱!") if exact else Say.t("좋아요")
		_mark(planet, 1.0 if exact else 0.7)
	else:
		var late := time > next or (int(planet["judged"]) > 0 and next - time > float(planet["period"]) * 0.5)
		planet["reply"] = Say.t("조금 늦었어요") if late else Say.t("조금 일렀어요")
		if time >= planet["start"] - _window():
			_score = maxf(_score - 0.25, 0.0)


func _mark(planet: Dictionary, points: float) -> void:
	planet["judged"] += 1
	_all += 1
	_score += points
	var at := on_board(STAR_AT + Vector2(planet["radius"], -46))
	if points >= 1.0:
		pop(Say.t("딱!"), at, Ui.STAR, 40)
	elif points > 0.0:
		pop(Say.t("좋아요"), at, Ui.PAPER, 34)


func touch(at: Vector2, kind: String) -> void:
	if kind != "down":
		return
	for number: int in range(_planets.size()):
		if _row(number).has_point(at):
			press(str(number + 1))
			return
	# 줄 위의 가장 가까운 궤도를 눌러도 된다
	var best := -1
	for number: int in range(_planets.size()):
		var spot := STAR_AT + Vector2(_planets[number]["radius"], 0)
		if at.distance_to(spot) < 40.0 and (best < 0 or at.distance_to(spot) < at.distance_to(STAR_AT + Vector2(_planets[best]["radius"], 0))):
			best = number
	if best >= 0:
		press(str(best + 1))


func _row(number: int) -> Rect2:
	var tall := 104.0 if _planets.size() < 5 else 94.0
	return Rect2(744, 56 + number * (tall + 14.0), 300, tall)


func _bell_words(planet: Dictionary) -> String:
	if _can_ring(planet):
		return Say.t("지금 울려요")
	if _crossing(planet, planet["judged"]) >= LENGTH:
		return Say.t("연주를 마쳤어요")
	if time - float(planet["rung"]) < 0.6:
		return planet["reply"]
	if time < float(planet["start"]) - 2.2:
		return Say.t("곧 끼어들어요")
	return Say.t("줄에 닿으면 눌러요")


func paint(c: Control) -> void:
	c.draw_rect(Rect2(0, 0, 716, board_size.y), Ui.NIGHT)
	if _planets.is_empty():
		return
	var seed_ := RandomNumberGenerator.new()
	seed_.seed = 4
	for _count: int in range(60):
		c.draw_circle(Vector2(seed_.randf_range(8, 708), seed_.randf_range(8, 692)), seed_.randf_range(0.8, 1.9), Color(Ui.PAPER, 0.55))
	# 줄
	var to := STAR_AT + Vector2(REACH + 22.0, 0)
	c.draw_line(STAR_AT, to, Ui.PAPER, 3.0, true)
	for number: int in range(_planets.size()):
		var planet: Dictionary = _planets[number]
		var on := time > float(planet["start"]) - 2.2 or phase != "play"
		c.draw_arc(STAR_AT, planet["radius"], 0, TAU, 128, Color(Ui.PAPER, 0.5 if on else 0.16), 2.0, true)
		if on:
			_draw_planet(c, planet, number)
	c.draw_circle(STAR_AT, 34.0, Color("#f2673c"), true, -1.0, true)
	c.draw_circle(STAR_AT, 26.0, Color("#ff9a63"), true, -1.0, true)
	for number: int in range(_planets.size()):
		var planet: Dictionary = _planets[number]
		var spot := STAR_AT + Vector2(planet["radius"], 0)
		var glow: float = 1.0 if phase == "play" and _can_ring(planet) else planet["glow"]
		c.draw_circle(spot, 13.0 + 12.0 * glow, Color(Ui.STAR, 0.25 + 0.6 * glow), true, -1.0, true)
		c.draw_arc(spot, 13.0, 0, TAU, 32, Ui.STAR, 3.0, true)
	# 오른쪽 종 이름표
	for number: int in range(_planets.size()):
		var planet: Dictionary = _planets[number]
		var area := _row(number)
		var on := phase == "play" and _can_ring(planet)
		paper_box(c, area, Ui.STAR if on else Ui.STAMP_PAPER, Ui.INK, 4 if on else 2)
		key_at(c, str(number + 1), area.position + Vector2(40, area.size.y * 0.5))
		c.draw_circle(area.position + Vector2(100, area.size.y * 0.5), 19.0, _color(planet["letter"]), true, -1.0, true)
		words_at(c, str(planet["letter"]), area.position + Vector2(100, area.size.y * 0.5 - 1), 22, Ui.STAMP_PAPER)
		var font := Ui.font("bold")
		var room := area.size.x - 138.0 - 14.0
		var turn := _days(planet["days"])
		c.draw_string(font, area.position + Vector2(138, area.size.y * 0.5 - 2), turn, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.fitted(turn, "bold", 20, room), Ui.INK)
		var told := _bell_words(planet) if phase == "play" else Say.t("종 %d번") % (number + 1)
		c.draw_string(Ui.font(), area.position + Vector2(138, area.size.y * 0.5 + 24), told, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.fitted(told, "text", Ui.SMALL, room), Ui.INK_SOFT)


static func _days(days: float) -> String:
	return Say.fit(Say.t("%.1f일에 한 바퀴") % days) if days < 100.0 else Say.t("%d일에 한 바퀴") % roundi(days)


static func _color(letter: String) -> Color:
	return {"b": Color("#b5533c"), "c": Color("#c0713d"), "d": Color("#a9672e"), "e": Color("#2f7f86"), "f": Color("#3f6fa8"), "g": Color("#4b5f9e"), "h": Color("#64748f")}.get(letter, Ui.AIRBLUE)


func _draw_planet(c: Control, planet: Dictionary, _number: int) -> void:
	var turn := (time - float(planet["start"])) / float(planet["period"])
	if phase != "play":
		turn = -0.18
	var angle := -TAU * turn
	var radius: float = planet["radius"]
	# 지나온 길을 옅게
	for step: int in range(14):
		var a := angle + 0.05 * (step + 1)
		c.draw_circle(STAR_AT + Vector2.from_angle(a) * radius, 8.0 * (1.0 - step / 14.0), Color(_color(planet["letter"]), 0.35 * (1.0 - step / 14.0)))
	var at := STAR_AT + Vector2.from_angle(angle) * radius
	c.draw_circle(at, 17.0, _color(planet["letter"]), true, -1.0, true)
	c.draw_arc(at, 17.0, 0, TAU, 32, Ui.PAPER, 2.0, true)
	words_at(c, str(planet["letter"]), at + Vector2(0, -1), 20, Ui.STAMP_PAPER)


func auto_play(_delta: float) -> void:
	for number: int in range(_planets.size()):
		var planet: Dictionary = _planets[number]
		var moment := _crossing(planet, planet["judged"])
		if moment < LENGTH and time >= moment - 0.008 and time - float(planet["rung"]) > 0.2:
			tap(str(number + 1))
