extends Control
## 미니게임 뼈대. 놀이마다 이 스크립트를 이어받아 규칙과 그림만 채운다.
## 흐름: intro(방법 보기) → ready → play → result(별 도장). 끝나면 finished(별 수)를 알리고, 도중에 닫으면 -1.
##
## 이어받는 쪽이 채우는 것
##   info() -> {goal, how: [[글쇠 배열 또는 "", 설명] …], keys: [[글쇠 배열, 설명] …], why, style: "board"|"stage", lines: {3: …, 2: …, 1: …}}
##   prepare()                무대와 물건을 차린다(다시 할 때도 불린다)
##   begin()                  놀이 시작
##   play(delta)              놀이 중 매 프레임
##   paint(c)                 판(board) 또는 화면 전체(stage) 위의 그림
##   touch(at, kind)          마우스: down | move | up (판 좌표 또는 화면 좌표)
##   press(name)/release(name) 글쇠: left right up down act undo 1…9
##   auto_play(delta)         검증용 자동 놀이
## 끝낼 때는 finish_play(별 1~3)을 부른다.

signal finished(stars: int)

const Say := preload("res://src/core/say.gd")
const ExoWorlds := preload("res://src/content/exo_worlds.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Icons := preload("res://src/ui/icons.gd")
const Settings := preload("res://src/ui/settings.gd")
const Looks := preload("res://scenes/surface/world_looks.gd")
const Stripes := preload("res://scenes/ui/stripes.gd")
const Stamp := preload("res://scenes/ui/stamp.gd")
const Korean := preload("res://src/core/korean.gd")
const Clay := preload("res://scenes/common/clay.gd")
const Registry := preload("res://scenes/games/registry.gd")
const Alien := preload("res://src/content/alien.gd")
const Utter := preload("res://scenes/ui/utter.gd")

const KEY_NAMES := {
	KEY_A: "left", KEY_LEFT: "left", KEY_D: "right", KEY_RIGHT: "right", KEY_W: "up", KEY_UP: "up", KEY_S: "down", KEY_DOWN: "down",
	KEY_SPACE: "act", KEY_ENTER: "act", KEY_KP_ENTER: "act", KEY_F: "act", KEY_BACKSPACE: "undo", KEY_Z: "undo",
	KEY_1: "1", KEY_2: "2", KEY_3: "3", KEY_4: "4", KEY_5: "5", KEY_6: "6", KEY_7: "7", KEY_8: "8", KEY_9: "9",
	KEY_KP_1: "1", KEY_KP_2: "2", KEY_KP_3: "3", KEY_KP_4: "4", KEY_KP_5: "5", KEY_KP_6: "6", KEY_KP_7: "7", KEY_KP_8: "8", KEY_KP_9: "9",
}
const PAD_NAMES := {
	JOY_BUTTON_A: "act", JOY_BUTTON_X: "1", JOY_BUTTON_Y: "2", JOY_BUTTON_B: "3", JOY_BUTTON_DPAD_LEFT: "left", JOY_BUTTON_DPAD_RIGHT: "right",
	JOY_BUTTON_DPAD_UP: "up", JOY_BUTTON_DPAD_DOWN: "down", JOY_BUTTON_LEFT_SHOULDER: "undo",
}

var closable := true
var quiet_toasts := true       ## 놀이하는 동안 온 쪽지는 끝난 뒤에 보여 준다
var quiet_music := false       ## 소리로 하는 놀이는 배경음악을 멈춘다
var tier := 0                  ## 0~2. 친밀도가 오르면 어려워진다
var easy := false              ## 느긋하게 하기
var auto := false              ## 스스로 놀기(검증용)
var phase := "intro"
var time := 0.0                ## 놀이를 시작한 뒤 흐른 시간
var stage: Node3D              ## 3D 무대. 중계소에서는 null
var board: Control             ## 그림판(style 이 board 일 때)
var board_size := Vector2(1080, 700)
var place := ""
var _utter: Node
var hero_id := "haru"
var person: Dictionary = {}
var index := 0
var ink_a := Ui.INK
var ink_b := Ui.POSTBOX
var tint := Ui.STAMP_PAPER
var rng := RandomNumberGenerator.new()
var held: Dictionary = {}

var _main: Node
var _name := ""
var _info: Dictionary = {}
var _style := "board"
var _canvas: Control
var _papers: Control            ## 종이 이름표들이 놓이는 층
var _intro: Control
var _result: Control
var _pips: Control
var _marks: Array = []
var _pip_total := 0
var _pip_words := ""
var _balloon: PanelContainer
var _balloon_label: Label
var _balloon_left := 0.0
var _choices: HBoxContainer
var _ready_left := 0.0
var _staged := false
var _tag: PanelContainer
var _tag_goal: Label
var _guide: PanelContainer
var _earned := 0


# ───────────────────────── 이어받는 쪽이 채울 것 ─────────────────────────

func info() -> Dictionary:
	return {}


func prepare() -> void:
	pass


func begin() -> void:
	pass


func play(_delta: float) -> void:
	pass


func paint(_c: Control) -> void:
	pass


func touch(_at: Vector2, _kind: String) -> void:
	pass


func press(_name: String) -> void:
	pass


func release(_name: String) -> void:
	pass


func auto_play(_delta: float) -> void:
	pass


# ───────────────────────── 차리기 ─────────────────────────

func setup_game(main: Node, given: Dictionary) -> void:
	_main = main
	place = given["place"]
	hero_id = given["hero"]
	person = given.get("person", {})
	index = given.get("index", 0)
	tier = given.get("tier", 0)
	stage = given.get("stage")
	_staged = stage != null
	easy = Settings.value("easy")
	ink_a = Looks.ink(place, 0)
	ink_b = Looks.ink(place, 1)
	tint = Looks.board(place)
	rng.randomize()


func _ready() -> void:
	Ui.full(self, false)
	_info = info()
	var abroad: bool = _main != null and _main.session.worlds.is_exo(place)
	if abroad:
		_info.merge(ExoWorlds.game_words(place, _id()), true)
	_name = Registry.name_of(_id(), abroad)
	_style = _info.get("style", "board")
	_canvas = Control.new()
	Ui.full(_canvas)
	_canvas.draw.connect(_draw_canvas)
	add_child(_canvas)
	if _style == "board":
		board = Control.new()
		board.mouse_filter = Control.MOUSE_FILTER_IGNORE
		board.custom_minimum_size = board_size
		board.size = board_size
		board.clip_contents = true
		board.draw.connect(func() -> void: paint(board))
		add_child(board)
	_papers = Ui.full(Control.new())
	add_child(_papers)
	_build_tags()
	resized.connect(_layout)
	prepare()
	_layout()
	_show_intro()


func _layout() -> void:
	if board != null:
		board.position = ((size - board_size) * 0.5 + Vector2(0, 14)).round()
	_canvas.queue_redraw()


func _build_tags() -> void:
	# 왼쪽 위: 놀이 이름과 할 일
	var tag := Ui.paper(24, 14)
	_tag = tag
	tag.position = Vector2(28, 28)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.visible = false
	var words := Ui.column(2)
	words.add_child(Ui.title(_name, 32))
	_tag_goal = Ui.para("", 0.0, Ui.SMALL, Ui.INK_SOFT)
	words.add_child(_tag_goal)
	goal(str(_info.get("goal", "")))
	tag.add_child(words)
	_papers.add_child(tag)
	# 오른쪽 위: 닫기
	var corner := Ui.paper(6, 6)
	corner.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	corner.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	corner.offset_left = -28
	corner.offset_right = -28
	corner.offset_top = 28
	corner.add_child(Ui.icon_button("close", Say.t("놀이 그만하기 (Esc)"), close))
	_papers.add_child(corner)
	# 위 가운데: 진행 칸
	_pips = Control.new()
	_pips.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pips.draw.connect(_draw_pips)
	_papers.add_child(_pips)
	# 아래 가운데: 글쇠 안내
	_guide = Ui.paper(20, 10)
	_guide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_guide.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_guide.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_guide.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_guide.offset_top = -26
	_guide.offset_bottom = -26
	_guide.add_child(_key_line(_info.get("keys", [])))
	_guide.visible = false
	_papers.add_child(_guide)
	# 이웃의 말풍선
	_balloon = Ui.paper(20, 12)
	_balloon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_balloon_label = Ui.text("", Ui.BODY, Ui.INK)
	_balloon.add_child(_balloon_label)
	_balloon.visible = false
	_papers.add_child(_balloon)


func _id() -> String:
	return str(get_script().resource_path).get_file().trim_suffix("_game.gd")


func _key_line(list: Array) -> HBoxContainer:
	var line := Ui.row(24)
	for entry: Array in list:
		var one := Ui.row(8)
		for key_: String in entry[0]:
			one.add_child(Ui.key(key_))
		one.add_child(Ui.text(entry[1], Ui.SMALL))
		line.add_child(one)
	return line


const GOAL_WIDTH := 560.0                 ## 가운데 위의 점수 종이에 닿지 않는 폭

func goal(words: String) -> void:
	_tag_goal.text = Ui.keep(Say.tight(words))
	# 길면 두 줄로 나누되, 아랫줄에 한 낱말만 남지 않게 폭을 고른다
	var wide := Ui.font().get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL).x + 2.0
	_tag_goal.autowrap_mode = TextServer.AUTOWRAP_OFF if wide <= GOAL_WIDTH else TextServer.AUTOWRAP_WORD_SMART
	_tag_goal.custom_minimum_size.x = 0.0 if wide <= GOAL_WIDTH else minf(wide * 0.62, GOAL_WIDTH)
	_tag.reset_size()


