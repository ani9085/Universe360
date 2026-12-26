extends "res://scenes/games/game_sheet.gd"
## 얼음 밑 노래(유로파). 울림이의 말은 세 음으로 된 노래다. 따라 부르고, 뜻을 맞히고, 노래로 대답한다.
## 소리를 못 들어도 할 수 있게 음의 높낮이를 물결 그림으로도 보여 준다.

const NOTES := {"도": 523.25, "미": 659.25, "솔": 783.99, "라": 880.0}
const ORDER := ["도", "미", "솔", "라"]
const HIGH := {"도": 0.0, "미": 0.4, "솔": 0.72, "라": 1.0}
const BEAT := 0.44
## 물음의 차례. echo 따라 부르기, mean 뜻 맞히기, say 노래로 말하기, line 두 낱말 이어 듣기
const PLANS := [
	["echo", "echo", "mean", "echo", "mean", "say", "mean", "say"],
	["echo", "mean", "echo", "mean", "say", "line", "say", "line"],
	["echo", "mean", "say", "line", "say", "line", "line", "say"],
]

var _words: Array = []                    ## [{song: ["도","미","솔"], mean}]
var _known: Array = []                    ## 배운 낱말 번호
var _number := 0
var _kind := "echo"
var _ask: Array = []                      ## 지금 들은 낱말 번호들
var _options: Array = []
var _state := "sing"                      ## sing → answer → show
var _clock := 0.0
var _sung := 0
var _typed: Array = []
var _slips := 0
var _marks_now: Array = []
var _rings: Array = []                    ## 퍼지는 소리 고리 [{at, age, tone, own}]
var _pads := [0.0, 0.0, 0.0, 0.0]
var _head: Label
var _seen: Array = []                     ## 지금까지 울린 음(그림에 남는다)


func info() -> Dictionary:
	return {
		"style": "board",
		"goal": Say.t("세 음으로 된 말을 배워서 노래로 이야기해요."),
		"how": [[["1", "2", "3", "4"], Say.t("방울을 울려요. 작은 방울일수록 높은 소리예요.")], [["Space"], Say.t("노래를 다시 들어요.")], Say.t("처음에는 따라 부르고, 그다음에는 뜻을 맞혀요. 마지막에는 노래로 대답해요.")],
		"keys": [[["1", "~", "4"], Say.t("방울 울리기")], [["Space"], Say.t("다시 듣기")]],
		"why_title": Say.t("왜 노래로 말할까요?"),
		"why": Say.t("유로파의 두꺼운 얼음 밑은 빛이 닿지 않는 깜깜한 바다예요. 물속에서는 소리가 공기에서보다 네 배쯤 빨리 퍼져서, 지구의 고래도 노래로 멀리 있는 친구를 불러요. 유로파에 정말 누가 사는지는 아직 아무도 몰라요."),
		"lines": {3: Say.t("울림이가 합창단 자리를 하나 비워 두겠대요!"), 2: Say.t("이제 웬만한 인사는 노래로 할 수 있어요."), 1: Say.t("조금 서툴지만 마음은 잘 전해졌어요.")},
	}


func setup_game(main: Node, given: Dictionary) -> void:
	super(main, given)
	quiet_music = true


func prepare() -> void:
	sit_beside_board()
	if _head == null:
		_head = board_text(Rect2(60, 38, 700, 50), "", 30)
		_head.add_theme_font_override("font", Ui.font("title"))
	_words = []
	if _main.session.worlds.is_exo(place):
		_learn_abroad()
		return
	for other: Dictionary in _main.session.worlds.neighbours(place, hero_id):
		var song: Array = []
		for index_: int in range(str(other["song"]).length()):
			var letter := str(other["song"])[index_]
			if NOTES.has(letter):
				song.append(letter)
		if song.size() >= 2:
			_words.append({"song": song, "mean": other["meaning"]})


## 외계행성의 말은 소리마디마다 음 하나를 준다. 처음 나온 마디부터 도, 미, 솔, 라 차례이고, 노래가 겹치면 끝 음을 바꾼다.
func _learn_abroad() -> void:
	var tones := {}
	var songs: Array = []
	for other: Dictionary in _main.session.worlds.neighbours(place, hero_id):
		var word: String = other["song"]
		var song: Array = []
		for index_: int in range(word.length()):
			if not tones.has(word[index_]):
				tones[word[index_]] = ORDER[tones.size() % 4]
			song.append(tones[word[index_]])
		while song in songs:
			song[-1] = ORDER[(ORDER.find(song[-1]) + 1) % 4]
		songs.append(song)
		_words.append({"song": song, "mean": other["meaning"], "word": other["word"]})


