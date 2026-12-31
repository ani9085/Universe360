extends RefCounted
## 항법 모듈. 계약: apply(state, command) -> {ok, code, message, state}, step(state) -> state
## 명령: TRAVEL, CHOOSE_WAY, LAND, TAKEOFF, GATE(별문으로 건너가기), RESUPPLY, SET_TARGET, SET_POSE, GOAL, GOAL_TOLD
## 입력 상태는 수정하지 않는다. 실패하면 원래 상태를 그대로 돌려준다.

const Say := preload("res://src/core/say.gd")
const Schema := preload("res://src/contracts/schema.gd")
const Korean := preload("res://src/core/korean.gd")
const Demo := preload("res://src/core/demo.gd")
const Drift := preload("res://src/navigation/drift.gd")
const Postage := preload("res://src/navigation/postage.gd")
const Goal := preload("res://src/navigation/goal.gd")
const LostMail := preload("res://src/content/lost_mail.gd")
const Own := preload("res://src/content/own_world.gd")
const Gates := preload("res://src/home/gates.gd")
const Maker := preload("res://src/content/maker.gd")

var drift: RefCounted                    ## 가는 길에 연료가 떨어졌을 때의 규칙
var postage: RefCounted                  ## 편지를 전하러 가는 길에 우체국이 우표값을 돕는 규칙
var goal: RefCounted                     ## 목표로 꽂은 엽서

var _catalog: RefCounted
var _balance: RefCounted
var _letters: RefCounted
var _worlds: RefCounted


func _init(catalog: RefCounted, balance: RefCounted, letters: RefCounted, worlds: RefCounted) -> void:
	_catalog = catalog
	_balance = balance
	_letters = letters
	_worlds = worlds
	drift = Drift.new(catalog, balance, worlds, letters)
	postage = Postage.new(balance, worlds)
	goal = Goal.new(balance)


## 현재 위치에서 target_id 로 가는 우표값과 가능 여부. 표면에 있으면 이륙부터 함께 한다.
## {ok, code, message, fuel, ticks, emergency, short, help, tip}   short: 모자란 채로 떠나 볼 수 있다(TRAVEL 에 short 를 붙인다)
## help: 우체국이 내는 우표값(fuel 은 내가 낼 만큼만). tip: 우체국의 도움을 받으려면 무엇을 하면 되는지
func quote(state: Dictionary, target_id: Variant) -> Dictionary:
	var ship: Dictionary = state["ship"]
	if not _catalog.has_body(target_id):
		return _quote(false, "INVALID_TARGET", Say.t("목적지를 찾을 수 없어요."))
	var target_name: String = _catalog.short_name(target_id)
	if ship["mode"] == Schema.FLIGHT:
		return _quote(false, "INVALID_MODE", Say.t("날아가는 동안에는 목적지를 바꿀 수 없어요."))
	if ship["body_id"] == Maker.PLACE:
		return _quote(false, "NO_WAY", Say.t("지도에 없는 곳이라 길이 없어요. 먼저 하얀 구멍으로 나가요."))
	if target_id == ship["body_id"]:
		return _quote(false, "INVALID_TARGET", Say.t("지금 %s에 있어요.") % target_name)
	if not Demo.allows(target_id):
		return _quote(false, "DEMO", Demo.refusal())
	if Own.is_own(target_id) and state["home"].is_empty():
		return _quote(false, "LOCKED", Say.t("먼저 별과 행성을 골라 주세요."))
	var route: Dictionary = _balance.route(ship["body_id"], target_id, str(state.get("hero", "")))
	if route.is_empty():
		return _quote(false, "INVALID_TARGET", Say.t("%s에는 우체국 길이 없어요. 우표값이 적힌 곳으로 떠나요.") % target_name)
	if ship["fuel"] < route["fuel"]:
		if postage.ready(state, target_id) or postage.returning(state, target_id):
			var helped := _quote(true, "OK", "", int(ship["fuel"]), int(route["ticks"]))
			helped["help"] = int(route["fuel"]) - int(ship["fuel"])
			helped["message"] = Say.t("모자란 연료 %d만큼은 우체국이 내요.") % helped["help"]
			return helped
		if target_id == _balance.emergency_body():
			return _quote(true, "OK", Say.t("연료가 모자라 천천히 떠서 돌아가요. 우표값은 받지 않아요."),
					0, route["ticks"] * _balance.emergency_multiplier(), true)
		var refusal: String = drift.refusal(state, route["fuel"])
		var quoted := _quote(false, "INSUFFICIENT_FUEL", refusal, int(route["fuel"]), int(route["ticks"]))
		if refusal.is_empty():
			quoted["short"] = true
			quoted["message"] = Say.t("연료가 %d 모자라요. 그래도 떠나면 가는 길에 연료가 떨어져요.") % (int(route["fuel"]) - int(ship["fuel"]))
		if postage.covers(state, target_id):
			quoted["tip"] = _postage_tip(state)
		return quoted
	return _quote(true, "OK", "", route["fuel"], route["ticks"], false)


