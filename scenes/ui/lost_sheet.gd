extends "res://scenes/ui/sheet.gd"
## 주소가 지워진 편지. 왼쪽에는 얼룩진 봉투와 편지 글이, 오른쪽에는 가방에서 꺼낸 이웃들의 그림과 글자가 나란히 놓인다.
## 견주어 보고 고른 곳을 우주 지도에서 찾아간다. 분류대 쪽에서는 다음 편지를 꺼내고, 주인을 찾은 편지를 다시 읽는다.

const Schema := preload("res://src/contracts/schema.gd")
const LostMail := preload("res://src/content/lost_mail.gd")
const Doodles := preload("res://src/content/doodles.gd")
const Crayon := preload("res://scenes/ui/crayon.gd")
const Alien := preload("res://src/content/alien.gd")
const AlienScript := preload("res://scenes/ui/alien_script.gd")
const TongueSheet := preload("res://scenes/ui/tongue_sheet.gd")
const Envelope := preload("res://scenes/ui/lost_envelope.gd")
const Words := preload("res://scenes/ui/lost_words.gd")
const Sfx := preload("res://src/ui/sfx.gd")

const WIDE := 1420.0
const LEFT := 530.0
const GAP := 44.0
const COLUMNS := 3
const HOLE := Vector2(316, 196)
const WORDS := 3             ## 고른 이웃의 낱말을 몇 개까지 보여 줄지

var picked := ""             ## 견주어 보는 곳
var _main: Node
var _session: RefCounted
var _page: Control
var _cards: Dictionary = {}
var _beside: Control
var _small := false
var _asked_more: Array = []      ## 힌트를 더 청한 마을
var _turns: Dictionary = {}      ## 마을마다 누구의 말까지 들었는지


func setup_lost(main: Node, page: String = "") -> void:
	_main = main
	_session = main.session
	_small = Touch.on and Touch.grow > 1.1
	setup(Say.t("주소가 지워진 편지"), WIDE)
	if page.is_empty():
		page = "shelf" if LostMail.held(_session.state()).is_empty() else "letter"
	_turn(page)


## "letter" 들고 있는 편지, "shelf" 분류대, 아니면 다시 읽을 편지의 id
func _turn(page: String) -> void:
	let_go()
	Ui.clear(body)
	_cards = {}
	_page = Ui.column(16)
	body.add_child(_page)
	match page:
		"letter": _show_letter()
		"shelf": _show_shelf()
		_: _show_again(LostMail.of(page))


# ───────────────────────── 들고 있는 편지 ─────────────────────────

func _show_letter() -> void:
	var state: Dictionary = _session.state()
	var letter := LostMail.held(state)
	var asked := LostMail.asked(state, letter["id"])
	var wide := LEFT if not _small else 440.0
	var line := Ui.row(int(GAP))
	_page.add_child(line)
	var left := Ui.column(14)
	left.custom_minimum_size.x = wide
	line.add_child(left)
	left.add_child(Envelope.new().setup(_session, letter, asked.size(), wide / Envelope.WIDE.x))
	left.add_child(Words.new().setup(letter["body"], wide, 28 if not _small else 25))
	if LostMail.waiting(state).size() > 1 or not state["lost"]["done"].is_empty():
		left.add_child(Ui.link(Say.t("분류대에서 다른 편지 보기"), _turn.bind("shelf"), Ui.SMALL))

	var right := Ui.column(12)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(right)
	var room := body.custom_minimum_size.x - wide - GAP
	right.add_child(Ui.text(Say.t("가방 속 이웃들"), Ui.HEAD, Ui.INK, true))
	right.add_child(Ui.para(_advice(letter, asked.size()), room, Ui.SMALL, Ui.INK_SOFT))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	right.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(grid)
	var places := LostMail.met(state, _session.worlds.world_ids())
	var each := Vector2(floorf((room - 14.0 - 10.0 * (COLUMNS - 1)) / COLUMNS), 88.0)
	for place: String in places:
		var card := Card.new().setup(place, _session.catalog.short_name(place), each, place in asked)
		card.pressed.connect(_compare.bind(place))
		_cards[place] = card
		grid.add_child(card)
	var rows := ceili(places.size() / float(COLUMNS))
	scroll.custom_minimum_size = Vector2(room, minf(rows * 98.0 - 10.0, 278.0 if not _small else 186.0))
	_beside = Ui.column(0)
	_beside.custom_minimum_size = Vector2(room, 212.0 if not _small else 0.0)
	right.add_child(_beside)
	var left_places := places.filter(func(place: String) -> bool: return place not in asked)
	if picked in left_places:
		_compare(picked)
	elif not left_places.is_empty():
		var hint := PanelContainer.new()
		hint.add_theme_stylebox_override("panel", Ui.outline(Ui.PAPER_EDGE, 18, 14, 2, Ui.CLEAR))
		hint.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_beside.add_child(hint)
		var told := Ui.para(Say.t("이웃을 하나 고르면 그 마을의 그림과 글자를 크게 볼 수 있어요."), room - 40.0, Ui.BODY, Ui.INK_SOFT)
		told.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		told.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		hint.add_child(told)
		Ui.focus(_cards[left_places[0]])


