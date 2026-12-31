extends RefCounted
## 숨은 행성(만든이의 책상)의 규칙. 계약: apply(state, command) -> {ok, code, message, state}
##   HOLE{}                            블랙홀 중계소에서 까만 원 너머로 끌려간다. 연료는 들지 않는다. 소원을 빈 다음에 오면 새 판이 시작된다
##   MAKER_MARK{key, stars}            놀이·달리기·찾기·색칠·퀴즈의 결과. 할 일마다 가장 좋은 것만 남는다
##   MAKER_PICK{what, index}           떨어진 편지("letters")를 줍거나 재료 상자("heaps")를 연다
##   MAKER_WISH{wish, body_id}         점수가 차면 소원 하나: 가고 싶은 곳으로("place"), 연료 가득("fuel"), 재료 한 아름("armful")
## 끌려가는 일과 소원은 여행을 연 선장이 정한다. 나머지는 함께 온 친구도 한다(link/wire.gd 의 GUEST_COMMANDS).

const Say := preload("res://src/core/say.gd")
const Schema := preload("res://src/contracts/schema.gd")
const Maker := preload("res://src/content/maker.gd")
const Ground := preload("res://src/content/home_ground.gd")
const Demo := preload("res://src/core/demo.gd")

var _balance: RefCounted
var _catalog: RefCounted
var _navigation: RefCounted


func _init(balance: RefCounted, catalog: RefCounted, navigation: RefCounted) -> void:
	_balance = balance
	_catalog = catalog
	_navigation = navigation


func apply(state: Dictionary, command: Dictionary) -> Dictionary:
	if command.get("type") == "HOLE":
		return _fall(state)
	if not Maker.here(state):
		return _error(state, "INVALID_MODE", Say.t("The Prime Architect의 행성에 내려 있을 때만 할 수 있어요."))
	match command.get("type"):
		"MAKER_MARK":
			return _mark(state, command)
		"MAKER_PICK":
			return _pick(state, command)
		"MAKER_WISH":
			return _wish(state, command)
	return _error(state, "UNKNOWN_COMMAND", Say.t("알 수 없는 명령이에요."))


## 이 블랙홀로 끌려갈 수 있는가
func open(state: Dictionary) -> bool:
	var ship: Dictionary = state["ship"]
	return not Demo.on and ship["mode"] == Schema.ORBIT and _catalog.get_body(ship["body_id"]).get("kind") == "blackhole"


func _fall(state: Dictionary) -> Dictionary:
	if not open(state):
		return _error(state, "INVALID_MODE", Say.t("블랙홀 곁에 있을 때만 할 수 있어요."))
	var next := state.duplicate(true)
	var from: String = next["ship"]["body_id"]
	var message := ""
	if next["maker"].is_empty():
		next["maker"] = Maker.blank(from)
	else:
		var maker: Dictionary = next["maker"]
		message = _give_half(next)             # 지난번에 탱크가 가득 차서 맡겨 둔 연료. 새 판으로 바뀌기 전에 준다
		maker["from"] = from
		maker["visits"] += 1
		if maker["wished"]:
			maker.merge({"round": int(maker["round"]) + 1, "marks": {}, "letters": [], "heaps": [], "half": false, "wished": false}, true)
	next["ship"]["body_id"] = Maker.PLACE
	next["ship"]["mode"] = Schema.SURFACE
	next["lost"]["spent"] = 0
	Schema.add_log(next, "HOLE", Say.t("블랙홀 너머, 지도에 없는 행성에 떨어졌어요."), Maker.PLACE)
	return Schema.result(true, "OK", message, next)


func _mark(state: Dictionary, command: Dictionary) -> Dictionary:
	var key: Variant = command.get("key")
	var stars: Variant = command.get("stars")
	if not key is String or key not in Maker.KEYS or Maker.NEED.has(key) or typeof(stars) != TYPE_INT or stars < 0 or stars > 3:
		return _error(state, "INVALID_TARGET", Say.t("결과가 올바르지 않아요."))
	var next := state.duplicate(true)
	var marks: Dictionary = next["maker"]["marks"]
	var before := Maker.score(next["maker"])
	if stars > int(marks.get(key, 0)):
		marks[key] = stars
	return _settle(next, before, "")


func _pick(state: Dictionary, command: Dictionary) -> Dictionary:
	var what: Variant = command.get("what")
	var index: Variant = command.get("index")
	if not what is String or what not in ["letters", "heaps"] or typeof(index) != TYPE_INT or index < 0 or index >= (Maker.LETTERS if what == "letters" else Maker.HEAPS):
		return _error(state, "INVALID_TARGET", Say.t("주울 것을 찾을 수 없어요."))
	if index in state["maker"][what]:
		return _error(state, "ALREADY", Say.t("이미 주웠어요."))
	var next := state.duplicate(true)
	var before := Maker.score(next["maker"])
	next["maker"][what].append(index)
	var message := ""
	if what == "heaps":
		var goods := Maker.heap(int(next["maker"]["round"]), index)
		var got: Array = []
		var put := _load(next, str(goods["cargo"][0]), int(goods["cargo"][1]))
		if put > 0:
			got.append("%s %d" % [Schema.resource_name(goods["cargo"][0]), put])
		if _stock(next, goods["stock"], 2) > 0:
			got.append("%s 2" % Ground.name_of(goods["stock"]))
		message = Say.t("상자에 든 것: %s.") % Say.listed(got) if not got.is_empty() else Say.t("가방이 가득 차서 하나도 담지 못했어요.")
	return _settle(next, before, message)


