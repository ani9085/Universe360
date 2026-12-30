extends RefCounted
## 마당 놀이: 제기차기, 비석치기, 투호, 널뛰기, 그네뛰기의 셈과, 놀이 보따리에서 딴 별이 곳마다 어떻게 남는지.

const Yard := preload("res://src/content/yard.gd")
const Plays := preload("res://src/content/plays.gd")
const Games := preload("res://scenes/games/registry.gd")
const TuhoWay := preload("res://scenes/games/tuho_way.gd")
const TuhoGame := preload("res://scenes/games/tuho_game.gd")
const Clay := preload("res://scenes/common/clay.gd")
const Schema := preload("res://src/contracts/schema.gd")
const Icons := preload("res://src/ui/icons.gd")
const Wire := preload("res://src/link/wire.gd")

const MOON_G := 1.625
const MARS := "sol.mars"
const STEP := 1.0 / 60.0


static func run(t: RefCounted) -> void:
	_plays(t)
	_jegi(t)
	_bisa(t)
	_tuho(t)
	_ddakji(t)
	_neol(t)
	_geune(t)
	_bundle(t)
	_saved(t)


static func _plays(t: RefCounted) -> void:
	t.suite("yard — 놀이마다 어떤 놀이인지 알려 준다")
	for id: String in Games.GAMES:
		t.ok(Plays.has(id) and Plays.KINDS.has(Plays.ALL[id][0]) and str(Plays.ALL[id][1]).ends_with("요."), "%s 의 설명" % id)
	t.eq(Plays.ALL.keys().filter(func(id: String) -> bool: return not Games.GAMES.has(id) and not Games.TOGETHER.has(id)), [], "없는 놀이의 설명은 없다")
	for id: String in Yard.BUNDLE:
		t.ok(Games.has(id) and Plays.ALL[id][0] == "earth" and Icons.has_thing(id), "%s 는 보따리에 넣을 수 있는 지구의 놀이다" % id)
	t.ok(Yard.LIST.all(func(id: String) -> bool: return id in Yard.BUNDLE), "새로 만든 다섯은 모두 보따리에 있다")


## 사람처럼 때마다 off 초 어긋나게 제기를 찬다. 세 판에서 찬 수
static func _kick_all(tier: int, g: float, off: float) -> int:
	var game: RefCounted = Yard.Jegi.new().setup(tier, false, g)
	var sum := 0
	for round_: int in range(Yard.Jegi.ROUNDS):
		game.start(round_, false)
		game.toss()
		for _n: int in range(12000):
			var due: float = game.due_in()
			if due <= -off:
				var q: float = game.press(game.side)
				if q >= 0.0:
					game.kick(q, 0.0)
			if game.state in ["done", "down"] or game.step(STEP, true):
				break
		sum += game.count
	return sum


static func _jegi(t: RefCounted) -> void:
	t.suite("yard — 제기차기")
	for g: float in [Yard.EARTH, MOON_G, 0.27, 24.8]:
		for tier: int in range(3):
			t.ok(_kick_all(tier, g, 0.0) >= Yard.Jegi.goal(tier, false), "중력 %.2f 어려움 %d: 딱 맞게 차면 별 셋" % [g, tier])
	t.ok(_kick_all(0, Yard.EARTH, 0.6) < 6, "때를 한참 놓치면 이어지지 않는다")
	t.ok(Yard.Jegi.goal(0, true) <= Yard.Jegi.goal(0, false), "느긋하게 하면 목표가 높아지지 않는다")


