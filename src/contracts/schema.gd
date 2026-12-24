extends RefCounted
## 게임 상태 스키마 v2 — 기본값, 정규화, 검증, 명령 결과 형식.
## 상태는 순수 Dictionary/Array/int/bool/String 으로만 구성한다(local_pose 만 float).

const VERSION := 2
const SPEEDS: Array = [1, 10, 60]
const CARGO_RESOURCES: Array = ["ore", "metal", "ice", "silicon", "parts"]
const RESOURCES: Array = ["ore", "metal", "ice", "silicon", "parts", "fuel"]
const DEPOSIT_RESOURCES: Array = ["ore", "ice", "silicon"]
const RESOURCE_KO := {
	"ore": "광석", "metal": "금속", "ice": "얼음", "silicon": "실리콘", "parts": "부품", "fuel": "연료",
}
const ORBIT := "ORBIT"
const FLIGHT := "FLIGHT"
const SURFACE := "SURFACE"
const MODES: Array = [ORBIT, FLIGHT, SURFACE]
const EARTH := "sol.earth"
const MOON := "sol.earth.moon"
const MARS := "sol.mars"
const GRID_SIZE := 32
const CELL_M := 16.0
const LOG_LIMIT := 40

const NAVIGATION_COMMANDS: Array = ["TRAVEL", "LAND", "TAKEOFF", "RESUPPLY", "SET_TARGET", "SET_POSE"]
const SURFACE_COLONY_COMMANDS: Array = ["BUILD", "TRANSFER", "BEFRIEND", "GIFT", "COLLECT", "EXCHANGE"]
const REMOTE_COLONY_COMMANDS: Array = ["SET_AUTOPILOT"]


static func new_state(world_seed: int, start: Dictionary = {}) -> Dictionary:
	var cargo := {}
	for resource: String in CARGO_RESOURCES:
		cargo[resource] = 0
	var start_cargo: Dictionary = start.get("cargo", {"metal": 50, "ice": 20, "parts": 20})
	for resource: String in start_cargo:
		cargo[resource] = int(start_cargo[resource])
	var body_id: String = start.get("body_id", EARTH)
	return {
		"schema_version": VERSION, "world_seed": world_seed, "tick": 0, "speed": 1, "paused": false,
		"ship": {
			"body_id": body_id, "mode": ORBIT, "destination_id": null, "origin_id": null,
			"travel_ticks_remaining": 0, "travel_ticks_total": 0, "target_id": null,
			"fuel": int(start.get("fuel", 100)), "cargo": cargo,
			"local_pose": {"position": [0.0, 0.0, 0.0], "rotation": [0.0, 0.0, 0.0]},
		},
		"colonies": {}, "research": 0, "next_entity_id": 1,
		"discovered": [body_id], "log": [], "log_seq": 0,
	}


static func new_colony(body_id: String, seed: int, generator_version: int, capacity: int) -> Dictionary:
	return {
		"id": body_id, "body_id": body_id, "seed": seed, "generator_version": generator_version,
		"inventory": {}, "capacity": capacity, "buildings": [], "deposits": [],
		"research": 0, "upgrades": [], "autopilot": false, "friends": [], "helped": false, "found": [],
		"stars": 0, "last_exchange": -1,
	}


static func result(ok: bool, code: String, message: String, state: Dictionary = {}) -> Dictionary:
	return {"ok": ok, "code": code, "message": message, "state": state}


static func amount(inventory: Dictionary, resource: String) -> int:
	return int(inventory.get(resource, 0))


static func total(inventory: Dictionary) -> int:
	var sum := 0
	for resource: Variant in inventory:
		sum += int(inventory[resource])
	return sum


static func resource_name(resource: String) -> String:
	return RESOURCE_KO.get(resource, resource)


## 상태 기록에 한 줄을 추가한다. 화면은 seq 로 새 항목을 구분한다.
static func add_log(state: Dictionary, kind: String, text: String, body_id: String = "") -> void:
	var seq: int = int(state.get("log_seq", 0)) + 1
	state["log_seq"] = seq
	var entries: Array = state.get("log", [])
	entries.append({"seq": seq, "tick": int(state.get("tick", 0)), "kind": kind, "text": text, "body_id": body_id})
	while entries.size() > LOG_LIMIT:
		entries.pop_front()
	state["log"] = entries


