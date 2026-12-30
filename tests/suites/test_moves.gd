extends RefCounted
## 몸으로 하는 놀이 넷(달 멀리뛰기, 바닥은 용암, 달려서 날아오르기, 느린 낙하)의 규칙과 난이도.
## 난이도는 사람처럼 손이 조금씩 어긋나는 선수를 여러 판 세워서 잰다.

const Jump := preload("res://src/content/moonjump.gd")
const Lava := preload("res://src/content/lavafloor.gd")
const Run := preload("res://src/content/wingrun.gd")
const Fall := preload("res://src/content/slowfall.gd")
const Worlds := preload("res://src/content/worlds.gd")
const Registry := preload("res://scenes/games/registry.gd")
const Stage := preload("res://scenes/games/stage.gd")
const PlanetMap := preload("res://scenes/surface/planet_projection.gd")

const TICK := 1.0 / 60.0


static func run(t: RefCounted) -> void:
	t.suite("moves")
	_places(t)
	_moonjump(t)
	_jump_card(t)
	_above_card(t)
	_lane(t)
	_lavafloor(t)
	_wingrun(t)
	_pier(t)
	_slowfall(t)


static func _places(t: RefCounted) -> void:
	var worlds := Worlds.load_default()
	for pair: Array in [["sol.earth.moon", "moonjump"], ["sol.jupiter.io", "lavafloor"], ["sol.saturn.titan", "wingrun"], ["sol.uranus", "slowfall"]]:
		var list: Array = worlds.games(pair[0])
		t.ok(list.size() == 2 and list[1] == pair[1] and list[0] == worlds.game(pair[0]), "%s: 첫 놀이 다음에 %s 도 할 수 있다" % pair)
		t.ok(Registry.has(pair[1]), "%s 놀이가 등록되어 있다" % pair[1])


# ───────────────────────── 달 ─────────────────────────

## 때를 spread 초쯤 어긋나게 누르는 선수가 한 번 뛴 거리
static func _leap(jump: RefCounted, rng: RandomNumberGenerator, spread: float) -> float:
	jump.ready()
	jump.run()
	var aim := rng.randfn(0.0, spread)
	for _n: int in range(60 * 40):
		if jump.due_in() <= -aim if jump.state != "air" else (jump.due_in() <= -aim and aim < 0.0):
			var q: float = jump.press()
			if q >= 0.0:
				jump.launch(q, minf(jump.s, 0.0) if jump.hop == 0 else jump.s)
				aim = rng.randfn(0.0, spread)
		for event: Array in jump.step(TICK):
			if event[0] == "due":
				jump.launch(event[1], jump.s)
				aim = rng.randfn(0.0, spread)
			elif event[0] == "end":
				return jump.length()
	return -1.0


class LastJump extends "res://scenes/games/moonjump_game.gd":
	var stars := 0

	func seat_name(who: int) -> String:
		return ["하루", "꼬물"][who]

	func finish_play(number: int) -> void:
		stars = number


