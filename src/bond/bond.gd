extends RefCounted
## 이웃과의 사이(친밀도)·배달·중계소 놀이 규칙.
## 계약: apply(state, command) -> {ok, code, message, state}. 입력 상태는 고치지 않는다.
##   CHOOSE_HERO{hero_id}  GREET{place_id, neighbour_id}  GIFT{place_id}  COLLECT{place_id, item_id}
##   PLAY{place_id, stars}  GAZE{place_id}  HEAR{place_id, step}  TAKE_LETTER{}  DELIVER{place_id}  READ_SLIP{slip}  MARK{mark}  SLINGSHOT{place_id, stars}  TRIP{trip_id, stars}  WRITE_CAPSULE{place_id, text}  OPEN_CAPSULE
##
## 규칙(모두 게임 설정):
##  * 얻은 점수 × 지금 단계의 배율만큼 연료가 바로 찬다. 단계가 오르면 연료 탱크도 커진다.
##  * 놀이는 새로 딴 별마다 많이, 이미 딴 별은 조금 준다. 별 0개는 쉬지 않고 바로 다시 할 수 있다.
##  * '아는 사이'부터 함께 별을 볼 수 있다. 곳마다 처음 한 번 점수를 준다.
##  * 별 3개를 처음 따거나 '단짝'이 되면 우주가 이론 편지를 보낸다.

const Say := preload("res://src/core/say.gd")
const Schema := preload("res://src/contracts/schema.gd")
const Korean := preload("res://src/core/korean.gd")
const Cosmos := preload("res://src/catalog/cosmos.gd")
const Dances := preload("res://src/content/dances.gd")
const Alien := preload("res://src/content/alien.gd")
const Hearing := preload("res://src/content/hearing.gd")

var _balance: RefCounted
var _worlds: RefCounted
var _letters: RefCounted
var _catalog: RefCounted


func _init(balance: RefCounted, worlds: RefCounted, letters: RefCounted, catalog: RefCounted) -> void:
	_balance = balance
	_worlds = worlds
	_letters = letters
	_catalog = catalog


func apply(state: Dictionary, command: Dictionary) -> Dictionary:
	match command.get("type"):
		"CHOOSE_HERO":
			return _choose_hero(state, command)
		"GREET":
			return _greet(state, command)
		"GIFT":
			return _gift(state, command)
		"COLLECT":
			return _collect(state, command)
		"PLAY":
			return _play(state, command)
		"DANCE":
			return _dance(state, command)
		"GAZE":
			return _gaze(state, command)
		"HEAR":
			return _hear(state, command)
		"TAKE_LETTER":
			return _take_letter(state)
		"DELIVER":
			return _deliver(state, command)
		"READ_SLIP":
			return _read_slip(state, command)
		"MARK":
			return _mark(state, command)
		"SLINGSHOT":
			return _slingshot(state, command)
		"TRIP":
			return _trip(state, command)
		"WRITE_CAPSULE":
			return _write_capsule(state, command)
		"OPEN_CAPSULE":
			return _open_capsule(state)
	return _error(state, "UNKNOWN_COMMAND", Say.t("알 수 없는 명령이에요."))


# ── 읽기 전용 도우미 ──

func level(state: Dictionary, place_id: String) -> int:
	return _balance.bond_level(int(Schema.bond_of(state, place_id)["points"]))


## 다음 놀이까지 남은 시간(tick). 지금 할 수 있으면 0.
func game_wait(state: Dictionary, place_id: String) -> int:
	var last: int = int(Schema.bond_of(state, place_id)["last_game"])
	if last < 0:
		return 0
	return maxi(last + _balance.game_rest_ticks(str(state["hero"])) - int(state["tick"]), 0)


func relay_wait(state: Dictionary, place_id: String) -> int:
	var last: int = int(state["relays"].get(place_id, {}).get("last_game", -1))
	if last < 0:
		return 0
	return maxi(last + int(_balance.relay().get("rest_ticks", 20)) - int(state["tick"]), 0)


## 그곳의 낱말책. 인사한 이웃이 가르쳐 준 낱말과, 친해진 만큼 알게 된 쉬운 낱말이 "known" 이다.
func lexicon(state: Dictionary, place_id: String) -> Array:
	return Alien.lexicon(place_id, _worlds.neighbours(place_id, str(state["hero"])), Schema.bond_of(state, place_id)["greeted"], level(state, place_id))


