extends "res://scenes/ui/sheet.gd"
## 별자리 책. 스물다섯 별자리의 우표가 꽂혀 있고, 하나를 고르면 그 별들을 진짜로 찾아가는 편지 길을 떠난다.

const Stamp := preload("res://scenes/ui/stamp.gd")
const Trips := preload("res://src/content/star_trips.gd")
const Schema := preload("res://src/contracts/schema.gd")

const SLOT := Vector2(118, 134)
const SIDE := 420.0

var picked := ""
var _main: Node
var _slots: Dictionary = {}
var _detail: VBoxContainer


func setup_trips(main: Node, id: String = "") -> void:
	_main = main
	var trips: Dictionary = main.session.state()["trips"]
	var all: Array = Trips.all()
	setup(Say.t("별자리 책"), 1180, {"subtitle": Say.t("별자리의 별들은 저마다 거리가 달라요. 배를 타고 하나씩 찾아가 봐요. 지금까지 %d곳 가운데 %d곳을 다녀왔어요.") % [all.size(), trips.size()]})
	var line := Ui.row(44)
	body.add_child(line)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 4)
	line.add_child(grid)
	_detail = Ui.column(10)
	_detail.custom_minimum_size = Vector2(SIDE, 0)
	line.add_child(_detail)
	for made: Dictionary in all:
		grid.add_child(_slot(made, trips.has(made["id"])))
	if id.is_empty():
		for made: Dictionary in all:
			if not trips.has(made["id"]) and id.is_empty():
				id = made["id"]
	_show(id if not id.is_empty() else str(all[0]["id"]))
	Ui.focus(_slots[picked])


func _slot(made: Dictionary, been: bool) -> Button:
	var slot := Button.new()
	slot.custom_minimum_size = SLOT
	for state: String in ["normal", "hover", "pressed"]:
		slot.add_theme_stylebox_override(state, Ui.box(Ui.CLEAR if state == "normal" else Ui.PAPER_SHADE))
	slot.add_theme_stylebox_override("focus", Ui.outline(Ui.AIRBLUE, 0, 0, 3))
	slot.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	slot.tooltip_text = Trips.called(made)
	var stamp := Stamp.new()
	stamp.setup(Trips.stamp(made), 102, {"marked": been})
	stamp.position = Vector2(8, 8)
	slot.add_child(stamp)
	var id: String = made["id"]
	slot.focus_entered.connect(func() -> void: _show(id))
	slot.pressed.connect(func() -> void: _show(id))
	_slots[id] = slot
	return slot


func _show(id: String) -> void:
	if picked == id:
		return
	picked = id
	for key: String in _slots:
		(_slots[key] as Button).add_theme_stylebox_override("normal", Ui.outline(Ui.AIRBLUE, 0, 0, 3) if key == id else Ui.box(Ui.CLEAR))
	Ui.clear(_detail)
	var made := Trips.of(id)
	var stars := Trips.stars(made)
	stars.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["far"] < b["far"])
	var state: Dictionary = _main.session.state()
	var best: int = int(state["trips"].get(id, {}).get("best", 0))
	_detail.add_child(Ui.title(Trips.called(made), 34))
	_detail.add_child(Ui.para(str(made["note"]), SIDE))
	_detail.add_child(Ui.gap(4))
	for fact: Array in [[Say.t("들르는 별"), Say.t("%d개") % stars.size()], [Say.t("가장 가까운 별"), _far(stars[0])], [Say.t("가장 먼 별"), _far(stars[-1])]]:
		var row := Ui.row(12)
		row.add_child(Ui.text(fact[0], Ui.BODY, Ui.INK_SOFT))
		row.add_child(Ui.spring())
		row.add_child(Ui.text(fact[1], Ui.BODY, Ui.INK, true))
		_detail.add_child(row)
	var marks := Control.new()
	marks.custom_minimum_size = Vector2(SIDE, 44)
	marks.tooltip_text = Say.t("별 세 개 가운데 %d개") % best
	marks.draw.connect(func() -> void:
		for slot: int in range(3):
			var points := Stamp.star_points(Vector2(18 + slot * 44, 24), 17.0)
			if slot < best:
				marks.draw_colored_polygon(points, Ui.STAR)
			points.append(points[0])
			marks.draw_polyline(points, Ui.STAR_DEEP if slot < best else Ui.PAPER_EDGE, 2.0, true)
	)
	_detail.add_child(marks)
	if state["ship"]["mode"] == Schema.FLIGHT:
		_detail.add_child(Ui.para(Say.t("다른 곳으로 가는 중이에요. 도착하면 떠날 수 있어요."), SIDE, Ui.BODY, Ui.INK_SOFT))
		return
	var go := Ui.action(Say.t("편지 싣고 떠나기"), func() -> void: _main.fly_trip(id), 24)
	go.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_detail.add_child(go)


static func _far(star: Dictionary) -> String:
	var name: String = star["name"]
	return Trips.far_words(star["far"]) if name.is_empty() else "%s, %s" % [name, Trips.far_words(star["far"])]
