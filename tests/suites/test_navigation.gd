extends RefCounted
## 항법: 이동·연료·도착·착륙·이륙·보급 (T03, T04).

const Schema := preload("res://src/contracts/schema.gd")


static func run(t: RefCounted) -> void:
	_travel(t)
	_landing(t)
	_fuel(t)
	_postage(t)
	_restore(t)


static func _travel(t: RefCounted) -> void:
	t.suite("navigation — T03 달 이동과 연료")
	var game: RefCounted = t.session()
	var quote: Dictionary = game.navigation.quote(game.state(), Schema.MOON)
	t.ok(quote["ok"] and quote["fuel"] == 5 and quote["ticks"] == 12, "달까지 우표값 5, 12 tick")
	var result: Dictionary = game.dispatch({"type": "TRAVEL", "body_id": Schema.MOON})
	t.ok(result["ok"], "달로 출발")
	var ship: Dictionary = game.state()["ship"]
	t.eq(ship["fuel"], 95, "연료 5 감소")
	t.eq(ship["mode"], "FLIGHT", "비행 상태")
	t.eq(ship["destination_id"], Schema.MOON, "목적지 = 달")
	t.eq(ship["origin_id"], Schema.EARTH, "출발지 = 지구")
	t.eq(ship["travel_ticks_remaining"], 12, "남은 시간 12 tick")
	t.eq(ship["body_id"], Schema.EARTH, "도착 전까지 소속 천체는 지구")
	t.code(game.dispatch({"type": "TRAVEL", "body_id": Schema.MARS}), "INVALID_MODE", "비행 중 재출발 거부")
	t.eq(game.state()["ship"]["fuel"], 95, "거부된 명령은 연료를 쓰지 않는다")
	game.router.step_ticks(11)
	t.eq(game.state()["ship"]["mode"], "FLIGHT", "11 tick 뒤에도 비행 중")
	game.router.step_ticks(1)
	ship = game.state()["ship"]
	t.eq(ship["mode"], "ORBIT", "12 tick 뒤 궤도 도착")
	t.eq(ship["body_id"], Schema.MOON, "달 궤도")
	t.eq(ship["destination_id"], null, "목적지 비움")
	t.eq(ship["travel_ticks_remaining"], 0, "남은 시간 0")
	t.ok(Schema.MOON in game.state()["discovered"], "달이 탐사 목록에 추가")
	t.eq(game.state()["ship"]["fuel"], 95, "연료는 출발 때 한 번만 차감")

	t.suite("navigation — 목적지 검사")
	t.code(game.dispatch({"type": "TRAVEL", "body_id": Schema.MOON}), "INVALID_TARGET", "현재 위치로는 이동 불가")
	var far: Dictionary = game.navigation.quote(game.state(), "sol.jupiter")
	t.ok(far["ok"] and far["fuel"] == 45 and far["ticks"] == 30, "달→목성: 우표값 45, 30 tick")
	t.eq(game.balance.route(Schema.MOON, "sol.pluto")["fuel"], 105, "달→명왕성: 우표값 105 (먼 곳일수록 많이 든다)")
	t.code(game.navigation.quote(game.state(), "sol.pluto"), "INSUFFICIENT_FUEL", "연료 95 로는 명왕성까지 갈 수 없다")
	t.eq(game.navigation.quote(game.state(), "sol.venus")["fuel"], 20, "달→금성: 우표값 20")
	t.eq(game.balance.route("sol.jupiter.io", "sol.jupiter.europa")["fuel"], 5, "이오→유로파: 이웃 달끼리는 5")
	t.eq(game.balance.route("sol.saturn", "sol.saturn.titan")["ticks"], 12, "토성→타이탄: 가까워서 12 tick")
	t.eq(game.balance.route(Schema.EARTH, "proxima.b", "dalgrak")["fuel"], 126, "달그락은 우표값을 열에 아홉만 낸다")
	t.code(game.dispatch({"type": "TRAVEL", "body_id": "kepler16"}), "INVALID_TARGET", "우체국 길이 없는 별로는 이동 불가")
	t.ok(str(game.navigation.quote(game.state(), "sol.pluto")["message"]).contains("40까지만"), "탱크가 작아서 못 가는 곳은 그렇게 알려 준다")
	t.code(game.dispatch({"type": "TRAVEL", "body_id": "sol.nowhere"}), "INVALID_TARGET", "없는 천체 거부")
	t.code(game.dispatch({"type": "TRAVEL"}), "INVALID_TARGET", "목적지 없는 명령 거부")
	t.code(game.dispatch({"type": "TRAVEL", "body_id": 42}), "INVALID_TARGET", "문자열이 아닌 목적지 거부")
	result = game.dispatch({"type": "TRAVEL", "body_id": Schema.MARS})
	t.ok(result["ok"], "달에서 화성으로 출발")
	t.eq(game.state()["ship"]["fuel"], 80, "화성까지 연료 15")
	t.eq(game.state()["ship"]["travel_ticks_remaining"], 24, "화성까지 24 tick")
	game.router.step_ticks(24)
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
	var galaxy: Dictionary = game.dispatch({"type": "LAND", "body_id": "andromeda"})
	t.code(galaxy, "NOT_LANDABLE", "은하 착륙 거부")
	t.ok(str(galaxy["message"]).contains("은하 전체"), "왜 못 내리는지 알려 준다")
	t.code(game.dispatch({"type": "LAND", "body_id": "kepler16.b"}), "NOT_ARRIVED", "외계행성도 먼저 날아가야 내린다")
	t.code(game.dispatch({"type": "LAND", "body_id": "sol"}), "NOT_LANDABLE", "태양 착륙 거부")
	t.ok(str(game.dispatch({"type": "LAND", "body_id": "gaiabh1"})["message"]).contains("새총"), "블랙홀은 새총 이야기로 안내")
	t.ok(game.dispatch({"type": "LAND", "body_id": Schema.EARTH})["ok"], "지구 우체국 앞마당에 내린다")
	t.ok(game.dispatch({"type": "TAKEOFF"})["ok"], "지구에서 다시 떠난다")
	t.code(game.dispatch({"type": "LAND", "body_id": "sol.unknown"}), "INVALID_TARGET", "없는 천체 착륙 거부")
	t.code(game.dispatch({"type": "TAKEOFF"}), "INVALID_MODE", "궤도에서 이륙 거부")
	var before: Dictionary = game.router.snapshot()
	var kept: Dictionary = before.duplicate(true)
	game.dispatch({"type": "TRAVEL", "body_id": Schema.MOON})
	game.router.step_ticks(6)
	t.code(game.dispatch({"type": "LAND", "body_id": Schema.MOON}), "NOT_ARRIVED", "비행 중 착륙 거부")
	game.router.step_ticks(6)
	var result: Dictionary = game.dispatch({"type": "LAND", "body_id": Schema.MOON})
	t.ok(result["ok"], "달 착륙 성공")
	t.eq(game.state()["ship"]["mode"], "SURFACE", "표면 상태")
	t.ok(game.state()["colonies"].has(Schema.MOON), "첫 착륙 때 기지 터 생성")
	t.code(game.dispatch({"type": "LAND", "body_id": Schema.MOON}), "INVALID_MODE", "이미 착륙한 상태에서 재착륙 거부")
	var colony_before: Dictionary = game.state()["colonies"][Schema.MOON].duplicate(true)
	t.ok(game.dispatch({"type": "TAKEOFF"})["ok"], "달 이륙 성공")
	t.eq(game.state()["ship"]["mode"], "ORBIT", "궤도 상태")
	t.eq(game.state()["ship"]["body_id"], Schema.MOON, "달 궤도에 머문다")
	game.dispatch({"type": "LAND", "body_id": Schema.MOON})
	t.eq(game.state()["colonies"][Schema.MOON], colony_before, "다시 착륙해도 기존 기지는 그대로")
	game.dispatch({"type": "TAKEOFF"})
	t.arrive(game, Schema.MARS)
	t.ok(game.dispatch({"type": "LAND", "body_id": Schema.MARS})["ok"], "화성 착륙 성공")
	t.eq(game.state()["colonies"].size(), 3, "내려 본 곳마다 기지 터 하나 (지구·달·화성)")
	t.ok(game.dispatch({"type": "TRAVEL", "body_id": Schema.MOON})["ok"], "표면에서 지도로 바로 떠나면 이륙까지 함께 한다")
	game.router.step_ticks(int(game.state()["ship"]["travel_ticks_remaining"]))
	t.eq(game.state()["ship"]["body_id"], Schema.MOON, "달에 도착")
	t.arrive(game, Schema.MARS)
	game.dispatch({"type": "LAND", "body_id": Schema.MARS})
	t.ok(game.dispatch({"type": "TAKEOFF"})["ok"], "화성 이륙 성공")
	t.eq(before, kept, "이전 스냅샷은 영향을 받지 않는다")
	t.arrive(game, "sol.jupiter")
	t.eq(game.state()["ship"]["body_id"], "sol.jupiter", "목성에 도착")
	t.ok(game.dispatch({"type": "LAND", "body_id": "sol.jupiter"})["ok"], "구름 위에 띄운 놀이동산에 내린다")
	t.eq(game.state()["ship"]["mode"], "SURFACE", "목성에 내려 있다")
	t.eq(game.state()["colonies"]["sol.jupiter"]["deposits"].size(), 0, "구름 위에는 캐낼 자원이 없다")
	game = t.session()
	t.arrive(game, "sol.venus")
	t.ok(game.dispatch({"type": "LAND", "body_id": "sol.venus"})["ok"], "암석 행성 금성에 착륙")
	t.eq(game.state()["colonies"]["sol.venus"]["deposits"].size(), 8, "금성에도 자원 노드 8곳")
	game.dispatch({"type": "TAKEOFF"})
	t.arrive(game, "sol.mercury")
	t.ok(game.dispatch({"type": "LAND", "body_id": "sol.mercury"})["ok"], "암석 행성 수성에 착륙")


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
	t.eq(game.state()["ship"]["fuel"], 20, "지구 보급은 연료 20 까지만 (나머지는 이웃과 친해져서)")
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
	t.ok(quote["ok"] and quote["emergency"] and quote["ticks"] == 36, "지구로는 우표값 없이 천천히 돌아갈 수 있다 (3배 시간)")
	t.ok(game.dispatch({"type": "TRAVEL", "body_id": Schema.EARTH})["ok"], "비상 귀환 출발")
	t.eq(game.state()["ship"]["fuel"], 2, "천천히 돌아갈 때는 연료를 받지 않는다")
	game.router.step_ticks(36)
	t.eq(game.state()["ship"]["body_id"], Schema.EARTH, "지구 궤도 도착 — 막히지 않는다")
	game.dispatch({"type": "RESUPPLY"})
	t.eq(game.state()["ship"]["fuel"], 20, "보급 후 달까지 다시 출발 가능")

	t.suite("navigation — 초기 연료로 MVP 왕복")
	game = t.session()
	t.arrive(game, Schema.MOON)
	t.arrive(game, Schema.MARS)
	t.arrive(game, Schema.MOON)
	t.arrive(game, Schema.EARTH)
	t.eq(game.state()["ship"]["fuel"], 70, "지구→달→화성→달→지구 후 연료 70 (5+15+5+5)")

	t.suite("navigation — 지구에 내리면 짐이 저절로 찬다")
	game = t.session(360, false)
	t.patch(game, func(state: Dictionary) -> void:
		state["ship"]["fuel"] = 3
		state["ship"]["cargo"]["parts"] = 0
	)
	var landed: Dictionary = game.dispatch({"type": "LAND", "body_id": Schema.EARTH})
	t.ok(landed["ok"] and game.state()["ship"]["fuel"] == 20 and game.state()["ship"]["cargo"]["parts"] == 20, "연료 20, 부품 20 으로 채운다")
	t.ok(str(landed["message"]).contains("부품 +20"), "무엇을 채웠는지 말해 준다")


