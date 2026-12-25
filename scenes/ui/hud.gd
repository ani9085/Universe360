extends Control
## 땅과 지도 위에 늘 떠 있는 이름표들. 왼쪽 위 여기가 어디이고 얼마나 친한지, 오른쪽 위 지금 전할 편지와 연료,
## 아래 가운데 지금 할 수 있는 일(F), 오른쪽 아래 지도·우표첩·기지·메뉴.

const Say := preload("res://src/core/say.gd")
const Schema := preload("res://src/contracts/schema.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Icons := preload("res://src/ui/icons.gd")
const Gauge := preload("res://scenes/ui/gauge.gd")
const Settings := preload("res://src/ui/settings.gd")

const HUNT: Array = ["차가워요", "미지근해요", "따뜻해요", "뜨거워요", "바로 여기예요!"]      ## 보물까지의 거리를 온도로

var _session: RefCounted
var _main: Node
var _place: PanelContainer
var _place_name: Label
var _place_title: Label
var _bond_name: Label
var _bond_count: Label
var _bond_gauge: Control
var _task: PanelContainer
var _task_title: Label
var _task_hint: Label
var _fuel_count: Label
var _fuel_gauge: Control
var _fuel_need: Label
var _prompt: PanelContainer
var _prompt_text: Label
var _help: PanelContainer
var _tools: HBoxContainer
var _hunt: PanelContainer
var _hunt_word: Label
var _hunt_tube: Control
var _hunt_step := -1
var _stamp_badge: Label
var _album_badge: Label
var _album_tool: Button
var _stamps_tool: Button
var _base_tool: Button
var _map_tool: Button
var _trips_tool: Button
var _planets_tool: Button
var _dueling := false              ## 깃발 대결 중. 편지·연료 이름표와 여행 단추를 치운다
var _kind := ""
var _task_key := ""
var _shown_fuel := -1.0


func setup(session: RefCounted, main: Node) -> void:
	_session = session
	_main = main
	Ui.full(self)
	_build_place()
	_build_task()
	_build_prompt()
	_build_tools()
	_build_hunt()


func _build_place() -> void:
	_place = Ui.paper(26, 16)
	_place.position = Vector2(36, 32)
	_place.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_place)
	var column := Ui.column(2)
	column.custom_minimum_size.x = 270
	_place.add_child(column)
	_place_name = Ui.title("", 44)
	column.add_child(_place_name)
	_place_title = Ui.text("", Ui.SMALL, Ui.INK_SOFT)
	column.add_child(_place_title)
	column.add_child(Ui.gap(10))
	var line := Ui.row(8)
	line.add_child(Ui.icon("bond_full", 22, Ui.STAR_DEEP))
	_bond_name = Ui.text("", Ui.BODY, Ui.INK, true)
	line.add_child(_bond_name)
	line.add_child(Ui.spring())
	_bond_count = Ui.text("", Ui.SMALL, Ui.INK_SOFT)
	line.add_child(_bond_count)
	column.add_child(line)
	column.add_child(Ui.gap(2))
	_bond_gauge = Gauge.new()
	_bond_gauge.setup(Ui.STAR, 10)
	column.add_child(_bond_gauge)


func _build_task() -> void:
	var tag := Ui.paper(26, 16)
	tag.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tag.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	tag.offset_top = 32
	tag.offset_right = -36
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tag)
	_task = tag
	var column := Ui.column(4)
	column.custom_minimum_size.x = 380
	tag.add_child(column)
	var top := Ui.row(10)
	top.add_child(Ui.icon("letter", 26, Ui.POSTBOX))
	_task_title = Ui.text("", Ui.BODY, Ui.INK, true)
	top.add_child(_task_title)
	column.add_child(top)
	_task_hint = Ui.para("", 380, Ui.SMALL, Ui.INK_SOFT)
	column.add_child(_task_hint)
	column.add_child(Ui.gap(8))
	var line := Ui.row(8)
	line.add_child(Ui.icon("fuel", 22))
	line.add_child(Ui.text(Say.t("연료"), Ui.BODY, Ui.INK, true))
	_fuel_need = Ui.text("", Ui.SMALL, Ui.INK_SOFT)
	line.add_child(Ui.spring())
	line.add_child(_fuel_need)
	_fuel_count = Ui.text("", Ui.BODY, Ui.INK, true)
	line.add_child(_fuel_count)
	column.add_child(line)
	_fuel_gauge = Gauge.new()
	_fuel_gauge.setup(Ui.INK, 10)
	column.add_child(_fuel_gauge)


