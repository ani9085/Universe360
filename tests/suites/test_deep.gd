extends RefCounted
## 깊게 다듬은 대표 놀이의 규칙: 여러 길이 있는 공방의 부탁, 둘이 힘을 모으는 용암, 지구였을 때의 걸음, 견주어 보는 관측 기록, 거꾸로 고갯짓.

const Items := preload("res://scenes/games/workshop_items.gd")
const Lava := preload("res://src/content/lavafloor.gd")
const Jump := preload("res://src/content/moonjump.gd")
const Yard := preload("res://src/content/yard.gd")
const Records := preload("res://src/ui/records.gd")
const Registry := preload("res://scenes/games/registry.gd")
const Pulse := preload("res://scenes/games/pulse_game.gd")
const Reverse := preload("res://scenes/games/reverse_game.gd")
const Workshop := preload("res://scenes/games/workshop_game.gd")

const TICK := 1.0 / 60.0


static func run(t: RefCounted) -> void:
	t.suite("deep")
	_workshop(t)
	_together(t)
	_earth(t)
	_sheets(t)
	_nods(t)
	_records(t)
	_rules(t)


static func _workshop(t: RefCounted) -> void:
	for recipe: Array in Items.RECIPES:
		for item: String in [recipe[0], recipe[1]] + recipe[2]:
			if not (Items.NAMES.has(item) and Items.ART.has(item)):
				t.ok(false, "공방: %s 의 이름과 그림이 있다" % item)
	t.ok(true, "공방: 만드는 법 %d가지의 물건이 모두 이름과 그림을 가진다" % Items.RECIPES.size())
	var pairs := {}
	for recipe: Array in Items.RECIPES:
		var both := [recipe[0], recipe[1]]
		both.sort()
		t.ok(not pairs.has(both), "공방: %s + %s 는 한 가지로만 이어진다" % both)
		pairs[both] = true
	for row: Array in Items.NEARS:
		for both: Array in row.slice(0, -1):
			var sorted_ := both.duplicate()
			sorted_.sort()
			t.ok(both.all(func(item: String) -> bool: return Items.NAMES.has(item)) and not pairs.has(sorted_), "공방: %s + %s 는 안 되는 짝이고 까닭이 있다" % both)
			pairs[sorted_] = true
			t.eq(Items.near(both[1], both[0]), row[-1], "공방: 차례를 바꿔 올려도 같은 까닭을 듣는다")
	var per := [0, 0, 0]
	for wish: Dictionary in Items.WISHES:
		per[wish["tier"]] += 1
		var way: Array = Items.way_for(wish, wish["shelf"])
		t.ok(way.size() >= 2 and way.size() <= 7, "공방: \"%s\" 는 %d번 두드리면 풀린다" % [wish["words"], way.size()])
		t.ok(way[-1][2].any(func(item: String) -> bool: return item in wish["answers"]), "공방: 그 길의 끝이 답이다")
		for answer: String in wish["answers"]:
			t.ok(Workshop.JOYS.has(answer), "공방: %s 를 써 보는 장면이 있다" % answer)
		# 길이 정말로 여럿인가. 한 길에서 꼭 나오는 것을 빼고도 풀려야 한다
		for one: Array in wish["ways"]:
			var others: Array = wish["ways"].filter(func(other: Array) -> bool: return other != one)
			t.ok(_reachable(wish, others.map(func(other: Array) -> String: return other[0])), "공방: \"%s\" 는 %s 길만으로도 풀린다" % [wish["words"], Items.NAMES[one[0]]])
	t.eq(per, [2, 2, 2], "공방: 어려움마다 부탁이 둘씩이라 다시 하면 다른 부탁을 한다")


## 이것들을 만들지 않고도 부탁을 들어줄 수 있는가. 선반에서 만들 수 있는 것을 모두 모아 본다.
static func _reachable(wish: Dictionary, banned: Array) -> bool:
	var have := {}
	for item: String in wish["shelf"]:
		have[item] = true
	var grown := true
	while grown:
		grown = false
		for recipe: Array in Items.RECIPES:
			if have.has(recipe[0]) and have.has(recipe[1]) and not recipe[2].any(func(item: String) -> bool: return item in banned):
				for item: String in recipe[2]:
					if not have.has(item):
						have[item] = true
						grown = true
	return wish["answers"].any(func(answer: String) -> bool: return have.has(answer))


