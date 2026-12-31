extends RefCounted
## 게임 규칙 수치(data/balance/balance.json) 접근자. 모든 값은 게임 가정이다.

const Say := preload("res://src/core/say.gd")
const JsonUtil := preload("res://src/core/json_util.gd")
const Exo := preload("res://src/catalog/exo_catalog.gd")
const Own := preload("res://src/content/own_world.gd")
const EARTH := "sol.earth"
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
		balance.error = loaded["error"] if not loaded["ok"] else Say.t("밸런스 파일 형식이 올바르지 않습니다.")
		push_error("balance: %s" % balance.error)
	return balance


func start() -> Dictionary:
	return data.get("start", {})


func fuel_capacity() -> int:
	return int(data.get("ship", {}).get("fuel_capacity", 100))


## 연료 탱크 용량. 모든 곳의 친밀도 단계를 더한 만큼 커진다.
func fuel_capacity_for(state: Dictionary) -> int:
	return fuel_capacity() + total_levels(state) * fuel_capacity_step()


## 친밀도 한 단계에 커지는 탱크
func fuel_capacity_step() -> int:
	return int(_bond().get("capacity_per_level", 10))


# ── 친밀도 ──

func _bond() -> Dictionary:
	return data.get("bond", {})


func bond_levels() -> Array:
	return _bond().get("levels", [{"name": Say.t("낯선 사이"), "points": 0, "fuel_percent": 100}])


## 점수에 맞는 친밀도 단계(0부터).
func bond_level(points: int) -> int:
	var level := 0
	var levels := bond_levels()
	for index: int in range(levels.size()):
		if points >= int(levels[index]["points"]):
			level = index
	return level


func bond_level_name(level: int) -> String:
	var levels := bond_levels()
	return str(levels[clampi(level, 0, levels.size() - 1)]["name"])


## 다음 단계까지 필요한 누적 점수. 마지막 단계면 -1.
func next_level_points(points: int) -> int:
	for entry: Dictionary in bond_levels():
		if points < int(entry["points"]):
			return int(entry["points"])
	return -1


## 외계행성은 수천 곳이라, 우체통을 세운 곳 셋마다 한 단계로 친다.
func total_levels(state: Dictionary) -> int:
	var sum := 0
	var boxes := 0
	for id: String in state.get("bonds", {}):
		var bond: Dictionary = state["bonds"][id]
		if Exo.has(id):
			boxes += int(has_box(id, bond))
		else:
			sum += bond_level(int(bond.get("points", 0)))
	return sum + boxes / int(data.get("exo", {}).get("boxes_per_level", 3))


# ── 외계행성의 우체통 ──

## 이웃 모두와 인사하고 놀이에서 별을 하나라도 따면 그곳에 우체통이 선다.
func has_box(id: String, bond: Dictionary) -> bool:
	return Exo.has(id) and int(bond.get("best", 0)) >= 1 and (bond.get("greeted", []) as Array).size() >= native_count(id)


## 우체통을 세우면 이웃들이 채워 주는 연료
func box_fuel() -> int:
	return int(data.get("exo", {}).get("box_fuel", 12))


## 우체통을 세운 외계행성들
func boxes(state: Dictionary) -> Array:
	var bonds: Dictionary = state.get("bonds", {})
	return bonds.keys().filter(func(id: String) -> bool: return has_box(id, bonds[id]))


func level_fuel_percent(level: int) -> int:
	var levels := bond_levels()
	return int(levels[clampi(level, 0, levels.size() - 1)].get("fuel_percent", 100))


func bond_points(kind: String) -> int:
	return int(_bond().get("points", {}).get(kind, 0))


func bond_research(kind: String) -> int:
	return int(_bond().get("research", {}).get(kind, 0))


func max_stars() -> int:
	return int(_bond().get("max_stars", 3))


## 이 단계가 되면 단짝 편지가 온다.
func letter_level() -> int:
	return int(_bond().get("letter_level", 3))


## 이 단계부터 이웃과 나란히 앉아 별을 볼 수 있다.
func gaze_level() -> int:
	return int(_bond().get("gaze_level", 1))


func game_rest_ticks(hero_id: String = "") -> int:
	return int(_bond().get("game_rest_ticks", 30)) * perk(hero_id, "rest_percent", 100) / 100


func relay() -> Dictionary:
	return data.get("relay", {})


func trip() -> Dictionary:
	return data.get("trip", {})


