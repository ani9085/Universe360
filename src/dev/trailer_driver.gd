extends "res://src/dev/shots.gd"
## 상점 예고편의 장면 찍기. 장면마다 따로 돌려 이어 붙인다(tools/trailer.sh). 모두 게임 안에서 실제로 나오는 모습이고, 카메라와 자막만 따로 둔다.
##   --trailer=<폴더>:<장면>[,<장면>…]      녹화할 때는 자를 자리를 "컷 <장면> <첫 장> <끝 장>" 으로 적는다
##   --stills                                 녹화하지 않고 장면마다 네 장씩 찍어 본다
##   tools/trailer.sh look post              긴 예고편과 별도로 볼 5초짜리 달 배달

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
	"io": ["별마다 사는 모습도, 하는 놀이도 달라요.", "Every world lives and plays its own way."],
	"titan": ["별마다 사는 모습도, 하는 놀이도 달라요.", "Every world lives and plays its own way."],
	"mail": ["둘이서 편지 한 통을 완성하고,", "Finish one letter together,"],
	"race": ["나란히 앉아 겨뤄도 좋아요.", "or play side by side."],
	"gaze": ["하루 끝에는 나란히 별을 봐요.", "At the end of the day, watch the stars together."],
	"title": ["세 통을 전하고, 다시 달로.\n체험판에서 만나요.", "Three letters, then back to the Moon.\nSee you in the demo."],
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
	if WORDS.has(name_) and name_ != "title":
		_say(WORDS[name_][1 if Say.tongue != "ko" else 0], name_ in ["words", "mail"], name_ not in ["io", "titan"])
	if _stills:
		for part: float in [0.12, 0.38, 0.64, 0.92]:
			while _rolling < seconds * part:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/%s_%02d.jpg" % [_folder, name_, int(part * 100.0)], 0.88)
	while _rolling < seconds:
		await get_tree().process_frame
	print("컷 %s %d %d" % [name_, first, Engine.get_process_frames()])


func _say(words: String, high: bool, enters: bool) -> void:
	_hush()
	var paper := Ui.paper(38, 20)
	var line := Ui.letter(words, OpeningView._wide_of(words, CAPTION), CAPTION)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	paper.add_child(line)
	paper.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP if high else Control.PRESET_CENTER_BOTTOM)
	paper.grow_horizontal = Control.GROW_DIRECTION_BOTH
	paper.grow_vertical = Control.GROW_DIRECTION_END if high else Control.GROW_DIRECTION_BEGIN
	if high:
		paper.offset_top = 26
	else:
		paper.offset_bottom = -34
	_over.add_child(paper)
	if enters:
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
	_main.view._hide_title()
	_main._toasts.visible = false
	if _main.view.get("_pins") != null:
		_main.view._pins.visible = false


## 지구가 지평선 위에 낮게 걸리고 둘레가 트인 들판. {up 자리(단위 벡터), ahead 지구가 보이는 쪽, side 그 오른쪽}
func _field(long: float) -> Dictionary:
	var view: Node = _main.view
	var globe := Vector3.UP
	for body: Dictionary in view.world.bodies:
		if float(body["degrees"]) > 5.0:
			globe = (body["way"] as Vector3).normalized()
	var best := {}
	var most := -INF
	for ring: int in range(3, 26):
		for step: int in range(48):
			var flat := Vector2.from_angle(TAU * step / 48.0) * ring * 12.0
			var up := PlanetMap.normal_at(flat.x, flat.y)
			var rise := asin(clampf(up.dot(globe), -1.0, 1.0))
			if rise < 0.16 or rise > 0.42 or flat.length() < 45.0:
				continue
			var ahead := (globe - up * up.dot(globe)).normalized()
			var side := ahead.cross(up).normalized()
			var room := 30.0
			for spot: Array in [[0.0, 0.0], [6.0, 5.0], [6.0, -5.0], [-14.0, 0.0], [-14.0, 6.0], [-14.0, -6.0], [-6.0, 0.0], [12.0, 0.0], [20.0, 0.0], [32.0, 0.0], [44.0, 0.0], [56.0, 0.0], [68.0, 0.0]]:
				if spot[0] > long:
					continue
				var way := _to(_to(up, ahead, spot[0]), side, spot[1])
				for wall: Dictionary in view.walker.walls:
					room = minf(room, 160.0 * (way.angle_to(wall["normal"]) - float(wall["angle"])))
				if not view.world.scenery.clear_of(way, 3.0):
					room = -5.0
			var worth := minf(room, 9.0) - absf(rise - 0.27) * 14.0
			if worth > most:
				most = worth
				best = {"up": up, "ahead": ahead, "side": side}
	return best