## 지금 견주어 볼 만한 단서를 알려 준다
func _advice(letter: Dictionary, wrong: int) -> String:
	var seen := LostMail.clues(letter, wrong)
	if seen["doodle"] >= 1.0:
		return Say.t("봉투의 그림과 글자가 어느 마을 것인지 견주어 봐요.")
	if seen["doodle"] > 0.0:
		return Say.t("그림이 반쪽만 남았어요. 편지에 적힌 이야기도 함께 견주어 봐요.") if not seen["word"] else Say.t("그림 반쪽과 글자가 남았어요. 이웃들의 글자와 견주어 봐요.")
	return Say.t("이웃의 글자가 드러났어요. 가방 속 글자와 견주어 봐요.") if seen["word"] else Say.t("그림도 글자도 지워졌어요. 편지에 적힌 이야기만으로 찾아봐요.")


## 고른 이웃의 그림과 글자를 크게 펴서 봉투와 견준다
func _compare(place: String) -> void:
	picked = place
	for id: String in _cards:
		_cards[id].chosen = id == place
	Ui.clear(_beside)
	let_go()
	var state: Dictionary = _session.state()
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", Ui.outline(Ui.PAPER_EDGE, 18, 14, 2, Ui.STAMP_PAPER))
	_beside.add_child(frame)
	var line := Ui.row(22)
	frame.add_child(line)
	line.add_child(Picture.new().setup(place, Vector2(168, 168) if not _small else Vector2(120, 110)))
	var told := Ui.column(8)
	told.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	told.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(told)
	told.add_child(Ui.text("%s  %s" % [_session.catalog.short_name(place), _session.worlds.title(place)], Ui.BODY, Ui.INK, true))
	var how: Dictionary = Alien.tongue(place)
	var known := TongueSheet.lexicon(_session, place).filter(func(entry: Dictionary) -> bool: return entry["known"])
	var row := Ui.row(26)
	for entry: Dictionary in known.slice(0, WORDS):
		var one := Ui.column(2)
		one.add_child(AlienScript.new().setup(entry["raw"], how, 38.0, Ui.INK))
		one.add_child(Ui.text("%s  %s" % [entry["text"], entry["gloss"]], Ui.SMALL, Ui.INK_SOFT))
		row.add_child(one)
	told.add_child(row)
	var letter := LostMail.held(state)
	var asked: bool = place in LostMail.asked(state, letter["id"])
	var room := body.custom_minimum_size.x - (LEFT if not _small else 440.0) - GAP - frame.get_theme_stylebox("panel").get_minimum_size().x - 22.0 - (168.0 if not _small else 120.0)
	told.add_child(_heard(place, LostMail.alike(letter, place) if asked else "", room, LostMail.more(letter, place)))
	if asked:
		told.add_child(Ui.text(Say.t("벌써 보여 줬어요. 이곳 편지가 아니래요."), Ui.SMALL, Ui.INK_SOFT))
	elif state["ship"]["body_id"] == place and state["ship"]["mode"] == Schema.SURFACE:
		told.add_child(Ui.para(Say.t("지금 이곳에 와 있어요. 이웃에게 말을 걸어 봉투를 보여 줘요."), 420.0, Ui.SMALL, Ui.INK_SOFT))
	else:
		var go := Ui.action(Say.t("지도에서 찾아가기"), func() -> void:
			_main.show_on_map(place)
		)
		told.add_child(go)
		if _small:
			keep_in_reach(go)
		Ui.focus(go)


