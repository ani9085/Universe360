extends Node
## 게임의 최상위 노드. 세션을 만들고 상태에 맞는 화면(첫 화면 / 행성 표면 / 우주 지도)을 띄운다.
## 종이(sheet)는 한 번에 한 장만 펼치고, 종이를 읽는 동안에는 게임 시간이 흐르지 않는다.

const Say := preload("res://src/core/say.gd")
const Session := preload("res://src/core/session.gd")
const Schema := preload("res://src/contracts/schema.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Settings := preload("res://src/ui/settings.gd")
const Touch := preload("res://src/ui/touch.gd")
const Fingers := preload("res://scenes/ui/fingers.gd")
const Seats := preload("res://scenes/games/seats.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Music := preload("res://src/ui/music.gd")
const Ambience := preload("res://src/ui/ambience.gd")
const Looks := preload("res://scenes/surface/world_looks.gd")
const Hud := preload("res://scenes/ui/hud.gd")
const Finish := preload("res://src/ui/finish.gd")
const Pace := preload("res://scenes/main/pace.gd")
const Toasts := preload("res://scenes/ui/toasts.gd")
const TongueBook := preload("res://scenes/ui/tongue_book.gd")
const NightSheet := preload("res://scenes/ui/night_sheet.gd")
const PauseSheet := preload("res://scenes/ui/pause_sheet.gd")
const AlbumSheet := preload("res://scenes/ui/album_sheet.gd")
const EnvelopeSheet := preload("res://scenes/ui/envelope_sheet.gd")
const LostSheet := preload("res://scenes/ui/lost_sheet.gd")
const LightSheet := preload("res://scenes/ui/light_sheet.gd")
const HomeSheet := preload("res://scenes/ui/home_sheet.gd")
const PostSheet := preload("res://scenes/ui/post_sheet.gd")
const CardFace := preload("res://scenes/ui/card_face.gd")
const CardsSheet := preload("res://scenes/together/cards_sheet.gd")
const Cards := preload("res://src/home/cards.gd")
const Postcard := preload("res://src/home/postcard.gd")
const Weave := preload("res://src/home/weave.gd")
const StarBirth := preload("res://scenes/ui/star_birth.gd")
const Own := preload("res://src/content/own_world.gd")
const Ground := preload("res://src/content/home_ground.gd")
const Nicknames := preload("res://src/content/nicknames.gd")
const LightMail := preload("res://src/content/light_mail.gd")
const WallClock := preload("res://src/core/wall_clock.gd")
const Homecoming := preload("res://scenes/ui/homecoming.gd")
const DemoEnd := preload("res://scenes/ui/demo_end.gd")
const Demo := preload("res://src/core/demo.gd")
const LetterSheet := preload("res://scenes/ui/letter_sheet.gd")
const CapsuleSheet := preload("res://scenes/cosmos/capsule_sheet.gd")
const TitleView := preload("res://scenes/title/title_view.gd")
const OpeningView := preload("res://scenes/title/opening_view.gd")
const SurfaceView := preload("res://scenes/surface/surface_view.gd")
const CosmosView := preload("res://scenes/cosmos/cosmos_view.gd")
const RackSheet := preload("res://scenes/ui/rack_sheet.gd")
const PlanetCardSheet := preload("res://scenes/ui/planet_card_sheet.gd")
const TongueSheet := preload("res://scenes/ui/tongue_sheet.gd")
const StampsSheet := preload("res://scenes/ui/stamps_sheet.gd")
const TreasureSheet := preload("res://scenes/ui/treasure_sheet.gd")
const TripsSheet := preload("res://scenes/ui/trips_sheet.gd")
const TripStage := preload("res://scenes/cosmos/trip_stage.gd")
const TripSheet := preload("res://scenes/cosmos/trip_sheet.gd")

const TogetherSheet := preload("res://scenes/together/together_sheet.gd")
const RoomView := preload("res://scenes/together/room_view.gd")
const RoomSheet := preload("res://scenes/together/room_sheet.gd")
const NamesSheet := preload("res://scenes/together/names_sheet.gd")
const EpicRanks := preload("res://src/link/epic_ranks.gd")
const Records := preload("res://src/ui/records.gd")
const DuelRun := preload("res://scenes/together/duel_run.gd")
const Duel := preload("res://src/content/duel.gd")
const Race := preload("res://src/content/race.gd")
const CallSlip := preload("res://scenes/together/call_slip.gd")
const Link := preload("res://src/link/link.gd")
const Nearby := preload("res://src/link/nearby.gd")
const SteamFriends := preload("res://src/link/steam_friends.gd")
const EpicRooms := preload("res://src/link/epic_rooms.gd")
const Shared := preload("res://src/link/shared_trip.gd")
const Gates := preload("res://src/home/gates.gd")
const FirstLetterSheet := preload("res://scenes/ui/first_letter_sheet.gd")
const Calls := preload("res://src/content/calls.gd")
const Korean := preload("res://src/core/korean.gd")
const Way := preload("res://src/navigation/way.gd")
const Goal := preload("res://src/navigation/goal.gd")
const Args := preload("res://src/dev/args.gd")

const TOAST_LOG_KINDS := {"GOAL": "good", "UPGRADE": "good", "AUTO_BUILD": "good", "LEVEL": "warm", "HELP": "warm"}
const AWAY_NEWS_TICKS := 300          ## 떠나 있는 기지의 소식은 이만큼 띄엄띄엄 알린다.
const TELL_MOST := 2                  ## 읽다 만 쪽지는 여기까지만 다시 띄운다
const SLOW_FPS := 26.0                ## 이보다 느린 화면이
const SLOW_SECONDS := 8.0             ## 이만큼 이어지면 가볍게 그리는 길을 알려 준다.
const COMMAND_SOUNDS := {"TRAVEL": "launch", "LAND": "arrive", "BUILD": "build", "GREET": "friend", "GIFT": "friend",
		"COLLECT": "found", "DELIVER": "stamp", "SLINGSHOT": "good", "SET_AUTOPILOT": "good", "WRITE_CAPSULE": "stamp", "GAZE": "friend", "DANCE": "star", "CHOOSE_WAY": "good", "DIG": "star", "STAMP": "stamp"}
const ACTIONS := {
	"u360_forward": [KEY_W, KEY_UP], "u360_back": [KEY_S, KEY_DOWN],
	"u360_left": [KEY_A, KEY_LEFT], "u360_right": [KEY_D, KEY_RIGHT],
	"u360_turn_left": [KEY_Q], "u360_turn_right": [KEY_E],
	"u360_jump": [KEY_SPACE], "u360_use": [KEY_F],
	"u360_map": [KEY_M], "u360_album": [KEY_B], "u360_base": [KEY_C], "u360_trips": [KEY_K], "u360_planets": [KEY_P],
	"u360_stamps": [KEY_T], "u360_hunt": [KEY_R], "u360_dance": [KEY_G], "u360_lost": [KEY_L],
}
const PAD_ACTIONS := {
	"u360_jump": JOY_BUTTON_A, "u360_use": JOY_BUTTON_X, "u360_map": JOY_BUTTON_Y, "u360_album": JOY_BUTTON_BACK,
	"u360_turn_left": JOY_BUTTON_LEFT_SHOULDER, "u360_turn_right": JOY_BUTTON_RIGHT_SHOULDER, "u360_base": JOY_BUTTON_DPAD_UP, "u360_dance": JOY_BUTTON_DPAD_DOWN,
}
const ANY_PAD := -1           ## 어느 게임패드든. 휴대폰은 게임패드가 아닌 것을 첫 번째로 세는 일이 있다
## 종이 위의 단추를 고르고 누르기. 이 엔진은 글쇠만 이어 두어서 게임패드는 우리가 잇는다
const PAPER_PAD := {
	"ui_accept": [JOY_BUTTON_A], "ui_cancel": [JOY_BUTTON_B, JOY_BUTTON_START],
	"ui_left": [JOY_BUTTON_DPAD_LEFT], "ui_right": [JOY_BUTTON_DPAD_RIGHT], "ui_up": [JOY_BUTTON_DPAD_UP], "ui_down": [JOY_BUTTON_DPAD_DOWN],
}
const PAPER_AXES := {
	"ui_left": [JOY_AXIS_LEFT_X, -1.0], "ui_right": [JOY_AXIS_LEFT_X, 1.0], "ui_up": [JOY_AXIS_LEFT_Y, -1.0], "ui_down": [JOY_AXIS_LEFT_Y, 1.0],
}
const PAD_AXES := {
	"u360_forward": [JOY_AXIS_LEFT_Y, -1.0], "u360_back": [JOY_AXIS_LEFT_Y, 1.0],
	"u360_left": [JOY_AXIS_LEFT_X, -1.0], "u360_right": [JOY_AXIS_LEFT_X, 1.0],
}

var session: RefCounted
var view: Node3D
var hud: Control
var music: Node
var ambience: Node
var link: Node                     ## 다른 컴퓨터와 이어진 길(src/link/link.gd)
var nearby: Node                   ## 같은 와이파이에 내 방을 알리거나 남의 방을 찾는다
var net: Node                      ## 방 번호로 인터넷에서 만나는 길. 에픽 플러그인과 열쇠가 있을 때만 깨어난다
var ranks: RefCounted              ## 온 세상 순위표. net 이 깨어났을 때만 쓴다
var steam: Node                    ## 스팀 친구를 부르는 길. 플러그인과 게임 번호가 있을 때만 깨어난다
var trip: Node3D                   ## 별자리 편지 길을 나는 동안의 무대. 그동안 view 는 잠깐 떼어 둔다.
var _world: Node3D
var _ui: Control
var _view_ui: Control
var _sheet_layer: Control
var _toasts: VBoxContainer
var _trip_error := ""             ## 출발을 다시 시도해 성공하면 거둘 안내
var _fade: ColorRect
var _sheet: Control
var _sheet_holds := false
var _late_toasts: Array = []      ## 놀이하는 동안 온 쪽지
var _level_told := {}             ## 곳 → 마지막으로 알린 친밀도 소식
var _answer := ""                 ## 방금 누른 것의 대답
var _told := ""                   ## 놀이의 결과 종이에 이미 적은 말
var _delivered := ""              ## 편지를 전한 대답. 답장을 읽으며 이미 안 것이다
var _view_kind := ""
var _here := ""                    ## 지난번에 본 배의 자리
var _map_open := false
var _under_map := {}              ## 지도를 펼 때 서 있던 자리. 접거나 떠나면 잊는다.
var _back_at := -1000             # 뒤로 가기를 마지막으로 들은 때(ms)
var _was_on_ground := false
var _last_log_seq := 0
var greeted_again: Array = []      ## 이번에 들른 곳 중 첫인사를 이미 나눈 곳. 로켓이 떠나면 비운다
var _away_told := -AWAY_NEWS_TICKS   ## 떠나 있는 기지의 소식을 마지막으로 띄운 때(tick)
var _light_told: Dictionary = {}  ## 답장이 왔다고 알린 빛 편지 {곳: 답장이 닿은 때}
var _light_beat := 0.0
var _capsule_told := -1           ## 도착을 알린 시간 우체통 편지(보낸 때)
var _loading := false
var _slow_for := 0.0              ## 느린 화면이 이어진 시간(초)
var _slow_told := false
var _blinking := false
var _next_blink := Callable()     ## 눈을 감고 있는 사이에 온, 놓치면 안 되는 장면 바꾸기
var prize := 0                     ## 엽서의 행성에서 방금 이겨 받은 연료
var _card_back := ""               ## 엽서 구경을 마치면 돌아갈 곳: trip 하던 여행, title 첫 화면
var duel: Node                    ## 깃발 대결을 이끄는 이(scenes/together/duel_run.gd). 대결 중이 아니면 null
var _duel_options: Dictionary = {}
var _slip: Control                ## 친구가 보낸 놀이 쪽지
var _slip_layer: Control
var _force_lift := -1.0e9         ## 친구가 놀이하는 중인데도 떠나려고 누른 때
var _card_at := 0
var _reading_card := false
var _in_game := false


func _ready() -> void:
	Settings.apply()
	get_window().files_dropped.connect(_on_dropped)
	Touch.setup(get_window())
	if Touch.on:
		var fingers := Fingers.new()
		add_child(fingers)
		fingers.roots = func() -> Array: return [_sheet, _slip_layer] if _sheet != null and _sheet.get("stops_walk") != false else [_sheet, _view_ui, hud, _slip_layer]
		fingers.pinched.connect(func(times: float) -> void:
			if view != null and view.has_method("pinch") and not overlay_open():
				view.call("pinch", times)
		)
		fingers.panned.connect(func(by: Vector2) -> void:
			if view != null and view.has_method("look_around") and not overlay_open():
				view.call("look_around", by)
		)
	_register_actions()
	Input.joy_connection_changed.connect(_on_pad_plugged)
	# 자동 검증은 플레이어의 저장 파일을 건드리지 않도록 따로 저장한다. 말도 따로 고르지 않으면 우리말로 본다.
	var save_path: String = Args.save_path(Args.list())
	var testing: bool = save_path != Args.SAVE
	var tongue: String = "ko" if testing else Settings.tongue()
	for argument: String in Args.list():
		if argument.begins_with("--tongue="):
			tongue = argument.trim_prefix("--tongue=")
	if testing:
		Settings.set_aside()
		Records.use(save_path.replace(".json", "_records.cfg"))
	Say.use(tongue)
	TranslationServer.set_locale({"zh": "zh_CN", "tw": "zh_TW"}.get(Say.tongue, Say.tongue))      # 줄을 바꾸는 자리와 한자의 모양이 말마다 다르다
	session = Session.new(save_path)
	session.state_changed.connect(_on_state_changed)
	session.notice.connect(_on_notice)
	session.command_done.connect(_on_command_done)
	Sfx.install(self)
	Settings.apply_sound()
	music = Music.new()
	add_child(music)
	ambience = Ambience.new()
	add_child(ambience)

	_world = Node3D.new()
	_world.name = "World"
	add_child(_world)
	var layer := CanvasLayer.new()
	layer.name = "UI"
	add_child(layer)
	_ui = Control.new()
	_ui.theme = Ui.theme()
	Ui.full(_ui)
	layer.add_child(_ui)
	_view_ui = Ui.full(Control.new())
	_ui.add_child(_view_ui)
	hud = Hud.new()
	_ui.add_child(hud)
	hud.setup(session, self)
	hud.visible = false
	_sheet_layer = Ui.full(Control.new())
	_ui.add_child(_sheet_layer)
	_slip_layer = Ui.full(Control.new())
	_ui.add_child(_slip_layer)
	_toasts = Toasts.new()
	_toasts.sky = func() -> Vector2: return hud.sky() if hud.visible else Vector2(0, hud.size.x)
	_ui.add_child(_toasts)
	_fade = ColorRect.new()
	_fade.color = Color(Ui.NIGHT, 0.0)
	Ui.full(_fade)
	_ui.add_child(_fade)

	var pace := Pace.new()
	pace.busy = func() -> bool: return _loading or not _in_game
	add_child(pace)
	if Finish.handheld():
		get_window().size_changed.connect(Settings.apply)          # 접는 휴대폰을 펴거나 창을 나누면 3D 의 점 수를 다시 맞춘다
	link = Link.new()
	add_child(link)
	link.setup(session)
	link.badge = Settings.value("badge")
	link.closed.connect(_on_link_closed)
	link.opened.connect(open_room)
	link.started.connect(_on_link_started)
	link.stopped.connect(_on_link_stopped)
	link.shared_ready.connect(_on_shared_ready)
	link.lifting.connect(_on_lift)
	link.called.connect(_on_called)
	link.crew_changed.connect(func() -> void:
		if _slip != null and not link.crew.has(_slip.seat):
			_drop_slip()          # 부른 친구가 떠났다
	)
	link.played.connect(_on_friend_word)
	link.carded.connect(_on_carded)
	link.told.connect(news)
	nearby = Nearby.new()
	add_child(nearby)
	steam = SteamFriends.new()
	add_child(steam)
	wake_steam()
	net = EpicRooms.new()
	add_child(net)
	wake_net()

	var called := SteamFriends.lobby_in(OS.get_cmdline_args())
	# 처음 켰을 때만 오프닝부터. 친구의 초대를 받고 온 사람과 자동 검사는 바로 첫 화면으로 간다.
	if not testing and called <= 0 and not Settings.value("opened"):
		show_opening()
	else:
		show_title()
	_handle_arguments()
	if called > 0:
		_follow(called)           # 친구의 초대를 받아 게임이 켜졌다


func _process(delta: float) -> void:
	_watch_pace(delta)
	_watch_light(delta)
	if _in_game and (session.shared != null or duel != null or not time_held()):        # 여럿이 함께면 누가 종이를 읽어도 시간은 흐른다
		session.advance(delta)
	if not _late_toasts.is_empty() and not _hush() and not _sheet_holds and _toasts.get_child_count() < Toasts.LIMIT and not _toasts.reading():        # 미뤄 둔 쪽지는 한 장씩, 다음 종이의 제목을 덮지 않게 낸다
		var late: Array = _late_toasts.pop_front()
		_toasts.show_message(late[0], late[1], true)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if _sheet != null:
			if _sheet.get("closable") != false:
				_sheet.call("close")
		elif _in_game and _map_open and session.state()["ship"]["mode"] == Schema.SURFACE:
			close_map()
		elif _in_game and not (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_B):          # B 는 종이를 닫기만 한다. 메뉴는 Start
			open_pause()
		get_viewport().set_input_as_handled()
		return
	if _in_game and event.is_action_pressed("u360_map") and _sheet != null and _sheet.get("opens_map") == true:
		close_sheet()               # "지도를 펴고 떠나요" 하는 이야기를 듣다가 바로 지도를 편다
		open_map()
		get_viewport().set_input_as_handled()
		return
	if not _in_game or overlay_open():
		return
	if link.walking() and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode >= KEY_1 and event.physical_keycode <= KEY_8:
		say_card(event.physical_keycode - KEY_1)
	elif event.is_action_pressed("u360_map"):
		if _map_open:
			close_map()
		else:
			open_map()
	elif event.is_action_pressed("u360_album"):
		open_album()
	elif event.is_action_pressed("u360_trips") and not Demo.on:
		open_trips()
	elif event.is_action_pressed("u360_planets"):
		open_planets()
	elif event.is_action_pressed("u360_stamps"):
		open_stamps()
	elif event.is_action_pressed("u360_lost") and not session.state()["lost"]["held"].is_empty():
		open_lost()
	elif event.is_action_pressed("u360_hunt") and view.has_method("open_map_sheet"):
		view.call("open_map_sheet")
	elif event.is_action_pressed("u360_base") and view.has_method("toggle_base"):
		view.call("toggle_base")
	elif event.is_action_pressed("u360_dance") and view.has_method("toggle_dance"):
		view.call("toggle_dance")
	else:
		return
	get_viewport().set_input_as_handled()


# ───────────────────────── 종이 ─────────────────────────

## 종이 한 장을 펼친다. 이미 펼친 종이는 접는다. holds: 펼친 동안 게임 시간과 걸음을 멈춘다.
func open_sheet(sheet: Control, holds: bool = true) -> void:
	_drop_sheet()
	_sheet = sheet
	_sheet_holds = holds
	_sheet_layer.add_child(sheet)
	if sheet.has_signal("closed"):
		sheet.closed.connect(close_sheet, CONNECT_ONE_SHOT)
	if holds:
		_put_off(_toasts.sweep(_in_game))
	_told = ""
	if sheet.get("quiet_toasts") == true:
		_forget(_delivered)                 # 답장을 읽고 곧바로 놀이를 하면, 편지를 전했다는 소식은 놀이 뒤에 다시 꺼내지 않는다
		if not sheet.has_signal("gestured"):          # 이야기 종이는 앞의 인사와 이어진다
			_forget_answers()
	hud.set_quiet(2 if holds else (3 if sheet.get("stops_walk") == false else 1))
	Sfx.play("open", 0.5)


## 편지와 답장을 읽는 동안에는 이름표, 할 일, 연료, 쪽지를 모두 물리고 이웃과 편지만 남긴다.
func read_quietly(on: bool) -> void:
	if hud.reading == on or _sheet == null:
		return
	hud.reading = on
	hud.set_quiet(2 if on else 1)
	if on:
		_put_off(_toasts.sweep(true))
	else:
		hud.refresh(session.state())


func close_sheet() -> void:
	if _sheet == null:
		return
	var old := _sheet
	_sheet = null
	_sheet_holds = false
	hud.reading = false
	Ui.leave(old)
	Sfx.play("close", 0.45)
	hud.set_quiet(0)
	hud.refresh(session.state())
	if view != null and view.has_method("on_sheet_closed"):
		view.call("on_sheet_closed")


func _drop_sheet() -> void:
	if _sheet != null and is_instance_valid(_sheet):
		_sheet_layer.remove_child(_sheet)
		_sheet.queue_free()
	_sheet = null
	_sheet_holds = false
	hud.reading = false


func sheet() -> Control:
	return _sheet


## 종이를 읽거나 이야기하거나 놀이하는 동안에는 걷지 않는다. 기지 종이처럼 걸으며 쓰는 것은 stops_walk 가 꺼져 있다.
func overlay_open() -> bool:
	return not _in_game or _sheet_holds or (_sheet != null and _sheet.get("stops_walk") != false)


func time_held() -> bool:
	return _sheet_holds or not _in_game


## 방금 누른 것의 대답이나 고치는 법처럼 지금 읽어야 하는 쪽지. 저 혼자 생긴 소식은 news 로 알린다.
func toast(message: String, kind: String = "info") -> void:
	if message.is_empty():
		return
	var after: bool = _in_game and not _sheet_holds and (_toasts.reading() or not _late_toasts.is_empty())      # 여행하는 동안에는 온 차례대로, 앞 쪽지를 읽은 다음에. 종이에서 누른 것의 대답은 바로 보인다
	if kind != "error" and (after or _hush() or _toasts.full()):
		_wait_turn([message, kind])
		return
	_put_off(_toasts.show_message(message, kind))


## 앞의 말이 벌써 지난 일이 되었을 때(블랙홀에 한 걸음씩 끌려갈 때) 앞의 말을 거두고 차례를 기다리지 않고 알린다.
func say_now(message: String, instead: Array = []) -> void:
	for words: String in instead:
		_toasts.retract(words)
		_forget(words)
	if not message.is_empty():
		_put_off(_toasts.show_message(message))


## 편지가 왔다, 친구가 왔다 같은 소식. 우표첩이나 수첩, 카드를 읽는 동안에는 덮을 때까지 기다린다.
func news(message: String, kind: String = "info") -> void:
	if _in_game and _sheet_holds and kind != "error":
		if not message.is_empty():
			_wait_turn([message, kind])
		return
	toast(message, kind)


## 똑같은 소식이 이미 기다리고 있으면 한 번만 알린다.
func _wait_turn(slip: Array) -> void:
	if slip not in _late_toasts:
		_toasts.anew(slip[0])
		_late_toasts.append(slip)


## 새 소식이 와서 낡은 것은 기다리던 줄에서 뺀다.
func _forget(words: String) -> void:
	_late_toasts = _late_toasts.filter(func(slip: Array) -> bool: return slip[0] != words)


## 놀이나 지도로 넘어가면 앞서 한 일의 대답(받은 친밀도와 연료)은 지난 일이다. 저 혼자 온 소식(편지, 친구)만 남긴다.
## 화성에서 공방 놀이를 마치자 그 전에 고친 바퀴 이야기가 떴다(2027-01-01, 일곱 번째 심사).
## 저 혼자 온 소식도 한 번 떴던 것은 두고 간다. 다음 놀이까지 끝낸 뒤 지도에 앞의 탱크 소식이 또 떴다(여덟 번째 심사). 편지가 왔다는 말만 다시 한다.
func _forget_answers() -> void:
	_late_toasts = _late_toasts.filter(func(slip: Array) -> bool: return slip[1] == "letter" or (slip[1] != "good" and _toasts.times(slip[0]) == 0))


## 결과 종이에 이미 적은 말이다. 종이를 접고 그대로 받으면 쪽지로 되풀이하지 않는다
func told_on_paper(message: String) -> void:
	_told = message


## 떠 있다가 거둔 쪽지는 기다리던 것보다 먼저 온 것이라 앞에 선다.
func _put_off(slips: Array) -> void:
	_late_toasts = slips.filter(func(slip: Array) -> bool: return _toasts.times(slip[0]) < TELL_MOST) + _late_toasts.filter(func(slip: Array) -> bool: return slip not in slips)


## 화면이 오래 뚝뚝 끊기면 가볍게 그리는 길이 있다고 한 번만 알려 준다.
func _watch_pace(delta: float) -> void:
	if _slow_told or not _in_game or Finish.handheld() or Settings.value("light") or not get_window().has_focus():
		_slow_for = 0.0
		return
	_slow_for = _slow_for + delta if Engine.get_frames_per_second() < SLOW_FPS else 0.0
	if _slow_for > SLOW_SECONDS:
		_slow_told = true
		news(Say.t("화면이 뚝뚝 끊기면 메뉴에서 '느린 컴퓨터에 맞춰 가볍게 그리기'를 켜 보세요."))


## 놀이하는 동안이나 도착한 곳의 이름이 떠 있는 동안, 편지를 주고받는 동안에는 쪽지를 모두 미룬다.
func _hush() -> bool:
	if _in_game and duel == null and not session.state()["first_letter"] and session.state()["ship"]["body_id"] == Schema.EARTH and session.state()["ship"]["mode"] == Schema.SURFACE:
		return true                 # 첫 편지를 받을 때까지는 국장님 이야기만 들리게 한다
	return (_sheet != null and _sheet.get("quiet_toasts") == true) or (view != null and is_instance_valid(view) and view.get("announcing") == true)


func open_pause() -> void:
	var made := PauseSheet.new()
	made.setup_menu(self, _in_game)
	open_sheet(made)


## 사는 곳의 창밖에 오늘 밤 뜨는 이웃들
func open_tonight() -> void:
	var made := NightSheet.new()
	made.setup_night(self)
	open_sheet(made)


## 화면 말을 고르는 우표책
func open_tongues() -> void:
	var made := TongueBook.new()
	made.setup_tongues(self)
	open_sheet(made)


func open_album(sheet_id: String = "") -> void:
	var made := AlbumSheet.new()
	made.setup_album(self, sheet_id)
	open_sheet(made)


## 서윤의 봉투. 우표첩에서 꺼내 본다.
func open_envelope(then: Callable = Callable()) -> void:
	var made := EnvelopeSheet.new()
	made.setup_envelope(self, then)
	open_sheet(made)


## 봉투의 한가운데를 골랐는가. 아직이면 고르는 종이를 펼치고, 고른 다음에 then 을 한다.
## 끝 장면은 늘 자기가 고른 그림으로 본다. 고르지 않은 그림을 대신 그려 넣지 않는다.
func _marked(then: Callable) -> bool:
	if not str(session.state()["mark"]).is_empty():
		return true
	open_envelope(then)
	return false


## 주소가 지워진 편지. page 는 lost_sheet.gd 의 쪽("letter", "shelf")
func open_lost(page: String = "") -> void:
	var made := LostSheet.new()
	made.setup_lost(self, page)
	open_sheet(made)


## 빛 우체통. 답장이 한 곳에서만 와 있으면 그 편지를 바로 편다.
func open_light(place: String = "") -> void:
	var here := LightMail.waiting(session.state(), WallClock.now())
	if place.is_empty() and here.size() == 1:
		place = here[0]
	var made := LightSheet.new()
	made.setup_light(self, place)
	open_sheet(made)


## 내 별을 고르고 행성을 빚는다. 이미 있으면 지금 모습에서 시작해 다시 빚는다.
func open_home() -> void:
	if session.visiting():
		toast(Shared.refusal("HOME_MAKE"))
		return
	if not session.home.open(session.state()):
		toast(Say.t("편지를 조금 더 전하면 내 별을 가질 수 있어요."))
		return
	if session.state()["home"].is_empty():
		gather_star()
	else:
		shape_home()


## 먼지를 모아 별을 켜는 장면. 내 별을 처음 만들 때와, 별을 고르는 쪽에서 다시 해 보고 싶을 때 연다.
func gather_star() -> void:
	var made := StarBirth.new()
	made.setup_birth()
	made.gathered.connect(func(star: String) -> void: shape_home("reach", star))
	made.skipped.connect(func() -> void: shape_home())
	open_sheet(made)


## 별과 행성을 빚는 종이. star: 방금 켠 별
## like: 회전대에서 고른 상상의 별. 그 모습에서 시작한다
func shape_home(from: String = "star", star: String = "", like: Dictionary = {}) -> void:
	var ground := Own.key(Own.PLANET) + Own.shape()
	var made := HomeSheet.new()
	made.setup_home(self, from, star, like)
	made.regather.connect(gather_star)
	made.made.connect(func() -> void:
		close_sheet()
		if _view_kind != "surface:" + Own.PLANET:
			show_on_map(Own.PLANET)
		elif ground != Own.key(Own.PLANET) + Own.shape():
			# 서 있던 땅이 바뀌었다. 있던 자리에서 새 땅을 다시 짓는다
			var step: Dictionary = view.under_map()
			_view_kind = ""
			_apply_screen(session.state(), false, step)
	)
	open_sheet(made)


# ── 그림 엽서 ──

## 내 행성을 엽서로 만든다. 사진을 찍어야 해서 내 행성에 내려 있을 때만 편다
func open_post() -> void:
	if _view_kind != "surface:" + Own.PLANET or session.visiting() or session.state()["home"].is_empty():
		return
	open_sheet(PostSheet.new())
	_sheet.setup_post(self)


## 받은 엽서를 편다. 첫 화면에서는 같이 놀기의 한 쪽이다
func open_cards() -> void:
	if not _in_game:
		open_together("cards")
		return
	var made := CardsSheet.new()
	made.setup_cards(self)
	open_sheet(made)


## 엽서 그림을 고르는 창을 띄운다
func pick_card() -> void:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		toast(Say.t("이 기기에서는 그림을 고르는 창을 열 수 없어요."), "error")
		return
	var from := OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS) if not Touch.on else ""
	DisplayServer.file_dialog_show(Say.t("엽서 그림 열기"), from, "", false, DisplayServer.FILE_DIALOG_MODE_OPEN_FILE, PackedStringArray(["*.png,*.jpg,*.jpeg,*.webp;" + Say.t("그림") + ";image/png,image/jpeg,image/webp"]),
			func(good: bool, paths: PackedStringArray, _filter: int) -> void:
		if good and not paths.is_empty():
			read_card.call_deferred(_open_picture(paths[0])))


func paste_card() -> void:
	if not DisplayServer.clipboard_has_image():
		toast(Say.t("복사한 그림이 없어요. 메신저에서 엽서 그림을 복사한 다음 눌러 주세요."), "error")
		return
	read_card(DisplayServer.clipboard_get_image())


## 창에 끌어다 놓은 그림. 놀이나 이야기 중에는 받지 않는다
func _on_dropped(files: PackedStringArray) -> void:
	if files.is_empty() or Demo.on or duel != null or trip != null or link.on() or session.calling() or (_in_game and view is SurfaceView and view.stage != null):
		return
	if files[0].get_extension().to_lower() in ["png", "jpg", "jpeg", "webp"]:
		read_card(_open_picture(files[0]))


## 확장자가 틀린 그림도 있어서 내용의 첫머리를 보고 연다
static func _open_picture(path: String) -> Image:
	var bytes := FileAccess.get_file_as_bytes(path)
	var image := Image.new()
	if bytes.size() < 12:
		return null
	var problem := ERR_FILE_UNRECOGNIZED
	if bytes[0] == 0x89 and bytes[1] == 0x50:
		problem = image.load_png_from_buffer(bytes)
	elif bytes[0] == 0xFF and bytes[1] == 0xD8:
		problem = image.load_jpg_from_buffer(bytes)
	elif bytes.slice(8, 12).get_string_from_ascii() == "WEBP":
		problem = image.load_webp_from_buffer(bytes)
	return image if problem == OK else null


## 그림에서 엽서를 읽는다. 그림이 크면 한참 걸리므로 다른 일꾼에게 맡기고 화면은 멈추지 않는다
func read_card(image: Image) -> void:
	if image == null or image.is_empty():
		toast(Say.t("그림을 열지 못했어요. PNG나 JPG 그림을 골라 주세요."), "error")
		return
	if _reading_card:
		return
	_reading_card = true
	var found := {}
	var work := WorkerThreadPool.add_task(func() -> void: found.merge(Weave.look(image)))
	while not WorkerThreadPool.is_task_completed(work):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(work)
	_reading_card = false
	if found["words"].is_empty():
		toast(Say.t("이 그림에서는 엽서의 무늬를 읽지 못했어요. 친구에게 그림을 원본으로 다시 보내 달라고 해 보세요."), "error")
		return
	var card := Postcard.unpack(found["words"])
	match card.get("kind", ""):
		"planet":
			var photo := CardFace.crop(image, found)
			Cards.add(card["id"], found["words"], int(Time.get_unix_time_from_system()), photo.save_jpg_to_buffer(0.85) if photo != null else PackedByteArray())
			Sfx.play("stamp", 0.6)
			open_cards()
			toast(Say.t("%s 엽서를 받았어요. 눌러서 놀러 가 보세요.") % Say.named(Own.name_of(card["home"])), "good")
		"reply":
			Cards.hold_reply(found["words"])
			if not _take_replies():
				toast(Say.t("친구의 답장을 받아 두었어요. 그 엽서를 부친 여행을 이어 하면 방명록에 적혀요."), "good")
		_:
			toast(Say.t("더 새로운 게임에서 만든 엽서예요. 게임을 새 판으로 바꾸면 열려요."), "error")


## 기다리던 답장 가운데 이 여행에서 부친 엽서의 것을 방명록에 적는다. 하나라도 적었으면 참
func _take_replies() -> bool:
	if not _in_game or session.visiting() or session.just_for_fun or session.state()["home"].is_empty():
		return false
	var taken := false
	for words: PackedByteArray in Cards.replies().duplicate():
		var reply := Postcard.unpack(words)
		if reply["to"] not in session.state()["home"]["sent"]:
			continue
		Cards.drop_reply(words)
		if session.state()["home"]["friends"].any(func(friend: Dictionary) -> bool: return friend["id"] == reply["id"]):
			toast(Say.t("벌써 받은 답장이에요."))
			taken = true
		elif session.dispatch({"type": "HOME_REPLY", "to": reply["to"], "id": reply["id"], "who": reply["hero"], "plate": reply["plate"], "stuff": reply["stuff"], "marks": reply["marks"]})["ok"]:
			taken = true
			var who: String = Nicknames.read(reply["plate"]) if Nicknames.known(reply["plate"]) else str(session.worlds.hero(reply["hero"])["name"])
			toast(Say.t("친구가 다녀갔어요: %s. 두고 간 선물: %s") % [who, "%s %d" % [Ground.name_of(reply["stuff"]), int(session.balance.home().get("friend_gives", 2))]], "good")
	return taken


## 엽서의 행성으로 놀러 간다. 하던 여행은 저장해 두고, 다녀오면 그 자리에서 이어 한다
func visit_card(id: int) -> void:
	var kept := Cards.of(id)
	var card := Postcard.unpack(kept.get("words", PackedByteArray()))
	if card.get("kind") != "planet" or link.on() or duel != null:
		return
	for play: Dictionary in card["home"]["plays"]:
		if play["id"] in kept["won"] or Cards.is_mine(id):
			play["fuel"] = 0                       # 이 엽서에서 벌써 받은 상자
	var hero: String = TogetherSheet.my_hero()
	if _in_game and not session.calling():
		_card_back = "trip"
		hero = session.hero_id()
		save_now()
	elif not _in_game:
		_card_back = "title"
		var mine: Dictionary = session.save_store.current()
		if not mine.is_empty():
			hero = str(mine.get("hero", hero))
	blink(func() -> void:
		_loading = true
		_enter_game()
		prize = 0
		_late_toasts.clear()          # 내 여행의 소식은 다녀와서 본다
		_toasts.sweep(false)
		hud.set_calling(true)
		session.call_on(card, hero)
		_last_log_seq = int(session.state()["log_seq"])
		_loading = false
		Cards.visited(id, int(Time.get_unix_time_from_system()))
		var who: String = Nicknames.read(card["plate"]) if Nicknames.known(card["plate"]) else str(session.worlds.hero(card["hero"])["name"])
		news(Say.t("엽서를 보낸 사람: %s. 마음껏 둘러보고 놀이 푯말이 있으면 겨뤄 봐요.") % who)
	, true)


## 돌아가기 앞서 답장을 부칠지 묻는다
func leave_card() -> void:
	open_sheet(PostSheet.new())
	_sheet.wants_home.connect(end_card)
	_sheet.setup_post(self, "reply")


func end_card() -> void:
	blink(func() -> void:
		var back := _card_back
		_end_card()
		if back == "trip":
			continue_game()
		else:
			show_title()
			open_together("cards")
	, true)


func _end_card() -> void:
	if session.calling():
		session.end_call()
		hud.set_calling(false)
		_late_toasts.clear()
		_toasts.sweep(true)           # 친구의 행성에서 들은 소식은 두고 온다


## 빛 편지를 부칠 수 있는가. 친구의 여행에서는 내 편지를 부치지 않는다
func can_light() -> bool:
	return not session.visiting() and not session.just_for_fun and LightMail.PLACES.any(func(place: String) -> bool: return LightMail.met(session.state(), place))


## 진짜 시각으로 답장이 닿았는지 1초에 한 번 본다. 게임을 꺼 둔 사이에 온 것은 다시 켰을 때 알린다.
func _watch_light(delta: float) -> void:
	_light_beat += delta
	if _light_beat < 1.0:
		return
	_light_beat = 0.0
	if not _in_game or _loading or duel != null or not can_light():
		return
	var state: Dictionary = session.state()
	for place: String in LightMail.waiting(state, WallClock.now()):
		var back := int(state["light"][place]["back"])
		if _light_told.get(place) == back:
			continue
		_light_told[place] = back
		if not _sheet is LightSheet:            # 빛 우체통을 펴 놓았으면 그 종이가 알려 준다
			hud.letter_arrived(Say.t("%s에서 빛 편지의 답장이 왔어요. 우표첩에서 읽을 수 있어요.") % Say.named(session.catalog.short_name(place)))
			Sfx.play("letter")


## 봉투가 할머니께 돌아간 날. 마지막 편지를 전한 다음에 본다.
func open_homecoming() -> void:
	if not _marked(open_homecoming):
		return
	var made := Homecoming.new()
	made.setup_homecoming(session, func(place: String) -> String: return session.catalog.short_name(place))
	open_sheet(made)


## 체험판의 끝. 절구에게 봉투를 보여 준 다음에 본다.
func open_demo_end() -> void:
	if not _marked(open_demo_end):
		return
	var made := DemoEnd.new()
	made.setup_homecoming(session, func(place: String) -> String: return session.catalog.short_name(place))
	made.left.connect(func() -> void:
		save_now()
		blink(func() -> void: show_title(), true))
	open_sheet(made)


## 탐험 수첩. place 를 주면 그곳의 쪽을 펼친다.
func open_stamps(place: String = "", stamp: String = "") -> void:
	var made := StampsSheet.new()
	made.setup_stamps(self, place, stamp)
	open_sheet(made)


## 같이 놀기. 첫 화면에서만 연다. tab: here(한 컴퓨터에서) | wifi | net | steam
func open_together(tab: String = "") -> void:
	var made := TogetherSheet.new()
	made.setup_together(self, tab)
	open_sheet(made)


## 이름표를 만드는 종이. 접으면 back 으로 돌아간다.
func open_names(hero: String, back: Callable) -> void:
	var made := NamesSheet.new()
	made.setup_names(self, hero, back)
	open_sheet(made)


## 친구들이 모인 방. 첫 화면 위에 펼친다.
func open_room() -> void:
	var made := RoomSheet.new()
	made.setup_room(self)
	open_sheet(made)


## 둘이 노는 무대로 옮겨 간다. 혼자 하던 여행의 저장은 건드리지 않는다.
func enter_room(options: Dictionary) -> void:
	blink(func() -> void:
		_in_game = false
		_drop_sheet()
		_free_view()
		hud.visible = false
		view = RoomView.new()
		_world.add_child(view)
		view.setup(session, _view_ui, self, options)
	, true)


# ───────────────────────── 다른 컴퓨터의 친구들 ─────────────────────────

func _on_link_closed(message: String) -> void:
	var tab: String = link.kind
	_drop_slip()
	show_title()
	open_together(tab)
	toast(message)


## api 와 make 는 검사와 사진 찍기에서 진짜 스팀 대신 끼워 넣는 것
func wake_steam(api: Object = null, make: Callable = Callable()) -> void:
	if steam.setup(link, api, make):
		steam.opened.connect(open_room)
		steam.failed.connect(func(message: String) -> void: toast(message, "error"))
		steam.asked.connect(_follow)


## api 와 make 는 검사와 사진 찍기에서 진짜 에픽 대신 끼워 넣는 것
func wake_net(api: Object = null, make: Callable = Callable()) -> void:
	if net.setup(link, api, make):
		ranks = EpicRanks.new().setup(net)
		if not str(Settings.value("ranked")).is_empty():
			net.signature = Settings.value("ranked")          # 방을 열 때 순위표의 이름을 덮어쓰지 않는다
		net.opened.connect(open_room)
		net.failed.connect(func(message: String) -> void: toast(message, "error"))


## 스팀 친구의 방으로 간다. 혼자 하던 여행은 저장하고 떠난다.
func _follow(number: int) -> void:
	if _in_game and not session.visiting() and not session.just_for_fun:
		save_now()
	show_title()
	open_together("steam")
	steam.join(number, TogetherSheet.my_hero())
	toast(Say.t("방에 들어가고 있어요…"))


func _on_link_started(kind: String, options: Dictionary) -> void:
	var seats: Array = options.get("seats", [])
	if kind == "duel":
		if link.seat in seats and seats.all(func(seat: Variant) -> bool: return link.crew.has(seat)) and int(options.get("planets", 0)) in range(1, 10):
			start_duel(options)
		return
	if seats.size() != 2 or link.seat not in seats or not link.crew.has(seats[0]) or not link.crew.has(seats[1]):
		return            # 구경하는 사람은 방에서 기다린다
	if options.has("game") and not (options["game"] is String and Race.HOMES.has(options["game"])):
		return            # 판이 다른 친구가 이 게임에 없는 놀이를 골랐다
	var left: bool = seats[0] == link.seat
	var given := options.duplicate()
	given["heroes"] = [link.crew[seats[0]], link.crew[seats[1]]]
	given["here"] = [left, not left]
	given["partner"] = seats[1] if left else seats[0]
	enter_room(given)


func _on_link_stopped() -> void:
	if view is TitleView:
		return
	blink(func() -> void:
		show_title(true)
		open_room()
	, true)


## 선장이 하던 여행(없으면 새 여행)에 방에 모인 친구들을 태운다. 행성은 친구들에게 알린 다음에 불러온다.
func travel_together() -> void:
	var hero: String = link.crew[0]
	session.router.hold(true)
	if session.save_store.has_save():
		continue_game()
	else:
		start_new(hero)
	if _in_game and link.leading():
		link.begin("trip")
	session.router.hold(false)


## 선장의 여행이 도착했다. 처음이면 그 별로 들어가고, 다시 받은 것이면 화면은 저절로 맞춰진다.
func _on_shared_ready() -> void:
	if _in_game:
		return
	_loading = true
	_enter_game()
	session.visit()
	_last_log_seq = int(session.state()["log_seq"])
	_away_told = -AWAY_NEWS_TICKS
	_on_state_changed(session.state())
	_loading = false


func _on_lift() -> void:
	_drop_slip()
	if not _in_game or trip != null or session.state()["ship"]["mode"] != Schema.SURFACE:
		return
	_drop_sheet()
	hush(false)
	hud.set_quiet(0)
	_map_open = false
	_apply_screen(session.state(), true)
	view.call("depart", func() -> void: pass)


# ───────────────────────── 행성 깃발 대결 ─────────────────────────

func start_duel(options: Dictionary) -> void:
	blink(func() -> void:
		_drop_sheet()
		_close_duel()
		_duel_options = options
		duel = DuelRun.new()
		add_child(duel)
		duel.setup(self, options)
		duel.start()
	, true)


## 그 행성에 새로 내린다.
## landed: 새 여행으로 바뀐 바로 그때 부른다. 그 앞까지는 아직 앞사람의 여행이다.
func land_duel(place: String, world_seed: int, hero: String, landed: Callable) -> void:
	blink(func() -> void:
		if duel == null:
			return
		_loading = true
		_enter_game()
		hud.set_duel(true)
		session.just_for_fun = true
		session.own_hero = hero
		Duel.land(session, place, world_seed)
		_last_log_seq = int(session.state()["log_seq"])
		_loading = false
		landed.call()
	, true)


## 로켓에서 내려 걸을 수 있는가. 대결의 시계는 그때부터 간다.
func on_foot() -> bool:
	return _in_game and view is SurfaceView and not view._landing


## 하던 놀이와 이야기를 접고 결과를 볼 준비를 한다.
func clear_for_duel() -> void:
	_drop_sheet()
	hush(false)
	hud.set_quiet(0)
	if view is SurfaceView:
		view.call("wrap_up")


func again_duel() -> void:
	var options := _duel_options.duplicate()
	options["seed"] = randi() & 0x7FFFFFFF
	if link.on():
		options["seats"] = link.crew.keys()
		link.begin("duel", options)
	else:
		start_duel(options)


func leave_duel() -> void:
	if link.on() and link.leading():
		link.back_to_room()
		return
	var linked: bool = link.on()
	blink(func() -> void:
		show_title(linked)
		if linked:
			open_room()
		else:
			open_together("here")
	, true)


func _close_duel() -> void:
	if duel != null:
		duel.stop()
		duel = null
	hud.set_duel(false)
	session.just_for_fun = false
	if session.shared == null:
		session.own_hero = ""


## 외계어 카드를 건넨다.
func say_card(number: int) -> void:
	var now := Time.get_ticks_msec()
	if link.walking() and Calls.has(number) and now - _card_at > 700:
		_card_at = now
		link.card(number)


func _on_carded(seat: int, number: int) -> void:
	if not _in_game or not Calls.has(number) or not link.crew.has(seat):
		return
	if view != null and view.has_method("show_call") and view.call("show_call", seat, number):
		return
	if seat != link.seat:
		news("%s: %s" % [link.seat_name(seat), Calls.words(number)])


func _on_called(seat: int, game: Dictionary) -> void:
	if not _in_game or trip != null or _slip != null or not (view is SurfaceView) or view.stage != null or not SurfaceView.Games.has(str(game.get("game", ""))):
		link.reply(seat, false)
		return
	_slip = CallSlip.new()
	_slip_layer.add_child(_slip)
	_slip.setup(seat, link.seat_name(seat), str(game["game"]))
	_slip.answered.connect(func(yes: bool) -> void:
		_drop_slip()
		if yes and view is SurfaceView:
			yes = view.join_game(seat, game)
		link.reply(seat, yes)
	)
	Sfx.play("letter")


func _on_friend_word(seat: int, _round: int, what: Dictionary) -> void:
	if what.has("gone") and _slip != null and _slip.seat == seat:
		_drop_slip()


func _drop_slip() -> void:
	if _slip != null:
		_slip.queue_free()
		_slip = null


## 놀이하는 친구가 있으면 한 번 말리고, 곧바로 다시 누르면 그대로 떠난다.
func friends_ready() -> bool:
	return session.shared == null or _friends_ready()


func _friends_ready() -> bool:
	var busy: Array = link.playing()
	if busy.is_empty() or Time.get_ticks_msec() - _force_lift < 12000.0:
		return true
	_force_lift = Time.get_ticks_msec()
	toast(Say.t("%s 아직 놀이를 하고 있어요. 한 번 더 누르면 그대로 떠나요.") % Korean.josa(link.seat_name(busy[0]), "이"))
	return false


## 펼친 종이를 소리 없이 치운다.
func drop_sheet() -> void:
	_drop_sheet()


## 이곳 이웃들의 말
func open_tongue(place: String) -> void:
	var made := TongueSheet.new()
	made.setup_tongue(self, place)
	open_sheet(made)


## 찾은 보물의 이야기. fresh: 방금 파냈는지
func open_treasure(place: String, fresh: bool = false) -> void:
	var made := TreasureSheet.new()
	made.setup_treasure(self, place, fresh)
	open_sheet(made)


## 별자리 책. id 를 주면 그 별자리를 펼친다.
func open_trips(id: String = "") -> void:
	if _sheet != null and view.has_method("on_sheet_closed"):
		view.call("on_sheet_closed")        # 별을 보다가 펼쳤으면 별 보기 자리를 치운다
	var made := TripsSheet.new()
	made.setup_trips(self, id)
	open_sheet(made)


## 별의 기억(엽서 회전대). id 를 주면 그곳의 엽서를 집어 든다. way: 뒷면(가는 길)을 펼친다
func open_planets(id: String = "", way: bool = false, wish: bool = false) -> void:
	var made := RackSheet.new()
	made.setup_rack(self, id, way, wish)
	open_sheet(made)


## 행성 카드. leaving: 떠나려던 참이면 카드 안에 떠나기 단추를 둔다.
func open_card(id: String, leaving: bool = false, short: bool = false) -> void:
	var made := PlanetCardSheet.new()
	made.setup_card(self, id, leaving, short)
	open_sheet(made)


## 도감에서 고른 행성을 지도에서 보여 준다.
func show_on_map(id: String) -> void:
	close_sheet()
	if not _map_open and session.state()["ship"]["mode"] == Schema.SURFACE:
		open_map()
	if view.has_method("select"):
		view.call("select", id, true)


## 별자리 편지 길을 떠난다. 있던 화면은 그대로 떼어 두었다가 돌아오면 다시 붙인다.
func fly_trip(id: String) -> void:
	if not _in_game or trip != null or session.state()["ship"]["mode"] == Schema.FLIGHT:
		return
	Sfx.play("launch", 0.8)
	blink(func() -> void: _begin_trip(id))


func _begin_trip(id: String) -> void:
	_drop_sheet()
	if trip == null:
		_world.remove_child(view)
		_view_ui.visible = false
	else:
		_world.remove_child(trip)
		trip.queue_free()
	trip = TripStage.new()
	_world.add_child(trip)
	trip.setup(id)
	var made := TripSheet.new()
	made.setup_trip(self, trip, id)
	made.left.connect(func(again: bool) -> void:
		if again:
			blink(func() -> void: _begin_trip(id))
		else:
			blink(func() -> void: _end_trip(id))
	, CONNECT_ONE_SHOT)
	open_sheet(made)
	_play_place("space")


func _end_trip(id: String) -> void:
	if trip == null:
		return
	_drop_sheet()
	_world.remove_child(trip)
	trip.queue_free()
	trip = null
	_world.add_child(view)
	_view_ui.visible = true
	var state: Dictionary = session.state()
	_apply_screen(state)
	hud.refresh(state)
	_play_place(str(state["ship"]["body_id"]) if _view_kind.begins_with("surface") else "space")
	open_trips(id)


## 시간 우체통. 블랙홀 곁에서는 쓰고, 다 온 편지는 우표첩에서도 연다.
func open_capsule(place_id: String) -> void:
	var made := CapsuleSheet.new()
	made.setup_capsule(self, place_id)
	open_sheet(made)


## 나중의 나에게 보낸 편지가 도착했는지
func capsule_due() -> bool:
	var capsule: Variant = session.state()["capsule"]
	return capsule != null and int(session.state()["tick"]) >= int(capsule["due"])


func open_letter(letter_id: String, back_to_album: bool = false) -> void:
	var made := LetterSheet.new()
	made.setup_letter(self, letter_id, back_to_album)
	open_sheet(made)


# ───────────────────────── 시작과 끝 ─────────────────────────

## keep_link: 친구들과 이어진 채로 방으로 돌아올 때
## 오프닝을 튼다. 끝나거나 건너뛰면 end_opening() 이 첫 화면으로 데려간다.
func show_opening() -> void:
	_drop_sheet()
	_free_view()
	hud.visible = false
	view = OpeningView.new()
	_world.add_child(view)
	view.call("setup", session, _view_ui, self)
	_curtain()
	ambience.play_place("space")
	Sfx.set_air(true)


## 오프닝의 마지막 그림 밑에서 첫 화면을 세우고, 그림을 천천히 걷는다. 세우는 동안 화면이 멈춘 듯 보이지 않는다.
func end_opening() -> void:
	if not Settings.value("opened"):
		Settings.set_value("opened", true)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
	var last := TextureRect.new()
	Ui.full(last)
	last.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	if DisplayServer.get_name() != "headless":
		last.texture = ImageTexture.create_from_image(get_viewport().get_texture().get_image())
	_ui.add_child(last)
	show_title(true)
	_fade.color.a = 0.0
	var tween := last.create_tween()
	tween.tween_property(last, "modulate:a", 0.0, 0.9).set_delay(0.15).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(last.queue_free)


func show_title(keep_link: bool = false) -> void:
	if not keep_link:
		link.leave()
		nearby.stop()
	if duel == null:
		_late_toasts.clear()          # 여행하며 온 소식은 첫 화면까지 따라오지 않는다
	_close_duel()
	_end_card()
	_drop_slip()
	_in_game = false
	_map_open = false
	session.active = false
	_drop_sheet()
	var arriving := view is OpeningView
	_free_view()
	hud.visible = false
	view = TitleView.new()
	view.set("arriving", arriving)
	_world.add_child(view)
	view.call("setup", session, _view_ui, self)
	_curtain()
	_play_place("sol.earth", "title")


## 지난 여행을 꺼내거나 새로 떠날 때 뜬 안내다. 이번에 성공했다면 지난 실수가 다시 보이지 않게 한다.
func trip_error(words: String) -> void:
	if not _trip_error.is_empty():
		_forget(_trip_error)
		_toasts.retract(_trip_error)
	_trip_error = words
	if not words.is_empty():
		toast(words, "error")


## 하던 여행을 보관하고 새로 떠난다. 보관하지 못하면 첫 화면에 그대로 있는다.
func start_new(hero_id: String, shown: Dictionary = {}) -> bool:
	var world_seed := Args.smoke_seed(Args.list(), randi_range(1, 999999))
	var kept: Dictionary = session.begin_saved(world_seed, hero_id, shown)
	if not kept["ok"]:
		trip_error(kept["message"])
		return false
	_last_log_seq = 0
	_away_told = -AWAY_NEWS_TICKS
	_enter_game()
	_on_state_changed(session.state())
	return true


func continue_game(from_backup: bool = false, shown: Variant = null) -> void:
	_loading = true
	_enter_game()
	var loaded: Dictionary = session.load_backup(shown) if from_backup else session.load_game(shown)
	_loading = false
	_last_log_seq = int(session.state()["log_seq"])
	_away_told = -AWAY_NEWS_TICKS
	if not loaded["ok"]:
		show_title()
		view.call("offer_backup", str(loaded["message"]), loaded.get("backup_state", {}))
	elif from_backup:
		toast(Say.t("하나 전 저장에서 이어서 시작해요."), "good")


func _enter_game() -> void:
	trip_error("")
	Demo.over = false
	_capsule_told = -1
	_light_told = {}
	_drop_sheet()
	_free_view()
	_in_game = true
	_map_open = false
	_was_on_ground = false
	hud.visible = true
	hud.set_quiet(0)


## 창의 X 를 눌러 닫아도, 하던 여행은 그 자리에서 저장하고 끝낸다.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_go_back()
	# 휴대폰은 다른 앱으로 넘어간 게임을 말없이 닫기도 하므로 넘어갈 때마다 저장한다
	elif what in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_PAUSED] and _in_game and not _loading and session != null and not session.visiting() and not session.just_for_fun:
		save_now()


