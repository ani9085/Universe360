extends "res://scenes/ui/sheet.gd"
## 행성 도감. 지금까지 찾은 외계행성이 모두 들어 있다. 하나를 고르면 지도에서 그 별을 보여 주고, 거기서 떠난다.

const Stamp := preload("res://scenes/ui/stamp.gd")
const Exo := preload("res://src/catalog/exo_catalog.gd")
const ExoWorlds := preload("res://src/content/exo_worlds.gd")
const ExoLooks := preload("res://scenes/surface/exo_looks.gd")
const PlaceSheet := preload("res://scenes/ui/place_sheet.gd")
const Schema := preload("res://src/contracts/schema.gd")

const SLOT := Vector2(118, 134)
const COLUMNS := 6
const ROWS := 3
const SIDE := 400.0
const TABS := [["famous", "이름난 곳"], ["been", "다녀온 곳"], ["near", "가까운 곳"], ["hot", "뜨거운 곳"], ["cold", "차가운 곳"], ["big", "커다란 곳"], ["small", "조그만 곳"]]

var picked := ""
var _main: Node
var _tab := ""
var _page := 0
var _list: Array = []
var _slots: Dictionary = {}
var _grid: GridContainer
var _detail: VBoxContainer
var _tabs: Dictionary = {}
var _pager: Label
var _turns: Array = []
var _empty: Label
var _search: LineEdit


func setup_planets(main: Node, id: String = "") -> void:
	_main = main
	var session: RefCounted = main.session
	var boxes: int = session.balance.boxes(session.state()).size()
	setup(Say.t("행성 도감"), 1290, {"cover": "atlas", "subtitle": Say.t("다른 별을 도는 행성 %s개가 실려 있어요. %s") % [Ui.thousands(Exo.count()),
			Say.t("아직 우리 우체통이 선 곳은 없어요.") if boxes == 0 else Say.t("그 가운데 %d곳에 우리 우체통이 있어요.") % boxes]})
	var head := Ui.row(6)
	for tab: Array in TABS:
		var button := Ui.choice(Say.t(tab[1]), false, func() -> void: _open(tab[0]), Ui.SMALL)
		_tabs[tab[0]] = button
		head.add_child(button)
	head.add_child(Ui.spring())
	_search = LineEdit.new()
	_search.placeholder_text = Say.t("케플러-186 f")
	_search.tooltip_text = Say.t("이름으로 찾기")
	_search.custom_minimum_size = Vector2(250, 44)
	_search.right_icon = preload("res://src/ui/icons.gd").texture("search", 22, Ui.INK_SOFT)
	_search.text_changed.connect(_find)
	head.add_child(_search)
	body.add_child(head)
	var line := Ui.row(40)
	body.add_child(line)
	var left := Ui.column(10)
	left.custom_minimum_size = Vector2(SLOT.x * COLUMNS + 6.0 * (COLUMNS - 1), SLOT.y * ROWS + 70.0)
	line.add_child(left)
	_grid = GridContainer.new()
	_grid.columns = COLUMNS
	_grid.add_theme_constant_override("h_separation", 6)
	_grid.add_theme_constant_override("v_separation", 4)
	left.add_child(_grid)
	_empty = Ui.para("", SLOT.x * COLUMNS, Ui.BODY, Ui.INK_SOFT)
	left.add_child(_empty)
	left.add_child(Ui.spring())
	var foot := Ui.row(8)
	for step: int in [-1, 1]:
		var turn := Ui.icon_button("back" if step < 0 else "forward", Say.t("앞 장") if step < 0 else Say.t("다음 장"), func() -> void: _turn(step))
		_turns.append(turn)
	_pager = Ui.text("", Ui.BODY, Ui.INK_SOFT)
	_pager.custom_minimum_size.x = 84
	_pager.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.add_child(_turns[0])
	foot.add_child(_pager)
	foot.add_child(_turns[1])
	foot.add_child(Ui.spring())
	foot.add_child(Ui.button(Say.t("아무 행성이나 고르기"), _any))
	left.add_child(foot)
	_detail = Ui.column(9)
	_detail.custom_minimum_size = Vector2(SIDE, 0)
	line.add_child(_detail)
	_open("been" if boxes > 0 and id.is_empty() else "famous", id)


## 놀이 상태에 있는 외계행성들. 최근에 간 곳부터.
func _been() -> Array:
	var out: Array = (_main.session.state()["discovered"] as Array).filter(func(id: String) -> bool: return Exo.is_real(id))
	out.reverse()
	return out


