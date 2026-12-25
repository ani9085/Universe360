extends "res://scenes/games/game_sheet.gd"
## 별빛 가리기(외계행성). 행성이 별 앞을 지나면 별빛이 살짝 어두워진다. 그 순간마다 소인을 찍어, 같은 간격으로 되풀이되는지 확인한다.
## 망원경에는 별이 점으로만 보이므로, 두 번 그림으로 보여 준 다음에는 밝기 그래프만 남는다.
## 중력렌즈로 찾은 행성에서는 반대로, 별빛이 잠깐 반짝 솟는 순간을 붙잡는다.

const Exo := preload("res://src/catalog/exo_catalog.gd")
const BodyStyle := preload("res://scenes/space/body_style.gd")

const SKY := Rect2(0, 0, 1080, 344)
const STAR_AT := Vector2(540, 184)
const STAR_WIDE := 118.0
const CHART := Rect2(70, 392, 940, 214)
const NOW := 0.8                           ## 그래프에서 '지금'이 놓이는 자리
const SPAN := 8.4                          ## 그래프에 보이는 초
const GRAIN := 0.055                       ## 점과 점 사이(초)
const DIP := 0.44                          ## 그림자 하나의 절반 길이(초)
const DEMOS := 2                           ## 그림으로 보여 주는 횟수
const LENS := 2                            ## 중력렌즈(exo_catalog 의 방법 번호)

var _made: Dictionary = {}
var _lens := false
var _events: Array = []                    ## [{at, kind planet|spot, demo, done}]
var _gaps: Array = []                      ## 구름이 가린 동안 [시작, 끝]
var _stamps: Array = []                    ## 찍은 자리 [{at, good}]
var _round := 3.0
var _depth := 0.5
var _noise := 0.05
var _score := 0.0
var _count := 0
var _last := 0.0
var _marks_now: Array = []
var _star := Color.WHITE
var _hidden := 0.0                         ## 그림이 걷히고 점만 남은 정도
var _head: Label
var _foot: Label
var _specks: Array = []


func info() -> Dictionary:
	if _lensing():
		return {
			"style": "board",
			"goal": Say.t("별빛이 뾰족하게 솟는 순간을 붙잡아요."),
			"how": [Say.t("별빛 그래프가 왼쪽으로 흘러가요. 앞의 별이 뒤의 별빛을 모으면 둥근 언덕이 생겨요."), [["Space"], Say.t("언덕 위로 뾰족한 가시가 솟으면 얼른 눌러요. 행성이 있다는 표시예요.")], Say.t("점 하나만 톡 튀는 것은 속임수예요. 기다렸다가 진짜만 찍어요.")],
			"keys": [[["Space"], Say.t("소인 찍기")]],
			"why_title": Say.t("반짝임으로 행성을 찾는다고요?"),
			"why": Say.t("무거운 것은 빛의 길을 휘게 해요. 그래서 앞에 있는 별과 행성이 뒤에 있는 별빛을 돋보기처럼 모아 줘요."),
			"lines": {3: Say.t("하나도 놓치지 않았어요!"), 2: Say.t("잘 붙잡았어요."), 1: Say.t("순식간이었죠? 언덕이 생기면 마음의 준비를 해요.")},
		}
	return {
		"style": "board",
		"goal": Say.t("별빛이 어두워질 때마다 소인을 찍어요."),
		"how": [Say.t("행성이 별 앞을 지나면 별빛 그래프가 움푹 들어가요."), [["Space"], Say.t("움푹 들어간 자리의 한가운데에서 눌러요.")], Say.t("두 번은 그림으로 보여 줘요. 그다음부터는 그래프를 보며 다음 때를 짐작해요.")],
		"keys": [[["Space"], Say.t("소인 찍기")]],
		"why_title": Say.t("정말 이렇게 행성을 찾을까요?"),
		"why": Say.t("같은 어두워짐이 똑같은 간격으로 되풀이되면 행성이라고 짐작할 수 있어요."),
		"lines": {3: Say.t("박자가 딱 맞았어요!"), 2: Say.t("잘 찾았어요."), 1: Say.t("간격을 마음속으로 세어 보면 다음에는 더 잘 맞아요.")},
	}


