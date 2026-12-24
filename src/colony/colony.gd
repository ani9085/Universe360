extends RefCounted
## 기지(행성 표면 산업) 모듈.
## 계약: create(body_id, world_seed) -> colony
##       apply(state, command) -> {ok, code, message, state}   BUILD, TRANSFER, SET_AUTOPILOT
##       step(state) -> state                                  모든 기지를 고정 tick 으로 진행
## 읽기 전용 도우미: evaluate, placement_problem, cost_shortage, find_deposit_at
##
## 규칙(MVP_SPEC 4장, 모두 게임 가정):
##  * 기지 재고는 비어 있는 채로 시작한다. 건설 비용은 기지 재고에서 낸다(우주선에서 먼저 이전).
##  * 처리 순서는 발전 → 채굴 → 정제 → (부품) → (연료) → 연구, 같은 종류는 시설 ID 숫자 오름차순.
##  * 전력은 저장되지 않고 매 tick 위 순서대로 배분한다. 실제로 가동한 시설만 전력을 쓴다.
##  * 전력·재료·저장 공간이 모자라면 그 시설의 생산은 통째로 멈춘다(부분 소비 없음).
##    예외: 자원 노드 잔량이 채굴량보다 적으면 남은 만큼만 캔다.
##  * 연구소·부품 공장은 건설용 금속 비축분(reserve)을 남기고, 부품·연료는 재고 상한(stock_limit)까지만 만든다.
##    (연구소가 금속을 모두 써 버려 기지가 더 자라지 못하는 교착을 막는 게임 규칙)
##  * 연구 해금은 tick 시작 시점의 전역 연구량으로 정하므로 기지 처리 순서와 무관하다.
##  * apply/step 은 입력 상태를 수정하지 않는다.

const Schema := preload("res://src/contracts/schema.gd")
const Terrain := preload("res://src/colony/terrain_generator.gd")

const STATUS_OK := ""
const NO_POWER := "NO_POWER"
const NO_INPUT := "NO_INPUT"
const STORAGE_FULL := "STORAGE_FULL"
const DEPOSIT_EMPTY := "DEPOSIT_EMPTY"
const RESERVE := "RESERVE"
const STOCKED := "STOCKED"
const REASON_TEXT := {
	"": "가동 중",
	"NO_POWER": "전력 부족",
	"NO_INPUT": "재료 부족",
	"STORAGE_FULL": "저장 공간 부족",
	"DEPOSIT_EMPTY": "노드 고갈",
	"RESERVE": "건설용 자재 비축 중",
	"STOCKED": "재고 충분 — 대기",
}
const STAGES: Array = ["첫 발자국", "작은 캠프", "채굴 캠프", "탐험 기지", "자립 기지", "스스로 자라는 기지"]

var _balance: RefCounted
var _catalog: RefCounted


func _init(balance: RefCounted, catalog: RefCounted = null) -> void:
	_balance = balance
	_catalog = catalog


func create(body_id: String, world_seed: int) -> Dictionary:
	var seed: int = Terrain.colony_seed(world_seed, body_id)
	var colony: Dictionary = Schema.new_colony(body_id, seed, Terrain.GENERATOR_VERSION, _balance.base_capacity())
	colony["deposits"] = Terrain.generate_deposits(body_id, seed, Terrain.GENERATOR_VERSION,
			_balance.planet(body_id).get("deposit_counts", _balance.deposit_counts()), _balance.deposit_amount())
	return colony


func apply(state: Dictionary, command: Dictionary) -> Dictionary:
	match command.get("type"):
		"BUILD":
			return _build(state, command)
		"TRANSFER":
			return _transfer(state, command)
		"SET_AUTOPILOT":
			return _set_autopilot(state, command)
		"BEFRIEND":
			return _befriend(state, command)
		"GIFT":
			return _gift(state, command)
		"COLLECT":
			return _collect(state, command)
		"EXCHANGE":
			return _exchange(state, command)
	return _error(state, "UNKNOWN_COMMAND", "지원하지 않는 기지 명령입니다.")