## 그 마을에서 만난 이웃이 인사하며 해 준 말. 하늘 이야기가 여기 다 있어서, 밖에서 찾아보지 않고 가방만으로 주인을 가릴 수 있다.
## why 는 이 편지를 잘못 보여 주었을 때 들은 말이다. 있으면 그 말을 적어 둔다.
func _heard(place: String, why: String, wide: float, more: String = "") -> Control:
	var out := Ui.column(2)
	if not why.is_empty():
		var open: bool = place in _asked_more or more.is_empty()
		out.add_child(Ui.para("“%s”" % (why if more.is_empty() or not open else why + ("" if Say.tongue in Say.SQUARE else " ") + more), wide, Ui.SMALL, Ui.INK))
		if not open:
			out.add_child(Ui.link(Say.t("힌트 더 보기"), func() -> void:
				_asked_more.append(place)
				_compare(place)
			, Ui.SMALL))
		return out
	var met: Array = Schema.bond_of(_session.state(), place)["greeted"]
	var turn: int = int(_turns.get(place, 0)) % met.size()
	var who: Dictionary = _session.worlds.neighbour(place, int(met[turn]))
	out.add_child(Ui.para("%s: “%s”" % [who["name"], who["hello"]], wide, Ui.SMALL, Ui.INK))
	if met.size() > 1:
		out.add_child(Ui.link(Say.t("다른 이웃의 말 듣기 (%d / %d)") % [turn + 1, met.size()], func() -> void:
			_turns[place] = turn + 1
			_compare(place)
		, Ui.SMALL))
	return out


# ───────────────────────── 분류대 ─────────────────────────

func _show_shelf() -> void:
	var state: Dictionary = _session.state()
	var done: Array = state["lost"]["done"]
	var held: String = state["lost"]["held"]
	var words := Say.t("오는 길에 주소가 지워진 편지들이에요. 하나를 꺼내 주인을 찾아 줘요.")
	if not LostMail.open(state, _session.worlds.world_ids()):
		words = Say.t("주소가 지워진 편지가 오면 여기에 모아 둬요. 편지를 몇 통 더 전하고 이웃을 만나면 국장님이 하나 맡길 거예요.")
	elif LostMail.waiting(state).is_empty():
		words = Say.t("열두 통이 모두 주인을 찾았어요!") if done.size() >= LostMail.all().size() else Say.t("남은 편지는 아직 만나지 못한 이웃에게 가는 편지예요. 새 이웃을 만나면 읽을 수 있어요.")
	_page.add_child(Ui.para(words, body.custom_minimum_size.x, Ui.BODY, Ui.INK_SOFT))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	_page.add_child(grid)
	var first: Control
	for letter: Dictionary in LostMail.all():
		var kind := "locked"
		if letter["id"] in done:
			kind = "done"
		elif letter["id"] == held:
			kind = "held"
		elif LostMail.open(state, _session.worlds.world_ids()) and LostMail.can_find(state, letter):
			kind = "waiting"
		var hole := Hole.new().setup(_session, letter, kind)
		grid.add_child(hole)
		if kind == "locked":
			hole.disabled = true
			continue
		hole.pressed.connect(_open_hole.bind(letter["id"], kind))
		if first == null or (kind == "waiting" and first.kind == "done"):
			first = hole
	if first != null:
		Ui.focus(first)