static func _bisa(t: RefCounted) -> void:
	t.suite("yard — 비석치기")
	t.eq(Yard.Bisa.PARTS.size(), 6, "던지기부터 머리까지 여섯 단계")
	t.eq([Yard.Bisa.stars(6), Yard.Bisa.stars(5), Yard.Bisa.stars(3), Yard.Bisa.stars(1)], [3, 3, 2, 1], "쓰러뜨린 비석의 수로 별을 준다")
	for tier: int in range(3):
		for part: int in range(1, Yard.Bisa.PARTS.size()):
			var lazy: RefCounted = Yard.Bisa.new().setup(tier, false, Yard.EARTH)
			lazy.start(part, 0.12)
			var steady: RefCounted = Yard.Bisa.new().setup(tier, false, Yard.EARTH)
			steady.start(part, 0.12)
			var fell := false
			for _n: int in range(3000):
				if lazy.step(STEP, 0.0) == "fall":
					fell = true
					break
			var reached := false
			for _n: int in range(3000):
				var push := -signf(steady.lean) if absf(steady.lean) > 0.06 else 0.0
				var got: String = steady.step(STEP, push)
				if got == "fall":
					break
				if steady.let_go():
					reached = true
					break
			t.ok(reached, "어려움 %d 단계 %d: 바로 세우며 가면 비석까지 간다" % [tier, part])
			if part >= 3:
				t.ok(fell, "어려움 %d 단계 %d: 가만히 두면 떨어뜨린다" % [tier, part])
	for part: int in range(1, Yard.Bisa.PARTS.size()):
		t.ok(_slow_hand(part, 0) >= 36, "쉬움 단계 %d: 0.45초 늦게 누르는 사람도 열에 아홉은 간다" % part)
		t.ok(_slow_hand(part, 1) >= 24, "보통 단계 %d: 0.45초 늦게 누르는 사람도 반 넘게 간다" % part)


## 기운 것을 보고 0.45초 뒤에야 누르는 사람이 바람 속에서 마흔 번 가운데 몇 번 비석까지 가는가
static func _slow_hand(part: int, tier: int) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = 360 + part
	var got := 0
	for _round: int in range(40):
		var walk: RefCounted = Yard.Bisa.new().setup(tier, false, Yard.EARTH)
		walk.start(part, rng.randf_range(0.10, 0.2) * (-1.0 if rng.randf() < 0.5 else 1.0))
		var seen: Array[float] = []
		var push := 0.0
		var next := 0.8
		while true:
			next -= STEP
			if next <= 0.0:
				next = rng.randf_range(0.5, 1.1)
				walk.gust = rng.randf_range(-1.0, 1.0) * [0.5, 0.9, 1.3][tier]
			seen.append(walk.lean)
			var old: float = seen[maxi(seen.size() - 1 - int(0.45 / STEP), 0)]
			if absf(old) > 0.24:
				push = -signf(old)
			elif absf(old) < 0.10 or push * old > 0.0:
				push = 0.0
			if walk.step(STEP, push) != "":
				break
			if walk.let_go():
				got += 1
				break
	return got


class CardTable extends Node3D:
	const Figure := preload("res://scenes/characters/figure.gd")
	var hero := Figure.new().setup("haru")
	var guest := Figure.new().setup("bori")

	func _init() -> void:
		add_child(hero)
		add_child(guest)