## up 에서 way 쪽으로 땅을 따라 meters 간 자리
func _to(up: Vector3, way: Vector3, meters: float) -> Vector3:
	var across := way.cross(up)
	return up if across.length() < 0.001 else up.rotated(across.normalized(), -meters / 160.0)


func _above(way: Vector3, high: float) -> Vector3:
	var flat := PlanetMap.from_sphere(way)
	return way * (160.0 + _main.view.world.foot_at(flat.x, flat.y) + high)


## 이웃 하나를 그 자리에 세운다. 주인공 쪽을 보고, 돌아다니지 않는다.
func _seat_guest(way: Vector3) -> Node3D:
	var guest: Dictionary = _main.view.folk.people[0]
	guest["flat"] = PlanetMap.from_sphere(way)
	guest["home"] = guest["flat"]
	guest["goal"] = guest["flat"]
	guest["called"] = true
	return guest["node"]


func _seat_hero(way: Vector3, toward: Vector3) -> void:
	var flat := PlanetMap.from_sphere(way)
	_main.view.walker.put(flat, (PlanetMap.from_sphere(toward) - flat).normalized())


# ───────────────────────── 장면 ─────────────────────────

## 0~5초: 지구가 걸린 지평선 너머에서 꼬물이 나타나 달려오고, 달토끼가 손을 흔든다
func _film_run() -> void:
	await _stand(MOON)
	var view: Node = _main.view
	var field := _field(70.0)
	var up: Vector3 = field["up"]
	var ahead: Vector3 = field["ahead"]
	var side: Vector3 = field["side"]
	var guest := _seat_guest(_to(up, side, -4.6))
	var goal := _to(_to(up, ahead, 5.0), side, 3.4)
	_seat_hero(_to(_to(up, ahead, 84.0), side, 2.0), up)
	_eye = func(time: float) -> Array:
		var glide := smoothstep(0.0, 5.0, time)
		return [_above(_to(up, ahead, lerpf(-19.0, -16.5, glide)), lerpf(2.6, 3.4, glide)), _above(_to(up, ahead, 10.0), lerpf(5.6, 4.6, glide)), 40.0]
	await wait(1.4)
	await _roll("run", BAR * 2.0, func() -> void:
		view.walker.walk_to(goal)
		get_tree().create_timer(1.9).timeout.connect(func() -> void:
			guest.skip()
			guest.wave(3.4)
			guest.feel("happy", 3.4))
	)


## 글을 읽지 않아도 한눈에 보이는 달 배달. 긴 예고편과 게임의 첫 장면은 그대로 둔다.
func _film_post() -> void:
	await _stand(MOON)
	var view: Node = _main.view
	var field := _field(44.0)
	var up: Vector3 = field["up"]
	var ahead: Vector3 = field["ahead"]
	var side: Vector3 = field["side"]
	var here := _to(up, side, -4.6)
	var guest := _seat_guest(here)
	var goal := _to(_to(up, ahead, 3.0), side, 4.5)
	_seat_hero(_to(_to(up, ahead, 35.0), side, 5.3), goal)
	_rolling = -1.4
	_eye = func(time: float) -> Array:
		var glide := smoothstep(0.0, 4.8, time)
		var arc := smoothstep(1.75, 4.95, time)
		var eye := _to(_to(up, ahead, lerpf(-18.0, -15.8, glide)), side, 8.9 * arc)
		var centre := _to(_to(up, ahead, 10.0), side, -3.85 * arc)
		return [_above(eye, lerpf(2.6, 3.6, glide)), _above(centre, lerpf(5.6, 6.9, arc)), lerpf(40.0, 43.5, arc)]
	await wait(1.4)
	await _roll("post", BAR * 2.0, func() -> void:
		view.walker.walk_to(goal, func() -> void:
			view._letter.offer(view.walker.hero)
			guest.skip()
			guest.wave(1.0)
			guest.feel("happy", 1.6))
		get_tree().create_timer(2.2).timeout.connect(func() -> void:
			view.walker.turn_toward(here))
		get_tree().create_timer(2.85).timeout.connect(func() -> void:
			view._letter.give(view.walker.hero, guest, true)
			guest.feel("wow", 1.6))
	)