func step(state: Dictionary) -> Dictionary:
	var next := state.duplicate(true)
	var colonies: Dictionary = next["colonies"]
	if colonies.is_empty():
		return next
	var before: Array = _balance.unlocked(int(next["research"]))
	var colony_ids: Array = colonies.keys()
	colony_ids.sort()
	var gained := 0
	for colony_id: String in colony_ids:
		var report := _process(colonies[colony_id], before)
		gained += int(report["research"])
	if gained > 0:
		next["research"] += gained
		for upgrade_id: String in _balance.unlocked(int(next["research"])):
			if upgrade_id not in before:
				var upgrade: Dictionary = _balance.upgrade(upgrade_id)
				Schema.add_log(next, "UPGRADE", "연구 %d 달성 — %s 해금: %s" % [
						int(upgrade["research"]), upgrade["name"], upgrade["effect"]])
	return next


## 기지의 다음 tick 을 미리 계산한 현황. 상태는 바꾸지 않는다.
## {exists, capacity, used, free, inventory, power_supply, power_used, power_demand,
##  statuses{시설 ID: 사유}, stopped{사유: 개수}, rates{자원: tick 당 증감}, research_rate,
##  counts{종류: 개수}, running, stage, stage_name}
func evaluate(state: Dictionary, colony_id: String) -> Dictionary:
	var colonies: Dictionary = state.get("colonies", {})
	if not colonies.has(colony_id):
		return {"exists": false}
	var colony: Dictionary = colonies[colony_id].duplicate(true)
	var inventory_before: Dictionary = colony["inventory"].duplicate()
	var used_before: int = Schema.total(inventory_before)
	var report := _process(colony, _balance.unlocked(int(state["research"])))
	var rates := {}
	for resource: String in Schema.RESOURCES:
		var delta: int = Schema.amount(colony["inventory"], resource) - Schema.amount(inventory_before, resource)
		if delta != 0:
			rates[resource] = delta
	var counts := {}
	var demand := 0
	for building: Dictionary in colony["buildings"]:
		counts[building["type"]] = int(counts.get(building["type"], 0)) + 1
		var power: int = int(_balance.building(building["type"]).get("power", 0))
		if power < 0:
			demand -= power
	var stopped := {}
	var running := 0
	for building_id: String in report["statuses"]:
		var reason: String = report["statuses"][building_id]
		if reason == STATUS_OK:
			running += 1
		else:
			stopped[reason] = int(stopped.get(reason, 0)) + 1
	var stage := _stage(colonies[colony_id], counts, report, state)
	return {
		"exists": true, "capacity": int(colony["capacity"]), "used": used_before,
		"free": int(colony["capacity"]) - used_before, "inventory": inventory_before,
		"power_supply": report["power_supply"], "power_used": report["power_used"], "power_demand": demand,
		"statuses": report["statuses"], "stopped": stopped, "rates": rates,
		"research_rate": report["research"], "counts": counts, "running": running,
		"solar_percent": _balance.solar_percent(colony["body_id"]), "helped": colony.get("helped", false),
		"stage": stage, "stage_name": STAGES[stage],
	}