## 지금 배달할 편지. 모두 전했으면 빈 사전.
func delivery(state: Dictionary) -> Dictionary:
	return _worlds.delivery(int(state["mail"]))


## 부탁받은 물건 중 지금 가진 양(우주선 + 이곳 기지).
func wish_have(state: Dictionary, place_id: String) -> int:
	var wish: Dictionary = _worlds.wish(place_id)
	if wish.is_empty():
		return 0
	var have: int = Schema.amount(state["ship"]["cargo"], wish["resource"])
	if state["colonies"].has(place_id):
		have += Schema.amount(state["colonies"][place_id]["inventory"], wish["resource"])
	return have


# ── 명령 ──

func _choose_hero(state: Dictionary, command: Dictionary) -> Dictionary:
	var hero_id: Variant = command.get("hero_id")
	if not _worlds.has_hero(hero_id):
		return _error(state, "INVALID_TARGET", Say.t("그런 집배원은 없어요."))
	if not str(state["hero"]).is_empty() and state["ship"]["body_id"] != Schema.EARTH:
		return _error(state, "INVALID_MODE", Say.t("집배원은 지구 우체국에서만 바꿀 수 있어요."))
	var next := state.duplicate(true)
	next["hero"] = hero_id
	return Schema.result(true, "OK", "", next)


func _greet(state: Dictionary, command: Dictionary) -> Dictionary:
	var place_id: String = command["place_id"]
	var index: Variant = command.get("neighbour_id")
	if typeof(index) != TYPE_INT or index < 0 or index >= _balance.folk_count(place_id):
		return _error(state, "INVALID_TARGET", Say.t("그런 이웃은 없어요."))
	if index in Schema.bond_of(state, place_id)["greeted"]:
		return _error(state, "INVALID_TARGET", Say.t("이미 인사한 이웃이에요."))
	var next := state.duplicate(true)
	var bond := _open(next, place_id)
	if bond["greeted"].is_empty() and command.get("hello") in Schema.HELLOS:
		bond["hello"] = {"kind": command["hello"], "who": index}
	bond["greeted"].append(index)
	bond["greeted"].sort()
	_study(next, place_id, _balance.bond_research("greet"))
	var gained := _add_points(next, place_id, _balance.bond_points("greet") + _balance.perk(str(state["hero"]), "greet_bonus"))
	var person: Dictionary = _worlds.neighbour(place_id, index, str(state["hero"]))
	var message := Say.t("%s 인사했어요. %s") % [Korean.josa(str(person.get("name", Say.t("이웃"))), "과"), _gain_text(gained)]
	message += _set_box(state, next, place_id)
	Schema.add_log(next, "GREET", message, place_id)
	return Schema.result(true, "OK", message, next)


## 부탁 들어주기. 우주선 화물에서 먼저, 모자라면 그곳 기지 재고에서 낸다. 한 곳에 한 번.
func _gift(state: Dictionary, command: Dictionary) -> Dictionary:
	var place_id: String = command["place_id"]
	var wish: Dictionary = _worlds.wish(place_id)
	if wish.is_empty():
		return _error(state, "INVALID_TARGET", Say.t("지금은 부탁이 없어요."))
	var bond := Schema.bond_of(state, place_id)
	if bond["gift"]:
		return _error(state, "INVALID_TARGET", Say.t("이곳의 부탁은 이미 들어줬어요."))
	if bond["greeted"].is_empty():
		return _error(state, "LOCKED", Say.t("먼저 인사를 나누면 부탁을 들을 수 있어요."))
	var resource: String = wish["resource"]
	var amount: int = int(wish["amount"])
	var name: String = Schema.resource_name(resource)
	var have := wish_have(state, place_id)
	if have < amount:
		return _error(state, "INSUFFICIENT_RESOURCE", Say.t("%s %d개 가운데 %d개가 있어요. 나머지는 다른 이웃의 답례나 기지에서 구해요.") % [name, amount, have])
	var next := state.duplicate(true)
	var cargo: Dictionary = next["ship"]["cargo"]
	var from_cargo: int = mini(Schema.amount(cargo, resource), amount)
	cargo[resource] = Schema.amount(cargo, resource) - from_cargo
	if amount > from_cargo:
		var inventory: Dictionary = next["colonies"][place_id]["inventory"]
		inventory[resource] = Schema.amount(inventory, resource) - (amount - from_cargo)
	_open(next, place_id)["gift"] = true
	_study(next, place_id, _balance.bond_research("wish"))
	var message := str(wish.get("thanks", Say.t("고마워요!")))
	var answer: Dictionary = _balance.planet(place_id).get("answer", {})
	if not answer.is_empty():
		var room: int = _balance.cargo_capacity() - Schema.total(cargo)
		var given: int = mini(int(answer["amount"]), room)
		if given > 0:
			cargo[answer["resource"]] = Schema.amount(cargo, answer["resource"]) + given
			message += Say.t(" %s %d개를 받았어요.") % [Schema.resource_name(answer["resource"]), given]
	message += " " + _gain_text(_add_points(next, place_id, _balance.bond_points("wish")))
	Schema.add_log(next, "WISH", message, place_id)
	return Schema.result(true, "OK", message, next)