func _build_prompt() -> void:
	_prompt = Ui.paper(22, 12)
	_prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_prompt.offset_bottom = -44
	_prompt.mouse_filter = Control.MOUSE_FILTER_STOP
	_prompt.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_prompt.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _main.view.has_method("use"):
			_main.view.call("use")
	)
	add_child(_prompt)
	var line := Ui.row(14)
	_prompt.add_child(line)
	line.add_child(Ui.key("F", Ui.BODY))
	_prompt_text = Ui.text("", Ui.HEAD, Ui.INK, true)
	line.add_child(_prompt_text)
	_prompt.visible = false

	_help = Ui.paper(22, 12)
	_help.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_help.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_help.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_help.offset_bottom = -44
	_help.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_help)
	_help.visible = false


## 보물찾기 쪽지. 보물에 가까워질수록 온도계가 오른다.
func _build_hunt() -> void:
	_hunt = Ui.paper(22, 14)
	_hunt.position = Vector2(36, 220)
	_hunt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hunt.visible = false
	add_child(_hunt)
	_place.resized.connect(func() -> void: _hunt.position.y = _place.position.y + _place.size.y + 14.0)
	var line := Ui.row(16)
	_hunt.add_child(line)
	_hunt_tube = Control.new()
	_hunt_tube.custom_minimum_size = Vector2(22, 62)
	_hunt_tube.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hunt_tube.draw.connect(_draw_tube)
	line.add_child(_hunt_tube)
	var column := Ui.column(2)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_child(column)
	_hunt_word = Ui.text("", Ui.BODY, Ui.INK, true)
	_hunt_word.custom_minimum_size.x = Ui.widest(HUNT.map(func(word: String) -> String: return Say.t(word)), Ui.BODY, 150.0) + 6.0
	column.add_child(_hunt_word)
	var open := Ui.link(Say.t("보물 지도 (R)"), func() -> void: _main.view.call("open_map_sheet"), Ui.SMALL)
	open.focus_mode = Control.FOCUS_NONE
	open.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_child(open)


## step: 0 차가워요 … 4 바로 여기예요. -1 이면 감춘다.
func show_hunt(step: int) -> void:
	if step == _hunt_step:
		return
	var warmer := step > _hunt_step and _hunt_step >= 0
	_hunt_step = step
	_hunt.visible = step >= 0
	if step < 0:
		return
	_hunt_word.text = Say.t(HUNT[step])
	_hunt_tube.queue_redraw()
	if warmer and not Settings.value("calm"):
		_hunt.pivot_offset = _hunt.size * 0.5
		var tween := _hunt.create_tween()
		tween.tween_property(_hunt, "scale", Vector2.ONE * 1.06, 0.1).set_ease(Tween.EASE_OUT)
		tween.tween_property(_hunt, "scale", Vector2.ONE, 0.2).set_ease(Tween.EASE_OUT)


func _draw_tube() -> void:
	var ink: Color = [Ui.AIRBLUE, Ui.AIRBLUE, Ui.STAR_DEEP, Ui.STAR_DEEP, Ui.POSTBOX][maxi(_hunt_step, 0)]
	_hunt_tube.draw_line(Vector2(11, 10), Vector2(11, 46), Ui.INK, 14.0, true)
	_hunt_tube.draw_circle(Vector2(11, 10), 7.0, Ui.INK, true, -1.0, true)
	_hunt_tube.draw_circle(Vector2(11, 50), 11.0, Ui.INK, true, -1.0, true)
	_hunt_tube.draw_line(Vector2(11, 10), Vector2(11, 46), Ui.STAMP_PAPER, 10.0, true)
	_hunt_tube.draw_circle(Vector2(11, 10), 5.0, Ui.STAMP_PAPER, true, -1.0, true)
	_hunt_tube.draw_circle(Vector2(11, 50), 8.5, ink, true, -1.0, true)
	_hunt_tube.draw_line(Vector2(11, 38.0 - 7.5 * maxi(_hunt_step, 0)), Vector2(11, 48), ink, 6.0, true)


