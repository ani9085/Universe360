extends "res://scenes/games/game_sheet.gd"
## 까치 다리 건너기(견우성). 고개를 들고 깨어 있는 까치만 밟을 수 있다. 차례를 외워 두었다가 앞줄과 뒷줄을 골라 뛴다.
## 견우성과 직녀성은 14.8광년 떨어져 있다. 빛의 빠르기로도 열다섯 해 가까이 걸리는 길이다.

const Figure := preload("res://scenes/characters/figure.gd")
const Neighbours := preload("res://scenes/surface/neighbours.gd")
const BIRD := 1.75                        ## 까치 크기
const HALF := 13.2                        ## 다리 길이의 절반(m)
const FRONT := 5.2
const BACK := -3.8
const HOP := 0.52                         ## 한 번 뛰는 시간(초)

var _steps := 6
var _answer: Array = []                   ## 0 뒷줄이 깨어 있음, 1 앞줄이 깨어 있음
var _birds: Array = []                    ## [[뒷줄 {node, up, tuck, doze, at, sink}, 앞줄], …]
var _state := "show"                      ## show 외우기 → ask 고르기 → hop → ok/fall → (다음 다리)
var _clock := 0.0
var _said := -1
var _at := -1                             ## 지금 서 있는 칸(-1 = 땅)
var _row := 0
var _pick := 0
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _known: Array = []                    ## 이미 밟아 본 칸
var _lives := 3
var _bridge := 0
var _bridges := 3
var _marks_now: Array = []
var _slips := 0
var _friend: Node3D
var _glow: MeshInstance3D


func info() -> Dictionary:
	return {
		"style": "stage",
		"goal": Say.t("깨어 있는 까치만 밟고 다리 셋을 건너요."),
		"how": [Say.t("까치들이 차례로 고개를 들어요. 어느 줄이 깨어 있는지 외워요."), [["↑", "↓"], Say.t("뒷줄이나 앞줄로 뛰어요. 까치를 눌러도 돼요.")], Say.t("졸고 있는 까치를 밟으면 미끄러져요. 다시 처음부터 건너면 돼요.")],
		"keys": [[["↑"], Say.t("뒷줄로")], [["↓"], Say.t("앞줄로")]],
		"why_title": Say.t("견우와 직녀는 얼마나 떨어져 있을까요?"),
		"why": Say.t("견우성과 직녀성 사이는 빛으로도 열다섯 해 가까이 걸려요. 여름밤에 하늘을 보면 은하수를 사이에 두고 두 별이 마주 보고 있어요. 칠석은 음력 칠월 초이렛날이에요."),
		"lines": {3: Say.t("까치 등에서 등으로 나비처럼 건넜어요. 직녀 마을까지 소문이 났어요!"), 2: Say.t("조금 미끄러졌지만 끝까지 건넜어요. 까치들이 뿌듯해해요."), 1: Say.t("까치가 많이 졸았네요. 다음에는 입으로 '뒤, 앞, 앞' 하고 외워 보세요.")},
	}


func prepare() -> void:
	for node: Node3D in stage.crowd:
		node.visible = false
	stage.put(stage.guest, -17.6, -3.4, 0.0, 4.0)
	_friend = Figure.new()
	stage.props.add_child(_friend)
	var made: Array = Neighbours.figure_of("vega.isle", 0, {})
	_friend.setup(made[0], made[1])
	stage.put(_friend, HALF + 6.2, -0.8, 0.0, 6.0)
	_glow = _milky_way()
	stage.props.add_child(_glow)
	stage.view(Vector3(0, 19.0, 32), Vector3(0, 4.0, 0))
	_bridge = 0
	_slips = 0
	_marks_now = []
	_birds = []
	_build()


func begin() -> void:
	pips(_bridges, _marks_now, "")
	say(Say.t("눈 크게 뜨고 봐. 고개 드는 줄이 길이야!"), 2.4)


## 은하수: 다리 밑으로 흐르는 별 강물.
func _milky_way() -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng_ := RandomNumberGenerator.new()
	rng_.seed = 11
	for index: int in range(420):
		var x := rng_.randf_range(-HALF - 3.0, HALF + 3.0)
		var z := rng_.randfn(0.6, 3.1)
		var at := Vector3(x, _arch(x) - 1.7 + rng_.randfn(0.0, 0.35), z)
		var size_ := rng_.randf_range(0.05, 0.15) * (2.2 if index % 23 == 0 else 1.0)
		var tint_: Color = [Color("#fff6d8"), Color("#cfe4ff"), Color("#ffffff"), Color("#ffd9b0")][index % 4]
		for corner: Array in [[Vector3(-1, 0, 0), Vector3(0, 1.4, 0), Vector3(1, 0, 0)], [Vector3(-1, 0, 0), Vector3(1, 0, 0), Vector3(0, -1.4, 0)]]:
			for point: Vector3 in corner:
				tool.set_color(tint_)
				tool.add_vertex(at + point * size_)
	node.mesh = tool.commit()
	var paint_ := StandardMaterial3D.new()
	paint_.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint_.vertex_color_use_as_albedo = true
	paint_.vertex_color_is_srgb = true
	paint_.albedo_color = Color(1.25, 1.25, 1.25)
	paint_.cull_mode = BaseMaterial3D.CULL_DISABLED
	node.material_override = paint_
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


