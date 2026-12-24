extends RefCounted
## 항법 모듈. 계약: apply(state, command) -> {ok, code, message, state}, step(state) -> state
## 명령: TRAVEL, LAND, TAKEOFF, RESUPPLY, SET_TARGET, SET_POSE
## 입력 상태는 수정하지 않는다. 실패하면 원래 상태를 그대로 돌려준다.

const Schema := preload("res://src/contracts/schema.gd")

var _catalog: RefCounted
var _balance: RefCounted


func _init(catalog: RefCounted, balance: RefCounted) -> void:
	_catalog = catalog
	_balance = balance


## 현재 위치에서 target_id 로 가는 비용과 가능 여부.
## {ok, code, message, fuel, ticks, emergency}
func quote(state: Dictionary, target_id: Variant) -> Dictionary:
	var ship: Dictionary = state["ship"]
	if not _catalog.has_body(target_id):
		return _quote(false, "INVALID_TARGET", "목적지를 찾을 수 없습니다.")
	var target_name: String = _catalog.short_name(target_id)
	if ship["mode"] != Schema.ORBIT:
		var reason := "비행 중에는 목적지를 바꿀 수 없습니다." if ship["mode"] == Schema.FLIGHT \
				else "먼저 이륙해서 궤도로 올라가세요."
		return _quote(false, "INVALID_MODE", reason)
	if target_id == ship["body_id"]:
		return _quote(false, "INVALID_TARGET", "이미 %s 궤도에 있습니다." % target_name)
	var route: Dictionary = _balance.route(ship["body_id"], target_id)
	if route.is_empty():
		return _quote(false, "INVALID_TARGET",
				"%s까지는 너무 멀어서 아직 갈 수 없어요. 태양계의 행성과 달로 떠나 보세요." % target_name)
	if ship["fuel"] < route["fuel"]:
		if target_id == _balance.emergency_body():
			return _quote(true, "OK", "연료가 부족해 비상 저속 귀환으로 이동합니다.",
					ship["fuel"], route["ticks"] * _balance.emergency_multiplier(), true)
		return _quote(false, "INSUFFICIENT_FUEL",
				"연료가 모자라요 (필요 %d, 지금 %d). 행성 친구들과 문화교류를 하면 연료가 차요. 지구로는 언제든 돌아갈 수 있어요." % [route["fuel"], ship["fuel"]])
	return _quote(true, "OK", "", route["fuel"], route["ticks"], false)


func apply(state: Dictionary, command: Dictionary) -> Dictionary:
	match command.get("type"):
		"TRAVEL":
			return _travel(state, command)
		"LAND":
			return _land(state, command)
		"TAKEOFF":
			return _takeoff(state)
		"RESUPPLY":
			return _resupply(state)
		"SET_TARGET":
			return _set_target(state, command)
		"SET_POSE":
			return _set_pose(state, command)
	return _error(state, "UNKNOWN_COMMAND", "지원하지 않는 항법 명령입니다.")


func step(state: Dictionary) -> Dictionary:
	var next := state.duplicate(true)
	var ship: Dictionary = next["ship"]
	if ship["mode"] != Schema.FLIGHT:
		return next
	ship["travel_ticks_remaining"] -= 1
	if ship["travel_ticks_remaining"] <= 0:
		var arrived: String = ship["destination_id"]
		ship["body_id"] = arrived
		ship["destination_id"] = null
		ship["origin_id"] = null
		ship["travel_ticks_remaining"] = 0
		ship["travel_ticks_total"] = 0
		ship["mode"] = Schema.ORBIT
		if ship["target_id"] == arrived:
			ship["target_id"] = null
		var discovered: Array = next["discovered"]
		var first_visit := arrived not in discovered
		if first_visit:
			discovered.append(arrived)
		var name: String = _catalog.short_name(arrived)
		Schema.add_log(next, "ARRIVAL",
				"%s 궤도에 도착했습니다.%s" % [name, " (첫 방문)" if first_visit else ""], arrived)
	return next


func _travel(state: Dictionary, command: Dictionary) -> Dictionary:
	var target: Variant = command.get("body_id")
	var quoted := quote(state, target)
	if not quoted["ok"]:
		return _error(state, quoted["code"], quoted["message"])
	var next := state.duplicate(true)
	var ship: Dictionary = next["ship"]
	ship["fuel"] -= quoted["fuel"]
	ship["origin_id"] = ship["body_id"]
	ship["destination_id"] = target
	ship["travel_ticks_remaining"] = quoted["ticks"]
	ship["travel_ticks_total"] = quoted["ticks"]
	ship["target_id"] = target
	ship["mode"] = Schema.FLIGHT
	var message := "%s(으)로 자동 항법을 시작했습니다. 연료 %d 사용, 약 %d초." % [
			_catalog.short_name(target), quoted["fuel"], quoted["ticks"]]
	if quoted["emergency"]:
		message = "비상 저속 귀환을 시작했습니다. 약 %d초가 걸립니다." % quoted["ticks"]
	Schema.add_log(next, "DEPARTURE", message, target)
	return Schema.result(true, "OK", message, next)