## 건설 위치·종류 검사. {code, message, deposit_id} — code 가 "OK" 면 배치 가능.
func placement_problem(state: Dictionary, colony_id: Variant, type: Variant, grid_x: Variant,
		grid_y: Variant, requested_deposit: Variant = null) -> Dictionary:
	var colonies: Dictionary = state.get("colonies", {})
	if not colony_id is String or not colonies.has(colony_id):
		return _placement("INVALID_TARGET", "기지를 찾을 수 없습니다.")
	if not _balance.has_building(type):
		return _placement("INVALID_TARGET", "알 수 없는 시설입니다.")
	var colony: Dictionary = colonies[colony_id]
	var unlocked: Array = _balance.unlocked(int(state["research"]))
	var required: String = _balance.required_upgrade(type)
	if not required.is_empty() and required not in unlocked:
		var upgrade: Dictionary = _balance.upgrade(required)
		return _placement("LOCKED", "%s은(는) 연구 %d에서 해금됩니다 (%s)." % [
				_balance.building_name(type), int(upgrade.get("research", 0)), upgrade.get("name", required)])
	if typeof(grid_x) != TYPE_INT or typeof(grid_y) != TYPE_INT or not Terrain.in_grid(grid_x, grid_y):
		return _placement("INVALID_PLACEMENT", "착륙 구역 밖에는 지을 수 없습니다.")
	if Terrain.is_pad(grid_x, grid_y):
		return _placement("INVALID_PLACEMENT", "착륙장 위에는 지을 수 없습니다.")
	if Terrain.native_cells(colony["body_id"], colony["seed"], colony["generator_version"], _balance.native_count(),
			colony["deposits"]).has(grid_y * Terrain.GRID + grid_x):
		return _placement("INVALID_PLACEMENT", "%s의 집이 있는 곳이에요. 다른 자리에 지어요." % _balance.native_name(colony["body_id"]))
	if not Terrain.is_buildable(colony["body_id"], colony["seed"], colony["generator_version"], grid_x, grid_y):
		return _placement("INVALID_PLACEMENT", "경사가 급해서 지을 수 없는 곳입니다.")
	for building: Dictionary in colony["buildings"]:
		if building["grid_x"] == grid_x and building["grid_y"] == grid_y:
			return _placement("INVALID_PLACEMENT", "이미 시설이 있는 칸입니다.")
	var deposit := find_deposit_at(colony, grid_x, grid_y)
	var needs_deposit: bool = _balance.building(type).get("needs_deposit", false)
	if not needs_deposit:
		if not deposit.is_empty():
			return _placement("INVALID_PLACEMENT", "자원 노드 위에는 채굴기만 지을 수 있습니다.")
		if requested_deposit != null:
			return _placement("INVALID_PLACEMENT", "이 시설은 자원 노드를 지정할 수 없습니다.")
		return _placement("OK", "")
	if deposit.is_empty():
		return _placement("INVALID_PLACEMENT", "%s은(는) 자원 노드 위에만 지을 수 있습니다." % _balance.building_name(type))
	if requested_deposit != null and requested_deposit != deposit["id"]:
		return _placement("INVALID_PLACEMENT", "지정한 자원 노드가 이 칸에 없습니다.")
	var rule: Dictionary = _balance.mineable(deposit["resource"])
	var resource_name: String = Schema.resource_name(deposit["resource"])
	if not rule["known"]:
		return _placement("INVALID_PLACEMENT", "%s 노드는 채굴할 수 없습니다." % resource_name)
	if not str(rule["upgrade"]).is_empty() and rule["upgrade"] not in unlocked:
		var needed: Dictionary = _balance.upgrade(rule["upgrade"])
		return _placement("LOCKED", "%s 채굴은 연구 %d에서 해금됩니다 (%s)." % [
				resource_name, int(needed.get("research", 0)), needed.get("name", rule["upgrade"])])
	return _placement("OK", "", deposit["id"])


## 건설 비용 중 기지 재고에 모자란 양. {자원: 부족량}
func cost_shortage(colony: Dictionary, type: String) -> Dictionary:
	var shortage := {}
	var cost: Dictionary = _balance.cost(type)
	for resource: String in cost:
		var missing: int = int(cost[resource]) - Schema.amount(colony["inventory"], resource)
		if missing > 0:
			shortage[resource] = missing
	return shortage


static func find_deposit_at(colony: Dictionary, grid_x: int, grid_y: int) -> Dictionary:
	for deposit: Dictionary in colony["deposits"]:
		if deposit["grid_x"] == grid_x and deposit["grid_y"] == grid_y:
			return deposit
	return {}


static func find_deposit(colony: Dictionary, deposit_id: Variant) -> Dictionary:
	for deposit: Dictionary in colony["deposits"]:
		if deposit["id"] == deposit_id:
			return deposit
	return {}


static func reason_text(reason: String) -> String:
	return REASON_TEXT.get(reason, reason)


static func format_cost(cost: Dictionary) -> String:
	var parts: Array = []
	for resource: String in Schema.RESOURCES:
		if cost.has(resource):
			parts.append("%s %d" % [Schema.resource_name(resource), int(cost[resource])])
	return ", ".join(parts)


func colony_name(colony_id: String) -> String:
	if _catalog != null and _catalog.has_body(colony_id):
		return "%s 기지" % _catalog.short_name(colony_id)
	return "%s 기지" % colony_id


