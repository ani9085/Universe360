extends RefCounted
## 전체 플레이 검증: 화면의 임무 안내와 도우미 추천만 따라 해서 임무를 처음부터 끝까지 끝낼 수 있는지.
## 실제 새 게임(연료 20)에서 시작하고, 플레이어가 누를 수 있는 명령만 쓴다. 상태를 직접 고치지 않는다.

const Schema := preload("res://src/contracts/schema.gd")

const EARTH := "sol.earth"
const MOON := "sol.earth.moon"
const MARS := "sol.mars"
const MERCURY := "sol.mercury"
const VENUS := "sol.venus"
const HOMES: Array = [MOON, MARS, MERCURY, VENUS]
const OUTER: Array = ["sol.jupiter", "sol.saturn", "sol.uranus", "sol.neptune"]
const BUILD_MISSIONS := {"solar": "solar", "miner": "miner", "refiner": "refiner", "storage": "storage", "lab": "lab",
		"assembler": "assembler", "fuel": "fuel_plant"}


static func run(t: RefCounted) -> void:
	t.suite("playthrough — 안내만 따라 임무 전체 완주 (실제 새 게임, 연료 20 에서 시작)")
	var game: RefCounted = t.session(2027, false)
	var timeline: Array = []
	var stuck := ""
	var guard := 0
	while guard < 900:
		guard += 1
		var mission: Dictionary = game.missions.current(game.state())
		if mission.is_empty():
			break
		var id: String = mission["id"]
		if not _act(game, id):
			stuck = "%s (%s)" % [id, mission["title"]]
			break
		if game.missions.current(game.state()).get("id", "") != id:
			timeline.append("%s T+%d" % [mission["title"], int(game.state()["tick"])])
	var progress: Dictionary = game.missions.progress(game.state())
	var state: Dictionary = game.state()
	t.eq(stuck, "", "막히는 임무 없음")
	t.eq(progress["done"], progress["total"], "임무 %d개를 모두 완료" % int(progress["total"]))
	t.eq(Schema.validate_state(game.router.snapshot()), "", "완주 뒤에도 상태가 올바르다")
	t.ok(int(state["tick"]) < 9000, "완주까지 걸린 게임 시간 %d tick (1× 로 약 %d분)" % [int(state["tick"]), int(state["tick"]) / 60])
	t.ok(state["discovered"].size() >= 9, "행성 8개와 달을 모두 방문 (%d곳)" % state["discovered"].size())
	var helped := 0
	var stars := 0
	for body_id: String in HOMES:
		helped += 1 if state["colonies"][body_id]["helped"] else 0
		stars += int(state["colonies"][body_id]["stars"])
	t.eq(helped, 4, "네 행성 친구들의 소원을 모두 들어줌 (받은 답례를 다음 친구에게 전하는 우정 배달)")
	t.ok(stars >= 6, "문화교류 별 %d개" % stars)
	t.ok(game.balance.fuel_capacity_for(state) >= 160, "별을 모아 연료 탱크가 %d 로 커짐" % game.balance.fuel_capacity_for(state))
	print("  진행: " + " → ".join(timeline))


