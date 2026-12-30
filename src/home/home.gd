extends RefCounted
## 내 별과 내 행성의 규칙. 계약: apply(state, command) -> {ok, code, message, state}
##   HOME_MAKE{star, reach, tilt, moons, words}   별을 고르고 행성을 빚는다. 언제든 다시 빚을 수 있다. words 는 이름표 낱말의 번호
##   HOME_SIGN{name}                              내가 직접 적은 이름. 이 기기에만 남고 친구에게는 낱말로 지은 이름이 보인다
##   HOME_PUT{kind, at, turn} · HOME_MOVE{id, at, turn} · HOME_TAKE{id}   그곳에 내려서 물건을 놓고, 옮기고, 도로 넣는다
##   HOME_DRAW{kind, points} · HOME_ERASE{id}      땅에 선을 긋고 지운다. points 는 [[x, y], …](0.1 m)
##   HOME_DIG{at, turn} · HOME_DIG{id}            땅을 파거나, 파던 자리를 한 층 더 판다(겉껍질 → 맨틀 → 핵). 메우기는 HOME_TAKE
##   HOME_FIRE{one, two}                          가마에 재료 둘을 넣는다. 모르는 짝이면 재료는 그대로 남는다
##   HOME_FUEL{}                                  햇빛 모으개에 모인 연료를 배에 담는다
##   HOME_HOST{} · HOME_THANK{} · HOME_BYE{}      놀러 온 이웃을 맞고, 부탁이 이루어지면 답례를 받고, 다음에 또 오라고 보낸다
## 먼저 자리 잡은 사람(여행을 연 선장)만 빚고 꾸민다. 함께 온 친구는 구경한다(손님이 할 수 있는 일은 link/wire.gd 의 GUEST_COMMANDS).

const Say := preload("res://src/core/say.gd")
const Schema := preload("res://src/contracts/schema.gd")
const Own := preload("res://src/content/own_world.gd")
const Things := preload("res://src/content/home_things.gd")
const Lines := preload("res://src/content/home_lines.gd")
const Ground := preload("res://src/content/home_ground.gd")
const Guests := preload("res://src/content/home_guests.gd")
const Nicknames := preload("res://src/content/nicknames.gd")
const Scenery := preload("res://src/colony/scenery.gd")
const Terrain := preload("res://src/colony/terrain_generator.gd")
const Demo := preload("res://src/core/demo.gd")

const EDGE := 4700            ## 착륙장에서 이만큼(0.1 m)까지. 그 너머는 행성의 반대쪽 끝이라 평면 좌표가 찌그러진다
const TURNS := 24             ## 한 바퀴를 나눈 걸음(15도씩)

var _balance: RefCounted
var _bond: RefCounted


func _init(balance: RefCounted, bond: RefCounted) -> void:
	_balance = balance
	_bond = bond


## 내 별을 가질 수 있는 때. 편지를 몇 통 전하고 나서 알려 준다(처음부터 할 일이 한꺼번에 보이지 않게).
func open(state: Dictionary) -> bool:
	return not state["home"].is_empty() or (not Demo.on and int(state["mail"]) >= int(_rules().get("least_mail", 2)))


func apply(state: Dictionary, command: Dictionary) -> Dictionary:
	match command.get("type"):
		"HOME_MAKE":
			return _make(state, command)
		"HOME_SIGN":
			return _sign(state, command)
	if state["home"].is_empty() or state["ship"]["mode"] != Schema.SURFACE or state["ship"]["body_id"] != Own.PLANET:
		return _error(state, "INVALID_MODE", Say.t("내 행성에 내려 있을 때만 할 수 있어요."))
	match command.get("type"):
		"HOME_PUT":
			return _put(state, command)
		"HOME_MOVE":
			return _move(state, command)
		"HOME_TAKE":
			return _take(state, command)
		"HOME_DRAW":
			return _draw(state, command)
		"HOME_ERASE":
			return _erase(state, command)
		"HOME_DIG":
			return _dig(state, command)
		"HOME_FIRE":
			return _fire(state, command)
		"HOME_FUEL":
			return _collect(state)
		"HOME_HOST":
			return _host(state)
		"HOME_THANK":
			return _thank(state)
		"HOME_BYE":
			return _bye(state)
	return _error(state, "UNKNOWN_COMMAND", Say.t("알 수 없는 명령이에요."))


