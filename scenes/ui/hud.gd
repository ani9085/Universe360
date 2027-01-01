extends Control
## 땅과 지도 위에 늘 떠 있는 이름표들. 왼쪽 위 여기가 어디이고 얼마나 친한지, 오른쪽 위 지금 전할 편지와 연료,
## 아래 가운데 지금 할 수 있는 일(F), 오른쪽 아래 지도·우표첩·기지·메뉴.

const Say := preload("res://src/core/say.gd")
const Schema := preload("res://src/contracts/schema.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const FaceStamp := preload("res://scenes/ui/face_stamp.gd")
const Hearts := preload("res://scenes/ui/hearts.gd")
const PostageRow := preload("res://scenes/ui/postage_row.gd")
const Envelope := preload("res://scenes/ui/envelope.gd")
const FuelRocket := preload("res://scenes/ui/fuel_rocket.gd")
const GoalSlip := preload("res://scenes/ui/goal_slip.gd")
const ToolThing := preload("res://scenes/ui/tool_thing.gd")
const Neighbours := preload("res://scenes/surface/neighbours.gd")
const Treasures := preload("res://src/content/treasures.gd")
const Settings := preload("res://src/ui/settings.gd")
const Touch := preload("res://src/ui/touch.gd")
const WalkPad := preload("res://scenes/ui/walk_pad.gd")
const ThumbButton := preload("res://scenes/ui/thumb_button.gd")
const Demo := preload("res://src/core/demo.gd")
const Maker := preload("res://src/content/maker.gd")
const LostMail := preload("res://src/content/lost_mail.gd")
const Own := preload("res://src/content/own_world.gd")
const HomeSheet := preload("res://scenes/ui/home_sheet.gd")

const HUNT: Array = ["차가워요", "미지근해요", "따뜻해요", "뜨거워요", "바로 여기예요!"]      ## 보물까지의 거리를 온도로

const JUMP := 13.5                  ## 뛰기 도장의 지름(mm)

var home := Vector2(36, 32)        ## 왼쪽 위 이름표의 자리
var _pad: Control                  ## 걷는 막대
var _jump: Control                 ## 뛰기 도장
var _level := 0                    ## set_quiet 의 마지막 값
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
var _task_tag: Control         ## 봉투. 누르면 가야 할 곳으로 이끈다
var _task_to := ""             ## 그 봉투를 누르면 갈 곳. 비어 있으면 눌리지 않는다
var _task_title: Label
var _task_hint: Label
var _task_ways: Control        ## 우표값이 모자랄 때 하면 되는 일의 그림
var _rocket: Control
var _goal: Button                  ## 목표 쪽지
var _prompt: PanelContainer
var _prompt_text: Label
var _help: PanelContainer
var _tools: HBoxContainer
var _hunt: PanelContainer
var _hunt_word: Label
var _hunt_tube: Control
var _hunt_step := -1
var _hunt_link: Control            ## 숨은 물건을 찾을 때만 보이는 보물 지도
var _stamp_badge: Label
const BADGE_GAP := 12.0
var reading := false           ## 편지를 읽는 동안. 하트와 연료가 차오르는 것은 다 읽은 다음에 보여 준다
var _album_badge: Label
var _album_tool: Button
var _lost_tool: Button          ## 주소가 지워진 편지를 들고 있을 때만 보인다
var _stamps_tool: Button
var _base_tool: Button
var _dance_tool: Button
var _map_tool: Button
var _trips_tool: Button
var _planets_tool: Button
var _indoors := false              ## 집 안에 들어와 있는 동안
var _calling := false              ## 그림 엽서의 행성에 놀러 온 동안. 내 여행의 물건을 치우고 돌아가기만 둔다
var _dueling := false              ## 깃발 대결 중. 편지·연료 이름표와 여행 단추를 치운다
var _score: Control
var _kind := ""
var _task_key := ""
var _coming: Tween
var _ink_place := ""
var _ink_pair: Array = []


func setup(session: RefCounted, main: Node) -> void:
	_session = session
	_main = main
	Ui.full(self)
	home.x += Touch.side
	if Touch.on:
		_build_thumbs()
	_build_place()
	_build_task()
	_build_prompt()
	_build_tools()
	_build_hunt()
	if Touch.on:
		_grow()
		get_window().size_changed.connect(_grow, CONNECT_DEFERRED)
		add_to_group(Touch.FITS)


# ───────────────────────── 손가락 ─────────────────────────

## 왼손 엄지는 걷는 막대, 오른손 엄지는 뛰기 도장과 '지금 할 일'
func _build_thumbs() -> void:
	_pad = WalkPad.new()
	_pad.blocked = func(at: Vector2) -> bool: return _covered(at) or _under_sheet(at)
	_pad.tapped.connect(func(at: Vector2) -> void:
		if _main.view.has_method("tap"):
			_main.view.call("tap", at)
	)
	add_child(_pad)
	_jump = ThumbButton.new().setup("puck", "up", Say.t("뛰기"), Touch.mm(JUMP))
	_jump.pushed.connect(func() -> void: Input.action_press("u360_jump"))
	_jump.freed.connect(func() -> void: Input.action_release("u360_jump"))
	add_child(_jump)


## 그 자리에 이름표가 있는가. 걷는 막대가 그 위에서 시작되지 않게 한다
func _covered(at: Vector2) -> bool:
	if _score_shown() and _score.get_global_rect().has_point(at):
		return true
	for tag: Control in [_place, _hunt, _help, _prompt]:
		if tag.is_visible_in_tree() and tag.mouse_filter != Control.MOUSE_FILTER_IGNORE and tag.get_rect().has_point(at):
			return true
	return _main.view.has_method("covered") and _main.view.call("covered", at)


## 화면이 작을수록 이름표를 키우고, 카메라 구멍과 둥근 모서리를 피한다
func refit() -> void:
	_grow()


func _grow() -> void:
	home.x = 36.0 + Touch.side
	_place.position = home
	_task.offset_right = -36.0 - Touch.side
	Ui.enlarge(_place, Vector2.ZERO)
	Ui.enlarge(_hunt, Vector2.ZERO)
	Ui.enlarge(_task, Vector2(1, 0))
	_seat_tools()
	Ui.enlarge(_prompt, Vector2(1, 0.5))
	Ui.enlarge(_help, Vector2(0.5, 1), minf(Touch.grow, 1.15))
	_jump.resize(Touch.mm(JUMP))
	_beside_jump.call_deferred()
	_jump.position = Vector2(get_viewport_rect().size.x - Touch.side - Touch.mm(JUMP + 4.5), get_viewport_rect().size.y - 40.0 - 100.0 * Touch.grow - Touch.mm(JUMP) * 1.22)
	_hunt.position = Vector2(home.x, _place.position.y + (_place.size.y + 14.0) * Touch.grow)


## 물건 단추는 오른쪽 아래에 있다. 손가락으로 노는 기기의 지도에서는 오른쪽에 목적지 종이가 길게 펼쳐지므로 왼쪽 아래로 옮긴다
func _seat_tools() -> void:
	var left: bool = Touch.on and not _kind.begins_with("surface")
	_tools.set_anchors_preset(Control.PRESET_BOTTOM_LEFT if left else Control.PRESET_BOTTOM_RIGHT)
	_tools.grow_horizontal = Control.GROW_DIRECTION_END if left else Control.GROW_DIRECTION_BEGIN
	_tools.offset_left = 30.0 + Touch.side if left else -30.0 - Touch.side
	_tools.offset_right = _tools.offset_left
	_tools.offset_top = -26.0
	_tools.offset_bottom = -26.0
	Ui.enlarge(_tools, Vector2(0 if left else 1, 1), Touch.grow if not left else minf(Touch.grow, 1.18))
	Ui.enlarge(_task, Vector2(1, 0), minf(Touch.grow, 1.12) if left else Touch.grow)


## 걸으며 쓰는 종이(꾸미기)가 그 자리를 덮었는가. 덮인 막대가 손가락을 먼저 가져가 종이의 첫 카드가 눌리지 않았다(2026-12-30, 휴대폰 크기)
func _under_sheet(at: Vector2) -> bool:
	var sheet: Control = _main.sheet()
	return sheet != null and sheet.get("panel") != null and sheet.panel.get_global_rect().has_point(at)


func _process(_delta: float) -> void:
	if not Touch.on:
		return
	var afoot: bool = visible and Touch.fingers() and _kind.begins_with("surface") and not _main.overlay_open() and _main.view.has_method("on_foot") and _main.view.call("on_foot")
	_pad.visible = afoot and not _under_sheet(_pad.home())
	_jump.visible = afoot and _level == 0
	if afoot and _help.visible and _help.get_child_count() > 0:
		_centre(_help)


## 여기가 어디인지, 그리고 얼마나 친한지: 이웃의 얼굴 우표와 차오르는 하트
func _build_place() -> void:
	_place = Ui.paper(20, 16)
	# 긴 마을 이름 뒤 짧은 곳으로 옮겨도 종이가 늘어난 채로 하늘을 가리지 않는다.
	_place.minimum_size_changed.connect(_place.reset_size)
	_place.position = home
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


## 오른쪽 종이는 줄어도 끝이 그 자리에 머물러야 한다.
func _fit_task() -> void:
	var right := _task.offset_right
	_task.reset_size()
	_task.position.x += right - _task.offset_right


## 지금 전할 편지는 항공 봉투로, 연료는 별빛이 차오르는 유리 로켓으로
func _build_task() -> void:
	_task = Ui.column(10)
	_task.minimum_size_changed.connect(_fit_task)
	_task.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_task.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_task.offset_top = 32
	_task.offset_right = -36
	add_child(_task)
	var tag := Envelope.new()
	tag.size_flags_horizontal = Control.SIZE_SHRINK_END
	tag.gui_input.connect(_on_task_input)
	_task.add_child(tag)
	_task_tag = tag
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
	_task_ways = PostageRow.new()
	column.add_child(_task_ways)
	_rocket = FuelRocket.new().setup(492.0)
	_rocket.size_flags_horizontal = Control.SIZE_SHRINK_END
	_task.add_child(_rocket)
	_goal = GoalSlip.new().setup(func() -> void:
		if _goal.wish:
			_main.view.see_guest()
		else:
			_main.open_planets(_goal.id, true)
	)
	_task.add_child(_goal)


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
	line.add_child(Ui.key("F", Ui.BODY) if not Touch.on else Ui.finger("tap", Ui.HEAD))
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
	_place.resized.connect(func() -> void: _hunt.position.y = _place.position.y + (_place.size.y + 14.0) * Touch.grow)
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
	_hunt_link = open


## step: 0 차가워요 … 4 바로 여기예요. -1 이면 감춘다. mapped: 보물 지도가 있는 물건을 찾는 중인가
func show_hunt(step: int, mapped: bool = true) -> void:
	_hunt_link.visible = mapped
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
	visibility_changed.connect(func() -> void: _seat_tools.call_deferred())      # 가려진 동안 단추가 늘면 엔진이 줄의 폭을 다시 재지 않는다
	_map_tool = _tool("map", Say.t("지도"), "M", func() -> void: _main.close_map() if _main.map_open() else _main.open_map())
	_trips_tool = _tool("constellation", Say.t("별자리 책"), "K", func() -> void: _main.open_trips())
	_planets_tool = _tool("planet", Say.t("별의 기억"), "P", func() -> void: _main.open_planets())
	_lost_tool = _tool("letter", Say.t("지워진 편지"), "L", func() -> void: _main.open_lost())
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
	made.resized.connect(_part_badges)
	made.visibility_changed.connect(_part_badges)
	tool.item_rect_changed.connect(_part_badges)
	return made


## 두 이름표는 물건의 위쪽 가운데에 붙는다. 글이 길어 서로 닿으면 반씩 비켜 사이를 띄운다.
func _part_badges() -> void:
	if _album_badge == null or _stamp_badge == null:
		return
	var left := (_album_tool.size.x - _album_badge.size.x) * 0.5
	var right := (_stamps_tool.size.x - _stamp_badge.size.x) * 0.5
	if _album_badge.visible and _stamp_badge.visible:
		var close := _album_tool.position.x + left + _album_badge.size.x + BADGE_GAP - (_stamps_tool.position.x + right)
		left -= maxf(close, 0.0) * 0.5
		right += maxf(close, 0.0) * 0.5
	_album_badge.position = Vector2(left, -20.0)
	_stamp_badge.position = Vector2(right, -20.0)


func _tool(icon_name: String, words: String, key: String, callback: Callable) -> Button:
	var made: Button = ToolThing.new().setup(icon_name, words, key, callback)
	_tools.add_child(made)
	return made


# ───────────────────────── 내용 ─────────────────────────

## 화면 종류가 바뀔 때. surface:<세계> | cosmos
func set_place(kind: String) -> void:
	_kind = kind
	if _indoors:                      # 집 안에서 지도를 펴거나 떠나면 밖으로 나온 것이다
		indoors(false)
	_prompt.visible = false
	_help.visible = false
	show_hunt(-1)
	var on_ground := kind.begins_with("surface")
	_seat_tools.call_deferred()
	_place.visible = on_ground
	_base_tool.visible = _base_shows(_session.state())
	if not _calling:
		_map_tool.words = Say.t("지도") if on_ground else Say.t("지도 접기")
	_dance_tool.visible = on_ground
	_trips_tool.visible = not on_ground and not Demo.on
	_planets_tool.visible = not on_ground
	if on_ground:
		_place.position = home          # 앞서 들어오던 움직임이 끝나지 않았어도 제자리에서 다시 시작한다
		if _coming != null:
			_coming.kill()
		_place.modulate.a = 0.0
		_coming = _place.create_tween().set_parallel()
		_coming.tween_property(_place, "modulate:a", 1.0, 0.3).set_delay(0.4)
		if not Settings.value("calm"):
			_coming.tween_property(_place, "position:x", home.x, 0.3).from(home.x - 16.0).set_delay(0.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)


## 기지 단추는 배달 길에 익숙해진 다음에 나온다(글쇠 C 와 '이곳은' 종이에서는 언제나 열 수 있다)
func _base_shows(state: Dictionary) -> bool:
	var mine: bool = _kind == "surface:" + Own.PLANET
	_base_tool.swap("home_potted" if mine else "base", Say.t("꾸미기") if mine else Say.t("기지"))
	if mine:
		return not _session.visiting()
	return _kind.begins_with("surface") and not _dueling and _session.worlds.allows_base(_kind.trim_prefix("surface:")) and _session.missions.shows_base(state)


func refresh(state: Dictionary) -> void:
	if not visible or reading or _indoors:
		return
	var ship: Dictionary = state["ship"]
	_base_tool.visible = _base_shows(state)
	_map_tool.visible = not _dueling and (_kind.begins_with("surface") or ship["mode"] == Schema.SURFACE)
	for tool: Button in [_trips_tool, _planets_tool]:
		tool.visible = not _kind.begins_with("surface") and ship["mode"] != Schema.FLIGHT and not (Demo.on and tool == _trips_tool)
	if _kind.begins_with("surface"):
		_refresh_bond(state, _kind.trim_prefix("surface:"))
	_refresh_task(state)
	_refresh_fuel(state)
	_goal.refresh(_session, state, _kind.begins_with("surface") and not Maker.here(state) and not _dueling and not _calling, _kind == "surface:" + Own.PLANET)
	_lost_tool.visible = not _dueling and not str(state["lost"]["held"]).is_empty()
	var unread: int = _session.letters.unread(state).size() + int(_main.capsule_due())
	var begun: bool = state["first_letter"] and int(state["mail"]) > 0          # 첫 편지를 전하기 전에는 다른 소식으로 부르지 않는다
	_album_badge.visible = unread > 0 and begun
	_album_badge.text = Say.t("새 편지 %d") % unread
	var ready: int = _session.bond.waiting_count(state)
	_stamp_badge.visible = ready > 0 and begun
	_stamp_badge.text = Say.t("찍을 도장 %d") % ready


func _refresh_bond(state: Dictionary, place: String) -> void:
	var balance: RefCounted = _session.balance
	_place_name.text = _session.catalog.short_name(place)
	# 긴 이름은 글자를 줄인다. 종이가 길어지면 도착했을 때의 큰 제목을 덮는다
	_place_name.add_theme_font_size_override("font_size", Ui.fitted(_place_name.text, "title", 40, 350.0))
	_place_title.text = _session.worlds.title(place)
	_hearts.visible = place != Own.PLANET
	if place == Own.PLANET:
		_face.visible = false
		_bond_name.text = Say.t("한 해 %s") % HomeSheet.year_text(Own.year_days(Own.now()))
		_bond_count.text = Say.t("놓은 물건 %d") % _session.home.placed(state)
		return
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
	var postage: RefCounted = _session.navigation.postage
	if Maker.here(state):
		task = _desk_task(state["maker"])
	elif _shows_around(state, task):
		task = {"id": "lost_pick", "title": Say.t("봉투를 보여 줄 곳을 골라요"), "hint": Say.t("맡은 편지는 %s에 전해요.") % Say.named(_session.catalog.short_name(task["place_id"])), "to": task["place_id"]}
	elif _brings_lost(state) and str(task.get("id", "go:")).begins_with("go:"):
		var post: Dictionary = _session.bond.delivery(state)
		task = {"id": "lost_here", "title": Say.t("지워진 봉투를 보여 줘요"), "hint": Say.t("이웃에게 말을 걸고 봉투를 꺼내 봐요.") + ("" if post.is_empty() else " " + Say.t("맡은 편지는 %s에 전해요.") % Say.named(_session.catalog.short_name(post["to"])))}
	_aim_task(state, str(task.get("place_id", task.get("to", ""))))
	var asks: bool = task.has("place_id") and state["ship"]["mode"] != Schema.FLIGHT and not str(_session.navigation.quote(state, task["place_id"]).get("tip", "")).is_empty()
	var giver: String = postage.giver(state)
	_task_ways.show_ways(postage.played(state) if asks else false, postage.ways(state) if asks else [], "" if giver == state["ship"]["body_id"] else _session.catalog.short_name(giver))
	var key := "%s|%s|%s" % [task.get("id", ""), task.get("title", ""), task.get("hint", "") if not task.is_empty() else str(_session.balance.boxes(state).size())]
	if key == _task_key:
		return
	var changed := not _task_key.is_empty() and _task_key.get_slice("|", 0) != str(task.get("id", ""))
	_task_key = key
	# 먼 외계행성 주소는 한 줄에 적으면 가운데 소식 쪽지 밑으로 들어간다.
	_task_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if state["ship"]["mode"] == Schema.FLIGHT else TextServer.AUTOWRAP_OFF
	if task.is_empty() and Demo.on:
		_task_title.text = Say.t("체험판의 편지를 모두 전했어요")
		_task_hint.text = Ui.keep(Say.t("네 별에서 마음껏 놀아요. 다음 편지는 정식 게임에서 이어져요."))
	elif task.is_empty():
		_task_title.text = Say.t("편지를 모두 전했어요")
		var boxes: int = _session.balance.boxes(state).size()
		_task_hint.text = Ui.keep(Say.t("별의 기억에서 한 곳을 골라, 외계행성에도 우체통을 세워 봐요.") if boxes == 0 else Say.t("외계행성 %d곳에 우체통을 세웠어요. 별의 기억에서 다음 별을 골라요.") % boxes)
	else:
		_task_title.text = Ui.keep(task["title"]) if state["ship"]["mode"] == Schema.FLIGHT else Say.tight(task["title"])
		_task_hint.text = Ui.keep(task["hint"])
	if changed and not Settings.value("calm"):
		var tween := _task_title.create_tween()
		_task_title.modulate = Color(1, 1, 1, 0)
		tween.tween_property(_task_title, "modulate:a", 1.0, 0.35)


## 지워진 봉투를 든 채 지도에서 배달할 곳이 아닌 데를 살펴보는 중인가.
## 달을 골랐는데 위의 종이는 '목성으로 떠나요', 아래 단추는 '달로 떠나기'라고 서로 다른 말을 했다(2027-01-01, 아홉 번째 심사)
func _shows_around(state: Dictionary, task: Dictionary) -> bool:
	return _kind == "cosmos" and not _dueling and state["ship"]["mode"] != Schema.FLIGHT and not str(state["lost"]["held"]).is_empty() and task.has("place_id") \
			and str(_main.view.get("pick")) not in [str(task["place_id"]), _session.navigation.stopover(state)]


## 할 일 종이를 누르면: 지도에서는 가야 할 곳을 고르고, 땅에서는 편지를 받을 이웃에게 간다
func _aim_task(state: Dictionary, to: String) -> void:
	_task_to = ""
	if _kind == "cosmos" and state["ship"]["mode"] != Schema.FLIGHT and not to.is_empty():
		var stop: String = _session.navigation.stopover(state)          # 바로 갈 수 없으면 먼저 들를 곳
		_task_to = to if stop.is_empty() else stop
	elif _kind.begins_with("surface") and not to.is_empty() and to == str(state["ship"]["body_id"]) and not Maker.here(state) and not _dueling:
		_task_to = to
	_task_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE if _task_to.is_empty() else Control.MOUSE_FILTER_STOP
	_task_tag.mouse_default_cursor_shape = Control.CURSOR_ARROW if _task_to.is_empty() else Control.CURSOR_POINTING_HAND


func _on_task_input(event: InputEvent) -> void:
	if _task_to.is_empty() or not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	_task_tag.accept_event()
	if _kind == "cosmos":
		_main.view.select(_task_to, true)
	else:
		_main.view.see_addressee()


## 지도에서 고른 곳이 바뀌었다
func picked() -> void:
	if visible and not reading and not _indoors:
		_refresh_task(_session.state())


## 지워진 편지를 들고, 아는 이웃이 사는 다른 마을에 내렸다. 아직 보여 주지 않았으면 다음 편지로 떠나기 전에 그것부터 권한다.
## 어디가 맞는 마을인지는 말하지 않는다
func _brings_lost(state: Dictionary) -> bool:
	return state["ship"]["mode"] == Schema.SURFACE and not Maker.here(state) and not _dueling and LostMail.refunds(state, state["ship"]["body_id"])


## 지도에 없는 행성에서는 편지 대신 게시판의 할 일을 적는다
static func _desk_task(maker: Dictionary) -> Dictionary:
	var score := Maker.score(maker)
	if maker["wished"]:
		return {"id": "desk_out", "title": Say.t("소원이 이루어졌어요"), "hint": Say.t("더 놀다가, 로켓을 타면 하얀 구멍으로 나가요.")}
	if score >= Maker.GOAL:
		return {"id": "desk_wish", "title": Say.t("소원을 빌 수 있어요!"), "hint": Say.t("착륙장 곁의 게시판에서 소원을 하나 골라요.")}
	return {"id": "desk", "title": Say.t("게시판의 할 일 %d / %d점") % [score, Maker.GOAL], "hint": Say.t("게시판에서 골라 시작해요. %d점이면 소원을 하나 빌어요.") % Maker.GOAL}


func _refresh_fuel(state: Dictionary) -> void:
	var fuel: int = int(state["ship"]["fuel"])
	var capacity: int = _session.balance.fuel_capacity_for(state)
	var need := 0
	var post: Dictionary = _session.bond.delivery(state)
	if not post.is_empty() and post["to"] != state["ship"]["body_id"] and state["ship"]["mode"] != Schema.FLIGHT and not Maker.here(state):
		var route: Dictionary = _session.balance.route(state["ship"]["body_id"], post["to"], str(state["hero"]))
		need = int(route.get("fuel", 0))
	_rocket.show_value(float(fuel) / maxf(capacity, 1.0), "%d / %d" % [fuel, capacity],
			clampf(float(need) / maxf(capacity, 1.0), 0.0, 1.0) if need > 0 else -1.0,
			"" if need <= 0 else Say.tight(Say.t("%s까지 %d") % [Say.named(_session.catalog.short_name(post["to"])), need]),
			need > fuel and _session.navigation.postage.ready(state, post["to"]))


func show_score(strip: Control) -> void:
	_score = strip
	add_child(strip)


func _score_shown() -> bool:
	return is_instance_valid(_score) and _score.visible and not _score.is_queued_for_deletion()


## 엽서의 행성에서는 지도 대신 돌아가기가 나오고, 우표첩과 수첩은 두고 온다
func set_calling(on: bool) -> void:
	_calling = on
	_task.visible = not on
	for tool: Button in [_album_tool, _stamps_tool]:
		tool.visible = not on
	_map_tool.swap("rocket" if on else "map", Say.t("돌아가기") if on else Say.t("지도"))


func set_duel(on: bool) -> void:
	_dueling = on
	_task.visible = not on
	for tool: Button in [_album_tool, _stamps_tool, _base_tool, _map_tool]:
		tool.visible = not on


## 비행 중 왼쪽(손가락)과 오른쪽(글쇠)의 물건 단추와 쪽지를 빼고 남는 가로 자리.
func flight_room() -> Vector2:
	var tools := _tools.get_global_rect()
	for badge: Control in [_album_badge, _stamp_badge]:
		if badge.is_visible_in_tree():
			tools = tools.merge(badge.get_global_rect())
	var rim := 24.0 + Touch.side
	if Touch.on:
		return Vector2(tools.end.x + 24.0, size.x - rim)
	return Vector2(rim, tools.position.x - 24.0)


## 오른쪽 위 이름표의 아랫변. 지도의 목적지 종이가 그 밑에 붙는다.
func task_bottom() -> float:
	return _task.offset_top + _task.size.y * _task.scale.y


## 위쪽 두 종이(이름표와 할 일) 사이의 빈 하늘 [왼쪽 끝, 오른쪽 끝]
func sky() -> Vector2:
	var to: float = _task.get_global_rect().position.x if _task.visible else size.x
	if _score_shown():
		to = minf(to, _score.get_global_rect().position.x)
	# 지도에는 이름표 대신 눈금자가 있다
	var from: float = size.x - to
	var ruler: Variant = _main.view.get("ruler") if _main.view != null and is_instance_valid(_main.view) else null
	if _place.visible:
		from = _place.get_global_rect().end.x
	elif ruler is Control and ruler.visible:
		from = ruler.position.x + ruler.size.x * ruler.scale.x
	return Vector2(from, to)


## 화면을 덮고 있는 종이들. 지도의 이름표가 그 밑으로 들어가지 않게 알려 준다.
func papers() -> Array:
	var out: Array = []
	if _score_shown():
		out.append(_score.get_rect())
	for tag: Control in [_task, _tools, _help, _prompt]:
		var put_away := (tag == _tools and _level > 0) or (tag == _task and _level == 3)          # 치워서 비치지 않는 것은 자리도 차지하지 않는다
		if tag.visible and not put_away:
			out.append(tag.get_rect())
	return out


## 땅에서 화면을 덮고 있는 것 모두. 갈 곳을 알려 주는 이름표가 단추나 막대 밑에 숨지 않게 한다.
func covers() -> Array:
	var out := papers()
	for tag: Control in [_place, _hunt]:
		if tag.visible:
			out.append(tag.get_rect())
	if _jump != null and _jump.visible:
		out.append(Rect2(_jump.position, _jump.size * Vector2(1.0, 1.22)))          # 밑에 적힌 이름까지
	if _pad != null and _pad.visible:
		var wide := Vector2.ONE * Touch.mm(WalkPad.PAD)
		out.append(Rect2(_pad.home() - wide * 0.5, wide))
	return out


## 아래 가운데의 '지금 할 수 있는 일'. 빈 글이면 감춘다.
func prompt(words: String) -> void:
	if words == _prompt_text.text and _prompt.visible == not words.is_empty():
		return
	_prompt_text.text = words
	_prompt.visible = not words.is_empty()
	if Touch.on:
		_beside_jump.call_deferred()
	else:
		_centre(_prompt, 44.0 + (_help.get_combined_minimum_size().y + 14.0 if _help.visible else 0.0))
	if _prompt.visible:
		_prompt.modulate.a = 0.0
		_prompt.create_tween().tween_property(_prompt, "modulate:a", 1.0, 0.12)


## 손가락으로 노는 기기에서는 '지금 할 일'이 뛰기 도장 왼쪽에 붙는다. 오른손 엄지가 닿는 자리다.
func _beside_jump() -> void:
	_prompt.reset_size()
	var middle := _jump.position + Vector2(0, _jump.size.y * 0.5)
	if not _kind.begins_with("surface"):
		middle.x = get_viewport_rect().size.x - Touch.side - 36.0
	_prompt.position = middle - Vector2(_prompt.size.x + Touch.mm(2.4), _prompt.size.y * 0.5)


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
	_help.visible = true
	_centre(_help)
	_make_room.call_deferred()      # 단추 줄이 아직 제 폭이 아닐 수 있다. 글이 긴 말에서 지도 단추를 덮었다(2026-12-31)


## 글이 바뀌어도 늘 화면 가운데에 오도록 폭을 다시 잰다. lift: 화면 아랫변에서 떨어진 높이
func _centre(tag: Control, lift: float = 44.0) -> void:
	# 오른쪽 아래 단추 줄과 겹칠 만큼 길면 그만큼 왼쪽으로 비킨다
	if Touch.on and not _kind.begins_with("surface"):
		var from: float = 30.0 + Touch.side + _tools.get_combined_minimum_size().x * _tools.scale.x + 30.0
		lift = 22.0                       # 오른쪽에 길게 펼친 목적지 종이 밑으로 지나가게 낮춘다
		var paper: Variant = _main.view.get("card") if _main.view != null and is_instance_valid(_main.view) else null
		var room: float = size.x - from
		if paper is Control:                  # 글이 긴 말에서는 목적지 종이까지 닿으므로 그 앞에서 멈추게 줄인다
			room = size.x - 36.0 - Touch.side - paper.size.x * Touch.grow - 16.0 - from
		if tag == _help and _help.get_child_count() > 0:
			# 0.8배로 줄여도 다 못 들어가면 뒤의 것부터 뺀다. 줄만 줄이면 떠나기 단추를 덮는다
			var groups: Array = _help.get_child(-1).get_children()
			for group: Control in groups:
				group.visible = true
			for index: int in range(groups.size() - 1, 0, -1):
				if tag.get_combined_minimum_size().x * 0.8 <= room:
					break
				groups[index].visible = false
		tag.scale = Vector2.ONE * clampf(room / maxf(tag.get_combined_minimum_size().x, 1.0), 0.8, 1.0)
		tag.offset_left = from + tag.get_combined_minimum_size().x * tag.scale.x * 0.5 - size.x * 0.5
		tag.offset_right = tag.offset_left
		tag.offset_top = -lift
		tag.offset_bottom = -lift
		return
	if Touch.on and tag == _help:
		# 걷는 막대와 물건 단추 사이. 글이 긴 말에서는 그 사이에 들어갈 만큼 줄인다
		var start: float = _pad.home().x + Touch.mm(WalkPad.PAD * 0.5) + 18.0
		var stop: float = size.x - 30.0 - Touch.side - _tools.get_combined_minimum_size().x * _tools.scale.x - 18.0
		var wide: float = tag.get_combined_minimum_size().x
		tag.scale = Vector2.ONE * clampf((stop - start) / maxf(wide, 1.0), 0.8, minf(Touch.grow, 1.15))
		var middle := clampf(size.x * 0.5, start + wide * tag.scale.x * 0.5, maxf(stop - wide * tag.scale.x * 0.5, start + wide * tag.scale.x * 0.5))
		tag.offset_left = middle - size.x * 0.5
		tag.offset_right = tag.offset_left
		tag.offset_top = -lift
		tag.offset_bottom = -lift
		return
	var over: float = (size.x + tag.get_combined_minimum_size().x * tag.scale.x) * 0.5 + 24.0 - (size.x - 36.0 - Touch.side - _tools.get_combined_minimum_size().x * _tools.scale.x)
	var aside: float = -maxf(over, 0.0) if lift < 60.0 else 0.0
	tag.offset_left = aside
	tag.offset_right = aside
	tag.offset_top = -lift
	tag.offset_bottom = -lift


## 아래 단추 줄의 폭이 바뀌면(땅 ↔ 지도) 가운데 이름표의 자리를 다시 잡는다
func _make_room() -> void:
	if _help != null and _help.visible:
		_centre(_help)
	if _prompt != null and _prompt.visible and not Touch.on:
		_centre(_prompt, -_prompt.offset_bottom)


## 집 안에 들어와 있는 동안. 마을 이름표와 물건 단추를 치우고, 눈앞의 할 일만 남긴다
## decor: 내 집이면 꾸미기 단추 하나를 남긴다
func indoors(on: bool, decor: bool = false) -> void:
	_indoors = on
	_place.visible = not on
	_task.visible = not on and not _dueling and not _calling
	for tool: Button in _tools.get_children():
		if on:
			tool.set_meta("was", tool.visible)
			tool.visible = decor and tool == _base_tool
		else:
			tool.visible = tool.get_meta("was", tool.visible)
	if on:
		_hunt.visible = false
		_help.visible = false
	else:
		refresh(_session.state())
	prompt("")


func help_shown() -> bool:
	return _help.visible


func hide_help() -> void:
	if _help.visible:
		_help.visible = false
		if not Touch.on:
			_centre(_prompt)


func letter_arrived(words: String) -> void:
	_main.news(words, "letter")
	if Settings.value("calm"):
		return
	_album_tool.pivot_offset = _album_tool.size * 0.5
	var tween := _album_tool.create_tween()
	for lift: float in [-10.0, 0.0, -5.0, 0.0]:
		tween.tween_property(_album_tool, "position:y", lift, 0.14).set_trans(Tween.TRANS_QUAD)


## 종이를 읽는 동안 이름표를 물린다. 0 모두 보임, 1 아래쪽만 감춤(이야기), 2 모두 감춤(놀이·편지), 3 오른쪽만 비움(기지)
func set_quiet(level: int) -> void:
	_level = level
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