## 이웃의 22 m 깃발과 내 최고 기록을 구분한다. 세 번째 시도가 짧아도 세 번 중 가장 멀리 간 곳을 보여 준다.
static func _jump_card(t: RefCounted) -> void:
	const Records := preload("res://src/ui/records.gd")
	const Say := preload("res://src/core/say.gd")
	var path: String = Records.path
	var temp := "user://jump_card_%d_%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	Records.use(temp)
	Records.keep("jump", 4098)
	var game := LastJump.new()
	game.place = game.MOON
	game._goal = 22.0
	game._done = [3, 0]
	game._best = [31.7, 0.0]
	game._next()
	t.eq(game.stars, 3, "넘은 깃발은 별 셋")
	t.eq(Records.best("jump"), 4098, "이전 기록이 더 길다")
	t.ok("새 기록" not in game.info()["lines"][3], "깃발을 넘을 때마다 새 기록이라고 하지 않는다")
	t.ok("31.70\u00a0m" in game.result_tip() and "40.98\u00a0m" in game.result_tip(), "이번 판의 거리와 내 기록을 구분하고 단위를 같은 줄에 적는다")
	game._best[0] = 40.97
	game._next()
	t.ok("40.97\u00a0m" in game.result_tip() and "40.98\u00a0m" in game.result_tip(), "1 cm 차이도 순위표에 적는 단위까지 보인다")
	for kind: String in ["easy", "auto", "other", "moon", "equal"]:
		game.place = game.MOON if kind != "other" else "sol.earth"
		game.auto = kind == "auto"
		game.easy = kind == "easy"
		game._best[0] = 41.1
		game._next()
		t.eq(Records.best("jump"), 4110 if kind in ["moon", "equal"] else 4098, "달에서 규칙에 맞게 직접 뛴 것만 기록 " + kind)
		t.eq(Say.t("새 기록이에요!") in game.result_tip(), kind == "moon", "실제로 더 멀리 뛴 때만 갱신 " + kind)
	game.duo = true
	game._best = [22.11, 22.12]
	var paper := VBoxContainer.new()
	game._duo_result(paper)
	var written := ""
	for line: Label in paper.find_children("*", "Label", true, false):
		written += line.text
	var result := preload("res://src/ui/ui_kit.gd").keep("하루  22.11\u00a0m   ·   꼬물  22.12\u00a0m")
	t.ok(result in written, "둘이 같은 별을 받아도 각자 뛴 거리를 이름과 나란히 남긴다")
	paper.free()
	game.free()
	# 다른 두 곳의 거리도 순위에 맞춰 재고 느긋한 판을 내 기록이라고 말하지 않는다.
	var swing := preload("res://scenes/games/geune_game.gd").new()
	swing._best = 2.39
	swing._record = 240
	t.ok("2.39\u00a0m" in swing.result_tip() and "2.40\u00a0m" in swing.result_tip(), "그네의 1 cm 차이")
	var wing := preload("res://scenes/games/wingrun_game.gd").new()
	Records.keep("raft", 997)
	wing._closest = 0.04
	t.ok("0.04\u00a0m" in wing.result_tip() and "0.03\u00a0m" in wing.result_tip(), "뗏목의 한가운데까지 1 cm 차이")
	for play: Control in [swing, wing]:
		for how: String in ["easy", "auto"]:
			play.easy = how == "easy"
			play.auto = how == "auto"
			t.ok("기록" not in play.result_tip(), "%s에서는 이번 판의 거리를 알려 준다" % how)
		play.free()
	DirAccess.remove_absolute(temp)
	Records.use(path)


## 지구 그네가 끝난 자리. 인형을 움직이지 않고 마지막 종이 위로 두 얼굴을 담는다.
static func _above_card(t: RefCounted) -> void:
	var stage := Stage.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(stage)
	stage.add_child(stage.camera)
	stage.add_child(stage.props)
	stage.add_child(stage._lamp)
	stage.hero = Stage.Figure.new().setup("haru", {"size": 3.6})
	stage.guest = Stage.Figure.new().setup("bori", {"size": 3.6})
	stage.add_child(stage.hero)
	stage.add_child(stage.guest)
	stage.hero.position = Vector3(-3.4, 0, 5.4)
	stage.guest.position = Vector3(-7.6, 0, -3.4)
	stage.view(Vector3(0.6, 11.0, 38.5), Vector3(0.6, 8.7, 0), 0.0, 44.0)
	var first := stage.camera.transform
	for edge: float in [0.8, 0.64, 0.31, 0.29]:
		for tick: int in range(90):
			stage.show_finish(edge, TICK)
		for doll: Node3D in [stage.hero, stage.guest]:
			var glass := stage.camera.to_local(doll.to_global(Vector3.UP * doll.crown()))
			var chin := stage.camera.to_local(doll.to_global(Vector3.UP * doll.chin()))
			var span := 2.0 * tan(deg_to_rad(stage.camera.fov * 0.5))
			t.ok(0.5 + chin.y / chin.z / span <= edge, "종이 위로 턱이 보인다(%.2f)" % edge)
			t.ok(0.5 + glass.y / glass.z / span >= 0.01, "고개를 숙여도 위로 잘리지 않는다(%.2f)" % edge)
		if edge == 0.8:
			t.ok(first.is_equal_approx(stage.camera.transform), "이미 잘 보이면 그대로 둔다")
	stage.reset()
	t.ok(stage.camera.transform.is_equal_approx(first), "다시 놀 때 결과를 보던 각도가 남지 않는다")
	stage.free()


