extends "res://scenes/games/game_sheet.gd"
## 별빛 베 짜기(직녀성). 별빛을 무지개로 펼치면 검은 줄이 있다. 본보기와 같은 자리에 검은 실을 넣는다.
## 검은 줄은 별의 겉에 있는 원소가 자기 몫의 빛을 가져간 자리다. 자리는 실제 파장(nm)이다.

const FROM := 395.0                       ## 천의 왼쪽 끝(nm)
const TO := 705.0
const CLOTH := Rect2(90, 372, 900, 168)
const SAMPLE := Rect2(90, 128, 900, 96)
## [이름, 검은 줄의 파장(nm), 알려 주는 말]
const BOLTS: Array = [
	["수소", [410.2, 434.0, 486.1, 656.3], "직녀성의 천이에요. 네 줄 모두 수소가 가져간 빛이에요."],
	["헬륨", [447.1, 501.6, 587.6, 667.8], "헬륨은 땅에서보다 햇빛에서 먼저 발견된 원소예요. 해의 신 헬리오스에서 이름을 땄어요."],
	["햇빛", [430.8, 486.1, 517.3, 589.3, 656.3], "우리 햇빛의 천이에요. 수소와 나트륨, 마그네슘과 철의 줄이 섞여 있어요."],
	["먼 은하", [430.7, 455.7, 510.4, 689.1], "수소 넉 줄이 통째로 붉은 쪽으로 옮겨 갔어요. 우리에게서 멀어지는 은하의 빛이에요."],
]

var _plan: Array = []
var _round := 0
var _lines: Array = []
var _laid: Array = []                     ## [{x, near}]  짠 검은 실
var _state := "look"                      ## look 본보기 보기 → weave → judge
var _clock := 0.0
var _shuttle := 0.0                       ## 0..1
var _good: Array = []
var _stray := 0
var _marks_now: Array = []
var _cloth: ImageTexture
var _head: Label
var _foot: Label
var _clack := 0
var _total := 0


func info() -> Dictionary:
	return {
		"style": "board",
		"goal": Say.t("본보기와 같은 자리에 검은 실을 넣어요."),
		"how": [Say.t("북이 왼쪽에서 오른쪽으로 지나가며 무지개 천을 짜요."), [["Space"], Say.t("북이 검은 줄 자리에 왔을 때 눌러서 검은 실을 넣어요.")], Say.t("본보기에 없는 자리에 넣으면 천이 어긋나요.")],
		"keys": [[["Space"], Say.t("검은 실 넣기")]],
		"why_title": Say.t("별빛의 검은 줄은 무엇일까요?"),
		"why": Say.t("원소마다 좋아하는 빛깔이 정해져 있어요. 별빛이 별의 겉을 지날 때 원소가 자기 빛깔을 가져가면, 무지개의 그 자리가 검게 비어요. 그래서 별에 가 보지 않아도 별이 무엇으로 되어 있는지 알 수 있어요. 직녀성은 이렇게 빛을 펼쳐 찍은 첫 별이에요."),
		"lines": {3: Say.t("줄 하나 어긋나지 않았어요. 직녀도 깜짝 놀랄 솜씨예요!"), 2: Say.t("고운 천이 나왔어요. 목도리를 만들어도 되겠어요."), 1: Say.t("조금 삐뚤빼뚤하지만 따뜻한 천이에요. 자를 보며 자리를 외워 봐요.")},
	}


func prepare() -> void:
	sit_beside_board()
	if _head == null:
		_head = board_text(Rect2(60, 34, 960, 56), "", 32)
		_head.add_theme_font_override("font", Ui.font("title"))
		_foot = board_text(Rect2(90, 606, 900, 80), "", Ui.BODY)
		_cloth = _weave_cloth()
	_plan = [[0, 0, 1], [0, 1, 2], [1, 2, 3]][tier]
	_round = 0
	_marks_now = []
	_total = 0
	_lines = BOLTS[_plan[0]][1]
	_laid = []
	_shuttle = 0.0
	_state = "look"
	_head.text = Say.t("%s의 천") % Say.t(BOLTS[_plan[0]][0])
	write(_foot, "")