## JSON 에서 읽은 상태를 메모리 형식으로 맞춘다(local_pose 숫자는 float).
static func normalize(state: Dictionary) -> Dictionary:
	var ship: Variant = state.get("ship")
	if ship is Dictionary and ship.get("local_pose") is Dictionary:
		var pose: Dictionary = ship["local_pose"]
		for key: Variant in pose:
			if pose[key] is Array:
				var numbers: Array = []
				for number: Variant in pose[key]:
					numbers.append(float(number) if typeof(number) in [TYPE_INT, TYPE_FLOAT] else number)
				pose[key] = numbers
	return state


static func is_valid(state: Variant) -> bool:
	return validate_state(state).is_empty()


## 올바르면 빈 문자열, 아니면 첫 번째 문제를 설명하는 문자열을 돌려준다.
static func validate_state(value: Variant) -> String:
	if not value is Dictionary:
		return "상태가 사전 형식이 아닙니다."
	var state: Dictionary = value
	if typeof(state.get("schema_version")) != TYPE_INT or state["schema_version"] != VERSION:
		return "schema_version 이 %d 가 아닙니다." % VERSION
	if typeof(state.get("world_seed")) != TYPE_INT:
		return "world_seed 가 정수가 아닙니다."
	if typeof(state.get("paused")) != TYPE_BOOL:
		return "paused 가 불리언이 아닙니다."
	if typeof(state.get("speed")) != TYPE_INT or state["speed"] not in SPEEDS:
		return "speed 가 허용된 배속이 아닙니다."
	if not _ints(state, ["tick", "research", "log_seq"]) or not _ints(state, ["next_entity_id"], 1):
		return "tick/research/log_seq/next_entity_id 가 올바르지 않습니다."
	var ship_problem := _validate_ship(state.get("ship"))
	if not ship_problem.is_empty():
		return ship_problem
	if not state.get("colonies") is Dictionary:
		return "colonies 가 사전 형식이 아닙니다."
	var bodies := {}
	for colony_id: Variant in state["colonies"]:
		var colony: Variant = state["colonies"][colony_id]
		var problem := validate_colony(colony)
		if not problem.is_empty():
			return "기지 %s: %s" % [colony_id, problem]
		if colony_id != colony["id"] or bodies.has(colony["body_id"]):
			return "기지 %s 의 ID 또는 천체가 중복됩니다." % colony_id
		bodies[colony["body_id"]] = true
	if not _strings(state.get("discovered")):
		return "discovered 가 문자열 배열이 아닙니다."
	if not state.get("log") is Array:
		return "log 가 배열이 아닙니다."
	for entry: Variant in state["log"]:
		if not entry is Dictionary or not _ints(entry, ["seq", "tick"]) \
				or not entry.get("kind") is String or not entry.get("text") is String:
			return "log 항목이 올바르지 않습니다."
	return ""


static func validate_colony(value: Variant) -> String:
	if not value is Dictionary:
		return "기지가 사전 형식이 아닙니다."
	var colony: Dictionary = value
	if not _ids(colony, ["id", "body_id"]) or typeof(colony.get("seed")) != TYPE_INT:
		return "id/body_id/seed 가 올바르지 않습니다."
	if not _ints(colony, ["capacity", "research"]) or not _ints(colony, ["generator_version"], 1):
		return "capacity/research/generator_version 이 올바르지 않습니다."
	if typeof(colony.get("autopilot")) != TYPE_BOOL or not _strings(colony.get("upgrades")):
		return "autopilot/upgrades 가 올바르지 않습니다."
	if typeof(colony.get("helped")) != TYPE_BOOL:
		return "helped 가 불리언이 아닙니다."
	if not _ints(colony, ["stars"]) or not _ints(colony, ["last_exchange"], -1) or colony["stars"] > 3:
		return "stars/last_exchange 가 올바르지 않습니다."
	for list_key: String in ["friends", "found"]:
		if not colony.get(list_key) is Array:
			return "%s 가 배열이 아닙니다." % list_key
		var seen := {}
		for entry: Variant in colony[list_key]:
			if typeof(entry) != TYPE_INT or entry < 0 or seen.has(entry):
				return "%s 에 올바르지 않은 값이 있습니다." % list_key
			seen[entry] = true
	if not _valid_inventory(colony.get("inventory"), RESOURCES):
		return "재고가 올바르지 않습니다."
	if total(colony["inventory"]) > colony["capacity"]:
		return "재고가 저장 용량을 넘습니다."
	if not colony.get("deposits") is Array or not colony.get("buildings") is Array:
		return "deposits/buildings 가 배열이 아닙니다."
	var deposit_ids := {}
	for deposit: Variant in colony["deposits"]:
		if not deposit is Dictionary or not _ids(deposit, ["id"]) or deposit_ids.has(deposit["id"]):
			return "자원 노드 ID 가 올바르지 않습니다."
		if deposit.get("resource") not in DEPOSIT_RESOURCES or not _ints(deposit, ["remaining"]) \
				or not _in_grid(deposit):
			return "자원 노드 %s 가 올바르지 않습니다." % deposit["id"]
		deposit_ids[deposit["id"]] = true
	var building_ids := {}
	var cells := {}
	for building: Variant in colony["buildings"]:
		if not building is Dictionary or not _ids(building, ["id", "type"]) or building_ids.has(building["id"]):
			return "시설 ID 가 올바르지 않습니다."
		if not _in_grid(building) or not building.has("deposit_id"):
			return "시설 %s 의 위치가 올바르지 않습니다." % building["id"]
		var deposit_id: Variant = building["deposit_id"]
		if deposit_id != null and (not deposit_id is String or not deposit_ids.has(deposit_id)):
			return "시설 %s 의 자원 노드가 올바르지 않습니다." % building["id"]
		var cell: int = building["grid_y"] * GRID_SIZE + building["grid_x"]
		if cells.has(cell):
			return "시설 %s 이(가) 다른 시설과 겹칩니다." % building["id"]
		cells[cell] = true
		building_ids[building["id"]] = true
	return ""