func _build(state: Dictionary, command: Dictionary) -> Dictionary:
	var colony_id: Variant = command.get("colony_id")
	var type: Variant = command.get("building_type")
	var grid_x: Variant = command.get("grid_x")
	var grid_y: Variant = command.get("grid_y")
	var problem := placement_problem(state, colony_id, type, grid_x, grid_y, command.get("deposit_id"))
	if problem["code"] != "OK":
		return _error(state, problem["code"], problem["message"])
	var shortage := cost_shortage(state["colonies"][colony_id], type)
	if not shortage.is_empty():
		var missing: Array = []
		for resource: String in shortage:
			missing.append("%s %d" % [Schema.resource_name(resource), shortage[resource]])
		return _error(state, "INSUFFICIENT_RESOURCE", "%s 건설 비용이 기지에 모자랍니다: %s 부족. 우주선에서 자원을 옮겨 주세요." % [
				_balance.building_name(type), ", ".join(missing)])
	var next := state.duplicate(true)
	var colony: Dictionary = next["colonies"][colony_id]
	var inventory: Dictionary = colony["inventory"]
	var cost: Dictionary = _balance.cost(type)
	for resource: String in cost:
		inventory[resource] = Schema.amount(inventory, resource) - int(cost[resource])
	var building_id := "b%d" % int(next["next_entity_id"])
	next["next_entity_id"] += 1
	colony["buildings"].append({
		"id": building_id, "type": type, "grid_x": grid_x, "grid_y": grid_y, "deposit_id": problem["deposit_id"],
	})
	colony["capacity"] += int(_balance.building(type).get("capacity", 0))
	var message := "%s을(를) 건설했습니다." % _balance.building_name(type)
	if command.get("autonomous", false):
		Schema.add_log(next, "AUTO_BUILD", "%s 자율 건설: %s" % [colony_name(colony_id), _balance.building_name(type)], colony["body_id"])
	return Schema.result(true, "OK", message, next)


func _transfer(state: Dictionary, command: Dictionary) -> Dictionary:
	var colony_id: Variant = command.get("colony_id")
	var colonies: Dictionary = state.get("colonies", {})
	if not colony_id is String or not colonies.has(colony_id):
		return _error(state, "INVALID_TARGET", "기지를 찾을 수 없습니다.")
	var resource: Variant = command.get("resource")
	if resource not in Schema.RESOURCES:
		return _error(state, "INVALID_TARGET", "옮길 수 없는 자원입니다.")
	var amount: Variant = command.get("amount")
	if typeof(amount) != TYPE_INT or amount <= 0:
		return _error(state, "INVALID_TARGET", "옮길 양은 1 이상의 정수여야 합니다.")
	var direction: Variant = command.get("direction")
	if direction not in ["ship_to_colony", "colony_to_ship"]:
		return _error(state, "INVALID_TARGET", "이전 방향이 올바르지 않습니다.")
	var name: String = Schema.resource_name(resource)
	var next := state.duplicate(true)
	var ship: Dictionary = next["ship"]
	var cargo: Dictionary = ship["cargo"]
	var colony: Dictionary = next["colonies"][colony_id]
	var inventory: Dictionary = colony["inventory"]
	if resource == "fuel":
		if direction != "colony_to_ship":
			return _error(state, "INVALID_TARGET", "연료는 기지에서 우주선으로만 옮길 수 있습니다.")
		if Schema.amount(inventory, "fuel") < amount:
			return _error(state, "INSUFFICIENT_RESOURCE", "기지에 연료가 %d밖에 없습니다." % Schema.amount(inventory, "fuel"))
		if ship["fuel"] + amount > _balance.fuel_capacity_for(state):
			return _error(state, "CAPACITY_EXCEEDED", "연료 탱크가 넘칩니다. 남은 공간 %d." % (_balance.fuel_capacity_for(state) - ship["fuel"]))
		inventory["fuel"] = Schema.amount(inventory, "fuel") - amount
		ship["fuel"] += amount
		return Schema.result(true, "OK", "연료 %d을(를) 우주선에 채웠습니다." % amount, next)
	if direction == "ship_to_colony":
		if Schema.amount(cargo, resource) < amount:
			return _error(state, "INSUFFICIENT_RESOURCE", "우주선에 %s이(가) %d밖에 없습니다." % [name, Schema.amount(cargo, resource)])
		var free: int = int(colony["capacity"]) - Schema.total(inventory)
		if amount > free:
			return _error(state, "CAPACITY_EXCEEDED", "기지 저장 공간이 모자랍니다. 남은 공간 %d. 창고를 지으면 늘어납니다." % free)
		cargo[resource] = Schema.amount(cargo, resource) - amount
		inventory[resource] = Schema.amount(inventory, resource) + amount
		return Schema.result(true, "OK", "%s %d을(를) 기지로 옮겼습니다." % [name, amount], next)
	if Schema.amount(inventory, resource) < amount:
		return _error(state, "INSUFFICIENT_RESOURCE", "기지에 %s이(가) %d밖에 없습니다." % [name, Schema.amount(inventory, resource)])
	var room: int = _balance.cargo_capacity() - Schema.total(cargo)
	if amount > room:
		return _error(state, "CAPACITY_EXCEEDED", "우주선 화물칸이 모자랍니다. 남은 공간 %d." % room)
	inventory[resource] = Schema.amount(inventory, resource) - amount
	cargo[resource] = Schema.amount(cargo, resource) + amount
	return Schema.result(true, "OK", "%s %d을(를) 우주선으로 옮겼습니다." % [name, amount], next)