func _lensing() -> bool:
	return Exo.has(place) and int(Exo.traits(place)["method"]) == LENS


func prepare() -> void:
	sit_beside_board()
	_made = Exo.traits(place if Exo.has(place) else Exo.id_of("HD 209458 b"))
	_lens = int(_made["method"]) == LENS
	_star = BodyStyle.star_color(float(_made["kelvin"]) if _made["kelvin"] != null else 5500.0)
	if _head == null:
		_head = board_text(Rect2(40, 26, 700, 44), "", 28, Ui.PAPER)
		_head.add_theme_font_override("font", Ui.font("title"))
		_foot = board_text(Rect2(CHART.position.x, CHART.end.y + 34, CHART.size.x, 54), _real_words(), Ui.SMALL, Ui.INK_SOFT)
		var seed_ := RandomNumberGenerator.new()
		seed_.seed = int(_made["seed"])
		for _speck: int in range(70):
			_specks.append([Vector2(seed_.randf_range(10, SKY.size.x - 10), seed_.randf_range(10, SKY.size.y - 10)), seed_.randf_range(0.8, 2.0)])


## 진짜 숫자 한 줄. 그래프는 보기 좋게 부풀려 그렸다는 말을 함께 적는다.
func _real_words() -> String:
	if _lens:
		return Say.t("진짜로는 며칠에서 몇 달에 걸쳐 일어나는 일이에요. 그래프에서는 빨리 돌렸어요.")
	var words := Say.t("그래프의 깊이와 빠르기는 보기 좋게 고쳐 그렸어요.")
	if _made["period"] == null or _made["star_radius"] == null or not _made["sized"]:
		return words
	var share := pow(float(_made["radius"]) * Exo.EARTH_KM / (float(_made["star_radius"]) * Exo.SUN_KM), 2.0) * 100.0
	var part := Say.fit(Say.t("%.1f퍼센트쯤") % share) if share >= 0.1 else (Say.fit(Say.t("%.2f퍼센트쯤") % share) if share >= 0.01 else Say.t("0.01퍼센트보다 적게"))
	return Say.t("진짜로는 %s일마다 한 번, 별빛이 %s 어두워져요. %s") % [_days(float(_made["period"])), part, words]


static func _days(value: float) -> String:
	return Ui.thousands(int(round(value))) if value >= 20.0 else Say.fit("%.1f" % value)


func begin() -> void:
	_events = []
	_gaps = []
	_stamps = []
	_marks_now = []
	_score = 0.0
	_count = 0
	_hidden = 0.0
	_depth = [0.62, 0.5, 0.4][tier]
	_noise = [0.05, 0.10, 0.15][tier] * (0.6 if easy else 1.0)
	if _lens:
		_plan_lens()
	else:
		_plan_transit()
	pips(_scored(), _marks_now)
	write(_head, Say.t("별빛이 언덕처럼 부풀 거예요.") if _lens else Say.t("행성이 별 앞을 지나는 때를 잘 봐요."))


func _plan_transit() -> void:
	_round = [3.1, 3.5, 3.9][tier] + rng.randf_range(-0.2, 0.25)
	var many: int = DEMOS + [6, 7, 8][tier]
	for number: int in range(many):
		_events.append({"at": 2.2 + _round * number, "kind": "planet", "demo": number < DEMOS, "done": false})
	# 별의 얼룩: 간격이 맞지 않는 가짜 그림자
	var spots: int = [0, 2, 3][tier]
	var turns := range(DEMOS, many - 1)
	turns.shuffle()
	for index_: int in range(spots):
		_events.append({"at": 2.2 + _round * (float(turns[index_]) + rng.randf_range(0.4, 0.6)), "kind": "spot", "demo": false, "done": false})
	if tier == 2:
		# 구름이 가린 동안에는 그래프도 멈춘다. 간격을 세어 맞혀야 한다.
		var from: int = DEMOS + 2 + rng.randi() % 3
		_gaps.append([2.2 + _round * from - 0.95, 2.2 + _round * from + 0.95])
	_last = 2.2 + _round * (many - 1) + 1.3