static func _moonjump(t: RefCounted) -> void:
	t.ok(is_equal_approx(Jump.quality(0.0, 1), 1.0) and Jump.quality(1.0, 1) == 0.0, "멀리뛰기: 딱 맞으면 1, 크게 어긋나면 0")
	t.ok(Jump.quality(0.2, 0) > Jump.quality(0.2, 1) and Jump.quality(0.2, 1) > Jump.quality(0.2, 2), "어려울수록 같은 어긋남에 짜다")
	t.ok(Jump.quality(0.3, 1, true) > Jump.quality(0.3, 1), "느긋하게 하면 너그럽다")
	var moon: RefCounted = Jump.new().setup(0, false, 1.624)
	moon.launch(1.0, 0.0)
	var earth: RefCounted = Jump.new().setup(0, false, Jump.EARTH)
	earth.launch(1.0, 0.0)
	t.ok(absf(moon.air / earth.air - Jump.EARTH / 1.624) < 0.001, "같은 힘이면 달에서 %.1f배 오래 떠 있다" % (moon.air / earth.air))
	t.ok(absf(moon.length() / moon.on_earth() - Jump.EARTH / 1.624) < 0.001, "지구였다면의 길이는 중력의 비만큼 짧다")
	var early: RefCounted = Jump.new().setup(0, false, 1.624)
	early.launch(1.0, -4.0)
	t.ok(absf(early.length() - (moon.length() - 4.0)) < 0.001, "구름선보다 4 m 일찍 뛰면 기록은 그만큼 짧다")
	t.ok(absf(early.on_earth() - moon.on_earth()) < 0.001 and absf(early.flown() - moon.flown()) < 0.001, "지구와 견주는 길이는 발을 뗀 곳부터 재서, 일찍 뛰어도 0 이 되지 않는다")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for tier: int in range(3):
		var jump: RefCounted = Jump.new().setup(tier, false, 1.624)
		var goal: float = Jump.mark(tier)
		var got := {0.02: 0, 0.2: 0, 0.45: 0}
		var never := false
		for spread: float in got:
			for _game: int in range(120):
				var best := 0.0
				for _try: int in range(3):
					var far := _leap(jump, rng, spread)
					never = never or far < 0.0
					best = maxf(best, far)
				got[spread] += int(Jump.stars(best, goal) == 3)
		print("  멀리뛰기 %d단계 별 셋: 꼭 맞춤 %d%%  보통 %d%%  아무렇게나 %d%%" % [tier, got[0.02] * 100 / 120, got[0.2] * 100 / 120, got[0.45] * 100 / 120])
		t.ok(not never, "멀리뛰기 %d단계: 언제나 끝이 난다" % tier)
		t.ok(got[0.02] >= 114, "멀리뛰기 %d단계: 때를 맞추면 이웃의 깃발을 넘는다" % tier)
		t.ok(got[0.2] >= 36 and got[0.2] > got[0.45], "멀리뛰기 %d단계: 보통 솜씨로도 열에 셋은 넘는다" % tier)
		t.ok(tier == 0 or got[0.45] <= 60, "멀리뛰기 %d단계: 아무 때나 누르면 반도 넘지 못한다" % tier)


