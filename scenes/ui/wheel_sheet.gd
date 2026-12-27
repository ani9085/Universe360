extends "res://scenes/ui/sheet.gd"
## 행성 돌림판. 그 행성이 진짜로 도는 쪽과 빠르기를 따라 돈다. 거는 것도 꽝도 없고, 여덟 칸이 나올 가능성은 모두 같다.
## 멈출 칸은 규칙(outing.gd)이 이미 정해 두었고, 판이 멈춘 다음에 명령을 보내 받은 것을 알린다.

signal turned(angle: float)
signal won                       ## 판이 멈춰 무엇인가 받았다

const Korean := preload("res://src/core/korean.gd")
const Schema := preload("res://src/contracts/schema.gd")
const Card := preload("res://src/content/planet_card.gd")
const Icons := preload("res://src/ui/icons.gd")
const Sfx := preload("res://src/ui/sfx.gd")

const BOARD := 580.0
const SIDE := 460.0
const PEGS := 16
const SECTOR := TAU / 8.0
const INKS := {"fuel": Color("#efb93f"), "bond": Color("#dd6f5e"), "gift": Color("#f7eedb"), "story": Color("#62a5ba"), "again": Color("#8fbf7a")}
const SIGNS := {"fuel": "fuel", "bond": "bond_full", "gift": "box", "story": "letter", "again": "wheel"}

var quiet_toasts := true
var angle := 0.0                ## 판이 돈 각(화면에서 시계 방향이 양수)

var _main: Node
var _where := ""
var _slots: Array = []
var _board: Control
var _result: VBoxContainer
var _go: Button
var _spinning := false
var _tween: Tween
var _peg := 0
var _flick := 0.0               ## 바늘이 못에 걸려 젖혀진 만큼
var _won: Dictionary = {}       ## 방금 멈춘 칸. 판 한가운데로 튀어나와 보인다
var _show := 0.0                ## 튀어나온 만큼(0~1, 살짝 넘쳤다 돌아온다)


func setup_wheel(main: Node, place: String) -> void:
	_main = main
	_where = place
	var session: RefCounted = main.session
	_slots = session.balance.wheel()["slots"]
	setup(Say.t("행성 돌림판"), BOARD + SIDE + 48.0 + 80.0, {"subtitle": session.worlds.title(place), "whole": true})
	var line := Ui.row(48)
	body.add_child(line)
	_board = Control.new()
	_board.custom_minimum_size = Vector2(BOARD, BOARD)
	# 단추뿐 아니라 판을 눌러도 돈다
	_board.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_board.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			spin()
	)
	_board.draw.connect(_draw_board)
	line.add_child(_board)
	var side := Ui.column(14)
	side.custom_minimum_size.x = SIDE
	line.add_child(side)
	side.add_child(Ui.para(spin_fact(session, place)["words"], SIDE, Ui.BODY + 2))
	side.add_child(Ui.para(Say.t("여덟 칸이 나올 가능성은 모두 같아요. 거는 것도 없고 꽝도 없어요."), SIDE, Ui.SMALL, Ui.INK_SOFT))
	side.add_child(Ui.gap(2))
	var names := GridContainer.new()
	names.columns = 2
	names.add_theme_constant_override("h_separation", 26)
	names.add_theme_constant_override("v_separation", 8)
	var resource: String = session.balance.planet(place).get("answer", {}).get("resource", "parts")
	for row: Array in [["fuel", Say.t("연료")], ["bond", Say.t("친밀도")], ["gift", Schema.resource_name(resource)], ["story", Say.t("이곳 이야기와 친밀도")], ["again", Say.t("한 번 더")]]:
		var entry := Ui.row(10)
		entry.add_child(Ui.icon(SIGNS[row[0]], 24))
		entry.add_child(Ui.text(row[1], Ui.BODY))
		names.add_child(entry)
	side.add_child(names)
	side.add_child(Ui.spring())
	_result = Ui.column(6)
	_result.custom_minimum_size.y = 130
	_result.alignment = BoxContainer.ALIGNMENT_END
	side.add_child(_result)
	_go = Ui.action(Say.t("돌리기"), spin, 26)
	_go.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	side.add_child(_go)
	Ui.focus(_go)
	_show_wait()


