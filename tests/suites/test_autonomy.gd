extends RefCounted
## 자율 발전: 규칙 기반 추천(Advisor)과 자율 운영(Governor).

const Schema := preload("res://src/contracts/schema.gd")

const MOON := "sol.earth.moon"
const MARS := "sol.mars"


static func run(t: RefCounted) -> void:
	_advisor(t)
	_autopilot_rules(t)
	_autonomous_growth(t)
	_natives(t)
	_missions(t)


static func _advisor(t: RefCounted) -> void:
	t.suite("autonomy — 규칙 기반 추천")
	var game: RefCounted = t.landed()
	t.eq(game.advisor.recommend(game.state(), "sol.venus"), [], "없는 기지는 추천 없음")
	var before: Dictionary = game.router.snapshot()
	var recommendations: Array = game.advisor.recommend(game.state(), MOON)
	t.eq(game.router.snapshot(), before, "추천은 상태를 바꾸지 않는다")
	t.ok(not recommendations.is_empty(), "빈 기지에 추천이 있다")
	t.eq(recommendations[0]["building_type"], "solar", "첫 추천은 발전기 (채굴기를 돌릴 전력이 없으므로)")
	t.ok(recommendations[0]["affordable"], "기지 재고로 지을 수 있다")
	t.ok(str(recommendations[0]["reason"]).length() > 5, "추천 이유가 있다")

	var order: Array = []
	for _step: int in range(4):
		recommendations = game.advisor.recommend(game.state(), MOON)
		if recommendations.is_empty():
			break
		var top: Dictionary = recommendations[0]
		order.append(top["building_type"])
		t.ok(game.dispatch(top["command"])["ok"], "추천 실행: %s" % top["name"])
	t.eq(order, ["solar", "miner", "refiner", "lab"], "추천 순서: 발전 → 채굴 → 정제 → 연구")
	t.eq(game.colony.evaluate(game.state(), MOON)["stage_name"], "탐험 기지", "추천만 따라도 탐험 기지에 이른다")
	var miner: Dictionary = t.colony_of(game)["buildings"][1]
	var nearest: Dictionary = game.advisor._free_deposits(game.colony.create(MOON, 360))["ore"][0]
	t.eq(miner["deposit_id"], nearest["id"], "채굴기는 착륙장에서 가장 가까운 광석 노드에")

	t.suite("autonomy — 상황별 추천")
	game = t.landed(360, MOON, false)
	recommendations = game.advisor.recommend(game.state(), MOON)
	t.ok(not recommendations[0]["affordable"] and recommendations[0]["shortage"].has("metal"),
			"재고가 없으면 부족한 자원을 알려 준다")
	game = t.landed()
	t.build_miner(game, t.deposits_of(game, "ore")[0])
	recommendations = game.advisor.recommend(game.state(), MOON)
	t.eq(recommendations[0]["building_type"], "solar", "전력 부족으로 멈춘 시설이 있으면 발전기")
	t.ok(str(recommendations[0]["reason"]).contains("전력"), "이유에 전력 부족이 나온다")
	t.build_free(game, "solar")
	game.router.step_ticks(60)
	recommendations = game.advisor.recommend(game.state(), MOON)
	var types: Array = []
	for recommendation: Dictionary in recommendations:
		types.append(recommendation["building_type"])
	t.ok("storage" in types, "저장 공간이 차면 창고 추천")
	t.ok("refiner" in types, "채굴만 하고 있으면 정제기 추천")