func begin() -> void:
	_number = 0
	_known = []
	_marks_now = []
	_rings = []
	pips(8, _marks_now)
	_next_ask()


func _next_ask() -> void:
	_kind = PLANS[tier][_number]
	_slips = 0
	_typed = []
	clear_choices()
	var known := _known.duplicate()
	known.shuffle()
	if _kind == "echo" or known.size() < 2:
		_kind = "echo"
		for number: int in range(_words.size()):
			if number not in _known:
				_ask = [number]
				break
		_head.text = Say.t("이 말은 '%s'예요. 따라 불러 봐요.") % _words[_ask[0]]["mean"] if not str(_words[_ask[0]]["mean"]).is_empty() else Say.t("따라 불러 봐요.")
		if _words[_ask[0]].has("word"):
			_head.text = Say.t("'%s'%s '%s'예요. 따라 불러 봐요.") % [_words[_ask[0]]["word"], Korean.josa(_words[_ask[0]]["word"], "은").trim_prefix(_words[_ask[0]]["word"]), _words[_ask[0]]["mean"]]
	elif _kind == "line":
		_ask = [known[0], known[1]]
		_head.text = Say.t("두 낱말을 이어 불러요. 무슨 뜻일까요?")
	elif _kind == "say":
		_ask = [known[0]]
		_head.text = Say.t("'%s'라고 노래해 봐요.") % _words[_ask[0]]["mean"]
	else:
		_ask = [known[0]]
		_head.text = Say.t("무슨 뜻일까요?")
	_head.text = _fix(_head.text)
	if _kind == "say":
		_state = "answer"
		_seen = []
		_clock = 0.0
	else:
		_sing()


## '친구'예요 / '얼음'이에요, '바다'라고 / '얼음'이라고
func _fix(words: String) -> String:
	var mean: String = _words[_ask[0]]["mean"]
	if Say.tongue != "ko":
		return words
	return words.replace("'%s'예요" % mean, "'%s'%s" % [mean, Korean.josa(mean, "이에요").trim_prefix(mean)]).replace("'%s'라고" % mean, "'%s'%s" % [mean, "이라고" if Korean.josa(mean, "이").ends_with("이") and not Korean.josa(mean, "이").ends_with("가") else "라고"])


func _song() -> Array:
	var all: Array = []
	for number: int in _ask:
		all.append_array(_words[number]["song"])
	return all


func _sing() -> void:
	_state = "sing"
	_clock = -0.35
	_sung = 0
	_seen = []


func play(delta: float) -> void:
	_clock += delta
	for pad: int in range(4):
		_pads[pad] = move_toward(_pads[pad], 0.0, delta * 3.0)
	for index_: int in range(_rings.size() - 1, -1, -1):
		_rings[index_]["age"] += delta
		if _rings[index_]["age"] > 1.5:
			_rings.remove_at(index_)
	match _state:
		"sing":
			var song := _song()
			var pause := 0.35 if _ask.size() > 1 and _sung >= 3 else 0.0
			if _sung < song.size() and _clock >= _sung * BEAT + pause:
				_ring(song[_sung], false)
				_seen.append([song[_sung], false])
				_sung += 1
				stage.guest.talk(0.3)
			elif _sung >= song.size() and _clock > song.size() * BEAT + pause + 0.1:
				_state = "answer"
				_clock = 0.0
				if _kind in ["mean", "line"] and _options_empty():
					_offer()
		"show":
			if _clock > 1.35:
				_number += 1
				if _number >= 8:
					var good := 0
					for mark: int in _marks_now:
						good += maxi(mark, 0)
					finish_play(3 if good >= 14 else (2 if good >= 9 else 1))
				else:
					_next_ask()


func _options_empty() -> bool:
	return not is_instance_valid(_choices)


## 뜻 세 가지 가운데 고르기
func _offer() -> void:
	var right := _meaning(_ask)
	_options = [right]
	var tries := 0
	while _options.size() < 3 and tries < 60:
		tries += 1
		var made: Array = []
		for _slot: int in range(_ask.size()):
			made.append(rng.randi() % _words.size())
		var words := _meaning(made)
		if words not in _options and (made.size() < 2 or made[0] != made[1]):
			_options.append(words)
	_options.shuffle()
	var list: Array = []
	for words: String in _options:
		list.append({"words": words})
	choices(list, 250.0)


func _meaning(numbers: Array) -> String:
	var parts: Array = []
	for number: int in numbers:
		parts.append(str(_words[number]["mean"]))
	return Say.listed(parts)


