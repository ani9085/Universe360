extends RefCounted
## 행성 깃발 대결: 갈 곳 뽑기, 점수와 깃발, 비겼을 때, 누가 떠났을 때, 새 여행으로 내려앉기.

const Duel := preload("res://src/content/duel.gd")
const Schema := preload("res://src/contracts/schema.gd")
const Wire := preload("res://src/link/wire.gd")


static func run(t: RefCounted) -> void:
	t.suite("duel")
	_routes(t)
	_flags(t)
	_wheel(t)
	_dares(t)
	_leaving(t)
	_landing(t)
	_strip(t)
	_choices(t)


## 한 화면을 건넬 때 먼저 누른 사람의 두 번째 손짓이 다음 사람의 대답이 되지 않는다.
static func _choices(t: RefCounted) -> void:
	t.suite("duel — 손을 바꿀 때의 두 번 누르기")
	const Hand := preload("res://src/ui/touch.gd")
	var before := [Hand.on, Hand.grow, Hand.dots]
	Hand.on = true
	Hand.grow = 1.3
	Hand.dots = 12.8
	var port := SubViewport.new()
	port.size = Vector2i(1920, 864)
	(Engine.get_main_loop() as SceneTree).root.add_child(port)
	var desk := Control.new()
	port.add_child(desk)
	desk.size = Vector2(1920, 864)
	var main := preload("res://scenes/main/main.gd").new()
	main.session = t.session(18, false)
	var race := preload("res://scenes/together/duel_run.gd").new()
	race._session = main.session
	race._main = main
	race.heroes = {0: "haru", 1: "kkomul"}
	for send: bool in [true, false]:
		race.rules = Duel.new().setup([0, 1], ["sol.jupiter.io", "sol.mars"], true, 8)
		var sheet := preload("res://scenes/together/duel_sheet.gd").new()
		main._sheet = sheet
		sheet.setup_duel(main, race, [], true)
		desk.add_child(sheet)
		t.ok(is_instance_valid(sheet._kept) and sheet._kept.is_ancestor_of(sheet._button), "작은 화면에서 첫 행성 단추가 안내문 밑으로 숨지 않는다")
		sheet._arrive()
		t.ok(not is_instance_valid(sheet._kept), "돌림판으로 바꾸면 앞쪽 단추는 치운다")
		sheet._wheel.done = true
		sheet.tell_dare()
		sheet._process(0.6)
		race.choose("dare" if send else "skip", 1 if send else 0, race.rules.asker)
		if send:
			_choices_after(t, sheet, "받기와 거절")
			race.choose("answer", 0, race.rules.waiting()[0])
		_choices_after(t, sheet, "출발과 그만두기")
		sheet.free()
	port.free()
	race.free()
	main.free()
	Hand.on = before[0]
	Hand.grow = before[1]
	Hand.dots = before[2]


static func _choices_after(t: RefCounted, sheet: Control, what: String) -> void:
	var row: Array = sheet._spot.find_children("*", "Button", true, false)
	t.eq(row.size(), 2, what + " 두 가지를 내놓는다")
	var elapsed := 0.0
	for step: float in [0.09, 0.07, 0.12, 0.15]:
		elapsed += step
		sheet._process(step)
		for key: Button in row:
			t.eq(key.disabled, elapsed < 0.35, "%s, 0.28초까지는 쉬고 0.43초에는 누를 수 있다" % what)


## 대결을 다시 할 때마다 화면 밖에 종이 틀이 하나씩 남지 않아야 한다.
static func _strip(t: RefCounted) -> void:
	var race := preload("res://scenes/together/duel_run.gd").new()
	race.rules = Duel.new().setup([0, 1], ["sol.mars"])
	const Touch := preload("res://src/ui/touch.gd")
	var saved := [Touch.on, Touch.side]
	Touch.on = true
	var before := Node.get_orphan_node_ids().size()
	for turn: int in range(3):
		Touch.side = [0.0, 82.0, 128.0][turn]
		var strip := preload("res://scenes/together/duel_strip.gd").new()
		strip.setup_strip(race)
		t.ok(strip.offset_right <= -36.0 - Touch.side, "점수판 오른쪽도 카메라 구멍을 비킨다")
		strip.free()
	Touch.on = saved[0]
	Touch.side = saved[1]
	t.eq(Node.get_orphan_node_ids().size(), before, "점수판을 세 번 열고 닫아도 주인 없는 종이가 남지 않는다")
	race.free()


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


