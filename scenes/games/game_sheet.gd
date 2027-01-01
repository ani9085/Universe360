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
##
## 둘이 할 수 있는 놀이는 info() 에 duo: {goal, how, moves: [[글쇠 이름 배열, 설명] …], judge: 이웃이 구경할 자리} 를 더하고
##   press_by(who, name)      자리마다 들어온 글쇠. 0 왼쪽, 1 오른쪽
##   release_by(who, name)    그 글쇠를 뗐다
##   do_deed(who, what)       그 자리가 한 일을 판에 옮긴다. 놀이는 스스로 고치지 말고 deed(who, what) 를 부른다.
##   can_take(who, what)      다른 컴퓨터에서 온 일을 지금 옮길 수 있는가. 아직이면 기다렸다가 옮긴다.
## 끝낼 때는 finish_duo(이긴 자리, 막상막하였나)를 부른다.
## 한 화면에서 겨루지 않고 힘을 모을 수도 있는 놀이는 duo 안에 team: {goal, how, lines, usual: 처음부터 이쪽인가} 를 더 적는다.
##   그때는 team 이 참이고, 끝낼 때 finish_team(별 1~3)을 부른다. 시합과 다른 컴퓨터의 친구와는 늘 겨룬다.
##   duo 안에 only_team 을 적으면 겨루는 길 없이 늘 힘을 모은다(둘이서 한 통).
## deed 를 거친 일은 wire 로도 나가므로, 다른 컴퓨터에 앉은 친구와도 같은 규칙으로 놀 수 있다.

signal finished(stars: int)
signal wants_fresh                 ## 시범이 끝났다. 무대부터 새로 차려 같은 놀이를 다시 펼쳐 달라

const Say := preload("res://src/core/say.gd")
const ExoWorlds := preload("res://src/content/exo_worlds.gd")
const Gauge := preload("res://scenes/ui/gauge.gd")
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
const Touch := preload("res://src/ui/touch.gd")
const Thumbs := preload("res://scenes/games/thumbs.gd")
const Seats := preload("res://scenes/games/seats.gd")
const Wire := preload("res://src/link/wire.gd")
const Dances := preload("res://src/content/dances.gd")
const Plays := preload("res://src/content/plays.gd")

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
const HANDS_REST := 0.4               ## 놀이가 끝나고 손이 이만큼(초) 쉬어야 글쇠가 결과 종이의 단추를 누른다
var _resting: Control           ## 손이 쉬면 고른 것으로 해 둘 단추
var _rest_left := 0.0
var phase := "intro"
var time := 0.0                ## 놀이를 시작한 뒤 흐른 시간
var stage: Node3D              ## 3D 무대. 중계소에서는 null
var board: Control             ## 그림판(style 이 board 일 때)
var board_size := Vector2(1080, 700)
var _by_board := false           ## 양옆에 앉은 놀이만 화면을 맞출 때 카메라도 옮긴다
var board_heed := Rect2()      ## 그림판 안에서 지금 봐야 할 자리. 말풍선이 덮지 않는다
var place := ""
var ground := "":              ## 발밑의 행성. 내 행성에서 이웃과 놀 때만 이웃의 마을(place)과 다르다
	get: return place if ground.is_empty() else ground
var _solo := false             ## 놀이 푯말의 놀이. 기록을 재는 것이라 둘이 하기를 고르지 않는다
var _utter: Node
var hero_id := "haru"
var person: Dictionary = {}
var index := 0
var ink_a := Ui.INK
var ink_b := Ui.POSTBOX
var tint := Ui.STAMP_PAPER
var rng := RandomNumberGenerator.new()
var held: Dictionary = {}
var duo := false               ## 둘이 하기
var team := false              ## 둘이 겨루지 않고 힘을 모은다
var friend_id := ""            ## 오른쪽 자리의 집배원
var here: Array = [true, true] ## 이 컴퓨터에서 맡은 자리인가
var held_by: Array = [{}, {}]
var first := 0                 ## 이번 판을 먼저 하는 자리
var wire := Callable()         ## 다른 컴퓨터로 한 일을 보내는 길
var reward := true             ## 끝나면 별을 받는가
var pay := Callable()          ## (별) → 이 놀이의 결과로 부른 쪽이 할 명령. 있으면 결과 종이에 이번에 받는 것을 적는다
var deal := RandomNumberGenerator.new()      ## 두 컴퓨터가 똑같이 뽑아야 하는 운. 씨앗을 나누어 쓴다

var _main: Node
var _name := ""
var _info: Dictionary = {}
var _style := "board"
var _canvas: Control
var _papers: Control            ## 종이 이름표들이 놓이는 층
var _intro: Control
var _result: Control
var _pips: Control
var _shut: Control                ## 오른쪽 위 닫기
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
var _tag_name: Label
var _tag_goal: Label
var _guide: PanelContainer
var _earned := 0
var _kept := -1                     ## 다시 하기 전에 끝까지 한 판 가운데 가장 많이 딴 별. 새 판을 그만두어도 남는다
var _winner := -1
var _later_cheer: Tween        ## 진 쪽은 잠깐 뒤에 손뼉을 친다. 다음 판으로 넘어가면 멈춘다
var _thumbs: Control           ## 손가락으로 노는 기기에서 놓는 엄지 단추들(thumbs.gd)
var _duo_only := false         ## 이웃과 하기로 바꿀 수 없다('같이 놀기'에서 골라 왔을 때)
var _sticks_held: Dictionary = {}
var _inbox: Array = []         ## 다른 컴퓨터에서 온 일 [[자리, 한 일], …]
var _in_race := false          ## 멀리 가기 시합의 한 판. 다시 할 수 없다
var _pal: RefCounted           ## 다른 컴퓨터에 앉은 친구와의 말길(src/link/pal.gd)
var _bout := 1                ## 이 놀이에서 몇 번째 판인가. 한 화면에서도 센다
var _pal_set := false              ## 내가 준비를 마쳤는가
var _seed := 0                 ## 두 컴퓨터가 함께 쓰는 씨앗
var _go_button: Button
var _demo_paper: Control             ## 시범을 보이는 동안 글쇠를 알려 주는 종이
var _caps: Array = []          ## 그 종이의 글쇠 [[글쇠 그림, 글쇠 이름, 켜졌는가], …]
var _lit: Dictionary = {}      ## 방금 누른 글쇠 → 켜 둘 시간
var demo := false              ## 시범을 보이는 중인가
static var _last_friend := ""
static var _back: Dictionary = {}      ## 시범을 보고 돌아온 놀이가 이어받을 것 {id, duo, friend}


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


func press_by(_who: int, _name: String) -> void:
	pass


func release_by(_who: int, _name: String) -> void:
	pass


func do_deed(_who: int, _what: Dictionary) -> void:
	pass


func can_take(_who: int, _what: Dictionary) -> bool:
	return true


# ───────────────────────── 차리기 ─────────────────────────

func setup_game(main: Node, given: Dictionary) -> void:
	_main = main
	place = given["place"]
	ground = given.get("ground", "")
	_solo = given.get("solo", false)
	hero_id = given["hero"]
	person = given.get("person", {})
	index = given.get("index", 0)
	tier = given.get("tier", 0)
	stage = given.get("stage")
	_staged = stage != null
	easy = Settings.value("easy")
	reward = given.get("reward", true)
	first = int(given.get("first", 0))
	_in_race = given.get("race", false)
	easy = given.get("easy", easy)
	_duo_only = given.has("friend")
	if given.has("pal"):
		take_pal(given["pal"])
	duo = _duo_only
	friend_id = str(given.get("friend", ""))
	here = given.get("here", [true, true])
	ink_a = Looks.ink(place, 0)
	ink_b = Looks.ink(place, 1)
	tint = Looks.board(place)
	rng.randomize()
	_seed = int(given.get("seed", rng.randi()))
	deal.seed = _seed


func _ready() -> void:
	Ui.full(self, false)
	_info = info()
	if _solo:
		_info.erase("duo")
	var abroad: bool = _main != null and not _solo and _main.session.worlds.is_exo(place)
	if abroad:
		_info.merge(ExoWorlds.game_words(place, _id()), true)
	_name = Registry.name_of(_id(), abroad)
	_style = _info.get("style", "board")
	if Touch.on:
		_thumbs = Thumbs.new()
		_thumbs.named.connect(_on_name)
		Touch.bells = "act" in _thumb_plan()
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
	if _thumbs != null:
		_thumbs.visible = false
		add_child(_thumbs)
	_papers = Ui.full(Control.new())
	add_child(_papers)
	_build_tags()
	resized.connect(_layout)
	prepare()
	if _back.get("id", "") == _id() and not _duo_only and _back["duo"]:
		duo = true
		friend_id = _back["friend"]
	_back = {}
	team = _starts_as_team()
	if duo:
		_seat_friend()
	_layout()
	_show_intro()
	if stage != null:
		stage.lean(_aside(), true)


func _layout() -> void:
	if board != null:
		if Touch.on:
			_fit_board()
		else:
			board.position = ((size - board_size) * 0.5 + Vector2(0, 14)).round()
		if _by_board and board.visible:
			_frame_board()
	if _thumbs != null and not _thumbs.get_children().is_empty():
		_set_thumbs()
	_canvas.queue_redraw()


