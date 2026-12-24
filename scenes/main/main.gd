extends Node
## 게임의 최상위 노드. 세션을 만들고, 우주선 상태에 맞는 화면(우주 지도 / 행성 표면)을 띄우며,
## 공통 UI(상단 표시줄, 알림, 문명 현황, 메뉴)를 관리한다.

const Session := preload("res://src/core/session.gd")
const Schema := preload("res://src/contracts/schema.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Settings := preload("res://src/ui/settings.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Hud := preload("res://scenes/ui/hud.gd")
const Toasts := preload("res://scenes/ui/toasts.gd")
const StartMenu := preload("res://scenes/ui/start_menu.gd")
const PauseMenu := preload("res://scenes/ui/pause_menu.gd")
const CivPanel := preload("res://scenes/ui/civ_panel.gd")
const SpaceView := preload("res://scenes/space/space_view.gd")
const SurfaceView := preload("res://scenes/surface/surface_view.gd")

const TOAST_LOG_KINDS: Array = ["ARRIVAL", "UPGRADE", "AUTO_BUILD"]
const COMMAND_SOUNDS := {"TRAVEL": "launch", "LAND": "arrive", "BUILD": "build", "BEFRIEND": "friend", "RESUPPLY": "good", "SET_AUTOPILOT": "good"}
const QUIET_COMMANDS: Array = ["SET_POSE", "SET_TARGET", "SET_SPEED", "SET_PAUSED", "TRANSFER", "TAKEOFF"]
const ACTIONS := {
	"u360_forward": [KEY_W, KEY_UP], "u360_back": [KEY_S, KEY_DOWN],
	"u360_left": [KEY_A, KEY_LEFT], "u360_right": [KEY_D, KEY_RIGHT],
	"u360_up": [KEY_E], "u360_down": [KEY_Q], "u360_brake": [KEY_SPACE],
	"u360_pilot": [KEY_V], "u360_focus": [KEY_F], "u360_stars": [KEY_M], "u360_help": [KEY_H],
	"u360_civ": [KEY_C], "u360_pause": [KEY_P],
	"u360_speed1": [KEY_1], "u360_speed2": [KEY_2], "u360_speed3": [KEY_3],
}

var session: RefCounted
var view: Node3D
var _world: Node3D
var _ui: Control
var _view_ui: Control
var _hud: PanelContainer
var _toasts: VBoxContainer
var _menu: Control
var _pause: Control
var _civ: Control
var _fade: ColorRect
var _mission: PanelContainer
var _mission_title: Label
var _mission_hint: Label
var _mission_key := ""
var _view_kind := ""
var _last_log_seq := 0
var _loading := false
var _paused_by_menu := false
var _in_game := false


func _ready() -> void:
	Settings.apply()
	_register_actions()
	# 자동 검증(--smoke, --perf)은 플레이어의 저장 파일을 건드리지 않도록 따로 저장한다.
	var save_path := "user://save_v2.json"
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--smoke") or argument.begins_with("--perf"):
			save_path = "user://dev_check/save_v2.json"
	session = Session.new(save_path)
	session.state_changed.connect(_on_state_changed)
	session.notice.connect(_on_notice)
	session.command_done.connect(_on_command_done)
	Sfx.install(self)

	_world = Node3D.new()
	_world.name = "World"
	add_child(_world)
	var layer := CanvasLayer.new()
	layer.name = "UI"
	add_child(layer)
	_ui = Control.new()
	_ui.theme = Ui.theme()
	_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_ui)
	_view_ui = Control.new()
	_view_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_view_ui)

	_hud = Hud.new()
	_ui.add_child(_hud)
	_hud.setup(session)
	_hud.visible = false
	_hud.speed_requested.connect(func(speed: int) -> void: _set_speed(speed))
	_hud.pause_requested.connect(func(paused: bool) -> void: session.dispatch({"type": "SET_PAUSED", "paused": paused}))
	_hud.civilization_requested.connect(func() -> void: _civ.toggle())
	_hud.menu_requested.connect(func() -> void: _open_pause())

	_civ = CivPanel.new()
	_ui.add_child(_civ)
	_civ.setup(session)
	_civ.autopilot_requested.connect(func(colony_id: String, enabled: bool) -> void:
		session.dispatch({"type": "SET_AUTOPILOT", "colony_id": colony_id, "enabled": enabled})
	)

	_menu = StartMenu.new()
	_ui.add_child(_menu)
	_menu.new_game_requested.connect(_new_game)
	_menu.continue_requested.connect(_continue_game)
	_menu.backup_requested.connect(_restore_backup)
	_menu.options_requested.connect(func() -> void: _pause.open_options(false))
	_menu.quit_requested.connect(func() -> void: get_tree().quit())

	_pause = PauseMenu.new()
	_ui.add_child(_pause)
	_pause.resume_requested.connect(func() -> void: _close_pause())
	_pause.save_requested.connect(_save_from_menu)
	_pause.load_requested.connect(_load_from_menu)
	_pause.main_menu_requested.connect(_to_main_menu)
	_pause.quit_requested.connect(func() -> void: get_tree().quit())
	_pause.closed.connect(_on_pause_closed)

	_mission = Ui.panel(Ui.box(Color(0.1, 0.08, 0.2, 0.93), 16, 18, Ui.WARM, 8))
	_mission.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_mission.offset_top = 84
	_mission.offset_left = -430
	_mission.offset_right = 430
	_mission.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_mission.mouse_filter = Control.MOUSE_FILTER_STOP
	_mission.tooltip_text = "문명 현황(C)에서 임무 수첩을 볼 수 있어요."
	var mission_column := Ui.vbox(0)
	_mission.add_child(mission_column)
	_mission_title = Ui.label("", 22, Ui.WARM)
	_mission_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mission_hint = Ui.label("", 17, Ui.TEXT)
	_mission_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mission_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mission_hint.custom_minimum_size.x = 820
	mission_column.add_child(_mission_title)
	mission_column.add_child(_mission_hint)
	_mission.visible = false
	_ui.add_child(_mission)
	_ui.move_child(_mission, _civ.get_index())  # 문명 현황·메뉴 창 아래에 깔리게 한다

	_toasts = Toasts.new()
	_ui.add_child(_toasts)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_fade)

	_show_start_menu()
	_handle_arguments()


