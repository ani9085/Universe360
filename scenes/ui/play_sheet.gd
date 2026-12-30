extends "res://scenes/ui/sheet.gd"
## 놀이 푯말의 종이. 주인은 놀이를 걸고 상자를 채우고, 놀러 온 친구는 무엇을 하면 이기는지 보고 해 본다.

signal wants_make(kind: String)                     ## 배달 길이나 숨긴 별을 새로 만든다
signal wants_game(of: String, tier: int)            ## 있는 놀이를 골랐다. 먼저 해 보아야 걸린다
signal wants_play                                   ## 걸려 있는 놀이를 한다
signal wants_move

const Icons := preload("res://src/ui/icons.gd")
const Nicknames := preload("res://src/content/nicknames.gd")
const Stand := preload("res://src/home/stand.gd")
const Games := preload("res://scenes/games/registry.gd")
const GameShelf := preload("res://scenes/together/game_shelf.gd")
const Sfx := preload("res://src/ui/sfx.gd")

const WIDE := 860.0
const CARD := Vector2(260, 252)
const DROP := 24.0
const KINDS := {
	"route": ["배달 길", "letter", "들를 곳을 정하고 한 번 달리면, 그 길이 놀이가 돼요."],
	"stars": ["숨긴 별 찾기", "star", "별 셋에서 다섯을 숨겨요. 온도계를 보며 찾아요."],
	"game": ["있는 놀이", "bundle", "제기차기나 딱지치기를 골라 내 별 수를 걸어요."],
}
const TIERS: Array = ["쉬움", "보통", "어려움"]
const EASES: Array = ["내 기록만큼", "조금 넉넉히", "아주 넉넉히"]

static var _tier := 1

var _main: Node
var _id := -1
var _page: VBoxContainer
var _note := ""                    ## 맨 위에 적는 한마디: 방금 한 놀이의 결과


## note: 방금 끝난 놀이의 결과. won: 그 놀이를 이겼는가(손님)
func setup_play(main: Node, id: int, note: String = "") -> void:
	_main = main
	_id = id
	_note = note
	setup(Say.t("놀이 푯말"), WIDE + 80.0, {"subtitle": "", "scroll": 760.0})
	_page = Ui.column(20)
	body.add_child(_page)
	show_page()


func show_page() -> void:
	Ui.clear(_page)
	let_go()
	var play := Stand.of(_main.session.state(), _id)
	if _main.session.visiting():
		_show_guest(play)
	elif play.is_empty():
		show_kinds()
	else:
		_show_hung(play)


func _title(words: String, under: String) -> void:
	heading.text = Say.tight(words)
	subheading.text = Say.tight(under)
	subheading.visible = not under.is_empty()


static func name_of(play: Dictionary) -> String:
	return Games.name_of(play["of"]) if play["kind"] == "game" else Say.t(KINDS[play["kind"]][0])


## 기록을 읽는 말로
static func mark_words(play: Dictionary, mark: int) -> String:
	match play["kind"]:
		"route": return Say.fit(Say.t("%.1f초") % (mark / 10.0))
	return Say.t("별 1개") if mark == 1 else Say.fit(Say.t("별 %d개") % mark)


# ── 주인 ──

## 어떤 놀이를 걸지 고른다
func show_kinds() -> void:
	Ui.clear(_page)
	_title(Say.t("어떤 놀이를 걸까요?"), Say.t("손님이 이기면 상자에 담아 둔 연료를 받아 가요."))
	var line := Ui.row(int((WIDE - CARD.x * 3.0) / 2.0))
	for kind: String in ["route", "stars", "game"]:
		line.add_child(_card(kind))
	_page.add_child(line)
	var foot := Ui.row(14)
	foot.add_child(_mover())
	foot.add_child(Ui.spring())
	if not Stand.of(_main.session.state(), _id).is_empty():
		foot.add_child(Ui.button(Say.t("돌아가기"), show_page))
	_page.add_child(foot)
	Ui.focus(line.get_child(0))


func _card(kind: String) -> Button:
	var words: Array = KINDS[kind]
	var card := Ui.button("", func() -> void:
		if kind == "game":
			show_games()
		else:
			wants_make.emit(kind)
	)
	card.custom_minimum_size = CARD
	card.set_meta("kind", kind)
	var inside := Ui.column(6)
	inside.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inside.position = Vector2(14, 12)
	inside.size = CARD - Vector2(28, 24)
	var art := _picture(words[1], 92.0)
	art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	inside.add_child(art)
	var name_ := Say.t(words[0])
	var head := Ui.text(name_, Ui.fitted(name_, "bold", Ui.HEAD, CARD.x - 32.0), Ui.INK, true)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	inside.add_child(head)
	var told := Ui.para(Say.t(words[2]), CARD.x - 28.0, Ui.SMALL, Ui.INK_SOFT)
	told.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	inside.add_child(told)
	card.add_child(inside)
	return card