# ───────────────────────── 손가락으로 노는 기기 ─────────────────────────

const PIPS := 92.0                  ## 위 가운데 진행 칸이 차지하는 높이

## 판을 화면에 들어가는 만큼 키운다. 위에는 진행 칸이, 왼쪽에는 이름과 할 일이 놓인다.
func _fit_board() -> void:
	var room := Vector2(size.x - 2.0 * _beside_board(), size.y - PIPS - 12.0)
	var times := clampf(minf(room.x / (board_size.x + 60.0), room.y / (board_size.y + 60.0)), 0.8, 1.6)
	board.scale = Vector2.ONE * times
	board.position = Vector2((size.x - board_size.x * times) * 0.5, PIPS + (size.y - PIPS - 12.0 - board_size.y * times) * 0.5).round()


## 끝난 판을 결과 종이가 가리지 않게 종이 위 빈자리로 올린다. 마지막 모습을 보면서 결과를 읽는다.
func _lift_board(delta: float) -> void:
	var rim := 30.0
	var foot := (_result.get_child(0) as Control).get_global_rect().position.y - 22.0
	var under := _pips.position.y + 98.0 * _pips.scale.y       # 진행 칸 바로 아래
	if _pip_total <= 0 or foot - under - rim * 2.0 < board_size.y * 0.5:
		_pips.visible = false              # 낮은 화면에서는 진행 칸보다 판이 먼저다. 별은 결과 종이에도 있다
	var head := under if _pips.visible else 16.0
	var times := minf(board.scale.x, (foot - head - rim * 2.0) / board_size.y)
	if times < 0.2:                      # 종이가 화면을 거의 채우면 그대로 둔다
		return
	var spot := Vector2((size.x - board_size.x * times) * 0.5, head + rim + (foot - head - rim * 2.0 - board_size.y * times) * 0.5)
	var part := 1.0 if Settings.value("calm") else 1.0 - exp(-9.0 * delta)
	board.scale = board.scale.lerp(Vector2.ONE * times, part)
	board.position = board.position.lerp(spot, part)


## 판 양옆에 비워 두는 폭
func _beside_board() -> float:
	var gap := (size.x - (board_size.x + 60.0) * clampf((size.y - PIPS - 12.0) / (board_size.y + 60.0), 0.8, 1.6)) * 0.5
	if not _by_board:
		return clampf(gap, 250.0, 420.0)
	# 양쪽에 인형이 서면 투구 지름과 카메라 구멍까지 비킨다. 양옆 여백의 가운데에 얼굴을 둔다.
	var usable := maxf(0.0, size.x - 2.0 * Touch.side)
	return Touch.side + clampf(gap - Touch.side, usable * 0.19, usable * 0.22)


func _thumb_plan() -> Array:
	return Thumbs.plan(_id(), _sharing(), duo)


func _set_thumbs() -> void:
	var moves: Array = []
	if duo:
		moves = _info["duo"]["moves"]
	else:
		for entry: Array in _info.get("keys", []):
			moves.append([(entry[0] as Array).map(func(key_: String) -> String: return Thumbs.NAMES.get(key_, key_)), entry[1]])
	_thumbs.faces = thumb_faces()
	_thumbs.set_out(_id(), _sharing(), duo, moves, [0, 1].filter(by_finger))


## 고르는 놀이가 엄지 단추에 붙일 그림들
func thumb_faces() -> Array:
	return []


## 방법을 적은 줄들. 손가락으로 노는 기기에서는 글쇠 대신 손가락 표시와 단추 그림을 보인다.
func _how_rows() -> Array:
	var how: Array = _rules().get("how", [])
	return Thumbs.told(_id(), how, _thumb_plan()) if Touch.on else how


func _build_tags() -> void:
	# 왼쪽 위: 놀이 이름과 할 일
	var tag := Ui.paper(24, 14)
	_tag = tag
	tag.position = Vector2(28, 28)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.visible = false
	var words := Ui.column(2)
	_tag_name = Ui.title(_name, 32)
	words.add_child(_tag_name)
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
	var keys: Array = _info.get("keys", [])
	if Touch.on:
		keys = Thumbs.guide(_id(), keys, _thumb_plan())
	_guide.set_meta("bare", keys.is_empty())
	_guide.add_child(_key_line(keys))
	_shut = corner
	if Touch.on:
		_grow_tags()
		add_to_group(Touch.FITS)
	add_to_group(Seats.PADS)
	_guide.visible = false
	_papers.add_child(_guide)
	# 이웃의 말풍선
	_balloon = Ui.paper(20, 12)
	_balloon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_balloon_label = Ui.text("", Ui.BODY, Ui.INK)
	_balloon.add_child(_balloon_label)
	_balloon.visible = false
	_papers.add_child(_balloon)


## 손가락으로 노는 기기에서는 이름표를 키워 구석에 붙인다
func _grow_tags() -> void:
	for part: Array in [[_tag, Vector2.ZERO], [_shut, Vector2(1, 0)], [_guide, Vector2(0.5, 1)]]:
		Ui.enlarge(part[0], part[1])
	_pips.scale = Vector2.ONE * Touch.grow
	_pips.offset_top = 34.0 - 34.0 * Touch.grow - 12.0
	if _style == "board":                  # 판을 가리지 않게 왼쪽 아래 구석에 붙인다
		_guide.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		_guide.grow_horizontal = Control.GROW_DIRECTION_END
		_guide.pivot_offset_ratio = Vector2(0, 1)
		_guide.offset_left = 20 + Touch.side
		_guide.offset_right = _guide.offset_left
	_tag.position = Vector2(20 + Touch.side, 20)
	_shut.offset_left = -20 - Touch.side
	_shut.offset_right = -20 - Touch.side
	_shut.offset_top = 20


## 놀이하는 도중에 화면 크기가 바뀌었을 때
func refit() -> void:
	_grow_tags()
	goal(_tag_goal.text)
	_layout()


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


const SIDE_GAP := 28.0
const GOAL_WIDTH := 560.0                 ## 가운데 위의 점수 종이에 닿지 않는 폭

func goal(words: String) -> void:
	_tag_goal.text = Ui.keep(Say.tight(words))
	# 길면 두 줄로 나누되, 아랫줄에 한 낱말만 남지 않게 폭을 고른다
	var wide := Ui.font().get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL).x + 2.0
	var most := GOAL_WIDTH
	if Touch.on:                       # 판 옆의 좁은 자리에 세로로 길게 적는다
		most = (_beside_board() - 20.0 - Touch.side) / Touch.grow - 60.0 if _style == "board" else GOAL_WIDTH / Touch.grow
	_tag_goal.autowrap_mode = TextServer.AUTOWRAP_OFF if wide <= most else TextServer.AUTOWRAP_WORD_SMART
	_tag_goal.custom_minimum_size.x = 0.0 if wide <= most else (most if _style == "board" and Touch.on else minf(wide * 0.62, most))
	# 놀이 이름도 같은 폭 안에 선다. 많이 길면 두 줄로 쓴다
	var room := most if _style == "board" and Touch.on else (GOAL_WIDTH - 30.0) / (Touch.grow if Touch.on else 1.0)
	var high: int = maxi(24, Ui.fitted(_name, "title", 32, room))
	_tag_name.add_theme_font_size_override("font_size", high)
	var folded: bool = Ui.font("title").get_string_size(_name, HORIZONTAL_ALIGNMENT_LEFT, -1, high).x > room
	_tag_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if folded else TextServer.AUTOWRAP_OFF
	_tag_name.custom_minimum_size.x = room if folded else 0.0
	_tag.reset_size()


# ───────────────────────── 방법 보기 ─────────────────────────

