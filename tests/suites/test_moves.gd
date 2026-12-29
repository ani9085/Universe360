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
	_lane(t)
	_lavafloor(t)
	_wingrun(t)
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