## 있는 놀이 고르기. 고르면 먼저 해 보고, 딴 별이 내 기록이 된다
func show_games() -> void:
	Ui.clear(_page)
	_title(Say.t("어느 놀이로 할까요?"), Say.t("먼저 해 보면, 내가 딴 별 수가 걸려요."))
	var line := Ui.row(12)
	var tag := Ui.text(Say.t("어려움 고르기"), Ui.BODY, Ui.INK, true)
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(tag)
	for index: int in range(TIERS.size()):
		line.add_child(Ui.choice(Say.t(TIERS[index]), index == _tier, func() -> void:
			_tier = index
			show_games()
		))
	_page.add_child(line)
	_page.add_child(GameShelf.new().setup(WIDE, func(id: String) -> void: wants_game.emit(id, _tier)))
	var foot := Ui.row(14)
	foot.add_child(Ui.spring())
	foot.add_child(Ui.button(Say.t("돌아가기"), show_kinds))
	_page.add_child(foot)


## 걸어 둔 놀이: 내 기록, 봐주기, 상자, 다녀간 손님
func _show_hung(play: Dictionary) -> void:
	_title(name_of(play), _note if not _note.is_empty() else _about(play))
	var ready_ := Stand.ready(play)
	var top := Ui.row(24)
	top.add_child(_picture(_art(play), 104.0))
	var told := Ui.column(4)
	told.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	told.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if ready_:
		if play["kind"] == "stars":
			told.add_child(Ui.text(Say.t("숨긴 별: %d") % play["mark"], Ui.HEAD, Ui.INK, true))
		else:
			told.add_child(Ui.text(Say.t("내 기록  %s") % mark_words(play, play["mark"]), Ui.HEAD, Ui.INK, true))
			told.add_child(Ui.para(_goal_words(play), 0.0, Ui.BODY, Ui.INK_SOFT))
	else:
		told.add_child(Ui.para(Say.t("길가의 물건을 옮겨서 길이 달라졌어요. 다시 달리면 새 기록이 걸려요."), 0.0))
	top.add_child(told)
	if play["kind"] != "stars":
		var again := Ui.button(Say.t("다시 하기"), func() -> void: wants_play.emit()) if ready_ else Ui.action(Say.t("다시 달리기"), func() -> void: wants_play.emit())
		again.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(again)
	_page.add_child(top)
	if ready_ and play["kind"] != "stars":
		var line := Ui.row(12)
		var tag := Ui.text(Say.t("봐주기"), Ui.BODY, Ui.INK, true)
		tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(tag)
		for index: int in range(EASES.size()):
			line.add_child(Ui.choice(Say.t(EASES[index]), index == play["ease"], func() -> void: _set_ease(index)))
		_page.add_child(line)
	_page.add_child(_box_row(play, true))
	if play["tries"] > 0:
		_page.add_child(_visits(play))
	var foot := Ui.row(14)
	foot.add_child(_mover())
	foot.add_child(Ui.button(Say.t("다른 놀이 걸기"), show_kinds))
	foot.add_child(Ui.spring())
	var fine := Ui.action(Say.t("좋아요"), close) if ready_ and (play["fuel"] > 0 or _sun() == 0) else Ui.button(Say.t("덮기"), close)
	foot.add_child(fine)
	_page.add_child(foot)
	Ui.focus(fine)


func _set_ease(index: int) -> void:
	var play := Stand.of(_main.session.state(), _id)
	var command := {"type": "HOME_HANG", "id": _id, "ease": index}
	for key: String in ["kind", "of", "tier", "mark", "spots"]:
		command[key] = play[key]
	_main.session.dispatch(command)
	show_page()


func _sun() -> int:
	return _main.session.home.gathered(_main.session.state())


func _fill() -> void:
	var done: Dictionary = _main.session.dispatch({"type": "HOME_FILL", "id": _id})
	if done["ok"]:
		Sfx.play("good", 0.6)
	else:
		_main.toast(done["message"])
	_note = ""
	show_page()


func _mover() -> Button:
	return Ui.button(Say.t("푯말 옮기기"), func() -> void: wants_move.emit())


# ── 손님 ──