func _rules() -> Dictionary:
	return _balance.home()


func _make(state: Dictionary, command: Dictionary) -> Dictionary:
	if not open(state):
		return _error(state, "LOCKED", Say.t("편지를 조금 더 전하면 내 별을 가질 수 있어요."))
	var star: Variant = command.get("star")
	if not star is String or not Own.STARS.has(star) or not _between(command.get("reach"), Own.SHINE.size()) or not _between(command.get("tilt"), Own.TILTS.size()) \
			or not _between(command.get("moons"), Own.MOONS.size() + 1) or typeof(command.get("words")) != TYPE_INT or not Nicknames.known(command["words"]):
		return _error(state, "INVALID_TARGET", Say.t("별과 행성을 다시 골라 주세요."))
	var next := state.duplicate(true)
	var home: Dictionary = next["home"]
	var fresh := home.is_empty()
	var tick := int(state["tick"])
	if fresh:
		home.merge({"since": tick, "name": "", "fuel_at": tick, "next": 1}.merged(Schema.home_blank()))
	elif home["star"] != star or home["reach"] != command["reach"]:
		home["since"] = tick          # 한 해의 길이가 달라졌으니 봄부터 다시 센다
	home.merge({"star": star, "reach": command["reach"], "tilt": command["tilt"], "moons": command["moons"], "words": command["words"]}, true)
	if Own.facing(home):              # 별에 바짝 붙은 행성에는 철도 달도 없다
		home["tilt"] = 0
		home["moons"] = 0
	if fresh:
		Schema.add_log(next, "HOME", Say.t("우리은하 건너편에 내 별이 생겼어요."), Own.PLANET)
	return Schema.result(true, "OK", "", next)


func _sign(state: Dictionary, command: Dictionary) -> Dictionary:
	if state["home"].is_empty():
		return _error(state, "LOCKED", Say.t("먼저 별과 행성을 골라 주세요."))
	if not command.get("name") is String:
		return _error(state, "INVALID_TARGET", Say.t("이름을 다시 적어 주세요."))
	var next := state.duplicate(true)
	next["home"]["name"] = Own.tidy(command["name"])
	return Schema.result(true, "OK", "", next)


func _put(state: Dictionary, command: Dictionary) -> Dictionary:
	var kind: Variant = command.get("kind")
	if not Things.has(kind) or not Things.owned(state, kind, _balance):
		return _error(state, "LOCKED", Say.t("아직 받지 못한 물건이에요."))
	var things: Array = state["home"]["things"]
	if placed(state) >= most():
		return _error(state, "FULL", Say.t("물건은 %d개까지 놓을 수 있어요. 하나를 넣고 다시 놓아 보세요.") % most())
	if Things.of(kind).get("one", false) and things.any(func(thing: Dictionary) -> bool: return thing["kind"] == kind):
		return _error(state, "FULL", Say.t("이 물건은 하나만 놓을 수 있어요."))
	var problem := why_not(state, kind, command.get("at"), command.get("turn"), -1)
	if not problem.is_empty():
		return _error(state, "BLOCKED", problem)
	var next := state.duplicate(true)
	var home: Dictionary = next["home"]
	home["things"].append({"id": home["next"], "kind": kind, "at": command["at"].duplicate(), "turn": command["turn"]})
	home["next"] += 1
	return Schema.result(true, "OK", "", next)


