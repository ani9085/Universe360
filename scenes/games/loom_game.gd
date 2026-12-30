extends "res://scenes/games/game_sheet.gd"
## 별빛 베 짜기(직녀성). 별빛을 무지개로 펼치면 검은 줄이 있다. 본보기와 같은 자리에 검은 실을 넣는다.
## 검은 줄은 별의 겉에 있는 원소가 자기 몫의 빛을 가져간 자리다. 자리는 실제 파장(nm)이다.

const Schema := preload("res://src/contracts/schema.gd")
const Light := preload("res://src/content/starlight.gd")
const FROM := Light.FROM
const TO := Light.TO
const CLOTH := Rect2(90, 372, 900, 168)
const SAMPLE := Rect2(90, 128, 900, 96)
## [이름, 검은 줄의 파장(nm), 알려 주는 말]
const BOLTS: Array = [
	["수소", Light.HYDROGEN, "직녀성의 천이에요. 네 줄 모두 수소가 가져간 빛이에요."],
	["헬륨", [447.1, 501.6, 587.6, 667.8], "헬륨은 땅에서보다 햇빛에서 먼저 발견된 원소예요. 해의 신 헬리오스에서 이름을 땄어요."],
	["햇빛", [430.8, 486.1, 517.3, 589.3, 656.3], "우리 햇빛의 천이에요. 수소와 나트륨, 마그네슘과 철의 줄이 섞여 있어요."],
	["먼 은하", [430.7, 455.7, 510.4, 689.1], "수소 넉 줄이 통째로 붉은 쪽으로 옮겨 갔어요. 우리에게서 멀어지는 은하의 빛이에요."],
]

var _plan: Array = []
var _round := 0
var _lines: Array = []
var _beats: Array = []                    ## 본보기에서 줄마다 실을 당기는 때(초)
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
		_cloth = Light.cloth(Vector2i(CLOTH.size))
	_plan = [[0, 0, 1], [0, 1, 2], [1, 2, 3]][tier]
	_round = 0
	_marks_now = []
	_total = 0
	_lines = BOLTS[_plan[0]][1]
	_beats = Light.beats(_lines, 0.35, _look_seconds() - 0.9)
	_laid = []
	_shuttle = 0.0
	_state = "look"
	_head.text = Say.t("%s의 천") % Say.t(BOLTS[_plan[0]][0])
	write(_foot, "")


func begin() -> void:
	board_heed = SAMPLE.grow_individual(0, 4, 0, 46)   # 본보기와 그 밑에 늘어진 실 끝
	pips(_plan.size(), _marks_now)
	_next_bolt()
	# 첫인사로 손을 흔들었거나 말을 따라 했으면 그때 본 천이다(hello_act.gd)
	var met: String = Schema.bond_of(_main.session.state(), place).get("hello", {}).get("kind", "")
	say(Say.t("인사할 때처럼 실을 당겨 보일게. 순서를 봐 둬!") if met in ["wave", "echo"] else Say.t("실을 하나씩 당겨 보일게. 순서를 봐 둬!"), 2.6)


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
	_beats = Light.beats(_lines, 0.35, _look_seconds() - 0.9)
	_head.text = Say.t("%s의 천") % Say.t(bolt[0]) if bolt[0] != "먼 은하" else Say.t("먼 은하의 천")
	write(_foot, Say.t("검은 줄이 어디 있는지 보아 두세요. 아래 자의 숫자는 빛의 물결 길이예요."))


func _look_seconds() -> float:
	return [3.0, 3.6, 4.2][tier] * (1.4 if easy else 1.0)


func _weave_seconds() -> float:
	return [7.4, 6.2, 5.2][tier] * (1.35 if easy else 1.0)


## 짜는 동안 본보기가 얼마나 보이는지. 익숙해질수록 외워서 짠다.
func _sample_shown() -> float:
	if _state != "weave" or tier == 0 or easy or (tier == 1 and _round == 0):
		return 1.0
	return clampf(1.0 - _clock * 2.0, 0.0, 1.0)


static func _along(nm: float) -> float:
	return Light.along(nm)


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
	Sfx.note(Light.pitch(nm), 0.35, 0.4)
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


## 본보기를 보는 동안 이웃이 첫인사 때처럼 실을 하나씩 당겨 보인다. 북이 지나가는 차례와 같아서, 본 순서대로 누르면 된다.
func _tug(delta: float) -> void:
	for index: int in range(_lines.size()):
		var due: float = _beats[index]
		if _clock >= due and _clock - delta < due:
			Sfx.note(Light.pitch(_lines[index]), 0.3, 0.4)
			stage.guest.look(lerpf(0.5, -0.5, _along(_lines[index])), -0.1)


## 본보기의 실 끝. 아직 당기지 않은 줄은 흐리고, 당기는 동안 크고, 당긴 뒤에는 작게 남아서 붙어 있는 두 줄도 차례가 보인다.
func _draw_ends(c: Control, shown: float) -> void:
	for index: int in range(_lines.size()):
		var nm: float = _lines[index]
		var since := _clock - float(_beats[index]) if _state == "look" else 9.0
		var x := SAMPLE.position.x + SAMPLE.size.x * _along(nm)
		c.draw_rect(Rect2(x - 4.0, SAMPLE.position.y, 8.0, SAMPLE.size.y), Color(Ui.INK, shown * lerpf(0.3, 1.0, clampf(since * 8.0, 0.0, 1.0))))
		if since < 0.0:
			continue
		var out := Light.pull(since)
		var tip := Vector2(x, SAMPLE.end.y + 8.0)
		var end := tip + Vector2(0, 7.0 + 17.0 * out)
		var wide := 6.0 + 5.0 * clampf((Light.PULL - since) * 6.0, 0.0, 1.0)
		c.draw_line(tip, end, Color(Ui.INK, shown), 4.0, true)
		c.draw_circle(end, wide + 3.0, Color(Ui.INK, shown), true, -1.0, true)
		c.draw_circle(end, wide, Color(Light.hue(nm), shown), true, -1.0, true)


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
		_draw_ends(c, shown)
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
			c.draw_line(CLOTH.position + Vector2(x, 0), CLOTH.position + Vector2(x, CLOTH.size.y), Light.hue(lerpf(FROM, TO, x / CLOTH.size.x)).lerp(Ui.STAMP_PAPER, 0.35), 2.0)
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