## 임무 하나를 향해 한 걸음 나아간다. 더 할 수 있는 일이 없으면 false.
static func _act(game: RefCounted, id: String) -> bool:
	var ship: Dictionary = game.state()["ship"]
	match id:
		"fly_moon":
			return _orbit(game, MOON)
		"land_moon":
			return _land(game, MOON)
		"friend":
			return _then(game, MOON, func() -> bool: return _befriend(game, MOON))
		"unload":
			return _unload(game, MOON)
		"wish_moon":
			return _wish(game, MOON)
		"exchange":
			return _then(game, MOON, func() -> bool: return _play(game, MOON))
		"treasure", "treasure_all":
			if ship["mode"] != Schema.SURFACE:
				return _go(game, MOON) >= 0
			var here: String = game.state()["ship"]["body_id"]
			for item_id: int in range(game.balance.treasure_count()):
				if item_id not in game.state()["colonies"][here]["found"]:
					return game.dispatch({"type": "COLLECT", "colony_id": here, "item_id": item_id})["ok"]
			return false
		"fly_mars":
			# 화성 친구에게 줄 금속을 달 기지에서 싣고 떠난다.
			if Schema.amount(ship["cargo"], "metal") < 20:
				return _load(game, MOON, "metal", 20)
			return _orbit(game, MARS)
		"land_mars":
			return _land(game, MARS)
		"wish_mars":
			return _wish(game, MARS)
		"wish_mercury":
			return _wish(game, MERCURY)
		"wish_venus":
			return _wish(game, VENUS)
		"stars":
			for body_id: String in HOMES:
				if not game.state()["colonies"].has(body_id) or int(game.state()["colonies"][body_id]["stars"]) < 3:
					return _then(game, body_id, func() -> bool: return _play(game, body_id))
			return false
		"autopilot":
			return game.dispatch({"type": "SET_AUTOPILOT", "colony_id": MOON, "enabled": true})["ok"]
		"grand_tour":
			for planet: String in [VENUS, MERCURY, MARS, EARTH, "sol.jupiter", "sol.saturn", "sol.uranus", "sol.neptune"]:
				if planet in game.state()["discovered"]:
					continue
				if planet in OUTER and int(game.state()["ship"]["fuel"]) < 125 and game.state()["ship"]["body_id"] not in OUTER:
					# 바깥 행성은 멀다. 화성에서 문화교류로 연료를 가득 채우고 떠난다.
					return _then(game, MARS, func() -> bool: return _play(game, MARS))
				return _orbit(game, planet)
			return false
	if id.begins_with("research_"):
		game.router.step_ticks(20)
		return true
	if BUILD_MISSIONS.has(id):
		return _build_toward(game, BUILD_MISSIONS[id])
	return false


## 달 기지에 type 시설이 생기도록 한 걸음: 도우미 추천을 따르고, 재료가 모자라면 기다리거나 지구에서 보급받는다.
static func _build_toward(game: RefCounted, type: String) -> bool:
	var arrived := _go(game, MOON)
	if arrived != 1:
		return arrived == 0
	var colony: Dictionary = game.state()["colonies"][MOON]
	var command := {}
	var shortage := {}
	var advice: Array = game.advisor.recommend(game.state(), MOON)
	if not advice.is_empty() and type != "storage":
		command = advice[0]["command"]
		shortage = advice[0]["shortage"]
	else:
		var cell: Vector2i = game.advisor.free_cell(colony)
		command = {"type": "BUILD", "colony_id": MOON, "building_type": type, "grid_x": cell.x, "grid_y": cell.y}
		shortage = game.colony.cost_shortage(colony, type)
	if shortage.is_empty():
		return game.dispatch(command)["ok"]
	var cargo: Dictionary = game.state()["ship"]["cargo"]
	if Schema.amount(cargo, "parts") > 0 or Schema.amount(cargo, "metal") > 0:
		if _unload(game, MOON):
			return true
	if shortage.has("parts") and not _has(colony, "assembler"):
		if game.state()["ship"]["body_id"] != EARTH or game.state()["ship"]["mode"] != Schema.ORBIT:
			return _orbit(game, EARTH)
		return game.dispatch({"type": "RESUPPLY"})["ok"]
	game.router.step_ticks(10)
	return true


static func _has(colony: Dictionary, type: String) -> bool:
	for building: Dictionary in colony["buildings"]:
		if building["type"] == type:
			return true
	return false


static func _befriend(game: RefCounted, body_id: String) -> bool:
	if not game.state()["colonies"][body_id]["friends"].is_empty():
		return true
	return game.dispatch({"type": "BEFRIEND", "colony_id": body_id, "native_id": 0})["ok"]


## 문화교류 미니게임을 별 3개로 마친 것으로 한다(쉬는 시간은 기다린다).
static func _play(game: RefCounted, body_id: String) -> bool:
	if not _befriend(game, body_id):
		return false
	game.router.step_ticks(game.colony.exchange_wait(game.state(), body_id))
	return game.dispatch({"type": "EXCHANGE", "colony_id": body_id, "stars": 3})["ok"]


## 원주민의 소원을 들어준다. 금속이 모자라면 달 기지에서 실어 온다.
static func _wish(game: RefCounted, body_id: String) -> bool:
	var arrived := _go(game, body_id)
	if arrived != 1:
		return arrived == 0
	if not _befriend(game, body_id):
		return false
	var result: Dictionary = game.dispatch({"type": "GIFT", "colony_id": body_id})
	if result["ok"]:
		return true
	var wish: Dictionary = game.balance.wish(body_id)
	if result["code"] == "INSUFFICIENT_RESOURCE" and wish["resource"] == "metal":
		return _load(game, MOON, "metal", int(wish["amount"]))
	return false


