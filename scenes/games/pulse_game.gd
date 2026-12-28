extends "res://scenes/games/game_sheet.gd"
## 등대 박자 듣기(PSR B1257+12 c). 펄서는 아주 고르게 깜빡인다. 고르지 않은 한 번을 찾고, 그 어긋남이 그리는 물결의 주기를 맞춘다.
## 그사이에 관측 기록 세 장을 견주어, 보이지 않는 행성이 숨은 기록을 고른다. 무엇을 물을지는 ASKS 에 있다.
## 1992년에 처음 확인된 외계행성이 바로 이 방법으로 발견됐다. 물결 놀이의 답은 실제 행성의 공전 주기다.

const BEATS := 11
const STRIP := Rect2(60, 150, 960, 250)
const PLOT := Rect2(90, 130, 900, 380)
const LANE := Rect2(150, 112, 870, 136)   ## 기록 세 장 가운데 첫 장
const LANE_STEP := 146.0
## 기록 세 장을 견주는 물음. sheets 는 [모양, 주기(일), 크기], 첫 장이 답이고 보여 줄 때 섞는다.
## 모양: wave 행성 하나, two 행성 둘, noise 잡음, quake 별이 갑자기 빨라져 어긋남이 한쪽으로만 커진다(별 지진도 까닭의 후보)
const ASKS := {
	"wobble": {"ask": "행성을 숨긴 별은 어느 것일까요?", "tip": "행성이 있으면 어긋남이 되풀이해서 오르내려요.",
		"sheets": [["wave", 74.0, 0.85], ["noise", 0.0, 0.34], ["quake", 0.0, 0.9]], "told": "물결처럼 되풀이되면 행성이에요. 한쪽으로만 기우는 것은 별이 갑자기 빨라진 자국, 들쭉날쭉한 것은 잡음이고요."},
	"near": {"ask": "가장 가까이 도는 행성은 어느 것일까요?", "tip": "가까이 도는 행성일수록 한 바퀴가 짧아요.",
		"sheets": [["wave", 34.0, 0.72], ["wave", 66.0, 0.72], ["wave", 120.0, 0.72]], "told": "물결이 촘촘할수록 한 바퀴가 짧고, 별에 더 가까이 있어요. 태양계에서도 수성은 88일, 지구는 365일이에요."},
	"heavy": {"ask": "가장 무거운 행성은 어느 것일까요?", "tip": "세 행성은 모두 같은 시간에 한 바퀴를 돌아요. 무엇이 다를까요?",
		"sheets": [["wave", 75.0, 1.0], ["wave", 75.0, 0.55], ["wave", 75.0, 0.26]], "told": "무거운 행성일수록 별을 세게 끌어당겨 물결이 높아요. 별도 행성에게 끌려 조금씩 움직여요."},
	"two": {"ask": "행성이 둘 숨어 있는 별은 어느 것일까요?", "tip": "물결 둘이 겹치면 커졌다 작아졌다 해요.",
		"sheets": [["two", 66.5, 0.5], ["wave", 82.0, 0.8], ["noise", 0.0, 0.5]], "told": "크기가 비슷한 물결 둘이 겹쳤어요. 이 별의 진짜 기록이 이렇게 생겨서, 천문학자들은 행성을 한꺼번에 둘이나 찾아냈어요."},
}

var _plan: Array = []
var _number := 0
var _kind := "beat"                       ## beat 박자 찾기, trio 기록 세 장 견주기, wave 물결 맞추기
var _ask := ""                            ## trio 에서 묻는 것
var _sheets: Array = []                   ## 섞어 놓은 기록 [[점들, 답인가], …]
var _asked: Array = []
var _state := "print"                     ## print → answer → show
var _clock := 0.0
var _odd := 0
var _shift := 0.0
var _moments: Array = []                  ## 박자의 자리(0~1)
var _heard := 0
var _cursor := 0
var _slips := 0
var _wrong_at: Array = []
var _period := 60.0                       ## 물결: 지금 맞춘 주기(일)
var _true := 98.2
var _letter := "d"
var _dots: Array = []                     ## [[날, 어긋남]]
var _fit := Vector2.ZERO                  ## 사인·코사인의 크기
var _miss := 1.0
var _marks_now: Array = []
var _head: Label
var _foot: Label


