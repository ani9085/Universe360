extends "res://scenes/games/game_sheet.gd"
## 소리 찾기(고래자리 타우). 지직거리는 잡음 사이로 다이얼을 천천히 돌려, 종이에 적힌 소리를 찾는다.
## 1960년에 프랭크 드레이크가 전파망원경으로 이 별에 귀를 기울였다(오즈마 계획, 1420MHz 언저리). 그때 들린 것은 지나가던 비행기였다.

const FROM := 1410.0                      ## 다이얼의 왼쪽 끝(MHz)
const TO := 1430.0
const SCOPE := Rect2(90, 300, 900, 200)
const DIAL := Rect2(90, 560, 900, 60)
const NOTE := Rect2(90, 100, 900, 150)
## 이름, 알려 주는 말, 찾은 다음의 이야기
const VOICES := {
	"pulsar": ["똑딱이는 펄서", "시계처럼 고르게 똑, 똑, 똑.", "펄서였어요. 빙글빙글 도는 별이 등대처럼 깜빡인 거예요. 자연이 만든 시계죠."],
	"count": ["수를 세는 신호", "둘, 셋, 다섯, 일곱. 수를 세는 소리.", "쫑긋이 연습으로 보낸 신호였어요. 2, 3, 5, 7은 자연이 혼자 세기 어려운 수라, 누가 보냈다는 뜻이 돼요."],
	"hydrogen": ["수소의 콧노래", "낮고 잔잔하게 우우웅.", "우주에 가장 많은 수소가 내는 소리예요. 1420MHz는 온 우주가 함께 아는 자리라, 드레이크도 여기부터 들었어요."],
	"plane": ["비행기의 전파", "찌익, 하고 갑자기 커지는 소리.", "비행기였어요! 1960년에 드레이크를 깜짝 놀라게 한 신호도 나중에 보니 비행기였대요."],
	"oven": ["전자레인지", "위에서 아래로 뚝 떨어지는 소리.", "전자레인지였어요. 호주의 전파망원경에서도 수수께끼 신호를 쫓다가, 점심을 데우던 전자레인지를 찾아낸 적이 있어요."],
}
const NATURAL_AT := 1420.4                ## 수소의 자리(MHz)

var _plan: Array = []
var _round := 0
var _target := ""
var _stations: Array = []                 ## [{voice, at}]
var _tuned := 1412.0
var _speed := 0.0
var _state := "wait"                      ## wait → seek → told
var _clock := 0.0
var _tries := 0
var _marks_now: Array = []
var _head: Label
var _hint: Label
var _foot: Label
var _players: Dictionary = {}
var _drag := false
var _nudged := false


func info() -> Dictionary:
	return {
		"style": "board",
		"goal": Say.t("잡음 사이에서 종이에 적힌 소리를 찾아요."),
		"how": [[["←", "→"], Say.t("다이얼을 돌려요. 마우스로 끌어도 돼요.")], Say.t("가까워지면 지직거림이 잦아들고 물결이 또렷해져요. 천천히 돌리는 게 비결이에요."), [["Space"], Say.t("이 소리다 싶을 때 눌러요.")]],
		"keys": [[["←", "→"], Say.t("다이얼 돌리기")], [["Space"], Say.t("이 소리예요")]],
		"why_title": Say.t("정말로 별에 귀를 기울인 사람이 있을까요?"),
		"why": Say.t("1960년에 천문학자 프랭크 드레이크가 전파망원경을 고래자리 타우와 다른 별 하나로 돌리고, 150시간쯤 귀를 기울였어요. 이웃의 인사는 들리지 않았지만, 그때부터 사람들은 계속 듣고 있어요. 아직은 아무도 답을 몰라요."),
		"lines": {3: Say.t("귀쫑이보다 귀가 밝아요! 쫑긋이 귀를 쫑긋 세웠어요."), 2: Say.t("잡음 속에서도 잘 찾아냈어요. 귀가 얼얼하죠?"), 1: Say.t("지직, 지직. 다이얼을 아주 조금씩 돌리면 다음엔 더 잘 들릴 거예요.")},
	}


func setup_game(main: Node, given: Dictionary) -> void:
	super(main, given)
	quiet_music = true


func prepare() -> void:
	sit_beside_board()
	if _head == null:
		_head = board_text(Rect2(60, 30, 960, 56), "", 32)
		_head.add_theme_font_override("font", Ui.font("title"))
		_hint = board_text(Rect2(NOTE.position + Vector2(24, 22), Vector2(420, 60)), "", 28)
		_foot = board_text(Rect2(NOTE.position + Vector2(24, 78), Vector2(440, 66)), "", Ui.SMALL, Ui.INK_SOFT)
		_make_players()
	_plan = ["pulsar", "count", "plane"] if tier == 0 else (["count", "hydrogen", "oven", "pulsar"] if tier == 1 else ["plane", "hydrogen", "oven", "count", "pulsar"])
	_round = 0
	_marks_now = []
	_state = "wait"
	_head.text = Say.t("귀를 기울여요")
	write(_hint, "")
	write(_foot, "")