static func _ddakji(t: RefCounted) -> void:
	t.suite("yard — 딱지를 겨냥하는 두 사람")
	const Game := preload("res://scenes/games/ddakji_game.gd")
	for mine: bool in [true, false]:
		var ready := Game._held_card(mine, 0.52)
		var height := 0.0
		for side: float in [-1.0, 1.0]:
			var rim := ready * Vector3(0, 0.1 * Game.SIZE, side * 0.78 * Game.SIZE)
			height = maxf(height, rim.y)
		t.ok(height < 3.75, "겨냥할 때 딱지 윗변이 눈에 닿지 않는다 %.2f m" % height)
		var root := Vector3(-7.4 if mine else 7.6, 0, -1.6)
		t.ok(Vector2(root.x, root.z).distance_to(Vector2(ready.origin.x, ready.origin.z)) > 3.6, "머리와 모서리가 겹치지 않는다")
		var goal := Game.SPOT + Vector3(0.9 if mine else -0.9, 0.25 * Game.SIZE, 1.7)
		var first := Game._smack(ready.origin, goal, 0.0, mine)
		var end := Game._smack(ready.origin, goal, 1.0, mine)
		t.ok(first.is_equal_approx(ready), "던진 순간 위로 건너뛰지 않는다")
		t.ok(end.origin.is_equal_approx(goal) and end.basis.y.is_equal_approx(Vector3.UP), "겨눈 곳에 평평하게 떨어진다")
	var game := Game.new()
	game.stage = CardTable.new()
	game.add_child(game.stage)
	game._ring = MeshInstance3D.new()
	game._mine = Node3D.new()
	game._theirs = Node3D.new()
	for item: Node3D in [game._ring, game._mine, game._theirs]:
		game.stage.add_child(item)
	game.duo = true
	for mine: bool in [false, true]:
		game._my_turn = mine
		game._center = 0.62
		for aim: float in [-3.0, -2.4, -2.39, 1.5, 1.49, 0.0]:
			game._aim = aim
			for easy: bool in [false, true]:
				game.easy = easy
				var band := (0.182 if easy else 0.13) if absf(aim) < 1.5 else (0.055 if absf(aim) < 2.4 else 0.0)
				t.ok(is_equal_approx(game._power_band(), band), "겨냥 %.2f에 맞는 힘 칸 %.3f" % [aim, band])
				for delta: float in [-0.20, -0.14, -0.07, 0.0, 0.07, 0.14, 0.20]:
					game._state = "power"
					game._power = game._center + delta
					game._halt()
					t.eq(game._flips, absf(delta) < band, "힘 칸과 실제 판정이 같다")
					if not game._flips:
						var next := "가운데를 겨눠요!" if band == 0.0 else ("조금 더 세게 쳐요!" if delta < 0.0 else "조금 살살 쳐요!")
						t.eq(game._miss_tip(), next, "두 번 누른 뒤 다음 차례에 바꿀 것")
		game.here[game._thrower()] = false
		t.eq(game._miss_tip(), "휴, 버텼다!", "건너편의 힘은 이쪽에서 짐작하지 않는다")
		game.here[game._thrower()] = true
		game._aim = 2.1
		game._power = 0.8
		game._start_turn()
		t.eq([game._aim, game._power], [0.0, 0.0], "첫 화면에서 바로 눌러도 앞사람의 힘과 겨냥이 남지 않는다")
		t.ok(not game.seat_figure(game._thrower()).arm_pose.is_empty() and game.seat_figure(1 - game._thrower()).arm_pose.is_empty(), "던질 사람이 딱지를 쥔다")
		game._throw(0.1, true, 0.95)
		var top: Node3D = game._mine if mine else game._theirs
		var below: Node3D = game._theirs if mine else game._mine
		t.ok(game._to.y - below.position.y >= Game.SIZE * 0.135, "내려친 두 딱지가 서로 파고들지 않는다")
		top.transform = Game._smack(game._from, game._to, 1.0, mine)
		game._state = "hop"
		var duration := 2.0 * sqrt(2.0 * 0.95 / 0.62)
		var low := INF
		var spread := INF
		for tick: int in range(99):
			game.play(duration / 100.0)
			for sign_: float in [-1.0, 1.0]:
				for face: float in [-1.0, 1.0]:
					var rim := below.transform * (Vector3(0, face * 0.08, sign_ * 0.78) * Game.SIZE)
					low = minf(low, rim.y)
			if game._clock > 0.24:
				var top_reach := (absf(top.basis.x.z) + absf(top.basis.z.z)) * Game.SIZE * 0.78
				spread = minf(spread, top.position.z - top_reach - (below.position.z + Game.SIZE * 0.78))
		t.ok(low >= 0.0, "뒤집힌 딱지의 모서리가 땅에 묻히지 않는다 %.2f m" % low)
		t.ok(spread > 0.0 and below.basis.y.y < -0.99, "떨어진 뒤 두 장이 비켜나서 별이 보인다 %.2f m" % spread)
	game.free()