## 안드로이드의 뒤로 가기. 컴퓨터의 Esc 와 같고, 첫 화면에서는 게임을 닫는다.
## 안드로이드는 한 번 누른 것을 몇 ms 사이에 두 번 알려 준다. 그대로 들으면 열자마자 닫히므로 뒤엣것은 듣지 않는다.
func _go_back() -> void:
	var now := Time.get_ticks_msec()
	if now - _back_at < 200:
		return
	_back_at = now
	if not _in_game and _sheet == null and view is TitleView and not view.get("_picking"):
		get_tree().quit()
		return
	for down: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = "ui_cancel"
		event.pressed = down
		get_window().push_input.call_deferred(event)        # Input.parse_input_event 는 다음 손짓이 올 때까지 묵혀 둔다


func save_now() -> Dictionary:
	if view != null and view.has_method("prepare_save"):
		view.call("prepare_save")
	_note_boxes(session.state())
	return session.save_game()


## 우체통을 세운 곳의 수를 내 기록에 적어 둔다. 친구의 여행에서 세운 것은 넣지 않는다.
func _note_boxes(state: Dictionary) -> void:
	if not session.visiting() and not session.just_for_fun:
		Records.keep("boxes", session.balance.boxes(state).size())


# ───────────────────────── 상태 → 화면 ─────────────────────────