func _collect(state: Dictionary, command: Dictionary) -> Dictionary:
	var place_id: String = command["place_id"]
	var index: Variant = command.get("item_id")
	if typeof(index) != TYPE_INT or index < 0 or index >= _balance.found_count(place_id):
		return _error(state, "INVALID_TARGET", Say.t("그런 물건은 없어요."))
	if index in Schema.bond_of(state, place_id)["found"]:
		return _error(state, "INVALID_TARGET", Say.t("이미 찾은 물건이에요."))
	var next := state.duplicate(true)
	var bond := _open(next, place_id)
	bond["found"].append(index)
	bond["found"].sort()
	_study(next, place_id, _balance.bond_research("found"))
	var gained := _add_points(next, place_id, _balance.bond_points("found"))
	var items: Array = _worlds.found(place_id)["items"]
	var item_name: String = str(items[index][0]) if index < items.size() else Say.t("물건")
	var message := Say.t("%s 찾았어요 (%d/%d). %s") % [Korean.josa(item_name, "을"), bond["found"].size(), _balance.found_count(place_id), _gain_text(gained)]
	Schema.add_log(next, "FOUND", message, place_id)
	return Schema.result(true, "OK", message, next)


func _play(state: Dictionary, command: Dictionary) -> Dictionary:
	var place_id: String = command["place_id"]
	var stars: Variant = command.get("stars")
	if typeof(stars) != TYPE_INT or stars < 0 or stars > _balance.max_stars():
		return _error(state, "INVALID_TARGET", Say.t("놀이 결과가 올바르지 않아요."))
	if Schema.bond_of(state, place_id)["greeted"].is_empty():
		return _error(state, "LOCKED", Say.t("먼저 이웃과 인사해요. 그러면 함께 놀 수 있어요."))
	var wait := game_wait(state, place_id)
	# 함께 여행하는 친구가 먼저 끝냈어도, 이웃이 쉬기 전에 시작한 판(began)은 받아 준다.
	var began: Variant = command.get("began")
	var in_time: bool = typeof(began) == TYPE_INT and began >= 0 and began <= int(Schema.bond_of(state, place_id)["last_game"])
	if wait > 0 and not in_time:
		return _error(state, "LOCKED", Say.t("이웃이 쉬고 있어요. %d초 뒤에 다시 놀 수 있어요.") % wait)
	var next := state.duplicate(true)
	var bond := _open(next, place_id)
	bond["plays"] += 1
	if stars == 0:
		return Schema.result(true, "OK", "", next)
	var before: int = bond["best"]
	bond["best"] = maxi(before, stars)
	bond["last_game"] = int(next["tick"])
	var points: int = maxi(stars - before, 0) * _balance.bond_points("new_star") + mini(stars, before) * _balance.bond_points("star_again") + _balance.perk(str(state["hero"]), "play_bonus")
	var message := Say.t("별 %d개! %s") % [stars, _gain_text(_add_points(next, place_id, points))]
	message += _set_box(state, next, place_id)
	Schema.add_log(next, "PLAY", message, place_id)
	if stars >= _balance.max_stars():
		_letters.grant(next, "stars:%s" % place_id)
	return Schema.result(true, "OK", message, next)