func _open_hole(id: String, kind: String) -> void:
	Sfx.play("letter")
	if kind == "done":
		_turn(id)
		return
	if kind == "waiting":
		var result: Dictionary = _session.dispatch({"type": "LOST_TAKE", "letter": id})
		if not result["ok"]:
			_main.toast(result["message"])
			return
		picked = ""
		if LostMail.held(_session.state()).get("id") != id:       # 친구의 컴퓨터에서는 상태가 조금 늦게 바뀐다
			_waits = id
			return
	_turn("letter")


var _waits := ""


func on_state(state: Dictionary) -> void:
	if not _waits.is_empty() and state["lost"]["held"] == _waits:
		_waits = ""
		_turn("letter")


## 주인을 찾은 편지를 다시 읽는다
func _show_again(letter: Dictionary) -> void:
	var wide := LEFT if not _small else 440.0
	var line := Ui.row(int(GAP))
	_page.add_child(line)
	var left := Ui.column(14)
	line.add_child(left)
	var envelope := Envelope.new().setup(_session, letter, 9, wide / Envelope.WIDE.x)
	envelope.clean = 1.0
	left.add_child(envelope)
	line.add_child(told(_session, letter, body.custom_minimum_size.x - wide - GAP, 28))
	var back := Ui.button(Say.t("분류대로 돌아가기"), _turn.bind("shelf"))
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	left.add_child(back)
	Ui.focus(back)


## 얼룩이 걷힌 편지와 답장, 그리고 왜 지워졌는지
static func told(session: RefCounted, letter: Dictionary, wide: float, high: int) -> Control:
	var made := Ui.column(10)
	made.add_child(Ui.letter(LostMail.bare(letter["body"]), wide, high))
	made.add_child(Ui.text(Say.t("%s의 답장") % session.worlds.neighbour(letter["to"], int(letter["index"]))["name"], Ui.BODY, Ui.INK, true))
	made.add_child(Ui.letter(letter["reply"], wide, high))
	made.add_child(Ui.gap(2))
	made.add_child(Ui.para(letter["why"], wide, Ui.SMALL, Ui.INK_SOFT))
	return made


# ───────────────────────── 조각들 ─────────────────────────

## 이웃 마을의 그림 한 장
class Picture extends Control:
	var _place := ""

	func setup(place: String, wide: Vector2) -> Control:
		_place = place
		custom_minimum_size = wide
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		return self

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Ui.PAPER)
		draw_rect(Rect2(Vector2.ZERO, size), Ui.PAPER_EDGE, false, 2.0)
		Crayon.doodle(self, Doodles.of(_place).get("lines", []), size * 0.5, size - Vector2(36, 36), Crayon.STICKS[(_place.hash() & 0xFFFF) % Crayon.STICKS.size()], 5.0, 2)