func open_map() -> void:
	if not _in_game or _map_open:
		return
	if duel != null:
		toast(Say.t("깃발을 꽂으면 다음 행성으로 떠나요."))
		return
	if session.calling():
		leave_card()
		return
	if view is SurfaceView and view.desk != null:
		view.desk.open_tubes()
		return
	_map_open = true
	_drop_sheet()
	_put_off(_toasts.sweep(true))
	_forget_answers()
	var step: Dictionary = view.under_map() if view is SurfaceView else {}
	_apply_screen(session.state())
	_under_map = step


## 지도에서 고른 곳으로 떠난다. 처음 가는 곳이면 행성 카드를 먼저 읽는다(read: 이미 읽고 떠나기를 눌렀는지).
## 첫 편지를 아직 받지 않았으면 떠나기 바로 앞에 국장님이 건넨다.
## 땅에 있으면 이륙하는 모습을 먼저 보여 준다.
func depart(target: String, short: bool = false, read: bool = false) -> void:
	if session.visiting():
		toast(Shared.refusal("CAPTAIN_ONLY"))
		Sfx.play("error")
		return
	var quote: Dictionary = session.navigation.quote(session.state(), target)
	if not quote["ok"] and not (short and quote["short"]):
		toast(quote["message"], "error")
		Sfx.play("error")
		return
	if not read and target not in session.state()["discovered"] and PlanetCardSheet.Card.has(target):
		open_card(target, true, short)
		return
	if not session.state()["first_letter"] and session.state()["ship"]["body_id"] == Schema.EARTH:
		open_sheet(FirstLetterSheet.new().setup_first(self, func() -> void: depart(target, short, true)))
		return
	if session.shared != null and not _friends_ready():
		return
	_drop_sheet()
	hud.set_quiet(0)
	var go := func() -> void: session.dispatch({"type": "TRAVEL", "body_id": target, "short": short})
	if session.state()["ship"]["mode"] != Schema.SURFACE:
		go.call()
		return
	_map_open = false
	_apply_screen(session.state(), true)
	if session.shared != null:
		link.lift()
	view.call("depart", go)