static func _wheel(t: RefCounted) -> void:
	var plain: RefCounted = Duel.new().setup([0, 1], ["a", "b", "c"], false, 9)
	t.eq([plain.worth, plain.settled(), plain.asker], [1, true, -1], "돌림판을 쓰지 않으면 늘 깃발 하나, 도전장도 없다")
	var seen := {}
	for seed: int in range(400):
		var one: RefCounted = Duel.new().setup([0, 1], ["a", "b", "c"], true, seed)
		var other: RefCounted = Duel.new().setup([0, 1], ["a", "b", "c"], true, seed)
		t.ok(one.slot() == other.slot() and one.worth == Duel.WHEEL[one.slot()] and not one.settled(), "모든 컴퓨터에서 같은 칸에 멈춘다")
		seen[one.slot()] = int(seen.get(one.slot(), 0)) + 1
		# 한쪽이 계속 지고 도전장도 쓰지 않아도, 마지막 행성만 이기면 적어도 나란해진다
		for _at: int in range(2):
			one.skip_dare(one.asker)
			one.plant([0])
			one.go_on()
		t.ok(one.last() and one.worth >= one.score[0] and one.asker == 1, "마지막 행성에는 뒤진 쪽도 따라잡을 만큼 걸린다")
		one.skip_dare(1)
		one.plant([1])
		one.go_on()
		t.ok(one.over() and 1 in one.winners(), "끝까지 뒤집을 수 있다")
	t.ok(seen.size() == 8 and seen.values().min() >= 25, "여덟 칸이 고루 나온다 %s" % [seen])


static func _dares(t: RefCounted) -> void:
	var one: RefCounted = Duel.new().setup([0, 1, 2], ["a", "b", "c", "d"], true, 3)
	var asker: int = one.asker
	var rest: Array = one.seats.filter(func(seat: int) -> bool: return seat != asker)
	t.eq(one.most(), Duel.LEAST_DARE, "깃발이 없어도 도전장은 쓸 수 있다")
	t.ok(not one.dare(rest[0], 1) and not one.dare(asker, 3) and not one.dare(asker, 0) and not one.answer(rest[0], true), "차례가 아니거나 너무 많으면 받지 않는다")
	t.ok(one.dare(asker, 2) and not one.settled() and one.waiting() == rest, "보내면 나머지가 답한다")
	t.ok(not one.skip_dare(asker) and not one.dare(asker, 1), "보낸 도전장은 무르지 못한다")
	t.ok(one.answer(rest[0], true) and not one.settled() and one.answer(rest[1], false) and one.settled(), "모두 답하면 정해진다")
	t.eq([one.gain(asker), one.gain(rest[0]), one.gain(rest[1])], [one.worth + 2, one.worth + 2, one.worth], "보낸 사람과 받은 사람만 더 꽂는다")
	var got: int = one.gain(rest[0])
	one.plant([rest[0]])
	t.eq([one.score[rest[0]], one.score[asker], one.score[rest[1]]], [got, 0, 0], "진 쪽은 아무것도 잃지 않는다")
	one.go_on()
	t.ok(one.asker != rest[0] and one.extra == 0 and not one.settled(), "다음 도전장은 뒤진 사람이 쓴다")
	asker = one.asker
	one.dare(asker, 1)
	for seat: int in one.waiting():
		one.answer(seat, false)
	t.eq([one.score[asker], one.taken(), one.gain(asker)], [Duel.BRAVE, false, one.worth], "아무도 받지 않으면 용기의 깃발 하나")
	one.plant([asker])
	one.go_on()
	one.score = {0: 9, 1: 4, 2: 6}
	one.fresh()
	t.eq([one.asker, one.most()], [1, 8], "제 깃발의 두 배까지 적을 수 있다")
	one.drop(1)
	t.ok(one.settled() and one.seats == [0, 2], "도전장을 쓰던 사람이 떠나면 그대로 이어 간다")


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
