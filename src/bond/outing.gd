extends "res://src/bond/bond.gd"
## 탐험: 행성 카드 읽기, 보물 파기, 돌림판, 놀이 보따리, 탐험 수첩의 도장. 이웃과의 사이(bond.gd) 위에 얹은 규칙이다.
## 무엇이 나올지는 세계 씨앗과 돌린 횟수로 정해져서, 같은 저장에서는 늘 같은 칸이 나온다.

const Terrain := preload("res://src/colony/terrain_generator.gd")
const Yard := preload("res://src/content/yard.gd")

const KINDS: Array = ["arrive", "card", "greet", "play", "wish", "found", "sky", "dance", "treasure", "wheel"]
const FULL_TANK_BOND := 3        ## 연료나 재료를 더 실을 수 없을 때 대신 받는 친밀도
const RELAY_KINDS: Array = ["arrive", "card", "sling"]


func apply(state: Dictionary, command: Dictionary) -> Dictionary:
	match command.get("type"):
		"READ_CARD":
			return _read_card(state, command)
		"DIG":
			return _dig(state, command)
		"SPIN":
			return _spin(state, command)
		"YARD":
			return _yard(state, command)
		"STAMP":
			return _stamp(state, command)
	return super.apply(state, command)


# ── 읽기 전용 도우미 ──

## 그곳에서 모을 수 있는 도장의 종류
func kinds(place_id: String) -> Array:
	if _worlds.is_relay(place_id):
		return RELAY_KINDS.duplicate()
	var out := KINDS.duplicate()
	if _worlds.wish(place_id).is_empty():
		out.erase("wish")
	if _worlds.sky(place_id).is_empty():
		out.erase("sky")
	return out


## 그 도장을 찍을 만큼 해냈는지. 가 보지 않은 곳은 카드를 읽었어도 수첩에 쪽이 없다.
func done(state: Dictionary, place_id: String, kind: String) -> bool:
	if place_id not in state["discovered"]:
		return false
	var bond := Schema.bond_of(state, place_id)
	match kind:
		"arrive":
			return true
		"card":
			return place_id in state["cards"]
		"greet":
			return bond["greeted"].size() >= _balance.native_count(place_id)
		"play":
			return int(bond["best"]) > 0
		"wish":
			return bond["gift"]
		"found":
			return bond["found"].size() >= _balance.found_count(place_id)
		"sky":
			return bond["gazed"]
		"dance":
			return bond["danced"]
		"treasure":
			return bond["dug"]
		"wheel":
			return int(bond["spins"]) > 0
		"sling":
			return int(state["relays"].get(place_id, {}).get("best", 0)) > 0
	return false


## 보물 지도를 가진 이웃의 번호. 마을에서 떨어져 사는 마지막 이웃이다.
func map_keeper(place_id: String) -> int:
	return _balance.native_count(place_id) - 1


## 지도를 받았고 아직 보물을 찾지 못했는지
func hunting(state: Dictionary, place_id: String) -> bool:
	var bond := Schema.bond_of(state, place_id)
	return not bond["dug"] and map_keeper(place_id) in bond["greeted"]


## 여럿을 해야 찍는 도장(인사, 숨은 물건)은 지금까지 몇이나 했는지. Vector2i(한 것, 모두)
func stamp_part(state: Dictionary, place_id: String, kind: String) -> Vector2i:
	var bond := Schema.bond_of(state, place_id)
	return Vector2i(bond["greeted"].size(), _balance.native_count(place_id)) if kind == "greet" else Vector2i(bond["found"].size(), _balance.found_count(place_id))


func stamped(state: Dictionary, place_id: String) -> Array:
	return state["stamps"].get(place_id, [])


## 해냈지만 아직 찍지 않은 도장
func waiting(state: Dictionary, place_id: String) -> Array:
	var got := stamped(state, place_id)
	return kinds(place_id).filter(func(kind: String) -> bool: return kind not in got and done(state, place_id, kind))


## 가 본 곳 모두에서 찍을 수 있는 도장의 수
func waiting_count(state: Dictionary) -> int:
	var sum := 0
	for place_id: String in state["discovered"]:
		if _worlds.has_world(place_id) or _worlds.is_relay(place_id):
			sum += waiting(state, place_id).size()
	return sum


func stamp_count(state: Dictionary) -> int:
	var sum := 0
	for place_id: String in state["stamps"]:
		sum += state["stamps"][place_id].size()
	return sum