static func _arch(x: float) -> float:
	return 1.9 + 3.1 * (1.0 - pow(x / (HALF + 2.0), 2.0))


func _build() -> void:
	for pair: Array in _birds:
		for bird: Dictionary in pair:
			bird["node"].queue_free()
	_steps = [[4, 5, 6], [5, 6, 7], [6, 7, 8]][tier][_bridge]
	_birds = []
	_answer = []
	_known = []
	for step: int in range(_steps):
		_answer.append(rng.randi() % 2)
		if step >= 2 and _answer[step] == _answer[step - 1] and _answer[step] == _answer[step - 2]:
			_answer[step] = 1 - _answer[step]
		var pair: Array = []
		for row: int in range(2):
			var x := _step_x(step)
			var node := Node3D.new()
			node.position = Vector3(x, _arch(x), BACK if row == 0 else FRONT)
			node.rotation.y = PI + rng.randf_range(-0.12, 0.12)
			node.scale = Vector3.ONE * BIRD
			var bird := {"node": node, "home": node.position, "sink": 0.0, "lift": 0.0, "seed": rng.randf() * TAU}
			for mood: String in ["up", "tuck", "doze"]:
				bird[mood] = Clay.part("stepbirds", mood)
				bird[mood].visible = mood == "tuck"
				node.add_child(bird[mood])
			stage.props.add_child(node)
			pair.append(bird)
		_birds.append(pair)
	_lives = 3
	_to_ground()
	_state = "show"
	_clock = -0.9
	_said = -1


func _step_x(step: int) -> float:
	return lerpf(-HALF + 2.4, HALF - 2.4, step / float(_steps - 1))


func _to_ground() -> void:
	_at = -1
	_row = 1
	_from = Vector3(-HALF - 2.4, stage.floor_at(-HALF - 2.4, 1.0), 1.0)
	_to = _from
	stage.put(stage.hero, _from.x, _from.z, 0.0, 3.0)


func _mood(bird: Dictionary, mood: String) -> void:
	for name_: String in ["up", "tuck", "doze"]:
		bird[name_].visible = name_ == mood


func _pace() -> float:
	return [0.85, 0.70, 0.56][tier] * (1.4 if easy else 1.0)


func press(name_: String) -> void:
	if _state != "ask":
		return
	match name_:
		"up", "left": _jump(0)
		"down", "right": _jump(1)


func touch(at: Vector2, kind: String) -> void:
	if kind != "down" or _state != "ask" or _at + 1 >= _steps:
		return
	var pair: Array = _birds[_at + 1]
	var a: float = stage.on_screen(pair[0]["home"]).distance_to(at)
	var b: float = stage.on_screen(pair[1]["home"]).distance_to(at)
	if minf(a, b) < 190.0:
		_jump(0 if a < b else 1)


func _jump(row: int) -> void:
	_row = row
	_from = stage.hero.position
	var bird: Dictionary = _birds[_at + 1][row]
	_to = bird["home"] + Vector3(0, 0.36 * BIRD, 0)
	_state = "hop"
	_clock = 0.0
	Sfx.play("hop")


func play(delta: float) -> void:
	_clock += delta
	match _state:
		"show":
			var pace := _pace()
			var step := floori(_clock / pace)
			if _clock >= 0.0 and step != _said:
				_said = step
				for number: int in range(_steps):
					for row: int in range(2):
						_mood(_birds[number][row], "up" if number == step and row == _answer[number] else "tuck")
				if step < _steps:
					Sfx.play("caw", 0.7, 0.9 + 0.12 * _answer[step] + step * 0.02)
			if _clock > pace * _steps + 0.35:
				_state = "ask"
				_clock = 0.0
				say(Say.t("자, 뒤로? 앞으로?"), 1.6)
		"hop":
			var t := minf(_clock / HOP, 1.0)
			stage.hero.position = _from.lerp(_to, t) + Vector3(0, 2.5 * 4.0 * t * (1.0 - t), 0)
			_face(_to)
			if t >= 1.0:
				_land_on()
		"ok":
			if _clock > 0.12:
				if _at >= _steps - 1:
					_from = stage.hero.position
					_to = Vector3(HALF + 1.4, stage.floor_at(HALF + 1.4, 2.2), 2.2)
					_state = "cross"
					_clock = 0.0
					Sfx.play("hop")
				else:
					_state = "ask"
		"cross":
			var t := minf(_clock / 0.6, 1.0)
			stage.hero.position = _from.lerp(_to, t) + Vector3(0, 2.8 * 4.0 * t * (1.0 - t), 0)
			_face(_to)
			if t >= 1.0:
				_crossed()
		"cheer":
			if _clock > 1.7:
				_bridge += 1
				if _bridge >= _bridges:
					finish_play(3 if _slips <= 1 else (2 if _slips <= 4 else 1))
					return
				_build()
		"fall":
			var bird: Dictionary = _birds[_at + 1][_row]
			var drop := 5.2 * _clock * _clock
			bird["sink"] = drop
			stage.hero.position = _to - Vector3(0, drop, 0)
			stage.hero.rotation.y += delta * 5.0
			if _clock > 1.05:
				_after_fall()
	_float(delta)


