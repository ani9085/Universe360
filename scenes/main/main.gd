extends Node
## 게임의 최상위 노드. 세션을 만들고 상태에 맞는 화면(첫 화면 / 행성 표면 / 우주 지도)을 띄운다.
## 종이(sheet)는 한 번에 한 장만 펼치고, 종이를 읽는 동안에는 게임 시간이 흐르지 않는다.

const Say := preload("res://src/core/say.gd")
const Session := preload("res://src/core/session.gd")
const Schema := preload("res://src/contracts/schema.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Settings := preload("res://src/ui/settings.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Music := preload("res://src/ui/music.gd")
const Ambience := preload("res://src/ui/ambience.gd")
const Looks := preload("res://scenes/surface/world_looks.gd")
const Hud := preload("res://scenes/ui/hud.gd")
const Toasts := preload("res://scenes/ui/toasts.gd")
const PauseSheet := preload("res://scenes/ui/pause_sheet.gd")
const AlbumSheet := preload("res://scenes/ui/album_sheet.gd")
const LetterSheet := preload("res://scenes/ui/letter_sheet.gd")
const CapsuleSheet := preload("res://scenes/cosmos/capsule_sheet.gd")
const TitleView := preload("res://scenes/title/title_view.gd")
const SurfaceView := preload("res://scenes/surface/surface_view.gd")
const CosmosView := preload("res://scenes/cosmos/cosmos_view.gd")
const PlanetsSheet := preload("res://scenes/ui/planets_sheet.gd")
const PlanetCardSheet := preload("res://scenes/ui/planet_card_sheet.gd")
const TongueSheet := preload("res://scenes/ui/tongue_sheet.gd")
const StampsSheet := preload("res://scenes/ui/stamps_sheet.gd")
const TreasureSheet := preload("res://scenes/ui/treasure_sheet.gd")
const TripsSheet := preload("res://scenes/ui/trips_sheet.gd")
const TripStage := preload("res://scenes/cosmos/trip_stage.gd")
const TripSheet := preload("res://scenes/cosmos/trip_sheet.gd")

const SAVE_PATH := "user://save_v3.json"
const DEV_SAVE_PATH := "user://dev_check/save_v3.json"
const TOAST_LOG_KINDS := {"UPGRADE": "good", "AUTO_BUILD": "good", "LEVEL": "warm", "HELP": "warm"}
const AWAY_NEWS_TICKS := 300          ## 떠나 있는 기지의 소식은 이만큼 띄엄띄엄 알린다.
const SLOW_FPS := 26.0                ## 이보다 느린 화면이
const SLOW_SECONDS := 8.0             ## 이만큼 이어지면 가볍게 그리는 길을 알려 준다.
const COMMAND_SOUNDS := {"TRAVEL": "launch", "LAND": "arrive", "BUILD": "build", "GREET": "friend", "GIFT": "friend",
		"COLLECT": "found", "DELIVER": "stamp", "SLINGSHOT": "good", "SET_AUTOPILOT": "good", "WRITE_CAPSULE": "stamp", "GAZE": "friend", "CHOOSE_WAY": "good", "DIG": "star", "STAMP": "stamp"}
const ACTIONS := {
	"u360_forward": [KEY_W, KEY_UP], "u360_back": [KEY_S, KEY_DOWN],
	"u360_left": [KEY_A, KEY_LEFT], "u360_right": [KEY_D, KEY_RIGHT],
	"u360_turn_left": [KEY_Q], "u360_turn_right": [KEY_E],
	"u360_jump": [KEY_SPACE], "u360_use": [KEY_F],
	"u360_map": [KEY_M], "u360_album": [KEY_B], "u360_base": [KEY_C], "u360_trips": [KEY_K], "u360_planets": [KEY_P],
	"u360_stamps": [KEY_T], "u360_hunt": [KEY_R],
}
const PAD_ACTIONS := {
	"u360_jump": JOY_BUTTON_A, "u360_use": JOY_BUTTON_X, "u360_map": JOY_BUTTON_Y, "u360_album": JOY_BUTTON_BACK,
	"u360_turn_left": JOY_BUTTON_LEFT_SHOULDER, "u360_turn_right": JOY_BUTTON_RIGHT_SHOULDER, "u360_base": JOY_BUTTON_DPAD_UP,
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
var trip: Node3D                   ## 별자리 편지 길을 나는 동안의 무대. 그동안 view 는 잠깐 떼어 둔다.
var _world: Node3D
var _ui: Control
var _view_ui: Control
var _sheet_layer: Control
var _toasts: VBoxContainer
var _fade: ColorRect
var _sheet: Control
var _sheet_holds := false
var _late_toasts: Array = []      ## 놀이하는 동안 온 쪽지
var _view_kind := ""
var _map_open := false
var _was_on_ground := false
var _last_log_seq := 0
var _away_told := -AWAY_NEWS_TICKS   ## 떠나 있는 기지의 소식을 마지막으로 띄운 때(tick)
var _capsule_told := -1           ## 도착을 알린 시간 우체통 편지(보낸 때)
var _loading := false
var _slow_for := 0.0              ## 느린 화면이 이어진 시간(초)
var _slow_told := false
var _blinking := false
var _in_game := false


func _ready() -> void:
	Settings.apply()
	_register_actions()
	# 자동 검증은 플레이어의 저장 파일을 건드리지 않도록 따로 저장한다. 말도 따로 고르지 않으면 우리말로 본다.
	var save_path := SAVE_PATH
	var tongue := Settings.tongue()
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--smoke") or argument.begins_with("--perf") or argument.begins_with("--shots") or argument.begins_with("--games"):
			save_path = DEV_SAVE_PATH
			tongue = "ko"
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--tongue="):
			tongue = argument.trim_prefix("--tongue=")
	Say.use(tongue)
	TranslationServer.set_locale("zh_CN" if Say.tongue == "zh" else Say.tongue)      # 줄을 바꾸는 자리와 한자의 모양이 말마다 다르다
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
	_toasts = Toasts.new()
	_ui.add_child(_toasts)
	_fade = ColorRect.new()
	_fade.color = Color(Ui.NIGHT, 0.0)
	Ui.full(_fade)
	_ui.add_child(_fade)

	show_title()
	_handle_arguments()


func _process(delta: float) -> void:
	_watch_pace(delta)
	if _in_game and not time_held():
		session.advance(delta)
	if not _late_toasts.is_empty() and not _hush() and _toasts.get_child_count() < Toasts.LIMIT:
		var late: Array = _late_toasts.pop_front()
		_toasts.show_message(late[0], late[1])


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if _sheet != null:
			if _sheet.get("closable") != false:
				_sheet.call("close")
		elif _in_game and _map_open and session.state()["ship"]["mode"] == Schema.SURFACE:
			close_map()
		elif _in_game:
			open_pause()
		get_viewport().set_input_as_handled()
		return
	if not _in_game or overlay_open():
		return
	if event.is_action_pressed("u360_map"):
		if _map_open:
			close_map()
		else:
			open_map()
	elif event.is_action_pressed("u360_album"):
		open_album()
	elif event.is_action_pressed("u360_trips"):
		open_trips()
	elif event.is_action_pressed("u360_planets"):
		open_planets()
	elif event.is_action_pressed("u360_stamps"):
		open_stamps()
	elif event.is_action_pressed("u360_hunt") and view.has_method("open_map_sheet"):
		view.call("open_map_sheet")
	elif event.is_action_pressed("u360_base") and view.has_method("toggle_base"):
		view.call("toggle_base")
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
		_toasts.sweep()
	hud.set_quiet(2 if holds else (3 if sheet.get("stops_walk") == false else 1))
	Sfx.play("open", 0.5)


func close_sheet() -> void:
	if _sheet == null:
		return
	var old := _sheet
	_sheet = null
	_sheet_holds = false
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


func sheet() -> Control:
	return _sheet


## 종이를 읽거나 이야기하거나 놀이하는 동안에는 걷지 않는다. 기지 종이처럼 걸으며 쓰는 것은 stops_walk 가 꺼져 있다.
func overlay_open() -> bool:
	return not _in_game or _sheet_holds or (_sheet != null and _sheet.get("stops_walk") != false)


func time_held() -> bool:
	return _sheet_holds or not _in_game


func toast(message: String, kind: String = "info") -> void:
	if message.is_empty():
		return
	if _hush() and kind != "error":
		_late_toasts.append([message, kind])
		return
	_toasts.show_message(message, kind)


## 화면이 오래 뚝뚝 끊기면 가볍게 그리는 길이 있다고 한 번만 알려 준다.
func _watch_pace(delta: float) -> void:
	if _slow_told or not _in_game or Settings.value("light") or not get_window().has_focus():
		_slow_for = 0.0
		return
	_slow_for = _slow_for + delta if Engine.get_frames_per_second() < SLOW_FPS else 0.0
	if _slow_for > SLOW_SECONDS:
		_slow_told = true
		toast(Say.t("화면이 뚝뚝 끊기면 메뉴에서 '느린 컴퓨터에 맞춰 가볍게 그리기'를 켜 보세요."))


## 놀이하는 동안이나 도착한 곳의 이름이 떠 있는 동안에는 쪽지를 미룬다.
func _hush() -> bool:
	return (_sheet != null and _sheet.get("quiet_toasts") == true) or (view != null and is_instance_valid(view) and view.get("announcing") == true)


func open_pause() -> void:
	var made := PauseSheet.new()
	made.setup_menu(self, _in_game)
	open_sheet(made)


func open_album(sheet_id: String = "") -> void:
	var made := AlbumSheet.new()
	made.setup_album(self, sheet_id)
	open_sheet(made)


## 탐험 수첩. place 를 주면 그곳의 쪽을 펼친다.
func open_stamps(place: String = "") -> void:
	var made := StampsSheet.new()
	made.setup_stamps(self, place)
	open_sheet(made)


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


## 행성 도감. id 를 주면 그 행성을 펼친다.
func open_planets(id: String = "") -> void:
	var made := PlanetsSheet.new()
	made.setup_planets(self, id)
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

func show_title() -> void:
	_in_game = false
	_map_open = false
	session.active = false
	_drop_sheet()
	_free_view()
	hud.visible = false
	view = TitleView.new()
	_world.add_child(view)
	view.call("setup", session, _view_ui, self)
	_curtain()
	_play_place("sol.earth")


func start_new(hero_id: String) -> void:
	_last_log_seq = 0
	_away_told = -AWAY_NEWS_TICKS
	_enter_game()
	session.begin(randi_range(1, 999999), hero_id)


func continue_game(from_backup: bool = false) -> void:
	_loading = true
	_enter_game()
	var loaded: Dictionary = session.load_backup() if from_backup else session.load_game()
	_loading = false
	_last_log_seq = int(session.state()["log_seq"])
	_away_told = -AWAY_NEWS_TICKS
	if not loaded["ok"]:
		show_title()
		view.call("offer_backup", str(loaded["message"]), loaded.get("backup_available", false) and not from_backup)
	elif from_backup:
		toast(Say.t("하나 전 저장에서 이어서 시작해요."), "good")


func _enter_game() -> void:
	_capsule_told = -1
	_drop_sheet()
	_free_view()
	_in_game = true
	_map_open = false
	_was_on_ground = false
	hud.visible = true
	hud.set_quiet(0)


func save_now() -> Dictionary:
	if view != null and view.has_method("prepare_save"):
		view.call("prepare_save")
	return session.save_game()


# ───────────────────────── 상태 → 화면 ─────────────────────────

func open_map() -> void:
	if not _in_game or _map_open:
		return
	_map_open = true
	_drop_sheet()
	_apply_screen(session.state())


## 지도에서 고른 곳으로 떠난다. 처음 가는 곳이면 행성 카드를 먼저 읽는다(read: 이미 읽고 떠나기를 눌렀는지).
## 땅에 있으면 이륙하는 모습을 먼저 보여 준다.
func depart(target: String, short: bool = false, read: bool = false) -> void:
	var quote: Dictionary = session.navigation.quote(session.state(), target)
	if not quote["ok"] and not (short and quote["short"]):
		toast(quote["message"], "error")
		Sfx.play("error")
		return
	if not read and target not in session.state()["discovered"] and PlanetCardSheet.Card.has(target):
		open_card(target, true, short)
		return
	_drop_sheet()
	hud.set_quiet(0)
	var go := func() -> void: session.dispatch({"type": "TRAVEL", "body_id": target, "short": short})
	if session.state()["ship"]["mode"] != Schema.SURFACE:
		go.call()
		return
	_map_open = false
	_apply_screen(session.state(), true)
	view.call("depart", go)


func close_map() -> void:
	# 땅에 내려 있지 않으면 지도가 곧 바깥 풍경이라 접을 곳이 없다.
	if not _map_open or session.state()["ship"]["mode"] != Schema.SURFACE:
		return
	_map_open = false
	_apply_screen(session.state())


func map_open() -> bool:
	return _map_open


func _on_state_changed(state: Dictionary) -> void:
	if not _in_game:
		return
	_apply_screen(state)
	hud.refresh(state)
	if not _loading:
		for entry: Dictionary in state["log"]:
			if int(entry["seq"]) <= _last_log_seq:
				continue
			if entry["kind"] == "LETTER":
				hud.letter_arrived(str(entry["text"]))
				Sfx.play("letter")
			elif TOAST_LOG_KINDS.has(entry["kind"]) and _worth_telling(entry, state):
				toast(str(entry["text"]), TOAST_LOG_KINDS[entry["kind"]])
				if entry["kind"] == "LEVEL":
					Sfx.play("mission")
	_last_log_seq = int(state["log_seq"])
	if capsule_due() and _capsule_told != int(state["capsule"]["written"]):
		_capsule_told = int(state["capsule"]["written"])
		hud.letter_arrived(Say.t("시간 우체통에서 그때의 내가 보낸 편지가 왔어요. 우표첩을 열어 보세요."))
		Sfx.play("letter")


func _apply_screen(state: Dictionary, leaving: bool = false) -> void:
	if trip != null:
		return            # 떼어 둔 화면은 돌아온 다음에 맞춘다
	var ship: Dictionary = state["ship"]
	var on_ground: bool = ship["mode"] == Schema.SURFACE
	if not on_ground:
		_map_open = true
	elif not _was_on_ground:
		_map_open = false
	_was_on_ground = on_ground
	var kind := "surface:%s" % ship["body_id"] if on_ground and not _map_open else "cosmos"
	if kind == _view_kind and view != null:
		view.call("on_state", state)
		return
	# 화면이 통째로 바뀌면 앞 화면에 딸린 종이(기지 종이 등)도 함께 접는다.
	if _sheet != null and not _sheet_holds:
		_drop_sheet()
		hud.set_quiet(0)
	_free_view()
	_view_kind = kind
	view = SurfaceView.new() if kind.begins_with("surface") else CosmosView.new()
	_world.add_child(view)
	if leaving:
		view.set("leaving", true)
	hud.set_place(kind)
	view.call("setup", session, _view_ui, self)
	_curtain()
	_play_place(str(ship["body_id"]) if on_ground else "space")


## 그곳의 음악과 배경 소리로 바꾼다. 공기가 없는 곳에서는 바깥 소리가 먹먹해진다.
func _play_place(place: String) -> void:
	music.play_world(place)
	ambience.play_place(place)
	Sfx.set_air(place == "space" or float(Looks.of(place).get("air", 1.0)) > 0.05)


## 음악과 배경 소리를 함께 낮춘다.
func hush(on: bool) -> void:
	music.hush(on)
	ambience.hush(on)


## 화면이 바뀔 때 짧게 어두워졌다 밝아진다.
func _curtain() -> void:
	_fade.color.a = 1.0
	_fade.create_tween().tween_property(_fade, "color:a", 0.0, 0.5).set_ease(Tween.EASE_OUT)


## 눈을 한 번 감았다 뜨는 사이에 장면을 바꾼다.
func blink(change: Callable) -> void:
	if _blinking:
		return
	_blinking = true
	var tween := _fade.create_tween()
	tween.tween_property(_fade, "color:a", 1.0, 0.25).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		_blinking = false
		if change.is_valid():
			change.call()
	)
	tween.tween_property(_fade, "color:a", 0.0, 0.5).set_ease(Tween.EASE_OUT)


func _free_view() -> void:
	if view != null and is_instance_valid(view):
		_world.remove_child(view)
		view.queue_free()
	view = null
	_view_kind = ""
	Ui.clear(_view_ui)


func _on_command_done(type: String, ok: bool) -> void:
	if not _in_game or _loading:
		return
	if not ok:
		Sfx.play("error")
	elif COMMAND_SOUNDS.has(type):
		Sfx.play(COMMAND_SOUNDS[type])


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
		toast(message, kind)


# ───────────────────────── 준비 ─────────────────────────

func _register_actions() -> void:
	for action: String in ACTIONS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, 0.35)
		for key: int in ACTIONS[action]:
			var event := InputEventKey.new()
			event.physical_keycode = key as Key
			InputMap.action_add_event(action, event)
		if PAD_ACTIONS.has(action):
			var press := InputEventJoypadButton.new()
			press.button_index = PAD_ACTIONS[action]
			InputMap.action_add_event(action, press)
		if PAD_AXES.has(action):
			var push := InputEventJoypadMotion.new()
			push.axis = PAD_AXES[action][0]
			push.axis_value = PAD_AXES[action][1]
			InputMap.action_add_event(action, push)


## 개발·검증용 명령줄 인자.  godot --path . -- --smoke=<폴더> | --perf=<초>:<폴더> | --shots=<폴더>:<이름,…>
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
	for argument: String in OS.get_cmdline_user_args():
		var script := ""
		if argument.begins_with("--smoke") or argument.begins_with("--perf"):
			script = "res://src/dev/smoke_driver.gd"
		elif argument.begins_with("--shots"):
			script = "res://src/dev/shots.gd"
		elif argument.begins_with("--games"):
			script = "res://src/dev/games_check.gd"
		if script.is_empty() or not ResourceLoader.exists(script):
			continue
		var driver: Node = load(script).new()
		driver.call("setup", self, argument)
		add_child(driver)
		return
