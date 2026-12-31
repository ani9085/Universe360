extends RefCounted
## 집 안을 꾸미는 규칙. 계약: apply(state, command, rules) -> {ok, code, message, state}
##   HOME_OPEN{id}                                그 집에 처음 들어간다. 벽과 바닥을 바르고 첫 가구 몇 개를 놓는다
##   HOME_DESIGN{design, room, item}              가구나 오브제를 만든다(도안이 하나 는다). room 과 item 을 주면 그 자리의 것을 새 도안으로 바꾸고, 아무 데도 남지 않은 옛 도안은 버린다
##   HOME_UNMAKE{id}                              도안을 버린다. 놓인 것도 함께 사라지고 든 재료는 돌아온다
##   HOME_SET{room, design, at, turn, on} · HOME_SHIFT{room, id, at, turn, on} · HOME_CLEAR{room, id}   방에 놓고, 옮기고, 치운다. 얹혀 있던 것도 함께 간다
##   HOME_PAPER{room, side, skin}                 벽(wall)이나 바닥(floor)을 새로 바른다. skin 은 [잉크, 포장지]
##   PAPER_GET{place}                             마을의 집에서 그 마을의 포장지를 얻는다. 어느 여행자든 된다(link/wire.gd)
## 방은 집(home["things"])의 id 를 따라간다. 집을 도로 넣으면 방은 id 0 으로 남아 있다가, 같은 집을 다시 놓으면 돌아온다.

const Say := preload("res://src/core/say.gd")
const Schema := preload("res://src/contracts/schema.gd")
const Korean := preload("res://src/core/korean.gd")
const Goods := preload("res://src/content/goods.gd")
const Papers := preload("res://src/content/papers.gd")
const Rooms := preload("res://src/content/rooms.gd")
const Inside := preload("res://src/home/rooms.gd")
const Ground := preload("res://src/content/home_ground.gd")


static func apply(state: Dictionary, command: Dictionary, rules: Dictionary) -> Dictionary:
	match command.get("type"):
		"HOME_OPEN":
			return _open(state, command, rules)
		"HOME_DESIGN":
			return _design(state, command, rules)
		"HOME_UNMAKE":
			return _unmake(state, command)
		"HOME_SET":
			return _lay(state, command, rules)
		"HOME_SHIFT":
			return _shift(state, command)
		"HOME_CLEAR":
			return _clear(state, command)
		"HOME_PAPER":
			return _paper(state, command)
	return _error(state, "UNKNOWN_COMMAND", Say.t("알 수 없는 명령이에요."))


static func get_paper(state: Dictionary, command: Dictionary) -> Dictionary:
	var place: Variant = command.get("place")
	if not place is String or Papers.of_place(place) == 0:
		return _error(state, "INVALID_TARGET", Say.t("여기에는 포장지가 없어요."))
	if state["ship"]["mode"] != Schema.SURFACE or state["ship"]["body_id"] != place:
		return _error(state, "INVALID_MODE", Say.t("그곳에 내려 있을 때만 할 수 있어요."))
	if place in state["papers"]:
		return _error(state, "ALREADY", Say.t("이 포장지는 벌써 가지고 있어요."))
	var next := state.duplicate(true)
	next["papers"].append(place)
	return Schema.result(true, "OK", "", next)


# ── 물음 ──

static func room_at(home: Dictionary, id: Variant) -> int:
	for index: int in range(home["rooms"].size()):
		if typeof(id) == TYPE_INT and id > 0 and home["rooms"][index]["id"] == id:
			return index
	return -1


static func room_of(home: Dictionary, id: Variant) -> Dictionary:
	var at := room_at(home, id)
	return home["rooms"][at] if at >= 0 else {}


## 놓인 수 {도안: 수}
static func used(home: Dictionary, design_id: int) -> int:
	var many := 0
	for room: Dictionary in home["rooms"]:
		for item: Dictionary in room["items"]:
			many += int(item["design"] == design_id)
	return many


## 아직 꾸미지 않은 집의 첫 모습. 도안은 이미 있는 것을 쓰고, 없으면 더한다. 셈이 끝난 home 을 돌려준다
static func opened(home: Dictionary, id: int, kind: String, rules: Dictionary) -> Dictionary:
	var next := home.duplicate(true)
	var first: Dictionary = Rooms.FIRST[kind]
	var room := {"id": id, "kind": kind, "wall": first["wall"].duplicate(), "floor": first["floor"].duplicate(), "items": []}
	for row: Array in first["items"]:
		var design := Rooms.first_design(row)
		var known := _same(next["designs"], design)
		if known == 0:
			if next["designs"].size() >= int(rules.get("designs_most", 40)):
				continue
			known = next["next"]
			next["designs"].append({"id": known}.merged(design))
			next["next"] += 1
		var item := {"id": next["next"], "design": known, "at": row[2].duplicate(), "turn": row[3], "on": 0}
		if Inside.why_not(room, next["designs"], item).is_empty():
			room["items"].append(item)
			next["next"] += 1
	next["rooms"].append(room)
	return next