func _plan_lens() -> void:
	_round = 4.6
	var many: int = [5, 6, 7][tier]
	for number: int in range(many):
		var hill := 2.4 + _round * number
		_events.append({"at": hill + rng.randf_range(-0.9, 1.2), "hill": hill, "kind": "planet", "demo": false, "done": false})
		if rng.randf() < [0.0, 0.5, 0.8][tier]:
			_events.append({"at": hill + rng.randf_range(-1.7, -1.2), "kind": "spot", "demo": false, "done": false})
	_last = 2.4 + _round * (many - 1) + 2.6


func _scored() -> int:
	return _events.filter(func(event: Dictionary) -> bool: return event["kind"] == "planet" and not event["demo"]).size()


## 앞뒤로 얼마까지 맞는 것으로 치는지 [앞, 뒤]
func _window() -> Vector2:
	var wide := 1.35 if easy else 1.0
	return Vector2(0.05, 0.85 * wide) if _lens else Vector2(0.36, 0.42) * wide


func play(_delta: float) -> void:
	for event: Dictionary in _events:
		if event["kind"] == "planet" and not event["demo"] and not event["done"] and time > float(event["at"]) + _window().y:
			_judge(event, 0.0)
	if not _lens:
		var over := 2.2 + _round * (DEMOS - 1) + 0.9
		_hidden = smoothstep(over, over + 1.2, time)
		if time > over and not _head.get_meta("shown", false):
			_head.set_meta("shown", true)
			write(_head, Say.t("망원경에는 별이 점으로만 보여요. 이제 그래프로 맞혀요."))
	if time > _last:
		_head.set_meta("shown", false)
		var ratio := _score / maxf(_count, 1.0)
		finish_play(3 if ratio >= 0.78 else (2 if ratio >= 0.48 else 1))


func press(name_: String) -> void:
	if name_ != "act" or phase != "play":
		return
	var window := _window()
	var good: Dictionary = {}
	for event: Dictionary in _events:
		if event["kind"] == "planet" and not event["done"] and time > float(event["at"]) - window.x and time < float(event["at"]) + window.y:
			good = event
	if good.is_empty():
		if _stamps.is_empty() or time - float(_stamps[-1]["at"]) > 0.3:
			_stamps.append({"at": time, "good": false})
			_score = maxf(_score - 0.4, 0.0)
			Sfx.play("tick")
			pop(Say.t("아직이에요"), board.position + Vector2(_x(time), CHART.position.y - 14.0), Ui.PAPER, 28)
		return
	_stamps.append({"at": time, "good": true})
	Sfx.play("stamp")
	if good["demo"]:
		good["done"] = true
		pop(Say.t("이때예요"), board.position + Vector2(_x(time), CHART.position.y - 14.0), Ui.STAR, 32)
		return
	var off := absf(time - float(good["at"])) / (0.5 if _lens else 0.2)
	_judge(good, 1.0 if off <= 1.0 else 0.7)


func _judge(event: Dictionary, points: float) -> void:
	event["done"] = true
	_count += 1
	_score += points
	_marks_now.append(2 if points >= 1.0 else (1 if points > 0.0 else -1))
	pips(_scored(), _marks_now)
	var at := board.position + Vector2(_x(minf(time, float(event["at"]) + 0.2)), CHART.position.y - 14.0)
	if points >= 1.0:
		Sfx.note(659.0, 0.5, 0.4)
		pop(Say.t("딱!"), at, Ui.STAR, 40)
	elif points > 0.0:
		pop(Say.t("좋아"), at, Ui.PAPER, 34)
	else:
		pop(Say.t("지나갔어요"), at, Ui.PAPER, 28)


func touch(_at: Vector2, kind: String) -> void:
	if kind == "down":
		press("act")