## 10~15초: 봉투를 두 손으로 건넨다
func _film_hand() -> void:
	await _stand(MOON)
	var view: Node = _main.view
	var field := _field(12.0)
	var up: Vector3 = field["up"]
	var ahead: Vector3 = field["ahead"]
	var side: Vector3 = field["side"]
	var guest := _seat_guest(_to(up, side, 3.5))
	_seat_hero(_to(up, side, -3.5), _to(up, side, 3.5))
	_eye = func(time: float) -> Array:
		var glide := smoothstep(0.0, 5.0, time)
		return [_above(_to(_to(up, ahead, lerpf(-16.5, -13.6, glide)), side, lerpf(-8.4, -6.0, glide)), 3.8), _above(_to(up, side, 0.3), 3.4), 38.0]
	view._letter.offer(view.walker.hero)
	await wait(1.6)
	await _roll("hand", BAR * 2.0, func() -> void:
		get_tree().create_timer(1.0).timeout.connect(func() -> void:
			view._letter.give(view.walker.hero, guest, true)
			guest.feel("wow", 2.0))
		get_tree().create_timer(3.0).timeout.connect(func() -> void: view.walker.hero.feel("happy", 3.0))
	)


## 5~10초: 처음 듣는 말, 땅에 그린 그림, 첫 낱말
func _film_words() -> void:
	await _stand(MOON)
	await _act("talk=0")
	await _roll("words", BAR * 2.0, func() -> void:
		get_tree().create_timer(0.7).timeout.connect(func() -> void: _act("press=그림 그려 보이기"))
	)


## 15~22.5초: 세 걸음 멀리뛰기
func _film_jump() -> void:
	await _play_game("moonjump", 10.9)          # 셋째 걸음부터 틀어, 달과 지구의 길이를 견주는 그림이 3초는 머문다
	await _roll("jump", BAR * 3.0)


func _film_mars() -> void:
	await _play_game("workshop", 5.6)
	await _roll("mars", BAR)


func _film_io() -> void:
	await _play_game("lavafloor", 4.0)
	await _roll("io", BAR)


func _film_titan() -> void:
	await _play_game("glide", 11.0)
	await _roll("titan", BAR)


func _play_game(id: String, seconds: float) -> void:
	await _stand(MOON)
	await _game(id, PackedStringArray([id, "auto", "t=%s" % seconds]))
	_tidy()


## 놀이 화면에서 글쇠 안내와 닫기 단추를 걷는다. 점수와 놀이의 말은 그대로 둔다
func _tidy() -> void:
	for part: Control in [_main.sheet()._guide, _main.sheet()._shut, _main.sheet()._tag]:
		if part != null:
			part.modulate.a = 0.0


func _film_mail() -> void:
	await _room("room", "pairmail", PackedStringArray(["pairmail", "t=3.4"]))
	_tidy()
	await _roll("mail", BAR * 1.5)


func _film_race() -> void:
	await _room("room", "starroad", PackedStringArray(["starroad", "t=5"]))
	_tidy()
	await _roll("race", BAR * 1.5)


## 37.5~45초: 절구와 나란히 앉아 별을 본다
func _film_gaze() -> void:
	await _gaze(MOON, PackedStringArray([MOON, "hero=kkomul", "page=1", "t=0.0"]))
	_bare()
	_main.sheet().panel.visible = false
	_main.view.gazing._eye *= 0.74
	_main.view.gazing._aim()
	await _roll("gaze", BAR * 3.0)


## 45~50초: 온 우주가 우표 한 장이 되고, 봉투에 이름이 적힌다. 오프닝의 마지막 장면이다
func _film_title() -> void:
	_main.show_opening()
	await wait(0.2)
	_main.view.jump(31.6)
	_main.view._skip.scale = Vector2.ZERO
	while _main.view.at() < 33.0:
		await get_tree().process_frame
	# 제목과 소인이 다 나온 다음에 체험판 이야기를 한 줄
	await _roll("title", BAR * 2.0, func() -> void:
		get_tree().create_timer(1.7).timeout.connect(func() -> void: _address(WORDS["title"][1 if Say.tongue != "ko" else 0])))


## 봉투의 비어 있는 주소 줄부터 손글씨로 적는다. 소인과 겹치지 않는다
func _address(words: String) -> void:
	var cover: Control = _main.view._cover
	var hand: Label = cover._to
	var lines := words.split("\n")
	for number: int in range(lines.size()):
		var line := Ui.letter(lines[number], 0.0, 40, Ui.INK)
		line.autowrap_mode = TextServer.AUTOWRAP_OFF
		line.position = cover.position + (hand.position + Vector2(0, 72.0 * (number + 1) + 3.0)) * cover.scale.x
		line.modulate.a = 0.0
		_over.add_child(line)
		create_tween().tween_property(line, "modulate:a", 1.0, 0.5).set_delay(0.45 * number)