## 함께 별 보기. 처음이면 친해지고, 다음부터는 그냥 좋아서 본다.
func _gaze(state: Dictionary, command: Dictionary) -> Dictionary:
	var place_id: String = command["place_id"]
	if _worlds.sky(place_id).is_empty():
		return _error(state, "INVALID_TARGET", Say.t("여기서는 별을 볼 수 없어요."))
	if level(state, place_id) < _balance.gaze_level():
		return _error(state, "LOCKED", Say.t("'%s'가 되면 함께 별을 볼 수 있어요.") % _balance.bond_level_name(_balance.gaze_level()))
	var next := state.duplicate(true)
	if Schema.bond_of(state, place_id)["gazed"]:
		return Schema.result(true, "OK", "", next)
	_open(next, place_id)["gazed"] = true
	_letters.grant(next, "gaze")
	var message := Say.t("%s에서 함께 별을 봤어요. %s") % [_worlds.title(place_id), _gain_text(_add_points(next, place_id, _balance.bond_points("gaze")))]
	Schema.add_log(next, "GAZE", message, place_id)
	return Schema.result(true, "OK", message, next)


## 번역기를 끄고 이웃의 한마디를 알아들었다. 네 마디를 차례대로 듣고, 낱말을 다 아는 마디만 들을 수 있다.
func _hear(state: Dictionary, command: Dictionary) -> Dictionary:
	var place_id: String = command["place_id"]
	var step: Variant = command.get("step")
	if typeof(step) != TYPE_INT or step < 0 or step >= Hearing.lines(place_id).size():
		return _error(state, "INVALID_TARGET", Say.t("알 수 없는 명령이에요."))
	var heard: int = Schema.bond_of(state, place_id)["heard"]
	if step < heard:          # 함께 여행하는 친구가 먼저 알아들었다
		return Schema.result(true, "OK", "", state.duplicate(true))
	if step != Hearing.waiting(place_id, heard, lexicon(state, place_id)):
		return _error(state, "LOCKED", Say.t("아직 모르는 낱말이 있어요. 이웃과 더 친해지면 들려요."))
	var next := state.duplicate(true)
	_open(next, place_id)["heard"] = heard + 1
	var last: bool = heard + 1 == Hearing.COUNT
	var gained := _gain_text(_add_points(next, place_id, _balance.bond_points("heard_last" if last else "heard")))
	var message := (Say.t("번역기 없이 이웃의 말을 알아들었어요. %s") if last else Say.t("이웃의 말 한마디를 알아들었어요. %s")) % gained
	Schema.add_log(next, "HEAR", message, place_id)
	return Schema.result(true, "OK", message, next)


## 이웃 곁에서 그곳의 춤을 함께 췄다. 말이 통하기 전에도 할 수 있다. 한 곳에 한 번 배운다.
func _dance(state: Dictionary, command: Dictionary) -> Dictionary:
	var place_id: String = command["place_id"]
	var dance := Dances.of_place(place_id)
	if dance.is_empty():
		return _error(state, "INVALID_TARGET", Say.t("여기서는 배울 춤이 없어요."))
	var next := state.duplicate(true)
	if Schema.bond_of(state, place_id)["danced"]:
		return Schema.result(true, "OK", "", next)
	var known := dance in Dances.learnt(state)        # 같은 종족의 다른 마을에서 이미 배운 춤
	_open(next, place_id)["danced"] = true
	var gained := _gain_text(_add_points(next, place_id, _balance.bond_points("dance")))
	var message := (Say.t("'%s'을 함께 췄어요. %s") if known else Say.t("'%s'을 배웠어요. %s")) % [Dances.title(dance), gained]
	message += _set_box(state, next, place_id)
	Schema.add_log(next, "DANCE", message, place_id)
	return Schema.result(true, "OK", message, next)


