extends "res://src/dev/shots.gd"
## 상점 예고편의 장면 찍기. 장면마다 따로 돌려 이어 붙인다(tools/trailer.sh). 모두 게임 안에서 실제로 나오는 모습이고, 카메라와 자막만 따로 둔다.
##   --trailer=<폴더>:<장면>[,<장면>…]      녹화할 때는 자를 자리를 "컷 <장면> <첫 장> <끝 장>" 으로 적는다
##   --stills                                 녹화하지 않고 장면마다 네 장씩 찍어 본다

const Ui := preload("res://src/ui/ui_kit.gd")
const Settings := preload("res://src/ui/settings.gd")
const OpeningView := preload("res://scenes/title/opening_view.gd")

const MOON := "sol.earth.moon"
const BAR := 2.5                          ## 음악의 한 마디(초). 장면은 마디에 맞춰 바뀐다
const CAPTION := 46
## 예고편에만 나오는 말이라 여기에 둔다. 말마다 [우리말, 영어]
const WORDS := {
	"run": ["편지 한 통을 들고 달에 내렸어요.", "You land on the Moon with a single letter."],
	"hand": ["할머니가 어릴 때 빌었던 소원을 묻는 편지예요.", "It asks about a wish a grandmother made long ago."],
	"words": ["말은 달라도, 마음은 통해요.", "No shared language. You understand each other anyway."],
	"jump": ["달에서는 얼마나 멀리 뛸 수 있을까요?", "How far can you jump on the Moon?"],
	"mars": ["별마다 사는 모습도, 하는 놀이도 달라요.", "Every world lives and plays its own way."],
	"mail": ["둘이서 편지 한 통을 완성하고,", "Finish one letter together,"],
	"race": ["나란히 앉아 겨뤄도 좋아요.", "or play side by side."],
	"gaze": ["하루 끝에는 나란히 별을 봐요.", "At the end of the day, watch the stars together."],
}

var _stills := false
var _eye: Callable                        ## 카메라를 따로 둘 때: 지난 시간을 받아 [자리, 볼 곳, 화각] 을 준다
var _rolling := 0.0
var _slip: Control
var _over: CanvasLayer


func setup(main: Node, argument: String) -> void:
	super(main, argument.replace("--trailer=", "--shots="))
	_stills = "--stills" in preload("res://src/dev/args.gd").list()


func _ready() -> void:
	process_priority = 1000               # 게임이 카메라를 놓은 다음에 옮긴다
	WindowSize.hold(get_window())
	if _stills:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = 60
	DirAccess.make_dir_recursive_absolute(_folder)
	Settings.set_value("music", 0)        # 음악은 이어 붙일 때 한 곡으로 깐다
	_main._slow_told = true
	_over = CanvasLayer.new()
	_over.layer = 110
	add_child(_over)
	await wait(0.6)
	for name_: String in _names:
		await call("_film_" + name_)
		_eye = Callable()
		_hush()
	get_tree().quit()


func _process(delta: float) -> void:
	_rolling += delta
	if not _eye.is_valid():
		return
	var view: Node = _main.view
	var seen: Array = _eye.call(_rolling)
	var camera: Camera3D = view.walker.camera
	var up: Vector3 = (seen[0] as Vector3).normalized()
	camera.global_transform = Transform3D(Basis.IDENTITY, seen[0]).looking_at(seen[1], up)
	camera.fov = seen[2]
	view.world.follow(camera.global_transform, view.walker.normal, view.walker.hero.global_position, delta)


## 여기부터 seconds 초를 영상에 쓴다
func _roll(name_: String, seconds: float, meanwhile: Callable = Callable()) -> void:
	_rolling = 0.0
	var first := Engine.get_process_frames()
	if meanwhile.is_valid():
		meanwhile.call()
	if WORDS.has(name_):
		_say(WORDS[name_][1 if Say.tongue != "ko" else 0], name_ in ["words"])
	if _stills:
		for part: float in [0.12, 0.38, 0.64, 0.92]:
			while _rolling < seconds * part:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/%s_%02d.jpg" % [_folder, name_, int(part * 100.0)], 0.88)
	while _rolling < seconds:
		await get_tree().process_frame
	print("컷 %s %d %d" % [name_, first, Engine.get_process_frames()])


func _say(words: String, high: bool = false) -> void:
	_hush()
	var paper := Ui.paper(38, 20)
	var line := Ui.letter(words, OpeningView._wide_of(words, CAPTION), CAPTION)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	paper.add_child(line)
	paper.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP if high else Control.PRESET_CENTER_BOTTOM)
	paper.grow_horizontal = Control.GROW_DIRECTION_BOTH
	paper.grow_vertical = Control.GROW_DIRECTION_END if high else Control.GROW_DIRECTION_BEGIN
	if high:
		paper.offset_top = 56
	else:
		paper.offset_bottom = -64
	_over.add_child(paper)
	Ui.enter(paper)
	_slip = paper


func _hush() -> void:
	if is_instance_valid(_slip):
		_slip.queue_free()
	_slip = null


# ───────────────────────── 마을에 서기 ─────────────────────────

func _stand(place: String, change: Callable = Callable()) -> void:
	_stage(place, true, func(state: Dictionary) -> void:
		state["hero"] = "kkomul"
		if change.is_valid():
			change.call(state)
	)
	await wait(4.4)
	_bare()


## 이름표와 도구를 모두 걷는다
func _bare() -> void:
	_main.hud.visible = false
	_main._toasts.visible = false
	if _main.view.get("_pins") != null:
		_main.view._pins.visible = false


