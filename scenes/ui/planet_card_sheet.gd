extends "res://scenes/ui/sheet.gd"
## 떠나기 전에 읽는 행성 카드. 왼쪽에는 그곳의 모습과 오늘의 진짜 자리, 오른쪽에는 진짜 숫자와 이야기가 있다.
## 처음 가는 곳으로 떠나려 하면 저절로 펼쳐지고(main.depart), 지도와 '이곳은' 종이에서 언제든 다시 볼 수 있다.

const Korean := preload("res://src/core/korean.gd")
const Card := preload("res://src/content/planet_card.gd")
const Ephemeris := preload("res://src/catalog/ephemeris.gd")
const Picture := preload("res://scenes/ui/planet_picture.gd")
const WhereMap := preload("res://scenes/ui/where_map.gd")
const LightMail := preload("res://src/content/light_mail.gd")

const LEFT := 520.0
const RIGHT := 580.0
const SHOWN := Vector2(LEFT, 312)
const MAP := Vector2(LEFT, 214)
const SIZES := 150.0           ## 크기를 견주는 동그라미 두 개의 자리

var place := ""
var map: Control
var _main: Node
var _go := Callable()          ## 떠나려고 펼친 카드의 빨간 단추가 하는 일


## leaving: 떠나려고 펼쳤는지. short: 모자란 연료로 떠나는지
func setup_card(main: Node, id: String, leaving: bool = false, short: bool = false) -> void:
	_main = main
	place = id
	var session: RefCounted = main.session
	var about: String = Card.subject(session, id)
	var name_: String = session.catalog.short_name(about)
	var village: String = session.worlds.title(id)
	setup(name_, LEFT + RIGHT + 52.0 + 80.0, {"subtitle": Say.t("%s. 집배원이 들르는 곳은 %s") % [Card.label(session, id), village], "scroll": 800.0})
	var halves := Ui.row(52)
	body.add_child(halves)
	halves.add_child(_left(session, id, about))
	halves.add_child(_right(session, id, leaving, short))
	session.dispatch({"type": "READ_CARD", "place_id": id})


## 지도에서 F 로 여기까지 왔으니, 빨간 단추도 F 로 누를 수 있어야 한다.
func _unhandled_input(event: InputEvent) -> void:
	if _go.is_valid() and event.is_action_pressed("u360_use"):
		get_viewport().set_input_as_handled()
		_go.call()


func _left(session: RefCounted, id: String, about: String) -> Control:
	var half := Ui.column(8)
	half.custom_minimum_size.x = LEFT
	var card := Card.told(id)
	var photo: Dictionary = card.get("photo", {})
	var frame := Control.new()
	frame.custom_minimum_size = SHOWN
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	half.add_child(frame)
	if not photo.is_empty() and ResourceLoader.exists("res://assets/photos/%s" % photo["file"]):
		var shown := TextureRect.new()
		shown.texture = load("res://assets/photos/%s" % photo["file"])
		shown.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		shown.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		shown.clip_contents = true
		frame.add_child(Ui.full(shown))
		half.add_child(Ui.para("%s %s" % [photo["words"], Say.t("사진: %s.") % str(photo["credit"]).trim_suffix(".")], LEFT, Ui.SMALL, Ui.INK_SOFT))
	else:
		frame.add_child(Ui.full(Picture.new().setup(session, id, about, SHOWN)))
		half.add_child(Ui.para(Say.t("아직 가까이에서 찍은 사진이 없어서, 자료로 짐작해 그렸어요.") if Card.unseen(id) else Say.t("게임에서 그린 모습이에요."), LEFT, Ui.SMALL, Ui.INK_SOFT))
	var mark := Control.new()
	mark.draw.connect(func() -> void: _postmark(mark, _date(session.current_jd())))
	frame.add_child(Ui.full(mark))

	half.add_child(Ui.gap(4))
	map = WhereMap.new().setup(session, id, MAP)
	var head := Ui.row(12)
	head.add_child(Ui.text(Say.t("밤하늘에서 찾는 자리") if map.spot["mode"] == "sky" else Say.t("오늘의 자리"), Ui.BODY, Ui.INK, true))
	head.add_child(Ui.spring())
	head.add_child(Ui.text((Say.t("태양에서 %s") if about == Card.EARTH else Say.t("지구에서 %s")) % map.spot["far"], Ui.BODY, Ui.INK, true))
	half.add_child(head)
	half.add_child(map)
	half.add_child(Ui.para(map.spot["words"], LEFT, Ui.SMALL, Ui.INK_SOFT))
	if _main.can_light() and LightMail.met(session.state(), id):
		half.add_child(Ui.link(Say.t("빛 편지 부치기"), func() -> void: _main.open_light(id)))
	return half