static func _same(designs: Array, design: Dictionary) -> int:
	for known: Dictionary in designs:
		if Goods.key_of(known) == Goods.key_of(design):
			return known["id"]
	return 0


## 만들 때 쓸 수 있는 재료. 놓인 것을 고치는 중이면(target {room, item}) 그것에 든 재료가 돌아오므로 함께 센다
static func stock(state: Dictionary, target: Dictionary = {}) -> Dictionary:
	var have: Dictionary = state["home"]["stock"].duplicate()
	var item := Inside.item_of(room_of(state["home"], target["room"]), target["item"]) if not target.is_empty() else {}
	if not item.is_empty() and used(state["home"], item["design"]) == 1:
		for stuff: String in Goods.cost(Inside.design_of(state["home"]["designs"], item["design"])):
			have[stuff] = mini(int(have.get(stuff, 0)) + 1, Ground.MOST)
	return have


## 들고 있는 재료로 만들 수 있는가. 모자란 재료의 이름들
static func lacks(state: Dictionary, design: Dictionary, target: Dictionary = {}) -> Array:
	var cost := Goods.cost(design)
	var have := stock(state, target)
	return cost.keys().filter(func(stuff: String) -> bool: return int(have.get(stuff, 0)) < int(cost[stuff]))


## 가지지 않은 포장지를 썼는가
static func _strange(state: Dictionary, skins: Array) -> bool:
	var owned := Papers.owned(state)
	return skins.any(func(skin: Array) -> bool: return skin[1] not in owned)


# ── 명령 ──

static func _open(state: Dictionary, command: Dictionary, rules: Dictionary) -> Dictionary:
	var home: Dictionary = state["home"]
	var kind := ""
	for thing: Dictionary in home["things"]:
		if thing["id"] == command.get("id") and Rooms.has(thing["kind"]):
			kind = thing["kind"]
	if kind.is_empty():
		return _error(state, "INVALID_TARGET", Say.t("들어갈 수 있는 집이 아니에요."))
	if room_at(home, command["id"]) >= 0:
		return _error(state, "ALREADY", Say.t("벌써 꾸민 집이에요."))
	if home["rooms"].size() >= int(rules.get("rooms_most", 8)):
		return _error(state, "FULL", Say.t("집 안은 %d채까지 꾸밀 수 있어요.") % int(rules.get("rooms_most", 8)))
	var next := state.duplicate(true)
	next["home"] = opened(home, command["id"], kind, rules)
	return Schema.result(true, "OK", "", next)


static func _design(state: Dictionary, command: Dictionary, rules: Dictionary) -> Dictionary:
	var design: Variant = command.get("design")
	if not Goods.sound(design, Papers.size()):
		return _error(state, "INVALID_TARGET", Say.t("모양을 다시 골라 주세요."))
	var skins: Array = design["skins"] + design.get("bits", []).map(func(bit: Array) -> Array: return [bit[7], bit[8]])
	if _strange(state, skins):
		return _error(state, "LOCKED", Say.t("아직 얻지 못한 포장지예요."))
	var next := state.duplicate(true)
	var home: Dictionary = next["home"]
	var clean := {"id": home["next"], "kind": design["kind"], "size": design["size"], "parts": design["parts"].duplicate(), "skins": design["skins"].duplicate(true)}
	if design["kind"] == Goods.OWN:
		clean["bits"] = design["bits"].duplicate(true)
	var old := 0
	var room := {}
	var item := {}
	if command.get("room") != null:
		room = room_of(home, command["room"])
		item = Inside.item_of(room, command.get("item")) if not room.is_empty() else {}
		if item.is_empty():
			return _error(state, "INVALID_TARGET", Say.t("그 물건은 여기 없어요."))
		old = item["design"]
	var same := _same(home["designs"], clean)
	if same != 0 and item.is_empty():
		return _error(state, "ALREADY", Say.t("똑같은 것이 벌써 있어요."))
	if same != 0:
		clean["id"] = same
	else:
		home["designs"].append(clean)
		home["next"] += 1
	if not item.is_empty():                    # 놓인 자리에서 고쳐 만들기
		var trial := item.duplicate(true)
		trial["design"] = clean["id"]
		var problem := Inside.why_not(room, home["designs"], trial)
		if problem.is_empty():
			item["design"] = clean["id"]
			for other: Dictionary in room["items"]:
				if other["on"] == item["id"] and problem.is_empty():
					problem = Inside.why_not(room, home["designs"], other)
		if not problem.is_empty():
			return _error(state, "BLOCKED", problem)
		if old != clean["id"] and used(home, old) == 0:
			_drop(home, old)
	if home["designs"].size() > int(rules.get("designs_most", 40)):
		return _error(state, "FULL", Say.t("만든 것은 %d가지까지 간직할 수 있어요. 하나를 버리고 다시 만들어 보세요.") % int(rules.get("designs_most", 40)))
	if same == 0:
		for stuff: String in Goods.cost(clean):
			if int(home["stock"].get(stuff, 0)) < 1:
				return _error(state, "NO_STUFF", Say.t("%s 모자라요. 땅을 파면 나와요.") % Korean.josa(Ground.name_of(stuff), "이"))
			home["stock"][stuff] -= 1
	return Schema.result(true, "OK", "", next)