func begin() -> void:
	pips(_plan.size(), _marks_now)
	_next_bolt()
	say(Say.t("인사할 때처럼 실을 당겨 보일게. 순서를 봐 둬!"), 2.6)


## 파장(nm) → 천의 색. 어린이 눈에도 또렷하게 조금 진하다.
static func hue(nm: float) -> Color:
	var steps: Array = [[395.0, "#6a4c9c"], [425.0, "#5259b8"], [455.0, "#3c7bcb"], [485.0, "#3aa3c4"], [510.0, "#46b088"], [545.0, "#8fc159"], [578.0, "#f0d052"], [600.0, "#f0a244"], [630.0, "#e36a3c"], [665.0, "#c9402f"], [705.0, "#8d2f2b"]]
	for index: int in range(1, steps.size()):
		if nm <= steps[index][0]:
			return Color(str(steps[index - 1][1])).lerp(Color(str(steps[index][1])), (nm - steps[index - 1][0]) / (steps[index][0] - steps[index - 1][0]))
	return Color(str(steps[-1][1]))


## 날실 한 올이 4px. 씨실이 위아래로 엇갈려 지나간 자국을 넣는다.
func _weave_cloth() -> ImageTexture:
	var picture := Image.create(int(CLOTH.size.x), int(CLOTH.size.y), false, Image.FORMAT_RGB8)
	var rng_ := RandomNumberGenerator.new()
	rng_.seed = 5
	for thread: int in range(int(CLOTH.size.x / 4.0)):
		var base := hue(lerpf(FROM, TO, (thread * 4.0 + 2.0) / CLOTH.size.x)).lightened(rng_.randf_range(0.0, 0.07))
		picture.fill_rect(Rect2i(thread * 4, 0, 4, int(CLOTH.size.y)), base)
		picture.fill_rect(Rect2i(thread * 4 + 3, 0, 1, int(CLOTH.size.y)), base.darkened(0.12))
		for row: int in range(int(CLOTH.size.y / 6.0) + 1):
			if (thread + row) % 2 == 0:
				picture.fill_rect(Rect2i(thread * 4, row * 6, 3, 3), base.lightened(0.17))
	return ImageTexture.create_from_image(picture)


func _next_bolt() -> void:
	var bolt: Array = BOLTS[_plan[_round]]
	_lines = bolt[1]
	_laid = []
	_good = []
	_stray = 0
	_shuttle = 0.0
	_clack = 0
	_state = "look"
	_clock = 0.0
	_head.text = Say.t("%s의 천") % Say.t(bolt[0]) if bolt[0] != "먼 은하" else Say.t("먼 은하의 천")
	write(_foot, Say.t("검은 줄이 어디 있는지 보아 두세요. 아래 자의 숫자는 빛의 물결 길이예요."))


func _look_seconds() -> float:
	return [2.6, 3.4, 4.2][tier] * (1.4 if easy else 1.0)


func _weave_seconds() -> float:
	return [7.4, 6.2, 5.2][tier] * (1.35 if easy else 1.0)


## 짜는 동안 본보기가 얼마나 보이는지. 익숙해질수록 외워서 짠다.
func _sample_shown() -> float:
	if _state != "weave" or tier == 0 or easy or (tier == 1 and _round == 0):
		return 1.0
	return clampf(1.0 - _clock * 2.0, 0.0, 1.0)


static func _along(nm: float) -> float:
	return (nm - FROM) / (TO - FROM)


