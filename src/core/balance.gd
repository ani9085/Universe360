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


## 연료 탱크 용량. 문화교류에서 받은 별(행성별 최고 기록의 합)만큼 커진다.
func fuel_capacity_for(state: Dictionary) -> int:
	var stars := 0
	for colony: Dictionary in state.get("colonies", {}).values():
		stars += int(colony.get("stars", 0))
	return fuel_capacity() + stars * int(exchange().get("capacity_per_star", 20))


func exchange() -> Dictionary:
	return data.get("exchange", {})


func resupply_fuel() -> int:
	return int(data.get("resupply", {}).get("fuel_floor", fuel_capacity()))


func cargo_capacity() -> int:
	return int(data.get("ship", {}).get("cargo_capacity", 200))


func hours_per_tick() -> float:
	return float(data.get("time", {}).get("hours_per_tick", 1))


func epoch_jd() -> float:
	return float(data.get("time", {}).get("epoch_jd", 2451545.0))


## 두 천체 사이의 이동 규칙 {fuel, ticks}. 갈 수 없으면 빈 사전.
## 태양계를 안쪽부터 구역으로 나누고, 구역 차이만큼 연료와 시간이 든다(게임 규칙).
func route(from_id: String, to_id: String) -> Dictionary:
	var travel: Dictionary = data.get("travel", {})
	var zones: Dictionary = travel.get("zones", {})
	if from_id == to_id or not zones.has(from_id) or not zones.has(to_id):
		return {}
	var gap: int = absi(int(zones[from_id]) - int(zones[to_id]))
	if gap == 0:
		var near: Dictionary = travel.get("same_zone", {"fuel": 5, "ticks": 20})
		return {"fuel": int(near["fuel"]), "ticks": int(near["ticks"])}
	var base: Dictionary = travel.get("base", {"fuel": 10, "ticks": 30})
	var step: Dictionary = travel.get("per_zone", {"fuel": 10, "ticks": 30})
	return {"fuel": int(base["fuel"]) + int(step["fuel"]) * gap, "ticks": int(base["ticks"]) + int(step["ticks"]) * gap}


## 이동할 수 있는 천체 ID 목록.
func route_bodies() -> Array:
	return data.get("travel", {}).get("zones", {}).keys()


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


## 그 업그레이드를 해금하는 데 필요한 누적 연구량.
func upgrade_research(id: String) -> int:
	return int(upgrade(id).get("research", 0))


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


## 그 행성의 개성(이름, 특징, 햇빛 세기, 자원 분포, 원주민의 소원).
func planet(body_id: String) -> Dictionary:
	var table: Dictionary = data.get("planets", {})
	var fallback: Dictionary = table.get("default", {})
	var entry: Dictionary = table.get(body_id, {})
	var merged: Dictionary = fallback.duplicate(true)
	for key: Variant in entry:
		merged[key] = entry[key]
	return merged


## 태양광 발전 배율(%). 행성마다 햇빛 세기가 다르다.
func solar_percent(body_id: String) -> int:
	return int(planet(body_id).get("solar_percent", 100))


## 원주민의 소원 {resource, amount, text, thanks}. 없으면 빈 사전.
func wish(body_id: String) -> Dictionary:
	return planet(body_id).get("wish", {})


func wish_research() -> int:
	return int(data.get("natives", {}).get("wish_research", 10))


func helper_mining_bonus() -> int:
	return int(data.get("natives", {}).get("helper_mining_bonus", 1))


func treasure_count() -> int:
	return int(data.get("treasures", {}).get("count", 8))


func treasure_research() -> int:
	return int(data.get("treasures", {}).get("research", 2))


func native_count() -> int:
	return int(data.get("natives", {}).get("count", 5))


func friend_research() -> int:
	return int(data.get("natives", {}).get("friend_research", 3))


## 그 천체에 사는 상상 속 원주민의 이름.
func native_name(body_id: String) -> String:
	var natives: Dictionary = data.get("natives", {})
	return str(natives.get("names", {}).get(body_id, natives.get("default_name", "꼬마 친구")))