## 맡은 편지의 받는 곳으로는 연료가 모자라 떠날 수 없고, 편지를 맡긴 마을에 들러야 길이 열릴 때 그 마을. 아니면 빈 글
func stopover(state: Dictionary) -> String:
	var post: Dictionary = _worlds.delivery(int(state["mail"]))
	var giver: String = postage.giver(state)
	if post.is_empty() or state["ship"]["mode"] == Schema.FLIGHT or giver in [state["ship"]["body_id"], post["to"]] or quote(state, post["to"])["tip"].is_empty():
		return ""
	return giver if quote(state, giver)["ok"] else ""


## 우체국의 도움을 받으려면 무엇을 하면 되는지. 가장 쉬운 일 하나(새 이웃에게 인사하기)만 말하고, 나머지는 할 일 종이의 그림이 보여 준다.
## 편지를 맡긴 마을을 떠나 있으면 그 마을의 이름을 댄다. 돌아가는 우표값도 우체국이 낸다.
func _postage_tip(state: Dictionary) -> String:
	var giver: String = postage.giver(state)
	if giver == state["ship"]["body_id"]:
		return Say.t("아직 인사하지 않은 이웃에게 인사해 봐요. 모자란 우표값은 우체국이 낼게요.") if postage.played(state) \
				else Say.t("놀이 한 판을 하고, 새 이웃에게도 인사해 봐요. 모자란 우표값은 우체국이 낼게요.")
	var words := Say.t("편지를 맡긴 %s에서 새 이웃에게 인사해 봐요. 돌아가는 길까지, 모자란 우표값은 우체국이 낼게요.") if postage.played(state) \
			else Say.t("편지를 맡긴 %s에서 한 판 놀고, 새 이웃에게도 인사해 봐요. 돌아가는 길까지, 모자란 우표값은 우체국이 낼게요.")
	return Say.tight(words % Say.named(_catalog.short_name(giver)))


func apply(state: Dictionary, command: Dictionary) -> Dictionary:
	match command.get("type"):
		"TRAVEL":
			return _travel(state, command)
		"CHOOSE_WAY":
			return drift.choose(state, command)
		"LAND":
			return _land(state, command)
		"TAKEOFF":
			return _takeoff(state)
		"GATE":
			return _gate(state, command)
		"RESUPPLY":
			return _resupply(state)
		"SET_TARGET":
			return _set_target(state, command)
		"SET_POSE":
			return _set_pose(state, command)
		"GOAL", "GOAL_TOLD":
			return goal.apply(state, command)
	return _error(state, "UNKNOWN_COMMAND", Say.t("알 수 없는 명령이에요."))