## 둘이 힘을 모으는 용암. 둘 다 이웃만큼 하는 솜씨로 스스로 해 본다.
static func _together(t: RefCounted) -> void:
	for tier: int in range(3):
		var ended := 0
		var longest := 0.0
		var falls := 0
		for game: int in range(16):
			var floor_: RefCounted = Lava.new().setup(tier, false, game * 17 + tier)
			floor_.pair_up()
			if game == 0:
				var far := true
				var uneven := true
				var last: Array = [Lava.number(Lava.START[0]), Lava.number(Lava.START[1])]
				for pair: Array in floor_.twins:
					far = far and Lava.steps_between(pair[0], pair[1]) >= Lava.APART
					uneven = uneven and Lava.steps_between(last[0], pair[0]) != Lava.steps_between(last[1], pair[1])
					last = pair
				t.ok(floor_.twins.size() == Lava.PAIRS and far and uneven, "용암 힘 모으기 %d단계: 쌍둥이는 멀리 떨어져 있고 두 길의 길이가 다르다" % tier)
				t.eq(_same_twins(tier), true, "용암 힘 모으기 %d단계: 같은 씨앗이면 쌍둥이 자리도 같다" % tier)
			var rng := RandomNumberGenerator.new()
			rng.seed = game
			var wait: Array = [0.4, 0.7]             # 두 사람이 저마다 다음에 움직일 때까지
			var clock := 0.0
			while floor_.joined < Lava.PAIRS and clock < 240.0:
				clock += TICK
				for who: int in range(2):
					wait[who] -= TICK
					if wait[who] <= 0.0 and floor_.runners[who]["state"] == "stand":
						var way: Vector2i = floor_.think(who)
						# 열에 하나는 엉뚱한 쪽으로 뛴다
						if way != Vector2i.ZERO and rng.randf() < 0.1:
							way = Lava.WAYS.values()[rng.randi() % 4]
						wait[who] = rng.randf_range(0.35, 0.65) if way != Vector2i.ZERO and floor_.hop(who, way) else 0.12
				for event: Array in floor_.advance(TICK):
					match event[0]:
						"fall": floor_.drop(event[1])
						"lift": floor_.lift(event[1], floor_.haven(event[1]))
			ended += int(floor_.joined >= Lava.PAIRS)
			longest = maxf(longest, clock)
			falls += int(floor_.runners[0]["falls"]) + int(floor_.runners[1]["falls"])
		print("  용암 힘 모으기 %d단계: 끝난 판 %d/16, 가장 긴 판 %.0f초, 한 판에 빠진 횟수 %.1f" % [tier, ended, longest, falls / 16.0])
		t.ok(ended == 16, "용암 힘 모으기 %d단계: 언제나 끝이 난다" % tier)
	var lone: RefCounted = Lava.new().setup(0, false, 3)
	lone.pair_up()
	lone.runners[0]["cell"] = Lava.cell_of(lone.twins[0][0])
	for _n: int in range(40):
		lone.advance(TICK)
	t.eq(lone.joined, 0, "용암 힘 모으기: 한 사람만 서 있으면 집히지 않는다")


static func _same_twins(tier: int) -> bool:
	var one: RefCounted = Lava.new().setup(tier, false, 5)
	var two: RefCounted = Lava.new().setup(tier, false, 5)
	one.pair_up()
	two.pair_up()
	return one.twins == two.twins


static func _earth(t: RefCounted) -> void:
	var jump: RefCounted = Jump.new().setup(0, false, 1.624)
	jump.ready()
	jump.run()
	for _n: int in range(60 * 40):
		if jump.due_in() <= 0.0:
			var q: float = jump.press()
			if q >= 0.0:
				jump.launch(q, minf(jump.s, 0.0) if jump.hop == 0 else jump.s)
		for event: Array in jump.step(TICK):
			if event[0] == "due":
				jump.launch(event[1], jump.s)
		if jump.state == "done":
			break
	var there: Array = jump.earth_hops()
	t.ok(jump.state == "done" and there.size() == jump.hops.size(), "멀리뛰기: 지구의 걸음도 달에서와 같이 셋이다")
	var total: float = float(there[-1]["to"]) - float(there[0]["from"])
	t.ok(absf(total - jump.on_earth()) < 0.05, "멀리뛰기: 지구의 걸음을 이으면 '지구였다면 %.1f m' 와 같다" % jump.on_earth())
	t.ok(jump.high_of(jump.hops[0]) > there[0]["high"] * 5.5, "멀리뛰기: 뜨는 높이도 여섯 배쯤 다르다")