static func _postage(t: RefCounted) -> void:
	t.suite("navigation — 우체국의 우표 도움")
	var game: RefCounted = t.session(360, false)
	t.teleport(game, Schema.MOON)
	t.patch(game, func(state: Dictionary) -> void: state["mail"] = 1)          # 다음 편지는 화성으로 간다
	t.fuel(game, 3)
	var full: int = game.balance.route(Schema.MOON, Schema.MARS)["fuel"]
	var quote: Dictionary = game.navigation.quote(game.state(), Schema.MARS)
	t.ok(not quote["ok"] and str(quote["tip"]).contains("놀이 한 판을 하고, 새 이웃"), "아무것도 안 했으면 놀이와 새 이웃과의 인사를 권한다")
	game.dispatch({"type": "GREET", "place_id": Schema.MOON, "neighbour_id": 0})
	game.dispatch({"type": "PLAY", "place_id": Schema.MOON, "stars": 0})
	t.fuel(game, 3)
	quote = game.navigation.quote(game.state(), Schema.MARS)
	t.ok(not quote["ok"] and str(quote["tip"]).contains("아직 인사하지 않은 이웃에게"), "별을 하나도 못 딴 놀이도 놀이다. 이제 무엇을 하면 되는지 콕 집어 말한다")
	t.ok(game.navigation.postage.one_more(game.state()), "이때 화면이 새 이웃을 가리킨다")
	t.eq(game.missions.current(game.state())["hint"], quote["tip"], "할 일 종이에도 같은 말이 적힌다")
	var other: Dictionary = game.navigation.quote(game.state(), "sol.jupiter")
	t.ok(not other["ok"] and other["tip"] == "" and other["help"] == 0, "편지와 상관없는 목적지는 돕지 않는다")
	game.dispatch({"type": "GREET", "place_id": Schema.MOON, "neighbour_id": 1})
	t.fuel(game, 3)
	quote = game.navigation.quote(game.state(), Schema.MARS)
	t.ok(quote["ok"] and quote["fuel"] == 3 and quote["help"] == full - 3, "다른 이웃과도 인사하면 모자란 %d은 우체국이 낸다" % (full - 3))
	t.ok(not game.navigation.postage.one_more(game.state()), "다 했으면 더는 새 이웃을 가리키지 않는다")
	t.ok(not game.navigation.quote(game.state(), "sol.jupiter")["ok"], "그래도 다른 곳은 그대로다")
	var result: Dictionary = game.dispatch({"type": "TRAVEL", "body_id": Schema.MARS})
	t.ok(result["ok"] and str(result["message"]).contains("우체국이 냈어요"), "떠날 때 우체국이 냈다고 알린다")
	t.eq(game.state()["ship"]["fuel"], 0, "가진 연료는 다 쓴다. 남거나 모자라지 않는다")
	t.eq(game.state()["ship"]["drift_at"], 0, "가는 길에 연료가 떨어지지 않는다")

	for way: Array in [["gazed", true], ["danced", true], ["gift", true], ["found", [1]]]:
		var again: RefCounted = t.session(360, false)
		t.teleport(again, Schema.MOON)
		t.patch(again, func(state: Dictionary) -> void:
			state["mail"] = 1
			var bond: Dictionary = Schema.new_bond()
			bond["plays"] = 1
			bond["greeted"] = [0]
			bond[way[0]] = way[1]
			state["bonds"][Schema.MOON] = bond)
		t.fuel(again, 0)
		t.ok(again.navigation.quote(again.state(), Schema.MARS)["ok"], "다른 일이 %s 이어도 된다" % way[0])
		t.fuel(again, 100)
		t.eq(again.navigation.quote(again.state(), Schema.MARS)["help"], 0, "연료가 넉넉하면 내 연료만 쓴다")
	_postage_of_letter(t)
	_way_back(t)
	_slip(t)