# ───────────────────────── 방법 보기 ─────────────────────────

func _show_intro() -> void:
	phase = "intro"
	_intro = _panel(660.0)
	var body: VBoxContainer = _intro.get_meta("body")
	body.add_child(Ui.title(_name, 56))
	body.add_child(Ui.para(str(_info.get("goal", "")), 580.0, 24))
	body.add_child(Ui.gap(2))
	var rows := Ui.column(14)
	for entry: Variant in _info.get("how", []):
		var line := Ui.row(14)
		if entry is Array:
			for key_: String in entry[0]:
				line.add_child(Ui.key(key_))
			line.add_child(Ui.para(entry[1], 580.0 - 56.0 * entry[0].size() - 20.0))
		else:
			line.add_child(Ui.para(str(entry), 580.0))
		rows.add_child(line)
	body.add_child(rows)
	body.add_child(Ui.toggle(Say.t("느긋하게 하기"), easy, func(on: bool) -> void:
		easy = on
		Settings.set_value("easy", on)
	))
	var line := Ui.row(16)
	var go := Ui.action(Say.t("시작하기"), start_play, 24)
	line.add_child(go)
	line.add_child(Ui.button(Say.t("돌아가기"), close, 24))
	body.add_child(line)
	Ui.focus(go)


## 가운데 아래에 놓이는 종이 한 장. 안에 채울 칸은 meta "body".
func _panel(width: float) -> Control:
	var holder := CenterContainer.new()
	Ui.full(holder)
	var panel := Ui.paper(0, 0)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	holder.add_child(panel)
	var stack := Ui.column(0)
	panel.add_child(stack)
	stack.add_child(Stripes.new())
	var margin := MarginContainer.new()
	for edge: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + edge, 40)
	margin.add_theme_constant_override("margin_top", 26)
	margin.add_theme_constant_override("margin_bottom", 34)
	margin.custom_minimum_size.x = width
	stack.add_child(margin)
	var body := Ui.column(18)
	margin.add_child(body)
	holder.set_meta("body", body)
	_papers.add_child(holder)
	Ui.enter(holder)
	return holder