## 국장님이 건넨 첫 편지를 가방에 넣는다. 국장님과 인사했는지와는 따로 적는다: 인사만 하고 돌아섰으면 다음에 다시 건네고,
## 지도부터 폈으면 떠나기 바로 앞에 건넨다. 이미 가방에 있으면 그대로다(함께 여행하는 친구가 먼저 받았을 수 있다).
func _take_letter(state: Dictionary) -> Dictionary:
	var next := state.duplicate(true)
	if state["first_letter"]:
		return Schema.result(true, "OK", "", next)
	if state["ship"]["body_id"] != Schema.EARTH or state["ship"]["mode"] == Schema.FLIGHT:
		return _error(state, "NO_LETTER", Say.t("첫 편지는 지구의 국장님이 가지고 있어요."))
	next["first_letter"] = true
	return Schema.result(true, "OK", "", next)


## 국장님의 쪽지를 받았다. 같은 쪽지는 여행 내내 한 번만 온다.
func _read_slip(state: Dictionary, command: Dictionary) -> Dictionary:
	var slip: Variant = command.get("slip")
	if slip not in Schema.SLIPS:
		return _error(state, "INVALID_TARGET", Say.t("알 수 없는 명령이에요."))
	var next := state.duplicate(true)
	if slip not in next["slips"]:
		next["slips"].append(slip)
	return Schema.result(true, "OK", "", next)


## 첫 편지의 봉투 한가운데에 그릴 그림을 고른다. 절구의 답장을 받은 뒤에 한 번만 고른다.
func _mark(state: Dictionary, command: Dictionary) -> Dictionary:
	var mark: Variant = command.get("mark")
	if mark not in Schema.MARKS:
		return _error(state, "INVALID_TARGET", Say.t("알 수 없는 명령이에요."))
	if int(state["mail"]) < 1 or not str(state["mark"]).is_empty():
		return _error(state, "INVALID_TARGET", Say.t("봉투에는 그림이 이미 있어요.") if int(state["mail"]) > 0 else Say.t("첫 편지를 전한 다음에 그릴 수 있어요."))
	var next := state.duplicate(true)
	next["mark"] = mark
	return Schema.result(true, "OK", "", next)


## 지금 들고 있는 편지를 받는 이에게 전한다. 답장과 함께 다음 편지를 맡는다.
func _deliver(state: Dictionary, command: Dictionary) -> Dictionary:
	var place_id: String = command["place_id"]
	var post := delivery(state)
	if post.is_empty() or post.get("shows", false):          # 체험판의 마지막 할 일은 전하는 편지가 아니다
		return _error(state, "INVALID_TARGET", Say.t("전할 편지를 모두 전했어요."))
	if post["to"] != place_id:
		return _error(state, "INVALID_TARGET", Say.t("이 편지는 %s에 있는 %s에게 가는 편지예요.") % [_worlds.title(post["to"]), post["to_name"]])
	if not state["first_letter"]:
		return _error(state, "NO_LETTER", Say.t("첫 편지는 지구의 국장님이 가지고 있어요."))
	var next := state.duplicate(true)
	next["mail"] = int(next["mail"]) + 1
	_open(next, place_id)
	var message := Say.t("%s에게 편지를 전했어요. %s") % [post["to_name"], _gain_text(_add_points(next, place_id, _balance.bond_points("deliver")))]
	Schema.add_log(next, "DELIVER", message, place_id)
	return Schema.result(true, "OK", message, next)


## 블랙홀 중계소의 편지 새총. 궤도에서만 할 수 있다.
func _slingshot(state: Dictionary, command: Dictionary) -> Dictionary:
	var place_id: Variant = command.get("place_id")
	var ship: Dictionary = state["ship"]
	if not place_id is String or not _worlds.is_relay(place_id) or ship["mode"] != Schema.ORBIT or ship["body_id"] != place_id:
		return _error(state, "INVALID_MODE", Say.t("블랙홀 중계소에 도착해야 할 수 있어요."))
	var stars: Variant = command.get("stars")
	if typeof(stars) != TYPE_INT or stars < 0 or stars > _balance.max_stars():
		return _error(state, "INVALID_TARGET", Say.t("놀이 결과가 올바르지 않아요."))
	var wait := relay_wait(state, place_id)
	if wait > 0:
		return _error(state, "LOCKED", Say.t("다음 편지를 싣고 있어요. %d초 뒤에 다시 쏠 수 있어요.") % wait)
	var next := state.duplicate(true)
	if stars == 0:
		return Schema.result(true, "OK", "", next)
	var relay: Dictionary = next["relays"].get(place_id, {"best": 0, "last_game": -1})
	var before: int = int(relay["best"])
	relay["best"] = maxi(before, stars)
	relay["last_game"] = int(next["tick"])
	next["relays"][place_id] = relay
	var rules: Dictionary = _balance.relay()
	var fuel: int = maxi(stars - before, 0) * int(rules.get("new_star", 20)) + mini(stars, before) * int(rules.get("star_again", 8))
	var gained := _add_fuel(next, fuel)
	var message := Say.t("편지가 블랙홀을 돌아 날아갔어요. 별 %d개, 연료 +%d.") % [stars, gained]
	Schema.add_log(next, "SLINGSHOT", message, place_id)
	if stars >= _balance.max_stars():
		_letters.grant(next, "stars:%s" % place_id)
	return Schema.result(true, "OK", message, next)