static func _tuho(t: RefCounted) -> void:
	t.suite("yard — 투호")
	var line := Vector2(TuhoGame.HAND_X - 1.3, TuhoGame.LANE)
	var gap := line.distance_to(TuhoGame.BENCH)
	for coming: bool in [false, true]:
		t.ok(TuhoGame._spot(0.0, coming).is_equal_approx(line), "던지는 자리는 그대로다")
		t.ok(TuhoGame._spot(1.0, coming).is_equal_approx(TuhoGame.BENCH), "기다리는 자리도 그대로다")
	var least := INF
	for tick: int in range(101):
		var at := tick / 100.0
		var leaving := TuhoGame._spot(at, false)
		var arriving := TuhoGame._spot(1.0 - at, true)
		least = minf(least, leaving.distance_to(arriving))
	t.ok(least >= gap - 0.01, "차례를 바꾸는 동안에도 떨어져 있다. 가장 가까운 때 %.2f m" % least)
	t.ok(TuhoGame._spot(0.5, false).y < TuhoGame._spot(0.5, true).y, "던지고 물러나는 쪽이 뒤로 비킨다")
	const Figure := preload("res://scenes/characters/figure.gd")
	for id: String in ["kkomul", "haru", "nabi", "bori", "dalgrak"]:
		var hero: Node3D = Figure.new().setup(id, {"size": 3.5, "seed": 0.3})
		(Engine.get_main_loop() as SceneTree).root.add_child(hero)
		hero.gravity_scale = MOON_G / Yard.EARTH
		TuhoGame._celebrate(hero, true)
		for frame: int in range(61):
			hero._process(1.0 / 60.0)
		var hand := hero.to_local(hero.hand_point())
		t.ok(hand.x > 0.37, "%s · 달에서 맞힌 직후 다음 화살을 쥘 때 손을 뺨 바깥에 둔다 %s" % [id, hand])
		hero.free()
	var grip := Vector3(-7.15, 3.6, 4.5)
	var origin := Vector3(TuhoGame.HAND_X, Yard.Tuho.HAND * TuhoWay.SHOW, TuhoGame.LANE)
	t.ok((origin + TuhoGame._from_hand(grip, 0.0)).is_equal_approx(grip), "집배원의 손에서 떠난다")
	t.ok(is_equal_approx(TuhoGame._from_hand(grip, 0.21).z, grip.z - origin.z), "뺨을 지날 때까지 손에서 놓은 깊이를 지킨다")
	for ratio: float in [0.4, 0.6, 1.0, 1.4]:
		t.ok(TuhoGame._from_hand(grip, ratio).is_zero_approx(), "촉과 항아리를 재는 길은 그대로다")
	for g: float in [Yard.EARTH, MOON_G, 3.71, 0.27, 24.8]:
		for spot: float in Yard.Tuho.SPOTS + Yard.Tuho.DUO_SPOTS:
			var power: float = Yard.Tuho.power_for(spot, g)
			t.ok(power > 0.05 and power < 0.98, "중력 %.2f 에서 %.1f m 항아리에 닿는 힘이 있다 (%.2f)" % [g, spot, power])
			t.ok(absf(Yard.Tuho.reach(Yard.Tuho.speed_of(power, g), g) - spot) < 0.01, "그 힘으로 던지면 그 거리에 떨어진다")
	t.eq(Yard.Tuho.judge(0.0, 0, false)["points"], 1, "한가운데는 입으로 쏙, 1점")
	t.eq(Yard.Tuho.judge(1.2, 0, false)["points"], 0, "멀리 빗나가면 0점")
	var ear := false
	for step: int in range(-60, 61):
		ear = ear or Yard.Tuho.judge(step * 0.01, 0, false)["points"] == 2
	t.ok(ear, "귀에 걸리는 자리가 있다(2점)")
	_tuho_way(t)


## 진짜 항아리 모형에 대고, 화살이 날아가 멈출 때까지 한 번도 벽을 뚫지 않는지 잰다.
static func _tuho_way(t: RefCounted) -> void:
	var jar: TriangleMesh = (Clay.bundle("tuho")["parts"]["jar"] as Mesh).generate_triangle_mesh()
	var worst := {"입": 0, "귀": 0, "못 미침": 0, "넘어감": 0}
	var jump := 0.0
	var seen := {"입": 0, "귀": 0, "못 미침": 0, "넘어감": 0}
	var where := ""
	for g: float in [Yard.EARTH, MOON_G, 24.8]:
		for far: float in [1.8, 2.4, 3.1]:
			for step: int in range(-30, 41):
				var speed: float = Yard.Tuho.speed_for(far + step * 0.02, g)
				var verdict: Dictionary = Yard.Tuho.judge(Yard.Tuho.reach(speed, g) - far, 0, true)
				var kind := "입" if verdict["points"] == 1 else ("귀" if verdict["points"] == 2 else ("못 미침" if step < 0 else "넘어감"))
				var pace: float = Yard.pace(Yard.Tuho.flight(speed, g), 0.75, 1.9)
				var way: RefCounted = TuhoWay.new().setup(far, speed, g, verdict, absi(step) % 10, 1.9, pace)
				seen[kind] += 1
				var before: Transform3D = way.fly(0.0)
				var spent := 0.0
				var landed := -1.0
				while landed < way.rest_time:
					spent += STEP
					var at: Transform3D
					if spent * pace < way.touch:
						at = way.fly(spent * pace)
					else:
						landed = spent - way.touch / pace
						at = way.after(landed)
					var through := false
					for around: int in range(4):          # 살 두께만큼 둘레 네 줄로 잰다
						var off := Vector3(0, cos(around * TAU / 4.0), sin(around * TAU / 4.0)) * 0.04
						through = through or not jar.intersect_segment(at * (Vector3(-1.0, 0, 0) + off) / 2.45, at * (Vector3(1.30, 0, 0) + off) / 2.45).is_empty()
					if through:
						worst[kind] += 1
						where = "%s 중력 %.2f 거리 %.1f 벗어남 %.2f 닿고 %.2f초" % [kind, g, far, step * 0.02, landed]
					jump = maxf(jump, at.basis.x.angle_to(before.basis.x))
					before = at
	for kind: String in worst:
		t.ok(seen[kind] > 5 and worst[kind] == 0, "%s: 화살이 항아리 벽을 뚫지 않는다 (%d번 던져 %d장면, %s)" % [kind, seen[kind], worst[kind], where])
	t.ok(jump < 0.45, "한 장면 사이에 화살이 휙 돌지 않는다 (가장 크게 %.2f)" % jump)