## 그 천체가 스스로 도는 빠르기 {days: 날(거꾸로 돌면 음수, 모르면 0), words}
static func spin_fact(session: RefCounted, place: String) -> Dictionary:
	var about: String = Card.subject(session, place)
	var made: Dictionary = session.catalog.get_body(about)
	var name_: String = session.catalog.short_name(about)
	var days: float = float(Card.told(place).get("spin", 0.0))
	if made.get("rotation_period_days") != null:
		days = float(made["rotation_period_days"])
	elif made.get("kind") == "moon" and made.get("orbital_period_days") != null and not session.catalog.is_imagined(about):
		days = float(made["orbital_period_days"])          # 큰 달들은 한 바퀴 도는 동안 스스로도 꼭 한 바퀴 돈다
	if days == 0.0:
		return {"days": 0.0, "words": Say.t("%s 스스로 도는 빠르기는 우리 자료에 없어요. 그래서 이 돌림판은 지구처럼 돌아요.") % Korean.josa(name_, "이")}
	var words := Say.t("%s 스스로 한 바퀴 도는 데 %s 걸려요.") % [Korean.josa(name_, "이"), Card.span(absf(days))]
	if days < 0.0:
		words += " " + Say.t("지구와 반대쪽으로 돌아서, 이 돌림판도 거꾸로 돌아요.")
	elif days < 0.9:
		words += " " + Say.t("지구보다 빨리 도는 만큼 이 돌림판도 빨라요.")
	elif days > 1.5:
		words += " " + Say.t("지구보다 느리게 도는 만큼 이 돌림판도 느긋해요.")
	return {"days": days, "words": words}


## 멈출 때까지 도는 바퀴 수. 진짜 하루가 짧을수록 많이 돈다.
static func laps(days: float) -> int:
	return 5 if days == 0.0 else clampi(roundi(5.0 - 1.1 * log(absf(days)) / log(2.0)), 2, 8)


func spin() -> void:
	var session: RefCounted = _main.session
	if _spinning or session.bond.spin_wait(session.state(), _where) > 0:
		return
	_spinning = true
	_go.disabled = true
	_won = {}
	Ui.clear(_result)
	var days: float = spin_fact(session, _where)["days"]
	var way := 1.0 if days < 0.0 else -1.0                 # 북쪽에서 내려다보면 지구는 시계 반대 방향으로 돈다
	var stop: float = -SECTOR * session.bond.next_slot(session.state(), _where) + randf_range(-0.3, 0.3) * SECTOR
	var rest := fposmod((stop - angle) * way, TAU)
	var end := angle + way * (rest + TAU * laps(days))
	if Ui.Settings.value("calm"):
		_turn(end)
		_stopped()
		return
	_tween = create_tween()
	_tween.tween_method(_turn, angle, end, 5.2).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_tween.tween_interval(0.25)
	_tween.tween_callback(_stopped)


func _turn(to: float) -> void:
	angle = to
	var peg := floori(angle / TAU * PEGS)
	if peg != _peg:
		_peg = peg
		_flick = 1.0
		Sfx.play("tick", 0.5, 1.1)
	turned.emit(angle)
	_board.queue_redraw()


func _process(delta: float) -> void:
	if _flick > 0.01:
		_flick = lerpf(_flick, 0.0, 1.0 - exp(-delta * 16.0))
		_board.queue_redraw()


