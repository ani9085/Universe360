extends RefCounted
## 기지 경제: 지형 재현성, 건설, 전력, 채굴, 정제, 창고, 연구, 자원 이전 (T05~T08).

const Schema := preload("res://src/contracts/schema.gd")
const Terrain := preload("res://src/colony/terrain_generator.gd")

const MOON := "sol.earth.moon"
const MARS := "sol.mars"


static func run(t: RefCounted) -> void:
	_terrain(t)
	_power_and_mining(t)
	_refining(t)
	_rejections(t)
	_storage(t)
	_research(t)
	_ordering(t)
	_extended_industry(t)
	_evaluate(t)
	_planet_traits(t)
	_exchange(t)
	_native_homes(t)


static func _terrain(t: RefCounted) -> void:
	t.suite("colony — T05 지형·자원 재현성")
	var game: RefCounted = t.session()
	var counts: Dictionary = game.balance.deposit_counts()
	var amount: int = game.balance.deposit_amount()
	var version: int = Terrain.GENERATOR_VERSION
	var seed_a: int = Terrain.colony_seed(360, MOON)
	t.eq(Terrain.colony_seed(360, MOON), seed_a, "같은 세계 seed·천체는 같은 기지 seed")
	t.ok(Terrain.colony_seed(361, MOON) != seed_a, "세계 seed 가 다르면 기지 seed 가 다르다")
	t.ok(Terrain.colony_seed(360, MARS) != seed_a, "천체가 다르면 기지 seed 가 다르다")
	var first: Dictionary = game.colony.create(MOON, 360)
	var second: Dictionary = game.colony.create(MOON, 360)
	t.eq(first, second, "같은 seed 로 만든 기지는 완전히 같다")
	t.eq(Terrain.corner_heights(MOON, seed_a, version), Terrain.corner_heights(MOON, seed_a, version), "높이 격자 동일")
	var print_a: int = Terrain.fingerprint(MOON, seed_a, version, counts, amount)
	t.eq(Terrain.fingerprint(MOON, seed_a, version, counts, amount), print_a, "지형 지문 동일")
	t.ok(Terrain.fingerprint(MOON, Terrain.colony_seed(999, MOON), version, counts, amount) != print_a, "seed 가 다르면 지문이 다르다")
	t.ok(Terrain.fingerprint(MARS, seed_a, version, counts, amount) != print_a, "천체가 다르면 지문이 다르다")
	t.ok(Terrain.fingerprint(MOON, seed_a, version + 1, counts, amount) != print_a, "생성기 버전이 다르면 지문이 다르다")
	t.eq(Terrain.height_grid(MOON, seed_a, version, 16), Terrain.height_grid(MOON, seed_a, version, 16), "화면용 높이 격자 동일")
	t.eq(first["generator_version"], version, "기지에 생성기 버전 기록")
	t.eq(first["seed"], seed_a, "기지에 seed 기록")

	t.suite("colony — 자원 노드 배치")
	for world_seed: int in [1, 360, 4242, 99991]:
		for body_id: String in [MOON, MARS]:
			var colony: Dictionary = game.colony.create(body_id, world_seed)
			var tally := {"ore": 0, "ice": 0, "silicon": 0}
			var cells := {}
			var valid := true
			for deposit: Dictionary in colony["deposits"]:
				tally[deposit["resource"]] += 1
				var cell: int = deposit["grid_y"] * 32 + deposit["grid_x"]
				if cells.has(cell) or Terrain.is_pad(deposit["grid_x"], deposit["grid_y"]) \
						or not Terrain.is_buildable(body_id, colony["seed"], version, deposit["grid_x"], deposit["grid_y"]) \
						or deposit["remaining"] != 1000:
					valid = false
				cells[cell] = true
			t.ok(valid and tally == game.balance.planet(body_id)["deposit_counts"],
					"seed %d %s: 행성별 자원 분포대로 8곳, 각 1000, 건설 가능한 칸" % [world_seed, body_id])
			t.eq(Schema.validate_colony(colony), "", "seed %d %s: 기지 스키마 통과" % [world_seed, body_id])
	var mask: PackedByteArray = Terrain.buildable_mask(MOON, seed_a, version)
	var buildable := 0
	for flag: int in mask:
		buildable += flag
	t.ok(buildable > 600 and buildable < 1024, "달 구역: 건설 가능 칸이 대부분이지만 급경사 칸도 있다 (%d/1024)" % buildable)
	t.eq(Terrain.height_cm(MOON, seed_a, version, 256.0, 256.0), 0, "착륙장 중심은 평탄(높이 0)")
	t.eq(Terrain.cell_height_cm(MOON, seed_a, version, 15, 15), 0, "착륙장 칸은 평탄")


