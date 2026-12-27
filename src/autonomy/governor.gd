extends RefCounted
## 자율 운영 관리자. 자율 운영을 켠 기지에서 조언자의 최우선 추천을 주기적으로 실행한다.
## 플레이어가 그 천체에 없어도 동작하며, 기지 재고만 사용하고 같은 건설 검증을 거친다.
## 계약: step(state) -> state (입력 상태는 수정하지 않는다)

var _balance: RefCounted
var _colony: RefCounted
var _advisor: RefCounted


func _init(balance: RefCounted, colony_module: RefCounted, advisor: RefCounted) -> void:
	_balance = balance
	_colony = colony_module
	_advisor = advisor


func is_unlocked(state: Dictionary) -> bool:
	var required: String = str(_balance.autonomy().get("requires", ""))
	return required.is_empty() or required in _balance.unlocked(int(state["research"]))


func step(state: Dictionary) -> Dictionary:
	var interval: int = maxi(1, int(_balance.autonomy().get("interval_ticks", 5)))
	if (int(state["tick"]) + 1) % interval != 0 or not is_unlocked(state):
		return state
	var current: Dictionary = state
	var colony_ids: Array = state["colonies"].keys()
	colony_ids.sort()
	for colony_id: String in colony_ids:
		if not current["colonies"][colony_id].get("autopilot", false):
			continue
		var recommendations: Array = _advisor.recommend(current, colony_id)
		if recommendations.is_empty() or not recommendations[0]["affordable"]:
			continue
		var command: Dictionary = recommendations[0]["command"].duplicate()
		command["autonomous"] = true
		var result: Dictionary = _colony.apply(current, command)
		if result["ok"]:
			current = result["state"]
	return current