func _right(session: RefCounted, id: String, leaving: bool, short: bool) -> Control:
	var half := Ui.column(0)
	half.custom_minimum_size.x = RIGHT
	var told := Card.rows(session, id)
	var names := Ui.widest(told.map(func(row: Array) -> String: return row[0]), Ui.SMALL, 72.0)
	var beside := Card.size_beside(session, id)
	for index: int in range(told.size()):
		var row: Array = told[index]
		var line := Ui.row(18)
		line.custom_minimum_size.y = 46
		var name_ := Ui.text(row[0], Ui.SMALL, Ui.INK_SOFT)
		name_.custom_minimum_size.x = names
		line.add_child(name_)
		var both := Ui.column(0)
		both.alignment = BoxContainer.ALIGNMENT_CENTER
		both.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(both)
		var room := RIGHT - names - 18.0
		if index == 0 and float(beside["times"]) > 0.0:
			line.add_child(_sizes(beside))
			room -= SIZES + 18.0
		var value := _value(row[1], row[2], room)
		both.add_child(value)
		if value is VBoxContainer:
			line.custom_minimum_size.y = 66
		half.add_child(line)
		var rule := ColorRect.new()
		rule.color = Ui.PAPER_EDGE
		rule.custom_minimum_size.y = 1
		rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
		half.add_child(rule)
	half.add_child(Ui.gap(16))
	for words: String in Card.words(session, id):
		half.add_child(Ui.para(words, RIGHT))
		half.add_child(Ui.gap(8))
	half.add_child(Ui.gap(2))
	half.add_child(Ui.para(_honest(session, id), RIGHT, Ui.SMALL, Ui.INK_SOFT))
	half.add_child(Ui.para(Say.t("숫자가 온 곳: %s.") % Card.source(id), RIGHT, Ui.SMALL, Ui.INK_SOFT))
	if leaving:
		var above := Ui.gap(18)
		half.add_child(above)
		_go = func() -> void: _main.depart(id, short, true)
		var go := Ui.action(Say.t("%s 떠나기") % Korean.josa(session.catalog.short_name(id), "으로"), _go, 24)
		var line := Ui.row(14)
		line.add_child(go)
		if not Touch.on:
			var key := Ui.key("F")
			key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			line.add_child(key)
		half.add_child(line)
		keep_in_reach(line)
		above.visible = line.get_parent() == half
		Ui.focus(go)
	return half


## 값은 크게, 덧붙임은 작게. 한 줄에 들어가지 않으면 덧붙임을 아랫줄로 내린다.
func _value(words: String, note: String, room: float) -> Control:
	var wide := Ui.font("bold").get_string_size(Say.tight(words), HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.HEAD - 2).x
	var value: Label
	if wide > room:
		value = Ui.para(words, room, Ui.BODY)
		value.add_theme_font_override("font", Ui.font("bold"))
	else:
		value = Ui.text(words, Ui.HEAD - 2, Ui.INK, true)
	if note.is_empty():
		return value
	var said := Ui.font().get_string_size(Say.tight(note), HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL).x
	var beside := wide + 14.0 + said <= room
	var box: BoxContainer = Ui.row(14) if beside else Ui.column(0)
	box.add_child(value)
	box.add_child(Ui.text(note, Ui.SMALL, Ui.INK_SOFT) if beside else Ui.para(note, room, Ui.SMALL, Ui.INK_SOFT))
	return box


