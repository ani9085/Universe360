extends RefCounted
## 기지(행성 표면 산업) 모듈.
## 계약: create(body_id, world_seed) -> colony
##       apply(state, command) -> {ok, code, message, state}   BUILD, TRANSFER, SET_AUTOPILOT
##       (이웃과의 인사·부탁·놀이는 src/bond/bond.gd)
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

const Say := preload("res://src/core/say.gd")
const Schema := preload("res://src/contracts/schema.gd")
const Terrain := preload("res://src/colony/terrain_generator.gd")
const Scenery := preload("res://src/colony/scenery.gd")
const Korean := preload("res://src/core/korean.gd")

const STATUS_OK := ""
const NO_POWER := "NO_POWER"
const NO_INPUT := "NO_INPUT"
const STORAGE_FULL := "STORAGE_FULL"
const DEPOSIT_EMPTY := "DEPOSIT_EMPTY"
const RESERVE := "RESERVE"
const STOCKED := "STOCKED"
const REASON_TEXT := {
	"": "일하고 있어요",
	"NO_POWER": "전기가 모자라요",
	"NO_INPUT": "재료가 모자라요",
	"STORAGE_FULL": "창고가 가득 찼어요",
	"DEPOSIT_EMPTY": "더미를 다 캤어요",
	"RESERVE": "지을 때 쓸 재료를 남겨 뒀어요",
	"STOCKED": "넉넉해서 쉬고 있어요",
}
const STAGES: Array = ["첫 발자국", "작은 캠프", "채굴 캠프", "탐험 기지", "자립 기지", "스스로 자라는 기지"]

var _balance: RefCounted
var _catalog: RefCounted
var _worlds: RefCounted


func _init(balance: RefCounted, catalog: RefCounted = null, worlds: RefCounted = null) -> void:
	_balance = balance
	_catalog = catalog
	_worlds = worlds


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
	return _error(state, "UNKNOWN_COMMAND", Say.t("모르는 기지 명령이에요."))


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
		var report := _process(colonies[colony_id], before, _helped(next, colony_id))
		gained += int(report["research"])
	if gained > 0:
		next["research"] += gained
		for upgrade_id: String in _balance.unlocked(int(next["research"])):
			if upgrade_id not in before:
				var upgrade: Dictionary = _balance.upgrade(upgrade_id)
				Schema.add_log(next, "UPGRADE", Say.t("새 기술 '%s' 연구를 마쳤어요. %s") % [upgrade["name"], upgrade["effect"]])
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
	var report := _process(colony, _balance.unlocked(int(state["research"])), _helped(state, colony_id))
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
		"solar_percent": _balance.solar_percent(colony["body_id"]), "helped": _helped(state, colony_id),
		"stage": stage, "stage_name": Say.t(STAGES[stage]),
	}