func info() -> Dictionary:
	return {
		"style": "board",
		"goal": Say.t("고른 박자 속의 어긋남을 읽어, 보이지 않는 행성을 찾아요."),
		"how": [[["←", "→"], Say.t("옮겨 가며 골라요.")], [["Space"], Say.t("이거다 싶을 때 눌러요.")], Say.t("어긋난 깜빡임을 찾고, 기록 세 장을 견주어 숨은 행성을 찾고, 물결의 길이를 맞춰요.")],
		"keys": [[["←", "→"], Say.t("옮기기")], [["Space"], Say.t("고르기")]],
		"why_title": Say.t("박자로 어떻게 행성을 찾았을까요?"),
		"why": Say.t("이 별은 1초에 160번 넘게 깜빡이는 펄서예요. 행성이 별을 살짝 끌어당기면 빛이 조금 일찍 오거나 늦게 와요. 1992년에 천문학자 볼시찬과 프레일이 그 어긋남에서, 태양계 밖 행성을 처음으로 확인했어요."),
		"lines": {3: Say.t("등대지기보다 귀가 밝네요! 숨은 행성을 다 찾았어요."), 2: Say.t("숨은 행성을 찾아냈어요. 등대 불빛이 한 번 더 반짝였어요."), 1: Say.t("박자는 까다롭지만, 행성이 숨어 있다는 건 알게 됐어요.")},
	}


func setup_game(main: Node, given: Dictionary) -> void:
	super(main, given)
	quiet_music = true


func prepare() -> void:
	sit_beside_board()
	if _head == null:
		_head = board_text(Rect2(60, 40, 960, 56), "", 32)
		_head.add_theme_font_override("font", Ui.font("title"))
		_foot = board_text(Rect2(60, 560, 960, 110), "", Ui.BODY)


func begin() -> void:
	_plan = [["beat", "beat", "trio", "wave"], ["beat", "trio", "wave", "trio", "wave"], ["beat", "trio", "wave", "trio", "wave"]][tier]
	_asked = []
	_number = 0
	_marks_now = []
	pips(_plan.size(), _marks_now)
	_next_ask()


func _next_ask() -> void:
	_kind = _plan[_number]
	_state = "print"
	_clock = -0.5
	_slips = 0
	_wrong_at = []
	_heard = 0
	if _kind == "beat":
		_odd = rng.randi_range(2, BEATS - 2)
		var size_: float = [[0.34, 0.27, 0.21], [0.26, 0.2, 0.16], [0.21, 0.16, 0.13]][tier][mini(_number, 2)] * (1.25 if easy else 1.0)
		_shift = size_ * (1.0 if rng.randf() < 0.5 else -1.0)
		_moments = []
		for beat: int in range(BEATS):
			_moments.append((beat + 0.5 + (_shift if beat == _odd else 0.0)) / BEATS)
		_cursor = 0
		_head.text = Say.t("박자 하나가 어긋났어요. 몇 번째일까요?")
		write(_foot, Say.t("등대가 깜빡일 때마다 종이에 금이 하나씩 그어져요. 사이가 고르지 않은 곳을 찾아요."))
	elif _kind == "trio":
		_lay_sheets()
	else:
		var body_id: String = ["psr1257.d", "psr1257.c"][0 if _marks_now.size() < 3 or tier == 0 else 1]
		_letter = body_id.right(1)
		_true = float(_main.session.catalog.get_body(body_id)["orbital_period_days"])
		_dots = []
		var turn := rng.randf() * TAU
		for dot: int in range(46):
			var day := 300.0 * (dot + rng.randf_range(0.1, 0.9)) / 46.0
			_dots.append([day, sin(TAU * day / _true + turn) + rng.randfn(0.0, [0.08, 0.13, 0.2][tier])])
		_period = [48.0, 140.0][rng.randi() % 2]
		_solve()
		_head.text = Say.t("어긋남을 모으니 물결이 됐어요. 물결의 길이를 맞춰 봐요.")
		write(_foot, Say.t("점 하나는 빛이 일찍(위) 또는 늦게(아래) 온 만큼이에요. 물결 하나가 행성이 별을 한 바퀴 도는 시간이에요."))