func _move(state: Dictionary, command: Dictionary) -> Dictionary:
	var at := _find(state, command.get("id"))
	if at < 0:
		return _error(state, "INVALID_TARGET", Say.t("그 물건은 여기 없어요."))
	if Things.is_dug(state["home"]["things"][at]["kind"]):
		return _error(state, "BLOCKED", Say.t("판 자리는 옮길 수 없어요. 메우고 다른 곳을 파요."))
	var problem := why_not(state, state["home"]["things"][at]["kind"], command.get("at"), command.get("turn"), command["id"])
	if not problem.is_empty():
		return _error(state, "BLOCKED", problem)
	var next := state.duplicate(true)
	next["home"]["things"][at].merge({"at": command["at"].duplicate(), "turn": command["turn"]}, true)
	return Schema.result(true, "OK", "", next)


func _take(state: Dictionary, command: Dictionary) -> Dictionary:
	var at := _find(state, command.get("id"))
	if at < 0:
		return _error(state, "INVALID_TARGET", Say.t("그 물건은 여기 없어요."))
	var next := state.duplicate(true)
	next["home"]["things"].remove_at(at)
	return Schema.result(true, "OK", "", next)


## 땅을 판다. 새 자리는 물건을 놓을 때와 같은 규칙을 따르고, 파던 자리는 한 층씩 깊어진다. 나온 재료는 가방에 담긴다.
func _dig(state: Dictionary, command: Dictionary) -> Dictionary:
	var deep := 0
	var index := -1
	var at: Variant = command.get("at")
	if command.has("id"):
		index = _find(state, command["id"])
		if index < 0 or not Things.is_dug(state["home"]["things"][index]["kind"]):
			return _error(state, "INVALID_TARGET", Say.t("그 구덩이는 여기 없어요."))
		var old: Dictionary = state["home"]["things"][index]
		if Ground.next_stage(old["kind"]).is_empty():
			return _error(state, "FULL", Say.t("핵까지 다 팠어요."))
		deep = Ground.STAGES.find(old["kind"]) + 1
		at = old["at"]
	else:
		if pits(state) >= pits_most():
			return _error(state, "FULL", Say.t("%d곳까지 팔 수 있어요. 하나를 메우고 다시 파요.") % pits_most())
		var problem := why_not(state, Ground.STAGES[0], at, command.get("turn"), -1)
		if not problem.is_empty():
			return _error(state, "BLOCKED", problem)
	var next := state.duplicate(true)
	var home: Dictionary = next["home"]
	if index >= 0:
		home["things"][index]["kind"] = Ground.STAGES[deep]
	else:
		home["things"].append({"id": home["next"], "kind": Ground.STAGES[0], "at": at.duplicate(), "turn": command["turn"]})
		home["next"] += 1
	home["dug"] += 1
	var found: Dictionary = Ground.under(home, at)[deep]
	for stuff: String in found:
		home["stock"][stuff] = mini(int(home["stock"].get(stuff, 0)) + int(found[stuff]), Ground.MOST)
	return Schema.result(true, "OK", "", next)


## 가마에 재료 둘을 넣는다. 아는 짝이면 새 물건을 만들 줄 알게 되고, 모르는 짝이면 넣어 봤다는 것만 적고 재료를 돌려준다.
func _fire(state: Dictionary, command: Dictionary) -> Dictionary:
	var one: Variant = command.get("one")
	var two: Variant = command.get("two")
	if not Ground.has(one) or not Ground.has(two):
		return _error(state, "INVALID_TARGET", Say.t("재료 둘을 골라 주세요."))
	if not Things.owned(state, "kiln", _balance) or not Ground.enough(state["home"]["stock"], one, two):
		return _error(state, "EMPTY", Say.t("재료가 모자라요. 땅을 더 파 보세요."))
	var kind := Things.craft(one, two)
	if kind in state["home"]["made"]:
		return _error(state, "KNOWN", Say.t("이미 만들 줄 아는 물건이에요. 재료는 그대로 있어요."))
	var next := state.duplicate(true)
	var home: Dictionary = next["home"]
	if kind.is_empty():
		if not Ground.pair(one, two) in home["tried"]:
			home["tried"].append(Ground.pair(one, two))
		return Schema.result(true, "OK", "", next)
	home["stock"][one] -= 1
	home["stock"][two] -= 1
	home["made"].append(kind)
	return Schema.result(true, "OK", "", next)