func _show_intro() -> void:
	phase = "intro"
	var beside := _aside() > 0.0
	_intro = _panel(CARD_DUO if duo else CARD, false, beside)
	if stage != null:
		stage.lean(_aside())
	var body: VBoxContainer = _intro.get_meta("body")
	var wide := (CARD_DUO if duo else CARD) - 80.0
	var told := _rules()
	var head := Ui.column(4)
	head.add_child(Ui.text(Plays.kind(_id()), Ui.SMALL, Ui.AIRBLUE, true))
	head.add_child(Ui.title(_name, Ui.fitted(_name, "title", 56, wide)))
	head.add_child(Ui.para(Plays.about(_id()), wide))
	body.add_child(head)
	body.add_child(Ui.para(str(told.get("goal", "")), wide, 24))
	(body.get_child(-1) as Label).add_theme_font_override("font", Ui.font("bold"))
	if _info.has("duo") and not _duo_only:
		var who := HFlowContainer.new()
		who.custom_minimum_size.x = wide
		who.add_theme_constant_override("h_separation", 12)
		who.add_theme_constant_override("v_separation", 10)
		who.add_child(Ui.choice(Say.t("%s 하기") % Korean.josa(str(person.get("name", Say.t("이웃"))), "와"), not duo, set_duo.bind(false)))
		who.add_child(Ui.choice(Say.t("옆 친구와 둘이 하기"), duo and _pal == null, set_duo.bind(true)))
		if _main.link != null:
			for seat: int in _main.link.friends_at(place):
				who.add_child(Ui.choice(Say.t("%s 겨루기") % Korean.josa(_main.link.hero_name(seat), "와"), _pal != null and _pal.partner == seat, _ask_friend.bind(seat)))
		body.add_child(who)
	if _can_team():
		var ways := Ui.row(12)
		ways.add_child(Ui.choice(Say.t("겨루기"), not team, set_team.bind(false)))
		ways.add_child(Ui.choice(Say.t("힘 모으기"), team, set_team.bind(true)))
		body.add_child(ways)
	body.add_child(Ui.gap(2))
	if duo:
		body.add_child(_seat_cards())
	var rows := Ui.column(14)
	for entry: Variant in _how_rows():
		var line := Ui.row(14)
		if entry is Array:
			for key_: String in entry[0]:
				line.add_child(Ui.key(key_))
			line.add_child(Ui.para(entry[1], wide - 56.0 * entry[0].size() - 20.0))
		else:
			line.add_child(Ui.para(str(entry), wide))
		rows.add_child(line)
	body.add_child(rows)
	if _pal == null:                 # 다른 컴퓨터의 친구와는 부른 쪽의 빠르기로 맞춘다
		body.add_child(Ui.toggle(Say.t("느긋하게 하기"), easy, func(on: bool) -> void:
			easy = on
			Settings.set_value("easy", on)
		))
	var line := Ui.row(16)
	var go := Ui.action(Say.t("시작하기"), _begin, 24)
	_go_button = go
	line.add_child(go)
	if _pal == null:
		line.add_child(Ui.button(Say.t("시범 보기"), show_how, 24))
	line.add_child(Ui.button(Say.t("돌아가기"), close, 24))
	body.add_child(line)
	Ui.focus(go)


var _grown := 1.0              ## 작은 화면에서 방법 종이를 키운 곱
const CARD := 660.0
const CARD_DUO := 760.0


## 무대에서 하는 놀이는 종이를 왼쪽에 펼치고 그만큼 무대를 오른쪽으로 비켜 세운다. 종이에 가려지는 화면 폭
func _aside() -> float:
	if stage == null or _style != "stage" or phase != "intro":
		return 0.0
	return ((CARD_DUO if duo else CARD) + SIDE_GAP) * _grown


# ───────────────────────── 시범 ─────────────────────────

## 놀이가 스스로 노는 모습을 보여 준다. 누르는 글쇠에 불이 들어온다. 아무 글쇠나 누르면 방법을 보는 종이로 돌아온다.
func show_how() -> void:
	if phase != "intro" or _pal != null:
		return
	demo = true
	auto = true
	start_play()
	_guide.visible = false
	_demo_paper = Ui.paper(24, 18)
	_demo_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_demo_paper.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_demo_paper.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_demo_paper.offset_left = 28
	_demo_paper.offset_top = -28
	_demo_paper.offset_bottom = -28
	var wide := 300.0 if _style == "board" else 440.0
	var body := Ui.column(10)
	_demo_paper.add_child(body)
	body.add_child(Ui.text(Say.t("시범을 보고 있어요"), Ui.HEAD, Ui.INK, true))
	_caps = []
	for entry: Variant in _how_rows():
		if entry is Array:
			var line := Ui.row(10)
			for name_: String in entry[0]:
				line.add_child(_demo_cap(name_))
			line.add_child(Ui.para(entry[1], maxf(wide - 46.0 * entry[0].size() - 20.0, 170.0), Ui.SMALL))
			body.add_child(line)
	if duo:
		for who: int in range(2):
			for move: Array in _info["duo"]["moves"]:
				var line := Ui.row(8)
				line.add_child(Ui.text(seat_name(who), Ui.SMALL, Seats.INKS[who], true))
				if not by_finger(who):
					for name_: String in move[0]:
						line.add_child(_demo_cap(cap(who, name_), "%d%s" % [who, name_]))
				line.add_child(Ui.text(move[1], Ui.SMALL))
				body.add_child(line)
	body.add_child(Ui.para(Say.t("아무 글쇠나 누르면 돌아가요."), wide, Ui.SMALL, Ui.INK_SOFT))
	_papers.add_child(_demo_paper)
	if Touch.on:
		_demo_paper.offset_left = 20 + Touch.side
		Ui.enlarge(_demo_paper, Vector2(0, 1))
	Ui.enter(_demo_paper)


const CAP_NAMES := {"Space": "act", "←": "left", "→": "right", "↑": "up", "↓": "down", "Z": "undo"}


func _demo_cap(words: String, name_: String = "") -> Control:
	var made: Control = Ui.key(words)
	if made is not PanelContainer:     # 그림뿐인 표시에는 불이 들어올 바탕을 댄다
		var seat := PanelContainer.new()
		seat.add_theme_stylebox_override("panel", Ui.outline(Ui.INK, 5, 1, 2, Ui.STAMP_PAPER))
		seat.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		seat.add_child(made)
		made = seat
	_caps.append([made, name_ if not name_.is_empty() else str(CAP_NAMES.get(words, words)), false])
	return made


## 스스로 놀 때 누른 글쇠를 알린다. auto_play 가 press 대신 부른다.
func tap(name_: String) -> void:
	show_key(name_)
	press(name_)


func tap_by(who: int, name_: String) -> void:
	show_key(name_, who)
	press_by(who, name_)


func show_key(name_: String, who: int = 0) -> void:
	if demo:
		_lit[("%d%s" % [who, name_]) if duo else name_] = 0.24


## 어느 쪽으로 모는지를 화살표 글쇠로 알린다. 화면처럼 y 는 아래가 +
func show_way(way: Vector2, who: int = 0) -> void:
	if absf(way.x) > 0.3:
		show_key("right" if way.x > 0.0 else "left", who)
	if absf(way.y) > 0.3:
		show_key("down" if way.y > 0.0 else "up", who)


func _light_caps(delta: float) -> void:
	for name_: String in _lit.keys():
		_lit[name_] -= delta
		if _lit[name_] <= 0.0:
			_lit.erase(name_)
	for entry: Array in _caps:
		var on: bool = _lit.has(entry[1]) or (not duo and held.has(entry[1])) or (duo and held_by[int(str(entry[1])[0])].has(str(entry[1]).substr(1)))
		if on == entry[2] or not is_instance_valid(entry[0]):
			continue
		entry[2] = on
		var style := Ui.outline(Ui.INK, 9, 1, 2, Ui.STAR if on else Ui.STAMP_PAPER)
		style.border_width_bottom = 2 if on else 4
		style.border_width_top = 4 if on else 2
		(entry[0] as Control).add_theme_stylebox_override("panel", style)


## 시범을 접는다. 놀던 흔적이 남지 않게 무대부터 새로 차린다.
func stop_how() -> void:
	if not demo or _back.has("id"):
		return
	_back = {"id": _id(), "duo": duo, "friend": friend_id}
	set_process(false)
	wants_fresh.emit()


# ───────────────────────── 둘이 하기 ─────────────────────────

## 이웃과 할지 옆 친구와 할지 바꾼다. 방법을 보는 동안에만 바꿀 수 있다.
func set_duo(on: bool) -> void:
	if phase != "intro" or not _info.has("duo") or (on == duo and _pal == null):
		return
	_drop_pal(true)
	duo = on
	team = _starts_as_team()
	if on:
		_seat_friend()
	elif stage != null:
		stage.send_home()
		_set_out_again()
	_reopen_intro()


## 겨루는 길이 아예 없이 늘 힘을 모으는 놀이인가(duo 안의 only_team). 다른 기기의 친구와도 그렇게 한다
func _only_team() -> bool:
	return duo and _info.get("duo", {}).get("only_team", false)


func _starts_as_team() -> bool:
	return _only_team() or (_can_team() and _info["duo"]["team"].get("usual", false))


## 겨루지 않고 힘을 모을 수 있는 자리인가. 한 화면에 둘이 앉아, 시합이 아닐 때만 고를 수 있다.
func _can_team() -> bool:
	return duo and _pal == null and both_here() and not _in_race and _info["duo"].has("team")


func set_team(on: bool) -> void:
	if phase != "intro" or on == team or not _can_team():
		return
	team = on
	_set_out_again()
	_reopen_intro()


## 지금 방식에 맞는 목표와 방법
func _rules() -> Dictionary:
	if not duo:
		return _info
	var told: Dictionary = _info["duo"]
	return told.merged(told.get("team", {}), true) if team else told


# ── 다른 컴퓨터에 앉은 친구 ──

## 이 놀이를 friend 와 이어 한다. 왼쪽 자리는 부른 사람이다.
func take_pal(pal: RefCounted) -> void:
	_pal = pal
	team = _only_team()
	_bout = 1
	_pal_set = false
	pal.turn_to(_pal_key(1) if _in_race else 0)       # 지도에서 하던 말은 여기서 버린다
	pal.word.connect(hear)
	pal.set_changed.connect(_on_friend_set)
	pal.gone.connect(_on_friend_gone)
	wire = pal.say


func _drop_pal(tell: bool) -> void:
	if _pal == null:
		return
	_pal.word.disconnect(hear)
	_pal.set_changed.disconnect(_on_friend_set)
	_pal.gone.disconnect(_on_friend_gone)
	if _main.link.replied.is_connected(_on_reply):
		_main.link.replied.disconnect(_on_reply)
	if not _in_race:
		_pal.drop(tell)
	_pal = null
	wire = Callable()
	here = [true, true]
	_pal_set = false


