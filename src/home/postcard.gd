extends RefCounted
## 그림 엽서에 담는 것. 내 행성(또는 다녀온 친구의 답장)을 짧은 바이트로 접고, 받은 바이트를 도로 편다. 그림의 무늬 띠(weave.gd)에 짜 넣는다.
## 서버를 거치지 않는다. 직접 적은 이름과 글은 담지 않고, 정해진 낱말과 물건의 번호만 담는다. 그래서 나쁜 말이 오갈 수 없고, 말이 다른 친구도 읽는다.
## 아래 목록의 차례가 곧 번호다. 차례를 바꾸거나 빼지 않고, 더할 때는 맨 뒤에 붙인다. 모르는 번호가 든 엽서는 새 판에서 만든 것이라 열지 않는다.

const Schema := preload("res://src/contracts/schema.gd")
const Own := preload("res://src/content/own_world.gd")
const Nicknames := preload("res://src/content/nicknames.gd")
const Stand := preload("res://src/home/stand.gd")
const GameState := preload("res://src/core/game_state.gd")

const VERSION := 1
const THINGS: Array = ["tree", "flowers", "house", "lamp", "bell", "postbox", "potted", "tent", "bench", "mat", "guestbook", "playstand", "bouncer", "stargate", "laurel", "rover", "clock", "sundial",
	"carousel", "lollipop", "icebell", "sheep", "windvane", "pillows", "pinwheel", "heart", "parasol", "persimmon", "chime", "lighthouse", "kiln", "jar", "stonearch", "hourglass", "lantern", "telescope",
	"comet", "snowman", "igloo", "crystals", "fork", "mirror", "volcano", "mars", "pallasite", "compass", "pit", "shaft", "pond"]
const LINES: Array = ["stones", "fence", "lights", "brook"]
const HEROES: Array = ["haru", "bori", "nabi", "dalgrak", "kkomul"]
const STARS: Array = ["red", "orange", "yellow", "white"]
const GAMES: Array = ["starroad", "rps", "tops", "ddakji", "tug", "balloon", "yut", "moonjump", "lavafloor", "jegi", "tuho", "neol"]
const PLAYS: Array = ["game", "route", "stars"]
const GUESTS: Array = ["sol.earth", "sol.earth.moon", "sol.mars", "sol.venus", "sol.mercury", "sol.jupiter", "sol.jupiter.io", "sol.jupiter.europa", "sol.saturn", "sol.saturn.titan", "sol.uranus",
	"sol.neptune", "sol.pluto", "proxima.b", "sirius.isle", "tauceti.isle", "altair.isle", "vega.isle", "trappist1.e", "kepler16.moon", "pleiades.isle", "polaris.isle", "betelgeuse.isle", "psr1257.c", "andromeda.library"]
const STUFF: Array = ["clay", "sand", "ice", "quartz", "iron", "obsidian", "olivine"]
const EDGE := 4700                     ## 착륙장에서 가장 먼 자리(0.1 m)
const MOST := 160                      ## 물건도 선도 이보다 많지 않다
const ID := 0x7FFFFFFF


# ── 접기 ──

## 내 행성을 접는다. id 엽서의 번호(그때그때 새로 뽑는다), plate 내 이름표, gift 놀이 상자의 연료를 함께 담는가
static func pack(state: Dictionary, id: int, plate: int, season: int, gift: bool) -> PackedByteArray:
	var home: Dictionary = state["home"]
	var out := Ink.new()
	_open(out, 0, id, state["hero"], plate)
	out.put(int(state["world_seed"]) & 0xFFFFFFFF, 32)
	out.put(STARS.find(home["star"]), 3)
	out.put(home["reach"], 3)
	out.put(home["tilt"], 2)
	out.put(home["moons"], 2)
	out.put(int(home["words"]) + 1, 14)
	out.put(maxi(season, 0), 2)
	var things: Array = home["things"].filter(func(thing: Dictionary) -> bool: return thing["kind"] in THINGS)
	things.sort_custom(func(one: Dictionary, two: Dictionary) -> bool: return one["id"] < two["id"])
	out.count(things.size())
	var last := 0
	for thing: Dictionary in things:
		out.count(int(thing["id"]) - last)
		last = thing["id"]
		out.put(THINGS.find(thing["kind"]), 7)
		out.spot(thing["at"])
		out.put(thing["turn"], 5)
	var lines: Array = home["lines"].filter(func(line: Dictionary) -> bool: return line["kind"] in LINES)
	lines.sort_custom(func(one: Dictionary, two: Dictionary) -> bool: return one["id"] < two["id"])
	out.count(lines.size())
	last = 0
	for line: Dictionary in lines:
		out.count(int(line["id"]) - last)
		last = line["id"]
		out.put(LINES.find(line["kind"]), 3)
		_put_points(out, line["pts"])
	var plays: Array = home["plays"].filter(func(play: Dictionary) -> bool: return Stand.ready(play) and (play["kind"] != "game" or play["of"] in GAMES) and things.any(func(thing: Dictionary) -> bool: return thing["id"] == play["id"]))
	out.count(plays.size())
	for play: Dictionary in plays:
		out.count(play["id"])
		out.put(PLAYS.find(play["kind"]), 2)
		out.put(play["ease"], 2)
		out.count(play["mark"])
		out.count(int(play["fuel"]) if gift else 0)
		match play["kind"]:
			"game":
				out.put(GAMES.find(play["of"]), 6)
				out.put(play["tier"], 2)
			"route":
				out.put(play["spots"].size(), 4)
				for stop: int in play["spots"]:
					out.put(int(stop < 0), 1)
					out.count(absi(stop))
			"stars":
				out.put(play["spots"].size(), 3)
				for at: Array in play["spots"]:
					out.spot(at)
	for place: String in GUESTS:
		out.put(int(home["book"].has(place)), 1)
	return out.words()