static func _unmake(state: Dictionary, command: Dictionary) -> Dictionary:
	if Inside.design_of(state["home"]["designs"], command.get("id")).is_empty():
		return _error(state, "INVALID_TARGET", Say.t("그 물건은 여기 없어요."))
	var next := state.duplicate(true)
	for room: Dictionary in next["home"]["rooms"]:
		for item: Dictionary in room["items"].filter(func(one: Dictionary) -> bool: return one["design"] == command["id"]):
			_lift(room, item["id"])
	_drop(next["home"], command["id"])
	return Schema.result(true, "OK", "", next)


## 도안을 버리고 든 재료를 돌려받는다
static func _drop(home: Dictionary, id: int) -> void:
	var design := Inside.design_of(home["designs"], id)
	for stuff: String in Goods.cost(design):
		home["stock"][stuff] = mini(int(home["stock"].get(stuff, 0)) + 1, Ground.MOST)
	home["designs"].erase(design)


## 방에서 치운다. 그 위에 얹힌 것도 함께
static func _lift(room: Dictionary, id: int) -> void:
	room["items"] = room["items"].filter(func(item: Dictionary) -> bool: return item["id"] != id and item["on"] != id)


static func _lay(state: Dictionary, command: Dictionary, rules: Dictionary) -> Dictionary:
	var room := room_of(state["home"], command.get("room"))
	if room.is_empty() or Inside.design_of(state["home"]["designs"], command.get("design")).is_empty():
		return _error(state, "INVALID_TARGET", Say.t("그 물건은 여기 없어요."))
	if room["items"].size() >= int(rules.get("items_most", 30)):
		return _error(state, "FULL", Say.t("방 하나에는 %d개까지 놓을 수 있어요.") % int(rules.get("items_most", 30)))
	var item := {"id": state["home"]["next"], "design": command["design"], "at": command.get("at"), "turn": command.get("turn"), "on": command.get("on", 0)}
	var problem := Inside.why_not(room, state["home"]["designs"], item)
	if not problem.is_empty():
		return _error(state, "BLOCKED", problem)
	var next := state.duplicate(true)
	room_of(next["home"], command["room"])["items"].append(item.duplicate(true))
	next["home"]["next"] += 1
	return Schema.result(true, "OK", "", next)


static func _shift(state: Dictionary, command: Dictionary) -> Dictionary:
	var room := room_of(state["home"], command.get("room"))
	var item := Inside.item_of(room, command.get("id")) if not room.is_empty() else {}
	if item.is_empty():
		return _error(state, "INVALID_TARGET", Say.t("그 물건은 여기 없어요."))
	var moved := {"id": item["id"], "design": item["design"], "at": command.get("at"), "turn": command.get("turn"), "on": command.get("on", 0)}
	var problem := Inside.why_not(room, state["home"]["designs"], moved)
	if not problem.is_empty():
		return _error(state, "BLOCKED", problem)
	var next := state.duplicate(true)
	Inside.item_of(room_of(next["home"], command["room"]), item["id"]).merge(moved.duplicate(true), true)
	return Schema.result(true, "OK", "", next)


static func _clear(state: Dictionary, command: Dictionary) -> Dictionary:
	var room := room_of(state["home"], command.get("room"))
	if room.is_empty() or Inside.item_of(room, command.get("id")).is_empty():
		return _error(state, "INVALID_TARGET", Say.t("그 물건은 여기 없어요."))
	var next := state.duplicate(true)
	_lift(room_of(next["home"], command["room"]), command["id"])
	return Schema.result(true, "OK", "", next)


static func _paper(state: Dictionary, command: Dictionary) -> Dictionary:
	if room_at(state["home"], command.get("room")) < 0 or command.get("side") not in ["wall", "floor"] or not Inside.paper_sound(command.get("skin"), Papers.size()):
		return _error(state, "INVALID_TARGET", Say.t("벽지를 다시 골라 주세요."))
	if _strange(state, [command["skin"]]):
		return _error(state, "LOCKED", Say.t("아직 얻지 못한 포장지예요."))
	var next := state.duplicate(true)
	room_of(next["home"], command["room"])[command["side"]] = command["skin"].duplicate()
	return Schema.result(true, "OK", "", next)


# ── 집을 넣고 놓을 때 ──

## 집을 도로 넣었다. 방은 남겨 둔다
static func put_away(home: Dictionary, thing_id: int) -> void:
	var at := room_at(home, thing_id)
	if at >= 0:
		home["rooms"][at]["id"] = 0


## 집을 놓았다. 넣어 둔 방이 있으면 돌려준다
static func bring_back(home: Dictionary, thing: Dictionary) -> void:
	for room: Dictionary in home["rooms"]:
		if room["id"] == 0 and room["kind"] == thing["kind"]:
			room["id"] = thing["id"]
			return


static func _error(state: Dictionary, code: String, message: String) -> Dictionary:
	return Schema.result(false, code, message, state)
