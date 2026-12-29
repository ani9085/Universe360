extends Control
## 멀리 가기 시합의 지도 화면. 두 집배원이 양쪽에 서고, 가운데 지도에서 로켓이 나아간다.
## 흐름: wait(다음 놀이 알리기) → 놀이 → fly(간 만큼 나아가기) → cards(봉투 고르기, 뒤처진 사람부터) → wait … → over

signal wants_game(id: String)
signal left(again: bool)

const Say := preload("res://src/core/say.gd")
const Icons := preload("res://src/ui/icons.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Korean := preload("res://src/core/korean.gd")
const Race := preload("res://src/content/race.gd")
const Touch := preload("res://src/ui/touch.gd")
const Seats := preload("res://scenes/games/seats.gd")
const Board := preload("res://scenes/together/race_board.gd")
const Portrait := preload("res://scenes/ui/portrait.gd")
const GameSheet := preload("res://scenes/games/game_sheet.gd")
const Games := preload("res://scenes/games/registry.gd")

const MAP := Vector2(1130, 690)
const STRIP := 176.0

var closable := true
var quiet_toasts := true
var phase := "wait"
var auto := false
var here: Array = [true, true]
var wire := Callable()             ## 다른 컴퓨터로 고른 봉투를 알리는 길
var hold := false                  ## 다른 컴퓨터의 승부 소식을 기다리는 중

var _main: Node
var _race: RefCounted
var _heroes: Array = []
var _names: Array = []
var _board: Control
var _strip: VBoxContainer
var _cards: Control
var _faces: Array = []             ## [{far(글), portrait}]
var _picker := 0
var _cursor := 1
var _turns_left := 0
var _after := Callable()
var _sticks: Dictionary = {}
var _inbox: Array = []


func setup_race(main: Node, race: RefCounted, heroes: Array) -> void:
	_main = main
	_race = race
	_heroes = heroes
	for id: String in heroes:
		_names.append(str(main.session.worlds.hero(id)["name"]))


func _ready() -> void:
	Ui.full(self, false)
	var shade := ColorRect.new()
	shade.color = Color(Ui.NIGHT, 0.62)
	Ui.full(shade)
	add_child(shade)
	var paper := Control.new()
	Ui.full(paper)
	paper.draw.connect(func() -> void:
		var area := _paper_area()
		var points := GameSheet._stamp_edge(area)
		paper.draw_colored_polygon(GameSheet._moved(points, Vector2(0, 7)), Color(Ui.NIGHT, 0.3))
		paper.draw_colored_polygon(points, Ui.STAMP_PAPER)
	)
	add_child(paper)
	_board = Board.new()
	_board.setup(_race.spots, MAP)
	_board.place(_race.at)
	_board.arrived.connect(_on_arrived)
	add_child(_board)
	_strip = Ui.column(10)
	_strip.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(_strip)
	for who: int in range(2):
		_faces.append(_face(who))
	resized.connect(_layout)
	if Touch.on:
		set_anchors_preset(Control.PRESET_TOP_LEFT)
		get_parent_control().resized.connect(_fit)
		_fit()
	_layout()
	Ui.enter(self)
	if hold:
		phase = "hold"
		_write([Ui.text(Say.t("친구를 기다려요"), Ui.HEAD, Ui.INK, true)])
	else:
		_ask_next()


func _paper_area() -> Rect2:
	var big := Vector2(MAP.x + 56.0, MAP.y + STRIP + 56.0)
	return Rect2(((size - big) * 0.5).round(), big)


## 손가락으로 노는 기기에서는 지도가 화면에 들어가는 만큼 통째로 줄이거나 키운다
func _fit() -> void:
	var room := get_parent_area_size()
	var big := Vector2(MAP.x + 56.0 + 2.0 * (268.0 + 48.0), MAP.y + STRIP + 56.0)
	var times := minf((room.y - 12.0) / big.y, (room.x - 2.0 * Touch.side) / big.x)
	scale = Vector2.ONE * times
	size = (room / times).floor()


func _layout() -> void:
	var area := _paper_area()
	_board.position = area.position + Vector2(28, 28)
	_strip.position = area.position + Vector2(28, MAP.y + 36.0)
	_strip.size = Vector2(MAP.x, STRIP + 4.0)
	for who: int in range(2):
		var face: Control = _faces[who]["node"]
		face.size = face.get_combined_minimum_size()
		var room := area.position.x
		face.position = Vector2((room - face.size.x) * 0.5 + (0.0 if who == 0 else area.end.x), (size.y - face.size.y) * 0.5).round()


## 양쪽에 선 집배원: 모습, 이름, 지금 있는 곳
func _face(who: int) -> Dictionary:
	var card := Ui.paper(0, 0)
	card.custom_minimum_size.x = 268.0
	var stack := Ui.column(0)
	card.add_child(stack)
	var band := ColorRect.new()
	band.color = Seats.INKS[who]
	band.custom_minimum_size.y = 10
	stack.add_child(band)
	var portrait := Portrait.new()
	portrait.setup(_heroes[who], {"size": Vector2(268, 290), "look": {"helmet": false}, "yaw": -14.0 if who == 0 else 14.0})
	stack.add_child(portrait)
	var margin := MarginContainer.new()
	for edge: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + edge, 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	stack.add_child(margin)
	var words := Ui.column(2)
	margin.add_child(words)
	words.add_child(Ui.title(_names[who], 40))
	var spot := Ui.para("", 228.0, Ui.BODY, Ui.INK)
	spot.add_theme_font_override("font", Ui.font("bold"))
	var far := Ui.para("", 228.0, Ui.SMALL, Ui.INK_SOFT)
	words.add_child(spot)
	words.add_child(far)
	add_child(card)
	var made := {"node": card, "portrait": portrait, "spot": spot, "far": far}
	_tell_face(made, who)
	return made


## 봉투와 결과의 글. 말에 따라 길면 두 줄이 된다.
func _told(words: String) -> Label:
	var out := Ui.para(words, MAP.x - 40.0)
	out.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return out


func _tell_face(face: Dictionary, who: int) -> void:
	var spot: Dictionary = _race.spots[_race.at[who]]
	face["spot"].text = str(spot["name"]) if _race.at[who] > 0 else Say.t("지구")
	face["far"].text = Board.far_words(spot["ly"]) if _race.at[who] > 0 else Say.t("출발하는 곳")
	if face["node"].is_inside_tree():
		_layout.call_deferred()


func _write(rows: Array) -> void:
	Ui.clear(_strip)
	_cards = null
	for row: Control in rows:
		row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_strip.add_child(row)


# ───────────────────────── 다음 놀이 ─────────────────────────

func _ask_next() -> void:
	phase = "wait"
	var id: String = _race.next_game()
	var about := Ui.text(Say.t("%d번째 놀이") % (_race.played + 1) + "  ·  " + Say.t("%d판 가운데") % _race.rounds, Ui.SMALL, Ui.INK_SOFT)
	var line := Ui.row(24)
	var name_ := Ui.title(Games.name_of(id), 48)
	line.add_child(name_)
	var go := Ui.action(Say.t("시작하기"), _start.bind(id), Ui.HEAD)
	line.add_child(go)
	_write([about, line])
	Ui.focus(go)


func _start(id: String) -> void:
	if phase == "wait":
		phase = "play"
		if wire.is_valid():
			wire.call(0 if here[0] else 1, {"go": _race.played})
		wants_game.emit(id)


## 놀이를 마치고 돌아왔다.
func settle(winner: int) -> void:
	var gone: Array = _race.settle(winner)
	phase = "fly"
	var first := Say.t("%s 이겼어요!") % Korean.josa(_names[winner], "이") if winner >= 0 else Say.t("비겼어요!")
	_write([Ui.title(first, 44), Ui.text(_gone_words(gone), Ui.BODY, Ui.INK)])
	if winner >= 0:
		_faces[winner]["portrait"].figure.cheer(1.6)
	_send(_ask_cards if not _race.over() else _finish)


func _gone_words(gone: Array) -> String:
	return "   ".join(range(2).map(func(who: int) -> String: return Say.t("%s %d칸") % [_names[who], gone[who]]))


func _send(after: Callable) -> void:
	_after = after
	await get_tree().create_timer(0.05 if auto else 0.7).timeout
	if is_inside_tree():
		_board.fly(_race.at)


func _on_arrived() -> void:
	for who: int in range(2):
		_tell_face(_faces[who], who)
	await get_tree().create_timer(0.05 if auto else 0.5).timeout
	if is_inside_tree() and _after.is_valid():
		var next := _after
		_after = Callable()
		next.call()


# ───────────────────────── 봉투 ─────────────────────────

func _ask_cards() -> void:
	_picker = _race.first_picker()
	_turns_left = 2
	_offer()


func _offer() -> void:
	phase = "cards"
	_cursor = 1
	_skip_opened(1)
	var words := Say.t("%s 우주 봉투를 하나 골라요") % Korean.josa(_names[_picker], "이")
	var row := Control.new()
	row.custom_minimum_size = Vector2(620, 118)
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	row.draw.connect(func() -> void: _draw_cards(row))
	row.gui_input.connect(_on_card_mouse)
	_write([Ui.text(words, Ui.BODY, Ui.INK, true), row])
	_cards = row


func _card_area(slot: int) -> Rect2:
	return Rect2(20.0 + slot * 200.0, 6.0, 180.0, 106.0)


func _draw_cards(row: Control) -> void:
	for slot: int in range(Race.CARDS):
		var area := _card_area(slot)
		if slot in _race.opened:
			row.draw_style_box(Ui.outline(Ui.PAPER_EDGE, 0, 0, 2), area)
			continue
		var on: bool = slot == _cursor and here[_picker]
		if on:
			area.position.y -= 6.0
		row.draw_style_box(Ui.outline(Seats.INKS[_picker] if on else Ui.INK, 0, 0, 5 if on else 2, Ui.STAMP_PAPER), area)
		# 편지 봉투의 접힌 뚜껑
		var ink: Color = Seats.INKS[_picker] if on else Ui.INK
		row.draw_polyline(PackedVector2Array([area.position, area.position + Vector2(area.size.x * 0.5, area.size.y * 0.58), area.position + Vector2(area.size.x, 0)]), ink, 3.0, true)
		row.draw_texture_rect(Icons.thing("star"), Rect2(area.get_center() + Vector2(-24, -12), Vector2(48, 48)), false)
	if here[_picker] and cap(_picker, "act") == "pad_act":
		var spot := _card_area(_cursor).get_center() + Vector2(0, 44)
		row.draw_circle(spot, 21.0, Ui.INK, true, -1.0, true)
		row.draw_circle(spot, 18.5, Ui.STAR, true, -1.0, true)
		row.draw_texture_rect(Icons.texture("pad_act", 48.0, Ui.INK), Rect2(spot - Vector2(14, 14), Vector2(28, 28)), false)
	elif here[_picker] and not Touch.on:
		var note := cap(_picker, "act")
		var font := Ui.font("bold")
		var at := _card_area(_cursor).get_center() + Vector2(0, 40)
		var wide := maxf(font.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL).x + 20.0, 34.0)
		var style := Ui.outline(Ui.INK, 0, 0, 2, Ui.STAR)
		style.border_width_bottom = 4
		row.draw_style_box(style, Rect2(at - Vector2(wide * 0.5, 15), Vector2(wide, 32)))
		row.draw_string(font, at + Vector2(-wide * 0.5 + 10.0, 7), note, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL, Ui.INK)