# ───────────────────────── 이오 ─────────────────────────

## 이웃과 한 판. pause: 선수가 돌마다 생각하는 시간, slip: 엉뚱한 쪽으로 뛰는 몫. 돌려주는 값: [걸린 시간, 나, 이웃, 빠진 횟수]
## 집만 흩어 놓은 가짜 마을.
class Village extends Node3D:
	var clear_spots: Array = []
	var sun_way := Vector3.UP
	func open_at(_flat: Vector2, _room: float) -> bool:
		return true
	func big_spots() -> Array:
		return clear_spots


## 옆에서 따라가며 보는 놀이라, 길과 카메라 사이에 집이 서면 내려앉을 자리가 안 보인다.
static func _lane(t: RefCounted) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 360
	var long := (Jump.RUN + 46) * Jump.SHOW
	var worst := INF
	for layout: int in range(12):
		var village := Village.new()
		for house: int in range(9):
			village.clear_spots.append({"flat": Vector2.from_angle(TAU * house / 9.0 + rng.randf_range(-0.3, 0.3)) * rng.randf_range(45.0, 110.0), "radius": 5.4})
		var stage: Node3D = Stage.new()
		stage.world = village
		var found: Array = stage.pick_run(long, 15.0)
		var way: Vector3 = found[0]
		for number: int in range(28):
			var along: float = (float(found[1]) + long * number / 27.0) / PlanetMap.RADIUS
			for share: float in [0.0, 6.0, 12.0, 18.0, 24.0]:
				var at := (Vector3.UP * cos(along) + way * sin(along)) * cos(share / PlanetMap.RADIUS) + way.cross(Vector3.UP) * sin(share / PlanetMap.RADIUS)
				for spot: Dictionary in village.clear_spots:
					worst = minf(worst, acos(clampf(at.dot(PlanetMap.normal_at(spot["flat"].x, spot["flat"].y)), -1.0, 1.0)) * PlanetMap.RADIUS - float(spot["radius"]))
		for part: Node in [stage.camera, stage.props, stage._lamp]:
			part.free()
		stage.free()
		village.free()
	t.ok(worst > 2.0, "마을을 열두 번 바꿔도 멀리뛰기 길과 카메라 사이에 집이 서지 않는다(가장 가까운 집까지 %.1f m)" % worst)


static func _floor_game(tier: int, seed_: int, pause: float, slip: float) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_ + 1000
	var lava: RefCounted = Lava.new().setup(tier, false, seed_)
	var thinks := [0.4, 0.9]
	while lava.clock < 240.0:
		for who: int in range(2):
			thinks[who] -= TICK
			if thinks[who] <= 0.0 and lava.runners[who]["state"] == "stand":
				var way: Vector2i = lava.think(who)
				if who == 0 and rng.randf() < slip:
					way = Lava.WAYS.values()[rng.randi() % 4]
				var made: bool = way != Vector2i.ZERO and lava.hop(who, way)
				thinks[who] = (pause if who == 0 else float(Lava.PAUSE[tier])) * rng.randf_range(0.8, 1.2) if made else 0.12
		for event: Array in lava.advance(TICK):
			match event[0]:
				"land":
					for n: int in lava.shown():
						if lava.sugar[n] == Lava.number(lava.runners[event[1]]["cell"]):
							lava.claim(event[1], n, lava.clock)
				"fall": lava.drop(event[1])
				"lift": lava.lift(event[1], lava.haven(event[1]))
		if maxi(lava.score(0), lava.score(1)) >= Lava.NEED:
			break
	return [lava.clock, lava.score(0), lava.score(1), lava.runners[0]["falls"]]