## 둘 다 맞음새 q 로 끝까지 뛴다. [가장 높이, 구른 수]
static func _hop_all(g: float, q: float) -> Array:
	var see: RefCounted = Yard.Neol.new().setup(0, false, g)
	see.who = 1
	see.power = Yard.Neol.START
	see.left = 0.0
	see.state = "air"
	var top := 0.0
	for _n: int in range(20000):
		if see.saved < 0.0 and see.due_in() < 0.05:
			see.take(q)
		if see.step(STEP) == "land" and see.over():
			break
		top = maxf(top, see.high())
	return [top, see.turns]


static func _neol(t: RefCounted) -> void:
	t.suite("yard — 널뛰기")
	for g: float in [Yard.EARTH, MOON_G, 0.27, 24.8]:
		var good: Array = _hop_all(g, 1.0)
		var poor: Array = _hop_all(g, 0.1)
		t.eq(good[1], Yard.Neol.HOPS * 2, "중력 %.2f: 아홉 번씩 구르고 끝난다" % g)
		t.ok(good[0] >= Yard.Neol.high_of(Yard.Neol.mark(2, 0, false), g), "중력 %.2f: 서로 딱 맞추면 맨 위 방울까지 오른다" % g)
		t.ok(poor[0] < good[0], "중력 %.2f: 엇갈리면 낮게 뜬다" % g)
	t.ok(absf(Yard.Neol.high_of(1.0, MOON_G) - Yard.EARTH / MOON_G) < 0.001, "달에서는 같은 힘으로 여섯 배 높이 오른다")
	t.ok(Yard.Neol.high_of(1.0, 0.27) <= Yard.Neol.MOST_TIMES + 0.001, "아주 약한 별에서도 끝없이 오르지는 않는다")


static func _swing_all(tier: int, g: float, off: float) -> int:
	var ride: RefCounted = Yard.Geune.new().setup(tier, false, g)
	var rung := 0
	for _n: int in range(20000):
		var due: float = ride.due_in()
		if ride.held < 0.0 and ride.pumped != ride.swings and due > 0.3 and due < 0.75:
			ride.crouch()
		elif ride.held >= 0.0 and due <= -off:
			ride.stand()
		ride.step(STEP)
		while rung < 3 and ride.angle() >= Yard.Geune.mark(rung, tier, false) - 0.01:
			rung += 1
		if ride.swings >= Yard.Geune.SWINGS:
			break
	return rung


static func _geune(t: RefCounted) -> void:
	t.suite("yard — 그네뛰기")
	t.ok(absf(Yard.Geune.period_of(Yard.EARTH) - TAU * sqrt(Yard.Geune.ROPE / Yard.EARTH)) < 0.001, "한 번 갔다 오는 시간은 줄의 길이와 중력으로 정해진다")
	t.ok(absf(Yard.Geune.period_of(MOON_G) / Yard.Geune.period_of(Yard.EARTH) - sqrt(Yard.EARTH / MOON_G)) < 0.001, "달에서는 두 배 반쯤 느리게 흔들린다")
	for tier: int in range(3):
		t.eq(_swing_all(tier, Yard.EARTH, 0.0), 3, "어려움 %d: 맨 아래에서 일어서면 방울 셋" % tier)
	t.eq(_swing_all(0, MOON_G, 0.0), 3, "달에서도 방울 셋")
	var still: RefCounted = Yard.Geune.new().setup(0, false, Yard.EARTH)
	for _n: int in range(1200):
		still.step(STEP)
	t.ok(still.wide < Yard.Geune.mark(0, 0, false), "구르지 않으면 높아지지 않는다")