func start_play() -> void:
	if _intro != null:
		Ui.leave(_intro)
		_intro = null
	if _result != null:
		Ui.leave(_result)
		_result = null
	phase = "ready"
	_tag.visible = true
	time = 0.0
	held = {}
	_ready_left = 0.9
	_guide.visible = not _info.get("keys", []).is_empty()
	begin()


# ───────────────────────── 매 프레임 ─────────────────────────

func _process(delta: float) -> void:
	delta = minf(delta, 0.1)
	if _staged and not (is_instance_valid(stage) and stage.is_inside_tree()):
		# 화면이 걷히는 동안에는 무대가 먼저 사라진다.
		set_process(false)
		return
	if phase == "ready":
		_ready_left -= delta
		if _ready_left <= 0.0:
			phase = "play"
	elif phase == "play":
		time += delta
		if auto:
			auto_play(delta)
		if phase == "play":
			play(delta)
	if stage != null:
		stage.update(delta)
	if _balloon_left > 0.0:
		_balloon_left -= delta
		_place_balloon()
		if _balloon_left <= 0.0:
			_balloon.visible = false
	_canvas.queue_redraw()
	if board != null:
		board.queue_redraw()


func _draw_canvas() -> void:
	if _style == "board":
		var area := Rect2(board.position - Vector2(30, 30), board_size + Vector2(60, 60))
		var points := _stamp_edge(area)
		_canvas.draw_colored_polygon(_moved(points, Vector2(0, 7)), Color(Ui.NIGHT, 0.3))
		_canvas.draw_colored_polygon(points, Ui.STAMP_PAPER)
		_canvas.draw_rect(Rect2(board.position, board_size), tint)
	else:
		paint(_canvas)
	if phase == "ready":
		var at := size * Vector2(0.5, 0.42)
		words_at(_canvas, Say.t("준비!"), at, 120, Ui.PAPER, "title", Ui.INK, 26)


