extends "res://scenes/ui/sheet.gd"
## 꾸미기 종이. 아래에 낮게 펴 두고 걸어 다니며 쓴다. 한 번에 여덟 가지만 보이고, 하나를 들면 놓기와 돌리기만 남는다.

signal wants_put

const Icons := preload("res://src/ui/icons.gd")
const Things := preload("res://src/content/home_things.gd")

const GROUPS: Array = ["처음부터 있는 물건", "가까운 이웃의 선물", "먼 이웃의 선물"]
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


func setup_garden(main: Node, garden: Node3D) -> void:
	_main = main
	_garden = garden
	setup("", WIDE + 80.0, {"side": "bottom", "shade": false, "head": false})
	_box = Ui.column(14)
	_box.custom_minimum_size = Vector2(WIDE, TALL)
	body.add_child(_box)
	show_shelf()


## 물건을 고르는 쪽
func show_shelf() -> void:
	_tell = null
	_garden.drop()
	Ui.clear(_box)
	var state: Dictionary = _main.session.state()
	var top := Ui.row(10)
	for index: int in range(GROUPS.size()):
		var tab := Ui.choice(Say.t(GROUPS[index]), index == _page, func() -> void:
			_page = index
			show_shelf()
		, Ui.SMALL)
		tab.focus_mode = Control.FOCUS_NONE
		tab.set_meta("tab", index)
		top.add_child(tab)
	top.add_child(Ui.spring())
	top.add_child(Ui.text(Say.t("놓은 물건 %d / %d") % [state["home"]["things"].size(), _main.session.home.most()], Ui.SMALL, Ui.INK_SOFT))
	var shut := Ui.icon_button("close", Say.t("닫기 (Esc)"), close)
	shut.focus_mode = Control.FOCUS_NONE
	top.add_child(shut)
	_box.add_child(top)
	var line := Ui.row(int((WIDE - CARD.x * EACH) / (EACH - 1)))
	for kind: String in Things.order().slice(_page * EACH, (_page + 1) * EACH):
		line.add_child(_card(kind, state))
	_box.add_child(line)


func _card(kind: String, state: Dictionary) -> Button:
	var balance: RefCounted = _main.session.balance
	var made := Ui.choice("", false, hold.bind(kind))
	made.focus_mode = Control.FOCUS_NONE
	made.custom_minimum_size = CARD
	made.set_meta("kind", kind)
	var mine: bool = Things.owned(state, kind, balance)
	var used: bool = mine and Things.of(kind).get("one", false) and state["home"]["things"].any(func(thing: Dictionary) -> bool: return thing["kind"] == kind)
	made.disabled = not mine or used
	var art := TextureRect.new()
	art.texture = Icons.thing("home_" + kind)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.size = Vector2(ART, ART)
	art.position = Vector2((CARD.x - ART) * 0.5, 10)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.modulate = Color.WHITE if mine else Color(0.62, 0.72, 0.80, 0.55)
	made.add_child(art)
	# 아직 받지 못한 것에는 누가 주는지 적는다
	var words: String = Things.name_of(kind) if mine else _main.session.catalog.short_name(Things.of(kind)["from"])
	var tag := Ui.text(words, Ui.fitted(words, "bold", Ui.SMALL, CARD.x - 14.0), Ui.INK if mine else Ui.INK_SOFT, true)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.position = Vector2(4, 100)
	tag.size = Vector2(CARD.x - 8.0, 30)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.add_child(tag)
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