## 건설 위치·종류 검사. {code, message, deposit_id} — code 가 "OK" 면 배치 가능.
func placement_problem(state: Dictionary, colony_id: Variant, type: Variant, grid_x: Variant,
		grid_y: Variant, requested_deposit: Variant = null) -> Dictionary:
	var colonies: Dictionary = state.get("colonies", {})
	if not colony_id is String or not colonies.has(colony_id):
		return _placement("INVALID_TARGET", Say.t("기지를 찾지 못했어요."))
	if not _balance.has_building(type):
		return _placement("INVALID_TARGET", Say.t("모르는 시설이에요."))
	var colony: Dictionary = colonies[colony_id]
	if _worlds != null and not _worlds.allows_base(colony["body_id"]):
		return _placement("INVALID_PLACEMENT", Say.t("여기는 모두가 함께 쓰는 곳이라 기지를 짓지 않아요."))
	var unlocked: Array = _balance.unlocked(int(state["research"]))
	var required: String = _balance.required_upgrade(type)
	if not required.is_empty() and required not in unlocked:
		var upgrade: Dictionary = _balance.upgrade(required)
		return _placement("LOCKED", Say.t("%s 연구를 %d만큼 쌓으면 지을 수 있어요.") % [
				Korean.josa(_balance.building_name(type), "은"), int(upgrade.get("research", 0))])
	if typeof(grid_x) != TYPE_INT or typeof(grid_y) != TYPE_INT or not Terrain.in_grid(grid_x, grid_y):
		return _placement("INVALID_PLACEMENT", Say.t("너무 먼 곳이에요. 조금 더 안쪽에 지어요."))
	if Terrain.is_pad(grid_x, grid_y):
		return _placement("INVALID_PLACEMENT", Say.t("착륙장 자리예요. 다른 칸에 지어요."))
	if Terrain.native_cells(colony["body_id"], colony["seed"], colony["generator_version"], _balance.native_count(colony["body_id"]),
			colony["deposits"]).has(grid_y * Terrain.GRID + grid_x):
		return _placement("INVALID_PLACEMENT", Say.t("%s네 집이 있는 곳이에요. 다른 자리에 지어요.") % (
				_worlds.species(colony["body_id"]) if _worlds != null else Say.t("이웃")))
	if Terrain.is_landmark(colony["body_id"], colony["seed"], colony["generator_version"], _balance.native_count(colony["body_id"]),
			colony["deposits"], grid_x, grid_y):
		return _placement("INVALID_PLACEMENT", Say.t("마을 한가운데 자리예요. 다른 자리에 지어요."))
	if Scenery.stand_cells(colony["body_id"], colony["seed"], colony["generator_version"], _balance.native_count(colony["body_id"]),
			colony["deposits"]).has(grid_y * Terrain.GRID + grid_x):
		return _placement("INVALID_PLACEMENT", Say.t("행성 돌림판이나 별길 문이 서 있는 곳이에요. 다른 자리에 지어요."))
	if Scenery.cells(colony["body_id"], colony["seed"], colony["generator_version"], _balance.native_count(colony["body_id"]),
			colony["deposits"]).has(grid_y * Terrain.GRID + grid_x):
		return _placement("INVALID_PLACEMENT", Say.t("산이나 강, 이웃집이 있는 곳이에요. 다른 자리에 지어요."))
	if not Terrain.is_buildable(colony["body_id"], colony["seed"], colony["generator_version"], grid_x, grid_y):
		return _placement("INVALID_PLACEMENT", Say.t("땅이 많이 기울었어요. 평평한 칸에 지어요."))
	for building: Dictionary in colony["buildings"]:
		if building["grid_x"] == grid_x and building["grid_y"] == grid_y:
			return _placement("INVALID_PLACEMENT", Say.t("이미 시설이 있어요. 다른 칸에 지어요."))
	var deposit := find_deposit_at(colony, grid_x, grid_y)
	var needs_deposit: bool = _balance.building(type).get("needs_deposit", false)
	if not needs_deposit:
		if not deposit.is_empty():
			return _placement("INVALID_PLACEMENT", Say.t("자원 더미 위에는 채굴기만 지을 수 있어요."))
		if requested_deposit != null:
			return _placement("INVALID_PLACEMENT", Say.t("이 시설은 자원 더미 위에 짓지 않아요."))
		return _placement("OK", "")
	if deposit.is_empty():
		return _placement("INVALID_PLACEMENT", Say.t("%s 자원 더미 위에 지어요. 노란 칸을 눌러 보세요.") % Korean.josa(_balance.building_name(type), "은"))
	if requested_deposit != null and requested_deposit != deposit["id"]:
		return _placement("INVALID_PLACEMENT", Say.t("이 칸에는 그 자원 더미가 없어요."))
	var rule: Dictionary = _balance.mineable(deposit["resource"])
	var resource_name: String = Schema.resource_name(deposit["resource"])
	if not rule["known"]:
		return _placement("INVALID_PLACEMENT", Say.t("%s 캘 수 없는 자원이에요.") % Korean.josa(resource_name, "은"))
	if not str(rule["upgrade"]).is_empty() and rule["upgrade"] not in unlocked:
		var needed: Dictionary = _balance.upgrade(rule["upgrade"])
		return _placement("LOCKED", Say.t("%s 연구를 %d만큼 쌓으면 캘 수 있어요.") % [
				Korean.josa(resource_name, "은"), int(needed.get("research", 0))])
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
	return Say.t(REASON_TEXT.get(reason, reason))