func _show_guest(play: Dictionary) -> void:
	if not Stand.ready(play):
		_title(Say.t("놀이 푯말"), "")
		_page.add_child(Ui.para(Say.t("아직 걸린 놀이가 없어요. 이 행성의 주인이 놀이를 만들면 여기에 걸려요."), WIDE))
		var fine := Ui.action(Say.t("알겠어요"), close)
		_page.add_child(fine)
		Ui.focus(fine)
		return
	_title(name_of(play), _note if not _note.is_empty() else _about(play))
	var top := Ui.row(24)
	top.add_child(_picture(_art(play), 104.0))
	var told := Ui.column(4)
	told.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	told.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	told.add_child(Ui.text(_goal_words(play), Ui.fitted(_goal_words(play), "bold", Ui.HEAD, WIDE - 140.0), Ui.INK, true))
	if not (play["top"] as Dictionary).is_empty() and play["kind"] == "route":
		told.add_child(Ui.para(Say.t("가장 빠른 손님: %s, %s") % [_who(play["top"]["who"]), mark_words(play, play["top"]["mark"])], 0.0, Ui.BODY, Ui.INK_SOFT))
	top.add_child(told)
	_page.add_child(top)
	_page.add_child(_box_row(play, false))
	if _main.session.calling() and _main.prize > 0:
		_page.add_child(Ui.para(Say.t("이겨서 연료 %d 받았어요. 내 여행으로 돌아가면 배에 실려요.") % _main.prize, WIDE, Ui.BODY, Ui.INK))
	var foot := Ui.row(14)
	var go := Ui.action(Say.t("해 보기") if _note.is_empty() else Say.t("다시 하기"), func() -> void: wants_play.emit())
	foot.add_child(go)
	foot.add_child(Ui.button(Say.t("다음에 할게요") if _note.is_empty() else Say.t("덮기"), close))
	_page.add_child(foot)
	Ui.focus(go)


# ── 함께 쓰는 줄 ──

func _about(play: Dictionary) -> String:
	match play["kind"]:
		"route": return Say.fit(Say.t("편지를 %d곳에 차례로 놓고 푯말로 돌아와요.") % play["spots"].size())
		"stars": return Say.t("행성 어딘가에 별이 숨어 있어요. 가까워지면 온도계가 올라가요.")
	return Say.t(TIERS[play["tier"]])


func _goal_words(play: Dictionary) -> String:
	match play["kind"]:
		"route": return Say.t("%s 안에 돌아오면 이겨요.") % mark_words(play, Stand.goal(play))
		"stars": return Say.fit(Say.t("별 %d개를 다 찾으면 이겨요.") % play["mark"])
	return Say.t("이기는 데 필요한 별: %d") % Stand.goal(play)


static func _art(play: Dictionary) -> String:
	if play["kind"] != "game":
		return KINDS[play["kind"]][1]
	return play["of"] if Icons.has_thing(play["of"]) else "bundle"


## 상자에 담긴 연료. 방울 열두 칸이 찬 만큼 물든다
func _box_row(play: Dictionary, mine: bool) -> Control:
	var most: int = _main.session.home.box_most()
	var fuel := int(play["fuel"])
	var row := Ui.row(16)
	var words := Say.t("상자에 담긴 연료 %d") % fuel
	var tag := Ui.text(words, Ui.BODY, Ui.INK, true)
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(tag)
	var drops := Ui.row(2)
	drops.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for index: int in range(most):
		drops.add_child(Ui.icon("fuel", DROP, Ui.INK if index < fuel else Ui.PAPER_EDGE))
	row.add_child(drops)
	if not mine:
		return row
	row.add_child(Ui.spring())
	var sun := _sun()
	var moved := mini(sun, most - fuel)
	if moved > 0:
		var said := Say.t("햇빛 연료 %d 넣기") % moved
		var fill := Ui.action(said, _fill) if fuel == 0 and Stand.ready(play) else Ui.button(said, _fill)
		fill.set_meta("act", "fill")
		row.add_child(fill)
	elif fuel < most:
		var wait := Ui.text(Say.t("햇빛이 모이면 담을 수 있어요."), Ui.SMALL, Ui.INK_SOFT)
		wait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(wait)
	return row


func _visits(play: Dictionary) -> Control:
	var words := Say.t("해 본 손님: %d, 이긴 손님: %d") % [play["tries"], play["wins"]]
	if not (play["top"] as Dictionary).is_empty():
		words += "\n" + Say.t("가장 잘한 손님: %s, %s") % [_who(play["top"]["who"]), mark_words(play, play["top"]["mark"])]
	return Ui.para(words, WIDE, Ui.BODY, Ui.INK_SOFT)


## 적힌 손님: 이웃이면 살던 마을, 친구면 고른 집배원
func _who(who: String) -> String:
	if who.begins_with("#"):
		return Nicknames.read(int(who.substr(1)))
	if _main.session.catalog.has_body(who):
		return _main.session.catalog.short_name(who)
	return str(_main.session.worlds.hero(who).get("name", Say.t("친구")))


static func _picture(name_: String, side: float) -> TextureRect:
	var art := TextureRect.new()
	art.texture = Icons.thing(name_)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.custom_minimum_size = Vector2(side, side)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return art