## 별자리 편지 길: 별자리 하나의 별을 차례로 돌며 소인을 찍고 왔다. 날아가는 중만 아니면 어디서든 다녀올 수 있다.
func _trip(state: Dictionary, command: Dictionary) -> Dictionary:
	var trip_id: Variant = command.get("trip_id")
	var name := ""
	for made: Dictionary in Cosmos.constellations():
		if made["id"] == trip_id:
			name = Cosmos.called(made)
	if name.is_empty():
		return _error(state, "INVALID_TARGET", Say.t("그런 별자리 길은 없어요."))
	if state["ship"]["mode"] == Schema.FLIGHT:
		return _error(state, "INVALID_MODE", Say.t("다른 곳으로 가는 중이에요. 도착한 다음에 떠나요."))
	var stars: Variant = command.get("stars")
	if typeof(stars) != TYPE_INT or stars < 1 or stars > _balance.max_stars():
		return _error(state, "INVALID_TARGET", Say.t("여행 결과가 올바르지 않아요."))
	var next := state.duplicate(true)
	var before: int = int(next["trips"].get(trip_id, {}).get("best", 0))
	next["trips"][trip_id] = {"best": maxi(before, stars)}
	var rules: Dictionary = _balance.trip()
	var gained := _add_fuel(next, maxi(stars - before, 0) * int(rules.get("new_star", 8)) + mini(stars, before) * int(rules.get("star_again", 2)))
	var message := Say.t("%s 편지 길을 다녀왔어요. 별 %d개, 연료 +%d.") % [name, stars, gained]
	Schema.add_log(next, "TRIP", message, str(next["ship"]["body_id"]))
	_letters.grant(next, "trips:%d" % next["trips"].size())
	return Schema.result(true, "OK", "", next)            # 결과는 다녀온 화면의 종이가 알려 준다


## 시간 우체통: 블랙홀 가까이에 둔 편지는 천천히 나이 든다. 얼마 뒤의 나에게 도착한다.
func _write_capsule(state: Dictionary, command: Dictionary) -> Dictionary:
	var place_id: Variant = command.get("place_id")
	if not place_id is String or not _worlds.is_relay(place_id) or state["ship"]["body_id"] != place_id \
			or state["ship"]["mode"] != Schema.ORBIT:
		return _error(state, "INVALID_MODE", Say.t("시간 우체통은 블랙홀 중계소에 있어요."))
	if state["capsule"] != null:
		return _error(state, "LOCKED", Say.t("아직 도착하지 않은 편지가 있어요. 그 편지를 먼저 받아요."))
	var text: Variant = command.get("text")
	if not text is String or text.strip_edges().is_empty():
		return _error(state, "INVALID_TARGET", Say.t("나중의 나에게 할 말을 적어 주세요."))
	var next := state.duplicate(true)
	next["capsule"] = {"text": text.strip_edges().left(Schema.CAPSULE_LENGTH), "written": int(next["tick"]),
			"due": int(next["tick"]) + int(_balance.relay().get("capsule_ticks", 120)), "place_id": place_id}
	Schema.add_log(next, "CAPSULE", Say.t("시간 우체통에 편지를 넣었어요. 나중의 나에게 도착해요."), place_id)
	return Schema.result(true, "OK", Say.t("시간 우체통에 편지를 넣었어요."), next)