## 도장 수로 얻은 이름 {name, next: 다음 이름까지 필요한 수(없으면 0)}
func rank(state: Dictionary) -> Dictionary:
	var count := stamp_count(state)
	var out := {"name": "", "next": 0}
	for row: Dictionary in _balance.stamps()["ranks"]:
		if count >= int(row["from"]):
			out["name"] = row["name"]
			out["next"] = 0
		elif out["next"] == 0:
			out["next"] = int(row["from"])
	return out


## 다음에 돌릴 수 있을 때까지 남은 시간(tick)
func spin_wait(state: Dictionary, place_id: String) -> int:
	var last: int = int(Schema.bond_of(state, place_id)["last_spin"])
	if last < 0:
		return 0
	return maxi(last + int(_balance.wheel()["rest_ticks"]) - int(state["tick"]), 0)


## 다음에 멈출 칸의 번호. 여덟 칸이 나올 가능성은 모두 같다.
func next_slot(state: Dictionary, place_id: String) -> int:
	var spins: int = int(Schema.bond_of(state, place_id)["spins"])
	var mixed := Terrain.hash32(int(state["world_seed"]) ^ Terrain.hash_string(place_id) ^ ((spins * 0x9E3779B1) & Terrain.MASK32) ^ 0x3A11)
	return int((mixed >> 8) % _balance.wheel()["slots"].size())


## 놀이 보따리의 놀이에서 그곳에서 딴 별
func yard_stars(state: Dictionary, place_id: String, game: String) -> int:
	return int(Schema.bond_of(state, place_id)["yard"].get(game, 0))


## 놀이 보따리의 놀이는 별 셋을 딴 곳이 늘수록 조금씩 어려워진다(0~2). 지금 있는 곳은 빼고 센다.
func yard_tier(state: Dictionary, place_id: String, game: String) -> int:
	var done_ := 0
	for other: String in state["bonds"]:
		if other != place_id and yard_stars(state, other, game) >= _balance.max_stars():
			done_ += 1
	return 0 if done_ < 1 else (1 if done_ < 4 else 2)


# ── 명령 ──

## 행성 카드를 읽었다. 어디서든, 아직 가 보지 않은 곳의 카드도 읽을 수 있다.
func _read_card(state: Dictionary, command: Dictionary) -> Dictionary:
	var place_id: Variant = command.get("place_id")
	if not place_id is String or not (_worlds.has_world(place_id) or _worlds.is_relay(place_id)):
		return _error(state, "INVALID_TARGET", Say.t("그런 곳은 없어요."))
	var next := state.duplicate(true)
	if place_id not in next["cards"]:
		next["cards"].append(place_id)
	return Schema.result(true, "OK", "", next)


func _dig(state: Dictionary, command: Dictionary) -> Dictionary:
	var place_id: String = command["place_id"]
	var bond := Schema.bond_of(state, place_id)
	if not bond["dug"] and not hunting(state, place_id):
		return _error(state, "LOCKED", Say.t("먼저 보물 지도를 가진 이웃을 만나요."))
	if bond["dug"]:
		return _error(state, "INVALID_TARGET", Say.t("이곳의 보물은 이미 찾았어요."))
	var next := state.duplicate(true)
	_open(next, place_id)["dug"] = true
	var message := Say.t("보물을 찾았어요. %s") % _gain_text(_add_points(next, place_id, _balance.bond_points("treasure")))
	Schema.add_log(next, "TREASURE", message, place_id)
	return Schema.result(true, "OK", message, next)


func _spin(state: Dictionary, command: Dictionary) -> Dictionary:
	var place_id: String = command["place_id"]
	var wait := spin_wait(state, place_id)
	if wait > 0:
		return _error(state, "LOCKED", Say.t("돌림판이 쉬고 있어요. %d초 뒤에 다시 돌릴 수 있어요.") % wait)
	var slot: Dictionary = _balance.wheel()["slots"][next_slot(state, place_id)]
	var next := state.duplicate(true)
	var bond := _open(next, place_id)
	bond["spins"] = int(bond["spins"]) + 1
	bond["last_spin"] = -1 if slot["kind"] == "again" else int(next["tick"])
	var message := Say.t("한 번 더 돌릴 수 있어요.")
	match str(slot["kind"]):
		"fuel":
			var gained := _add_fuel(next, int(slot["amount"]))
			# 탱크가 가득하면 꽝이 되지 않게 친밀도를 대신 준다
			message = Say.t("연료 +%d. 이제 연료 탱크가 가득해요.") % gained if gained > 0 and gained < int(slot["amount"]) else _fuel_words(gained) if gained > 0 else Say.t("연료 탱크가 가득해서 친밀도를 받았어요. 친밀도 +%d.") % _add_points(next, place_id, FULL_TANK_BOND)["points"]
		"bond", "story":
			message = _gain_text(_add_points(next, place_id, int(slot["amount"])))
		"gift":
			var resource: String = _balance.planet(place_id).get("answer", {}).get("resource", "parts")
			var cargo: Dictionary = next["ship"]["cargo"]
			var given: int = mini(int(slot["amount"]), _balance.cargo_capacity() - Schema.total(cargo))
			if given > 0:
				cargo[resource] = Schema.amount(cargo, resource) + given
				message = Say.t("%s %d개를 받았어요.") % [Schema.resource_name(resource), given]
			else:
				message = Say.t("화물칸이 가득해서 친밀도를 받았어요. 친밀도 +%d.") % _add_points(next, place_id, FULL_TANK_BOND)["points"]
	Schema.add_log(next, "SPIN", message, place_id)
	var out := Schema.result(true, "OK", "", next)      # 결과는 돌림판이 멈춘 다음 종이가 알려 준다
	return out


