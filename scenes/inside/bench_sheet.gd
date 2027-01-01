extends "res://scenes/ui/sheet.gd"
## 공작대. 가구는 부분마다 모양과 색과 무늬를 따로 고르고, 조각 작품은 조각을 하나씩 쌓아 짓는다.
## 왼쪽 무대에 지금 만드는 것이 그대로 보인다. 다 만들면 HOME_DESIGN 하나로 저장하고 made 를 알린다.

signal made(id: int)                 ## 만든 도안의 번호

const Goods := preload("res://src/content/goods.gd")
const Papers := preload("res://src/content/papers.gd")
const Ground := preload("res://src/content/home_ground.gd")
const Rooms := preload("res://src/content/rooms.gd")
const Inside := preload("res://src/home/rooms.gd")
const Indoors := preload("res://src/home/indoors.gd")
const Stage := preload("res://scenes/inside/bench_stage.gd")
const Thumbs := preload("res://scenes/inside/thumbs.gd")
const Swatches := preload("res://scenes/inside/swatches.gd")
const Maker := preload("res://scenes/inside/goods_maker.gd")
const Korean := preload("res://src/core/korean.gd")
const Sfx := preload("res://src/ui/sfx.gd")

const STAGE := Vector2(540, 540)
const SIDE := 720.0
const GAP := 40.0
const AREA := 408.0                  ## 고르는 칸들의 높이
const GROUPS: Array = [
	["앉고 눕는 것", ["chair", "sofa", "bed", "cushion"]], ["얹고 담는 것", ["table", "shelf", "drawers", "ledge"]],
	["밝히고 키우는 것", ["lamp", "stove", "plant", "tank"]],
]
const TRIMS: Array = ["꾸미는 것", ["rug", "small", "frame", "clock", "window", "mobile"]]
const CARD := Vector2(171, 150)
const LOOKS: Array = [["shape", "모양"], ["paint", "색"], ["paper", "무늬"]]
const OWN_TABS: Array = [["bits", "조각"], ["place", "자리"], ["paint", "색"], ["paper", "무늬"], ["whole", "전체"]]
const TAB_TALL := 78.0                ## 휴대폰에서 이름표의 높이
const TAB_GAP := 18
const WHOLE := 99                    ## 부분이 아니라 전체(크기)를 고르는 쪽
const EACH_PAGE := 18
const UNDO_MOST := 40

var design: Dictionary = {}
var part := 0                        ## 고르고 있는 부분
var look := "shape"                  ## 그 부분에서 고르는 것. 조각 작품이면 OWN_TABS 의 하나
var bit := -1                        ## 고른 조각
var stage: Control

var _main: Node
var _target: Dictionary = {}         ## 놓인 자리에서 고칠 때 {"room", "item"}
var _thumbs: Node
var _undo: Array = []
var _page := 0
var _right: VBoxContainer
var _tabs: HBoxContainer
var _looks: HBoxContainer
var _area: Control
var _foot: HBoxContainer
var _tell: Label
var _make: Button
var _acts: HBoxContainer
var _phone := Touch.on and Touch.grow > 1.1      ## 휴대폰에서는 부분 이름표를 머리줄로 올리고, 생긴 자리만큼 이름표를 키운다
var _tall := 64.0 if Touch.on else 46.0          ## 태블릿과 PC 에서 이름표의 높이
var _brush := [5, 0]                 ## 새 조각에 바를 칠. 마지막에 고른 것을 이어 쓴다


## target 을 주면 방에 놓인 그것을 고친다
func setup_bench(main: Node, start: Dictionary = {}, target: Dictionary = {}) -> void:
	_main = main
	_target = target
	setup(Say.t("공작대"), STAGE.x + GAP + SIDE + 80.0, {"whole": true})
	_thumbs = Thumbs.new()
	add_child(_thumbs)
	if start.is_empty():
		show_kinds()
	else:
		begin(start)


# ───────────────────────── 무엇을 만들까 ─────────────────────────

