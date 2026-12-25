extends Control
## 별자리 편지 길의 종이: 아래쪽 별 이름표, 별가루 셈, 다 돌고 난 다음의 옆모습과 소인.
## 무대(trip_stage.gd)를 매 프레임 움직이고, 끝나면 TRIP 명령을 한 번 보낸다.

const Say := preload("res://src/core/say.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Settings := preload("res://src/ui/settings.gd")
const Stage := preload("res://scenes/cosmos/trip_stage.gd")
const Trips := preload("res://src/content/star_trips.gd")
const Gauge := preload("res://scenes/ui/gauge.gd")
const Stamp := preload("res://scenes/ui/stamp.gd")

signal left(again: bool)              ## 여행을 마치거나 그만두었다. again: 같은 길을 다시

const WIDE := 860.0
const TUNE := [523.3, 587.3, 659.3, 784.0, 880.0, 1046.5, 1174.7, 1318.5]

var closable := true
var quiet_toasts := true
var stage: Node3D
var earned := 0
var _main: Node
var _id := ""
var _year := 2027
var _paper: PanelContainer
var _name: Label
var _count: Label
var _dust: Label
var _words: Label
var _gauge: Control
var _fast: Button
var _fast_on := false
var _menu: Control
var _tags: Control
var _note := 0
var _done := false


func setup_trip(main: Node, made: Node3D, id: String) -> Control:
	_main = main
	stage = made
	_id = id
	_year = int(Time.get_date_dict_from_system()["year"])
	Ui.full(self, false)
	mouse_filter = Control.MOUSE_FILTER_PASS
	_tags = Ui.full(Control.new())
	add_child(_tags)
	stage.reached.connect(_on_reached)
	stage.caught.connect(_on_caught)
	stage.arrived_all.connect(_on_arrived)
	_build_paper()
	return self


func _build_paper() -> void:
	_paper = Ui.paper(30, 18)
	_paper.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_paper.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_paper.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_paper.offset_bottom = -40
	add_child(_paper)
	var column := Ui.column(10)
	column.custom_minimum_size.x = WIDE
	_paper.add_child(column)
	var top := Ui.row(18)
	column.add_child(top)
	_name = Ui.title(Say.t("%s 편지 길") % Trips.called(stage.made), 30)
	top.add_child(_name)
	_count = Ui.text("", Ui.SMALL, Ui.INK_SOFT)
	_count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_count)
	top.add_child(Ui.spring())
	var pinch := Ui.row(6)
	pinch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pinch.add_child(Ui.icon("star", 22, Ui.STAR_DEEP))
	_dust = Ui.text("0", Ui.BODY, Ui.INK, true)
	pinch.add_child(_dust)
	top.add_child(pinch)
	_fast = Ui.button(Say.t("빨리 날기"), _toggle_fast, Ui.SMALL)
	_fast.focus_mode = Control.FOCUS_NONE
	top.add_child(_fast)
	_gauge = Gauge.new().setup(Ui.AIRBLUE, 8)
	column.add_child(_gauge)
	_words = Ui.para(Say.t("별을 차례로 지나며 고리마다 소인을 찍어요. 화살표 글쇠나 W A S D로 움직여 금빛 별가루를 모아 보세요. Space를 누르고 있으면 빨리 날아요."), WIDE)
	_words.custom_minimum_size.y = 68
	column.add_child(_words)
	_show_count()


func _show_count() -> void:
	if stage.mode != "fly":
		return
	_count.text = Say.t("별 %d / %d") % [mini(stage.leg + 1, stage.order.size()), stage.order.size()]
	_dust.text = "%d / %d" % [stage.dust_caught, stage.dust_total()]


# ───────────────────────── 날아가는 동안 ─────────────────────────

