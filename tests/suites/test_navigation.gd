extends RefCounted
## 항법: 이동·연료·도착·착륙·이륙·보급 (T03, T04).

const Schema := preload("res://src/contracts/schema.gd")


static func run(t: RefCounted) -> void:
	_travel(t)
	_landing(t)
	_fuel(t)
	_restore(t)


static func _travel(t: RefCounted) -> void:
	t.suite("navigation — T03 달 이동과 연료")
	var game: RefCounted = t.session()
	var quote: Dictionary = game.navigation.quote(game.state(), Schema.MOON)
	t.ok(quote["ok"] and quote["fuel"] == 5 and quote["ticks"] == 20, "달까지 연료 5, 20 tick 견적")
	var result: Dictionary = game.dispatch({"type": "TRAVEL", "body_id": Schema.MOON})
	t.ok(result["ok"], "달로 출발")
	var ship: Dictionary = game.state()["ship"]
	t.eq(ship["fuel"], 95, "연료 5 감소")
	t.eq(ship["mode"], "FLIGHT", "비행 상태")
	t.eq(ship["destination_id"], Schema.MOON, "목적지 = 달")
	t.eq(ship["origin_id"], Schema.EARTH, "출발지 = 지구")
	t.eq(ship["travel_ticks_remaining"], 20, "남은 시간 20 tick")
	t.eq(ship["body_id"], Schema.EARTH, "도착 전까지 소속 천체는 지구")
	t.code(game.dispatch({"type": "TRAVEL", "body_id": Schema.MARS}), "INVALID_MODE", "비행 중 재출발 거부")
	t.eq(game.state()["ship"]["fuel"], 95, "거부된 명령은 연료를 쓰지 않는다")
	game.router.step_ticks(19)
	t.eq(game.state()["ship"]["mode"], "FLIGHT", "19 tick 뒤에도 비행 중")
	game.router.step_ticks(1)
	ship = game.state()["ship"]
	t.eq(ship["mode"], "ORBIT", "20 tick 뒤 궤도 도착")
	t.eq(ship["body_id"], Schema.MOON, "달 궤도")
	t.eq(ship["destination_id"], null, "목적지 비움")
	t.eq(ship["travel_ticks_remaining"], 0, "남은 시간 0")
	t.ok(Schema.MOON in game.state()["discovered"], "달이 탐사 목록에 추가")
	t.eq(game.state()["ship"]["fuel"], 95, "연료는 출발 때 한 번만 차감")

	t.suite("navigation — 목적지 검사")
	t.code(game.dispatch({"type": "TRAVEL", "body_id": Schema.MOON}), "INVALID_TARGET", "현재 위치로는 이동 불가")
	t.code(game.dispatch({"type": "TRAVEL", "body_id": "sol.jupiter"}), "INVALID_TARGET", "목성은 지도 탐색만 가능")
	t.code(game.dispatch({"type": "TRAVEL", "body_id": "nearby.sirius"}), "INVALID_TARGET", "인근 항성으로는 이동 불가")
	t.code(game.dispatch({"type": "TRAVEL", "body_id": "sol.nowhere"}), "INVALID_TARGET", "없는 천체 거부")
	t.code(game.dispatch({"type": "TRAVEL"}), "INVALID_TARGET", "목적지 없는 명령 거부")
	t.code(game.dispatch({"type": "TRAVEL", "body_id": 42}), "INVALID_TARGET", "문자열이 아닌 목적지 거부")
	result = game.dispatch({"type": "TRAVEL", "body_id": Schema.MARS})
	t.ok(result["ok"], "달에서 화성으로 출발")
	t.eq(game.state()["ship"]["fuel"], 75, "화성까지 연료 20")
	t.eq(game.state()["ship"]["travel_ticks_remaining"], 60, "화성까지 60 tick")
	game.router.step_ticks(60)
	t.eq(game.state()["ship"]["body_id"], Schema.MARS, "화성 궤도 도착")

	t.suite("navigation — 목적지 지정")
	t.ok(game.dispatch({"type": "SET_TARGET", "body_id": "sol.saturn"})["ok"], "지도에서 토성을 목표로 지정")
	t.eq(game.state()["ship"]["target_id"], "sol.saturn", "목표 저장")
	t.code(game.dispatch({"type": "SET_TARGET", "body_id": "x"}), "INVALID_TARGET", "없는 목표 거부")
	t.ok(game.dispatch({"type": "SET_TARGET", "body_id": null})["ok"], "목표 해제")
	t.eq(game.state()["ship"]["target_id"], null, "목표 비움")