## 돌려서 받은 것을 알리는 글(화면이 판이 멈춘 뒤에 보여 준다)
func spin_words(state: Dictionary) -> String:
	for index: int in range(state["log"].size() - 1, -1, -1):
		if state["log"][index]["kind"] == "SPIN":
			return state["log"][index]["text"]
	return ""


static func _fuel_words(gained: int) -> String:
	return Say.t("연료 +%d.") % gained if gained > 0 else Say.t("연료 탱크가 이미 가득해요.")


## 놀이 보따리에서 지구의 마당 놀이를 했다. 그곳에서 새로 딴 별에만 친밀도를 주고, 이웃을 쉬게 하지 않는다.
func _yard(state: Dictionary, command: Dictionary) -> Dictionary:
	var place_id: String = command["place_id"]
	var game: Variant = command.get("game")
	var stars: Variant = command.get("stars")
	if not game is String or game not in Yard.BUNDLE or typeof(stars) != TYPE_INT or stars < 0 or stars > _balance.max_stars():
		return _error(state, "INVALID_TARGET", Say.t("놀이 결과가 올바르지 않아요."))
	var next := state.duplicate(true)
	var had := yard_stars(state, place_id, game)
	if stars <= had:
		return Schema.result(true, "OK", Say.t("별 %d개! 이곳에서 딴 별은 그대로 %d개예요.") % [stars, had] if stars > 0 else "", next)
	_open(next, place_id)["yard"][game] = stars
	var message := Say.t("별 %d개! %s") % [stars, _gain_text(_add_points(next, place_id, (stars - had) * _balance.bond_points("yard_star")))]
	message += _set_box(state, next, place_id)
	Schema.add_log(next, "YARD", message, place_id)
	return Schema.result(true, "OK", message, next)


func _stamp(state: Dictionary, command: Dictionary) -> Dictionary:
	var place_id: Variant = command.get("place_id")
	var kind: Variant = command.get("kind")
	if not place_id is String or not (_worlds.has_world(place_id) or _worlds.is_relay(place_id)) or kind not in kinds(place_id):
		return _error(state, "INVALID_TARGET", Say.t("그런 도장은 없어요."))
	if kind in stamped(state, place_id):
		return _error(state, "INVALID_TARGET", Say.t("이미 찍은 도장이에요."))
	if not done(state, place_id, kind):
		return _error(state, "LOCKED", Say.t("아직 찍을 수 없는 도장이에요."))
	var next := state.duplicate(true)
	var before: String = rank(state)["name"]
	if not next["stamps"].has(place_id):
		next["stamps"][place_id] = []
	next["stamps"][place_id].append(kind)
	var rules: Dictionary = _balance.stamps()
	var fuel: int = int(rules["fuel"])
	var full: bool = next["stamps"][place_id].size() == kinds(place_id).size()
	if full:
		fuel += int(rules["page_fuel"])
	var gained := _add_fuel(next, fuel)
	var message := ""
	if full:
		message = Say.t("%s의 도장을 모두 모았어요!") % _worlds.title(place_id) + (" " + _fuel_words(gained) if gained > 0 else "")
	var after: String = rank(next)["name"]
	if after != before:
		message = (message + " " + Say.t("이제 '%s'라고 불러요.") % after).strip_edges()
	Schema.add_log(next, "STAMP", message if not message.is_empty() else Say.t("탐험 수첩에 도장을 찍었어요."), place_id)
	return Schema.result(true, "OK", message, next)
