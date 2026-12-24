extends Control
## 문명 현황: 연구 진행, 기지별 재고·생산·전력·시설, 탐사 기록, 최근 활동.
## 어느 화면에서든 열 수 있고, 떠나 있는 기지의 자율 운영도 여기서 켜고 끈다.

signal autopilot_requested(colony_id: String, enabled: bool)
signal closed

const Ui := preload("res://src/ui/ui_kit.gd")
const Schema := preload("res://src/contracts/schema.gd")
const Colony := preload("res://src/colony/colony.gd")

const REFRESH_INTERVAL := 0.5

var _session: RefCounted
var _content: VBoxContainer
var _dirty := true
var _cooldown := 0.0


func setup(session: RefCounted) -> void:
	_session = session
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var shade := ColorRect.new()
	shade.color = Color(0.0, 0.01, 0.03, 0.6)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	var frame := Ui.panel(Ui.box(Ui.PANEL_SOLID, 12, 26, Ui.ACCENT))
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.offset_left = 170
	frame.offset_right = -170
	frame.offset_top = 100
	frame.offset_bottom = -70
	add_child(frame)
	var column := Ui.vbox(14)
	frame.add_child(column)
	var header := Ui.hbox(16)
	header.add_child(Ui.label("문명 현황", 34, Color.WHITE))
	header.add_child(Ui.spacer())
	header.add_child(Ui.button("닫기 (C)", func() -> void: close(), 20))
	column.add_child(header)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_content = Ui.vbox(16)
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_content)


func toggle() -> void:
	if visible:
		close()
	else:
		visible = true
		_dirty = true
		_cooldown = 0.0


func close() -> void:
	if visible:
		visible = false
		closed.emit()


func mark_dirty() -> void:
	_dirty = true


func _process(delta: float) -> void:
	if not visible or _session == null:
		return
	_cooldown -= delta
	if _dirty and _cooldown <= 0.0:
		_dirty = false
		_cooldown = REFRESH_INTERVAL
		_rebuild(_session.state())


func _rebuild(state: Dictionary) -> void:
	Ui.clear(_content)
	_content.add_child(_mission_section(state))
	_content.add_child(_research_section(state))
	var colonies: Dictionary = state["colonies"]
	if colonies.is_empty():
		_content.add_child(Ui.paragraph(
				"아직 기지가 없습니다. 달이나 화성에 착륙하면 그곳에 기지 터가 생깁니다. "
				+ "기지를 세우면 플레이어가 떠나 있어도 생산이 계속됩니다.", 20, Ui.DIM))
	else:
		var colony_ids: Array = colonies.keys()
		colony_ids.sort()
		for colony_id: String in colony_ids:
			_content.add_child(_colony_section(state, colony_id))
	_content.add_child(_discovery_section(state))
	_content.add_child(_log_section(state))


func _mission_section(state: Dictionary) -> Control:
	var section := Ui.panel(Ui.box(Color(0.1, 0.08, 0.2, 0.9), 12, 16, Ui.WARM))
	var column := Ui.vbox(6)
	section.add_child(column)
	var progress: Dictionary = _session.missions.progress(state)
	column.add_child(Ui.label("임무 수첩  ★ %d / %d" % [progress["done"], progress["total"]], 24, Ui.WARM))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 30)
	grid.add_theme_constant_override("v_separation", 4)
	var next_shown := false
	for mission: Dictionary in _session.missions.list(state):
		var done: bool = mission["done"]
		var color: Color = Ui.GOOD if done else Ui.DIM
		var mark := "★" if done else "☆"
		if not done and not next_shown:
			next_shown = true
			color = Color.WHITE
			mark = "▶"
		var title := Ui.label("%s  %s" % [mark, mission["title"]], 19, color)
		title.custom_minimum_size.x = 420
		grid.add_child(title)
	column.add_child(grid)
	return section