static func _lavafloor(t: RefCounted) -> void:
	var one: RefCounted = Lava.new().setup(1, false, 77)
	var two: RefCounted = Lava.new().setup(1, false, 77)
	t.eq(one.sugar, two.sugar, "용암: 같은 씨앗이면 설탕 자리가 같다")
	var same := true
	var safe := true
	var waves := 0
	for _n: int in range(60 * 40):
		var told: Array = one.advance(TICK)
		same = same and told == two.advance(TICK) and one.sink == two.sink
		if ["wave"] in told:
			waves += 1
			for col: int in range(Lava.COLS):
				var steady := 0
				for row: int in range(Lava.ROWS):
					steady += int(one.is_steady(Lava.number(Vector2i(col, row))))
				safe = safe and steady == 2
	t.ok(same, "용암: 두 컴퓨터가 40초 동안 똑같이 셈한다")
	t.ok(waves >= 3 and safe, "용암: 물결마다(%d번) 줄마다 단단한 돌이 둘 남는다" % waves)
	one.claim(0, 0, 5.0)
	one.claim(1, 0, 4.9)
	t.ok(one.owner_of(0) == 1, "용암: 먼저 밟은 쪽이 설탕을 갖는다")
	t.ok(Lava.new().setup(0, true, 3).hold() > Lava.new().setup(0, false, 3).hold(), "용암: 느긋하게 하면 돌이 더 오래 버틴다")
	for tier: int in range(3):
		var wins := 0
		var ended := 0
		var longest := 0.0
		var falls := 0
		for game: int in range(24):
			var out := _floor_game(tier, game * 31 + tier, 0.45, 0.12)
			ended += int(maxi(out[1], out[2]) >= Lava.NEED)
			wins += int(out[1] >= Lava.NEED and out[1] >= out[2])
			longest = maxf(longest, out[0])
			falls += out[3]
		print("  용암 %d단계: 보통 솜씨 %d/24승, 가장 긴 판 %.0f초, 한 판에 빠진 횟수 %.1f" % [tier, wins, longest, falls / 24.0])
		t.ok(ended == 24 and longest < 150.0, "용암 %d단계: 언제나 끝이 난다" % tier)
		t.ok(wins >= 12, "용암 %d단계: 보통 솜씨면 반은 이긴다(%d/24)" % [tier, wins])


# ───────────────────────── 타이탄 ─────────────────────────

## 한 초에 beats 번 발을 구르고, 내려앉을 자리를 error 만큼 잘못 보는 선수의 한 번
static func _fly(run_: RefCounted, turn: int, beats: float, error: float) -> int:
	run_.ready(turn)
	var clock := 0.0
	var feet := 0
	for _n: int in range(60 * 60):
		clock += TICK
		if clock * beats >= feet + 1:
			feet += 1
			run_.step("left" if feet % 2 == 0 else "right")
		var flap: bool = run_.state == "air" and run_.landing() < run_.target + error
		for event: String in run_.advance(TICK, flap):
			if event == "short":
				return -9
			if event == "down":
				return run_.judge()
	return -99


