extends "res://scenes/ui/sheet.gd"
## 꾸미기 종이. 아래에 낮게 펴 두고 걸어 다니며 쓴다. 한 번에 여덟 가지만 보이고, 하나를 들면 놓기와 돌리기만 남는다.

signal wants_put

const Icons := preload("res://src/ui/icons.gd")
const Things := preload("res://src/content/home_things.gd")
const Lines := preload("res://src/content/home_lines.gd")

const GROUPS: Array = ["처음부터 있는 물건", "가까운 이웃의 선물", "먼 이웃의 선물"]
const DRAW := 3                    ## 네 번째 쪽은 땅에 선을 긋는 곳
const EACH := 8
const WIDE := 1240.0
const CARD := Vector2(136, 138)
const ART := 84.0
const TALL := 196.0

var stops_walk := false

var _main: Node
var _garden: Node3D
var _page := 0
var _box: VBoxContainer
var _tell: Label
var _put: Button
var _told := ""
var _pen := "stones"               ## 마지막에 쓴 붓
var _left: Label
var _pace: Button


func setup_garden(main: Node, garden: Node3D) -> void:
	_main = main
	_garden = garden
	setup("", WIDE + 80.0, {"side": "bottom", "shade": false, "head": false})
	_box = Ui.column(14)
	_box.custom_minimum_size = Vector2(WIDE, TALL)
	body.add_child(_box)
	_garden.drawn.connect(_measure)
	show_shelf()


## 물건을 고르는 쪽
func show_shelf() -> void:
	_tell = null
	_left = null
	_pace = null
	_garden.drop()
	Ui.clear(_box)
	_box.custom_minimum_size.y = CARD.y if _slim() else TALL
	if _slim():
		_show_pens()
		return
	var state: Dictionary = _main.session.state()
	var top := Ui.row(10)
	for index: int in range(GROUPS.size() + 1):
		var tab := Ui.choice(Say.t(GROUPS[index]) if index < DRAW else Say.t("길 그리기"), index == _page, func() -> void:
			_page = index
			show_shelf()
		, Ui.SMALL)
		tab.focus_mode = Control.FOCUS_NONE
		tab.set_meta("tab", index)
		top.add_child(tab)
	top.add_child(Ui.spring())
	if _page == DRAW:
		_left = Ui.text("", Ui.SMALL, Ui.INK_SOFT)
		top.add_child(_left)
	else:
		top.add_child(Ui.text(Say.t("놓은 물건 %d / %d") % [state["home"]["things"].size(), _main.session.home.most()], Ui.SMALL, Ui.INK_SOFT))
	var shut := Ui.icon_button("close", Say.t("닫기 (Esc)"), close)
	shut.focus_mode = Control.FOCUS_NONE
	top.add_child(shut)
	_box.add_child(top)
	if _page == DRAW:
		_show_pens()
		return
	var line := Ui.row(int((WIDE - CARD.x * EACH) / (EACH - 1)))
	for kind: String in Things.order().slice(_page * EACH, (_page + 1) * EACH):
		line.add_child(_card(kind, state))
	_box.add_child(line)


## 휴대폰에서 선을 그을 때는 종이를 한 줄로 줄인다. 두 줄이면 화면의 절반을 가려 그을 땅이 남지 않는다
func _slim() -> bool:
	return _page == DRAW and Touch.on and Touch.grow > 1.15