func _stopped() -> void:
	_spinning = false
	var session: RefCounted = _main.session
	var slot: Dictionary = _slots[session.bond.next_slot(session.state(), _where)]
	var before: Dictionary = session.state()
	var spins: int = int(Schema.bond_of(before, _where)["spins"])
	if not session.dispatch({"type": "SPIN", "place_id": _where})["ok"]:
		return
	if not is_inside_tree():
		return
	Sfx.play("star" if slot["kind"] != "again" else "good")
	_won = received(slot, before, session.state(), _where)
	_won["index"] = _slots.find(slot)
	won.emit()
	_show = 1.0
	if not Ui.Settings.value("calm"):
		var leap := create_tween()
		leap.tween_method(func(part: float) -> void:
			_show = part
			_board.queue_redraw()
		, 0.0, 1.0, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_board.queue_redraw()
	Ui.clear(_result)
	_result.add_child(Ui.para(session.bond.spin_words(session.state()), SIDE, Ui.HEAD))
	(_result.get_child(0) as Label).add_theme_font_override("font", Ui.font("bold"))
	var told: Array = Card.words(session, _where)
	if slot["kind"] == "story" and not told.is_empty():
		_result.add_child(Ui.para(told[spins % told.size()], SIDE))
	_show_wait()


## 판에 적힌 것이 아니라 진짜로 받은 것. 탱크나 화물칸이 가득하면 친밀도로 바뀌고, 조금 비었으면 그만큼만 들어간다.
static func received(slot: Dictionary, before: Dictionary, after: Dictionary, place: String) -> Dictionary:
	var got := int(slot["amount"])
	match str(slot["kind"]):
		"fuel":
			got = int(after["ship"]["fuel"]) - int(before["ship"]["fuel"])
		"gift":
			got = Schema.total(after["ship"]["cargo"]) - Schema.total(before["ship"]["cargo"])
	if got <= 0 and slot["kind"] in ["fuel", "gift"]:
		return {"kind": "bond", "amount": int(Schema.bond_of(after, place)["points"]) - int(Schema.bond_of(before, place)["points"])}
	return {"kind": slot["kind"], "amount": got}


## 쉬는 동안에는 언제 다시 돌릴 수 있는지 알려 준다. 종이를 펼친 동안에는 시간이 멈춰 있다.
func _show_wait() -> void:
	var wait: int = _main.session.bond.spin_wait(_main.session.state(), _where)
	_go.disabled = wait > 0
	_go.text = Say.t("돌리기") if wait <= 0 else Say.t("%d초 뒤에 다시 돌릴 수 있어요") % wait
	if wait <= 0:
		Ui.focus(_go)


## 도는 중에 닫으면 바로 멈추고 받은 것을 쪽지로 알려 준다.
func close() -> void:
	if _spinning:
		_tween.kill()
		_turn(-SECTOR * _main.session.bond.next_slot(_main.session.state(), _where))
		_stopped()
		_main.toast.call_deferred(_main.session.bond.spin_words(_main.session.state()), "good")
	super.close()


# ── 그림 ──

func _draw_board() -> void:
	var middle := Vector2(BOARD, BOARD) * 0.5 + Vector2(0, 12)
	var rim := BOARD * 0.5 - 22.0
	var wide := rim - 26.0
	var font := Ui.font("title")
	_board.draw_circle(middle + Vector2(0, 6), rim, Color(Ui.NIGHT, 0.2), true, -1.0, true)
	_board.draw_circle(middle, rim, Color("#8a5a36"), true, -1.0, true)
	_board.draw_circle(middle, wide + 6.0, Color("#6b4327"), true, -1.0, true)
	for index: int in range(_slots.size()):
		var slot: Dictionary = _slots[index]
		var kind: String = slot["kind"]
		var turn := angle + SECTOR * index
		_board.draw_set_transform(middle, turn, Vector2.ONE)
		var slice := PackedVector2Array([Vector2.ZERO])
		for part: int in range(17):
			slice.append(Vector2.from_angle(-PI * 0.5 + SECTOR * (part / 16.0 - 0.5)) * wide)
		_board.draw_colored_polygon(slice, INKS[kind])
		var edge := Vector2.from_angle(-PI * 0.5 - SECTOR * 0.5) * wide
		_board.draw_line(Vector2.ZERO, edge, Ui.STAMP_PAPER, 3.0, true)
		var amount := int(slot["amount"])
		_board.draw_texture_rect(Icons.thing(SIGNS[kind]), Rect2(Vector2(-37, -wide + 20.0), Vector2(74, 74)), false)
		if amount > 0:
			var words := "+%d" % amount
			var long := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 42).x
			_board.draw_string(font, Vector2(-long * 0.5, -wide + 126.0), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 42, Ui.INK)
	_board.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for index: int in range(PEGS):
		var peg := middle + Vector2.from_angle(angle - PI * 0.5 + TAU * (index + 0.5) / PEGS) * (rim - 10.0)
		_board.draw_circle(peg, 7.0, Color("#6b4327"), true, -1.0, true)
		_board.draw_circle(peg - Vector2(0, 1), 5.5, Color("#e9c35c"), true, -1.0, true)
	_board.draw_circle(middle, 44.0, Color("#8a5a36"), true, -1.0, true)
	_board.draw_circle(middle, 34.0, Color("#e9c35c"), true, -1.0, true)
	if not _won.is_empty():
		_draw_won(middle, wide, font)
	# 바늘은 못에 걸릴 때마다 도는 쪽으로 살짝 젖혀진다
	_board.draw_set_transform(Vector2(middle.x, middle.y - rim - 6.0), _flick * 0.26 * (1.0 if spin_fact(_main.session, _where)["days"] < 0.0 else -1.0), Vector2.ONE)
	_board.draw_colored_polygon(PackedVector2Array([Vector2(-17, -8), Vector2(17, -8), Vector2(0, 44)]), Ui.INK)
	_board.draw_circle(Vector2(0, -6), 17.0, Ui.INK, true, -1.0, true)
	_board.draw_circle(Vector2(0, -6), 6.0, Ui.STAMP_PAPER, true, -1.0, true)
	_board.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 멈춘 칸만 밝게 두고, 받은 물건이 한가운데로 튀어나온다.