func _build_tools() -> void:
	_tools = Ui.row(10)
	_tools.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_tools.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_tools.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_tools.offset_right = -36
	_tools.offset_bottom = -36
	add_child(_tools)
	_tools.minimum_size_changed.connect(_make_room)
	_map_tool = _tool("map", Say.t("지도"), "M", func() -> void: _main.close_map() if _main.map_open() else _main.open_map())
	_trips_tool = _tool("constellation", Say.t("별자리 책"), "K", func() -> void: _main.open_trips())
	_planets_tool = _tool("planet", Say.t("행성 도감"), "P", func() -> void: _main.open_planets())
	_album_tool = _tool("album", Say.t("우표첩"), "B", func() -> void: _main.open_album())
	_stamps_tool = _tool("book", Say.t("탐험 수첩"), "T", func() -> void: _main.open_stamps())
	_base_tool = _tool("base", Say.t("기지"), "C", func() -> void: _main.view.call("toggle_base"))
	_tool("menu", Say.t("메뉴"), "Esc", func() -> void: _main.open_pause())
	_album_badge = _badge(_album_tool)
	_stamp_badge = _badge(_stamps_tool)


## 단추 위에 붙이는 작은 쪽지
func _badge(tool: Button) -> Label:
	var made := Label.new()
	made.add_theme_font_override("font", Ui.font("bold"))
	made.add_theme_font_size_override("font_size", Ui.SMALL)
	made.add_theme_color_override("font_color", Ui.PAPER)
	made.add_theme_stylebox_override("normal", Ui.box(Ui.AIRBLUE, 8, 1, 4))
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.position = Vector2(8, -14)
	made.visible = false
	tool.add_child(made)
	return made


func _tool(icon_name: String, words: String, key: String, callback: Callable) -> Button:
	var made := Ui.button(words, callback, Ui.SMALL)
	made.icon = Icons.texture(icon_name, 26)
	made.add_theme_constant_override("icon_max_width", 26)
	made.add_theme_constant_override("h_separation", 9)
	made.tooltip_text = "%s (%s)" % [words, key]
	made.focus_mode = Control.FOCUS_NONE
	for state: String in ["normal", "hover", "pressed"]:
		var style := Ui.box({"normal": Ui.PAPER, "hover": Ui.PAPER_SHADE, "pressed": Ui.PAPER_EDGE}[state], 16, 12)
		style.shadow_color = Color(Ui.NIGHT, 0.24)
		style.shadow_size = 6
		style.shadow_offset = Vector2(0, 3)
		made.add_theme_stylebox_override(state, style)
	_tools.add_child(made)
	return made


# ───────────────────────── 내용 ─────────────────────────

## 화면 종류가 바뀔 때. surface:<세계> | cosmos
func set_place(kind: String) -> void:
	_kind = kind
	_prompt.visible = false
	_help.visible = false
	show_hunt(-1)
	var on_ground := kind.begins_with("surface")
	_place.visible = on_ground
	_base_tool.visible = on_ground and not _dueling and _session.worlds.allows_base(kind.trim_prefix("surface:"))
	_map_tool.text = Say.t("지도") if on_ground else Say.t("지도 접기")
	_trips_tool.visible = not on_ground
	_planets_tool.visible = not on_ground
	if on_ground:
		Ui.enter(_place, 0.4, Vector2(-16, 0))