static func _power_and_mining(t: RefCounted) -> void:
	t.suite("colony — T06 전력과 채굴")
	var game: RefCounted = t.landed()
	t.eq(t.inventory(game, "metal"), 50, "하역 후 기지 금속 50")
	t.eq(t.inventory(game, "parts"), 20, "하역 후 기지 부품 20")
	var deposit: Dictionary = t.deposits_of(game, "ore")[0]
	var result: Dictionary = t.build_miner(game, deposit)
	t.ok(result["ok"], "광석 노드에 채굴기 건설")
	t.eq(t.inventory(game, "metal"), 40, "채굴기 비용 금속 10")
	t.eq(t.inventory(game, "parts"), 18, "채굴기 비용 부품 2")
	var miner_id: String = t.colony_of(game)["buildings"][0]["id"]
	game.router.step_ticks(5)
	t.eq(t.inventory(game, "ore"), 0, "발전소가 없으면 채굴기 정지")
	t.eq(t.deposits_of(game, "ore")[0]["remaining"], 1000, "매장량 그대로")
	t.eq(game.colony.evaluate(game.state(), MOON)["statuses"][miner_id], "NO_POWER", "정지 사유: 전력 부족")
	t.ok(t.build_free(game, "solar")["ok"], "태양광 발전기 건설")
	game.router.step_ticks(5)
	t.eq(t.inventory(game, "ore"), 10, "전력 공급 후 5 tick 에 광석 10")
	t.eq(t.deposits_of(game, "ore")[0]["remaining"], 990, "매장량 10 감소")
	var report: Dictionary = game.colony.evaluate(game.state(), MOON)
	t.eq(report["statuses"][miner_id], "", "채굴기 가동 중")
	t.eq(report["power_supply"], 10, "발전량 10")
	t.eq(report["power_used"], 3, "사용 전력 3")
	t.eq(report["rates"].get("ore"), 2, "광석 +2/tick")


static func _refining(t: RefCounted) -> void:
	t.suite("colony — T07 채굴기+정제기 10 tick")
	var game: RefCounted = t.landed()
	t.build_free(game, "solar")
	t.build_miner(game, t.deposits_of(game, "ore")[0])
	t.ok(t.build_free(game, "refiner")["ok"], "정제기 건설")
	var metal_before: int = t.inventory(game, "metal")
	t.eq(metal_before, 15, "건설 후 금속 15")
	game.router.step_ticks(10)
	t.eq(t.inventory(game, "metal") - metal_before, 10, "10 tick 뒤 금속 +10")
	t.eq(t.inventory(game, "ore"), 0, "캔 광석은 모두 정제")
	t.eq(t.deposits_of(game, "ore")[0]["remaining"], 980, "매장량 20 감소")
	t.eq(game.state()["research"], 0, "연구소 없이는 연구 0")