func _ring(tone: String, own: bool) -> void:
	Sfx.note(NOTES[tone], 0.5, 0.5)
	_rings.append({"tone": tone, "age": 0.0, "own": own})


func press(name_: String) -> void:
	if name_ == "act":
		if _state == "answer" and _kind != "say":
			_sing()
		return
	if not name_.is_valid_int() or _state != "answer":
		return
	var number := int(name_) - 1
	if _kind in ["mean", "line"]:
		if number < _options.size():
			_choose(number)
	elif number < 4:
		_play_pad(number)


func _choose(number: int) -> void:
	if _options[number] == _meaning(_ask):
		mark_choice(number)
		_right()
	else:
		_wrong()
		if _state == "answer":
			_sing()


func _play_pad(number: int) -> void:
	var tone: String = ORDER[number]
	_pads[number] = 1.0
	_ring(tone, true)
	if _typed.is_empty():
		_seen = _seen.filter(func(entry: Array) -> bool: return not entry[1])
	_typed.append(tone)
	_seen.append([tone, true])
	var song := _song()
	var spot := _typed.size() - 1
	if _typed[spot] != song[spot]:
		_typed = []
		_wrong()
		if _state == "answer":
			_seen = []
			if _kind == "echo":
				_sing()
	elif _typed.size() == song.size():
		_right()


func _right() -> void:
	_state = "show"
	_clock = 0.0
	for number: int in _ask:
		if number not in _known:
			_known.append(number)
	_marks_now.append(2 if _slips == 0 else 1)
	pips(8, _marks_now)
	pop(Say.t("통했어요!") if _slips == 0 else Say.t("그거예요!"), board.position + Vector2(540, 300))
	Sfx.play("friend")
	stage.guest.cheer(1.0)


func _wrong() -> void:
	_slips += 1
	Sfx.play("miss")
	if _slips >= 3:
		_state = "show"
		_clock = -0.8
		_marks_now.append(-1)
		pips(8, _marks_now)
		for number: int in _ask:
			if number not in _known:
				_known.append(number)
		_seen = []
		for tone: String in _song():
			_seen.append([tone, false])
		_head.text = Say.t("답은 '%s'. 다음에 또 들려줄게요.") % _meaning(_ask) if _kind in ["mean", "line"] else Say.t("이렇게 불러요: %s") % " ".join(_song().map(func(tone: String) -> String: return Say.t(tone)))
	else:
		pop(Say.t("다시 한번!"), board.position + Vector2(540, 300), Ui.PAPER, 44)


# ── 그림 ──

func _pad_at(number: int) -> Vector2:
	return Vector2(240 + number * 200, 590)


func _pad_size(number: int) -> float:
	return [66.0, 54.0, 45.0, 38.0][number]


func paint(c: Control) -> void:
	# 위는 얼음, 아래는 깊은 바다
	var deep := Color("#0f3050")
	c.draw_rect(Rect2(Vector2.ZERO, board_size), deep)
	for band: int in range(5):
		c.draw_rect(Rect2(0, 128 + band * 118, board_size.x, board_size.y - 128 - band * 118), Color("#0a1f38", 0.22))
	var ice := PackedVector2Array([Vector2(0, 0), Vector2(board_size.x, 0), Vector2(board_size.x, 112)])
	for step: int in range(18, -1, -1):
		ice.append(Vector2(board_size.x * step / 18.0, 112.0 + (14.0 if step % 2 == 0 else -6.0) + 9.0 * sin(step * 2.3)))
	c.draw_colored_polygon(ice, Ui.STAMP_PAPER)
	c.draw_polyline(ice.slice(3), ink_b, 5.0, true)
	if _words.is_empty() or phase == "intro":
		_contour(c, [["도", false], ["미", false], ["솔", false]])
		_draw_pads(c)
		return
	# 배운 말 모음
	var x := board_size.x - 40.0
	for slot: int in range(_known.size() - 1, -1, -1):
		if tier > 0 and _kind == "say":
			break          # 친해지면 외워서 말한다
		var word: Dictionary = _words[_known[slot]]
		x -= 104.0
		if x < 650.0:
			break
		_small_card(c, word, Rect2(x, 144, 92, 88))
	for ring: Dictionary in _rings:
		var from := Vector2(110, 420) if ring["own"] else Vector2(970, 420)
		from.y -= HIGH[ring["tone"]] * 120.0
		var age: float = ring["age"] / 1.5
		for wave: int in range(3):
			var reach: float = (age * 900.0) - wave * (46.0 - HIGH[ring["tone"]] * 20.0)
			if reach > 0.0:
				c.draw_arc(from, reach, -PI * 0.28 if ring["own"] else PI * 0.72, PI * 0.28 if ring["own"] else PI * 1.28, 32, Color(Ui.STAR if ring["own"] else Ui.PAPER, 0.5 * (1.0 - age)), 3.0, true)
	var show := _seen
	if _kind in ["mean", "line"] and tier >= 1 and int(Settings.value("sound")) > 0 and _state != "show":
		show = []       # 귀로만 듣는다(소리를 껐다면 그림을 보여 준다)
		if _state == "answer":
			words_at(c, Say.t("귀 기울여 들어요"), Vector2(540, 360), 34, Ui.PAPER, "title")
	_contour(c, show)
	_draw_pads(c)