func auto_play(_delta: float) -> void:
	for event: Dictionary in _events:
		if event["kind"] == "planet" and not event["done"] and time >= float(event["at"]) + (0.2 if _lens else 0.0):
			press("act")


# ───────────────────────── 그래프 ─────────────────────────

## 그때의 별빛. 보통 때가 1 이다.
func _light(at: float) -> float:
	var light := 1.0
	for event: Dictionary in _events:
		var gap := at - float(event["at"])
		if _lens:
			if event.has("hill"):
				var far := (at - float(event["hill"])) / 0.95
				light += 0.42 / (1.0 + far * far * 1.6) - 0.02
				light += 0.42 * exp(-pow(gap / 0.13, 2.0)) if gap < 0.0 else 0.42 * exp(-pow(gap / 0.30, 2.0))
		elif absf(gap) < 1.2:
			var deep := _depth if event["kind"] == "planet" else _depth * 0.8
			if event["kind"] == "planet":
				light -= deep * (1.0 - smoothstep(DIP - 0.13, DIP + 0.02, absf(gap)))
			else:
				light -= deep * exp(-pow(gap / 0.34, 2.0))
	return light


static func _dice(number: int, salt: float) -> float:
	return fposmod(sin(number * 12.9898 + salt * 78.233) * 43758.5453, 1.0)


func _dot(number: int) -> float:
	var at := number * GRAIN
	# 둘씩 더해 가운데가 두툼한 흩어짐을 만든다.
	var light := _light(at) + _noise * (_dice(number, 1.0) + _dice(number, 2.0) + _dice(number, 3.0) - 1.5) * 1.1
	if _lens:
		for event: Dictionary in _events:
			if event["kind"] == "spot" and int(float(event["at"]) / GRAIN) == number:
				light += 0.5
	return light


func _x(at: float) -> float:
	return CHART.position.x + CHART.size.x * (NOW + (at - time) / SPAN)


func _y(light: float) -> float:
	var low := 0.82 if _lens else 0.22
	var high := 2.0 if _lens else 1.22
	return CHART.end.y - 14.0 - (CHART.size.y - 28.0) * clampf((light - low) / (high - low), 0.0, 1.0)


func _covered(at: float) -> bool:
	for gap: Array in _gaps:
		if at > gap[0] and at < gap[1]:
			return true
	return false


func paint(c: Control) -> void:
	_paint_sky(c)
	# 기록지
	c.draw_rect(Rect2(0, SKY.end.y, board_size.x, board_size.y - SKY.end.y), Ui.PAPER)
	c.draw_line(Vector2(0, SKY.end.y), Vector2(board_size.x, SKY.end.y), Ui.INK, 3.0)
	c.draw_rect(CHART, Ui.STAMP_PAPER)
	for line: int in range(4):
		var high := CHART.position.y + CHART.size.y * (line + 0.5) / 4.0
		c.draw_line(Vector2(CHART.position.x, high), Vector2(CHART.end.x, high), Ui.PAPER_EDGE, 1.0)
	var first := maxi(ceili((time - SPAN * NOW) / GRAIN), 0)
	for number: int in range(first, int(time / GRAIN) + 1):
		var at := number * GRAIN
		if not _covered(at):
			c.draw_circle(Vector2(_x(at), _y(_dot(number))), 3.2, Ui.AIRBLUE, true, -1.0, true)
	for gap: Array in _gaps:
		var from := maxf(_x(gap[0]), CHART.position.x)
		var to := minf(_x(minf(gap[1], time)), CHART.end.x)
		if to > from:
			c.draw_rect(Rect2(from, CHART.position.y, to - from, CHART.size.y), Ui.PAPER_SHADE)
			if to - from > 96.0:
				words_at(c, Say.t("구름"), Vector2((from + to) * 0.5, CHART.get_center().y), Ui.SMALL, Ui.INK_SOFT)
	for mark: Dictionary in _stamps:
		var x := _x(mark["at"])
		if x < CHART.position.x + 4.0:
			continue
		var color := Ui.POSTBOX if mark["good"] else Ui.INK_SOFT
		c.draw_line(Vector2(x, CHART.position.y), Vector2(x, CHART.end.y), Color(color, 0.45), 2.0)
		c.draw_arc(Vector2(x, CHART.end.y - 2.0), 13.0, 0, TAU, 32, color, 3.0, true)
		if mark["good"]:
			c.draw_circle(Vector2(x, CHART.end.y - 2.0), 7.0, color, true, -1.0, true)
	var now := _x(time)
	c.draw_line(Vector2(now, CHART.position.y - 8.0), Vector2(now, CHART.end.y + 8.0), Ui.INK, 3.0)
	c.draw_rect(CHART, Ui.INK, false, 2.0)
	words_at(c, Say.t("지금"), Vector2(now, CHART.position.y - 22.0), Ui.SMALL)
	words_at(c, Say.t("별빛의 밝기"), Vector2(CHART.position.x + 50.0, CHART.position.y - 22.0), Ui.SMALL, Ui.INK_SOFT)


