extends Node3D
## 같이 놀기의 무대. 혼자 하는 여행(저장)과는 따로, 놀이가 태어난 별로 옮겨 가며 둘이 논다.
## options: heroes [왼쪽, 오른쪽], game(놀이 하나) 또는 rounds(멀리 가기 시합의 판 수), here, seed
## 다른 컴퓨터의 친구와 하면 partner(그 친구의 자리)도 있다. 누가 이겼는지는 왼쪽에 앉은 선장의 컴퓨터가 정한다.

const Say := preload("res://src/core/say.gd")
const Race := preload("res://src/content/race.gd")
const Games := preload("res://scenes/games/registry.gd")
const Stage := preload("res://scenes/games/stage.gd")
const WorldScene := preload("res://scenes/surface/world_scene.gd")
const RaceSheet := preload("res://scenes/together/race_sheet.gd")
const PlanetMap := preload("res://scenes/surface/planet_projection.gd")

const WORLD_SEED := 73
const TURN := 100                 ## 한 판에 쓰는 말 번호의 폭. 0 은 지도, 1~ 은 놀이, 90 은 누가 이겼는지
const VERDICT := 90
const TIER := 1

var stage: Node3D
var world: Node3D
var place := ""
var race: RefCounted
var auto := false                 ## 검증용: 두 자리 모두 스스로 논다

var _session: RefCounted
var _main: Node
var _options: Dictionary = {}
var _sheet: Control
var _camera: Camera3D
var _time := 0.0
var _winner := -1
var _close := false
var _first := 0
var _going := false               ## 이미 방으로 돌아가는 중
var _pal: RefCounted              ## 다른 컴퓨터의 친구와의 말길. 한 컴퓨터에서 할 때는 없다


func setup(session: RefCounted, _ui: Control, main: Node, options: Dictionary) -> void:
	_session = session
	_main = main
	_options = options
	_camera = Camera3D.new()
	_camera.fov = 46.0
	_camera.near = 0.3
	_camera.far = 12000.0
	add_child(_camera)
	if options.has("partner"):
		_pal = main.link.pal_with(options["partner"], 1 if options["here"][0] else 0)
		_pal.word.connect(_on_word)
		_pal.gone.connect(_on_gone)
	if options.has("rounds"):
		_visit("sol.earth")
		_begin_race()
	else:
		_play(options["game"])


func on_state(_state: Dictionary) -> void:
	pass


func _exit_tree() -> void:
	if _pal != null:
		_pal.drop(true)


## 지금 놀이의 말 번호가 시작하는 곳
func pal_base() -> int:
	return race.played * TURN if race != null else 0


func _leading() -> bool:
	return _options.get("here", [true, true])[0]


## 지도에서 친구가 한 일(시작하기, 봉투 고르기)과 선장이 알려 온 승부
func _on_word(who: int, what: Dictionary) -> void:
	if _sheet is RaceSheet:
		if what.get("won") is int:
			_pal.turn_to((race.played + 1) * TURN)
			_sheet.settle(clampi(what["won"], -1, 1))
		else:
			_sheet.hear(who, what)


func _on_gone() -> void:
	if not is_inside_tree() or _going:
		return
	if _sheet is RaceSheet:
		_main.toast(Say.t("친구가 시합을 그만뒀어요."))
	_home()


func _begin_race() -> void:
	race = Race.new().setup(Race.places_of(_session), int(_options["rounds"]), int(_options.get("seed", randi())))
	_first = 0
	_show_map()


## 그 별로 옮겨 간다. 이미 거기 있으면 그대로 둔다.
func _visit(id: String) -> void:
	_strike()
	if place == id:
		return
	if world != null:
		remove_child(world)
		world.queue_free()
	place = id
	world = WorldScene.new()
	add_child(world)
	# 여러 세계에서 시험할 때만 땅을 바꾼다. 연결된 방은 양쪽이 늘 같은 땅을 써야 한다.
	var world_seed := WORLD_SEED if _pal != null else int(_options.get("test_world", WORLD_SEED))
	world.build(id, {"catalog": _session.catalog, "ephemeris": _session.ephemeris, "jd": _session.current_jd()}, {"seed": world_seed, "deposits": []})
	_main._play_place(id)
	_gaze(0.0)


func _strike() -> void:
	if stage != null:
		remove_child(stage)
		stage.queue_free()
		stage = null
	_camera.make_current()


## 지도를 보는 동안 뒤에서는 마을을 천천히 둘러본다.
func _process(delta: float) -> void:
	if world == null or stage != null:
		return
	_time += delta
	_gaze(delta)