func _research_section(state: Dictionary) -> Control:
	var section := Ui.panel(Ui.box(Color(0.06, 0.09, 0.16, 0.9), 8, 16, Ui.LINE))
	var column := Ui.vbox(8)
	section.add_child(column)
	var research: int = int(state["research"])
	column.add_child(Ui.label("연구  %d" % research, 24, Ui.ACCENT))
	var unlocked: Array = _session.balance.unlocked(research)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 6)
	for upgrade: Dictionary in _session.balance.upgrades():
		var done: bool = upgrade["id"] in unlocked
		var title := Ui.label("%s  %s  (연구 %d)" % ["✔" if done else "○", upgrade["name"], int(upgrade["research"])],
				19, Ui.GOOD if done else Ui.TEXT)
		title.custom_minimum_size.x = 330
		grid.add_child(title)
		grid.add_child(Ui.label(upgrade["effect"], 18, Ui.DIM))
	column.add_child(grid)
	var next: Dictionary = _session.balance.next_upgrade(research)
	if not next.is_empty():
		column.add_child(Ui.bar(float(next["research"]), float(research), Ui.ACCENT, 12.0))
	return section


func _colony_section(state: Dictionary, colony_id: String) -> Control:
	var colony: Dictionary = state["colonies"][colony_id]
	var report: Dictionary = _session.colony.evaluate(state, colony_id)
	var section := Ui.panel(Ui.box(Color(0.06, 0.09, 0.16, 0.9), 8, 16, Ui.LINE))
	var column := Ui.vbox(8)
	section.add_child(column)

	var header := Ui.hbox(14)
	header.add_child(Ui.label(_session.colony.colony_name(colony_id), 24, Color.WHITE))
	header.add_child(Ui.label(report["stage_name"], 19, Ui.WARM))
	var here: bool = state["ship"]["mode"] == Schema.SURFACE and state["ship"]["body_id"] == colony["body_id"]
	header.add_child(Ui.label("현재 위치" if here else "원격 — 떠나 있어도 생산 중", 17, Ui.GOOD if here else Ui.DIM))
	header.add_child(Ui.spacer())
	var unlocked: bool = _session.governor.is_unlocked(state)
	var autopilot := CheckButton.new()
	autopilot.text = "자율 운영"
	autopilot.focus_mode = Control.FOCUS_NONE
	autopilot.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	autopilot.button_pressed = colony.get("autopilot", false)
	autopilot.disabled = not unlocked
	autopilot.add_theme_font_size_override("font_size", 20)
	autopilot.tooltip_text = "기지가 재고를 써서 스스로 시설을 늘립니다." if unlocked \
			else "연구 %d '자율 건설'을 해금하면 쓸 수 있습니다." % _session.balance.upgrade_research("autonomous_construction")
	autopilot.toggled.connect(func(pressed: bool) -> void: autopilot_requested.emit(colony_id, pressed))
	header.add_child(autopilot)
	column.add_child(header)
	var planet: Dictionary = _session.balance.planet(colony["body_id"])
	var star_count: int = int(colony.get("stars", 0))
	column.add_child(Ui.paragraph("%s — %s" % [planet.get("title", ""), planet.get("trait", "")], 17, Ui.DIM))
	column.add_child(Ui.label("%s 친구 %d/%d  ·  소원 %s  ·  문화교류 %s  ·  %s %d/%d" % [
			_session.balance.native_name(colony["body_id"]), colony["friends"].size(), _session.balance.native_count(),
			"들어줌 ♥" if colony.get("helped", false) else "아직", "★".repeat(star_count) + "☆".repeat(3 - star_count),
			planet.get("treasure", "보물"), colony.get("found", []).size(), _session.balance.treasure_count()], 18, Color(1.0, 0.75, 0.85)))

	var stock := Ui.hbox(18)
	stock.add_child(Ui.label("재고 %d / %d" % [report["used"], report["capacity"]], 19, Ui.TEXT))
	for resource: String in Schema.RESOURCES:
		var amount: int = Schema.amount(colony["inventory"], resource)
		var rate: int = int(report["rates"].get(resource, 0))
		if amount == 0 and rate == 0:
			continue
		var text := "%s %d" % [Schema.resource_name(resource), amount]
		if rate != 0:
			text += " (%+d/초)" % rate
		stock.add_child(Ui.label(text, 19, Ui.resource_color(resource)))
	column.add_child(stock)

	var power_color: Color = Ui.GOOD if int(report["power_supply"]) >= int(report["power_demand"]) else Ui.BAD
	var facts := Ui.hbox(22)
	facts.add_child(Ui.label("전력 %d / %d (수요 %d)" % [report["power_used"], report["power_supply"], report["power_demand"]], 19, power_color))
	facts.add_child(Ui.label("연구 기여 %d (%+d/초)" % [int(colony["research"]), int(report["research_rate"])], 19, Ui.ACCENT))
	var remaining := {}
	for deposit: Dictionary in colony["deposits"]:
		remaining[deposit["resource"]] = int(remaining.get(deposit["resource"], 0)) + int(deposit["remaining"])
	var deposits: Array = []
	for resource: String in Schema.DEPOSIT_RESOURCES:
		if remaining.has(resource):
			deposits.append("%s %s" % [Schema.resource_name(resource), Ui.thousands(remaining[resource])])
	facts.add_child(Ui.label("매장량  " + " · ".join(deposits), 19, Ui.DIM))
	column.add_child(facts)

	var buildings: Array = []
	for type: String in _session.balance.build_menu():
		var count: int = int(report["counts"].get(type, 0))
		if count > 0:
			buildings.append("%s %d" % [_session.balance.building_name(type), count])
	var building_text := "시설 없음 — 착륙해서 건설하세요." if buildings.is_empty() else "시설 %d곳:  %s" % [
			colony["buildings"].size(), " · ".join(buildings)]
	column.add_child(Ui.label(building_text, 19, Ui.TEXT))

	var stopped: Dictionary = report["stopped"]
	if stopped.is_empty():
		if not colony["buildings"].is_empty():
			column.add_child(Ui.label("모든 시설 가동 중", 18, Ui.GOOD))
	else:
		var reasons: Array = []
		for reason: String in stopped:
			reasons.append("%s %d곳" % [Colony.reason_text(reason), int(stopped[reason])])
		var serious: bool = stopped.has("NO_POWER") or stopped.has("NO_INPUT") or stopped.has("STORAGE_FULL") \
				or stopped.has("DEPOSIT_EMPTY")
		column.add_child(Ui.label("멈춘 시설:  " + " · ".join(reasons), 18, Ui.BAD if serious else Ui.WARM))
	var advice: Array = _session.advisor.recommend(state, colony_id)
	if not advice.is_empty():
		var top: Dictionary = advice[0]
		var suffix := "" if top["affordable"] else "  (자재 부족: %s)" % Colony.format_cost(top["shortage"])
		column.add_child(Ui.label("추천: %s — %s%s" % [top["name"], top["reason"], suffix], 18, Ui.ACCENT))
	return section


func _discovery_section(state: Dictionary) -> Control:
	var names: Array = []
	for body_id: String in state["discovered"]:
		names.append(_session.catalog.short_name(body_id))
	return Ui.paragraph("방문한 천체:  %s" % " · ".join(names), 19, Ui.TEXT)


func _log_section(state: Dictionary) -> Control:
	var column := Ui.vbox(4)
	column.add_child(Ui.label("최근 활동", 22, Color.WHITE))
	var entries: Array = state["log"]
	if entries.is_empty():
		column.add_child(Ui.label("아직 기록이 없습니다.", 18, Ui.DIM))
	var shown := 0
	for index: int in range(entries.size() - 1, -1, -1):
		if shown >= 12:
			break
		var entry: Dictionary = entries[index]
		column.add_child(Ui.paragraph("T+%d  %s" % [int(entry["tick"]), entry["text"]], 18, Ui.DIM))
		shown += 1
	return column