func show_kinds() -> void:
	Maker.forget()
	_drop_tabs()
	design = {}
	stage = null
	heading.text = Say.tight(Say.t("공작대"))
	Ui.clear(body)
	var line := Ui.row(int(GAP))
	body.add_child(line)
	var left := Ui.column(12)
	line.add_child(left)
	for group: Array in GROUPS:
		left.add_child(Ui.text(Say.t(group[0]), Ui.BODY, Ui.INK, true))
		left.add_child(_kind_row(group[1]))
	var right := Ui.column(12)
	line.add_child(right)
	if knows_own(_main.session.state()):
		right.add_child(Ui.text(Say.t("내 마음대로"), Ui.BODY, Ui.INK, true))
		right.add_child(_own_card())
	right.add_child(Ui.text(Say.t(TRIMS[0]), Ui.BODY, Ui.INK, true))
	right.add_child(_kind_row(TRIMS[1].slice(0, 3)))
	right.add_child(_kind_row(TRIMS[1].slice(3)))
	refit()


## 조각 쌓기는 가구를 하나 만들어 본 다음에 나온다. 처음 연 공작대에는 고를 것이 이미 많다. 집에 처음부터 놓여 있던 가구는 세지 않는다
static func knows_own(state: Dictionary) -> bool:
	return state["home"].get("designs", []).any(func(design: Dictionary) -> bool: return not Rooms.is_first(design))


func _kind_row(kinds: Array) -> HBoxContainer:
	var row := Ui.row(12)
	for kind: String in kinds:
		var card := Ui.choice("", false, begin.bind(Goods.fresh(kind)))
		card.custom_minimum_size = CARD
		card.set_meta("make", kind)
		var art := Thumbs.rect(104.0)
		art.position = Vector2((CARD.x - 104.0) * 0.5, 6)
		card.add_child(art)
		_thumbs.show_in(art, Goods.fresh(kind))
		card.add_child(_name_tag(Goods.name_of(kind), CARD))
		row.add_child(card)
	return row


static func _name_tag(words: String, room: Vector2, ink: Color = Ui.INK) -> Label:
	var tag := Ui.name_in(words, room.x - 14.0, Ui.SMALL, true, 15)
	tag.add_theme_color_override("font_color", ink)
	tag.position = Vector2(7, room.y - 40.0)
	tag.size = Vector2(room.x - 14.0, 32)
	tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tag


## 조각 쌓기로 가는 카드. 조각으로 지은 보기 하나를 보여 준다
func _own_card() -> Button:
	var wide := CARD.x * 3.0 + 24.0
	var card := Ui.choice("", false, begin.bind(Goods.fresh(Goods.OWN)))
	card.custom_minimum_size = Vector2(wide, CARD.y)
	card.set_meta("make", Goods.OWN)
	var art := Thumbs.rect(138.0)
	art.position = Vector2(10, 5)
	card.add_child(art)
	_thumbs.show_in(art, SAMPLE)
	var words := Ui.column(4)
	words.position = Vector2(160, 0)
	words.size = Vector2(wide - 176.0, CARD.y - 6.0)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.add_child(Ui.text(Say.t("조각 쌓기"), Ui.BODY, Ui.INK, true))
	words.add_child(Ui.para(Say.t("조각을 하나씩 쌓아 무엇이든 지어요."), wide - 176.0, Ui.SMALL))
	card.add_child(words)
	return card


## 조각으로 지은 보기: 작은 로켓
const SAMPLE := {"kind": "own", "size": 1, "parts": [0], "skins": [], "bits": [
	[5, 0, 2, 0, 0, 0, 1, 1, 0], [5, 0, 5, 0, 0, 0, 1, 7, 0], [6, 0, 8, 0, 0, 0, 1, 7, 0], [11, -2, 1, 0, 0, 0, 0, 13, 0], [11, 2, 1, 0, 0, 0, 0, 13, 0],
	[3, 0, 6, 2, 0, 0, 0, 12, 0], [4, 0, 0, 0, 0, 0, 1, 14, 0]]}


# ───────────────────────── 만들기 ─────────────────────────

