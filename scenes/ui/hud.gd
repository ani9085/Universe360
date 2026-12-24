extends PanelContainer
## 상단 상태 표시줄: 게임 시각, 위치, 배속, 연료, 화물, 연구.

signal speed_requested(speed: int)
signal pause_requested(paused: bool)
signal civilization_requested
signal menu_requested

const Ui := preload("res://src/ui/ui_kit.gd")
const Schema := preload("res://src/contracts/schema.gd")

var _session: RefCounted
var _date: Label
var _place: Label
var _fuel_bar: ProgressBar
var _fuel_text: Label
var _fuel_box: Control
var _cargo_bar: ProgressBar
var _cargo_text: Label
var _cargo_box: Control
var _research_bar: ProgressBar
var _research_text: Label
var _research_box: Control
var _pause_button: Button
var _speed_buttons: Dictionary = {}


func setup(session: RefCounted) -> void:
	_session = session
	add_theme_stylebox_override("panel", Ui.box(Ui.PANEL, 0, 18, Ui.LINE, 8))
	set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	var line := Ui.hbox(22)
	add_child(line)

	var clock := Ui.vbox(0)
	clock.custom_minimum_size.x = 330
	_date = Ui.label("", 22, Ui.TEXT)
	_place = Ui.label("", 18, Ui.ACCENT)
	clock.add_child(_date)
	clock.add_child(_place)
	line.add_child(clock)

	var speeds := Ui.hbox(6)
	_pause_button = Ui.button("일시정지", func() -> void: pause_requested.emit(not _session.state()["paused"]), 18)
	_pause_button.tooltip_text = "게임 시간을 멈춥니다 (P)"
	_pause_button.custom_minimum_size.x = 104
	speeds.add_child(_pause_button)
	for speed: int in Schema.SPEEDS:
		var chosen := speed
		var speed_button := Ui.button("%d×" % speed, func() -> void: speed_requested.emit(chosen), 18)
		speed_button.custom_minimum_size.x = 58
		speed_button.tooltip_text = "게임 배속 %d× (숫자 키 %d)" % [speed, Schema.SPEEDS.find(speed) + 1]
		_speed_buttons[speed] = speed_button
		speeds.add_child(speed_button)
	line.add_child(speeds)
	line.add_child(Ui.spacer())

	var fuel := _gauge("연료", Ui.GOOD)
	_fuel_box = fuel[0]
	_fuel_bar = fuel[1]
	_fuel_text = fuel[2]
	line.add_child(fuel[0])
	var cargo := _gauge("화물", Ui.WARM)
	_cargo_box = cargo[0]
	_cargo_bar = cargo[1]
	_cargo_text = cargo[2]
	line.add_child(cargo[0])
	var research := _gauge("연구", Ui.ACCENT)
	_research_box = research[0]
	_research_bar = research[1]
	_research_text = research[2]
	line.add_child(research[0])

	var civilization := Ui.button("문명 현황", func() -> void: civilization_requested.emit(), 18)
	civilization.tooltip_text = "기지별 재고·생산·연구를 봅니다 (C)"
	line.add_child(civilization)
	var menu := Ui.button("메뉴", func() -> void: menu_requested.emit(), 18)
	menu.tooltip_text = "저장·불러오기·옵션 (Esc)"
	line.add_child(menu)


func refresh(state: Dictionary) -> void:
	if _session == null:
		return
	var ship: Dictionary = state["ship"]
	_date.text = "%s  ·  T+%d" % [_session.date_text(), int(state["tick"])]
	_place.text = _place_text(ship)
	var fuel_capacity: int = _session.balance.fuel_capacity_for(state)
	var stars := 0
	for colony: Dictionary in state["colonies"].values():
		stars += int(colony.get("stars", 0))
	_fuel_bar.max_value = fuel_capacity
	_fuel_bar.value = ship["fuel"]
	_fuel_text.text = "연료 %d / %d  ★%d" % [ship["fuel"], fuel_capacity, stars]
	_fuel_box.tooltip_text = "행성 친구들과 문화교류를 하면 연료가 차요.\n별을 모으면 연료 탱크가 커져서 더 먼 행성까지 갈 수 있어요."
	var cargo: Dictionary = ship["cargo"]
	var cargo_capacity: int = _session.balance.cargo_capacity()
	var used: int = Schema.total(cargo)
	_cargo_bar.max_value = cargo_capacity
	_cargo_bar.value = used
	_cargo_text.text = "화물 %d / %d" % [used, cargo_capacity]
	var lines: Array = []
	for resource: String in Schema.CARGO_RESOURCES:
		if int(cargo.get(resource, 0)) > 0:
			lines.append("%s %d" % [Schema.resource_name(resource), int(cargo[resource])])
	_cargo_box.tooltip_text = "우주선 화물칸\n" + ("\n".join(lines) if not lines.is_empty() else "비어 있음")
	var research: int = int(state["research"])
	var next: Dictionary = _session.balance.next_upgrade(research)
	if next.is_empty():
		_research_bar.max_value = 1
		_research_bar.value = 1
		_research_text.text = "연구 %d · 모두 해금" % research
		_research_box.tooltip_text = "모든 기술을 해금했습니다."
	else:
		_research_bar.max_value = int(next["research"])
		_research_bar.value = research
		_research_text.text = "연구 %d / %d" % [research, int(next["research"])]
		_research_box.tooltip_text = "다음 해금: %s (연구 %d)\n%s" % [next["name"], int(next["research"]), next["effect"]]
	var paused: bool = state["paused"]
	_pause_button.text = "▶ 재개" if paused else "일시정지"
	_pause_button.add_theme_color_override("font_color", Ui.WARM if paused else Ui.TEXT)
	for speed: int in _speed_buttons:
		var active: bool = int(state["speed"]) == speed and not paused
		var speed_button: Button = _speed_buttons[speed]
		speed_button.add_theme_color_override("font_color", Ui.ACCENT if int(state["speed"]) == speed else Ui.DIM)
		speed_button.add_theme_stylebox_override("normal",
				Ui.box(Ui.BUTTON_PRESSED if active else Ui.BUTTON, 7, 12, Ui.ACCENT if active else Ui.LINE, 8))


func _place_text(ship: Dictionary) -> String:
	var catalog: RefCounted = _session.catalog
	match ship["mode"]:
		Schema.FLIGHT:
			return "%s → %s 비행 중 · 도착까지 %d초" % [
					catalog.short_name(str(ship["origin_id"])) if ship["origin_id"] != null else "?",
					catalog.short_name(str(ship["destination_id"])), int(ship["travel_ticks_remaining"])]
		Schema.SURFACE:
			return "%s 표면 · 기지" % catalog.short_name(ship["body_id"])
	return "%s 궤도" % catalog.short_name(ship["body_id"])


func _gauge(title: String, color: Color) -> Array:
	var column := Ui.vbox(3)
	column.custom_minimum_size.x = 168
	column.mouse_filter = Control.MOUSE_FILTER_STOP
	var text := Ui.label(title, 17, Ui.TEXT)
	var gauge := Ui.bar(1.0, 0.0, color, 10.0)
	column.add_child(text)
	column.add_child(gauge)
	return [column, gauge, text]