func _make_players() -> void:
	var tone := [[1.0, 1.0], [2.0, 0.2]]
	var count: Array = []
	var at := 0.0
	for number: int in [2, 3, 5]:
		for beat: int in range(number):
			count.append({"from": 660.0, "at": at, "long": 0.09, "loud": 0.5, "fade": 1.0, "tones": tone})
			at += 0.17
		at += 0.3
	var pulsar: Array = []
	for beat: int in range(8):
		pulsar.append({"noise": "band", "from": 1300.0, "at": beat * 0.35, "long": 0.05, "loud": 1.4, "fade": 4.0})
	var recipes := {
		"noise": [{"noise": "band", "from": 2400.0, "ring": 0.1, "long": 2.6, "loud": 0.55, "fade": 0.0, "attack": 0.001}, {"noise": "low", "from": 700.0, "long": 2.6, "loud": 0.3, "fade": 0.0, "attack": 0.001}],
		"pulsar": pulsar,
		"count": count,
		"hydrogen": [{"from": 142.0, "long": 3.0, "loud": 0.5, "fade": 0.0, "attack": 0.001, "tones": [[1.0, 1.0], [2.0, 0.4], [3.0, 0.12]], "wobble": [0.66, 0.02]}],
		"plane": [{"from": 420.0, "to": 980.0, "long": 0.9, "loud": 0.4, "swell": true, "tones": [[1.0, 1.0], [3.0, 0.4]], "wobble": [31.0, 0.04]}, {"noise": "band", "from": 1800.0, "at": 0.2, "long": 0.9, "loud": 0.5, "swell": true}],
		"oven": [{"from": 1900.0, "to": 260.0, "long": 0.5, "loud": 0.4, "fade": 0.6, "tones": tone}, {"from": 1900.0, "to": 260.0, "at": 1.1, "long": 0.5, "loud": 0.4, "fade": 0.6, "tones": tone}],
	}
	var lengths := {"noise": 2.4, "pulsar": 2.8, "count": 2.9, "hydrogen": 3.0, "plane": 2.6, "oven": 2.2}
	for name_: String in recipes:
		var player := AudioStreamPlayer.new()
		player.stream = Sfx.stream_of("radio|" + name_, recipes[name_], lengths[name_], 0.05)
		player.bus = "Field"
		player.volume_db = -80.0
		add_child(player)
		_players[name_] = player


func begin() -> void:
	pips(_plan.size(), _marks_now)
	for name_: String in _players:
		if DisplayServer.get_name() != "headless":
			_players[name_].play()
	_next_sound()


func _next_sound() -> void:
	_target = _plan[_round]
	_stations = []
	var others: Array = VOICES.keys().filter(func(name_: String) -> bool: return name_ != _target)
	for index: int in range(others.size() - 1, 0, -1):
		var swap := rng.randi() % (index + 1)
		var kept: String = others[index]
		others[index] = others[swap]
		others[swap] = kept
	var chosen: Array = [_target] + others.slice(0, [2, 3, 4][tier])
	var spots: Array = []
	for voice: String in chosen:
		var at := NATURAL_AT
		while voice != "hydrogen":
			at = rng.randf_range(FROM + 1.0, TO - 1.0)
			var free := absf(at - NATURAL_AT) > 1.7
			for other: float in spots:
				free = free and absf(at - other) > 1.9
			if free:
				break
		spots.append(at)
		_stations.append({"voice": voice, "at": at})
	_state = "seek"
	_clock = 0.0
	_tries = 0
	_nudged = false
	_speed = 0.0
	_head.text = Say.t("이 소리를 찾아요")
	write(_hint, Say.t(VOICES[_target][0]))
	write(_foot, Say.t(VOICES[_target][1]))


func _width() -> float:
	return [0.62, 0.46, 0.34][tier] * (1.4 if easy else 1.0)


## 그 방송이 지금 얼마나 또렷한가(0..1)
func _clear(station: Dictionary) -> float:
	return exp(-pow((_tuned - float(station["at"])) / _width(), 2.0))


func _nearest() -> Dictionary:
	var best: Dictionary = {}
	for station: Dictionary in _stations:
		if best.is_empty() or _clear(station) > _clear(best):
			best = station
	return best


