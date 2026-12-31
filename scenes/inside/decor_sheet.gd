extends "res://scenes/ui/sheet.gd"
## 집 안을 꾸미는 종이. 아래에 낮게 펴고, 방은 그 위에 그대로 보인다.
## 놓기 단추가 없다. 카드를 누르면 빈자리에 놓이고, 놓인 것은 끌어 옮긴다. 놓을 수 없는 자리에서는 붉어졌다가 제자리로 돌아간다.

const Goods := preload("res://src/content/goods.gd")
const Papers := preload("res://src/content/papers.gd")
const Rooms := preload("res://src/content/rooms.gd")
const Inside := preload("res://src/home/rooms.gd")
const Indoors := preload("res://src/home/indoors.gd")
const Thumbs := preload("res://scenes/inside/thumbs.gd")
const Swatches := preload("res://scenes/inside/swatches.gd")
const Sfx := preload("res://src/ui/sfx.gd")

const MODES: Array = [["goods", "가구 놓기"], ["wall", "벽"], ["floor", "바닥"]]
const WIDE := 1440.0
const TALL := 146.0                  ## 낮을수록 방이 크게 보인다. 휴대폰에서는 종이가 1.4배로 커지므로 더 아낀다
const TABS := 176.0
const REST := 150.0                  ## 오른쪽 끝(닫기, 쪽 넘기기, 센 수)의 폭
const CARD := Vector2(143, 146)
const EACH := 6
const PAPERS_EACH := 16
const TILE := 58.0

var id := 0                          ## 고른 물건
var mode := "goods"

var _main: Node
var _doors: Node
var _view: Control
var _thumbs: Node
var _box: VBoxContainer
var _tell: Label
var _page := 0
var _sheets := 0                     ## 포장지의 쪽
var _drag := false
var _shift := Vector2.ZERO           ## 짚은 점과 물건의 밑 사이(화면)
var _trial: Dictionary = {}          ## 끌고 있는 자리
var _why := ""
var _keys := false                   ## 글쇠나 게임패드로 고르고 있는가
var _carrying := false               ## 글쇠로 옮기는 중
var _sure := false                   ## 도안 버리기를 한 번 눌렀다


func setup_decor(main: Node, doors: Node) -> void:
	_main = main
	_doors = doors
	_view = doors.inside
	setup("", WIDE + 80.0, {"side": "bottom", "shade": false, "head": false})
	_thumbs = Thumbs.new()
	add_child(_thumbs)
	_box = Ui.column(14)
	_box.custom_minimum_size = Vector2(WIDE, TALL)
	body.add_child(_box)
	_view.stand_up()
	_view.still = true
	show_shelf()
	panel.resized.connect(_make_room)
	_make_room.call_deferred()


func _exit_tree() -> void:
	if is_instance_valid(_view):
		_view.still = false
		_view.clear_area = Rect2(0, 0, 1, 1)
		_view.scene.mark(0)


## 종이가 가리지 않는 위쪽에 방이 다 보이게 한다
func _make_room() -> void:
	if not is_inside_tree() or not is_instance_valid(_view):
		return
	var top: float = panel.get_global_rect().position.y / maxf(_view.size.y, 1.0)
	_view.clear_area = Rect2(0, 0.01, 1, clampf(top - 0.02, 0.3, 1.0))


func _room() -> Dictionary:
	return _doors.room()


func _designs() -> Array:
	return _main.session.state()["home"]["designs"]


func _item() -> Dictionary:
	return Inside.item_of(_room(), id)


# ───────────────────────── 고르는 쪽 ─────────────────────────