func _open(tab: String, id: String = "") -> void:
	_tab = tab
	if not _search.text.is_empty():
		_search.text = ""
	for key: String in _tabs:
		Ui.mark_chosen(_tabs[key], key == tab)
	_list = _been() if tab == "been" else (ExoWorlds.famous().keys() if tab == "famous" else Exo.sorted(tab))
	_page = 0
	if not id.is_empty():
		if id not in _list:
			_list.push_front(id)
		_page = _list.find(id) / (COLUMNS * ROWS)
	_fill(id)


func _find(words: String) -> void:
	if words.strip_edges().is_empty():
		_open("famous")
		return
	_tab = ""
	for key: String in _tabs:
		Ui.mark_chosen(_tabs[key], false)
	_list = Exo.search(words)
	_page = 0
	_fill("", false)


func _any() -> void:
	var all := Exo.ids()
	var id: String = all[randi() % all.size()]
	_tab = ""
	for key: String in _tabs:
		Ui.mark_chosen(_tabs[key], false)
	_list = [id]
	for other: String in Exo.planets_of(Exo.host_index(id)):
		if other != id:
			_list.append(other)
	_page = 0
	_fill(id)


func _turn(step: int) -> void:
	_page = clampi(_page + step, 0, _pages() - 1)
	Ui.Sfx.play("tick")
	_fill("")


func _pages() -> int:
	return maxi(ceili(_list.size() / float(COLUMNS * ROWS)), 1)


func _fill(id: String, grab: bool = true) -> void:
	Ui.clear(_grid)
	_slots = {}
	var shown := _list.slice(_page * COLUMNS * ROWS, (_page + 1) * COLUMNS * ROWS)
	for other: String in shown:
		_grid.add_child(_slot(other))
	_empty.visible = shown.is_empty()
	_empty.text = Ui.keep(Say.t("아직 다녀온 외계행성이 없어요. 우주 지도에서 고리를 두른 별을 고르거나, 이 도감에서 행성을 골라 떠나 봐요.") if _tab == "been"
			else Say.t("그런 이름의 행성을 찾지 못했어요. 별 이름의 일부만 적어도 찾아 줘요."))
	_pager.text = "%d / %d" % [_page + 1, _pages()]
	_turns[0].disabled = _page == 0
	_turns[1].disabled = _page >= _pages() - 1
	picked = ""
	if shown.is_empty():
		Ui.clear(_detail)
		return
	_show(id if id in shown else shown[0])
	if grab:
		Ui.focus(_slots[picked])


func _slot(id: String) -> Button:
	var slot := Button.new()
	slot.custom_minimum_size = SLOT
	for state: String in ["normal", "hover", "pressed"]:
		slot.add_theme_stylebox_override(state, Ui.box(Ui.CLEAR if state == "normal" else Ui.PAPER_SHADE))
	slot.add_theme_stylebox_override("focus", Ui.outline(Ui.AIRBLUE, 0, 0, 3))
	slot.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	slot.tooltip_text = _main.session.catalog.short_name(id)
	var state: Dictionary = _main.session.state()
	var stamp := Stamp.new()
	stamp.setup(ExoLooks.stamp(id, _main.session.catalog.short_name(id)), 102, {"marked": _main.session.balance.has_box(id, Schema.bond_of(state, id))})
	stamp.position = Vector2(8, 8)
	slot.add_child(stamp)
	slot.focus_entered.connect(func() -> void: _show(id))
	slot.pressed.connect(func() -> void: _show(id))
	_slots[id] = slot
	return slot