static func _rejections(t: RefCounted) -> void:
	t.suite("colony — T08 건설 거부")
	var game: RefCounted = t.landed()
	var ore: Dictionary = t.deposits_of(game, "ore")[0]
	var free: Vector2i = game.advisor.free_cell(t.colony_of(game))
	var before: Dictionary = game.router.snapshot()
	t.code(t.build(game, "solar", Vector2i(-1, 4)), "INVALID_PLACEMENT", "구역 밖(음수)")
	t.code(t.build(game, "solar", Vector2i(32, 4)), "INVALID_PLACEMENT", "구역 밖(32)")
	t.code(t.build(game, "solar", Vector2i(15, 16)), "INVALID_PLACEMENT", "착륙장 위")
	t.code(t.build(game, "solar", Vector2i(ore["grid_x"], ore["grid_y"])), "INVALID_PLACEMENT", "자원 노드 위에 채굴기 아닌 시설")
	t.code(t.build(game, "miner", free), "INVALID_PLACEMENT", "노드가 없는 칸에 채굴기")
	t.code(t.build(game, "castle", free), "INVALID_TARGET", "없는 시설 종류")
	t.code(game.dispatch({"type": "BUILD", "colony_id": MOON, "building_type": "solar", "grid_x": 1.5, "grid_y": 2}),
			"INVALID_PLACEMENT", "정수가 아닌 좌표")
	t.code(game.dispatch({"type": "BUILD", "colony_id": MOON, "building_type": "miner", "grid_x": ore["grid_x"],
			"grid_y": ore["grid_y"], "deposit_id": "d99"}), "INVALID_PLACEMENT", "칸과 맞지 않는 노드 ID")
	t.code(game.dispatch({"type": "BUILD", "colony_id": MARS, "building_type": "solar", "grid_x": free.x, "grid_y": free.y}),
			"INVALID_MODE", "다른 천체의 기지에는 건설 불가")
	var steep := _steep_cell(game)
	if steep.x >= 0:
		t.code(t.build(game, "solar", steep), "INVALID_PLACEMENT", "급경사 칸")
	t.code(t.build(game, "assembler", free), "LOCKED", "연구 전 부품 공장 잠김")
	t.code(t.build_miner(game, t.deposits_of(game, "ice")[0]), "LOCKED", "연구 전 얼음 채굴 잠김")
	t.eq(game.router.snapshot(), before, "거부된 건설은 상태를 바꾸지 않는다 (자원 유실 없음)")

	t.ok(t.build(game, "solar", free)["ok"], "빈 칸에 건설 성공")
	t.code(t.build(game, "storage", free), "INVALID_PLACEMENT", "이미 시설이 있는 칸")
	t.ok(t.build_miner(game, ore)["ok"], "노드에 채굴기 건설")
	t.code(t.build_miner(game, ore), "INVALID_PLACEMENT", "같은 노드에 두 번째 채굴기")

	t.suite("colony — T08 비용 부족")
	game = t.landed(360, MOON, false)
	before = game.router.snapshot()
	t.code(t.build_free(game, "solar"), "INSUFFICIENT_RESOURCE", "기지 재고가 비어 있으면 건설 불가")
	t.eq(game.router.snapshot(), before, "상태 불변")
	game.dispatch({"type": "TRANSFER", "colony_id": MOON, "resource": "metal", "amount": 9, "direction": "ship_to_colony"})
	game.dispatch({"type": "TRANSFER", "colony_id": MOON, "resource": "parts", "amount": 5, "direction": "ship_to_colony"})
	before = game.router.snapshot()
	t.code(t.build_free(game, "solar"), "INSUFFICIENT_RESOURCE", "금속 9로는 태양광(10) 불가")
	t.eq(game.router.snapshot(), before, "부분 차감 없음")
	game.dispatch({"type": "TRANSFER", "colony_id": MOON, "resource": "metal", "amount": 1, "direction": "ship_to_colony"})
	t.ok(t.build_free(game, "solar")["ok"], "금속 10이면 건설")
	t.eq(t.inventory(game, "metal"), 0, "금속 정확히 10 차감")
	t.eq(t.inventory(game, "parts"), 3, "부품 정확히 2 차감")

	t.suite("colony — T08 자원 이전 거부")
	game = t.landed(360, MOON, false)
	before = game.router.snapshot()
	var base := {"type": "TRANSFER", "colony_id": MOON, "resource": "metal", "amount": 5, "direction": "ship_to_colony"}
	t.code(game.dispatch(_with(base, {"amount": 51})), "INSUFFICIENT_RESOURCE", "우주선 재고보다 많이 이전")
	t.code(game.dispatch(_with(base, {"amount": 0})), "INVALID_TARGET", "0 이전")
	t.code(game.dispatch(_with(base, {"amount": -3})), "INVALID_TARGET", "음수 이전")
	t.code(game.dispatch(_with(base, {"amount": 2.5})), "INVALID_TARGET", "소수 이전")
	t.code(game.dispatch(_with(base, {"resource": "gold"})), "INVALID_TARGET", "없는 자원")
	t.code(game.dispatch(_with(base, {"direction": "sideways"})), "INVALID_TARGET", "잘못된 방향")
	t.code(game.dispatch(_with(base, {"colony_id": "sol.venus"})), "INVALID_MODE", "없는 기지")
	t.code(game.dispatch(_with(base, {"direction": "colony_to_ship"})), "INSUFFICIENT_RESOURCE", "기지에 없는 자원 회수")
	t.code(game.dispatch(_with(base, {"resource": "fuel"})), "INVALID_TARGET", "연료를 기지로 옮길 수 없음")
	t.eq(game.router.snapshot(), before, "거부된 이전은 상태를 바꾸지 않는다")
	t.patch(game, func(state: Dictionary) -> void:
		state["ship"]["cargo"]["ore"] = 130
	)
	t.ok(game.dispatch(_with(base, {"resource": "ore", "amount": 100}))["ok"], "기지 용량 100 까지 이전")
	before = game.router.snapshot()
	t.code(game.dispatch(_with(base, {"amount": 1})), "CAPACITY_EXCEEDED", "기지 저장 용량 초과")
	t.eq(game.router.snapshot(), before, "용량 초과 시 상태 불변")
	t.eq(Schema.total(game.state()["ship"]["cargo"]), 120, "우주선 화물 120")
	t.patch(game, func(state: Dictionary) -> void:
		state["ship"]["cargo"]["ore"] = 110
	)
	t.code(game.dispatch({"type": "TRANSFER", "colony_id": MOON, "resource": "ore", "amount": 1, "direction": "colony_to_ship"}),
			"CAPACITY_EXCEEDED", "우주선 화물 용량 200 초과")
	game.dispatch({"type": "TAKEOFF"})
	t.code(game.dispatch(base), "INVALID_MODE", "궤도에서는 자원 이전 불가")
	t.code(t.build_free(game, "solar"), "INVALID_MODE", "궤도에서는 건설 불가")