func show_shelf() -> void:
	id = 0
	_carrying = false
	_sure = false
	_view.scene.mark(0)
	_tell = null
	Ui.clear(_box)
	var line := Ui.row(22)
	_box.add_child(line)
	var tabs := Ui.column(7)
	tabs.custom_minimum_size.x = TABS
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	var names: Array = MODES.map(func(one: Array) -> String: return Say.t(one[1]))
	var size_ := Ui.SMALL
	for name_: String in names:
		size_ = mini(size_, Ui.fitted(name_, "bold", Ui.SMALL, TABS - 44.0))
	for index: int in range(MODES.size()):
		var tab := Ui.choice(names[index], MODES[index][0] == mode, show_mode.bind(MODES[index][0]), size_)
		tab.custom_minimum_size.x = TABS
		tab.set_meta("tab", MODES[index][0])
		tabs.add_child(tab)
	line.add_child(tabs)
	if mode == "goods":
		_fill_goods(line)
	else:
		_fill_skins(line)
	line.add_child(Ui.spring())
	var rest := Ui.column(4)
	rest.custom_minimum_size.x = REST
	var shut := Ui.icon_button("close", Say.t("닫기 (Esc)"), close)
	shut.size_flags_horizontal = Control.SIZE_SHRINK_END
	rest.add_child(shut)
	rest.add_child(Ui.spring())
	if mode == "goods":
		_add_pager(rest, _pages(), Say.t("앞의 물건들"), Say.t("다음 물건들"), func(step: int) -> void: _page = posmod(_page + step, _pages()))
		_add_count(rest, Say.t("놓은 물건 %d / %d") % [_room()["items"].size(), int(_main.session.balance.home().get("items_most", 30))])
	else:
		var owned: int = Papers.owned(_main.session.state()).size()
		var pages := ceili(owned / float(PAPERS_EACH))
		_add_pager(rest, pages, Say.t("앞의 무늬들"), Say.t("다음 무늬들"), func(step: int) -> void: _sheets = posmod(_sheets + step, pages))
		_add_count(rest, Say.t("모은 포장지 %d / %d") % [owned, Papers.size()])
	line.add_child(rest)


func _add_count(rest: VBoxContainer, words: String) -> void:
	var count := Ui.text(words, Ui.fitted(words, "text", Ui.SMALL, REST), Ui.INK_SOFT)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	rest.add_child(count)


func show_mode(next: String) -> void:
	mode = next
	show_shelf()


func _pages() -> int:
	return maxi(ceili(_designs().size() / float(EACH)), 1)


func _add_pager(rest: VBoxContainer, pages: int, before: String, after: String, turn: Callable) -> void:
	if pages < 2:
		return
	var pair := Ui.row(8)
	pair.alignment = BoxContainer.ALIGNMENT_END
	rest.add_child(pair)
	for step: int in [-1, 1]:
		var made_ := Ui.icon_button("back" if step < 0 else "forward", before if step < 0 else after, func() -> void:
			turn.call(step)
			show_shelf()
		)
		made_.set_meta("act", "page%d" % step)
		pair.add_child(made_)


func _fill_goods(line: HBoxContainer) -> void:
	var cards := Ui.row(10)
	line.add_child(cards)
	var fresh := Ui.choice("", false, open_bench.bind({}, {}))
	fresh.custom_minimum_size = CARD
	fresh.set_meta("act", "bench")
	var art := Ui.icon("hammer", 58.0)
	art.position = Vector2((CARD.x - 58.0) * 0.5, 24)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fresh.add_child(art)
	fresh.add_child(_tag(Say.t("새로 만들기")))
	cards.add_child(fresh)
	var known: Array = _designs().duplicate()
	known.reverse()                          # 새로 만든 것이 앞에 온다
	_page = clampi(_page, 0, _pages() - 1)
	for design: Dictionary in known.slice(_page * EACH, (_page + 1) * EACH):
		var card := Ui.choice("", false, put.bind(design["id"]))
		card.custom_minimum_size = CARD
		card.set_meta("design", design["id"])
		var picture := Thumbs.rect(98.0)
		picture.position = Vector2((CARD.x - 98.0) * 0.5, 4)
		card.add_child(picture)
		_thumbs.show_in(picture, design)
		card.add_child(_tag(Goods.name_of(design["kind"])))
		cards.add_child(card)