func _ask_friend(seat: int) -> void:
	if phase != "intro" or (_pal != null and _pal.partner == seat):
		return
	_drop_pal(true)
	duo = true
	here = [true, false]
	first = 0
	friend_id = _main.link.crew[seat]
	stage.invite(friend_id, _watch_spot())
	_seed = rng.randi() & 0x7FFFFFFF
	deal.seed = _seed
	stage.reset()
	prepare()
	stage.seat_host(_watch_spot())
	take_pal(_main.link.pal_with(seat, 1))
	_main.link.replied.connect(_on_reply)
	_main.link.call_friend(seat, {"game": _id(), "place": place, "index": index, "tier": tier, "easy": easy, "seed": _seed})
	_reopen_intro()


## 부른 친구의 대답. 온다고 하면, 내가 먼저 눌러 둔 준비를 다시 알려 준다.
func _on_reply(seat: int, yes: bool) -> void:
	if _pal == null or seat != _pal.partner:
		return
	if yes:
		_main.toast(Say.t("%s 놀이에 들어왔어요!") % Korean.josa(_pal.name(), "이"), "good")
		if _pal_set:
			_pal.tell_ready(_pal_key(_bout))
		return
	_main.toast(Say.t("%s 지금은 못 한대요. 조금 이따 다시 불러 봐요.") % Korean.josa(_pal.name(), "은"), "info")
	_pal.drop()
	set_duo(false)


## 지금 판의 번호. 시합에서는 몇 번째 놀이인지까지 담는다.
func _pal_key(round_: int) -> int:
	return (_main.view.pal_base() if _in_race else 0) + round_


func _begin() -> void:
	if _pal == null:
		start_play()
		return
	if _pal_set:
		return
	_pal_set = true
	_pal.tell_ready(_pal_key(_bout))
	if is_instance_valid(_go_button):
		_go_button.text = Say.t("%s 기다려요") % Korean.josa(_pal.name(), "을")
		_go_button.disabled = true
	_on_friend_set()


## 스스로 놀 때(검증용) 방법 보기를 건너뛴다.
func begin_now() -> void:
	_begin()


## 둘 다 준비되면 함께 시작한다.
func _on_friend_set() -> void:
	if _pal == null or not _pal_set or _pal.ready_key < _pal_key(_bout):
		return
	_pal_set = false
	if phase == "result":
		_play_again()
	else:
		start_play()
	_pal.turn_to(_pal_key(_bout))


func _on_friend_gone() -> void:
	if not is_inside_tree():
		return
	var name_: String = _pal.name() if _main.link.crew.has(_pal.partner) else str(_main.session.worlds.hero(friend_id if here[0] else hero_id)["name"])
	_drop_pal(false)
	_main.toast(Say.t("%s 놀이를 그만뒀어요.") % Korean.josa(name_, "이"), "info")
	if phase != "result":
		phase = "result"
		_earned = -1
		finished.emit(_kept)
	elif is_instance_valid(_go_button):
		_go_button.visible = false


func _reopen_intro() -> void:
	if _intro != null:
		_papers.remove_child(_intro)
		_intro.queue_free()
	_show_intro()


func _seat_friend() -> void:
	friend_id = Seats.friend_for(hero_id, friend_id if not friend_id.is_empty() else _last_friend, _main.session.worlds.hero_ids())
	_last_friend = friend_id
	if stage != null:
		stage.invite(friend_id, _watch_spot())
		_set_out_again()
		stage.seat_host(_watch_spot())


## 함께 하는 이가 바뀌면 물건과 자리도 다시 차린다. 혼자용으로 차린 것을 둘이 쓰면 물건이 모자란다.
func _set_out_again() -> void:
	stage.reset()
	deal.seed = _seed
	prepare()


func _watch_spot() -> Vector2:
	return _info["duo"].get("judge", Vector2.INF)


func _change_friend(step: int) -> void:
	friend_id = Seats.next_friend(friend_id, hero_id, _main.session.worlds.hero_ids(), step)
	_seat_friend()
	stage.guest.hop(0.5)
	Sfx.play("hop")
	_reopen_intro()


## 두 자리의 이름과 글쇠. 오른쪽 자리는 누가 앉을지 고를 수 있다.
func _seat_cards() -> Control:
	var line := Ui.row(20)
	for who: int in range(2):
		var card := PanelContainer.new()
		var style := Ui.outline(Seats.INKS[who], 20, 14, 2, Ui.STAMP_PAPER)
		style.border_width_top = 8
		card.add_theme_stylebox_override("panel", style)
		card.custom_minimum_size.x = 330.0
		var words := Ui.column(10)
		var top := Ui.row(6)
		top.add_child(Ui.title(seat_name(who), 32))
		var pads: bool = _sharing() and Seats.by_pad(who)
		if pads:
			top.add_child(Ui.icon("pad", 34, Seats.INKS[who]))
		if who == 1 and not _duo_only:
			top.add_child(Ui.icon_button("back", Say.t("앞 집배원"), _change_friend.bind(-1), 28 if Touch.on else 20))
			top.add_child(Ui.icon_button("forward", Say.t("다음 집배원"), _change_friend.bind(1), 28 if Touch.on else 20))
		words.add_child(top)
		if here[who]:
			for move: Array in _info["duo"]["moves"]:
				var one := Ui.row(6)
				var keys: Array = move[0].map(func(name_: String) -> String: return cap(who, name_))
				for name_: String in Thumbs.marks(_id(), keys, _thumb_plan()) if Touch.on and not pads else keys:
					one.add_child(Ui.key(name_))
				one.add_child(Ui.text(move[1], Ui.SMALL))
				words.add_child(one)
		else:
			words.add_child(Ui.text(Say.t("다른 기기에서 해요"), Ui.SMALL, Ui.INK_SOFT))
		card.add_child(words)
		line.add_child(card)
	return line


## 그 자리의 글쇠 이름. 자리를 하나만 맡았으면 화살표와 Space 를 쓴다.
func cap(who: int, name_: String) -> String:
	if _sharing() and Seats.by_pad(who):
		return Seats.pad_cap(name_)
	if Touch.on:
		return "Space" if name_ == "act" else Seats.cap(1, name_)
	if here[0] and here[1]:
		return Seats.cap(who, name_)
	return "Space" if name_ == "act" else Seats.cap(1, name_)


## 점수판에 적는 이름. 혼자 할 때는 나와 이웃, 둘이 할 때는 집배원 이름
func seat_name(who: int) -> String:
	if duo:
		return str(_main.session.worlds.hero(hero_id if who == 0 else friend_id)["name"])
	return Say.t("나") if who == 0 else str(person.get("name", Say.t("이웃")))


func seat_figure(who: int) -> Node3D:
	return stage.hero if who == 0 else stage.guest


## 이 컴퓨터에 앉은 사람이 맡은 자리인가. 혼자 할 때는 왼쪽뿐이다.
func is_mine(who: int) -> bool:
	return here[who] if duo else who == 0


## 그 자리가 한 일. 판에 옮기고, 다른 컴퓨터에도 알린다.
func deed(who: int, what: Dictionary) -> void:
	if duo and not Wire.plain({"who": who, "do": what}):
		push_error("%s: 다른 컴퓨터로 보낼 수 없는 모양이다: %s" % [_id(), what])
	if wire.is_valid():
		wire.call(who, what)
	do_deed(who, what)


## 다른 컴퓨터에서 온 일. 판이 받을 준비가 되면 차례로 옮긴다.
func hear(who: int, what: Dictionary) -> void:
	_inbox.append([who, what])


func _open_inbox() -> void:
	while phase == "play" and not _inbox.is_empty() and can_take(_inbox[0][0], _inbox[0][1]):
		var letter: Array = _inbox.pop_front()
		do_deed(letter[0], letter[1])


## 놀이하던 종이가 갑자기 치워져도 친구가 기다리지 않게 알린다.
func _exit_tree() -> void:
	Touch.bells = false
	_drop_pal(true)


## 이 컴퓨터에 앉은 사람의 자리(둘 다 앉았으면 왼쪽)
func my_seat() -> int:
	return 0 if here[0] else 1


func both_here() -> bool:
	return here[0] and here[1]


## 한 기기에 둘이 앉았는가. 이때는 무엇으로 하는지를 자리마다 따로 본다.
func _sharing() -> bool:
	return duo and both_here()


## 이 자리의 사람이 화면을 눌러서 하는가
func by_finger(who: int) -> bool:
	return Touch.on and not (_sharing() and Seats.by_pad(who))