## 도움은 지금 든 편지를 맡긴 마을에서 한 일로만 정해진다. 로켓이 서 있는 마을이 아니다.
static func _postage_of_letter(t: RefCounted) -> void:
	t.suite("navigation — 우표 도움은 편지를 맡긴 마을을 본다")
	var game: RefCounted = t.session(360, false)
	t.eq(game.navigation.postage.giver(game.state()), Schema.EARTH, "첫 편지는 지구의 국장님이 맡긴다")
	var givers := {}
	for index: int in range(game.worlds.delivery_count()):
		t.patch(game, func(state: Dictionary) -> void: state["mail"] = index)
		givers[game.navigation.postage.giver(game.state())] = true
	t.eq(givers.size(), game.worlds.delivery_count(), "편지를 두 번 맡기는 마을은 없다. 그래서 예전 편지 때 한 일이 섞이지 않는다")
	# 지구에서 할 일을 다 해 둔 사람이 달에서는 편지만 전하고 지구로 돌아왔다
	t.patch(game, func(state: Dictionary) -> void:
		state["mail"] = 1
		state["bonds"][Schema.EARTH] = Schema.new_bond().merged({"greeted": [0, 1, 2], "plays": 4, "danced": true, "found": [0]}, true)
		state["bonds"][Schema.MOON] = Schema.new_bond().merged({"greeted": [0]}, true))
	t.fuel(game, 3)
	var quote: Dictionary = game.navigation.quote(game.state(), Schema.MARS)
	t.ok(not quote["ok"] and quote["help"] == 0, "지구에서 한 일로는 달에서 맡은 편지의 우표값을 돕지 않는다")
	t.ok(str(quote["tip"]).contains("편지를 맡긴 달에서 한 판 놀고"), "어느 마을에서 해야 하는지 이름을 댄다: %s" % quote["tip"])
	t.eq(game.navigation.postage.played(game.state()), false, "할 일 종이의 그림도 달에서 한 일을 보여 준다")
	t.eq(game.navigation.stopover(game.state()), Schema.MOON, "지도도 달을 먼저 고른다")
	var task: Dictionary = game.missions.current(game.state())
	t.eq([task["id"], task["title"], task["place_id"]], ["go:d02", "달에 들러요", Schema.MARS], "할 일의 큰 글씨도 달에 들르라고 한다. 화성으로 가던 길인 것은 그대로다")
	t.ok(str(task["hint"]).contains("화성에 가기 전이에요. 한 판 놀고"), "가던 곳은 작은 글씨로 남는다: %s" % task["hint"])
	t.patch(game, func(state: Dictionary) -> void: state["bonds"][Schema.MOON]["plays"] = 1)
	t.ok(str(game.missions.current(game.state())["hint"]).contains("새 이웃과 인사하면"), "놀이를 했으면 인사만 하면 된다고 한다")
	t.ok(str(game.navigation.quote(game.state(), Schema.MARS)["tip"]).contains("편지를 맡긴 달에서 새 이웃에게"), "놀이를 했으면 새 이웃에게 인사하라고 한다")
	t.fuel(game, 0)
	t.eq(game.navigation.quote(game.state(), Schema.MOON)["help"], int(game.balance.route(Schema.EARTH, Schema.MOON)["fuel"]), "도움받을 일을 하러 돌아가는 길은 연료가 하나도 없어도 우체국이 낸다")
	t.ok(not game.navigation.postage.one_more(game.state()), "그 마을에 있을 때만 새 이웃을 가리킨다")
	t.fuel(game, 3)
	t.patch(game, func(state: Dictionary) -> void: state["bonds"][Schema.MOON]["greeted"] = [0, 3])
	quote = game.navigation.quote(game.state(), Schema.MARS)
	t.ok(quote["ok"] and quote["fuel"] == 3 and quote["help"] == int(game.balance.route(Schema.EARTH, Schema.MARS)["fuel"]) - 3, "달에서 다 해냈으면 지구에 들렀다 가도 도움은 그대로다")
	t.eq(game.navigation.quote(game.state(), Schema.MOON)["help"], 0, "할 일을 다 했으면 돌아가는 길은 더 돕지 않는다")
	t.eq([game.navigation.stopover(game.state()), game.missions.current(game.state())["title"]], ["", "화성으로 떠나요"], "떠날 수 있게 되면 다시 화성을 가리킨다")
	# 이야기 편지의 목적지는 화성이어도, 지워진 편지를 확인하러 달로 가는 동안에는 달이 먼저다.
	t.fuel(game, 60)
	t.ok(game.dispatch({"type": "TRAVEL", "body_id": Schema.MOON})["ok"], "다른 마을로 들른다")
	var flying: Dictionary = game.missions.current(game.state())
	t.ok("달로" in flying["title"] and "화성" not in flying["title"], "날아가는 동안 큰 글은 지금 가는 곳이다")
	t.ok("화성" in flying["hint"] and flying["place_id"] == Schema.MARS and flying["id"] == task["id"], "작은 글은 맡은 편지를 기억한다")
	game.router.step_ticks(int(game.state()["ship"]["travel_ticks_remaining"]))
	t.eq(game.missions.current(game.state())["title"], "화성으로 떠나요", "다른 곳에 닿으면 편지를 전할 곳을 다시 안내한다")
	# 편지를 받기 전에 미리 들러 놀아 둔 것도 그 마을에서 한 일이다
	var early: RefCounted = t.session(360, false)
	t.teleport(early, Schema.MARS)
	early.dispatch({"type": "GREET", "place_id": Schema.MARS, "neighbour_id": 0})
	early.dispatch({"type": "GREET", "place_id": Schema.MARS, "neighbour_id": 1})
	early.dispatch({"type": "PLAY", "place_id": Schema.MARS, "stars": 1})
	t.patch(early, func(state: Dictionary) -> void: state["mail"] = 1)
	early.dispatch({"type": "DELIVER", "place_id": Schema.MARS})
	t.fuel(early, 3)
	t.ok(early.navigation.quote(early.state(), "sol.venus")["help"] > 0, "편지를 전하기 전에 그 마을에서 한 일도 친다")


