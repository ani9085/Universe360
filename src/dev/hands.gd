extends Node
## 손으로 해 보기: 한 줄씩 시키는 대로 누르고, 다음 말이 올 때까지 게임이 멈춰 기다린다. 화면을 보고 생각한 다음 누를 수 있다.
##   tools/hands.sh start                     새로 켠다(하던 저장이 있으면 이어진다). tools/hands.sh stop 으로 끈다
##   tools/hands.sh "down=right w=0.6 up=right key=space film=0.2x6"
## 말: key=<글쇠>  down=<글쇠>  up=<글쇠>  w=<초>  h=<초>(사람 손처럼 0.05초쯤 어긋난다)  click=x,y  move=x,y  drag=x,y,<움직일 만큼 x>,<y>  wheel=x,y,<+-칸>
##     film=<간격>x<장수>  (자리는 1920×1080 기준. 줄이 끝날 때마다 한 장 찍는다)
##     tap=x,y  hold=손가락번호,x,y  lift=손가락번호,x,y  (TOUCH=phone 또는 pad, 좌표는 기록의 화폭 기준)
##     open=<놀이>[/tier=<n>][/on=<세계>]  규칙을 건너뛰고 그 놀이의 첫 종이로 간다
##     go=<찍기 도구의 이름>  그 장면을 세운다(go=w=sol.mars@4/talk=0)   press=<단추의 글, 빈칸은 _>  그 단추를 누른다
##     shut  창의 X를 누른 것처럼 알린다(저장이 되는지 볼 때. 창은 닫히지 않는다)
## --fixed-fps 60 으로 켜서, 얼마나 오래 생각하든 게임 속 시간은 누른 만큼만 흐른다.

const Shots := preload("res://src/dev/shots.gd")
const Touch := preload("res://src/ui/touch.gd")
const WindowSize := preload("res://src/dev/window_size.gd")
const MINE := 78
const NAMES := {"space": KEY_SPACE, "enter": KEY_ENTER, "esc": KEY_ESCAPE, "left": KEY_LEFT, "right": KEY_RIGHT, "up": KEY_UP, "down": KEY_DOWN, "tab": KEY_TAB, "shift": KEY_SHIFT}

var _main: Node
var _folder := ""
var _turn := 0
var _spent := 0.0
var _film: Array = []
var _rng := RandomNumberGenerator.new()
var _shots: Node
var _inside := false


func setup(main: Node, argument: String) -> void:
	_main = main
	_folder = argument.trim_prefix("--hands=")


func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	# 화면이 좁으면 운영체제가 창을 눌러 16:9 가 아니게 되므로, 들어갈 때까지 줄인다
	var screen := DisplayServer.screen_get_usable_rect().size
	var wide := mini(1280, mini(screen.x - 40, (screen.y - 80) * 16 / 9))
	get_window().size = Vector2i(wide, wide * 9 / 16)
	WindowSize.hold(get_window())
	get_window().mouse_entered.connect(func() -> void: _inside = true)
	get_window().mouse_exited.connect(func() -> void: _inside = false)
	print("화면 ", screen, " 창 ", get_window().size)
	_rng.seed = 7
	await _wait(1.5)
	print("화폭 ", get_viewport().get_visible_rect().size)
	while true:
		await _snap()
		_answer()
		var words := _listen()
		if words == "stop":
			break
		for word: String in words.split(" ", false):
			await _do(word)
	_main.save_now()
	get_tree().quit()


## 진짜 마우스가 창 위를 지나가도 놀이에 끼어들지 않게 한다.
func _input(event: InputEvent) -> void:
	if event is InputEventMouse and event.device != MINE and not (Touch.on and event.device == InputEvent.DEVICE_ID_EMULATION):
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_spent += delta


## 다음 말이 올 때까지 게임을 통째로 멈춘다.
func _listen() -> String:
	_turn += 1
	var path := _folder.path_join("%04d.txt" % _turn)
	while not FileAccess.file_exists(path):
		OS.delay_msec(25)
	# 파일이 보여도 아직 쓰는 중이거나 잠깐 붙들려 있을 수 있다. 놓친 입력을 빈 동작으로 세지 않는다.
	for retry: int in range(120):
		var file := FileAccess.open(path, FileAccess.READ)
		if file != null:
			var line := file.get_as_text().strip_edges()
			file.close()
			if not line.is_empty():
				return line
		OS.delay_msec(25)
	push_error("손으로 해 보기의 입력을 읽지 못했습니다. %s" % path)
	return "stop"


