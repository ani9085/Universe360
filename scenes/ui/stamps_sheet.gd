extends "res://scenes/ui/sheet.gd"
## 탐험 수첩. 가 본 곳마다 한 쪽씩 있고, 해낸 일의 칸에 도장을 직접 눌러 찍는다. 아직 못 한 칸은 어떻게 하면 찍을 수 있는지 알려 준다.

const Icons := preload("res://src/ui/icons.gd")
const Gauge := preload("res://scenes/ui/gauge.gd")
const Treasures := preload("res://src/content/treasures.gd")
const Stamp := preload("res://scenes/ui/stamp.gd")

const CELL := Vector2(178, 166)
const ACROSS := 4
const SIDE := 420.0
## [칸의 이름, 그림, 어떻게 하면 찍을 수 있는지]
const KINDS := {
	"arrive": ["도착", "land", "이곳에 내리면 찍을 수 있어요."],
	"card": ["행성 카드", "planet", "행성 카드를 읽으면 찍을 수 있어요."],
	"greet": ["인사", "talk", "이곳 이웃 모두와 인사하면 찍을 수 있어요."],
	"play": ["놀이", "game", "이웃과 놀아서 별을 하나라도 따면 찍을 수 있어요."],
	"wish": ["부탁", "bond_full", "이웃의 부탁을 들어주면 찍을 수 있어요."],
	"found": ["숨은 물건", "search", "숨은 물건을 모두 찾으면 찍을 수 있어요."],
	"sky": ["별 보기", "constellation", "친해진 이웃과 나란히 앉아 별을 보면 찍을 수 있어요."],
	"dance": ["춤", "note", "이웃 곁에서 춤추면(G) 이곳의 춤을 배우고 찍을 수 있어요."],
	"treasure": ["보물", "gift", "보물 지도를 받아 보물을 파내면 찍을 수 있어요."],
	"wheel": ["돌림판", "wheel", "착륙장 옆의 행성 돌림판을 돌리면 찍을 수 있어요."],
	"sling": ["새총", "launch", "이곳에서 편지 새총을 쏘면 찍을 수 있어요."],
}

var _main: Node
var _pages: Array = []
var _page := 0
var _name: Label
var _title: Label
var _count: Label
var _grid: GridContainer
var _cells: Dictionary = {}
var _rank: VBoxContainer
var _detail: VBoxContainer
var _acts: VBoxContainer
var _picked := ""
var _landing: Dictionary = {}      ## 도장이 내려오는 칸 {종류: 높이 1 → 0}


## stamp: 도장을 찍겠다고 누르고 온 칸. 수첩이 펼쳐지면 그 칸에 바로 찍는다
func setup_stamps(main: Node, place: String = "", stamp: String = "") -> void:
	_main = main
	var session: RefCounted = main.session
	var state: Dictionary = session.state()
	_pages = state["discovered"].filter(func(id: String) -> bool: return session.worlds.has_world(id) or session.worlds.is_relay(id))
	setup(Say.t("탐험 수첩"), CELL.x * ACROSS + 14.0 * (ACROSS - 1) + 52.0 + SIDE + 80.0, {"cover": "note", "subtitle": Say.t("가 본 곳마다 한 쪽씩 있어요. 해낸 일의 칸을 눌러 도장을 찍어요.")})
	var line := Ui.row(52)
	body.add_child(line)
	var left := Ui.column(14)
	left.custom_minimum_size.x = CELL.x * ACROSS + 14.0 * (ACROSS - 1)
	line.add_child(left)
	var head := Ui.row(14)
	left.add_child(head)
	var back := Ui.icon_button("back", Say.t("앞쪽"), func() -> void: _open(_page - 1))
	var next := Ui.icon_button("forward", Say.t("다음 쪽"), func() -> void: _open(_page + 1))
	var names := Ui.column(0)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name = Ui.title("", 34)
	names.add_child(_name)
	_title = Ui.text("", Ui.SMALL, Ui.INK_SOFT)
	names.add_child(_title)
	head.add_child(names)
	_count = Ui.text("", Ui.SMALL, Ui.INK_SOFT)
	head.add_child(_count)
	head.add_child(back)
	head.add_child(next)
	for arrow: Button in [back, next]:
		arrow.visible = _pages.size() > 1
		arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_grid = GridContainer.new()
	_grid.columns = ACROSS
	_grid.add_theme_constant_override("h_separation", 14)
	_grid.add_theme_constant_override("v_separation", 14)
	_grid.custom_minimum_size.y = CELL.y * 3 + 28.0
	left.add_child(_grid)
	var side := Ui.column(14)
	side.custom_minimum_size.x = SIDE
	line.add_child(side)
	_rank = Ui.column(6)
	side.add_child(_rank)
	side.add_child(Ui.gap(14))
	_detail = Ui.column(8)
	side.add_child(_detail)
	side.add_child(Ui.spring())
	_acts = Ui.column(10)
	side.add_child(_acts)
	if place.is_empty():
		place = state["ship"]["body_id"]
		if session.bond.waiting(state, place).is_empty() if place in _pages else true:
			for id: String in _pages:
				if not session.bond.waiting(state, id).is_empty():
					place = id
					break
	_open(maxi(_pages.find(place), 0))
	if not stamp.is_empty() and place in _pages and stamp in session.bond.waiting(state, place):
		_show(stamp)
		ready.connect(func() -> void:
			Ui.focus(_cells[stamp])
			await get_tree().create_timer(0.1 if Ui.Settings.value("calm") else 0.55).timeout
			if is_inside_tree() and _pages[_page] == place and stamp in _main.session.bond.waiting(_main.session.state(), place):
				press(stamp)
		, CONNECT_ONE_SHOT)