## 가방에서 꺼낸 이웃 마을 한 장
class Card extends Button:
	var chosen := false:
		set(value):
			chosen = value
			_dress()
	var _place := ""
	var _name := ""
	var _no := false

	func setup(place: String, name_: String, wide: Vector2, no: bool) -> Button:
		_place = place
		_name = name_
		_no = no
		custom_minimum_size = wide
		tooltip_text = "" if Touch.on else name_
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		pressed.connect(func() -> void: Ui.Sfx.play("click"))
		_dress()
		return self

	func _dress() -> void:
		for state: String in ["normal", "hover", "pressed", "focus"]:
			var fill: Color = Ui.PAPER_SHADE if state in ["hover", "pressed"] else Ui.STAMP_PAPER
			add_theme_stylebox_override(state, Ui.outline(Ui.AIRBLUE if chosen or state == "focus" else Ui.PAPER_EDGE, 8, 6, 4 if chosen else 2, fill if state != "focus" else Ui.CLEAR))
		queue_redraw()

	func _draw() -> void:
		var left := 0.4 if _no else 1.0
		var high := size.y - 24.0
		Crayon.doodle(self, Doodles.of(_place).get("lines", []), Vector2(14.0 + high * 0.5, size.y * 0.5), Vector2(high, high), Color(Crayon.STICKS[(_place.hash() & 0xFFFF) % Crayon.STICKS.size()], left), 3.0, 2)
		var font := Ui.font("bold")
		var at := high + 30.0
		var room := size.x - at - 10.0
		var tall := Ui.SMALL + 2
		while tall > 13 and font.get_string_size(_name, HORIZONTAL_ALIGNMENT_LEFT, -1, tall).x > room:
			tall -= 1
		draw_string(font, Vector2(at, size.y * 0.5 + tall * 0.36), _name, HORIZONTAL_ALIGNMENT_LEFT, room, tall, Color(Ui.INK, 0.55 if _no else 1.0))
		if _no:
			draw_line(Vector2(at - 3.0, size.y * 0.5), Vector2(at + minf(font.get_string_size(_name, HORIZONTAL_ALIGNMENT_LEFT, -1, tall).x, room) + 3.0, size.y * 0.5), Ui.INK_SOFT, 2.4, true)


## 분류대의 칸 하나
class Hole extends Button:
	var kind := ""
	var _stars := 0

	func setup(session: RefCounted, letter: Dictionary, kind_: String) -> Button:
		kind = kind_
		_stars = int(letter["stars"])
		custom_minimum_size = HOLE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for state: String in ["normal", "hover", "pressed", "focus", "disabled"]:
			var edge: Color = Ui.AIRBLUE if state == "focus" else Ui.PAPER_EDGE
			var fill: Color = {"normal": Ui.PAPER_SHADE, "hover": Ui.STAMP_PAPER, "pressed": Ui.PAPER_EDGE, "disabled": Color(Ui.PAPER_SHADE, 0.5), "focus": Ui.CLEAR}[state]
			add_theme_stylebox_override(state, Ui.outline(edge, 0, 0, 3 if state == "focus" else 2, fill))
		if kind == "locked":
			var asks := Ui.title("?", 60, Ui.PAPER_EDGE)
			asks.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			asks.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			Ui.full(asks)
			add_child(asks)
			return self
		var times := 0.5
		var envelope := Envelope.new().setup(session, letter, LostMail.asked(session.state(), letter["id"]).size() if kind != "done" else 9, times)
		if kind == "done":
			envelope.clean = 1.0
		envelope.position = Vector2((HOLE.x - Envelope.WIDE.x * times) * 0.5, 8.0)
		add_child(envelope)
		var words := ""
		if kind == "done":
			words = session.worlds.neighbour(letter["to"], int(letter["index"]))["name"]
		elif kind == "held":
			words = Say.t("가방에 있어요")
		if not words.is_empty():
			var told := Ui.text(words, Ui.SMALL, Ui.INK if kind == "done" else Ui.POSTBOX, true)
			told.position = Vector2(20.0, HOLE.y - 34.0)
			told.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(told)
		pressed.connect(func() -> void: Ui.Sfx.play("click"))
		return self

	## 얼마나 어려운 편지인지를 작은 별로 알린다
	func _draw() -> void:
		if kind == "locked":
			return
		for index: int in range(3):
			var at := Vector2(HOLE.x - 66.0 + index * 22.0, HOLE.y - 21.0)
			var points := PackedVector2Array()
			for step: int in range(10):
				points.append(at + Vector2.from_angle(-PI * 0.5 + step * PI / 5.0) * (9.5 if step % 2 == 0 else 4.3))
			draw_colored_polygon(points, Ui.STAR if index < _stars else Ui.PAPER_EDGE)