func _draw_won(middle: Vector2, wide: float, font: Font) -> void:
	var up: float = angle + SECTOR * int(_won["index"]) - PI * 0.5
	var rest := PackedVector2Array([middle])
	for part: int in range(57):
		rest.append(middle + Vector2.from_angle(up + SECTOR * 0.5 + (TAU - SECTOR) * part / 56.0) * wide)
	_board.draw_colored_polygon(rest, Color(Ui.NIGHT, 0.42 * clampf(_show, 0.0, 1.0)))
	var at := middle + Vector2(0, 26.0) * _show
	var big := maxf(_show, 0.02)
	var amount := int(_won["amount"])
	_board.draw_set_transform(at, 0.0, Vector2.ONE * big)
	# 우표처럼 톱니가 있는 둥근 딱지
	var stamp := PackedVector2Array()
	for tooth: int in range(48):
		stamp.append(Vector2.from_angle(TAU * tooth / 48.0) * (152.0 if tooth % 2 == 0 else 143.0))
	_board.draw_set_transform(at + Vector2(0, 7), 0.0, Vector2.ONE * big)
	_board.draw_colored_polygon(stamp, Color(Ui.NIGHT, 0.28))
	_board.draw_set_transform(at, 0.0, Vector2.ONE * big)
	_board.draw_colored_polygon(stamp, Ui.STAMP_PAPER)
	_board.draw_circle(Vector2.ZERO, 128.0, Color(INKS[_won["kind"]], 0.9), false, 5.0, true)
	_board.draw_texture_rect(Icons.thing(SIGNS[_won["kind"]]), Rect2(Vector2(-75, -108 if amount > 0 else -75), Vector2(150, 150)), false)
	if amount > 0:
		var words := "+%d" % amount
		var long := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x
		_board.draw_string(font, Vector2(-long * 0.5, 94.0), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 64, Ui.INK)
	_board.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