static func _landing(t: RefCounted) -> void:
	t.suite("navigation — T04 착륙과 이륙")
	var game: RefCounted = t.session()
	t.code(game.dispatch({"type": "LAND", "body_id": Schema.MOON}), "NOT_ARRIVED", "지구 궤도에서 달 착륙 거부")
	t.code(game.dispatch({"type": "LAND", "body_id": "sol.jupiter"}), "NOT_LANDABLE", "가스 행성 착륙 거부")
	t.code(game.dispatch({"type": "LAND", "body_id": "sol"}), "NOT_LANDABLE", "태양 착륙 거부")
	t.code(game.dispatch({"type": "LAND", "body_id": Schema.EARTH}), "NOT_LANDABLE", "MVP 에서 지구 착륙 불가")
	t.code(game.dispatch({"type": "LAND", "body_id": "sol.unknown"}), "INVALID_TARGET", "없는 천체 착륙 거부")
	t.code(game.dispatch({"type": "TAKEOFF"}), "INVALID_MODE", "궤도에서 이륙 거부")
	var before: Dictionary = game.router.snapshot()
	game.dispatch({"type": "TRAVEL", "body_id": Schema.MOON})
	game.router.step_ticks(10)
	t.code(game.dispatch({"type": "LAND", "body_id": Schema.MOON}), "NOT_ARRIVED", "비행 중 착륙 거부")
	game.router.step_ticks(10)
	var result: Dictionary = game.dispatch({"type": "LAND", "body_id": Schema.MOON})
	t.ok(result["ok"], "달 착륙 성공")
	t.eq(game.state()["ship"]["mode"], "SURFACE", "표면 상태")
	t.ok(game.state()["colonies"].has(Schema.MOON), "첫 착륙 때 기지 터 생성")
	t.code(game.dispatch({"type": "LAND", "body_id": Schema.MOON}), "INVALID_MODE", "이미 착륙한 상태에서 재착륙 거부")
	t.code(game.dispatch({"type": "TRAVEL", "body_id": Schema.MARS}), "INVALID_MODE", "표면에서 바로 이동 거부")
	var colony_before: Dictionary = game.state()["colonies"][Schema.MOON].duplicate(true)
	t.ok(game.dispatch({"type": "TAKEOFF"})["ok"], "달 이륙 성공")
	t.eq(game.state()["ship"]["mode"], "ORBIT", "궤도 상태")
	t.eq(game.state()["ship"]["body_id"], Schema.MOON, "달 궤도에 머문다")
	game.dispatch({"type": "LAND", "body_id": Schema.MOON})
	t.eq(game.state()["colonies"][Schema.MOON], colony_before, "다시 착륙해도 기존 기지는 그대로")
	game.dispatch({"type": "TAKEOFF"})
	t.arrive(game, Schema.MARS)
	t.ok(game.dispatch({"type": "LAND", "body_id": Schema.MARS})["ok"], "화성 착륙 성공")
	t.eq(game.state()["colonies"].size(), 2, "천체마다 기지 하나")
	t.ok(game.dispatch({"type": "TAKEOFF"})["ok"], "화성 이륙 성공")
	t.ok(before["colonies"].is_empty(), "이전 스냅샷은 영향을 받지 않는다")