static func _storage(t: RefCounted) -> void:
	t.suite("colony — 창고와 저장 공간 부족")
	var game: RefCounted = t.landed()
	t.build_free(game, "solar")
	t.build_miner(game, t.deposits_of(game, "ore")[0])
	var used: int = Schema.total(t.colony_of(game)["inventory"])
	t.eq(used, 66, "건설 후 재고 66 (금속 30·얼음 20·부품 16)")
	game.router.step_ticks(200)
	var total: int = Schema.total(t.colony_of(game)["inventory"])
	t.eq(total, 100, "저장 용량 100 에서 채굴 정지 (넘치지 않음)")
	var miner_id: String = ""
	for building: Dictionary in t.colony_of(game)["buildings"]:
		if building["type"] == "miner":
			miner_id = building["id"]
	t.eq(game.colony.evaluate(game.state(), MOON)["statuses"][miner_id], "STORAGE_FULL", "정지 사유: 저장 공간 부족")
	var remaining: int = t.deposits_of(game, "ore")[0]["remaining"]
	game.router.step_ticks(10)
	t.eq(t.deposits_of(game, "ore")[0]["remaining"], remaining, "정지 중에는 매장량도 줄지 않는다 (부분 채굴 없음)")
	t.ok(t.build_free(game, "storage")["ok"], "창고 건설")
	t.eq(t.colony_of(game)["capacity"], 200, "저장 용량 +100")
	game.router.step_ticks(3)
	t.eq(t.deposits_of(game, "ore")[0]["remaining"], remaining - 6, "공간이 생기면 다시 채굴")

	t.suite("colony — 노드 잔량 부족")
	game = t.landed()
	t.build_free(game, "solar")
	t.build_miner(game, t.deposits_of(game, "ore")[0])
	var deposit_id: String = t.deposits_of(game, "ore")[0]["id"]
	t.patch(game, func(state: Dictionary) -> void:
		for deposit: Dictionary in state["colonies"][MOON]["deposits"]:
			if deposit["id"] == deposit_id:
				deposit["remaining"] = 3
	)
	game.router.step_ticks(1)
	t.eq(t.inventory(game, "ore"), 2, "첫 tick 에 2 채굴")
	game.router.step_ticks(1)
	t.eq(t.inventory(game, "ore"), 3, "잔량 1 만 남으면 1 만 채굴")
	game.router.step_ticks(5)
	t.eq(t.inventory(game, "ore"), 3, "고갈 후에는 채굴 없음")
	t.eq(t.deposits_of(game, "ore")[0]["remaining"], 0, "매장량 0 (음수 아님)")
	var miner: String = t.colony_of(game)["buildings"][1]["id"]
	t.eq(game.colony.evaluate(game.state(), MOON)["statuses"][miner], "DEPOSIT_EMPTY", "정지 사유: 노드 고갈")


static func _research(t: RefCounted) -> void:
	t.suite("colony — 연구소와 채굴 효율 해금")
	var game: RefCounted = t.landed()
	t.build_free(game, "solar")
	t.build_miner(game, t.deposits_of(game, "ore")[0])
	t.build_free(game, "refiner")
	t.ok(t.build_free(game, "lab")["ok"], "연구소 건설")
	t.eq(t.inventory(game, "metal"), 5, "건설 후 금속 5")
	game.router.step_ticks(19)
	t.eq(game.state()["research"], 0, "금속 비축분(25)이 찰 때까지 연구소 대기")
	t.eq(t.inventory(game, "metal"), 24, "금속이 건설용으로 쌓인다")
	var lab_id: String = t.colony_of(game)["buildings"][3]["id"]
	t.eq(game.colony.evaluate(game.state(), MOON)["statuses"][lab_id], "RESERVE", "대기 사유: 건설용 자재 비축")
	t.patch(game, func(state: Dictionary) -> void:
		state["colonies"][MOON]["inventory"]["metal"] = 60
	)
	game.router.step_ticks(19)
	t.eq(game.state()["research"], 19, "금속이 넉넉하면 tick 당 연구 1")
	t.eq(t.colony_of(game)["research"], 19, "기지별 연구 기여량 기록")
	t.eq(t.colony_of(game)["upgrades"], [], "연구 19: 해금 없음")
	var ore_before: int = t.deposits_of(game, "ore")[0]["remaining"]
	game.router.step_ticks(1)
	t.eq(game.state()["research"], 20, "연구 20 달성")
	t.eq(ore_before - t.deposits_of(game, "ore")[0]["remaining"], 2, "달성한 tick 까지는 채굴량 2")
	ore_before = t.deposits_of(game, "ore")[0]["remaining"]
	game.router.step_ticks(1)
	t.eq(ore_before - t.deposits_of(game, "ore")[0]["remaining"], 3, "다음 tick 부터 채굴량 3 (+1)")
	t.eq(t.colony_of(game)["upgrades"], ["mining_efficiency_1"], "기지에 해금 기록")
	var unlocked_logged := false
	for entry: Dictionary in game.state()["log"]:
		if entry["kind"] == "UPGRADE":
			unlocked_logged = true
	t.ok(unlocked_logged, "해금이 기록에 남는다")
	t.eq(game.balance.next_upgrade(20).get("id"), "advanced_industry", "다음 해금은 확장 산업")