## 행성 돌림판 {rest_ticks, slots[{kind, amount}]}
func wheel() -> Dictionary:
	return data.get("wheel", {})


## 내 별과 내 행성 {fare, least_mail, most, pad_m, gift_level, fuel_most, fuel_ticks}
func home() -> Dictionary:
	return data.get("home", {})


## 탐험 수첩 {fuel, page_fuel, ranks[{from, name}]}
func stamps() -> Dictionary:
	return data.get("stamps", {})


## 가는 길에 연료가 떨어졌을 때의 규칙 수치
func drift() -> Dictionary:
	return data.get("drift", {})


## 주인공의 특기 수치. 없으면 fallback.
func perk(hero_id: String, key: String, fallback: int = 0) -> int:
	return int(data.get("heroes", {}).get(hero_id, {}).get(key, fallback))


func resupply_fuel() -> int:
	return int(data.get("resupply", {}).get("fuel_floor", fuel_capacity()))


func cargo_capacity() -> int:
	return int(data.get("ship", {}).get("cargo_capacity", 200))


func hours_per_tick() -> float:
	return float(data.get("time", {}).get("hours_per_tick", 1))


func epoch_jd() -> float:
	return float(data.get("time", {}).get("epoch_jd", 2451545.0))


## 두 천체 사이의 이동 규칙 {fuel, ticks}. 갈 수 없으면 빈 사전.
## 우표값은 받는 곳마다 정해져 있고, 같은 식구(지구와 달, 목성의 달끼리…)는 더 싸다(게임 규칙).
func route(from_id: String, to_id: String, hero_id: String = "") -> Dictionary:
	var travel: Dictionary = data.get("travel", {})
	var places: Dictionary = travel.get("places", {})
	if from_id == to_id or not has_route(to_id):
		return {}
	var fare: Dictionary = home()["fare"] if to_id == Own.PLANET else (places[to_id] if places.has(to_id) else Exo.fare(to_id, travel.get("exo", {})))
	for family: Array in travel.get("families", []):
		if from_id in family and to_id in family:
			fare = travel.get("near", fare)
	if (Exo.has(to_id) or Exo.has(from_id)) and Exo.host_index(from_id) == Exo.host_index(to_id):
		fare = travel.get("near", fare)
	var percent := perk(hero_id, "fuel_percent", 100)
	return {"fuel": int(ceil(int(fare["fuel"]) * percent / 100.0)), "ticks": int(fare["ticks"])}


## 이름난 길목의 ID 목록. 외계행성은 너무 많아서 들어 있지 않다(has_route 로 묻는다).
func route_bodies() -> Array:
	return data.get("travel", {}).get("places", {}).keys()


## 우체국 배가 갈 수 있는 곳인지
func has_route(id: Variant) -> bool:
	return id is String and (data.get("travel", {}).get("places", {}).has(id) or Exo.has(id) or id == Own.PLANET)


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


## 그 행성의 규칙 수치(발전 세기, 자원 분포, 답례). 글은 worlds.json 에 있다.
func planet(body_id: String) -> Dictionary:
	var table: Dictionary = data.get("planets", {})
	var merged: Dictionary = table.get("default", {}).duplicate(true)
	var entry: Dictionary = table.get(body_id, {})
	for key: Variant in entry:
		merged[key] = entry[key]
	return merged


## 발전 배율(%). 행성마다 햇빛이나 땅의 열이 다르다.
func solar_percent(body_id: String) -> int:
	return int(planet(body_id).get("solar_percent", 100))


func helper_mining_bonus() -> int:
	return int(data.get("neighbours", {}).get("helper_mining_bonus", 1))


## 한 곳에 사는 이웃 수. 외계행성에는 셋이 산다.
func native_count(id: String = "") -> int:
	if id == Own.PLANET:
		return 0
	if Exo.has(id):
		return int(data.get("exo", {}).get("neighbours", 3))
	return int(data.get("neighbours", {}).get("count", 5))


## 인사할 수 있는 이웃 수. 지구에는 집이 다섯 채뿐이고, 여섯째는 우체국 옆에서 지낸다.
func folk_count(id: String = "") -> int:
	return native_count(id) + (1 if id == EARTH else 0)


## 한 곳에 숨은 물건 수.
func found_count(id: String = "") -> int:
	if id == Own.PLANET:
		return 0
	if Exo.has(id):
		return int(data.get("exo", {}).get("found", 3))
	return int(data.get("found", {}).get("count", 5))