## 웅덩이에서 언덕으로 올라가는 나루. 첫 걸음을 떼지 않고 기다려도, 세 번 다시 출발해도 몸이 보이고 발이 닿는다.
static func _pier(t: RefCounted) -> void:
	t.suite("moves — 타이탄 나루에서 달리기")
	const World := preload("res://scenes/surface/world_scene.gd")
	const Wing := preload("res://scenes/games/wingrun_game.gd")
	const PLACE := "sol.saturn.titan"
	for seed_: int in [14, 18, 360]:
		var trip: RefCounted = t.session(seed_, false)
		t.teleport(trip, PLACE)
		var land: Dictionary = trip.state()["colonies"][PLACE]
		var world := World.new()
		world.build(PLACE, {"catalog": trip.catalog, "ephemeris": trip.ephemeris, "jd": trip.current_jd()},
			{"seed": land["seed"], "version": land["generator_version"], "deposits": land["deposits"]})
		var game := Wing.new()
		var stage := Stage.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(stage)
		stage.world = world
		stage.hero = Stage.Figure.new().setup("haru", {"size": 3.5})
		stage.guest = Stage.Figure.new().setup("bean", {"size": 3.5})
		for part: Node in [stage.camera, stage.props, stage._lamp, stage.hero, stage.guest]:
			stage.add_child(part)
		game.stage = stage
		game.run = Run.new().setup(0, false)
		game._find_shore()
		game._build()
		var start := game._end - Run.PIER * Run.SHOW
		var air := INF
		var hidden := INF
		var rise := 0.0
		var gap := 0.0
		var before := game._deck(start)
		# 발밑에서 두 걸음 앞까지를 비롯해 나루 전체의 기울기와 폭을 잰다.
		for n: int in range(int(Run.PIER * Run.SHOW) + 1):
			var s := start + n
			var foot := game._deck(s)
			rise = maxf(rise, absf(foot - before))
			before = foot
			for side: float in [-5.2, -2.6, 0.0, 2.6, 5.2]:
				air = minf(air, foot - game._ground(s, side))
			game.run.s = (s - game._end) / Run.SHOW
			game._eye_s = s - game._end
			stage.hero.global_transform = Transform3D(game._frame(s).scaled(Vector3.ONE * 3.5), game._spot(s, 0.0, foot))
			game._aim(TICK)
			var mark := stage.hero.to_global(Vector3.UP * 0.9)
			for step: int in range(17):
				var ray := stage.camera.global_position.lerp(mark, step / 16.0)
				var flat := PlanetMap.from_sphere(ray.normalized())
				hidden = minf(hidden, ray.length() - PlanetMap.RADIUS - world.foot_at(flat.x, flat.y))
		var boards := 0
		for prop: Node3D in stage.props.get_children():
			if prop is MeshInstance3D and prop.mesh is BoxMesh and prop.mesh.size.x > 9.0:
				var along := start - 6.0 + 2.0 * boards
				gap = maxf(gap, absf(prop.to_global(Vector3.UP * 0.25).length() - PlanetMap.RADIUS - game._deck(along)))
				boards += 1
		t.ok(hidden > 0.0, "세계 %d에서 눈앞에 솟은 땅과의 여유 %.2f m" % [seed_, hidden])
		t.ok(air >= 0, "세계 %d에서 나루가 언덕 위로 %.2f m" % [seed_, air])
		t.ok(boards == 49 and gap < 0.05, "세계 %d에서 발과 널빤지 사이 %.2f m" % [seed_, gap])
		t.ok(rise < 0.30, "세계 %d에서 1 m 달릴 때 나루 높이 차이 %.2f m" % [seed_, rise])
		_escort(t, game, start, seed_)
		_lamps(t, game, seed_)
		stage.free()
		game.free()
		world.free()


## 첫 뗏목에 못 내리면 같은 거리에 다시 도전한다. 그때 날개콩이 호수에서 기다리다 순간이동하면 안 된다.
static func _escort(t: RefCounted, game: Control, start: float, seed_: int) -> void:
	var stage: Node3D = game.stage
	var friend: Node3D = stage.guest
	for index: int in range(4):
		var spectator := Node3D.new()
		stage.add_child(spectator)
		stage.crowd.append(spectator)
		game._seat(spectator, start + 22.0 + index * 15.0, 1.0 if index % 2 == 0 else -1.0)
	game.run.ready(0)
	friend.global_position = game._spot(game._end + game.run.target * Run.SHOW, 12.5, 4.5)
	game._next(1)
	var first := friend.global_position
	var runner: Vector3 = game._spot(start, 0.0, game._deck(start))
	t.ok(first.distance_to(runner) < 20.0, "세계 %d에서 다음 출발도 나란히 선다 %.1f m" % [seed_, first.distance_to(runner)])
	var closest := INF
	var farthest := 0.0
	var step := 0.0
	var before := first
	for tick: int in range(270):
		var s := start + tick * 0.35
		game.run.state = "run" if tick < 64 else "air"
		game.run.v = minf(Run.LIFT, tick * 0.10)
		game._follow(TICK, s, game._deck(s))
		var at := friend.global_position
		var main: Vector3 = game._spot(s, 0.0, game._deck(s))
		step = maxf(step, before.distance_to(at))
		farthest = maxf(farthest, main.distance_to(at))
		for spectator: Node3D in stage.crowd:
			if spectator.visible:
				var apart := at.normalized().angle_to(spectator.global_position.normalized()) * PlanetMap.RADIUS
				closest = minf(closest, apart)
		before = at
	t.ok(step < 1.5 and farthest < 22.0, "세계 %d에서 한 걸음 %.2f m, 가장 멀 때 %.2f m" % [seed_, step, farthest])
	t.ok(closest > 6.5, "세계 %d에서 날개콩과 구경꾼 사이 %.2f m" % [seed_, closest])