## 숨은 행성에서 나간다. 로켓이 떠올라 하얀 구멍으로 튀어나가면 들어온 블랙홀의 곁이다
func leave_desk() -> void:
	_white_hole({"type": "TAKEOFF"})


## 만든이에게 소원을 빈다. 가고 싶은 곳(body_id)이면 그리로 바로 떠난다
func make_wish(wish: String, body_id: String = "") -> void:
	if wish == "place":
		_white_hole({"type": "MAKER_WISH", "wish": wish, "body_id": body_id})
		return
	var done: Dictionary = session.dispatch({"type": "MAKER_WISH", "wish": wish, "body_id": ""})
	if not done["ok"]:
		return                           # 까닭은 session.notice 가 알린다
	close_sheet()
	Sfx.play("mission")


func _white_hole(command: Dictionary) -> void:
	if session.visiting():
		toast(Shared.refusal("CAPTAIN_ONLY"), "error")
		Sfx.play("error")
		return
	if session.shared != null and not _friends_ready():
		return
	_drop_sheet()
	hud.set_quiet(0)
	if session.shared != null:
		link.lift()
	view.call("depart", func() -> void:
		blink(func() -> void:
			var done: Dictionary = session.dispatch(command)
			if not done["ok"]:
				_view_kind = ""
				_apply_screen(session.state())
		, true, true)
	)