static func _moved(points: PackedVector2Array, by: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for point: Vector2 in points:
		out.append(point + by)
	return out


## 커다란 우표처럼 톱니가 난 판의 테두리.
static func _stamp_edge(area: Rect2) -> PackedVector2Array:
	var points := PackedVector2Array()
	var corners := [area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y)]
	for side: int in range(4):
		var from: Vector2 = corners[side]
		var to: Vector2 = corners[(side + 1) % 4]
		var along := (to - from).normalized()
		var inward := Vector2(-along.y, along.x)
		var holes := int(round(from.distance_to(to) / 33.0))
		var step := from.distance_to(to) / holes
		points.append(from)
		for hole: int in range(holes):
			var center := from + along * step * (hole + 0.5)
			for turn: int in range(9):
				var angle := PI * turn / 8.0
				points.append(center - along * cos(angle) * 8.0 + inward * sin(angle) * 8.0)
	return points


# ───────────────────────── 진행 칸 ─────────────────────────

## marks 의 값: 2 별(아주 잘함) 1 동그라미(잘함) -1 가위표(놓침). 모자란 자리는 빈 동그라미.
func pips(total: int, marks: Array, words: String = "") -> void:
	_pip_total = total
	_marks = marks
	_pip_words = words
	_pips.queue_redraw()


func _draw_pips() -> void:
	if _pip_total <= 0:
		return
	var step := 34.0 if _pip_total <= 12 else 26.0
	var font := Ui.font("bold")
	var extra := font.get_string_size(_pip_words, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL).x + 18.0 if not _pip_words.is_empty() else 0.0
	var wide := step * _pip_total + 32.0 + extra
	var area := Rect2(-wide * 0.5, 34, wide, 52)
	_pips.draw_style_box(_pip_paper(), area)
	for slot: int in range(_pip_total):
		var at := Vector2(area.position.x + 16.0 + step * (slot + 0.5), area.get_center().y)
		var mark: int = _marks[slot] if slot < _marks.size() else 0
		match mark:
			2:
				_pips.draw_colored_polygon(Stamp.star_points(at, 13.0), Ui.STAR)
			1:
				_pips.draw_circle(at, 9.0, Ui.AIRBLUE, true, -1.0, true)
			-1:
				_pips.draw_line(at + Vector2(-6, -6), at + Vector2(6, 6), Ui.INK_SOFT, 3.0, true)
				_pips.draw_line(at + Vector2(6, -6), at + Vector2(-6, 6), Ui.INK_SOFT, 3.0, true)
			_:
				_pips.draw_arc(at, 8.0, 0, TAU, 32, Ui.INK_SOFT, 2.0, true)
	if not _pip_words.is_empty():
		_pips.draw_string(font, Vector2(area.end.x - extra + 2.0, area.get_center().y + 7.0), _pip_words, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL, Ui.INK)


static func _pip_paper() -> StyleBoxFlat:
	var style := Ui.box(Ui.PAPER)
	style.shadow_color = Color(Ui.NIGHT, 0.28)
	style.shadow_size = 10
	style.shadow_offset = Vector2(0, 4)
	return style


# ───────────────────────── 말과 튀어나오는 글자 ─────────────────────────