static func _bundle(t: RefCounted) -> void:
	t.suite("yard — 놀이 보따리에서 딴 별")
	var game: RefCounted = t.session()
	t.teleport(game, MARS)
	var before: int = Schema.bond_of(game.state(), MARS)["points"]
	t.eq(game.bond.yard_tier(game.state(), MARS, "jegi"), 0, "처음에는 쉽다")
	t.code(game.dispatch({"type": "YARD", "place_id": MARS, "game": "jegi", "stars": 2}), "OK", "별 둘")
	t.eq(int(Schema.bond_of(game.state(), MARS)["points"]) - before, 2 * game.balance.bond_points("yard_star"), "새로 딴 별만큼 친해진다")
	t.eq(game.bond.yard_stars(game.state(), MARS, "jegi"), 2, "이곳의 별로 남는다")
	var points: int = Schema.bond_of(game.state(), MARS)["points"]
	t.code(game.dispatch({"type": "YARD", "place_id": MARS, "game": "jegi", "stars": 1}), "OK", "덜 딴 판")
	t.eq([Schema.bond_of(game.state(), MARS)["points"], game.bond.yard_stars(game.state(), MARS, "jegi")], [points, 2], "이미 딴 별로는 더 받지 않고, 줄지도 않는다")
	t.code(game.dispatch({"type": "YARD", "place_id": MARS, "game": "jegi", "stars": 3}), "OK", "별 셋")
	t.eq(int(Schema.bond_of(game.state(), MARS)["points"]) - points, game.balance.bond_points("yard_star"), "마지막 별 하나만큼 더")
	t.eq(game.bond.yard_stars(game.state(), "sol.jupiter.io", "jegi"), 0, "다른 곳의 별은 따로다")
	t.eq([game.bond.yard_tier(game.state(), MARS, "jegi"), game.bond.yard_tier(game.state(), "sol.jupiter.io", "jegi")], [0, 1], "별 셋을 딴 곳이 생기면 다음 곳에서 조금 어려워진다")
	t.eq(game.bond.game_wait(game.state(), MARS), 0, "이웃을 쉬게 하지 않는다")
	for wrong: Array in [["rps", 3], ["jegi", 4], ["jegi", -1], ["jegi", "3"], [7, 1], ["", 1]]:
		t.code(game.dispatch({"type": "YARD", "place_id": MARS, "game": wrong[0], "stars": wrong[1]}), "INVALID_TARGET", "틀린 결과 %s 는 받지 않는다" % str(wrong))
	t.ok(not game.dispatch({"type": "YARD", "place_id": "sol.jupiter.io", "game": "jegi", "stars": 3})["ok"], "가 있지 않은 곳에서는 할 수 없다")
	t.ok("YARD" in Wire.GUEST_COMMANDS and "YARD" in Schema.SURFACE_BOND_COMMANDS, "함께 여행하는 친구도 할 수 있다")


static func _saved(t: RefCounted) -> void:
	t.suite("yard — 저장")
	var game: RefCounted = t.session()
	t.teleport(game, MARS)
	game.dispatch({"type": "YARD", "place_id": MARS, "game": "neol", "stars": 3})
	var state: Dictionary = game.state().duplicate(true)
	t.eq(Schema.validate_state(state), "", "올바른 상태")
	state["bonds"][MARS].erase("yard")
	t.ok(not Schema.validate_state(state).is_empty(), "놀이 보따리 기록이 없으면 옛 저장이다")
	t.eq(Schema.validate_state(Schema.normalize(state)), "", "옛 저장은 빈 기록을 채워 이어 한다")
	for wrong: Variant in [[], {"neol": 0}, {"neol": 4}, {"neol": "3"}, {3: 1}, null]:
		state["bonds"][MARS]["yard"] = wrong
		t.ok(not Schema.validate_state(state).is_empty(), "틀린 기록 %s 은 걸러진다" % str(wrong))
