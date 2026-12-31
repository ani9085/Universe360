extends RefCounted
## 가는 길에 연료가 떨어졌을 때의 규칙. 배는 그 자리에서 떠 있고(남은 시간이 줄지 않는다), 세 가지 가운데 하나를 고르면 다시 간다.
##   swingby 스윙바이: 가까운 행성을 스쳐 지나가며 빨라진다. 놀이에서 딴 별이 많을수록 빨리 닿는다.
##   sail    태양 돛: 별빛이 미는 힘으로 천천히 간다. 언제나 된다(별이 있는 곳에서만).
##   friend  이웃의 구조: 친한 이웃이 와서 자기 집까지 데려다주고 연료를 나눠 준다. 가려던 곳의 이웃과 친하면 그곳으로 간다.
## 배의 상태: drift_at 배가 멈추는 때(떠난 뒤 몇 틱), way 고른 방법, helper 도와준 이웃이 사는 곳,
##           slow {from, base, ticks} 원래 base 틱이면 갈 길을 ticks 틱에 걸쳐 가는 구간.

const Say := preload("res://src/core/say.gd")
const Schema := preload("res://src/contracts/schema.gd")
const Korean := preload("res://src/core/korean.gd")

const WAYS: Array = ["swingby", "sail", "friend"]
const GATE := 3                   ## 다른 별로 갈 때, 떠나서 둥근 문까지 걸리는 틱(화면의 flight.gd 와 같다)

var _catalog: RefCounted
var _balance: RefCounted
var _worlds: RefCounted
var _letters: RefCounted


func _init(catalog: RefCounted, balance: RefCounted, worlds: RefCounted, letters: RefCounted) -> void:
	_catalog = catalog
	_balance = balance
	_worlds = worlds
	_letters = letters


## 연료가 모자란 채로 떠나 볼 수 있는지. 탱크를 가득 채워도 못 가는 곳과, 절반도 못 가는 곳은 안 된다.
## 빈 문자열이면 떠날 수 있고, 아니면 까닭.
func refusal(state: Dictionary, fare: int) -> String:
	var tank: int = _balance.fuel_capacity_for(state)
	if fare > tank:
		return Say.t("연료 탱크에 %d까지만 담을 수 있어요. 이웃과 친해지면 탱크가 커져요.") % tank
	var least := int(ceil(fare * int(_rules().get("least_percent", 50)) / 100.0))
	if int(state["ship"]["fuel"]) < least:
		return Say.t("연료를 %d만 더 모으면 떠나 볼 수 있어요. 이웃과 놀거나 부탁을 들어주면 차요.") % (least - int(state["ship"]["fuel"]))
	return ""


## 모자란 연료로 떠난다. 배가 멈출 때를 정하고 연료를 다 쓴다.
func depart(ship: Dictionary, fare: int, ticks: int) -> void:
	var share := clampf(float(ship["fuel"]) / maxf(fare, 1.0), 0.5, 0.8)
	ship["drift_at"] = 1 if _crosses(ship) else clampi(int(round(ticks * share)), 1, ticks - 2)
	ship["fuel"] = 0


static func is_adrift(state: Dictionary) -> bool:
	var ship: Dictionary = state["ship"]
	return ship["mode"] == Schema.FLIGHT and int(ship["drift_at"]) > 0 \
			and int(ship["travel_ticks_total"]) - int(ship["travel_ticks_remaining"]) >= int(ship["drift_at"])


## 막 멈춘 순간에 한 번 불린다.
func stopped(state: Dictionary) -> void:
	var voyage: Dictionary = state["voyage"]
	voyage["drifts"] = int(voyage["drifts"]) + 1
	Schema.add_log(state, "DRIFT", Say.t("가는 길에 연료가 떨어졌어요."), str(state["ship"]["body_id"]))
	if _letters != null:
		_letters.grant(state, "drift:%d" % voyage["drifts"])


## 지금 고를 수 있는 방법 [{id, ok, why, ticks, passing, helper}]. ticks 는 고른 다음 도착까지 걸리는 틱(스윙바이는 가장 빠를 때).
func ways(state: Dictionary) -> Array:
	var ship: Dictionary = state["ship"]
	var left: int = int(ship["travel_ticks_remaining"])
	var passing := passing_body(ship)
	var starlit := _starlit(ship)
	var helper := helper_of(state)
	return [
		{"id": "swingby", "ok": not passing.is_empty(), "passing": passing, "ticks": left - _base(ship) + _slow_ticks(ship, "swingby", _balance.max_stars()),
				"why": "" if not passing.is_empty() else Say.t("가까이에 스쳐 지나갈 행성이 없어요.")},
		{"id": "sail", "ok": starlit, "ticks": left - _base(ship) + _slow_ticks(ship, "sail"),
				"why": "" if starlit else Say.t("여기에는 돛을 밀어 줄 별빛이 모자라요.")},
		{"id": "friend", "ok": true, "why": "", "helper": helper, "ticks": _rescue_ticks(ship, helper)},
	]


