extends Control
## 땅과 지도 위에 늘 떠 있는 이름표들. 왼쪽 위 여기가 어디이고 얼마나 친한지, 오른쪽 위 지금 전할 편지와 연료,
## 아래 가운데 지금 할 수 있는 일(F), 오른쪽 아래 지도·우표첩·기지·메뉴.

const Say := preload("res://src/core/say.gd")
const Schema := preload("res://src/contracts/schema.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const FaceStamp := preload("res://scenes/ui/face_stamp.gd")
const Hearts := preload("res://scenes/ui/hearts.gd")
const Envelope := preload("res://scenes/ui/envelope.gd")
const FuelRocket := preload("res://scenes/ui/fuel_rocket.gd")
const ToolThing := preload("res://scenes/ui/tool_thing.gd")
const Neighbours := preload("res://scenes/surface/neighbours.gd")
const Treasures := preload("res://src/content/treasures.gd")
const Settings := preload("res://src/ui/settings.gd")

const HUNT: Array = ["차가워요", "미지근해요", "따뜻해요", "뜨거워요", "바로 여기예요!"]      ## 보물까지의 거리를 온도로

const HOME := Vector2(36, 32)

var _session: RefCounted
var _main: Node
var _place: PanelContainer
var _place_name: Label
var _place_title: Label
var _bond_name: Label
var _bond_count: Label
var _face: Control
var _hearts: Control
var _task: Control
var _task_title: Label
var _task_hint: Label
var _rocket: Control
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
var _dance_tool: Button
var _map_tool: Button
var _trips_tool: Button
var _planets_tool: Button
var _dueling := false              ## 깃발 대결 중. 편지·연료 이름표와 여행 단추를 치운다
var _kind := ""
var _task_key := ""
var _coming: Tween
var _ink_place := ""
var _ink_pair: Array = []


func setup(session: RefCounted, main: Node) -> void:
	_session = session
	_main = main
	Ui.full(self)
	_build_place()
	_build_task()
	_build_prompt()
	_build_tools()
	_build_hunt()


## 여기가 어디인지, 그리고 얼마나 친한지: 이웃의 얼굴 우표와 차오르는 하트
func _build_place() -> void:
	_place = Ui.paper(20, 16)
	_place.position = HOME
	_place.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_place)
	var line := Ui.row(18)
	_place.add_child(line)
	_face = FaceStamp.new().setup(116.0)
	line.add_child(_face)
	var column := Ui.column(0)
	column.custom_minimum_size.x = 196
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_child(column)
	_place_name = Ui.title("", 40)
	column.add_child(_place_name)
	_place_title = Ui.text("", Ui.SMALL, Ui.INK_SOFT)
	column.add_child(_place_title)
	column.add_child(Ui.gap(8))
	_hearts = Hearts.new().setup(_session.balance.bond_levels().size() - 1)
	column.add_child(_hearts)
	column.add_child(Ui.gap(2))
	_bond_name = Ui.text("", Ui.SMALL, Ui.INK, true)
	column.add_child(_bond_name)
	_bond_count = Ui.text("", Ui.SMALL, Ui.INK_SOFT)
	column.add_child(_bond_count)


## 지금 전할 편지는 항공 봉투로, 연료는 별빛이 차오르는 유리 로켓으로
func _build_task() -> void:
	_task = Ui.column(10)
	_task.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_task.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_task.offset_top = 32
	_task.offset_right = -36
	add_child(_task)
	var tag := Envelope.new()
	tag.size_flags_horizontal = Control.SIZE_SHRINK_END
	_task.add_child(tag)
	var column := Ui.column(4)
	column.custom_minimum_size.x = 436
	tag.add_child(column)
	var side := MarginContainer.new()
	side.add_theme_constant_override("margin_right", 82)      # 우표 자리
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(side)
	var words := Ui.column(4)
	words.custom_minimum_size.y = 74
	side.add_child(words)
	_task_title = Ui.text("", Ui.BODY, Ui.INK, true)
	words.add_child(_task_title)
	_task_hint = Ui.para("", 354, Ui.SMALL, Ui.INK_SOFT)
	words.add_child(_task_hint)
	_rocket = FuelRocket.new().setup(492.0)
	_rocket.size_flags_horizontal = Control.SIZE_SHRINK_END
	_task.add_child(_rocket)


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
	_tools = Ui.row(6)
	_tools.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_tools.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_tools.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_tools.offset_right = -30
	_tools.offset_bottom = -26
	add_child(_tools)
	_tools.minimum_size_changed.connect(_make_room)
	_map_tool = _tool("map", Say.t("지도"), "M", func() -> void: _main.close_map() if _main.map_open() else _main.open_map())
	_trips_tool = _tool("constellation", Say.t("별자리 책"), "K", func() -> void: _main.open_trips())
	_planets_tool = _tool("planet", Say.t("행성 도감"), "P", func() -> void: _main.open_planets())
	_album_tool = _tool("album", Say.t("우표첩"), "B", func() -> void: _main.open_album())
	_stamps_tool = _tool("book", Say.t("탐험 수첩"), "T", func() -> void: _main.open_stamps())
	_base_tool = _tool("base", Say.t("기지"), "C", func() -> void: _main.view.call("toggle_base"))
	_dance_tool = _tool("dance", Say.t("춤추기"), "G", func() -> void: _main.view.call("toggle_dance"))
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
	made.visible = false
	tool.add_child(made)
	# 물건의 위쪽 가운데에 붙는다
	made.resized.connect(func() -> void: made.position = Vector2((tool.size.x - made.size.x) * 0.5, -20.0))
	tool.resized.connect(func() -> void: made.position = Vector2((tool.size.x - made.size.x) * 0.5, -20.0))
	return made