## 기록 세 장을 편다. 처음에는 행성이 있는 별을 찾고, 다음부터는 거리와 무게와 개수를 견준다.
func _lay_sheets() -> void:
	var pool: Array = ["wobble"] if _asked.is_empty() and tier < 2 else (["near", "heavy"] if _asked.is_empty() or tier < 2 else ["two"])
	_ask = pool[rng.randi() % pool.size()]
	_asked.append(_ask)
	var given: Array = ASKS[_ask]["sheets"]
	_sheets = []
	for number: int in range(given.size()):
		_sheets.append([_sheet_dots(given[number][0], given[number][1], given[number][2]), number == 0])
	for number: int in range(_sheets.size() - 1, 0, -1):
		var other := rng.randi() % (number + 1)
		var kept: Array = _sheets[number]
		_sheets[number] = _sheets[other]
		_sheets[other] = kept
	_cursor = 0
	_head.text = Say.t(ASKS[_ask]["ask"])
	write(_foot, Say.t(ASKS[_ask]["tip"]))


## 300일 동안의 어긋남을 점으로 찍는다.
func _sheet_dots(shape: String, period: float, big: float) -> Array:
	var out: Array = []
	var turn := rng.randf() * TAU
	var when := rng.randf_range(90.0, 150.0)
	var rough: float = [0.05, 0.08, 0.11][tier]
	for dot: int in range(54):
		var day := 300.0 * (dot + rng.randf_range(0.15, 0.85)) / 54.0
		var high := rng.randfn(0.0, rough)
		match shape:
			"wave": high += big * sin(TAU * day / period + turn)
			"two": high += big * (sin(TAU * day / 66.5 + turn) + sin(TAU * day / 98.2 + turn * 0.4))
			"noise": high += big * rng.randf_range(-1.0, 1.0)
			"quake": high += lerpf(0.0, -big, clampf((day - when) / (300.0 - when), 0.0, 1.0)) + big * 0.4
		out.append(Vector2(day / 300.0, clampf(high, -1.1, 1.1)))
	return out


func _lane(number: int) -> Rect2:
	return Rect2(LANE.position + Vector2(0, LANE_STEP * number), LANE.size)


## 누른 자리의 기록. 벗어나면 -1
func sheet_under(at: Vector2) -> int:
	for number: int in range(3):
		if _lane(number).grow_individual(96.0, 4.0, 0.0, 4.0).has_point(at):
			return number
	return -1


func _pick_sheet(number: int) -> void:
	if _sheets[number][1]:
		_state = "show"
		_clock = 0.0
		_cursor = number
		_finish_ask(2 if _slips == 0 else 1)
		pop(Say.t("찾았다!"), on_board(_lane(number).get_center() + Vector2(0, -40)))
		write(_foot, Say.t(ASKS[_ask]["told"]))
		Sfx.play("friend")
		stage.guest.cheer(0.9)
	elif number not in _wrong_at:
		_slips += 1
		_wrong_at.append(number)
		Sfx.play("miss")
		if _slips >= 2:
			_state = "show"
			_clock = 0.0
			for right: int in range(3):
				if _sheets[right][1]:
					_cursor = right
			_finish_ask(-1)
			write(_foot, Say.t(ASKS[_ask]["told"]))
		else:
			for step: int in range(1, 3):
				if (number + step) % 3 not in _wrong_at:
					_cursor = (number + step) % 3
					break