## 누구 차례인지 알리는 종이. 점수판 바로 아래에 놓인다.
func turn_tag(c: Control, who: int, words: String = "") -> void:
	var told := words if not words.is_empty() else Say.t("%s 차례예요") % seat_name(who)
	Say.drawn(told)
	var wide := Ui.font("bold").get_string_size(told, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.BODY).x + 44.0
	var area := Rect2((c.size.x - wide) * 0.5, 104, wide, 46)
	c.draw_style_box(Ui.box(Seats.INKS[who]), area)
	words_at(c, told, area.get_center(), Ui.BODY, Ui.PAPER)
	if stage != null:
		var head: Vector2 = stage.head_of(seat_figure(who)) - Vector2(0, 26.0 + (0.0 if Settings.value("calm") else 7.0 * absf(sin(time * 3.4))))
		# 카메라가 아직 자리를 잡지 못한 첫 장면에서는 머리가 화면에서 아주 먼 곳으로 잡힌다
		if Rect2(Vector2.ZERO, c.size).grow(60.0).has_point(head):
			c.draw_colored_polygon(PackedVector2Array([head + Vector2(-17, -26), head + Vector2(17, -26), head]), Seats.INKS[who])


## 둘이 했을 때 이긴 자리. 비겼으면 -1
func winner() -> int:
	return _winner


## 둘이 한 판이 끝났다. 누가 이기든 함께 놀았으니 별을 받고, 막상막하면 하나 더 받는다.
func finish_duo(winner: int, close_: bool) -> void:
	_winner = winner
	finish_play(3 if close_ else 2)


## 둘이 힘을 모아 끝냈다.
func finish_team(stars: int) -> void:
	_winner = -1
	finish_play(stars)


func _duo_result(body: VBoxContainer) -> void:
	if team:
		body.add_child(Ui.title(Say.t("둘이 함께 해냈어요!"), 52))
		body.add_child(Ui.para(str(_rules().get("lines", {}).get(_earned, "")), 560.0, 24))
		return
	body.add_child(Ui.title(Say.t("비겼어요!") if _winner < 0 else Say.t("%s 이겼어요!") % Korean.josa(seat_name(_winner), "이"), 52))
	var words := Say.t("마지막까지 막상막하였어요. 손에 땀이 나요!") if _earned >= 3 else Say.t("같이 놀아서 더 재미있었어요.")
	if reward:
		words += " " + Say.t("둘이 하면 누가 이겨도 별을 받아요.")
	body.add_child(Ui.para(words, 600.0, 24))


## 가운데 아래에 놓이는 종이 한 장. 안에 채울 칸은 meta "body".
## 가운데에 펼치는 종이. low 면 무대 위의 인형들이 보이도록 아래쪽에 낮게 펼친다.
## beside 면 무대가 보이도록 왼쪽에 붙여 펼친다.
func _panel(width: float, low: bool = false, beside: bool = false) -> Control:
	var holder: Container = VBoxContainer.new() if low else (HBoxContainer.new() if beside else CenterContainer.new())
	Ui.full(holder)
	var panel := Ui.paper(0, 0)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	if beside:
		var edge := Ui.gap(0)
		edge.custom_minimum_size.x = SIDE_GAP - holder.get_theme_constant("separation")
		holder.add_child(edge)
		panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	holder.add_child(panel)
	if low:
		(holder as VBoxContainer).alignment = BoxContainer.ALIGNMENT_END
		panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		holder.add_child(Ui.gap(40))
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
	if Touch.on:
		holder.set_anchors_preset(Control.PRESET_TOP_LEFT)
		panel.minimum_size_changed.connect(func() -> void: _fit_panel.call_deferred(holder, panel, low))
		_fit_panel(holder, panel, low)
	Ui.enter(holder)
	return holder


## 종이를 화면에 들어가는 만큼 키운다. 무대가 옆이나 위로 보여야 하는 종이는 덜 키운다.
func _fit_panel(holder: Control, panel: Control, low: bool) -> void:
	if not is_instance_valid(holder) or not holder.is_inside_tree():
		return
	var own := panel.get_combined_minimum_size()
	var most := minf(Touch.dots / 9.0, 1.42)
	if low:
		most = minf(most, size.y * 0.62 / own.y)
	elif _style == "stage" and stage != null:
		most = minf(most, size.x * 0.56 / own.x)
	var times := minf(minf(most, (size.x - 2.0 * Touch.side - 40.0) / own.x), (size.y - 20.0) / own.y)
	holder.scale = Vector2.ONE * times
	holder.size = size / times
	if holder == _intro or phase == "intro":
		_grown = times
		if stage != null:
			stage.lean(_aside())


func start_play() -> void:
	if _intro != null:
		Ui.leave(_intro)
		_intro = null
	if _result != null:
		Ui.leave(_result)
		_result = null
	phase = "ready"
	if stage != null:
		stage.lean(0.0)
	_tag.visible = true
	_pips.visible = true
	if board != null:
		_layout()                          # 앞 판의 결과를 볼 때 올려 둔 판을 제자리로
	goal(str(_rules().get("goal", "")))
	time = 0.0
	held = {}
	held_by = [{}, {}]
	_sticks_held = {}
	_ready_left = 0.9
	_guide.visible = not duo and not _info.get("keys", []).is_empty() and not _guide.get_meta("bare")
	if _thumbs != null:
		_set_thumbs()
	begin()


# ───────────────────────── 매 프레임 ─────────────────────────

func _process(delta: float) -> void:
	delta = minf(delta, 0.1)
	if _thumbs != null:
		_thumbs.visible = phase in ["ready", "play"] and not demo and (Touch.fingers() or _sharing())
	if _staged and not (is_instance_valid(stage) and stage.is_inside_tree()):
		# 화면이 걷히는 동안에는 무대가 먼저 사라진다.
		set_process(false)
		return
	if phase == "ready":
		_ready_left -= delta
		if _ready_left <= 0.0:
			phase = "play"
			_take_early()
	elif phase == "play":
		time += delta
		_open_inbox()
		if auto and phase == "play":
			auto_play(delta)
		if phase == "play":
			play(delta)
	elif phase == "result":
		_wait_for_rest(delta)
		if board != null and _result != null and board.visible:
			_lift_board(delta)
	if stage != null:
		stage.update(delta)
		if _result != null and _info.get("finish_faces", false) and size.y > 0.0:
			var paper := _result.get_child(0) as Control
			stage.show_finish(paper.get_global_rect().position.y / size.y, delta)
	if demo:
		_light_caps(delta)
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
		if not board.visible:             # 판을 걷고 무대를 보여 주는 동안
			return
		var area := Rect2(board.position - Vector2(30, 30), board_size * board.scale + Vector2(60, 60))
		var points := _stamp_edge(area)
		_canvas.draw_colored_polygon(_moved(points, Vector2(0, 7)), Color(Ui.NIGHT, 0.3))
		_canvas.draw_colored_polygon(points, Ui.STAMP_PAPER)
		_canvas.draw_rect(Rect2(board.position, board_size * board.scale), tint)
	else:
		paint(_canvas)
	# 판 놀이는 그림이 이 글자 위에 얹히므로 무대 놀이에서만 외친다
	if phase == "ready" and _style != "board":
		var at := size * Vector2(0.5, 0.42)
		if _balloon.visible and _balloon.get_rect().intersects(Rect2(at - Vector2(230, 90), Vector2(460, 180))):
			at.y = _balloon.get_rect().end.y + 110.0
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
				thing_at(_pips, "star", at, minf(step + 4.0, 38.0))
			1:
				_ink_dot(_pips, at, slot)
			-1:
				_pips.draw_line(at + Vector2(-7, -7), at + Vector2(7, 7), Ui.INK_SOFT, 4.5, true)
				_pips.draw_line(at + Vector2(7, -7), at + Vector2(-7, 7), Ui.INK_SOFT, 4.5, true)
			_:
				thing_at(_pips, "star", at, minf(step + 4.0, 38.0) * 0.86, true)
	if not _pip_words.is_empty():
		_pips.draw_string(font, Vector2(area.end.x - extra + 2.0, area.get_center().y + 7.0), _pip_words, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL, Ui.INK)


static func _pip_paper() -> StyleBox:
	return Ui.paper_style("paper")


## 모형을 찍은 물건 그림을 가운데가 at 에 오게 놓는다. empty 는 아직 비어 있는 틀(별과 하트만)
static func thing_at(c: CanvasItem, name_: String, at: Vector2, side: float, empty: bool = false) -> void:
	c.draw_texture_rect(Ui.Icons.thing(name_, empty), Rect2(at - Vector2(side, side) * 0.5, Vector2(side, side)), false)


## 잘했다는 작은 소인: 두 겹 동그라미. 손으로 찍은 듯 조금씩 어긋난다.
static func _ink_dot(c: CanvasItem, at: Vector2, seed_: int) -> void:
	var off := Vector2(sin(seed_ * 2.7), cos(seed_ * 4.1)) * 1.2
	c.draw_arc(at + off, 10.0, 0, TAU, 40, Ui.AIRBLUE, 3.0, true)
	c.draw_circle(at + off, 5.0, Ui.AIRBLUE, true, -1.0, true)


# ───────────────────────── 말과 튀어나오는 글자 ─────────────────────────