static func _tag(words: String) -> Label:
	var tag := Ui.name_in(words, CARD.x - 14.0, Ui.SMALL, true, 15)
	tag.position = Vector2(7, CARD.y - 40.0)
	tag.size = Vector2(CARD.x - 14.0, 32)
	tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tag


## 벽지와 바닥: 왼쪽은 색, 오른쪽은 무늬. 누르면 곧바로 발라진다
func _fill_skins(line: HBoxContainer) -> void:
	var now: Array = _room()[mode]
	var paints := _tiles(12)
	for number: int in range(Goods.PAINTS.size()):
		paints.add_child(Swatches.paint(number, number == now[0], paper_room.bind([number, now[1]]), 46.0))
	line.add_child(paints)
	var prints := _tiles(8)
	for number: int in Papers.owned(_main.session.state()).slice(_sheets * PAPERS_EACH, (_sheets + 1) * PAPERS_EACH):
		prints.add_child(Swatches.paper(now[0], number, number == now[1], paper_room.bind([now[0], number]), TILE))
	line.add_child(prints)


static func _tiles(columns: int) -> GridContainer:
	var made_ := GridContainer.new()
	made_.columns = columns
	made_.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	made_.add_theme_constant_override("h_separation", 6)
	made_.add_theme_constant_override("v_separation", 6)
	return made_


func paper_room(skin: Array) -> void:
	if skin == _room()[mode]:
		return
	var done: Dictionary = _main.session.dispatch({"type": "HOME_PAPER", "room": _room()["id"], "side": mode, "skin": skin})
	if not done["ok"]:
		_main.toast(done["message"])
		return
	Sfx.play("paper", 0.6)
	_doors.refresh()
	show_shelf()


# ───────────────────────── 놓고 옮기기 ─────────────────────────

## 카드를 눌렀다. 빈자리를 찾아 놓고 바로 옮길 수 있게 고른다
func put(design_id: int) -> void:
	var design := Inside.design_of(_designs(), design_id)
	var room := _room()
	var item := {"id": -1, "design": design_id, "at": [0, 0], "turn": 0, "on": 0}
	var near: Array = [0, 1]
	if Goods.place_of(design) == "wall":
		near = [0, roundi((2.7 + Goods.room_of(design).z * 0.2) / Goods.STEP)]
	var at := Inside.find_place(room, _designs(), item, near)
	if at.is_empty():
		_main.toast(Say.t("놓을 자리가 없어요. 다른 것을 조금 치워 주세요."))
		Sfx.play("miss")
		return
	var done: Dictionary = _main.session.dispatch({"type": "HOME_SET", "room": room["id"], "design": design_id, "at": at, "turn": 0, "on": 0})
	if not done["ok"]:
		_main.toast(done["message"])
		return
	_doors.refresh()
	Sfx.play("wood", 0.8)
	choose(_room()["items"][-1]["id"])
	_pop()