func refresh(state: Dictionary) -> void:
	if not visible:
		return
	var ship: Dictionary = state["ship"]
	_map_tool.visible = not _dueling and (_kind.begins_with("surface") or ship["mode"] == Schema.SURFACE)
	for tool: Button in [_trips_tool, _planets_tool]:
		tool.visible = not _kind.begins_with("surface") and ship["mode"] != Schema.FLIGHT
	if _kind.begins_with("surface"):
		_refresh_bond(state, _kind.trim_prefix("surface:"))
	_refresh_task(state)
	_refresh_fuel(state)
	var unread: int = _session.letters.unread(state).size() + int(_main.capsule_due())
	_album_badge.visible = unread > 0
	_album_badge.text = Say.t("새 편지 %d") % unread
	var ready: int = _session.bond.waiting_count(state)
	_stamp_badge.visible = ready > 0
	_stamp_badge.text = Say.t("도장 %d") % ready


func _refresh_bond(state: Dictionary, place: String) -> void:
	var balance: RefCounted = _session.balance
	_place_name.text = _session.catalog.short_name(place)
	_place_title.text = _session.worlds.title(place)
	var points: int = Schema.bond_of(state, place)["points"]
	var level: int = balance.bond_level(points)
	var next: int = balance.next_level_points(points)
	_bond_name.text = balance.bond_level_name(level)
	if next < 0:
		_bond_count.text = Say.t("가장 가까운 사이")
		_bond_gauge.show_value(1.0)
		return
	var floor_: int = balance.bond_levels()[level]["points"]
	_bond_count.text = Say.t("다음 단계까지 %d") % (next - points)
	_bond_gauge.show_value(float(points - floor_) / maxf(next - floor_, 1.0))


func _refresh_task(state: Dictionary) -> void:
	var task: Dictionary = _session.missions.current(state)
	var key := "%s|%s" % [task.get("id", ""), task.get("hint", "") if not task.is_empty() else str(_session.balance.boxes(state).size())]
	if key == _task_key:
		return
	var changed := not _task_key.is_empty() and _task_key.get_slice("|", 0) != str(task.get("id", ""))
	_task_key = key
	if task.is_empty():
		_task_title.text = Say.t("편지를 모두 전했어요")
		var boxes: int = _session.balance.boxes(state).size()
		_task_hint.text = Say.t("행성 도감에서 별을 골라, 외계행성에도 우체통을 세워 봐요.") if boxes == 0 else Say.t("외계행성 %d곳에 우체통을 세웠어요. 행성 도감에서 다음 별을 골라요.") % boxes
	else:
		_task_title.text = Say.tight(task["title"])
		_task_hint.text = Say.tight(task["hint"])
	if changed and not Settings.value("calm"):
		var tween := _task_title.create_tween()
		_task_title.modulate = Color(1, 1, 1, 0)
		tween.tween_property(_task_title, "modulate:a", 1.0, 0.35)


func _refresh_fuel(state: Dictionary) -> void:
	var fuel: int = int(state["ship"]["fuel"])
	var capacity: int = _session.balance.fuel_capacity_for(state)
	_fuel_count.text = "%d / %d" % [fuel, capacity]
	var need := 0
	var post: Dictionary = _session.bond.delivery(state)
	if not post.is_empty() and post["to"] != state["ship"]["body_id"] and state["ship"]["mode"] != Schema.FLIGHT:
		var route: Dictionary = _session.balance.route(state["ship"]["body_id"], post["to"], str(state["hero"]))
		need = int(route.get("fuel", 0))
	_fuel_need.text = "" if need <= 0 else Say.tight(Say.t("%s까지 %d") % [Say.named(_session.catalog.short_name(post["to"])), need])
	_fuel_gauge.show_value(float(fuel) / maxf(capacity, 1.0), clampf(float(need) / maxf(capacity, 1.0), 0.0, 1.0) if need > 0 else -1.0)


func set_duel(on: bool) -> void:
	_dueling = on
	_task.visible = not on
	for tool: Button in [_album_tool, _stamps_tool, _base_tool, _map_tool]:
		tool.visible = not on


## 오른쪽 위 이름표의 아랫변. 지도의 목적지 종이가 그 밑에 붙는다.
func task_bottom() -> float:
	return _task.position.y + _task.size.y