func _process(delta: float) -> void:
	if _in_game:
		session.advance(delta)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if _pause.visible:
			if _pause.mode() == "options" and _in_game:
				_pause.open("pause")
			elif _in_game:
				_close_pause()
			else:
				_pause.close()
		elif _civ.visible:
			_civ.close()
		elif _in_game:
			_open_pause()
		get_viewport().set_input_as_handled()
		return
	if not _in_game or _pause.visible:
		return
	if event.is_action_pressed("u360_civ"):
		_civ.toggle()
	elif event.is_action_pressed("u360_pause"):
		session.dispatch({"type": "SET_PAUSED", "paused": not session.state()["paused"]})
	elif event.is_action_pressed("u360_speed1"):
		_set_speed(1)
	elif event.is_action_pressed("u360_speed2"):
		_set_speed(10)
	elif event.is_action_pressed("u360_speed3"):
		_set_speed(60)


## 메뉴·문명 현황 같은 덮개 창이 열려 있는지. 열려 있으면 화면은 키 입력을 무시한다.
func overlay_open() -> bool:
	return not _in_game or _pause.visible or _civ.visible


## 미니게임처럼 화면 전체를 덮는 창을 붙일 곳(임무 띠·알림보다 위).
func top_layer() -> Control:
	return _ui


func toast(message: String, kind: String = "info") -> void:
	_toasts.show_message(message, kind)


# ───────────────────────── 게임 시작·종료 ─────────────────────────

func _show_start_menu() -> void:
	_in_game = false
	session.active = false
	_free_view()
	_hud.visible = false
	_mission.visible = false
	_mission_key = ""
	_civ.visible = false
	_pause.visible = false
	_menu.configure(session.save_store.has_save())
	_menu.visible = true


func _new_game() -> void:
	_last_log_seq = 0
	_view_kind = ""
	_enter_game()
	session.new_game(randi_range(1, 999999))
	toast("지구 궤도에서 출발해요! 화면 위의 임무를 하나씩 따라 해 보세요.", "info")


func _continue_game() -> void:
	_loading = true
	_enter_game()
	var loaded: Dictionary = session.load_game()
	_loading = false
	if loaded["ok"]:
		_last_log_seq = int(session.state()["log_seq"])
		return
	_show_start_menu()
	var offer: bool = loaded.get("backup_available", false)
	_menu.set_status(str(loaded["message"]) + (" 백업 파일에서 복구할 수 있습니다." if offer else ""), offer)


func _restore_backup() -> void:
	_loading = true
	_enter_game()
	var loaded: Dictionary = session.load_backup()
	_loading = false
	if loaded["ok"]:
		_last_log_seq = int(session.state()["log_seq"])
		toast("백업에서 복구했습니다.", "good")
		return
	_show_start_menu()
	_menu.set_status(str(loaded["message"]))


func _enter_game() -> void:
	_in_game = true
	_view_kind = ""
	_free_view()
	_menu.visible = false
	_hud.visible = true
	_paused_by_menu = false