## 지구(별이면 태양)와 나란히 놓은 크기. 둘을 같은 자로 그린다.
func _sizes(beside: Dictionary) -> Control:
	var board := Control.new()
	board.custom_minimum_size = Vector2(SIZES, 46)
	board.clip_contents = true
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var times := float(beside["times"])
	board.draw.connect(func() -> void:
		var ink: Color = Ui.STAR if beside["star"] else Ui.AIRBLUE
		if times > 9.0:
			# 너무 커서 다 담을 수 없는 별은 둥근 가장자리만 보인다. 견준 크기는 그대로다.
			var small := 2.2
			var huge := small * times
			board.draw_circle(Vector2(SIZES - 58.0 + huge, 23.0), huge, Color(Ui.INK, 0.12), true, -1.0, true)
			board.draw_circle(Vector2(SIZES - 58.0 + huge, 23.0), huge, Ui.INK, false, 2.0, true)
			board.draw_circle(Vector2(SIZES - 58.0 - 10.0 - small, 23.0), small, ink, true, -1.0, true)
			var label: String = Say.t("태양") if beside["star"] else Say.t("지구")
			var long := Ui.font().get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL).x
			board.draw_string(Ui.font(), Vector2(SIZES - 58.0 - 10.0 - small * 2.0 - 8.0 - long, 30.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL, Ui.INK_SOFT)
			return
		var big := 18.0
		var ours := big / maxf(times, 1.0)
		var theirs := big * minf(times, 1.0)
		var floor_ := 42.0
		var font := Ui.font()
		var words: String = Say.t("태양") if beside["star"] else Say.t("지구")
		var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL).x
		var start: float = SIZES - wide - 8.0 - ours * 2.0 - 14.0 - theirs * 2.0 - 3.0
		board.draw_string(font, Vector2(start, 30.0), words, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL, Ui.INK_SOFT)
		var at := Vector2(start + wide + 8.0 + ours, floor_ - ours)
		board.draw_circle(at, maxf(ours, 1.2), ink, true, -1.0, true)
		board.draw_circle(Vector2(at.x + ours + 14.0 + theirs, floor_ - theirs), maxf(theirs, 1.2), Ui.INK, false, 2.0, true)
	)
	return board


func _honest(session: RefCounted, id: String) -> String:
	if session.worlds.is_relay(id):
		return Say.t("숫자는 진짜 자료이고, 중계소는 이야기로 지어냈어요.")
	if session.catalog.is_imagined(id):
		return Say.t("숫자는 진짜 천체의 것이고, 우체통이 있는 마을은 이야기로 지어냈어요.")
	return Say.t("숫자는 진짜 자료이고, 마을과 이웃은 이야기로 지어냈어요.")


static func _date(jd: float) -> String:
	var date := Ephemeris.jd_to_calendar(jd)
	return "%04d.%02d.%02d" % [date["year"], date["month"], date["day"]]


## 그림 모서리에 찍힌 오늘 날짜의 소인
func _postmark(mark: Control, date: String) -> void:
	var ink := Color(Ui.PAPER, 0.86)
	var font := Ui.font("bold")
	var center := Vector2(mark.size.x - 72.0, 66.0)
	mark.draw_set_transform(center, -0.2, Vector2.ONE)
	mark.draw_arc(Vector2.ZERO, 45.0, 0, TAU, 72, ink, 2.5, true)
	mark.draw_arc(Vector2.ZERO, 38.0, 0, TAU, 72, ink, 1.2, true)
	var wide := font.get_string_size(date, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	mark.draw_line(Vector2(-37, -12), Vector2(37, -12), ink, 1.2, true)
	mark.draw_line(Vector2(-37, 11), Vector2(37, 11), ink, 1.2, true)
	mark.draw_string(font, Vector2(-wide * 0.5, 5), date, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ink)
	for line: int in range(4):
		var wave := PackedVector2Array()
		for index: int in range(25):
			var t := index / 24.0
			wave.append(Vector2(-50.0 - 74.0 * t, -17.0 + line * 11.0 + sin(t * TAU * 1.5) * 3.0))
		mark.draw_polyline(wave, ink, 2.0, true)
	mark.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