func press(name_: String) -> void:
	if name_ != "act" or _state != "weave" or _shuttle <= 0.005 or _shuttle >= 0.995:
		return
	var nm := lerpf(FROM, TO, _shuttle)
	var near := INF
	var which := -1
	for index: int in range(_lines.size()):
		if index not in _good and absf(float(_lines[index]) - nm) < near:
			near = absf(float(_lines[index]) - nm)
			which = index
	var loose := 1.4 if easy else 1.0
	var at := board.global_position + Vector2(CLOTH.position.x + CLOTH.size.x * _shuttle, CLOTH.position.y - 40)
	_laid.append({"x": _shuttle, "fit": near <= 7.5 * loose})
	Sfx.note(1100.0 * 400.0 / nm, 0.35, 0.4)
	if near <= 3.0 * loose:
		_good.append(which)
		_total += 2
		pop(Say.t("딱!"), at, Ui.STAR, 44)
	elif near <= 7.5 * loose:
		_good.append(which)
		_total += 1
		pop(Say.t("좋아요"), at, Ui.PAPER, 34)
	else:
		_stray += 1
		Sfx.play("miss", 0.6)


func touch(_at: Vector2, kind: String) -> void:
	if kind == "down":
		press("act")


func play(delta: float) -> void:
	_clock += delta
	match _state:
		"look":
			_tug(delta)
			if _clock > _look_seconds():
				_state = "weave"
				_clock = 0.0
				write(_foot, Say.t("북이 검은 줄 자리에 오면 검은 실을 넣어요.") if tier == 0 or easy else Say.t("이제 외운 대로 짜요. 북이 그 자리에 오면 검은 실을 넣어요."))
		"weave":
			_shuttle = minf(_clock / _weave_seconds(), 1.0)
			if floori(_shuttle * 14.0) != _clack:
				_clack = floori(_shuttle * 14.0)
				Sfx.play("shuttle", 0.55, 0.95 + 0.1 * (_clack % 2))
			if _shuttle >= 1.0:
				_judge()
		"judge":
			if _clock > 3.6:
				_round += 1
				if _round >= _plan.size():
					_finish()
					return
				_next_bolt()


## 본보기를 보는 동안 이웃이 첫인사 때처럼 실을 하나씩 당겨 보인다. 북이 지나갈 때와 같은 박자라서, 본 순서대로 누르면 된다.
func _tug(delta: float) -> void:
	for nm: float in _lines:
		var due := _tug_at(nm)
		if _clock >= due and _clock - delta < due:
			Sfx.note(1100.0 * 400.0 / nm, 0.3, 0.4)
			stage.guest.look(lerpf(0.5, -0.5, _along(nm)), -0.1)


func _tug_at(nm: float) -> float:
	return 0.35 + _along(nm) * (_look_seconds() - 0.7)


func _judge() -> void:
	_state = "judge"
	_clock = 0.0
	var whole := _good.size() == _lines.size()
	_marks_now.append(2 if whole and _stray == 0 else (1 if _good.size() * 2 >= _lines.size() else -1))
	pips(_plan.size(), _marks_now)
	Sfx.play("mission" if whole and _stray == 0 else "good")
	write(_foot, Say.t(BOLTS[_plan[_round]][2]))
	if whole and _stray == 0:
		stage.hero.cheer(1.2)
		stage.guest.cheer(1.2)


func _finish() -> void:
	var stars := 0
	for mark: int in _marks_now:
		stars += maxi(mark, 0)
	finish_play(3 if stars >= _plan.size() * 2 - 1 else (2 if stars >= _plan.size() else 1))


