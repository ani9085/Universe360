extends RefCounted
## 가는 길에 연료가 떨어졌을 때: 떠나기, 멈추기, 스윙바이·태양 돛·이웃의 구조.

const Schema := preload("res://src/contracts/schema.gd")
const Drift := preload("res://src/navigation/drift.gd")
const GameState := preload("res://src/core/game_state.gd")


static func run(t: RefCounted) -> void:
	_leaving(t)
	_ways(t)
	_friends(t)
	_places(t)
	_saving(t)


static func _short(game: RefCounted, target: String) -> Dictionary:
	return game.dispatch({"type": "TRAVEL", "body_id": target, "short": true})


## 연료 fuel 로 target 을 향해 떠나 멈출 때까지 간 세션
static func _adrift(t: RefCounted, from: String, target: String, fuel: int, levels: bool = true) -> RefCounted:
	var game: RefCounted = t.session()
	if levels:
		# 탱크가 큰 집배원: 여러 곳에서 식구가 되었다. 구하러 올 만한 곳은 화성 하나만 남긴다.
		t.patch(game, func(state: Dictionary) -> void:
			for id: String in game.worlds.world_ids():
				state["bonds"][id] = Schema.new_bond()
				state["bonds"][id]["points"] = 25
			state["bonds"]["sol.mars"]["points"] = 60
		)
	t.teleport(game, from, false)
	t.fuel(game, fuel)
	var gone: Dictionary = _short(game, target)
	if not gone["ok"]:
		t.ok(false, "%s → %s 떠나기: %s" % [from, target, gone["message"]])
	game.router.step_ticks(200)
	return game


static func _leaving(t: RefCounted) -> void:
	t.suite("drift — 모자란 연료로 떠나기")
	var game: RefCounted = t.session()
	t.fuel(game, 20)
	var quote: Dictionary = game.navigation.quote(game.state(), "sol.mercury")
	t.ok(not quote["ok"] and quote["code"] == "INSUFFICIENT_FUEL" and quote["short"], "연료 20 으로 우표값 30 인 수성: 그래도 떠날 수 있다")
	t.ok(str(quote["message"]).contains("10 모자라요") and str(quote["message"]).contains("떨어져요"), "얼마나 모자라고 어떻게 되는지 알려 준다")
	t.code(game.dispatch({"type": "TRAVEL", "body_id": "sol.mercury"}), "INSUFFICIENT_FUEL", "그냥 떠나기는 여전히 안 된다")
	t.fuel(game, 14)
	t.ok(not game.navigation.quote(game.state(), "sol.mercury")["short"], "우표값의 절반도 없으면 떠나지 못한다")
	t.code(_short(game, "sol.mercury"), "INSUFFICIENT_FUEL", "절반이 안 되면 거부")
	t.fuel(game, 40)
	quote = game.navigation.quote(game.state(), "sol.saturn")
	t.ok(not quote["short"] and str(quote["message"]).contains("40까지만"), "탱크보다 우표값이 비싼 곳은 탱크를 키워야 한다")
	t.fuel(game, 20)
	t.ok(_short(game, "sol.mercury")["ok"], "수성으로 떠난다")
	var ship: Dictionary = game.state()["ship"]
	t.eq(ship["fuel"], 0, "남은 연료를 다 쓴다")
	t.eq(ship["drift_at"], 17, "26 tick 길의 3분의 2 되는 곳에서 멈춘다")
	game.router.step_ticks(16)
	t.ok(not Drift.is_adrift(game.state()), "그 전까지는 날아간다")
	t.code(game.dispatch({"type": "CHOOSE_WAY", "way": "sail"}), "INVALID_MODE", "아직 고를 때가 아니다")
	game.router.step_ticks(1)
	t.ok(Drift.is_adrift(game.state()), "연료가 떨어졌다")
	t.eq(game.state()["voyage"]["drifts"], 1, "횟수를 센다")
	t.ok(game.letters.letter_for("drift:1") in game.state()["letters"]["received"], "아폴로 13호의 편지가 온다")
	game.router.step_ticks(50)
	t.eq(game.state()["ship"]["travel_ticks_remaining"], 9, "고를 때까지 그 자리에 떠 있다")
	t.eq(game.state()["voyage"]["drifts"], 1, "한 번만 센다")
	t.code(game.dispatch({"type": "LAND", "body_id": "sol.mercury"}), "NOT_ARRIVED", "떠 있는 동안에는 내릴 수 없다")
	var earth: Dictionary = t.session().navigation.quote(game.state(), Schema.EARTH)
	t.eq(earth["code"], "INVALID_MODE", "날아가는 중에는 다른 곳으로 떠날 수 없다")
	game = t.session()
	t.arrive(game, Schema.MARS)
	t.fuel(game, 3)
	quote = game.navigation.quote(game.state(), Schema.EARTH)
	t.ok(quote["ok"] and quote["emergency"], "지구로는 언제나 그냥 돌아온다")