func _show(id: String) -> void:
	if picked == id:
		return
	picked = id
	for key: String in _slots:
		(_slots[key] as Button).add_theme_stylebox_override("normal", Ui.outline(Ui.AIRBLUE, 0, 0, 3) if key == id else Ui.box(Ui.CLEAR))
	Ui.clear(_detail)
	let_go()
	var session: RefCounted = _main.session
	var state: Dictionary = session.state()
	var name_: String = session.catalog.short_name(id)
	_detail.add_child(Ui.title(name_, 34 if name_.length() <= 14 else 26))
	_detail.add_child(Ui.text(session.worlds.title(id), Ui.BODY, Ui.INK_SOFT))
	if Exo.traits(id).get("doubted", false):
		_detail.add_child(Ui.para(Say.t("정말 있는지 과학자들이 아직 다투고 있는 행성이에요."), SIDE, Ui.SMALL))
	_detail.add_child(Ui.gap(2))
	for fact: Array in facts(session, id):
		var row := Ui.row(12)
		row.add_child(Ui.text(fact[0], Ui.BODY, Ui.INK_SOFT))
		row.add_child(Ui.spring())
		row.add_child(Ui.text(fact[1], Ui.BODY, Ui.INK, true))
		_detail.add_child(row)
	var card := Ui.link(Say.t("진짜 숫자가 적힌 카드 보기"), func() -> void: _main.open_card(id), Ui.BODY)
	card.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_detail.add_child(card)
	_detail.add_child(Ui.gap(4))
	var known: bool = state["bonds"].has(id)
	if known:
		var bond: Dictionary = Schema.bond_of(state, id)
		_detail.add_child(Ui.para(Say.t("우체통이 서 있어요. 이웃과 %s") % preload("res://src/core/korean.gd").josa(session.balance.bond_level_name(session.balance.bond_level(int(bond["points"]))), "이에요") + ("。" if Say.tongue in Say.SQUARE else ".")
				if session.balance.has_box(id, bond) else Say.t("이웃 %d명과 모두 인사하고 놀이에서 별을 하나 받으면 우체통이 서요.") % session.balance.native_count(id), SIDE))
	if id == state["ship"]["body_id"] and state["ship"]["mode"] != Schema.FLIGHT:
		_detail.add_child(Ui.para(Say.t("지금 여기 있어요."), SIDE, Ui.BODY, Ui.INK_SOFT))
		return
	if state["ship"]["mode"] == Schema.FLIGHT:
		_detail.add_child(Ui.para(Say.t("다른 곳으로 가는 중이에요. 도착하면 떠날 수 있어요."), SIDE, Ui.BODY, Ui.INK_SOFT))
		return
	var fare: int = int(session.navigation.quote(state, id)["fuel"])
	var tank: int = session.balance.fuel_capacity_for(state)
	_detail.add_child(Ui.para(Say.t("가는 데 연료가 %d 들어요. 탱크에는 %d까지 담겨요.") % [fare, tank]
			+ (Say.t(" 이웃과 더 친해져서 탱크를 키운 다음에 가요.") if fare > tank else ""), SIDE, Ui.BODY, Ui.INK_SOFT if fare <= tank else Ui.INK))
	var go := Ui.action(Say.t("지도에서 보기"), func() -> void: _main.show_on_map(id), 24)
	go.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_detail.add_child(go)
	keep_in_reach(go)


## 짧은 숫자들 [[이름, 값]…]
static func facts(session: RefCounted, id: String) -> Array:
	var made := Exo.traits(id)
	var out: Array = []
	if made.is_empty():
		return out
	var far := float(made["ly"])
	out.append([Say.t("거리"), Say.fit(Say.t("%s광년") % ("%.1f" % far if far < 100.0 else Ui.korean_number(far)))])
	out.append([Say.t("크기"), Say.fit(Say.t("지구의 %s배") % _times(float(made["radius"]))) if made["sized"] else Say.t("아직 몰라요")])
	if made["weighed"]:
		out.append([Say.t("무게"), (Say.t("지구의 %s배 넘게") if made["at_least"] else Say.t("지구의 %s배")) % _times(float(made["mass"]))])
	if made["warmth"] != null:
		var warm := int(round(float(made["warmth"]) - 273.15))
		out.append([Say.t("온도"), Say.t("%s %s도쯤") % [Say.t("영하") if warm < 0 else Say.t("영상"), Ui.thousands(absi(warm))]])
	if made["period"] != null:
		var days := float(made["period"])
		out.append([Say.t("한 해"), Say.fit(Say.t("%s시간") % ("%.1f" % (days * 24.0))) if days < 1.0 else (Say.fit(Say.t("%s일") % ("%.1f" % days if days < 100.0 else Ui.korean_number(round(days)))) if days < 3000.0
				else Say.fit(Say.t("%s년") % Ui.korean_number(round(days / 365.25))))])
	out.append([Say.t("찾은 해"), Say.t("%d년") % int(made["year"])])
	return out


static func _times(value: float) -> String:
	return Say.fit("%.2f" % value) if value < 1.0 else (Say.fit("%.1f" % value) if value < 10.0 else Ui.korean_number(round(value)))