func _open(page: int) -> void:
	if _pages.is_empty():
		_detail.add_child(Ui.para(Say.t("아직 가 본 곳이 없어요."), SIDE))
		return
	_page = posmod(page, _pages.size())
	_landing = {}
	var id: String = _pages[_page]
	var session: RefCounted = _main.session
	var real: String = session.catalog.short_name(id)
	_name.text = Say.tight(real)
	_title.text = session.worlds.title(id) if session.worlds.title(id) != real else ""
	_count.text = Say.t("%d쪽 가운데 %d쪽") % [_pages.size(), _page + 1]
	_cells = {}
	Ui.clear(_grid)
	var kinds: Array = session.bond.kinds(id)
	for kind: String in kinds:
		_cells[kind] = _cell(id, kind)
		_grid.add_child(_cells[kind])
	var ready: Array = session.bond.waiting(session.state(), id)
	_show(ready[0] if not ready.is_empty() else kinds[0])
	_refresh_side()
	Ui.focus(_cells[_picked])


## 도장 칸 하나. 찍을 수 있으면 파란 테두리, 아직이면 점선 자리만 보인다.
func _cell(id: String, kind: String) -> Button:
	var cell := Button.new()
	cell.custom_minimum_size = CELL
	cell.tooltip_text = Say.t(KINDS[kind][0])
	cell.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state: String in ["normal", "hover", "pressed"]:
		cell.add_theme_stylebox_override(state, Ui.box(Ui.CLEAR if state == "normal" else Ui.PAPER_SHADE))
	cell.add_theme_stylebox_override("focus", Ui.outline(Ui.AIRBLUE, 0, 0, 3))
	cell.draw.connect(func() -> void: _draw_cell(cell, id, kind))
	cell.pressed.connect(func() -> void:
		_show(kind)
		if kind in _main.session.bond.waiting(_main.session.state(), id):
			press(kind)
	)
	cell.focus_entered.connect(func() -> void: _show(kind))
	cell.mouse_entered.connect(func() -> void: _show(kind))
	return cell


