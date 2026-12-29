extends RefCounted
## 별길 달리기: 길 짜기, 행성마다 다른 뛰기, 떨어지고 돌아오기, 자동 달리기로 끝까지 갈 수 있는가.

const Road := preload("res://src/content/starroad.gd")
const STEP := 1.0 / 60.0


static func run(t: RefCounted) -> void:
	t.suite("starroad")
	_same(t)
	_gravity(t)
	_falling(t)
	_when_pressed(t)
	_finishing(t)
	_together(t)


static func _same(t: RefCounted) -> void:
	for tier: int in range(3):
		var kinds := {}
		for seed: int in range(30):
			var one: RefCounted = Road.new().setup(seed, tier, 9.8)
			if one.things != Road.new().setup(seed, tier, 9.8).things:
				t.ok(false, "씨앗 %d 의 길이 늘 같다" % seed)
			for number: int in range(one.things.size()):
				var thing: Dictionary = one.things[number]
				kinds[thing["kind"]] = true
				if number > 0 and thing["from"] - one.things[number - 1]["to"] < 12.0:
					t.ok(false, "일과 일 사이에 달릴 길이 있다")
				for gate: float in one.gates:
					if gate > thing["from"] - 8.0 and gate < thing["to"] + 8.0:
						t.ok(false, "별문 둘레는 온전한 길이다")
			if one.things.size() < 7:
				t.ok(false, "심심하지 않게 일이 넉넉하다(%d)" % one.things.size())
		t.eq(kinds.size(), Road.KINDS.size(), "어려움 %d: 여섯 가지가 모두 나온다" % tier)


static func _gravity(t: RefCounted) -> void:
	var earth: RefCounted = Road.new().setup(3, 1, 9.8)
	var moon: RefCounted = Road.new().setup(3, 1, 1.624)
	var jupiter: RefCounted = Road.new().setup(3, 1, 24.79)
	var unknown: RefCounted = Road.new().setup(3, 1, 0.0)
	t.ok(moon.leap > earth.leap * 1.8 and jupiter.leap < earth.leap, "달에서는 멀리, 목성에서는 짧게 뛴다(%.0f, %.0f, %.0f m)" % [moon.leap, earth.leap, jupiter.leap])
	t.eq(unknown.leap, earth.leap, "재어 보지 못한 곳은 지구와 같게 한다")


static func _falling(t: RefCounted) -> void:
	var one: RefCounted = Road.new().setup(8, 0, 9.8)
	var told: Array = []
	# 아무것도 안 누르면 첫 틈에서 떨어지고, 거품이 틈 앞으로 데려온다
	var gap: Dictionary = one.things.filter(func(thing: Dictionary) -> bool: return thing["kind"] == "gap")[0]
	one.things = [gap]
	for step: int in range(60 * 30):
		one.advance(STEP)
		told.append_array(one.run(0, STEP))
		if "back" in told:
			break
	t.eq(told, ["fall", "lift", "back"], "떨어지면 거품이 데려온다")
	t.ok(one.runners[0]["s"] < gap["from"] - 12.0 and one.runners[0]["s"] > gap["from"] - 40.0, "틈 바로 앞의 넉넉한 길로 돌아온다")
	# 이제 뛰면 건넌다
	told = []
	while one.runners[0]["s"] < gap["to"] + 20.0:
		if one.runners[0]["s"] > gap["from"] - 1.5 and "jump" not in told:
			one.want_jump(0)
		one.advance(STEP)
		told.append_array(one.run(0, STEP))
	t.eq(told, ["jump", "land"], "때맞춰 뛰면 건넌다")