func _paint_sky(c: Control) -> void:
	c.draw_rect(SKY, Ui.NIGHT)
	for speck: Array in _specks:
		c.draw_circle(speck[0], speck[1], Color(Ui.PAPER, 0.5))
	var light := _light(time) if phase == "play" else 1.0
	var cloud := _covered(time)
	if _lens:
		# 앞의 별이 지나가며 뒤의 별빛을 모은다. 언덕이 높을수록 밝은 점이 커진다.
		var bright := clampf(light - 1.0, 0.0, 1.0)
		for ring: int in range(4, 0, -1):
			c.draw_circle(STAR_AT, 9.0 + bright * 30.0 + ring * (6.0 + 16.0 * bright), Color(_star, 0.10), true, -1.0, true)
		c.draw_circle(STAR_AT, 9.0 + bright * 30.0, _star, true, -1.0, true)
		return
	var shown := 1.0 - _hidden
	if shown > 0.01:
		for ring: int in range(3, 0, -1):
			c.draw_circle(STAR_AT, STAR_WIDE + ring * 13.0, Color(_star, 0.09 * shown), true, -1.0, true)
		c.draw_circle(STAR_AT, STAR_WIDE, Color(_star, shown), true, -1.0, true)
		c.draw_circle(STAR_AT, STAR_WIDE * 0.86, Color(_star.lerp(Color.WHITE, 0.22), 0.5 * shown), true, -1.0, true)
		var wide := clampf(_real_size(), 9.0, 30.0)
		for event: Dictionary in _events:
			var gap := time - float(event["at"])
			if event["demo"] and absf(gap) < 1.5:
				# 별의 가장자리를 지나는 때가 그래프가 꺾이는 때와 맞는다.
				var at := STAR_AT + Vector2(gap / DIP * STAR_WIDE, 26.0)
				c.draw_circle(at, wide, Color(Color("#0b1226") if at.distance_to(STAR_AT) < STAR_WIDE else Color("#2a3552"), shown), true, -1.0, true)
	if _hidden > 0.01:
		var size_ := 5.0 + 9.0 * clampf(light, 0.0, 1.2)
		if cloud:
			for puff: int in range(5):
				c.draw_circle(STAR_AT + Vector2(puff * 34.0 - 68.0, 10.0 * sin(puff * 2.1)), 34.0, Color("#8fa0b8", 0.85), true, -1.0, true)
			return
		for ring: int in range(3, 0, -1):
			c.draw_circle(STAR_AT, size_ + ring * 9.0, Color(_star, 0.12 * _hidden * clampf(light, 0.0, 1.2)), true, -1.0, true)
		c.draw_circle(STAR_AT, size_, Color(_star, _hidden), true, -1.0, true)


## 별에 견준 행성의 진짜 크기(그림 속 픽셀). 모르면 적당히.
func _real_size() -> float:
	if _made["star_radius"] == null:
		return 14.0
	return float(_made["radius"]) * Exo.EARTH_KM / (float(_made["star_radius"]) * Exo.SUN_KM) * STAR_WIDE