## 도장을 쾅 찍는다. 도장이 종이에 닿는 순간에 명령을 보내 소리와 맞춘다.
func press(kind: String) -> void:
	if _landing.has(kind):
		return
	var id: String = _pages[_page]
	_landing[kind] = 1.0
	var done := func() -> void:
		_landing.erase(kind)
		_main.session.dispatch({"type": "STAMP", "place_id": id, "kind": kind})
		if _cells.has(kind) and _pages[_page] == id:
			(_cells[kind] as Button).queue_redraw()
		_refresh_side()
	if Ui.Settings.value("calm") or not is_inside_tree():
		done.call()
		return
	var tween := create_tween()
	tween.tween_method(func(high: float) -> void:
		if _landing.has(kind):
			_landing[kind] = high
			if _cells.has(kind):
				(_cells[kind] as Button).queue_redraw()
	, 1.0, 0.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(done)


## 이 쪽에서 찍을 수 있는 도장을 차례로 모두 찍는다.
func press_all() -> void:
	var tween := create_tween()
	for kind: String in _main.session.bond.waiting(_main.session.state(), _pages[_page]):
		tween.tween_callback(press.bind(kind))
		tween.tween_interval(0.26)


func _show(kind: String) -> void:
	_picked = kind
	var session: RefCounted = _main.session
	var id: String = _pages[_page]
	Ui.clear(_detail)
	_detail.add_child(Ui.text(Say.t(KINDS[kind][0]), Ui.HEAD, Ui.INK, true))
	if not session.bond.done(session.state(), id, kind):
		_detail.add_child(Ui.para(Say.t(KINDS[kind][2]), SIDE))
		if kind == "treasure":
			_detail.add_child(Ui.para(Say.t("보물 지도는 %s에게 있어요.") % session.worlds.neighbour(id, session.bond.map_keeper(id), session.captain_id())["name"], SIDE))
		if kind == "card":
			_detail.add_child(_link(Say.t("행성 카드 보기"), func() -> void: _main.open_card(id)))
		return
	match kind:
		"treasure":
			_detail.add_child(Ui.para(Treasures.of(session, id)["name"], SIDE))
			_detail.add_child(_link(Say.t("찾은 보물 다시 보기"), func() -> void: _main.open_treasure(id)))
		"card":
			_detail.add_child(Ui.para(Say.t("행성 카드를 읽었어요."), SIDE))
			_detail.add_child(_link(Say.t("행성 카드 보기"), func() -> void: _main.open_card(id)))
		_:
			_detail.add_child(Ui.para(Say.t("해냈어요. 칸을 눌러 도장을 찍어요.") if kind not in session.bond.stamped(session.state(), id) else Say.t("도장을 찍었어요."), SIDE))


func _link(words: String, callback: Callable) -> LinkButton:
	var made := Ui.link(words, callback, Ui.BODY)
	made.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return made


func _refresh_side() -> void:
	var session: RefCounted = _main.session
	var state: Dictionary = session.state()
	var id: String = _pages[_page]
	var rank: Dictionary = session.bond.rank(state)
	var count: int = session.bond.stamp_count(state)
	Ui.clear(_rank)
	_rank.add_child(Ui.text(Say.t("찍은 도장 %d개") % count, Ui.BODY, Ui.INK_SOFT))
	_rank.add_child(Ui.title(rank["name"], 38))
	var bar := Gauge.new()
	bar.setup(Ui.STAR, 10)
	_rank.add_child(bar)
	var next: int = rank["next"]
	bar.show_value(float(count) / next if next > 0 else 1.0)
	_rank.add_child(Ui.text(Say.t("다음 이름까지 도장 %d개") % (next - count) if next > 0 else Say.t("가장 높은 이름이에요."), Ui.SMALL, Ui.INK_SOFT))
	Ui.clear(_acts)
	var ready: Array = session.bond.waiting(state, id).filter(func(kind: String) -> bool: return not _landing.has(kind))
	if ready.size() > 1:
		var all := Ui.action(Say.t("이 쪽의 도장 모두 찍기"), press_all)
		all.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		_acts.add_child(all)
	elif session.bond.stamped(state, id).size() == session.bond.kinds(id).size():
		_acts.add_child(_seal())
	if _picked in session.bond.stamped(state, id):
		_show(_picked)


## 한 쪽을 다 채우면 붙는 금빛 봉인
func _seal() -> Control:
	var line := Ui.row(18)
	var seal := Control.new()
	seal.custom_minimum_size = Vector2(96, 96)
	seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	seal.draw.connect(func() -> void:
		var petals := PackedVector2Array()
		for index: int in range(48):
			petals.append(Vector2(48, 48) + Vector2.from_angle(TAU * index / 48.0) * (46.0 if index % 2 == 0 else 40.0))
		seal.draw_colored_polygon(petals, Ui.STAR)
		seal.draw_arc(Vector2(48, 48), 33.0, 0, TAU, 60, Ui.INK, 2.0, true)
		seal.draw_colored_polygon(Stamp.star_points(Vector2(48, 48), 22.0), Ui.INK)
	)
	line.add_child(seal)
	var words := Ui.para(Say.t("이 쪽을 모두 채웠어요!"), SIDE - 114.0, Ui.HEAD)
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(words)
	return line


# ── 그림 ──

## 도장 잉크는 그곳 보물 그림의 짙은 잉크와 같다.
func _place_ink(id: String) -> Color:
	return Ui.AIRBLUE if _main.session.worlds.is_relay(id) else Color(str(Treasures.of(_main.session, id)["inks"][0]))


func _draw_cell(cell: Button, id: String, kind: String) -> void:
	var state: Dictionary = _main.session.state()
	var frame := Rect2(Vector2(3, 3), CELL - Vector2(6, 6))
	var middle := CELL * 0.5
	if kind in _main.session.bond.stamped(state, id):
		cell.draw_rect(frame, Ui.STAMP_PAPER)
		_postmark(cell, middle, id, kind, 1.0, 1.0)
		return
	var ready: bool = kind in _main.session.bond.waiting(state, id)
	if ready:
		cell.draw_rect(frame, Ui.STAMP_PAPER)
		cell.draw_rect(frame, Ui.AIRBLUE, false, 3.0)
	else:
		for side: Array in [[frame.position, Vector2(frame.end.x, frame.position.y)], [Vector2(frame.end.x, frame.position.y), frame.end],
				[frame.end, Vector2(frame.position.x, frame.end.y)], [Vector2(frame.position.x, frame.end.y), frame.position]]:
			cell.draw_dashed_line(side[0], side[1], Ui.PAPER_EDGE, 2.0, 7.0)
	var soft: Color = Ui.AIRBLUE if ready else Ui.INK_SOFT
	cell.draw_texture_rect(Icons.texture(KINDS[kind][1], 44, soft), Rect2(middle - Vector2(22, 44), Vector2(44, 44)), false)
	_word(cell, Say.t(KINDS[kind][0]), middle + Vector2(0, 28), Ui.BODY, soft)
	if ready:
		_word(cell, Say.t("눌러서 찍기"), middle + Vector2(0, 58), Ui.SMALL, soft)
	elif kind in ["greet", "found"]:
		var part: Vector2i = _main.session.bond.stamp_part(state, id, kind)
		_word(cell, "%d / %d" % [part.x, part.y], middle + Vector2(0, 58), Ui.SMALL, soft)
	if _landing.has(kind):
		_postmark(cell, middle, id, kind, 1.0 + float(_landing[kind]) * 0.9, 1.0 - float(_landing[kind]) * 0.8)


func _word(cell: Control, words: String, at: Vector2, high: int, ink: Color, room: float = 184.0) -> void:
	var font: Font = Ui.font("bold")
	var said := Say.tight(words)
	var fit := mini(high, Ui.fitted(said, "bold", high, room))
	var wide := font.get_string_size(said, HORIZONTAL_ALIGNMENT_LEFT, -1, fit).x
	cell.draw_string(font, at - Vector2(wide * 0.5, 0), said, HORIZONTAL_ALIGNMENT_LEFT, -1, fit, ink)


## 둥근 소인: 두 겹 고리, 그림, 이름, 그리고 옆으로 번지는 물결 네 줄
func _postmark(cell: Control, at: Vector2, id: String, kind: String, grow: float, dark: float) -> void:
	var ink := Color(_place_ink(id), dark)
	var tilt := (float(hash(id + kind) % 100) / 100.0 - 0.5) * 0.34
	var off := Vector2(float(hash(kind + id) % 9) - 14.0, float(hash(id + kind + "y") % 7) - 3.0)
	cell.draw_set_transform(at + off, tilt, Vector2.ONE * grow)
	cell.draw_arc(Vector2.ZERO, 66.0, 0, TAU, 96, ink, 3.5, true)
	cell.draw_arc(Vector2.ZERO, 58.0, 0, TAU, 96, ink, 1.5, true)
	cell.draw_texture_rect(Icons.texture(KINDS[kind][1], 46, _place_ink(id)), Rect2(Vector2(-23, -42), Vector2(46, 46)), false, Color(1, 1, 1, dark))
	_word(cell, Say.t(KINDS[kind][0]), Vector2(0, 28), Ui.SMALL + 1, ink, 98.0)
	for line: int in range(4):
		var wave := PackedVector2Array()
		for index: int in range(17):
			var t := index / 16.0
			wave.append(Vector2(69.0 + 30.0 * t, -21.0 + line * 14.0 + sin(t * TAU) * 2.6))
		cell.draw_polyline(wave, ink, 2.2, true)
	cell.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