## 음의 높낮이를 이은 물결
func _contour(c: Control, seen: Array) -> void:
	if seen.is_empty():
		return
	for own: bool in [false, true]:
		var line := PackedVector2Array()
		var tones: Array = seen.filter(func(entry: Array) -> bool: return entry[1] == own)
		var wide := 150.0 if tones.size() <= 3 and _song_size() <= 3 else 108.0
		var start := 540.0 - wide * (_song_size() - 1) * 0.5
		for slot: int in range(tones.size()):
			line.append(Vector2(start + wide * slot, 452.0 - HIGH[tones[slot][0]] * 170.0 + (12.0 if own else 0.0)))
		var color := Ui.STAR if own else Ui.PAPER
		if line.size() > 1:
			var smooth := PackedVector2Array()
			for index_: int in range(line.size() - 1):
				for step: int in range(13):
					var t := step / 12.0
					smooth.append(Vector2(lerpf(line[index_].x, line[index_ + 1].x, t), lerpf(line[index_].y, line[index_ + 1].y, smoothstep(0.0, 1.0, t))))
			c.draw_polyline(smooth, Color(color, 0.7), 5.0, true)
		for slot: int in range(line.size()):
			c.draw_circle(line[slot], 21.0, color, true, -1.0, true)
			words_at(c, Say.t(tones[slot][0]), line[slot] + Vector2(0, -1), 22, Ui.INK)


func _song_size() -> int:
	return 3 if _ask.is_empty() or phase == "intro" else _song().size()


func _draw_pads(c: Control) -> void:
	var active := phase == "play" and _state == "answer" and _kind in ["echo", "say"]
	for number: int in range(4):
		var at := _pad_at(number) + Vector2(0, 0.0 if Settings.value("calm") else sin(time * 1.6 + number * 1.3) * 5.0)
		var big: float = _pad_size(number) * (1.0 + 0.14 * _pads[number])
		c.draw_circle(at, big, Color(Ui.PAPER, 0.34 + 0.5 * _pads[number]) if active else Color(Ui.PAPER, 0.13), true, -1.0, true)
		c.draw_arc(at, big, 0, TAU, 64, Color(Ui.PAPER, 0.95 if active else 0.35), 3.0, true)
		c.draw_arc(at, big * 0.74, PI * 1.08, PI * 1.42, 20, Color(Ui.PAPER, 0.9 if active else 0.3), 5.0, true)
		words_at(c, Say.t(ORDER[number]), at + Vector2(0, 2), 26, Ui.PAPER if active else Color(Ui.PAPER, 0.45), "title")
		if active:
			key_at(c, str(number + 1), at + Vector2(big + 24.0, big * 0.5))


func _small_card(c: Control, word: Dictionary, area: Rect2) -> void:
	paper_box(c, area, Ui.STAMP_PAPER, ink_a, 2)
	var line := PackedVector2Array()
	for slot: int in range(word["song"].size()):
		line.append(Vector2(area.position.x + 20.0 + 26.0 * slot, area.position.y + 48.0 - HIGH[word["song"][slot]] * 32.0))
	c.draw_polyline(line, ink_b, 3.0, true)
	for point: Vector2 in line:
		c.draw_circle(point, 5.5, ink_a, true, -1.0, true)
	words_at(c, str(word["mean"]), Vector2(area.get_center().x, area.end.y - 16), 18, Ui.INK, "bold", Ui.CLEAR, 0, area.size.x - 12.0)


func touch(at: Vector2, kind: String) -> void:
	if kind != "down" or _kind not in ["echo", "say"]:
		return
	for number: int in range(4):
		if at.distance_to(_pad_at(number)) < _pad_size(number) + 14.0:
			press(str(number + 1))


func auto_play(_delta: float) -> void:
	if _state != "answer" or _clock < 0.35:
		return
	_clock = 0.0
	if _kind in ["mean", "line"]:
		press(str(_options.find(_meaning(_ask)) + 1))
	else:
		press(str(ORDER.find(_song()[_typed.size()]) + 1))