func paint(c: Control) -> void:
	# 본보기
	var shown := _sample_shown()
	c.draw_string(Ui.font("bold"), SAMPLE.position + Vector2(0, -14), Say.t("본보기"), HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL, Ui.INK)
	paper_box(c, SAMPLE.grow(6), Ui.STAMP_PAPER)
	c.draw_texture_rect(_cloth, SAMPLE, false, Color(1, 1, 1, 0.25 + 0.75 * shown))
	if shown > 0.02:
		for nm: float in _lines:
			var x := SAMPLE.position.x + SAMPLE.size.x * _along(nm)
			c.draw_rect(Rect2(x - 4.0, SAMPLE.position.y, 8.0, SAMPLE.size.y), Color(Ui.INK, shown))
			var since := _clock - _tug_at(nm) if _state == "look" else -1.0
			if since >= 0.0 and since < 0.6:          # 방금 당긴 실
				var pull := sin(minf(since / 0.6, 1.0) * PI)
				var tip := SAMPLE.position + Vector2(SAMPLE.size.x * _along(nm), SAMPLE.size.y + 8.0)
				c.draw_line(tip, tip + Vector2(0, 13.0 * pull + 4.0), Ui.INK, 5.0, true)
				c.draw_circle(tip + Vector2(0, 13.0 * pull + 8.0), 9.0, Ui.STAR, true, -1.0, true)
	else:
		words_at(c, Say.t("외운 대로 짜 봐요"), SAMPLE.get_center(), 26)
	# 자
	var y := 268.0
	c.draw_line(Vector2(CLOTH.position.x, y), Vector2(CLOTH.end.x, y), Ui.INK, 3.0)
	for nm: int in range(400, 701, 10):
		var x := CLOTH.position.x + CLOTH.size.x * _along(nm)
		c.draw_line(Vector2(x, y), Vector2(x, y + (18.0 if nm % 50 == 0 else 9.0)), Ui.INK, 2.0)
		if nm % 50 == 0:
			words_at(c, str(nm), Vector2(x, y + 34.0), Ui.SMALL)
	# 짜는 천: 아직 짜지 않은 곳은 날실만 보인다
	paper_box(c, CLOTH.grow(8), Ui.STAMP_PAPER)
	var reach := CLOTH.size.x * _shuttle
	for thread: int in range(0, int(CLOTH.size.x / 12.0)):
		var x := thread * 12.0 + 6.0
		if x > reach:
			c.draw_line(CLOTH.position + Vector2(x, 0), CLOTH.position + Vector2(x, CLOTH.size.y), hue(lerpf(FROM, TO, x / CLOTH.size.x)).lerp(Ui.STAMP_PAPER, 0.35), 2.0)
	if reach > 0.5:
		c.draw_texture_rect_region(_cloth, Rect2(CLOTH.position, Vector2(reach, CLOTH.size.y)), Rect2(0, 0, reach, CLOTH.size.y))
	for line: Dictionary in _laid:
		c.draw_rect(Rect2(CLOTH.position.x + CLOTH.size.x * float(line["x"]) - 4.0, CLOTH.position.y, 8.0, CLOTH.size.y), Ui.INK)
	if _state == "judge":
		for index: int in range(_lines.size()):
			var x := CLOTH.position.x + CLOTH.size.x * _along(_lines[index])
			var tip := Vector2(x, CLOTH.position.y - 16.0)
			c.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-11, -18), tip + Vector2(11, -18)]), Ui.AIRBLUE if index in _good else Ui.INK_SOFT)
	else:
		_draw_shuttle(c, CLOTH.position + Vector2(reach, CLOTH.size.y * (0.5 + 0.33 * sin(_shuttle * 44.0))))


func _draw_shuttle(c: Control, at: Vector2) -> void:
	c.draw_line(Vector2(at.x, CLOTH.position.y - 20.0), Vector2(at.x, CLOTH.end.y + 20.0), Ui.POSTBOX, 3.0)
	var points := PackedVector2Array()
	for step: int in range(25):
		var angle := TAU * step / 24.0
		points.append(at + Vector2(cos(angle) * 46.0 * (0.72 + 0.28 * absf(cos(angle))), sin(angle) * 15.0))
	points.remove_at(24)
	print_shape(c, points, Color("#c08a52"), Ui.INK, 3.0)
	c.draw_circle(at, 7.0, Ui.INK, true, -1.0, true)


func auto_play(_delta: float) -> void:
	if _state != "weave":
		return
	var nm := lerpf(FROM, TO, _shuttle)
	for index: int in range(_lines.size()):
		if index not in _good and nm >= float(_lines[index]) - 0.5 and nm < float(_lines[index]) + 6.0:
			tap("act")
			return
