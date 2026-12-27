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
signal gestured(kind: String)

const Schema := preload("res://src/contracts/schema.gd")
const Korean := preload("res://src/core/korean.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Games := preload("res://scenes/games/registry.gd")
const Speech := preload("res://scenes/ui/speech.gd")
const Alien := preload("res://src/content/alien.gd")
const Line := preload("res://scenes/ui/alien_line.gd")
const TongueSheet := preload("res://scenes/ui/tongue_sheet.gd")

const WIDE := 760.0
const NARROW := 600.0          ## 휴대폰에서는 할 일을 두 줄로 나란히 놓아 종이를 낮춘다
const ACTS := 470.0
const MOST := 5              ## 한 번에 보여 주는 단추 수
## 말이 통하지 않을 때 마음을 전하는 몸짓 [단추, 그다음에 일어난 일]
const GESTURES := {
	"wave": ["손 흔들기", "손을 크게 흔들었어요. %s 똑같이 흔들어요."],
	"echo": ["들은 말 따라 하기", "들은 소리를 따라 했어요. %s 깜짝 놀라 다시 말해 줘요."],
	"draw": ["그림 그려 보이기", "땅에 지구와 우체통을 그렸어요. %s 그 옆에 자기 집을 그려요."],
	"dance": ["춤춰 보이기", "내가 좋아하는 춤을 췄어요. %s 신이 나서 자기 춤을 보여 줘요."],
}
## 이곳 말로 말했을 때 이웃이 하는 말
const DELIGHT: Array = ["와, 방금 우리말로 한 거야? 한 번만 더 해 줘!", "소리가 조금 웃기지만 다 알아들었어.", "우리 할머니가 들으면 깜짝 놀라실 거야.",
		"너희 말로는 뭐라고 해? 나도 따라 해 볼게.", "발음이 나보다 좋은데? 언제 연습했어?"]

var stops_walk := true
var quiet_toasts: bool:        ## 편지와 답장을 읽는 동안에는 쪽지를 미룬다
	get:
		return _page in ["letter", "reply"]

var _main: Node
var _where := ""
var _index := 0
var _person: Dictionary = {}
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


func setup_talk(main: Node, place: String, index: int) -> void:
	_main = main
	_where = place
	_index = index
	var session: RefCounted = main.session
	_person = session.worlds.neighbour(place, index, session.captain_id())
	var small := Touch.on and Touch.grow > 1.1
	LEFT = NARROW if small else WIDE
	setup(_person["name"], 1280, {"side": "bottom", "shade": false, "head": false})
	var line := Ui.row(40)
	body.add_child(line)
	var left := Ui.column(12)
	left.custom_minimum_size = Vector2(LEFT, 176 if small else 232)
	line.add_child(left)
	var names := Ui.row(14)
	names.add_child(Ui.title(_person["name"]))
	var kind := Ui.text(session.worlds.species(place), Ui.SMALL, Ui.INK_SOFT)
	kind.size_flags_vertical = Control.SIZE_SHRINK_END
	names.add_child(kind)
	left.add_child(names)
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
	if small:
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
	var greeted: bool = index in Schema.bond_of(session.state(), place)["greeted"]
	if greeted:
		_say(_person["talk"])
		_show_choices()
	elif not _how.is_empty() and Schema.bond_of(session.state(), place)["greeted"].is_empty():
		_first_contact()
	else:
		_greet()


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


func _greet() -> void:
	_main.session.dispatch({"type": "GREET", "place_id": _where, "neighbour_id": _index})
	_say(_person["hello"])
	cheered.emit.call_deferred(_person.get("mood", "happy"))
	_show_word()
	_show_choices()


# ── 첫 만남 ──

## 이곳에 처음 왔다. 번역기도 아직 말을 몰라서 자막이 비어 있다. 어떤 몸짓이든 통한다.
func _first_contact() -> void:
	_page = "first"
	_links.visible = false
	var said: String = Say.source(_person["hello"])
	_last = Alien.speak(_where, said, TongueSheet.lexicon(_main.session, _where))
	_line.write(_last, _how)
	_speech.say_in(_last, _how, "……?")
	_extra.add_child(Ui.para(Say.t("번역기도 처음 듣는 말이에요. 말 대신 마음을 전해 볼까요?"), LEFT, Ui.BODY, Ui.INK_SOFT))
	Ui.clear(_acts)
	var first: Button
	for kind: String in GESTURES:
		var one := Ui.button(Say.t(GESTURES[kind][0]), _gesture.bind(kind))
		_acts.add_child(one)
		if first == null:
			first = one
	Ui.focus(first)


func _gesture(kind: String) -> void:
	_page = "understood"
	gestured.emit(kind)
	Sfx.play("found")
	Ui.clear(_extra)
	_speech.hush()
	_speech.say(Say.t(GESTURES[kind][1]) % Korean.josa(_person["name"], "이"))
	var word := {"raw": _person.get("song", _person["word"]), "text": _person["word"], "gloss": _person["meaning"], "known": true}
	_last = Alien.phrase(_where, [word])
	_line.write(_last, _how, 44.0)
	_sound(_last)
	_extra.add_child(Ui.para(Say.t("번역기가 첫 낱말을 알아들었어요. '%s'에는 '%s'라는 뜻이 있대요. 말이 달라도 마음은 통해요.") % [_person["word"], _person["meaning"]], LEFT, Ui.BODY, Ui.INK))
	Ui.clear(_acts)
	var next := Ui.action(Say.t("이야기 나누기"), func() -> void:
		Ui.clear(_extra)
		_links.visible = true
		_greet()
	)
	_acts.add_child(next)
	Ui.focus(next)


# ── 말하기 ──

func _say(words: String) -> void:
	if _how.is_empty():
		_speech.say(words)
		return
	_last = Alien.speak(_where, Say.source(words), TongueSheet.lexicon(_main.session, _where))
	_line.visible = true
	_line.write(_last, _how)
	_speech.say_in(_last, _how, words)


func _sound(spoken: Dictionary) -> void:
	_speech.utterer().play(spoken, _how["voice"], _person["name"])
	spoke.emit(Alien.seconds(spoken) + 0.2)


func _again() -> void:
	if not _last.is_empty():
		_sound(_last)


func _quiet() -> void:
	_speech.hush()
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


## 처음 배운 말 한마디.
func _show_word() -> void:
	Ui.clear(_extra)
	var line := Ui.row(18)
	line.add_child(Ui.title(_person["word"], 46))
	var mean := Ui.text(Say.t("이곳 말로 '%s'") % _person["meaning"], Ui.BODY, Ui.INK_SOFT)
	mean.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(mean)
	_extra.add_child(line)


# ── 할 수 있는 일 ──

func _show_choices() -> void:
	_page = "talk"
	_main.read_quietly(false)
	Ui.clear(_acts)
	var session: RefCounted = _main.session
	var state: Dictionary = session.state()
	var bond := Schema.bond_of(state, _where)
	var post: Dictionary = session.bond.delivery(state)
	var mine: bool = not post.is_empty() and post["to"] == _where and post["to_name"] == _person["name"]
	var first: Button
	if mine:
		first = Ui.action(Say.t("편지 건네기"), _show_letter)
		_acts.add_child(first)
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
	var wish: Dictionary = session.worlds.wish(_where)
	if not wish.is_empty() and not bond["gift"] and int(wish.get("from", 0)) == _index:
		_acts.add_child(Ui.button(Say.t("부탁 듣기"), _show_wish))
	if session.bond.level(state, _where) >= session.balance.gaze_level():
		_acts.add_child(Ui.button(Say.t("같이 별 보기"), func() -> void: wants_sky.emit()))
	if _index == session.bond.map_keeper(_where) and not bond["dug"]:
		_acts.add_child(Ui.button(Say.t("보물 지도 보기"), func() -> void: wants_map.emit()))
	if not bond["danced"] and _acts.get_child_count() < MOST:
		_acts.add_child(Ui.button(Say.t("같이 춤추기"), func() -> void: wants_dance.emit()))
	if bond["found"].size() < session.balance.found_count(_where) and _acts.get_child_count() < MOST:
		_acts.add_child(Ui.button(Say.t("숨은 물건 묻기"), _ask_hint))
	if _acts.get_child_count() < MOST:
		_acts.add_child(Ui.button(Say.t("이야기 듣기"), _tell_story))
	if first == null:
		first = _acts.get_child(_acts.get_child_count() - 1)
	Ui.focus(first)


## 놀이 단추의 글. 쉬는 동안에는 맨 위 단추 하나만 남은 시간을 알린다.
func _game_words(id: String, wait: int) -> String:
	if wait > 0 and id == _main.session.worlds.game(_where):
		return Say.t("쉬는 중이에요 (%d초 뒤)") % wait
	return Games.verb(id, _main.session.worlds.is_exo(_where))


func _show_letter() -> void:
	_page = "letter"
	_main.read_quietly(true)
	gestured.emit("give")
	var post: Dictionary = _main.session.bond.delivery(_main.session.state())
	Ui.clear(_extra)
	_quiet()
	_extra.add_child(Ui.text(post["title"], Ui.HEAD, Ui.INK, true))
	_extra.add_child(Ui.letter(post["body"], LEFT, 30))
	_extra.add_child(Ui.text(Say.t("%s 보냄") % post["from"], Ui.SMALL, Ui.INK_SOFT))
	Ui.clear(_acts)
	var next := Ui.action(Say.t("답장 받기"), _show_reply.bind(post))
	_acts.add_child(next)
	Ui.focus(next)
	Sfx.play("letter")


func _show_reply(post: Dictionary) -> void:
	_page = "reply"
	var result: Dictionary = _main.session.dispatch({"type": "DELIVER", "place_id": _where})
	if not result["ok"]:
		_show_choices()
		return
	cheered.emit(post.get("mood", "happy"))
	Ui.clear(_extra)
	_quiet()
	_extra.add_child(Ui.text(Say.t("%s에게 보내는 답장") % post["from"], Ui.BODY, Ui.INK, true))
	_extra.add_child(Ui.letter(post["reply"], LEFT, 30))
	var next: Dictionary = _main.session.bond.delivery(_main.session.state())
	if next.is_empty():
		_extra.add_child(Ui.para(Say.t("맡은 편지를 모두 전했어요. 이제 가고 싶은 별로 마음껏 다녀요."), LEFT, Ui.BODY, Ui.INK))
	else:
		_extra.add_child(Ui.para(Say.t("다음 편지는 %s에 사는 %s에게 가요. '%s'") % [Say.named(_main.session.catalog.short_name(next["to"])), next["to_name"], next["title"]], LEFT, Ui.BODY, Ui.INK))
	Ui.clear(_acts)
	var done := Ui.action(Say.t("다음 편지 받기") if not next.is_empty() else Say.t("가방 닫기"), func() -> void:
		Ui.clear(_extra)
		_say(_person["talk"])
		_show_choices()
	)
	_acts.add_child(done)
	Ui.focus(done)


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