func _tool(icon_name: String, words: String, key: String, callback: Callable) -> Button:
	var made: Button = ToolThing.new().setup(icon_name, words, key, callback)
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
	_map_tool.words = Say.t("지도") if on_ground else Say.t("지도 접기")
	_dance_tool.visible = on_ground
	_trips_tool.visible = not on_ground
	_planets_tool.visible = not on_ground
	if on_ground:
		_place.position = HOME          # 앞서 들어오던 움직임이 끝나지 않았어도 제자리에서 다시 시작한다
		if _coming != null:
			_coming.kill()
		_place.modulate.a = 0.0
		_coming = _place.create_tween().set_parallel()
		_coming.tween_property(_place, "modulate:a", 1.0, 0.3).set_delay(0.4)
		if not Settings.value("calm"):
			_coming.tween_property(_place, "position:x", HOME.x, 0.3).from(HOME.x - 16.0).set_delay(0.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)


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
	var people: Array = _session.worlds.neighbours(place, str(state["hero"]))
	_face.visible = not people.is_empty()
	if _face.visible:
		_face.show_face("%s|%s" % [place, state["hero"]], Neighbours.figure_of(place, 0, people[0]), _inks(place))
		_face.feel(level)
	_bond_name.text = balance.bond_level_name(level)
	var part := 0.0
	if next < 0:
		_bond_count.text = Say.t("가장 가까운 사이")
	else:
		var floor_: int = balance.bond_levels()[level]["points"]
		_bond_count.text = Say.t("다음 단계까지 %d") % (next - points)
		part = float(points - floor_) / maxf(next - floor_, 1.0)
	if _hearts.show_value(level + part, place):
		_face.cheer()


## 그 행성의 기념 우표를 찍은 두 잉크
func _inks(place: String) -> Array:
	if place != _ink_place:
		_ink_place = place
		_ink_pair = ["#285b9a", "#d3e6f2"] if _session.worlds.is_relay(place) else Treasures.of(_session, place)["inks"]
	return _ink_pair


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
		_task_hint.text = Ui.keep(Say.t("행성 도감에서 별을 골라, 외계행성에도 우체통을 세워 봐요.") if boxes == 0 else Say.t("외계행성 %d곳에 우체통을 세웠어요. 행성 도감에서 다음 별을 골라요.") % boxes)
	else:
		_task_title.text = Say.tight(task["title"])
		_task_hint.text = Ui.keep(task["hint"])
	if changed and not Settings.value("calm"):
		var tween := _task_title.create_tween()
		_task_title.modulate = Color(1, 1, 1, 0)
		tween.tween_property(_task_title, "modulate:a", 1.0, 0.35)


func _refresh_fuel(state: Dictionary) -> void:
	var fuel: int = int(state["ship"]["fuel"])
	var capacity: int = _session.balance.fuel_capacity_for(state)
	var need := 0
	var post: Dictionary = _session.bond.delivery(state)
	if not post.is_empty() and post["to"] != state["ship"]["body_id"] and state["ship"]["mode"] != Schema.FLIGHT:
		var route: Dictionary = _session.balance.route(state["ship"]["body_id"], post["to"], str(state["hero"]))
		need = int(route.get("fuel", 0))
	_rocket.show_value(float(fuel) / maxf(capacity, 1.0), "%d / %d" % [fuel, capacity],
			clampf(float(need) / maxf(capacity, 1.0), 0.0, 1.0) if need > 0 else -1.0,
			"" if need <= 0 else Say.tight(Say.t("%s까지 %d") % [Say.named(_session.catalog.short_name(post["to"])), need]))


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