func step(state: Dictionary) -> Dictionary:
	var next := state.duplicate(true)
	var ship: Dictionary = next["ship"]
	if ship["mode"] != Schema.FLIGHT or Drift.is_adrift(next):
		return next
	ship["travel_ticks_remaining"] -= 1
	if Drift.is_adrift(next):
		drift.stopped(next)
	if ship["travel_ticks_remaining"] <= 0:
		var arrived: String = ship["destination_id"]
		ship["destination_id"] = null
		ship["origin_id"] = null
		ship["travel_ticks_remaining"] = 0
		ship["travel_ticks_total"] = 0
		ship["mode"] = Schema.ORBIT
		_arrive(next, arrived)
	return next


## 그곳에 닿았다. 로켓으로 날아왔든 별문으로 건너왔든 똑같이 적는다
func _arrive(next: Dictionary, arrived: String) -> void:
	var ship: Dictionary = next["ship"]
	ship["body_id"] = arrived
	if ship["target_id"] == arrived:
		ship["target_id"] = null
	if arrived not in next["discovered"]:
		next["discovered"].append(arrived)
	var gift: String = drift.arrived(next)
	Schema.add_log(next, "ARRIVAL", Say.t("%s 도착했어요.") % (Say.named(_catalog.short_name(arrived)) + Say.t("에")), arrived)
	if not gift.is_empty():
		Schema.add_log(next, "HELP", gift, arrived)
	if Goal.arrive(next, arrived):
		Schema.add_log(next, "GOAL", Say.t("목표로 꽂아 둔 곳에 닿았어요! 엽서에 오늘의 소인을 찍었어요."), arrived)
	if _letters != null:
		_letters.grant(next, "arrive:%s" % arrived)


## 별문으로 건너간다. 땅에서 땅으로 곧장 가고 연료를 쓰지 않는다. 로켓도 함께 지나간다
func _gate(state: Dictionary, command: Dictionary) -> Dictionary:
	var target: Variant = command.get("body_id")
	if state["ship"]["mode"] != Schema.SURFACE:
		return _error(state, "INVALID_MODE", Say.t("내려 있을 때만 별문으로 건너갈 수 있어요."))
	var problem: String = Gates.why_not(state, target)
	if not problem.is_empty() or not _catalog.has_body(target):
		return _error(state, "NO_GATE", problem)
	var next := state.duplicate(true)
	return Schema.result(true, "OK", carry(next, target), next)


## 연료 없이 땅에서 땅으로 옮겨 놓는다. 별문과 숨은 행성의 소원이 쓴다. next 를 바꾸고, 쪽지에 띄울 글을 돌려준다
func carry(next: Dictionary, target: String) -> String:
	next["lost"]["spent"] = 0
	_arrive(next, target)
	return _unload(next, target)


func _travel(state: Dictionary, command: Dictionary) -> Dictionary:
	var target: Variant = command.get("body_id")
	var quoted := quote(state, target)
	var short: bool = quoted["short"] and command.get("short") == true
	if not quoted["ok"] and not short:
		return _error(state, quoted["code"], quoted["message"])
	# 화면은 떠나기 바로 앞에 봉투를 건네므로(main.gd 의 depart) 여기서 막히는 사람은 없다
	if not state["first_letter"] and state["ship"]["body_id"] == Schema.EARTH:
		return _error(state, "NO_LETTER", Say.t("첫 편지를 가방에 넣고 떠나요. 국장님이 들고 기다려요."))
	var next := state.duplicate(true)
	var ship: Dictionary = next["ship"]
	ship["origin_id"] = ship["body_id"]
	ship["destination_id"] = target
	ship["travel_ticks_remaining"] = quoted["ticks"]
	ship["travel_ticks_total"] = quoted["ticks"]
	ship["target_id"] = target
	ship["mode"] = Schema.FLIGHT
	# 주소가 지워진 편지를 잘못 찾아가면 그곳 이웃이 이만큼 채워 준다
	next["lost"]["spent"] = 0 if not LostMail.refunds(state, target) else int(ship["fuel"]) if short else int(quoted["fuel"])
	var message := Say.t("%s 떠나요. 연료를 %d 썼어요.") % [Korean.josa(_catalog.short_name(target), "으로"), quoted["fuel"]]
	if short:
		message = Say.t("%s 떠나요. 남은 연료로 갈 수 있는 데까지 가요.") % Korean.josa(_catalog.short_name(target), "으로")
		drift.depart(ship, quoted["fuel"], quoted["ticks"])
	else:
		ship["fuel"] -= quoted["fuel"]
	if quoted["help"] > 0:
		message = Say.t("%s 떠나요. 모자란 우표값은 우체국이 냈어요.") % Korean.josa(_catalog.short_name(target), "으로")
	if quoted["emergency"]:
		message = Say.t("천천히 떠서 %s 돌아가요.") % Korean.josa(_catalog.short_name(target), "으로")
	Schema.add_log(next, "DEPARTURE", message, target)
	return Schema.result(true, "OK", message, next)