func _open_capsule(state: Dictionary) -> Dictionary:
	if state["capsule"] == null:
		return _error(state, "INVALID_TARGET", Say.t("시간 우체통이 비어 있어요."))
	if int(state["tick"]) < int(state["capsule"]["due"]):
		return _error(state, "LOCKED", Say.t("편지가 아직 오는 중이에요."))
	var next := state.duplicate(true)
	next["capsule"] = null
	return Schema.result(true, "OK", "", next)


## 외계행성에 새 우체통이 서면 연료를 선물로 받고, 세운 수에 맞는 편지가 온다. 화면에 덧붙일 글을 돌려준다.
func _set_box(before: Dictionary, next: Dictionary, place_id: String) -> String:
	if not _balance.has_box(place_id, next["bonds"][place_id]) or _balance.has_box(place_id, Schema.bond_of(before, place_id)):
		return ""
	var gained := _add_fuel(next, _balance.box_fuel())
	var count: int = _balance.boxes(next).size()
	_letters.grant(next, "exo:%d" % count)
	_letters.grant_tank(next, _balance.fuel_capacity_for(next))
	Schema.add_log(next, "BOX", Say.t("%s에 우체통을 세웠어요. 외계행성 우체통이 %d곳이 되었어요.") % [_worlds.title(place_id), count], place_id)
	return Say.t(" 이 행성에 우체통을 세웠어요.") + (Say.t(" 이웃들이 연료를 %d 채워 줬어요.") % gained if gained > 0 else "")


# ── 셈 ──

static func _open(state: Dictionary, place_id: String) -> Dictionary:
	if not state["bonds"].has(place_id):
		state["bonds"][place_id] = Schema.new_bond()
	return state["bonds"][place_id]


## 점수를 더하고 연료를 채운다. {points, fuel, level_up(단계 이름 또는 "")}
func _add_points(state: Dictionary, place_id: String, points: int) -> Dictionary:
	var bond := _open(state, place_id)
	var before: int = _balance.bond_level(int(bond["points"]))
	bond["points"] = int(bond["points"]) + points
	var after: int = _balance.bond_level(int(bond["points"]))
	var fuel := _add_fuel(state, int(points * _balance.level_fuel_percent(after) / 100.0))
	var level_up := ""
	if after > before:
		level_up = _balance.bond_level_name(after)
		Schema.add_log(state, "LEVEL", Say.t("%s 이웃과 이제 %s. 연료 탱크가 %s 커졌어요.") % [
				_worlds.title(place_id), Korean.josa(level_up, "이에요"), Korean.josa(str(_balance.fuel_capacity_for(state)), "으로")], place_id)
		_letters.grant_tank(state, _balance.fuel_capacity_for(state))
		if before < _balance.letter_level() and after >= _balance.letter_level():
			_letters.grant(state, "level3:%s" % place_id)
	return {"points": points, "fuel": fuel, "level_up": level_up}


## 다른 규칙(내 행성의 손님)이 친밀도를 줄 때. 이미 복사한 상태를 받아 거기에 바로 적고, 얻은 것을 적은 글을 돌려준다
func befriend(next: Dictionary, place_id: String, points: int) -> String:
	return _gain_text(_add_points(next, place_id, points))


func _add_fuel(state: Dictionary, amount: int) -> int:
	var room: int = maxi(_balance.fuel_capacity_for(state) - int(state["ship"]["fuel"]), 0)
	var gained: int = mini(amount, room)
	state["ship"]["fuel"] += gained
	return gained


static func _study(state: Dictionary, place_id: String, amount: int) -> void:
	state["research"] += amount
	if state["colonies"].has(place_id):
		state["colonies"][place_id]["research"] += amount


static func _gain_text(gain: Dictionary) -> String:
	if int(gain["fuel"]) > 0:
		return Say.t("친밀도 +%d, 연료 +%d.") % [gain["points"], gain["fuel"]]
	return Say.t("친밀도 +%d. 연료 탱크는 가득 찼어요.") % gain["points"]


func _error(state: Dictionary, code: String, message: String) -> Dictionary:
	return Schema.result(false, code, message, state.duplicate(true))