static func _autopilot_rules(t: RefCounted) -> void:
	t.suite("autonomy — 자율 운영 해금과 원격 설정")
	var game: RefCounted = t.landed()
	var before: Dictionary = game.router.snapshot()
	var command := {"type": "SET_AUTOPILOT", "colony_id": MOON, "enabled": true}
	t.code(game.dispatch(command), "LOCKED", "자율 건설 해금 전에는 잠김")
	t.eq(game.router.snapshot(), before, "거부 후 상태 불변")
	t.patch(game, func(state: Dictionary) -> void:
		state["research"] = 119
	)
	t.code(game.dispatch(command), "LOCKED", "연구 119 에서도 잠김")
	t.patch(game, func(state: Dictionary) -> void:
		state["research"] = 120
	)
	t.code(game.dispatch({"type": "SET_AUTOPILOT", "colony_id": "sol.venus", "enabled": true}), "INVALID_TARGET", "없는 기지")
	t.code(game.dispatch({"type": "SET_AUTOPILOT", "colony_id": MOON, "enabled": "on"}), "INVALID_TARGET", "잘못된 값")
	t.ok(game.dispatch(command)["ok"], "연구 120 이후 자율 운영 켜기")
	t.eq(t.colony_of(game)["autopilot"], true, "설정 저장")
	game.dispatch({"type": "TAKEOFF"})
	t.ok(game.dispatch({"type": "SET_AUTOPILOT", "colony_id": MOON, "enabled": false})["ok"], "궤도에서도 원격으로 끌 수 있다")
	t.ok(game.dispatch(command)["ok"], "궤도에서도 원격으로 켤 수 있다")
	var built: int = t.colony_of(game)["buildings"].size()
	game.router.step_ticks(4)
	t.eq(t.colony_of(game)["buildings"].size(), built, "주기(5 tick) 전에는 건설하지 않는다")
	game.router.step_ticks(40)
	t.ok(t.colony_of(game)["buildings"].size() >= 4, "플레이어가 떠나 있어도 기지가 스스로 건설한다 (%d개)" % t.colony_of(game)["buildings"].size())
	var auto_logged := false
	for entry: Dictionary in game.state()["log"]:
		if entry["kind"] == "AUTO_BUILD":
			auto_logged = true
	t.ok(auto_logged, "자율 건설이 기록에 남는다")

	game = t.landed()
	game.router.step_ticks(60)
	t.eq(t.colony_of(game)["buildings"].size(), 0, "자율 운영을 켜지 않으면 아무것도 짓지 않는다")


static func _autonomous_growth(t: RefCounted) -> void:
	t.suite("autonomy — 자율 발전 장기 실행")
	var first: RefCounted = _grown_colony(t)
	var report: Dictionary = first.colony.evaluate(first.state(), MOON)
	var counts: Dictionary = report["counts"]
	t.ok(first.state()["ship"]["body_id"] == MARS, "플레이어는 화성에 있다")
	t.ok(int(counts.get("miner", 0)) >= 3, "채굴기 3대 이상으로 확장 (%d)" % int(counts.get("miner", 0)))
	t.ok(int(counts.get("refiner", 0)) >= 2, "정제기 2대 이상 (%d)" % int(counts.get("refiner", 0)))
	t.ok(int(counts.get("assembler", 0)) >= 1, "부품 공장을 스스로 지어 자립 (%d)" % int(counts.get("assembler", 0)))
	t.ok(int(counts.get("lab", 0)) >= 2, "연구소 2곳 이상 (%d)" % int(counts.get("lab", 0)))
	t.ok(int(counts.get("fuel_plant", 0)) >= 1, "연료 합성기 건설 (%d)" % int(counts.get("fuel_plant", 0)))
	t.eq(report["stage_name"], "스스로 자라는 기지", "발전 단계: 스스로 자라는 기지")
	t.ok(first.state()["research"] >= 200, "연구가 계속 쌓여 모든 기술 해금 (%d)" % first.state()["research"])
	t.ok(int(report["stopped"].get("NO_POWER", 0)) == 0, "전력 부족으로 멈춘 시설 없음")
	t.eq(Schema.validate_state(first.router.snapshot()), "", "장기 실행 뒤에도 상태가 올바르다")
	var colony: Dictionary = first.state()["colonies"][MOON]
	t.ok(Schema.total(colony["inventory"]) <= colony["capacity"], "재고가 용량을 넘지 않는다")
	var cells := {}
	var overlap := false
	for building: Dictionary in colony["buildings"]:
		var cell: int = building["grid_y"] * 32 + building["grid_x"]
		if cells.has(cell):
			overlap = true
		cells[cell] = true
	t.ok(not overlap, "자율 건설 시설이 서로 겹치지 않는다")
	print("  측정: 시설 %s, 연구 %d, 재고 %s" % [str(counts), first.state()["research"], str(colony["inventory"])])

	var second: RefCounted = _grown_colony(t)
	t.eq(first.router.snapshot(), second.router.snapshot(), "자율 발전은 결정적이다 (같은 입력 → 같은 기지)")


## 달에 기본 4개 시설을 짓고 자율 운영을 켠 뒤 화성으로 떠나 3000 tick 을 보낸다.
static func _grown_colony(t: RefCounted) -> RefCounted:
	var game: RefCounted = t.landed(2027)
	for _step: int in range(4):
		game.dispatch(game.advisor.recommend(game.state(), MOON)[0]["command"])
	game.router.step_ticks(120)
	while game.state()["research"] < 120:
		game.router.step_ticks(10)
	game.dispatch({"type": "SET_AUTOPILOT", "colony_id": MOON, "enabled": true})
	game.dispatch({"type": "TAKEOFF"})
	game.dispatch({"type": "TRAVEL", "body_id": MARS})
	game.router.step_ticks(3000)
	return game