## 어느 편지에서든, 놀이만 하고 지구로 돌아와 연료가 바닥난 사람도 안내대로 돌아가 이웃 하나와 인사하면 떠날 수 있다.
static func _way_back(t: RefCounted) -> void:
	t.suite("navigation — 편지를 맡긴 마을로 돌아가는 길은 막히지 않는다")
	var game: RefCounted = t.session(360, false)
	var stuck: Array = []
	for index: int in range(2, game.worlds.delivery_count() - 1):          # 마지막 편지는 지구로 간다
		var from: String = game.worlds.delivery(index - 1)["to"]
		var to: String = game.worlds.delivery(index)["to"]
		t.teleport(game, Schema.EARTH)
		t.patch(game, func(state: Dictionary) -> void:
			state["mail"] = index
			state["bonds"][from] = Schema.new_bond().merged({"greeted": [0], "plays": 1}, true))
		t.fuel(game, 0)
		var home: Dictionary = game.navigation.quote(game.state(), from)
		if not home["ok"] or not str(game.navigation.quote(game.state(), to)["tip"]).contains("돌아가는 길까지"):
			stuck.append(from)
			continue
		game.dispatch({"type": "TRAVEL", "body_id": from})
		game.router.step_ticks(int(game.state()["ship"]["travel_ticks_remaining"]))
		game.dispatch({"type": "LAND", "body_id": from})
		game.dispatch({"type": "GREET", "place_id": from, "neighbour_id": 1})
		if game.balance.native_count(from) < 2 or not game.navigation.quote(game.state(), to)["ok"]:
			stuck.append(from)
	t.eq(stuck, [], "스물두 마을 모두 연료 0으로 돌아가 인사 한 번이면 다음 편지를 나를 수 있다")