## 지금 주기의 물결을 점들에 가장 가깝게 놓아 본다(최소제곱).
func _solve() -> void:
	var ss := 0.0
	var cc := 0.0
	var sc := 0.0
	var ys := 0.0
	var yc := 0.0
	var yy := 0.0
	for dot: Array in _dots:
		var angle: float = TAU * dot[0] / _period
		var s := sin(angle)
		var k := cos(angle)
		ss += s * s
		cc += k * k
		sc += s * k
		ys += dot[1] * s
		yc += dot[1] * k
		yy += dot[1] * dot[1]
	var det := maxf(ss * cc - sc * sc, 0.0001)
	_fit = Vector2((ys * cc - yc * sc) / det, (yc * ss - ys * sc) / det)
	_miss = clampf(1.0 - (_fit.x * ys + _fit.y * yc) / yy, 0.0, 1.0)


func play(delta: float) -> void:
	_clock += delta
	match _state:
		"print":
			if _kind != "beat":
				if _clock > 0.3:
					_state = "answer"
					_clock = 0.0
				return
			var along := _clock / (BEATS * 0.4)
			while _heard < BEATS and along >= _moments[_heard]:
				Sfx.play("tock")
				_heard += 1
			if along > 1.02:
				_state = "answer"
				_clock = 0.0
		"answer":
			if _kind == "wave":
				var way := (1.0 if held.has("right") else 0.0) - (1.0 if held.has("left") else 0.0)
				if way != 0.0:
					_period = clampf(_period + way * delta * 26.0, 25.0, 150.0)
					_solve()
		"show":
			if _clock > {"wave": 2.6, "trio": 4.6, "beat": 1.5}[_kind]:
				_number += 1
				if _number >= _plan.size():
					var good := 0
					for mark: int in _marks_now:
						good += maxi(mark, 0)
					var full := _plan.size() * 2
					finish_play(3 if good >= full - 1 else (2 if good >= int(full * 0.55) else 1))
				else:
					_next_ask()


func press(name_: String) -> void:
	if _kind == "trio" and _state == "show" and _clock > 1.4 and name_ == "act":
		_clock = 9.0                    # 까닭을 다 읽었으면 눌러서 넘긴다
		return
	if _state != "answer":
		return
	if _kind == "beat":
		match name_:
			"left": _cursor = maxi(_cursor - 1, 0)
			"right": _cursor = mini(_cursor + 1, BEATS - 1)
			"act": _choose(_cursor)
			"undo": _again()
	elif _kind == "trio":
		match name_:
			"left", "up": _cursor = wrapi(_cursor - 1, 0, 3)
			"right", "down": _cursor = wrapi(_cursor + 1, 0, 3)
			"act": _pick_sheet(_cursor)
	elif name_ == "act":
		_choose_wave()


## 다시 들려준다
func _again() -> void:
	_state = "print"
	_clock = -0.2
	_heard = 0


func _choose(beat: int) -> void:
	if beat == _odd:
		_state = "show"
		_clock = 0.0
		_finish_ask(2 if _slips == 0 else 1)
		pop(Say.t("찾았다!"), on_board(_beat_at(beat) + Vector2(0, -90)))
		write(_foot, Say.t("맞아요. %d번째가 조금 %s 왔어요.") % [beat + 1, Say.t("늦게") if _shift > 0.0 else Say.t("일찍")])
		Sfx.play("friend")
		stage.guest.cheer(0.9)
	elif beat not in _wrong_at:
		_slips += 1
		_wrong_at.append(beat)
		Sfx.play("miss")
		if _slips >= 3:
			_state = "show"
			_clock = 0.0
			_cursor = _odd
			_finish_ask(-1)
			write(_foot, Say.t("어긋난 건 %d번째였어요. 다음 박자를 들어 봐요.") % (_odd + 1))
		else:
			_again()