func _set_autopilot(state: Dictionary, command: Dictionary) -> Dictionary:
	var colony_id: Variant = command.get("colony_id")
	var colonies: Dictionary = state.get("colonies", {})
	if not colony_id is String or not colonies.has(colony_id):
		return _error(state, "INVALID_TARGET", "기지를 찾을 수 없습니다.")
	var enabled: Variant = command.get("enabled")
	if typeof(enabled) != TYPE_BOOL:
		return _error(state, "INVALID_TARGET", "자율 운영 설정이 올바르지 않습니다.")
	var required: String = str(_balance.autonomy().get("requires", ""))
	if enabled and not required.is_empty() and required not in _balance.unlocked(int(state["research"])):
		var upgrade: Dictionary = _balance.upgrade(required)
		return _error(state, "LOCKED", "자율 운영은 연구 %d에서 해금됩니다 (%s)." % [
				int(upgrade.get("research", 0)), upgrade.get("name", required)])
	var next := state.duplicate(true)
	next["colonies"][colony_id]["autopilot"] = enabled
	var message := "%s 자율 운영을 %s." % [colony_name(colony_id), "켰습니다" if enabled else "껐습니다"]
	Schema.add_log(next, "AUTOPILOT", message, next["colonies"][colony_id]["body_id"])
	return Schema.result(true, "OK", message, next)


## 그 천체의 원주민과 친구가 된다. 처음 사귈 때 한 번만 연구를 얻는다(게임 속 상상 설정).
func _befriend(state: Dictionary, command: Dictionary) -> Dictionary:
	var colony_id: Variant = command.get("colony_id")
	var colonies: Dictionary = state.get("colonies", {})
	if not colony_id is String or not colonies.has(colony_id):
		return _error(state, "INVALID_TARGET", "기지를 찾을 수 없습니다.")
	var native_id: Variant = command.get("native_id")
	if typeof(native_id) != TYPE_INT or native_id < 0 or native_id >= _balance.native_count():
		return _error(state, "INVALID_TARGET", "그런 원주민은 없어요.")
	if native_id in colonies[colony_id]["friends"]:
		return _error(state, "INVALID_TARGET", "이미 친구예요.")
	var next := state.duplicate(true)
	var colony: Dictionary = next["colonies"][colony_id]
	colony["friends"].append(native_id)
	colony["friends"].sort()
	var gained: int = _balance.friend_research()
	next["research"] += gained
	colony["research"] += gained
	var message := "%s와(과) 친구가 되었어요! 행성 이야기를 들려줘서 연구 +%d" % [_balance.native_name(colony["body_id"]), gained]
	Schema.add_log(next, "FRIEND", message, colony["body_id"])
	return Schema.result(true, "OK", message, next)