## 다녀온 사람이 보내는 답장. to 다녀온 엽서의 번호, marks [[푯말의 번호, 기록]…], stuff 두고 가는 재료
static func pack_reply(to: int, id: int, hero: String, plate: int, marks: Array, stuff: String) -> PackedByteArray:
	var out := Ink.new()
	_open(out, 1, id, hero, plate)
	out.put(to & ID, 31)
	out.put(maxi(STUFF.find(stuff), 0), 4)
	out.count(marks.size())
	for mark: Array in marks:
		out.count(mark[0])
		out.count(mark[1])
	return out.words()


static func _open(out: Ink, kind: int, id: int, hero: String, plate: int) -> void:
	out.put(VERSION, 4)
	out.put(kind, 2)
	out.put(id & ID, 31)
	out.put(maxi(HEROES.find(hero), 0), 5)
	out.put(plate + 1, 14)


## 5 m 마다 찍힌 점들. 0.2 m 로 다듬어 앞 점과의 차이만 적는다
static func _put_points(out: Ink, points: Array) -> void:
	var fine: Array = points.map(func(at: Array) -> Vector2i: return Vector2i(roundi(at[0] * 0.5), roundi(at[1] * 0.5)))
	var most := 1
	for index: int in range(1, fine.size()):
		var gap: Vector2i = fine[index] - fine[index - 1]
		most = maxi(most, maxi(absi(gap.x), absi(gap.y)))
	var bits := 2
	while (1 << (bits - 1)) <= most:
		bits += 1
	out.put(fine.size(), 7)
	out.put(bits, 4)
	out.spot([fine[0].x * 2, fine[0].y * 2])
	for index: int in range(1, fine.size()):
		var gap: Vector2i = fine[index] - fine[index - 1]
		out.put(gap.x + (1 << (bits - 1)), bits)
		out.put(gap.y + (1 << (bits - 1)), bits)


# ── 펴기 ──

## 접힌 것을 편다. 엽서가 아니거나 모르는 것이 들었으면 빈 사전
##   행성 {"kind": "planet", "id", "hero", "plate", "seed", "season", "home"}
##   답장 {"kind": "reply", "id", "hero", "plate", "to", "stuff", "marks"}
static func unpack(words: PackedByteArray) -> Dictionary:
	var ink := Ink.new(words)
	if ink.take(4) != VERSION:
		return {}
	var kind := ink.take(2)
	var card := {"id": ink.take(31), "hero": _pick(ink, HEROES, 5), "plate": ink.take(14) - 1}
	if card["hero"].is_empty() or (card["plate"] != Nicknames.NONE and not Nicknames.known(card["plate"])):
		return {}
	match kind:
		0:
			return _planet(ink, card)
		1:
			return _reply(ink, card)
	return {}


static func _planet(ink: Ink, card: Dictionary) -> Dictionary:
	card.merge({"kind": "planet", "seed": ink.take(32)})
	var home := {"star": _pick(ink, STARS, 3), "reach": ink.take(3), "tilt": ink.take(2), "moons": ink.take(2), "words": ink.take(14) - 1, "name": "", "since": 0, "fuel_at": 0, "next": 1}
	home.merge(Schema.home_blank())
	card["season"] = ink.take(2)
	if home["star"].is_empty() or home["reach"] >= Own.SHINE.size() or not Nicknames.known(home["words"]):
		return {}
	var last := 0
	var many := ink.uncount(MOST)
	for _index: int in range(many):
		last += ink.uncount(ID)
		var thing := {"id": last, "kind": _pick(ink, THINGS, 7), "at": ink.unspot(), "turn": ink.take(5)}
		if thing["kind"].is_empty() or not _near(thing["at"]) or thing["turn"] > 23 or ink.over:
			return {}
		home["things"].append(thing)
	home["next"] = last + 1
	last = 0
	many = ink.uncount(MOST)
	for _index: int in range(many):
		last += ink.uncount(ID)
		var line := {"id": last, "kind": _pick(ink, LINES, 3), "pts": _points(ink)}
		if line["kind"].is_empty() or line["pts"].size() < 2 or not line["pts"].all(_near) or ink.over:
			return {}
		home["lines"].append(line)
	home["next"] = maxi(home["next"], last + 1)
	var stands: Array = home["things"].filter(func(thing: Dictionary) -> bool: return thing["kind"] == Stand.KIND).map(func(thing: Dictionary) -> int: return thing["id"])
	many = ink.uncount(16)
	for _index: int in range(many):
		var play := _play(ink)
		if play.is_empty() or play["id"] not in stands or ink.over:
			return {}
		home["plays"].append(play)
	for place: String in GUESTS:
		if ink.take(1) == 1:
			home["book"][place] = 1
	if ink.over:
		return {}
	card["home"] = home
	return card


