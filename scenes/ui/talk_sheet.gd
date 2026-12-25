extends "res://scenes/ui/sheet.gd"
## 이웃과 이야기하는 종이. 화면 아래에 펼쳐지고, 위쪽에는 진짜 둘의 모습이 보인다.
## 첫 만남이면 인사부터 한다. 편지 건네기, 놀기, 부탁, 숨은 물건 묻기를 여기서 고른다.

signal spoke(seconds: float)
signal cheered
signal wants_game
signal asked_hint
signal wants_sky
signal wants_map

const Schema := preload("res://src/contracts/schema.gd")
const Korean := preload("res://src/core/korean.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Games := preload("res://scenes/games/registry.gd")
const Speech := preload("res://scenes/ui/speech.gd")

const LEFT := 760.0
const MOST := 5              ## 한 번에 보여 주는 단추 수

var stops_walk := true

var _main: Node
var _where := ""
var _index := 0
var _person: Dictionary = {}
var _speech: Label
var _extra: VBoxContainer
var _acts: VBoxContainer
var _page := ""
var _story := 0


func setup_talk(main: Node, place: String, index: int) -> void:
	_main = main
	_where = place
	_index = index
	var session: RefCounted = main.session
	_person = session.worlds.neighbour(place, index, session.hero_id())
	setup(_person["name"], 1280, {"side": "bottom", "shade": false, "head": false})
	var line := Ui.row(40)
	body.add_child(line)
	var left := Ui.column(12)
	left.custom_minimum_size = Vector2(LEFT, 232)
	line.add_child(left)
	var names := Ui.row(14)
	names.add_child(Ui.title(_person["name"]))
	var kind := Ui.text(session.worlds.species(place), Ui.SMALL, Ui.INK_SOFT)
	kind.size_flags_vertical = Control.SIZE_SHRINK_END
	names.add_child(kind)
	left.add_child(names)
	_speech = Speech.new()
	_speech.setup(_person["name"], LEFT)
	_speech.spoke.connect(func(seconds: float) -> void: spoke.emit(seconds))
	left.add_child(_speech)
	_extra = Ui.column(8)
	left.add_child(_extra)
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
	else:
		_say(_person["hello"])
		session.dispatch({"type": "GREET", "place_id": place, "neighbour_id": index})
		cheered.emit.call_deferred()
		_show_word()
		_show_choices()


# ── 말하기 ──

func _say(words: String) -> void:
	_speech.say(words)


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
	var game: String = session.worlds.game(_where)
	if not game.is_empty():
		var wait: int = session.bond.game_wait(state, _where)
		var words := Games.verb(game, session.worlds.is_exo(_where)) if wait <= 0 else Say.t("쉬는 중이에요 (%d초 뒤)") % wait
		var play := Ui.button(words, func() -> void: wants_game.emit()) if mine else Ui.action(words, func() -> void: wants_game.emit())
		play.disabled = wait > 0
		play.set_meta("wait", wait)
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
	if bond["found"].size() < session.balance.found_count(_where) and _acts.get_child_count() < MOST:
		_acts.add_child(Ui.button(Say.t("숨은 물건 묻기"), _ask_hint))
	if _acts.get_child_count() < MOST:
		_acts.add_child(Ui.button(Say.t("이야기 듣기"), _tell_story))
	if first == null:
		first = _acts.get_child(_acts.get_child_count() - 1)
	Ui.focus(first)


func _show_letter() -> void:
	_page = "letter"
	var post: Dictionary = _main.session.bond.delivery(_main.session.state())
	Ui.clear(_extra)
	_speech.hush()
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
	cheered.emit()
	Ui.clear(_extra)
	_speech.hush()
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
			cheered.emit()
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
		_show_word()
	_story += 1


func _ask_hint() -> void:
	Ui.clear(_extra)
	asked_hint.emit()


## 표면 화면이 가까운 숨은 물건을 찾아 알려 주면 그 말을 한다.
func tell_hint(words: String) -> void:
	_say(words)


## 쉬는 시간이 끝나면 놀이 단추를 다시 켠다.
func on_state(_state: Dictionary) -> void:
	if _page != "talk":
		return
	for child: Node in _acts.get_children():
		if child is Button and child.has_meta("wait") and int(child.get_meta("wait")) > 0:
			var wait: int = _main.session.bond.game_wait(_main.session.state(), _where)
			if wait <= 0:
				_show_choices()
				return
			(child as Button).text = Say.t("쉬는 중이에요 (%d초 뒤)") % wait