## 붓 네 자루와 지우개. 고르면 곧바로 땅에 그을 수 있다
func _show_pens() -> void:
	var line := Ui.row(12)
	var spare := 0.0
	if _slim():
		var back := Ui.icon_button("back", Say.t("물건 고르기"), func() -> void:
			_page = 0
			show_shelf()
		)
		back.focus_mode = Control.FOCUS_NONE
		back.set_meta("act", "back")
		line.add_child(back)
		spare = back.get_combined_minimum_size().x * 2.0 + 24.0
	for kind: String in Lines.order() + [_garden.RUB]:
		line.add_child(_pen_card(kind))
	var side := Ui.column(10)
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	_told = "?"
	var room := WIDE - CARD.x * 5 - 12.0 * 6 - spare
	_tell = Ui.para("", room)
	_tell.custom_minimum_size.y = 62.0
	side.add_child(_tell)
	var acts := Ui.row(10)
	_pace = Ui.button(Say.t("걸으며 긋기"), func() -> void: _garden.pace(_main.view.walker))
	_pace.focus_mode = Control.FOCUS_NONE
	_pace.set_meta("act", "pace")
	acts.add_child(_pace)
	if not Touch.on:
		var key := Ui.key("F")
		key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		acts.add_child(key)
	side.add_child(acts)
	line.add_child(side)
	if _slim():
		_left = Ui.text("", Ui.SMALL, Ui.INK_SOFT)
		_left.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		acts.add_child(_left)
		var shut := Ui.icon_button("close", Say.t("닫기 (Esc)"), close)
		shut.focus_mode = Control.FOCUS_NONE
		line.add_child(shut)
	_box.add_child(line)
	_garden.hold_pen(_pen)
	_measure()


func _pen_card(kind: String) -> Button:
	var made := Ui.choice("", kind == _pen, func() -> void:
		_pen = kind
		show_shelf()
	)
	made.focus_mode = Control.FOCUS_NONE
	made.custom_minimum_size = CARD
	made.set_meta("pen", kind)
	_dress(made, "line_" + (kind if kind != "brook" else _garden.laid.brook_kind()), Say.t("지우개") if kind == _garden.RUB else (Lines.name_of(kind) if kind != "brook" else Lines.brook_name(_garden.laid.brook_kind())), Ui.PAPER if kind == _pen else Ui.INK)
	return made


## 카드에 그림과 이름을 얹는다
func _dress(made: Button, picture: String, words: String, ink: Color = Ui.INK) -> TextureRect:
	var art := TextureRect.new()
	art.texture = Icons.thing(picture)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.size = Vector2(ART, ART)
	art.position = Vector2((CARD.x - ART) * 0.5, 10)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.add_child(art)
	var tag := Ui.text(words, Ui.fitted(words, "bold", Ui.SMALL, CARD.x - 14.0), ink, true)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.position = Vector2(4, 100)
	tag.size = Vector2(CARD.x - 8.0, 30)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.add_child(tag)
	return art


func _measure() -> void:
	if _left != null:
		_left.text = Say.t("더 그을 수 있는 길이 %d m") % int(_main.session.home.line_left(_main.session.state()))


## 붓을 든 동안의 한 줄 도움말
func _pen_words() -> String:
	if _garden.pacing:
		return Say.t("땅을 눌러 걸으면 걸은 자리를 따라 놓여요.") if Touch.on else Say.t("걸은 자리를 따라 놓여요.")
	if _pen == _garden.RUB:
		return Say.t("지울 선을 눌러요. 선 하나가 통째로 지워져요.")
	var how := Say.t("손가락으로 땅을 문지르면 그어져요.") if Touch.on else Say.t("땅을 누른 채 끌면 그어져요.")
	if _pen == "brook":
		match _garden.laid.brook_kind():
			"dry":
				return Say.t("별에 가까워서 물이 말라 있어요.") + "\n" + how
			"frozen":
				return Say.t("별에서 멀어서 물이 얼어 있어요.") + "\n" + how
			"lava":
				return Say.t("별에 바짝 붙어서 바위가 녹아 흘러요.") + "\n" + how
	return how + "\n" + (Say.t("두 손가락으로 끌면 둘러봐요.") if Touch.on else Say.t("오른쪽 단추로 끌면 둘러봐요."))


