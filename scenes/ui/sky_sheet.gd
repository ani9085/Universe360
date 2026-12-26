extends "res://scenes/ui/sheet.gd"
## 별 보기 쪽지. 오른쪽에 붙고, 왼쪽 하늘에는 지금 이야기하는 별자리가 그려진다. 빈 하늘을 끌면 둘러본다.
## 마지막 별자리까지 보면 함께 별을 본 것으로 친다.

const Speech := preload("res://scenes/ui/speech.gd")
const Korean := preload("res://src/core/korean.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Stamp := preload("res://scenes/ui/stamp.gd")
const Trips := preload("res://src/content/star_trips.gd")

const WIDE := 500.0
const INSIDE := WIDE - 80.0
const FAR := 100.0            ## 이보다 멀면(광년) 지구에서는 안 보이는 별이 빠져 있다고 밝힌다

var quiet_toasts := true
var pages: Array = []         ## [{title, sub, words, shape, note, sketch}]
var page := -1

var _main: Node
var _where := ""
var _stage: Node3D
var _title: Label
var _sub: Label
var _count: Label
var _speech: Label
var _extra: VBoxContainer
var _acts: HBoxContainer
var _tags: Control
var _veil := ""


## stage: 별 보기 무대(stargaze.gd). shapes: sky_shapes.of_place 가 만든 별자리들. distance: 해에서 떨어진 거리(광년)
func setup_sky(main: Node, place: String, person: Dictionary, stage: Node3D, shapes: Array, distance: float) -> void:
	_main = main
	_where = place
	_stage = stage
	var worlds: RefCounted = main.session.worlds
	var sky: Dictionary = worlds.sky(place)
	_veil = str(sky.get("veil", ""))
	pages = [{"title": Say.t("%s의 밤하늘") % Say.named(main.session.catalog.short_name(place)), "sub": Say.t("%s 함께 보는 별") % Korean.josa(person["name"], "과"),
			"words": sky["open"], "shape": {}, "sketch": false,
			"note": Say.t("지구에서도 맨눈으로 보이는 별만 그렸어요.") if distance > FAR and shapes.size() > 0 else ""}]
	for shape: Dictionary in shapes:
		var sub := Say.t("%s의 별자리") % worlds.species(place) if shape["own"] else (Say.t("지구가 도는 별") if shape["id"] == "sun" else Say.t("지구의 별자리"))
		pages.append({"title": shape["name"], "sub": sub, "words": shape["words"], "shape": shape,
				"sketch": distance > 0.05 and not shape["own"] and not shape["lines"].is_empty(),
				"note": Say.t("별은 진짜이고, 그림은 상상이에요.") if shape["own"] else ""})
	setup("", WIDE, {"side": "right", "shade": false, "head": false, "floor": 64.0})
	var open := Control.new()
	open.name = "Sky"
	Ui.full(open, false)
	open.mouse_filter = Control.MOUSE_FILTER_STOP
	open.gui_input.connect(_on_sky_input)
	add_child(open)
	move_child(open, 0)
	_tags = Ui.full(Control.new())
	add_child(_tags)
	move_child(_tags, 1)
	var top := Ui.row(12)
	body.add_child(top)
	var names := Ui.column(4)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title = Ui.title("")
	names.add_child(_title)
	_sub = Ui.text("", Ui.SMALL, Ui.INK_SOFT)
	names.add_child(_sub)
	top.add_child(names)
	var shut := Ui.icon_button("close", Say.t("별 보기 그만하기 (Esc)"), close)
	shut.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top.add_child(shut)
	_speech = Speech.new()
	_speech.setup(person["name"], INSIDE)
	_speech.spoke.connect(func(seconds: float) -> void: _stage.guest.talk(seconds))
	body.add_child(_speech)
	_extra = Ui.column(8)
	body.add_child(_extra)
	_acts = Ui.row(20)
	body.add_child(_acts)
	turn_to(0)


func turn_to(next: int) -> void:
	page = clampi(next, 0, pages.size() - 1)
	var here: Dictionary = pages[page]
	_title.text = Say.tight(here["title"])
	_sub.text = Say.tight(here["sub"] if pages.size() == 1 else "%s, %d / %d" % [here["sub"], page + 1, pages.size()])
	Ui.clear(_extra)
	if here["sketch"]:
		_extra.add_child(_sketch(here["shape"]))
	if not str(here["note"]).is_empty():
		_extra.add_child(Ui.para(here["note"], INSIDE, Ui.SMALL, Ui.INK_SOFT))
	if not here["shape"].is_empty() and not here["shape"]["own"] and here["shape"]["id"] in Trips.ids():
		var id: String = here["shape"]["id"]
		var fly := Ui.link(Say.t("이 별자리의 별들을 찾아가 보기"), func() -> void: _main.open_trips(id))
		fly.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		_extra.add_child(fly)
	_extra.visible = _extra.get_child_count() > 0
	Ui.clear(_acts)
	var last := page == pages.size() - 1
	var words := Say.t("별 보기 마치기") if last else (_veil if page == 0 and not _veil.is_empty() else (Say.t("첫 별자리 보기") if page == 0 else Say.t("다음 별자리 보기")))
	var next_button := Ui.action(words, close if last else _go_on)
	_acts.add_child(next_button)
	if page > 1:
		var back := Ui.link(Say.t("앞 별자리 보기"), func() -> void: turn_to(page - 1))
		back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_acts.add_child(back)
	Ui.focus(next_button)
	_stage.show_shape(here["shape"])
	_speech.say(here["words"])
	if last:
		_main.session.dispatch({"type": "GAZE", "place_id": _where})


func _go_on() -> void:
	if page == 0 and not _veil.is_empty():
		_main.blink(func() -> void:
			_stage.lift_veil()
			turn_to(1)
		)
		return
	turn_to(page + 1)


## 지구에서 본 모양을 작게 그려 견주어 보게 한다.
func _sketch(shape: Dictionary) -> Control:
	var made := Ui.column(6)
	made.add_child(Ui.text(Say.t("지구에서 본 모양"), Ui.SMALL, Ui.INK_SOFT))
	var board := Control.new()
	board.custom_minimum_size = Vector2(INSIDE, 150)
	var spots: PackedVector2Array = shape["sketch"]
	var home: int = shape["home"]
	var font := Ui.font("bold")
	var low := spots[0]
	var high := spots[0]
	for spot: Vector2 in spots:
		low = low.min(spot)
		high = high.max(spot)
	var middle := (low + high) * 0.5
	var scale_ := minf((INSIDE - 40.0) / maxf(high.x - low.x, 0.01), 118.0 / maxf(high.y - low.y, 0.01))
	var put := func(spot: Vector2) -> Vector2: return Vector2(INSIDE * 0.5 + (spot.x - middle.x) * scale_, 75.0 - (spot.y - middle.y) * scale_)
	board.draw.connect(func() -> void:
		board.draw_rect(Rect2(Vector2.ZERO, board.size), Ui.PAPER_SHADE)
		for line: Array in shape["sketch_lines"]:
			board.draw_line(put.call(spots[int(line[0])]), put.call(spots[int(line[1])]), Ui.PAPER_EDGE, 2.0, true)
		for index: int in range(spots.size()):
			if index != home:
				board.draw_circle(put.call(spots[index]), 4.5, Ui.INK, true, -1.0, true)
		if home >= 0:
			# 지금 서 있는 별. 지구에서는 보이지만 여기서는 발밑에 있다.
			var spot: Vector2 = put.call(spots[home])
			board.draw_colored_polygon(Stamp.star_points(spot, 13.0), Ui.STAR)
			var wide := font.get_string_size(Say.t("여기"), HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL).x
			var left := spot.x > INSIDE * 0.5
			board.draw_string(font, spot + Vector2(-wide - 18.0 if left else 18.0, 6.0), Say.t("여기"), HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL, Ui.INK)
	)
	made.add_child(board)
	return made


func _process(_delta: float) -> void:
	if not is_instance_valid(_stage):
		return
	var tags: Array = _stage.tags()
	while _tags.get_child_count() < tags.size():
		_tags.add_child(Ui.sticker(Ui.text("", Ui.BODY, Ui.PAPER, true), 10))
	for index: int in range(_tags.get_child_count()):
		var label: Label = _tags.get_child(index)
		label.visible = index < tags.size()
		if label.visible:
			label.text = tags[index]["words"]
			label.position = ((tags[index]["at"] as Vector2) + Vector2(16, -label.size.y - 6)).round()


func _on_sky_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask != 0:
		_stage.glance(event.relative)
	elif event is InputEventScreenDrag:
		_stage.glance(event.relative)