func begin(start: Dictionary) -> void:
	design = start.duplicate(true)
	design.erase("id")
	_undo.clear()
	part = 0
	bit = design["bits"].size() - 1 if _own() else -1
	look = "bits" if _own() else "shape"
	_page = 0
	heading.text = Say.tight(Goods.name_of(design["kind"]))
	Ui.clear(body)
	var line := Ui.row(int(GAP))
	body.add_child(line)
	var left := Ui.column(14)
	line.add_child(left)
	stage = Stage.new()
	stage.setup(STAGE)
	stage.picked.connect(pick_bit)
	stage.grabbed.connect(_remember)
	stage.dragged.connect(func(index: int, x: int, y: int, z: int) -> void:
		var one: Array = design["bits"][index]
		one[1] = x
		one[2] = y
		one[3] = z
		stage.show_design(design, bit)
	)
	left.add_child(stage)
	_acts = Ui.row(10)
	left.add_child(_acts)
	_right = Ui.column(14)
	_right.custom_minimum_size.x = SIDE
	line.add_child(_right)
	_drop_tabs()
	_tabs = Ui.row(TAB_GAP if _phone else 10)
	if _phone:
		add_to_head(_tabs)
	else:
		_right.add_child(_tabs)
	_looks = Ui.row(TAB_GAP if _phone else 10)
	_looks.custom_minimum_size.y = (TAB_TALL if _phone else _tall) if not _own() else 46.0
	_right.add_child(_looks)
	_area = Control.new()
	_area.custom_minimum_size = Vector2(SIDE, AREA)
	_right.add_child(_area)
	_foot = Ui.row(16)
	_foot.custom_minimum_size.y = 62.0
	_right.add_child(_foot)
	_tell = Ui.para("", SIDE - 260.0, Ui.SMALL)
	_tell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tell.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_foot.add_child(_tell)
	_make = Ui.action(Say.t("이대로 바꾸기") if not _target.is_empty() else Say.t("만들기"), finish, 26)
	_make.set_meta("act", "make")
	_make.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_foot.add_child(_make)
	stage.show_design(design, bit)
	_fill()
	refit()


## 머리줄에 올려 둔 이름표를 치운다
func _drop_tabs() -> void:
	if is_instance_valid(_tabs) and _tabs.get_parent() == _head:
		_head.remove_child(_tabs)
		_tabs.queue_free()
	_tabs = null


func _own() -> bool:
	return design.get("kind") == Goods.OWN


func _remember() -> void:
	_undo.append([design.duplicate(true), bit])
	if _undo.size() > UNDO_MOST:
		_undo.pop_front()


func undo() -> void:
	if _undo.is_empty():
		return
	var last: Array = _undo.pop_back()
	design = last[0]
	bit = last[1]
	Sfx.play("tick", 0.6)
	_changed()


func _changed() -> void:
	stage.show_design(design, bit)
	_fill()


## 고르는 쪽을 새로 채운다. 글쇠로 고르던 자리는 그대로 둔다
func _fill() -> void:
	var owner_ := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	var held := _name_spot(owner_) if owner_ != null and is_ancestor_of(owner_) else ""
	for part_: Node in [_tabs, _looks, _area, _acts]:
		Ui.clear(part_)
	_fill_tabs()
	match look:
		"shape": _fill_shapes()
		"paint": _fill_paints()
		"paper": _fill_papers()
		"bits": _fill_bits()
		"place": _fill_place()
		"whole": _fill_whole()
	_fill_under()
	_refresh_foot()
	if not held.is_empty():
		for one: Node in find_children("*", "Button", true, false):
			if _name_spot(one) == held:
				(one as Button).grab_focus()
				return


static func _name_spot(node: Node) -> String:
	for key: String in ["act", "tab", "look", "option", "paint", "paper", "bit"]:
		if node.has_meta(key):
			return "%s:%s" % [key, node.get_meta(key)]
	return ""


func _tab(words: String, chosen: bool, key: String, value: Variant, then: Callable, size_: int = Ui.BODY) -> Button:
	var made_ := Ui.choice(words, chosen, then, size_)
	made_.set_meta(key, value)
	if key not in ["tab", "look"]:
		return made_
	if not _phone:
		made_.custom_minimum_size.y = _tall
	else:
		made_.add_theme_font_size_override("font_size", maxi(size_, Ui.fitted(words, "bold", 28, 200.0)))
		made_.custom_minimum_size = Vector2(TAB_TALL * 1.3, TAB_TALL)
	return made_