func _land(state: Dictionary, command: Dictionary) -> Dictionary:
	var target: Variant = command.get("body_id")
	var ship: Dictionary = state["ship"]
	if not _catalog.has_body(target):
		return _error(state, "INVALID_TARGET", "착륙할 천체를 찾을 수 없습니다.")
	var body: Dictionary = _catalog.get_body(target)
	var name: String = _catalog.short_name(target)
	if not body["landable"]:
		var why := "지구는 고향 별이라 보급만 받을 수 있어요."
		if body["kind"] == "star":
			why = "항성에는 착륙할 수 없습니다."
		elif body.get("subtype") == "gas":
			why = "가스 행성에는 단단한 표면이 없어 착륙할 수 없습니다."
		return _error(state, "NOT_LANDABLE", "%s에는 착륙할 수 없습니다. %s" % [name, why])
	if ship["mode"] == Schema.FLIGHT or target != ship["body_id"]:
		return _error(state, "NOT_ARRIVED", "%s 궤도에 도착한 뒤에 착륙할 수 있습니다." % name)
	if ship["mode"] != Schema.ORBIT:
		return _error(state, "INVALID_MODE", "이미 %s 표면에 있습니다." % name)
	var next := state.duplicate(true)
	next["ship"]["mode"] = Schema.SURFACE
	var message := "%s 표면에 착륙했습니다." % name
	Schema.add_log(next, "LANDING", message, target)
	return Schema.result(true, "OK", message, next)


func _takeoff(state: Dictionary) -> Dictionary:
	if state["ship"]["mode"] != Schema.SURFACE:
		return _error(state, "INVALID_MODE", "표면에 있을 때만 이륙할 수 있습니다.")
	var next := state.duplicate(true)
	next["ship"]["mode"] = Schema.ORBIT
	var body_id: String = next["ship"]["body_id"]
	var message := "%s 궤도로 이륙했습니다." % _catalog.short_name(body_id)
	Schema.add_log(next, "TAKEOFF", message, body_id)
	return Schema.result(true, "OK", message, next)


func _resupply(state: Dictionary) -> Dictionary:
	var ship: Dictionary = state["ship"]
	var depot: String = _balance.resupply_body()
	if ship["mode"] != Schema.ORBIT or ship["body_id"] != depot:
		return _error(state, "INVALID_MODE", "%s 궤도에서만 보급받을 수 있습니다." % _catalog.short_name(depot))
	var next := state.duplicate(true)
	var cargo: Dictionary = next["ship"]["cargo"]
	var changes: Array = []
	var fuel_capacity: int = mini(_balance.resupply_fuel(), _balance.fuel_capacity_for(next))
	if next["ship"]["fuel"] < fuel_capacity:
		changes.append("연료 +%d" % (fuel_capacity - next["ship"]["fuel"]))
		next["ship"]["fuel"] = fuel_capacity
	var floors: Dictionary = _balance.resupply_floor()
	for resource: String in floors:
		var room: int = _balance.cargo_capacity() - Schema.total(cargo)
		var added: int = mini(maxi(int(floors[resource]) - Schema.amount(cargo, resource), 0), room)
		if added > 0:
			cargo[resource] = Schema.amount(cargo, resource) + added
			changes.append("%s +%d" % [Schema.resource_name(resource), added])
	if changes.is_empty():
		return Schema.result(true, "OK", "보급할 것이 없어요. 더 많은 연료는 행성 친구들과 문화교류를 해서 얻어요.", next)
	var message := "지구 궤도 보급 완료: %s" % ", ".join(changes)
	Schema.add_log(next, "RESUPPLY", message, depot)
	return Schema.result(true, "OK", message, next)


func _set_target(state: Dictionary, command: Dictionary) -> Dictionary:
	var target: Variant = command.get("body_id")
	if target != null and not _catalog.has_body(target):
		return _error(state, "INVALID_TARGET", "목적지를 찾을 수 없습니다.")
	if state["ship"]["mode"] == Schema.FLIGHT:
		return _error(state, "INVALID_MODE", "비행 중에는 목적지를 바꿀 수 없습니다.")
	var next := state.duplicate(true)
	next["ship"]["target_id"] = target
	return Schema.result(true, "OK", "", next)


## 우주선의 화면상 위치·방향을 기록한다(저장·복원용, 게임 규칙에는 영향 없음).
func _set_pose(state: Dictionary, command: Dictionary) -> Dictionary:
	var pose := {}
	for key: String in ["position", "rotation"]:
		var values: Variant = command.get(key)
		if not values is Array or values.size() != 3:
			return _error(state, "INVALID_TARGET", "위치 정보가 올바르지 않습니다.")
		var numbers: Array = []
		for value: Variant in values:
			if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(value)):
				return _error(state, "INVALID_TARGET", "위치 정보가 올바르지 않습니다.")
			numbers.append(float(value))
		pose[key] = numbers
	var next := state.duplicate(true)
	next["ship"]["local_pose"] = pose
	return Schema.result(true, "OK", "", next)


func _quote(ok: bool, code: String, message: String, fuel: int = 0, ticks: int = 0,
		emergency: bool = false) -> Dictionary:
	return {"ok": ok, "code": code, "message": message, "fuel": fuel, "ticks": ticks, "emergency": emergency}


func _error(state: Dictionary, code: String, message: String) -> Dictionary:
	return Schema.result(false, code, message, state.duplicate(true))