## 같은 놀이만 되풀이하는 사람에게 국장님이 쪽지를 한 번 보낸다.
static func _slip(t: RefCounted) -> void:
	t.suite("navigation — 같은 놀이를 또 하지 않아도 된다는 쪽지")
	var game: RefCounted = t.session(360, false)
	t.teleport(game, Schema.MOON)
	t.patch(game, func(state: Dictionary) -> void: state["mail"] = 1)
	game.dispatch({"type": "GREET", "place_id": Schema.MOON, "neighbour_id": 0})
	var postage: RefCounted = game.navigation.postage
	for count: int in range(1, 4):
		game.router.step_ticks(game.bond.game_wait(game.state(), Schema.MOON))
		t.ok(game.dispatch({"type": "PLAY", "place_id": Schema.MOON, "stars": 1})["ok"], "%d번째 판" % count)
		t.fuel(game, 3)
		t.eq(postage.stuck(game.state()), count == 3, "%d판째에는 쪽지가 %s" % [count, "온다" if count == 3 else "오지 않는다"])
	t.fuel(game, 40)
	t.ok(not postage.stuck(game.state()), "연료가 모자라지 않으면 오지 않는다")
	t.fuel(game, 3)
	t.patch(game, func(state: Dictionary) -> void: state["bonds"][Schema.MOON]["greeted"] = [0, 2])
	t.ok(not postage.stuck(game.state()), "이미 도움을 받을 수 있으면 오지 않는다")
	t.patch(game, func(state: Dictionary) -> void: state["bonds"][Schema.MOON]["greeted"] = [0])
	t.ok(postage.stuck(game.state()), "아직이면 다시 온다")
	t.ok(game.dispatch({"type": "READ_SLIP", "slip": "neighbour"})["ok"] and game.dispatch({"type": "READ_SLIP", "slip": "neighbour"})["ok"], "쪽지를 받았다고 적는다")
	t.eq(game.state()["slips"], ["neighbour"], "두 번 적히지 않는다")
	t.ok(not postage.stuck(game.state()), "쪽지는 여행 내내 한 번만 온다")
	t.ok(not game.dispatch({"type": "READ_SLIP", "slip": "x"})["ok"], "모르는 쪽지는 받지 않는다")
	for index: int in range(game.worlds.delivery_count()):
		var place: String = game.worlds.delivery(index)["to"]
		t.ok(game.balance.native_count(place) > 1, "%s: 새로 인사할 이웃이 있다" % place)


static func _restore(t: RefCounted) -> void:
	t.suite("navigation — 비행 중 저장·복원")
	var game: RefCounted = t.session()
	game.dispatch({"type": "TRAVEL", "body_id": Schema.MARS})
	game.router.step_ticks(10)
	game.save_store.delete_all()
	game.save_game()
	var other: RefCounted = t.session(5)
	t.ok(other.load_game()["ok"], "비행 중 저장을 불러온다")
	var ship: Dictionary = other.state()["ship"]
	t.eq(ship["mode"], "FLIGHT", "비행 상태 복원")
	t.eq(ship["travel_ticks_remaining"], 14, "남은 시간 복원")
	t.eq(ship["destination_id"], Schema.MARS, "목적지 복원")
	other.router.step_ticks(14)
	t.eq(other.state()["ship"]["body_id"], Schema.MARS, "복원 후 이어서 도착")
	game.save_store.delete_all()