## 원주민의 소원을 들어준다. 선물은 우주선 화물에서 먼저, 모자라면 기지 재고에서 낸다.
## 원주민은 답례를 주고(우주선 화물로), 그 뒤로 채굴을 도와준다. 한 행성에 한 번.
func _gift(state: Dictionary, command: Dictionary) -> Dictionary:
	var colony_id: Variant = command.get("colony_id")
	var colonies: Dictionary = state.get("colonies", {})
	if not colony_id is String or not colonies.has(colony_id):
		return _error(state, "INVALID_TARGET", "기지를 찾을 수 없습니다.")
	var body_id: String = colonies[colony_id]["body_id"]
	var native: String = _balance.native_name(body_id)
	var wish: Dictionary = _balance.wish(body_id)
	if wish.is_empty():
		return _error(state, "INVALID_TARGET", "이 행성의 친구들은 지금 바라는 것이 없어요.")
	if colonies[colony_id].get("helped", false):
		return _error(state, "INVALID_TARGET", "%s의 소원은 이미 들어줬어요." % native)
	if colonies[colony_id]["friends"].is_empty():
		return _error(state, "LOCKED", "먼저 %s와(과) 친구가 되어야 소원을 알 수 있어요." % native)
	var resource: String = wish["resource"]
	var amount: int = int(wish["amount"])
	var name: String = Schema.resource_name(resource)
	var next := state.duplicate(true)
	var colony: Dictionary = next["colonies"][colony_id]
	var cargo: Dictionary = next["ship"]["cargo"]
	var inventory: Dictionary = colony["inventory"]
	var have: int = Schema.amount(cargo, resource) + Schema.amount(inventory, resource)
	if have < amount:
		return _error(state, "INSUFFICIENT_RESOURCE", "%s이(가) %d 필요한데 %d밖에 없어요. 다른 행성에서 구해 올 수 있어요." % [name, amount, have])
	var from_cargo: int = mini(Schema.amount(cargo, resource), amount)
	cargo[resource] = Schema.amount(cargo, resource) - from_cargo
	inventory[resource] = Schema.amount(inventory, resource) - (amount - from_cargo)
	colony["helped"] = true
	var gained: int = _balance.wish_research()
	next["research"] += gained
	colony["research"] += gained
	var message := "%s의 소원을 들어줬어요! %s" % [native, str(wish.get("thanks", ""))]
	var answer: Dictionary = _balance.planet(body_id).get("answer", {})
	if not answer.is_empty():
		var room: int = _balance.cargo_capacity() - Schema.total(cargo)
		var given: int = mini(int(answer["amount"]), room)
		if given > 0:
			cargo[answer["resource"]] = Schema.amount(cargo, answer["resource"]) + given
			message += " (%s +%d)" % [Schema.resource_name(answer["resource"]), given]
	message += " 이제 %s가 채굴을 도와주고, 길동무가 되어 함께 여행해요." % native
	Schema.add_log(next, "WISH", message, body_id)
	return Schema.result(true, "OK", message, next)


## 문화교류 미니게임의 결과를 받는다. stars(0~3)만큼 연료가 차고, 최고 기록이 오르면 연료 탱크가 커진다.
## 별을 받으면 친구들이 잠시 쉰다(cooldown). 별 0개는 다시 도전할 수 있다.
func _exchange(state: Dictionary, command: Dictionary) -> Dictionary:
	var colony_id: Variant = command.get("colony_id")
	var colonies: Dictionary = state.get("colonies", {})
	if not colony_id is String or not colonies.has(colony_id):
		return _error(state, "INVALID_TARGET", "기지를 찾을 수 없습니다.")
	var config: Dictionary = _balance.exchange()
	var stars: Variant = command.get("stars")
	if typeof(stars) != TYPE_INT or stars < 0 or stars > int(config.get("max_stars", 3)):
		return _error(state, "INVALID_TARGET", "문화교류 결과가 올바르지 않습니다.")
	var native: String = _balance.native_name(colonies[colony_id]["body_id"])
	if colonies[colony_id]["friends"].is_empty():
		return _error(state, "LOCKED", "먼저 %s와(과) 인사해서 친구가 되어야 문화교류를 할 수 있어요." % native)
	var wait: int = exchange_wait(state, colony_id)
	if wait > 0:
		return _error(state, "LOCKED", "%s가 쉬고 있어요. %d초 뒤에 다시 놀 수 있어요." % [native, wait])
	if stars == 0:
		return Schema.result(true, "OK", "아쉬워요! 다시 한 번 해 봐요.", state.duplicate(true))
	var next := state.duplicate(true)
	var colony: Dictionary = next["colonies"][colony_id]
	var improved: bool = stars > int(colony["stars"])
	colony["stars"] = maxi(int(colony["stars"]), stars)
	colony["last_exchange"] = int(next["tick"])
	var capacity: int = _balance.fuel_capacity_for(next)
	var gained: int = mini(stars * int(config.get("fuel_per_star", 15)), maxi(capacity - int(next["ship"]["fuel"]), 0))
	next["ship"]["fuel"] += gained
	var message := "%s와(과) 문화교류 %s 연료 +%d" % [native, "★".repeat(stars), gained]
	if improved:
		message += " — 연료 탱크가 %d(으)로 커졌어요! 더 먼 곳까지 갈 수 있어요." % capacity
	Schema.add_log(next, "EXCHANGE", message, colony["body_id"])
	return Schema.result(true, "OK", message, next)