static func _fuel(t: RefCounted) -> void:
	t.suite("navigation — T03 연료 부족·비상 귀환·보급")
	var game: RefCounted = t.session()
	t.patch(game, func(state: Dictionary) -> void: state["ship"]["fuel"] = 4)
	var before: Dictionary = game.router.snapshot()
	t.code(game.dispatch({"type": "TRAVEL", "body_id": Schema.MOON}), "INSUFFICIENT_FUEL", "연료 4로 달 이동 거부")
	t.eq(game.router.snapshot(), before, "거부 후 상태 완전 불변")
	t.code(game.dispatch({"type": "TRAVEL", "body_id": Schema.MARS}), "INSUFFICIENT_FUEL", "연료 4로 화성 이동 거부")
	t.eq(game.router.snapshot(), before, "거부 후 상태 완전 불변 (화성)")

	var result: Dictionary = game.dispatch({"type": "RESUPPLY"})
	t.ok(result["ok"], "지구 궤도 보급 성공")
	t.eq(game.state()["ship"]["fuel"], 100, "연료 100 으로 보충")
	t.patch(game, func(state: Dictionary) -> void:
		state["ship"]["cargo"]["metal"] = 3
		state["ship"]["cargo"]["parts"] = 0
		state["ship"]["cargo"]["ore"] = 150
	)
	game.dispatch({"type": "RESUPPLY"})
	var cargo: Dictionary = game.state()["ship"]["cargo"]
	t.eq(cargo["parts"], 20, "부품을 20까지 보충 (화물칸 여유 27)")
	t.eq(cargo["metal"], 10, "금속은 남은 화물칸만큼만 보충")
	t.eq(Schema.total(cargo), 200, "화물 용량 200 을 넘지 않는다")
	t.arrive(game, Schema.MOON)
	t.code(game.dispatch({"type": "RESUPPLY"}), "INVALID_MODE", "달 궤도에서는 보급 불가")

	t.patch(game, func(state: Dictionary) -> void: state["ship"]["fuel"] = 2)
	t.code(game.dispatch({"type": "TRAVEL", "body_id": Schema.MARS}), "INSUFFICIENT_FUEL", "연료 2로 화성 이동 거부")
	var quote: Dictionary = game.navigation.quote(game.state(), Schema.EARTH)
	t.ok(quote["ok"] and quote["emergency"] and quote["ticks"] == 60, "지구로는 비상 저속 귀환 가능 (3배 시간)")
	t.ok(game.dispatch({"type": "TRAVEL", "body_id": Schema.EARTH})["ok"], "비상 귀환 출발")
	t.eq(game.state()["ship"]["fuel"], 0, "남은 연료를 모두 사용")
	game.router.step_ticks(60)
	t.eq(game.state()["ship"]["body_id"], Schema.EARTH, "지구 궤도 도착 — 막히지 않는다")
	game.dispatch({"type": "RESUPPLY"})
	t.eq(game.state()["ship"]["fuel"], 100, "보급 후 다시 출발 가능")

	t.suite("navigation — 초기 연료로 MVP 왕복")
	game = t.session()
	t.arrive(game, Schema.MOON)
	t.arrive(game, Schema.MARS)
	t.arrive(game, Schema.MOON)
	t.arrive(game, Schema.EARTH)
	t.eq(game.state()["ship"]["fuel"], 50, "지구→달→화성→달→지구 후 연료 50")


static func _restore(t: RefCounted) -> void:
	t.suite("navigation — 비행 중 저장·복원")
	var game: RefCounted = t.session()
	game.dispatch({"type": "TRAVEL", "body_id": Schema.MARS})
	game.router.step_ticks(23)
	game.save_store.delete_all()
	game.save_game()
	var other: RefCounted = t.session(5)
	t.ok(other.load_game()["ok"], "비행 중 저장을 불러온다")
	var ship: Dictionary = other.state()["ship"]
	t.eq(ship["mode"], "FLIGHT", "비행 상태 복원")
	t.eq(ship["travel_ticks_remaining"], 37, "남은 시간 복원")
	t.eq(ship["destination_id"], Schema.MARS, "목적지 복원")
	other.router.step_ticks(37)
	t.eq(other.state()["ship"]["body_id"], Schema.MARS, "복원 후 이어서 도착")
	game.save_store.delete_all()