func _fill_tabs() -> void:
	if _own():
		for one: Array in OWN_TABS:
			_tabs.add_child(_tab(Say.t(one[1]), look == one[0], "tab", one[0], show_look.bind(one[0])))
		_looks.add_child(Ui.text(Say.t("조각 %d / %d") % [design["bits"].size(), Goods.BITS_MOST], Ui.SMALL, Ui.INK_SOFT))
		if bit < 0 and look in ["place", "paint", "paper"] and not design["bits"].is_empty():
			_looks.add_child(Ui.text(Say.t("왼쪽에서 조각을 골라 주세요."), Ui.SMALL, Ui.INK))
		return
	var parts: Array = Goods.GOODS[design["kind"]]["parts"]
	var names: Array = parts.map(func(one: Array) -> String: return Say.t(one[0])) + [Say.t("크기")]
	var size_ := Ui.even(names, Ui.BODY, (SIDE - 10.0 * names.size()) / names.size())
	for index: int in range(parts.size()):
		_tabs.add_child(_tab(names[index], part == index and look != "whole", "tab", index, show_part.bind(index), size_))
	_tabs.add_child(_tab(names[-1], look == "whole", "tab", WHOLE, show_part.bind(WHOLE), size_))
	if look != "whole":
		for one: Array in LOOKS:
			_looks.add_child(_tab(Say.t(one[1]), look == one[0], "look", one[0], show_look.bind(one[0]), Ui.SMALL))


func show_part(index: int) -> void:
	if index == WHOLE:
		look = "whole"
	else:
		part = index
		if look == "whole":
			look = "shape"
	_page = 0
	_fill()


func show_look(next: String) -> void:
	look = next
	_page = 0
	_fill()


func _grid(columns: int, gap: int) -> GridContainer:
	var made_ := GridContainer.new()
	made_.columns = columns
	made_.add_theme_constant_override("h_separation", gap)
	made_.add_theme_constant_override("v_separation", gap)
	return made_


# ── 가구의 모양 ──

func _fill_shapes() -> void:
	var options: Array = Goods.GOODS[design["kind"]]["parts"][part][1]
	var side := Vector2((SIDE - 36.0) / 4.0, (AREA - 12.0) / 2.0)
	var grid := _grid(4, 12)
	for index: int in range(options.size()):
		var trial := design.duplicate(true)
		trial["parts"][part] = index
		var card := Ui.choice("", index == design["parts"][part], choose_shape.bind(index))
		card.custom_minimum_size = side
		card.set_meta("option", index)
		var art := Thumbs.rect(168.0)
		art.position = (side - art.size) * 0.5 - Vector2(0, 3)
		card.add_child(art)
		_thumbs.show_in(art, trial)
		grid.add_child(card)
	_area.add_child(grid)


func choose_shape(index: int) -> void:
	if design["parts"][part] == index:
		return
	_remember()
	design["parts"][part] = index
	Sfx.play("wood", 0.5)
	_changed()


# ── 색과 무늬 ──

## 지금 고른 부분(조각)에 입힌 [칠, 포장지]. 고른 것이 없으면 다음에 쓸 붓
func _skin() -> Array:
	if not _own():
		return design["skins"][part]
	return [design["bits"][bit][7], design["bits"][bit][8]] if bit >= 0 else _brush


func _dress(skin: Array) -> void:
	_remember()
	if not _own():
		design["skins"][part] = skin
	elif bit >= 0:
		design["bits"][bit][7] = skin[0]
		design["bits"][bit][8] = skin[1]
	_brush = skin.duplicate()
	Sfx.play("pop", 0.5)
	_changed()


func _fill_paints() -> void:
	var stack := Ui.column(12)
	_area.add_child(stack)
	var grid := _grid(8, 10)
	var side := (SIDE - 70.0) / 8.0
	var now: Array = _skin()
	for number: int in range(Goods.PAINTS.size()):
		grid.add_child(Swatches.paint(number, number == now[0], choose_paint.bind(number), side))
	stack.add_child(grid)
	stack.add_child(Ui.text(Say.t("땅에서 판 재료로 하는 칠"), Ui.SMALL, Ui.INK_SOFT))
	var row := Ui.row(10)
	var stock := Indoors.stock(_main.session.state(), _target)
	for index: int in range(Goods.STUFF.size()):
		var number := Goods.PAINTS.size() + index
		var tile := Swatches.stuff(number, int(stock.get(Goods.STUFF[index], 0)), number == now[0], choose_paint.bind(number), 76.0)
		tile.tooltip_text = Ground.name_of(Goods.STUFF[index])
		row.add_child(tile)
	stack.add_child(row)