func _choose_wave() -> void:
	var off := absf(_period - _true) / _true
	var roomy := 1.6 if easy else 1.0
	if off <= 0.09 * roomy:
		_state = "show"
		_clock = 0.0
		_finish_ask(2 if off <= 0.03 * roomy and _slips == 0 else 1)
		_period = _true
		_solve()
		pop(Say.t("행성이에요!"), on_board(Vector2(540, 180)))
		var name_: String = _main.session.catalog.short_name("psr1257." + _letter)
		write(_foot, Say.fit(Say.t("실제로는 %.1f일에 한 바퀴예요. 보이지 않던 행성 %s 찾았어요.%s") % [_true, Korean.josa(name_, "을"), Say.t(" 바로 지금 서 있는 이곳이에요!") if _letter == "c" else ""]))
		Sfx.play("mission")
		stage.guest.cheer(1.2)
	else:
		_slips += 1
		Sfx.play("miss")
		if _slips >= 3:
			_state = "show"
			_clock = 0.0
			_finish_ask(-1)
			_period = _true
			_solve()
			write(_foot, Say.fit(Say.t("물결의 길이는 %.1f일이었어요. 점과 물결이 겹치는 걸 보세요.") % _true))
		else:
			write(_foot, Say.t("물결이 점들과 아직 어긋나요. 오른쪽 위의 '어긋남'이 가장 작아질 때를 찾아요."))


func _finish_ask(mark: int) -> void:
	_marks_now.append(mark)
	pips(_plan.size(), _marks_now)


func _beat_at(beat: int) -> Vector2:
	return Vector2(STRIP.position.x + STRIP.size.x * _moments[beat], STRIP.get_center().y)


## 번호 동그라미의 한가운데
func _dot_at(beat: int) -> Vector2:
	return Vector2(_beat_at(beat).x, STRIP.end.y + 42.0)


## 누른 자리의 박자. 기록지의 물결과 그 아래 번호가 한 칸이다. 벗어나면 -1
func beat_under(at: Vector2) -> int:
	if not STRIP.grow(20).merge(Rect2(_dot_at(0), Vector2.ZERO).grow(32)).has_point(at):
		return -1
	var best := 0
	for beat: int in range(BEATS):
		if absf(_beat_at(beat).x - at.x) < absf(_beat_at(best).x - at.x):
			best = beat
	return best


func touch(at: Vector2, kind: String) -> void:
	if _state != "answer":
		return
	if _kind == "beat":
		var beat := beat_under(at)
		if beat >= 0:
			_cursor = beat
			if kind == "down":
				_choose(beat)
	elif _kind == "trio":
		var number := sheet_under(at)
		if number >= 0:
			_cursor = number
			if kind == "down":
				_pick_sheet(number)
	elif kind in ["down", "move"] and (kind == "down" or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)) and at.y < 545.0:
		_period = clampf(lerpf(25.0, 150.0, (at.x - PLOT.position.x) / PLOT.size.x), 25.0, 150.0)
		_solve()


# ── 그림 ──

func paint(c: Control) -> void:
	if phase == "intro" or _kind == "beat":
		_paint_strip(c)
	elif _kind == "trio":
		_paint_sheets(c)
	else:
		_paint_wave(c)


