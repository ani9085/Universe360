extends "res://scenes/ui/sheet.gd"
## 이웃과 이야기하는 종이. 화면 아래에 펼쳐지고, 위쪽에는 진짜 둘의 모습이 보인다.
## 이웃은 저마다의 말로 이야기하고, 번역이 자막으로 따라 나온다. 그곳에 처음 왔을 때는 번역기도 말을 몰라서 몸짓으로 먼저 마음을 전한다.
## 첫 만남이면 인사부터 한다. 편지 건네기, 놀기, 부탁, 숨은 물건 묻기를 여기서 고른다.

signal spoke(seconds: float)
signal cheered(face: String)
signal wants_dance
signal wants_game(id: String)
signal asked_hint
signal wants_sky
signal wants_map
signal wants_chart
signal gestured(kind: String)
signal came_home             ## 마지막 편지를 전했다. 봉투가 돌아온 이야기를 펼칠 때
signal demo_over             ## 체험판의 마지막 할 일을 마쳤다

const Schema := preload("res://src/contracts/schema.gd")
const Korean := preload("res://src/core/korean.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Games := preload("res://scenes/games/registry.gd")
const Speech := preload("res://scenes/ui/speech.gd")
const Alien := preload("res://src/content/alien.gd")
const Line := preload("res://scenes/ui/alien_line.gd")
const TongueSheet := preload("res://scenes/ui/tongue_sheet.gd")
const Greetings := preload("res://src/content/greetings.gd")
const Hearing := preload("res://src/content/hearing.gd")
const FirstEnvelope := preload("res://scenes/ui/first_envelope.gd")
const MemoryEnvelope := preload("res://scenes/ui/memory_envelope.gd")
const MarkPick := preload("res://scenes/ui/mark_pick.gd")
const LostMail := preload("res://src/content/lost_mail.gd")
const LostTalk := preload("res://scenes/ui/lost_talk.gd")

const WIDE := 760.0
const NARROW := 600.0          ## 휴대폰에서는 할 일을 두 줄로 나란히 놓아 종이를 낮춘다
const ACTS := 470.0
const LETTER := 860.0         ## 휴대폰에서 편지를 읽는 동안의 폭. 줄바꿈이 줄어 종이가 낮아진다
## 서윤의 봉투에 첫 그림을 고르고 나서 절구가 하는 말
const MARK_SAID := {
	"steps": "나란히 걸은 발자국이네. 달에서는 발자국이 아주 오래 남아. 할머니 것도 그럴 거야.",
	"rabbits": "토끼가 둘이네! 하나는 나고, 하나는 누구일까? 할머니가 보시면 웃으시겠다.",
	"hands": "손을 꼭 잡았네. 보고 있으니까 나도 누구 손을 잡고 싶어졌어.",
}
const MOST := 5              ## 한 번에 보여 주는 단추 수
const FEW := 3               ## 처음에는 이만큼만 보이고, 더 있으면 '다른 이야기 하기' 뒤에 둔다
## 이곳 말로 말했을 때 이웃이 하는 말
const DELIGHT: Array = ["와, 방금 우리말로 한 거야? 한 번만 더 해 줘!", "소리가 조금 웃기지만 다 알아들었어.", "우리 할머니가 들으면 깜짝 놀라실 거야.",
		"너희 말로는 뭐라고 해? 나도 따라 해 볼게.", "발음이 나보다 좋은데? 언제 연습했어?"]

var stops_walk := true
## 첫 만남과 편지, 답장을 읽는 동안에는 쪽지를 미룬다. 편지를 전한 이야기에서는 종이를 덮을 때까지,
## 화면이 작은 기기에서는 이야기하는 내내 미룬다. 종이 위로 둘의 얼굴만 남기기 위해서다.
var quiet_toasts: bool:
	get:
		return _small or _handed or _page in ["first", "understood", "hand", "letter", "mark", "lost", "hear"]
var opens_map: bool:           ## 이야기하다가 바로 지도를 펴도 되는가. 편지를 주고받는 중에는 마저 읽게 한다
	get:
		return _page == "talk"
var remembered := ""           ## 처음 만난 날의 몸짓. 다시 찾아온 자리에서 이 이웃이 그 인사를 먼저 건넨다

var _main: Node
var _where := ""
var _index := 0
var _person: Dictionary = {}
var _small := false            ## 화면이 작은 기기
var _handed := false           ## 이번 이야기에서 편지를 전했다
var _left: VBoxContainer
var _names: HBoxContainer
var _speech: Label
var _extra: VBoxContainer
var _acts: Container
var LEFT := WIDE               ## 이웃의 말이 적히는 폭
var _page := ""
var _story := 0
var _how: Dictionary = {}          ## 이곳의 말. 우리말이 통하는 곳이면 비어 있다
var _line: HFlowContainer
var _links: HBoxContainer
var _last: Dictionary = {}
var _praise := 0
var _hello := ""               ## 방금 첫인사로 고른 몸짓
var _recorded := false         ## 이번 이야기에서 인사를 적었다


func setup_talk(main: Node, place: String, index: int) -> void:
	_build(main, place, index)
	var greeted: bool = index in Schema.bond_of(main.session.state(), place)["greeted"]
	if greeted:
		_say(Say.t("첫 편지가 아직 여기 있어요. 가방에 넣어 갈래요?") if _gives_first() else _person["talk"])
		_show_choices()
		if not remembered.is_empty():
			_extra.add_child(Ui.para(Say.t(Greetings.again(remembered)) % Korean.josa(_person["name"], "이"), LEFT, Ui.BODY, Ui.INK_SOFT))
			gestured.emit.call_deferred("again:" + remembered)
	elif not _how.is_empty() and Schema.bond_of(main.session.state(), place)["greeted"].is_empty():
		_first_contact()
	else:
		_greet()


## 말하는 이와 말, 할 일이 놓일 자리를 만든다
func _build(main: Node, place: String, index: int) -> void:
	_main = main
	_where = place
	_index = index
	var session: RefCounted = main.session
	_person = session.worlds.neighbour(place, index, session.captain_id())
	_small = Touch.on and Touch.grow > 1.1
	LEFT = NARROW if _small else WIDE
	setup(_person["name"], 1280, {"side": "bottom", "shade": false, "head": false})
	var line := Ui.row(40)
	body.add_child(line)
	var left := Ui.column(12)
	left.custom_minimum_size = Vector2(LEFT, 176 if _small else 232)
	_left = left
	line.add_child(left)
	var names := Ui.row(14)
	names.add_child(Ui.title(_person["name"]))
	var kind := Ui.text(session.worlds.species(place), Ui.SMALL, Ui.INK_SOFT)
	kind.size_flags_vertical = Control.SIZE_SHRINK_END
	names.add_child(kind)
	left.add_child(names)
	_names = names
	_how = Alien.tongue(place)
	if not _how.is_empty():
		_links = Ui.row(24)
		_links.size_flags_vertical = Control.SIZE_SHRINK_END
		_links.add_child(Ui.link(Say.t("다시 듣기"), _again, Ui.SMALL))
		_links.add_child(Ui.link(Say.t("이곳 말로 말하기"), _show_words, Ui.SMALL))
		names.add_child(Ui.gap(0))
		names.add_child(_links)
		_line = Line.new()
		_line.setup(LEFT)
		_line.asked.connect(func(word: Dictionary) -> void: _sound(Alien.phrase(_where, [word])))
		left.add_child(_line)
	_speech = Speech.new()
	_speech.setup(_person["name"], LEFT)
	_speech.spoke.connect(func(seconds: float) -> void: spoke.emit(seconds))
	left.add_child(_speech)
	if _line != null:
		_speech.utterer().reached.connect(_line.light)
		_speech.utterer().over.connect(_line.light.bind(-1))
	_extra = Ui.column(8)
	left.add_child(_extra)
	if _small:
		_acts = GridContainer.new()
		_acts.add_theme_constant_override("h_separation", 10)
		_acts.add_theme_constant_override("v_separation", 10)
		_acts.child_order_changed.connect(_fold, CONNECT_DEFERRED)
	else:
		_acts = Ui.column(10)
	_acts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(_acts)
	var shut := Ui.icon_button("close", Say.t("그만 이야기하기 (Esc)"), close)
	shut.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	line.add_child(shut)
	if _small:
		_main.read_quietly.call_deferred(true)      # 종이가 펼쳐진 다음에 둘레를 비운다


## 할 일이 셋이 넘고 두 줄로 나란히 놓아도 글이 다 들어가면 그렇게 놓는다. 글이 긴 말에서는 글자를 조금 줄인다.
func _fold() -> void:
	if not is_instance_valid(_acts) or not _acts.is_inside_tree():
		return
	var buttons: Array = _acts.get_children().filter(func(one: Node) -> bool: return one is Button and not one.is_queued_for_deletion())
	var grid := _acts as GridContainer
	grid.columns = 2 if buttons.size() > 3 else 1
	for one: Button in buttons:
		one.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		one.remove_theme_font_size_override("font_size")
		var size_ := Ui.BODY
		while size_ > Ui.SMALL and one.get_combined_minimum_size().x > (ACTS - 10.0) * 0.5 and grid.columns == 2:
			size_ -= 2
			one.add_theme_font_size_override("font_size", size_)


## 몸짓이 통한 그 순간에 인사한 것으로 적는다. 이야기를 다 듣지 않고 덮거나 껐다 켜도 다시 인사하지 않는다.
func _record_hello() -> void:
	if _recorded or _index in Schema.bond_of(_main.session.state(), _where)["greeted"]:
		return
	var hello := {"type": "GREET", "place_id": _where, "neighbour_id": _index}
	if not _hello.is_empty():
		hello["hello"] = _hello
	_recorded = true               # 친구의 컴퓨터에서는 상태가 조금 늦게 바뀐다
	_main.session.dispatch(hello)


func _greet() -> void:
	_record_hello()
	_say(_person["hello"])
	cheered.emit.call_deferred(_person.get("mood", "happy"))
	_show_word()
	if _gives_first():
		Ui.clear(_acts)
		var take := Ui.action(Say.t("첫 편지 받기"), _hand_over)
		_acts.add_child(take)
		Ui.focus(take)
		return
	_show_choices()


# ── 첫 편지 ──

## 국장님과 이야기하고 있고, 첫 편지가 아직 국장님에게 있다. 인사만 하고 돌아섰어도 다음에 다시 건넨다
func _gives_first() -> bool:
	return _where == Schema.EARTH and _index == 0 and not _main.session.state()["first_letter"]


## 국장님과 이야기하고 있고, 아직 첫 편지를 전하지 않았다
func _leaves_first() -> bool:
	return _where == Schema.EARTH and _index == 0 and int(_main.session.state()["mail"]) == 0


## 국장님이 첫 편지를 건넨다. 누가 누구에게 왜 보내는지는 봉투의 그림이 말해 준다.
func _hand_over() -> void:
	_page = "hand"
	_main.read_quietly(true)
	gestured.emit("hand")
	Sfx.play("letter")
	var post: Dictionary = _main.session.bond.delivery(_main.session.state())
	Ui.clear(_extra)
	_say(Say.t("이 편지부터 부탁해요. 일곱 살 서윤이가 할머니 일로 달토끼에게 묻고 싶은 게 있대요."))
	_extra.add_child(FirstEnvelope.beside(post, _main.session.catalog.short_name(post["to"]), LEFT, _keep_first))
	Ui.clear(_acts)
	var keep := Ui.action(Say.t("가방에 넣기"), _keep_first)
	_acts.add_child(keep)
	Ui.focus(keep)


## 첫 편지를 가방에 넣는다. 단추를 눌러도, 종이의 봉투 그림이나 국장님 손의 봉투를 눌러도 된다
func _keep_first() -> void:
	if _page != "hand":
		return
	_page = "kept"
	gestured.emit("take")
	_main.session.dispatch({"type": "TAKE_LETTER"})
	Ui.clear(_extra)
	_say(Say.t("달까지는 금방이에요. 떠나기 전에 놀이판에서 몸을 풀어도 좋고, 바로 떠나도 좋아요."))
	_show_choices()


## 종이 밖의 화면을 눌렀을 때. 내민 봉투를 누르면 받는다
func _unhandled_input(event: InputEvent) -> void:
	if _page == "hand" and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _main.view.has_method("letter_at") and _main.view.letter_at(event.position):
		get_viewport().set_input_as_handled()
		_keep_first()


# ── 첫 만남 ──

## 이곳에 처음 왔다. 번역기도 아직 말을 몰라서 자막이 비어 있다. 어떤 몸짓이든 통한다.
func _first_contact() -> void:
	_page = "first"
	_main.read_quietly.call_deferred(true)      # 종이가 펼쳐진 다음에 둘레를 비운다
	_links.visible = false
	var said: String = Say.source(_person["hello"])
	_last = Alien.speak(_where, said, TongueSheet.lexicon(_main.session, _where))
	_line.write(_last, _how)
	_speech.say_in(_last, _how, "……?")
	_extra.add_child(Ui.para(Say.t("번역기도 처음 듣는 말이에요. 말 대신 마음을 전해 볼까요?"), LEFT, Ui.BODY, Ui.INK_SOFT))
	Ui.clear(_acts)
	var first: Button
	for kind: String in Greetings.KINDS:
		var one := Ui.button(Say.t(Greetings.button(kind)), _gesture.bind(kind))
		_acts.add_child(one)
		if first == null:
			first = one
	Ui.focus(first)


## 작은 화면에서는 몸짓을 주고받는 동안 종이를 한 줄로 낮춰서, 둘의 모습과 땅그림이 보이게 한다.
func _lower(on: bool) -> void:
	if not _small:
		return
	_names.visible = not on
	_line.visible = not on
	_left.custom_minimum_size = Vector2(LEFT + 190.0, 0) if on else Vector2(LEFT, 176)
	_speech.custom_minimum_size.x = _left.custom_minimum_size.x
	_acts.size_flags_vertical = Control.SIZE_SHRINK_CENTER if on else Control.SIZE_FILL


func _gesture(kind: String) -> void:
	_page = "understood"
	_hello = kind
	_record_hello()
	gestured.emit("hello:" + kind)
	Ui.clear(_extra)
	_speech.hush()
	_speech.say(Greetings.told(_where, kind, Korean.josa(_person["name"], "이")))
	var word := {"raw": _person.get("song", _person["word"]), "text": _person["word"], "gloss": _person["meaning"], "known": true}
	_last = Alien.phrase(_where, [word])
	_line.write(_last, _how, 44.0)
	_sound(_last)
	_lower(true)
	if not _small:
		_extra.add_child(Ui.para(Say.t("번역기가 첫 낱말을 알아들었어요. '%s'에는 '%s'라는 뜻이 있대요. 말이 달라도 마음은 통해요.") % [_person["word"], _person["meaning"]], LEFT, Ui.BODY, Ui.INK))
	Ui.clear(_acts)
	var next := Ui.action(Say.t("이야기 나누기"), func() -> void:
		Ui.clear(_extra)
		_lower(false)
		_links.visible = true
		_greet()
	)
	_acts.add_child(next)
	Ui.focus(next)


# ── 말하기 ──

func _say(words: String) -> void:
	_speech.visible = true
	if _how.is_empty():
		_speech.say(words)
		return
	_last = Alien.speak(_where, Say.source(words), TongueSheet.lexicon(_main.session, _where))
	_line.visible = true
	_line.write(_last, _how, Line.TALL, Hearing.ripe(_where, _heard()))
	_speech.say_in(_last, _how, words)


func _sound(spoken: Dictionary) -> void:
	_speech.utterer().play(spoken, _how["voice"], _person["name"])
	spoke.emit(Alien.seconds(spoken) + 0.2)


func _again() -> void:
	if not _last.is_empty():
		_sound(_last)


func _quiet() -> void:
	_speech.hush()
	_speech.visible = false          # 빈 줄까지 치워서 그만큼 둘의 모습이 더 보인다
	if _line != null:
		_line.visible = false


## 배운 낱말로 말을 건다. 어떤 낱말이든 이웃이 반가워한다.
func _show_words() -> void:
	if _page != "talk":
		return
	_page = "words"
	Ui.clear(_acts)
	var known := TongueSheet.lexicon(_main.session, _where).filter(func(entry: Dictionary) -> bool: return entry["known"])
	var first: Button
	for entry: Dictionary in known.slice(0, MOST - 1):
		var one := Ui.button("%s  %s" % [entry["text"], entry["gloss"]], _speak.bind(entry))
		_acts.add_child(one)
		if first == null:
			first = one
	_acts.add_child(Ui.button(Say.t("다른 이야기 하기"), func() -> void:
		Ui.clear(_extra)
		_show_choices()
	))
	Ui.focus(first if first != null else _acts.get_child(0))


func _speak(entry: Dictionary) -> void:
	Ui.clear(_extra)
	gestured.emit("echo")
	_say(Say.t(DELIGHT[_praise % DELIGHT.size()]))
	_praise += 1
	cheered.emit("wow")
	_extra.add_child(Ui.para(Say.t("내가 '%s' 하고 말했어요.") % entry["text"], LEFT, Ui.SMALL, Ui.INK_SOFT))


# ── 번역기를 끄고 듣기 ──

func _heard() -> int:
	return int(Schema.bond_of(_main.session.state(), _where)["heard"])


## 지금 들을 수 있는 마디. 없으면 -1
func _line_waiting() -> int:
	return -1 if _how.is_empty() else Hearing.waiting(_where, _heard(), TongueSheet.lexicon(_main.session, _where))


## 이웃이 배운 낱말로만 짧게 말한다. 번역은 나오지 않고, 무슨 뜻인지는 글자를 읽고 고른다.
func _listen(step: int) -> void:
	_page = "hear"
	_main.read_quietly(true)
	_links.visible = false
	Ui.clear(_extra)
	_speech.hush()
	_speech.visible = false
	var book := TongueSheet.lexicon(_main.session, _where)
	_last = Hearing.told(_where, Hearing.lines(_where)[step][0], book)
	_line.visible = true
	_line.write(_last, _how, 40.0, Hearing.ripe(_where, Hearing.COUNT if step == Hearing.COUNT - 1 else step))
	_sound(_last)
	_extra.add_child(Ui.para(Say.t("번역기를 껐어요. 뭐라고 했을까요?"), LEFT, Ui.BODY, Ui.INK))
	if _line.veiled() > 0:
		_extra.add_child(Ui.para(Say.t("모르는 낱말은 눌러 봐요. 뜻이 보여요."), LEFT, Ui.SMALL, Ui.INK_SOFT))
	var links := Ui.row(24)
	links.add_child(Ui.link(Say.t("다시 듣기"), _again, Ui.SMALL))
	links.add_child(Ui.link(Say.t("다음에 들을래요"), _stop_listening, Ui.SMALL))
	_extra.add_child(links)
	Ui.clear(_acts)
	var first: Button
	for meaning: String in Hearing.choices(_where, step, book):
		var one := _wide(Ui.button(Say.t(meaning)))
		one.set_meta("meaning", meaning)
		one.pressed.connect(_guess.bind(step, meaning, one))
		_acts.add_child(one)
		if first == null:
			first = one
	Ui.focus(first)


## 긴 말은 두 줄로 접히는 단추. 한 낱말만 아래로 떨어지지 않게 두 줄의 길이가 가장 비슷한 곳에서 나눈다
func _wide(button: Button) -> Button:
	const WIDTH := 430.0
	var words := button.text
	var font := button.get_theme_font("font")
	var tall := button.get_theme_font_size("font_size")
	var long := func(part: String) -> float: return font.get_string_size(part, HORIZONTAL_ALIGNMENT_LEFT, -1, tall).x
	if long.call(words) > WIDTH - 56.0:
		var best := long.call(words) as float
		for at: int in range(1, words.length() - 1):
			if words[at - 1] in [" ", "、", "，"]:
				var most: float = maxf(long.call(words.left(at).strip_edges()), long.call(words.substr(at)))
				if words[at - 2] in [",", ":"]:          # 쉼표 다음이면 조금 덜 고르더라도 거기서 나눈다
					most *= 0.8
				if most < best:
					best = most
					button.text = words.left(at).strip_edges() + "\n" + words.substr(at)
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.custom_minimum_size.x = WIDTH
	return button


func _stop_listening() -> void:
	Ui.clear(_extra)
	_links.visible = true
	_say(_person["talk"])
	_show_choices()


func _guess(step: int, meaning: String, button: Button) -> void:
	if meaning != Hearing.lines(_where)[step][1]:
		# 틀린 것이 아니라 아직 덜 들린 것이다. 이웃이 낱말마다 쉬어 가며 다시 말하고, 그때마다 뜻이 보인다
		button.disabled = true
		cheered.emit("calm")
		_say_slowly()
		return
	var before := Hearing.ripe(_where, step)
	_main.session.dispatch({"type": "HEAR", "place_id": _where, "step": step})
	Sfx.play("stamp")
	cheered.emit("love" if step == Hearing.COUNT - 1 else "happy")
	_line.lift()
	Ui.clear(_extra)
	Ui.clear(_acts)
	_extra.add_child(Ui.letter(Say.t(meaning), LEFT, 38))
	if step == Hearing.COUNT - 1:
		_answer_back()
		return
	var fresh: Array = []
	for word: Dictionary in _last["words"]:
		if word["known"] and word["means"] not in before and word["gloss"] not in fresh:
			fresh.append(word["gloss"])
	if not fresh.is_empty():
		_extra.add_child(Ui.para(Say.t("이제 뜻이 없어도 읽는 낱말: %s") % ", ".join(fresh), LEFT, Ui.SMALL, Ui.INK_SOFT))
	_finish_listening()


func _finish_listening() -> void:
	var done := Ui.action(Say.t("다른 이야기 하기"), _stop_listening)
	_acts.add_child(done)
	Ui.focus(done)


## 낱말마다 쉬어 가며 다시 말한다. 소리가 닿은 낱말부터 뜻이 보인다.
func _say_slowly() -> void:
	var slow: Dictionary = _last.duplicate(true)
	for index: int in range(slow["beats"].size()):
		var beat: Dictionary = slow["beats"][index]
		beat["rest"] = float(beat["rest"]) * 1.5
		if index + 1 < slow["beats"].size() and slow["beats"][index + 1]["word"] != beat["word"]:
			beat["rest"] += 0.35
	_sound(slow)
	var voice: Node = _speech.utterer()
	if not voice.reached.is_connected(_line.lift):
		voice.reached.connect(_line.lift)
		voice.over.connect(func() -> void: voice.reached.disconnect(_line.lift), CONNECT_ONE_SHOT)


## 마지막 한마디를 알아들었다. 이번에는 내가 이곳 말로 대답한다. 어느 대답이나 통한다.
func _answer_back() -> void:
	_extra.add_child(Ui.para(Say.t("번역기 없이 알아들었어요! 이번에는 이곳 말로 대답해 볼까요?"), LEFT, Ui.BODY, Ui.INK_SOFT))
	var first: Button
	for reply: Array in Hearing.REPLIES:
		var spoken := Hearing.told(_where, reply[0], TongueSheet.lexicon(_main.session, _where))
		var one := Ui.button(" ".join(spoken["words"].map(func(word: Dictionary) -> String: return word["text"])), _answer.bind(spoken, reply[1]))
		_acts.add_child(one)
		if first == null:
			first = one
	Ui.focus(first)


func _answer(spoken: Dictionary, meaning: String) -> void:
	_last = spoken
	_line.write(_last, _how, 40.0)
	_speech.utterer().play(_last, _how["voice"], str(_main.session.captain_id()), 1.25)
	gestured.emit("echo")
	cheered.emit("love")
	Ui.clear(_extra)
	Ui.clear(_acts)
	_extra.add_child(Ui.letter(Say.t(meaning), LEFT, 38))
	_extra.add_child(Ui.para(Say.t("번역기는 꺼져 있었어요. 그래도 둘 다 알아들었어요."), LEFT, Ui.BODY, Ui.INK_SOFT))
	_finish_listening()


## 처음 배운 말 한마디.
func _show_word() -> void:
	Ui.clear(_extra)
	var line := Ui.row(18)
	line.add_child(Ui.title(_person["word"], 46))
	var mean := Ui.text(Say.t("이곳 말로 '%s'") % _person["meaning"], Ui.BODY, Ui.INK_SOFT)
	mean.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(mean)
	_extra.add_child(line)
	gestured.emit.call_deferred("word")


## 이곳 말의 낱말이 지금 종이에 보이는가
func shows_word() -> bool:
	return _line != null and _line.visible


# ── 할 수 있는 일 ──

## all: 손에 든 편지가 있어도 할 수 있는 일을 모두 펼친다
func _show_choices(all: bool = false) -> void:
	if _page != "talk":
		gestured.emit("away")
	_page = "talk"
	_main.read_quietly(quiet_toasts)
	if _small:
		_left.custom_minimum_size.x = LEFT
	Ui.clear(_acts)
	var session: RefCounted = _main.session
	var state: Dictionary = session.state()
	var bond := Schema.bond_of(state, _where)
	var post: Dictionary = session.bond.delivery(state)
	var mine: bool = not post.is_empty() and state["first_letter"] and post["to"] == _where and post["to_name"] == _person["name"]
	var first: Button
	if mine:
		first = Ui.action(Say.t("봉투 보여 주기"), _show_pictures) if post.get("shows", false) else Ui.action(Say.t("편지 건네기"), _show_letter)
		_acts.add_child(first)
	elif _gives_first():
		first = Ui.action(Say.t("첫 편지 받기"), _hand_over)
		_acts.add_child(first)
		mine = true
	elif _leaves_first():
		first = Ui.action(Say.t("지도 펴고 떠나기"), func() -> void: wants_chart.emit())
		_acts.add_child(first)
		mine = true
	elif _mark_waits(state):
		first = Ui.action(Say.t("봉투에 그림 그리기"), _show_marks.bind(_show_choices.bind(false)))
		_acts.add_child(first)
		mine = true
	var lost := LostMail.held(state)
	if not lost.is_empty() and _where != Schema.EARTH and _where not in LostMail.asked(state, lost["id"]):
		var show := Ui.button(Say.t("지워진 봉투 보여 주기"), _show_lost.bind(lost)) if mine else Ui.action(Say.t("지워진 봉투 보여 주기"), _show_lost.bind(lost))
		_acts.add_child(show)
		if first == null:
			first = show
		mine = true
	if mine and not all and not _leaves_first():
		# 지금 할 일은 하나다. 놀이와 춤은 한 번 더 눌러 펼친다
		_acts.add_child(Ui.button(Say.t("다른 이야기 하기"), _show_choices.bind(true)))
		Ui.focus(first)
		return
	var room := 9 if lost.is_empty() else MOST          # 봉투를 보여 줄 때는 다른 할 일을 조금 줄인다
	var wait: int = session.bond.game_wait(state, _where)
	for id: String in session.worlds.games(_where):
		var main_one: bool = id == session.worlds.game(_where)
		var ask := func() -> void: wants_game.emit(id)
		var words := _game_words(id, wait)
		var play := Ui.button(words, ask) if mine or not main_one else Ui.action(words, ask)
		play.disabled = wait > 0
		play.set_meta("wait", wait)
		play.set_meta("game", id)
		_acts.add_child(play)
		if first == null and wait <= 0:
			first = play
		if mine and not all:
			break
	if mine and not all:
		_acts.add_child(Ui.button(Say.t("다른 이야기 하기"), _show_choices.bind(true)))
		Ui.focus(first)
		return
	# 이 이웃하고만 할 수 있는 일을 앞에 둔다
	var wish: Dictionary = session.worlds.wish(_where)
	if not wish.is_empty() and not bond["gift"] and int(wish.get("from", 0)) == _index:
		_acts.add_child(Ui.button(Say.t("재료 나눠 주기"), _show_wish))
	if _index == session.bond.map_keeper(_where) and not bond["dug"] and _acts.get_child_count() < room:
		_acts.add_child(Ui.button(Say.t("보물 지도 보기"), func() -> void: wants_map.emit()))
	var step := _line_waiting()
	if step >= 0:
		_acts.add_child(Ui.button(Say.t("번역기 끄고 듣기"), _listen.bind(step)))
	if session.bond.level(state, _where) >= session.balance.gaze_level() and _acts.get_child_count() < room:
		_acts.add_child(Ui.button(Say.t("같이 별 보기"), func() -> void: wants_sky.emit()))
	if not bond["danced"] and _acts.get_child_count() < MOST:
		_acts.add_child(Ui.button(Say.t("같이 춤추기"), func() -> void: wants_dance.emit()))
	if bond["found"].size() < session.balance.found_count(_where) and _acts.get_child_count() < MOST:
		_acts.add_child(Ui.button(Say.t("숨은 물건 묻기"), _ask_hint))
	if _acts.get_child_count() < MOST:
		_acts.add_child(Ui.button(Say.t("이야기 듣기"), _tell_story))
	if not all and _acts.get_child_count() > FEW + 1:
		# 낯선 글자까지 있는 첫 만남에 단추 다섯은 많았다(2027-01-01, 아홉 번째 심사).
		# 이곳의 놀이 하나와 이 이웃하고만 하는 일을 남기고, 나머지는 한 번 더 눌러 펼친다
		var made := _acts.get_children()
		var main_game: String = session.worlds.game(_where)
		var order := made.filter(func(one: Node) -> bool: return one.get_meta("game", "") == main_game)
		order.append_array(made.filter(func(one: Node) -> bool: return not one.has_meta("game")))
		order.append_array(made.filter(func(one: Node) -> bool: return one.has_meta("game") and one.get_meta("game") != main_game))
		for extra: Node in order.slice(FEW):
			_acts.remove_child(extra)
			extra.queue_free()
		if first != null and first.is_queued_for_deletion():
			first = null
		_acts.add_child(Ui.button(Say.t("다른 이야기 하기"), _show_choices.bind(true)))
	if first == null:
		first = _acts.get_child(_acts.get_child_count() - 1)
	Ui.focus(first)


## 첫 그림을 고르지 않고 덮었던 봉투. 달의 절구에게 돌아오면 다시 고를 수 있다
func _mark_waits(state: Dictionary) -> bool:
	var first: Dictionary = _main.session.worlds.delivery(0)
	return int(state["mail"]) > 0 and str(state["mark"]).is_empty() and first["to"] == _where and first["to_name"] == _person["name"]


## 놀이 단추의 글. 쉬는 동안에는 맨 위 단추 하나만 남은 시간을 알린다.
func _game_words(id: String, wait: int) -> String:
	if wait > 0 and id == _main.session.worlds.game(_where):
		return Say.t("쉬는 중이에요 (%d초 뒤)") % wait
	return Games.verb(id, _main.session.worlds.is_exo(_where))


## 휴대폰에서는 단추가 하나뿐인 편지와 답장을 넓게 펼친다. 종이가 낮아진 만큼 둘의 얼굴이 더 보인다.
## words: 오른쪽에 놓일 단추의 글. 그 단추가 다 들어가고 남는 폭을 쓴다.
func _spread(words: String) -> float:
	if not _small:
		return LEFT
	var button := Ui.action(words, Callable())
	var shut := 52.0
	var wide := clampf(body.custom_minimum_size.x - 80.0 - shut - button.get_combined_minimum_size().x, LEFT, LETTER)
	button.free()
	_left.custom_minimum_size.x = wide
	return wide


func _show_letter() -> void:
	_page = "letter"
	_main.read_quietly(true)
	gestured.emit("give")
	var post: Dictionary = _main.session.bond.delivery(_main.session.state())
	Ui.clear(_extra)
	_quiet()
	var wide := _spread(Say.t("답장 받기"))
	_extra.add_child(Ui.text(post["title"], Ui.HEAD, Ui.INK, true))
	_extra.add_child(Ui.letter(post["body"], wide, 30))
	_extra.add_child(Ui.text(Say.t("%s 보냄") % post["from"], Ui.SMALL, Ui.INK_SOFT))
	Ui.clear(_acts)
	var next := Ui.action(Say.t("답장 받기"), _show_reply.bind(post))
	_acts.add_child(next)
	Ui.focus(next)
	Sfx.play("letter")


func _show_reply(post: Dictionary) -> void:
	_page = "reply"
	_handed = true
	var number := int(_main.session.state()["mail"]) + 1
	var result: Dictionary = _main.session.dispatch({"type": "DELIVER", "place_id": _where})
	if not result["ok"]:
		_handed = false
		_show_choices()
		return
	cheered.emit(post.get("mood", "happy"))
	gestured.emit("reply")
	Ui.clear(_extra)
	_quiet()
	var next: Dictionary = _main.session.bond.delivery(_main.session.state())
	# 아직 함께 놀아 본 적이 없으면 답장만 읽고, 이웃이 먼저 놀자고 한다. 다음 편지는 놀이가 끝난 뒤에 알린다
	var asks: bool = not next.is_empty() and int(Schema.bond_of(_main.session.state(), _where)["plays"]) == 0 and not _main.session.worlds.games(_where).is_empty()
	var shows: bool = next.get("shows", false)
	var words := Say.t("돌아온 봉투 열기") if next.is_empty() else (Say.t("답장 챙기기") if asks or shows else Say.t("다음 편지 받기"))
	var wide := _spread(words)
	_extra.add_child(Ui.text(Say.t("%s에게 보내는 답장") % post["from"], Ui.BODY, Ui.INK, true))
	_extra.add_child(Ui.letter(post["reply"], wide, 30))
	if next.is_empty():
		_extra.add_child(Ui.para(Say.t("맡은 편지를 모두 전했어요. 국장님이 서윤의 봉투를 꺼내요."), wide, Ui.BODY, Ui.INK))
	elif shows and not asks:
		_extra.add_child(Ui.para(Say.t("이웃들의 그림이 봉투에 모였어요. 달로 돌아가 절구에게 보여 줘요."), wide, Ui.BODY, Ui.INK))
	elif not asks:
		_extra.add_child(Ui.para(Say.t("다음 편지는 %s에 사는 %s에게 가요. '%s'") % [Say.named(_main.session.catalog.short_name(next["to"])), next["to_name"], next["title"]], wide, Ui.BODY, Ui.INK))
	Ui.clear(_acts)
	var after := func() -> void:
		gestured.emit("take")
		if next.is_empty():
			came_home.emit()
			return
		Ui.clear(_extra)
		_say(_invite(post) if asks else _person["talk"])
		_show_choices()
	var blank: bool = str(_main.session.state()["mark"]).is_empty()
	var done := Ui.action(words, _show_marks.bind(after) if blank else after)
	_acts.add_child(done)
	Ui.focus(done)
	if not blank and _where != Schema.EARTH:
		# 이웃이 서윤의 봉투에 그림을 하나 보탠다
		var envelope := MemoryEnvelope.new().setup(_main.session, 0.74 if _small else 0.88, number)
		_acts.add_child(envelope)
		envelope.add_last(1.1, 0.9)
		_extra.add_child(Ui.para(Say.t("%s 서윤의 봉투에 그림을 하나 보탰어요.") % Korean.josa(_person["name"], "이"), wide, Ui.SMALL, Ui.INK_SOFT))


## 체험판의 마지막 할 일. 별을 다녀온 서윤의 봉투를 절구에게 보여 준다. 한가운데 그림은 절구와 골랐을 수도, 여행하다가 혼자 골랐을 수도 있다.
func _show_pictures() -> void:
	if str(_main.session.state()["mark"]).is_empty():
		_show_marks(_show_pictures, true)           # 한가운데가 빈 봉투로는 끝나지 않는다
		return
	_page = "letter"
	_main.read_quietly(true)
	gestured.emit("lend")
	Sfx.play("letter")
	Ui.clear(_extra)
	var words := Say.t("벌써 셋이나 모였네! 육각형 나사는 망치가 그렸고, 서쪽에서 뜨는 해는 뒤죽이 그렸지? 한가운데 그림이 이제 외롭지 않겠다.")
	if _small:
		_quiet()
		_extra.add_child(Ui.para(words, _spread(Say.t("봉투 돌려받기")), Ui.BODY, Ui.INK))
	else:
		_say(words)
		_extra.add_child(Ui.para(Say.t("절구가 귀를 쫑긋 세우고 그림을 하나하나 들여다봐요."), LEFT, Ui.BODY, Ui.INK_SOFT))
	Ui.clear(_acts)
	var back := Ui.action(Say.t("봉투 돌려받기"), func() -> void:
		gestured.emit("take")
		cheered.emit("love")
		Ui.clear(_acts)
		await get_tree().create_timer(0.2 if Ui.Settings.value("calm") else 1.3).timeout
		if is_inside_tree():
			demo_over.emit()
	)
	_acts.add_child(back)
	var envelope := MemoryEnvelope.new().setup(_main.session, 0.74 if _small else 0.88)
	_acts.add_child(envelope)
	envelope.shown = 0.0
	envelope.create_tween().tween_property(envelope, "shown", float(envelope.pictures.size()), 2.4).set_delay(0.7)
	Ui.focus(back)


## 서윤의 봉투 한가운데에 그릴 그림을 고른다. 달에서 절구와 고르고, 고르지 않고 덮었으면 다음 답장에서 다시 고른다.
## late: 이웃들의 그림이 모인 다음에야 절구에게 돌아와 고르는 것
func _show_marks(after: Callable, late: bool = false) -> void:
	_page = "mark"
	Ui.clear(_extra)
	Ui.clear(_acts)
	var moon: bool = _where == "sol.earth.moon"
	if _small:
		_quiet()
		_extra.add_child(Ui.para(Say.t("서윤의 봉투에 할머니의 소원을 떠올리게 할 그림을 그려요."), _spread(Say.t("봉투 챙기기")), Ui.BODY, Ui.INK))
	elif late:
		_say(Say.t("어라, 한가운데가 비어 있네! 여긴 너랑 내가 그리기로 한 자리잖아. 할머니가 보시면 떠오를 그림으로 무얼 그릴까?"))
	else:
		_say(Say.t("답장은 지구로 먼저 부칠게. 봉투는 네가 가지고 다니면서 이웃들에게 그림을 받아 줘. 할머니가 보시면 떠오르는 게 있을 거야. 맨 처음엔 무얼 그릴까?") if moon \
				else Say.t("서윤의 봉투 한가운데가 비어 있네요. 할머니의 소원을 떠올리게 할 그림을 골라 볼까요?"))
	var pick := MarkPick.new().setup()
	_extra.add_child(pick)
	pick.picked.connect(func(mark: String) -> void:
		if not _main.session.dispatch({"type": "MARK", "mark": mark})["ok"]:
			after.call()
			return
		Sfx.play("stamp")
		cheered.emit("love")
		pick.queue_free()
		if not _small:
			_say(Say.t(MARK_SAID[mark]) if moon else Say.t("좋은 그림이에요. 이제 이 봉투도 여행을 떠날 준비가 됐네요."))
		if not late:
			_extra.add_child(Ui.para(Say.t("편지를 받은 이웃마다 이 봉투에 그림을 하나씩 보탤 거예요. 우표첩에서 언제든 꺼내 봐요."), LEFT, Ui.BODY, Ui.INK_SOFT))
		var envelope := MemoryEnvelope.new().setup(_main.session, 0.74 if _small else 0.88, -1, mark)
		var go := Ui.action(Say.t("봉투 보여 주기") if late else Say.t("봉투 챙기기"), after)
		_acts.add_child(go)
		_acts.add_child(envelope)
		envelope.shown = 0.0
		envelope.create_tween().tween_property(envelope, "shown", float(envelope.pictures.size()), 1.6)
		Ui.focus(go)
	)
	Ui.focus(pick.get_child(0))


# ── 주소가 지워진 편지 ──

## 봉투를 보여 준다. 누가 맞고 틀리는지는 규칙(lost_post.gd)과 같은 글을 보고 여기서도 안다
func _show_lost(letter: Dictionary) -> void:
	var session: RefCounted = _main.session
	var wrong := LostMail.asked(session.state(), letter["id"]).size()
	var mine: bool = letter["to"] == _where
	if not session.dispatch({"type": "LOST_SHOW", "place_id": _where})["ok"]:
		_show_choices()
		return
	_page = "lost"
	_main.read_quietly(true)
	gestured.emit("show")
	Ui.clear(_extra)
	Ui.clear(_acts)
	var scene := LostTalk.new()
	if not mine:
		cheered.emit("calm")
		_say(LostTalk.answer(letter, wrong, _polite(), _where))
		_extra.add_child(scene.show_other(session, letter, _where, wrong, LEFT, _small))
		var look := Ui.action(Say.t("가방 속 이웃들과 견주기"), func() -> void: _main.open_lost("letter"))
		_acts.add_child(look)
		_acts.add_child(Ui.button(Say.t("다른 이야기 하기"), func() -> void:
			Ui.clear(_extra)
			_show_choices()
		))
		var more := LostMail.more(letter, _where)
		if not more.is_empty():
			var ask := Ui.link(Say.t("힌트 더 보기"), Callable(), Ui.SMALL)
			ask.pressed.connect(func() -> void:
				ask.queue_free()
				_say(more)
				Ui.focus(look)
			)
			_acts.add_child(ask)
		Ui.focus(look)
		return
	var to: String = session.worlds.neighbour(_where, int(letter["index"]))["name"]
	if to == _person["name"]:
		_say(Say.t("어, 이건 우리 그림이에요! 저한테 온 편지네요.") if _polite() else Say.t("어, 이건 우리 그림이야! 나한테 온 편지네!"))
	else:
		_say((Say.t("어, 이건 우리 그림이에요! %s에게 온 편지네요. 같이 읽어요.") if _polite() else Say.t("어, 이건 우리 그림이야! %s에게 온 편지네. 같이 읽자!")) % to)
	var read := Ui.action(Say.t("편지 읽어 주기"), _read_lost.bind(letter, to))
	_acts.add_child(read)
	# 맞는 주소가 나타나면 봉투를 읽기 단추 아래에 놓는다. 말 아래에 길게 늘어뜨리면 기뻐 뛰는 얼굴이 잘린다.
	_acts.add_child(scene.show_found(session, letter, wrong, _small, func() -> void:
		Sfx.play("stamp")
		cheered.emit("wow")
	))
	Ui.focus(read)


func _read_lost(letter: Dictionary, to: String) -> void:
	gestured.emit("give")
	Ui.clear(_extra)
	Ui.clear(_acts)
	_quiet()
	Sfx.play("letter")
	var wide := _spread(Say.t("답장 받기"))
	_extra.add_child(Ui.text(Say.t("%s 보냄") % letter["from"], Ui.SMALL, Ui.INK_SOFT))
	_extra.add_child(Ui.letter(LostMail.bare(letter["body"]), wide, 30))
	var next := Ui.action(Say.t("답장 받기"), func() -> void:
		Ui.clear(_extra)
		Ui.clear(_acts)
		cheered.emit("happy")
		gestured.emit("reply")
		_extra.add_child(Ui.text(Say.t("%s의 답장") % to, Ui.BODY, Ui.INK, true))
		_extra.add_child(Ui.letter(letter["reply"], wide, 30))
		_extra.add_child(Ui.para(letter["why"], wide, Ui.SMALL, Ui.INK_SOFT))
		var done := Ui.action(Say.t("답장 챙기기"), func() -> void:
			gestured.emit("take")
			Ui.clear(_extra)
			_say(_person["talk"])
			_show_choices()
			if _acts.get_child_count() > 0:
				_extra.add_child(Ui.para(Say.t("이 봉투는 지구 우체국의 분류대에 꽂아 둘 수 있어요."), LEFT, Ui.SMALL, Ui.INK_SOFT))
		)
		_acts.add_child(done)
		Ui.focus(done)
	)
	_acts.add_child(next)
	Ui.focus(next)


## 존댓말을 쓰는 이웃인가. 첫인사의 말끝으로 안다
func _polite() -> bool:
	return Alien.formal(Say.source(str(_person["hello"])))


## 답장을 건넨 이웃이 놀자고 하는 말
func _invite(post: Dictionary) -> String:
	if post.has("invite"):
		return post["invite"]
	var polite := _polite()
	return Say.t("먼 길 와 줬으니 한 판 놀고 가요. 답장은 가방에 넣어 두면 돼요.") if polite else Say.t("먼 길 와 줬는데 한 판 놀고 가! 답장은 가방에 잘 넣었지?")


func _show_wish() -> void:
	_page = "wish"
	var session: RefCounted = _main.session
	var wish: Dictionary = session.worlds.wish(_where)
	Ui.clear(_extra)
	_say(wish["text"])
	var have: int = session.bond.wish_have(session.state(), _where)
	var need: int = int(wish["amount"])
	var name_: String = Schema.resource_name(wish["resource"])
	var enough := have >= need
	_extra.add_child(Ui.para(Say.t("%s %d개가 있어요.") % [name_, have] if enough else \
			Say.t("지금은 %s %d개가 있어요. 나머지는 다른 이웃의 답례나 기지에서 구해요.") % [name_, have], LEFT, Ui.BODY, Ui.INK_SOFT))
	Ui.clear(_acts)
	var give := Ui.action(Say.t("%s %d개 주기") % [name_, need], func() -> void:
		var result: Dictionary = session.dispatch({"type": "GIFT", "place_id": _where})
		if result["ok"]:
			cheered.emit("love")
			Ui.clear(_extra)
			_say(wish["thanks"])
		_show_choices()
	)
	give.disabled = not enough
	_acts.add_child(give)
	var back := Ui.button(Say.t("다른 이야기 하기"), func() -> void:
		Ui.clear(_extra)
		_show_choices()
	)
	_acts.add_child(back)
	Ui.focus(give if enough else back)


## 이야기 듣기: 하던 말, 인사말, 이곳 이야기를 돌아가며 들려준다.
func _tell_story() -> void:
	Ui.clear(_extra)
	var stories: Array = [_person["hello"], _main.session.worlds.arrive_text(_where), _person["talk"]]
	_say(stories[_story % stories.size()])
	if _story % stories.size() == 0:
		cheered.emit(_person.get("mood", "happy"))
		_show_word()
	_story += 1


func _ask_hint() -> void:
	Ui.clear(_extra)
	asked_hint.emit()


## 표면 화면이 가까운 숨은 물건을 찾아 알려 주면 그 말을 한다.
func tell_hint(words: String) -> void:
	_say(words)


## 쉬는 시간이 끝나면 놀이 단추를 다시 켠다. 단추를 새로 만들면 그때 누르던 것이 헛눌리고 고르던 자리도 튀므로 제자리에서 고친다.
func on_state(_state: Dictionary) -> void:
	if _page != "talk":
		return
	for child: Node in _acts.get_children():
		if child is Button and child.has_meta("wait"):
			var wait: int = _main.session.bond.game_wait(_main.session.state(), _where)
			if wait == int(child.get_meta("wait")):
				return
			child.set_meta("wait", wait)
			(child as Button).disabled = wait > 0
			(child as Button).text = Say.tight(_game_words(child.get_meta("game"), wait))