## 누른 뒤 화면이 한 장 더 그려지기 전에 남았던 시간을 쓴다.
static func _when_pressed(t: RefCounted) -> void:
	for rate: int in [15, 24, 30, 60, 120]:
		var delta := 1.0 / rate
		for easy: bool in [false, true]:
			var one := Road.new().setup(8, 0, 9.8, easy)
			one.things = [{"kind": "gap", "from": 44.0, "to": 59.0}]
			for who: int in range(2):
				one.runners[who]["s"] = 44.0
			# 보통 0.10초, 느긋하게 0.167초 안에 2번 자리만 누른다.
			var frames := floori(float(rate) / (6.0 if easy else 10.0))
			var events := [[], []]
			# 느긋하게는 떨어지기 시작해 거품에서 내리기까지 두 초를 조금 넘길 수 있다.
			for step: int in range(rate * 3):
				if step == frames:
					one.want_jump(1)
				if step == frames + 3:
					one.want_jump(0)
				one.advance(delta)
				for who: int in range(2):
					events[who].append_array(one.run(who, delta))
			var note := "초당 %d장, 느긋하게 %s" % [rate, easy]
			t.eq(events[1], ["jump", "land"], "발을 헛디딘 직후에 누르면 틈을 건넌다. " + note)
			t.eq(events[0], ["fall", "lift", "back"], "늦게 누른 것을 거품에서 내린 뒤까지 묵히지 않는다. " + note)
		var lift := Road.new().setup(1, 0, 9.8)
		lift.things = []
		lift.keep_up(0, 70.0)
		lift.keep_up(1, 70.0)
		var heard := [[], []]
		for tick: int in range(rate * 2):
			if tick == 1:
				lift.want_jump(0)
			if tick == roundi((Road.LIFT - 0.1) * rate):
				lift.want_jump(1)
			lift.advance(delta)
			for who: int in range(2):
				var now: Array = lift.run(who, delta)
				if who == 1 and "back" in now:
					t.eq(now, ["back", "jump"], "내린 그 순간에 바로 뛴다(%d)" % rate)
				heard[who].append_array(now)
		t.eq(heard[0], ["back"], "친구를 따라잡기 시작할 때 누른 뜀은 남지 않는다(%d)" % rate)
		t.eq(heard[1], ["back", "jump", "land"], "거품에서 내리기 직전에 누르면 딱 한 번 뛴다(%d)" % rate)
		var down := Road.new().setup(1, 0, 9.8)
		down.things = []
		for who: int in range(2):
			down.runners[who]["y"] = 1.0 if who == 0 else 2.8
			down.runners[who]["vy"] = -8.0
			down.want_jump(who)
		var heard_down := [[], []]
		for tick: int in range(rate * 2):
			down.advance(delta)
			for who: int in range(2):
				heard_down[who].append_array(down.run(who, delta))
		t.eq(heard_down[0], ["land", "jump", "land"], "착지 직전의 한 번은 받는다(%d)" % rate)
		t.eq(heard_down[1], ["land"], "아직 높이 떠 있을 때 누른 것은 잊는다(%d)" % rate)


static func _finishing(t: RefCounted) -> void:
	for real: float in [0.62, 1.624, 3.71, 9.8, 24.79]:
		for tier: int in range(3):
			var falls := 0
			var slow := 0.0
			var tries := 12
			for seed: int in range(tries):
				var one: RefCounted = Road.new().setup(seed * 7 + 1, tier, real)
				while one.runners[0]["state"] != "done" and one.time < 200.0:
					if one.think(0):
						one.want_jump(0)
					one.advance(STEP)
					one.run(0, STEP)
				falls += one.runners[0]["falls"]
				slow = maxf(slow, one.time)
			t.ok(slow < 90.0, "중력 %.2f 어려움 %d: 누구나 끝까지 갈 수 있다(느려도 %.0f초)" % [real, tier, slow])
			t.ok(falls <= tries * 2, "중력 %.2f 어려움 %d: 길이 억울하지 않다(%d번 달려 %d번 떨어짐)" % [real, tier, tries, falls])


static func _together(t: RefCounted) -> void:
	var one: RefCounted = Road.new().setup(5, 0, 9.8)
	one.runners[0]["s"] = 300.0
	one.runners[1]["s"] = 300.0 - Road.FAR - 5.0
	var told: Array = one.keep_up(1, 300.0)
	t.eq(told, ["lift"], "너무 뒤처지면 거품이 데리러 온다")
	for step: int in range(90):
		one.advance(STEP)
		one.run(1, STEP)
	t.ok(one.runners[1]["state"] == "run" and one.runners[1]["s"] > 262.0, "앞 친구 가까이에서 다시 달린다")
	t.eq(one.keep_up(1, one.runners[1]["s"] + 10.0), [], "바짝 따라가면 거품은 오지 않는다")
	for who: int in range(2):
		one.runners[who].merge({"s": 400.0, "x": 0.0, "vx": 0.0, "y": 0.0, "state": "run"}, true)
	one.bump(0, 0.0, 400.0, 0.0)
	one.bump(1, 0.0, 400.0, 0.0)
	t.ok(one.runners[0]["vx"] < 0.0 and one.runners[1]["vx"] > 0.0, "똑같은 자리에 겹쳐도 서로 반대쪽으로 갈라진다")
	_side_by_side(t)
	_apart(t)
	one = Road.new().setup(5, 0, 9.8)
	one.runners[1]["s"] = 262.0
	t.ok(one.bump(1, one.runners[1]["x"] - 1.0, one.runners[1]["s"], 0.0) and one.runners[1]["vx"] > 0.0, "부딪히면 옆으로 살짝 밀린다")