static func _ways(t: RefCounted) -> void:
	t.suite("drift — 스윙바이와 태양 돛")
	for case: Array in [[1, 18], [2, 14], [3, 9]]:
		var game := _adrift(t, Schema.EARTH, "sol.mercury", 20, false)
		var way: Dictionary = game.navigation.drift.ways(game.state())[0]
		t.ok(way["ok"] and way["passing"] == "sol.venus", "수성에 갈 때는 길 사이에 있는 금성을 스쳐 간다")
		t.ok(game.dispatch({"type": "CHOOSE_WAY", "way": "swingby", "stars": case[0]})["ok"], "별 %d개로 스윙바이" % case[0])
		t.eq(game.state()["ship"]["travel_ticks_remaining"], case[1], "별 %d개면 남은 9 tick 이 %d tick" % case)
		game.router.step_ticks(case[1])
		var ship: Dictionary = game.state()["ship"]
		t.ok(ship["mode"] == Schema.ORBIT and ship["body_id"] == "sol.mercury", "수성에 도착")
		t.ok(ship["fuel"] == 0 and ship["way"] == "" and ship["slow"] == null and ship["drift_at"] == 0, "연료는 그대로 0, 여행 기록은 지워진다")
	var game := _adrift(t, Schema.EARTH, "sol.mercury", 20, false)
	for stars: Variant in [0, 4, null, 1.5]:
		t.code(game.dispatch({"type": "CHOOSE_WAY", "way": "swingby", "stars": stars}), "INVALID_TARGET", "별 %s개는 거부" % str(stars))
	t.code(game.dispatch({"type": "CHOOSE_WAY", "way": "push"}), "INVALID_TARGET", "없는 방법은 거부")
	t.code(game.dispatch({"type": "CHOOSE_WAY"}), "INVALID_TARGET", "방법을 적지 않으면 거부")
	t.ok(game.dispatch({"type": "CHOOSE_WAY", "way": "sail"})["ok"], "돛을 편다")
	t.eq(game.state()["ship"]["travel_ticks_remaining"], 27, "세 배 천천히 간다")
	t.eq(game.state()["ship"]["slow"], {"from": 17, "base": 9, "ticks": 27}, "느리게 가는 구간을 적어 둔다")
	t.code(game.dispatch({"type": "CHOOSE_WAY", "way": "sail"}), "INVALID_MODE", "두 번 고를 수는 없다")
	t.ok(game.letters.letter_for("way:sail") in game.state()["letters"]["received"], "태양 돛의 편지가 온다")
	game.router.step_ticks(27)
	t.eq(game.state()["ship"]["body_id"], "sol.mercury", "수성에 도착")


static func _friends(t: RefCounted) -> void:
	t.suite("drift — 이웃의 구조")
	var game := _adrift(t, Schema.EARTH, "sol.mercury", 20, false)
	var way: Dictionary = game.navigation.drift.ways(game.state())[2]
	t.ok(way["ok"] and way["helper"] == Schema.EARTH, "친구가 아직 없으면 지구에서 온다")
	t.eq(game.navigation.drift.helper_name(Schema.EARTH), "국장님", "국장님이 온다")
	t.ok(game.dispatch({"type": "CHOOSE_WAY", "way": "friend"})["ok"], "도움을 청한다")
	t.eq(game.state()["ship"]["destination_id"], Schema.EARTH, "지구로 간다")
	game.router.step_ticks(int(game.state()["ship"]["travel_ticks_remaining"]))
	t.eq(game.state()["ship"]["body_id"], Schema.EARTH, "지구에 돌아왔다")
	t.eq(game.state()["ship"]["fuel"], 40, "국장님이 탱크(40)를 가득 채워 준다")
	t.eq(game.state()["voyage"]["helpers"], [Schema.EARTH], "도와준 이웃을 기억한다")

	game = _adrift(t, "sol.jupiter", "sol.pluto", 60)
	way = game.navigation.drift.ways(game.state())[2]
	t.eq(way["helper"], Schema.MARS, "가장 친한 화성에서 온다")
	t.eq(game.navigation.drift.ways(game.state())[0]["passing"], "sol.saturn", "목성에서 명왕성에 갈 때는 토성을 스쳐 간다")
	game.dispatch({"type": "CHOOSE_WAY", "way": "friend"})
	game.router.step_ticks(int(way["ticks"]))
	t.eq(game.state()["ship"]["body_id"], Schema.MARS, "화성에 데려다준다")
	t.eq(game.state()["ship"]["fuel"], 60, "처음 도와준 이웃은 60")
	t.fuel(game, 60)
	_short(game, "sol.pluto")
	game.router.step_ticks(100)
	t.eq(game.navigation.drift.ways(game.state())[2]["helper"], Schema.MARS, "떠나온 곳의 이웃도 온다")
	game.dispatch({"type": "CHOOSE_WAY", "way": "friend"})
	t.eq(game.state()["ship"]["travel_ticks_remaining"], 14, "떠나온 곳으로는 금방 돌아간다")
	game.router.step_ticks(14)
	t.eq(game.state()["ship"]["fuel"], 20, "다음부터는 20")

	game = _adrift(t, "sol.jupiter", "sol.pluto", 60)
	t.patch(game, func(state: Dictionary) -> void: state["bonds"]["sol.pluto"]["points"] = 50)
	way = game.navigation.drift.ways(game.state())[2]
	t.eq(way["helper"], "sol.pluto", "가려던 곳의 이웃과 친구면 그 이웃이 마중 온다")
	var left: int = int(game.state()["ship"]["travel_ticks_remaining"])
	game.dispatch({"type": "CHOOSE_WAY", "way": "friend"})
	t.eq(game.state()["ship"]["travel_ticks_remaining"], left, "그대로 이끌려 간다")
	game.router.step_ticks(left)
	t.eq(game.state()["ship"]["body_id"], "sol.pluto", "가려던 명왕성에 닿는다")