## 선을 긋는다. 물건과 겹치거나 물을 지나도 막지 않는다. 화면이 그 자리만 비켜 놓는다.
func _draw(state: Dictionary, command: Dictionary) -> Dictionary:
	var kind: Variant = command.get("kind")
	var points: Variant = command.get("points")
	if not Lines.has(kind) or not Lines.well_formed(points, EDGE):
		return _error(state, "INVALID_TARGET", Say.t("선을 다시 그어 주세요."))
	var long := Lines.length(points)
	if long < Lines.SHORTEST * 0.5:
		return _error(state, "INVALID_TARGET", Say.t("조금 더 길게 그어 주세요."))
	var lines: Array = state["home"]["lines"]
	if lines.size() >= lines_most() or long > line_left(state) + 0.5:
		return _error(state, "FULL", Say.t("선을 더 그을 수 없어요. 지우개로 하나를 지우고 그어 보세요."))
	var next := state.duplicate(true)
	var home: Dictionary = next["home"]
	home["lines"].append({"id": home["next"], "kind": kind, "pts": points.duplicate(true)})
	home["next"] += 1
	return Schema.result(true, "OK", "", next)


func _erase(state: Dictionary, command: Dictionary) -> Dictionary:
	var lines: Array = state["home"]["lines"]
	for index: int in range(lines.size()):
		if typeof(command.get("id")) == TYPE_INT and lines[index]["id"] == command["id"]:
			var next := state.duplicate(true)
			next["home"]["lines"].remove_at(index)
			return Schema.result(true, "OK", "", next)
	return _error(state, "INVALID_TARGET", Say.t("그 선은 여기 없어요."))


func _collect(state: Dictionary) -> Dictionary:
	var ready := gathered(state)
	if ready <= 0:
		return _error(state, "EMPTY", Say.t("햇빛을 모으는 중이에요. 조금 뒤에 다시 와 보세요."))
	var room: int = _balance.fuel_capacity_for(state) - int(state["ship"]["fuel"])
	if room <= 0:
		return _error(state, "FULL", Say.t("연료 통이 가득 찼어요. 여행을 다녀온 뒤에 담아요."))
	var next := state.duplicate(true)
	var gained := mini(ready, room)
	next["ship"]["fuel"] += gained
	# 다 담지 못한 만큼과 모이던 햇빛은 모으개에 남긴다. 가득 찬 뒤에 흘러간 시간은 세지 않는다
	var full_at := int(state["tick"]) - fuel_most() * pace(state["home"])
	next["home"]["fuel_at"] = maxi(int(state["home"]["fuel_at"]), full_at) + gained * pace(state["home"])
	return Schema.result(true, "OK", Say.t("햇빛 연료를 %d만큼 담았어요.") % gained, next)


## 이웃 하나가 놀러 온다. 부탁이 이루어진 손님은 다음 손님이 올 때까지 남아서 논다.
func _host(state: Dictionary) -> Dictionary:
	var place := next_guest(state)
	if place.is_empty():
		return _error(state, "NOT_YET", Say.t("아직 올 손님이 없어요."))
	var next := state.duplicate(true)
	var home: Dictionary = next["home"]
	var visits := int(home["book"].get(place, 0))
	home["guest"] = {"from": place, "who": visits % maxi(_balance.native_count(place), 1), "need": _wish(state, place), "again": visits > 0, "done": false}
	home["guest_last"] = place
	return Schema.result(true, "OK", "", next)