## 화면을 덮고 있는 종이들. 지도의 이름표가 그 밑으로 들어가지 않게 알려 준다.
func papers() -> Array:
	var out: Array = []
	for tag: Control in [_task, _tools, _help, _prompt]:
		if tag.visible:
			out.append(tag.get_rect())
	return out


## 아래 가운데의 '지금 할 수 있는 일'. 빈 글이면 감춘다.
func prompt(words: String) -> void:
	if words == _prompt_text.text and _prompt.visible == not words.is_empty():
		return
	_prompt_text.text = words
	_prompt.visible = not words.is_empty()
	_centre(_prompt, 44.0 + (_help.get_combined_minimum_size().y + 14.0 if _help.visible else 0.0))
	if _prompt.visible:
		_prompt.modulate.a = 0.0
		_prompt.create_tween().tween_property(_prompt, "modulate:a", 1.0, 0.12)


## 처음 온 사람에게 걷는 법을 알려 준다. keys: [["W", "A", "S", "D"], "걷기"] …
func show_help(entries: Array) -> void:
	Ui.clear(_help)
	var line := Ui.row(28)
	for entry: Array in entries:
		var group := Ui.row(6)
		for key: String in entry[0]:
			group.add_child(Ui.key(key))
		group.add_child(Ui.gap(0))
		group.add_child(Ui.text(entry[1]))
		line.add_child(group)
	_help.add_child(line)
	_centre(_help)
	_help.visible = true


## 글이 바뀌어도 늘 화면 가운데에 오도록 폭을 다시 잰다. lift: 화면 아랫변에서 떨어진 높이
func _centre(tag: Control, lift: float = 44.0) -> void:
	# 오른쪽 아래 단추 줄과 겹칠 만큼 길면 그만큼 왼쪽으로 비킨다
	var over: float = (size.x + tag.get_combined_minimum_size().x) * 0.5 + 24.0 - (size.x - 36.0 - _tools.get_combined_minimum_size().x)
	var aside: float = -maxf(over, 0.0) if lift < 60.0 else 0.0
	tag.offset_left = aside
	tag.offset_right = aside
	tag.offset_top = -lift
	tag.offset_bottom = -lift


## 아래 단추 줄의 폭이 바뀌면(땅 ↔ 지도) 가운데 이름표의 자리를 다시 잡는다
func _make_room() -> void:
	if _help != null and _help.visible:
		_centre(_help)
	if _prompt != null and _prompt.visible:
		_centre(_prompt, -_prompt.offset_bottom)


func help_shown() -> bool:
	return _help.visible


func hide_help() -> void:
	if _help.visible:
		_help.visible = false
		_centre(_prompt)


func letter_arrived(words: String) -> void:
	_main.toast(words, "letter")
	if Settings.value("calm"):
		return
	_album_tool.pivot_offset = _album_tool.size * 0.5
	var tween := _album_tool.create_tween()
	for lift: float in [-10.0, 0.0, -5.0, 0.0]:
		tween.tween_property(_album_tool, "position:y", lift, 0.14).set_trans(Tween.TRANS_QUAD)


## 종이를 읽는 동안 이름표를 물린다. 0 모두 보임, 1 아래쪽만 감춤(이야기), 2 모두 감춤(놀이·편지), 3 오른쪽만 비움(기지)
func set_quiet(level: int) -> void:
	var tween := create_tween().set_parallel()
	tween.tween_property(self, "modulate:a", 0.0 if level == 2 else 1.0, 0.15)
	tween.tween_property(_tools, "modulate:a", 0.0 if level > 0 else 1.0, 0.15)
	tween.tween_property(_task, "modulate:a", 0.0 if level == 3 else 1.0, 0.15)
	for tag: Control in [_tools, _prompt]:
		tag.process_mode = Node.PROCESS_MODE_DISABLED if level > 0 else Node.PROCESS_MODE_INHERIT
	for tool: Node in _tools.get_children():
		(tool as Button).mouse_filter = Control.MOUSE_FILTER_IGNORE if level > 0 else Control.MOUSE_FILTER_STOP
	if level > 0:
		_help.visible = false
		prompt("")