static func _play(ink: Ink) -> Dictionary:
	var play := {"id": ink.uncount(ID), "kind": _pick(ink, PLAYS, 2), "ease": ink.take(2), "mark": ink.uncount(1 << 20), "fuel": ink.uncount(255), "of": "", "tier": 0, "spots": [], "tries": 0, "wins": 0, "top": {}}
	match play["kind"]:
		"game":
			play["of"] = _pick(ink, GAMES, 6)
			play["tier"] = ink.take(2)
			if play["of"].is_empty():
				return {}
		"route":
			for _index: int in range(ink.take(4)):
				var under := ink.take(1) == 1
				play["spots"].append(ink.uncount(ID) * (-1 if under else 1))
		"stars":
			for _index: int in range(ink.take(3)):
				play["spots"].append(ink.unspot())
	return play if Stand.sound(play) else {}


static func _reply(ink: Ink, card: Dictionary) -> Dictionary:
	card.merge({"kind": "reply", "to": ink.take(31), "stuff": _pick(ink, STUFF, 4), "marks": []})
	var many := ink.uncount(16)
	for _index: int in range(many):
		card["marks"].append([ink.uncount(ID), ink.uncount(1 << 20)])
	return {} if ink.over or card["stuff"].is_empty() else card


static func _points(ink: Ink) -> Array:
	var many := ink.take(7)
	var bits := ink.take(4)
	var at: Array = ink.unspot()
	var points: Array = [at]
	if many > 64 or bits < 2:
		return []
	for _index: int in range(many - 1):
		at = [at[0] + (ink.take(bits) - (1 << (bits - 1))) * 2, at[1] + (ink.take(bits) - (1 << (bits - 1))) * 2]
		points.append(at)
	return points


static func _pick(ink: Ink, list: Array, bits: int) -> String:
	var index := ink.take(bits)
	return list[index] if index < list.size() else ""


static func _near(at: Array) -> bool:
	return absi(at[0]) <= EDGE + 400 and absi(at[1]) <= EDGE + 400


# ── 구경 ──

## 엽서의 행성에 내려선 여행. 저장하지 않는 여행으로만 쓴다
static func visit(card: Dictionary, balance: RefCounted) -> Dictionary:
	var state: Dictionary = GameState.new(int(card["seed"]), balance.start()).snapshot()
	state["hero"] = card["hero"]
	state["home"] = card["home"].duplicate(true)
	state["first_letter"] = true
	state["mail"] = 2
	state["ship"]["mode"] = Schema.SURFACE
	state["ship"]["body_id"] = Own.PLANET
	state["discovered"].append(Own.PLANET)
	# 엽서를 부칠 때의 철로 맞춘다
	var hours: float = balance.hours_per_tick()
	if Own.tilt_degrees(state["home"]) != 0:
		state["tick"] = int(Own.year_days(state["home"]) * 24.0 / hours * (int(card["season"]) + 0.3) / 4.0)
	return state


## 비트를 이어 적고 읽는 붓
class Ink extends RefCounted:
	var over := false                  ## 끝을 넘어 읽었다
	var _bytes := PackedByteArray()
	var _at := 0

	func _init(from: PackedByteArray = PackedByteArray()) -> void:
		_bytes = from

	func words() -> PackedByteArray:
		return _bytes

	func put(value: int, bits: int) -> void:
		for index: int in range(bits - 1, -1, -1):
			if _at % 8 == 0:
				_bytes.append(0)
			if (value >> index) & 1:
				_bytes[_at / 8] |= 128 >> (_at % 8)
			_at += 1

	func take(bits: int) -> int:
		var value := 0
		for _index: int in range(bits):
			if _at >= _bytes.size() * 8:
				over = true
				return 0
			value = (value << 1) | ((_bytes[_at / 8] >> (7 - _at % 8)) & 1)
			_at += 1
		return value

	## 작은 수일수록 짧게 적는다(0부터)
	func count(value: int) -> void:
		var bits := 1
		while (value + 1) >> bits > 0:
			bits += 1
		put(0, bits - 1)
		put(value + 1, bits)

	func uncount(most: int) -> int:
		var bits := 1
		while take(1) == 0:
			bits += 1
			if over or bits > 32:
				over = true
				return 0
		var value := (1 << (bits - 1) | take(bits - 1)) - 1
		if value > most:
			over = true
			return 0
		return value

	func spot(at: Array) -> void:
		put(int(at[0]) + 8192, 14)
		put(int(at[1]) + 8192, 14)

	func unspot() -> Array:
		return [take(14) - 8192, take(14) - 8192]