func choose_paint(number: int) -> void:
	_dress([number, 0 if Goods.is_stuff(number) else _skin()[1]])


func _fill_papers() -> void:
	var owned: Array = Papers.owned(_main.session.state())
	var now: Array = _skin()
	var ink: int = now[0] if not Goods.is_stuff(now[0]) else 0
	var stack := Ui.column(12)
	_area.add_child(stack)
	var grid := _grid(6, 10)
	var side := (AREA - 20.0 - 58.0) / 3.0
	for number: int in owned.slice(_page * EACH_PAGE, (_page + 1) * EACH_PAGE):
		grid.add_child(Swatches.paper(ink, number, number == now[1] and not Goods.is_stuff(now[0]), choose_paper.bind(number), side))
	stack.add_child(grid)
	var line := Ui.row(12)
	line.add_child(Ui.para(Say.t("모은 포장지 %d / %d. 마을의 집에 들어가면 그곳의 무늬를 얻어요.") % [owned.size(), Papers.size()], SIDE - 130.0, Ui.SMALL, Ui.INK_SOFT))
	if owned.size() > EACH_PAGE:
		line.add_child(Ui.spring())
		for step: int in [-1, 1]:
			var turn := Ui.icon_button("back" if step < 0 else "forward", Say.t("앞의 무늬들") if step < 0 else Say.t("다음 무늬들"), func() -> void:
				_page = posmod(_page + step, ceili(owned.size() / float(EACH_PAGE)))
				_fill()
			)
			turn.set_meta("act", "page%d" % step)
			line.add_child(turn)
	stack.add_child(line)


func choose_paper(number: int) -> void:
	var ink: int = _skin()[0]
	_dress([ink if not Goods.is_stuff(ink) else 0, number])


# ── 크기 ──

func _fill_whole() -> void:
	var stack := Ui.column(18)
	_area.add_child(stack)
	stack.add_child(Ui.text(Say.t("크기"), Ui.SMALL, Ui.INK_SOFT))
	var row := Ui.row(12)
	for index: int in range(Goods.SIZES.size()):
		row.add_child(_tab(Say.t(Goods.SIZE_NAMES[index]), design["size"] == index, "option", index, func() -> void:
			_remember()
			design["size"] = index
			Sfx.play("tick", 0.6)
			_changed()
		))
	stack.add_child(row)
	if not _own():
		return
	stack.add_child(Ui.text(Say.t("놓는 곳"), Ui.SMALL, Ui.INK_SOFT))
	var where := Ui.row(12)
	for index: int in range(2):
		where.add_child(_tab(Say.t("바닥에 놓기") if index == 0 else Say.t("벽에 걸기"), design["parts"][0] == index, "option", 10 + index, func() -> void:
			_remember()
			design["parts"][0] = index
			_changed()
		))
	stack.add_child(where)


# ── 조각 쌓기 ──

func _fill_bits() -> void:
	var grid := _grid(6, 10)
	var side := Vector2((SIDE - 50.0) / 6.0, (AREA - 20.0) / 3.0)
	for index: int in range(Goods.BITS.size()):
		var card := Ui.choice("", false, add_bit.bind(index))
		card.custom_minimum_size = side
		card.disabled = design["bits"].size() >= Goods.BITS_MOST
		card.set_meta("bit", index)
		var art := Thumbs.rect(96.0)
		art.position = (side - art.size) * 0.5 - Vector2(0, 3)
		card.add_child(art)
		_thumbs.show_in(art, {"kind": Goods.OWN, "size": 1, "parts": [0], "skins": [], "bits": [[index, 0, 0, 0, 0, 0, 1, _brush[0], _brush[1]]]})
		grid.add_child(card)
	_area.add_child(grid)