## 다음 문화교류까지 남은 시간(tick). 지금 할 수 있으면 0.
func exchange_wait(state: Dictionary, colony_id: String) -> int:
	var colonies: Dictionary = state.get("colonies", {})
	if not colonies.has(colony_id):
		return 0
	var last: int = int(colonies[colony_id].get("last_exchange", -1))
	if last < 0:
		return 0
	return maxi(last + int(_balance.exchange().get("cooldown_ticks", 60)) - int(state["tick"]), 0)


## 행성에 숨은 보물을 찾는다. 찾을 때마다 연구가 조금 오른다.
func _collect(state: Dictionary, command: Dictionary) -> Dictionary:
	var colony_id: Variant = command.get("colony_id")
	var colonies: Dictionary = state.get("colonies", {})
	if not colony_id is String or not colonies.has(colony_id):
		return _error(state, "INVALID_TARGET", "기지를 찾을 수 없습니다.")
	var item_id: Variant = command.get("item_id")
	if typeof(item_id) != TYPE_INT or item_id < 0 or item_id >= _balance.treasure_count():
		return _error(state, "INVALID_TARGET", "그런 보물은 없어요.")
	if item_id in colonies[colony_id]["found"]:
		return _error(state, "INVALID_TARGET", "이미 찾은 보물이에요.")
	var next := state.duplicate(true)
	var colony: Dictionary = next["colonies"][colony_id]
	colony["found"].append(item_id)
	colony["found"].sort()
	var gained: int = _balance.treasure_research()
	next["research"] += gained
	colony["research"] += gained
	var treasure: String = str(_balance.planet(colony["body_id"]).get("treasure", "보물"))
	var message := "%s을(를) 찾았어요! (%d/%d) 연구 +%d" % [treasure, colony["found"].size(), _balance.treasure_count(), gained]
	if colony["found"].size() >= _balance.treasure_count():
		Schema.add_log(next, "TREASURE", "%s의 %s을(를) 모두 찾았어요!" % [colony_name(colony_id), treasure], colony["body_id"])
	return Schema.result(true, "OK", message, next)


## 기지 하나의 1 tick. colony 를 직접 수정한다(호출자가 복사본을 넘긴다).
func _process(colony: Dictionary, unlocked: Array) -> Dictionary:
	var inventory: Dictionary = colony["inventory"]
	var capacity: int = int(colony["capacity"])
	var by_type := {}
	var supply := 0
	var statuses := {}
	var solar_percent: int = _balance.solar_percent(colony["body_id"])
	for building: Dictionary in colony["buildings"]:
		var type: String = building["type"]
		if not by_type.has(type):
			by_type[type] = []
		by_type[type].append(building)
		var power: int = int(_balance.building(type).get("power", 0))
		if power > 0:
			supply += int(power * solar_percent / 100)
		if power >= 0:
			statuses[building["id"]] = STATUS_OK
	var available := supply
	var research := 0
	var mining_bonus: int = _balance.mining_bonus(unlocked)
	if colony.get("helped", false):
		mining_bonus += _balance.helper_mining_bonus()
	for type: String in _balance.process_order():
		if not by_type.has(type):
			continue
		var definition: Dictionary = _balance.building(type)
		var need: int = -int(definition.get("power", 0))
		if need <= 0:
			continue
		var group: Array = by_type[type]
		group.sort_custom(_by_numeric_id)
		for building: Dictionary in group:
			var reason := STATUS_OK
			if available < need:
				reason = NO_POWER
			elif definition.has("mine"):
				reason = _mine(colony, building, int(definition["mine"]) + mining_bonus, capacity,
						definition.get("stock_limit", {}))
			else:
				reason = _craft(inventory, definition, capacity)
				if reason == STATUS_OK:
					var gained: int = int(definition.get("research", 0))
					research += gained
					colony["research"] += gained
			if reason == STATUS_OK:
				available -= need
			statuses[building["id"]] = reason
	colony["upgrades"] = unlocked.duplicate()
	return {"power_supply": supply, "power_used": supply - available, "statuses": statuses, "research": research}