func _face(point: Vector3) -> void:
	var way: Vector3 = point - stage.hero.position
	if Vector2(way.x, way.z).length() > 0.3:
		stage.hero.rotation.y = lerp_angle(stage.hero.rotation.y, atan2(-way.x, -way.z), 0.25)


func _land_on() -> void:
	var step := _at + 1
	var bird: Dictionary = _birds[step][_row]
	_clock = 0.0
	if _answer[step] == _row:
		_mood(bird, "up")
		_at = step
		if step not in _known:
			_known.append(step)
		_state = "ok"
		Sfx.note(523.25 * pow(1.0595, [0, 2, 4, 7, 9, 12, 14, 16][mini(step, 7)]), 0.4, 0.4)
		Sfx.play("land", 0.5)
	else:
		_mood(bird, "doze")
		_state = "fall"
		_slips += 1
		_lives -= 1
		Sfx.play("snooze")
		stage.hero.set_mood("oh")
		pop(Say.t("쿨쿨…"), stage.on_screen(bird["home"]) - Vector2(0, 40), Ui.PAPER, 44)


func _after_fall() -> void:
	stage.hero.mood_home()
	for pair: Array in _birds:
		for bird: Dictionary in pair:
			bird["sink"] = 0.0
			_mood(bird, "tuck")
	_to_ground()
	if _lives <= 0:
		# 세 번 미끄러지면 까치들이 길을 한 번 더 보여 준다.
		_lives = 3
		_state = "show"
		_clock = -0.8
		_said = -1
		say(Say.t("까치들이 한 번 더 보여 준대."), 2.0)
	else:
		_state = "ask"
		_clock = 0.0


func _crossed() -> void:
	_state = "cheer"
	_clock = 0.0
	_marks_now.append(2 if _slips == int(get_meta("slips", 0)) else 1)
	set_meta("slips", _slips)
	pips(_bridges, _marks_now, "")
	stage.hero.cheer(1.4)
	_friend.cheer(1.4)
	stage.guest.wave(1.4)
	for pair: Array in _birds:
		for bird: Dictionary in pair:
			_mood(bird, "up")
	Sfx.play("arrive")
	pop(Say.t("다 건넜다!"), size * Vector2(0.5, 0.28), Ui.STAR, 60)


func _float(delta: float) -> void:
	var calm := 0.0 if Settings.value("calm") else 1.0
	for step: int in range(_birds.size()):
		for row: int in range(2):
			var bird: Dictionary = _birds[step][row]
			var here := _at == step and _row == row and _state in ["ok", "ask"]
			var awake: bool = _state == "show" and bird["up"].visible
			bird["lift"] = lerpf(float(bird["lift"]), 1.5 if awake else 0.0, 1.0 - exp(-delta * 12.0))
			var bob := float(bird["lift"]) + sin(time * 2.1 + float(bird["seed"])) * 0.16 * calm - (0.25 if here else 0.0)
			bird["node"].position = bird["home"] + Vector3(0, bob - float(bird["sink"]), 0)
			bird["node"].rotation.z = sin(time * 1.4 + float(bird["seed"])) * 0.05 * calm
			if here:
				stage.hero.position = bird["node"].position + Vector3(0, 0.36 * BIRD, 0)
	if _state == "ask" and _at >= 0:
		stage.hero.rotation.y = lerp_angle(stage.hero.rotation.y, -PI * 0.5 - 0.5, 1.0 - exp(-delta * 5.0))


func paint(c: Control) -> void:
	if phase != "play":
		return
	if _state == "show":
		var words := Say.t("외우는 시간")
		var at := Vector2(size.x * 0.5, 128)
		var wide := maxf(184.0, Ui.font("bold").get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x + 48.0)
		c.draw_style_box(_pip_paper(), Rect2(at - Vector2(wide * 0.5, 24), Vector2(wide, 48)))
		words_at(c, words, at, 24)
	elif _state == "ask" and _at + 1 < _steps:
		var pair: Array = _birds[_at + 1]
		var lift := 6.0 * sin(time * 5.0)
		key_at(c, "↑", stage.on_screen(pair[0]["home"] + Vector3(0, 2.4, 0)) + Vector2(0, lift - 8.0))
		key_at(c, "↓", stage.on_screen(pair[1]["home"] + Vector3(0, -1.5, 0)) + Vector2(0, 14.0 - lift))


func auto_play(_delta: float) -> void:
	if _state == "ask" and _clock > 0.1 and _at + 1 < _steps:
		show_key("up" if _answer[_at + 1] == 0 else "down")
		_jump(_answer[_at + 1])