## 새 조각은 고른 조각 위에 올라앉는다
func add_bit(shape: int) -> void:
	if design["bits"].size() >= Goods.BITS_MOST:
		return
	_remember()
	var at := [0, 0, 0]
	if bit >= 0:
		at = [design["bits"][bit][1], design["bits"][bit][2], design["bits"][bit][3]]
	design["bits"].append([shape, at[0], 7 if design["parts"][0] == 1 and bit < 0 else at[1], at[2], 0, 0, 1, _brush[0], _brush[1]])
	var last: int = design["bits"].size() - 1
	if design["parts"][0] == 0:
		design["bits"][last][2] = Stage.rest(design["bits"], last, at[0], at[2])
	elif bit >= 0:
		design["bits"][last][2] = mini(ceili(Goods.bit_box(design["bits"][bit]).end.y / Goods.STEP - 0.01), Goods.PLOT_HIGH)
	bit = last
	Sfx.play("wood", 0.7, 0.9 + 0.05 * (last % 6))
	_changed()


func pick_bit(index: int) -> void:
	if not _own() or index == bit:
		return
	bit = index
	if bit >= 0:
		_brush = [design["bits"][bit][7], design["bits"][bit][8]]
	_changed()


func _fill_place() -> void:
	var stack := Ui.column(16)
	_area.add_child(stack)
	var free := bit >= 0
	var row := Ui.row(12)
	for one: Array in [["turn", Say.t("방향 돌리기"), turn_bit], ["lie", Say.t("눕혀 보기"), lie_bit]]:
		var made_ := Ui.button(one[1], one[2])
		made_.disabled = not free
		made_.set_meta("act", one[0])
		row.add_child(made_)
	stack.add_child(row)
	stack.add_child(Ui.text(Say.t("조각의 크기"), Ui.SMALL, Ui.INK_SOFT))
	var sizes := Ui.row(12)
	for index: int in range(Goods.GROWS.size()):
		var made_ := _tab(Say.t(Goods.SIZE_NAMES[index]), free and design["bits"][bit][6] == index, "option", index, grow_bit.bind(index))
		made_.disabled = not free
		sizes.add_child(made_)
	stack.add_child(sizes)
	stack.add_child(Ui.text(Say.t("한 칸씩 옮기기"), Ui.SMALL, Ui.INK_SOFT))
	var pad := Ui.row(12)
	var wall: bool = design["parts"][0] == 1
	for one: Array in [["left", "back", Say.t("왼쪽으로"), Vector3i(-1, 0, 0)], ["right", "forward", Say.t("오른쪽으로"), Vector3i(1, 0, 0)], ["far", "up", Say.t("위로") if wall else Say.t("뒤로"), Vector3i(0, 0, -1)],
			["near", "down", Say.t("아래로") if wall else Say.t("앞으로"), Vector3i(0, 0, 1)], ["high", "launch", Say.t("앞으로") if wall else Say.t("위로"), Vector3i(0, 1, 0)], ["low", "land", Say.t("뒤로") if wall else Say.t("아래로"), Vector3i(0, -1, 0)]]:
		var made_ := Ui.button("", nudge.bind(one[3]))
		made_.custom_minimum_size = Vector2((SIDE - 60.0) / 6.0, 92)
		made_.disabled = not free
		made_.set_meta("act", one[0])
		var art := Ui.icon(one[1], 34.0)
		art.position = Vector2((made_.custom_minimum_size.x - 34.0) * 0.5, 10)
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		made_.add_child(art)
		made_.add_child(_name_tag(one[2], made_.custom_minimum_size))
		pad.add_child(made_)
	stack.add_child(pad)


func turn_bit() -> void:
	_edit_bit(func(one: Array) -> void: one[4] = (int(one[4]) + 1) % Goods.TURNS)


func lie_bit() -> void:
	_edit_bit(func(one: Array) -> void: one[5] = (int(one[5]) + 1) % 3)


func grow_bit(index: int) -> void:
	_edit_bit(func(one: Array) -> void: one[6] = index)