## 이웃이 한마디 한다. 머리 위 종이에 적힌다.
func say(words: String, seconds: float = 2.6) -> void:
	if words.is_empty() or (stage != null and not stage.speaker().visible):
		return
	_balloon_label.text = words
	_balloon.reset_size()
	_balloon.visible = true
	_balloon_left = seconds
	_place_balloon()
	if stage != null:
		stage.speaker().talk(minf(seconds, 1.4))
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
	if Touch.on:
		_balloon.scale = Vector2.ONE * Touch.grow
		own *= Touch.grow
	var at := Vector2(size.x - 60.0, 190.0)
	if stage != null:
		at = stage.head_of(stage.speaker()) + Vector2(0, -18)
	var spot := _inside(at - Vector2(own.x * 0.5, own.y), own)
	if stage != null and stage.speaker() != stage.hero and stage.hero.visible:
		# 말하는 이웃 바로 위에 내 주인공이 있으면, 주인공을 덮지 않게 오른쪽, 왼쪽, 이웃 발밑 차례로 비켜 적는다
		var body: Rect2 = stage.shape_of(stage.hero)
		if body.intersects(Rect2(spot, own)):
			for other: Vector2 in [Vector2(body.end.x + 14.0, spot.y), Vector2(body.position.x - own.x - 14.0, spot.y), Vector2(spot.x, stage.shape_of(stage.speaker()).end.y + 14.0)]:
				if not body.intersects(Rect2(_inside(other, own), own)):
					spot = _inside(other, own)
					break
	if board != null and board_heed.has_area():
		# 휴대폰과 태블릿에서는 그림판이 넓어 이웃의 말이 판 위로 온다. 봐야 할 자리는 비켜서 위에, 위가 좁으면 아래에 적는다
		var heed := Rect2(on_board(board_heed.position), board_heed.size * board.scale)
		if heed.intersects(Rect2(spot, own)):
			spot.y = heed.position.y - own.y - 6.0 if heed.position.y - own.y - 6.0 >= 112.0 else heed.end.y + 6.0
	_balloon.position = spot.round()


## 말풍선을 화면 안, 위아래 종이를 덮지 않는 곳으로 들인다.
func _inside(spot: Vector2, own: Vector2) -> Vector2:
	return Vector2(clampf(spot.x, 24.0, size.x - own.x - 24.0), clampf(spot.y, 112.0, size.y - own.y - 120.0))


## 잘했을 때 튀어 오르는 짧은 말. at 은 화면 좌표.
func pop(words: String, at: Vector2, color: Color = Ui.STAR, high: int = 54) -> void:
	var label := Ui.title(words, high, color)
	label.add_theme_color_override("font_outline_color", Ui.INK if color.get_luminance() > 0.4 else Ui.PAPER)
	label.add_theme_constant_override("outline_size", 14)
	_papers.add_child(label)
	label.reset_size()
	var spot := at - label.size * 0.5
	# 위로 떠오르고도 화면 밖으로 나가지 않는 자리
	spot.x = clampf(spot.x, 24.0, maxf(size.x - label.size.x - 24.0, 24.0))
	spot.y = clampf(spot.y, 170.0, maxf(size.y - label.size.y - 90.0, 170.0))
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
		for state: String in ["normal", "disabled", "hover", "pressed"]:
			made.add_theme_stylebox_override(state, Ui.raised(Ui.PAPER_SHADE if state in ["hover", "pressed"] else Ui.STAMP_PAPER, Ui.INK, 18, 12, state == "pressed", 2))
		var tall: float = entry.get("tall", 96.0 if entry.has("icon") else 74.0)
		made.custom_minimum_size = Vector2(wide, tall)
		var line := Ui.row(12)
		Ui.full(line)
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		if not Touch.on:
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
	if Touch.on:
		Ui.enlarge(_choices, Vector2(0.5, 1))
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
		made.add_theme_stylebox_override(state, Ui.raised(Ui.STAMP_PAPER, Ui.AIRBLUE if on else Ui.INK, 18, 12, on, 6 if on else 2))


## 두 사람이 겨루는 놀이의 점수판: 이름과 채워지는 별 칸.
func versus(c: Control, own: int, other: int, need: int) -> void:
	var font := Ui.font("bold")
	var name_a := seat_name(0)
	var name_b := seat_name(1)
	var wide_a := font.get_string_size(name_a, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.BODY).x
	var wide_b := font.get_string_size(name_b, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.BODY).x
	var step := 34.0
	var wide := wide_a + wide_b + step * need * 2.0 + 116.0
	var area := Rect2((c.size.x - wide) * 0.5, 30, wide, 60)
	c.draw_style_box(_pip_paper(), area)
	seat_edges(c, area)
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


## 둘이 할 때 점수판 양 끝에 두 자리의 색을 댄다.
func seat_edges(c: Control, area: Rect2) -> void:
	if duo:
		c.draw_rect(Rect2(area.position, Vector2(8, area.size.y)), Seats.INKS[0])
		c.draw_rect(Rect2(area.end - Vector2(8, area.size.y), Vector2(8, area.size.y)), Seats.INKS[1])


func _score_star(c: Control, at: Vector2, full: bool) -> void:
	thing_at(c, "star", at, 38.0 if full else 33.0, not full)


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
	if stage != null:
		_rejoice()
	Sfx.play("mission" if _earned >= 2 else "good")
	if demo:
		await get_tree().create_timer(1.8).timeout
		if is_inside_tree():
			stop_how()
		return
	await get_tree().create_timer(0.1 if auto else 0.8).timeout
	if is_inside_tree():
		_show_result()


## 별 셋이면 둘이 이곳의 춤을 추고, 하나도 못 땄으면 아이코 하는 얼굴을 이웃이 웃으며 달래 준다.
## 둘이 했으면 이긴 집배원이 자기 춤을 추고, 진 집배원은 아이코 했다가 이내 웃으며 손뼉을 친다.
func _rejoice() -> void:
	if duo:
		stage.cheer_crowd()
		for who: int in range(2):
			var doll := seat_figure(who)
			if _winner >= 0 and who != _winner:
				doll.feel("oops", 1.5)
				# 인형에 묶어 두면, 그사이에 놀이를 닫아도 인형과 함께 사라진다
				_later_cheer = doll.create_tween()
				_later_cheer.tween_interval(1.6)
				_later_cheer.tween_callback(doll.feel.bind("happy", 4.0))
				_later_cheer.tween_callback(doll.cheer.bind(1.6))
				continue
			doll.feel("wow", 2.6)
			doll.cheer(1.6)
			doll.dance(hero_id if who == 0 else friend_id, 9.0)
		return
	if _earned == 0:
		stage.hero.feel("oops", 3.0)
		stage.guest.feel("happy", 3.0)
		return
	for doll: Node3D in [stage.hero, stage.guest]:
		doll.feel("happy" if _earned < 3 else "wow", 2.6)
	if _earned >= 2:
		stage.hero.cheer(1.6)
		stage.guest.cheer(1.8)
		stage.cheer_crowd()
	var dance := Dances.of_place(place)
	if _earned == 3 and not dance.is_empty():
		stage.hero.dance(dance, 9.0)
		stage.guest.dance(dance, 9.0)


func _show_result() -> void:
	var paper := _panel(1180.0, true)
	_result = paper
	var halves := Ui.row(56)
	(_result.get_meta("body") as VBoxContainer).add_child(halves)
	var body := Ui.column(14)
	halves.add_child(body)
	if duo:
		_duo_result(body)
	var stamps := Control.new()
	stamps.visible = reward
	stamps.custom_minimum_size = Vector2(0, 118)
	var shown := [0]
	stamps.draw.connect(func() -> void: _draw_stars(stamps, shown[0]))
	body.add_child(stamps)
	if not duo:
		var words := str(_info.get("lines", {}).get(_earned, ""))
		if not words.is_empty():
			body.add_child(Ui.para(words, 520.0, 26))
		var tip := result_tip() if _kept <= _earned else Say.t("앞에서 딴 별이 더 많아요. 그 별을 가져가요.")
		if not tip.is_empty():
			body.add_child(Ui.para(tip, 520.0, Ui.BODY, Ui.INK_SOFT))
	if reward and pay.is_valid():
		_add_gain(body, _main.session.foresee(pay.call(maxi(_earned, _kept))))
	var why := Ui.column(6)
	why.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	why.add_child(Ui.text(str(_info.get("why_title", Say.t("이 놀이에 담긴 우주"))), Ui.SMALL, Ui.AIRBLUE, true))
	why.add_child(Ui.para(str(_info.get("why", "")), 600.0))
	halves.add_child(why)
	var line := Ui.row(16)
	var again := Ui.action(Say.t("다시 하기"), restart, 24) if _earned < 2 else Ui.button(Say.t("다시 하기"), restart, 24)
	_go_button = again
	var home := Ui.button(_home_words(), leave, 24) if _earned < 2 else Ui.action(_home_words(), leave, 24)
	# 되풀이해 누르는 단추라 자리는 늘 같다. 권하는 쪽만 빨갛다
	line.add_child(again)
	line.add_child(home)
	again.visible = not _in_race
	body.add_child(line)
	_rest_hands(again if _earned < 2 and again.visible else home)
	# 별 도장을 하나씩 쾅. 다 찍히기 전에 다시 하기를 누르면 이 종이는 사라지므로 거기서 멈춘다
	for number: int in range(_earned if reward else 0):
		await get_tree().create_timer(0.05 if auto else (0.45 if number == 0 else 0.34)).timeout
		if not is_inside_tree() or not is_instance_valid(paper) or _result != paper:
			return
		shown[0] = number + 1
		stamps.queue_redraw()
		Sfx.play("stamp")