func _pop() -> void:
	if Ui.Settings.value("calm") or not _view.scene.nodes.has(id):
		return
	var body_: Node3D = _view.scene.nodes[id]
	body_.scale = Vector3.ONE * 0.72
	body_.create_tween().tween_property(body_, "scale", Vector3.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## 놓인 것을 골랐다. 종이에는 그 물건으로 할 수 있는 일만 남는다
func choose(item_id: int) -> void:
	id = item_id
	_sure = false
	_carrying = false
	mode = "goods"
	_view.scene.mark(id)
	Ui.clear(_box)
	var design := Inside.design_of(_designs(), _item()["design"])
	var line := Ui.row(18)
	line.size_flags_vertical = Control.SIZE_EXPAND_FILL
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	var picture := Thumbs.rect(140.0)
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(picture)
	_thumbs.show_in(picture, design)
	var side := Ui.column(12)
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	var names := Ui.row(14)
	names.add_child(Ui.text(Goods.name_of(design["kind"]), Ui.BODY, Ui.INK, true))
	_tell = Ui.para("", 760.0, Ui.SMALL, Ui.INK_SOFT)
	_tell.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	names.add_child(_tell)
	side.add_child(names)
	var acts := Ui.row(10)
	var list: Array = [["shelf", Say.t("다른 물건"), show_shelf]]
	if Goods.place_of(design) != "wall":
		list.append(["turn", Say.t("방향 돌리기"), turn])
	if _keys:
		list.append(["carry", Say.t("옮기기"), carry])
	list.append(["mend", Say.t("고쳐 만들기"), mend])
	list.append(["clear", Say.t("치우기"), clear])
	for one: Array in list:
		var made_ := Ui.button(one[1], one[2])
		made_.set_meta("act", one[0])
		acts.add_child(made_)
	acts.add_child(Ui.spring())
	var away := Ui.link(Say.t("이 도안 버리기"), throw_away, Ui.SMALL)
	away.set_meta("act", "throw")
	away.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	acts.add_child(away)
	side.add_child(acts)
	line.add_child(side)
	var shut := Ui.icon_button("close", Say.t("닫기 (Esc)"), close)
	shut.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	line.add_child(shut)
	_box.add_child(line)
	_say_how()


func _say_how(words: String = "") -> void:
	if not is_instance_valid(_tell):
		return
	if words.is_empty():
		words = Say.t("방향 글쇠로 옮기고 확인을 누르면 놓여요.") if _carrying else Say.t("끌어서 옮겨요.")
	_tell.text = Ui.keep(words)


func turn() -> void:
	var item := _item()
	var design := Inside.design_of(_designs(), item["design"])
	for step: int in range(1, Goods.TURNS):              # 그 방향으로 놓을 수 없으면 다음 방향으로
		var next: Dictionary = item.duplicate(true)
		next["turn"] = (int(item["turn"]) + step) % Goods.TURNS
		if Inside.why_not(_room(), _designs(), next).is_empty():
			_save(next)
			Sfx.play("tick", 0.7)
			return
		if design["kind"] == "rug" and step >= 4:
			break
	_say_how(Say.t("여기서는 돌릴 자리가 없어요."))
	Sfx.play("miss", 0.6)


func clear() -> void:
	var done: Dictionary = _main.session.dispatch({"type": "HOME_CLEAR", "room": _room()["id"], "id": id})
	if done["ok"]:
		Sfx.play("whoosh", 0.5)
	_doors.refresh()
	show_shelf()


## 도안을 버리면 놓인 것도 모두 사라지므로 한 번 더 묻는다
func throw_away() -> void:
	if not _sure:
		_sure = true
		for one: Node in _box.find_children("*", "LinkButton", true, false):
			(one as LinkButton).text = Say.tight(Say.t("한 번 더 누르면 버려요"))
		_say_how(Say.t("같은 도안으로 놓은 것이 모두 사라지고, 든 재료는 돌아와요."))
		return
	_main.session.dispatch({"type": "HOME_UNMAKE", "id": _item()["design"]})
	Sfx.play("whoosh", 0.6)
	_doors.refresh()
	show_shelf()


func mend() -> void:
	open_bench(Inside.design_of(_designs(), _item()["design"]), {"room": _room()["id"], "item": id})


func open_bench(start: Dictionary, target: Dictionary) -> void:
	_doors.open_bench(start, target)


func _save(item: Dictionary) -> bool:
	var done: Dictionary = _main.session.dispatch({"type": "HOME_SHIFT", "room": _room()["id"], "id": item["id"], "at": item["at"], "turn": item["turn"], "on": item["on"]})
	_doors.refresh()
	_view.scene.mark(id)
	return done["ok"]


# ── 끌기 ──

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_grab(event.position)
		get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	if event is InputEventMouse and _drag:
		if event is InputEventMouseMotion:
			drag_to(event.position)
			get_viewport().set_input_as_handled()
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			let_go_item()
			get_viewport().set_input_as_handled()
	elif event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		_on_keys(event)


func _grab(at: Vector2) -> void:
	var line: Array = _view.ray(at)
	var hit: int = _view.scene.pick(line[0], line[1])
	if hit == 0:
		if id != 0:
			show_shelf()
		return
	if hit != id:
		choose(hit)
		Sfx.play("tick", 0.5)
	_drag = true
	_shift = _view.spot_on_screen(_view.scene.nodes[id].position) - at
	_trial = {}


## 끄는 동안. 화면 점이 가리키는 바닥, 벽, 천장의 칸에 맞춰 보인다
func drag_to(at: Vector2) -> void:
	var item: Dictionary = (_trial if not _trial.is_empty() else _item()).duplicate(true)
	var spot: Array = _view.cell_at(at + _shift, Inside.design_of(_designs(), item["design"]), id)
	if spot.is_empty() or (item["at"] == spot[1] and item["on"] == spot[0]):
		return
	item["on"] = spot[0]
	item["at"] = spot[1]
	_try(item)


func _try(item: Dictionary) -> void:
	_trial = item
	_why = Inside.why_not(_room(), _designs(), item)
	_view.scene.shift(item)
	_view.scene.mark(id, _why.is_empty())
	_say_how(_why)


func let_go_item() -> void:
	_drag = false
	if _trial.is_empty():
		return
	var item := _trial
	_trial = {}
	if not _why.is_empty() and item["on"] == 0:           # 조금 어긋났으면 가까운 자리에 놓는다
		var near := Inside.find_place(_room(), _designs(), item, item["at"], 3)
		if not near.is_empty():
			item["at"] = near
			_why = ""
	if _why.is_empty() and _save(item):
		Sfx.play("wood", 0.7)
		_say_how()
		return
	_put_back()
	_say_how()
	Sfx.play("miss", 0.6)


## 옮기던 것을 제자리로 돌려놓는다
func _put_back() -> void:
	_trial = {}
	_why = ""
	_doors.refresh()
	_view.scene.mark(id)


# ── 글쇠와 게임패드 ──

func _on_keys(event: InputEvent) -> void:
	if not event.is_pressed() and event is not InputEventJoypadMotion:
		return
	var way := Vector2i.ZERO
	for one: Array in [["ui_left", Vector2i.LEFT], ["ui_right", Vector2i.RIGHT], ["ui_up", Vector2i.UP], ["ui_down", Vector2i.DOWN]]:
		if Ui.nudged(event, one[0]):
			way = one[1]
	if way != Vector2i.ZERO and not _keys:
		_keys = true
		if id != 0:
			choose(id)
			_focus_first()
		return
	if not _carrying:
		var step := int(event.is_action_pressed("u360_turn_right")) - int(event.is_action_pressed("u360_turn_left"))
		var items: Array = _room()["items"].map(func(item: Dictionary) -> int: return item["id"])
		if step != 0 and not items.is_empty():            # 어깨 단추로 놓인 것들을 차례로 고른다
			_keys = true
			choose(items[posmod(items.find(id) + step, items.size())] if id != 0 else items[0])
			_focus_first()
			get_viewport().set_input_as_handled()
		return
	get_viewport().set_input_as_handled()
	if way != Vector2i.ZERO:
		var item: Dictionary = (_trial if not _trial.is_empty() else _item()).duplicate(true)
		var up := -1 if Goods.place_of(Inside.design_of(_designs(), item["design"])) == "wall" else 1
		item["at"] = [clampi(item["at"][0] + way.x, -100, 100), clampi(item["at"][1] + way.y * up, -100, 100)]
		_try(item)
	elif event.is_action_pressed("u360_use"):
		var item: Dictionary = (_trial if not _trial.is_empty() else _item()).duplicate(true)
		item["turn"] = (int(item["turn"]) + 1) % Goods.TURNS
		_try(item)
	elif event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
		_carrying = false
		if event.is_action_pressed("ui_cancel"):
			_put_back()
		else:
			let_go_item()
		_say_how()


func carry() -> void:
	_carrying = true
	_trial = {}
	_why = ""
	_say_how()


func _focus_first() -> void:
	for one: Node in _box.find_children("*", "Button", true, false):
		if one.get_meta("act", "") in ["carry", "bench"]:
			(one as Button).grab_focus()
			return