## 별문으로 건너간다. 문 속의 빛이 화면을 덮은 사이에 그곳으로 옮겨 선다
func pass_gate(target: String) -> void:
	var problem := Shared.refusal("CAPTAIN_ONLY") if session.visiting() else Gates.why_not(session.state(), target)
	if not problem.is_empty():
		toast(problem, "error")
		Sfx.play("error")
		return
	if session.shared != null and not _friends_ready():
		return
	_drop_sheet()
	hud.set_quiet(0)
	view.call("enter_gate", func() -> void:
		blink(func() -> void: session.dispatch({"type": "GATE", "body_id": target}), false, true)
	)


func close_map() -> void:
	# 땅에 내려 있지 않으면 지도가 곧 바깥 풍경이라 접을 곳이 없다.
	if not _map_open or session.state()["ship"]["mode"] != Schema.SURFACE:
		return
	_map_open = false
	_apply_screen(session.state(), false, _under_map)


func map_open() -> bool:
	return _map_open


func _on_state_changed(state: Dictionary) -> void:
	if not _in_game:
		return
	_apply_screen(state)
	hud.refresh(state)
	if not _loading and not session.calling():
		_tell_log(state)
		_tell_goal(state)
	_last_log_seq = int(state["log_seq"])
	if capsule_due() and _capsule_told != int(state["capsule"]["written"]):
		_capsule_told = int(state["capsule"]["written"])
		hud.letter_arrived(Say.t("시간 우체통에서 그때의 내가 보낸 편지가 왔어요. 우표첩을 열어 보세요."))
		Sfx.play("letter")