## 이 놀이로 받는 친밀도와 연료. 마을로 돌아간 다음에 쪽지로 다시 알리지 않는다
func _add_gain(body: VBoxContainer, gain: Dictionary) -> void:
	if gain.is_empty() or str(gain["message"]).is_empty():
		return
	_main.told_on_paper(gain["message"])
	if gain["points"] <= 0 and gain["fuel"] <= 0:
		var plain := Ui.para(gain["message"], 520.0)
		plain.set_meta("gain", gain)
		body.add_child(plain)
		return
	var line := Ui.row(10)
	line.set_meta("gain", gain)
	for one: Array in [["bond_full", Ui.POSTBOX, Say.t("친밀도 +%d"), gain["points"]], ["fuel", Ui.STAR_DEEP, Say.t("연료 +%d"), gain["fuel"]]]:
		if int(one[3]) > 0:
			line.add_child(Ui.icon(one[0], 28, one[1]))
			line.add_child(Ui.text(one[2] % one[3], 26, Ui.INK, true))
			line.add_child(Ui.gap(8))
	body.add_child(line)
	if gain["fuel"] <= 0:
		body.add_child(Ui.para(Say.t("연료 탱크가 이미 가득해요."), 520.0, Ui.BODY, Ui.INK_SOFT))
	if gain["box"]:
		body.add_child(Ui.para(Say.t(" 이 행성에 우체통을 세웠어요.").strip_edges(), 520.0))


## 놀이에서 빠르게 누르던 글쇠가 결과 종이의 단추까지 누르지 않게, 손이 잠깐 쉰 다음에야 단추를 고른 것으로 해 둔다.
## 마우스와 손가락은 바로 누를 수 있다.
func _rest_hands(target: Control) -> void:
	_resting = target
	_rest_left = HANDS_REST


func _wait_for_rest(delta: float) -> void:
	if _resting == null:
		return
	if not is_instance_valid(_resting) or phase != "result":
		_resting = null
		return
	_rest_left = HANDS_REST if Input.is_action_pressed("ui_accept") else _rest_left - delta
	if _rest_left <= 0.0:
		Ui.focus(_resting)
		_resting = null


## 결과 종이에 덧붙이는 한마디. 틀린 까닭을 알려 줄 수 있는 놀이가 바꿔 쓴다.
## 따로 정하지 않은 놀이는 위쪽 점수표에서 꼭 맞힌 횟수를 읽어, 별 수가 같아도 나아진 것이 보이게 한다.
func result_tip() -> String:
	var clean := _marks.count(2)
	return Say.t("%d번 가운데 %d번은 꼭 맞았어요.") % [_pip_total, clean] if _earned < 3 and clean > 0 and _pip_total > 2 else ""


func _home_words() -> String:
	if _in_race:
		return Say.t("지도로 돌아가기")
	if _solo:
		return Say.t("놀이 푯말로 돌아가기")
	if _duo_only:
		return Say.t("다른 놀이 고르기")
	return Say.t("마을로 돌아가기") if stage != null else Say.t("지도로 돌아가기")


func _draw_stars(c: Control, count: int) -> void:
	for slot: int in range(3):
		var at := Vector2(58.0 + slot * 124.0, 59.0)
		if slot < count:
			c.draw_set_transform(at, [-0.12, 0.07, -0.05][slot], Vector2.ONE)
			# 소인 위에 도톰한 별 스티커 한 장
			c.draw_arc(Vector2.ZERO, 55.0, 0, TAU, 96, Ui.STAR, 4.0, true)
			c.draw_arc(Vector2.ZERO, 49.0, 0, TAU, 96, Ui.STAR, 1.5, true)
			thing_at(c, "star", Vector2.ZERO, 104.0)
			c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			var steps := 24
			for dash: int in range(steps):
				c.draw_arc(at, 53.0, TAU * dash / steps, TAU * (dash + 0.55) / steps, 6, Ui.PAPER_EDGE, 2.5, true)
			thing_at(c, "star", at, 80.0, true)


func leave() -> void:
	_drop_pal(true)
	finished.emit(maxi(_earned, _kept))


func close() -> void:
	if demo:
		stop_how()
		return
	_drop_pal(true)
	finished.emit(maxi(_earned, _kept) if phase == "result" else _kept)


## 친구가 다른 컴퓨터에 있으면 그쪽도 누를 때까지 기다린다.
func restart() -> void:
	if phase != "result" or _pal_set:
		return
	_bout += 1
	_kept = maxi(_kept, _earned)
	if _pal != null:
		_begin()
	else:
		_play_again()


func _play_again() -> void:
	if _result != null:
		Ui.leave(_result)
		_result = null
	pips(0, [])
	if _later_cheer != null:
		_later_cheer.kill()
		_later_cheer = null
	if stage != null:
		stage.hero.end_cheer()
		stage.guest.end_cheer()
		stage.reset()
	if _pal != null:
		_inbox.clear()           # 지난 판에서 늦게 온 말. 새 판의 말은 아래에서 판을 차린 뒤 turn_to로 받는다
		deal.seed = _seed + _bout
	if duo:
		first = 1 - first        # 봉투를 나눌 때부터 다음 순서로
	prepare()
	if duo:
		stage.seat_host(_watch_spot())
	start_play()


# ───────────────────────── 입력 ─────────────────────────

func _gui_input(event: InputEvent) -> void:
	if demo:
		if event is InputEventMouseButton and event.pressed:
			stop_how()
		return
	if phase != "play":
		return
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		var kind := "down" if event.pressed else "up"
		if event.button_index == MOUSE_BUTTON_RIGHT:
			kind = "right" if event.pressed else ""
		if not kind.is_empty():
			_touch(event.position, kind)
		accept_event()
	elif event is InputEventMouseMotion:
		_touch(event.position, "move")


## 방향 단추가 놓인 놀이에서는 화면을 만져도 움직이지 않는다. 단추를 비켜 누른 것이 조종이 되면 헷갈린다.
func _touch(at: Vector2, kind: String) -> void:
	if _thumbs == null or not _thumbs.steers or (Touch.pad and not _sharing()):
		touch(_local(at), kind)


func _local(at: Vector2) -> Vector2:
	return (at - board.position) / board.scale if board != null else at


## 게임패드를 처음 만지면 빈자리를 맡는다. 종이의 단추가 먼저 받는 때에도 놓치지 않게 여기서 본다.
func _input(event: InputEvent) -> void:
	if _sharing() and Seats.wakes(event) and not Seats.sits(event.device):
		Seats.take(event.device)
		_change_hands()
		if phase in ["intro", "result"]:          # 처음 만진 것은 자리만 맡는다. 종이의 단추까지 누르지는 않는다
			get_viewport().set_input_as_handled()


## 누가 무엇으로 하는지가 바뀌었다. 놀이하는 가운데에는 옆 사람이 누르던 단추가 움직이지 않게 그 자리의 단추만 치우고, 다음 판에 새로 놓는다.
func _change_hands() -> void:
	if phase == "intro":
		_reopen_intro()
	elif _thumbs != null and phase in ["ready", "play"]:
		for who: int in range(2):
			if Seats.by_pad(who):
				_thumbs.give(who)
	hands_changed()


## 자리마다 표시를 달리 그리는 놀이가 덮어쓴다.
func hands_changed() -> void:
	pass


## 게임패드가 끊겼다. 기울인 채 끊긴 막대는 놓아 주고, 그 사람의 단추를 화면에 돌려놓는다.
func pad_left(device: int, who: int) -> void:
	_sticks_held.erase(device)
	if _sharing() and who < 0:
		return
	var mine := who if _sharing() else my_seat()
	for name_: String in (held_by[mine] if duo else held).keys():
		_on_name(mine, name_, false)
	if not _sharing():
		return
	if phase == "intro":
		_reopen_intro()
	elif phase in ["ready", "play"]:
		if _thumbs != null:
			_set_thumbs()
		_main.toast(Say.t("게임패드가 끊겼어요. 글쇠로 이어서 해요."), "error")
	hands_changed()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventJoypadMotion:
		_on_stick(event)
		return
	var name_ := ""
	var who := -1
	if event is InputEventKey:
		if event.echo:
			return
		if duo and here[0] and here[1]:
			var found := Seats.of_key(event.physical_keycode)
			if not found.is_empty():
				who = found[0]
				name_ = found[1]
		else:
			name_ = KEY_NAMES.get(event.physical_keycode, "")
	elif event is InputEventJoypadButton:
		if event.button_index == JOY_BUTTON_B and phase in ["intro", "result"]:          # 놀이하지 않을 때는 종이를 닫는 단추다
			return
		name_ = PAD_NAMES.get(event.button_index, "")
		who = Seats.seat_of(event.device)
	if name_.is_empty():
		return
	get_viewport().set_input_as_handled()
	if demo:
		if event.is_pressed():
			stop_how()
		return
	_on_name(who, name_, event.is_pressed())


## 막대는 글쇠처럼 읽는다. 게임패드마다 따로 기억한다.
func _on_stick(event: InputEventJoypadMotion) -> void:
	if demo:
		return
	if not _sticks_held.has(event.device):
		_sticks_held[event.device] = {}
	for change: Array in Seats.of_stick(event.axis, event.axis_value, _sticks_held[event.device]):
		_on_name(Seats.seat_of(event.device), change[0], change[1])


