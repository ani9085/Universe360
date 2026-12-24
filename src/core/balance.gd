extends RefCounted
## 게임 규칙 수치(data/balance/balance.json) 접근자. 모든 값은 게임 가정이다.

const JsonUtil := preload("res://src/core/json_util.gd")
const DEFAULT_PATH := "res://data/balance/balance.json"

var data: Dictionary = {}
var error := ""


static func load_default() -> RefCounted:
	return load_from(DEFAULT_PATH)


static func load_from(path: String) -> RefCounted:
	var balance: RefCounted = new()
	var loaded: Dictionary = JsonUtil.read(path)
	if loaded["ok"] and loaded["data"] is Dictionary:
		balance.data = loaded["data"]
	else:
		balance.error = loaded["error"] if not loaded["ok"] else "밸런스 파일 형식이 올바르지 않습니다."
		push_error("balance: %s" % balance.error)
	return balance


func start() -> Dictionary:
	return data.get("start", {})


func fuel_capacity() -> int:
	return int(data.get("ship", {}).get("fuel_capacity", 100))


func cargo_capacity() -> int:
	return int(data.get("ship", {}).get("cargo_capacity", 200))


func hours_per_tick() -> float:
	return float(data.get("time", {}).get("hours_per_tick", 1))


func epoch_jd() -> float:
	return float(data.get("time", {}).get("epoch_jd", 2451545.0))


## 두 천체 사이의 이동 규칙 {fuel, ticks}. 경로가 없으면 빈 사전.
func route(from_id: String, to_id: String) -> Dictionary:
	for entry: Dictionary in data.get("routes", []):
		if (entry["a"] == from_id and entry["b"] == to_id) or (entry["a"] == to_id and entry["b"] == from_id):
			return {"fuel": int(entry["fuel"]), "ticks": int(entry["ticks"])}
	return {}


## 이동 경로에 등장하는 천체 ID 목록.
func route_bodies() -> Array:
	var ids: Array = []
	for entry: Dictionary in data.get("routes", []):
		for key: String in ["a", "b"]:
			if entry[key] not in ids:
				ids.append(entry[key])
	return ids


func emergency_body() -> String:
	return str(data.get("emergency_return", {}).get("body_id", ""))


func emergency_multiplier() -> int:
	return int(data.get("emergency_return", {}).get("tick_multiplier", 3))


func resupply_body() -> String:
	return str(data.get("resupply", {}).get("body_id", ""))


func resupply_floor() -> Dictionary:
	return data.get("resupply", {}).get("cargo_floor", {})


func base_capacity() -> int:
	return int(data.get("colony", {}).get("base_capacity", 100))


func deposit_amount() -> int:
	return int(data.get("colony", {}).get("deposit_amount", 1000))


func deposit_counts() -> Dictionary:
	return data.get("colony", {}).get("deposit_counts", {"ore": 4, "ice": 2, "silicon": 2})


func process_order() -> Array:
	return data.get("process_order", [])


func build_menu() -> Array:
	return data.get("build_menu", [])


func has_building(type: Variant) -> bool:
	return type is String and data.get("buildings", {}).has(type)


func building(type: String) -> Dictionary:
	return data.get("buildings", {}).get(type, {})


func building_name(type: String) -> String:
	return str(building(type).get("name", type))


func cost(type: String) -> Dictionary:
	return building(type).get("cost", {})


## 시설을 지으려면 필요한 연구 해금 ID. 없으면 빈 문자열.
func required_upgrade(type: String) -> String:
	return str(building(type).get("requires", ""))


## 자원 노드를 채굴할 수 있는지. {known, upgrade}: upgrade 가 비어 있으면 처음부터 가능.
func mineable(resource: String) -> Dictionary:
	var table: Dictionary = data.get("mineable", {})
	if not table.has(resource):
		return {"known": false, "upgrade": ""}
	var requirement: Variant = table[resource]
	return {"known": true, "upgrade": requirement if requirement is String else ""}


func upgrades() -> Array:
	return data.get("upgrades", [])


func upgrade(id: String) -> Dictionary:
	for entry: Dictionary in upgrades():
		if entry["id"] == id:
			return entry
	return {}


## 누적 연구량으로 해금된 업그레이드 ID 목록(정의 순서).
func unlocked(research: int) -> Array:
	var ids: Array = []
	for entry: Dictionary in upgrades():
		if research >= int(entry["research"]):
			ids.append(entry["id"])
	return ids


## 다음에 해금될 업그레이드. 모두 해금했으면 빈 사전.
func next_upgrade(research: int) -> Dictionary:
	for entry: Dictionary in upgrades():
		if research < int(entry["research"]):
			return entry
	return {}


func mining_bonus(unlocked_ids: Array) -> int:
	var bonus := 0
	var table: Dictionary = data.get("mining_bonus", {})
	for id: Variant in table:
		if id in unlocked_ids:
			bonus += int(table[id])
	return bonus


func autonomy() -> Dictionary:
	return data.get("autonomy", {})
