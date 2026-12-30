extends Button
## 땅 위에 떠 있는 목표 쪽지. 목표로 꽂아 둔 곳의 이름과, 거기까지 갈 연료를 모은 만큼 찬 우표 칸이 있다.
## 누르면 회전대에서 그 엽서의 뒷면(가는 길)이 펼쳐진다.

const Ui := preload("res://src/ui/ui_kit.gd")
const Say := preload("res://src/core/say.gd")
const CardRack := preload("res://scenes/ui/card_rack.gd")
const Way := preload("res://src/navigation/way.gd")
const Goal := preload("res://src/navigation/goal.gd")
const Own := preload("res://src/content/own_world.gd")
const WayCells := preload("res://scenes/ui/way_cells.gd")
const Schema := preload("res://src/contracts/schema.gd")

const WIDE := 492.0
const HIGH := 58.0
const CELL := Vector2(20, 24)
const GAP := 4.0
const SIDE := 16.0

var id := ""                      ## 지금 목표로 꽂은 곳
var _words := ""
var _cells := 0
var _ready_to_go := false
var _seen := ""


func setup(callback: Callable) -> Button:
	custom_minimum_size = Vector2(WIDE, HIGH)
	size_flags_horizontal = Control.SIZE_SHRINK_END
	focus_mode = Control.FOCUS_NONE
	visible = false
	Ui._plain(self)
	pressed.connect(callback)
	return self


## 값이 달라진 때에만 다시 셈한다. shown: 이 화면에서 보여 줄지
func refresh(session: RefCounted, state: Dictionary, shown: bool) -> void:
	id = Goal.of(state)
	visible = shown and not id.is_empty()
	if not visible:
		return
	var ship: Dictionary = state["ship"]
	var key := "%s|%s|%d|%d|%s" % [id, ship["body_id"], int(ship["fuel"]), int(session.balance.fuel_capacity_for(state)), Say.tongue]
	if key == _seen:
		return
	_seen = key
	var way := Way.of(session, id)
	_cells = Way.cells(way)
	_ready_to_go = way["step"] == "ready"
	var name_ := Own.name_of(state["home"]) if Own.is_own(id) and not state["home"].is_empty() else str(session.catalog.short_name(id))
	_words = Say.tight(Say.t("목표: %s") % name_)
	tooltip_text = Say.t("가는 길 보기")
	queue_redraw()


func _draw() -> void:
	var middle := size.y * 0.5 - 1.0
	CardRack.pin(self, Vector2(SIDE + 11.0, middle - 1.0), 1.5)
	var from := SIDE + 34.0
	var right := size.x - SIDE
	if _ready_to_go:
		var now := Say.t("떠날 수 있어요")
		var bold := Ui.font("bold")
		var wide := bold.get_string_size(now, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL).x
		right -= wide
		draw_string(bold, Vector2(right, middle + 6.5), now, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL, Ui.AIRBLUE)
		right -= CELL.x + 10.0
		WayCells.cell(self, Rect2(Vector2(right, middle - CELL.y * 0.5), CELL), true)
	else:
		right -= CELL.x * Way.CELLS + GAP * (Way.CELLS - 1)
		for index: int in range(Way.CELLS):
			WayCells.cell(self, Rect2(Vector2(right + index * (CELL.x + GAP), middle - CELL.y * 0.5), CELL), index < _cells)
	var room := right - from - 14.0
	var high := Ui.fitted(_words, "bold", Ui.SMALL, room)
	draw_string(Ui.font("bold"), Vector2(from, middle + high * 0.36), _words, HORIZONTAL_ALIGNMENT_LEFT, room, high, Ui.INK)