## 목표로 꽂아 둔 곳에 갈 연료가 다 모이면 국장님이 한 번 알려 준다.
func _tell_goal(state: Dictionary) -> void:
	var id := Goal.of(state)
	if id.is_empty() or state["goal"].get("told", false) or duel != null or session.visiting() or state["ship"]["mode"] != Schema.SURFACE:
		return
	if Way.of(session, id)["step"] != "ready":
		return
	session.dispatch.call_deferred({"type": "GOAL_TOLD"})
	news(Say.t("국장님이 알려 줘요: %s 갈 연료가 다 모였어요. 지도를 펴고 떠나 봐요!") % Say.named(Korean.josa(session.catalog.short_name(id), "으로")), "good")


## 지난번에 본 뒤로 기록에 새로 적힌 것 가운데 알릴 것을 알린다.
func _tell_log(state: Dictionary) -> void:
	for entry: Dictionary in state["log"]:
		if int(entry["seq"]) <= _last_log_seq:
			continue
		if entry["kind"] == "LETTER":
			hud.letter_arrived(str(entry["text"]))
			Sfx.play("letter")
		elif TOAST_LOG_KINDS.has(entry["kind"]) and _worth_telling(entry, state):
			if entry["kind"] == "LEVEL":            # 놀이 한 판에 두 단계가 오르면 마지막 것만 알린다
				_forget(_level_told.get(entry["body_id"], ""))
				_level_told[entry["body_id"]] = str(entry["text"])
				Sfx.play("mission")
			news(str(entry["text"]), TOAST_LOG_KINDS[entry["kind"]])
		if entry["kind"] == "BOX":
			_note_boxes(state)


