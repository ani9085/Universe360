extends RefCounted
## 행성 깃발 대결: 갈 곳 뽑기, 점수와 깃발, 비겼을 때, 누가 떠났을 때, 새 여행으로 내려앉기.

const Duel := preload("res://src/content/duel.gd")
const Schema := preload("res://src/contracts/schema.gd")
const Wire := preload("res://src/link/wire.gd")


static func run(t: RefCounted) -> void:
	t.suite("duel")
	_routes(t)
	_flags(t)
	_leaving(t)
	_landing(t)


static func _routes(t: RefCounted) -> void:
	var game: RefCounted = t.session(11)
	for count: int in [1, 3, 5]:
		for seed: int in range(12):
			var one: Array = Duel.route(game, count, seed)
			t.ok(one.size() == count and one == Duel.route(game, count, seed), "씨앗 %d로 %d곳을 늘 똑같이 뽑는다" % [seed, count])
			var far: Array = one.map(func(id: String) -> float: return Duel.far(game, id))
			var sorted := far.duplicate()
			sorted.sort()
			t.ok(far == sorted and far.min() > 0.0, "가까운 곳부터 간다: %s" % [one])
			t.ok(one.all(func(id: String) -> bool: return id not in Duel.STAY_HOME and game.worlds.neighbours(id).size() >= Duel.FEW), "이웃이 넉넉한 곳만 간다")
	var seen := {}
	for seed: int in range(200):
		for id: String in Duel.route(game, 3, seed):
			seen[id] = true
	t.ok(seen.size() >= 20, "여러 번 하면 거의 모든 행성에 간다(%d곳)" % seen.size())


static func _flags(t: RefCounted) -> void:
	var one: RefCounted = Duel.new().setup([0, 1, 2], ["sol.mars", "vega.isle"])
	t.eq(one.best(), [], "아무도 점수가 없으면 깃발도 없다")
	one.tell(1, 30)
	one.tell(0, 24)
	t.eq(one.first_home(), -1, "목표에 닿기 전에는 끝나지 않는다")
	t.eq(one.best(), [1], "시간이 다 되면 더 친해진 쪽")
	one.tell(0, 30)
	t.eq(one.best(), [0, 1], "똑같으면 함께 꽂는다")
	one.tell(0, 12)
	t.eq(one.points[0], 30, "늦게 온 옛 소식으로 점수가 줄지 않는다")
	one.tell(2, 63)
	t.eq(one.first_home(), 2, "먼저 닿은 쪽이 있다")
	one.plant([2])
	one.go_on()
	t.eq([one.place(), one.points[2], one.over()], ["vega.isle", 0, false], "다음 행성에서는 0점부터")
	one.tell(9, 99)
	t.ok(not one.points.has(9), "모르는 자리의 점수는 듣지 않는다")
	# 번갈아 할 때: 둘 다 목표를 채우면 빠른 쪽
	one.spent = {0: 81.2, 1: 74.9, 2: 150.0}
	one.tell(0, 70)
	one.tell(1, 61)
	t.eq(one.best(), [1], "둘 다 닿았으면 더 빨리 닿은 쪽")
	one.plant([1])
	one.go_on()
	t.ok(one.over() and one.winners() == [1, 2], "깃발 수가 같으면 나란히 이긴다")


static func _leaving(t: RefCounted) -> void:
	var one: RefCounted = Duel.new().setup([0, 1, 3], ["sol.mars"])
	one.tell(3, 40)
	one.drop(3)
	t.eq([one.seats, one.best()], [[0, 1], []], "떠난 사람은 셈에서 빠진다")


static func _landing(t: RefCounted) -> void:
	var a: RefCounted = t.session(1)
	var b: RefCounted = t.session(2)
	for id: String in Duel.route(a, 25, 5):
		Duel.land(a, id, 404)
		Duel.land(b, id, 404)
		t.eq([a.state()["ship"]["mode"], a.state()["ship"]["body_id"]], [Schema.SURFACE, id], "%s에 내린다" % id)
		t.eq(Wire.digest(a.state()), Wire.digest(b.state()), "%s: 두 컴퓨터가 똑같이 시작한다" % id)
		t.eq(Schema.bond_of(a.state(), id)["points"], 0, "0점부터")
	# 60점은 이웃 인사(30)만으로는 모자라고, 놀이나 숨은 물건까지 하면 닿는다
	var place := "sol.mars"
	Duel.land(a, place, 7)
	for index: int in range(5):
		a.dispatch({"type": "GREET", "place_id": place, "neighbour_id": index})
	t.eq(Schema.bond_of(a.state(), place)["points"], 30, "다섯 이웃에게 인사하면 30점")
	a.dispatch({"type": "PLAY", "place_id": place, "stars": 2})
	for index: int in range(5):
		a.dispatch({"type": "COLLECT", "place_id": place, "item_id": index})
	t.ok(Schema.bond_of(a.state(), place)["points"] >= Duel.GOAL, "놀이와 숨은 물건까지 하면 깃발에 닿는다(%d점)" % Schema.bond_of(a.state(), place)["points"])
	var saved: bool = a.save_store.has_save()
	a.just_for_fun = true
	t.ok(not a.save_game()["ok"], "대결은 저장하지 않는다")
	a.dispatch({"type": "DIG", "place_id": place})
	t.eq(a.save_store.has_save(), saved, "저절로 저장하지도 않는다")