static func _validate_ship(value: Variant) -> String:
	if not value is Dictionary:
		return "ship 이 사전 형식이 아닙니다."
	var ship: Dictionary = value
	if not _ids(ship, ["body_id"]) or ship.get("mode") not in MODES:
		return "ship.body_id/mode 가 올바르지 않습니다."
	if not _ints(ship, ["travel_ticks_remaining", "travel_ticks_total", "fuel"]):
		return "ship 의 숫자 필드가 올바르지 않습니다."
	if not _valid_inventory(ship.get("cargo"), CARGO_RESOURCES):
		return "ship.cargo 가 올바르지 않습니다."
	for key: String in ["destination_id", "origin_id", "target_id"]:
		if not ship.has(key) or (ship[key] != null and (not ship[key] is String or ship[key].is_empty())):
			return "ship.%s 가 올바르지 않습니다." % key
	var pose: Variant = ship.get("local_pose")
	if not pose is Dictionary:
		return "ship.local_pose 가 올바르지 않습니다."
	for key: Variant in pose:
		if not key is String or not pose[key] is Array:
			return "ship.local_pose 가 올바르지 않습니다."
		for number: Variant in pose[key]:
			if typeof(number) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(number)):
				return "ship.local_pose 에 숫자가 아닌 값이 있습니다."
	if ship["mode"] == FLIGHT:
		if ship["destination_id"] == null or ship["travel_ticks_remaining"] <= 0 \
				or ship["travel_ticks_total"] < ship["travel_ticks_remaining"]:
			return "비행 상태가 올바르지 않습니다."
	elif ship["destination_id"] != null or ship["travel_ticks_remaining"] != 0:
		return "정지 상태에 비행 정보가 남아 있습니다."
	return ""


static func _valid_inventory(value: Variant, allowed: Array) -> bool:
	if not value is Dictionary:
		return false
	for resource: Variant in value:
		if resource not in allowed or typeof(value[resource]) != TYPE_INT or value[resource] < 0:
			return false
	return true


static func _in_grid(entity: Dictionary) -> bool:
	for key: String in ["grid_x", "grid_y"]:
		var coordinate: Variant = entity.get(key)
		if typeof(coordinate) != TYPE_INT or coordinate < 0 or coordinate >= GRID_SIZE:
			return false
	return true


static func _ids(data: Dictionary, keys: Array) -> bool:
	for key: String in keys:
		var value: Variant = data.get(key)
		if not value is String or value.is_empty():
			return false
	return true


static func _ints(data: Dictionary, keys: Array, minimum: int = 0) -> bool:
	for key: String in keys:
		var value: Variant = data.get(key)
		if typeof(value) != TYPE_INT or value < minimum:
			return false
	return true


static func _strings(value: Variant) -> bool:
	if not value is Array:
		return false
	for item: Variant in value:
		if not item is String:
			return false
	return true