static func _ordering(t: RefCounted) -> void:
	t.suite("colony — 처리 순서와 전력 배분")
	var game: RefCounted = t.landed()
	var ores: Array = t.deposits_of(game, "ore")
	# 일부러 정제기를 먼저, 채굴기를 나중에, 발전기를 마지막에 짓는다.
	t.build_free(game, "refiner")
	t.build_miner(game, ores[0])
	t.build_miner(game, ores[1])
	t.patch(game, func(state: Dictionary) -> void:
		state["colonies"][MOON]["inventory"]["metal"] = 40
	)
	t.build_free(game, "solar")
	var buildings: Array = t.colony_of(game)["buildings"]
	var refiner_id: String = buildings[0]["id"]
	var first_miner: String = buildings[1]["id"]
	var second_miner: String = buildings[2]["id"]
	var report: Dictionary = game.colony.evaluate(game.state(), MOON)
	t.eq(report["power_demand"], 10, "수요 10 = 채굴기 3 + 3, 정제기 4")
	t.eq(report["statuses"][first_miner], "", "채굴기는 배치 순서와 무관하게 정제기보다 먼저 전력을 받는다")
	t.eq(report["statuses"][second_miner], "", "두 번째 채굴기 가동")
	t.eq(report["statuses"][refiner_id], "", "같은 tick 에 캔 광석을 정제기가 바로 쓴다 (발전→채굴→정제)")
	game.router.step_ticks(1)
	t.eq(t.inventory(game, "ore"), 2, "광석 4 채굴, 2 정제")
	# 발전량 10 에 채굴기 3대(9) + 정제기(4): 정제기가 전력 부족으로 멈춘다.
	t.patch(game, func(state: Dictionary) -> void:
		state["colonies"][MOON]["inventory"]["metal"] = 40
	)
	t.build_miner(game, ores[2])
	report = game.colony.evaluate(game.state(), MOON)
	t.eq(report["statuses"][refiner_id], "NO_POWER", "전력이 모자라면 순서가 뒤인 정제기가 멈춘다")
	t.eq(report["power_used"], 9, "가동한 시설만 전력을 쓴다")
	t.eq(report["stopped"], {"NO_POWER": 1}, "정지 사유 집계")
	# 발전량을 줄여 채굴기 한 대만 돌 수 있게 하면 ID 가 작은 쪽이 돈다.
	var solar_id: String = buildings[3]["id"]
	t.patch(game, func(state: Dictionary) -> void:
		var kept: Array = []
		for building: Dictionary in state["colonies"][MOON]["buildings"]:
			if building["id"] != solar_id:
				kept.append(building)
		state["colonies"][MOON]["buildings"] = kept
	)
	report = game.colony.evaluate(game.state(), MOON)
	t.eq(report["statuses"][first_miner], "NO_POWER", "발전기가 없으면 모두 정지")
	t.eq(report["power_supply"], 0, "발전량 0")


static func _extended_industry(t: RefCounted) -> void:
	t.suite("colony — 확장 산업 (연구 해금 뒤)")
	var game: RefCounted = t.landed()
	t.patch(game, func(state: Dictionary) -> void:
		state["research"] = 200
		state["colonies"][MOON]["capacity"] = 400
		state["colonies"][MOON]["inventory"] = {"metal": 200, "parts": 40, "ice": 20}
	)
	t.build_free(game, "solar")
	t.build_free(game, "solar")
	t.ok(t.build_miner(game, t.deposits_of(game, "silicon")[0])["ok"], "확장 산업 해금 뒤 실리콘 채굴 가능")
	t.ok(t.build_miner(game, t.deposits_of(game, "ice")[0])["ok"], "확장 산업 해금 뒤 얼음 채굴 가능")
	t.ok(t.build_free(game, "assembler")["ok"], "부품 공장 건설")
	t.ok(t.build_free(game, "fuel_plant")["ok"], "연료 합성기 건설")
	var parts_before: int = t.inventory(game, "parts")
	var metal_before: int = t.inventory(game, "metal")
	game.router.step_ticks(4)
	t.eq(t.inventory(game, "parts") - parts_before, 4, "부품 +1/tick")
	t.eq(metal_before - t.inventory(game, "metal"), 8, "금속 -2/tick")
	t.eq(t.inventory(game, "silicon"), 4 * 3 - 4, "실리콘: 채굴 3(효율 +1) − 사용 1")
	t.eq(t.inventory(game, "fuel"), 4, "연료 +1/tick")
	t.eq(t.inventory(game, "ice"), 20 + 4 * 3 - 4 * 2, "얼음: 채굴 3 − 사용 2")
	t.eq(game.colony.evaluate(game.state(), MOON)["stage_name"], "채굴 캠프", "발전기와 채굴기가 있으면 채굴 캠프 단계")

	t.patch(game, func(state: Dictionary) -> void:
		state["ship"]["fuel"] = 97
		state["colonies"][MOON]["stars"] = 3
	)
	var transfer := {"type": "TRANSFER", "colony_id": MOON, "resource": "fuel", "amount": 3, "direction": "colony_to_ship"}
	t.ok(game.dispatch(transfer)["ok"], "기지 연료를 우주선에 주유")
	t.eq(game.state()["ship"]["fuel"], 100, "연료 100 (별 3개로 커진 탱크 가득)")
	t.code(game.dispatch(_with(transfer, {"amount": 1})), "CAPACITY_EXCEEDED", "연료 탱크 용량 초과")
	t.eq(t.inventory(game, "fuel"), 1, "거부 시 기지 연료 그대로")

	t.patch(game, func(state: Dictionary) -> void:
		state["colonies"][MOON]["inventory"]["parts"] = 30
		state["colonies"][MOON]["inventory"]["fuel"] = 40
	)
	var report: Dictionary = game.colony.evaluate(game.state(), MOON)
	t.eq(report["stopped"].get("STOCKED"), 2, "부품 30·연료 40 에 이르면 생산 대기")
	t.patch(game, func(state: Dictionary) -> void:
		state["colonies"][MOON]["inventory"]["parts"] = 0
		state["colonies"][MOON]["inventory"]["metal"] = 21
	)
	report = game.colony.evaluate(game.state(), MOON)
	t.eq(report["stopped"].get("RESERVE"), 1, "금속이 비축분 근처면 부품 공장 대기")