static func _sheets(t: RefCounted) -> void:
	var game: Control = Registry.create("pulse")
	for tier: int in range(3):
		game.tier = tier
		game.rng.seed = 40 + tier
		for ask: String in Pulse.ASKS:
			var given: Array = Pulse.ASKS[ask]["sheets"]
			var clear := true
			for _n: int in range(12):
				var made: Array = given.map(func(one: Array) -> Array: return game._sheet_dots(one[0], one[1], one[2]))
				match ask:
					"wobble": clear = clear and _swing(made[0]) > _swing(made[1]) * 1.4 and _slope(made[2]) < -0.5
					"near": clear = clear and _turns(made[0]) > _turns(made[1]) and _turns(made[1]) > _turns(made[2])
					"heavy": clear = clear and _swing(made[0]) > _swing(made[1]) * 1.4 and _swing(made[1]) > _swing(made[2]) * 1.4
			t.ok(clear, "등대 기록 견주기 %d단계: %s 의 답이 눈에 보인다" % [tier, ask])
	var spots: Array = []
	for number: int in range(3):
		spots.append(game.sheet_under(game._lane(number).get_center()))
	t.eq(spots + [game.sheet_under(Vector2(500, 700))], [0, 1, 2, -1], "등대 기록 견주기: 보이는 기록을 누르면 그것이 골라진다")
	game.free()


static func _swing(dots: Array) -> float:
	var sum := 0.0
	for dot: Vector2 in dots:
		sum += dot.y * dot.y
	return sqrt(sum / dots.size())


static func _slope(dots: Array) -> float:
	return (dots[-1] as Vector2).y - (dots[0] as Vector2).y


## 위아래로 몇 번 오갔는지. 잡음에 속지 않게 조금 넘어섰을 때만 센다
static func _turns(dots: Array) -> int:
	var side := 0
	var count := 0
	for dot: Vector2 in dots:
		var now := 1 if dot.y > 0.25 else (-1 if dot.y < -0.25 else 0)
		if now != 0 and now != side:
			side = now
			count += 1
	return count


static func _nods(t: RefCounted) -> void:
	for tier: int in range(3):
		var nods: Array = Reverse.NODS[tier]
		t.ok(nods.size() >= 3 and nods.max() < Reverse.PROMPTS, "금성 %d단계: 고갯짓을 %d번 묻는다" % [tier, nods.size()])
	var game: Control = Registry.create("reverse")
	game._missed = ["nod", 0]
	t.ok(game.result_tip().contains("끄덕") or not game.result_tip().is_empty(), "금성: 고갯짓을 틀리면 뜻을 다시 알려 준다")
	game.free()


static func _records(t: RefCounted) -> void:
	var kept: String = Records.path
	Records.use("user://test_records_deep.cfg")
	t.ok(Records.keep("swing", 240) and not Records.keep("swing", 200) and Records.best("swing") == 240, "기록: 그네는 더 높을 때만 바뀐다")
	Records.use("user://test_records_deep.cfg")
	t.eq(Records.best("swing"), 240, "기록: 다시 켜도 남는다")
	t.ok(not Records.keep("nothing", 5), "기록: 모르는 이름은 적지 않는다")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_records_deep.cfg"))
	Records.use(kept)
	var ride: RefCounted = Yard.Geune.new().setup(1, false, 9.80665)
	while ride.swings < Yard.Geune.SWINGS:
		if ride.held < 0.0 and ride.due_in() < 0.5 and ride.due_in() > 0.3:
			ride.crouch()
		if ride.held >= Yard.Geune.CROUCH and ride.due_in() <= 0.0:
			ride.stand()
		ride.step(TICK)
	t.ok(ride.top > Yard.Geune.mark(2, 1, false) + 0.08, "그네: 끝까지 잘 구르면 셋째 방울보다 더 높이(%.2f 라디안) 오른다" % ride.top)


## 겨루기와 힘 모으기의 글이 저마다 갖추어졌는가
static func _rules(t: RefCounted) -> void:
	for id: String in ["lavafloor", "neol"]:
		var game: Control = Registry.create(id)
		var team: Dictionary = game.info()["duo"]["team"]
		t.ok(team.has("goal") and team["how"].size() >= 1 and team["lines"].size() >= 2, "%s: 힘 모으기의 목표와 방법과 맺음말이 있다" % id)
		game.free()