func press(name_: String) -> void:
	if name_ != "act" or _state != "seek":
		return
	var near := _nearest()
	if near.is_empty() or _clear(near) < 0.55:
		Sfx.play("rim", 0.5)
		pop(Say.t("아직 지직거려요"), _scope_top(), Ui.PAPER, 32)
		return
	if near["voice"] == _target:
		_settle(2 if _tries == 0 and _clock < _patience() * 0.6 else 1)
	else:
		_tries += 1
		Sfx.play("miss")
		pop(Say.t("다른 소리예요"), _scope_top(), Ui.PAPER, 36)
		say(Say.t("그건 %s 소리야.") % _short(near["voice"]), 1.8)
		if _tries >= 3:
			_settle(-1)


static func _short(voice: String) -> String:
	return {"pulsar": Say.t("펄서"), "count": Say.t("내가 연습하는"), "hydrogen": Say.t("수소"), "plane": Say.t("비행기"), "oven": Say.t("전자레인지")}[voice]


func _scope_top() -> Vector2:
	return board.global_position + Vector2(SCOPE.get_center().x, SCOPE.position.y + 30.0)


func _patience() -> float:
	return [60.0, 50.0, 42.0][tier] * (1.5 if easy else 1.0)


func _settle(mark: int) -> void:
	_state = "told"
	_clock = 0.0
	_marks_now.append(mark)
	pips(_plan.size(), _marks_now)
	for station: Dictionary in _stations:
		if station["voice"] == _target:
			_tuned = station["at"]
	_head.text = Say.t("찾았어요!") if mark > 0 else Say.t("여기 있었어요")
	write(_foot, Say.t(VOICES[_target][2]))
	Sfx.play("star" if mark > 0 else "tock")
	if mark == 2:
		stage.hero.cheer(1.0)
		stage.guest.cheer(1.0)


func touch(at: Vector2, kind: String) -> void:
	if _state != "seek":
		return
	match kind:
		"down":
			_drag = DIAL.grow(40.0).has_point(at)
			if not _drag and SCOPE.has_point(at):
				press("act")
		"up":
			_drag = false
	if _drag and kind != "up":
		_tuned = lerpf(FROM, TO, clampf((at.x - DIAL.position.x) / DIAL.size.x, 0.0, 1.0))


func play(delta: float) -> void:
	_clock += delta
	match _state:
		"seek":
			var pull := (1.0 if held.has("right") else 0.0) - (1.0 if held.has("left") else 0.0)
			# 살짝 누르면 조금, 오래 누르면 빠르게
			_speed = move_toward(_speed, pull * 4.6, delta * (3.6 if pull != 0.0 else 26.0))
			_tuned = clampf(_tuned + _speed * delta, FROM, TO)
			if not _nudged and _clock > _patience() * 0.5:
				_nudged = true
				for station: Dictionary in _stations:
					if station["voice"] == _target:
						say(Say.t("조금 더 %s이야.") % (Say.t("오른쪽") if float(station["at"]) > _tuned else Say.t("왼쪽")), 2.4)
			if _clock > _patience():
				_settle(-1)
		"told":
			if _clock > 5.2:
				_round += 1
				if _round >= _plan.size():
					_finish()
					return
				_next_sound()
	_mix(delta)


func _finish() -> void:
	for name_: String in _players:
		_players[name_].stop()
	var stars := 0
	for mark: int in _marks_now:
		stars += maxi(mark, 0)
	finish_play(3 if stars >= _plan.size() * 2 - 1 else (2 if stars >= _plan.size() else 1))


func _mix(delta: float) -> void:
	var loud := {"noise": 0.0}
	var best := 0.0
	for station: Dictionary in _stations:
		var clear := _clear(station)
		loud[station["voice"]] = clear * 0.5
		best = maxf(best, clear)
	loud["noise"] = 0.32 * (1.0 - 0.86 * best) if _state != "wait" else 0.0
	for name_: String in _players:
		var player: AudioStreamPlayer = _players[name_]
		var now := db_to_linear(player.volume_db)
		player.volume_db = linear_to_db(maxf(lerpf(now, float(loud.get(name_, 0.0)), 1.0 - exp(-delta * 14.0)), 0.0001))


func _exit_tree() -> void:
	for name_: String in _players:
		_players[name_].stop()


# ───────────────────────── 그리기 ─────────────────────────

## 소리마다의 물결 모양(-1..1). x 는 초.
static func _shape(voice: String, x: float) -> float:
	match voice:
		"pulsar":
			var t := fposmod(x, 0.35) / 0.35
			return exp(-pow((t - 0.5) / 0.07, 2.0)) * 0.95 - 0.12
		"count":
			var t := fposmod(x, 2.9)
			var at := 0.0
			for number: int in [2, 3, 5]:
				for beat: int in range(number):
					if t >= at and t < at + 0.09:
						return 0.8 * sin((t - at) * TAU * 34.0) * 0.4 + 0.5
					at += 0.17
				at += 0.3
			return -0.12
		"hydrogen":
			return 0.42 * sin(x * TAU * 1.9) + 0.10 * sin(x * TAU * 3.8 + 0.7)
		"plane":
			var t := fposmod(x, 2.6)
			var swell := exp(-pow((t - 0.75) / 0.34, 2.0))
			return swell * 0.9 * sin(t * TAU * (9.0 + 9.0 * t))
		"oven":
			var t := fposmod(x, 1.1)
			return (0.85 - t * 2.6) if t < 0.5 else -0.12
	return 0.0