## 기지의 자원을 우주선에 amount 만큼 싣는다(모자라면 생산을 기다린다).
static func _load(game: RefCounted, body_id: String, resource: String, amount: int) -> bool:
	var arrived := _go(game, body_id)
	if arrived != 1:
		return arrived == 0
	var needed: int = amount - Schema.amount(game.state()["ship"]["cargo"], resource)
	if needed <= 0:
		return true
	if Schema.amount(game.state()["colonies"][body_id]["inventory"], resource) < needed:
		game.router.step_ticks(10)
		return true
	return game.dispatch({"type": "TRANSFER", "colony_id": body_id, "resource": resource, "amount": needed,
			"direction": "colony_to_ship"})["ok"]


## body_id 의 궤도까지 간다. 연료가 모자라면 지금 있는 행성 친구들과 문화교류를 해서 채운다.
static func _orbit(game: RefCounted, body_id: String) -> bool:
	if game.state()["ship"]["body_id"] == body_id and game.state()["ship"]["mode"] != Schema.FLIGHT:
		if game.state()["ship"]["mode"] == Schema.SURFACE:
			return game.dispatch({"type": "TAKEOFF"})["ok"]
		return true
	var here: String = game.state()["ship"]["body_id"]
	var quote: Dictionary = game.navigation.quote(_as_orbit(game.state()), body_id)
	if not quote["ok"]:
		if quote["code"] != "INSUFFICIENT_FUEL":
			return false
		if here in HOMES:
			return _then(game, here, func() -> bool: return _play(game, here))
		if here != EARTH:
			return _orbit(game, EARTH)
		game.dispatch({"type": "RESUPPLY"})
		return _orbit(game, MOON)
	if game.state()["ship"]["mode"] == Schema.SURFACE and not game.dispatch({"type": "TAKEOFF"})["ok"]:
		return false
	if not game.dispatch({"type": "TRAVEL", "body_id": body_id})["ok"]:
		return false
	game.router.step_ticks(int(game.state()["ship"]["travel_ticks_remaining"]))
	return game.state()["ship"]["body_id"] == body_id


## 그 천체 표면에 서 있게 한다. 1 = 서 있음, 0 = 한 걸음 진행(다시 불러야 함), -1 = 실패.
static func _go(game: RefCounted, body_id: String) -> int:
	if not _land(game, body_id):
		return -1
	var ship: Dictionary = game.state()["ship"]
	return 1 if ship["mode"] == Schema.SURFACE and ship["body_id"] == body_id else 0


## 그 천체에 도착해 있으면 action 을 하고, 아직이면 가는 길을 한 걸음 진행한다.
static func _then(game: RefCounted, body_id: String, action: Callable) -> bool:
	var arrived := _go(game, body_id)
	if arrived == 1:
		return action.call()
	return arrived == 0


## 이륙했다고 가정한 상태 사본(연료 견적용).
static func _as_orbit(state: Dictionary) -> Dictionary:
	var copy: Dictionary = state.duplicate(true)
	if copy["ship"]["mode"] == Schema.SURFACE:
		copy["ship"]["mode"] = Schema.ORBIT
	return copy


static func _land(game: RefCounted, body_id: String) -> bool:
	var ship: Dictionary = game.state()["ship"]
	if ship["mode"] == Schema.SURFACE and ship["body_id"] == body_id:
		return true
	if ship["body_id"] != body_id or ship["mode"] != Schema.ORBIT:
		if not _orbit(game, body_id):
			return false
		if game.state()["ship"]["body_id"] != body_id or game.state()["ship"]["mode"] != Schema.ORBIT:
			return true
	return game.dispatch({"type": "LAND", "body_id": body_id})["ok"]


## 우주선의 금속·부품을 기지로 옮긴다(저장 공간이 허락하는 만큼).
static func _unload(game: RefCounted, body_id: String) -> bool:
	var moved := false
	for resource: String in ["parts", "metal"]:
		var colony: Dictionary = game.state()["colonies"][body_id]
		var amount: int = mini(Schema.amount(game.state()["ship"]["cargo"], resource),
				int(colony["capacity"]) - Schema.total(colony["inventory"]))
		if amount > 0:
			moved = game.dispatch({"type": "TRANSFER", "colony_id": body_id, "resource": resource, "amount": amount,
					"direction": "ship_to_colony"})["ok"] or moved
	return moved