static func format_cost(cost: Dictionary) -> String:
	var parts: Array = []
	for resource: String in Schema.RESOURCES:
		if cost.has(resource):
			parts.append("%s %d" % [Schema.resource_name(resource), int(cost[resource])])
	return Say.listed(parts)


## "달 기지", "Moon Base", "Base en la Luna". 뒤에서 꾸미는 말은 이름에 관사를 붙인다.
static func base_title(place: String) -> String:
	return Say.tight(Say.t("%s 기지") % (Say.named(place) if Say.tongue in Say.AFTER else place))


func colony_name(colony_id: String) -> String:
	if _catalog != null and _catalog.has_body(colony_id):
		return base_title(_catalog.short_name(colony_id))
	return Say.t("%s 기지") % colony_id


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
		return _error(state, "INSUFFICIENT_RESOURCE", Say.t("%s 지으려면 %s 더 있어야 해요. 창고에서 우주선 짐을 내려 보세요.") % [
				Korean.josa(_balance.building_name(type), "을"), Korean.josa(Say.listed(missing), "이")])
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
	var message := Say.t("%s 지었어요.") % Korean.josa(_balance.building_name(type), "을")
	if command.get("autonomous", false):
		Schema.add_log(next, "AUTO_BUILD", Say.t("%s 스스로 %s 지었어요.") % [Korean.josa(colony_name(colony_id), "이"), Korean.josa(_balance.building_name(type), "을")], colony["body_id"])
	return Schema.result(true, "OK", message, next)