func paint(c: Control) -> void:
	# 찾을 소리의 본보기
	paper_box(c, NOTE, Ui.PAPER)
	if not _target.is_empty():
		var area := Rect2(NOTE.position + Vector2(490, 18), Vector2(390, 114))
		c.draw_line(Vector2(area.position.x, area.get_center().y), Vector2(area.end.x, area.get_center().y), Ui.PAPER_EDGE, 2.0)
		if tier < 2 or easy or _state == "told":
			_wave(c, area, func(x: float) -> float: return _shape(_target, x), Ui.POSTBOX, 3.0)
		else:
			words_at(c, Say.t("귀로만 찾아요"), area.get_center(), 24, Ui.INK_SOFT)
	# 수신기의 물결
	paper_box(c, SCOPE.grow(6), Ui.INK)
	for line: int in range(1, 9):
		c.draw_line(Vector2(SCOPE.position.x + SCOPE.size.x * line / 9.0, SCOPE.position.y), Vector2(SCOPE.position.x + SCOPE.size.x * line / 9.0, SCOPE.end.y), Color(Ui.PAPER, 0.10), 1.0)
	c.draw_line(Vector2(SCOPE.position.x, SCOPE.get_center().y), Vector2(SCOPE.end.x, SCOPE.get_center().y), Color(Ui.PAPER, 0.18), 1.0)
	var near := _nearest()
	var clear := _clear(near) if not near.is_empty() else 0.0
	var shift := 0.0 if Settings.value("calm") else time * 0.55
	var voice := str(near.get("voice", ""))
	var jitter := floori(time * 24.0)
	_wave(c, SCOPE, func(x: float) -> float:
		var noise := sin(x * 911.7 + jitter * 3.1) * 0.5 + sin(x * 1733.3 + jitter * 1.7) * 0.5
		return noise * (0.62 * (1.0 - clear) + 0.05) + _shape(voice, x + shift) * smoothstep(0.08, 0.9, clear)
	, Ui.STAR if clear > 0.55 else Ui.PAPER, 3.0)
	# 다이얼
	paper_box(c, DIAL.grow_individual(36, 6, 36, 40), Ui.PAPER)
	for step: int in range(41):
		var x := DIAL.position.x + DIAL.size.x * step / 40.0
		c.draw_line(Vector2(x, DIAL.position.y + 10.0), Vector2(x, DIAL.position.y + (34.0 if step % 10 == 0 else (26.0 if step % 2 == 0 else 20.0))), Ui.INK, 2.0)
		if step % 10 == 0:
			words_at(c, str(int(FROM) + step / 2), Vector2(x, DIAL.position.y + 54.0), Ui.SMALL)
	words_at(c, "MHz", Vector2(DIAL.position.x + DIAL.size.x * 0.375, DIAL.position.y + 78.0), Ui.SMALL, Ui.INK_SOFT)
	var needle := DIAL.position.x + DIAL.size.x * (_tuned - FROM) / (TO - FROM)
	c.draw_line(Vector2(needle, DIAL.position.y - 2.0), Vector2(needle, DIAL.position.y + 40.0), Ui.POSTBOX, 5.0)
	c.draw_circle(Vector2(needle, DIAL.position.y + 78.0), 17.0, Ui.POSTBOX, true, -1.0, true)
	c.draw_line(Vector2(needle, DIAL.position.y + 40.0), Vector2(needle, DIAL.position.y + 78.0), Ui.POSTBOX, 3.0)


func _wave(c: Control, area: Rect2, shape: Callable, color: Color, wide: float) -> void:
	var points := PackedVector2Array()
	var steps := int(area.size.x / 3.0)
	for step: int in range(steps + 1):
		var x := step / float(steps)
		points.append(Vector2(area.position.x + area.size.x * x, area.get_center().y - clampf(shape.call(x * area.size.x / 300.0), -1.0, 1.0) * area.size.y * 0.46))
	c.draw_polyline(points, color, wide, true)


func auto_play(_delta: float) -> void:
	if _state != "seek":
		return
	held.clear()
	for station: Dictionary in _stations:
		if station["voice"] != _target:
			continue
		var gap := float(station["at"]) - _tuned
		if absf(gap) < 0.12:
			press("act")
		elif absf(gap) > absf(_speed) * absf(_speed) / 40.0 + 0.02:
			held["right" if gap > 0.0 else "left"] = true