func cap(who: int, name_: String) -> String:
	if here[0] and here[1]:
		return Seats.pad_cap(name_) if Seats.by_pad(who) else Seats.cap(who, name_)
	return "Space" if name_ == "act" else Seats.cap(1, name_)


func _on_card_mouse(event: InputEvent) -> void:
	if phase != "cards" or not here[_picker] or not (event is InputEventMouse):
		return
	for slot: int in range(Race.CARDS):
		if _card_area(slot).has_point(event.position) and slot not in _race.opened:
			if _cursor != slot:
				_cursor = slot
				_cards.queue_redraw()
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				_pick(slot)


func _skip_opened(step: int) -> void:
	for _try: int in range(Race.CARDS):
		if _cursor not in _race.opened:
			return
		_cursor = posmod(_cursor + step, Race.CARDS)


func press_by(who: int, name_: String) -> void:
	if phase != "cards" or who != _picker or not here[who]:
		return
	match name_:
		"left", "right":
			var step := -1 if name_ == "left" else 1
			_cursor = posmod(_cursor + step, Race.CARDS)
			_skip_opened(step)
			Sfx.play("tick", 0.5)
			_cards.queue_redraw()
		"act":
			_pick(_cursor)


func _pick(slot: int) -> void:
	if wire.is_valid():
		wire.call(_picker, {"card": slot})
	_open(slot)