func _gaze(delta: float) -> void:
	var way := Vector2.from_angle(_time * 0.03)
	var from: Vector3 = PlanetMap.to_sphere(way.x * 46.0, way.y * 46.0, 26.0)
	_camera.look_at_from_position(from, PlanetMap.to_sphere(0.0, 0.0, 2.0), Vector3.UP)
	world.follow(_camera.global_transform, Vector3.UP, PlanetMap.to_sphere(0.0, 0.0, 0.0), delta)


# ───────────────────────── 시합 ─────────────────────────

## hold: 선장이 승부를 알려 줄 때까지 기다리는 지도
func _show_map(hold: bool = false) -> void:
	_sheet = RaceSheet.new()
	_sheet.setup_race(_main, race, _options["heroes"])
	_sheet.hold = hold
	_sheet.auto = auto
	_sheet.here = _options.get("here", [true, true])
	if _pal != null:
		_sheet.wire = _pal.say
	_sheet.wants_game.connect(func(id: String) -> void: _main.blink(_play.bind(id)))
	_sheet.left.connect(_leave_map)
	_main.open_sheet(_sheet)


func _leave_map(again: bool) -> void:
	if again and _pal != null:
		_main.link.begin("race", {"rounds": _options["rounds"], "seats": _options["seats"], "seed": randi() & 0x7FFFFFFF})
	elif again:
		_options["seed"] = randi()
		_main.blink(func() -> void:
			_visit("sol.earth")
			_begin_race()
		)
	else:
		_home()


func _home() -> void:
	if _going:
		return
	_going = true
	if _main.link.on():
		if _pal != null:
			_pal.drop(not _main.link.leading())
		if _main.link.leading():
			_main.link.back_to_room()          # 모두 방으로 돌아온다
		else:
			_main.blink(func() -> void:
				_main.show_title(true)
				_main.open_room()
			, true)
		return
	_main.blink(func() -> void:
		_main.show_title()
		_main.open_together()
	)


# ───────────────────────── 놀이 ─────────────────────────

func _play(id: String) -> void:
	_visit(Race.HOMES[id])
	var heroes: Array = _options["heroes"]
	var person: Dictionary = _session.worlds.neighbour(place, 0, heroes[0])
	stage = Stage.new()
	add_child(stage)
	stage.setup(world, {
		"place": place, "hero": heroes[0], "person": person, "index": 0, "people": _session.worlds.neighbours(place, heroes[0]),
		"helmet": world.look.get("helmet", true) and heroes[0] not in ["dalgrak", "kkomul"],
		"gravity": _session.worlds.weight(place, _session.catalog.get_body(place).get("surface_gravity_ms2")),
	})
	var game := Games.create(id)
	var given := {"place": place, "hero": heroes[0], "friend": heroes[1], "person": person, "index": 0, "stage": stage, "tier": TIER,
			"reward": false, "race": race != null, "here": _options.get("here", [true, true]), "first": _first, "seed": int(_options.get("seed", randi())) + _round()}
	if _pal != null:
		given["pal"] = _pal
		given["easy"] = false
	game.setup_game(_main, given)
	game.finished.connect(func(stars: int) -> void: _on_finished(game, stars))
	_first = 1 - _first
	game.wants_fresh.connect(func() -> void:
		_first = 1 - _first          # 시범은 판으로 치지 않는다
		_main.blink(_play.bind(id), true)
	)
	_sheet = game
	_main.open_sheet(game)
	if auto:
		game.auto = true
		game.begin_now()


func _round() -> int:
	return race.played if race != null else 0


func _on_finished(game: Control, stars: int) -> void:
	var winner: int = game.winner()
	if race == null or (_pal != null and stars < 0):
		_home()
		return
	if _pal != null:
		_judge(winner)
		return
	_main.blink(func() -> void:
		_strike()
		_main.drop_sheet()
		_show_map()
		if stars >= 0:
			_sheet.settle(winner)
	)


## 두 컴퓨터가 늘 같은 지도를 보도록, 승부는 선장의 것을 따른다. 손님은 그 말이 올 때까지 지도에서 기다린다.
func _judge(winner: int) -> void:
	var verdict := pal_base() + VERDICT
	_main.blink(func() -> void:
		_strike()
		_main.drop_sheet()
		if _leading():
			_show_map()
			_pal.turn_to(verdict)
			_pal.say(0, {"won": winner})
			_pal.turn_to((race.played + 1) * TURN)
			_sheet.settle(winner)
		else:
			_show_map(true)
			_pal.turn_to(verdict)
	, true)