func _paint_sheets(c: Control) -> void:
	for number: int in range(_sheets.size()):
		var lane := _lane(number)
		var chosen := number == _cursor and _state == "answer"
		var right: bool = _state == "show" and _sheets[number][1]
		var out: bool = number in _wrong_at
		c.draw_rect(Rect2(lane.position + Vector2(0, 5), lane.size), Color(Ui.NIGHT, 0.2))
		c.draw_rect(lane, Ui.STAMP_PAPER)
		for part: int in range(1, 10):
			var x := lane.position.x + lane.size.x * part / 10.0
			c.draw_line(Vector2(x, lane.position.y), Vector2(x, lane.end.y), Color(ink_b, 0.13), 1.0)
		var middle := lane.get_center().y
		c.draw_line(Vector2(lane.position.x, middle), Vector2(lane.end.x, middle), Color(ink_b, 0.35), 2.0)
		for dot: Vector2 in _sheets[number][0]:
			c.draw_circle(Vector2(lane.position.x + 14.0 + (lane.size.x - 28.0) * dot.x, middle - dot.y * 52.0), 5.0, Color(ink_a, 0.35) if out else ink_a, true, -1.0, true)
		if chosen or right:
			c.draw_rect(lane.grow(3.0), Ui.STAR if right else Ui.AIRBLUE, false, 6.0)
		var at := Vector2(lane.position.x - 48.0, middle)
		if out:
			c.draw_line(at + Vector2(-12, -12), at + Vector2(12, 12), Ui.INK_SOFT, 4.0, true)
			c.draw_line(at + Vector2(12, -12), at + Vector2(-12, 12), Ui.INK_SOFT, 4.0, true)
		else:
			c.draw_circle(at, 26.0, Ui.STAR if right else (Ui.AIRBLUE if chosen else Ui.STAMP_PAPER), true, -1.0, true)
			c.draw_arc(at, 26.0, 0, TAU, 48, Ui.INK, 2.5, true)
			words_at(c, str(number + 1), at + Vector2(0, -1), 26, Ui.PAPER if chosen else Ui.INK)


func _paint_strip(c: Control) -> void:
	# 기록지: 옛 전파망원경은 신호를 긴 종이에 그었다
	c.draw_rect(Rect2(STRIP.position + Vector2(0, 7), STRIP.size), Color(Ui.NIGHT, 0.2))
	c.draw_rect(STRIP, Ui.STAMP_PAPER)
	for column: int in range(49):
		var x := STRIP.position.x + STRIP.size.x * column / 48.0
		c.draw_line(Vector2(x, STRIP.position.y), Vector2(x, STRIP.end.y), Color(ink_b, 0.13), 1.0)
	for row: int in range(11):
		var y := STRIP.position.y + STRIP.size.y * row / 10.0
		c.draw_line(Vector2(STRIP.position.x, y), Vector2(STRIP.end.x, y), Color(ink_b, 0.13), 1.0)
	for column: int in range(24):
		for y: float in [STRIP.position.y + 11.0, STRIP.end.y - 11.0]:
			c.draw_circle(Vector2(STRIP.position.x + 20.0 + 40.0 * column, y), 5.0, tint, true, -1.0, true)
	if _moments.is_empty():
		_moments = []
		for beat: int in range(BEATS):
			_moments.append((beat + 0.5) / BEATS)
		_heard = BEATS
	# 시작을 기다리는 동안 다 그어 두면 답이 미리 보인다
	var along := clampf(_clock / (BEATS * 0.4), 0.0, 1.0) if _state == "print" and phase != "intro" else 1.0
	var line := PackedVector2Array()
	var base := STRIP.position.y + 178.0
	var noise := RandomNumberGenerator.new()
	noise.seed = 9 + _number
	for step: int in range(481):
		var t := step / 480.0
		var wobble := noise.randf_range(-2.4, 2.4)
		if t > along:
			break
		var high := 0.0
		for moment: float in _moments:
			high += exp(-pow((t - moment) * 230.0, 2.0))
		line.append(Vector2(STRIP.position.x + STRIP.size.x * t, base + wobble - high * 122.0))
	if line.size() > 1:
		c.draw_polyline(line, ink_a, 3.5, true)
		if along < 1.0:
			c.draw_circle(line[-1], 7.0, Ui.POSTBOX, true, -1.0, true)
	# 고른 간격의 자(처음에는 보여 준다)
	if (tier == 0 and _number < 2) or _state == "show" or phase == "intro":
		for beat: int in range(BEATS):
			var x := STRIP.position.x + STRIP.size.x * (beat + 0.5) / BEATS
			c.draw_line(Vector2(x, STRIP.end.y - 58), Vector2(x, STRIP.end.y - 32), Color(ink_b, 0.9), 4.0)
	if phase == "play" and _state != "print":
		for beat: int in range(BEATS):
			var at := _dot_at(beat)
			var chosen := beat == _cursor
			if beat in _wrong_at:
				c.draw_line(at + Vector2(-9, -9), at + Vector2(9, 9), Ui.INK_SOFT, 3.0, true)
				c.draw_line(at + Vector2(9, -9), at + Vector2(-9, 9), Ui.INK_SOFT, 3.0, true)
			else:
				c.draw_circle(at, 19.0, (Ui.STAR if _state == "show" and beat == _odd else (Ui.AIRBLUE if chosen else Ui.STAMP_PAPER)), true, -1.0, true)
				c.draw_arc(at, 19.0, 0, TAU, 40, Ui.INK, 2.0, true)
				words_at(c, str(beat + 1), at + Vector2(0, -1), 18, Ui.PAPER if chosen and not (_state == "show" and beat == _odd) else Ui.INK)