func _land(state: Dictionary, command: Dictionary) -> Dictionary:
	var target: Variant = command.get("body_id")
	var ship: Dictionary = state["ship"]
	if not _catalog.has_body(target):
		return _error(state, "INVALID_TARGET", Say.t("내릴 곳을 찾을 수 없어요."))
	var body: Dictionary = _catalog.get_body(target)
	var name: String = _catalog.short_name(target)
	if not body["landable"]:
		var why := Say.t("아직 우체국 길이 없는 곳이에요.")
		match str(body["kind"]):
			"star", "pulsar":
				why = Say.t("별에는 내릴 수 없어요.")
			"blackhole":
				why = Say.t("블랙홀에는 내릴 수 없어요. 중계소에서 편지 새총을 쏠 수 있어요.")
			"galaxy":
				why = Say.t("은하 전체에는 내릴 수 없어요.")
			_:
				if body.get("subtype") == "gas":
					why = Say.t("기체로 된 행성이라 발 디딜 땅이 없어요.")
		return _error(state, "NOT_LANDABLE", why)
	if ship["mode"] == Schema.FLIGHT or target != ship["body_id"]:
		return _error(state, "NOT_ARRIVED", Say.t("%s에 도착한 뒤에 내릴 수 있어요.") % name)
	if ship["mode"] != Schema.ORBIT:
		return _error(state, "INVALID_MODE", Say.t("이미 %s에 내려 있어요.") % name)
	var next := state.duplicate(true)
	next["ship"]["mode"] = Schema.SURFACE
	return Schema.result(true, "OK", _unload(next, target), next)


## 땅에 발을 디뎠다. 지구면 우체국이 짐을 채워 준다. 어디에 내렸는지는 화면이 큰 글씨로 알려 주므로, 쪽지에 띄울 글(돌려주는 값)에는 새로 생긴 일만 적는다.
func _unload(next: Dictionary, target: String) -> String:
	var message := ""
	if target == _balance.resupply_body():
		var added := _refill(next)
		if not added.is_empty():
			message = Say.t("우체국에서 짐을 채웠어요: %s.") % Say.listed(added)
	Schema.add_log(next, "LANDING", (Say.t("%s에 내렸어요. %s") % [_catalog.short_name(target), message]).strip_edges(), target)
	return message


func _takeoff(state: Dictionary) -> Dictionary:
	if state["ship"]["mode"] != Schema.SURFACE:
		return _error(state, "INVALID_MODE", Say.t("내려 있을 때만 이륙할 수 있어요."))
	var next := state.duplicate(true)
	next["ship"]["mode"] = Schema.ORBIT
	var body_id: String = next["ship"]["body_id"]
	if body_id == Maker.PLACE:      # 숨은 행성에서는 끌려왔던 블랙홀 곁으로 나온다
		next["ship"]["body_id"] = next["maker"]["from"]
		var out := Say.t("하얀 구멍으로 튀어나왔어요. 다시 블랙홀 곁이에요.")
		Schema.add_log(next, "TAKEOFF", out, next["maker"]["from"])
		return Schema.result(true, "OK", out, next)
	var message := Say.t("%s에서 이륙했어요.") % Say.named(_catalog.short_name(body_id))
	Schema.add_log(next, "TAKEOFF", message, body_id)
	return Schema.result(true, "OK", message, next)