func _mine(colony: Dictionary, building: Dictionary, rate: int, capacity: int, limits: Dictionary) -> String:
	var deposit := find_deposit(colony, building["deposit_id"])
	if deposit.is_empty() or int(deposit["remaining"]) <= 0:
		return DEPOSIT_EMPTY
	var amount: int = mini(rate, int(deposit["remaining"]))
	var inventory: Dictionary = colony["inventory"]
	if limits.has(deposit["resource"]) and Schema.amount(inventory, deposit["resource"]) >= int(limits[deposit["resource"]]):
		return STOCKED
	if Schema.total(inventory) + amount > capacity:
		return STORAGE_FULL
	deposit["remaining"] -= amount
	var resource: String = deposit["resource"]
	inventory[resource] = Schema.amount(inventory, resource) + amount
	return STATUS_OK


func _craft(inventory: Dictionary, definition: Dictionary, capacity: int) -> String:
	var inputs: Dictionary = definition.get("inputs", {})
	var outputs: Dictionary = definition.get("outputs", {})
	var consumed := 0
	for resource: String in inputs:
		if Schema.amount(inventory, resource) < int(inputs[resource]):
			return NO_INPUT
		consumed += int(inputs[resource])
	var reserve: Dictionary = definition.get("reserve", {})
	for resource: String in reserve:
		if Schema.amount(inventory, resource) - int(inputs.get(resource, 0)) < int(reserve[resource]):
			return RESERVE
	var limits: Dictionary = definition.get("stock_limit", {})
	for resource: String in limits:
		if Schema.amount(inventory, resource) >= int(limits[resource]):
			return STOCKED
	var produced := 0
	for resource: String in outputs:
		produced += int(outputs[resource])
	if Schema.total(inventory) - consumed + produced > capacity:
		return STORAGE_FULL
	for resource: String in inputs:
		inventory[resource] = Schema.amount(inventory, resource) - int(inputs[resource])
	for resource: String in outputs:
		inventory[resource] = Schema.amount(inventory, resource) + int(outputs[resource])
	return STATUS_OK


func _stage(colony: Dictionary, counts: Dictionary, report: Dictionary, state: Dictionary) -> int:
	if colony["buildings"].is_empty():
		return 0
	var stage := 1
	if int(counts.get("miner", 0)) > 0 and int(counts.get("solar", 0)) > 0:
		stage = 2
	if stage == 2 and int(counts.get("refiner", 0)) > 0 and int(counts.get("lab", 0)) > 0:
		stage = 3
	if stage == 3 and int(counts.get("assembler", 0)) > 0:
		stage = 4
	var required: String = str(_balance.autonomy().get("requires", ""))
	if stage == 4 and colony.get("autopilot", false) and required in _balance.unlocked(int(state["research"])):
		stage = 5
	return stage


static func _by_numeric_id(a: Dictionary, b: Dictionary) -> bool:
	return _numeric_id(a["id"]) < _numeric_id(b["id"])


static func _numeric_id(id: String) -> int:
	return int(id.substr(1)) if id.length() > 1 and id.substr(1).is_valid_int() else 0


func _placement(code: String, message: String, deposit_id: Variant = null) -> Dictionary:
	return {"code": code, "message": message, "deposit_id": deposit_id}


func _error(state: Dictionary, code: String, message: String) -> Dictionary:
	return Schema.result(false, code, message, state.duplicate(true))