func _transfer(state: Dictionary, command: Dictionary) -> Dictionary:
	var colony_id: Variant = command.get("colony_id")
	var colonies: Dictionary = state.get("colonies", {})
	if not colony_id is String or not colonies.has(colony_id):
		return _error(state, "INVALID_TARGET", Say.t("기지를 찾지 못했어요."))
	var resource: Variant = command.get("resource")
	if resource not in Schema.RESOURCES:
		return _error(state, "INVALID_TARGET", Say.t("옮길 수 없는 자원이에요."))
	var amount: Variant = command.get("amount")
	if typeof(amount) != TYPE_INT or amount <= 0:
		return _error(state, "INVALID_TARGET", Say.t("하나부터 옮길 수 있어요."))
	var direction: Variant = command.get("direction")
	if direction not in ["ship_to_colony", "colony_to_ship"]:
		return _error(state, "INVALID_TARGET", Say.t("어디로 옮길지 알 수 없어요."))
	var name: String = Schema.resource_name(resource)
	var next := state.duplicate(true)
	var ship: Dictionary = next["ship"]
	var cargo: Dictionary = ship["cargo"]
	var colony: Dictionary = next["colonies"][colony_id]
	var inventory: Dictionary = colony["inventory"]
	if resource == "fuel":
		if direction != "colony_to_ship":
			return _error(state, "INVALID_TARGET", Say.t("연료는 기지에서 우주선으로만 옮겨요."))
		if Schema.amount(inventory, "fuel") < amount:
			return _error(state, "INSUFFICIENT_RESOURCE", Say.t("기지에 연료가 %d밖에 없어요.") % Schema.amount(inventory, "fuel"))
		if ship["fuel"] + amount > _balance.fuel_capacity_for(state):
			return _error(state, "CAPACITY_EXCEEDED", Say.t("연료 탱크가 넘쳐요. %d만큼만 더 들어가요.") % (_balance.fuel_capacity_for(state) - ship["fuel"]))
		inventory["fuel"] = Schema.amount(inventory, "fuel") - amount
		ship["fuel"] += amount
		return Schema.result(true, "OK", Say.t("연료를 %d만큼 우주선에 넣었어요.") % amount, next)
	if direction == "ship_to_colony":
		if Schema.amount(cargo, resource) < amount:
			return _error(state, "INSUFFICIENT_RESOURCE", Say.t("우주선에 %s %d밖에 없어요.") % [Korean.josa(name, "이"), Schema.amount(cargo, resource)])
		var free: int = int(colony["capacity"]) - Schema.total(inventory)
		if amount > free:
			return _error(state, "CAPACITY_EXCEEDED", Say.t("기지 창고가 좁아요. %d만큼만 더 들어가요. 창고를 지으면 넓어져요.") % free)
		cargo[resource] = Schema.amount(cargo, resource) - amount
		inventory[resource] = Schema.amount(inventory, resource) + amount
		return Schema.result(true, "OK", Say.t("%s %d만큼 기지에 내렸어요.") % [Korean.josa(name, "을"), amount], next)
	if Schema.amount(inventory, resource) < amount:
		return _error(state, "INSUFFICIENT_RESOURCE", Say.t("기지에 %s %d밖에 없어요.") % [Korean.josa(name, "이"), Schema.amount(inventory, resource)])
	var room: int = _balance.cargo_capacity() - Schema.total(cargo)
	if amount > room:
		return _error(state, "CAPACITY_EXCEEDED", Say.t("우주선 가방이 좁아요. %d만큼만 더 들어가요.") % room)
	inventory[resource] = Schema.amount(inventory, resource) - amount
	cargo[resource] = Schema.amount(cargo, resource) + amount
	return Schema.result(true, "OK", Say.t("%s %d만큼 우주선에 실었어요.") % [Korean.josa(name, "을"), amount], next)


func _set_autopilot(state: Dictionary, command: Dictionary) -> Dictionary:
	var colony_id: Variant = command.get("colony_id")
	var colonies: Dictionary = state.get("colonies", {})
	if not colony_id is String or not colonies.has(colony_id):
		return _error(state, "INVALID_TARGET", Say.t("기지를 찾지 못했어요."))
	var enabled: Variant = command.get("enabled")
	if typeof(enabled) != TYPE_BOOL:
		return _error(state, "INVALID_TARGET", Say.t("설정을 읽지 못했어요."))
	var required: String = str(_balance.autonomy().get("requires", ""))
	if enabled and not required.is_empty() and required not in _balance.unlocked(int(state["research"])):
		var upgrade: Dictionary = _balance.upgrade(required)
		return _error(state, "LOCKED", Say.t("연구를 %d만큼 쌓으면 기지가 스스로 자랄 수 있어요.") % int(upgrade.get("research", 0)))
	var next := state.duplicate(true)
	next["colonies"][colony_id]["autopilot"] = enabled
	var message := (Say.t("%s 이제 스스로 자라요.") if enabled else Say.t("%s 이제 시킬 때만 지어요.")) % Korean.josa(colony_name(colony_id), "은")
	Schema.add_log(next, "AUTOPILOT", message, next["colonies"][colony_id]["body_id"])
	return Schema.result(true, "OK", message, next)


## 부탁을 들어준 이웃은 그 뒤로 채굴을 거든다.
static func _helped(state: Dictionary, colony_id: String) -> bool:
	return bool(Schema.bond_of(state, colony_id)["gift"])


## 기지 하나의 1 tick. colony 를 직접 수정한다(호출자가 복사본을 넘긴다).
func _process(colony: Dictionary, unlocked: Array, helped: bool) -> Dictionary:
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
	if helped:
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
