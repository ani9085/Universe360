extends Node
## 진짜 창에서 처음부터 끝까지 눌러 보는 자동 검사.
##   godot --path . -- --smoke=<폴더>          첫 화면 → 배달 → 지도 → 비행 → 기지 → 블랙홀 → 모든 세계. 화면을 남기고 끝난다.
##   godot --path . -- --smoke=<폴더> --only=far,tour   배달을 시작한 뒤 고른 단계만 해 본다(고치는 동안 쓴다).
##   godot --path . -- --perf=<초>:<폴더>       무거운 화면마다 프레임 시간을 잰다(수직 동기 끔). --light 를 붙이면 가볍게 그리기로, --only=sol.earth 를 붙이면 그 세계만, --only=maps 는 지도와 블랙홀만, --only=mine 은 별 모으기와 내 행성(빈 땅, 물건 40개)만 잰다.
##       --parts 는 삼각형이 많은 것부터, --costs 는 하나씩 껐을 때 줄어드는 시간을 적는다.
## 글쇠와 마우스 사건을 창에 직접 넣어 플레이어가 누르는 길을 그대로 지난다.
## 시간을 건너뛰거나 먼 곳으로 옮길 때만 상태를 손대고, 그런 자리는 '옮김'이라고 적는다.

const Touch := preload("res://src/ui/touch.gd")
const EpicDouble := preload("res://src/dev/epic_double.gd")
const RoomSheet := preload("res://scenes/together/room_sheet.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const WindowSize := preload("res://src/dev/window_size.gd")
const Schema := preload("res://src/contracts/schema.gd")
const Say := preload("res://src/core/say.gd")
const Korean := preload("res://src/core/korean.gd")
const Dances := preload("res://src/content/dances.gd")
const Leftovers := preload("res://src/dev/leftovers.gd")
const PlanetMap := preload("res://scenes/surface/planet_projection.gd")
const Clay := preload("res://scenes/common/clay.gd")
const SeeThrough := preload("res://scenes/surface/see_through.gd")
const MINE := 77                 ## 로봇이 보낸 마우스라는 표시
const Settings := preload("res://src/ui/settings.gd")
const LostMail := preload("res://src/content/lost_mail.gd")
const LightSheet := preload("res://scenes/ui/light_sheet.gd")
const TalkSheet := preload("res://scenes/ui/talk_sheet.gd")
const FirstEnvelope := preload("res://scenes/ui/first_envelope.gd")
const Hearing := preload("res://src/content/hearing.gd")
const Cities := preload("res://src/content/cities.gd")
const LightSlip := preload("res://scenes/ui/light_slip.gd")
const HomeSheet := preload("res://scenes/ui/home_sheet.gd")
const StarBirth := preload("res://scenes/ui/star_birth.gd")
const GardenSheet := preload("res://scenes/ui/garden_sheet.gd")
const KilnSheet := preload("res://scenes/ui/kiln_sheet.gd")
const GuestSheet := preload("res://scenes/ui/guest_sheet.gd")
const SeatSheet := preload("res://scenes/ui/seat_sheet.gd")
const VisitorsSheet := preload("res://scenes/ui/visitors_sheet.gd")
const PlaySheet := preload("res://scenes/ui/play_sheet.gd")
const GateSheet := preload("res://scenes/ui/gate_sheet.gd")
const PlaySlip := preload("res://scenes/ui/play_slip.gd")
const GameSheet := preload("res://scenes/games/game_sheet.gd")
const Stand := preload("res://src/home/stand.gd")
const Records := preload("res://src/ui/records.gd")
const Own := preload("res://src/content/own_world.gd")
const Things := preload("res://src/content/home_things.gd")
const Guests := preload("res://src/content/home_guests.gd")
const WallClock := preload("res://src/core/wall_clock.gd")
const Demo := preload("res://src/core/demo.gd")
const Cards := preload("res://src/home/cards.gd")
const Postcard := preload("res://src/home/postcard.gd")
const PostSheet := preload("res://scenes/ui/post_sheet.gd")
const WatchSheet := preload("res://scenes/ui/watch_sheet.gd")
const NightSheet := preload("res://scenes/ui/night_sheet.gd")
const CardsSheet := preload("res://scenes/together/cards_sheet.gd")
const Seats := preload("res://scenes/games/seats.gd")
const Maker := preload("res://src/content/maker.gd")

const SLOWEST := 8.0 / 60.0      ## 엔진이 한 장에 나아가게 하는 가장 긴 시간(초)

var _main: Node
var _mode := "smoke"
var _output := "user://smoke"
var _seconds := 40.0
var _failures: Array = []
var _passed := 0
var _shots := 0
var _left: Dictionary = {}
var _frames: PackedFloat32Array = []
var _measuring := false
var _tick := 0
var _woke := 0
var _think := 0.0
var _strangers := 0              ## 검사 중에 끼어든 진짜 마우스의 수
var _taps := 0                      ## 손가락으로 누른 횟수
var _lines: PackedStringArray = []
var _slow := 0                   ## 기다리는 동안 한 장이 SLOWEST 보다 오래 걸린 수


func setup(main: Node, argument: String) -> void:
	_main = main
	var value := argument.substr(argument.find("=") + 1) if "=" in argument else ""
	if argument.begins_with("--perf"):
		_mode = "perf"
		var cut := value.find(":")
		_seconds = float(value if cut < 0 else value.left(cut))
		_output = value.substr(cut + 1) if cut >= 0 else "user://perf"
	elif not value.is_empty():
		_output = value


func _ready() -> void:
	# 모니터가 꺼져 있으면 수직 동기가 초당 몇 장까지 느려져서, 검사할 때는 끄고 60장으로 묶는다
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 60
	for argument: String in preload("res://src/dev/args.gd").list():
		if argument.begins_with("--fps="):      # 느린 기기처럼 한 장 한 장을 늦게 그려 본다
			Engine.max_fps = int(argument.trim_prefix("--fps="))
	WindowSize.hold(get_window())
	DirAccess.make_dir_recursive_absolute(_output)
	await _wait(0.8)
	if _mode == "perf":
		await _run_perf()
	else:
		await _run_smoke()
	var verdict := "통과 %d, 실패 %d" % [_passed, _failures.size()]
	_note(verdict)
	for failure: String in _failures:
		_note("실패: " + failure)
	if _strangers > 0:
		_note("검사 중에 끼어든 진짜 마우스: %d번(듣지 않음)" % _strangers)
	if _slow > 0:
		_note("컴퓨터가 바빠 0.13초보다 오래 걸린 장면: %d장" % _slow)
	var report := FileAccess.open(_output.path_join("result.txt"), FileAccess.WRITE)
	if report != null:
		report.store_string("\n".join(_lines) + "\n")
		report.close()
	get_tree().quit(0 if _failures.is_empty() else 1)


## 검사하는 동안 진짜 마우스가 창 위를 지나가면 단추 누름이 취소된다. 로봇이 보낸 것만 듣는다.
func _input(event: InputEvent) -> void:
	if event is InputEventMouse and event.device != MINE and not (Touch.on and event.device == InputEvent.DEVICE_ID_EMULATION):
		_strangers += 1
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if _measuring:
		# 아주 느린 컴퓨터에서는 게임 속 시간(delta)이 0.13초에서 잘리므로 진짜 시계로 잰다
		var now := Time.get_ticks_usec()
		if _tick > 0:
			_frames.append((now - _tick) / 1000.0)
		_tick = now
		_think += (now - _woke) / 1000.0


# ───────────────────────── 도구 ─────────────────────────

func _note(words: String) -> void:
	_lines.append(words)
	print(words)


func _check(good: bool, words: String) -> bool:
	if good:
		_passed += 1
		_note("  확인  " + words)
	else:
		_failures.append(words)
		_note("  실패  " + words)
	return good


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


## 제한 시간은 게임 속 시간으로 잰다. 엔진은 한 장이 0.13초보다 오래 걸리면 게임을 그만큼만 나아가게 하므로,
## 컴퓨터가 바빠 화면이 느려질 때 시계로 재면 걷는 도중에 시간이 끝나 버린다. 느린 장면의 수는 끝에 적는다.
func _until(done: Callable, seconds: float) -> bool:
	var left := seconds
	while left > 0.0:
		if done.call():
			return true
		left -= await _frame()
	return done.call()


## 한 장을 기다리고, 게임이 나아간 시간(초)을 돌려준다
func _frame() -> float:
	var before := Time.get_ticks_usec()
	await get_tree().process_frame
	var took := (Time.get_ticks_usec() - before) * 0.000001
	if took > SLOWEST:
		_slow += 1
	# 초당 장수를 고정하면 실제 걸린 시간과 게임에서 흐른 시간이 다르다.
	# 세 배로 돌리는 놀이의 기다림은 예전처럼 원래 빠르기로 센다.
	var step := get_process_delta_time() / Engine.time_scale if Engine.time_scale > 0.0 else took
	return minf(step, SLOWEST)


func _shot(name_: String) -> void:
	await RenderingServer.frame_post_draw
	_shots += 1
	for words: String in Leftovers.find(_main):
		if not _left.has(words):
			_left[words] = true
			_check(false, "우리말 남음(%s): %s" % [name_, words.replace("\n", " / ")])
	get_viewport().get_texture().get_image().save_png(_output.path_join("%02d_%s.png" % [_shots, name_]))


func _send_key(code: Key, down: bool, letter: int = 0) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.unicode = letter
	event.pressed = down
	Input.parse_input_event(event)


func _key(code: Key) -> void:
	_send_key(code, true)
	await get_tree().process_frame
	await get_tree().process_frame
	_send_key(code, false)
	await get_tree().process_frame


## 누르고 있는 시간도 게임 속 시간으로 잰다. 걸어간 거리를 보는 검사가 바쁜 컴퓨터에서 헛실패하지 않게 한다.
func _hold(code: Key, seconds: float) -> void:
	_send_key(code, true)
	var left := seconds
	while left > 0.0:
		left -= await _frame()
	_send_key(code, false)
	await get_tree().process_frame


func _type(words: String) -> void:
	for index: int in range(words.length()):
		_send_key(KEY_NONE, true, words.unicode_at(index))
		_send_key(KEY_NONE, false, words.unicode_at(index))
		await get_tree().process_frame


func _mouse(at: Vector2, button: MouseButton = MOUSE_BUTTON_NONE, down: bool = false, relative: Vector2 = Vector2.ZERO, held: int = 0) -> void:
	var window := get_viewport().get_final_transform() * at
	if button == MOUSE_BUTTON_NONE:
		var move := InputEventMouseMotion.new()
		move.device = MINE
		move.position = window
		move.global_position = window
		move.relative = relative * get_viewport().get_final_transform().get_scale()
		move.button_mask = held
		Input.parse_input_event(move)
		return
	var event := InputEventMouseButton.new()
	event.device = MINE
	event.button_index = button
	event.pressed = down
	event.position = window
	event.global_position = window
	Input.parse_input_event(event)


func _click(at: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	if Touch.on and button == MOUSE_BUTTON_LEFT:           # TOUCH=phone, TOUCH=pad 로 돌리면 모든 단추를 손가락으로 누른다
		for down: bool in [true, false]:
			var event := InputEventScreenTouch.new()
			event.position = get_viewport().get_final_transform() * at
			event.pressed = down
			Input.parse_input_event(event)
			# 두 번에 한 번은 누르자마자 떼는 아주 짧은 톡이다. 한 번 누른 것이 두 번 눌리지 않는지도 이때 드러난다
			for frame: int in range(4 if not down or _taps % 2 == 0 else 0):
				await get_tree().process_frame
		_taps += 1
		return
	_mouse(at)
	await get_tree().process_frame
	_mouse(at, button, true)
	await get_tree().process_frame
	await get_tree().process_frame
	_mouse(at, button, false)
	await get_tree().process_frame
	await get_tree().process_frame


func _drag(from: Vector2, by: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	_mouse(from)
	await get_tree().process_frame
	_mouse(from, button, true)
	for step: int in range(1, 11):
		_mouse(from + by * step / 10.0, MOUSE_BUTTON_NONE, false, by / 10.0, 1 << (button - 1))
		await get_tree().process_frame
	_mouse(from + by, button, false)
	await get_tree().process_frame


func _wheel(at: Vector2, down: bool, notches: int = 1) -> void:
	for _step: int in range(notches):
		var button := MOUSE_BUTTON_WHEEL_DOWN if down else MOUSE_BUTTON_WHEEL_UP
		_mouse(at, button, true)
		_mouse(at, button, false)
		await get_tree().process_frame


## 화면에 보이는 단추 가운데 그 글이 들어 있는 것
func _find(words: String, under: Node = null) -> BaseButton:
	words = _plain(Say.tight(Say.t(words)))              # 화면의 단추처럼 관사를 합친다: "em a Lua" → "na Lua"
	var near: BaseButton = null                          # 글이 꼭 같은 단추가 먼저다: 프랑스말 "Bien"은 다른 단추의 "Très bien"에도 들어 있다
	for node: Node in (under if under != null else _main).find_children("*", "BaseButton", true, false):
		var button := node as BaseButton
		if button.is_visible_in_tree() and not button.is_queued_for_deletion():
			var all := _plain(_text_of(button))
			if all == words:
				return button
			if near == null and words in all:
				near = button
	return near


## 긴 말은 단추에서 두 줄로 나뉜다. 띄어 쓰지 않는 말(일본어)도 있어 줄바꿈과 빈칸을 모두 빼고 견준다
static func _plain(words: String) -> String:
	return words.replace("\n", "").replace(" ", "").replace(String.chr(0x2060), "")


## 노는 사람이 직접 적는 이름. 다른 말로 돌릴 때 우리말로 적으면 옮기지 않은 글로 잡힌다
static func _own_name() -> String:
	return "수아별" if Say.tongue == "ko" else "Sua Star"


## 단추가 아닌 글이 화면에 보이는가. 두 줄로 나눈 글도 한 문장으로 읽고, 낱말을 붙여 두는 안 보이는 글자는 뺀다.
func _reads(words: String) -> bool:
	for node: Node in _main.find_children("*", "Label", true, false):
		var label := node as Label
		if label.is_visible_in_tree() and _plain(Say.tight(Say.t(words))) in _plain(label.text):
			return true
	return false


func _text_of(button: BaseButton) -> String:
	var all := (str(button.get("text")) if "text" in button else "") + " " + button.tooltip_text
	if Touch.on and "words" in button:                   # 손가락으로 쓰는 화면에는 말풍선이 없고, 도구의 이름은 그려 넣은 글이다
		all += " " + str(button.get("words"))
	for child: Node in button.find_children("*", "Label", true, false):
		all += " " + (child as Label).text
	return all


## "화성으로 떠나기" 처럼 가는 곳의 이름이 든 단추의 글
func _go_to(place: String) -> String:
	return Say.t("%s 떠나기") % Korean.josa(_session().catalog.short_name(place), "으로")


## 휴대폰에서는 긴 종이를 굴려야 보이는 단추가 있다. 굴려서 찾고, 어떤 단추였는지 적어 둔다.
func _roll_to(button: Control) -> void:
	var above := button.get_parent()
	while above is Control and not above is ScrollContainer:
		above = above.get_parent()
	if above is ScrollContainer and not (above as Control).get_global_rect().grow(2.0).encloses(button.get_global_rect()):
		_note("  (굴려서 찾음: %s%s)" % [button.text if button is Button else "", ", 빨간 단추" if button is Button and button.get_theme_stylebox("normal").get("bg_color") == Ui.POSTBOX else ""])
		(above as ScrollContainer).ensure_control_visible(button)
		await get_tree().process_frame
		await get_tree().process_frame


## 그림만 있는 칸을 누른다
func _tap_cell(cell: Control) -> void:
	if Touch.on:
		await _roll_to(cell)
	await _click(cell.get_global_rect().get_center())


## 단추의 한가운데를 마우스로 누른다. 화면 밖이거나 다른 것에 가려 있으면 실패로 친다.
func _press(words: String, under: Node = null) -> bool:
	var button := _find(words, under)
	if button == null and _main.sheet() is TalkSheet and _main.sheet()._page == "talk" and _find("다른 이야기 하기") != null:
		await _press("다른 이야기 하기")          # 처음에는 몇 가지만 보이고 나머지는 접혀 있다
		await _wait(0.4)
		button = _find(words, under)
	if button == null:
		return _check(false, "단추 '%s' 찾기" % words)
	var screen := get_viewport().get_visible_rect()
	if Touch.on:
		await _roll_to(button)
	var area := button.get_global_rect()
	if button.disabled or not screen.grow(1.0).encloses(area):
		return _check(false, "단추 '%s' 누를 수 있음(꺼짐 %s, 자리 %s)" % [words, button.disabled, area])
	var heard := [0]
	var count := func() -> void: heard[0] += 1
	button.pressed.connect(count)
	await _click(area.get_center())
	if Touch.on and is_instance_valid(button) and button.is_visible_in_tree() and button.is_hovered():
		_check(false, "손가락을 뗀 단추 '%s' 가 누르던 모양으로 남지 않는다" % words)
	# 다른 프로그램이 앞으로 나오면 창이 누름을 놓칠 때가 있다. 단추가 그대로 있으면 한 번만 더 눌러 본다.
	if heard[0] == 0 and is_instance_valid(button) and button.is_visible_in_tree():
		_note("  (단추 '%s' 한 번 더 누름. 끼어든 마우스 %d번, 창이 앞에 있음 %s)" % [words, _strangers, get_window().has_focus()])
		await _wait(0.6)
		await _click(button.get_global_rect().get_center())
	if is_instance_valid(button) and button.pressed.is_connected(count):
		button.pressed.disconnect(count)
	return _check(heard[0] == 1, "단추 '%s' 누르기%s" % [words, "" if heard[0] < 2 else "(한 번 눌렀는데 %d번 눌렸다)" % heard[0]])


## 떠나기를 누른다. 처음 가는 곳이면 행성 카드가 먼저 펼쳐지므로, 카드 안의 떠나기를 한 번 더 누른다.
## 첫 편지를 받지 않고 지구를 떠나면 국장님이 봉투를 건넨다(earth 단계를 빼고 --only=chart,fly 로 돌릴 때).
func _leave(target: String, words: String = "", by_key: bool = false) -> void:
	var first: bool = target not in _state()["discovered"]
	var letter: bool = _state()["first_letter"] or _state()["ship"]["body_id"] != Schema.EARTH
	if by_key:
		await _key(KEY_F)
	else:
		await _press(words if not words.is_empty() else _go_to(target))
	if first:
		await _wait(0.8)
		var card: Control = _main.sheet()
		if not _check(card != null and card.has_method("setup_card") and _state()["ship"]["mode"] != Schema.FLIGHT, "떠나기 전에 행성 카드가 펼쳐진다(%s)" % target):
			return
		await _shot("card_" + target.replace(".", "_").replace(":", "_").replace(" ", "_"))
		await _press(_go_to(target), card)
	if letter:
		return
	await _wait(0.8)
	var hand: Control = _main.sheet()
	if not _check(hand != null and hand.has_method("setup_first") and _state()["ship"]["mode"] != Schema.FLIGHT, "첫 편지를 받지 않았으면 국장님이 뛰어와 건넨다"):
		return
	await _shot("first_letter_at_leaving")
	await _key(KEY_ESCAPE)
	await _wait(0.6)
	_check(_main.sheet() == null and not _state()["first_letter"] and _state()["ship"]["mode"] != Schema.FLIGHT, "종이를 덮으면 떠나지 않고 지도로 돌아온다")
	_main.depart(target, false, true)
	await _wait(0.8)
	await _press("가방에 넣고 떠나기", _main.sheet())
	_check(_state()["first_letter"], "첫 편지가 가방에 들었다")


## 이웃 앞에서 F 로 말을 건다. 이곳에서 첫 이웃이면 몸짓으로 마음을 전한 다음 이야기가 시작된다.
func _meet(shot_name: String = "") -> void:
	await _key(KEY_F)
	await _wait(1.2)
	var talk: Control = _main.sheet()
	if talk == null or talk.get("_page") != "first":
		return
	_check(talk.get("_line") != null and talk._line.is_visible_in_tree(), "처음에는 외계 글자만 보인다")
	if not shot_name.is_empty():
		await _shot(shot_name)
	var draws := not shot_name.is_empty()
	await _press("그림 그려 보이기" if draws else "손 흔들기", talk)
	await _wait(1.0)
	_check(talk._page == "understood", "몸짓으로 마음이 통한다")
	_check(talk._index in Schema.bond_of(_state(), talk._where)["greeted"], "몸짓이 통하자마자 인사한 것으로 적힌다")
	if draws:
		_check(is_instance_valid(_main.view._drawing), "땅에 우체통을 그린다")
		await _wait(4.0)
		await _shot(shot_name + "_word")
	await _press("이야기 나누기", talk)
	await _wait(0.8)


func _session() -> RefCounted:
	return _main.session


func _state() -> Dictionary:
	return _main.session.state()


## 로켓에서 내려 걸을 수 있을 때까지 기다린다. 처음 온 별이면 명물과 이웃을 비추는 장면을 넘긴다
func _landed() -> bool:
	for turn: int in range(160):
		var view: Node = _main.view
		if view.get("_landing") == false:
			return true
		if view.get("arrival") != null:
			await _key(KEY_SPACE)
		await _wait(0.05)
	return false


## 옮김: 검사 시간을 줄이려고 상태를 손대는 곳
## 앞 단계 없이 골라 할 때는 지구에 서 있으므로 달로 옮긴다.
func _on_moon() -> void:
	const MOON := "sol.earth.moon"
	if _main.view.get("world") != null and _state()["ship"]["body_id"] == MOON and _state()["ship"]["mode"] == Schema.SURFACE:
		return
	_move(MOON, true)
	await _landed()
	await _wait(0.6)


func _move(place: String, on_ground: bool, change: Callable = Callable()) -> void:
	if _main.sheet() != null:
		_main.close_sheet()
	var state: Dictionary = _state()
	state["ship"]["body_id"] = place
	state["ship"]["mode"] = Schema.ORBIT
	for key: String in ["destination_id", "origin_id"]:
		state["ship"][key] = null
	for key: String in ["travel_ticks_remaining", "travel_ticks_total", "drift_at"]:
		state["ship"][key] = 0
	state["ship"].merge({"way": "", "helper": null, "slow": null}, true)
	if place not in state["discovered"]:
		state["discovered"].append(place)
	if change.is_valid():
		change.call(state)
	state["first_letter"] = state["first_letter"] or Schema.left_with_letter(state)
	if not _session().router.restore(state):
		_check(false, "옮김: %s (%s)" % [place, _session().game.last_error])
	if on_ground:
		_session().dispatch({"type": "LAND", "body_id": place})


## 이웃이나 물건이 서 있지 않고 단추에 가리지도 않은 맨땅의 화면 자리. 마을은 새로 시작할 때마다 다르게 놓인다.
func _bare_ground(view: Node) -> Vector2:
	var covers: Array[Rect2] = []
	for node: Node in _main.hud.find_children("*", "Control", true, false):        # '행성 돌림판 돌리기' 같은 안내 쪽지는 단추가 아니라 누를 수 있는 종이다
		var tag := node as Control
		var whole := tag.get_global_rect()
		if tag.is_visible_in_tree() and tag.mouse_filter == Control.MOUSE_FILTER_STOP and whole.size.x < 900.0:
			covers.append(whole.grow(12.0))
	var spots: Array[Vector2] = [Vector2(1240, 610), Vector2(680, 610), Vector2(1340, 740), Vector2(580, 740), Vector2(960, 560)]
	for y: int in range(540, 801, 65):
		for x: int in range(440, 1481, 130):
			spots.append(Vector2(x, y))
	for spot: Vector2 in spots:
		if covers.any(func(cover: Rect2) -> bool: return cover.has_point(spot)):
			continue
		var hit: Vector3 = view._ground_under(spot)
		if hit == Vector3.INF or view.walker.distance_to(hit.normalized()) < 5.0:
			continue
		if view._pins.key_at(spot).is_empty() and view._body_at(spot).is_empty():
			return spot
	return Vector2.INF


## 카메라가 멈추기를 기다린다. 움직이는 동안 고른 자리는 누를 때 이미 다른 곳이다.
func _steady(camera: Camera3D) -> void:
	var last := [Vector3.INF]
	await _until(func() -> bool:
		var still: bool = camera.global_position.distance_to(last[0]) < 0.01
		last[0] = camera.global_position
		return still
	, 3.0)


## 걸음을 떼고 나서 이웃도 움직인다. 처음 섰던 자리만 스쳐 지나간 채로 F를 누르지 않는다.
## 지금 거리와 실제 안내를 함께 보고, 손으로 조작하듯 가까이 왔을 때 발을 멈춘다.
func _walk_to_neighbour(index: int, near: float, seconds: float = 14.0) -> bool:
	var view: Node = _main.view
	if index < 0 or index >= view.folk.people.size():
		return false
	var walker: Node = view.walker
	walker.walk_to(view.folk.way_of(index))
	return await _until(func() -> bool:
		var here: Vector3 = view.folk.way_of(index)
		if walker.distance_to(here) < near and not walker.is_leaping() and view._use.get("index", -1) == index:
			walker.stop()
			return true
		if walker.goal == Vector3.INF or here.angle_to(walker.goal) * PlanetMap.radius > 2.0:
			walker.walk_to(here)
		return false
	, seconds)


func _walk_to(way: Vector3, near: float, seconds: float = 14.0) -> bool:
	var view: Node = _main.view
	view.walker.walk_to(way)
	return await _until(func() -> bool:
		if view.walker.goal == Vector3.INF and view.walker.distance_to(way) >= near:
			view.walker.walk_to(way)
		return view.walker.distance_to(way) < near
	, seconds)


# ───────────────────────── 처음부터 끝까지 ─────────────────────────

func _run_smoke() -> void:
	var only := PackedStringArray()
	for argument: String in preload("res://src/dev/args.gd").list():
		if argument.begins_with("--only="):
			only = argument.trim_prefix("--only=").split(",")
	if only.size() == 1 and only[0].begins_with("takeover"):
		await _takeover(only[0])
		return
	var steps := {"rocket": _rocket, "earth": _earth, "chart": _chart, "fly": _fly_to_moon, "deliver": _deliver, "gaze": _gaze, "dance": _dance, "hidden": _hidden, "outing": _outing, "yard": _yard, "base": _base,
			"album": _album, "save": _save_and_load, "halfway": _halfway, "drift": _drift, "trip": _trip, "fees": _fees, "exo": _exo, "rack": _rack, "relay": _relay, "road": _road_first, "hole": _fall_in, "desk": _maker_desk, "far": _far, "home": _come_home, "lost": _lost, "light": _light, "birth": _birth, "mine": _mine, "lines": _draw_paths, "dig": _dig_down, "guest": _have_guest, "stand": _hang_plays, "gate": _through_gate, "post": _send_postcard, "watch": _keep_still, "hear": _listen_close, "tonight": _look_up, "inside": _go_inside, "follow": _follow_in, "hall": _post_hall, "early": _hall_first, "inn": _visit_inn, "inns": _visit_every, "sought": _seek, "land": _land, "opening": _opening, "pads": _pads, "tour": _tour}
	for part: String in only:
		if part not in steps and part != "net" and not (part == "tongue" and only.size() == 1):
			_check(false, "모르는 검사 단계 '%s'" % part)
			return
	_session().save_store.delete_all()
	_main.show_title()
	await _wait(1.6)
	await _shot("title")
	# 말을 바꾸면 게임이 꺼졌다 다시 켜져서 이 검사도 끝난다. 그래서 따로 시킬 때만 한다: --only=tongue
	if only == PackedStringArray(["tongue"]):
		await _press("English")
		return
	if Demo.on and only.is_empty():             # 이 저장은 정식 게임이 이어받는다(tools/takeover_check.sh). 끝난 뒤에 상태를 바꾸지 않는다
		await _demo()
		return
	if only.is_empty() or "net" in only:
		await _net()
	await _begin()
	for step: String in steps:
		if only.is_empty() or step in only:
			if step == "gaze" and not only.is_empty() and "deliver" not in only:
				# 따로 시험할 때만 첫 배달 뒤 별을 볼 수 있는 달을 준비한다.
				_move(Schema.MOON, true, func(state: Dictionary) -> void:
					state["mail"] = 1
					state["bonds"][Schema.MOON] = Schema.new_bond().merged({"points": 20}, true))
				await _landed()
				await _wait(0.6)
			await (steps[step] as Callable).call()


## 체험판(--demo): 상태를 손대지 않고, 지구 → 달 → 화성 → 금성 → 달을 단추만 눌러 끝 장면까지 간다.
func _demo() -> void:
	_note("■ 체험판")
	_check(_reads("체험판"), "첫 화면에 체험판이라고 적혀 있다")
	await _press("같이 놀기")
	await _wait(0.8)
	_check(_find("배달 시작하기") != null and _find("행성 깃발 대결") == null and _find("같은 와이파이에서") == null, "같이 놀기에는 '둘이서 한 통'만 있다")
	await _shot("demo_together")
	await _key(KEY_ESCAPE)
	await _wait(0.6)
	await _begin()
	var began := Time.get_ticks_msec()
	await _landed()
	await _wait(0.6)
	_check(await _walk_to_neighbour(0, 11.0), "국장님 앞까지 간다")
	await _wait(0.3)
	await _key(KEY_F)
	await _wait(1.4)
	await _press("첫 편지 받기")
	await _wait(0.8)
	await _press("가방에 넣기")
	await _wait(0.5)
	await _key(KEY_ESCAPE)
	await _wait(0.5)
	await _key(KEY_M)
	await _wait(1.2)
	_main.view.select("sol.mercury", true)
	await _wait(0.8)
	var go := _find(_go_to("sol.mercury"))
	_check(go != null and go.disabled and _reads("이곳은 정식 게임에서 갈 수 있어요. 체험판에서는 지구, 달, 화성, 금성을 다녀요."), "수성으로는 떠날 수 없고 까닭이 적혀 있다")
	_check(not _main.hud._trips_tool.visible, "별자리 책은 보이지 않는다")
	await _shot("demo_map")
	for index: int in range(Demo.LETTERS):
		if not await _demo_letter(index):
			return
	_note("  세 통을 전하고 놀기까지 %d초(놀이는 저절로 한 것)" % ((Time.get_ticks_msec() - began) / 1000))
	_check(_session().missions.current(_state())["id"] == "go:demo", "다음 할 일은 달로 돌아가는 것이다")
	if not await _demo_fly("sol.earth.moon"):
		return
	var view: Node = _main.view
	# 첫 그림을 달에서도 화성에서도 미루고 돌아왔다. 봉투에는 이웃들이 그린 두 장뿐이다
	var told: Dictionary = _session().missions.current(_state())
	_check(told["id"] == "show:demo" and str(_state()["mark"]).is_empty() and "세 장" not in told["hint"], "그림을 미뤘는데 세 장이 모였다고 하지 않는다")
	_check(await _walk_to_neighbour(view.folk.find("절구"), 11.0, 24.0), "절구 앞까지 걸어간다")
	await _wait(0.3)
	await _key(KEY_F)
	await _wait(4.0)
	_check(is_instance_valid(view._drawing), "절구가 처음 만난 날의 그림을 먼저 그린다")
	await _shot("demo_again")
	await _press("봉투 보여 주기")
	await _wait(1.0)
	_check(_find("토끼 두 마리") != null and _find("봉투 돌려받기") == null, "한가운데가 비어 있으면 절구가 먼저 무엇을 그릴지 묻는다")
	await _shot("demo_mark")
	await _press("토끼 두 마리")
	await _wait(2.0)
	_check(_session().save_store.current().get("mark", "") == "rabbits", "고른 그림은 바로 저장된다")
	await _press("봉투 보여 주기")
	await _wait(3.4)
	_check(view._letter.holder() == view.folk.people[view._talking]["node"], "절구가 봉투를 들고 본다")
	_check(_reads("벌써 셋이나 모였네! 육각형 나사는 망치가 그렸고, 서쪽에서 뜨는 해는 뒤죽이 그렸지? 한가운데 그림이 이제 외롭지 않겠다."), "언제 누구와 고른 그림이든 맞는 말을 한다")
	await _shot("demo_show")
	await _press("봉투 돌려받기")
	_check(await _until(func() -> bool: return _main.sheet() != null and _main.sheet().has_method("done"), 4.0), "끝 장면이 펼쳐진다")
	await _until(func() -> bool: return _main.sheet().done(), 40.0)
	await _wait(1.4)
	_check(_reads("체험판은 여기까지예요. 함께 배달해 줘서 고마워요."), "끝까지 저절로 흘러간다")
	_check(is_equal_approx(_main.sheet()._back.shown, 3.0), "봉투에 그림 세 장이 모두 있다")
	_check(_main.sheet()._back.pictures[0]["lines"] == preload("res://src/content/doodles.gd").mark("rabbits"), "한가운데에는 고른 그림(토끼 두 마리)이 있다")
	await _shot("demo_end")
	await _press("마을을 더 둘러보기")
	await _wait(0.8)
	_check(_main.sheet() == null and _reads("체험판의 편지를 모두 전했어요"), "덮으면 달에서 더 놀 수 있다")
	await _shot("demo_after")
	await _key(KEY_ESCAPE)
	await _wait(0.5)
	_check(Touch.on or (_reads("별의 기억") and not _reads("별자리 책")), "쉬어 가는 종이의 글쇠에도 별자리 책은 없다")
	await _shot("demo_pause")
	await _press("처음 화면으로 가기")
	await _wait(1.6)
	await _press("이어서 배달하기")
	_check(await _until(func() -> bool: return _main._in_game and str(_main._view_kind).begins_with("surface"), 6.0), "다시 켜도 이어진다")
	_check(_session().missions.current(_state())["id"] == "show:demo", "다시 켜면 끝 장면을 다시 볼 수 있다")
	_check(int(_state()["mail"]) == Demo.LETTERS, "전한 편지는 세 통으로 남는다")


## 앞서 다른 판(체험판)으로 하던 여행을 이어받는가. 저장을 지우지 않고 켠다(tools/takeover_check.sh).
## 같은 사람의 저장이 사라졌을 때 '처음 온 사람'이 통과하면 안 된다. 어느 판에서 무엇을 기다리는지 먼저 정한다.
func _takeover(part: String) -> void:
	_note("■ 이어받기(%s)" % ("체험판" if Demo.on else "정식 게임"))
	if not _check(part in ["takeover", "takeover_demo", "takeover_full", "takeover_saved", "takeover_empty"] and (part == "takeover" or Demo.on == (part == "takeover_demo")), "기대한 판과 검사 단계가 맞다(%s)" % part):
		return
	_main.show_title()
	await _wait(1.6)
	var store: RefCounted = _session().save_store
	if part == "takeover_empty":
		_check(not store.has_save() and store.shelf().is_empty() and _find("이어서 배달하기") == null and _find("지난 여행 꺼내기") == null, "처음 온 사람에게는 다른 사람의 여행이 보이지 않는다")
		await _shot("takeover_nobody")
		return
	var kept: Dictionary = store.load_state()["state"]
	var saved := part == "takeover_saved"
	var expected := Demo.LETTERS + (1 if saved else 0)
	if not _check(int(kept.get("mail", -1)) == expected and kept.get("mark") == "rabbits" and kept["ship"]["body_id"] == ("sol.mercury" if saved else Schema.MOON), "편지 %d통과 토끼 그림, 마지막 마을이 저장에 있다" % expected):
		return
	await _shot("takeover_title")
	await _press("이어서 배달하기")
	if not _check(await _until(func() -> bool: return _main._in_game and str(_main._view_kind).begins_with("surface"), 8.0), "하던 자리에서 이어진다"):
		return
	_check(_state()["hero"] == kept["hero"] and int(_state()["mail"]) == expected and _state()["bonds"] == kept["bonds"] and _state()["world_seed"] == kept["world_seed"] and _state()["mark"] == kept["mark"], "집배원, 편지, 이웃, 세계와 그림이 그대로이다")
	await _landed()
	await _wait(0.6)
	if saved:
		await _shot("takeover_saved")
		return
	if Demo.on:
		_check(_session().missions.current(_state())["id"] == "show:demo", "체험판을 새로 켜면 달에서 끝 장면을 다시 볼 수 있다")
		return
	var post: Dictionary = _session().worlds.letter(Demo.LETTERS)
	if not _session().navigation.quote(_state(), post["to"])["ok"]:
		await _play_here("takeover_game")
	if not await _demo_fly(post["to"]):
		return
	var view: Node = _main.view
	_check(await _walk_to_neighbour(view.folk.find(post["to_name"]), 11.0, 24.0), "%s 앞까지 걸어간다" % post["to_name"])
	await _wait(0.3)
	await _meet("")
	await _press("편지 건네기")
	await _wait(1.0)
	await _press("답장 받기")
	await _wait(1.0)
	await _press("답장 챙기기")
	await _wait(0.8)
	await _shot("takeover_letter")
	var now: Dictionary = store.load_state()["state"]
	_check(int(_state()["mail"]) == Demo.LETTERS + 1 and int(now.get("mail", -1)) == Demo.LETTERS + 1 and now["ship"]["body_id"] == "sol.mercury", "정식 게임에서 네 번째 편지를 %s에게 전했고 저장됐다" % post["to_name"])
	_check(now.get("mark") == "rabbits", "체험판에서 고른 그림이 그대로이다")


## 다음 편지를 받을 곳으로 날아가 전하고, 이웃과 한 판 논다
func _demo_letter(index: int) -> bool:
	var post: Dictionary = _session().worlds.letter(index)
	_note("■ 체험판: %s에게 가는 편지" % post["to_name"])
	if not await _demo_fly(post["to"]):
		return false
	var view: Node = _main.view
	_check(await _walk_to_neighbour(view.folk.find(post["to_name"]), 11.0, 24.0), "%s 앞까지 걸어간다" % post["to_name"])
	await _wait(0.3)
	await _meet("demo_meet" if index == 0 else "")
	await _press("편지 건네기")
	await _wait(1.0)
	await _press("답장 받기")
	await _wait(1.0)
	if not _check(int(_state()["mail"]) == index + 1, "편지를 전했다(%d통)" % (index + 1)):
		return false
	await _press("답장 챙기기")
	await _wait(0.6)
	# 그림을 고르지 않고 세 번 모두 덮고 지나간다. 그래도 끝 장면에는 고르지 않은 그림이 나오지 않아야 한다
	_check(_find("토끼 두 마리") != null, "봉투에 그릴 그림을 묻는다")
	await _key(KEY_ESCAPE)
	await _wait(0.6)
	_check(_main.sheet() == null and str(_state()["mark"]).is_empty(), "고르지 않고 덮을 수 있다")
	await _key(KEY_F)
	await _wait(1.0)
	if index == 0:
		_check(_find("봉투에 그림 그리기") != null, "절구에게 다시 말을 걸면 그림부터 권한다")
		await _shot("demo_blank")
		await _press("다른 이야기 하기")
		await _wait(0.5)
	await _play_here("demo_game_%d" % index)
	var next: String = _session().bond.delivery(_state())["to"]
	if not _session().navigation.quote(_state(), next)["ok"]:
		# 안내대로 다른 이웃 하나와 인사하면 우체국이 우표값을 낸다
		_check(await _walk_to_neighbour(1 if view.folk.find(post["to_name"]) != 1 else 2, 9.0, 24.0), "새 이웃에게 간다")
		await _wait(0.3)
		await _key(KEY_F)
		await _wait(1.0)
		await _key(KEY_ESCAPE)
		await _wait(0.6)
	return _check(_session().navigation.quote(_state(), next)["ok"], "다음 곳으로 떠날 수 있다(%s, 연료 %d)" % [next, int(_state()["ship"]["fuel"])])


func _demo_fly(target: String) -> bool:
	if _main.view.get("folk") != null and not _main.map_open():
		await _key(KEY_M)
		await _wait(1.2)
	_main.view.select(target, true)
	await _wait(0.8)
	await _leave(target)
	if not _check(await _until(func() -> bool: return _state()["ship"]["mode"] == Schema.FLIGHT, 6.0), "%s: 떠난다" % target):
		return false
	await _wait(1.2)
	await _key(KEY_F)
	_check(await _until(func() -> bool: return _state()["ship"]["mode"] == Schema.ORBIT, 20.0), "%s: 닿는다" % target)
	await _wait(1.4)
	await _press(Say.t("%s에 내리기") % Say.named(_session().catalog.short_name(target)))
	var landed := await _until(func() -> bool: return _main._view_kind == "surface:" + target, 6.0)
	await _landed()
	await _wait(0.8)
	return _check(landed, "%s: 내린다" % target)


## 주소가 지워진 편지: 국장님의 쪽지로 맡아서, 가방 속 이웃들과 견주고, 엉뚱한 곳과 맞는 곳에 차례로 보여 준 다음 우체국의 분류대에 꽂는다.
## 빛은 검사가 돌리는 빠른 시간이 아니라 진짜 시계로 다녀온다
func _really(done: Callable, seconds: float) -> bool:
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < until and not done.call():
		await _frame()
	return done.call()


func _light() -> void:
	_note("■ 빛 편지")
	_move(Schema.EARTH, true, func(state: Dictionary) -> void:
		for place: String in ["sol.earth.moon", "proxima.b"]:
			var bond := Schema.new_bond()
			bond.merge({"greeted": [0], "plays": 1}, true)
			state["bonds"][place] = bond
		state["mail"] = 1
		state["slips"] = []
		state["light"] = {})
	await _landed()
	_check(await _until(func() -> bool: return _find("달에 부쳐 보기") != null, 14.0), "국장님이 빛 편지를 알려 준다")
	await _wait(0.4)
	await _shot("light_slip")
	await _press("달에 부쳐 보기")
	await _wait(1.0)
	var sheet: Control = _main.sheet()
	if not _check(sheet is LightSheet and sheet.page == "write", "달에 부칠 종이가 펼쳐진다"):
		return
	_check(sheet._go.disabled, "우표를 고르기 전에는 부칠 수 없다")
	for number: int in range(3):
		await _tap_cell(sheet._stamps[number].values()[number + 1])
		await _wait(0.3)
	await _shot("light_write")
	var far: String = sheet._slip._rows.get_child(0).get_child(1).text
	await _press("빛 우체통에 넣기")
	_check(sheet.page == "way" and _state()["light"].has("sol.earth.moon"), "빛이 달로 떠난다")
	_check(sheet._slip._rows.get_child(2).get_child(1).text == far, "부친 뒤에도 보관증의 거리가 같다: %s" % far)
	await _shot("light_way")
	_check(await _really(func() -> bool: return sheet.page == "here", 4.0), "진짜 시계로 4초 안에 달에서 답장이 온다")
	await _wait(0.3)
	await _press("답장 읽기")
	await _wait(0.8)
	_check(sheet.page == "reply" and int(_state()["light"]["sol.earth.moon"]["trips"]) == 1, "답장을 읽는다")
	await _shot("light_reply")
	await _press("다른 이웃 보기")
	await _wait(0.6)
	var met := func(place: String) -> bool: return not Schema.bond_of(_state(), place)["greeted"].is_empty()
	_check(sheet.page == "list" and sheet._cards.size() == 13 and sheet._cards.keys().all(func(place: String) -> bool: return sheet._cards[place].disabled != met.call(place)),
			"열세 곳이 보이고, 만난 곳만 고를 수 있다")
	await _shot("light_list")
	await _tap_cell(sheet._cards["proxima.b"])
	await _wait(0.6)
	for number: int in range(3):
		await _tap_cell(sheet._stamps[number].values()[4 - number])
		await _wait(0.3)
	await _press("빛 우체통에 넣기")
	await _wait(0.6)
	LightSheet.folder = ProjectSettings.globalize_path("user://")
	await _press("보관증을 그림으로 간직하기")
	var kept := func() -> Array: return Array(DirAccess.get_files_at("user://")).filter(func(file: String) -> bool: return file.begins_with("DearUniverse-proxima-b-20"))
	_check(await _really(func() -> bool: return not kept.call().is_empty(), 6.0), "보관증이 그림으로 남는다")
	for file: String in kept.call():
		var image := Image.load_from_file("user://" + file)
		_check(image != null and image.get_width() == 1400 and image.get_height() > 900, "보관증 그림이 온전하다")
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + file))
	LightSheet.folder = ""
	await _wait(0.6)
	await _shot("light_kept")
	_main.close_sheet()
	WallClock.shift = 9.0 * 366.0 * 86400.0
	_check(await _really(func() -> bool: return _main._light_told.has("proxima.b"), 6.0), "아홉 해 뒤에 켜면 프록시마의 답장이 왔다고 알린다")
	await _wait(0.6)
	await _shot("light_told")
	await _key(KEY_B)
	await _wait(0.8)
	await _press("빛 편지 답장 읽기")
	await _wait(0.8)
	_check(_main.sheet() is LightSheet and _main.sheet().page == "reply" and _main.sheet().place == "proxima.b", "우표첩에서 답장을 편다")
	await _shot("light_far")
	WallClock.shift = 0.0
	_main.close_sheet()
	await _wait(0.4)


## 내 별과 내 행성: 쪽지를 받고, 별을 빚고, 연료를 써서 가고, 물건을 놓고 옮기고 넣고, 햇빛 연료를 담고, 오르골을 듣고, 다시 빚는다.
func _mine() -> void:
	_note("■ 내 별과 내 행성")
	var sheet := await _slip_of_mine()
	if not _check(sheet is StarBirth, "먼지 구름이 펼쳐진다"):
		return
	await _press("모으지 않고 고르기", sheet)
	await _wait(0.6)
	sheet = _main.sheet()
	if not _check(sheet is HomeSheet and sheet.page == "star", "건너뛰면 별을 고르는 종이다"):
		return
	for step: Array in [["star", "orange", "reach"], ["reach", 2, "tilt"], ["tilt", 2, "moons"], ["moons", 2, "name"]]:
		await _pick_home(sheet, step[1])
		await _wait(0.9)
		await _shot("mine_" + str(step[0]))
		await _press("다음", sheet)
		_check(sheet.page == step[2], "다음은 %s" % step[2])
	await _press("직접 적기", sheet)
	await _wait(0.3)
	if not Touch.on:
		await _type(_own_name())
	await _wait(0.3)
	await _shot("mine_name")
	if Touch.on:
		sheet._words.text = _own_name()          # 휴대 기기의 자판은 창에서 띄울 수 없다
	await _press("이 이름으로 정하기", sheet)
	await _wait(1.6)
	var home: Dictionary = _state()["home"]
	_check(not home.is_empty() and home["star"] == "orange" and home["reach"] == 2 and home["tilt"] == 2 and home["moons"] == 2 and home["name"] == _own_name(), "고른 대로 별과 행성이 정해진다: %s" % [home])
	_check(_main.sheet() == null and _main.view.get("pick") == Own.PLANET, "지도에서 내 별이 골라져 있다")
	await _shot("mine_map")
	var fuel: int = int(_state()["ship"]["fuel"])
	await _press(_go_to(Own.PLANET))
	_check(await _until(func() -> bool: return _state()["ship"]["mode"] == Schema.FLIGHT, 5.0), "내 별로 떠난다")
	_check(int(_state()["ship"]["fuel"]) == fuel - 30, "연료 30을 쓴다")
	await _wait(1.6)
	await _shot("mine_fly")
	await _key(KEY_F)
	_check(await _until(func() -> bool: return _state()["ship"]["mode"] == Schema.ORBIT, 14.0), "내 별에 닿는다")
	await _wait(1.4)
	await _shot("mine_orbit")
	await _key(KEY_F)
	_check(await _until(func() -> bool: return _main.view.get("garden") != null, 8.0), "내 행성에 내린다")
	await _wait(1.0)
	await _shot("mine_arrive")
	await _landed()
	await _wait(0.6)
	var view: Node3D = _main.view
	var garden: Node3D = view.garden
	_check(_main.sheet() == null and _reads(_own_name()), "이름이 보인다")

	# 놓기: 걷는 이의 앞에 하나, 땅을 짚어 하나
	view.walker.put(Vector2(46, 20), Vector2(0.6, 0.8))
	await _wait(0.4)
	await _tap_cell(_main.hud._base_tool) if Touch.on else await _key(KEY_C)
	await _wait(0.8)
	var shelf: Control = _main.sheet()
	if not _check(shelf is GardenSheet, "꾸미기 종이가 펼쳐진다"):
		return
	await _shot("mine_shelf")
	await _tap_cell(_thing_card(shelf, "bell"))
	await _wait(0.5)
	_check(garden.kind == "bell", "종을 든다")
	await _near_free(garden, view)
	await _shot("mine_hold")
	await _press("놓기", shelf) if Touch.on else await _key(KEY_F)
	await _wait(0.6)
	_check(_state()["home"]["things"].size() == 1 and garden.things.size() == 1, "종을 놓는다")
	var turn: int = garden.turn
	await _press("방향 돌리기", shelf) if Touch.on else await _key(KEY_G)
	_check(garden.turn == turn + 2, "놓을 물건을 돌린다")
	var spot := await _ground_for(view, garden)
	if _check(spot != Vector2.INF, "놓을 맨땅이 보인다"):
		await _click(spot)
		await _wait(0.4)
		if Touch.on:
			_check(garden.things.size() == 1, "손가락으로 처음 누르면 자리만 보인다")
			await _click(spot)
			await _wait(0.4)
		_check(garden.things.size() == 2, "땅을 짚어 하나 더 놓는다")
	await _shot("mine_two")
	await _press("그만두기", shelf)
	await _wait(0.3)
	_check(garden.kind.is_empty(), "빈손이 된다")
	await _key(KEY_ESCAPE)
	await _wait(0.5)
	_check(_main.sheet() == null, "종이를 접는다")

	# 옮기기와 넣기
	var one: Dictionary = garden.things[garden.things.keys()[0]]
	var id: int = one["id"]
	view.walker.put(one["flat"] + one["flat"].normalized() * 5.0, -one["flat"].normalized())
	await _wait(0.5)
	await _key(KEY_F)
	await _wait(0.6)
	_check(_main.sheet() is GardenSheet and garden.moving == id, "놓은 종 앞에서 F 로 옮긴다")
	await _press("가방에 넣기")
	await _wait(0.5)
	_check(not garden.things.has(id) and _state()["home"]["things"].size() == garden.things.size(), "종을 가방에 넣는다")
	await _key(KEY_ESCAPE)
	await _wait(0.4)

	# 햇빛 연료
	view.walker.put(view.world.mat * 0.84, view.world.mat.normalized())
	await _wait(0.4)
	await _key(KEY_F)
	await _wait(0.5)
	var before: int = int(_state()["ship"]["fuel"])
	_session().dispatch({"type": "SET_SPEED", "speed": 10})
	_check(await _until(func() -> bool: return _session().home.gathered(_state()) >= 2, 14.0), "햇빛이 연료로 모인다")
	_session().dispatch({"type": "SET_SPEED", "speed": 1})
	await _wait(0.3)
	await _shot("mine_sun")
	await _key(KEY_F)
	await _wait(0.4)
	_check(int(_state()["ship"]["fuel"]) >= before + 2 and _session().home.gathered(_state()) == 0, "햇빛 연료를 우주선에 담는다")

	# 행성 오르골
	view.walker.put(view.world.wheel * 0.84, view.world.wheel.normalized())
	await _wait(0.4)
	await _key(KEY_F)
	_check(await _until(func() -> bool: return view.riding != null, 3.0), "행성 오르골을 튼다")
	await _wait(4.0)
	await _shot("mine_ride")
	await _press("그만 듣기")
	await _wait(0.8)
	_check(view.riding == null and view.walker.visible and _main.sheet() == null, "땅으로 돌아온다")

	# 이웃이 없는 곳에서도 춤과 탐험 수첩이 된다
	if not Touch.on:
		await _key(KEY_G)
		await _wait(0.8)
		await _shot("mine_dance")
		await _key(KEY_ESCAPE)
		await _wait(0.5)
		await _key(KEY_T)
		await _wait(0.9)
		_check(_main.sheet() != null, "내 행성에서도 탐험 수첩을 편다")
		await _key(KEY_ESCAPE)
		await _wait(0.5)

	# 다시 빚기: 서 있는 땅이 사막으로 바뀌고 놓은 물건은 남는다
	var kept: int = garden.things.size()
	var old := view.get_instance_id()
	_check(view.world.landmark != Vector2.INF, "행성 우체국이 서 있다")
	view.walker.put(view.world.landmark * 0.9, view.world.landmark.normalized())
	await _wait(0.4)
	await _key(KEY_F)
	await _wait(0.9)
	sheet = _main.sheet()
	if not _check(sheet is HomeSheet, "내 행성에서 별과 행성을 다시 빚는다"):
		return
	await _press("다음", sheet)
	await _pick_home(sheet, 1)
	await _wait(0.4)
	while sheet.page != "name":
		await _press("다음", sheet)
	await _press("이 이름으로 정하기", sheet)
	_check(await _until(func() -> bool: return is_instance_valid(_main.view) and _main.view.get_instance_id() != old, 8.0), "땅을 새로 짓는다")
	await _landed()
	await _wait(1.2)
	_check(Own.climate(_state()["home"]) == "desert" and _state()["ship"]["mode"] == Schema.SURFACE, "뜨거운 모래의 행성이 된다")
	_check(_main.view.garden != null and _main.view.garden.things.size() == kept, "놓은 물건은 그대로 있다")
	await _shot("mine_again")


func _change_home(change: Callable) -> void:
	var state: Dictionary = _session().router.snapshot()
	change.call(state["home"])
	_check(_session().router.restore(state), "시험할 내 행성으로 바꾼다")


## 꾸미기의 '길 그리기'와 '땅 파기'는 물건을 몇 개 놓은 다음에 나온다. 시험할 들에서 먼 곳에 넷을 놓아 둔다
func _with_things(home: Dictionary) -> Dictionary:
	home["things"] = range(4).map(func(index: int) -> Dictionary: return {"id": index + 1, "kind": "flowers", "at": [-900 - index * 60, -300], "turn": 0})
	home["next"] = 5
	return home


## 길 그리기: 마우스나 손가락으로 땅에 긋고, 다리와 문이 저절로 서는지, 지우고 걸으며 긋고 울타리를 뛰어넘는지 본다.
func _draw_paths() -> void:
	_note("■ 길 그리기")
	_move(Schema.EARTH, true, func(state: Dictionary) -> void:
		state["slips"] = ["neighbour", "lost", "light"]
		state["world_seed"] = 11                 # 강과 언덕의 자리를 늘 같게 한다
		state["colonies"].erase(Own.PLANET)
		state["home"] = _with_things({"star": "yellow", "reach": 2, "tilt": 1, "moons": 1, "words": 312, "name": "", "since": 0, "fuel_at": 0, "next": 1}.merged(Schema.home_blank())))
	_move(Own.PLANET, true)
	await _landed()
	await _wait(0.6)
	var view: Node3D = _main.view
	var garden: Node3D = view.garden
	var way := _dry_field(view.world)
	if not _check(way >= 0.0, "그을 마른 들이 있다"):
		return
	var spot := func(ahead: float, side: float) -> Vector2: return Vector2.from_angle(way) * ahead + Vector2.from_angle(way + PI * 0.5) * side
	view.walker.put(spot.call(40.0, 0.0), Vector2.from_angle(way))
	view.walker.step_aside()
	await _wait(0.4)
	await _tap_cell(_main.hud._base_tool) if Touch.on else await _key(KEY_C)
	await _wait(0.8)
	var shelf: Control = _main.sheet()
	if not _check(shelf is GardenSheet, "꾸미기 종이가 펼쳐진다"):
		return
	await _press("길 그리기", shelf)
	await _wait(1.2)
	_check(garden.pen == "stones", "쪽을 펴면 바로 징검돌을 그을 수 있다")
	var stood: Vector3 = view.walker.normal
	for plan: Array in [["fence", [spot.call(68, -15), spot.call(66, -4), spot.call(68, 6), spot.call(66, 16)]], ["brook", [spot.call(55, -18), spot.call(52, -5), spot.call(55, 7), spot.call(53, 19)]],
			["stones", [spot.call(44, 3), spot.call(56, 2), spot.call(68, 4), spot.call(76, 2)]]]:
		await _tap_cell(_pen_card(shelf, plan[0]))
		await _wait(0.3)
		_check(garden.pen == plan[0], "붓을 고른다: %s" % plan[0])
		await _ink(view, plan[1])
		await _wait(0.5)
		var lines: Array = _state()["home"]["lines"]
		_check(not lines.is_empty() and lines[-1]["kind"] == plan[0] and garden.Lines.length(lines[-1]["pts"]) > 20.0, "문지른 자리에 선이 남는다: %s (%.0f m)" % [plan[0], garden.Lines.length(lines[-1]["pts"]) if not lines.is_empty() else 0.0])
	await _shot("lines_drawn")
	_check(garden.laid.decks.size() == 1 and garden.laid.gates == 1, "길이 시내를 건너는 자리에 다리가, 울타리를 지나는 자리에 문이 선다(%d, %d)" % [garden.laid.decks.size(), garden.laid.gates])
	_check(view.walker.distance_to(stood) < 0.5, "긋는 동안 걸어가지 않는다")

	# 둘러보기: 오른쪽 단추나 두 손가락. 선은 늘지 않는다
	var count: int = _state()["home"]["lines"].size()
	var faced: Vector3 = view.walker.camera.global_basis.z
	var middle := Vector2(get_viewport().get_visible_rect().size) * Vector2(0.55, 0.34)
	if Touch.on:
		await _two_fingers(middle, Vector2(260, 0))
	else:
		await _drag(middle, Vector2(260, 0), MOUSE_BUTTON_RIGHT)
	await _wait(0.6)
	_check(view.walker.camera.global_basis.z.angle_to(faced) > 0.08 and _state()["home"]["lines"].size() == count, "둘러볼 때는 그어지지 않는다")

	# 걸으며 긋기
	await _tap_cell(_pen_card(shelf, "lights"))
	await _wait(0.3)
	view.walker.put(spot.call(30, -22), Vector2.from_angle(way + PI * 0.5))
	await _wait(0.3)
	await _press("걸으며 긋기", shelf) if Touch.on else await _key(KEY_F)
	await _hold(KEY_W, 2.2)
	_check(garden.pacing and garden.stroke.size() >= 3, "걸은 자리를 따라 그어진다(%d)" % garden.stroke.size())
	await _press("그만 긋기", shelf)
	await _wait(0.4)
	_check(_state()["home"]["lines"].size() == count + 1 and _state()["home"]["lines"][-1]["kind"] == "lights", "멈추면 등불 줄이 남는다")
	await _shot("lines_walked")

	# 지우개: 울타리를 눌러 지운다. 문도 함께 사라진다
	view.walker.put(spot.call(46, -8), Vector2.from_angle(way))
	await _wait(0.5)
	await _tap_cell(_pen_card(shelf, "rub"))
	await _wait(0.3)
	await _steady(view.walker.camera)
	await _click(_on_screen(view, spot.call(66.0, -4.0)))
	await _wait(0.4)
	var kinds: Array = _state()["home"]["lines"].map(func(line: Dictionary) -> String: return line["kind"])
	_check(kinds == ["brook", "stones", "lights"] and garden.laid.gates == 0, "울타리를 눌러 지운다: %s" % [kinds])
	_check(_same_afresh(garden), "고쳐 가며 놓은 것이 처음부터 놓은 것과 같다")
	await _shot("lines_rubbed")
	await _key(KEY_ESCAPE)
	await _wait(0.5)
	_check(_main.sheet() == null and garden.pen.is_empty(), "종이를 접으면 붓도 내려놓는다")

	# 다리 위로 건너고, 울타리는 뛰어넘는다
	var deck: Dictionary = garden.laid.decks[0] if not garden.laid.decks.is_empty() else {}
	if _check(not deck.is_empty(), "다리가 남아 있다"):
		view.walker.put(PlanetMap.from_sphere(deck["way"]), Vector2.from_angle(way))
		await _wait(0.5)
		_check(view.world.stream_at(view.walker.flat()).is_empty() and view.walker.hero.global_position.length() > 160.0 + garden.laid._ground(deck["way"]) + 1.0, "다리 위에 선다")
	_session().dispatch({"type": "HOME_DRAW", "kind": "fence", "points": [spot.call(34, -24), spot.call(34, -16), spot.call(34, -8), spot.call(34, 0)].map(func(flat: Vector2) -> Array: return garden.Home.pack(flat))})
	view.walker.put(spot.call(26, -12), Vector2.from_angle(way))
	await _wait(0.5)
	await _hold(KEY_W, 1.6)
	_check(view.walker.flat().dot(Vector2.from_angle(way)) > 36.0, "울타리를 뛰어넘는다(%.1f)" % view.walker.flat().dot(Vector2.from_angle(way)))

	# 떠났다 돌아와도 그대로다
	var before := str(_state()["home"]["lines"])
	_move(Schema.EARTH, false)
	await _wait(0.6)
	_move(Own.PLANET, true)
	await _landed()
	await _wait(0.6)
	_check(str(_state()["home"]["lines"]) == before and _main.view.garden.laid.decks.size() == 1, "돌아와도 그은 것이 그대로 있다")


## 집 안: 내 행성의 빨간 집에 들어가 걷고 앉고, 가구를 만들어 놓고 끌어 옮기고, 벽지를 바르고, 조각을 쌓고, 나왔다 다시 들어간다.
## 두 칸 옮겨도 겹치지 않는 쪽
func _free_way(rules: GDScript, room: Dictionary, designs: Array, item: Dictionary) -> Vector2i:
	for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var moved: Dictionary = item.duplicate(true)
		moved["at"] = [int(item["at"][0]) + way.x * 2, int(item["at"][1]) + way.y * 2]
		if rules.why_not(room, designs, moved).is_empty():
			return way
	return Vector2i.LEFT


func _go_inside() -> void:
	_note("■ 집 안 꾸미기")
	_move(Schema.EARTH, true, func(state: Dictionary) -> void:
		state["slips"] = ["neighbour", "lost", "light"]
		state["world_seed"] = 11
		state["colonies"].erase(Own.PLANET)
		for place: String in ["sol.earth.moon", "sol.mars", "sol.venus", "sol.mercury"]:
			state["bonds"][place] = Schema.new_bond().merged({"points": 60, "greeted": [0, 1]}, true)
		state["papers"] = ["sol.mars"]
		state["home"] = {"star": "yellow", "reach": 2, "tilt": 1, "moons": 1, "words": 312, "name": "", "since": 0, "fuel_at": 0, "next": 1}.merged(Schema.home_blank())
		state["home"]["stock"] = {"iron": 1})
	_move(Own.PLANET, true)
	await _landed()
	await _wait(0.6)
	var view: Node3D = _main.view
	var garden: Node3D = view.garden
	var spot := Vector2.INF
	for step: int in range(160):
		var at := Vector2.from_angle(step * 0.7) * (34.0 + step * 0.3)
		if spot == Vector2.INF and garden.why_not("house", at).is_empty():
			spot = at
	if not _check(spot != Vector2.INF and _session().dispatch({"type": "HOME_PUT", "kind": "house", "at": garden.Home.pack(spot), "turn": 0})["ok"], "빨간 집을 놓는다"):
		return
	await _wait(0.4)
	var id: int = _state()["home"]["things"][0]["id"]
	if not await _go_in_house(id):
		return
	var inside: Control = view.doors.inside
	_check(inside.scene.nodes.size() == view.doors.room()["items"].size() and inside.scene.nodes.size() >= 5, "처음부터 가구 몇 개가 있다: %d" % inside.scene.nodes.size())
	_check(not _main.hud._task.visible and _main.hud._base_tool.is_visible_in_tree() and not _main.hud._map_tool.visible, "방에서는 꾸미기 단추 하나만 남는다")
	await _shot("inside")
	var from: Vector2 = inside.flat
	await _click(inside.spot_on_screen(Vector3(3.0, 0, 1.6)))
	_check(await _until(func() -> bool: return inside.flat.distance_to(Vector2(3.0, 1.6)) < 0.5, 5.0), "바닥을 누르면 그리로 걸어간다: %s → %s" % [from, inside.flat])
	var chair := 0
	for item: Dictionary in inside.scene.room["items"]:
		if inside.Inside.design_of(inside.scene.designs, item["design"])["kind"] == "chair":
			chair = item["id"]
	await _click(inside.spot_on_screen(inside.scene.nodes[chair].position + Vector3(0, 0.8, 0)))
	_check(await _until(func() -> bool: return inside.seat == chair, 6.0), "의자를 누르면 가서 앉는다")
	await _wait(0.5)
	await _press_use()
	_check(await _until(func() -> bool: return inside.seat == 0, 1.0) and inside._roomy(inside.flat, 0.1), "일어나면 의자 곁에 선다")
	# 가구 놓고 끌기
	await _tap_cell(_main.hud._base_tool) if Touch.on else await _key(KEY_C)
	await _wait(0.8)
	var shelf: Control = _main.sheet()
	if not _check(shelf != null and shelf.has_method("setup_decor"), "꾸미기 종이가 펼쳐진다"):
		return
	await _shot("inside_shelf")
	var many: int = view.doors.room()["items"].size()
	await _press("탁자", shelf)
	await _wait(0.6)
	_check(view.doors.room()["items"].size() == many + 1 and shelf.id == view.doors.room()["items"][-1]["id"], "카드를 누르면 빈자리에 놓인다")
	var placed: int = shelf.id
	var before: Array = shelf._item()["at"].duplicate()
	var here: Vector2 = inside.spot_on_screen(inside.scene.nodes[placed].position + Vector3(0, 0.7, 0))
	var goal: Vector2 = inside.spot_on_screen(Vector3(4.5, 0, -2.0)) - inside.spot_on_screen(inside.scene.nodes[placed].position)
	await _drag(here, goal)
	await _wait(0.4)
	_check(shelf._item()["at"] != before and inside.scene.nodes[placed].position.distance_to(Vector3(4.5, 0, -2.0)) < 1.6, "끌면 옮겨진다: %s → %s" % [before, shelf._item()["at"]])
	before = shelf._item()["at"].duplicate()
	here = inside.spot_on_screen(inside.scene.nodes[placed].position + Vector3(0, 0.7, 0))
	await _drag(here, inside.spot_on_screen(Vector3(0, 0, inside.scene.shell["z"] - 0.5)) - inside.spot_on_screen(inside.scene.nodes[placed].position))
	await _wait(0.4)
	_check(inside.Inside.why_not(view.doors.room(), _state()["home"]["designs"], shelf._item()).is_empty(), "드나드는 자리에는 놓이지 않는다: %s" % [shelf._item()["at"]])
	await _press("방향 돌리기", shelf)
	await _wait(0.2)
	_check(shelf._item()["turn"] == 1, "돌린다")
	await _shot("inside_hold")
	await _press("치우기", shelf)
	await _wait(0.3)
	_check(view.doors.room()["items"].size() == many and shelf.id == 0, "치우면 사라지고 도안은 남는다")
	# 벽지
	await _press("벽", shelf)
	await _wait(0.4)
	var tile := _with_meta(shelf, "paint", 12)
	await _tap_cell(tile)
	await _wait(0.3)
	tile = _with_meta(shelf, "paper", 4)
	await _tap_cell(tile)
	await _wait(0.3)
	_check(view.doors.room()["wall"] == [12, 4], "벽지를 바른다: %s" % [view.doors.room()["wall"]])
	await _press("가구 놓기", shelf)
	await _wait(0.3)
	# 가구 만들기
	await _press("새로 만들기", shelf)
	await _wait(0.8)
	var bench: Control = _main.sheet()
	if not _check(bench != null and bench.has_method("setup_bench"), "공작대가 펼쳐진다"):
		return
	await _shot("bench_kinds")
	_check(not _reads("내 마음대로"), "가구를 만들어 보기 전에는 조각 쌓기가 나오지 않는다")
	await _tap_cell(_with_meta(bench, "make", "chair"))
	await _wait(0.6)
	await _tap_cell(_with_meta(bench, "option", 5))
	await _wait(0.2)
	await _press("앉는 자리", bench)
	await _press("색", bench)
	await _wait(0.3)
	await _tap_cell(_with_meta(bench, "paint", 28))                  # 쇠를 바른다
	await _wait(0.3)
	await _press("다리", bench)
	await _press("무늬", bench)
	await _wait(0.3)
	await _tap_cell(_with_meta(bench, "paper", 1))
	await _wait(0.4)
	_check(bench.design["parts"][0] == 5 and bench.design["skins"][1] == [28, 0] and bench.design["skins"][2][1] == 1, "부분마다 고른 것이 담긴다: %s" % [bench.design])
	await _shot("bench_chair")
	await _press("만들기", bench)
	await _wait(0.8)
	_check(_main.sheet().has_method("setup_decor") and view.doors.room()["items"].size() == many + 1 and int(_state()["home"]["stock"].get("iron", 0)) == 0, "만들면 방에 놓이고 재료가 든다")
	shelf = _main.sheet()
	await _press("고쳐 만들기", shelf)
	await _wait(0.8)
	bench = _main.sheet()
	await _tap_cell(_with_meta(bench, "option", 2))
	await _wait(0.2)
	await _press("이대로 바꾸기", bench)
	await _wait(0.8)
	shelf = _main.sheet()
	_check(shelf.has_method("setup_decor") and inside.Inside.design_of(_state()["home"]["designs"], shelf._item()["design"])["parts"][0] == 2, "놓인 자리에서 고쳐 만든다")
	# 조각 쌓기
	shelf.show_shelf()
	await _wait(0.3)
	await _press("새로 만들기", shelf)
	await _wait(0.8)
	bench = _main.sheet()
	await _press("조각 쌓기", bench)
	await _wait(0.6)
	_check(bench._make.disabled, "조각이 없으면 만들 수 없다")
	for shape: int in [0, 5, 3]:
		await _tap_cell(_with_meta(bench, "bit", shape))
		await _wait(0.2)
	_check(bench.design["bits"].map(func(one: Array) -> int: return one[2]) == [0, 4, 7], "조각은 저절로 올라앉는다: %s" % [bench.design["bits"]])
	var stage: Control = bench.stage
	await _wait(0.8)
	var ball: Vector2 = stage.get_global_rect().position + stage._camera.unproject_position(Vector3(0, 9 * 0.25, 0)) / stage._times() * stage.get_global_transform().get_scale()
	await _drag(ball, Vector2(150, 30) * stage.get_global_transform().get_scale())
	await _wait(0.3)
	_check(bench.bit == 2 and bench.design["bits"][2][1] != 0 and bench.design["bits"][2][2] < 7, "끌면 옮겨 가고 밑이 비면 내려앉는다: %s" % [bench.design["bits"][2]])
	await _press("자리", bench)
	await _press("방향 돌리기", bench)
	await _press("왼쪽으로", bench)
	await _press("되돌리기", bench)
	await _wait(0.2)
	_check(bench.design["bits"][2][4] == 1, "되돌리기는 마지막 하나만 되돌린다")
	await _press("하나 더", bench)
	_check(bench.design["bits"].size() == 4, "같은 조각을 하나 더 놓는다")
	await _shot("bench_bits")
	await _press("만들기", bench)
	await _wait(0.8)
	shelf = _main.sheet()
	_check(shelf.has_method("setup_decor") and inside.Inside.design_of(_state()["home"]["designs"], shelf._item()["design"])["kind"] == "own", "조각 작품이 방에 놓인다")
	await _shot("inside_own")
	# 글쇠와 게임패드로 옮기기
	before = shelf._item()["at"].duplicate()
	var way := _free_way(inside.Inside, view.doors.room(), _state()["home"]["designs"], shelf._item())
	await _key(KEY_LEFT)
	await _wait(0.2)
	await _key(KEY_ENTER)
	_check(shelf._carrying, "방향 글쇠를 누르면 옮기기가 나오고, 확인으로 고른다")
	for step: int in range(2):
		await _key({Vector2i.LEFT: KEY_LEFT, Vector2i.RIGHT: KEY_RIGHT, Vector2i.UP: KEY_UP, Vector2i.DOWN: KEY_DOWN}[way])
	await _shot("inside_carry")
	await _key(KEY_ENTER)
	await _wait(0.3)
	var carried := [int(before[0]) + way.x * 2, int(before[1]) + way.y * 2]
	_check(not shelf._carrying and shelf._item()["at"] == carried, "방향 글쇠로 두 칸 옮겨 확인으로 놓는다: %s → %s" % [before, shelf._item()["at"]])
	await _key(KEY_ENTER)
	await _key({Vector2i.LEFT: KEY_RIGHT, Vector2i.RIGHT: KEY_LEFT, Vector2i.UP: KEY_DOWN, Vector2i.DOWN: KEY_UP}[way])
	await _key(KEY_ESCAPE)
	await _wait(0.3)
	_check(_main.sheet() == shelf and not shelf._carrying and shelf._item()["at"] == carried, "Esc는 옮기던 것만 물리고 종이는 그대로다: %s" % [shelf._item()["at"]])
	var chosen: int = shelf.id
	await _pad(0, JOY_BUTTON_RIGHT_SHOULDER)
	await _wait(0.2)
	_check(shelf.id != chosen and shelf.id != 0, "게임패드의 어깨 단추로 다른 가구를 고른다: %d → %d" % [chosen, shelf.id])
	var turned: int = shelf._item()["turn"]
	before = shelf._item()["at"].duplicate()
	await _pad(0, JOY_BUTTON_A)
	_check(shelf._carrying, "게임패드의 A로 옮기기를 고른다")
	await _pad(0, JOY_BUTTON_DPAD_LEFT)
	await _pad(0, JOY_BUTTON_B)
	await _wait(0.3)
	_check(_main.sheet() == shelf and shelf._item()["at"] == before and shelf._item()["turn"] == turned, "게임패드의 B는 옮기던 것만 물린다")
	await _key(KEY_ESCAPE)
	await _wait(0.6)
	_check(_main.sheet() == null and not inside.still, "종이를 접으면 다시 걷는다")
	var kept := str(view.doors.room())
	await _click(inside.spot_on_screen(Vector3(0, 0, inside.scene.shell["z"] + 0.15)) + Vector2(0, -8))
	_check(await _until(func() -> bool: return view.doors.inside == null and not view.doors.busy, 8.0), "나가기를 누르면 문밖으로 나온다")
	await _wait(0.5)
	_check(_main.hud._task.visible or _main.hud._map_tool.visible, "나오면 이름표가 돌아온다")
	_check(not get_tree().root.disable_3d and view.walker.camera.current, "바깥 풍경이 다시 보인다")
	await _shot("outside_again")
	if await _go_in_house(id):
		_check(str(view.doors.room()) == kept, "다시 들어가면 꾸민 그대로다")
		view.doors.inside.sit_on(view.doors.room()["items"].filter(func(item: Dictionary) -> bool: return preload("res://src/content/goods.gd").seat_of(preload("res://src/home/rooms.gd").design_of(view.doors.inside.scene.designs, item["design"])) > 0.0)[0]["id"])
		await _wait(0.3)
		await _map_and_back("내 집")
		_check(_main.view.doors.mine() and str(_main.view.doors.room()) == kept, "지도를 접은 다음에도 내 집을 꾸밀 수 있다")
		_main.view.doors.inside.stand_up()
		await _wait(0.2)
	_check(Schema.validate_state(_state()).is_empty(), "저장할 수 있는 상태다: %s" % Schema.validate_state(_state()))


func _with_meta(under: Node, key: String, value: Variant) -> Control:
	for node: Node in under.find_children("*", "Button", true, false):
		if node.has_meta(key) and node.get_meta(key) == value and (node as Control).is_visible_in_tree():
			return node
	_check(false, "%s %s 찾기" % [key, value])
	return under


## 방 안에서 지도를 폈다가 접으면 그 방의 그 자리다. 글쇠로 한 번, '지도 접기' 단추로 한 번
func _map_and_back(name_: String) -> void:
	var room: Dictionary = _main.view.doors.where.duplicate()
	var at: Dictionary = _main.view.doors.inside.mark_place()
	for by_key: bool in [true, false]:
		await _key(KEY_M)
		_check(await _until(func() -> bool: return _main.map_open() and _main.view.has_method("go_stop"), 4.0), "%s: 방 안에서 지도를 편다" % name_)
		await _wait(1.4)
		await _shot("room_map")
		if by_key:
			await _key(KEY_ESCAPE)
		else:
			await _press(Say.t("지도 접기"))
		_check(await _until(func() -> bool: return not _main.map_open() and _main.view.get("doors") != null, 4.0), "%s: 지도를 접는다" % name_)
		await _wait(0.8)
		var doors: Node = _main.view.doors
		if not _check(doors.inside != null and doors.where == room and not doors.busy, "%s: 지도를 접으면 그 방 안이다" % name_):
			return
		var now: Dictionary = doors.inside.mark_place()
		_check((now["flat"] as Vector2).distance_to(at["flat"]) < 0.3 and now["up"] == at["up"] and now["seat"] == at["seat"], "%s: 있던 자리 그대로다 %s → %s" % [name_, at, now])
		_check(not _main.view._pins.visible and not _main.hud._task.visible and get_tree().root.disable_3d, "%s: 바깥 이름표가 방을 가리지 않는다" % name_)


## 집 앞에 서서 들어간다
func _go_in_house(id: int) -> bool:
	var view: Node3D = _main.view
	var stood: Transform3D = view.garden.things[id]["stood"]
	var at := PlanetMap.from_sphere(stood.origin)
	var ahead := (PlanetMap.from_sphere(stood.origin - stood.basis.z.normalized()) - at).normalized()
	view.walker.put(at + ahead * 9.5, -ahead)
	view.walker.step_aside()
	await _wait(0.5)
	_check(_reads("집 안에 들어가기"), "문 앞에서 들어가기가 보인다")
	await _press_use()
	return _check(await _until(func() -> bool: return view.doors.inside != null and not view.doors.busy, 6.0), "집 안에 들어간다")


## 부탁을 들어준 손님이 집 안까지 따라 들어와 앉고, 말을 걸면 방을 보고 한마디 하고, 앉은 의자를 치우면 일어나는지 본다.
func _follow_in() -> void:
	_note("■ 집에 들어온 손님")
	_move(Schema.EARTH, true, func(state: Dictionary) -> void:
		state["slips"] = ["neighbour", "lost", "light"]
		state["world_seed"] = 11
		state["colonies"].erase(Own.PLANET)
		state["bonds"][Schema.MOON] = Schema.new_bond().merged({"points": 60, "greeted": [0, 1]}, true)
		state["home"] = {"star": "yellow", "reach": 2, "tilt": 1, "moons": 1, "words": 312, "name": "", "since": 0, "fuel_at": 0, "next": 2}.merged(Schema.home_blank())
		state["home"]["things"] = [{"id": 1, "kind": "house", "at": [900, 0], "turn": 0}]
		state["home"]["guest"] = {"from": Schema.MOON, "who": 0, "need": Guests.GUESTS[Schema.MOON]["need"].duplicate(), "again": false, "done": true, "tried": true}
		state["home"]["guest_at"] = 9000000)
	_move(Own.PLANET, true)
	await _landed()
	await _wait(0.6)
	var view: Node3D = _main.view
	if not await _go_in_house(1):
		return
	var inside: Control = view.doors.inside
	var visit: Node = view.doors.visit
	if not _check(visit != null and inside.people.is_empty(), "처음에는 나 혼자다"):
		return
	inside.walk_to(Vector2(-2.6, 1.6))
	_check(await _until(func() -> bool: return inside.people.size() == 1, 5.0), "손님이 문으로 따라 들어온다")
	_check(await _until(func() -> bool: return visit.arrived(), 14.0) and visit.one.has("seat"), "빈 의자에 가서 앉는다")
	await _wait(0.6)
	await _shot("follow_seat")
	var chair: int = visit.one["seat"]
	_check(inside._taken(chair), "손님이 앉은 의자에는 겹쳐 앉지 않는다")
	for _time: int in range(2):
		inside.go(inside.spots[0])
		_check(await _until(func() -> bool: return _main.sheet() != null, 8.0), "말을 걸면 방을 보고 한마디 한다: %s" % [visit._notices()])
		await _wait(1.0)
		await _shot("follow_talk")
		_main.close_sheet()
		await _wait(0.4)
	_check(_session().dispatch({"type": "HOME_CLEAR", "room": 1, "id": chair})["ok"], "그 의자를 치운다")
	await _wait(0.2)
	_check(not visit.one.has("seat") or visit.one["seat"] != chair, "앉아 있던 손님이 일어난다")
	_check(await _until(func() -> bool: return visit.arrived(), 14.0) and visit.one["node"].seated == (1.0 if visit.one.has("seat") else 0.0), "다른 자리를 찾아간다")
	await _wait(0.3)
	await _shot("follow_stand")
	inside.go(inside._all_spots()[0])
	_check(await _until(func() -> bool: return view.doors.inside == null and not view.doors.busy, 12.0), "문밖으로 나온다")
	_check(view.guest.ready_to_talk() and view.walker.distance_to(view.folk.way_of(0)) < 12.0, "손님도 문 앞에 나와 있다: %.1f" % view.walker.distance_to(view.folk.way_of(0)))


## 별빛 우체국 안: 들어가서 할 일이 있는 자리마다 종이가 펼쳐지고, 접으면 그 방 그대로인지 본다.
## 첫 편지를 받기 전에 문부터 열고 들어간 집배원. 안에서도 국장님에게 편지를 받고, 이제 어디로 갈지 듣는다
func _hall_first() -> void:
	_note("■ 첫 편지를 받기 전의 우체국 안")
	_move(Schema.EARTH, true, func(state: Dictionary) -> void:
		state["mail"] = 0
		state["slips"] = []
		state["mark"] = ""
		state["bonds"] = {}
		state["discovered"] = [Schema.EARTH]
		state["lost"] = Schema.new_lost()
		state["light"] = {})
	_main.session.state()["first_letter"] = false
	await _landed()
	await _wait(0.6)
	var view: Node3D = _main.view
	var porch: Vector2 = view.doors._porch("post")
	var door := Vector2.INF                      # 이때는 국장님만 가리키느라 문에 이름표가 없다. 파란 문을 누른다
	for side: float in [0.0, 7.0, -7.0, 11.0, -11.0]:
		view.walker.put(porch - porch.normalized() * 17.0 + porch.normalized().orthogonal() * side, porch.normalized())
		view.walker.step_aside()
		await _wait(1.2)
		door = view.walker.camera.unproject_position(view.world.symbol.transform * Vector3(0.0, 1.1, -2.0))
		if view._body_at(door) == "hall":
			break
	await _click(door)
	if not _check(await _until(func() -> bool: return view.doors.inside != null and not view.doors.busy, 12.0), "첫 편지를 받기 전에도 문을 열고 들어간다"):
		return
	await _wait(0.6)
	var inside: Control = view.doors.inside
	var spot: Array = inside.spots.filter(func(one: Dictionary) -> bool: return one["key"] == "keeper")
	if not _check(spot.size() == 1, "국장님에게 말을 걸 수 있다"):
		return
	await _shot("early_hall")
	await _click(inside.spot_on_screen(inside.people[0]["node"].global_position + Vector3.UP * 1.5))
	_check(await _until(func() -> bool: return _main.sheet() != null, 8.0), "국장님의 몸을 누르면 걸어가서 이야기한다")
	_check(inside.flat.distance_to(spot[0]["at"]) < 0.8, "창구 뒤로 들어가지 않고 창구 앞에 선다: %s" % inside.flat)
	await _wait(0.6)
	await _shot("early_letter")
	var drawn: Array = _main.sheet().find_children("*", "Control", true, false).filter(func(one: Node) -> bool: return one is FirstEnvelope)
	if _check(drawn.size() == 1, "종이에 봉투 그림이 있다"):
		await _click(drawn[0].get_global_rect().get_center())
	await _wait(0.8)
	_check(_state()["first_letter"] and _main.sheet() != null and _reads(_session().missions.current(_state())["title"]), "편지를 받으면 이제 어디로 갈지 말해 준다")
	await _shot("early_next")
	await _press("알겠어요")
	await _wait(0.4)
	_check(_main.sheet() == null and view.doors.inside == inside, "종이를 접으면 우체국 안이다")
	await _press_use()
	await _wait(0.6)
	_check(_main.sheet() != null, "다시 물어도 대답해 준다")
	await _press("알겠어요")
	inside.walk_to(inside.scene.doormat())
	await _until(func() -> bool: return inside.flat.distance_to(inside.scene.doormat()) < 0.6, 8.0)
	await _wait(0.4)
	await _click(inside._pins._tags["keeper"].get_global_rect().get_center())
	_check(await _until(func() -> bool: return _main.sheet() != null, 8.0), "국장님의 이름표를 눌러도 이야기한다")
	_main.close_sheet()
	view.doors.leave()
	await _until(func() -> bool: return view.doors.inside == null and not view.doors.busy, 6.0)
	_check(str(_session().missions.current(_state())["id"]).begins_with("go:"), "밖에 나오면 다음 할 일은 떠나기다")


func _post_hall() -> void:
	_note("■ 별빛 우체국 안")
	_move(Schema.EARTH, true, func(state: Dictionary) -> void:
		state["slips"] = ["neighbour", "lost", "light"]
		state["mail"] = 9)
	await _landed()
	await _wait(0.6)
	var view: Node3D = _main.view
	var porch: Vector2 = view.doors._porch("post")
	# 국장님과 문을 번갈아 누른다. 멀리서 눌러도 각각 말 걸기와 들어가기다
	for round_: int in range(2):
		view.walker.put(porch - porch.normalized() * 17.0, porch.normalized())
		view.walker.step_aside()
		await _wait(1.2)
		var chief: Node3D = view.folk.people[0]["node"]
		var body: Vector2 = view.walker.camera.unproject_position(chief.global_position + chief.global_position.normalized() * chief.scale.x * 1.1)
		_check(view._body_at(body) == "n0", "국장님의 몸이 국장님으로 눌린다(%s)" % view._body_at(body))
		await _click(body)
		_check(await _until(func() -> bool: return _main.sheet() != null and _main.sheet().get("_acts") != null, 10.0), "국장님을 누르면 이야기를 나눈다")
		await _wait(0.6)
		_main.close_sheet()
		await _wait(0.6)
		var symbol: Transform3D = view.world.symbol.transform
		var door := Vector2.INF
		for side: float in [0.0, 7.0, -7.0, 11.0, -11.0]:          # 지나가던 이웃이 문을 가리고 서 있으면 조금 옆에서 누른다
			view.walker.put(porch - porch.normalized() * 17.0 + porch.normalized().orthogonal() * side, porch.normalized())
			view.walker.step_aside()
			await _wait(1.2)
			door = view.walker.camera.unproject_position(symbol * Vector3(0.0, 1.1, -2.0))
			if view._body_at(door) == "hall":
				break
		var sign_: Vector2 = view.walker.camera.unproject_position(symbol * Vector3(0.0, 3.6, -2.2))
		_check(view._body_at(sign_) == "place", "지붕 쪽을 누르면 이곳 이야기다(%s)" % view._body_at(sign_))
		var tag: Control = view._pins._tags.get("hall")
		_check(tag != null and tag.is_visible_in_tree(), "문에 '들어가기' 이름표가 있다")
		if round_ == 0:
			await _shot("hall_pin")
		_check(view._body_at(door) == "hall", "파란 문은 문으로 눌린다(%s)" % view._body_at(door))
		await _click(door if round_ == 0 else tag.get_global_rect().get_center())
		if not _check(await _until(func() -> bool: return view.doors.inside != null and not view.doors.busy, 12.0), "문을 누르면 걸어가서 들어간다"):
			return
		await _wait(0.4)
		view.doors.leave()
		_check(await _until(func() -> bool: return view.doors.inside == null and not view.doors.busy, 6.0), "다시 나온다")
	view.walker.put(porch - porch.normalized() * 1.0, porch.normalized())
	view.walker.step_aside()
	await _wait(0.6)
	_check(_reads("우체국에 들어가기"), "우체국 문 앞에서 들어가기가 보인다")
	await _shot("hall_door")
	await _press_use()
	if not _check(await _until(func() -> bool: return view.doors.inside != null and not view.doors.busy, 6.0), "우체국 안에 들어간다"):
		return
	await _wait(0.8)
	await _shot("hall")
	view.doors.inside.walk_to(Vector2(1.2, 0.6))
	await _wait(1.2)
	await _map_and_back("우체국")
	await _shot("hall_back")
	view = _main.view
	var inside: Control = view.doors.inside
	if inside == null:
		return
	for spot: Dictionary in inside.spots:
		inside.walk_to(spot["at"])
		await _wait(0.1)
		_check(await _until(func() -> bool: return inside.flat.distance_to(spot["at"]) < 0.6, 8.0), "%s 앞까지 걸어간다" % spot["key"])
		await _wait(0.3)
		_check(inside._use.get("key", "") == spot["key"], "%s 앞에 서면 그 일이 보인다: %s" % [spot["key"], inside._use.get("key", "")])
		await _press_use()
		await _wait(1.0)
		_check(_main.sheet() != null, "%s 종이가 펼쳐진다" % spot["key"])
		_main.close_sheet()
		await _wait(0.4)
		_check(view.doors.inside == inside and get_tree().root.disable_3d, "종이를 접으면 우체국 안이다")
	await _catch_paper(inside, "sol.earth")
	inside.walk_to(inside.scene.doormat())
	await _until(func() -> bool: return inside.flat.distance_to(inside.scene.doormat()) < 0.6, 8.0)
	await _wait(0.3)
	await _press_use()
	_check(await _until(func() -> bool: return view.doors.inside == null and not view.doors.busy, 6.0), "문밖으로 나온다")
	_check(_main.hud._task.visible, "나오면 할 일이 다시 보인다")


## 두루마리 밑으로 가서 뛰어 잡는다
func _catch_paper(inside: Control, place: String) -> void:
	if not _check(not inside.roll.is_empty(), "%s: 두루마리가 매달려 있다" % place):
		return
	inside.go(inside._all_spots().filter(func(spot: Dictionary) -> bool: return spot["key"] == inside.ROLL)[0])
	_check(await _until(func() -> bool: return place in _main.session.state()["papers"], 9.0), "%s: 뛰어올라 포장지를 잡는다" % place)
	_check(await _until(func() -> bool: return _main.sheet() != null, 6.0), "%s: 무슨 포장지인지 알려 준다" % place)
	_check(inside.height <= 0.0 and inside.roll.is_empty(), "%s: 바닥에 내려섰고 두루마리는 없다" % place)
	await _wait(0.3)
	_main.close_sheet()
	await _wait(0.3)


func _at_inn(place: String) -> Control:
	_move(place, true, func(state: Dictionary) -> void:
		state["slips"] = ["neighbour", "lost", "light"]
		state["mail"] = 9
		state["papers"] = []
		state["bonds"][place] = Schema.new_bond().merged({"points": 10, "greeted": [0, 1]}, true))
	await _landed()
	await _wait(0.4)
	var view: Node3D = _main.view
	var porch: Vector2 = view.doors._porch("inn")
	if not _check(porch != Vector2.INF, "%s: 놀러 갈 수 있는 집이 있다" % place):
		return null
	var door: Vector2 = view.world.homes[view.doors.Inns.of(place)["home"]]["door"]
	view.walker.put(porch + door * 0.6, -door)
	view.walker.step_aside()
	await _wait(0.5)
	_check(_reads("집 안에 들어가기"), "%s: 문 앞에서 들어가기가 보인다(%s, %.1f)" % [place, view._use.get("words", ""), view.walker.flat().distance_to(porch)])
	var beside: int = view.folk.nearest(view.walker.normal, 10.0)
	if beside >= 0:                    # 문을 곱절 가깝게 치다가, 다가가 마주 본 이웃을 두고 집에 들어가 버린 적이 있다
		var facing: Vector3 = view.walker.heading
		view.walker.heading = view.walker.tangent(view.folk.way_of(beside) - view.walker.normal, view.walker.normal)
		await _wait(0.1)
		_check(view._use.get("kind", "") == "talk", "%s: 문 앞에서도 이웃을 바라보면 말 걸기가 먼저다(%s)" % [place, view._use.get("words", "")])
		view.walker.heading = facing
		await _wait(0.1)
	await _press_use()
	if not _check(await _until(func() -> bool: return view.doors.inside != null and not view.doors.busy, 7.0), "%s: 집 안에 들어간다" % place):
		return null
	await _wait(0.5)
	return view.doors.inside


func _leave_inn(place: String) -> void:
	var view: Node3D = _main.view
	var inside: Control = view.doors.inside
	inside.go(inside._all_spots()[0])
	_check(await _until(func() -> bool: return view.doors.inside == null and not view.doors.busy, 12.0), "%s: 문밖으로 나온다" % place)


## 달토끼의 집: 인사하기 전에는 문이 닫혀 있고, 들어가면 주인의 말과 물건의 이야기가 있고, 달의 중력으로 다락까지 뛰어오른다
func _visit_inn() -> void:
	_note("■ 마을의 집에 놀러 가기")
	_move(Schema.MOON, true, func(state: Dictionary) -> void:
		state["bonds"][Schema.MOON] = Schema.new_bond())
	await _landed()
	_check(_main.view.doors._porch("inn") == Vector2.INF, "인사하기 전에는 들어가지 않는다")
	var inside: Control = await _at_inn(Schema.MOON)
	if inside == null:
		return
	await _shot("inn")
	await _map_and_back("토끼집 아래층")
	inside = _main.view.doors.inside
	if inside == null:
		return
	for key: String in ["host", "thing", "loft"]:
		var spot: Dictionary = inside.spots.filter(func(one: Dictionary) -> bool: return one["key"] == key)[0]
		if Touch.on:                      # 이름표를 손가락으로 누른다
			var tag: Control = inside._pins._tags.get(key)
			if _check(tag != null and tag.visible, "%s: 이름표가 보인다" % key):
				await _click(tag.get_global_rect().get_center())
		else:
			inside.go(spot)
		if key == "loft":
			_check(await _until(func() -> bool: return inside.airborne(), 8.0), "다락으로 뛰어오른다")
			await _wait(0.5)
			await _shot("inn_leap")
		_check(await _until(func() -> bool: return _main.sheet() != null, 10.0), "%s: 종이가 펼쳐진다" % key)
		await _wait(0.8)
		await _shot("inn_" + key)
		_main.close_sheet()
		await _wait(0.4)
	_check(inside.on_deck() and not inside.airborne(), "다락 위에 서 있다")
	await _map_and_back("토끼집 다락")
	await _shot("inn_back")
	inside = _main.view.doors.inside
	if inside == null:
		return
	await _key(KEY_SPACE)
	_check(await _until(func() -> bool: return inside.airborne(), 0.5), "다락에서도 뛴다")
	_check(await _until(func() -> bool: return not inside.airborne(), 5.0) and inside.on_deck(), "다락에 도로 내려선다")
	inside.walk_to(Vector2(inside.deck["area"].get_center().x, inside.deck["area"].end.y - 0.7))
	await _wait(0.8)
	_check(inside._use.get("key", "") == inside.CLIMB, "다락 끝에서 뛰어내리기가 보인다")
	await _press_use()
	_check(await _until(func() -> bool: return inside.height <= 0.0 and not inside.airborne(), 5.0), "바닥에 내려선다")
	_check(inside._roomy(inside.flat, 0.1), "가구 속에 떨어지지 않는다")
	await _catch_paper(inside, Schema.MOON)
	_check(inside.JUMP / inside.gravity > 4.0, "달에서는 지구보다 여섯 배 높이 뛴다")
	await _leave_inn(Schema.MOON)
	_check(_main.hud._task.visible, "나오면 할 일이 다시 보인다")


## 스물네 마을의 집에 한 번씩 들어가 포장지를 잡고 나온다
func _visit_every() -> void:
	_note("■ 마을마다 한 채")
	var only := OS.get_environment("PLACES").split(",", false)          # PLACES=sol.saturn,sol.mars 처럼 몇 곳만
	for place: String in preload("res://src/content/inns.gd").INNS:
		if not only.is_empty() and place not in only:
			continue
		var inside: Control = await _at_inn(place)
		if inside == null:
			continue
		_check(inside.people.size() == 1 and inside.spots.size() >= 2, "%s: 주인과 이야기가 있는 물건이 있다" % place)
		for spot: Dictionary in inside.spots:
			if spot.get("deck", false):
				continue
			inside.walk_to(spot["at"])
			await _wait(0.1)
			_check(await _until(func() -> bool: return inside._route.is_empty(), 6.0), "%s: %s 쪽으로 걸어간다" % [place, spot["key"]])
			_check(inside.flat.distance_to(spot["at"]) < float(spot["reach"]), "%s: %s 에 손이 닿는다(%.2f)" % [place, spot["key"], inside.flat.distance_to(spot["at"])])
		await _catch_paper(inside, place)
		await _leave_inn(place)
	_check(_main.session.state()["papers"].size() >= 1, "포장지가 모였다")


## 캐기와 가마: 흙심을 보고 땅을 파서 핵까지 내려가고, 재료 둘을 구워 만든 것을 놓는지, 판 자리와 가마를 다시 쓰는지 본다.
func _dig_down() -> void:
	_note("■ 캐기와 가마")
	_move(Schema.EARTH, true, func(state: Dictionary) -> void:
		state["slips"] = ["neighbour", "lost", "light"]
		state["world_seed"] = 11
		state["colonies"].erase(Own.PLANET)
		state["home"] = _with_things({"star": "yellow", "reach": 2, "tilt": 1, "moons": 1, "words": 312, "name": "", "since": 0, "fuel_at": 0, "next": 1}.merged(Schema.home_blank())))
	_move(Own.PLANET, true)
	await _landed()
	await _wait(0.6)
	var view: Node3D = _main.view
	var garden: Node3D = view.garden
	var way := _dry_field(view.world)
	if not _check(way >= 0.0, "팔 마른 들이 있다"):
		return
	view.walker.put(Vector2.from_angle(way) * 40.0, Vector2.from_angle(way))
	view.walker.step_aside()
	await _wait(0.4)
	await _tap_cell(_main.hud._base_tool) if Touch.on else await _key(KEY_C)
	await _wait(0.8)
	var shelf: Control = _main.sheet()
	if not _check(shelf is GardenSheet, "꾸미기 종이가 펼쳐진다"):
		return
	await _press("땅 파기", shelf)
	_change_home(func(home: Dictionary) -> void: home.merge({"things": [], "next": 1}, true))          # 자리의 번호를 1부터 세려고 꽃을 치운다
	await _wait(0.8)
	await _near_free(garden, view)
	var under: Array = garden.Ground.under(_state()["home"], garden.Home.pack(garden.flat))
	_check(garden.problem.is_empty() and str(under) == shelf._shown and _find("가마 열기", shelf) == null, "파기 전에 세 층의 재료가 보인다: %s" % [under])
	await _shot("dig_aim")
	await _tap_cell(shelf._put) if Touch.on else await _key(KEY_F)            # '땅 파기' 와 헷갈리지 않게 단추를 짚는다
	await _wait(1.0)
	await _shot("dig_mole")
	var home: Dictionary = _state()["home"]
	_check(home["things"].size() == 1 and home["things"][0]["kind"] == "pit" and home["stock"] == under[0] and garden.hole == 1, "땅을 파고 겉껍질의 재료를 얻는다: %s" % [home["stock"]])
	for name_: String in ["shaft", "pond"]:
		await _press("더 깊이 파기", shelf) if Touch.on else await _key(KEY_F)
		await _wait(0.6)
		_check(_state()["home"]["things"][0]["kind"] == name_ and garden.things[1]["kind"] == name_, "더 깊이 판다: %s" % name_)
	await _wait(1.0)
	var pool: Node3D = garden.things[1]["node"]
	var full: Array = ["water", "ice", "lava", "dry"].filter(func(part: String) -> bool: return pool.get_node(part).visible)
	_check(full == ["water"] and _find("더 깊이 파기", shelf) == null, "핵까지 파면 물이 고여 연못이 된다: %s" % [full])
	await _shot("dig_pond")
	if not Touch.on:
		await _key(KEY_F)
		await _wait(0.3)
		_check(_state()["home"]["things"].size() == 1 and _main.sheet() == shelf, "다 판 자리에서 F 를 더 눌러도 그대로다")

	# 가마: 맞지 않는 짝은 돌아오고, 쇠 둘은 나침반이 된다
	await _press("다른 곳 파기", shelf)
	await _wait(0.4)
	await _press("가마 열기", shelf)
	await _wait(0.9)
	var kiln: Control = _main.sheet()
	if not _check(kiln is KilnSheet, "가마를 연다"):
		return
	await _shot("kiln_open")
	for pair_: Array in [["olivine", "olivine"], ["iron", "iron"]]:
		for stuff: String in pair_:
			await _tap_cell(kiln._cards[stuff]["button"])
			await _wait(0.25)
		_check(kiln._slots == pair_, "재료 둘을 넣는다: %s" % [kiln._slots])
		await _press("굽기", kiln)
		await _wait(1.6)
		home = _state()["home"]
		if pair_[0] == "olivine":
			_check(home["stock"]["olivine"] == 2 and home["made"].is_empty() and home["tried"].size() == 1, "맞지 않는 짝이면 재료가 돌아온다")
		else:
			_check(home["stock"]["iron"] == 0 and home["made"] == ["compass"] and kiln._picked == "compass", "쇠 둘로 나침반을 만든다")
	await _shot("kiln_made")
	await _press("놓으러 가기", kiln)
	await _wait(0.8)
	shelf = _main.sheet()
	_check(shelf is GardenSheet and garden.kind == "compass", "만든 나침반을 바로 든다")
	await _near_free(garden, view)
	await _press("놓기", shelf) if Touch.on else await _key(KEY_F)
	await _wait(0.6)
	_check(_state()["home"]["things"].size() == 2 and _state()["home"]["things"][1]["kind"] == "compass", "나침반을 놓는다")
	shelf.hold("kiln")
	await _wait(0.3)
	view.walker.put(Vector2.from_angle(way) * 60.0 + Vector2.from_angle(way + PI * 0.5) * 16.0, Vector2.from_angle(way))
	await _near_free(garden, view)
	await _press("놓기", shelf) if Touch.on else await _key(KEY_F)
	await _wait(0.6)
	_check(_state()["home"]["things"].size() == 3 and _state()["home"]["things"][2]["kind"] == "kiln", "가마를 놓는다")
	await _key(KEY_ESCAPE)
	await _wait(0.5)

	# 놓은 가마와 판 자리에서 F
	for one: Array in [[3, "가마 앞에서 F 로 가마를 연다"], [1, "연못 앞에서 F 로 땅속 이야기를 본다"]]:
		var stands: Dictionary = garden.things[one[0]]
		var out: Vector2 = stands["flat"].normalized()
		view.walker.put(stands["flat"] - out * (float(garden.Things.of(stands["kind"])["room"]) * 0.1 + 1.6), out)
		await _wait(0.5)
		await _key(KEY_F)
		await _wait(0.8)
		_check(_main.sheet() is KilnSheet if one[0] == 3 else _main.sheet() is GardenSheet and garden.hole == 1, one[1])
		if one[0] == 3:
			await _key(KEY_ESCAPE)
			await _wait(0.5)
	await _press("메우기")
	await _wait(0.5)
	_check(not garden.things.has(1) and _state()["home"]["stock"]["olivine"] == 2 and _main.sheet() is GardenSheet, "메우면 자리가 사라지고 재료는 남는다")
	await _key(KEY_ESCAPE)
	await _wait(0.5)
	_check(_main.sheet() == null and garden.hole < 0 and garden.kind.is_empty(), "종이를 접는다")

	# 파던 자리를 편 채로 집에 들어가면, 방 안에서 바깥 땅이 파이지 않는다
	var laid := {}
	for kind: String in ["pit", "house"]:
		for step: int in range(200):
			var there := Vector2.from_angle(way + step * 0.7) * (48.0 + step * 0.3)
			if garden.why_not(kind, there).is_empty():
				_session().dispatch({"type": "HOME_DIG" if kind == "pit" else "HOME_PUT", "kind": kind, "at": garden.Home.pack(there), "turn": 0})
				laid[kind] = _state()["home"]["things"][-1]["id"]
				break
	await _wait(0.6)
	view.decorate()
	_main.sheet().show_hole(laid["pit"])
	await _wait(0.4)
	_check(garden.hole == laid["pit"], "파던 자리를 편다")
	view.use_thing(laid["house"])
	if not _check(await _until(func() -> bool: return view.doors.inside != null and not view.doors.busy, 6.0), "그대로 집에 들어간다"):
		return
	var kept := str(_state()["home"]["stock"])
	_check(_main.sheet() == null and garden.hole < 0, "들어가면 땅 파기 종이가 접힌다")
	await _shot("dig_indoors")
	await _key(KEY_F)
	await _key(KEY_F)
	await _wait(0.5)
	_check(garden.things[laid["pit"]]["kind"] == "pit" and str(_state()["home"]["stock"]) == kept, "방 안에서 F 를 눌러도 바깥 땅은 그대로다")
	view.doors.leave()
	await _until(func() -> bool: return view.doors.inside == null and not view.doors.busy, 6.0)


## 별문을 짓고, 세우고, 짝문을 부치고, 건너갔다가 돌아온다
func _through_gate() -> void:
	_note("■ 별문")
	_move(Schema.EARTH, true, func(state: Dictionary) -> void:
		state["slips"] = ["neighbour", "lost", "light"]
		state["world_seed"] = 11
		state["ship"]["fuel"] = 30
		state["colonies"].erase(Own.PLANET)
		state["bonds"] = {"sol.earth.moon": Schema.new_bond().merged({"points": 60, "greeted": [0, 1]}, true), "sol.mars": Schema.new_bond().merged({"points": 60, "greeted": [0, 1]}, true)}
		state["home"] = {"star": "yellow", "reach": 2, "tilt": 1, "moons": 1, "words": 312, "name": "", "since": 0, "fuel_at": 0, "next": 1}.merged(Schema.home_blank())
		state["home"]["stock"] = {"iron": 5, "quartz": 9})
	_move(Own.PLANET, true)
	await _landed()
	await _wait(0.6)
	var view: Node3D = _main.view
	var garden: Node3D = view.garden
	view.decorate()
	await _wait(0.3)
	_main.sheet()._page = 1
	_main.sheet().show_shelf()
	await _wait(0.3)
	await _click(_marked("kind", "stargate").get_global_rect().get_center())
	await _wait(0.3)
	if not _check(_marked("act", Say.t("짓기")).disabled and _find("땅 파러 가기") != null, "재료가 모자라면 얼마나 모았는지 보여 주고, 땅을 파러 갈 수 있다"):
		return
	await _shot("gate_plan")
	var rich: Dictionary = _state().duplicate(true)
	rich["home"]["stock"] = {"iron": 8, "quartz": 8}
	_main.session.router.restore(rich)
	_main.sheet().show_plan()
	await _wait(0.3)
	await _press("짓기")
	await _wait(0.3)
	_check(_state()["home"]["gate"] and garden.kind == "stargate" and _state()["home"]["stock"] == {"iron": 2, "quartz": 4}, "지으면 바로 들고 놓을 자리를 고른다: %s" % [_state()["home"]["stock"]])
	var way := _dry_field(view.world)
	view.walker.put(Vector2.from_angle(way) * 34.0, Vector2.from_angle(way))
	_check(await _until(func() -> bool: return garden.problem.is_empty(), 3.0), "세울 수 있는 자리다: %s" % garden.problem)
	await _press("놓기")
	await _wait(0.6)
	var id := -1
	for one: int in garden.things:
		if garden.things[one]["kind"] == "stargate":
			id = one
	if not _check(id >= 0, "별문을 세웠다"):
		return
	_main.close_sheet()
	await _wait(0.4)
	_check(not garden.things[id]["node"].get_node("disc").visible, "짝문이 없으면 문 안이 비어 있다")
	_beside_thing(view, id)
	await _wait(0.6)
	_check(view._use.get("kind", "") == "thing" and view._use.get("index", -1) == id, "문 앞에 서면 노선도를 펼 수 있다고 알려 준다: %s" % [view._use])
	await _press_use()
	await _wait(0.5)
	if not _check(_main.sheet() is GateSheet, "별문 노선도가 펴진다"):
		return
	await _click(_marked("act", "join").get_global_rect().get_center())
	await _wait(0.4)
	_check(_marked("act", "send").disabled, "마을을 고르기 전에는 부치기 단추가 쉰다")
	await _click(_marked("place", "sol.mars").get_global_rect().get_center())
	await _wait(0.2)
	await _shot("gate_pick")
	await _press("부치기")
	await _wait(1.0)
	_check(_state()["home"]["gates"] == ["sol.mars"] and garden.things[id]["node"].get_node("disc").visible, "짝문을 부치면 문 안에 빛이 돈다")
	await _shot("gate_map")
	await _click(_marked("act", "part").get_global_rect().get_center())
	await _wait(0.3)
	await _click(_marked("place", "sol.mars").get_global_rect().get_center())
	await _wait(0.3)
	_check(_state()["home"]["gates"].is_empty() and int(_state()["home"]["stock"]["iron"]) == 2, "거두면 재료가 돌아온다")
	await _click(_marked("act", "join").get_global_rect().get_center())
	await _wait(0.3)
	await _click(_marked("place", "sol.mars").get_global_rect().get_center())
	await _press("부치기")
	await _wait(1.0)
	var fuel: int = _state()["ship"]["fuel"]
	var before := view.get_instance_id()          # 건너가면 앞의 화면은 사라지므로 번호로만 견준다
	await _click(_marked("place", "sol.mars").get_global_rect().get_center())
	_check(await _until(func() -> bool: return _state()["ship"]["body_id"] == "sol.mars" and _main.view.get_instance_id() != before and _main.view.get("walker") != null, 5.0), "문으로 뛰어들면 화성이다")
	view = _main.view
	_check(await _until(func() -> bool: return not view._landing and not view.walker.frozen and view.walker.perch == null, 6.0), "로켓이 내리는 장면 없이 문에서 걸어 나온다")
	_check(_state()["ship"]["fuel"] == fuel, "연료를 쓰지 않는다")
	_check(view._gate != null and view.walker.flat().distance_to(view.world.gate) < 12.0, "짝문 앞에 선다")
	await _wait(0.5)
	await _shot("gate_there")
	var stood: Vector2 = view.walker.flat()
	await _hold(KEY_W, 0.8)
	_check(view.walker.flat().distance_to(stood) > 1.5, "나와서 바로 걸을 수 있다")
	view._walk_to_pin("gate")
	var there := view.get_instance_id()
	_check(await _until(func() -> bool: return _state()["ship"]["body_id"] == Own.PLANET and _main.view.get_instance_id() != there and _main.view.get("garden") != null, 15.0), "문의 이름표를 누르면 걸어가서 내 행성으로 돌아온다")
	view = _main.view
	_check(await _until(func() -> bool: return not view._landing and not view.walker.frozen, 6.0) and view.walker.flat().distance_to(view.garden.things[id]["flat"]) < 14.0, "내 행성의 별문 앞에 선다")
	await _shot("gate_back")


## 내 행성을 그림 엽서로 만들고, 메신저를 지난 것처럼 줄인 그림을 다시 읽어 놀러 갔다가, 답장을 받아 방명록에 적는다
func _keep_still() -> void:
	_note("■ 가만히 보기")
	_move("sol.mars", true)
	await _landed()
	await _wait(0.6)
	var view: Node3D = _main.view
	var stood: Vector3 = view.walker.normal
	_main.open_pause()
	await _wait(0.5)
	if not await _press("가만히 구경하기"):
		return
	await _wait(0.6)
	var sheet: Control = _main.sheet()
	if not _check(view.watching != null and sheet is WatchSheet and view.watching.camera.current, "쉬는 메뉴에서 연다"):
		return
	_check(await _until(func() -> bool: return not sheet.shown and not sheet.panel.visible, 8.0), "쪽지가 저절로 걷힌다")
	_check(_main.hud.modulate.a < 0.05, "글과 단추가 하나도 없다")
	await _shot("watch_quiet")
	await _click(Vector2(700, 420))
	await _wait(0.4)
	_check(sheet.shown and sheet.panel.visible and view.watching.kind == "self" and _main.sheet() == sheet, "화면을 누르면 쪽지만 다시 나온다")
	await _press("다음 장면")
	_check(await _until(func() -> bool: return view.watching.kind != "self", 3.0), "다음 장면으로 넘어간다: %s" % view.watching.kind)
	await _wait(0.8)
	var kind: String = view.watching.kind
	view.watching._seconds = view.watching.STAY - 0.3
	_check(await _until(func() -> bool: return view.watching.kind != kind, 4.0), "시간이 지나면 저절로 넘어간다: %s → %s" % [kind, view.watching.kind])
	await _wait(0.8)
	if Touch.on:
		sheet.wake()
		await _wait(0.3)
		await _press("돌아가기")
	else:
		await _key(KEY_ESCAPE)
	_check(await _until(func() -> bool: return view.watching == null, 3.0) and _main.sheet() == null, "돌아온다")
	await _wait(0.7)
	_check(view.walker.camera.current and view.walker.normal.angle_to(stood) < 0.001 and is_zero_approx(view.world.clear_sky) and _main.hud.modulate.a > 0.95, "걷던 자리 그대로이다")
	# '이곳은' 종이에서도 열고, 보는 사이에 다른 종이가 펴지면 그만둔다
	view.open_place()
	await _wait(0.5)
	if await _press("가만히 구경하기"):
		await _wait(0.5)
		_check(view.watching != null, "'이곳은' 종이에서도 연다")
		_main.open_pause()
		await _wait(0.3)
		_check(view.watching == null and view.walker.camera.current, "다른 종이를 펴면 구경을 그만둔다")
		_main.close_sheet()
		await _wait(0.3)
	# 내 행성: 꾸민 곳을 돌아본다
	_move(Own.PLANET, true, func(state: Dictionary) -> void:
		state["home"] = {"star": "yellow", "reach": 2, "tilt": 1, "moons": 1, "words": 312, "name": "", "since": 0, "fuel_at": 0, "next": 1}.merged(Schema.home_blank()))
	await _landed()
	await _wait(0.6)
	view = _main.view
	view.watch()
	for _count: int in range(view.watching.kinds.size()):
		view.watching.step()
		await _wait(0.35)
	_check(view.watching.seen.size() == view.watching.kinds.size(), "내 행성의 장면을 모두 지난다: %s" % [view.watching.kinds])
	_main.close_sheet()
	_check(await _until(func() -> bool: return view.watching == null, 3.0), "내 행성에서도 돌아온다")
	await _wait(0.6)


func _listen_close() -> void:
	_note("■ 번역기 끄고 듣기")
	var here := "sol.mars"
	_move(here, true, func(state: Dictionary) -> void:
		state["bonds"][here] = Schema.new_bond().merged({"points": 95, "plays": 1, "greeted": range(_session().balance.folk_count(here))}, true))
	await _landed()
	await _wait(0.6)
	_check(await _walk_to_neighbour(0, 11.0, 24.0), "이웃 앞까지 걸어간다")
	await _wait(0.3)
	_main.view.talk_to(0)
	await _wait(1.2)
	var bond := func() -> Dictionary: return Schema.bond_of(_state(), here)
	for step: int in range(Hearing.COUNT):
		var points: int = bond.call()["points"]
		if not await _press("번역기 끄고 듣기"):
			return
		await _wait(0.5)
		var sheet: Control = _main.sheet()
		var line: Array = Hearing.lines(here)[step]
		if step == 0:
			_check(_reads("번역기를 껐어요. 뭐라고 했을까요?") and sheet._line.veiled() == 0, "첫 마디는 낱말마다 뜻이 붙어 나온다")
			await _press("다음에 들을래요")
			await _wait(0.4)
			_check(sheet._page != "hear" and _find("번역기 끄고 듣기") != null, "나중에 들어도 된다")
			await _press("번역기 끄고 듣기")
			await _wait(0.5)
		if step == Hearing.COUNT - 1:
			var hidden: int = sheet._line.veiled()
			_check(hidden == line[0].size(), "마지막 한마디는 뜻이 모두 걷혀 있다")
			await _click((sheet._line.get_child(0) as Control).get_global_rect().get_center())
			await _wait(0.3)
			_check(sheet._line.veiled() == hidden - 1, "낱말을 누르면 그 뜻이 보인다")
			await _shot("hear")
			var wrong: Array = sheet.find_children("*", "Button", true, false).filter(func(one: Button) -> bool: return one.has_meta("meaning") and one.get_meta("meaning") != line[1])
			await _press(wrong[0].get_meta("meaning"))
			_check(await _until(func() -> bool: return sheet._line.veiled() == 0, 9.0) and bond.call()["heard"] == step, "다르게 들으면 이웃이 천천히 다시 말하며 뜻을 보여 준다")
		await _press(line[1])
		await _wait(0.5)
		_check(bond.call()["heard"] == step + 1 and int(bond.call()["points"]) > points, "%d번째 마디를 알아들으면 친해진다" % (step + 1))
		if step == Hearing.COUNT - 1:
			var reply: Button = sheet._acts.get_child(0)
			await _press(reply.text)
			await _wait(0.5)
			_check(_reads("번역기는 꺼져 있었어요. 그래도 둘 다 알아들었어요."), "이곳 말로 대답한다")
			await _shot("hear_reply")
		await _press("다른 이야기 하기")
		await _wait(0.5)
	_check(_find("번역기 끄고 듣기") == null, "네 마디를 다 들으면 단추가 사라진다")
	_main.close_sheet()
	_main.open_tongue(here)
	await _wait(0.6)
	_check(_reads(Hearing.lines(here)[-1][1]), "알아들은 말이 이곳 말 종이에 남는다")
	_main.close_sheet()
	await _wait(0.3)


func _look_up() -> void:
	_note("■ 오늘 밤 진짜 하늘")
	var clock := preload("res://src/core/wall_clock.gd")
	var real: float = clock.shift
	clock.shift = Time.get_unix_time_from_datetime_string("2026-12-31T12:00:00") - Time.get_unix_time_from_system()
	Settings.set_value("city", "")
	_move("sol.mars", true, func(state: Dictionary) -> void: state["bonds"]["sol.saturn"] = Schema.new_bond().merged({"points": 20, "greeted": [0]}, true))
	await _landed()
	await _wait(0.6)
	_main.open_pause()
	await _wait(0.5)
	if not await _press("오늘 밤 진짜 하늘"):
		clock.shift = real
		return
	await _wait(0.6)
	var sheet: Control = _main.sheet()
	if not _check(sheet is NightSheet, "쉬는 메뉴에서 연다"):
		clock.shift = real
		return
	# 이 컴퓨터의 나라와 시간대로 어림한 도시가 있으면 하늘부터, 없으면 도시부터 고르게 한다
	if not sheet.city.is_empty():
		_check(not _reads("어느 도시의 하늘을 볼까요?"), "기기의 시간대로 어림한 도시의 하늘을 먼저 편다: %s" % sheet.city["id"])
		await _press("도시 바꾸기")
		await _wait(0.4)
	await _press("유럽")
	await _wait(0.3)
	await _press(Cities.name_of(Cities.of("berlin")))
	await _wait(0.4)
	_check(Settings.value("city") == "berlin" and _reads("%s, %s" % [Cities.name_of(Cities.of("berlin")), LightSlip.day_words({"year": 2026, "month": 12, "day": 31})]), "고른 도시를 이 기기에 적어 둔다")
	await _press("도시 바꾸기")
	await _wait(0.4)
	await _press("아시아")
	await _wait(0.3)
	await _press(Cities.name_of(Cities.of("seoul")))
	await _wait(1.0)
	if not _check(is_instance_valid(sheet._table), "도시를 고르면 시간표가 펼쳐진다"):          # 내보낸 게임은 치워진 것을 만지면 그대로 꺼진다
		clock.shift = real
		return
	_check(sheet.pick == "sol.saturn" and _reads("다녀온 곳이에요") and _reads(Say.t("{time}에는 {sky}에 있어요.").format({"time": "21:00", "sky": Say.t("남서쪽 하늘")})), "지금 떠 있는, 다녀온 이웃부터 알려 준다: %s" % sheet.pick)
	await _shot("tonight")
	var table: Control = sheet._table
	var to_screen := table.get_global_transform_with_canvas()
	await _click(to_screen * Vector2(60, table.HEAD + table._row * 1.5))
	await _wait(1.0)
	_check(sheet.pick == "sol.jupiter", "줄을 누르면 그 이웃을 고른다: %s" % sheet.pick)
	var before: float = sheet.at
	await _drag(to_screen * Vector2(table._x(sheet.at), table.HEAD + table._row * 3.5), Vector2(-90, 0) * to_screen.get_scale())
	await _wait(0.4)
	_check(sheet.at < before - 1800.0, "바늘을 끌면 보는 시각이 바뀐다: %d분" % int((sheet.at - before) / 60.0))
	var facing: float = sheet._picture.facing
	await _drag(sheet._picture.get_global_transform_with_canvas() * (sheet._picture.size * 0.5), Vector2(-160, 0))
	await _wait(0.4)
	_check(absf(wrapf(sheet._picture.facing - facing, -180.0, 180.0)) > 8.0, "그림을 끌면 둘러본다: %.0f도" % wrapf(sheet._picture.facing - facing, -180.0, 180.0))
	await _press("별과 은하")
	await _wait(1.0)
	_check(sheet.pick in ["sirius.isle", "pleiades.isle", "polaris.isle", "betelgeuse.isle", "tauceti.isle", "andromeda.library"], "별도 고를 수 있다: %s" % sheet.pick)
	await _shot("tonight_stars")
	await _key(KEY_ESCAPE)
	await _wait(0.4)
	_check(_main.sheet() == null, "닫으면 다시 걷는다")
	clock.shift = real



func _send_postcard() -> void:
	_note("■ 그림 엽서")
	var was := Cards.path
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://smoke_cards"))
	Cards.use("user://smoke_postcards.cfg")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Cards.path))
	Cards.use(Cards.path)
	_move(Schema.EARTH, true, func(state: Dictionary) -> void:
		state["slips"] = ["neighbour", "lost", "light"]
		state["world_seed"] = 11
		state["ship"]["fuel"] = 30
		state["colonies"].erase(Own.PLANET)
		state["home"] = {"star": "yellow", "reach": 2, "tilt": 1, "moons": 1, "words": 312, "name": _own_name(), "since": 0, "fuel_at": 0, "next": 1}.merged(Schema.home_blank()))
	_move(Own.PLANET, true)
	await _landed()
	await _wait(0.6)
	var view: Node3D = _main.view
	var garden: Node3D = view.garden
	# 놀이 푯말 하나를 걸어 둔다. 상자에는 연료 셋
	var way := _dry_field(view.world)
	var spot := Vector2.INF
	for step: int in range(60):
		var there := Vector2.from_angle(way + step * 0.1) * (36.0 + step * 0.3)
		if garden.why_not("playstand", there, 0).is_empty():
			spot = there
			break
	_check(spot != Vector2.INF and _session().dispatch({"type": "HOME_PUT", "kind": "playstand", "at": garden.Home.pack(spot), "turn": 0})["ok"], "놀이 푯말을 세운다")
	var stand: int = _state()["home"]["things"][0]["id"] if not _state()["home"]["things"].is_empty() else -1
	var game: String = Postcard.GAMES[0]
	var hung: Dictionary = _session().dispatch({"type": "HOME_HANG", "id": stand, "kind": "game", "of": game, "tier": 0, "ease": 0, "mark": 2, "spots": []})
	if not _check(hung["ok"], "푯말에 놀이를 건다: %s %s" % [game, hung["message"]]):
		return
	# 빨간 집을 놓고 안을 조금 꾸며 둔다
	for step: int in range(160):
		var there := Vector2.from_angle(way + step * 0.7) * (52.0 + step * 0.2)
		if garden.why_not("house", there).is_empty():
			_check(_session().dispatch({"type": "HOME_PUT", "kind": "house", "at": garden.Home.pack(there), "turn": 0})["ok"], "빨간 집을 놓는다")
			break
	var house: int = _state()["home"]["things"][-1]["id"]
	_check(_session().dispatch({"type": "HOME_OPEN", "id": house})["ok"] and _session().dispatch({"type": "HOME_PAPER", "room": house, "side": "wall", "skin": [6, 2]})["ok"], "집 안의 벽지를 바꾼다")
	var furnished: int = _state()["home"]["rooms"][0]["items"].size()
	var full: Dictionary = _state().duplicate(true)
	full["home"]["plays"][0]["fuel"] = 3
	_main.session.router.restore(full)
	view.decorate()
	await _wait(0.4)
	_check(view.world.pad.reads == _own_name(), "내 화면의 도장에는 직접 적은 이름이 둘러 있다: %s" % view.world.pad.reads)
	var printed: Array = []                       # 찍는 동안 도장에 적혀 있던 이름들
	var watch := func() -> void:
		if view.posing and view.walker.camera != get_viewport().get_camera_3d() and view.world.pad.reads not in printed:
			printed.append(view.world.pad.reads)
	RenderingServer.frame_pre_draw.connect(watch)
	await _click(_marked("act", "post").get_global_rect().get_center())
	await _wait(0.5)
	var post: Control = _main.sheet()
	if not _check(post is PostSheet, "꾸미기 종이에서 그림 엽서를 편다"):
		return
	_check(await _until(func() -> bool: return post.image != null and not post._busy, 12.0), "엽서가 찍힌다: %s" % [post.image.get_size() if post.image != null else null])
	await _shot("post_make")
	var first: Image = post.image
	await _click(_marked("view", "near").get_global_rect().get_center())
	_check(await _until(func() -> bool: return post.image != first and not post._busy, 12.0), "내 곁에서 찍은 사진으로 바꾼다")
	RenderingServer.frame_pre_draw.disconnect(watch)
	_check(_own_name() not in printed, "남에게 가는 사진의 도장에는 직접 적은 이름이 없다: %s" % [printed])
	_check(await _until(func() -> bool: return view.world.pad.reads == _own_name(), 3.0), "찍고 나면 도장이 내 이름으로 돌아온다")
	post.folder = "user://smoke_cards"
	await _click(_marked("act", "send").get_global_rect().get_center())
	await _wait(0.6)
	_check(FileAccess.file_exists(post.kept), "그림 파일이 생긴다: %s" % post.kept.get_file())
	_check(_state()["home"]["sent"] == [post._id], "부친 엽서의 번호를 적어 둔다")
	await _shot("post_kept")
	var sent := _through_messenger(post.image)
	var sent_id: int = post._id
	await _click(_marked("act", "fine").get_global_rect().get_center())
	await _wait(0.4)
	_check(_main.sheet() == null, "알겠어요를 누르면 접힌다")

	# 같은 컴퓨터에서 읽으면 내 엽서라 상이 없다. 친구의 것인 셈 치려고 부친 기록을 지운다
	Cards._sent.clear()
	var tick: int = _state()["tick"]
	var fuel: int = _state()["ship"]["fuel"]
	var parcels := Records.parcels()
	await _main.read_card(sent)
	await _wait(0.5)
	_check(_main.sheet() is CardsSheet and Cards.all().size() == 1 and Cards.all()[0]["id"] == sent_id, "줄이고 뭉갠 그림에서도 엽서를 읽는다")
	await _shot("post_got")
	await _click(_marked("card", sent_id).get_global_rect().get_center())
	_check(await _until(func() -> bool: return _session().calling() and str(_main._view_kind) == "surface:" + Own.PLANET, 5.0), "엽서를 누르면 그 행성으로 간다")
	await _landed()
	await _wait(0.8)
	view = _main.view
	_check(_state()["home"]["name"].is_empty() and view.garden.things.size() == 2, "친구가 놓은 물건이 있고, 직접 적은 이름은 담겨 있지 않다")
	_check(not _session().dispatch({"type": "HOME_TAKE", "id": stand})["ok"] and view.garden.things.size() == 2, "친구의 행성은 고치지 못한다")
	await _shot("post_visit")
	var play: Dictionary = _state()["home"]["plays"][0]
	_check(int(play["fuel"]) == 3, "상자에 담은 연료가 엽서로 왔다")
	# 친구가 꾸민 집 안도 엽서로 왔다
	var red: int = _state()["home"]["rooms"][0]["id"] if not _state()["home"]["rooms"].is_empty() else -1
	if _check(red > 0 and _state()["home"]["rooms"][0]["wall"] == [6, 2], "꾸민 방이 엽서로 왔다"):
		if await _go_in_house(red):
			var inside: Control = view.doors.inside
			_check(inside.scene.nodes.size() == furnished, "가구가 그대로 있다: %d" % inside.scene.nodes.size())
			_check(not _main.hud._base_tool.is_visible_in_tree() and not _session().dispatch({"type": "HOME_PAPER", "room": red, "side": "wall", "skin": [1, 0]})["ok"], "친구의 집은 꾸미지 못한다")
			await _wait(0.8)
			await _shot("post_house")
			inside.go(inside._all_spots()[0])
			_check(await _until(func() -> bool: return view.doors.inside == null and not view.doors.busy, 12.0), "문밖으로 나온다")
			await _wait(0.4)
	view._report(stand, 3)
	await _wait(0.5)
	await _shot("post_won")
	_check(_main.prize == 3 and Records.parcels() == parcels + 3, "이기면 상자의 연료를 받는다: %d" % _main.prize)
	view._report(stand, 3)
	await _wait(0.3)
	_check(_main.prize == 0 and Records.parcels() == parcels + 3, "두 번 이겨도 상은 한 번이다")
	_main.close_sheet()
	await _wait(0.4)
	await _key(KEY_M)
	await _wait(0.5)
	post = _main.sheet()
	if not _check(post is PostSheet and post.kind == "reply", "돌아가려고 하면 답장 엽서를 편다"):
		return
	await _until(func() -> bool: return post.image != null and not post._busy, 12.0)
	first = post.image
	await _click(_marked("stuff", "sand").get_global_rect().get_center())
	_check(await _until(func() -> bool: return post.image != first and not post._busy, 12.0), "선물을 고르면 엽서도 바뀐다")
	post.folder = "user://smoke_cards"
	await _click(_marked("act", "send").get_global_rect().get_center())
	await _wait(0.6)
	await _shot("post_reply")
	var answer := _through_messenger(post.image)
	await _click(_marked("act", "fine").get_global_rect().get_center())
	_check(await _until(func() -> bool: return not _session().calling() and _main._in_game and str(_main._view_kind) == "surface:" + Own.PLANET, 6.0), "하던 여행으로 돌아온다")
	await _landed()
	await _wait(0.8)
	_check(int(_state()["tick"]) - tick < 60 and _state()["home"]["name"] == _own_name(), "여행은 두고 간 그대로다")
	_check(int(_state()["ship"]["fuel"]) == fuel + 3 and Records.parcels() == parcels, "받은 연료가 배에 실린다: %d → %d" % [fuel, _state()["ship"]["fuel"]])
	_check(int(_state()["home"]["plays"][0]["fuel"]) == 0, "엽서에 담아 보낸 연료는 내 상자에서 비었다")

	# 친구의 답장
	var sand: int = _state()["home"]["stock"].get("sand", 0)
	await _main.read_card(answer)
	await _wait(0.4)
	var friends: Array = _state()["home"]["friends"]
	_check(friends.size() == 1 and int(_state()["home"]["stock"].get("sand", 0)) == sand + 2, "답장을 열면 방명록에 적히고 선물을 받는다")
	await _shot("post_answer")
	await _main.read_card(answer)
	_check(_state()["home"]["friends"].size() == 1 and int(_state()["home"]["stock"].get("sand", 0)) == sand + 2, "같은 답장은 한 번만 받는다")
	await _main.read_card(Image.create(300, 200, false, Image.FORMAT_RGB8))
	_check(Cards.all().size() == 1 and _main.sheet() == null, "엽서가 아닌 그림은 받지 않는다")
	for file: String in DirAccess.get_files_at("user://smoke_cards"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://smoke_cards/" + file))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Cards.path))
	Cards.use(was)


## 메신저를 지난 그림: 폭을 줄이고 JPG 로 뭉갠다
static func _through_messenger(image: Image) -> Image:
	var small := image.duplicate() as Image
	small.resize(1080, image.get_height() * 1080 / image.get_width(), Image.INTERPOLATE_TRILINEAR)
	var out := Image.new()
	out.load_jpg_from_buffer(small.save_jpg_to_buffer(0.75))
	return out


func _hang_plays() -> void:
	_note("■ 놀이 푯말과 방방")
	_move(Schema.EARTH, true, func(state: Dictionary) -> void:
		state["slips"] = ["neighbour", "lost", "light"]
		state["world_seed"] = 11
		state["ship"]["fuel"] = 30
		state["colonies"].erase(Own.PLANET)
		state["bonds"] = {"sol.earth.moon": Schema.new_bond().merged({"points": 60, "greeted": [0, 1]}, true)}
		state["home"] = {"star": "yellow", "reach": 2, "tilt": 1, "moons": 1, "words": 312, "name": "", "since": 0, "fuel_at": 0, "next": 1}.merged(Schema.home_blank())
		state["home"]["book"] = {Schema.EARTH: 1})
	_move(Own.PLANET, true)
	await _landed()
	await _wait(0.6)
	var view: Node3D = _main.view
	_all_clear(view)
	var garden: Node3D = view.garden
	var way := _dry_field(view.world)
	var out := Vector2.from_angle(way)
	var side := Vector2.from_angle(way + PI * 0.5)
	var ids: Dictionary = {}
	_main.session.state()["tick"] += _session().home.pace(_state()["home"]) * 6      # 햇빛 연료 여섯이 모일 만큼 지났다
	for one: Array in [["playstand", out * 40.0], ["tree", out * 58.0 + side * 14.0], ["bell", out * 58.0 - side * 14.0]]:
		_check(garden.why_not(one[0], one[1]).is_empty() and _main.session.dispatch({"type": "HOME_PUT", "kind": one[0], "at": garden.Home.pack(one[1]), "turn": 0})["ok"], "물건을 놓는다: %s" % one[0])
		ids[one[0]] = int(_state()["home"]["things"][-1]["id"])
	var stand: int = ids["playstand"]
	await _wait(0.6)
	view._stand_before(stand)
	await _wait(0.6)
	_check(view._use.get("kind", "") == "thing" and view._use.get("index", -1) == stand, "푯말 앞에 서면 볼 수 있다고 알려 준다: %s" % [view._use])
	await _press_use()
	await _wait(0.5)
	if not _check(_main.sheet() is PlaySheet, "놀이 푯말의 종이가 열린다"):
		return
	await _shot("stand_kinds")

	# 배달 길: 두 곳을 고르고 한 번 달린다
	await _click(_marked("kind", "route").get_global_rect().get_center())
	await _wait(0.5)
	_check(_main.sheet() is PlaySlip and view.playing.mode == "lay" and _marked("act", "do").disabled and _marked("act", "done").disabled, "길을 정하는 쪽지가 펴지고, 고를 것이 없으면 단추가 쉰다")
	for name_: String in ["tree", "bell"]:
		_beside_thing(view, ids[name_])
		_check(await _until(func() -> bool: return view.playing.near_ == ids[name_], 3.0), "곁에 서면 고를 수 있다: %s" % name_)
		if Touch.on:
			await _click(_marked("act", "do").get_global_rect().get_center())
		else:
			await _key(KEY_F)
		await _wait(0.2)
	_check(view.playing.spots == [ids["tree"], ids["bell"]], "두 곳을 차례로 골랐다: %s" % [view.playing.spots])
	await _click(_marked("act", "undo").get_global_rect().get_center())
	_check(view.playing.spots == [ids["tree"]] and view.playing.near_ == ids["bell"], "하나 지우면 마지막에 고른 곳이 빠진다")
	await _wait(0.2)
	await _click(_marked("act", "do").get_global_rect().get_center())
	await _shot("stand_lay")
	await _press("달려 보기")
	_check(await _until(func() -> bool: return view.playing.mode == "run", 5.0) and view.walker.flat().distance_to(garden.things[stand]["flat"]) < 9.0, "푯말 앞에서 달리기 시작한다")
	await _wait(1.0)
	_check(is_zero_approx(view.playing.time), "첫걸음을 떼기 전에는 시간이 가지 않는다")
	view.playing.walk("stop")
	_check(await _until(func() -> bool: return view.playing.at == 1, 20.0), "첫 물건에 편지를 놓는다")
	await _shot("stand_run")
	view.playing.walk("stop")
	_check(await _until(func() -> bool: return view.playing.at == 2, 20.0), "둘째 물건에 편지를 놓는다")
	view.playing.walk("stop")
	_check(await _until(func() -> bool: return _main.sheet() is PlaySheet, 20.0), "푯말로 돌아오면 끝난다")
	var play: Dictionary = Stand.of(_state(), stand)
	if not _check(Stand.ready(play) and play["kind"] == "route" and play["mark"] >= 10 and play["mark"] < 600, "달린 시간이 기록으로 걸린다: %s" % [play]):
		return
	await _wait(0.4)
	await _press("아주 넉넉히")
	_check(Stand.of(_state(), stand)["ease"] == 2, "얼마나 봐줄지 고른다")
	await _click(_marked("act", "fill").get_global_rect().get_center())
	await _wait(0.3)
	var held: int = Stand.of(_state(), stand)["fuel"]
	_check(held > 0, "햇빛 연료를 상자에 담는다: %d" % held)
	await _shot("stand_hung")
	await _press("좋아요")
	await _wait(0.4)
	_check(_main.sheet() == null and view.playing.mode.is_empty(), "종이를 덮는다")

	# 놀러 온 이웃이 해 본다
	_check(await _until(func() -> bool: return view.guest.ready_to_talk(), 25.0), "이웃이 놀러 온다")
	_main.session.state()["home"]["guest"]["done"] = true
	_main.session.state()["home"]["guest_at"] = int(_state()["tick"]) + 900       # 다음 이웃은 한참 뒤에 온다
	view.guest.sync(_state())
	view.guest._play_wait = 1.0
	_check(await _until(func() -> bool: return Stand.of(_state(), stand)["tries"] == 1, 45.0), "부탁이 끝난 이웃이 푯말로 걸어가 놀이를 해 본다: %s" % [[view.guest._trying, view.guest._play_time, view.guest._play_wait, view.guest._goes, _session().home.stand_to_try(_state()), view.guest.person()["flat"], view.guest.person()["home"], view.guest.person()["called"], view.guest.person()["route"].size(), view.guest._held.call()]])
	var tried: Dictionary = Stand.of(_state(), stand)
	_check((tried["wins"] == 1) == (tried["fuel"] == 0), "이겼을 때만 상자의 연료를 받아 간다: %s" % [tried])
	await _shot("stand_tried")

	# 숨긴 별
	view.open_stand(stand)
	await _wait(0.4)
	await _press("다른 놀이 걸기")
	await _wait(0.3)
	await _click(_marked("kind", "stars").get_global_rect().get_center())
	await _wait(0.5)
	_check(view.playing.mode == "hide", "별을 숨기는 쪽지가 펴진다")
	for turn: int in range(3):
		view.walker.put(out.rotated(0.35 * turn - 0.35) * 82.0, out)
		await _wait(0.2)
		await _click(_marked("act", "do").get_global_rect().get_center())
		await _wait(0.2)
	_check(view.playing.spots.size() == 3, "별 셋을 숨긴다")
	await _press("다 숨겼어요")
	await _wait(0.5)
	play = Stand.of(_state(), stand)
	_check(play["kind"] == "stars" and play["mark"] == 3 and play["tries"] == 0 and _main.sheet() is PlaySheet, "숨긴 별 찾기가 걸린다: %s" % [play])
	await _shot("stand_stars")
	_main.close_sheet()
	view._play_on_foot("seek", stand, play["spots"])
	await _until(func() -> bool: return view.playing.mode == "seek", 5.0)
	await _wait(0.3)
	_check(_main.hud._hunt.visible and not _main.hud._hunt_link.visible, "온도계만 보이고 보물 지도는 없다")
	for turn: int in range(3):
		view.walker.put(out.rotated(0.35 * turn - 0.35) * 82.0, out)
		await _wait(0.4)
	_check(await _until(func() -> bool: return _main.sheet() is PlaySheet, 5.0) and not _main.hud._hunt.visible, "다 찾으면 푯말의 종이로 돌아온다")

	# 있는 놀이
	await _press("다른 놀이 걸기")
	await _wait(0.3)
	await _click(_marked("kind", "game").get_global_rect().get_center())
	await _wait(0.3)
	await _shot("stand_games")
	await _press("제기차기")
	_check(await _until(func() -> bool: return _main.sheet() is GameSheet, 6.0), "고른 놀이가 열린다")
	await _wait(1.0)
	var game: Control = _main.sheet()
	_check(not game._info.has("duo") and game.ground == Own.PLANET and view.stage != null, "혼자 하는 판이고, 중력은 내 행성을 따른다")
	await _shot("stand_game")
	game.finished.emit(2)
	await _wait(0.6)
	play = Stand.of(_state(), stand)
	_check(play["kind"] == "game" and play["of"] == "jegi" and play["mark"] == 2 and _main.sheet() is PlaySheet, "딴 별 수가 걸린다: %s" % [play])
	_check(garden.things[ids["tree"]]["node"].visible, "놀이가 끝나면 치웠던 물건이 돌아온다")
	await _key(KEY_ESCAPE)
	await _wait(0.4)

	# 방방
	var spot := Vector2.INF
	for step: int in range(60):
		var here := out.rotated(step * 0.1) * 46.0
		if garden.why_not("bouncer", here).is_empty():
			spot = here
			break
	_check(_main.session.dispatch({"type": "HOME_PUT", "kind": "bouncer", "at": garden.Home.pack(spot), "turn": 0})["ok"], "방방을 놓는다")
	await _wait(0.6)
	view.walker.put(spot - spot.normalized() * 8.0, spot.normalized())
	view.walker.walk_to(view.walker.mats[0]["way"])
	_check(await _until(func() -> bool: return view.walker.hero.is_hopping() and not view.walker.on_mat().is_empty(), 6.0), "방방에 걸어 올라서면 튀어 오른다")
	await _wait(0.35)
	await _shot("stand_bounce")
	view.walker.put(spot + spot.normalized() * 9.0, spot.normalized())
	await _wait(1.6)
	_check(not view.walker.hero.is_hopping(), "내려오면 멈춘다")

	# 친구의 행성에서 이겨 받은 연료
	var tank: int = _state()["ship"]["fuel"]
	Records.add_parcel(4)
	_main._load_parcels()
	await _wait(0.5)
	_check(_state()["ship"]["fuel"] == tank + 4 and Records.parcels() == 0, "친구에게서 받은 연료 꾸러미를 배에 싣는다")


## 지금 종이에서 표시(meta)가 같은 단추
func _marked(key: String, value: Variant) -> BaseButton:
	for node: Node in _main.sheet().find_children("*", "BaseButton", true, false):
		if node.has_meta(key) and is_same(node.get_meta(key), value) and node.is_visible_in_tree():
			return node
	_check(false, "표시가 %s=%s 인 단추 찾기" % [key, value])
	return Button.new()


## 물건의 가장자리 바로 곁에 선다
func _beside_thing(view: Node, id: int) -> void:
	var flat: Vector2 = view.garden.things[id]["flat"]
	var out := flat.normalized()
	view.walker.put(flat - out * (float(view.garden.Things.of(view.garden.things[id]["kind"])["room"]) * 0.1 + 1.6), out)
	view.walker.step_aside()


func _have_guest() -> void:
	_note("■ 손님과 부탁")
	_move(Schema.EARTH, true, func(state: Dictionary) -> void:
		state["slips"] = ["neighbour", "lost", "light"]
		state["world_seed"] = 11
		state["ship"]["fuel"] = 30
		state["colonies"].erase(Own.PLANET)
		state["bonds"] = {"sol.earth.moon": Schema.new_bond().merged({"points": 60, "greeted": [0, 1]}, true)}
		state["home"] = {"star": "yellow", "reach": 2, "tilt": 1, "moons": 1, "words": 312, "name": "", "since": 0, "fuel_at": 0, "next": 1}.merged(Schema.home_blank())
		state["home"]["book"] = {Schema.EARTH: 1})
	_move(Own.PLANET, true)
	await _landed()
	await _wait(0.6)
	var view: Node3D = _main.view
	var garden: Node3D = view.garden
	var way := _dry_field(view.world)
	var out := Vector2.from_angle(way)
	var side := Vector2.from_angle(way + PI * 0.5)
	_check(_state()["home"]["guest"].is_empty() and view.guest.pins(view.walker).is_empty(), "물건이 없으면 손님이 오지 않는다")
	for one: Array in [["laurel", out * 52.0], ["tree", out * 66.0 + side * 16.0], ["bell", out * 66.0 - side * 14.0]]:
		_check(garden.why_not(one[0], one[1]).is_empty() and _main.session.dispatch({"type": "HOME_PUT", "kind": one[0], "at": garden.Home.pack(one[1]), "turn": 0})["ok"], "물건을 놓는다: %s" % one[0])
	view.walker.put(out * 26.0, out)
	view.walker.step_aside()
	var came := await _until(func() -> bool: return view.guest._act == "come", 12.0)
	if not _check(came and _state()["home"]["guest"]["from"] == "sol.earth.moon", "셋을 놓으면 달의 이웃이 편지를 타고 온다"):
		return
	await _wait(1.2)
	_check(view.guest.person()["lift"] > 0.5 and view.guest.pins(view.walker).is_empty(), "내려오는 동안에는 말을 걸 수 없다")
	await _shot("guest_come")
	_check(await _until(func() -> bool: return view.guest.ready_to_talk(), 6.0), "손님이 땅에 내렸다")
	_check(_main.hud._goal.visible and _main.hud._goal.wish, "목표 쪽지가 손님의 부탁으로 바뀐다")
	await _click(_main.hud._goal.get_global_rect().get_center())
	_check(await _until(func() -> bool: return _main.sheet() is GuestSheet, 20.0), "쪽지를 누르면 손님에게 걸어가 말을 건다")
	var paper: Control = _main.sheet()
	if not paper is GuestSheet:
		return
	await _wait(1.6)
	await _shot("guest_wish")
	_check(_find("선물 받기", paper) == null and view.guest.heard, "아직 선물은 없다")
	await _press("꾸미러 가기", paper)
	await _wait(0.6)
	var shelf: Control = _main.sheet()
	_check(shelf is GardenSheet and garden.kind == "bench", "부탁한 긴 의자를 바로 든다")
	shelf.show_shelf()
	await _wait(0.3)
	var asked: Array = shelf.find_children("*", "Button", true, false).filter(func(card: Button) -> bool: return card.has_meta("asked")).map(func(card: Button) -> String: return card.get_meta("kind"))
	_check(asked == ["bench"], "부탁한 물건의 카드에만 우표가 붙는다: %s" % [asked])
	for tab: Node in shelf.find_children("*", "Button", true, false).filter(func(one: Button) -> bool: return one.has_meta("new")):
		var star: Control = tab.get_children().filter(func(one: Node) -> bool: return one is TextureRect)[0]
		_check((tab as Control).get_global_rect().grow(4.0 * (tab as Control).get_global_transform().get_scale().x).encloses(star.get_global_rect()), "새로 생긴 일의 별이 단추 안에 있어 옆 단추에 가리지 않는다: %s" % (tab as Button).text)
	await _shot("guest_mark")
	shelf.hold("bench")
	await _wait(0.2)
	# 멀리 놓아 본다. 우표는 남고, 그 카드로 놓아 둔 의자를 다시 든다
	for step: int in range(40):
		var astray := out.rotated(0.5 + step * 0.1) * (64.0 + step % 5 * 4.0)
		view.walker.put(astray, -astray)
		await _wait(0.2)
		if garden.problem.is_empty() and garden.flat.distance_to(out * 52.0) > 24.0:
			break
	_check(_plain(shelf._tell.text).contains("곁으로더가까이") or Say.tongue != "ko", "드는 동안 얼마나 가까이 가야 하는지 알려 준다: %s" % shelf._tell.text)
	await _shot("guest_astray")
	await _press("놓기", shelf) if Touch.on else await _key(KEY_F)
	await _wait(0.6)
	var strayed: int = _state()["home"]["things"][-1]["id"]
	var card: Array = shelf.find_children("*", "Button", true, false).filter(func(one: Button) -> bool: return one.has_meta("asked"))
	_check(not view.guest.met() and card.size() == 1 and card[0].get_meta("kind") == "bench", "멀리 놓으면 부탁은 그대로고 우표도 그 카드에 남는다")
	var scolded: String = shelf._strayed
	_check(not scolded.is_empty() and scolded in _slips(), "얼마나 떨어졌는지 알려 준다: %s" % scolded)
	await _shot("guest_again")
	if card.is_empty():
		return
	await _tap_cell(card[0])
	await _wait(0.4)
	_check(garden.kind == "bench" and garden.moving == strayed and _find("새로 하나 더 놓기", shelf) != null, "카드를 누르면 놓아 둔 의자를 다시 든다")
	_check(not scolded in str(_slips()) + str(_main._late_toasts), "다시 들면 앞의 거리 안내는 사라진다: %s" % [_slips()])
	_check(garden.mate >= 0 and garden.things[garden.mate]["kind"] == "laurel" and view._pins._tags.has("mate"), "어느 것 곁으로 갈지 땅 위에 이름표가 뜬다")
	if view._pins._tags.has("mate"):
		var tag: Control = view._pins._tags["mate"]
		_check(tag.is_visible_in_tree() and not tag.get_global_rect().intersects(_main.sheet().panel.get_global_rect()), "그 이름표가 아래 종이에 가리지 않는다")
	await _shot("guest_fetch")
	for step: int in range(40):                      # 계수나무 둘레를 돌며 바로 곁에 놓을 자리를 찾는다
		var from := out.rotated(step * 0.7) * (22.0 + step % 4)
		view.walker.put(out * 52.0 + from, -from)
		await _wait(0.2)
		if garden.problem.is_empty() and garden.flat.distance_to(out * 52.0) < 13.0:
			break
	await _press("놓기", shelf) if Touch.on else await _key(KEY_F)
	await _wait(0.8)
	if not _check(view.guest.met(), "계수나무 곁에 의자를 놓자 부탁이 이루어졌다: %s, 손 %s %s, 놓인 것 %s" % [garden.problem, garden.kind, garden.flat - out * 52.0, _state()["home"]["things"]]):
		return
	var bench: int = _state()["home"]["things"][-1]["id"]
	_check(bench == strayed and _state()["home"]["things"].size() == 4, "의자를 하나 더 놓지 않고 옮겼다")
	_check(_main.hud._goal._ready_to_go and _state()["home"]["stock"].is_empty(), "쪽지에 다 됐다고 적힌다")
	await _shot("guest_show")
	await _press("손님에게 보여 주기", shelf) if Touch.on else await _key(KEY_F)
	_check(await _until(func() -> bool: return _main.sheet() is GuestSheet, 20.0), "놓자마자 손님에게 보여 주러 간다")
	paper = _main.sheet()
	await _wait(1.4)
	await _shot("guest_gift")
	var fuel: int = _state()["ship"]["fuel"]
	await _press("선물 받기", paper)
	await _wait(1.0)
	var home: Dictionary = _state()["home"]
	_check(home["stock"].size() == 2 and home["book"]["sol.earth.moon"] == 1 and _state()["ship"]["fuel"] > fuel, "재료와 연료를 받고 방명록에 적힌다: %s" % [home["stock"]])
	await _shot("guest_thanks")
	await _press("재미있게 놀다 가요", paper)
	_check(await _until(func() -> bool: return view.guest.seat() == bench, 25.0), "손님이 의자에 앉는다")
	_check(not _main.hud._goal.wish, "쪽지는 다시 여행 목표를 가리킨다")

	# 곁에 앉았다가 일어난다
	var stands: Dictionary = garden.things[bench]
	var apart: Vector2 = (stands["flat"] - out * 52.0).normalized()
	view.walker.put(stands["flat"] + apart * 7.0, -apart)
	await _wait(0.5)
	_check(view._use.get("kind", "") == "thing" and view._use.get("index", -1) == bench, "의자에 앉아 보라고 알려 준다: %s" % [view._use])
	await _press_use()
	await _wait(0.9)
	_check(_main.sheet() is SeatSheet and view.resting == bench and is_equal_approx(view.walker.hero.seated, 1.0), "손님 곁에 나란히 앉는다")
	await _shot("guest_seat")
	var looked: Vector3 = view.walker.ahead
	await _drag(Vector2(960, 300), Vector2(260, 0))
	await _wait(0.3)
	_check(view.walker.ahead.angle_to(looked) > 0.1 and _main.sheet() is SeatSheet, "앉은 채로 끌어서 둘러본다")
	await _press("일어나기")
	await _wait(0.5)
	_check(_main.sheet() == null and view.resting < 0 and view.walker.hero.seated == 0.0 and view.walker.flat().distance_to(stands["flat"]) > 3.0, "일어나서 의자 앞에 선다")

	# 다음 손님이 오면 앞의 손님은 돌아간다
	_main.session.state()["home"]["guest_at"] = 0
	_check(await _until(func() -> bool: return view.guest._act == "leave", 8.0), "다음 이웃이 올 때가 되면 달의 이웃이 손을 흔들고 올라간다")
	_check(await _until(func() -> bool: return view.guest._act == "come", 6.0) and _state()["home"]["guest"]["from"] == Schema.EARTH, "이어서 지구의 이웃이 내려온다")
	await _until(func() -> bool: return view.guest.ready_to_talk(), 6.0)
	view.see_guest()
	_check(await _until(func() -> bool: return _main.sheet() is GuestSheet, 20.0), "새 손님과 이야기한다")
	await _wait(0.6)
	await _press("다음에 들어줄게요")
	_check(await _until(func() -> bool: return view.guest._act.is_empty(), 8.0) and _state()["home"]["guest"].is_empty(), "다음에 들어주기로 하면 손님이 돌아간다")

	# 방명록
	view.walker.put(out * 40.0 + side * 24.0, out)
	view.decorate()
	_main.sheet().hold("guestbook")
	await _wait(0.4)
	await _near_free(garden, view)
	await _press("놓기", _main.sheet()) if Touch.on else await _key(KEY_F)
	await _wait(0.6)
	var book: Dictionary = _state()["home"]["things"][-1]
	_check(book["kind"] == "guestbook", "방명록을 놓는다")
	await _key(KEY_ESCAPE)
	await _wait(0.4)
	view.use_thing(book["id"])
	await _wait(0.8)
	_check(_main.sheet() is VisitorsSheet, "방명록을 편다")
	await _shot("guest_book")
	await _key(KEY_ESCAPE)
	await _wait(0.4)
	_check(_main.sheet() == null, "방명록을 덮는다")


## 눈앞의 것을 쓴다: 글쇠 F, 손가락이면 알림을 누른다
func _press_use() -> void:
	if Touch.on:
		await _click(_main.hud._prompt.get_global_rect().get_center())
	else:
		await _key(KEY_F)


## 바뀐 선만 다시 셈해 놓은 모습이, 모두 걷고 처음부터 놓은 모습과 같은가
func _same_afresh(garden: Node3D) -> bool:
	var now: int = garden.laid.print_of()
	garden.laid.sync([], [])
	garden.shape = ""
	garden.sync(_state(), false)
	return garden.laid.print_of() == now


## 선을 그어 볼 만한 들이 펼쳐진 쪽. 강과 언덕의 자리는 여행마다 다르다. 없으면 -1
func _dry_field(world: Node3D) -> float:
	for step: int in range(48):
		var way := step * TAU / 48.0
		var good := true
		for ahead: int in range(26, 80, 5):
			for side: int in range(-22, 23, 5):
				var flat := Vector2.from_angle(way) * ahead + Vector2.from_angle(way + PI * 0.5) * side
				if world.is_wet(flat) or absf(world.height_at(flat.x, flat.y)) > 5.0 or [world.wheel, world.mat, world.landmark].any(func(at: Vector2) -> bool: return at != Vector2.INF and at.distance_to(flat) < 13.0):
					good = false
		if good:
			return way
	return -1.0


func _pen_card(shelf: Control, kind: String) -> Control:
	for button: Node in shelf.find_children("*", "BaseButton", true, false):
		if button.has_meta("pen") and button.get_meta("pen") == kind:
			return button
	return null


## 땅의 한 점이 보이는 화면의 자리
func _on_screen(view: Node3D, flat: Vector2) -> Vector2:
	return view.walker.camera.unproject_position(PlanetMap.normal_at(flat.x, flat.y) * (PlanetMap.radius + view.world.height_at(flat.x, flat.y)))


## 땅의 점들을 마우스나 손가락으로 이어 긋는다
func _ink(view: Node3D, flats: Array) -> void:
	await _steady(view.walker.camera)
	var last := _on_screen(view, flats[0])
	if Touch.on:
		await _finger(1, last, true)
	else:
		_mouse(last)
		await get_tree().process_frame
		_mouse(last, MOUSE_BUTTON_LEFT, true)
	for index: int in range(1, flats.size()):
		for step: int in range(1, 11):
			var at := _on_screen(view, (flats[index - 1] as Vector2).lerp(flats[index], step / 10.0))
			if Touch.on:
				_slide_finger(1, at, at - last)
			else:
				_mouse(at, MOUSE_BUTTON_NONE, false, at - last, MOUSE_BUTTON_MASK_LEFT)
			last = at
			await get_tree().process_frame
	if Touch.on:
		await _finger(1, last, false)
	else:
		_mouse(last, MOUSE_BUTTON_LEFT, false)
		await get_tree().process_frame


func _slide_finger(number: int, at: Vector2, by: Vector2) -> void:
	var move := InputEventScreenDrag.new()
	move.index = number
	move.position = get_viewport().get_final_transform() * at
	move.relative = get_viewport().get_final_transform().basis_xform(by)
	Input.parse_input_event(move)


## 두 손가락을 나란히 끈다
func _two_fingers(at: Vector2, by: Vector2) -> void:
	var apart := Vector2(0, 170)
	await _finger(1, at, true)
	await _finger(2, at + apart, true)
	for step: int in range(1, 13):
		for number: int in [1, 2]:
			_slide_finger(number, at + by * step / 12.0 + (apart if number == 2 else Vector2.ZERO), by / 12.0)
		await get_tree().process_frame
	await _finger(2, at + by + apart, false)
	await _finger(1, at + by, false)


## 지구에서 국장님의 쪽지를 받고 "내 별 만들기"를 누른다
func _slip_of_mine() -> Control:
	_move(Schema.EARTH, true, func(state: Dictionary) -> void:
		state["mail"] = 4
		state["slips"] = ["neighbour", "lost", "light"]
		state["home"] = {}
		state["discovered"].erase(Own.PLANET)
		state["ship"]["fuel"] = 60)
	await _landed()
	_check(await _until(func() -> bool: return _find("내 별 만들기") != null, 14.0), "국장님이 이름 없는 별을 알려 준다")
	await _wait(0.4)
	await _shot("mine_slip")
	await _press("내 별 만들기")
	await _wait(0.9)
	return _main.sheet()


## 아직 아무와도 인사하지 않은 마을에서 별길로 먼저 가면, 달리기 전에 인사부터 한다.
## 달리기를 마치고 별까지 받은 뒤에야 인사부터 하라고 해서 연료가 늘지 않았다(2027-01-01, 아홉 번째 심사)
func _road_first() -> void:
	_note("■ 인사하기 전의 별길")
	for by: String in ["door", "tag"]:
		_move(Schema.MOON, true, func(state: Dictionary) -> void:
			state["mail"] = 0
			state["slips"] = ["neighbour", "lost", "light", "home"]
			state["bonds"].erase(Schema.MOON)
			state["lost"] = Schema.new_lost()
			state["ship"]["fuel"] = 20)
		await _landed()
		await _wait(0.6)
		var view: Node3D = _main.view
		var had: Dictionary = _state()["bonds"].duplicate(true)
		if by == "door":
			var way: Vector3 = PlanetMap.normal_at(view.world.road_door.x, view.world.road_door.y)
			_check(await _walk_to(way, view.ROAD_REACH - 1.5, 40.0), "별길 문 앞까지 걸어간다")
			view.walker.stop()
			await _wait(0.5)
			_check(view._use.get("kind", "") == "road" and "인사" in str(view._use.get("words", "")) or Say.tongue != "ko", "문 앞에는 달리기 대신 인사하기가 적힌다: %s" % view._use.get("words", ""))
			await _shot("road_first")
			await _press_use()
		else:
			view._walk_to_pin("road")
		_check(await _until(func() -> bool: return _main.sheet() is TalkSheet, 40.0), "이웃에게 걸어가 인사부터 한다(%s)" % by)
		await _wait(1.0)
		_check(_main.sheet() is TalkSheet and _main.sheet()._page == "first" and _state()["bonds"] == had and int(_state()["ship"]["fuel"]) == 20, "달리기 전이라 별도 연료도 그대로다")
		_check(not Say.t("먼저 이웃과 인사해요. 그러면 함께 놀 수 있어요.") in _slips(), "인사하러 오면 안내 쪽지는 물러난다")
		if by == "tag" or not _main.sheet() is TalkSheet:
			_main.close_sheet()
			await _wait(0.5)
			continue
		var talk: Control = _main.sheet()
		await _press("손 흔들기", talk)
		await _wait(1.0)
		await _press("이야기 나누기", talk)
		await _wait(0.8)
		_main.close_sheet()
		await _wait(0.6)
		_check(Schema.bond_of(_state(), Schema.MOON)["greeted"].size() == 1, "인사했다")
		view.open_road()
		await _wait(1.0)
		if _check(_main.sheet() != null and _main.sheet().has_method("start_play"), "인사한 다음에는 별길이 열린다"):
			var fuel := int(_state()["ship"]["fuel"])
			await _play_out("road_run")
			_check(int(_state()["ship"]["fuel"]) > fuel, "달린 만큼 연료가 는다(%d → %d)" % [fuel, int(_state()["ship"]["fuel"])])
		# 땅에서 할 일 종이를 누르면 편지를 받을 이웃에게 간다
		await _wait(0.6)
		if _main.hud._task_tag.is_visible_in_tree():
			var wanted: int = view._wanted()
			await _click(_main.hud._task_tag.get_global_rect().get_center())
			_check(await _until(func() -> bool: return _main.sheet() is TalkSheet and _main.sheet()._index == wanted, 40.0), "할 일 종이를 누르면 편지를 받을 이웃에게 간다")
			_main.close_sheet()
			await _wait(0.5)


## 별 모으기: 저어서 모으고, 켜고, 행성이 뭉치는 것까지 본다. 건너뛰었다가 다시 모으러 오기도 한다
func _birth() -> void:
	_note("■ 별 모으기")
	var sheet := await _slip_of_mine()
	if not _check(sheet is StarBirth and sheet.phase == "gather", "먼지 구름이 펼쳐진다"):
		return
	await _shot("mine_dust")
	_check(_find("별 켜기", sheet) == null and _find("모으지 않고 고르기", sheet) != null, "아직은 켤 수 없고 건너뛸 수는 있다")
	await _press("모으지 않고 고르기", sheet)
	await _wait(0.6)
	sheet = _main.sheet()
	_check(sheet is HomeSheet and sheet.page == "star", "건너뛰면 별을 고르는 종이다")
	await _press("먼지를 모아 별 켜기", sheet)
	await _wait(0.6)
	sheet = _main.sheet()
	if not _check(sheet is StarBirth, "다시 먼지부터 모은다"):
		return
	if not Touch.on:                       # 글쇠로도 저을 수 있다
		await _hold(KEY_D, 0.8)
		await _hold(KEY_A, 1.2)
		_check(sheet._dust._felt.duplicate().size() > 0 and Array(sheet._dust._felt).max() > 0.2, "글쇠로 저으면 먼지가 밀린다")
	var spent := await _swirl(sheet, func() -> bool: return _find("별 켜기", sheet) != null)
	_check(_find("별 켜기", sheet) != null, "몇 초 저으면 별을 켤 수 있다 (%.1f초)" % spent)
	await _shot("mine_ember")
	if not Touch.on:                       # 화살표와 게임패드의 막대로 젓는 동안 초점이 건너뛰기로 옮겨 가면 안 된다
		await _key(KEY_DOWN)
		await _key(KEY_RIGHT)
		_check(get_viewport().gui_get_focus_owner() == _find("별 켜기", sheet), "젓는 글쇠를 눌러도 '별 켜기'에 머문다")
	var kind: String = Own.star_of(sheet._dust.heap)
	await _press("별 켜기", sheet)
	_check(sheet.phase == "light" and sheet.star == kind, "모은 만큼의 별이 켜진다: %s" % kind)
	await _wait(1.5)
	await _shot("mine_lit")
	_check(await _until(func() -> bool: return _find("행성 빚기", sheet) != null, 6.0), "행성이 태어난다")
	_check(await _until(func() -> bool: return sheet.phase == "done", 9.0), "남은 먼지가 모두 행성이 된다")
	await _press("행성 빚기", sheet)
	await _wait(0.6)
	sheet = _main.sheet()
	if not _check(sheet is HomeSheet and sheet.page == "reach" and sheet.draft["star"] == kind, "켠 별을 가지고 행성을 빚는 종이로 넘어간다"):
		return
	await _press("이전", sheet)
	_check(sheet.page == "star", "별도 다시 고를 수 있다")
	_check(_state()["home"].is_empty(), "이름을 정하기 전에는 아무것도 정해지지 않는다")
	_main.close_sheet()
	await _wait(0.4)
	# 미뤄 둔 별은 태양계 지도의 가장자리에 걸려 있다
	await _key(KEY_M)
	await _wait(1.4)
	_main.view.go_stop(1)
	await _wait(1.4)
	await _shot("mine_waits")
	var hung: Array = _main.view.labels._shown.filter(func(one: Dictionary) -> bool: return one["key"] == Own.PLANET)
	var tag: Vector2 = hung[0]["box"].get_center() if not hung.is_empty() else Vector2.INF
	if _check(not _main.view._is_deep and get_viewport().get_visible_rect().has_point(tag), "나중으로 미룬 별이 태양계 지도에서도 보인다: %s" % tag):
		await _click(tag)
		await _wait(1.2)
		_check(_main.view.pick == Own.PLANET and _find("내 별로 만들기") != null, "누르면 내 별로 만들 수 있다")
		await _shot("mine_found")
	_main.close_map()
	await _wait(0.6)


## 진짜 마우스나 손가락으로 구름 위를 크게 젓는다. 걸린 시간을 준다
func _swirl(sheet: Control, enough: Callable) -> float:
	var middle := Vector2(get_viewport().get_visible_rect().size) * Vector2(0.5, 0.4)
	var last := middle
	var spent := 0.0
	var angle := 0.0
	if Touch.on:
		await _finger(0, middle, true)
	while spent < 45.0 and not enough.call() and is_instance_valid(sheet):
		var delta := await _frame()
		spent += delta
		angle += delta * 2.0
		var at := middle + Vector2(cos(angle) * 430.0, sin(angle) * 230.0) * (0.55 + 0.45 * sin(angle * 0.31))
		if Touch.on:
			var move := InputEventScreenDrag.new()
			move.position = get_viewport().get_final_transform() * at
			move.relative = get_viewport().get_final_transform().basis_xform(at - last)
			Input.parse_input_event(move)
		else:
			_mouse(at, MOUSE_BUTTON_NONE, false, at - last)
		last = at
	if Touch.on:
		await _finger(0, last, false)
	await get_tree().process_frame
	return spent


func _pick_home(sheet: Control, value: Variant) -> void:
	for button: Node in sheet.find_children("*", "BaseButton", true, false):
		if button.has_meta("pick") and typeof(button.get_meta("pick")) == typeof(value) and button.get_meta("pick") == value and (button as Control).is_visible_in_tree():
			await _tap_cell(button)
			return
	_check(false, "고를 것 찾기: %s" % value)


func _thing_card(shelf: Control, kind: String) -> Control:
	for button: Node in shelf.find_children("*", "BaseButton", true, false):
		if button.has_meta("kind") and button.get_meta("kind") == kind:
			return button
	return null


## 들고 있는 물건을 놓을 수 있을 때까지 조금씩 자리를 옮긴다. 언덕과 물의 자리는 여행마다 같지만 별마다 다르다.
func _near_free(garden: Node3D, view: Node3D) -> void:
	for step: int in range(24):
		await _wait(0.15)
		if garden.problem.is_empty():
			return
		view.walker.put(Vector2.from_angle(step * 0.8) * 50.0, Vector2.from_angle(step * 0.8 + 1.2))


func _ground_for(view: Node3D, garden: Node3D) -> Vector2:
	await _steady(view.walker.camera)
	for y: int in range(300, 640, 60):
		for x: int in range(400, 1520, 110):
			var hit: Vector3 = view._ground_under(Vector2(x, y))
			if hit == Vector3.INF or view.walker.distance_to(hit.normalized()) < 8.0 or not view._pins.key_at(Vector2(x, y)).is_empty():
				continue
			var at := PlanetMap.from_sphere(hit)
			if garden.why_not(garden.kind, at, garden.turn).is_empty() and garden.things.values().all(func(one: Dictionary) -> bool: return at.distance_to(one["flat"]) > 14.0):
				return Vector2(x, y)
	return Vector2.INF


func _lost() -> void:
	_note("■ 주소가 지워진 편지")
	var greet := func(state: Dictionary) -> void:
		for place: String in ["sol.earth.moon", "sol.mars", "sol.venus"]:
			var bond := Schema.new_bond()
			bond.merge({"greeted": range(_session().balance.folk_count(place)), "plays": 1}, true)
			state["bonds"][place] = bond
			if place not in state["discovered"]:
				state["discovered"].append(place)
	_move(Schema.EARTH, true, func(state: Dictionary) -> void:
		greet.call(state)
		state["mail"] = 4
		state["slips"] = []
		state["lost"] = Schema.new_lost())
	await _landed()
	_check(await _until(func() -> bool: return _find("편지 살펴보기") != null, 14.0), "국장님이 지워진 편지를 맡아 달라는 쪽지를 보낸다")
	await _wait(0.4)
	await _shot("lost_slip")
	await _press("편지 살펴보기")
	await _wait(1.0)
	var held: String = _state()["lost"]["held"]
	if not _check(not held.is_empty(), "지워진 편지를 맡았다"):
		return
	var to: String = LostMail.of(held)["to"]
	await _shot("lost_letter")
	await _tap_cell(_main.sheet()._cards[to])
	await _wait(0.4)
	await _press("지도에서 찾아가기")
	await _wait(1.0)
	_check(_main.map_open(), "지도에서 고른 이웃을 보여 준다")
	# 위의 할 일과 아래의 단추가 서로 다른 곳을 말하지 않는다. 할 일 종이를 누르면 배달할 곳으로 돌아간다
	var mailed: String = _session().bond.delivery(_state())["to"]
	_check(_main.view.pick == to and _main.hud._task_key.begins_with("lost_pick"), "봉투를 보여 줄 곳을 고르는 동안에는 할 일도 그것을 말한다: %s" % _main.hud._task_title.text)
	await _shot("lost_map")
	await _click(_main.hud._task_tag.get_global_rect().get_center())
	await _wait(1.0)
	_check(_main.view.pick in [mailed, _session().navigation.stopover(_state())] and _main.hud._task_key.begins_with("go:"), "할 일 종이를 누르면 배달할 곳을 고른다: %s" % _main.view.pick)
	_main.close_map()
	await _wait(0.4)
	for place: String in [["sol.mars", "sol.venus"][int(to == "sol.mars")], to]:
		_move(place, true)
		await _landed()
		_check(_main.hud._task_key.begins_with("lost_here"), "봉투를 들고 아는 마을에 내리면 그것부터 보여 주자고 한다: %s" % _main.hud._task_title.text)
		_check(await _walk_to_neighbour(0, 11.0, 30.0), "%s 이웃 앞까지 걸어간다" % place)
		await _wait(0.3)
		await _key(KEY_F)
		await _wait(1.0)
		await _press("지워진 봉투 보여 주기")
		await _wait(1.8)
		var found: bool = held in _state()["lost"]["done"]
		_check(found == (place == to), "받는 이가 %s" % ("맞다" if place == to else "아니다"))
		await _shot("lost_right" if place == to else "lost_wrong")
		if place == to:
			var sheet: Control = _main.sheet()
			var room: float = sheet.panel.global_position.y / sheet.get_viewport_rect().size.y
			_check(room >= _main.view.walker.TALK_LONG, "소인이 찍힐 때 둘이 기뻐 뛸 자리가 있다(위쪽 %.1f%%)" % (room * 100.0))
			await _press("편지 읽어 주기")
			await _wait(0.8)
			await _press("답장 받기")
			await _wait(0.8)
			await _shot("lost_reply")
			await _press("답장 챙기기")
			await _wait(0.4)
		else:
			_check(_reads("이곳의 그림과 글자"), "그곳의 그림과 글자를 보여 준다")
		_main.close_sheet()
		await _wait(0.4)
		_check(not _main.hud._task_key.is_empty() and not _main.hud._task_key.begins_with("lost_here"), "보여 준 다음 종이를 덮으면 떠날 곳을 다시 적는다: %s" % _main.hud._task_title.text)          # 휴대폰에서는 이야기하는 동안 할 일 종이를 숨겨 두고, 덮을 때 새로 적는다
	_move(Schema.EARTH, true)
	await _landed()
	_check(await _walk_to(_main.view.world.rack_at.origin.normalized(), 5.0, 40.0), "우체국 옆 분류대까지 걸어간다")
	await _wait(0.4)
	if Touch.on:
		_main.view._walk_to_pin("rack")          # 손가락으로 분류대를 누른 것처럼
	else:
		await _key(KEY_F)
	_check(await _until(func() -> bool: return int(_state()["lost"]["shelf"]) == 1, 3.0), "찾은 봉투를 분류대에 꽂는다")
	await _wait(1.6)
	await _shot("lost_rack")
	await _wait(_main.view.OFFER_WAIT)
	_check(not _main.overlay_open(), "분류대 앞에 서 있는 동안에는 국장님의 쪽지가 끼어들지 않는다")
	_main.view.use()
	await _wait(1.0)
	await _shot("lost_shelf")
	_check(_reads("오는 길에 주소가 지워진 편지들이에요. 하나를 꺼내 주인을 찾아 줘요."), "분류대에서 다음 편지를 고른다")
	_main.close_sheet()
	await _wait(0.4)


## 마지막 편지를 국장님께 전하면 이웃들의 그림이 가득한 첫 봉투가 돌아온다. 우표첩에서 다시 꺼내 볼 수 있다.
func _come_home() -> void:
	_note("■ 첫 편지가 돌아오는 날")
	var last: int = _session().worlds.delivery_count() - 1
	_move(Schema.EARTH, true, func(state: Dictionary) -> void:
		var bond := Schema.new_bond()
		bond.merge({"greeted": range(_session().balance.folk_count(Schema.EARTH)), "plays": 1}, true)
		state["bonds"][Schema.EARTH] = bond
		state["mail"] = last
		state["mark"] = "hands")
	var view: Node = _main.view
	await _landed()
	var who: int = view.folk.find(_session().worlds.delivery(last)["to_name"])
	_check(await _walk_to_neighbour(who, 11.0, 24.0), "국장님 앞까지 걸어간다")
	await _wait(0.3)
	var use: Dictionary = view._use.duplicate()
	await _key(KEY_F)
	await _wait(1.0)
	var met: Control = _main.sheet()
	_check(met != null and met.get("_index") == who, "국장님과 마주한다(누르기 전 %s, 다음 %s, 방 안 %s, 창이 앞에 있음 %s)" % [use, met, view.doors.inside, get_window().has_focus()])
	await _press("편지 건네기")
	await _wait(0.6)
	await _press("답장 받기")
	await _wait(0.6)
	_check(int(_state()["mail"]) == last + 1, "마지막 편지를 전했다")
	await _press("돌아온 봉투 열기")
	await _wait(1.2)
	var story: Control = _main.sheet()
	if not _check(story != null and story.has_method("hurry"), "서윤의 봉투가 돌아온다"):
		return
	await _shot("home_front")
	for beat: int in range(90):
		if story.done():
			break
		if beat % 2 == 0:
			await _click(Vector2(960, 420))
		else:
			await _key(KEY_SPACE)
		if beat == 24:
			await _shot("home_back")
	# 번역은 두 줄이 한 문장이다. 뒷줄만 따로 옮기면 검사 자체가 빠진 글을 만든다.
	var last_words := Say.tight(Say.t("할머니가 잊어버린 소원을\n이렇게 많은 별이 기억하고 있었어요."))
	_check(story.done() and story._words.is_visible_in_tree() and story._words.text == last_words, "눌러서 끝까지 읽고 마지막 두 줄을 모두 본다")
	await _wait(1.6)
	await _shot("home_picture")
	await _press("마음껏 여행하기")
	await _wait(0.6)
	_check(_main.sheet() == null and _session().missions.current(_state()).is_empty(), "덮으면 자유롭게 다닌다")
	await _key(KEY_B)
	await _wait(0.8)
	await _press("서윤의 봉투 보기")
	await _wait(0.8)
	await _shot("home_envelope")
	_check(_envelope_visible(), "모든 편지를 보낸 뒤에도 봉투와 세 단추가 보인다")
	await _press("앞면 보기")
	await _wait(0.4)
	_check(_find("뒷면 보기") != null and _find("봉투가 돌아간 날 다시 보기") != null, "봉투의 앞뒤를 보고 그날을 다시 볼 수 있다")
	await _key(KEY_ESCAPE)
	await _wait(0.5)
	var saved: Dictionary = _session().router.snapshot()
	var earlier := saved.duplicate(true)
	earlier["mail"] = 2
	earlier["mark"] = ""
	if _check(_session().router.restore(earlier), "그림을 미루고 두 통을 전했을 때"):
		await _late_envelope()
		if _main.sheet() != null:
			_main.close_sheet()
		_check(_session().router.restore(saved), "마지막 편지를 보낸 여행으로 돌아간다")


## 자동으로 굴려서 단추를 찾기 전에, 처음 보이는 그대로 잰다.
func _envelope_visible() -> bool:
	var page: Control = _main.sheet()
	if page == null or not page.has_method("setup_envelope"):
		return false
	var area := get_viewport().get_visible_rect().intersection(page.panel.get_global_rect())
	if is_instance_valid(page._scroll):
		area = area.intersection(page._scroll.get_global_rect())
	for part: Control in [page._holder, page._words, page._acts]:
		if not part.is_visible_in_tree() or not area.grow(1.0).encloses(part.get_global_rect()):
			return false
	return true


func _late_envelope() -> void:
	await _key(KEY_B)
	await _wait(0.8)
	await _press("봉투에 그림 그리기")
	await _wait(0.8)
	var page: Control = _main.sheet()
	if not _check(page != null and page.has_method("setup_envelope"), "우표첩에서 미룬 그림을 고른다"):
		return
	var old: String = page.subheading.text
	await _shot("envelope_pick")
	_check(_envelope_visible(), "봉투와 설명과 세 그림이 굴리지 않아도 보인다")
	await _press("토끼 두 마리", page)
	await _wait(0.6)
	if not _check(_state()["mark"] == "rabbits" and _main.sheet() == page, "그 자리에서 토끼 두 마리를 그렸다"):
		return
	_check(page.subheading.text != old and "2" in page.subheading.text, "닫지 않아도 방금 보탠 그림까지 두 장을 센다")
	_check(_envelope_visible(), "고른 뒤에도 앞면 보기와 우표첩이 보인다")
	await _shot("envelope_picked")
	await _press("앞면 보기", page)
	await _wait(0.5)
	_check(_find("뒷면 보기", page) != null and _envelope_visible(), "서윤의 그림에서도 뒤집는 단추가 보인다")


func _send_pad(device: int, button: JoyButton, down: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.device = device
	event.button_index = button
	event.pressed = down
	Input.parse_input_event(event)


func _pad(device: int, button: JoyButton) -> void:
	for down: bool in [true, false]:
		_send_pad(device, button, down)
		for _frame_: int in range(3):
			await get_tree().process_frame


func _tilt(device: int, push: Vector2) -> void:
	for axis: Array in [[JOY_AXIS_LEFT_X, push.x], [JOY_AXIS_LEFT_Y, push.y]]:
		var event := InputEventJoypadMotion.new()
		event.device = device
		event.axis = axis[0]
		event.axis_value = axis[1]
		Input.parse_input_event(event)
	for _frame_: int in range(3):
		await get_tree().process_frame


func _finger(number: int, at: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = number
	event.position = get_viewport().get_final_transform() * at
	event.pressed = down
	Input.parse_input_event(event)
	for _frame_: int in range(3):
		await get_tree().process_frame


func _play_two(game: String, start: bool = true) -> Control:
	# 방을 열면 앞 화면이 사라진다. 기다리는 함수에 그림 자체를 남기지 않는다.
	var before: int = _main.view.get_instance_id()
	_main.enter_room({"heroes": ["haru", "kkomul"], "seed": 11, "game": game})
	_check(await _until(func() -> bool:
		return is_instance_valid(_main.view) and _main.view.get_instance_id() != before and is_instance_valid(_main.sheet()) and _main.sheet().get("phase") == "intro"
	, 8.0), "두 사람이 고른 놀이의 첫 종이가 열렸다(%s)" % game)
	await _wait(0.8)
	var sheet: Control = _main.sheet()
	if start:
		sheet.start_play()
		await _until(func() -> bool: return sheet.phase == "play", 6.0)
	return sheet


## 화면에 보이는 엄지 단추들. [자리, 단추]
func _thumbs_of(sheet: Control) -> Array:
	if sheet._thumbs == null or not sheet._thumbs.is_visible_in_tree():
		return []
	return sheet._thumbs._parts.filter(func(made: Control) -> bool: return made.is_visible_in_tree()).map(func(made: Control) -> Array: return [made.get_meta("who"), made])


## 한 기기에 둘이 앉아 한 사람은 화면(컴퓨터에서는 글쇠판)으로, 한 사람은 게임패드로 한다. 진짜 게임패드 대신 같은 소식을 보낸다.
func _pads() -> void:
	const PAD := 5
	_note("■ 한 사람은 게임패드로")
	_note("  검사 전 Godot이 보고 있는 게임패드 %d개. 아래 입력은 검사에서 보낸다." % Input.get_connected_joypads().size())
	_main.show_title()
	await _wait(1.2)
	var first := get_viewport().gui_get_focus_owner()
	await _pad(PAD, JOY_BUTTON_DPAD_DOWN)
	var next := get_viewport().gui_get_focus_owner()
	_check(first != null and next != null and next != first, "게임패드로 다음 단추로 옮겨 간다")
	_main.open_together("here")
	await _wait(0.8)
	await _shot("pads_before")
	var paper: Control = _main.sheet()
	await _pad(PAD, JOY_BUTTON_A)
	_check(_main.sheet() == paper, "게임패드를 처음 만지면 자리만 맡고, 종이의 단추는 누르지 않는다")
	_check(Seats.by_pad(1) and not Seats.by_pad(0), "게임패드를 만지면 오른쪽 자리를 맡는다")
	_check(_reads("게임패드"), "같이 놀기 종이에 게임패드라고 적힌다")
	await _shot("pads_seated")
	var sheet := await _play_two("tops", false)
	await _shot("pads_intro")
	await _pad(PAD, JOY_BUTTON_A)
	_check(sheet.phase != "intro", "게임패드로 시작하기를 누른다")
	if sheet.phase == "intro":
		sheet.start_play()
	await _until(func() -> bool: return sheet.phase == "play", 6.0)
	await _shot("pads_tops")
	# 둘이 한꺼번에: 왼쪽은 화면의 막대나 D, 오른쪽은 게임패드의 막대
	var seen := _thumbs_of(sheet)
	if Touch.on:
		_check(seen.size() == 2 and seen.all(func(one: Array) -> bool: return one[0] == 0), "화면에는 손가락으로 하는 사람의 단추만 남는다")
		var pad: Control = seen[0][1]
		await _finger(1, pad.home() + Vector2(Touch.mm(7.0), 0), true)
	else:
		_send_key(KEY_D, true)
	await _tilt(PAD, Vector2(-1, 0))
	_check(sheet.held_by[0].has("right") and sheet.held_by[1].has("left"), "두 사람이 한꺼번에 서로 다른 쪽으로 움직인다")
	_check(not Touch.on or _thumbs_of(sheet).size() == 2, "한 사람이 게임패드를 써도 옆 사람의 화면 단추는 그대로 있다")
	# 기울인 채로 게임패드가 끊긴다
	Input.joy_connection_changed.emit(PAD, false)
	await _wait(0.4)
	_check(sheet.held_by[1].is_empty() and sheet.held_by[0].has("right"), "기울인 채 끊긴 막대만 놓이고, 옆 사람이 누르던 것은 이어진다")
	_check(_reads("게임패드가 끊겼어요. 화면의 단추로 이어서 해요." if Touch.on else "게임패드가 끊겼어요. 글쇠로 이어서 해요."), "끊긴 것과 이어서 하는 법을 알려 준다")
	_check(not Touch.on or _thumbs_of(sheet).size() == 4, "두 사람의 화면 단추가 모두 돌아온다")
	await _shot("pads_lost")
	if Touch.on:
		await _finger(1, Vector2(400, 900), false)
	else:
		_send_key(KEY_D, false)
	# 하는 가운데 다시 잡으면 옆 사람의 단추는 움직이지 않는다
	seen = _thumbs_of(sheet)
	var places := seen.filter(func(one: Array) -> bool: return one[0] == 0).map(func(one: Array) -> Vector2: return one[1].global_position)
	await _pad(PAD, JOY_BUTTON_LEFT_SHOULDER)
	seen = _thumbs_of(sheet)
	_check(not Touch.on or (seen.size() == 2 and seen.map(func(one: Array) -> Vector2: return one[1].global_position) == places), "놀이하는 가운데 잡아도 옆 사람의 단추는 제자리에 있다")
	# 누르기만 하는 놀이: 화면 어디를 눌러도 손가락으로 하는 사람의 것이다
	sheet = await _play_two("tug")
	await _wait(1.0)
	if Touch.on:
		await _finger(1, get_viewport().get_visible_rect().size * Vector2(0.7, 0.5), true)
		_check(sheet.held_by[0].has("act") and not sheet.held_by[1].has("act"), "화면을 혼자 쓰는 사람은 어디를 눌러도 된다")
		await _finger(1, Vector2(400, 500), false)
	_send_pad(PAD, JOY_BUTTON_A, true)
	await _wait(0.1)
	_check(sheet.held_by[1].has("act") and not sheet.held_by[0].has("act"), "게임패드의 아래쪽 단추는 오른쪽 사람의 것이다")
	_send_pad(PAD, JOY_BUTTON_A, false)
	await _shot("pads_tug")
	# 둘 다 게임패드로
	await _pad(PAD + 1, JOY_BUTTON_LEFT_SHOULDER)
	_check(Seats.by_pad(0) and Seats.by_pad(1) and Seats.seat_of(PAD) == 1, "두 번째 게임패드는 남은 자리를 맡고, 첫 번째는 옮겨 앉지 않는다")
	_check(_thumbs_of(sheet).is_empty(), "둘 다 게임패드면 화면의 단추가 없다")
	Input.joy_connection_changed.emit(PAD + 1, false)
	# 둘이서 한 통: 게임패드로 우표를 고르는 사람에게는 고르는 자리가 보인다
	for game: String in ["pairmail", "rps"]:
		sheet = await _play_two(game)
		if game == "pairmail":
			await _until(func() -> bool: return sheet._step == "work", 12.0)
			var sorter: int = sheet.mail.sorter()
			_check((sheet._halves[sorter].cursor.x >= 0) == (not Touch.on or sorter == 1), "고르는 자리는 게임패드나 글쇠로 하는 사람에게만 보인다")
		await _wait(0.6)
		await _shot("pads_" + game)
	_main.open_together("here")
	await _wait(0.8)
	await _pad(PAD, JOY_BUTTON_LEFT_SHOULDER)
	await _pad(PAD, JOY_BUTTON_B)
	await _wait(0.4)
	_check(_main.sheet() == null, "게임패드의 오른쪽 단추로 종이를 닫는다")
	Input.joy_connection_changed.emit(PAD, false)
	Seats.clear()
	_main.show_title()
	await _wait(1.0)


## 오프닝: 설정에서 다시 보고, 단추로 건너뛰고, 끝까지 두면 저절로 첫 화면이 된다.
func _opening() -> void:
	_note("■ 오프닝")
	_main.show_title()
	await _wait(1.4)
	await _press("설정")
	await _wait(0.8)
	await _press("오프닝 다시 보기")
	await _wait(1.6)
	_check(_main.view.has_method("jump") and _main.view.at() > 0.5, "설정에서 오프닝을 다시 볼 수 있다")
	_check(_reads("별빛은 아주 오래된 편지예요. 오래전에 별을 떠나 이제야 닿았어요."), "자막이 뜬다")
	await _press("바로 시작하기")
	_check(await _until(func() -> bool: return _find("집배원 고르기") != null or _find("새로 시작하기") != null or _find("이어서 배달하기") != null, 4.0), "단추를 누르면 첫 화면이다")
	await _wait(1.4)
	_main.show_opening()
	await _wait(0.4)
	_main.view.jump(16.4)
	await _wait(1.0)
	await _shot("opening")
	_main.view.jump(36.4)
	await _wait(0.8)
	await _shot("opening_stamp")
	_check(await _until(func() -> bool: return not _main.view.has_method("jump"), 5.0), "끝나면 저절로 첫 화면이 된다")
	await _wait(1.6)
	_check(preload("res://src/ui/settings.gd").value("opened") == true, "한 번 본 것을 기억한다")
	await _shot("opening_title")


## 방 번호로 하는 인터넷 같이 놀기. 진짜 에픽 대신 가짜를 끼워서 이 컴퓨터 밖으로는 아무것도 나가지 않는다.
## 이름표를 만들어 달고, 기록을 순위표에 올린다. 인터넷 자리가 펼쳐진 채로 시작한다.
func _names(world: RefCounted) -> void:
	await _press("이름표 만들기")
	await _wait(0.6)
	var bands: Array = _main.find_children("*", "Control", true, false).filter(func(one: Node) -> bool: return one.has_method("roll_to"))
	_check(bands.size() == 2, "낱말 띠가 둘 있다")
	var from: int = bands[1].index
	await _click(bands[1].get_global_rect().position + bands[1].get_global_rect().size * Vector2(0.5, 0.85))
	_check(bands[1].index == posmod(from + 1, 24), "아래 낱말을 누르면 띠가 한 칸 돈다: %d → %d" % [from, bands[1].index])
	const Nicknames := preload("res://src/content/nicknames.gd")
	if Say.tongue in Nicknames.THING_FIRST:          # 이름이 앞에 오는 말에서는 띠의 자리도 바뀌어 있다
		bands.reverse()
	var wanted: int = bands[0].index * Nicknames.STEP + bands[1].index
	await _shot("names")
	await _press("이 이름표 달기")
	await _wait(0.6)
	_check(_main.link.badge == wanted and _find("이름표 바꾸기") != null, "고른 이름표를 달고 돌아온다: %d" % wanted)
	_check(not world.boards.has("jump_cm"), "순위표를 펼치기 전에는 기록이 나가지 않는다")
	preload("res://src/ui/records.gd").keep("jump", 2874)
	await _press("순위표")
	await _wait(1.0)
	_check(_find("순위표에 올리기") != null, "순위표가 펼쳐지고 올릴 기록이 있다")
	await _press("나라나 지역 바꾸기")
	await _wait(0.8)
	await _press("유럽")
	await _wait(0.4)
	const Countries := preload("res://src/content/countries.gd")
	var poland := Countries.name_of("PL")
	var chile := Countries.name_of("CL")
	_check(not poland.is_empty() and not chile.is_empty() and poland != chile and _find(poland) != null and _find(chile) == null, "유럽 목록에 %s가 있고 %s는 없다" % [poland, chile])
	await _shot("regions")
	await _press("지구")
	await _wait(1.0)
	await _press("순위표에 올리기")
	_check(await _until(func() -> bool: return world.boards.get("jump_cm", {}).get("me", 0) == 2874, 4.0), "눌러야 기록이 올라간다")
	await _wait(0.6)
	_check(world.people["me"] == "ZZ%05d" % (wanted + 1), "나라와 낱말 번호만 적힌다: %s" % world.people["me"])
	_check(_find("순위표에 올리기") == null, "올린 다음에는 단추가 사라진다")
	await _shot("ranks")


func _net() -> void:
	_note("■ 인터넷으로 같이 놀기(가짜 에픽)")
	if _main.net.awake():
		_note("  에픽 열쇠가 있어 건너뛴다")
		return
	var world := EpicDouble.World.new()
	_main.open_together("here")
	await _wait(0.6)
	_check(_find("인터넷으로") == null, "열쇠가 없으면 인터넷 자리가 보이지 않는다")
	_main.close_sheet()
	await _wait(0.4)
	_main.wake_net(EpicDouble.Epic.new().setup(world, "me"), func() -> MultiplayerPeer: return EpicDouble.Road.new())
	await _press("같이 놀기")
	await _wait(0.6)
	await _press("인터넷으로")
	await _wait(0.4)
	await _press("방 열기")
	_check(await _until(func() -> bool: return _main.link.leading() and _main.sheet() is RoomSheet, 6.0), "방이 열린다")
	await _wait(0.8)
	var number: String = _main.net.number
	_check(number.length() == 8 and world.rooms.has("DU" + number), "방 번호 여덟 자리를 받는다")
	await _shot("net_room")
	await _press("방 닫기")
	_check(await _until(func() -> bool: return not _main.link.on() and world.rooms.is_empty(), 4.0), "방을 닫으면 번호도 거둔다")
	await _wait(0.6)
	if _main.sheet() == null:
		await _press("같이 놀기")
		await _wait(0.6)
	if _find("이 번호로 들어가기") == null:
		await _press("인터넷으로")
		await _wait(0.4)
	var boxes: Control = _main.find_children("*", "LineEdit", true, false)[0].get_parent()
	await _tap_cell(boxes)
	await _type("4827 1")
	_check(boxes.digits == "48271", "칸을 누르고 숫자를 적는다: %s" % boxes.digits)
	await _press("이 번호로 들어가기")
	_check(not _main.net.busy(), "빈칸이 남았으면 들어가지 않는다")
	await _tap_cell(boxes)
	await _type("0935")
	_check(boxes.digits == "48271093", "여덟 자리에서 멈춘다: %s" % boxes.digits)
	await _shot("net_number")
	await _key(KEY_ENTER)
	_check(await _until(func() -> bool: return _main.net.last_code == _main.net.NOT_FOUND and not _main.net.busy(), 6.0), "엔터로 찾고, 없는 번호면 알려 준다")
	await _wait(0.4)
	await _shot("net_nobody")
	await _names(world)
	_main.close_sheet()
	await _wait(0.6)


func _begin() -> void:
	_note("■ 집배원 고르기")
	# 첫 화면에 서 있는 집배원을 바로 눌러도 고르는 화면이 열린다(2027-01-01, 아홉 번째 심사)
	var standing: Node3D = _main.view._heroes[1]["node"]
	await _click(_main.view._camera.unproject_position(standing.global_position + standing.global_basis.y.normalized() * _main.view.HERO_SIZE))
	await _wait(1.2)
	_check(_main.view._picking and _main.view._index == 1, "첫 화면의 집배원을 누르면 그 집배원부터 고른다")
	await _press("처음으로")
	await _wait(1.0)
	await _press("집배원 고르기")
	await _wait(1.4)
	var before: int = _main.view._index
	await _key(KEY_RIGHT)
	_check(_main.view._index != before, "→ 글쇠로 다음 집배원")
	await _key(KEY_LEFT)
	await _wait(0.9)
	await _shot("pick")
	# 셋째 집배원을 화면에서 눌러 고른 뒤 처음 것으로 돌아온다
	var figure: Node3D = _main.view._heroes[1]["node"]
	await _click(_main.view._camera.unproject_position(figure.global_position + figure.global_basis.y.normalized() * 3.2))
	_check(_main.view._index == 1, "집배원을 눌러 고르기")
	await _key(KEY_LEFT)
	var hero: String = _main.view._heroes[_main.view._index]["id"]
	await _press(Say.t("%s 함께 떠나기") % Korean.josa(_session().worlds.hero(hero)["name"], "와"))
	_check(await _until(func() -> bool: return _main._in_game and str(_main._view_kind).begins_with("surface"), 6.0), "지구에 내려선다")
	_check(_session().hero_id() == hero, "고른 집배원으로 시작한다")
	_note("  시작 세계 번호 %d" % int(_state()["world_seed"]))


## 처음에는 국장님만 가리킨다. 그래도 로켓을 직접 누르면 M과 같은 지도가 열려야 한다.
func _rocket() -> void:
	_note("■ 로켓을 눌러 지도만 보고 돌아오기")
	if not _check(await _landed(), "지도 검사 전에 지구에 내려선다"):
		return
	var view: Node = _main.view
	var camera: Camera3D = view.walker.camera
	await _steady(camera)
	_check(view._use.get("kind", "") != "ship" and not _state()["first_letter"], "먼저 떠나라고 재촉하지 않는다")
	var free := true
	for y: float in [6.0, 8.5, 11.0, 14.0]:
		var spot := camera.unproject_position(PlanetMap.to_sphere(0, 0, y))
		if view._body_at(spot) == "ship" and not view._pins.key_at(spot).is_empty():
			_note("  로켓 %.1f m에 %s 이름표가 겹친다" % [y, view._pins.key_at(spot)])
			free = false
	_check(free, "로켓 몸통과 국장님 이름표를 따로 누를 수 있다")
	var tap := Vector2.INF
	for height: float in [8.5, 6.0, 11.0, 14.0]:
		var at := camera.unproject_position(PlanetMap.to_sphere(0, 0, height))
		if view._body_at(at) == "ship" and view._pins.key_at(at).is_empty() and get_viewport().get_visible_rect().has_point(at):
			tap = at
			break
	if not _check(tap != Vector2.INF, "로켓 몸통이 보인다"):
		return
	await _shot("rocket_first")
	await _click(tap)
	if not _check(await _until(func() -> bool: return _main._view_kind == "cosmos", 5.0), "로켓 몸통 %s을 직접 누르면 지도가 열린다" % tap):
		return
	await _wait(0.8)
	_check(_main.view.pick == "sol.earth.moon" and not _state()["first_letter"], "달이 먼저 보이고 아직 첫 편지를 받지 않았다")
	await _key(KEY_ESCAPE)
	await _wait(0.8)
	_check(_main.view.get("_landing") == false and not _state()["first_letter"], "Esc로 지도를 접으면 착륙 장면 없이 지구다")


## 시선을 가리는 나무와 딸린 집이 땅속으로 줄어들지 않고 제자리에서 비쳐 보이는지, 실제로 그려진 크기로 잰다.
func _trees_stay(world: Node3D) -> void:
	var items: Array = world._props.filter(func(item: Dictionary) -> bool: return not item["gone"] and float(item["size"]) > 2.0).slice(0, 8)
	items.append_array(world._huts.map(func(hut: Dictionary) -> Dictionary: return hut["item"]))
	var plain := RenderingServer.get_current_rendering_method() == "forward_plus"      # 아니면 짝 재질을 입어야 비친다
	var shrunk := 0
	var clear := 0
	var back := 0
	for item: Dictionary in items:
		var up: Vector3 = (item["foot"] as Vector3).normalized()
		var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.8 else Vector3.UP).normalized() * (float(item["wide"]) + 9.0)
		var heart: Vector3 = (item["foot"] + item["top"]) * 0.5
		for step: int in range(60):
			world.part_view(heart + side, [heart - side if step < 30 else heart + side * 1.5], 1.0 / 30.0)
			shrunk += int(not _stands_whole(item))
			if step == 29 and item.has("ghost"):
				var skin: MeshInstance3D = item["ghost"].get_child(0)
				clear += int(is_equal_approx(skin.transparency, 0.84) and (plain or skin.has_meta("worn")))
		back += int(not item.has("ghost") and _stands_whole(item))
	_check(items.size() > 3 and shrunk == 0, "시선을 가리는 나무와 집 %d개가 줄거나 땅에 들어가지 않는다(%d번)" % [items.size(), shrunk])
	_check(clear == items.size() and back == items.size(), "가리면 비쳐 보이고(%d) 비켜나면 돌아온다(%d)" % [clear, back])


## 카메라를 막으면 비쳐야 할 것(집, 로켓, 돌림판, 문)의 모든 조각에 비치는 짝 재질이 있는지. 없으면 휴대폰에서 그 조각만 눈앞을 가린다.
func _all_clear(view: Node) -> void:
	var stuck: Array = []
	var late: Array = []                # 짝을 미리 만들어 두지 않으면 처음 비칠 때 1초 넘게 멈춘다
	for item: Dictionary in view._see._items:
		for skin: MeshInstance3D in item["node"].find_children("*", "MeshInstance3D", true, false):
			var solid: Material = skin.get_meta("worn", {"solid": skin.material_override})["solid"]      # 지금 막 비치고 있으면 본디 재질로 본다
			if not skin.visible or skin.mesh == null:
				continue
			if Clay.clear_twin(solid) == null:
				stuck.append("%s/%s" % [item["node"].name, skin.name])
			elif SeeThrough.dresses() and not SeeThrough.is_ready(skin.mesh, solid):
				late.append("%s/%s" % [item["node"].name, skin.name])
	_check(late.is_empty(), "%s에서 비칠 것의 짝을 미리 만들어 두었다 %s" % [view._place, late])
	_check(stuck.is_empty(), "%s에서 시선을 막는 것 %d가지가 모두 비칠 수 있다 %s" % [view._place, view._see._items.size(), stuck])


## 묶음에 그려진 것과 따로 세운 것 가운데 꼭 하나만 본디 크기로 제자리에 있다.
func _stands_whole(item: Dictionary) -> bool:
	for index: int in range(item["refs"].size()):
		var spot: Array = item["refs"][index]
		var full: Transform3D = spot[2]
		var drawn: Transform3D = (spot[0] as MultiMesh).get_instance_transform(spot[1])
		var whole := drawn.origin.distance_to(full.origin) < 0.01 and drawn.basis.get_scale().distance_to(full.basis.get_scale()) < 0.01
		if item.has("ghost"):
			if drawn.basis.get_scale().length() > 0.01 or not (item["ghost"].get_child(index) as Node3D).transform.is_equal_approx(full):
				return false
		elif not whole:
			return false
	return true


func _earth() -> void:
	_note("■ 지구: 걷기, 인사, 가위바위보")
	var view: Node = _main.view
	_check(await _landed(), "로켓에서 내린다")
	await _wait(0.6)
	_check(_main.hud.help_shown(), "처음에는 조작법이 보인다")
	await _shot("earth")
	_trees_stay(view.world)
	_all_clear(view)
	var start: float = view.walker.walked
	await _hold(KEY_W, 0.9)
	_check(view.walker.walked - start > 12.0, "W 로 걷는다(%.0f m)" % (view.walker.walked - start))
	_check(view.walker.walked - start <= view.walker.SPEED * (0.9 + SLOWEST * 2.0), "W를 놓은 뒤까지 계속 걷지 않는다")
	await _key(KEY_SPACE)
	_check(view.walker.hero.is_hopping(), "Space 로 뛴다")
	await _wait(0.8)
	var ahead: Vector3 = view.walker.ahead
	await _drag(Vector2(960, 420), Vector2(220, 30), MOUSE_BUTTON_RIGHT)
	_check(ahead.angle_to(view.walker.ahead) > 0.3, "마우스를 끌어 둘러본다")
	var reach: float = view.walker.reach
	await _wheel(Vector2(960, 420), true, 3)
	_check(view.walker.reach > reach * 1.2, "휠로 멀리 본다")
	await _wheel(Vector2(960, 420), false, 3)
	await _steady(view.walker.camera)
	await _shot("earth_aim")
	start = view.walker.walked
	var tap := _bare_ground(view)
	if not _check(tap != Vector2.INF, "화면에서 손으로 누를 맨땅을 찾는다"):
		return
	await _click(tap)
	await _wait(1.0)
	await _shot("earth_walk")
	_check(_main.sheet() == null, "맨땅 %s을 누르면 다른 종이가 열리지 않는다" % tap)
	_check(view.walker.walked > start + 2.0, "땅을 누르면 걸어간다(%.0f m)" % (view.walker.walked - start))
	_check(await _walk_to_neighbour(0, 11.0), "국장님 앞까지 간다")
	await _wait(0.3)
	_check(_main.hud._prompt.visible, "가까이 가면 할 일이 뜬다")
	await _key(KEY_F)
	await _until(func() -> bool: return _main.sheet() != null, 5.0)      # 다리 끝에서 말을 걸면 마른 자리로 몇 걸음 비켜선 다음에 편다
	await _wait(1.6)
	_check(_main.sheet() != null and 0 in Schema.bond_of(_state(), Schema.EARTH)["greeted"], "F 로 말을 걸고 인사한다")
	await _shot("talk")
	# 편지를 받기 전에 돌아섰다가 다시 말을 건다. 국장님이 봉투를 또 건네야 한다
	await _key(KEY_ESCAPE)
	await _wait(0.8)
	_check(_main.sheet() == null and _session().missions.current(_state())["id"] == "greet_chief", "인사만 하고 돌아서면 할 일은 아직 첫 편지 받기다")
	await _someone_between(view, 0)
	await _key(KEY_F)
	await _until(func() -> bool: return _main.sheet() != null, 5.0)
	await _wait(1.6)
	await _shot("talk_again")
	await _press("첫 편지 받기")
	await _wait(1.2)
	_check(_main.sheet() != null and _main.sheet().get("_page") == "hand" and _main.hud.modulate.a < 0.05, "국장님이 서윤의 편지를 건네고, 그동안 이름표는 물러난다")
	await _shot("first_letter")
	_check(_find("가방에 넣기") != null, "봉투를 넣는 단추가 있다")
	var envelope: Vector2 = view.walker.camera.unproject_position(view._letter.spot())
	envelope.y = minf(envelope.y, _main.sheet().panel.get_global_rect().position.y - 10.0)          # 휴대폰에서는 봉투의 아래쪽이 종이에 가린다. 사람은 보이는 곳을 누른다
	await _click(envelope)
	await _wait(0.6)
	_check(_state()["first_letter"] and _main.sheet() != null and _main.sheet().get("_page") == "talk", "국장님 손의 봉투를 눌러도 받는다")
	_check(_session().missions.current(_state())["id"] == "go:d01", "놀이를 하지 않아도 다음 할 일은 달로 떠나기다")
	await _play_here("earth_game")
	_check(int(Schema.bond_of(_state(), Schema.EARTH)["plays"]) == 1, "놀이가 기록된다")
	_check(int(Schema.bond_of(_state(), Schema.EARTH)["points"]) > 6, "친밀도가 오른다")


## 다른 이웃이 사이로 걸어와 더 가까이 서도, 지금 찾아온 이웃에게 말을 건다. 진짜 태블릿에서 모아가 국장님 대신 대답해 첫 편지를 받지 못한 적이 있다
func _someone_between(view: Node3D, wanted: int) -> void:
	var other: int = 1 if wanted == 0 else 0
	var person: Dictionary = view.folk.people[other]
	var was := {"flat": person["flat"], "goal": person["goal"], "route": person["route"], "wait": person["wait"]}
	var spot: Vector2 = view.walker.flat().lerp(view.folk.people[wanted]["flat"], 0.35)
	person.merge({"flat": spot, "goal": spot, "route": [], "wait": 9.0}, true)
	await _wait(0.1)
	_check(view.folk.nearest(view.walker.normal, 11.0) == other and int(view._use.get("index", -1)) == wanted, "다른 이웃(%s)이 더 가까이 와도 말은 %s에게 건다" % [person["name"], view.folk.people[wanted]["name"]])
	person.merge(was, true)
	await _wait(0.1)


## 펼쳐진 이야기 종이에서 놀이를 열어 끝까지 해 본다.
func _play_here(name_: String) -> void:
	if not _check(_main.sheet() != null and _main.sheet().get("_acts") != null, "놀이를 고를 대화가 열렸다"):
		return
	var play: Button = null
	for child: Node in _main.sheet()._acts.get_children():
		if child is Button and child.has_meta("wait"):
			play = child
	if not _check(play != null, "놀이 단추가 있다"):
		return
	await _press(play.text)
	await _wait(1.0)
	if not _check(_main.sheet() != null and _main.sheet().has_method("start_play"), "놀이가 열린다"):
		return
	await _play_out(name_)


## 설명이 펼쳐진 놀이를 시작해 끝까지 하고 마을로 돌아온다.
func _play_out(name_: String) -> void:
	var game: Control = _main.sheet()
	await _press("시작하기")
	_check(await _until(func() -> bool: return game.phase == "play", 4.0), "놀이가 시작된다")
	game.auto = true
	Engine.time_scale = 3.0
	await _wait(1.6)
	await _shot(name_)
	_check(await _until(func() -> bool: return game.phase == "result", 90.0), "놀이가 끝난다(별 %d)" % game._earned)
	Engine.time_scale = 1.0
	await _wait(1.2)
	await _shot(name_ + "_result")
	var told: Array = game.find_children("*", "Control", true, false).filter(func(node: Node) -> bool: return node.has_meta("gain")).map(func(node: Node) -> Dictionary: return node.get_meta("gain"))
	var had := int(_state()["ship"]["fuel"])
	await _press(game._home_words())
	await _wait(0.8)
	_check(_main.sheet() == null, "놀이를 마치면 종이가 접힌다")
	if game._earned > 0 if is_instance_valid(game) else not told.is_empty():
		_check(told.size() == 1 and int(_state()["ship"]["fuel"]) - had == told[0]["fuel"], "결과 종이에 적힌 만큼 받는다: %s" % [told])
		_check(told.is_empty() or told[0]["message"] not in _slips(), "종이에 적은 것은 쪽지로 되풀이하지 않는다: %s" % [_slips()])


func _chart() -> void:
	_note("■ 지도: 여덟 넓이와 고르기")
	await _landed()
	var here: Vector3 = _main.view.walker.normal
	var facing: Vector3 = _main.view.walker.ahead
	var reach: float = _main.view.walker.reach
	var tilt: float = _main.view.walker.tilt
	var walked: float = _main.view.walker.walked
	var prints: int = _main.view.walker._print_count
	var tracks: PackedFloat32Array = _main.view.walker._prints.buffer
	var people: Array = _main.view.folk.ways()
	_main.toast("앞서 받은 연료", "good")
	_main._late_toasts.append(["앞서 받은 친밀도", "good"])
	await _key(KEY_M)
	await _wait(1.6)
	var view: Node = _main.view
	if not _check(_main._view_kind == "cosmos", "M 으로 지도를 편다"):
		return
	_check(not "앞서 받은" in str(_slips()) + str(_main._late_toasts), "지도를 펴면 앞서 받은 것의 쪽지는 따라오지 않는다: %s" % [_slips()])
	_check(view.pick == "sol.earth.moon", "다음에 갈 곳(달)이 먼저 골라져 있다")
	await _shot("map")
	var seen := {}
	for _step: int in range(260):
		await _wheel(Vector2(960, 560), true)
		await get_tree().process_frame
		await get_tree().process_frame
		seen[view.stop_now()] = true
		if view.stop_now() == 7 and view.deep.zoom > 10.7:
			break
	_check(seen.size() >= 7 and seen.has(7), "휠을 굴려 우주 끝까지 간다(지난 넓이 %s)" % str(seen.keys()))
	await _wait(0.8)
	await _shot("map_edge")
	for _step: int in range(300):
		await _wheel(Vector2(960, 560), false)
		await get_tree().process_frame
		if not view._is_deep and view.stop_now() == 0:
			break
	_check(not view._is_deep and view.stop_now() == 0, "다시 휠로 태양계 안까지 돌아온다")
	for stop: int in range(8):
		await _click(view.ruler._rows[stop].get_global_rect().get_center())
		await _wait(1.3)
		_check(view.stop_now() == stop, "자에서 '%s' 고르기" % view.ruler._rows[stop].text)
	await _key(KEY_DOWN)
	await _wait(0.9)
	_check(view.stop_now() == 6, "↓ 로 한 단계 가까이")
	view.go_stop(1)
	await _wait(1.6)
	var spot: Vector2 = view.labels.screen_of("sol.jupiter")
	await _click(spot)
	_check(view.pick == "sol.jupiter", "행성을 눌러 고르기(목성, %s)" % view.pick)
	var yaw: float = view._yaw_to
	await _drag(Vector2(960, 760), Vector2(160, 20))
	_check(absf(view._yaw_to - yaw) > 0.4, "끌어서 돌려 보기")
	view.go_stop(2)
	await _wait(1.6)
	var hosts: Array = view.Cosmos.hosts()
	var chosen := ""
	for index: int in range(40, 400):
		var at: Vector2 = view.camera.unproject_position(view.deep.at(view.DeepMap.vector(hosts[index][1])))
		if Rect2(520, 420, 760, 420).has_point(at) and view.labels.pick(at).is_empty():
			await _click(at)
			chosen = view.pick
			break
	_check(chosen.begins_with("host:"), "행성을 거느린 별을 눌러 고르기(%s)" % chosen)
	await _wait(0.4)
	await _shot("map_host")
	await _key(KEY_M)
	await _wait(1.0)
	if not _check(str(_main._view_kind).begins_with("surface"), "M 으로 지도를 접고 땅으로 돌아온다"):
		return
	var back: Node = _main.view.walker
	_check(not _main.view._landing, "지도만 접었으면 다시 착륙하지 않는다")
	_check(back.distance_to(here) < 0.5 and is_equal_approx(back.walked, walked), "걷던 자리에 바로 선다(차이 %.2f m)" % back.distance_to(here))
	_check(facing.angle_to(back.ahead) < 0.01 and is_equal_approx(back.reach, reach) and is_equal_approx(back.tilt, tilt), "둘러보던 방향·거리·기울기를 그대로 둔다")
	_check(prints == back._print_count and (prints == 0 or back._prints.buffer == tracks), "걸어온 발자국 %d개가 같은 자리에 남는다" % prints)
	for index: int in range(people.size()):
		var gap: float = PlanetMap.radius * people[index].angle_to(_main.view.folk.way_of(index))
		if (people[index] as Vector3).angle_to(here) * PlanetMap.radius < 20.0:
			_check(gap < 0.1, "곁의 이웃 %d이 집 앞으로 순간이동하지 않는다(%.2f m)" % [index, gap])
	await _shot("map_fold")


func _fly_to_moon() -> void:
	_note("■ 달까지 날기")
	await _landed()
	await _key(KEY_M)
	await _wait(1.4)
	var fuel: int = int(_state()["ship"]["fuel"])
	_check(_main.view.pick == "sol.earth.moon", "달이 골라져 있다")
	await _leave("sol.earth.moon", "", true)
	_check(await _until(func() -> bool: return _state()["ship"]["mode"] == Schema.FLIGHT, 5.0), "F 로 떠난다")
	await _wait(0.4)
	_check(int(_state()["ship"]["fuel"]) == fuel - 5, "연료 5를 쓴다")
	var flight: Node = _main.view.flight
	if not _check(flight != null, "나는 화면이 열린다"):
		return
	await _wait(1.0)
	await _shot("flight")
	_send_key(KEY_D, true)          # 창을 여럿 띄워 느릴 때도 재도록, 움직일 때까지 누른다
	await _until(func() -> bool: return flight._off.x > 0.25, 3.0)
	_send_key(KEY_D, false)
	_check(flight._off.x > 0.25, "D 로 배가 오른쪽으로 간다(%.2f)" % flight._off.x)
	await _catch_letters(flight)
	_check(flight._caught >= flight._letters.size() - 1, "떠다니는 편지를 잡는다(%d통 중 %d통)" % [flight._letters.size(), flight._caught])
	# 창이 여럿이라 느리면 열 배로 가는 배가 몇 장면 만에 닿아 제 빠르기로 돌아온다. 누른 바로 다음 장면부터 본다
	var fastest := 1
	var slowest := 0.0
	_send_key(KEY_F, true)
	for step: int in range(3):
		await get_tree().process_frame
		fastest = maxi(fastest, int(_state()["speed"]))
		slowest = maxf(slowest, get_process_delta_time())
		if step == 1:
			_send_key(KEY_F, false)
	_check(fastest == 10, "F 로 빨리 간다(한 장면 %.2f초)" % slowest)
	_check(await _until(func() -> bool: return _state()["ship"]["mode"] == Schema.ORBIT, 12.0), "달에 닿는다")
	await _wait(1.4)
	_check(int(_state()["speed"]) == 1, "닿으면 시간이 제 빠르기로 돌아온다")
	_check(_state()["ship"]["body_id"] == "sol.earth.moon" and _main.view.flight == null, "달 곁에 떠 있다")
	await _shot("moon_orbit")
	var lon: float = _main.view._lon
	await _hold(KEY_D, 0.7)
	_check(absf(angle_difference(lon, _main.view._lon)) > 0.25, "D 로 달 둘레를 난다")


## 편지 쪽으로 글쇠를 눌러 가며 따라간다.
func _catch_letters(flight: Node) -> void:
	var down := {KEY_A: false, KEY_D: false, KEY_W: false, KEY_S: false}
	var left := 26.0
	while is_instance_valid(flight) and flight.is_inside_tree() and left > 0.0:
		var target := Vector2.INF
		for letter: Dictionary in flight._letters:
			if letter["state"] == 0:
				target = letter["side"]
				break
		if target == Vector2.INF:
			break
		var way: Vector2 = target - flight._off
		var want := {KEY_A: way.x < -0.08, KEY_D: way.x > 0.08, KEY_W: way.y > 0.08, KEY_S: way.y < -0.08}
		for code: Key in want:
			if want[code] != down[code]:
				down[code] = want[code]
				_send_key(code, down[code])
		left -= await _frame()
	for code: Key in down:
		if down[code]:
			_send_key(code, false)
	await get_tree().process_frame


func _deliver() -> void:
	_note("■ 달에 내려 편지 전하기")
	await _press(Say.t("%s에 내리기") % Say.named(_session().catalog.short_name("sol.earth.moon")))
	_check(await _until(func() -> bool: return _main._view_kind == "surface:sol.earth.moon", 4.0), "달에 내린다")
	var view: Node = _main.view
	await _landed()
	await _wait(0.8)
	await _shot("moon")
	var post: Dictionary = _session().bond.delivery(_state())
	var who: int = view.folk.find(post["to_name"])
	if not _check(who >= 0, "받는 이가 이곳에 있다(%s)" % post["to_name"]):
		return
	_check(await _walk_to_neighbour(who, 11.0, 24.0), "받는 이 앞까지 걸어간다")
	await _wait(0.3)
	await _someone_between(view, who)
	await _meet("first_contact")
	await _press("편지 건네기")
	await _wait(0.6)
	await _shot("deliver")
	await _press("답장 받기")
	await _wait(0.6)
	_check(int(_state()["mail"]) == 1, "편지 한 통을 전했다")
	await _shot("reply")
	var held: int = _main._late_toasts.size()
	_check(_main._toasts.get_child_count() == 0 and _main.hud.modulate.a < 0.05 and held > 0, "답장을 읽는 동안에는 알림(%d장)과 이름표가 하늘을 가리지 않는다" % held)
	await _press("답장 챙기기")
	await _wait(0.5)
	await _shot("mark")
	await _press("토끼 두 마리")
	await _wait(1.8)
	_check(_state()["mark"] == "rabbits", "서윤의 봉투에 그릴 그림을 절구와 함께 고른다")
	await _shot("mark_drawn")
	await _press("봉투 챙기기")
	await _wait(0.4)
	_check(_main._toasts.get_child_count() == 0 and _main.hud.modulate.a < 0.05, "이웃이 놀자고 할 때도 둘의 얼굴이 가려지지 않는다")
	_check(_session().missions.current(_state())["id"] == "play:d01", "답장을 챙기면 다음 편지보다 먼저 이웃이 놀자고 한다")
	await _shot("invite")
	await _key(KEY_ESCAPE)
	await _wait(0.6)
	_check(_main._toasts.get_child_count() > 0 and _main.hud.modulate.a > 0.5, "종이를 덮으면 미뤄 둔 알림이 나온다")
	await _shot("after_reply")
	await _meet()
	await _play_here("moon_game")
	_check(_session().missions.current(_state())["id"] == "go:d02", "놀이가 끝나면 화성으로 가는 다음 편지가 나온다")
	await _wait(0.6)
	await _shot("next_letter")


## 편지를 전해 아는 사이가 된 이웃과 나란히 앉아 별을 본다.
func _gaze() -> void:
	_note("■ 이웃과 별 보기")
	var view: Node = _main.view
	if not _check(_state()["ship"]["body_id"] == Schema.MOON and view.get("yard") != null, "달에서 별을 본다"):
		return
	var piles: Array = view.yard.piles.duplicate()
	var positions := piles.map(func(pile: Node3D) -> Transform3D: return pile.transform)
	_check(not piles.is_empty() and piles.all(func(pile: Node3D) -> bool: return pile.is_visible_in_tree()), "달에 내려 걸을 때는 광물 더미가 보인다")
	var who: int = maxi(view.folk.nearest(view.walker.normal, 60.0), 0)
	_check(await _walk_to_neighbour(who, 11.0, 24.0), "이웃 앞까지 걸어간다")
	await _wait(0.4)
	await _meet()
	var before: Dictionary = Schema.bond_of(_state(), "sol.earth.moon")
	await _press("같이 별 보기")
	if not _check(await _until(func() -> bool: return view.gazing != null, 3.0), "해가 진 쪽에 돗자리를 편다"):
		return
	await _wait(1.0)
	_check(get_viewport().get_camera_3d() == view.gazing.camera and not view.walker.visible, "카메라가 돗자리 뒤로 옮겨 간다")
	_check(piles.all(func(pile: Node3D) -> bool: return not pile.is_visible_in_tree()), "별을 볼 때는 광물 더미가 돗자리를 비킨다")
	await _press("첫 별자리 보기")
	_check(await _until(func() -> bool: return view.gazing.drawn(), 9.0), "이웃의 별자리가 끝까지 이어진다")
	await _shot("gaze")
	var glance: Vector2 = view.gazing._glance
	await _drag(Vector2(420, 260), Vector2(260, 60))
	_check(view.gazing._glance != glance, "하늘을 끌어 둘러본다")
	await _press("다음 별자리 보기")
	_check(await _until(func() -> bool: return view.gazing.drawn(), 9.0), "지구의 별자리도 이어진다")
	await _shot("gaze_known")
	var after: Dictionary = Schema.bond_of(_state(), "sol.earth.moon")
	_check(after["gazed"] and int(after["points"]) == int(before["points"]) + (0 if before["gazed"] else 10), "함께 본 만큼 친밀도가 오른다")
	await _press("별 보기 마치기")
	_check(await _until(func() -> bool: return view.gazing == null, 3.0), "별 보기를 마친다")
	await _wait(0.7)
	_check(get_viewport().get_camera_3d() == view.walker.camera and view.walker.visible and _main.sheet() == null, "걷던 자리로 돌아온다")
	# 별 보기를 덮고 같은 장면 안에서 무대로 옮길 때 이전 카메라가 뒤늦게 돌아오지 않는다.
	view.gaze(who)
	await _wait(0.6)
	_main.close_sheet()
	view.gaze(who)
	await _wait(0.8)
	_check(view.gazing != null and get_viewport().get_camera_3d() == view.gazing.camera and not view.walker.visible, "별 보기를 곧바로 다시 열어도 새 돗자리가 남는다")
	_main.close_sheet()
	await _wait(0.7)
	view.gaze(who)
	await _wait(0.6)
	_main.close_sheet()
	view.play_game(who, 0, "tuho")
	await _wait(1.1)
	_check(view.gazing == null and view.stage != null and get_viewport().get_camera_3d() == view.stage.camera and not view.walker.visible, "별 보기 직후 투호로 바꾸면 무대가 보인다")
	_check(piles.all(func(pile: Node3D) -> bool: return not pile.is_visible_in_tree()), "곧바로 놀이를 해도 더미가 발밑에 나타나지 않는다")
	await _shot("gaze_tuho")
	_main.close_sheet()
	await _wait(0.8)
	_check(view.stage == null and view.walker.visible and get_viewport().get_camera_3d() == view.walker.camera, "놀이까지 마치면 걷던 자리로 돌아온다")
	_check(piles == view.yard.piles and piles.all(func(pile: Node3D) -> bool: return pile.is_visible_in_tree())
			and positions == piles.map(func(pile: Node3D) -> Transform3D: return pile.transform), "놀이를 접으면 같은 광물 더미가 제자리에 보인다")
	view.gaze(who)
	_main.close_sheet()
	view.gaze(who)
	_main.close_sheet()
	await _wait(0.8)
	_check(view.gazing == null and view.walker.visible and get_viewport().get_camera_3d() == view.walker.camera, "다시 펼친 돗자리까지 곧바로 접으면 걷는다")


## 이웃 곁에서 춤추기: 이웃이 보여 주는 춤을 배우고, 박자를 치고, 표정을 짓고, 걸으면 그친다.
func _dance() -> void:
	_note("■ 춤과 표정")
	var view: Node = _main.view
	var place: String = _state()["ship"]["body_id"]
	var who: int = maxi(view.folk.nearest(view.walker.normal, 60.0), 0)
	_check(await _walk_to_neighbour(who, 11.0, 24.0), "이웃 앞까지 걸어간다")
	await _wait(0.3)
	var before: Dictionary = Schema.bond_of(_state(), place)
	var here: String = Dances.of_place(place)
	await _key(KEY_G)
	await _wait(0.6)
	if not _check(view.floor_.id == _session().hero_id() and view.walker.hero.dancing() == view.floor_.id, "G 로 내 춤을 춘다"):
		return
	await _key(KEY_SPACE)
	_check(view.floor_._hit_at >= 0, "Space 로 탬버린을 친다")
	_check(await _until(func() -> bool: return view.floor_.lesson == "follow", 9.0), "이웃이 이곳의 춤을 보여 준다")
	await _shot("dance")
	_check(await _until(func() -> bool: return Schema.bond_of(_state(), place)["danced"], 12.0), "따라 추면 배운다")
	_check(int(Schema.bond_of(_state(), place)["points"]) == int(before["points"]) + (0 if before["danced"] else 10), "함께 춘 만큼 친밀도가 오른다")
	_check(view.floor_.known().has(here) and view.walker.hero.dancing() == here, "배운 춤을 이어서 춘다")
	await _key(KEY_2)
	await _wait(1.2)
	_check(view.walker.hero.feeling() == "love", "숫자 글쇠로 표정을 짓는다")
	await _shot("dance_face")
	await _key(KEY_G)
	_check(view.walker.hero.dancing() == _session().hero_id(), "G 로 다음 춤을 춘다")
	await _hold(KEY_W, 0.4)
	_check(view.floor_.id.is_empty() and _main.sheet() == null and view.walker.hero.dancing().is_empty(), "걸으면 춤을 그친다")
	await _wait(0.6)
	# 추다가 다른 종이를 펴면 춤은 거기서 끝난다. 밀려난 춤 종이를 계속 부르면 내보낸 게임은 꺼진다
	await _key(KEY_G)
	await _wait(0.5)
	await _key(KEY_B)
	await _wait(0.8)
	_check(_main.sheet() != null and not _main.sheet().has_method("show_steps") and view.floor_.id.is_empty() and view.walker.hero.dancing().is_empty(), "추다가 우표첩을 펴면 춤이 끝난다")
	_main.close_sheet()
	await _wait(0.6)
	if preload("res://src/content/light_mail.gd").first(_state()):
		view.walker.put(view.walker.flat() + Vector2(0, 45), Vector2(0, 1))
		view.walker.step_aside()
		_check(await _until(func() -> bool: return _main.sheet() != null and _reads("이제 빛 편지를 부칠 수 있어요."), 12.0), "이웃에게서 떨어져 한가해지면 국장님이 빛 편지를 알려 준다")
		await _shot("light_slip")
		await _press("나중에 볼게요")
		await _wait(0.6)


func _hidden() -> void:
	_note("■ 숨은 물건")
	await _on_moon()
	var view: Node = _main.view
	var best := Vector3.INF
	for thing: Dictionary in view._hidden:
		if best == Vector3.INF or view.walker.distance_to(thing["way"]) < view.walker.distance_to(best):
			best = thing["way"]
	var before: int = Schema.bond_of(_state(), "sol.earth.moon")["found"].size()
	await _walk_to(best, 6.0, 26.0)
	await _wait(0.6)
	_check(Schema.bond_of(_state(), "sol.earth.moon")["found"].size() == before + 1, "가까이 가면 줍는다")
	await _shot("hidden")


## 보물 지도를 받아 보물을 파내고, 돌림판을 돌리고, 탐험 수첩에 도장을 찍는다.
func _outing() -> void:
	_note("■ 보물찾기, 행성 돌림판, 탐험 수첩")
	const MOON := "sol.earth.moon"
	await _on_moon()
	var view: Node = _main.view
	var who: int = _session().bond.map_keeper(MOON)
	_check(await _walk_to_neighbour(who, 11.0, 30.0), "보물 지도를 가진 이웃 앞까지 간다")
	await _wait(0.4)
	await _meet()
	if _find("이야기 듣기") != null:
		await _press("이야기 듣기")
		await _wait(0.8)
	await _shot("alien_talk")
	await _press("보물 지도 보기")
	await _wait(0.8)
	if not _check(_main.sheet() != null and _main.sheet().has_method("setup_map"), "보물 지도를 편다"):
		return
	await _shot("treasure_map")
	await _press("찾으러 가기")
	await _wait(0.4)
	_check(_main.sheet() == null, "지도를 접고 찾으러 간다")
	var spot: Vector3 = PlanetMap.normal_at(view._buried.x, view._buried.y)
	_check(await _walk_to(spot, 4.5, 40.0), "X 표가 있던 곳까지 간다")
	view.walker.stop()
	await _wait(0.5)
	_check(view._use.get("kind", "") == "dig", "가까이 가면 파 보라고 알려 준다")
	await _shot("treasure_near")
	await _key(KEY_F)
	_check(await _until(func() -> bool: return _main.sheet() != null and _main.sheet().has_method("setup_treasure"), 8.0), "땅을 파면 보물 상자가 열린다")
	await _wait(0.8)
	await _shot("treasure_found")
	_check(Schema.bond_of(_state(), MOON)["dug"], "보물을 찾았다고 기록된다")
	await _press("탐험 수첩에 도장 찍기")
	await _wait(0.4)
	var book: Control = _main.sheet()
	if not _check(book != null and book.has_method("setup_stamps"), "탐험 수첩이 펼쳐진다"):
		return
	_check(await _until(func() -> bool: return "treasure" in _session().bond.stamped(_state(), MOON), 3.0), "수첩이 펼쳐지면 말한 대로 보물 칸에 도장이 찍힌다")
	await _wait(0.8)
	await _shot("stamp_treasure")
	# 단추는 찍을 것이 둘 넘게 쌓여야 나온다. 이 단계만 따로 돌리면 하나뿐이라 그 칸을 눌러 찍는다
	var left: Array = _session().bond.waiting(_state(), MOON)
	if left.size() > 1:
		await _press("이 쪽의 도장 모두 찍기")
	elif left.size() == 1:
		await _tap_cell(book._cells[left[0]])
	await _wait(0.6)
	_check(await _until(func() -> bool: return _session().bond.waiting(_state(), MOON).is_empty(), 6.0), "해낸 일의 도장을 모두 찍는다(%d개)" % _session().bond.stamped(_state(), MOON).size())
	await _shot("stamps")
	await _key(KEY_ESCAPE)
	await _wait(0.5)
	_check(await _walk_to(PlanetMap.normal_at(view._wheel_flat.x, view._wheel_flat.y), 7.4, 40.0), "행성 돌림판 앞까지 간다")
	view.walker.stop()
	await _wait(0.4)
	_check(view._use.get("kind", "") == "wheel", "돌림판을 돌리라고 알려 준다")
	await _key(KEY_F)
	await _wait(0.8)
	var wheel: Control = _main.sheet()
	if not _check(wheel != null and wheel.has_method("setup_wheel"), "행성 돌림판이 펼쳐진다"):
		return
	await _press("돌리기")
	_check(await _until(func() -> bool: return int(Schema.bond_of(_state(), MOON)["spins"]) == 1, 9.0), "돌림판이 멈추고 받은 것이 적힌다")
	await _wait(0.4)
	await _shot("wheel")
	await _key(KEY_ESCAPE)
	await _wait(0.4)
	await _key(KEY_T)
	await _wait(0.7)
	_check(_main.sheet() != null and _main.sheet().has_method("setup_stamps"), "T 로 탐험 수첩을 편다")
	await _tap_cell(_main.sheet()._cells["wheel"])
	await _wait(0.8)
	_check("wheel" in _session().bond.stamped(_state(), MOON), "돌림판 도장도 찍는다")
	await _key(KEY_ESCAPE)
	await _wait(0.4)


## 놀이 보따리를 풀어 마당 놀이를 고르고, 시범을 본 다음 끝까지 한다.
func _yard() -> void:
	_note("■ 놀이 보따리와 시범")
	const MOON := "sol.earth.moon"
	await _on_moon()
	var view: Node = _main.view
	_check(await _walk_to(PlanetMap.normal_at(view.world.mat.x, view.world.mat.y), 7.0, 40.0), "놀이 보따리 앞까지 간다")
	view.walker.stop()
	await _wait(0.4)
	_check(view._use.get("kind", "") == "bundle", "보따리를 풀라고 알려 준다")
	await _key(KEY_F)
	await _wait(0.8)
	var sheet: Control = _main.sheet()
	if not _check(sheet != null and sheet.has_method("setup_bundle"), "놀이 보따리가 펼쳐진다"):
		return
	_check(sheet._cards.size() == 8, "놀이가 여덟 가지 있다")
	await _tap_cell(sheet._cards[sheet._ids.find("tuho")])
	await _wait(0.5)
	await _shot("bundle")
	await _press("시작하기")
	await _wait(1.2)
	var game: Control = _main.sheet()
	if not _check(game != null and game.has_method("show_how") and game._id() == "tuho", "고른 놀이의 설명이 펼쳐진다"):
		return
	await _shot("yard_intro")
	await _press("시범 보기")
	_check(await _until(func() -> bool: return game.demo and game.phase == "play" and game._thrown >= 1, 20.0), "시범이 스스로 던져 보인다")
	await _shot("yard_how")
	var shown := game.get_instance_id()      # 시범 화면은 닫히며 사라지므로, 누르기 전에 번호를 적어 두고 견준다
	await _key(KEY_SPACE)
	_check(await _until(func() -> bool: return _main.sheet() != null and _main.sheet().get_instance_id() != shown and _main.sheet().get("phase") == "intro", 6.0), "아무 글쇠나 누르면 설명으로 돌아온다")
	await _wait(1.0)
	await _play_out("yard_play")
	_check(int(Schema.bond_of(_state(), MOON)["yard"].get("tuho", 0)) >= 1, "이곳에서 딴 별이 보따리에 적힌다")


## 지구의 산에 오르고 다리를 건넌다.
## 놀이는 했고 연료가 모자란 때: 새 이웃 한 명을 빨간 이름표로 가리키고, 누르면 걸어가 인사하고, 인사하면 떠날 수 있다.
func _seek() -> void:
	_note("■ 새 이웃을 가리키는 이름표 (옮김)")
	_move(Schema.MOON, true, func(state: Dictionary) -> void:
		state["bonds"][Schema.MOON] = Schema.new_bond().merged({"greeted": [0], "plays": 1, "best": 1}, true)
		state["mail"] = 1
		state["ship"]["fuel"] = 0)
	await _landed()
	await _wait(0.6)
	var view: Node = _main.view
	var who: int = view._sought
	if not _check(who > 0, "아직 인사하지 않은 이웃을 가리킨다"):
		return
	_check(not _session().navigation.quote(_state(), "sol.mars")["ok"], "아직은 떠날 수 없다")
	view._walk_to_pin("sought")
	_check(await _until(func() -> bool: return _main.sheet() != null, 20.0), "빨간 이름표를 누르면 그 이웃에게 걸어가 말을 건다")
	if _main.sheet() == null:
		return
	if _main.sheet().get("_page") == "first":
		await _press("손 흔들기", _main.sheet())
	await _wait(1.0)
	_check(who in Schema.bond_of(_state(), Schema.MOON)["greeted"], "인사가 적힌다")
	_check(_session().navigation.quote(_state(), "sol.mars")["ok"], "연료가 하나도 없어도 우체국의 도움으로 떠날 수 있다")
	_main.close_sheet()
	await _wait(0.6)
	_check(view._sought < 0, "다 했으면 더 가리키지 않는다")


func _land() -> void:
	_note("■ 산에 오르고 다리 건너기 (옮김)")
	_move(Schema.EARTH, true)
	_note("  지구의 세계 번호 %d" % int(_state()["world_seed"]))
	await _landed()
	await _wait(0.6)
	var view: Node = _main.view
	var made: Object = view.world.scenery
	if not _check(not made.hills.is_empty() and not made.streams.is_empty(), "산 %d개와 강 %d개가 있다" % [made.hills.size(), made.streams.size()]):
		return
	if not made.bridges.is_empty():
		var bridge: Dictionary = made.bridges[0]
		var step: Vector2 = bridge["way"].normalized() * (float(bridge["long"]) * 0.5 + 6.0)
		view.walker.put(bridge["flat"] - step, bridge["way"])
		var over: Vector2 = bridge["flat"] + step
		# 건너편 끝에서 6 m 나간 자리로 간다. 다리 밖으로 나왔는지와 목표까지 남은 거리를 함께 본다.
		var way := PlanetMap.normal_at(over.x, over.y)
		var crossed := await _walk_to(way, 5.8, 12.0)
		var beyond: float = (view.walker.flat() - bridge["flat"]).dot(bridge["way"]) - float(bridge["long"]) * 0.5
		_check(crossed and beyond > 0.0, "다리를 건넌다(다리 끝에서 %+.2f m, 목표까지 %.2f m)" % [beyond, view.walker.distance_to(way)])
		await _shot("bridge")
	var topped := false
	for hill: Dictionary in made.hills:
		var out: Vector2 = hill["flat"].normalized()
		view.walker.put(hill["flat"] - out * (float(hill["radius"]) + 8.0), out)
		await _walk_to(PlanetMap.normal_at(hill["flat"].x, hill["flat"].y), 3.0, 12.0)
		topped = await _until(func() -> bool: return view._topped, 1.0)
		if topped:
			break
	_check(topped, "산꼭대기에 오르면 진짜 산 이야기를 들려준다")
	await _shot("hilltop")


func _base() -> void:
	_note("■ 기지 짓기")
	var view: Node = _main.view
	await _key(KEY_C)
	await _wait(0.7)
	if not _check(_main.sheet() != null and _main.sheet().get("stops_walk") == false, "C 로 기지 종이를 편다"):
		return
	await _press("짓기", _main.sheet())
	await _wait(0.4)
	_check(_reads("우주선에서 내리면 바로 지을 수 있어요.") and not _reads("더 있어야 해요"), "재료가 우주선 가방에 있으면 내리라고 한다")
	await _shot("base_aboard")
	await _press("금속과 부품 모두 내리기")
	await _wait(0.3)
	_check(Schema.amount(view.yard.land()["inventory"], "metal") > 0, "금속이 기지로 옮겨진다")
	_check(_find("추천한 자리에 짓기") != null and _find("금속과 부품 모두 내리기") == null, "내리면 바로 지을 수 있다")
	await _shot("base_store")
	await _press("추천한 자리에 짓기")
	await _wait(0.4)
	_check(view.yard.land()["buildings"].size() == 1, "추천한 자리에 짓는다")
	await _press("채굴기")
	await _wait(0.3)
	_check(view.yard.build_type == "miner", "지을 시설을 고른다")
	await _shot("base_build")
	var piles: Array = view.yard.open_piles()
	_check(not piles.is_empty(), "캘 수 있는 더미가 노란 칸으로 보인다(%d곳)" % piles.size())
	# 더미의 땅이 종이나 집에 가리지 않고 보일 때까지 E 로 둘러본다. 집이나 산에 가린 더미면 다음 더미로 간다.
	var found := false
	var seen_at := Vector3.ZERO
	for pile: Dictionary in piles.slice(0, 4):
		await _walk_to(pile["way"], 26.0, 24.0)
		view.walker.stop()
		await _wait(0.4)
		var pile_flat := PlanetMap.from_sphere(pile["way"])
		var pile_at: Vector3 = view.world.point(pile_flat.x, pile_flat.y, 0.4)
		_send_key(KEY_E, true)
		found = await _until(func() -> bool:
			var camera: Camera3D = view.walker.camera
			if camera.is_position_behind(pile_at) or not Rect2(420, 300, 640, 560).has_point(camera.unproject_position(pile_at)):
				return false
			return view._cell_under(camera.unproject_position(pile_at)) == PlanetMap.cell_of(pile_flat)
		, 9.0)
		_send_key(KEY_E, false)
		if found:
			seen_at = pile_at
			break
		_note("  (더미까지 %.0f m, 보이지 않음)" % view.walker.distance_to(pile["way"]))
	_check(found, "E 로 둘러보면 더미가 보인다")
	await _wait(0.6)
	var placed := false
	for turn: int in range(14):                      # 돌던 카메라가 멈추며 더미가 지평선 뒤로 넘어갔으면 조금씩 되돌아본다. 바쁜 컴퓨터에서는 많이 지나친다
		# 눈에 보인 바로 그 자리를 먼저 누른다. 멀리 납작하게 보이는 더미는 화면을 듬성듬성 훑으면 놓친다
		var spots: Array = [[PlanetMap.cell_of(PlanetMap.from_sphere(seen_at.normalized())), seen_at]] if found else []
		for cell: Vector2i in _cells_on_screen(view):
			var flat := PlanetMap.cell_center(cell.x, cell.y)
			spots.append([cell, view.world.point(flat.x, flat.y, 0.4)])
		for spot: Array in spots:
			var cell: Vector2i = spot[0]
			if view.yard.problem(cell).is_empty():
				var at: Vector2 = view.walker.camera.unproject_position(spot[1])
				if view._cell_under(at) != cell:
					continue
				_mouse(at)
				await _wait(0.3)
				await _shot("base_pile")
				await _click(at)
				if Touch.on:                             # 손끝이 자리를 가리므로 한 번 누르면 자리만 보이고, 한 번 더 눌러야 짓는다
					_check(view.yard.land()["buildings"].size() == 1, "한 번 누르면 지을 자리만 보인다")
					_check(view._aimed == cell and view.walker.goal == Vector3.INF, "화면 어디를 눌러도 걸어가지 않고 그 자리를 고른다")
					await _wait(0.4)
					await _click(at)
				placed = view.yard.land()["buildings"].size() == 2
				break
		if placed:
			break
		await _hold(KEY_Q, 0.12)
		await _wait(0.5)
	_check(placed, "더미를 눌러 채굴기를 짓는다%s" % ("" if placed else " (땅 번호 %d)" % int(_state()["world_seed"])))
	await _click(Vector2(700, 420), MOUSE_BUTTON_RIGHT)
	_check(view.yard.build_type.is_empty(), "오른쪽 단추로 짓기를 그만둔다")
	await _press("살림", _main.sheet())
	await _wait(0.4)
	await _shot("base_home")
	await _press(Say.t("%d배") % 10, _main.sheet())
	_check(int(_state()["speed"]) == 10, "시간 빠르기를 바꾼다")
	await _press(Say.t("%d배") % 1, _main.sheet())
	await _key(KEY_C)
	await _wait(0.4)
	_check(_main.sheet() == null, "C 로 기지 종이를 접는다")


## 왼쪽 화면에 보이는 칸들(종이에 가리지 않는 곳)
func _cells_on_screen(view: Node) -> Array:
	var out: Array = []
	for y: int in range(260, 900, 24):
		for x: int in range(260, 1240, 24):
			var cell: Vector2i = view._cell_under(Vector2(x, y))
			if cell.x >= 0 and cell not in out:
				out.append(cell)
	return out


func _album() -> void:
	_note("■ 우표첩과 편지")
	_all_clear(_main.view)          # 기지의 시설이 선 다음이다
	await _key(KEY_B)
	await _wait(0.8)
	if not _check(_main.sheet() != null and _main.sheet().has_method("setup_album"), "B 로 우표첩을 편다"):
		return
	await _shot("album")
	await _press("새 편지 읽기")
	await _wait(0.8)
	var sheet: Control = _main.sheet()
	if not _check(sheet != null and sheet.has_method("setup_letter"), "편지가 펼쳐진다"):
		return
	await _shot("letter")
	var id: String = sheet._letter["id"]
	var wrong := (int(sheet._letter["right"]) + 1) % int(sheet._choices.size())
	await _tap_cell(sheet._choices[wrong])
	_check(sheet._choices[wrong].disabled and id not in _state()["letters"]["right"], "틀린 답은 다시 고르게 한다")
	await _tap_cell(sheet._choices[int(sheet._letter["right"])])
	await _wait(0.6)
	_check(id in _state()["letters"]["right"], "바른 답을 고르면 소인이 찍힌다")
	await _shot("letter_right")
	await _key(KEY_ESCAPE)
	await _wait(0.5)
	_check(_main.sheet() == null, "Esc 로 접는다")


func _save_and_load() -> void:
	_note("■ 저장하고 이어 하기")
	for twice: int in range(2):             # 안드로이드는 한 번 누른 것을 두 번 알려 준다
		get_window().propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _wait(0.6)
	_check(_main.sheet() != null, "휴대폰의 뒤로 가기로 가방(메뉴)을 연다")
	await get_tree().create_timer(0.3, true, false, true).timeout        # 검사는 시간을 빨리 돌리므로 진짜 시계로 기다린다
	get_window().propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _wait(0.6)
	_check(_main.sheet() == null, "한 번 더 누르면 가방을 덮는다")
	await _key(KEY_ESCAPE)
	await _wait(0.6)
	await _shot("pause")
	var before: Dictionary = _state().duplicate(true)
	var there: String = _main._view_kind
	await _press("처음 화면으로 가기")
	await _wait(1.6)
	_check(not _main._in_game, "첫 화면으로 나간다")
	await _press("이어서 배달하기")
	_check(await _until(func() -> bool: return _main._in_game and _main._view_kind == there, 6.0), "있던 곳에서 이어진다(%s)" % there)
	var now: Dictionary = _state()
	var kept := true
	for id: String in before["bonds"]:
		kept = kept and int(before["bonds"][id]["points"]) == int(now["bonds"][id]["points"]) and before["bonds"][id]["found"].size() == now["bonds"][id]["found"].size()
	for id: String in before["colonies"]:
		kept = kept and before["colonies"][id]["buildings"].size() == now["colonies"][id]["buildings"].size()
	_check(kept and int(now["mail"]) == int(before["mail"]) and int(now["tick"]) - int(before["tick"]) < 4, "배달·친밀도·기지가 그대로이다")
	await _landed()
	await _start_over()


func _to_title() -> void:
	await _key(KEY_ESCAPE)
	await _wait(0.6)
	await _press("처음 화면으로 가기")
	await _wait(1.6)


## 새로 시작해도 하던 여행은 남는다: 물을 때 그만두기, 보관하고 떠나기, 두 번 저장한 다음 지난 여행을 꺼내기.
func _start_over() -> void:
	_note("■ 새로 시작하고 지난 여행 꺼내기")
	if not _session().save_store.worth(_state()):          # 이 단계만 돌리면 아직 아무도 만나지 않은 여행이다
		_session().dispatch({"type": "GREET", "place_id": Schema.EARTH, "neighbour_id": 0})
	await _to_title()
	var store: RefCounted = _session().save_store
	var old: Dictionary = store.current()
	_check(_reads(_session().trip_name(old)), "첫 화면에 하던 여행이 적혀 있다(%s)" % _session().trip_name(old))
	await _shot("title_kept")
	await _press("새로 시작하기")
	await _wait(1.0)
	await _key(KEY_RIGHT)
	await _wait(0.6)
	var hero: Dictionary = _main.view._heroes[_main.view._index]
	await _press(_main.view._go.text)
	await _wait(1.0)
	_check(_find("보관하고 떠나기") != null, "떠나기 앞에서 하던 여행을 보관할지 묻는다")
	await _shot("title_leaving")
	await _key(KEY_ESCAPE)
	await _wait(0.6)
	_check(_main.sheet() == null and not _main._in_game and store.current() == old, "그만두면 하던 여행이 그대로 있다")
	_check(get_viewport().gui_get_focus_owner() == _main.view._go, "보관을 취소하면 고른 집배원과 떠날 단추로 돌아온다")
	await _press(_main.view._go.text)
	await _wait(1.0)
	await _press("보관하고 떠나기")
	_check(await _until(func() -> bool: return _main._in_game and _state()["hero"] == hero["id"] and int(_state()["mail"]) == 0, 8.0), "새 집배원으로 떠난다")
	await _landed()
	for time: int in range(2):
		_main.save_now()
	_check(store.current()["hero"] == hero["id"] and store.load_backup()["state"]["hero"] == hero["id"], "저장과 예비 저장이 모두 새 여행이 되었다")
	await _to_title()
	await _press("지난 여행 꺼내기")
	await _wait(1.0)
	await _shot("title_shelf")
	await _key(KEY_ESCAPE)
	await _wait(0.7)
	_check(_main.sheet() == null and get_viewport().gui_get_focus_owner() == _find("지난 여행 꺼내기"), "보관함을 덮어도 꼬리표에서 다시 열 수 있다")
	await _press("지난 여행 꺼내기")
	await _wait(0.8)
	await _press("꺼내기", _main.sheet())
	_check(await _until(func() -> bool: return _main._in_game and _state()["hero"] == old["hero"], 8.0), "지난 여행이 이어진다")
	_check(int(_state()["mail"]) == int(old["mail"]) and str(_state()["mark"]) == str(old["mark"]) and _state()["bonds"].keys() == old["bonds"].keys(), "편지, 그림, 이웃이 그대로이다")
	await _landed()
	await _full_shelf()


## 한 자리가 비었는데 백신이나 동기화 프로그램이 하던 여행의 파일을 붙들고 있을 때. 놓아주면 끄지 않고 바로 다시 눌러도 된다.
## 열어 둔 파일을 옮기지 못하는 것은 윈도우뿐이라, 안드로이드에서는 붙들 수 없다.
func _held_start(store: RefCounted, mine: Dictionary) -> void:
	if OS.get_name() != "Windows":
		_note("  파일이 잠기지 않는 기기라 건너뛴다")
		return
	_main.show_title()
	await _wait(1.6)
	await _press("새로 시작하기")
	await _wait(1.0)
	var held := FileAccess.open(store.path, FileAccess.READ)
	for time: int in range(2):
		await _press(_main.view._go.text)
		await _wait(1.0)
		_check(_find("보관하고 떠나기") != null and not _reads("보관함이 가득 찼어요. 새로 떠나면 아래 여행은 지워지고, 되돌릴 수 없어요."), "빈자리가 하나 있으면 %d번째 눌러도 지울 여행을 묻지 않는다" % (time + 1))
		await _press("보관하고 떠나기")
		await _wait(1.5)
		_check(not _main._in_game and store.current() == mine and store.shelf().size() == store.SHELF - 1, "파일이 붙들려 있으면 떠나지 않고, 지난 여행도 그대로다")
		if time == 0:
			await _shot("title_held")
	held.close()
	await _press(_main.view._go.text)
	await _wait(1.0)
	_check(_find("보관하고 떠나기") != null and store.pushed_out().is_empty(), "놓아준 다음에도 지울 여행을 묻지 않는다")
	await _key(KEY_ESCAPE)
	await _wait(0.7)


## 보관함이 가득 찬 채로 새로 떠나려 할 때: 무엇이 지워지는지 적혀 있고, 그냥 Enter 를 누르면 아무것도 지워지지 않는다.
func _full_shelf() -> void:
	await _to_title()
	var store: RefCounted = _session().save_store
	var mine: Dictionary = store.current()
	while store.shelf().size() < store.SHELF:
		if store.shelf().size() == store.SHELF - 1:
			await _held_start(store, mine)
		var state := Schema.new_state(store.shelf().size() + 1)
		state["hero"] = ["dalgrak", "nabi", "kkomul"][store.shelf().size()]
		state["first_letter"] = true
		state["mail"] = store.shelf().size() + 1
		var file := FileAccess.open(store.shelf_path(store.shelf().size() + 5), FileAccess.WRITE)
		file.store_string(JSON.stringify(state))
		file.close()
	var files := func() -> Array: return store.shelf().map(func(one: Dictionary) -> Array: return [one["number"], FileAccess.get_md5(store.shelf_path(one["number"]))])
	var before: Array = files.call()
	_main.show_title()
	await _wait(1.6)
	await _press("새로 시작하기")
	await _wait(1.0)
	await _press(_main.view._go.text)
	await _wait(1.0)
	_check(before.size() == store.SHELF and _reads("보관함이 가득 찼어요. 새로 떠나면 아래 여행은 지워지고, 되돌릴 수 없어요."), "가득 찼으면 여행 하나가 지워진다고 먼저 말한다")
	_check(_reads(_session().trip_name(store.pushed_out()["state"])), "지워질 여행이 누구의 어떤 여행인지 적혀 있다")
	_check(_find("보관하고 떠나기") == null, "지워지는데 보관한다고 말하지 않는다")
	var who: String = _session().worlds.hero(store.pushed_out()["state"]["hero"]).get("name", "")
	var drop := Say.t("%s의 여행을 지우고 떠나기") % Say.named(who)
	if not _check(not who.is_empty() and _find(drop) != null, "지우는 단추에도 그 집배원의 이름이 있다(%s)" % who):
		return
	await _shot("title_full")
	await _press(drop)
	await _wait(0.10)
	await _key(KEY_ESCAPE)
	await _wait(1.1)
	if not _check(not _main._in_game and _find("새로 시작하기") != null and store.current() == mine and files.call() == before, "출발 춤 도중 취소하면 첫 화면과 네 여행이 그대로 남는다"):
		return
	await _press("새로 시작하기")
	await _wait(1.0)
	await _press(_main.view._go.text)
	await _wait(0.8)
	await _press(drop)
	await _wait(0.10)
	var pick: int = _main.view._index
	await _key(KEY_RIGHT)
	await _wait(1.1)
	if not _check(not _main._in_game and _main.view._index != pick and not _main.view._go.disabled and store.current() == mine and files.call() == before, "출발 춤 도중 집배원을 바꾸면 새로 확인하기 전에는 떠나지 않는다"):
		return
	_check(get_viewport().gui_get_focus_owner() == _main.view._go, "출발 중 집배원을 바꿔도 떠나기 단추에서 다시 고른다")
	await _press(_main.view._go.text)
	await _wait(1.0)
	# 첫 저장을 못 하는 동안은 확인까지 마쳐도 지우지 않는다. 풀리면 글쇠로 다시 시도한다.
	var temp := ProjectSettings.globalize_path(store.temp_path)
	if not _check(DirAccess.make_dir_absolute(temp) == OK, "시험용 임시 저장만 막는다"):
		return
	await _press(drop)
	await _wait(1.5)
	_check(DirAccess.remove_absolute(temp) == OK, "시험용 임시 저장 잠금을 푼다")
	if not _check(not _main._in_game and store.current() == mine and files.call() == before, "첫 저장이 안 되면 출발하지 않고 네 여행이 남는다"):
		return
	await _shot("title_retry")
	_check(not _main.view._go.disabled and get_viewport().gui_get_focus_owner() == _main.view._go, "떠나기 단추에서 다시 누를 수 있다")
	await _key(KEY_ENTER)
	await _wait(0.8)
	if not _check(_find(drop) != null and files.call() == before, "다시 누르면 누구의 여행이 지워질지 다시 묻는다"):
		return
	await _key(KEY_ENTER)
	_check(await _until(func() -> bool: return _main._in_game and _state()["hero"] == mine["hero"] and int(_state()["mail"]) == int(mine["mail"]), 8.0), "그냥 Enter 를 누르면 하던 여행이 이어진다")
	_check(files.call() == before, "보관함의 여행 셋이 그대로 있다")
	await _landed()
	await _recover()


## 주소 한 곳만 틀려도 예비 파일까지 덮지 않고, 그 파일을 쓸지 먼저 묻는다.
func _recover() -> void:
	_note("■ 없는 주소에서 예비 여행 꺼내기")
	await _to_title()
	var store: RefCounted = _session().save_store
	var shown: Dictionary = store.current()
	if not _check(not shown.is_empty() and store.save(shown)["ok"] and store.load_backup()["state"] == shown, "시험할 예비 여행을 남겼다"):
		return
	var wrong := shown.duplicate(true)
	wrong["ship"]["body_id"] = "sol.moon"
	var file := FileAccess.open(store.path, FileAccess.WRITE)
	if not _check(file != null, "시험용 저장만 열었다"):
		return
	file.store_string(JSON.stringify(wrong))
	file.close()
	var original := FileAccess.get_file_as_bytes(store.path)
	var backup := FileAccess.get_file_as_bytes(store.backup_path)
	var restore := "하나 전 저장에서 이어 하기"
	await _press("이어서 배달하기")
	await _wait(1.2)
	if not _check(not _main._in_game and _main.sheet() != null and _find(restore, _main.sheet()) != null, "없는 주소로 떠나지 않고 복구를 묻는다"):
		return
	_check(get_viewport().gui_get_focus_owner() == _find(restore, _main.sheet()), "글쇠로도 예비 여행을 이어갈 수 있다")
	await _shot("title_recover")
	await _key(KEY_ESCAPE)
	await _wait(0.8)
	if not _check(not _main._in_game and _main.sheet() == null and original == FileAccess.get_file_as_bytes(store.path) and backup == FileAccess.get_file_as_bytes(store.backup_path), "거절하면 어느 쪽 파일도 건드리지 않는다"):
		return
	_check(get_viewport().gui_get_focus_owner() == _find("이어서 배달하기"), "복구를 취소하면 이어서 배달하기 단추로 돌아온다")
	await _press("이어서 배달하기")
	await _wait(1.2)
	if not await _press(restore, _main.sheet()):
		return
	_check(await _until(func() -> bool: return _main._in_game and _state()["hero"] == shown["hero"] and _state()["world_seed"] == shown["world_seed"] and _state()["mail"] == shown["mail"] and _state()["ship"]["body_id"] == shown["ship"]["body_id"], 8.0), "예비 저장의 같은 세계·집배원·배달 수·행성에서 이어진다")
	await _landed()


## 지워진 편지를 들고 새 마을로 가는 지도. 우표값을 내는 세 가지 방법에서 쪽지와 출발 단추까지 본다.
func _fees() -> void:
	_note("■ 처음 만나는 마을의 우표값 안내 (옮김)")
	var towns := ["proxima.b", "sol.neptune", "sol.mercury"]
	_move(Schema.EARTH, false, func(state: Dictionary) -> void:
		state["mail"] = 12
		state["ship"]["fuel"] = 50
		state["lost"] = Schema.new_lost()
		state["lost"]["held"] = "l07"
		for place: String in ["sol.pluto", "sol.venus", "sol.mars", "sol.uranus"]:
			state["bonds"][place] = Schema.new_bond().merged({"points": 185, "greeted": [0, 1], "plays": 1, "best": 1}, true)
			if place not in state["discovered"]:
				state["discovered"].append(place)
		for place: String in towns:
			state["bonds"].erase(place)
			state["discovered"].erase(place))
	await _wait(1.2)
	var paper: Control = _main.view.card
	for place: String in towns:
		_main.view.select(place, true)
		await _wait(0.9)
		var quote: Dictionary = _session().navigation.quote(_state(), place)
		_check(quote["short"] == (place == "sol.neptune") and (quote["help"] > 0) == (place == "proxima.b"), "%s 우표값을 대는 방법이 다르다" % place)
		_check(_reads("처음 가는 곳이에요. 지워진 편지를 보여 주면 단서만 받고, 우표값은 돌려받지 않아요."), "%s 첫 방문에는 단서만 얻는다고 적혀 있다" % place)
		var box := paper.get_global_rect()
		_check(paper.visible and box.position.y >= _main.hud.task_bottom() and paper.get_viewport_rect().encloses(box), "%s 목적지 종이 전체가 보인다 %s" % [place, box])
		_check(absf(box.end.x - paper.get_viewport_rect().end.x + 36.0 + Touch.side) <= 1.0, "%s 짧은 종이도 긴 종이와 오른쪽 끝이 같다" % place)
		if Touch.on:
			_check(box.end.y <= paper.get_viewport_rect().end.y - 27.0, "%s 손가락으로 떠날 때도 지도의 아래 여백이 남는다" % place)
			_check(not _main.hud._tools.get_global_rect().intersects(box), "%s 아래쪽 도구와 종이가 겹치지 않는다" % place)
		var leave: BaseButton = _find("그래도 떠나기" if quote["short"] else _go_to(place), paper)
		_check(leave != null and not leave.disabled and box.grow(1.0).encloses(leave.get_global_rect()), "%s 출발 단추까지 누를 수 있다" % place)
		await _shot("fee_" + place.get_slice(".", 1))
	# 본편은 프록시마, 이번에 찍은 곳은 수성. 도중에 길을 바꿔도 두 곳이 바뀌지 않아야 한다.
	await _leave("sol.mercury")
	if not _check(await _until(func() -> bool: return _main.view.get("flight") != null, 6.0), "고른 수성으로 떠난다"):
		return
	await _wait(1.3)
	var hud: Control = _main.hud
	var trip: Control = _main.view.flight._paper
	var title: String = hud._task_title.text.replace(String.chr(0x2060), "")
	_check(title.contains(Say.named(_session().catalog.short_name("sol.mercury"))), "지금 가는 수성이 큰 글로 보인다")
	_check(hud._task_hint.text.replace(String.chr(0x2060), "").contains(Say.named(_session().catalog.short_name("proxima.b"))), "맡은 편지의 목적지는 작은 글로 보인다")
	_check(not trip.get_global_rect().intersects(hud._tools.get_global_rect()), "봉투를 든 채 떠나도 메뉴가 비행 쪽지와 겹치지 않는다: %s, 메뉴 %s" % [trip.get_global_rect(), hud._tools.get_global_rect()])
	_check(trip.get_viewport_rect().encloses(trip.get_global_rect()), "비행 쪽지가 화면 안에 남는다")
	await _shot("fee_flight")
	await _key(KEY_F)
	_check(await _until(func() -> bool: return _state()["ship"]["mode"] == Schema.ORBIT, 20.0), "수성에 닿는다")
	await _wait(1.0)
	_check(_state()["ship"]["body_id"] == "sol.mercury" and int(_state()["ship"]["fuel"]) == 20 and int(_state()["lost"]["spent"]) == 0, "수성에서 처음 만난 이웃은 우표값 30을 돌려주지 않는다")


## 날다가 끄고, 다시 켜서 이어 난다.
func _halfway() -> void:
	_note("■ 날다가 저장하고 이어 날기 (옮김)")
	_move("sol.earth.moon", false, func(state: Dictionary) -> void: state["ship"]["fuel"] = 40)
	await _wait(1.4)
	_main.view.select("sol.mars", true)
	await _wait(0.8)
	await _leave("sol.mars")
	_check(await _until(func() -> bool: return _main.view.get("flight") != null, 4.0), "화성으로 떠난다")
	await _wait(3.2)
	var left: int = int(_state()["ship"]["travel_ticks_remaining"])
	await _key(KEY_ESCAPE)
	await _wait(0.5)
	await _press("처음 화면으로 가기")
	await _wait(1.6)
	await _press("이어서 배달하기")
	_check(await _until(func() -> bool: return _main._in_game and _main.view.get("flight") != null, 6.0), "나는 중으로 이어진다")
	var now: int = int(_state()["ship"]["travel_ticks_remaining"])
	_check(now <= left and left - now < 4 and _state()["ship"]["destination_id"] == "sol.mars", "남은 길이 그대로이다(%d → %d)" % [left, now])
	await _wait(1.2)
	await _shot("flight_again")
	await _key(KEY_F)
	_check(await _until(func() -> bool: return _state()["ship"]["mode"] == Schema.ORBIT and _state()["ship"]["body_id"] == "sol.mars", 14.0), "이어 날아 화성에 닿는다")
	await _wait(1.2)
	# 화성 둘레를 돌다가 껐다 켜도 배가 있던 쪽에 떠 있다
	await _hold(KEY_D, 1.0)
	await _wait(0.3)
	var lon: float = _main.view._lon
	await _key(KEY_ESCAPE)
	await _wait(0.5)
	await _press("처음 화면으로 가기")
	await _wait(1.6)
	await _press("이어서 배달하기")
	await _until(func() -> bool: return _main._in_game and _main._view_kind == "cosmos", 6.0)
	await _wait(0.6)
	# 가만히 두어도 배는 1초에 0.1씩 천천히 돈다
	_check(absf(angle_difference(lon, _main.view._lon)) < 0.4, "배가 떠 있던 자리가 그대로이다(%.2f → %.2f)" % [lon, _main.view._lon])


## 모자란 연료로 떠나 길에서 멈춘 다음, 돛과 이웃의 구조와 스윙바이로 저마다 끝까지 간다.
func _drift() -> void:
	_note("■ 가는 길에 연료가 떨어지면 (옮김)")
	await _run_dry(false)
	# 친구가 있으면 가장 친한 친구가, 아직 없으면 국장님이 온다
	var home: String = _session().navigation.drift.helper_of(_state())
	var helper: String = _session().navigation.drift.helper_name(home)
	await _press("도움 부르기")
	await _wait(0.6)
	_check(_state()["ship"]["way"] == "friend" and _state()["ship"]["destination_id"] == home, "도와주러 온 %s 집으로 데려간다(%s)" % [helper, home])
	await _wait(1.8)
	await _shot("drift_friend")
	await _key(KEY_F)
	_check(await _until(func() -> bool: return _state()["ship"]["mode"] == Schema.ORBIT, 20.0) and int(_state()["ship"]["fuel"]) > 20, "이웃의 집에 닿고 연료를 나눠 받는다(%d)" % int(_state()["ship"]["fuel"]))
	await _wait(0.8)
	await _run_dry(true)
	await _press("돛 펴기")
	await _wait(2.6)
	_check(_main.view.flight._sail != null and _state()["ship"]["way"] == "sail", "돛을 편다")
	await _shot("drift_sail")
	await _key(KEY_F)
	_check(await _until(func() -> bool: return _state()["ship"]["mode"] == Schema.ORBIT and _state()["ship"]["body_id"] == "sol.mercury", 20.0), "돛으로 수성에 닿는다")
	await _wait(0.8)
	await _run_dry(false)
	await _press("행성 스쳐 가기")
	await _wait(1.0)
	var game: Control = _main.sheet()
	if not _check(game != null and game.has_method("start_play"), "스윙바이 놀이가 열린다"):
		return
	await _key(KEY_ESCAPE)
	await _wait(0.6)
	_check(_main.sheet() == null and not _find("갈 방법 고르기").disabled, "그만두면 배는 그대로 떠 있다")
	await _key(KEY_F)
	await _wait(0.6)
	await _press("행성 스쳐 가기")
	await _wait(1.0)
	game = _main.sheet()
	await _press("시작하기")
	await _until(func() -> bool: return game.phase == "play", 4.0)
	game.auto = true
	Engine.time_scale = 3.0
	await _wait(2.4)
	await _shot("drift_swingby")
	_check(await _until(func() -> bool: return game.phase == "result", 90.0), "스윙바이가 끝난다(별 %d)" % game._earned)
	Engine.time_scale = 1.0
	await _wait(1.0)
	await _press(game._home_words())
	await _wait(0.8)
	_check(_state()["ship"]["way"] == "swingby", "얻은 빠르기로 다시 간다")
	await _key(KEY_F)
	_check(await _until(func() -> bool: return _state()["ship"]["mode"] == Schema.ORBIT and _state()["ship"]["body_id"] == "sol.mercury", 20.0), "수성에 닿는다")


## 지구에서 연료 20 으로 수성에 떠나, 불꽃이 꺼지고 방법을 고르는 종이가 펴질 때까지.
func _run_dry(reload: bool) -> void:
	_move(Schema.EARTH, false, func(state: Dictionary) -> void: state["ship"]["fuel"] = 20)
	await _wait(1.2)
	_main.view.select("sol.mercury", true)
	await _wait(0.8)
	_check(_find(_go_to("sol.mercury")).disabled, "모자라면 그냥은 못 떠난다")
	await _leave("sol.mercury", "그래도 떠나기")
	_check(await _until(func() -> bool: return _main.view.get("flight") != null, 5.0), "모자란 채로 떠난다")
	await _wait(1.0)
	await _key(KEY_F)
	_check(await _until(func() -> bool: return _main.view.flight != null and _main.view.flight._adrift, 20.0), "길에서 연료가 떨어진다")
	if reload:
		await _wait(0.4)
		await _key(KEY_ESCAPE)
		await _wait(0.5)
		await _press("처음 화면으로 가기")
		await _wait(1.6)
		await _press("이어서 배달하기")
		_check(await _until(func() -> bool: return _main._in_game and _main.view.get("flight") != null and _main.view.flight._adrift, 6.0), "이어서 하면 멈춘 배로 돌아온다")
	_check(await _until(func() -> bool: return _main.sheet() != null and _main.sheet().has_method("setup_drift"), 6.0), "방법을 고르는 종이가 펴진다")
	await _wait(0.6)
	await _shot("drift_choose")


## 별의 기억에서 진짜 외계행성을 골라 날아가 내리고, 이웃과 놀아 우체통을 세운다.
func _exo() -> void:
	_note("■ 진짜 외계행성 (옮김)")
	const EXO := "exo:Kepler-186 f"
	_move("trappist1.e", false, func(state: Dictionary) -> void:
		for id: String in _session().worlds.world_ids():
			if not state["bonds"].has(id):
				state["bonds"][id] = Schema.new_bond()
			state["bonds"][id]["points"] = 140
		state["ship"]["fuel"] = _session().balance.fuel_capacity_for(state)
		state["goal"] = {"place": EXO, "told": true}
		state["reached"].erase(EXO)
	)
	await _wait(1.2)
	await _key(KEY_P)
	await _wait(0.8)
	if not _check(_main.sheet() != null and _main.sheet().has_method("setup_rack"), "P 로 별의 기억을 편다"):
		return
	_check(_main.sheet().picked == EXO, "펴자마자 목표로 꽂아 둔 엽서가 앞에 있다(%s)" % _main.sheet().picked)
	await _press("골라 보기")
	await _wait(0.6)
	_main.sheet()._search.grab_focus()
	await _type("케플러 186" if Say.tongue == "ko" else "kepler 186")
	await _wait(0.8)
	await _press(_session().catalog.short_name("exo:Kepler-186 b"))
	_check(await _until(func() -> bool: return _main.sheet()._live != null, 4.0) and _main.sheet().picked == "exo:Kepler-186 b", "찾은 행성의 엽서까지 회전대가 돌아간다(%s)" % _main.sheet().picked)
	await _key(KEY_ESCAPE)
	await _wait(0.4)
	_main.open_planets(EXO)
	await _wait(1.6)
	await _shot("exo_card")
	await _press("가는 길 보기")
	await _wait(0.8)
	_check(_main.sheet().face == "back" and _reads("모은 연료"), "엽서를 뒤집으면 가는 길이 적혀 있다")
	await _shot("exo_way")
	await _press("지도에서 보기")
	await _wait(2.0)
	_check(_main.sheet() == null and _main.view.body_pick() == EXO, "지도에서 그 행성을 고른다(%s)" % _main.view.body_pick())
	await _shot("exo_map")
	await _leave(EXO)
	_check(await _until(func() -> bool: return _main.view.get("flight") != null, 5.0), "외계행성으로 떠난다")
	await _wait(1.0)
	await _key(KEY_F)
	_check(await _until(func() -> bool: return _state()["ship"]["mode"] == Schema.ORBIT and _state()["ship"]["body_id"] == EXO, 24.0), "외계행성에 닿는다")
	_check(_state()["goal"].is_empty() and _state()["reached"].has(EXO), "목표로 꽂아 둔 곳에 닿으면 소인이 남는다")
	await _wait(1.6)
	await _shot("exo_arrive")
	await _press(Say.t("%s에 내리기") % Say.named(_session().catalog.short_name(EXO)))
	_check(await _until(func() -> bool: return _main._view_kind == "surface:" + EXO, 5.0), "외계행성에 내린다")
	var view: Node = _main.view
	await _landed()
	await _wait(1.0)
	await _shot("exo_ground")
	var fuel := int(_state()["ship"]["fuel"])
	var tank: int = _session().balance.fuel_capacity_for(_state())
	_note("  케플러의 세계 번호 %d" % int(_state()["world_seed"]))
	for index: int in range(view.folk.people.size()):
		var target: Vector3 = view.folk.way_of(index)
		_check(await _walk_to_neighbour(index, 11.0, 30.0), "%d번째 이웃 앞까지 간다" % (index + 1))
		await _wait(0.3)
		_note("  이웃 %d · 처음 자리 %.2f m · 지금 자리 %.2f m · %s" % [index + 1, view.walker.distance_to(target), view.walker.distance_to(view.folk.way_of(index)), view._use.get("words", "")])
		await _meet("exo_contact" if index == 0 else "")
		if not _check(_main.sheet() != null and _main.sheet().get("_index") == index, "%d번째 이웃과 직접 이야기한다" % (index + 1)):
			await _shot("exo_missing_%d" % (index + 1))
		if index + 1 < view.folk.people.size():
			_check(_main.sheet() != null, "이야기를 나눈다")
			_main.close_sheet()
			await _wait(0.5)
	await _play_here("exo_game")
	await _wait(1.0)
	await _shot("exo_after")
	var bond: Dictionary = Schema.bond_of(_state(), EXO)
	_check(bond["greeted"].size() == view.folk.people.size() and int(bond["plays"]) == 1, "모두와 인사하고 놀았다")
	_check(int(_state()["ship"]["fuel"]) > fuel or fuel == tank, "연료를 받는다(%d → %d)" % [fuel, int(_state()["ship"]["fuel"])])
	_check(_session().balance.has_box(EXO, bond) == view._boxed, "우체통이 선 모습과 기록이 같다(%s, 친밀도 %d)" % [view._boxed, int(bond["points"])])


## 별의 기억을 돌리고, 뒤집고, 목표를 꽂고, 끝없는 상상의 별까지 가 본다.
func _rack() -> void:
	_note("■ 별의 기억 (옮김)")
	_move(Schema.MOON, true, func(state: Dictionary) -> void:
		state["ship"]["fuel"] = 12
		state["goal"] = {}
		state["reached"] = {}
	)
	await _landed()
	_check(not _main.hud._goal.visible, "목표가 없으면 목표 쪽지도 없다")
	await _key(KEY_P)
	await _wait(1.6)
	var sheet: Control = _main.sheet()
	if not _check(sheet != null and sheet.has_method("setup_rack"), "땅에서도 P 로 별의 기억을 편다"):
		return
	var rack: Control = sheet._rack
	var first: String = sheet.picked
	await _shot("rack_open")
	# 튕기면 돌다가 한 장 앞에 멈춘다
	var at: Vector2 = rack.get_global_transform() * rack.spot_of(rack.tier)
	if Touch.on:
		await _finger(0, at, true)
		for step: int in range(1, 9):
			var move := InputEventScreenDrag.new()
			move.index = 0
			move.position = get_viewport().get_final_transform() * (at + Vector2(-60.0 * step, 0))
			move.relative = get_viewport().get_final_transform().get_scale() * Vector2(-60.0, 0)
			Input.parse_input_event(move)
			await get_tree().process_frame
		await _finger(0, at + Vector2(-480, 0), false)
	else:
		await _drag(at, Vector2(-420, 0))
	_check(await _until(func() -> bool: return not rack.moving() and sheet._live != null, 8.0) and sheet.picked != first, "밀면 돌다가 다른 엽서 앞에 멈춘다(%s → %s)" % [first, sheet.picked])
	await _wait(1.0)
	await _shot("rack_spun")
	if not Touch.on:
		var before: int = rack.index_of()
		await _key(KEY_RIGHT)
		await _until(func() -> bool: return not rack.moving(), 4.0)
		_check(rack.index_of() == posmod(before + 1, 29), "오른쪽 글쇠로 한 장 넘긴다(%d → %d)" % [before, rack.index_of()])
		await _key(KEY_DOWN)
		await _until(func() -> bool: return not rack.moving(), 4.0)
		_check(rack.tier == 1, "아래 글쇠로 아래층으로 내려간다")
	# 옆에 꽂힌 엽서를 누르면 앞으로 온다
	await _press("사람이 찾은 행성")
	await _until(func() -> bool: return not rack.moving(), 4.0)
	var here: int = rack.index_of()
	await _click(rack.get_global_transform() * rack.spot_of(1, 1.0))
	await _until(func() -> bool: return rack.index_of() == here + 1 and not rack.moving(), 4.0)
	_check(rack.index_of() == here + 1, "옆 엽서를 누르면 앞으로 온다(%d → %d)" % [here, rack.index_of()])
	# 마지막 장 다음에는 상상의 별이 이어진다
	var real: int = sheet._cards.real_size(1)
	rack.turn_to(1, real - 1, false)
	await _wait(1.4)
	_check(sheet._where.text.contains(Ui.thousands(real)), "맨 끝에 사람이 찾은 마지막 행성이 있다(%s)" % sheet._where.text)
	rack.step(1)
	await _until(func() -> bool: return sheet.picked == "far:1" and sheet._live != null, 5.0)
	_check(sheet.picked == "far:1" and _reads("상상한 별이에요. 진짜로 있을 자리는 아직 아무도 몰라요."), "그다음 장부터는 아직 아무도 못 본 별이다(%s)" % sheet.picked)
	await _wait(1.0)
	await _shot("rack_beyond")
	await _press("아직 아무도 못 본 별")
	await _until(func() -> bool: return not rack.moving(), 4.0)
	_check(sheet.picked == "mine", "맨 아래층의 첫 자리는 내 별의 자리다(%s)" % sheet.picked)
	await _press("아무 데나 돌리기")
	_check(await _until(func() -> bool: return not rack.moving() and sheet._live != null and sheet.picked.begins_with("far:"), 9.0), "아무 데나 돌리면 상상의 별 하나에 멈춘다(%s)" % sheet.picked)
	await _wait(1.0)
	await _shot("rack_far")
	# 목표를 꽂으면 땅에 쪽지가 뜨고, 다 모이면 국장님이 알려 준다
	await _key(KEY_ESCAPE)
	await _wait(0.5)
	_main.open_planets("sol.pluto")
	await _wait(1.4)
	await _press("가는 길 보기")
	await _wait(0.8)
	await _press("여기를 목표로 꽂기")
	await _wait(0.6)
	_check(_state()["goal"].get("place", "") == "sol.pluto" and _reads("목표로 꽂아 두었어요. 다 모이면 국장님이 알려 줘요."), "목표로 꽂는다")
	await _shot("rack_goal")
	await _key(KEY_ESCAPE)
	await _wait(0.6)
	_check(_main.sheet() == null and _main.hud._goal.visible and _main.hud._goal._cells < 10, "땅에 목표 쪽지가 뜬다(찬 칸 %d)" % _main.hud._goal._cells)
	await _shot("rack_slip")
	await _click(_main.hud._goal.get_global_rect().get_center())
	await _wait(1.0)
	_check(_main.sheet() != null and _main.sheet().face == "back" and _main.sheet().picked == "sol.pluto", "쪽지를 누르면 그곳에 가는 길이 펼쳐진다")
	await _key(KEY_ESCAPE)
	_move(Schema.MOON, true, func(state: Dictionary) -> void:
		for id: String in [Schema.MOON, "sol.mars", "sol.venus", "sol.mercury"]:
			if not state["bonds"].has(id):
				state["bonds"][id] = Schema.new_bond()
			state["bonds"][id]["points"] = 140
		state["ship"]["fuel"] = _session().balance.fuel_capacity_for(state)
	)
	_check(await _until(func() -> bool: return _state()["goal"].get("told", false), 6.0), "다 모이면 국장님이 한 번 알려 준다")
	var told := (Say.t("국장님이 알려 줘요: %s 갈 연료가 다 모였어요. 지도를 펴고 떠나 봐요!")).get_slice("%s", 0).strip_edges()
	# 앞에서 온 편지의 쪽지들이 먼저 한 장씩 뜬다. 그 뒤에 줄을 선 것도 끝내 보여야 한다
	_check(await _until(func() -> bool: return _reads(told), 60.0), "그 소식이 쪽지로 뜬다")
	await _shot("rack_ready")
	await _click(_main.hud._goal.get_global_rect().get_center())
	await _wait(1.0)
	await _press("목표에서 빼기")
	await _wait(0.5)
	_check(_state()["goal"].is_empty(), "목표에서 뺀다")
	await _key(KEY_ESCAPE)
	await _wait(0.5)
	_check(not _main.hud._goal.visible, "쪽지도 함께 사라진다")
	# 마음에 드는 상상의 별을 그대로 내 별로 삼는다
	_move(Schema.MOON, true, func(state: Dictionary) -> void:
		state["mail"] = maxi(int(state["mail"]), 6)
		state["home"] = {}
	)
	await _wait(0.6)
	_main.open_planets("far:48291003377")
	await _wait(1.6)
	await _spin_and_press()
	_check(_main.sheet() != null and _main.sheet().has_method("setup_rack") and _state()["home"].is_empty(), "도는 동안 누르면 앞의 별을 고르지 않는다")
	_main.open_planets("far:48291003377")
	await _wait(1.6)
	await _press("내 별로 삼기")
	await _wait(1.0)
	var liked: Dictionary = preload("res://src/content/far_stars.gd").home_of(48_291_003_377)
	var made: Variant = _main.sheet().get("draft") if _main.sheet() != null else null
	_check(made is Dictionary and ["star", "reach", "tilt", "moons", "words"].all(func(key: String) -> bool: return made[key] == liked[key]), "상상한 별의 모습에서 내 별을 빚기 시작한다")
	await _shot("rack_mine")


## 회전대를 튕겨 놓고, 도는 동안 앞 엽서의 단추가 있던 자리와 Enter 와 맨 앞의 엽서를 차례로 누른다
func _spin_and_press() -> void:
	var sheet: Control = _main.sheet()
	var rack: Control = sheet._rack
	var from: String = sheet.picked
	var act: Vector2 = (sheet._act as Control).get_global_rect().get_center()
	var at: Vector2 = rack.get_global_transform() * rack.spot_of(rack.tier)
	await _fling(at, -420.0)
	_check(rack.moving(), "회전대가 돈다")
	await _key(KEY_ENTER)
	await _click(act)
	await _click(act)
	_check(await _until(func() -> bool: return not rack.moving() and sheet._live != null, 9.0) and sheet.picked != from, "돌다가 다른 엽서 앞에 멈춘다(%s → %s)" % [from, sheet.picked])
	await _fling(at, 420.0)
	await _click(at)
	_check(await _until(func() -> bool: return not rack.moving() and sheet._live != null, 9.0) and sheet.face == "front", "돌던 회전대를 누르면 그 자리에 멈추고, 아무것도 고르지 않는다")


## 회전대를 옆으로 튕긴다
func _fling(at: Vector2, by: float) -> void:
	if not Touch.on:
		await _drag(at, Vector2(by, 0))
		return
	await _finger(0, at, true)
	for step: int in range(1, 9):
		var move := InputEventScreenDrag.new()
		move.index = 0
		move.position = get_viewport().get_final_transform() * (at + Vector2(by * step / 8.0, 0))
		move.relative = get_viewport().get_final_transform().get_scale() * Vector2(by / 8.0, 0)
		Input.parse_input_event(move)
		await get_tree().process_frame
	await _finger(0, at + Vector2(by, 0), false)


## 별자리 책을 펴고, 별자리 하나를 끝까지 날아 편지를 부친 다음 있던 곳으로 돌아온다.
func _trip() -> void:
	_note("■ 별자리 편지 길")
	_move(Schema.EARTH, true, func(state: Dictionary) -> void: state["ship"]["fuel"] = 10)
	await _landed()
	var view: Node = _main.view
	await _key(KEY_K)
	await _wait(0.8)
	if not _check(_main.sheet() != null and _main.sheet().has_method("setup_trips"), "K 로 별자리 책을 편다"):
		return
	await _press("거문고자리" if Say.tongue == "ko" else Say.t("거문고"))
	await _wait(0.3)
	_check(_main.sheet().picked == "lyra", "별자리를 고른다")
	await _shot("trip_book")
	await _press("편지 싣고 떠나기")
	_check(await _until(func() -> bool: return _main.trip != null, 4.0), "별자리 편지 길을 떠난다")
	await _wait(1.2)
	var stage: Node = _main.trip
	var way: Vector2 = stage._off
	await _hold(KEY_D, 0.6)
	_check(stage._off.x > way.x + 0.2, "배를 옆으로 움직인다(%.2f → %.2f)" % [way.x, stage._off.x])
	await _key(KEY_ESCAPE)
	await _wait(0.4)
	var here: float = stage.progress()
	await _wait(0.6)
	_check(is_equal_approx(here, stage.progress()), "Esc 로 멈춘다")
	await _press("이어서 날기")
	stage.auto = true
	await _shot("trip_fly")
	Engine.time_scale = 3.0
	_check(await _until(func() -> bool: return stage.settled(), 60.0), "별을 모두 들른다(별가루 %d / %d)" % [stage.dust_caught, stage.dust_total()])
	Engine.time_scale = 1.0
	await _shot("trip_side")
	await _press("태양에서 바라보기")
	await _wait(4.0)
	await _shot("trip_home")
	await _press("편지 부치기")
	await _wait(0.8)
	_check(_state()["trips"].has("lyra") and int(_state()["ship"]["fuel"]) > 10, "소인이 찍히고 연료가 찬다(%d)" % int(_state()["ship"]["fuel"]))
	await _shot("trip_post")
	await _press("다른 별자리 고르기")
	_check(await _until(func() -> bool: return _main.trip == null and _main.sheet() != null, 4.0), "책으로 돌아온다")
	await _wait(0.8)
	await _key(KEY_ESCAPE)
	await _wait(0.6)
	_check(_main.view == view and view.is_inside_tree() and get_viewport().get_camera_3d() == view.walker.camera and _main.hud.visible, "있던 곳과 화면이 그대로이다")
	var stood: Vector3 = view.walker.normal
	await _hold(KEY_W, 0.8)
	_check(view.walker.distance_to(stood) > 0.5, "돌아와서 다시 걷는다")
	await _shot("trip_back")


## 다 친해진 뒤의 먼 길: 길동무와 걷고, 지구에서 블랙홀까지 바로 난다.
func _far() -> void:
	_note("■ 길동무와 먼 길 (옮김)")
	_move(Schema.EARTH, true, func(state: Dictionary) -> void:
		for id: String in _session().worlds.world_ids():
			if not state["bonds"].has(id):
				state["bonds"][id] = Schema.new_bond()
			state["bonds"][id]["points"] = 140
			state["bonds"][id]["gift"] = true
		state["ship"]["fuel"] = _session().balance.fuel_capacity_for(state)
	)
	await _landed()
	await _hold(KEY_W, 2.2)
	var friends: Array = _main.view._friends
	var beside := func() -> int: return friends.filter(func(friend: Dictionary) -> bool: return _main.view.walker.distance_to(friend["way"]) < 32.0).size()
	await _until(func() -> bool: return beside.call() == 3, 3.0)          # 뒤처진 길동무가 따라잡을 틈
	_check(friends.size() == 3 and beside.call() == 3, "길동무 셋이 따라 걷는다(%d)" % beside.call())
	await _wait(0.5)
	await _shot("friends")
	await _key(KEY_M)
	await _wait(1.4)
	_main.view.select("cygx1", true)
	await _wait(1.0)
	await _leave("cygx1")
	_check(await _until(func() -> bool: return _main.view.get("flight") != null, 5.0), "블랙홀로 떠난다")
	await _wait(5.0)
	await _shot("wormhole_out")
	await _key(KEY_F)
	_check(await _until(func() -> bool: return _state()["ship"]["mode"] == Schema.ORBIT and _state()["ship"]["body_id"] == "cygx1", 24.0), "날아서 블랙홀에 닿는다")
	await _wait(1.4)
	_check(_main.view.place == "cygx1" and _find("편지 새총 쏘기") != null, "블랙홀 중계소에서 새총을 쏠 수 있다")
	await _shot("cygx1_arrive")


func _relay() -> void:
	_note("■ 블랙홀 중계소 (옮김)")
	_move("gaiabh1", false, func(state: Dictionary) -> void: state["ship"]["fuel"] = 40)
	await _wait(1.6)
	await _shot("blackhole")
	await _press("시간 우체통")
	await _wait(0.8)
	_check(_main.sheet() != null, "시간 우체통이 열린다")
	var wrote := "달에서 떡을 찧었어" if Say.tongue == "ko" else "I pounded rice cake"
	await _type(wrote)
	await _wait(0.2)
	await _shot("capsule_write")
	await _press("우체통에 넣기")
	await _wait(0.5)
	_check(_state()["capsule"] != null and str(_state()["capsule"]["text"]) == wrote, "나중의 나에게 편지를 쓴다")
	if _main.sheet() == null:
		await _press("시간 우체통")
		await _wait(0.7)
	await _shot("capsule_wait")
	_main.close_sheet()
	await _wait(0.4)
	await _press("편지 새총 쏘기")
	await _wait(0.8)
	var game: Control = _main.sheet()
	if _check(game != null and game.has_method("start_play"), "편지 새총이 열린다"):
		await _press("시작하기")
		await _until(func() -> bool: return game.phase == "play", 4.0)
		game.auto = true
		await _wait(2.0)
		await _shot("slingshot")
		Engine.time_scale = 3.0
		_check(await _until(func() -> bool: return game.phase == "result", 90.0), "새총 놀이가 끝난다(별 %d)" % game._earned)
		Engine.time_scale = 1.0
		await _wait(1.0)
		await _press(game._home_words())
		await _wait(0.6)
	_check(int(_state()["ship"]["fuel"]) > 40 or _session().balance.fuel_capacity_for(_state()) == int(_state()["ship"]["fuel"]), "새총을 잘 쏘면 연료가 찬다(%d)" % int(_state()["ship"]["fuel"]))
	_session().dispatch({"type": "SET_SPEED", "speed": 10})
	_check(await _until(func() -> bool: return _main.capsule_due(), 16.0), "기다리면 그때의 편지가 온다")
	_session().dispatch({"type": "SET_SPEED", "speed": 1})
	await _wait(0.8)
	await _shot("capsule_due")
	await _key(KEY_B)
	await _wait(0.6)
	await _press("그때의 내가 보낸 편지 열기")
	await _wait(0.8)
	await _shot("capsule_open")
	await _press("편지 접기")
	await _wait(0.5)
	_check(_state()["capsule"] == null, "읽고 나면 우체통이 빈다")
	# 웜홀 우편로로 지구에 돌아온다
	_main.view.select("sol.earth", true)
	await _wait(1.0)
	_check(_find(_go_to(Schema.EARTH)) != null and not _find(_go_to(Schema.EARTH)).disabled, "지구로는 언제나 돌아갈 수 있다")
	await _press(_go_to(Schema.EARTH))
	_check(await _until(func() -> bool: return _main.view.get("flight") != null, 3.0), "블랙홀에서 떠난다")
	await _wait(1.6)
	await _shot("portal")
	await _wait(3.4)
	await _shot("wormhole")
	await _key(KEY_F)
	_check(await _until(func() -> bool: return _state()["ship"]["mode"] == Schema.ORBIT and _state()["ship"]["body_id"] == Schema.EARTH, 20.0), "웜홀을 지나 지구에 닿는다")
	await _wait(1.0)
	await _shot("earth_orbit")


## 지금 떠 있는 쪽지의 글
func _slips() -> Array:
	return _main._toasts.get_children().filter(func(slip: Control) -> bool: return not slip.is_queued_for_deletion() and not slip.get_meta("leaving", false)).map(func(slip: Control) -> String: return slip.get_meta("told")[0])


## 블랙홀 곁에서 더 다가가고 싶은 만큼 당기고, 까만 원을 눌러 숨은 행성으로 떨어진다
func _fall_in() -> void:
	_note("■ 블랙홀에 끌려가는 길 (옮김)")
	_move("gaiabh1", false, func(state: Dictionary) -> void:
		state["ship"]["fuel"] = 9
		state["maker"] = {})
	await _wait(2.0)
	var view: Node3D = _main.view
	var hole := func() -> Vector2: return view.camera.unproject_position(view.system.spot("gaiabh1"))
	if Touch.on:
		await _click(hole.call())
	else:
		await _wheel(hole.call(), false, 14)
	_check(await _until(func() -> bool: return view.fall.step == 1, 2.0), "바짝 다가가면 배의 시계가 느려진다")
	await _wait(1.3)
	await _shot("hole_near")
	await _click(hole.call())
	_check(await _until(func() -> bool: return view.fall.step == 2, 2.0) and _state()["ship"]["mode"] == Schema.ORBIT, "한 번 더 다가가면 배가 끌려가지만 아직 돌아 나올 수 있다")
	_check(preload("res://scenes/cosmos/hole_fall.gd").way_out() in _slips() and Say.t("배의 시계가 조금 느려졌어요. 무거운 것 곁에서는 시간이 천천히 가요.") not in _slips(), "앞의 말은 거두고 돌아 나오는 법을 바로 알려 준다")
	await _wait(1.2)
	await _shot("hole_pull")
	if Touch.on:
		view.zoom_by(1.0)                 # 두 손가락을 오므린 것처럼
	else:
		await _wheel(hole.call(), true, 1)
	await _wait(0.4)
	_check(view.fall.step == 0 and preload("res://scenes/cosmos/hole_fall.gd").way_out() not in _slips(), "물러나면 풀려나고 끌려간다는 말도 거둔다")
	for step: int in range(3):
		await _wait(1.4)
		await _click(hole.call())
	_check(_slips().any(func(words: String) -> bool: return words == Say.t("여기부터는 아무도 본 적이 없어서, 이다음은 지어낸 이야기예요.")) and preload("res://scenes/cosmos/hole_fall.gd").way_out() not in _slips(), "지평선을 넘으면 여기부터 지어낸 이야기라고 바로 알려 준다")
	_check(await _until(func() -> bool: return _state()["ship"]["body_id"] == Maker.PLACE, 6.0), "세 번째에 지평선을 넘어 숨은 행성에 닿는다")
	_check(await _landed(), "로켓이 책상 위에 내린다")
	_check(int(_state()["ship"]["fuel"]) == 9, "떨어지는 데는 연료가 들지 않는다")
	_check(is_equal_approx(PlanetMap.radius, Maker.RADIUS), "다른 행성보다 두 배 크다")
	await _wait(1.0)
	_check(_main.view._pins.is_visible_in_tree() and _main.view._pins._tags.values().any(func(tag: Control) -> bool: return tag.is_visible_in_tree()), "떨어진 다음에도 이름표가 보인다")
	_check(_main.view._pins._tags.has("k_board") and _main.view._pins._tags["k_board"].is_visible_in_tree(), "처음 할 일이 있는 게시판을 가리킨다")
	await _shot("desk_first")


## 게시판의 단추를 눌러 할 일을 시작한다
func _from_board(act: String) -> void:
	_main.view.desk.open_board()
	await _wait(0.8)
	var made: Control = _marked("act", act)
	if Touch.on:
		await _roll_to(made)
	await _click(made.get_global_rect().get_center())
	await _wait(1.2)


func _stars_got(key: String) -> int:
	return Maker.stars(_state()["maker"], key)


## 숨은 행성의 할 일을 하나씩 다 해 보고, 소원을 두 번 빈다
func _maker_desk() -> void:
	_note("■ 만든이의 행성 (옮김)")
	if _state()["ship"]["body_id"] != Maker.PLACE or _main.view.get("desk") == null:
		_move(Maker.PLACE, true, func(state: Dictionary) -> void:
			state["maker"] = Maker.blank("gaiabh1")
			state["ship"]["fuel"] = 9)
		await _landed()
		await _wait(1.0)
	var view: Node3D = _main.view
	var desk: Node3D = view.desk
	var walker: Node3D = view.walker
	_all_clear(view)
	_check(desk.stops.size() == 6 and desk.signs.size() == 4 and desk.letters.size() == Maker.LETTERS and desk.heaps.size() == Maker.HEAPS, "정거장 여섯, 놀이 푯말 넷, 편지 열둘, 상자 아홉이 놓인다")
	view._walk_to_pin("k_board")
	_check(await _until(func() -> bool: return _main.sheet() != null, 20.0), "게시판 이름표를 누르면 걸어가 펼친다")
	await _wait(0.6)
	await _shot("desk_board")
	_main.close_sheet()
	await _wait(0.5)
	# 다섯 고개
	await _from_board("quiz")
	await _shot("desk_quiz")
	for one: Dictionary in Maker.quiz(int(_state()["maker"]["round"])):
		await _tap_cell(_marked("answer", one["right"]))
		await _wait(0.4)
		await _tap_cell(_marked("act", "next"))
		await _wait(0.4)
	_check(_stars_got("quiz") == 3 and _main.sheet() == null, "다섯 고개를 다 맞히면 별 셋")
	await _wait(0.5)
	# 별에 색칠하기
	await _from_board("paint")
	var kelvins: Dictionary = Maker.kelvins(_session().catalog)
	for id: String in Maker.drawn(int(_state()["maker"]["round"]), kelvins):
		await _tap_cell(_marked("paint", Maker.paint_for(float(kelvins[id]))))
		await _wait(0.1)
		await _tap_cell(_marked("star", id))
		await _wait(0.1)
	await _tap_cell(_marked("act", "check"))
	await _wait(0.5)
	await _shot("desk_paint")
	await _tap_cell(_marked("act", "done"))
	await _wait(0.6)
	_check(_stars_got("paint") == 3, "온도에 맞는 색을 다 칠하면 별 셋")
	# 별 떼어 붙이기
	await _from_board("seek")
	for spot: Array in desk.stars:
		walker.put(preload("res://src/home/home.gd").spot(spot), Vector2.RIGHT)
		await _wait(0.5)
		if desk.playing.at == 3:
			await _shot("desk_seek")
	_check(await _until(func() -> bool: return _stars_got("seek") == 3 and _main.sheet() == null, 4.0), "떨어진 별 다섯을 찾아 붙인다")
	await _wait(0.6)
	# 마르기 전에!
	await _from_board("run")
	var play: Node3D = desk.playing
	_check(play.mode == "run", "그림엽서를 들고 마을 정거장에서 떠난다")
	await _hold(KEY_W, 0.3)
	_check(play.pins().size() == 4 and play.pins().filter(func(pin: Dictionary) -> bool: return pin["filled"]).size() == 1, "남은 정거장 넷이 다 보이고 가까운 하나만 빨갛다")
	var done := 0
	for index: int in [3, 1, 4, 0]:                  # 차례는 마음대로. 하나(2번)는 들르지 않는다
		var stop: Dictionary = desk.stops[index]
		walker.put(desk._aside(stop["flat"], Vector2.RIGHT, 9.0), Vector2.LEFT)
		await _wait(0.3)
		if index == 1:
			await _shot("desk_run")
		done += 1
		if play.mode == "run" and (index == 0 or play.at < done):
			walker.walk_to(stop["way"])
			await _until(func() -> bool: return play.mode.is_empty() or index > 0 and play.at >= done, 4.0)
		if index == 4:
			_check(play.at == 3 and play._marks.is_empty() and play.pins().size() == 1, "세 곳에 놓으면 마을 정거장만 남는다")
	_check(await _until(func() -> bool: return _stars_got("run") == 3 and _main.sheet() == null, 4.0), "고른 차례대로 세 곳을 돌아오면 별을 받는다")
	_check(_state()["maker"]["half"] and int(_state()["ship"]["fuel"]) > 9, "400점을 넘으면 연료를 받는다(%d점, 연료 %d)" % [Maker.score(_state()["maker"]), _state()["ship"]["fuel"]])
	await _wait(0.8)
	# 정거장의 놀이
	await _from_board("game0")
	_check(await _until(func() -> bool: return not desk.riding and walker.distance_to(desk.stops[1]["way"]) < 12.0 and walker.perch == null, 5.0), "게시판에서 놀이를 고르면 그 정거장으로 데려다준다")
	await _wait(0.8)
	await _shot("desk_stop")
	view._walk_to_pin("k_match0")
	if _check(await _until(func() -> bool: return _main.sheet() != null and _main.sheet().has_method("start_play"), 12.0), "푯말 앞에서 놀이가 열린다"):
		await _wait(0.8)
		await _play_out("desk_match")
		_check(_stars_got("game0") > 0, "놀이에서 받은 별이 게시판에 적힌다(%d)" % _stars_got("game0"))
	await _wait(0.6)
	# 기송관을 타고 반대쪽 끝까지
	view._walk_to_pin("k_tube1")
	if _check(await _until(func() -> bool: return _main.sheet() != null, 12.0), "정거장 앞에서 노선도가 펼쳐진다"):
		await _wait(0.6)
		await _shot("desk_tube")
		await _tap_cell(_marked("stop", 5))
		_check(await _until(func() -> bool: return not desk.riding and walker.distance_to(desk.stops[5]["way"]) < 12.0, 6.0), "기송관이 행성의 반대쪽 끝에 내려 준다")
		await _wait(1.4)
		_check(walker.perch == null, "통에서 내린 다음에는 제 발로 선다")
		await _shot("desk_far")
	await _wait(0.8)
	# 편지와 상자
	var first: int = desk.letters.keys()[0]
	walker.put(desk.letters[first]["flat"], Vector2.RIGHT)
	_check(await _until(func() -> bool: return first in _state()["maker"]["letters"] and not desk.letters.has(first), 3.0), "삼켜진 편지는 곁을 지나면 주워진다")
	await _wait(0.4)
	var box: int = desk.heaps.keys()[0]
	walker.put(desk._aside(desk.heaps[box]["flat"], Vector2.RIGHT, 4.6), Vector2.LEFT)
	await _wait(0.7)
	await _press_use()
	_check(await _until(func() -> bool: return box in _state()["maker"]["heaps"] and not desk.heaps.has(box), 3.0), "재료 상자를 열면 가방에 담긴다")
	await _wait(1.4)
	await _shot("desk_letter")
	# 첫 소원: 연료 가득
	_finish_marks()
	var used: Dictionary = _state()
	used["ship"]["fuel"] = 12
	_session().router.restore(used)               # 연료를 쓴 다음이라야 고를 수 있다
	await _wait(0.2)
	await _from_board("wish")
	await _shot("desk_wish")
	await _tap_cell(_marked("wish", "fuel"))
	await _wait(0.2)
	await _tap_cell(_marked("act", "wish"))
	await _wait(0.6)
	_check(_state()["maker"]["wished"] and int(_state()["ship"]["fuel"]) == _session().balance.fuel_capacity_for(_state()), "연료를 가득 채우는 소원이 이루어진다")
	_check(_main.sheet() == null, "소원을 빌면 종이가 접힌다")
	await _wait(0.8)
	# 하얀 구멍으로 나갔다가 다시 들어오면 새 판이다
	var full := int(_state()["ship"]["fuel"])
	_main.open_map()
	await _wait(0.8)
	await _shot("desk_way_out")
	await _tap_cell(_marked("act", "leave"))
	_check(await _until(func() -> bool: return _state()["ship"]["mode"] == Schema.ORBIT and _state()["ship"]["body_id"] == "gaiabh1", 12.0), "하얀 구멍으로 튀어나오면 들어온 블랙홀 곁이다")
	await _wait(2.4)
	await _shot("desk_out")
	_check(_main.view.has_method("go_stop"), "바깥 풍경으로 돌아온다")
	var space: Node3D = _main.view
	for step: int in range(2):
		await _click(space.camera.unproject_position(space.system.spot("gaiabh1")))
		await _wait(1.5)
	_check(await _until(func() -> bool: return _state()["ship"]["body_id"] == Maker.PLACE, 6.0), "한 번 다녀온 뒤에는 두 걸음 만에 떨어진다")
	await _landed()
	await _wait(1.0)
	_check(int(_state()["maker"]["round"]) == 2 and Maker.score(_state()["maker"]) == 0 and _main.view.desk.letters.size() == Maker.LETTERS, "소원을 빈 다음에 오면 새 할 일이 놓인다")
	# 둘째 소원: 가고 싶은 곳으로
	_finish_marks()
	await _from_board("wish")
	_check((_marked("wish", "fuel") as Button).disabled, "탱크가 가득하면 연료 소원은 고를 수 없다")
	await _shot("desk_wish_full")
	await _tap_cell(_marked("wish", "place"))
	await _wait(0.2)
	await _tap_cell(_marked("act", "wish"))
	await _wait(1.6)
	_check(_main.sheet() != null and _main.sheet().get("wishing") == true, "갈 곳을 별의 기억에서 고른다")
	_main.open_planets("sol.saturn.titan", false, true)
	await _wait(1.6)
	await _shot("desk_wish_place")
	_check(Say.tongue != "ko" or _plain(_marked("act", "wish").text) == "타이탄으로보내주세요", "단추에 어디로 가는지 적혀 있다: %s" % _marked("act", "wish").text)
	await _spin_and_press()
	_check(_main.sheet() != null and _main.sheet().get("wishing") == true and not _state()["maker"]["wished"] and _state()["ship"]["body_id"] == Maker.PLACE, "도는 동안 누르면 앞의 엽서가 고른 곳으로 가지 않는다")
	await _shot("desk_wish_spun")
	_main.open_planets("sol.saturn.titan", false, true)
	await _wait(1.6)
	await _tap_cell(_marked("act", "wish"))
	_check(await _until(func() -> bool: return _state()["ship"]["body_id"] == "sol.saturn.titan" and _state()["ship"]["mode"] == Schema.SURFACE, 12.0), "고른 곳에 바로 내린다")
	_check(int(_state()["ship"]["fuel"]) == full, "소원으로 간 길에는 연료가 들지 않는다")
	await _landed()
	await _wait(1.0)
	_check(not "점을 얻어" in str(_slips()) + str(_main._late_toasts), "앞의 행성에서 얻은 점수 쪽지는 따라오지 않는다: %s" % [_slips()])
	await _shot("desk_wished")
	_check(is_equal_approx(PlanetMap.radius, PlanetMap.USUAL), "다른 행성의 크기는 그대로다")


## 옮김: 나머지 할 일을 다 한 것으로 적는다
func _finish_marks() -> void:
	for key: String in Maker.KEYS:
		if key not in ["post", "heap"] and _stars_got(key) < 3:
			_session().dispatch({"type": "MAKER_MARK", "key": key, "stars": 3})


func _tour() -> void:
	_note("■ 모든 세계 돌아보기 (옮김)")
	for place: String in _session().worlds.world_ids():
		_move(place, true)
		await _landed()
		await _wait(0.7)
		var view: Node = _main.view
		var folk: int = view.folk.people.size() if view.get("folk") != null else 0
		_check(_main._view_kind == "surface:" + place and folk > 0, "%s: 이웃 %d명" % [_session().worlds.title(place), folk])
		await _shot("world_" + place.replace(".", "_"))
		_trees_stay(view.world)
		_all_clear(view)
	for relay: String in ["cygx1", "sgra", "m87"]:
		_move(relay, false)
		await _wait(1.4)
		_check(_main._view_kind == "cosmos" and _main.view.system.kind == "blackhole", "%s 곁" % _session().catalog.short_name(relay))
		await _shot("relay_" + relay)


# ───────────────────────── 빠르기 ─────────────────────────

func _run_perf() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var size := get_viewport().get_visible_rect().size
	var light := "--light" in preload("res://src/dev/args.gd").list()
	Settings.preview_light(light)
	_note("화면 %d×%d, 그래픽 카드 %s, 수직 동기 끔, %s" % [DisplayServer.window_get_size().x, DisplayServer.window_get_size().y,
			RenderingServer.get_video_adapter_name(), "가볍게 그리기" if light else "보통 그리기"])
	_session().save_store.delete_all()
	_main.start_new("haru")
	await _wait(4.0)
	var each := maxf(_seconds / 13.0, 2.0)
	var only: PackedStringArray = []
	for argument: String in preload("res://src/dev/args.gd").list():
		if argument.begins_with("--only="):
			only = argument.trim_prefix("--only=").split(",")
	# 고른 세계가 있으면 그곳만(스물여섯 곳 어디든), 없으면 견주기로 정한 여섯 곳
	var places: Array = ["sol.earth", "sol.mars", "sol.jupiter.europa", "trappist1.e", "andromeda.library", Maker.PLACE]
	if not only.is_empty():
		places = Array(only).filter(func(word: String) -> bool: return "." in word)
	for place: String in places:
		var there := Callable() if place != Maker.PLACE else func(state: Dictionary) -> void: state["maker"] = Maker.blank("gaiabh1")
		var built: Array = []
		for _turn: int in range(3 if not only.is_empty() else 1):
			var from := Time.get_ticks_usec()
			_move(place, true, there)
			built.append(int((Time.get_ticks_usec() - from) / 1000.0))
			await _wait(0.4)
		_note("짓는 시간 %s ms  %s" % [built, place])
		await _wait(3.0)
		_send_key(KEY_W, true)
		await _measure("걷기: " + _session().worlds.title(place), each)
		_send_key(KEY_W, false)
	if only.has("lines"):
		await _measure_mine(each, true)
		return
	if only.has("mine"):
		await _measure_mine(each)
	if only.has("rack"):
		await _measure_rack(each)
	if only.has("full"):
		await _measure_full(each)
	if not only.is_empty() and not only.has("maps"):
		return
	if not only.is_empty():
		await _measure_maps(each)
		return
	_move("sol.mars", true)
	var state: Dictionary = _session().state()
	state["research"] = 220
	state["colonies"]["sol.mars"]["inventory"] = {"metal": 70, "parts": 30}
	state["colonies"]["sol.mars"]["autopilot"] = true
	_session().router.restore(state)
	_session().router.step_ticks(600)
	await _wait(3.4)
	_main.view.walker.reach = 170.0
	await _wait(1.0)
	await _measure("커다란 기지(시설 %d채)" % _session().state()["colonies"]["sol.mars"]["buildings"].size(), each)
	_move("kepler16.moon", true)
	await _wait(3.4)
	_main.view.play_game(0, 0)
	await _wait(2.5)
	await _measure("놀이: 그림자 맞추기", each)
	_main.close_sheet()
	await _measure_maps(each)
	_note("메모리 %.0f MB, 그래픽 메모리 %.0f MB, 화면 크기 %s" % [Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, size])


func _measure_mine(each: float, lines: bool = false) -> void:
	if not lines:
		await _measure_things(each)
		return
	_move(Schema.EARTH, true, func(state: Dictionary) -> void:
		state["world_seed"] = 11
		state["colonies"].erase(Own.PLANET)
		state["home"] = {"star": "yellow", "reach": 2, "tilt": 1, "moons": 1, "words": 312, "name": "", "since": 0, "fuel_at": 0, "next": 1}.merged(Schema.home_blank()))
	_move(Own.PLANET, true)
	await _wait(3.4)
	_main.view.walker.put(Vector2(-20, -30), Vector2(0.7, 0.7))
	_send_key(KEY_W, true)
	await _measure("걷기: 내 행성, 빈 땅", each)
	_send_key(KEY_W, false)
	await _measure_lines(each)


func _measure_things(each: float) -> void:
	_move(Schema.EARTH, false, func(state: Dictionary) -> void: state["home"] = {})
	await _wait(2.0)
	_main.gather_star()
	await _wait(1.0)
	await _measure("별 모으기: 먼지 %d덩이" % _main.sheet()._dust._count, each)
	_main.close_sheet()
	_move(Schema.EARTH, true, func(state: Dictionary) -> void:
		state["home"] = {"star": "yellow", "reach": 2, "tilt": 1, "moons": 1, "words": 312, "name": "", "since": 0, "fuel_at": 0, "next": 1}.merged(Schema.home_blank()))
	_move(Own.PLANET, true)
	await _wait(3.4)
	var kinds: Array = Things.all_owned(_session().state(), _session().balance)
	for wanted: int in [0, 40]:
		for step: int in range(600):
			if _state()["home"]["things"].size() >= wanted:
				break
			var spot := Vector2.from_angle(step * 2.4) * (34.0 + step * 0.4)
			_session().dispatch({"type": "HOME_PUT", "kind": kinds[step % kinds.size()], "at": _main.view.garden.Home.pack(spot), "turn": step % 24})
		await _wait(1.2)
		_send_key(KEY_W, true)
		await _measure("걷기: 내 행성, 놓은 물건 %d개" % _state()["home"]["things"].size(), each)
		_send_key(KEY_W, false)


## 할 수 있는 것을 다 해 놓은 행성: 물건 마흔 개(굽는 것까지), 구덩이, 가마, 별문, 푯말, 앉아 있는 손님, 다 그은 선. 낮과 밤에 걷고, 넓은 데서 내려다보고, 오늘 밤 하늘 종이를 편다
func _measure_full(each: float) -> void:
	_move(Schema.EARTH, true, func(state: Dictionary) -> void:
		state["world_seed"] = 11
		state["colonies"].erase(Own.PLANET)
		for from: String in ["sol.earth.moon", "sol.mars", "sol.venus", "sol.mercury", "sol.jupiter", "sol.saturn"]:
			state["bonds"][from] = Schema.new_bond().merged({"points": 60, "greeted": [0, 1]}, true)
		state["home"] = {"star": "yellow", "reach": 2, "tilt": 1, "moons": 1, "words": 312, "name": "", "since": 0, "fuel_at": 0, "next": 1}.merged(Schema.home_blank())
		state["home"].merge({"dug": 4, "stock": {"clay": 9, "sand": 9, "quartz": 9, "olivine": 9, "iron": 9}, "made": Things.crafts(), "gate": true}, true))
	var build := func(what: String) -> void:
		var took: Array = []
		for _turn: int in range(4):
			var from := Time.get_ticks_usec()
			_move(Own.PLANET, true)
			took.append(int((Time.get_ticks_usec() - from) / 1000.0))
			await _wait(0.5)
		_note("  짓는 시간 %s ms, %s" % [took, what])
		await _wait(3.0)
	await build.call("빈 땅")
	var walk := func(what: String, from: Vector2) -> void:
		_main.view.walker.put(from, Vector2(0.7, 0.7))
		_send_key(KEY_W, true)
		await _measure(what, each)
		_send_key(KEY_W, false)
	await walk.call("내 행성, 빈 땅", Vector2(-20, -30))
	var garden: Node3D = _main.view.garden
	for turn: int in range(12):
		var kind: String = ["stones", "brook", "fence", "lights"][turn % 4]
		var points: Array = []
		for step: int in range(26):
			var at := step * 5.0
			var side := turn * 11.0 - 60.0 + 7.0 * sin(at * 0.07 + turn)
			points.append(garden.Home.pack(Vector2(at - 62.0, side) if turn % 2 == 0 else Vector2(side, at - 62.0)))
		_session().dispatch({"type": "HOME_DRAW", "kind": kind, "points": points})
	var pits := 0
	for step: int in range(300):
		if pits >= 6:
			break
		var spot := Vector2.from_angle(step * 1.7 + 0.5) * (28.0 + step * 0.5)
		if garden.why_not("pit", spot).is_empty() and _session().dispatch({"type": "HOME_DIG", "at": garden.Home.pack(spot), "turn": step % 24})["ok"]:
			pits += 1
	var kinds: Array = ["stargate", "playstand", "kiln"] + Things.all_owned(_session().state(), _session().balance).filter(func(kind: String) -> bool: return kind not in ["stargate", "playstand", "kiln"])
	var next := 0
	for step: int in range(900):
		var spot := Vector2.from_angle(step * 2.4) * (30.0 + step * 0.35)
		var kind: String = kinds[next % kinds.size()]
		if garden.why_not(kind, spot).is_empty() and _session().dispatch({"type": "HOME_PUT", "kind": kind, "at": garden.Home.pack(spot), "turn": step % 24})["ok"]:
			next += 1
		elif step % 60 == 59:
			next += 1          # 하나만 놓을 수 있는 것이 이미 있다
	var state: Dictionary = _session().state()
	state["home"]["guest"] = {"from": "sol.mars", "who": 0, "again": false, "done": false, "need": Guests.GUESTS["sol.mars"]["need"].duplicate()}
	_session().router.restore(state)
	await build.call("가득 찬 땅")
	var held := {}
	for thing: Dictionary in _state()["home"]["things"]:
		held[thing["kind"]] = int(held.get(thing["kind"], 0)) + 1
	_note("  물건 %d개(%s), 선 %.0f m, 손님 %s" % [_state()["home"]["things"].size(), held, _main.view.garden.Lines.total(_state()["home"]["lines"]), _state()["home"]["guest"].get("from", "없음")])
	await walk.call("가득 찬 내 행성, 걷기", Vector2(-20, -30))
	_main.view.walker.reach = 170.0
	await _wait(1.0)
	await _measure("가득 찬 내 행성, 넓게 내려다보기", each)
	_main.view.walker.reach = 24.0
	_main.view.watch()
	await _measure("가득 찬 내 행성, 가만히 보기", each)
	_main.close_sheet()


## 그을 수 있는 만큼 다 그은 행성: 놓는 데 걸리는 시간, 그 위를 걸을 때, 긋고 있을 때
func _measure_lines(each: float) -> void:
	var garden: Node3D = _main.view.garden
	for turn: int in range(12):
		var kind: String = ["stones", "brook", "fence", "lights"][turn % 4]
		var points: Array = []
		for step: int in range(26):
			var at := step * 5.0
			var flat := Vector2(at - 62.0, turn * 11.0 - 60.0 + 7.0 * sin(at * 0.07 + turn)) if turn % 2 == 0 else Vector2(turn * 11.0 - 60.0 + 7.0 * sin(at * 0.07 + turn), at - 62.0)
			points.append(garden.Home.pack(flat))
		_session().dispatch({"type": "HOME_DRAW", "kind": kind, "points": points})
	var lines: Array = _state()["home"]["lines"]
	await _wait(1.0)
	_note("  선 가운데 고쳐 가며 놓은 것이 처음부터 놓은 것과 %s" % ("같다" if _same_afresh(garden) else "다르다"))
	for cold: bool in [true, false]:
		if cold:
			garden.laid.sync([], [])
		garden.shape = ""
		var from := Time.get_ticks_usec()
		garden.sync(_state(), false)
		_note("선 %d줄(%.0f m) %s 놓기 %.1f ms, 조각 %d개" % [lines.size(), garden.Lines.total(lines), "처음부터" if cold else "하나 바뀌어 다시", (Time.get_ticks_usec() - from) / 1000.0, garden.laid.count()])
	for part: Array in [["선 조각", garden._lay.bind(false)], ["칸 적기", garden.laid.map_room], ["비켜 주기", _main.view.world.make_room.bind([])], ["벽 다시 세기", _main.view._refresh_walls]]:      # 어디에 시간이 드는지
		var from := Time.get_ticks_usec()
		part[1].call()
		_note("  선 가운데 %s %.1f ms" % [part[0], (Time.get_ticks_usec() - from) / 1000.0])
	_main.view.walker.put(Vector2(-20, -30), Vector2(0.7, 0.7))
	_send_key(KEY_W, true)
	await _measure("걷기: 내 행성, 선 %.0f m" % garden.Lines.total(lines), each)
	_send_key(KEY_W, false)
	var last: Dictionary = lines[-1]
	for turn: Array in [["지우기", {"type": "HOME_ERASE", "id": last["id"]}], ["다시 긋기", {"type": "HOME_DRAW", "kind": last["kind"], "points": last["pts"]}], ["또 지우기", {}]]:
		var from := Time.get_ticks_usec()
		_session().dispatch(turn[1] if not turn[1].is_empty() else {"type": "HOME_ERASE", "id": _state()["home"]["lines"][-1]["id"]})
		garden.sync(_state(), false)
		_note("  한 줄 %s %.1f ms" % [turn[0], (Time.get_ticks_usec() - from) / 1000.0])
		await _wait(0.4)
	garden.hold_pen("stones")
	garden.touch_brush(Vector2(-70, -66))
	var clock := [0.0]
	var pull := func() -> void:
		clock[0] += get_process_delta_time()
		garden.draw_to(Vector2(-70 + clock[0] * 26.0, -66 + 6.0 * sin(clock[0] * 2.0)))
	get_tree().process_frame.connect(pull)
	await _measure("긋기: 다른 선 %.0f m 가 놓인 곳에서" % garden.Lines.total(_state()["home"]["lines"]), minf(each, 5.0))
	get_tree().process_frame.disconnect(pull)
	garden.forget_stroke()
	garden.hold_pen("")


## 별의 기억: 펴는 데 걸리는 시간, 층마다 돌고 있을 때, 한 장 앞에 멈춰 그림이 움직일 때
func _measure_rack(each: float) -> void:
	_move(Schema.EARTH, true)
	await _wait(3.0)
	for turn: String in ["처음", "다시", "또다시"]:
		var from := Time.get_ticks_usec()
		_main.open_planets()
		var made := (Time.get_ticks_usec() - from) / 1000.0
		var long: Array = []
		for _frame: int in range(30):
			var before := Time.get_ticks_usec()
			await get_tree().process_frame
			long.append(roundi((Time.get_ticks_usec() - before) / 1000.0))
		_note("별의 기억 %s 펴기 %.0f ms, 그 뒤 앞의 여섯 장 %s, 가장 긴 한 장 %d ms" % [turn, made, long.slice(0, 6), long.max()])
		if turn != "또다시":
			_main.close_sheet()
			await _wait(1.0)
	var rack: Control = _main.sheet()._rack
	for tier: int in range(3):
		rack.turn_to(tier, [0, 300, 7_000_000][tier], false)
		await _wait(1.0)
		rack._free[tier] = true
		rack._speed[tier] = 24.0
		var spin := func() -> void: rack._speed[tier] = 14.0
		get_tree().process_frame.connect(spin)
		await _measure("회전대 돌리기: %d층" % (tier + 1), each)
		get_tree().process_frame.disconnect(spin)
		await _until(func() -> bool: return not rack.moving(), 6.0)
		await _wait(1.6)
	await _measure("엽서 한 장 앞에 멈춤", each)


func _measure_maps(each: float) -> void:
	_move("sol.earth", false)
	await _wait(2.0)
	for stop: int in [1, 4, 6, 7]:
		_main.view.go_stop(stop)
		await _wait(1.6)
		await _measure("지도: %s" % _main.view.ruler._rows[stop].text, each)
	for relay: String in ["gaiabh1", "m87"]:
		_move(relay, false)
		await _wait(2.0)
		await _measure("블랙홀: %s (3D 배율 %.1f)" % [_session().catalog.short_name(relay), get_viewport().scaling_3d_scale], each)


## 하나씩 숨겨 보며 화면과 그림자에 실제로 그려지는 삼각형이 얼마나 줄어드는지 세어, 많은 것부터 적는다.
func _note_parts() -> void:
	var screen := get_viewport().get_viewport_rid()
	var many := func(kind: int) -> int: return RenderingServer.viewport_get_render_info(screen, kind, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
	var sums := {}
	get_tree().paused = true
	var was_mode := process_mode
	process_mode = Node.PROCESS_MODE_ALWAYS
	for node: Node in _main.view.find_children("*", "GeometryInstance3D", true, false):
		var skin: GeometryInstance3D = node
		if not skin.is_visible_in_tree():
			continue
		for _frame: int in range(2):
			await RenderingServer.frame_post_draw
		var seen: int = many.call(RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE)
		var shade: int = many.call(RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW)
		var layers := skin.layers
		var cast := skin.cast_shadow
		skin.layers = 0
		skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for _frame: int in range(2):
			await RenderingServer.frame_post_draw
		seen -= many.call(RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE)
		shade -= many.call(RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW)
		skin.layers = layers
		skin.cast_shadow = cast
		if seen == 0 and shade == 0:
			continue
		var up: Node = node.get_parent()
		var name := "%s/%s" % [str(up.name).rstrip("0123456789"), str(node.name).rstrip("0123456789")]
		var row: Array = sums.get(name, [0, 0, 0])
		sums[name] = [row[0] + seen, row[1] + shade, row[2] + 1]
	get_tree().paused = false
	process_mode = was_mode
	var names := sums.keys()
	names.sort_custom(func(one: String, two: String) -> bool: return sums[one][0] + sums[one][1] > sums[two][0] + sums[two][1])
	for name: String in names.slice(0, 26):
		_note("    보이는 것 %7d  그림자 %7d  %3d개  %s" % [sums[name][0], sums[name][1], sums[name][2], name])


## 멈춘 화면에서 하나씩 꺼 보며 한 장 그리는 시간이 얼마나 줄어드는지 잰다. 약한 그래픽에서 무엇이 비싼지 알아볼 때 쓴다.
func _note_costs() -> void:
	var root := get_tree().root
	var world: Node3D = _main.view.world
	get_tree().paused = true
	var was_mode := process_mode
	process_mode = Node.PROCESS_MODE_ALWAYS
	var suns := world.find_children("*", "DirectionalLight3D", true, false)
	var ground: Array = world.get_node("Ground").get_children() if world.get_node("Ground").get_child_count() > 0 else [world.get_node("Ground")]
	var soil: Material = (ground[0] as MeshInstance3D).material_override
	var plain := StandardMaterial3D.new()
	plain.albedo_color = Color("#8fb86a")
	var papers := root.find_children("*", "CanvasLayer", true, false).filter(func(layer: CanvasLayer) -> bool: return layer.visible)
	var controls := root.find_children("*", "Control", true, false).filter(func(sheet: Control) -> bool: return sheet.visible and not sheet.get_parent() is Control)
	var scale := root.scaling_3d_scale
	var msaa := root.msaa_3d
	var plants: Array = world._batches.map(func(batch: Dictionary) -> Node3D: return batch["node"]).filter(func(node: Node3D) -> bool: return node.visible)
	var cases: Array = [
		["그대로", func(_off: bool) -> void: pass],
		["해 그림자", func(off: bool) -> void:
			for sun: DirectionalLight3D in suns:
				if not off:
					sun.set_meta("was", sun.shadow_enabled)
				sun.shadow_enabled = false if not off else bool(sun.get_meta("was"))],
		["땅의 무늬", func(off: bool) -> void:
			for patch: MeshInstance3D in ground:
				patch.material_override = soil if off else plain],
		["땅 모두", func(off: bool) -> void:
			for patch: MeshInstance3D in ground:
				patch.visible = off],
		["풀과 나무", func(off: bool) -> void:
			for node: Node3D in plants:
				node.visible = off],
		["하늘", func(off: bool) -> void: (world.get_node("Sky") as Node3D).visible = off],
		["빛 번짐", func(off: bool) -> void: world._environment.glow_enabled = off],
		["계단 지우기(MSAA)", func(off: bool) -> void: root.msaa_3d = msaa if off else Viewport.MSAA_DISABLED],
		["종이와 글(2D)", func(off: bool) -> void:
			for layer: CanvasLayer in papers:
				layer.visible = off
			for sheet: Control in controls:
				sheet.visible = off],
		["3D 전부", func(off: bool) -> void: root.disable_3d = not off],
		["3D 배율 절반", func(off: bool) -> void: root.scaling_3d_scale = scale if off else scale * 0.5],
		["그대로(다시)", func(_off: bool) -> void: pass],
	]
	var whole := 0.0
	var screen := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(screen, true)
	for case: Array in cases:
		case[1].call(false)
		var until := Time.get_ticks_msec() + 900
		while Time.get_ticks_msec() < until:
			await RenderingServer.frame_post_draw
		var times: Array = []
		var from := Time.get_ticks_usec()
		until = Time.get_ticks_msec() + 2600
		while Time.get_ticks_msec() < until or times.size() < 7:
			await RenderingServer.frame_post_draw
			# 그래픽 장치가 스스로 잰 시간이 있으면 그것을 쓴다. 수직 동기를 끌 수 없는 기기에서는 장과 장 사이의 시간이 계단으로 뛴다
			var drawn := RenderingServer.viewport_get_measured_render_time_gpu(screen)
			times.append(drawn if drawn > 0.0 else (Time.get_ticks_usec() - from) / 1000.0)
			from = Time.get_ticks_usec()
		times.sort()
		var middle: float = times[times.size() / 2]
		if whole == 0.0:
			whole = middle
		_note("    %-14s 없으면 %7.2f ms  (줄어드는 것 %6.2f ms, %3.0f%%)" % [case[0], middle, whole - middle, (whole - middle) / whole * 100.0])
		case[1].call(true)
	get_tree().paused = false
	process_mode = was_mode


func _measure(words: String, seconds: float) -> void:
	_frames = PackedFloat32Array()
	_tick = 0
	_think = 0.0
	# 장면마다 맨 먼저 깨어나고 맨 나중에 셈해서, 그사이에 돈 게임 코드의 시간을 잰다
	var order := process_priority
	process_priority = 100000
	_woke = Time.get_ticks_usec()
	var screen := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(screen, true)
	_measuring = true
	var draw := 0.0
	var looks := 0
	var left := seconds
	while left > 0.0:
		await get_tree().process_frame
		_woke = Time.get_ticks_usec()
		left -= get_process_delta_time()
		draw += RenderingServer.viewport_get_measured_render_time_gpu(screen)
		looks += 1
	_measuring = false
	process_priority = order
	if "--parts" in preload("res://src/dev/args.gd").list():
		await _note_parts()
	if "--costs" in preload("res://src/dev/args.gd").list():
		await _note_costs()
	var sorted := Array(_frames)
	sorted.sort()
	var sum := 0.0
	for frame: float in sorted:
		sum += frame
	var mean := sum / maxf(sorted.size(), 1.0)
	var slow: float = sorted[int(sorted.size() * 0.99)] if not sorted.is_empty() else 0.0
	var many := func(kind: int) -> int: return RenderingServer.viewport_get_render_info(screen, kind, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
	_note("%-28s 가운데 %5.2f ms, 평균 %5.2f ms (%4.0f FPS), 느린 1%% %5.2f ms, 그림 %5.2f ms, 게임 코드 %4.2f ms, 그리기 %d, 삼각형 %d(보이는 것 %d, 그림자 %d)" % [
			words, sorted[sorted.size() / 2] if not sorted.is_empty() else 0.0, mean, 1000.0 / maxf(mean, 0.01), slow, draw / maxi(1, looks), _think / maxi(1, _frames.size()),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			many.call(RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE), many.call(RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW)])