## who: 글쇠를 누른 자리. 자리를 하나만 맡았으면 어느 글쇠든 그 자리의 것이다.
func _on_name(who: int, name_: String, down: bool) -> void:
	if phase == "ready":
		# 시작하기 조금 전부터 누르고 있어도 눌린 것으로 친다. 걷는 놀이는 바로 걷고, 꾹 누르는 놀이는 바로 힘이 모인다.
		var keys: Dictionary = held
		if duo:
			keys = held_by[who if here[0] and here[1] else (0 if here[0] else 1)]
		if down:
			keys[name_] = true
		else:
			keys.erase(name_)
		return
	if phase != "play":
		return
	if duo:
		if not (here[0] and here[1]):
			who = 0 if here[0] else 1
		if down:
			held_by[who][name_] = true
			press_by(who, name_)
		else:
			held_by[who].erase(name_)
			release_by(who, name_)
	elif down:
		held[name_] = true
		press(name_)
	else:
		held.erase(name_)
		release(name_)


## 꾹 누르는 놀이가 누르고 있어야 하는 글쇠. 시작하기 전부터 누르고 있었으면 시작하자마자 눌러 준다.
func hold_names() -> Array:
	return []


func _take_early() -> void:
	for name_: String in hold_names():
		if duo:
			for who: int in range(2):
				if held_by[who].has(name_):
					press_by(who, name_)
		elif held.has(name_):
			press(name_)


# ───────────────────────── 판 놀이 도우미 ─────────────────────────

const SEAT_X := 15.7


## 가운데서 인형까지 화면에 비치는 폭이 판 옆 빈자리 한가운데가 되도록 맞춘다.
## 인형은 가운데보다 1 m 뒤에 선다. 위에서 내려다볼 때는 투구 윗단까지 약 0.2 m 더 멀다.
static func _board_eye(area: Vector2, edge: float, fov: float) -> Vector3:
	var half := maxf((area.x - edge) * 0.5, 1.0)
	var focal := area.y * 0.5 / tan(deg_to_rad(fov * 0.5))
	return Vector3(0, 8.5, clampf(SEAT_X * focal / half - 1.2, 19.0, 65.0))


func _seated_eye(fov: float) -> Vector3:
	var edge := _beside_board() + Touch.side if Touch.on else (size.x - board_size.x - 60.0) * 0.5
	return _board_eye(size, edge, fov)


func _frame_board() -> void:
	stage.view(_seated_eye(stage.camera.fov), Vector3(0, 5.2, 0))


## 판으로 하는 놀이: 주인공은 왼쪽, 이웃은 오른쪽에 서서 함께 본다.
func sit_beside_board() -> void:
	if stage == null:
		return
	_by_board = true
	stage.put(stage.hero, -SEAT_X, -1.0, -5.0, 9.0)
	stage.put(stage.guest, SEAT_X, -1.0, 5.0, 9.0)
	_frame_board()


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
	if Touch.on or name_ == "pad_act":
		_mark_at(c, Thumbs.NAMES.get(name_, "") if name_ != "pad_act" else name_, at, on)
		return
	var font := Ui.font("bold")
	var wide := maxf(font.get_string_size(name_, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL).x + 20.0, 34.0)
	c.draw_style_box(Ui.raised(Ui.STAR if on else Ui.STAMP_PAPER, Ui.INK, 0, 0, on, 2), Rect2(at - Vector2(wide * 0.5, 17), Vector2(wide, 36)))
	words_at(c, name_, at + Vector2(0, 2 if on else -1), Ui.SMALL)


## 손가락으로 노는 기기에서 글쇠 대신 그리는 동그란 표시: 누르는 손가락, 종, 화살표
func _mark_at(c: CanvasItem, name_: String, at: Vector2, on: bool) -> void:
	if name_.is_empty():
		return                          # 1, 2, 3 … 은 그림을 바로 누르면 되므로 적지 않는다
	var wide := 27.0 * Touch.grow
	c.draw_circle(at + Vector2(0, 0 if on else 3), wide, Ui.INK, true, -1.0, true)
	c.draw_circle(at, wide - 2.5, Ui.STAR if on else Ui.STAMP_PAPER, true, -1.0, true)
	if name_ == "act" and Touch.bells:
		thing_at(c, "bell", at, wide * 1.6)
		return
	var turn: float = {"left": -PI * 0.5, "right": PI * 0.5, "down": PI}.get(name_, 0.0)
	c.draw_set_transform(at, turn, Vector2.ONE)
	c.draw_texture_rect(Ui.Icons.texture({"act": "tap", "undo": "undo", "pad_act": "pad_act"}.get(name_, "arrow"), 48.0, Ui.INK), Rect2(-Vector2.ONE * wide * 0.62, Vector2.ONE * wide * 1.24), false)
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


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


## 좁은 칸에 드는 이름. 한 줄로 쓰면 least 보다 작아질 때는 두 줄로 나눈다.
func words_folded(c: CanvasItem, words: String, at: Vector2, high: int, most: float, least: int = 15, color: Color = Ui.INK) -> void:
	var cut := -1
	if Ui.fitted(words, "bold", high, most) < least:
		for index: int in range(words.length()):          # 가운데에 가장 가까운 빈칸
			if words[index] == " " and (cut < 0 or absf(index - words.length() * 0.5) < absf(cut - words.length() * 0.5)):
				cut = index
	if cut < 0:
		words_at(c, words, at, high, color, "bold", Ui.CLEAR, 0, most)
		return
	var pair: Array = [words.left(cut), words.substr(cut + 1)]
	var size_: int = mini(least + 1, mini(Ui.fitted(pair[0], "bold", high, most), Ui.fitted(pair[1], "bold", high, most)))
	for row: int in range(2):
		words_at(c, pair[row], at + Vector2(0, (row - 0.5) * size_ * 1.1), size_, color)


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


func paper_box(c: CanvasItem, area: Rect2, fill: Color = Ui.STAMP_PAPER, line: Color = Ui.INK, wide: int = 2) -> void:
	c.draw_style_box(Ui.outline(line, 0, 0, wide, fill), area)


## 정해진 폭 안에서 0..1 을 보여 주는 나무 자. 표시는 빨간 바늘.
func ruler(c: CanvasItem, area: Rect2, value: float, good: Vector2, best: Vector2) -> void:
	wood(c, area.grow(9))
	c.draw_rect(Rect2(area.position + Vector2(area.size.x * good.x, 0), Vector2(area.size.x * (good.y - good.x), area.size.y)), Ui.PAINT_BLUE)
	c.draw_rect(Rect2(area.position + Vector2(area.size.x * best.x, 0), Vector2(area.size.x * (best.y - best.x), area.size.y)), Ui.STAR)
	for tick: int in range(11):
		var x := area.position.x + area.size.x * tick / 10.0
		c.draw_line(Vector2(x, area.end.y - (16.0 if tick % 5 == 0 else 9.0)), Vector2(x, area.end.y), Ui.INK, 2.0)
	var needle := area.position.x + area.size.x * clampf(value, 0.0, 1.0)
	c.draw_line(Vector2(needle, area.position.y - 10), Vector2(needle, area.end.y + 4.0), Ui.INK, 7.0, true)
	c.draw_line(Vector2(needle, area.position.y - 10), Vector2(needle, area.end.y + 3.0), Ui.POSTBOX, 3.5, true)
	c.draw_circle(Vector2(needle, area.position.y - 18), 13.0, Ui.INK, true, -1.0, true)
	c.draw_circle(Vector2(needle, area.position.y - 18), 11.0, Ui.POSTBOX, true, -1.0, true)
	c.draw_circle(Vector2(needle - 3.5, area.position.y - 22), 3.0, Color("#f2a59d"), true, -1.0, true)


## 색 물이 차오르는 유리관. 힘, 높이, 어긋남처럼 차고 비는 것에 쓴다.
func tube(c: CanvasItem, area: Rect2, value: float, color: Color = Ui.AIRBLUE) -> void:
	Gauge.tube(c, area, clampf(value, 0.0, 1.0), color)


## 나무판 한 장. 아랫변에 두께가 있고 결이 비친다.
func wood(c: CanvasItem, area: Rect2) -> void:
	var board_ := Ui.raised(Ui.WOOD, Ui.WOOD_DEEP, 0, 0)
	board_.shadow_color = Color(Ui.NIGHT, 0.26)
	board_.shadow_size = 7
	board_.shadow_offset = Vector2(0, 4)
	c.draw_style_box(board_, area)
	for line: int in range(3):
		var y := area.position.y + area.size.y * (0.22 + 0.27 * line)
		var grain := PackedVector2Array()
		for step: int in range(25):
			var t := step / 24.0
			grain.append(Vector2(area.position.x + 5.0 + (area.size.x - 10.0) * t, y + sin(t * 9.0 + line * 2.1) * 1.6))
		c.draw_polyline(grain, Color(Ui.WOOD_DEEP, 0.22), 1.6, true)


## 판 위의 자리를 화면의 자리로
func on_board(at: Vector2) -> Vector2:
	return board.position + at * board.scale