func _card(kind: String, state: Dictionary) -> Button:
	var balance: RefCounted = _main.session.balance
	var made := Ui.choice("", false, hold.bind(kind))
	made.focus_mode = Control.FOCUS_NONE
	made.custom_minimum_size = CARD
	made.set_meta("kind", kind)
	var mine: bool = Things.owned(state, kind, balance)
	var used: bool = mine and Things.of(kind).get("one", false) and state["home"]["things"].any(func(thing: Dictionary) -> bool: return thing["kind"] == kind)
	made.disabled = not mine or used
	# 아직 받지 못한 것에는 누가 주는지 적는다
	var words: String = Things.name_of(kind) if mine else _main.session.catalog.short_name(Things.of(kind)["from"])
	var art := _dress(made, "home_" + kind, words, Ui.INK if mine else Ui.INK_SOFT)
	art.modulate = Color.WHITE if mine else Color(0.62, 0.72, 0.80, 0.55)
	made.tooltip_text = "" if Touch.on or mine else Say.t("%s의 이웃과 아는 사이가 되면 받아요.") % Say.named(words)
	if used:
		art.modulate.a = 0.45
	return made


## 물건을 들었다. id 를 주면 놓여 있던 것을 옮긴다
func hold(kind: String, id: int = -1) -> void:
	_garden.take(kind, id)
	Ui.clear(_box)
	var line := Ui.row(24)
	line.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_box.add_child(line)
	var art := TextureRect.new()
	art.texture = Icons.thing("home_" + kind)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.custom_minimum_size = Vector2(120, 120)
	line.add_child(art)
	var words := Ui.column(6)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(words)
	words.add_child(Ui.title(Things.name_of(kind), 34))
	_told = "?"
	_tell = Ui.para("", 460.0)
	_tell.custom_minimum_size.y = 62.0
	words.add_child(_tell)
	var acts := Ui.row(12)
	acts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(acts)
	_put = _act(acts, Say.t("놓기"), "F", func() -> void: wants_put.emit(), true)
	_act(acts, Say.t("방향 돌리기"), "G", _garden.rotate_ghost)
	if id >= 0:
		_act(acts, Say.t("가방에 넣기"), "", func() -> void:
			_garden.put_away(id)
			show_shelf()
		)
	_act(acts, Say.t("그만두기"), "", show_shelf)


func _act(line: Control, words: String, key: String, callback: Callable, first: bool = false) -> Button:
	var spot := Ui.column(6)
	var made: Button = Ui.action(words, callback) if first else Ui.button(words, callback)
	made.focus_mode = Control.FOCUS_NONE
	made.set_meta("act", words)
	spot.add_child(made)
	var under: Control = Ui.key(key) if not key.is_empty() and not Touch.on else Ui.gap(30)
	under.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	spot.add_child(under)
	line.add_child(spot)
	return made


## 놓고 나면 같은 것을 또 놓을 수 있게 들고 있고, 하나뿐인 것과 옮긴 것은 고르는 쪽으로 돌아간다
func placed() -> void:
	var state: Dictionary = _main.session.state()
	if _garden.moving >= 0 or Things.of(_garden.kind).get("one", false) or state["home"]["things"].size() >= _main.session.home.most():
		show_shelf()
	else:
		_garden.rest()


func _process(_delta: float) -> void:
	if _pace != null and _tell != null and is_instance_valid(_garden):
		var help := _pen_words()
		if help != _told:
			_told = help
			_tell.text = Ui.keep(help)
			_pace.text = Say.t("그만 긋기") if _garden.pacing else Say.t("걸으며 긋기")
			_pace.disabled = _pen == _garden.RUB
		return
	if _tell == null or not is_instance_valid(_garden) or _garden.kind.is_empty():
		return
	var now: String = _garden.problem
	if now.is_empty():
		now = Say.t("땅을 누르면 자리가 보이고, 한 번 더 누르면 놓여요.") if Touch.on else Say.t("걸으면 함께 움직여요. 땅을 눌러도 놓을 수 있어요.")
	if now == _told:
		return
	_told = now
	_tell.text = now
	_tell.add_theme_color_override("font_color", Ui.INK if _garden.problem.is_empty() else Ui.POSTBOX)
	_put.disabled = not _garden.problem.is_empty()


func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(_garden) and not _garden.kind.is_empty() and event.is_action_pressed("u360_dance"):
		_garden.rotate_ghost()
		get_viewport().set_input_as_handled()