func _thank(state: Dictionary) -> Dictionary:
	var guest: Dictionary = state["home"]["guest"]
	if guest.is_empty() or guest["done"] or granted(state) < 0:
		return _error(state, "NOT_YET", Say.t("아직 부탁이 이루어지지 않았어요."))
	var next := state.duplicate(true)
	var home: Dictionary = next["home"]
	home["guest"]["done"] = true
	home["guest_at"] = int(state["tick"]) + int(_rules().get("guest_ticks", 150))
	home["book"][guest["from"]] = int(home["book"].get(guest["from"], 0)) + 1
	for stuff: String in gifts(guest["from"]):
		home["stock"][stuff] = mini(int(home["stock"].get(stuff, 0)) + gifts(guest["from"])[stuff], Ground.MOST)
	var message: String = _bond.befriend(next, guest["from"], _balance.bond_points("guest"))
	return Schema.result(true, "OK", message, next)


func _bye(state: Dictionary) -> Dictionary:
	if state["home"]["guest"].is_empty():
		return _error(state, "INVALID_TARGET", Say.t("지금은 손님이 없어요."))
	var next := state.duplicate(true)
	next["home"]["guest"] = {}
	next["home"]["guest_at"] = maxi(int(state["home"]["guest_at"]), int(state["tick"]) + int(_rules().get("guest_ticks", 150)))
	return Schema.result(true, "OK", "", next)


# ── 셈 ──

## 다음에 올 이웃이 사는 곳. 아직 올 때가 아니면 빈 글. 덜 와 본 이웃부터 오고, 바로 앞에 왔던 이웃은 뒤로 미룬다.
func next_guest(state: Dictionary) -> String:
	var home: Dictionary = state["home"]
	if home.is_empty() or placed(state) < int(_rules().get("guest_things", 3)) or int(state["tick"]) < int(home["guest_at"]) or not (home["guest"].is_empty() or home["guest"]["done"]):
		return ""
	var best := ""
	var least := 1 << 30
	for place: String in Guests.GUESTS:
		if place != Schema.EARTH and _bond.level(state, place) < int(_rules().get("gift_level", 1)):
			continue
		var seen := int(home["book"].get(place, 0)) + (1000 if place == home["guest_last"] else 0)
		if seen < least:
			least = seen
			best = place
	return best


## 처음 오면 마을마다 정해진 부탁을 하고, 또 오면 가진 물건 가운데 하나로 아직 해 보지 않은 부탁을 한다.
func _wish(state: Dictionary, place: String) -> Dictionary:
	var home: Dictionary = state["home"]
	var visits := int(home["book"].get(place, 0))
	if visits == 0:
		return Guests.GUESTS[place]["need"].duplicate()
	var salt := Terrain.hash_string(place) + visits * 7919
	var mine: Array = Things.all_owned(state, _balance).filter(func(kind: String) -> bool: return not Things.of(kind).get("guest", false))
	var need := {}
	for step: int in range(Guests.AGAIN.size()):
		need = Guests.again(step + salt, mine[(salt / 5 + step * 11) % mine.size()])
		if Guests.met(home, need, _streams(state)) < 0:
			break
	return need


## 손님의 부탁이 이루어졌으면 손님이 가 볼 물건의 번호, 아니면 -1
func granted(state: Dictionary) -> int:
	var home: Dictionary = state["home"]
	return -1 if home.is_empty() or home["guest"].is_empty() else Guests.met(home, home["guest"]["need"], _streams(state))


## 손님이 두고 가는 재료 {재료: 수}
func gifts(place: String) -> Dictionary:
	var out := {}
	for stuff: String in Guests.gives(place):
		out[stuff] = int(out.get(stuff, 0)) + int(_rules().get("guest_gives", 2))
	return out


