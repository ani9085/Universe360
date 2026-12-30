extends PanelContainer
## 고른 곳을 알려 주는 종이. 내용은 지도(cosmos_view)가 정해서 준다.
## data: {title, subtitle, words, planets: [온도, 행성들], rows: [[이름, 문장]…], paid: 모자란 우표값을 우체국이 내는지, note, action: {words, call, off}, second: {words, call}, card: 행성 카드를 펴는 일, browse: bool}

signal browsed(step: int)

const Say := preload("res://src/core/say.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Touch := preload("res://src/ui/touch.gd")
const PlanetRow := preload("res://scenes/cosmos/planet_row.gd")
const Paid := preload("res://scenes/ui/postage_paid.gd")
const WIDE := 380.0
const MARGIN := 26

var _key := ""
var _action: Button


func _init() -> void:
	add_theme_stylebox_override("panel", Ui.paper_style("paper", MARGIN, 18))
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	add_to_group(Touch.FITS)
	refit()
	pivot_offset_ratio = Vector2(1, 0)
	visible = false


func refit() -> void:
	offset_right = -36 - Touch.side


## 윗변의 자리. 위쪽 임무 이름표의 높이가 바뀌면 따라 내려간다.
func set_top(top: float) -> void:
	offset_top = top
	offset_bottom = top


## 작은 화면에서는 아랫변(floor_)에 닿을 때까지 키운다
func fit(floor_: float) -> void:
	# 안내가 두 줄로 길어져도 아래쪽 물건 단추까지 뻗지 않는다.
	var limit := Touch.grow * (WIDE + MARGIN * 2.0) / maxf(size.x, 1.0)
	scale = Vector2.ONE * clampf((floor_ - offset_top) / maxf(size.y, 1.0), 0.8, minf(Touch.grow, limit))


func hide_card() -> void:
	visible = false
	_key = ""


func show_card(data: Dictionary) -> void:
	# 우체국 도움과 첫 방문 안내를 함께 읽을 때 폭부터 써서 글과 단추를 작게 줄이지 않는다.
	var wide := WIDE * Touch.grow if Touch.on and "\n" in str(data.get("note", "")) else WIDE
	var key := str([data.get("title"), data.get("subtitle"), data.get("words"), data.get("rows"), data.get("note"),
			data.get("action", {}).get("words"), data.get("action", {}).get("off"), data.get("second", {}).get("words"), wide])
	if key == _key:
		return
	var fresh: bool = _key.is_empty() or not _key.begins_with(str([data.get("title")]).trim_suffix("]"))
	_key = key
	Ui.clear(self)
	_action = null
	var column := Ui.column(0)
	column.custom_minimum_size.x = wide
	add_child(column)

	var head := Ui.row(4)
	var names := Ui.column(0)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.add_child(Ui.title(data["title"], Ui.TITLE if str(data["title"]).length() <= 9 else Ui.HEAD + 4))
	if not str(data.get("subtitle", "")).is_empty():
		names.add_child(Ui.text(data["subtitle"], Ui.SMALL, Ui.INK_SOFT))
	head.add_child(names)
	if data.get("browse", false):
		for step: int in [-1, 1]:
			var turn := Ui.icon_button("back" if step < 0 else "forward", Say.t("앞 목적지 (←)") if step < 0 else Say.t("다음 목적지 (→)"), func() -> void: browsed.emit(step))
			turn.focus_mode = Control.FOCUS_NONE
			turn.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			head.add_child(turn)
	column.add_child(head)
	if data.has("planets"):
		column.add_child(Ui.gap(14))
		var row: Control = PlanetRow.new().setup(data["planets"][0], data["planets"][1], wide)
		if data.has("pick"):
			row.pickable().picked.connect(data["pick"])
		column.add_child(row)
	if not str(data.get("words", "")).is_empty():
		column.add_child(Ui.gap(12))
		column.add_child(Ui.para(data["words"], wide))
	if not (data.get("rows", []) as Array).is_empty():
		column.add_child(Ui.gap(14))
		var broad := Ui.widest((data["rows"] as Array).map(func(entry: Array) -> String: return entry[0]), Ui.SMALL, 62.0)
		for entry: Array in data["rows"]:
			var line := Ui.row(14)
			var name_ := Ui.text(entry[0], Ui.SMALL, Ui.INK_SOFT)
			name_.custom_minimum_size.x = broad
			name_.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			line.add_child(name_)
			line.add_child(Ui.para(entry[1], wide - broad - 14.0, Ui.SMALL, Ui.INK))
			column.add_child(line)
			column.add_child(Ui.gap(6))
	if data.get("paid", false):
		column.add_child(Paid.new())
	if data.has("card"):
		column.add_child(Ui.gap(4))
		var more := Ui.link(Say.t("진짜 숫자가 적힌 카드 보기"), data["card"], Ui.SMALL)
		more.focus_mode = Control.FOCUS_NONE
		more.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		column.add_child(more)
	if not str(data.get("note", "")).is_empty():
		column.add_child(Ui.gap(8))
		column.add_child(Ui.para(data["note"], wide, Ui.SMALL, Ui.INK))
	if data.has("action"):
		column.add_child(Ui.gap(12))
		var act: Dictionary = data["action"]
		_action = Ui.action(act["words"], act["call"])
		_action.disabled = act.get("off", false)
		_action.focus_mode = Control.FOCUS_NONE
		if _action.disabled:
			_action.mouse_default_cursor_shape = Control.CURSOR_ARROW
		column.add_child(_action)
	if data.has("second"):
		column.add_child(Ui.gap(10))
		var other := Ui.button(data["second"]["words"], data["second"]["call"])
		other.focus_mode = Control.FOCUS_NONE
		column.add_child(other)
	visible = true
	_fit_right.call_deferred()
	if fresh and not Ui.Settings.value("calm"):
		column.modulate.a = 0.0
		column.create_tween().tween_property(column, "modulate:a", 1.0, 0.15)


## 긴 안내가 끝난 뒤에도 종이를 연료 로켓의 오른쪽에 맞춘다.
func _fit_right() -> void:
	reset_size()
	position.x = get_parent_area_size().x - 36.0 - Touch.side - size.x


## F 를 눌렀을 때: 빨간 단추를 누른 것과 같다.
func act() -> bool:
	if not visible or _action == null or _action.disabled:
		return false
	_action.pressed.emit()
	return true