func _paint_wave(c: Control) -> void:
	c.draw_rect(Rect2(PLOT.position + Vector2(0, 7), PLOT.size), Color(Ui.NIGHT, 0.2))
	c.draw_rect(PLOT, Ui.STAMP_PAPER)
	var middle := PLOT.get_center().y
	c.draw_line(Vector2(PLOT.position.x, middle), Vector2(PLOT.end.x, middle), Color(ink_b, 0.4), 2.0)
	for month: int in range(1, 10):
		var x := PLOT.position.x + PLOT.size.x * month / 10.0
		c.draw_line(Vector2(x, PLOT.position.y), Vector2(x, PLOT.end.y), Color(ink_b, 0.13), 1.0)
		words_at(c, Say.t("%d일") % (month * 30), Vector2(x, PLOT.end.y - 16), 16, Ui.INK_SOFT, "text")
	var line := PackedVector2Array()
	for step: int in range(241):
		var day := 300.0 * step / 240.0
		var high := _fit.x * sin(TAU * day / _period) + _fit.y * cos(TAU * day / _period)
		line.append(Vector2(PLOT.position.x + PLOT.size.x * step / 240.0, middle - clampf(high, -1.5, 1.5) * 122.0))
	c.draw_polyline(line, Ui.STAR if _state == "show" else ink_b, 6.0, true)
	for dot: Array in _dots:
		c.draw_circle(Vector2(PLOT.position.x + PLOT.size.x * dot[0] / 300.0, middle - clampf(dot[1], -1.5, 1.5) * 122.0), 7.0, ink_a, true, -1.0, true)
	# 물결 하나의 길이
	var wide := PLOT.size.x * _period / 300.0
	var y := PLOT.position.y + 34.0
	c.draw_line(Vector2(PLOT.position.x + 12, y), Vector2(PLOT.position.x + 12 + wide, y), Ui.POSTBOX, 4.0, true)
	for x: float in [PLOT.position.x + 12, PLOT.position.x + 12 + wide]:
		c.draw_line(Vector2(x, y - 10), Vector2(x, y + 10), Ui.POSTBOX, 4.0, true)
	words_at(c, Say.fit(Say.t("%.1f일") % _period), Vector2(PLOT.position.x + 12 + wide * 0.5, y + 26), 26, Ui.POSTBOX_PRESS)
	# 어긋남
	var bar := Rect2(PLOT.end.x - 224, PLOT.position.y + 20, 204, 18)
	words_beside(c, Say.t("어긋남"), Vector2(bar.position.x - 12, bar.get_center().y), -1, 18)
	tube(c, bar.grow(2), _miss)


func auto_play(delta: float) -> void:
	if _state != "answer" or _clock < 0.35:
		return
	if _kind == "beat":
		_choose(_odd)
	elif _kind == "trio":
		for number: int in range(3):
			if _sheets[number][1]:
				_pick_sheet(number)
				return
	elif absf(_period - _true) < 1.5:
		held.clear()
		tap("act")
	else:
		held.clear()
		held["right" if _true > _period else "left"] = true