static func _evaluate(t: RefCounted) -> void:
	t.suite("colony — 현황 계산과 결정성")
	var game: RefCounted = t.landed()
	t.eq(game.colony.evaluate(game.state(), "sol.venus"), {"exists": false}, "없는 기지")
	t.eq(game.colony.evaluate(game.state(), MOON)["stage_name"], "첫 발자국", "시설이 없으면 첫 발자국")
	t.build_free(game, "solar")
	t.build_miner(game, t.deposits_of(game, "ore")[0])
	t.build_free(game, "refiner")
	t.build_free(game, "lab")
	t.patch(game, func(state: Dictionary) -> void:
		state["colonies"][MOON]["inventory"]["metal"] = 40
	)
	var before: Dictionary = game.router.snapshot()
	var report: Dictionary = game.colony.evaluate(game.state(), MOON)
	t.eq(game.router.snapshot(), before, "evaluate 는 상태를 바꾸지 않는다")
	t.eq(report["stage_name"], "탐험 기지", "채굴·정제·연구가 있으면 탐험 기지")
	t.eq(report["counts"], {"solar": 1, "miner": 1, "refiner": 1, "lab": 1}, "시설 수 집계")
	t.eq(report["research_rate"], 1, "연구 +1/tick 예측")
	game.router.step_ticks(1)
	var after: Dictionary = game.router.snapshot()
	var predicted := true
	for resource: String in ["ore", "metal"]:
		var delta: int = Schema.amount(after["colonies"][MOON]["inventory"], resource) \
				- Schema.amount(before["colonies"][MOON]["inventory"], resource)
		if delta != int(report["rates"].get(resource, 0)):
			predicted = false
	t.ok(predicted and after["research"] - before["research"] == 1, "예측한 증감이 실제 tick 결과와 같다")

	var first: RefCounted = t.landed(31337)
	var second: RefCounted = t.landed(31337)
	for game_instance: RefCounted in [first, second]:
		t.build_free(game_instance, "solar")
		t.build_miner(game_instance, t.deposits_of(game_instance, "ore")[0])
		t.build_free(game_instance, "refiner")
		t.build_free(game_instance, "lab")
		game_instance.router.step_ticks(300)
	t.eq(first.router.snapshot(), second.router.snapshot(), "같은 입력은 같은 결과 (300 tick)")
	var negative := false
	for resource: String in first.state()["colonies"][MOON]["inventory"]:
		if first.state()["colonies"][MOON]["inventory"][resource] < 0:
			negative = true
	t.ok(not negative, "음수 재고 없음")


static func _steep_cell(game: RefCounted) -> Vector2i:
	var colony: Dictionary = game.state()["colonies"][MOON]
	var mask: PackedByteArray = Terrain.buildable_mask(MOON, colony["seed"], colony["generator_version"])
	for cell: int in range(mask.size()):
		if mask[cell] == 0:
			return Vector2i(cell % 32, int(cell / 32))
	return Vector2i(-1, -1)


static func _with(base: Dictionary, changes: Dictionary) -> Dictionary:
	var merged: Dictionary = base.duplicate()
	for key: Variant in changes:
		merged[key] = changes[key]
	return merged