func _process(delta: float) -> void:
	if not is_instance_valid(stage) or not stage.is_inside_tree():
		return
	var hovered := get_viewport().gui_get_hovered_control()
	stage.hand_free = hovered == null or hovered == self
	stage.fast = _fast_on or (Input.is_physical_key_pressed(KEY_SPACE) and stage.mode == "fly")
	stage.update(delta)
	if stage.mode == "fly":
		_gauge.show_value(stage.progress())
	var tags: Array = stage.tags()
	while _tags.get_child_count() < tags.size():
		_tags.add_child(Ui.sticker(Ui.text("", Ui.BODY, Ui.PAPER, true), 10))
	var taken: Array = []
	for index: int in range(_tags.get_child_count()):
		var label: Label = _tags.get_child(index)
		label.visible = index < tags.size() and _menu == null
		if label.visible:
			label.text = tags[index]["words"]
			var at: Vector2 = (tags[index]["at"] as Vector2) + Vector2(8, -label.size.y - 2)
			at.x = clampf(at.x, 24.0, size.x - label.size.x - 24.0)
			for area: Rect2 in taken:
				if area.intersects(Rect2(at, label.size)):
					at.y = area.end.y + 14.0        # 이름이 겹치면 아래쪽으로 비켜 적는다
			label.position = at.round()
			taken.append(Rect2(label.position, label.size))


func _toggle_fast() -> void:
	_fast_on = not _fast_on
	_fast.text = Say.t("천천히 날기") if _fast_on else Say.t("빨리 날기")


func _on_caught(_total: int) -> void:
	if stage.mode != "fly":
		return
	Sfx.note(TUNE[_note % TUNE.size()], 0.45, 0.42)
	_note += 1
	_show_count()


func _on_reached(step: int) -> void:
	var star: Dictionary = stage.stars[stage.order[step]]
	_name.text = Trips.title(star)
	_words.text = Ui.keep(Trips.lines_of(star, _year))
	_words.modulate.a = 0.0
	_words.create_tween().tween_property(_words, "modulate:a", 1.0, 0.2)
	Sfx.play("stamp")
	_note = 0
	_show_count.call_deferred()


# ───────────────────────── 옆에서 보기 → 지구에서 보기 → 소인 ─────────────────────────

func _on_arrived() -> void:
	await get_tree().create_timer(2.4 if not stage.auto else 0.4).timeout
	if not is_inside_tree() or _done:
		return
	stage.show_side()
	_fast_on = false
	var ends: Array = stage.ends()
	_turn_page(Say.t("옆에서 본 %s") % Trips.called(stage.made), Say.t("하늘에서는 나란해 보여도 앞뒤로 이만큼 떨어져 있어요. 가장 가까운 %s까지는 %s, 가장 먼 %s까지는 %s이에요.") % [
			_called(ends[0]), Trips.far_words(ends[0]["far"]), _called(ends[1]), Trips.far_words(ends[1]["far"])], Say.t("태양에서 바라보기"), _go_home)


static func _called(star: Dictionary) -> String:
	return star["name"] if not star["name"].is_empty() else Say.named(Say.t("이름 없는 별"))


func _go_home() -> void:
	stage.show_home()
	Sfx.play("whoosh", 0.6)
	_turn_page(Say.t("태양에서 본 %s") % Trips.called(stage.made), Say.t("우리가 있는 곳에서 보면 멀고 가까운 별이 한 장에 겹쳐서 낯익은 모양이 돼요. 별자리는 우리 자리에서만 보이는 그림이에요."),
			Say.t("편지 부치기"), _post)


## 아래 종이를 읽을거리와 단추 하나로 바꾼다.
func _turn_page(title: String, words: String, act: String, callback: Callable) -> void:
	Ui.clear(_paper)
	var column := Ui.column(14)
	column.custom_minimum_size.x = WIDE
	_paper.add_child(column)
	column.add_child(Ui.title(title, 30))
	column.add_child(Ui.para(words, WIDE))
	var button := Ui.action(act, callback)
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_child(button)
	Ui.focus(button)
	Ui.enter(column)