## 몸이 서로 통과하지 않는다. 예전에는 혼자 달릴 때 이웃이 주인공을 그대로 뚫고 지나갔다.
static func _apart(t: RefCounted) -> void:
	const REACH := 5.2
	var pushed := false
	var long := 0
	var falls := 0
	var near := 0
	var all := 0
	for seed: int in range(18):
		var one: RefCounted = Road.new().setup(seed * 7 + 2, seed % 3, [1.624, 9.8, 24.79][seed % 3])
		var stuck := 0
		while one.runners[0]["done"] < 0.0 and one.time < 200.0:
			one.advance(STEP)
			for who: int in range(2):
				if one.think(who):
					one.want_jump(who)
				one.run(who, STEP)
			var me: Dictionary = one.runners[0]
			var other: Dictionary = one.runners[1]
			var before: float = me["x"]
			one.part(1, me["x"], me["s"], me["y"], REACH, STEP)
			pushed = pushed or me["x"] != before
			if me["state"] == "run" and other["state"] == "run" and absf(me["y"] - other["y"]) < 4.0:
				var deep := REACH - Vector2(me["x"] - other["x"], me["s"] - other["s"]).length()
				stuck = stuck + 1 if deep > 1.2 else 0
				long = maxi(long, stuck)
				near += 1 if deep > 1.2 else 0
			all += 1
		falls = maxi(falls, one.runners[1]["falls"])
	t.ok(long * STEP < 1.0 and near < all * 0.02, "달리는 동안 겹쳐 있는 때는 잠깐뿐이다(가장 길게 %.2f초, 모두 합쳐 %.1f%%)" % [long * STEP, near * 100.0 / all])
	t.ok(not pushed, "혼자 할 때 비켜 주는 쪽은 이웃이고, 주인공은 밀리지 않는다")
	t.ok(falls < 12, "비켜 주다가 끝없이 떨어지지 않는다(많아야 %d번)" % falls)


## 둘이 나란히 달리며 서로 부딪히고 가끔 때를 놓쳐도, 같은 자리에서 끝없이 떨어지지 않는다.
static func _side_by_side(t: RefCounted) -> void:
	var slow := 0.0
	for seed: int in range(24):
		var one: RefCounted = Road.new().setup(seed * 13 + 1, seed % 3, [1.624, 9.8, 24.79][seed % 3])
		var deal := RandomNumberGenerator.new()
		deal.seed = seed
		var missed := {}
		while (one.runners[0]["done"] < 0.0 or one.runners[1]["done"] < 0.0) and one.time < 200.0:
			one.advance(STEP)
			for who: int in range(2):
				var me: Dictionary = one.runners[who]
				var jump: bool = one.think(who)
				var key := "%d %d %.0f" % [who, me["falls"], one.next_thing(me["s"]).get("from", 0.0)]
				if not missed.has(key):
					missed[key] = deal.randf() < 0.35
				if jump and not missed[key]:
					one.want_jump(who)
				one.run(who, STEP)
				one.keep_up(who, one.runners[1 - who]["s"])
			var a: Dictionary = one.runners[0]
			var b: Dictionary = one.runners[1]
			if a["state"] == "run" and b["state"] == "run":
				one.bump(0, b["x"], b["s"], b["y"])
				one.bump(1, a["x"], a["s"], a["y"])
		slow = maxf(slow, one.time)
	t.ok(slow < 120.0, "둘이 부딪히며 달려도 끝까지 간다(느려도 %.0f초)" % slow)
