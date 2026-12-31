extends "res://scenes/ui/sheet.gd"
## 빛 우체통. 이웃을 고르고 → 그림 우표 세 장을 붙여 부치고 → 빛이 다녀오는 것을 보고 → 답장을 읽는다.
## 때는 모두 게임 밖의 진짜 시각이다. 여기서 읽어 명령에 담아 보낸다(규칙은 시계를 보지 않는다).

const Schema := preload("res://src/contracts/schema.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Settings := preload("res://src/ui/settings.gd")
const Crayon := preload("res://scenes/ui/crayon.gd")
const Doodles := preload("res://src/content/doodles.gd")
const WallClock := preload("res://src/core/wall_clock.gd")
const Gallery := preload("res://src/ui/gallery.gd")
const LightMail := preload("res://src/content/light_mail.gd")
const LightArt := preload("res://scenes/ui/light_art.gd")
const Way := preload("res://scenes/ui/light_way.gd")
const Slip := preload("res://scenes/ui/light_slip.gd")
const FaceStamp := preload("res://scenes/ui/face_stamp.gd")
const Neighbours := preload("res://scenes/surface/neighbours.gd")
const Treasures := preload("res://src/content/treasures.gd")

const WIDE := 1240.0
const ROOM := WIDE - 80.0
const LEFT := 500.0
const GAP := 44.0
const COLUMNS := 4
const PICK := 104.0               ## 고르는 우표의 너비

static var folder := ""           ## 그림을 넣을 폴더. 비어 있으면 이 기기의 사진 폴더

var place := ""                   ## 보고 있는 곳. 비어 있으면 목록
var page := ""                    ## list | write | way | reply
var _main: Node
var _session: RefCounted
var _cards: Dictionary = {}
var _picked: Array = ["", "", ""]
var _stamps: Array = [{}, {}, {}]
var _slip: Control
var _way: Control
var _told: Label                  ## 부치기 전에는 언제 오는지, 가는 동안에는 얼마나 갔는지
var _left: Label
var _go: Button
var _acts: BoxContainer
var _start := 0.0                 ## 보고 있는 편지를 부친 때와 다녀오는 데 걸리는 시간. 방금 부쳤으면 초보다 잘게 안다
var _trip := 1.0
var _beat := 0.0


func setup_light(main: Node, at: String = "") -> void:
	_main = main
	_session = main.session
	setup(Say.t("빛 우체통"), WIDE, {"subtitle": Say.t("진짜 지구에서 진짜 빛의 빠르기로 다녀와요. 게임을 꺼 두어도 편지는 계속 가요.")})
	turn(at)


## 그곳의 편지가 어디까지 갔는지에 따라 알맞은 쪽을 편다
func turn(at: String = "") -> void:
	place = at
	_cards = {}
	_way = null
	let_go()
	Ui.clear(body)
	if _scroll != null:
		_scroll.scroll_vertical = 0
	if place.is_empty():
		_list()
		return
	match LightMail.step(_session.state(), place, WallClock.now()):
		"way": _show_way()
		"here": _open_reply()
		_:
			if LightMail.kept(_session.state(), place):
				show_reply()                  # 읽은 답장은 다시 펼 수 있다. 새 편지는 거기서 부친다
			else:
				_write()


# ───────────────────────── 이웃 고르기 ─────────────────────────

func _list() -> void:
	page = "list"
	var state: Dictionary = _session.state()
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	body.add_child(grid)
	var each := Vector2(floorf((ROOM - 14.0 * (COLUMNS - 1)) / COLUMNS), 112.0)
	var first: Button = null
	for id: String in LightMail.PLACES:
		var card := Card.new().setup(id, _session.catalog.short_name(id), each, not LightMail.met(state, id))
		card.pressed.connect(turn.bind(id))
		grid.add_child(card)
		_cards[id] = card
		if first == null and not card.disabled:
			first = card
	_tell_cards()
	var got: int = LightMail.answered(state).size()
	if got > 0:
		body.add_child(Ui.text(Say.t("답장을 받은 곳 %d / %d") % [got, LightMail.PLACES.size()], Ui.BODY, Ui.INK, true))
	body.add_child(Ui.para(Say.t("이 편지만 게임 속 날짜가 아니라 오늘의 진짜 날짜로 가요. 행성은 늘 움직여서 걸리는 시간도 날마다 달라요."), ROOM, Ui.SMALL, Ui.INK_SOFT))
	if first != null:
		Ui.focus(first)


func _tell_cards() -> void:
	var state: Dictionary = _session.state()
	var now := WallClock.now()
	for id: String in _cards:
		match "no" if _cards[id].disabled else LightMail.step(state, id, now):
			"no": _cards[id].tell(Say.t("아직 만나지 못했어요"))
			"way": _cards[id].tell(Say.t("%s 뒤에 답장이 와요") % Slip.left(int(LightMail.of(state, id)["back"]) - now), "way")
			"here": _cards[id].tell(Say.t("답장이 왔어요"), "here")
			"" when LightMail.kept(state, id): _cards[id].tell(Say.t("지난 답장 보기"))
			_: _cards[id].tell(Say.t("답장까지 %s") % Slip.left(_session.bond.light_trip(id, now)))


# ───────────────────────── 짓고 부치기 ─────────────────────────

func _write() -> void:
	page = "write"
	_picked = ["", "", ""]
	var line := Ui.row(int(GAP))
	body.add_child(line)
	var left := Ui.column(16)
	line.add_child(left)
	_slip = Slip.new().setup(_session, place, LEFT)
	left.add_child(_slip)
	var trip: float = _session.bond.light_trip(place, WallClock.sharp())
	_slip.tell([[Say.t("편도 거리"), Slip.far(_session.bond.light_km(place, WallClock.sharp()))], [Say.t("답장까지"), Slip.left(trip)]])
	_told = Ui.para("", LEFT, Ui.SMALL, Ui.INK_SOFT)
	left.add_child(_told)
	var acts := HFlowContainer.new()          # 단추의 말이 긴 나라에서는 두 줄로 내려앉는다. 옆으로 밀면 우표가 넓게 벌어진다
	acts.custom_minimum_size.x = LEFT
	acts.add_theme_constant_override("h_separation", 18)
	acts.add_theme_constant_override("v_separation", 14)
	left.add_child(acts)
	_go = Ui.action(Say.t("빛 우체통에 넣기"), _send)
	acts.add_child(_go)
	acts.add_child(_back())
	var right := Ui.column(6)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(right)
	var heads := [Say.t("지금 내 마음"), Say.t("오늘 지구에서는"), Say.t("만나면 같이")]
	for number: int in range(3):
		if number > 0:
			right.add_child(Ui.gap(6))
		right.add_child(Ui.text(heads[number], Ui.BODY, Ui.INK, true))
		var row := Ui.row(12)
		right.add_child(row)
		_stamps[number] = {}
		for id: String in LightMail.PAGES[number]:
			var pick := Pick.new().setup(id, PICK)
			pick.pressed.connect(_choose.bind(number, id))
			_stamps[number][id] = pick
			row.add_child(pick)
	_check()
	Ui.focus(_stamps[0].values()[0])


func _choose(number: int, id: String) -> void:
	_picked[number] = id
	for other: String in _stamps[number]:
		_stamps[number][other].chosen = other == id
	_slip.paste(number, id)
	Sfx.play("stamp", 0.45)
	_check()


func _check() -> void:
	var lacks: int = _picked.count("")
	_go.disabled = lacks > 0
	_told.text = Say.t("더 고를 그림 우표: %d장") % lacks if lacks > 0 else Say.t("다 됐어요. 그림 우표 세 장이 그대로 편지가 돼요.")


func _send() -> void:
	var at := WallClock.sharp()
	var done: Dictionary = _session.dispatch({"type": "LIGHT_SEND", "place_id": place, "stamps": _picked.duplicate(), "now": int(at)})
	if not done["ok"]:
		return
	Sfx.play("whoosh", 0.7)
	turn(place)
	if page == "way":
		_start = at
		_trip = _session.bond.light_trip(place, at)


# ───────────────────────── 가는 길 ─────────────────────────

func _show_way() -> void:
	page = "way"
	var letter := LightMail.of(_session.state(), place)
	_start = float(letter["sent"])
	_trip = _session.bond.light_trip(place, _start)
	_way = Way.new().setup(_session, place, Vector2(ROOM, 144.0 if Touch.on and Touch.grow > 1.1 else 230.0))      # 휴대폰에서는 답장 오는 날까지 한눈에 보이게 낮춘다
	body.add_child(_way)
	var line := Ui.row(int(GAP))
	body.add_child(line)
	_slip = Slip.new().setup(_session, place, LEFT)
	_slip.post(letter, _session.bond.light_km(place, _start))
	line.add_child(_slip)
	var right := Ui.column(10)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(right)
	_told = Ui.text("", Ui.BODY, Ui.INK_SOFT)
	right.add_child(_told)
	_left = Ui.title("", 34)
	right.add_child(_left)
	right.add_child(Ui.gap(4))
	right.add_child(Ui.para(_wait_words(), ROOM - LEFT - GAP, Ui.BODY))
	right.add_child(Ui.gap(10))
	_acts = Ui.row(16)
	right.add_child(_acts)
	if _trip > LightMail.LONG:
		_acts.add_child(Ui.action(Say.t("보관증을 그림으로 간직하기"), _keep))
	_acts.add_child(_back())
	Ui.focus(_acts.get_child(0))
	_follow()


func _wait_words() -> String:
	if _trip > 366.0 * LightMail.LONG:
		return Say.t("답장이 올 때면 몇 살이 되어 있을까요? 보관증을 간직했다가 그날 함께 열어 봐요.")
	if _trip > 3600.0:
		return Say.t("다른 일을 하고 있으면 답장이 와요. 게임을 꺼도 괜찮아요.")
	return Say.t("빛은 1초에 지구를 일곱 바퀴 반 돌아요. 그 빛이 지금 이만큼 가고 있어요.")


func _process(delta: float) -> void:
	if page == "way":
		_follow()
	elif page == "list":
		_beat += delta
		if _beat >= 1.0:
			_beat = 0.0
			_tell_cards()


## 지금 빛이 어디까지 갔는지
func _follow() -> void:
	var gone := clampf(WallClock.sharp() - _start, 0.0, _trip)
	_way.part = gone / _trip
	_told.text = Say.t("가는 길이에요. 지구를 떠나 달린 거리") if _way.part < 0.5 else Say.t("돌아오는 길이에요. 지구를 떠나 달린 거리")
	_left.text = Say.kilometres(Ui.thousands(gone * LightMail.LIGHT_KMS))
	if gone >= _trip and LightMail.step(_session.state(), place, WallClock.now()) == "here":
		page = "here"
		_left.text = Say.t("답장이 왔어요!")
		_told.text = Say.t("빛이 달려온 거리: %s") % Slip.far(_session.bond.light_km(place, _start) * 2.0)
		Sfx.play("letter")
		Ui.clear(_acts)
		var read := Ui.action(Say.t("답장 읽기"), _open_reply)
		_acts.add_child(read)
		_acts.add_child(_back())
		Ui.focus(read)


# ───────────────────────── 답장 ─────────────────────────

func _open_reply() -> void:
	if _session.dispatch({"type": "LIGHT_READ", "place_id": place, "now": WallClock.now()})["ok"]:
		Sfx.play("open", 0.6)
		show_reply()


func show_reply() -> void:
	page = "reply"
	_way = null
	Ui.clear(body)
	if _scroll != null:
		_scroll.scroll_vertical = 0
	var letter := LightMail.of(_session.state(), place)
	var who: Dictionary = _session.worlds.neighbour(place, int(letter["who"]))
	var line := Ui.row(int(GAP) + 8)
	body.add_child(line)
	var left := Ui.column(18)
	line.add_child(left)
	var face: Control = FaceStamp.new().setup(230.0)
	left.add_child(face)
	face.show_face("light|" + place, Neighbours.figure_of(place, int(letter["who"]), who), Treasures.of(_session, place)["inks"])
	face.feel(3)
	face.cheer()
	left.add_child(Drawing.new().setup(place, Vector2(230, 150)))
	var room := ROOM - 230.0 - GAP - 8.0
	var right := Ui.column(14)
	right.custom_minimum_size.x = room
	line.add_child(right)
	right.add_child(Ui.title(Say.t("%s의 답장") % who["name"], 34))
	right.add_child(Ui.text(Say.t("빛이 달려온 거리: %s") % Slip.far(_session.bond.light_km(place, float(letter["sent"])) * 2.0), Ui.SMALL, Ui.INK_SOFT))
	var words: Array = LightMail.reply(place, letter["stamps"]).map(func(one: String) -> String: return Say.t(one))
	right.add_child(Ui.letter("\n".join(words), room, 30))
	right.add_child(Ui.gap(4))
	var mine := Ui.row(12)
	right.add_child(mine)
	for id: String in letter["stamps"]:
		mine.add_child(LightArt.stamp(id, 92.0))
	right.add_child(Ui.gap(4))
	var acts := Ui.row(18)
	right.add_child(acts)
	var again := Ui.action(Say.t("또 부치기"), _write_again)
	acts.add_child(again)
	acts.add_child(_back())
	Ui.focus(again)


func _write_again() -> void:
	Ui.clear(body)
	if _scroll != null:
		_scroll.scroll_vertical = 0
	_write()


func _back() -> Button:
	return Ui.button(Say.t("다른 이웃 보기"), turn.bind(""))


# ───────────────────────── 간직하기 ─────────────────────────

## 가는 길 그림과 보관증을 한 장으로 찍어 사진 폴더에 넣는다. 게임이 그날까지 남아 있지 않아도 이 그림은 남는다.
func _keep() -> void:
	var letter := LightMail.of(_session.state(), place)
	var image: Image = await _photograph(letter)
	var file := "DearUniverse-%s-%s.png" % [place.replace(".", "-"), Time.get_date_string_from_unix_time(int(letter["back"]))]
	var path := Gallery.keep(image, file, folder)
	if path.is_empty():
		_main.toast(Say.t("그림을 넣지 못했어요. 이 화면을 찍어서 간직해 주세요."), "error")
		return
	Sfx.play("stamp", 0.6)
	_main.toast(Say.t("사진 폴더에 그림을 넣었어요."), "good")
	if page != "way":
		return
	Ui.clear(_acts)
	if not Touch.on:
		_acts.add_child(Ui.button(Say.t("그림이 있는 폴더 열기"), func() -> void: OS.shell_show_in_file_manager(path)))
	_acts.add_child(_back())
	Ui.focus(_acts.get_child(0))


func _photograph(letter: Dictionary) -> Image:
	var wide := 640.0
	var paper := PanelContainer.new()
	paper.add_theme_stylebox_override("panel", Ui.box(Ui.PAPER, 30, 30, 0))
	paper.theme = Ui.theme()
	var stack := Ui.column(18)
	paper.add_child(stack)
	var way := Way.new().setup(_session, place, Vector2(wide, 190))
	way.part = 0.22
	stack.add_child(way)
	var slip := Slip.new().setup(_session, place, wide)
	slip.post(letter, _session.bond.light_km(place, float(letter["sent"])))
	stack.add_child(slip)
	stack.add_child(Ui.para(Say.t("답장을 실은 빛이 이날 지구에 닿아요."), wide, Ui.SMALL, Ui.INK_SOFT))
	stack.add_child(Ui.text("Dear Universe", Ui.SMALL, Ui.INK, true))
	var view := SubViewport.new()
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.size = Vector2i(1400, 1900)
	view.size_2d_override = Vector2i(700, 950)
	view.size_2d_override_stretch = true
	view.add_child(paper)
	add_child(view)
	for _frame: int in range(3):
		await get_tree().process_frame
	var high := int(ceilf(paper.size.y))
	view.size = Vector2i(1400, high * 2)
	view.size_2d_override = Vector2i(700, high)
	for _frame: int in range(2):
		await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	view.queue_free()
	return image


# ───────────────────────── 조각들 ─────────────────────────

## 이웃 마을 하나. 손그림과 이름, 답장이 얼마나 걸리는지
class Card extends Button:
	var _place := ""
	var _name := ""
	var _words := ""
	var _kind := ""

	func setup(id: String, name_: String, wide: Vector2, no: bool) -> Button:
		_place = id
		_name = name_
		disabled = no
		custom_minimum_size = wide
		mouse_default_cursor_shape = Control.CURSOR_ARROW if no else Control.CURSOR_POINTING_HAND
		pressed.connect(func() -> void: Ui.Sfx.play("click"))
		for state: String in ["normal", "hover", "pressed", "focus", "disabled"]:
			var fill: Color = {"normal": Ui.STAMP_PAPER, "hover": Ui.PAPER_SHADE, "pressed": Ui.PAPER_SHADE, "focus": Ui.CLEAR, "disabled": Color(Ui.STAMP_PAPER, 0.35)}[state]
			add_theme_stylebox_override(state, Ui.outline(Ui.AIRBLUE if state == "focus" else Ui.PAPER_EDGE, 8, 6, 4 if state == "focus" else 2, fill))
		return self

	func tell(words: String, kind: String = "") -> void:
		if words == _words and kind == _kind:
			return
		_words = words
		_kind = kind
		queue_redraw()

	func _draw() -> void:
		var high := size.y - 34.0
		Crayon.doodle(self, Doodles.of(_place).get("lines", []), Vector2(16.0 + high * 0.5, size.y * 0.5), Vector2(high, high), Color(Crayon.STICKS[(_place.hash() & 0xFFFF) % Crayon.STICKS.size()], 0.35 if disabled else 1.0), 4.0, 2)
		var at := high + 32.0
		var room := size.x - at - 12.0
		var ink := Ui.INK_SOFT if disabled else Ui.INK
		draw_string(Ui.font("bold"), Vector2(at, size.y * 0.5 - 6.0), _name, HORIZONTAL_ALIGNMENT_LEFT, room, Ui.fitted(_name, "bold", 24, room), ink)
		var tall := Ui.fitted(_words, "bold" if _kind == "here" else "text", Ui.SMALL, room)
		if _kind == "here":
			var wide := Ui.font("bold").get_string_size(_words, HORIZONTAL_ALIGNMENT_LEFT, -1, tall).x
			draw_rect(Rect2(at - 2.0, size.y * 0.5 + 6.0, minf(wide, room) + 12.0, 28.0), Ui.AIRBLUE)
			draw_string(Ui.font("bold"), Vector2(at + 4.0, size.y * 0.5 + 26.0), _words, HORIZONTAL_ALIGNMENT_LEFT, room, tall, Ui.PAPER)
		else:
			draw_string(Ui.font("text"), Vector2(at, size.y * 0.5 + 24.0), _words, HORIZONTAL_ALIGNMENT_LEFT, room, tall, Ui.AIRBLUE if _kind == "way" else Ui.INK_SOFT)


## 고르는 그림 우표 한 장
class Pick extends Button:
	var chosen := false:
		set(value):
			chosen = value
			_dress()

	func setup(id: String, wide: float) -> Button:
		custom_minimum_size = Vector2(wide + 14.0, round(wide * 1.16) + 14.0)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var stamp := LightArt.stamp(id, wide)
		stamp.position = Vector2(7, 7)
		add_child(stamp)
		_dress()
		return self

	func _dress() -> void:
		for state: String in ["normal", "hover", "pressed", "focus"]:
			var edge: Color = Ui.AIRBLUE if chosen or state == "focus" else Ui.CLEAR
			add_theme_stylebox_override(state, Ui.outline(edge, 0, 0, 4 if chosen else 3, Ui.PAPER_SHADE if chosen or state == "hover" else Ui.CLEAR))


## 이웃이 답장에 그려 준 그림
class Drawing extends Control:
	var _place := ""

	func setup(id: String, wide: Vector2) -> Control:
		_place = id
		custom_minimum_size = wide
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		return self

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Ui.STAMP_PAPER)
		draw_rect(Rect2(Vector2.ZERO, size), Ui.PAPER_EDGE, false, 2.0)
		Crayon.doodle(self, Doodles.of(_place).get("lines", []), size * 0.5, size - Vector2(44, 44), Crayon.STICKS[(_place.hash() & 0xFFFF) % Crayon.STICKS.size()], 5.0, 2)