static func _natives(t: RefCounted) -> void:
	t.suite("autonomy — 원주민 친구 (게임 속 상상 설정)")
	var game: RefCounted = t.landed()
	var colony: Dictionary = t.colony_of(game)
	t.eq(colony["friends"], [], "처음에는 친구 없음")
	var Terrain: GDScript = load("res://src/colony/terrain_generator.gd")
	var spots: Array = Terrain.native_spots(MOON, colony["seed"], colony["generator_version"], 5, colony["deposits"])
	t.eq(spots.size(), 5, "원주민 자리 5곳")
	t.eq(Terrain.native_spots(MOON, colony["seed"], colony["generator_version"], 5, colony["deposits"]), spots, "원주민 자리는 seed 로 재현")
	var command := {"type": "BEFRIEND", "colony_id": MOON, "native_id": 2}
	t.ok(game.dispatch(command)["ok"], "원주민과 친구 되기")
	t.eq(t.colony_of(game)["friends"], [2], "친구 목록 기록")
	t.eq(game.state()["research"], 3, "처음 사귈 때 연구 +3")
	var before: Dictionary = game.router.snapshot()
	t.code(game.dispatch(command), "INVALID_TARGET", "같은 친구를 두 번 사귈 수 없음")
	t.code(game.dispatch({"type": "BEFRIEND", "colony_id": MOON, "native_id": 9}), "INVALID_TARGET", "없는 원주민")
	t.code(game.dispatch({"type": "BEFRIEND", "colony_id": MOON, "native_id": "a"}), "INVALID_TARGET", "잘못된 번호")
	t.eq(game.router.snapshot(), before, "거부 후 상태 불변")
	game.dispatch({"type": "TAKEOFF"})
	t.code(game.dispatch({"type": "BEFRIEND", "colony_id": MOON, "native_id": 0}), "INVALID_MODE", "궤도에서는 인사할 수 없음")
	t.eq(game.balance.native_name(MOON), "달토끼", "달의 원주민 이름")


static func _missions(t: RefCounted) -> void:
	t.suite("autonomy — 단계별 임무 안내 (탐험 → 만남 → 돕기)")
	var game: RefCounted = t.session()
	var missions: RefCounted = game.missions
	t.eq(missions.current(game.state())["id"], "fly_moon", "첫 임무: 달로 날아가기")
	t.eq(missions.progress(game.state())["done"], 0, "처음에는 달성 0")
	t.arrive(game, MOON)
	t.eq(missions.current(game.state())["id"], "land_moon", "도착하면 다음 임무: 착륙")
	game.dispatch({"type": "LAND", "body_id": MOON})
	t.eq(missions.current(game.state())["id"], "friend", "착륙하면 다음 임무: 원주민과 인사")
	game.dispatch({"type": "BEFRIEND", "colony_id": MOON, "native_id": 0})
	t.eq(missions.current(game.state())["id"], "unload", "친구가 되면 다음 임무: 짐 내리기")
	game.dispatch({"type": "TRANSFER", "colony_id": MOON, "resource": "metal", "amount": 50, "direction": "ship_to_colony"})
	game.dispatch({"type": "TRANSFER", "colony_id": MOON, "resource": "parts", "amount": 20, "direction": "ship_to_colony"})
	t.eq(missions.current(game.state())["id"], "solar", "다음 임무: 발전기")
	for expected: String in ["miner", "wish_moon"]:
		game.dispatch(game.advisor.recommend(game.state(), MOON)[0]["command"])
		t.eq(missions.current(game.state())["id"], expected, "추천대로 지으면 다음 임무: %s" % expected)
	t.ok(str(missions.current(game.state())["hint"]).contains("얼음 10개"), "소원 임무의 도움말에 선물할 것이 나온다")
	t.ok(game.dispatch({"type": "GIFT", "colony_id": MOON})["ok"], "달토끼에게 선물")
	t.eq(missions.current(game.state())["id"], "exchange", "소원을 들어주면 다음 임무: 문화교류")
	t.ok(game.dispatch({"type": "EXCHANGE", "colony_id": MOON, "stars": 2})["ok"], "문화교류 별 2개")
	t.eq(missions.current(game.state())["id"], "refiner", "문화교류를 하면 다음 임무: 정제기")
	var before: Dictionary = game.router.snapshot()
	var listed: Array = missions.list(game.state())
	t.eq(game.router.snapshot(), before, "임무 계산은 상태를 바꾸지 않는다")
	t.eq(missions.progress(game.state())["total"], listed.size(), "전체 임무 수 일치")
	t.eq(missions.progress(game.state())["done"], 8, "임무 8개 달성")
	var titled := true
	for mission: Dictionary in listed:
		if str(mission["title"]).is_empty() or str(mission["hint"]).is_empty():
			titled = false
	t.ok(titled, "모든 임무에 제목과 도움말이 있다")