func _apply_screen(state: Dictionary, leaving: bool = false, step: Dictionary = {}) -> void:
	if trip != null:
		return            # 떼어 둔 화면은 돌아온 다음에 맞춘다
	var ship: Dictionary = state["ship"]
	var on_ground: bool = ship["mode"] == Schema.SURFACE
	if not on_ground:
		_map_open = true
	elif not _was_on_ground:
		_map_open = false
	_was_on_ground = on_ground
	if ship["mode"] == Schema.FLIGHT or ship["body_id"] != _here:
		greeted_again.clear()
	if on_ground and ship["body_id"] != _here:
		_map_open = false          # 별문으로 건너왔다. 앞의 마을에서 펴 둔 지도는 접는다
	var moved: bool = ship["body_id"] != _here
	_here = ship["body_id"]
	var kind := "surface:%s" % ship["body_id"] if on_ground and not _map_open else "cosmos"
	if kind == _view_kind and view != null:
		view.call("on_state", state)
		return
	# 눈금자와 마을 우표의 폭이 다르다. 읽던 쪽지는 새 화면의 빈자리에 다시 띄운다.
	if on_ground and not leaving and (view is SurfaceView or view is CosmosView):
		_put_off(_toasts.sweep(true))
	if moved:
		_forget_answers()                  # 별문이나 하얀 구멍으로 건너왔다. 앞의 마을에서 받은 것의 쪽지는 두고 온다
	# 화면이 통째로 바뀌면 앞 화면에 딸린 종이(기지 종이 등)도 함께 접는다.
	# 여럿이 함께면 읽던 편지나 하던 놀이도 접는다: 로켓은 모두를 태우고 떠난다.
	if _sheet != null and (not _sheet_holds or session.shared != null):
		_drop_sheet()
		hush(false)
		hud.set_quiet(0)
	var passing := view is SurfaceView and kind.begins_with("surface")          # 땅에서 땅으로 곧장 옮기는 길은 별문뿐이다
	_free_view()
	_view_kind = kind
	view = SurfaceView.new() if kind.begins_with("surface") else CosmosView.new()
	_world.add_child(view)
	if leaving:
		view.set("leaving", true)
	elif view is SurfaceView:
		view.map_step = step
		view.passing = passing
	hud.set_place(kind)
	view.call("setup", session, _view_ui, self)
	_curtain(passing)
	_load_parcels.call_deferred()
	_play_place(str(ship["body_id"]) if on_ground else "space")