static func _places(t: RefCounted) -> void:
	t.suite("drift — 다른 별로 가는 길")
	var game := _adrift(t, "sol.jupiter.io", "proxima.b", 100)
	t.eq(game.state()["ship"]["drift_at"], 1, "둥근 문에 닿기 전에 멈춘다")
	var ways: Array = game.navigation.drift.ways(game.state())
	t.eq(ways[0]["passing"], "sol.jupiter", "달에서 떠났으면 그 행성을 스쳐 간다")
	game.dispatch({"type": "CHOOSE_WAY", "way": "sail"})
	t.eq(game.state()["ship"]["travel_ticks_remaining"], 35 + 28, "문까지 30 tick, 그다음은 원래대로")
	game.router.step_ticks(63)
	t.eq(game.state()["ship"]["body_id"], "proxima.b", "프록시마 b에 도착")
	for case: Array in [["vega.isle", false, true], ["gaiabh1", false, true], ["sgra", false, false], ["psr1257.c", true, false], ["trappist1.e", true, true], ["exo:51 Peg b", false, true]]:
		game = _adrift(t, case[0], "altair.isle", 150)
		ways = game.navigation.drift.ways(game.state())
		t.ok(ways[0]["ok"] == case[1] and ways[1]["ok"] == case[2] and ways[2]["ok"], "%s: 스쳐 갈 행성 %s, 별빛 %s, 이웃은 언제나" % [case[0], "있음" if case[1] else "없음", "있음" if case[2] else "없음"])
		for way: Dictionary in ways:
			if not way["ok"]:
				t.ok(not str(way["why"]).is_empty(), "%s: 왜 안 되는지 알려 준다" % case[0])
				t.code(game.dispatch({"type": "CHOOSE_WAY", "way": way["id"], "stars": 3}), "INVALID_TARGET", "안 되는 방법은 거부")
		game.dispatch({"type": "CHOOSE_WAY", "way": "friend"})
		game.router.step_ticks(int(game.state()["ship"]["travel_ticks_remaining"]))
		t.eq(game.state()["ship"]["mode"], Schema.ORBIT, "%s에서 떠나 구조되어 도착" % case[0])


static func _saving(t: RefCounted) -> void:
	t.suite("drift — 저장과 예전 저장")
	var game := _adrift(t, Schema.EARTH, "sol.mercury", 20, false)
	t.eq(Schema.validate_state(game.state()), "", "떠 있는 상태는 올바르다")
	var copy: Dictionary = JSON.parse_string(JSON.stringify(game.state())) as Dictionary
	t.ok(not copy.is_empty(), "글로 옮길 수 있다")
	t.ok(game.save()["ok"] if game.has_method("save") else true, "저장한다")
	var older: Dictionary = game.router.snapshot()
	older.erase("voyage")
	for key: String in ["drift_at", "way", "helper", "slow"]:
		older["ship"].erase(key)
	t.ok(not Schema.is_valid(older), "새 칸이 없는 저장은 그대로는 올바르지 않다")
	t.eq(Schema.validate_state(Schema.normalize(older)), "", "예전 v3 저장은 빈칸을 채워 읽는다")