## 이웃이 한마디 한다. 머리 위 종이에 적힌다.
func say(words: String, seconds: float = 2.6) -> void:
	if words.is_empty():
		return
	_balloon_label.text = words
	_balloon.reset_size()
	_balloon.visible = true
	_balloon_left = seconds
	_place_balloon()
	if stage != null:
		stage.guest.talk(minf(seconds, 1.4))
	_babble(words)


## 놀이하면서도 이웃은 제 말로 소리 낸다. 짧게 세 낱말까지만.
func _babble(words: String) -> void:
	if not Alien.has(place):
		Sfx.voice(1.1)
		return
	if _utter == null:
		_utter = Utter.new()
		add_child(_utter)
	var spoken: Dictionary = Alien.speak(place, Say.source(words), [])
	spoken["beats"] = (spoken["beats"] as Array).filter(func(beat: Dictionary) -> bool: return int(beat["word"]) < 3)
	_utter.play(spoken, Alien.tongue(place)["voice"], place)


func _place_balloon() -> void:
	var own := _balloon.get_combined_minimum_size()
	_balloon.size = own
	var at := Vector2(size.x - 60.0, 190.0)
	if stage != null:
		at = stage.head_of(stage.guest) + Vector2(0, -18)
	var spot := at - Vector2(own.x * 0.5, own.y)
	spot.x = clampf(spot.x, 24.0, size.x - own.x - 24.0)
	spot.y = clampf(spot.y, 112.0, size.y - own.y - 120.0)
	_balloon.position = spot.round()