## way 에서 long m 떨어진 곳까지 집, 나무, 산, 강이 없는 쪽(평면 단위 벡터). 가장 트인 쪽을 고른다.
func _open_way(from: Vector2, long: float, behind: float) -> Vector2:
	var view: Node = _main.view
	var best := Vector2.RIGHT
	var most := -INF
	for step: int in range(72):
		var out := Vector2.from_angle(TAU * step / 72.0)
		var room := 99.0
		var far := -behind
		while far < long:
			var way := PlanetMap.normal_at(from.x + out.x * far, from.y + out.y * far)
			for wall: Dictionary in view.walker.walls:
				room = minf(room, 160.0 * (way.angle_to(wall["normal"]) - float(wall["angle"])))
			if not view.world.scenery.clear_of(way, 2.0):
				room = -1.0
			far += 3.0
		if room > most:
			most = room
			best = out
	return best


func _above(flat: Vector2, high: float) -> Vector3:
	return PlanetMap.to_sphere(flat.x, flat.y, _main.view.world.foot_at(flat.x, flat.y) + high)


# ───────────────────────── 장면 ─────────────────────────

## 0~5초: 둥근 땅 너머에서 꼬물이 나타나 달려오고, 달토끼가 손을 흔든다
func _film_run() -> void:
	await _stand(MOON)
	var view: Node = _main.view
	var guest: Dictionary = view.folk.people[0]
	var home: Vector2 = guest["flat"]
	var out := _open_way(home, 74.0, 12.0)
	view.walker.put(home + out * 72.0, -out)
	var side := out.orthogonal()
	_eye = func(time: float) -> Array:
		var glide := smoothstep(0.0, 5.0, time)
		return [_above(home - out * lerpf(12.5, 11.0, glide) + side * lerpf(5.4, 6.6, glide), lerpf(2.4, 3.0, glide)), _above(home + out * 12.0 - side * 1.2, lerpf(4.4, 3.6, glide)), 44.0]
	await wait(1.0)
	await _roll("run", BAR * 2.0, func() -> void:
		view.walker.walk_to(PlanetMap.normal_at((home + out * 7.0).x, (home + out * 7.0).y))
		get_tree().create_timer(1.6).timeout.connect(func() -> void:
			guest["node"].skip()
			guest["node"].wave(3.4)
			guest["node"].feel("happy", 3.4))
	)


## 5~10초: 봉투를 두 손으로 건넨다
func _film_hand() -> void:
	await _stand(MOON)
	var view: Node = _main.view
	var guest: Dictionary = view.folk.people[0]
	var home: Vector2 = guest["flat"]
	var out := _open_way(home, 20.0, 12.0)
	view.walker.put(home + out * 7.4, -out)
	var side := out.orthogonal()
	var middle := home + out * 3.7
	_eye = func(time: float) -> Array:
		var glide := smoothstep(0.0, 5.0, time)
		return [_above(middle + side * lerpf(15.0, 12.2, glide) + out * lerpf(2.5, 0.6, glide), 3.6), _above(middle, 3.1), 36.0]
	view._letter.offer(view.walker.hero)
	await wait(1.6)
	await _roll("hand", BAR * 2.0, func() -> void:
		get_tree().create_timer(1.1).timeout.connect(func() -> void:
			view._letter.give(view.walker.hero, guest["node"], true)
			guest["node"].feel("wow", 2.0))
		get_tree().create_timer(3.2).timeout.connect(func() -> void: view.walker.hero.feel("happy", 3.0))
	)


## 10~15초: 처음 듣는 말, 땅에 그린 그림, 첫 낱말
func _film_words() -> void:
	await _stand(MOON)
	_main.view.talk_to(0)
	await wait(1.8)
	await _roll("words", BAR * 2.0, func() -> void:
		get_tree().create_timer(0.7).timeout.connect(func() -> void: _act("press=그림 그려 보이기"))
	)


## 15~22.5초: 세 걸음 멀리뛰기
func _film_jump() -> void:
	await _play_game("moonjump", 1.2)
	await _roll("jump", BAR * 3.0)


func _film_mars() -> void:
	await _play_game("workshop", 3.0)
	await _roll("mars", BAR)


func _film_io() -> void:
	await _play_game("lavafloor", 4.0)
	await _roll("io", BAR)


func _film_titan() -> void:
	await _play_game("glide", 5.0)
	await _roll("titan", BAR)


func _play_game(id: String, seconds: float) -> void:
	await _stand(MOON)
	await _game(id, PackedStringArray([id, "auto", "t=%s" % seconds]))


func _film_mail() -> void:
	await _room("room", "pairmail", PackedStringArray(["pairmail", "t=5"]))
	await _roll("mail", BAR * 1.5)


func _film_race() -> void:
	await _room("room", "starroad", PackedStringArray(["starroad", "t=5"]))
	await _roll("race", BAR * 1.5)


## 37.5~45초: 절구와 나란히 앉아 별을 본다
func _film_gaze() -> void:
	await _gaze(MOON, PackedStringArray([MOON, "hero=kkomul", "t=1.0"]))
	await _roll("gaze", BAR * 3.0)


## 45~50초: 온 우주가 우표 한 장이 되고, 봉투에 이름이 적힌다. 오프닝의 마지막 장면이다
func _film_title() -> void:
	_main.show_opening()
	await wait(0.2)
	_main.view.jump(31.6)
	_main.view._skip.visible = false
	while _main.view.at() < 33.0:
		await get_tree().process_frame
	await _roll("title", BAR * 2.0)