static func _planet_traits(t: RefCounted) -> void:
	t.suite("colony — 행성마다 다른 개성")
	var expected := {MOON: 10, MARS: 6, "sol.mercury": 20, "sol.venus": 5}
	for body_id: String in expected:
		var game: RefCounted = t.landed(360, body_id)
		t.ok(t.build_free(game, "solar", body_id)["ok"], "%s: 태양광 발전기 건설" % body_id)
		var report: Dictionary = game.colony.evaluate(game.state(), body_id)
		t.eq(report["power_supply"], expected[body_id], "%s: 발전기 1대 전력 %d (햇빛 %d%%)" % [body_id, expected[body_id], report["solar_percent"]])
		var planet: Dictionary = game.balance.planet(body_id)
		t.ok(str(planet["title"]).length() > 1 and str(planet["trait"]).length() > 5, "%s: 이름과 특징 설명이 있다" % body_id)
		var total := 0
		for resource: String in planet["deposit_counts"]:
			total += int(planet["deposit_counts"][resource])
		t.eq(total, 8, "%s: 자원 노드 합계 8" % body_id)
	t.eq(Session_planet("sol.jupiter", t)["solar_percent"], 100, "정해지지 않은 행성은 기본값")
	var catalog: RefCounted = t.session().catalog
	t.near(float(catalog.get_body(MOON)["surface_gravity_ms2"]), 1.624, 0.001, "달 표면 중력 = GM/R² (JPL 파생값)")
	t.near(float(catalog.get_body(MARS)["surface_gravity_ms2"]), 3.71, 0.001, "화성 표면 중력 (JPL)")
	t.eq(catalog.provenance(MOON, "surface_gravity_ms2").get("data_status"), "modelled", "중력은 파생값으로 표시")

	t.suite("colony — 원주민의 소원 (우정 배달)")
	var game: RefCounted = t.landed(360, MOON, false)
	var gift := {"type": "GIFT", "colony_id": MOON}
	var before: Dictionary = game.router.snapshot()
	t.code(game.dispatch(gift), "LOCKED", "친구가 되기 전에는 소원을 모른다")
	t.eq(game.router.snapshot(), before, "거부 후 상태 불변")
	game.dispatch({"type": "BEFRIEND", "colony_id": MOON, "native_id": 0})
	var research_before: int = game.state()["research"]
	var result: Dictionary = game.dispatch(gift)
	t.ok(result["ok"], "달토끼에게 얼음 10 선물")
	t.eq(game.state()["ship"]["cargo"]["ice"], 10, "우주선 얼음 20 → 10")
	t.eq(game.state()["ship"]["cargo"]["metal"], 60, "답례로 금속 +10")
	t.eq(game.state()["colonies"][MOON]["helped"], true, "소원 완료 기록")
	t.eq(game.state()["research"] - research_before, 10, "행성 이야기를 들려줘서 연구 +10")
	before = game.router.snapshot()
	t.code(game.dispatch(gift), "INVALID_TARGET", "소원은 한 번만")
	t.eq(game.router.snapshot(), before, "거부 후 상태 불변")
	for resource: String in ["metal", "parts"]:
		game.dispatch({"type": "TRANSFER", "colony_id": MOON, "resource": resource, "amount": 20, "direction": "ship_to_colony"})
	t.build_free(game, "solar")
	t.build_miner(game, t.deposits_of(game, "ore")[0])
	game.router.step_ticks(4)
	t.eq(t.inventory(game, "ore"), 12, "소원을 들어준 행성은 원주민이 도와 채굴 +1 (4 tick 에 12)")

	game = t.landed(360, MARS, false)
	game.dispatch({"type": "BEFRIEND", "colony_id": MARS, "native_id": 1})
	t.patch(game, func(state: Dictionary) -> void:
		state["ship"]["cargo"]["metal"] = 5
		state["colonies"][MARS]["inventory"]["metal"] = 8
	)
	before = game.router.snapshot()
	t.code(game.dispatch({"type": "GIFT", "colony_id": MARS}), "INSUFFICIENT_RESOURCE", "금속 13 으로는 20 을 선물할 수 없다")
	t.eq(game.router.snapshot(), before, "거부 후 상태 불변 (부분 차감 없음)")
	t.patch(game, func(state: Dictionary) -> void:
		state["colonies"][MARS]["inventory"]["metal"] = 30
	)
	t.ok(game.dispatch({"type": "GIFT", "colony_id": MARS})["ok"], "우주선과 기지의 금속을 합쳐 선물")
	t.eq(game.state()["ship"]["cargo"]["metal"], 0, "우주선 것을 먼저 쓴다")
	t.eq(t.inventory(game, "metal", MARS), 15, "모자란 만큼만 기지에서")
	t.eq(game.state()["ship"]["cargo"]["ice"], 30, "화성의 답례: 얼음 +10")
	game.dispatch({"type": "TAKEOFF"})
	t.code(game.dispatch({"type": "GIFT", "colony_id": MARS}), "INVALID_MODE", "궤도에서는 선물할 수 없다")

	t.suite("colony — 숨은 보물 찾기")
	game = t.landed()
	var colony: Dictionary = t.colony_of(game)
	var spots: Array = Terrain.treasure_spots(MOON, colony["seed"], colony["generator_version"], 8, 60, 460)
	t.eq(spots.size(), 8, "보물 자리 8곳")
	t.eq(Terrain.treasure_spots(MOON, colony["seed"], colony["generator_version"], 8, 60, 460), spots, "보물 자리는 seed 로 재현")
	var inside := true
	for spot: Vector2i in spots:
		if spot.x < 60 or spot.x > 460 or spot.y < 0 or spot.y >= 3600:
			inside = false
	t.ok(inside, "보물은 착륙장에서 60~460 m, 방향 0~360°")
	research_before = game.state()["research"]
	t.ok(game.dispatch({"type": "COLLECT", "colony_id": MOON, "item_id": 3})["ok"], "보물 줍기")
	t.eq(t.colony_of(game)["found"], [3], "찾은 보물 기록")
	t.eq(game.state()["research"] - research_before, 2, "연구 +2")
	before = game.router.snapshot()
	t.code(game.dispatch({"type": "COLLECT", "colony_id": MOON, "item_id": 3}), "INVALID_TARGET", "같은 보물은 한 번만")
	t.code(game.dispatch({"type": "COLLECT", "colony_id": MOON, "item_id": 8}), "INVALID_TARGET", "없는 보물")
	t.code(game.dispatch({"type": "COLLECT", "colony_id": MOON, "item_id": -1}), "INVALID_TARGET", "음수 번호")
	t.eq(game.router.snapshot(), before, "거부 후 상태 불변")