## 처음부터 있는 강과 호수
func _streams(state: Dictionary) -> Array:
	for land: Dictionary in state["colonies"].values():
		if land["body_id"] == Own.PLANET:
			return Scenery.of(Own.PLANET, land["seed"], land["generator_version"], 0, land.get("deposits", []))["streams"]
	return []


func most() -> int:
	return int(_rules().get("most", 40))


## 놓아 둔 물건의 수. 판 자리는 따로 센다
func placed(state: Dictionary) -> int:
	return state["home"].get("things", []).size() - pits(state)


func pits(state: Dictionary) -> int:
	return state["home"].get("things", []).filter(func(thing: Dictionary) -> bool: return Things.is_dug(thing["kind"])).size()


func pits_most() -> int:
	return int(_rules().get("pits_most", 12))


func lines_most() -> int:
	return int(_rules().get("lines_most", 40))


## 한 번에 그을 수 있는 길이(m)
func line_each() -> float:
	return float(_rules().get("line_each_m", 240))


## 앞으로 더 그을 수 있는 길이(m)
func line_left(state: Dictionary) -> float:
	return maxf(float(_rules().get("lines_m", 1500)) - Lines.total(state["home"].get("lines", [])), 0.0) if not state["home"].is_empty() else 0.0


## 연료 하나가 모이는 데 걸리는 시간(tick). 별빛을 많이 받을수록 빠르다.
func pace(home: Dictionary) -> int:
	return maxi(int(_rules().get("fuel_ticks", [6, 8, 10, 14, 20])[int(home["reach"])]), 1)


func fuel_most() -> int:
	return int(_rules().get("fuel_most", 24))


## 햇빛 모으개에 모인 연료
func gathered(state: Dictionary) -> int:
	var home: Dictionary = state["home"]
	return 0 if home.is_empty() else clampi((int(state["tick"]) - int(home["fuel_at"])) / pace(home), 0, fuel_most())


## 여기에 놓을 수 없는 까닭. 놓을 수 있으면 빈 글. 물과 비탈은 땅을 아는 화면이 따로 본다.
func why_not(state: Dictionary, kind: String, at: Variant, turn: Variant, own_id: int) -> String:
	if not at is Array or at.size() != 2 or typeof(at[0]) != TYPE_INT or typeof(at[1]) != TYPE_INT or not _between(turn, TURNS):
		return Say.t("놓을 자리를 다시 골라 주세요.")
	var flat := spot(at)
	var room := float(Things.of(kind)["room"]) * 0.1
	if flat.length() * 10.0 > EDGE:
		return Say.t("행성의 반대쪽 끝이에요. 조금 덜 먼 곳에 놓아요.")
	if flat.length() < float(_rules().get("pad_m", 20)) + room:
		return Say.t("착륙장에서 조금 떨어진 곳에 놓아요.")
	for thing: Dictionary in state["home"]["things"]:
		if thing["id"] != own_id and Scenery.gap(flat, spot(thing["at"])) < room + float(Things.of(thing["kind"])["room"]) * 0.1:
			return Say.t("다른 물건과 겹쳐요. 조금 떨어진 곳에 놓아요.")
	return ""


## 적어 둔 자리(0.1 m) → 평면 좌표(m)
static func spot(at: Array) -> Vector2:
	return Vector2(float(at[0]), float(at[1])) * 0.1


static func pack(flat: Vector2) -> Array:
	return [roundi(flat.x * 10.0), roundi(flat.y * 10.0)]


static func _find(state: Dictionary, id: Variant) -> int:
	var things: Array = state["home"]["things"]
	for index: int in range(things.size()):
		if typeof(id) == TYPE_INT and things[index]["id"] == id:
			return index
	return -1


static func _between(value: Variant, count: int) -> bool:
	return typeof(value) == TYPE_INT and value >= 0 and value < count


func _error(state: Dictionary, code: String, message: String) -> Dictionary:
	return Schema.result(false, code, message, state)
