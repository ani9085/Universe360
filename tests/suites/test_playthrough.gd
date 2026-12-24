extends RefCounted
## 전체 플레이 검증: 화면의 임무 안내와 도우미 추천만 따라 해서 임무를 처음부터 끝까지 끝낼 수 있는지.
## 플레이어가 누를 수 있는 명령만 쓰고, 상태를 직접 고치지 않는다.

const Schema := preload("res://src/contracts/schema.gd")

const EARTH := "sol.earth"
const MOON := "sol.earth.moon"
const MARS := "sol.mars"
const BUILD_MISSIONS := {"solar": "solar", "miner": "miner", "refiner": "refiner", "storage": "storage", "lab": "lab",
		"assembler": "assembler", "fuel": "fuel_plant"}


static func run(t: RefCounted) -> void:
	t.suite("playthrough — 안내만 따라 임무 전체 완주")
	var game: RefCounted = t.session(2027)
	var timeline: Array = []
	var stuck := ""
	var guard := 0
	while guard < 300:
		guard += 1
		var mission: Dictionary = game.missions.current(game.state())
		if mission.is_empty():
			break
		var id: String = mission["id"]
		if not _act(t, game, id):
			stuck = "%s (%s)" % [id, mission["title"]]
			break
		if game.missions.current(game.state()).get("id", "") != id:
			timeline.append("%s T+%d" % [mission["title"], int(game.state()["tick"])])
	var progress: Dictionary = game.missions.progress(game.state())
	t.eq(stuck, "", "막히는 임무 없음")
	t.eq(progress["done"], progress["total"], "임무 %d개를 모두 완료" % int(progress["total"]))
	t.eq(Schema.validate_state(game.router.snapshot()), "", "완주 뒤에도 상태가 올바르다")
	t.ok(int(game.state()["tick"]) < 6000, "완주까지 걸린 게임 시간 %d tick (1× 로 %d분)" % [int(game.state()["tick"]), int(game.state()["tick"]) / 60])
	t.ok(game.state()["discovered"].size() >= 9, "행성 8개와 달을 모두 방문 (%d곳)" % game.state()["discovered"].size())
	var moon: Dictionary = game.state()["colonies"][MOON]
	t.ok(moon["buildings"].size() >= 9, "달 기지가 시설 9곳 이상으로 성장 (%d곳)" % moon["buildings"].size())
	print("  진행: " + " → ".join(timeline))


## 임무 하나를 향해 한 걸음 나아간다. 더 할 수 있는 일이 없으면 false.
static func _act(t: RefCounted, game: RefCounted, id: String) -> bool:
	match id:
		"fly_moon":
			return _orbit(game, MOON)
		"land_moon":
			return _land(game, MOON)
		"unload":
			return _unload(game, MOON)
		"friend":
			if not _land(game, MOON):
				return false
			return game.dispatch({"type": "BEFRIEND", "colony_id": MOON, "native_id": 0})["ok"]
		"all_friends":
			var here: String = game.state()["ship"]["body_id"]
			if game.state()["ship"]["mode"] != Schema.SURFACE:
				return false
			for native_id: int in range(game.balance.native_count()):
				if native_id not in game.state()["colonies"][here]["friends"]:
					return game.dispatch({"type": "BEFRIEND", "colony_id": here, "native_id": native_id})["ok"]
			return false
		"fly_mars":
			return _orbit(game, MARS)
		"land_mars":
			return _land(game, MARS)
		"autopilot":
			return game.dispatch({"type": "SET_AUTOPILOT", "colony_id": MOON, "enabled": true})["ok"]
		"grand_tour":
			for planet: String in ["sol.venus", "sol.mercury", "sol.jupiter", "sol.saturn", "sol.uranus", "sol.neptune", EARTH, MARS]:
				if planet not in game.state()["discovered"]:
					return _orbit(game, planet)
			return false
	if id.begins_with("research_"):
		# 연구는 기다리면 쌓인다. 기지가 일하도록 시간을 보낸다.
		game.router.step_ticks(20)
		return true
	if BUILD_MISSIONS.has(id):
		return _build_toward(t, game, BUILD_MISSIONS[id])
	return false


## 달 기지에 type 시설이 생기도록 한 걸음: 도우미 추천을 따르고, 재료가 모자라면 기다리거나 지구에서 보급받는다.
static func _build_toward(t: RefCounted, game: RefCounted, type: String) -> bool:
	if not _land(game, MOON):
		return false
	var colony: Dictionary = game.state()["colonies"][MOON]
	var command := {}
	var shortage := {}
	var advice: Array = game.advisor.recommend(game.state(), MOON)
	if not advice.is_empty() and type != "storage":
		# 도우미가 권하는 순서대로 짓는다(전력이 먼저 필요하면 발전기부터).
		command = advice[0]["command"]
		shortage = advice[0]["shortage"]
	else:
		var cell: Vector2i = game.advisor.free_cell(colony)
		command = {"type": "BUILD", "colony_id": MOON, "building_type": type, "grid_x": cell.x, "grid_y": cell.y}
		shortage = game.colony.cost_shortage(colony, type)
	if shortage.is_empty():
		return game.dispatch(command)["ok"]
	if shortage.has("parts") and Schema.amount(colony["inventory"], "parts") + Schema.amount(game.state()["ship"]["cargo"], "parts") < 30 \
			and not _has(colony, "assembler"):
		# 부품이 모자라고 아직 부품 공장이 없으면 지구에서 보급받아 온다.
		if Schema.amount(game.state()["ship"]["cargo"], "parts") > 0:
			return _unload(game, MOON)
		return _orbit(game, EARTH) and game.dispatch({"type": "RESUPPLY"})["ok"] and _land(game, MOON) and _unload(game, MOON)
	game.router.step_ticks(10)
	return true


static func _has(colony: Dictionary, type: String) -> bool:
	for building: Dictionary in colony["buildings"]:
		if building["type"] == type:
			return true
	return false


## body_id 의 궤도까지 간다. 연료가 모자라면 지구로 돌아가 보급받는다.
static func _orbit(game: RefCounted, body_id: String) -> bool:
	if game.state()["ship"]["mode"] == Schema.SURFACE:
		if not game.dispatch({"type": "TAKEOFF"})["ok"]:
			return false
	if game.state()["ship"]["body_id"] == body_id:
		return true
	var result: Dictionary = game.dispatch({"type": "TRAVEL", "body_id": body_id})
	if not result["ok"]:
		if result["code"] != "INSUFFICIENT_FUEL" or body_id == EARTH:
			return false
		if not _orbit(game, EARTH) or not game.dispatch({"type": "RESUPPLY"})["ok"]:
			return false
		if not game.dispatch({"type": "TRAVEL", "body_id": body_id})["ok"]:
			return false
	game.router.step_ticks(int(game.state()["ship"]["travel_ticks_remaining"]))
	return game.state()["ship"]["body_id"] == body_id


static func _land(game: RefCounted, body_id: String) -> bool:
	var ship: Dictionary = game.state()["ship"]
	if ship["mode"] == Schema.SURFACE and ship["body_id"] == body_id:
		return true
	return _orbit(game, body_id) and game.dispatch({"type": "LAND", "body_id": body_id})["ok"]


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