func _open(slot: int) -> void:
	phase = "fly"
	var event: Dictionary = Race.EVENTS[_race.cards[slot]]
	var gone: Array = _race.open(_picker, slot)
	Sfx.play("open")
	var steps: Array = [gone[0], gone[1]] if _picker == 0 else [gone[1], gone[0]]
	_write([Ui.title(Say.t(event["name"]), 38), _told(Say.t(event["words"])), Ui.text(_gone_words(steps), Ui.BODY, Ui.INK, true)])
	if gone[0] > 1:
		_faces[_picker]["portrait"].figure.cheer(1.2)
	_turns_left -= 1
	await get_tree().create_timer(0.05 if auto else 2.2).timeout
	if not is_inside_tree():
		return
	if _race.over() and maxi(_race.at[0], _race.at[1]) >= _race.last():
		_send(_finish)
	elif _turns_left > 0:
		_send(func() -> void:
			_picker = 1 - _picker
			_offer()
		)
	else:
		_send(_finish if _race.over() else _ask_next)


## 다른 컴퓨터의 친구가 고른 봉투. 아직 고를 차례가 아니면 기다린다.
func hear(who: int, what: Dictionary) -> void:
	_inbox.append([who, what])


# ───────────────────────── 끝 ─────────────────────────

func _finish() -> void:
	phase = "over"
	var winner: int = _race.leader()
	var head := Say.t("%s 더 멀리 갔어요!") % Korean.josa(_names[winner], "이") if winner >= 0 else Say.t("둘이 나란히 같은 곳까지 갔어요!")
	var spot: Dictionary = _race.spots[maxi(_race.at[0], _race.at[1])]
	var words := Say.t("%s에서 손전등을 켜면 그 빛이 지구에 닿기까지 %s 걸려요.") % [spot["name"], Board.PlaceSheet.span_text(float(spot["ly"]) * Board.YEAR)]
	var line := Ui.row(16)
	if here[0]:                      # 다른 컴퓨터와 할 때는 방을 연 선장이 한 번 더 할지 정한다
		line.add_child(Ui.action(Say.t("한 번 더 하기"), func() -> void: left.emit(true), 24))
	line.add_child(Ui.button(Say.t("방으로 돌아가기") if wire.is_valid() else Say.t("같이 놀기로 돌아가기"), func() -> void: left.emit(false), 24))
	_write([Ui.title(head, 44), _told(words), line])
	Ui.focus(line.get_child(0))
	Sfx.play("mission")
	for who: int in range(2):
		if winner < 0 or who == winner:
			_faces[who]["portrait"].figure.cheer(2.4)