## 친구의 행성에서 놀이를 이겨 받은 연료를 내 배에 싣는다. 가득 차서 남은 것은 다음에 싣는다
func _load_parcels() -> void:
	_take_replies()
	if Records.parcels() <= 0 or session.shared != null or session.just_for_fun or Demo.on or not _in_game:
		return
	var state: Dictionary = session.state()
	var fuel := mini(mini(Records.parcels(), session.home.box_most()), session.balance.fuel_capacity_for(state) - int(state["ship"]["fuel"]))
	if fuel > 0 and session.dispatch({"type": "HOME_PARCEL", "fuel": fuel})["ok"]:
		Records.add_parcel(-fuel)
		news(Say.t("친구의 행성에서 받은 연료 %d, 배에 실었어요.") % fuel, "gift")


## 그곳의 음악과 배경 소리로 바꾼다. 공기가 없는 곳에서는 바깥 소리가 먹먹해진다.
func _play_place(place: String, song: String = "") -> void:
	music.play_world(place if song == "" else song)
	ambience.play_place(place)
	Sfx.set_air(place == "space" or float(Looks.of(place).get("air", 1.0)) > 0.05)


## 음악과 배경 소리를 함께 낮춘다.
func hush(on: bool) -> void:
	music.hush(on)
	ambience.hush(on)


## 화면이 바뀔 때 짧게 어두워졌다 밝아진다. bright 면 별문의 빛처럼 종이 빛으로 덮는다
func _curtain(bright: bool = false) -> void:
	_fade.color = Color(Ui.PAPER if bright else Ui.NIGHT, 1.0)
	_fade.create_tween().tween_property(_fade, "color:a", 0.0, 0.8 if bright else 0.5).set_ease(Tween.EASE_OUT)


## 눈을 한 번 감았다 뜨는 사이에 장면을 바꾼다.
## must: 눈을 감고 있던 중이면 버리지 않고 이어서 한 번 더 감는다(다른 컴퓨터에서 온 일).
func blink(change: Callable, must: bool = false, bright: bool = false) -> void:
	if _blinking:
		if must:
			_next_blink = change
		return
	_blinking = true
	_fade.color = Color(Ui.PAPER if bright else Ui.NIGHT, _fade.color.a)
	var tween := _fade.create_tween()
	tween.tween_property(_fade, "color:a", 1.0, 0.25).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		_blinking = false
		if change.is_valid():
			change.call()
		if _next_blink.is_valid():
			var next := _next_blink
			_next_blink = Callable()
			blink(next)
	)
	tween.tween_property(_fade, "color:a", 0.0, 0.5).set_ease(Tween.EASE_OUT)


func _free_view() -> void:
	_under_map = {}
	if view != null and is_instance_valid(view):
		_world.remove_child(view)
		view.queue_free()
	view = null
	_view_kind = ""
	Ui.clear(_view_ui)
	_view_ui.visible = true               # 앞 화면이 감춰 둔 채로 떠났어도(블랙홀에 떨어질 때) 새 화면의 이름표는 보인다


func _on_command_done(type: String, ok: bool) -> void:
	if not _in_game or _loading:
		return
	if not ok:
		Sfx.play("error")
	elif COMMAND_SOUNDS.has(type):
		Sfx.play(COMMAND_SOUNDS[type])
	if ok and type == "DELIVER":
		_delivered = _answer


## 지금 있는 곳의 일은 바로 알리고, 떠나 있는 기지가 스스로 지은 일은 가끔만 알린다.
func _worth_telling(entry: Dictionary, state: Dictionary) -> bool:
	if entry["kind"] != "AUTO_BUILD" or entry["body_id"] == state["ship"]["body_id"]:
		return true
	if int(entry["tick"]) - _away_told < AWAY_NEWS_TICKS:
		return false
	_away_told = int(entry["tick"])
	return true


func _on_notice(message: String, kind: String) -> void:
	if _in_game and not _loading:
		_answer = message
		if kind == "good" and message == _told:
			_told = ""
			return
		toast(message, kind)


# ───────────────────────── 준비 ─────────────────────────

## 게임패드가 끊겼다. 기울인 채 끊겨도 계속 걷지 않게 놓아 주고, 화면의 단추를 돌려놓고, 둘이 하던 자리를 비운다.
func _on_pad_plugged(device: int, on: bool) -> void:
	if on:
		return
	Touch.pad = false
	for action: String in PAD_ACTIONS.keys() + PAD_AXES.keys():
		Input.action_release(action)
	get_tree().call_group(Seats.PADS, "pad_left", device, Seats.leave(device))


func _register_actions() -> void:
	for action: String in ACTIONS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, 0.35)
		for key: int in ACTIONS[action]:
			var event := InputEventKey.new()
			event.physical_keycode = key as Key
			InputMap.action_add_event(action, event)
		_wire_pad(action, [PAD_ACTIONS[action]] if PAD_ACTIONS.has(action) else [], PAD_AXES.get(action, []))
	for action: String in PAPER_PAD:
		_wire_pad(action, PAPER_PAD[action], PAPER_AXES.get(action, []))


## 어느 게임패드로 눌러도 이 일을 하게 한다. axis: [막대, 방향]
func _wire_pad(action: String, buttons: Array, axis: Array) -> void:
	for button: int in buttons:
		var press := InputEventJoypadButton.new()
		press.button_index = button as JoyButton
		press.device = ANY_PAD
		if not InputMap.action_has_event(action, press):
			InputMap.action_add_event(action, press)
	if not axis.is_empty():
		var push := InputEventJoypadMotion.new()
		push.device = ANY_PAD
		push.axis = axis[0]
		push.axis_value = axis[1]
		if not InputMap.action_has_event(action, push):
			InputMap.action_add_event(action, push)


## 개발·검증용 명령줄 인자.  godot --path . -- --smoke=<폴더> | --perf=<초>:<폴더> | --shots=<폴더>:<이름,…> | --hands=<폴더>
## 화면에 쓰는 말을 바꾼다. 글을 처음부터 다시 읽도록, 하던 곳을 저장하고 게임을 다시 연다.
func change_tongue(wanted: String) -> void:
	if wanted == Say.tongue:
		return
	Settings.set_value("tongue", wanted)
	if _in_game:
		save_now()
	OS.set_restart_on_exit(true, OS.get_cmdline_args() if OS.has_feature("editor") else PackedStringArray())
	get_tree().quit()


func _handle_arguments() -> void:
	for argument: String in Args.list():
		var script: String = Args.run_of(argument)
		if script.is_empty() or not ResourceLoader.exists(script):
			continue
		var driver: Node = load(script).new()
		driver.call("setup", self, argument)
		add_child(driver)
		return