func _answer() -> void:
	var small: bool = _film.size() > 1
	var side := Vector2i(640, 360) if small else Vector2i(1280, 720)
	side.y = roundi(float(side.x) * _film[0].get_height() / _film[0].get_width())
	var columns := mini(3, _film.size())
	var sheet := Image.create_empty(side.x * columns, side.y * ceili(_film.size() / float(columns)), false, Image.FORMAT_RGB8)
	for index: int in range(_film.size()):
		var one: Image = _film[index]
		one.convert(Image.FORMAT_RGB8)
		one.resize(side.x, side.y, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(one, Rect2i(Vector2i.ZERO, side), Vector2i(index % columns, index / columns) * side)
	_film.clear()
	sheet.save_jpg(_folder.path_join("%04d.jpg" % _turn), 0.88)
	var note := FileAccess.open(_folder.path_join("%04d.done" % _turn), FileAccess.WRITE)
	note.store_string("게임 속 시간 %.1f초" % _spent)
	note.close()


func _snap() -> void:
	await RenderingServer.frame_post_draw
	_film.append(get_viewport().get_texture().get_image())


func _wait(seconds: float) -> void:
	var left := seconds
	while left > 0.001:
		await get_tree().process_frame
		left -= get_process_delta_time()


func _do(word: String) -> void:
	var what := word.get_slice("=", 0)
	var value := word.get_slice("=", 1)
	match what:
		"key":
			_key(value, true)
			await _wait(0.05)
			_key(value, false)
			await get_tree().process_frame
		"down":
			_key(value, true)
			await get_tree().process_frame
		"up":
			_key(value, false)
			await get_tree().process_frame
		"w":
			await _wait(float(value))
		"h":
			await _wait(maxf(0.0, float(value) + _rng.randfn(0.0, 0.05)))
		"film":
			for _n: int in range(int(value.get_slice("x", 1))):
				await _wait(float(value.get_slice("x", 0)))
				await _snap()
		"open":
			_props()
			var parts := word.trim_prefix("open=").split("/")
			parts.append("intro")
			parts.append("t=0.6")
			await _shots._game(parts[0], parts)
		"go":
			# 찍기 도구(shots.gd)의 이름을 그대로 쓴다: go=w=sol.mars@4/talk=0
			_props()
			await _shots._go(word.trim_prefix("go="))
		"press":
			_props()
			await _shots._act(word.replace("_", " "))
		"shut":
			# 창의 X 를 누른 것과 같은 알림을 보낸다(창은 닫지 않는다)
			_main.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
		"move", "click", "drag", "wheel":
			var numbers := value.split_floats(",")
			await _point(what, numbers)
		"tap", "hold", "lift":
			var numbers := value.split_floats(",")
			if numbers.size() != (2 if what == "tap" else 3):
				push_error("손가락 자리의 수가 맞지 않습니다. %s" % word)
				return
			var at := Vector2(numbers[-2], numbers[-1])
			await _finger(0 if what == "tap" else int(numbers[0]), at, what != "lift")
			if what == "tap":
				await _finger(0, at, false)
		_:
			push_error("손으로 해 보기의 동작을 찾지 못했습니다. %s" % word)


## 찍기 도구의 손을 빌린다. 스스로 찍지는 않게 이름을 하나도 주지 않고 끝나지도 않게 한다.
func _props() -> void:
	if _shots == null:
		_shots = Shots.new()
		_shots._main = _main
		_shots.quiet = true
		add_child(_shots)


func _finger(index: int, at: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = get_viewport().get_final_transform() * at
	event.pressed = down
	Input.parse_input_event(event)
	await _wait(0.05)


func _point(what: String, numbers: PackedFloat64Array) -> void:
	var at := Vector2(numbers[0], numbers[1])
	if not _inside:          # 진짜 마우스가 창 밖에 있으면 엔진이 단추 위의 마우스를 세지 않는다
		get_viewport().notify_mouse_entered()
		_inside = true
	_mouse(at)
	await get_tree().process_frame
	if what == "click":
		_mouse(at, MOUSE_BUTTON_LEFT, true)
		await _wait(0.06)
		_mouse(at, MOUSE_BUTTON_LEFT, false)
	elif what == "drag":
		var by := Vector2(numbers[2], numbers[3])
		_mouse(at, MOUSE_BUTTON_LEFT, true)
		for step: int in range(12):
			await get_tree().process_frame
			_mouse(at + by * (step + 1) / 12.0, MOUSE_BUTTON_NONE, false, by / 12.0, MOUSE_BUTTON_MASK_LEFT)
		await get_tree().process_frame
		_mouse(at + by, MOUSE_BUTTON_LEFT, false)
	elif what == "wheel":
		for _n: int in range(int(absf(numbers[2]))):
			var turn := MOUSE_BUTTON_WHEEL_UP if numbers[2] > 0.0 else MOUSE_BUTTON_WHEEL_DOWN
			_mouse(at, turn, true)
			_mouse(at, turn, false)
			await _wait(0.05)
	await get_tree().process_frame


func _key(name_: String, down: bool) -> void:
	var code: Key = NAMES[name_] if NAMES.has(name_) else OS.find_keycode_from_string(name_.to_upper())
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)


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