func stars_earned() -> int:
	var share: float = stage.dust_caught / float(maxi(stage.dust_total(), 1))
	return 3 if share >= 0.8 else (2 if share >= 0.5 else 1)


func _post() -> void:
	if _done:
		return
	_done = true
	earned = stars_earned()
	var before: int = _main.session.state()["ship"]["fuel"]
	var result: Dictionary = _main.session.dispatch({"type": "TRIP", "trip_id": _id, "stars": earned})
	var gained: int = int(_main.session.state()["ship"]["fuel"]) - before
	Sfx.play("mission")
	Ui.clear(_paper)
	var line := Ui.row(34)
	line.custom_minimum_size.x = WIDE
	_paper.add_child(line)
	line.add_child(Stamp.new().setup(Trips.stamp(stage.made), 190, {"marked": true}))
	var column := Ui.column(12)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(column)
	column.add_child(Ui.title(Say.t("%s 편지 길을 다녀왔어요") % Trips.called(stage.made), 30))
	var marks := Control.new()
	marks.custom_minimum_size = Vector2(150, 40)
	marks.draw.connect(func() -> void:
		for slot: int in range(3):
			var points := Stamp.star_points(Vector2(20 + slot * 46, 20), 18.0)
			if slot < earned:
				marks.draw_colored_polygon(points, Ui.STAR)
			points.append(points[0])
			marks.draw_polyline(points, Ui.STAR_DEEP if slot < earned else Ui.PAPER_EDGE, 2.0, true)
	)
	column.add_child(marks)
	var told := Say.t("별가루를 %d개 모았어요.") % stage.dust_caught
	if not result["ok"]:
		told = str(result["message"])
	elif gained > 0:
		told += Say.t(" 연료를 %d만큼 채웠어요.") % gained
	else:
		told += Say.t(" 연료 탱크는 이미 가득 차 있어요.")
	column.add_child(Ui.para(told + " " + str(stage.made["note"]), WIDE - 240.0))
	var acts := Ui.row(16)
	var next := Ui.action(Say.t("다른 별자리 고르기"), func() -> void: left.emit(false))
	acts.add_child(next)
	acts.add_child(Ui.button(Say.t("다시 날기"), func() -> void: left.emit(true)))
	column.add_child(acts)
	Ui.focus(next)
	Ui.enter(line)


# ───────────────────────── 멈추기 ─────────────────────────

## Esc. 날아가는 중이면 먼저 멈추고 묻는다. 끝난 다음에는 바로 나간다.
func close() -> void:
	if _done:
		left.emit(false)
		return
	if _menu != null:
		_resume()
		return
	stage.paused = true
	_menu = Ui.full(Control.new(), false)
	var veil := ColorRect.new()
	veil.color = Color(Ui.NIGHT, 0.5)
	Ui.full(veil)
	_menu.add_child(veil)
	var paper := Ui.paper(40, 30)
	paper.set_anchors_preset(Control.PRESET_CENTER)
	paper.grow_horizontal = Control.GROW_DIRECTION_BOTH
	paper.grow_vertical = Control.GROW_DIRECTION_BOTH
	_menu.add_child(paper)
	var column := Ui.column(16)
	paper.add_child(column)
	column.add_child(Ui.title(Say.t("잠깐 쉬는 중이에요")))
	column.add_child(Ui.para(Say.t("지금 그만두면 이 길은 처음부터 다시 날아야 해요."), 440))
	var acts := Ui.row(16)
	var go := Ui.action(Say.t("이어서 날기"), _resume)
	acts.add_child(go)
	acts.add_child(Ui.button(Say.t("여행 그만하기"), func() -> void: left.emit(false)))
	column.add_child(acts)
	add_child(_menu)
	Ui.focus(go)
	Sfx.play("open", 0.5)


func _resume() -> void:
	_menu.queue_free()
	_menu = null
	stage.paused = false