## CHOOSE_WAY {way, stars(스윙바이만 1~3)}
func choose(state: Dictionary, command: Dictionary) -> Dictionary:
	if not is_adrift(state):
		return _error(state, "INVALID_MODE", Say.t("연료가 떨어졌을 때만 고를 수 있어요."))
	var id: Variant = command.get("way")
	if id not in WAYS:
		return _error(state, "INVALID_TARGET", Say.t("그런 방법은 없어요."))
	var way: Dictionary = ways(state)[WAYS.find(id)]
	if not way["ok"]:
		return _error(state, "INVALID_TARGET", way["why"])
	var stars: Variant = command.get("stars", 0)
	if id == "swingby" and (typeof(stars) != TYPE_INT or stars < 1 or stars > _balance.max_stars()):
		return _error(state, "INVALID_TARGET", Say.t("놀이 결과가 올바르지 않아요."))
	var next := state.duplicate(true)
	var ship: Dictionary = next["ship"]
	var words := ""
	if id == "friend":
		words = _call_friend(next, way["helper"])
	else:
		var base := _base(ship)
		_stretch(ship, base, _slow_ticks(ship, id, stars))
		words = Say.t("%s 스쳐 지나가며 빨라졌어요.") % Korean.josa(_catalog.short_name(way["passing"]), "을") if id == "swingby" else Say.t("돛을 폈어요. 별빛이 배를 조금씩 밀어요.")
	ship["drift_at"] = 0
	ship["way"] = id
	next["voyage"][id] = int(next["voyage"][id]) + 1
	Schema.add_log(next, "WAY", words, str(ship["body_id"]))
	if _letters != null:
		_letters.grant(next, "way:%s" % id)
	return Schema.result(true, "OK", words, next)


## 도착했을 때 배의 여행 기록을 지운다. 구조된 길이면 이웃이 나눠 준 연료를 싣고, 알려 줄 말을 돌려준다.
func arrived(state: Dictionary) -> String:
	var ship: Dictionary = state["ship"]
	var words := ""
	if ship["way"] == "friend" and ship["helper"] != null:
		var place: String = ship["helper"]
		var helpers: Array = state["voyage"]["helpers"]
		var rules := _rules()
		var gift: int = int(rules.get("gift_again", 20)) if place in helpers else int(rules.get("gift_first", 60))
		var before: int = int(ship["fuel"])
		ship["fuel"] = mini(before + gift, _balance.fuel_capacity_for(state))
		if place not in helpers:
			helpers.append(place)
		var got: int = int(ship["fuel"]) - before
		words = Say.t("%s 연료를 나눠 줬어요. 연료 +%d.") % [Korean.josa(helper_name(place), "이"), got]
		# 지워진 편지를 들고 온 길이면, 여기서 받은 만큼은 편지를 잘못 보여 주었을 때 또 받지 않는다
		state["lost"]["spent"] = maxi(int(state["lost"]["spent"]) - got, 0)
	ship["drift_at"] = 0
	ship["way"] = ""
	ship["helper"] = null
	ship["slow"] = null
	return words


## 도와주러 올 이웃이 사는 곳. 가려던 곳의 이웃과 친하면 그곳, 아니면 가장 친한 곳, 친구가 아직 없으면 지구.
func helper_of(state: Dictionary) -> String:
	var ship: Dictionary = state["ship"]
	var least: int = int(_rules().get("friend_level", 2))
	var best := ""
	var most := -1
	for id: String in state["bonds"]:
		var points: int = int(state["bonds"][id]["points"])
		if not _worlds.has_world(id) or not _balance.has_route(id) or _balance.bond_level(points) < least:
			continue
		if id == ship["destination_id"]:
			return id
		if points > most:
			most = points
			best = id
	return best if not best.is_empty() else _balance.emergency_body()


## 그곳에서 도우러 오는 이웃의 이름(첫째 이웃)
func helper_name(place: String) -> String:
	return str(_worlds.neighbour(place, 0)["name"])