## 지구에 있으면 연료와 짐을 기본만큼 다시 채운다(내릴 때 저절로 된다).
func _resupply(state: Dictionary) -> Dictionary:
	var ship: Dictionary = state["ship"]
	var depot: String = _balance.resupply_body()
	if ship["mode"] == Schema.FLIGHT or ship["body_id"] != depot:
		return _error(state, "INVALID_MODE", Say.t("%s에서만 짐을 채울 수 있어요.") % Say.named(_catalog.short_name(depot)))
	var next := state.duplicate(true)
	var added := _refill(next)
	if added.is_empty():
		return Schema.result(true, "OK", Say.t("더 채울 것이 없어요. 연료는 이웃과 친해지면 더 차요."), next)
	var message := Say.t("우체국에서 짐을 채웠어요: %s.") % Say.listed(added)
	Schema.add_log(next, "RESUPPLY", message, depot)
	return Schema.result(true, "OK", message, next)


func _refill(state: Dictionary) -> Array:
	var added: Array = []
	var ship: Dictionary = state["ship"]
	var floor_fuel: int = mini(_balance.resupply_fuel(), _balance.fuel_capacity_for(state))
	if ship["fuel"] < floor_fuel:
		added.append(Say.t("연료 +%d") % (floor_fuel - ship["fuel"]))
		ship["fuel"] = floor_fuel
	var cargo: Dictionary = ship["cargo"]
	var floors: Dictionary = _balance.resupply_floor()
	for resource: String in floors:
		var room: int = _balance.cargo_capacity() - Schema.total(cargo)
		var amount: int = mini(maxi(int(floors[resource]) - Schema.amount(cargo, resource), 0), room)
		if amount > 0:
			cargo[resource] = Schema.amount(cargo, resource) + amount
			added.append("%s +%d" % [Schema.resource_name(resource), amount])
	return added


func _set_target(state: Dictionary, command: Dictionary) -> Dictionary:
	var target: Variant = command.get("body_id")
	if target != null and not _catalog.has_body(target):
		return _error(state, "INVALID_TARGET", Say.t("목적지를 찾을 수 없어요."))
	if state["ship"]["mode"] == Schema.FLIGHT:
		return _error(state, "INVALID_MODE", Say.t("날아가는 동안에는 목적지를 바꿀 수 없어요."))
	var next := state.duplicate(true)
	next["ship"]["target_id"] = target
	return Schema.result(true, "OK", "", next)


## 우주선의 화면상 위치·방향을 기록한다(저장·복원용, 게임 규칙에는 영향 없음).
func _set_pose(state: Dictionary, command: Dictionary) -> Dictionary:
	var pose := {}
	for key: String in ["position", "rotation"]:
		var values: Variant = command.get(key)
		if not values is Array or values.size() != 3:
			return _error(state, "INVALID_TARGET", Say.t("위치 정보가 올바르지 않아요."))
		var numbers: Array = []
		for value: Variant in values:
			if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(value)):
				return _error(state, "INVALID_TARGET", Say.t("위치 정보가 올바르지 않아요."))
			numbers.append(float(value))
		pose[key] = numbers
	var next := state.duplicate(true)
	next["ship"]["local_pose"] = pose
	return Schema.result(true, "OK", "", next)


func _quote(ok: bool, code: String, message: String, fuel: int = 0, ticks: int = 0,
		emergency: bool = false) -> Dictionary:
	return {"ok": ok, "code": code, "message": message, "fuel": fuel, "ticks": ticks, "emergency": emergency, "short": false, "help": 0, "tip": ""}


func _error(state: Dictionary, code: String, message: String) -> Dictionary:
	return Schema.result(false, code, message, state.duplicate(true))
