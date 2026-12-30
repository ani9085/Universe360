extends "res://scenes/ui/sheet.gd"
## 별문 노선도. 왼쪽은 내 행성의 별문, 오른쪽은 짝문이 선 마을들이고, 그 사이를 마을 우표의 잉크로 그은 노선이 잇는다.
## 마을을 누르면 그리로 건너가고, 빈 자리를 누르면 짝문을 부칠 마을을 고른다.

signal wants_go(place: String)
signal wants_move

const Icons := preload("res://src/ui/icons.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Settings := preload("res://src/ui/settings.gd")
const Gates := preload("res://src/home/gates.gd")
const Ground := preload("res://src/content/home_ground.gd")
const Own := preload("res://src/content/own_world.gd")
const Treasures := preload("res://src/content/treasures.gd")
const Stamp := preload("res://scenes/ui/stamp.gd")

const WIDE := 940.0
const ROW := Vector2(500, 80)
const ROW_GAP := 10.0
const ART := 250.0
const PICK := 100.0
const CARD := Vector2(124, 180)
const ACROSS := 7

var _main: Node
var _page: VBoxContainer
var _map: Control
var _drawn: Dictionary = {}          ## 노선마다 그어진 만큼 {마을: 0~1}
var _taking := false                 ## 거둘 짝문을 고르는 중
var _leaf := 0
var _picked := ""
var _picks := {}                      ## 마을 우표 {마을: [단추, 이름]}
var _send: Button


func setup_gates(main: Node) -> void:
	_main = main
	setup(Say.t("별문 노선도"), WIDE + 80.0, {"subtitle": ""})
	_page = Ui.column(18)
	body.add_child(_page)
	for place: String in _links():
		_drawn[place] = 1.0
	show_map()


func _links() -> Array:
	return Gates.links(_main.session.state())


func _title(words: String, under: String) -> void:
	heading.text = Say.tight(words)
	subheading.text = Say.tight(under)
	subheading.visible = not under.is_empty()


func _name(place: String) -> String:
	return _main.session.catalog.short_name(place)


func _ink(place: String) -> Color:
	return Color(str(Treasures.of(_main.session, place)["inks"][0]))


# ── 노선도 ──

func show_map(taking: bool = false) -> void:
	Ui.clear(_page)
	let_go()
	_taking = taking
	_send = null
	var links := _links()
	var most: int = _main.session.home.gates_most()
	if taking:
		_title(Say.t("어느 짝문을 거둘까요?"), Say.t("부칠 때 쓴 재료는 모두 돌려받아요."))
	else:
		_title(Say.t("별문 노선도"), Say.t("짝문을 부친 마을과 곧장 이어져요. 연료는 들지 않아요."))
	_map = Control.new()
	_map.custom_minimum_size = Vector2(WIDE, most * ROW.y + (most - 1) * ROW_GAP)
	_map.draw.connect(_draw_map)
	_page.add_child(_map)
	var art := _picture("home_stargate", ART)
	art.position = Vector2(0.0, _map.custom_minimum_size.y * 0.5 - ART * 0.62)
	art.size = Vector2.ONE * ART
	_map.add_child(art)
	var label := Ui.para(_name(Own.PLANET), ART, Ui.HEAD, Ui.INK)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.position = art.position + Vector2(0.0, ART)
	_map.add_child(label)
	var first: Control = null
	for index: int in range(most):
		var row: Button = null
		if index < links.size():
			row = _stop(links[index])
		elif index == links.size() and not taking:
			row = _empty_stop(links.is_empty())
		if row == null:
			continue
		row.position = Vector2(WIDE - ROW.x, index * (ROW.y + ROW_GAP))
		_map.add_child(row)
		if first == null:
			first = row
	_page.add_child(Ui.para(Say.t("멀리 떨어진 두 곳을 잇는 지름길을 웜홀이라고 해요. 이론에는 있지만 아직 아무도 본 적이 없어요."), WIDE, Ui.SMALL, Ui.INK_SOFT))
	var foot := Ui.row(14)
	if taking:
		foot.add_child(Ui.spring())
		foot.add_child(Ui.button(Say.t("돌아가기"), show_map))
	else:
		foot.add_child(Ui.button(Say.t("별문 옮기기"), func() -> void: wants_move.emit()))
		if not links.is_empty():
			var part := Ui.button(Say.t("짝문 거두기"), show_map.bind(true))
			part.set_meta("act", "part")
			foot.add_child(part)
		var cards := Ui.button(Say.t("친구의 엽서"), func() -> void: _main.open_cards())
		cards.set_meta("act", "cards")
		foot.add_child(cards)
	_page.add_child(foot)
	if first != null:
		Ui.focus(first)


## 짝문이 선 마을 한 곳. 우표와 이름, 오른쪽 끝에 화살표(거두는 중이면 가위표)
func _stop(place: String) -> Button:
	var row := Ui.button("", func() -> void:
		if _taking:
			part(place)
		else:
			wants_go.emit(place)
	)
	row.size = ROW
	row.custom_minimum_size = ROW
	row.set_meta("place", place)
	var stamp: Control = Stamp.new().setup({"stamp": Treasures.of(_main.session, place), "label": _name(place)}, 56.0, {})
	stamp.position = Vector2(16, (ROW.y - stamp.size.y) * 0.5)
	row.add_child(stamp)
	var name_ := Say.t("%s 가기") % Say.named(_name(place)) if not _taking else _name(place)
	var words := Ui.text(name_, Ui.fitted(name_, "bold", Ui.HEAD, ROW.x - 156.0), Ui.INK, true)
	words.position = Vector2(90, 0)
	words.size = Vector2(ROW.x - 150.0, ROW.y)
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(words)
	var mark := Ui.icon("close" if _taking else "forward", 30.0, Ui.INK_SOFT if _taking else _ink(place))
	mark.position = Vector2(ROW.x - 52.0, (ROW.y - 30.0) * 0.5)
	row.add_child(mark)
	return row


## 다음 짝문의 빈 자리. 드는 재료를 함께 적는다
func _empty_stop(first: bool) -> Button:
	var row: Button = Ui.action("", show_picks) if first else Ui.button("", show_picks)
	row.size = ROW
	row.custom_minimum_size = ROW
	row.set_meta("act", "join")
	var ink := Ui.PAPER if first else Ui.INK
	var line := Ui.row(12)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Ui.full(line)
	line.offset_left = 24.0
	line.offset_right = -24.0
	row.add_child(line)
	var name_ := Say.t("짝문 부치기")
	var words := Ui.text(name_, Ui.fitted(name_, "bold", Ui.HEAD, ROW.x - 220.0), ink, true)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(words)
	line.add_child(cost_row(_main.session.home.pair_cost(), {}, ink))
	return row


## 재료 그림과 수. stock 을 주면 "가진 수 / 드는 수"로, 모자란 것은 흐리게 적는다
static func cost_row(cost: Dictionary, stock: Dictionary = {}, ink: Color = Ui.INK) -> HBoxContainer:
	var line := Ui.row(8)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for stuff: String in cost:
		var have := int(stock.get(stuff, 0))
		var art := _picture("stuff_" + stuff, 40.0)
		art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(art)
		var words := str(int(cost[stuff])) if stock.is_empty() else "%d / %d" % [mini(have, 99), int(cost[stuff])]
		var tag := Ui.text(words, Ui.BODY, ink if stock.is_empty() or have >= int(cost[stuff]) else Ui.INK_SOFT, true)
		tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tag.set_meta("stuff", stuff)
		line.add_child(tag)
	return line


static func _picture(name_: String, side: float) -> TextureRect:
	var art := TextureRect.new()
	art.texture = Icons.thing(name_)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.custom_minimum_size = Vector2(side, side)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return art


## 노선 한 줄이 지나는 점들. 별문에서 나와 부드럽게 갈라져 정거장으로 들어간다
func _way(index: int) -> PackedVector2Array:
	var from := Vector2(ART - 18.0, _map.size.y * 0.5 - ART * 0.10)
	var to := Vector2(WIDE - ROW.x - 14.0, index * (ROW.y + ROW_GAP) + ROW.y * 0.5)
	var out := PackedVector2Array()
	for step: int in range(33):
		var part := step / 32.0
		out.append(from.bezier_interpolate(from + Vector2(90.0, 0.0), to - Vector2(110.0, 0.0), to, part))
	return out


func _draw_map() -> void:
	var links := _links()
	for index: int in range(_main.session.home.gates_most()):
		var way := _way(index)
		if index >= links.size():
			for step: int in range(0, way.size() - 1, 2):
				_map.draw_line(way[step], way[step + 1], Ui.PAPER_EDGE, 3.0, true)
			_map.draw_arc(way[-1], 7.0, 0.0, TAU, 20, Ui.PAPER_EDGE, 3.0, true)
			continue
		var part: float = _drawn.get(links[index], 1.0)
		var ink := _ink(links[index])
		var upto := maxi(int(part * 32.0), 1) + 1
		_map.draw_polyline(way.slice(0, upto), ink, 9.0, true)
		_map.draw_polyline(way.slice(0, upto), Ui.PAPER, 2.0, true)
		if part >= 1.0:
			_map.draw_circle(way[-1], 11.0, ink, true, -1.0, true)
			_map.draw_circle(way[-1], 5.0, Ui.PAPER, true, -1.0, true)


# ── 짝문을 부칠 마을 고르기 ──

## 아는 사이가 된 마을들. 마을 순서는 별 목록을 따른다
func _open_places() -> Array:
	var state: Dictionary = _main.session.state()
	var all: Array = state["bonds"].keys().filter(func(place: String) -> bool: return _main.session.home.can_join(state, place))
	var order: Array = _main.session.worlds.world_ids()
	all.sort_custom(func(a: String, b: String) -> bool:
		var one := order.find(a)
		var two := order.find(b)
		return (one if one >= 0 else 9999) < (two if two >= 0 else 9999) if one != two else a < b)
	return all


func show_picks() -> void:
	Ui.clear(_page)
	let_go()
	_picks = {}
	_send = null
	var places := _open_places()
	_title(Say.t("어느 마을에 부칠까요?"), Say.t("아는 사이가 된 이웃이 착륙장 곁에 짝문을 세워 줘요."))
	var each := ACROSS * (2 if Touch.grow > 1.1 else 3)          # 휴대폰에서는 두 줄이어야 부치기 단추까지 한눈에 든다
	var leaves := maxi(ceili(places.size() / float(each)), 1)
	_leaf = clampi(_leaf, 0, leaves - 1)
	if _picked not in places:
		_picked = ""
	if places.is_empty():
		_page.add_child(Ui.para(Say.t("아직 아는 사이가 된 마을이 없어요. 이웃과 놀고 편지를 전하면 친해져요."), WIDE, Ui.BODY, Ui.INK_SOFT))
	var grid := GridContainer.new()
	grid.columns = ACROSS
	grid.add_theme_constant_override("h_separation", int((WIDE - CARD.x * ACROSS) / (ACROSS - 1)))
	grid.add_theme_constant_override("v_separation", 10)
	for place: String in places.slice(_leaf * each, (_leaf + 1) * each):
		grid.add_child(_pick_card(place))
	_page.add_child(grid)
	var foot := Ui.row(14)
	if leaves > 1:
		foot.add_child(Ui.icon_button("back", Say.t("앞 장"), _turn.bind(-1)))
		var at := Ui.text("%d / %d" % [_leaf + 1, leaves], Ui.BODY, Ui.INK_SOFT)
		at.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		foot.add_child(at)
		foot.add_child(Ui.icon_button("forward", Say.t("다음 장"), _turn.bind(1)))
	var stock: Dictionary = _main.session.state()["home"]["stock"]
	var cost: Dictionary = _main.session.home.pair_cost()
	var need := cost_row(cost, stock.merged({"": 0}))
	foot.add_child(need)
	var short := not Gates.affords(stock, cost)
	var told := Ui.para(Say.t("재료가 모자라요. 땅을 더 파 보세요.") if short else "", 0.0, Ui.SMALL, Ui.INK_SOFT)
	told.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	told.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(told)
	foot.add_child(Ui.button(Say.t("돌아가기"), show_map))
	_send = Ui.action(Say.t("부치기"), func() -> void: join(_picked))
	_send.set_meta("act", "send")
	_send.disabled = short or _picked.is_empty()
	foot.add_child(_send)
	_page.add_child(foot)
	if grid.get_child_count() > 0:
		Ui.focus(grid.get_child(0))


func _turn(by: int) -> void:
	_leaf += by
	show_picks()


func _pick_card(place: String) -> Button:
	var card := Ui.choice("", place == _picked, pick.bind(place))
	card.custom_minimum_size = CARD
	card.set_meta("place", place)
	var name_ := _name(place)
	var stamp: Control = Stamp.new().setup({"stamp": Treasures.of(_main.session, place), "label": name_}, PICK, {})
	stamp.position = Vector2((CARD.x - PICK) * 0.5, 8)
	card.add_child(stamp)
	# 이름은 두 줄까지. 가장 긴 낱말이 칸에 들어오는 크기로 적는다
	var size_ := Ui.SMALL
	if " " in name_ and name_.get_slice(" ", name_.get_slice_count(" ") - 1).length() == 1:          # "프록시마 b" 의 b 가 홀로 떨어지지 않게
		name_ = name_.substr(0, name_.length() - 2) + "\u00a0" + name_[-1]
	for word: String in name_.split(" "):
		size_ = mini(size_, Ui.fitted(word, "text", Ui.SMALL, CARD.x - 12.0))
	var words := Ui.para(name_, CARD.x - 8.0, size_, Ui.PAPER if place == _picked else Ui.INK)
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	words.position = Vector2(4, PICK * 1.16 + 10.0)
	words.size = Vector2(CARD.x - 8.0, CARD.y - PICK * 1.16 - 14.0)
	card.add_child(words)
	_picks[place] = [card, words]
	return card


func pick(place: String) -> void:
	_picked = place
	for one: String in _picks:
		Ui.mark_chosen(_picks[one][0], one == place)
		(_picks[one][1] as Label).add_theme_color_override("font_color", Ui.PAPER if one == place else Ui.INK)
	_send.disabled = not Gates.affords(_main.session.state()["home"]["stock"], _main.session.home.pair_cost())


## 짝문을 부친다. 노선이 별문에서 그 마을까지 그어진다
func join(place: String) -> void:
	var done: Dictionary = _main.session.dispatch({"type": "HOME_JOIN", "place": place})
	if not done["ok"]:
		_main.toast(done["message"], "error")
		Sfx.play("error")
		return
	Sfx.play("unfurl")
	_picked = ""
	_drawn[place] = 1.0 if Settings.value("calm") else 0.0
	show_map()
	if _drawn[place] < 1.0:
		var tween := _map.create_tween()
		tween.tween_method(func(part: float) -> void:
			_drawn[place] = part
			_map.queue_redraw()
		, 0.0, 1.0, 0.7).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
		tween.tween_callback(func() -> void: Sfx.play("stamp"))
	else:
		Sfx.play("stamp")


func part(place: String) -> void:
	if _main.session.dispatch({"type": "HOME_PART", "place": place})["ok"]:
		Sfx.play("close")
		show_map(not _links().is_empty())