## 잘했을 때 튀어 오르는 짧은 말. at 은 화면 좌표.
func pop(words: String, at: Vector2, color: Color = Ui.STAR, high: int = 54) -> void:
	var label := Ui.title(words, high, color)
	label.add_theme_color_override("font_outline_color", Ui.INK if color.get_luminance() > 0.4 else Ui.PAPER)
	label.add_theme_constant_override("outline_size", 14)
	_papers.add_child(label)
	label.reset_size()
	var spot := at - label.size * 0.5
	label.position = spot
	var tween := label.create_tween()
	if Settings.value("calm"):
		tween.tween_interval(0.7)
	else:
		tween.tween_property(label, "position", spot - Vector2(0, 56), 0.7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(label, "modulate:a", 0.0, 0.2)
	tween.tween_callback(label.queue_free)


## 아래쪽에 고를 수 있는 종이 단추를 늘어놓는다. list: [{words, icon(Texture2D, 없어도 됨), key}]
func choices(list: Array, wide: float = 210.0) -> void:
	clear_choices()
	_choices = Ui.row(18)
	_choices.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_choices.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_choices.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_choices.offset_bottom = -34
	_choices.offset_top = -34
	for slot: int in range(list.size()):
		var entry: Dictionary = list[slot]
		var name_ := str(entry.get("key", slot + 1))
		var made := Ui.button("", func() -> void:
			if phase == "play":
				press(name_)
		)
		made.focus_mode = Control.FOCUS_NONE
		var paper := Ui.outline(Ui.INK, 18, 12, 2, Ui.PAPER)
		var over := Ui.outline(Ui.INK, 18, 12, 2, Ui.PAPER_SHADE)
		for state: String in ["normal", "disabled"]:
			made.add_theme_stylebox_override(state, paper)
		for state: String in ["hover", "pressed"]:
			made.add_theme_stylebox_override(state, over)
		var tall: float = entry.get("tall", 96.0 if entry.has("icon") else 74.0)
		made.custom_minimum_size = Vector2(wide, tall)
		var line := Ui.row(12)
		Ui.full(line)
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		line.add_child(Ui.key(name_ if name_.length() < 3 else str(entry.get("cap", ""))))
		if entry.has("icon"):
			var picture := TextureRect.new()
			picture.texture = entry["icon"]
			picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			picture.custom_minimum_size = Vector2(tall - 24.0, tall - 24.0)
			picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
			line.add_child(picture)
		line.add_child(Ui.text(entry["words"], entry.get("size", 26), Ui.INK, true))
		made.add_child(line)
		_choices.add_child(made)
	_guide.visible = false
	_papers.add_child(_choices)
	for made: Button in _choices.get_children():
		made.custom_minimum_size.x = maxf(wide, (made.get_child(0) as Control).get_combined_minimum_size().x + 40.0)


func clear_choices() -> void:
	if is_instance_valid(_choices):
		_choices.queue_free()
	_choices = null


func mark_choice(slot: int, on: bool = true) -> void:
	if not is_instance_valid(_choices) or slot >= _choices.get_child_count():
		return
	var made: Button = _choices.get_child(slot)
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		made.add_theme_stylebox_override(state, Ui.outline(Ui.AIRBLUE if on else Ui.INK, 18, 12, 6 if on else 2, Ui.PAPER))


## 두 사람이 겨루는 놀이의 점수판: 이름과 채워지는 별 칸.
func versus(c: Control, own: int, other: int, need: int) -> void:
	var font := Ui.font("bold")
	var name_a := Say.t("나")
	var name_b := str(person.get("name", Say.t("이웃")))
	var wide_a := font.get_string_size(name_a, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.BODY).x
	var wide_b := font.get_string_size(name_b, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.BODY).x
	var step := 34.0
	var wide := wide_a + wide_b + step * need * 2.0 + 116.0
	var area := Rect2((c.size.x - wide) * 0.5, 30, wide, 60)
	c.draw_style_box(_pip_paper(), area)
	var y := area.get_center().y
	var x := area.position.x + 22.0
	c.draw_string(font, Vector2(x, y + 8.0), name_a, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.BODY, Ui.INK)
	x += wide_a + 12.0
	for slot: int in range(need):
		_score_star(c, Vector2(x + step * (slot + 0.5), y), slot < own)
	x += step * need + 22.0
	words_at(c, ":", Vector2(x, y - 2.0), 28)
	x += 22.0
	for slot: int in range(need):
		_score_star(c, Vector2(x + step * (slot + 0.5), y), need - 1 - slot < other)
	x += step * need + 12.0
	c.draw_string(font, Vector2(x, y + 8.0), name_b, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.BODY, Ui.INK)


func _score_star(c: Control, at: Vector2, full: bool) -> void:
	if full:
		c.draw_colored_polygon(Stamp.star_points(at, 14.0), Ui.STAR)
	else:
		var ring := Stamp.star_points(at, 12.0)
		ring.append(ring[0])
		c.draw_polyline(ring, Ui.INK_SOFT, 2.0, true)


# ───────────────────────── 끝 ─────────────────────────

func finish_play(stars: int) -> void:
	if phase == "result":
		return
	phase = "result"
	_tag.visible = false
	_earned = clampi(stars, 0, 3)
	_guide.visible = false
	_balloon.visible = false
	_balloon_left = 0.0
	clear_choices()
	if stage != null and _earned >= 2:
		stage.hero.cheer(1.6)
		stage.guest.cheer(1.8)
		stage.cheer_crowd()
	Sfx.play("mission" if _earned >= 2 else "good")
	await get_tree().create_timer(0.1 if auto else 0.8).timeout
	if is_inside_tree():
		_show_result()


func _show_result() -> void:
	_result = _panel(680.0)
	var body: VBoxContainer = _result.get_meta("body")
	var stamps := Control.new()
	stamps.custom_minimum_size = Vector2(0, 118)
	var shown := [0]
	stamps.draw.connect(func() -> void: _draw_stars(stamps, shown[0]))
	body.add_child(stamps)
	var lines: Dictionary = _info.get("lines", {})
	body.add_child(Ui.para(str(lines.get(_earned, "")), 600.0, 26))
	var why := Ui.column(6)
	why.add_child(Ui.text(str(_info.get("why_title", Say.t("이 놀이에 담긴 우주"))), Ui.SMALL, Ui.AIRBLUE, true))
	why.add_child(Ui.para(str(_info.get("why", "")), 600.0))
	body.add_child(why)
	var line := Ui.row(16)
	var again := Ui.action(Say.t("다시 하기"), restart, 24) if _earned < 2 else Ui.button(Say.t("다시 하기"), restart, 24)
	var home := Ui.button(_home_words(), leave, 24) if _earned < 2 else Ui.action(_home_words(), leave, 24)
	line.add_child(again if _earned < 2 else home)
	line.add_child(home if _earned < 2 else again)
	body.add_child(line)
	Ui.focus(line.get_child(0))
	# 별 도장을 하나씩 쾅
	for number: int in range(_earned):
		await get_tree().create_timer(0.05 if auto else (0.45 if number == 0 else 0.34)).timeout
		if not is_inside_tree():
			return
		shown[0] = number + 1
		stamps.queue_redraw()
		Sfx.play("stamp")


func _home_words() -> String:
	return Say.t("마을로 돌아가기") if stage != null else Say.t("지도로 돌아가기")


func _draw_stars(c: Control, count: int) -> void:
	for slot: int in range(3):
		var at := Vector2(58.0 + slot * 124.0, 59.0)
		if slot < count:
			c.draw_set_transform(at, [-0.12, 0.07, -0.05][slot], Vector2.ONE)
			c.draw_arc(Vector2.ZERO, 50.0, 0, TAU, 96, Ui.STAR, 5.0, true)
			c.draw_arc(Vector2.ZERO, 42.0, 0, TAU, 96, Ui.STAR, 1.5, true)
			c.draw_colored_polygon(Stamp.star_points(Vector2.ZERO, 32.0), Ui.STAR)
			c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			var steps := 24
			for dash: int in range(steps):
				c.draw_arc(at, 48.0, TAU * dash / steps, TAU * (dash + 0.55) / steps, 6, Ui.PAPER_EDGE, 2.5, true)


func leave() -> void:
	finished.emit(_earned)


func close() -> void:
	finished.emit(_earned if phase == "result" else -1)


func restart() -> void:
	if _result != null:
		Ui.leave(_result)
		_result = null
	pips(0, [])
	if stage != null:
		stage.reset()
	prepare()
	start_play()


# ───────────────────────── 입력 ─────────────────────────

func _gui_input(event: InputEvent) -> void:
	if phase != "play":
		return
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		var kind := "down" if event.pressed else "up"
		if event.button_index == MOUSE_BUTTON_RIGHT:
			kind = "right" if event.pressed else ""
		if not kind.is_empty():
			touch(_local(event.position), kind)
		accept_event()
	elif event is InputEventMouseMotion:
		touch(_local(event.position), "move")


func _local(at: Vector2) -> Vector2:
	return at - board.position if board != null else at


func _unhandled_input(event: InputEvent) -> void:
	var name_ := ""
	if event is InputEventKey:
		if event.echo:
			return
		name_ = KEY_NAMES.get(event.physical_keycode, "")
	elif event is InputEventJoypadButton:
		name_ = PAD_NAMES.get(event.button_index, "")
	if name_.is_empty():
		return
	get_viewport().set_input_as_handled()
	if phase != "play":
		return
	if event.is_pressed():
		held[name_] = true
		press(name_)
	else:
		held.erase(name_)
		release(name_)


# ───────────────────────── 판 놀이 도우미 ─────────────────────────

## 판으로 하는 놀이: 주인공은 왼쪽, 이웃은 오른쪽에 서서 함께 본다.
func sit_beside_board() -> void:
	if stage == null:
		return
	stage.put(stage.hero, -15.7, -1.0, -5.0, 9.0)
	stage.put(stage.guest, 15.7, -1.0, 5.0, 9.0)
	stage.view(Vector3(0, 8.5, 31), Vector3(0, 5.2, 0))


## 판 위에 놓는 글. 줄이 바뀌며, 바꿀 때는 write() 를 쓴다.
func board_text(area: Rect2, words: String = "", high: int = Ui.BODY, color: Color = Ui.INK) -> Label:
	var label := Ui.para(words, area.size.x, high, color)
	label.position = area.position
	label.size = area.size
	board.add_child(label)
	return label


static func write(label: Label, words: String) -> void:
	label.text = Ui.keep(words)


## 두 잉크로 찍은 색. 0 종이, 1 진한 잉크, 2 밝은 잉크, 3 두 잉크가 겹친 색
func ink(number: int) -> Color:
	match number:
		0: return Ui.STAMP_PAPER
		1: return ink_a
		2: return ink_b
	return Color(ink_a.r * ink_b.r, ink_a.g * ink_b.g, ink_a.b * ink_b.b).lerp(ink_a, 0.18)


## 글쇠 모양을 그림으로.
func key_at(c: CanvasItem, name_: String, at: Vector2, on: bool = false) -> void:
	var font := Ui.font("bold")
	var wide := maxf(font.get_string_size(name_, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL).x + 20.0, 34.0)
	var style := Ui.outline(Ui.INK, 0, 0, 2, Ui.STAR if on else Ui.STAMP_PAPER)
	style.border_width_bottom = 4
	c.draw_style_box(style, Rect2(at - Vector2(wide * 0.5, 17), Vector2(wide, 34)))
	words_at(c, name_, at + Vector2(0, -1), Ui.SMALL)


# ───────────────────────── 그리는 도우미 ─────────────────────────

## 가운데를 at 에 맞춘 글 한 줄.
## most 를 주면 그 폭에 들어가게 글자를 줄인다
func words_at(c: CanvasItem, words: String, at: Vector2, high: int = 26, color: Color = Ui.INK, kind: String = "bold", outline: Color = Ui.CLEAR, thick: int = 0, most: float = 0.0) -> void:
	Say.drawn(words)
	var font := Ui.font(kind)
	if most > 0.0:
		high = Ui.fitted(words, kind, high, most)
	var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, high).x
	var base := at + Vector2(-wide * 0.5, (font.get_ascent(high) - font.get_descent(high)) * 0.5)
	if thick > 0:
		c.draw_string_outline(font, base, words, HORIZONTAL_ALIGNMENT_LEFT, -1, high, thick, outline)
	c.draw_string(font, base, words, HORIZONTAL_ALIGNMENT_LEFT, -1, high, color)