static func _native_homes(t: RefCounted) -> void:
	t.suite("colony — 원주민의 집 자리는 지키기")
	var game: RefCounted = t.landed()
	var colony: Dictionary = t.colony_of(game)
	var homes: Dictionary = Terrain.native_cells(MOON, colony["seed"], colony["generator_version"], 5, colony["deposits"])
	t.eq(homes.size(), 5, "원주민의 집 5채")
	var home: int = homes.keys()[0]
	var before: Dictionary = game.router.snapshot()
	t.code(t.build(game, "storage", Vector2i(home % 32, int(home / 32))), "INVALID_PLACEMENT", "원주민의 집 자리에는 지을 수 없다")
	t.eq(game.router.snapshot(), before, "거부 후 상태 불변")
	var safe := true
	for _index: int in range(12):
		var cell: Vector2i = game.advisor.free_cell(t.colony_of(game))
		if homes.has(cell.y * 32 + cell.x) or not t.build(game, "storage", cell)["ok"]:
			safe = false
		t.patch(game, func(state: Dictionary) -> void:
			state["colonies"][MOON]["inventory"]["metal"] = 40
		)
	t.ok(safe, "도우미가 고르는 빈자리는 원주민의 집을 피한다 (12번 연속 건설)")


static func _exchange(t: RefCounted) -> void:
	t.suite("colony — 문화교류: 별을 받으면 연료가 차고 탱크가 커진다")
	var game: RefCounted = t.landed(360, MOON, false)
	t.patch(game, func(state: Dictionary) -> void:
		state["ship"]["fuel"] = 15
	)
	var play := {"type": "EXCHANGE", "colony_id": MOON, "stars": 3}
	var before: Dictionary = game.router.snapshot()
	t.code(game.dispatch(play), "LOCKED", "친구가 되기 전에는 문화교류를 할 수 없다")
	t.eq(game.router.snapshot(), before, "거부 후 상태 불변")
	game.dispatch({"type": "BEFRIEND", "colony_id": MOON, "native_id": 0})
	t.eq(game.balance.fuel_capacity_for(game.state()), 40, "처음 연료 탱크 40")
	t.ok(game.dispatch({"type": "EXCHANGE", "colony_id": MOON, "stars": 0})["ok"], "별 0개: 다시 도전 가능")
	t.eq(game.state()["ship"]["fuel"], 15, "별 0개는 연료 변화 없음")
	t.eq(game.colony.exchange_wait(game.state(), MOON), 0, "별 0개는 쉬는 시간 없음")
	t.ok(game.dispatch({"type": "EXCHANGE", "colony_id": MOON, "stars": 2})["ok"], "별 2개")
	t.eq(game.state()["ship"]["fuel"], 45, "연료 +30 (별 1개당 15)")
	t.eq(game.balance.fuel_capacity_for(game.state()), 80, "탱크 40 → 80 (별 1개당 +20)")
	t.eq(t.colony_of(game)["stars"], 2, "행성별 최고 별 기록")
	before = game.router.snapshot()
	t.code(game.dispatch(play), "LOCKED", "쉬는 시간에는 다시 할 수 없다")
	t.eq(game.router.snapshot(), before, "거부 후 상태 불변")
	t.eq(game.colony.exchange_wait(game.state(), MOON), 60, "쉬는 시간 60 tick")
	game.router.step_ticks(60)
	t.ok(game.dispatch(play)["ok"], "쉬는 시간이 지나면 다시 가능 (별 3개)")
	t.eq(game.balance.fuel_capacity_for(game.state()), 100, "최고 기록이 오르면 탱크 100")
	t.eq(game.state()["ship"]["fuel"], 90, "연료 +45")
	game.router.step_ticks(60)
	game.dispatch({"type": "EXCHANGE", "colony_id": MOON, "stars": 1})
	t.eq(t.colony_of(game)["stars"], 3, "낮은 점수로 최고 기록이 내려가지 않는다")
	t.eq(game.state()["ship"]["fuel"], 100, "연료는 탱크 용량까지만 찬다")
	t.code(game.dispatch({"type": "EXCHANGE", "colony_id": MOON, "stars": 4}), "INVALID_TARGET", "별 4개는 없다")
	t.code(game.dispatch({"type": "EXCHANGE", "colony_id": MOON, "stars": "많이"}), "INVALID_TARGET", "잘못된 값")
	for body_id: String in [MOON, MARS, "sol.mercury", "sol.venus"]:
		var game_info: Dictionary = game.balance.planet(body_id).get("exchange", {})
		t.ok(game_info.get("mode") in ["rhythm", "memory"] and str(game_info.get("name", "")).length() > 3,
				"%s: 행성마다 다른 문화교류 놀이 (%s)" % [body_id, game_info.get("name", "")])


static func Session_planet(body_id: String, t: RefCounted) -> Dictionary:
	return t.session().balance.planet(body_id)