## 점수가 달라졌으면 알리고, 절반을 넘기면 연료를 선물한다
func _settle(next: Dictionary, before: int, message: String) -> Dictionary:
	var maker: Dictionary = next["maker"]
	var now := Maker.score(maker)
	if now > before:
		message = (message + " " + Say.t("%d점을 얻어 모두 %d점이에요.") % [now - before, now]).strip_edges()
	message = (message + " " + _give_half(next)).strip_edges()
	if keeps(maker) and before < Maker.HALF:
		message = (message + " " + Say.t("연료 탱크가 가득해서, The Prime Architect가 선물을 맡아 두었어요.")).strip_edges()
	return Schema.result(true, "OK", message, next)


## 절반을 넘겼는데 탱크가 가득 차서 맡겨 둔 연료 선물이 있는가
static func keeps(maker: Dictionary) -> bool:
	return not maker.is_empty() and Maker.score(maker) >= Maker.HALF and not maker["half"]


## 맡아 둔 연료 선물을 탱크에 넣는다. 탱크가 가득 차 있으면 그대로 맡아 둔다
func _give_half(next: Dictionary) -> String:
	if not keeps(next["maker"]):
		return ""
	var put := _fuel(next, Maker.HALF_FUEL)
	if put <= 0:
		return ""
	next["maker"]["half"] = true
	return Say.t("The Prime Architect가 연료 %d만큼을 선물했어요.") % put


func _wish(state: Dictionary, command: Dictionary) -> Dictionary:
	var maker: Dictionary = state["maker"]
	var wish: Variant = command.get("wish")
	if maker["wished"]:
		return _error(state, "ALREADY", Say.t("이번 소원은 이미 이루어졌어요. 다음에 다시 오면 새로 시작해요."))
	if Maker.score(maker) < Maker.GOAL:
		return _error(state, "LOCKED", Say.t("%d점을 모으면 소원을 빌 수 있어요.") % Maker.GOAL)
	var next := state.duplicate(true)
	next["maker"]["wished"] = true
	var message := ""
	match wish:
		"place":
			var target: Variant = command.get("body_id")
			if not can_go(state, target):
				return _error(state, "INVALID_TARGET", Say.t("그곳으로는 데려다줄 수 없어요. 내릴 수 있는 곳을 골라요."))
			message = _navigation.carry(next, target)
		"fuel":
			if _fuel(next, _balance.fuel_capacity_for(next)) <= 0:
				return _error(state, "FULL", Say.t("연료 탱크가 이미 가득 찼어요. 다른 소원을 골라 봐요."))
			message = Say.t("연료 탱크가 가득 찼어요. 어디까지 가 볼까요?")
		"armful":
			var got: Array = []
			for resource: String in Maker.ARMFUL:
				var put := _load(next, resource, Maker.ARMFUL[resource])
				if put > 0:
					got.append("%s %d" % [Schema.resource_name(resource), put])
			var stuffed := false
			for stuff: String in Ground.order():
				stuffed = _stock(next, stuff, Maker.ARMFUL_STOCK) > 0 or stuffed
			if stuffed:
				got.append(Say.t("내 행성의 재료 한 아름"))
			if got.is_empty():
				return _error(state, "FULL", Say.t("가방이 가득 차 있어요. 다른 소원을 골라 봐요."))
			message = Say.t("The Prime Architect가 챙겨 줬어요: %s.") % Say.listed(got)
		_:
			return _error(state, "INVALID_TARGET", Say.t("소원을 골라 주세요."))
	Schema.add_log(next, "WISH", message, Maker.PLACE)
	return Schema.result(true, "OK", message, next)


## 이 소원을 지금 빌면 받을 것이 있는가. 없으면 소원 종이에서 고르지 못하게 한다
func gives(state: Dictionary, wish: String) -> bool:
	match wish:
		"fuel":
			return int(state["ship"]["fuel"]) < _balance.fuel_capacity_for(state)
		"armful":
			var stock: Dictionary = {} if state["home"].is_empty() else state["home"]["stock"]
			return Schema.total(state["ship"]["cargo"]) < _balance.cargo_capacity() \
					or not state["home"].is_empty() and Ground.order().any(func(stuff: String) -> bool: return int(stock.get(stuff, 0)) < Ground.MOST)
	return true


## 소원으로 데려다줄 수 있는 곳: 우체국 길이 닿고 내릴 수 있는 곳이면 어디든. 외계행성도 된다
func can_go(state: Dictionary, target: Variant) -> bool:
	if not _balance.has_route(target) or not _catalog.has_body(target) or not Demo.allows(target):
		return false
	return bool(_catalog.get_body(target)["landable"]) and target != state["ship"]["body_id"]


## 담을 수 있는 만큼 담고 담은 수를 돌려준다
func _load(next: Dictionary, resource: String, count: int) -> int:
	var cargo: Dictionary = next["ship"]["cargo"]
	var put := clampi(_balance.cargo_capacity() - Schema.total(cargo), 0, count)
	cargo[resource] = Schema.amount(cargo, resource) + put
	return put


func _stock(next: Dictionary, stuff: String, count: int) -> int:
	if next["home"].is_empty():
		return 0
	var stock: Dictionary = next["home"]["stock"]
	var had := int(stock.get(stuff, 0))
	stock[stuff] = mini(had + count, Ground.MOST)
	return int(stock[stuff]) - had


func _fuel(next: Dictionary, count: int) -> int:
	var ship: Dictionary = next["ship"]
	var put := clampi(_balance.fuel_capacity_for(next) - int(ship["fuel"]), 0, count)
	ship["fuel"] = int(ship["fuel"]) + put
	return put


func _error(state: Dictionary, code: String, message: String) -> Dictionary:
	return Schema.result(false, code, message, state)