## 눈금이나 표 옆에 붙는 글. side 가 1 이면 at 에서 시작하고, -1 이면 at 에서 끝난다.
func words_beside(c: CanvasItem, words: String, at: Vector2, side: int, high: int = 26, color: Color = Ui.INK, kind: String = "bold", outline: Color = Ui.CLEAR, thick: int = 0) -> void:
	var wide := Ui.font(kind).get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, high).x
	words_at(c, words, at + Vector2(wide * 0.5 * side, 0), high, color, kind, outline, thick)


## 두 잉크로 찍은 듯한 도형: 색은 조금 어긋나게, 윤곽은 또렷하게.
func print_shape(c: CanvasItem, points: PackedVector2Array, fill: Color, line: Color, wide: float = 4.0) -> void:
	c.draw_colored_polygon(_moved(points, Vector2(4, 4)), fill)
	var closed := points.duplicate()
	closed.append(points[0])
	c.draw_polyline(closed, line, wide, true)


func print_disc(c: CanvasItem, at: Vector2, radius: float, fill: Color, line: Color, wide: float = 4.0) -> void:
	c.draw_circle(at + Vector2(3, 3), radius, fill, true, -1.0, true)
	c.draw_arc(at, radius, 0, TAU, 64, line, wide, true)


func paper_box(c: CanvasItem, area: Rect2, fill: Color = Ui.STAMP_PAPER, line: Color = Ui.INK, wide: int = 2) -> void:
	c.draw_style_box(Ui.outline(line, 0, 0, wide, fill), area)