## 보이는 쪽을 기준으로 한 칸. 벽에 거는 것은 앞뒤 대신 위아래로 간다
func nudge(by: Vector3i) -> void:
	_edit_bit(func(one: Array) -> void:
		var step := Vector3i(by.x, -by.z, by.y) if design["parts"][0] == 1 else by
		if design["parts"][0] == 0 and by.y == 0:
			var way := Vector2(by.x, by.z).rotated(-snappedf(stage.look_turn(), PI * 0.5))
			step = Vector3i(roundi(way.x), 0, roundi(way.y))
		one[1] = clampi(one[1] + step.x, -Goods.PLOT, Goods.PLOT)
		one[2] = clampi(one[2] + step.y, 0, Goods.PLOT_HIGH)
		one[3] = clampi(one[3] + step.z, -Goods.PLOT, Goods.PLOT)
	)


func _edit_bit(change: Callable) -> void:
	if bit < 0:
		return
	_remember()
	change.call(design["bits"][bit])
	Sfx.play("tick", 0.6)
	_changed()


func copy_bit() -> void:
	if bit < 0 or design["bits"].size() >= Goods.BITS_MOST:
		return
	_remember()
	var twin: Array = design["bits"][bit].duplicate()
	twin[1] = clampi(twin[1] + (4 if twin[1] <= 2 else -4), -Goods.PLOT, Goods.PLOT)
	design["bits"].append(twin)
	bit = design["bits"].size() - 1
	Sfx.play("wood", 0.7)
	_changed()


func drop_bit() -> void:
	if bit < 0:
		return
	_remember()
	design["bits"].remove_at(bit)
	bit = mini(bit, design["bits"].size() - 1)
	Sfx.play("whoosh", 0.4)
	_changed()


# ───────────────────────── 아래 ─────────────────────────

func _fill_under() -> void:
	var acts: Array = [["undo", Say.t("되돌리기"), undo, _undo.is_empty()]]
	if _own():
		acts.append(["copy", Say.t("하나 더"), copy_bit, bit < 0 or design["bits"].size() >= Goods.BITS_MOST])
		acts.append(["drop", Say.t("빼기"), drop_bit, bit < 0])
	if _target.is_empty():
		acts.append(["kinds", Say.t("다른 것 만들기"), show_kinds, false])
	var names: Array = acts.map(func(one: Array) -> String: return one[1])
	var size_ := Ui.even(names, Ui.SMALL, (STAGE.x - 10.0 * (acts.size() - 1)) / acts.size())
	for one: Array in acts:
		var made_ := Ui.button(one[1], one[2], size_)
		made_.disabled = one[3]
		made_.set_meta("act", one[0])
		_acts.add_child(made_)


func _refresh_foot() -> void:
	var lacks: Array = Indoors.lacks(_main.session.state(), design, _target)
	var cost := Goods.cost(design)
	var words := ""
	if _own() and design["bits"].is_empty():
		words = Say.t("조각을 누르면 무대 위에 올라가요.")
	elif not lacks.is_empty():
		words = Say.t("%s 모자라요. 땅을 파면 나와요.") % Korean.josa(Ground.name_of(lacks[0]), "이")
	elif not cost.is_empty():
		words = Say.t("드는 재료: %s") % ", ".join(cost.keys().map(func(stuff: String) -> String: return "%s %d" % [Ground.name_of(stuff), cost[stuff]]))
	elif _own():
		words = Say.t("조각을 끌어 옮기고, 빈 곳을 끌어 돌려 봐요.")
	_tell.text = Ui.keep(words)
	_make.disabled = not lacks.is_empty() or (_own() and design["bits"].is_empty())


## 조각 작품은 바닥에 닿도록 내린다
func _clean() -> Dictionary:
	var out := design.duplicate(true)
	if _own():
		var low := 99
		for one: Array in out["bits"]:
			low = mini(low, one[2])
		for one: Array in out["bits"]:
			one[2] -= low
	return out


func finish() -> void:
	var clean := _clean()
	var command := {"type": "HOME_DESIGN", "design": clean}
	if not _target.is_empty():
		command.merge(_target)
	var done: Dictionary = _main.session.dispatch(command)
	if not done["ok"] and done["code"] != "ALREADY":
		_main.toast(done["message"])
		Sfx.play("miss")
		return
	Sfx.play("found")
	var id := 0
	for known: Dictionary in _main.session.state()["home"]["designs"]:
		if Goods.key_of(known) == Goods.key_of(clean):
			id = known["id"]
	made.emit(id)