## 뗏목 표시는 멀리서만 필요하다. 가운데 깃발뿐 아니라 양옆 등까지 둥근 수면 아래로 내려가는지 본다.
static func _lamps(t: RefCounted, game: Control, seed_: int) -> void:
	game.run.ready(0)
	game._place_raft()
	var before := INF
	var level: float = PlanetMap.RADIUS + game.stage.world.level
	for gap: float in [28.0, 21.0, 17.0, 11.0, 7.0, Run.RAFT, 0.0, -2.0]:
		game.run.s = game.run.target - gap
		game._sink_mast()
		var top := -INF
		for part: MeshInstance3D in game._mast.get_children():
			var bounds := part.mesh.get_aabb()
			for corner: int in range(8):
				top = maxf(top, part.to_global(bounds.get_endpoint(corner)).length() - level)
		if gap > 22.0:
			t.ok(top >= 31.0, "세계 %d에서 멀리 있는 뗏목의 등이 보인다" % seed_)
		if gap <= 7.0:
			t.ok(top < 0.0, "세계 %d에서 %.1f m 남으면 등이 수면 아래에 있다(높이 %.2f m)" % [seed_, gap, top])
		t.ok(top <= before + 0.001, "뗏목에 가까워질수록 표시가 내려간다")
		before = top


static func _wingrun(t: RefCounted) -> void:
	var run_: RefCounted = Run.new().setup(0, false)
	t.ok(run_.step("left") and not run_.step("left") and run_.step("right"), "날아오르기: 같은 발을 거푸 내디디면 빨라지지 않는다")
	run_.ready(0)
	t.ok(_fly(run_, 0, 1.5, 0.0) == -9, "날아오르기: 천천히 걸으면 뜨지 못하고 나루 끝에 닿는다")
	t.eq([Run.stars([2, 2, 1]), Run.stars([2, 1, -1]), Run.stars([-1, -1, -1])], [3, 2, 1], "날아오르기: 별")
	var kept := [run_.s, run_.y, run_.v, run_.power]
	run_.landing()
	t.eq([run_.s, run_.y, run_.v, run_.power], kept, "날아오르기: 내려앉을 자리를 미리 보아도 나는 사람은 그대로다")
	t.eq([Run.reach_after([], 0), Run.reach_after([-1], 0), Run.reach_after([-1, -1], 0), Run.reach_after([1, -1], 0)], [0, 0, 0, 1], "날아오르기: 쉬운 단계에서는 못 닿으면 뗏목이 멀어지지 않는다")
	t.eq([Run.reach_after([-1], 1), Run.reach_after([-1, -1], 2)], [1, 2], "날아오르기: 어려운 단계에서는 차례마다 멀어진다")
	run_.ready(2, 0)
	t.eq([run_.turn, run_.target], [2, Run.TARGETS[0][0]], "날아오르기: 셋째 차례에도 첫 거리일 수 있다")
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	for tier: int in range(3):
		for easy: bool in [false, true]:
			var flyer: RefCounted = Run.new().setup(tier, easy)
			var marks: Array = []
			for turn: int in range(Run.TRIES):
				marks.append(_fly(flyer, turn, 5.0, 0.0))
			t.ok(marks.min() >= 1, "날아오르기 %d단계%s: 세 뗏목 모두 닿을 수 있다 %s" % [tier, " 느긋하게" if easy else "", marks])
		var three := 0
		var two := 0
		for _game: int in range(60):
			var flyer: RefCounted = Run.new().setup(tier, false)
			var marks: Array = []
			for turn: int in range(Run.TRIES):
				marks.append(_fly(flyer, turn, 4.0, rng.randfn(0.0, 2.6)))
			three += int(Run.stars(marks) == 3)
			two += int(Run.stars(marks) >= 2)
		print("  날아오르기 %d단계 보통 솜씨: 별 셋 %d/60, 둘 넘게 %d/60" % [tier, three, two])
		t.ok(two >= 36, "날아오르기 %d단계: 보통 솜씨면 대개 별 둘은 받는다(%d/60)" % [tier, two])