## 스쳐 지나갈 천체. 달에서 떠났으면 그 달의 행성. 아니면 같은 식구 가운데, 떠난 곳과 가는 곳의 길 사이를 도는 가장 큰 행성
## (수성에 간 탐사선은 금성을, 명왕성에 간 탐사선은 목성을 스쳐 갔다). 사이에 없으면 식구 가운데 가장 큰 행성.
func passing_body(ship: Dictionary) -> String:
	var from: String = ship["body_id"]
	var to := str(ship["destination_id"])
	var parent: Variant = _catalog.get_body(from).get("parent_id")
	if parent != null and parent != to and _catalog.get_body(parent)["kind"] in ["planet", "dwarf"]:
		return parent
	var near := minf(_orbit(from), _orbit(to))
	var far := maxf(_orbit(from), _orbit(to))
	var best := ""
	var most := 0.0
	for id: String in _catalog.system_bodies(_catalog.system_of(from)):
		var body: Dictionary = _catalog.get_body(id)
		if body["kind"] != "planet" or id in [from, to]:
			continue
		var size := float(body["radius_km"]) if body.get("radius_km") != null else 1.0
		if _orbit(id) > near and _orbit(id) < far:
			size *= 1000.0
		if size > most:
			most = size
			best = id
	return best


## 별에서 떨어진 거리. 달이면 그 행성의 거리, 다른 별이면 끝없이 멀다고 본다.
func _orbit(id: String) -> float:
	var body: Dictionary = _catalog.get_body(id)
	var parent: Variant = body.get("parent_id")
	if parent != null and _catalog.get_body(parent)["kind"] in ["planet", "dwarf"]:
		body = _catalog.get_body(parent)
	return float(body["orbit_radius_km"]) if body.get("orbit_radius_km") != null else INF


# ── 셈 ──

func _rules() -> Dictionary:
	return _balance.drift()


func _crosses(ship: Dictionary) -> bool:
	return _catalog.system_of(ship["body_id"]) != _catalog.system_of(ship["destination_id"])


## 멈춘 자리에서 원래 걸렸을 틱: 같은 식구 안이면 끝까지, 다른 별로 가는 길이면 둥근 문까지.
func _base(ship: Dictionary) -> int:
	return GATE - int(ship["drift_at"]) if _crosses(ship) else int(ship["travel_ticks_remaining"])


func _slow_ticks(ship: Dictionary, way: String, stars: int = 0) -> int:
	var rules := _rules()
	if _crosses(ship):
		return int(rules["gate_sail"]) if way == "sail" else int(rules["gate_swingby"][stars - 1])
	var percent: int = int(rules["sail_percent"]) if way == "sail" else int(rules["swingby_percent"][stars - 1])
	return int(ceil(_base(ship) * percent / 100.0))


func _starlit(ship: Dictionary) -> bool:
	return _catalog.system_bodies(_catalog.system_of(ship["body_id"])).any(func(id: String) -> bool: return _catalog.get_body(id)["kind"] == "star")


static func _stretch(ship: Dictionary, base: int, ticks: int) -> void:
	var gone: int = int(ship["travel_ticks_total"]) - int(ship["travel_ticks_remaining"])
	ship["slow"] = {"from": gone, "base": base, "ticks": ticks}
	ship["travel_ticks_total"] = int(ship["travel_ticks_total"]) + ticks - base
	ship["travel_ticks_remaining"] = int(ship["travel_ticks_remaining"]) + ticks - base


func _rescue_ticks(ship: Dictionary, helper: String) -> int:
	if helper == ship["destination_id"]:
		return int(ship["travel_ticks_remaining"])
	if helper == ship["body_id"]:
		return int(_rules().get("home_ticks", 12))
	return int(_balance.route(ship["body_id"], helper).get("ticks", 24))


func _call_friend(state: Dictionary, helper: String) -> String:
	var ship: Dictionary = state["ship"]
	var ticks := _rescue_ticks(ship, helper)
	if helper != ship["destination_id"]:
		ship["destination_id"] = helper
		# 다른 별로 가면 둥근 문 앞에서, 아니면 길 한가운데에서 다시 떠난다.
		var gone := 1 if _crosses(ship) else ticks
		ship["travel_ticks_remaining"] = ticks
		ship["travel_ticks_total"] = ticks + gone
	ship["helper"] = helper
	return Say.t("%s 밧줄을 들고 왔어요. %s 함께 가요.") % [Korean.josa(helper_name(helper), "이"), Korean.josa(_catalog.short_name(helper), "으로")]


func _error(state: Dictionary, code: String, message: String) -> Dictionary:
	return Schema.result(false, code, message, state.duplicate(true))