func _to_main_menu() -> void:
	_pause.visible = false
	_show_start_menu()


# ───────────────────────── 상태 → 화면 ─────────────────────────

func _on_state_changed(state: Dictionary) -> void:
	if not _in_game:
		return
	_apply_screen(state)
	_hud.refresh(state)
	_civ.mark_dirty()
	_refresh_mission(state)
	if not _loading:
		for entry: Dictionary in state["log"]:
			if int(entry["seq"]) > _last_log_seq and entry["kind"] in TOAST_LOG_KINDS:
				toast(entry["text"], "good" if entry["kind"] != "ARRIVAL" else "info")
				Sfx.play("arrive" if entry["kind"] == "ARRIVAL" else "mission")
	_last_log_seq = int(state["log_seq"])


func _refresh_mission(state: Dictionary) -> void:
	var progress: Dictionary = session.missions.progress(state)
	var current: Dictionary = session.missions.current(state)
	var key := "%s|%d" % [current.get("id", "done"), int(progress["done"])]
	if key == _mission_key:
		return
	if not _mission_key.is_empty() and not _loading and int(progress["done"]) > 0:
		toast("임무 완료! 별 %d개째예요." % int(progress["done"]), "warm")
		Sfx.play("mission")
	_mission_key = key
	_mission.visible = true
	if current.is_empty():
		_mission_title.text = "★ 임무 %d / %d — 모든 임무를 해냈어요!" % [progress["done"], progress["total"]]
		_mission_hint.text = "이제 마음껏 탐험하고 기지를 키워 보세요."
	else:
		_mission_title.text = "★ 임무 %d / %d — %s" % [int(progress["done"]) + 1, progress["total"], current["title"]]
		_mission_hint.text = current["hint"]


func _apply_screen(state: Dictionary) -> void:
	var ship: Dictionary = state["ship"]
	var kind := "space"
	if ship["mode"] == Schema.SURFACE:
		kind = "surface:%s" % ship["body_id"]
	if kind == _view_kind and view != null:
		view.call("on_state", state)
		return
	_free_view()
	_view_kind = kind
	view = SurfaceView.new() if kind.begins_with("surface") else SpaceView.new()
	view.call("setup", session, _view_ui, self)
	_world.add_child(view)
	_fade.color = Color(0, 0, 0, 1)
	var tween := _fade.create_tween()
	tween.tween_property(_fade, "color:a", 0.0, 0.6)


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


func _on_notice(message: String, kind: String) -> void:
	if _in_game:
		toast(message, kind)


func _set_speed(speed: int) -> void:
	session.dispatch({"type": "SET_SPEED", "speed": speed})
	if session.state()["paused"]:
		session.dispatch({"type": "SET_PAUSED", "paused": false})


# ───────────────────────── 메뉴 ─────────────────────────

func _open_pause() -> void:
	if not session.state()["paused"]:
		session.dispatch({"type": "SET_PAUSED", "paused": true})
		_paused_by_menu = true
	_civ.visible = false
	_pause.open("pause")


func _close_pause() -> void:
	_pause.close()


func _on_pause_closed() -> void:
	if _in_game and _paused_by_menu:
		_paused_by_menu = false
		session.dispatch({"type": "SET_PAUSED", "paused": false})


func _save_from_menu() -> void:
	if view != null:
		view.call("prepare_save")
	# 메뉴가 걸어 둔 일시정지는 저장하지 않는다.
	var held := _paused_by_menu
	if held:
		session.dispatch({"type": "SET_PAUSED", "paused": false})
	var saved: Dictionary = session.save_game()
	if held:
		session.dispatch({"type": "SET_PAUSED", "paused": true})
	_pause.set_status(saved["message"], saved["ok"])


func _load_from_menu() -> void:
	_loading = true
	var loaded: Dictionary = session.load_game()
	_loading = false
	if loaded["ok"]:
		_last_log_seq = int(session.state()["log_seq"])
		_paused_by_menu = false
		_pause.visible = false
	else:
		_pause.set_status(str(loaded["message"]), false)


# ───────────────────────── 준비 ─────────────────────────

func _register_actions() -> void:
	for action: String in ACTIONS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for key: int in ACTIONS[action]:
			var event := InputEventKey.new()
			event.physical_keycode = key as Key
			InputMap.action_add_event(action, event)


## 개발·검증용 명령줄 인자.  godot --path . -- --smoke=<폴더> | --perf=<초>
func _handle_arguments() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--smoke") or argument.begins_with("--perf"):
			var driver_script: Variant = load("res://src/dev/smoke_driver.gd")
			if driver_script != null:
				var driver: Node = driver_script.new()
				driver.call("setup", self, argument)
				add_child(driver)
			return