## 정해진 폭 안에서 0..1 을 보여 주는 자. 표시는 삼각형 바늘.
func ruler(c: CanvasItem, area: Rect2, value: float, good: Vector2, best: Vector2) -> void:
	paper_box(c, area.grow(8), Ui.PAPER)
	c.draw_rect(Rect2(area.position + Vector2(area.size.x * good.x, 0), Vector2(area.size.x * (good.y - good.x), area.size.y)), Color(Ui.AIRBLUE, 0.45))
	c.draw_rect(Rect2(area.position + Vector2(area.size.x * best.x, 0), Vector2(area.size.x * (best.y - best.x), area.size.y)), Ui.STAR)
	for tick: int in range(11):
		var x := area.position.x + area.size.x * tick / 10.0
		c.draw_line(Vector2(x, area.end.y - (16.0 if tick % 5 == 0 else 9.0)), Vector2(x, area.end.y), Ui.INK, 2.0)
	var needle := area.position.x + area.size.x * clampf(value, 0.0, 1.0)
	c.draw_colored_polygon(PackedVector2Array([Vector2(needle, area.position.y + area.size.y * 0.7), Vector2(needle - 13, area.position.y - 16), Vector2(needle + 13, area.position.y - 16)]), Ui.POSTBOX)
	c.draw_line(Vector2(needle, area.position.y - 10), Vector2(needle, area.end.y), Ui.POSTBOX, 3.0)