# ───────────────────────── 미란다 ─────────────────────────

## careless: 이 몫만큼의 시간 동안 딴 데를 본다
static func _drop(tier: int, seed_: int, plays: bool, careless: float, late: float) -> RefCounted:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_ + 50
	var fall: RefCounted = Fall.new().setup(tier, false, 0.0773, seed_)
	var way := Vector2.ZERO
	var hold := 0.0
	while not fall.landed:
		hold -= TICK
		if hold <= 0.0:
			hold = 0.22                       # 사람은 이만큼에 한 번 마음을 바꾼다
			way = Vector2.ZERO if not plays or rng.randf() < careless else fall.think()
		if plays and fall.ground_in() < Fall.BEST - late:
			fall.puff()
		fall.advance(TICK, way)
	return fall


static func _slowfall(t: RefCounted) -> void:
	var fall: RefCounted = Fall.new().setup(1, false, 0.0773, 4)
	t.ok(absf(fall.real_time() / 60.0 - 12.0) < 0.2, "느린 낙하: 진짜로는 %.1f분 걸린다" % (fall.real_time() / 60.0))
	t.ok(fall.puff() == -1, "느린 낙하: 바닥이 멀면 베개를 펼 수 없다")
	fall.t = Fall.GAME
	t.ok(absf(fall.speed() - 200.0) < 3.0 and is_zero_approx(fall.height()), "느린 낙하: 닿을 때 시속 %.0f km" % fall.speed())
	var a := _drop(1, 9, true, 0.1, 0.0)
	var b := _drop(1, 9, true, 0.1, 0.0)
	t.eq([a.got(), a.hits, a.at], [b.got(), b.hits, b.at], "느린 낙하: 같은 씨앗이면 같은 판이다")
	for tier: int in range(3):
		var idle := 0
		var got := [0, 0, 0, 0]
		for game: int in range(30):
			idle += int(_drop(tier, game * 7, false, 0.0, 0.0).stars() == 3)
			got[_drop(tier, game * 7, true, 0.25, 0.12).stars()] += 1
		print("  느린 낙하 %d단계 보통 솜씨: 별 하나 %d, 둘 %d, 셋 %d (30판)" % [tier, got[1], got[2], got[3]])
		t.ok(idle == 0, "느린 낙하 %d단계: 가만히 있으면 별 셋은 없다" % tier)
		t.ok(got[2] + got[3] >= 24, "느린 낙하 %d단계: 보통 솜씨면 대개 별 둘은 받는다" % tier)
		t.ok(got[3] >= 6, "느린 낙하 %d단계: 별 셋도 나온다(%d/30)" % [tier, got[3]])