func close() -> void:
	left.emit(false)


func _process(_delta: float) -> void:
	_open_inbox()
	if auto and phase == "cards" and here[_picker]:
		_pick(_cursor)
	elif auto and phase == "wait":
		_start(_race.next_game())


## 친구가 한 일은 그 차례가 되었을 때 옮긴다.
func _open_inbox() -> void:
	if _inbox.is_empty():
		return
	var what: Dictionary = _inbox[0][1]
	if what.get("card") is int:
		if phase == "cards" and not here[_picker]:
			_inbox.pop_front()
			if what["card"] >= 0 and what["card"] < Race.CARDS and what["card"] not in _race.opened:
				_open(what["card"])
	elif what.has("go"):
		if phase == "wait":
			_inbox.pop_front()
			phase = "play"
			wants_game.emit(_race.next_game())
	else:
		_inbox.pop_front()


## 봉투는 제 글쇠로 고른다. 단추에 초점이 있을 때는 단추가 먼저 받는다.
func _unhandled_input(event: InputEvent) -> void:
	if phase != "cards":
		return
	var name_ := ""
	var who := _picker
	if event is InputEventKey and event.pressed and not event.echo:
		if here[0] and here[1]:
			var found := Seats.of_key(event.physical_keycode)
			if not found.is_empty():
				who = found[0]
				name_ = found[1]
		else:
			name_ = GameSheet.KEY_NAMES.get(event.physical_keycode, "")
	elif event is InputEventJoypadButton and event.pressed:
		name_ = GameSheet.PAD_NAMES.get(event.button_index, "")
		who = Seats.take(event.device) if here[0] and here[1] else _picker
	elif event is InputEventJoypadMotion:
		if not _sticks.has(event.device):
			_sticks[event.device] = {}
		for change: Array in Seats.of_stick(event.axis, event.axis_value, _sticks[event.device]):
			if change[1]:
				press_by(Seats.take(event.device) if here[0] and here[1] else _picker, change[0])
		return
	if name_.is_empty():
		return
	get_viewport().set_input_as_handled()
	press_by(who, name_)
