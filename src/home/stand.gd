extends RefCounted
## 놀이 푯말. 내 행성에 놀이 하나를 걸어 두면 손님이 해 보고, 이기면 상자에 담아 둔 연료를 받아 간다.
## 상자의 연료는 햇빛 모으개에서 옮겨 담은 것이라 없던 연료가 생기지 않는다. 걸린 놀이는 모두 주인이 먼저 깨 본 것이다.
##   {"id": 푯말의 번호, "kind", "of", "tier", "ease", "mark", "spots", "fuel", "tries", "wins", "top": {} | {"mark", "who"}}
##   game  있는 놀이. of 놀이의 이름, tier 어려움, mark 내가 딴 별의 수
##   route 배달 길. spots 들를 곳(물건의 번호. 산꼭대기는 -1, -2, …), mark 내가 달린 시간(0.1초). 0 이면 길이 달라져서 다시 달려 봐야 한다
##   stars 숨긴 별. spots 숨긴 자리 [[x, y], …](0.1 m), mark 별의 수

const Race := preload("res://src/content/race.gd")

const KIND := "playstand"
const KINDS := ["game", "route", "stars"]
const STOPS := [2, 8]
const STARS := [3, 5]
const APART := 12.0                    ## 숨긴 별끼리, 그리고 푯말에서 떨어져야 하는 거리(m)
const SLOWEST := 6000
const EASES := [100, 125, 150]         ## 봐주기. 내 기록의 몇 퍼센트까지 이긴 것으로 치는가
const WHO := 32


static func of(state: Dictionary, id: int) -> Dictionary:
	for play: Dictionary in state["home"].get("plays", []):
		if play["id"] == id:
			return play
	return {}


## 이만큼이면 이긴 것이다. 별은 이 수 이상, 시간은 이 안
static func goal(play: Dictionary) -> int:
	match play["kind"]:
		"game": return maxi(int(play["mark"]) - int(play["ease"]), 1)
		"route": return int(play["mark"]) * int(EASES[int(play["ease"])]) / 100
	return int(play["mark"])


static func beats(play: Dictionary, mark: int) -> bool:
	return (mark > 0 and mark <= goal(play)) if play["kind"] == "route" else mark >= goal(play)


## 손님이 할 수 있는가
static func ready(play: Dictionary) -> bool:
	return not play.is_empty() and int(play["mark"]) > 0


## 더 나은 기록인가. 시간은 짧을수록, 나머지는 많을수록 낫다
static func better(play: Dictionary, one: int, two: int) -> bool:
	return one < two if play["kind"] == "route" else one > two


## 푯말에 남기는 손님의 이름. 이름표가 있으면 그 번호, 없으면 집배원
static func sign_of(who: String, plate: int) -> String:
	return "#%d" % plate if plate >= 0 else who


## 걸 수 있는 놀이인가. 물건과 산은 부르는 쪽에서 준다. stands: 있는 물건의 번호들, hills: 산의 수
static func well_formed(play: Dictionary, own_id: int, stands: Array, hills: int) -> bool:
	var kind: Variant = play.get("kind")
	var spots: Variant = play.get("spots")
	if not kind is String or kind not in KINDS or not play.get("of") is String or not spots is Array or not _between(play.get("tier"), 0, 2) or not _between(play.get("ease"), 0, EASES.size() - 1):
		return false
	match kind:
		"game":
			return play["of"] in Race.SINGLES and spots.is_empty() and _between(play.get("mark"), 1, 3)
		"route":
			var seen := {}
			for stop: Variant in spots:
				if typeof(stop) != TYPE_INT or stop == own_id or seen.has(stop) or not (stop in stands if stop >= 0 else -stop <= hills):
					return false
				seen[stop] = true
			return spots.size() >= STOPS[0] and spots.size() <= STOPS[1] and _between(play.get("mark"), 1, SLOWEST)
		"stars":
			if spots.size() < STARS[0] or spots.size() > STARS[1] or play.get("mark") != spots.size():
				return false
			return spots.all(func(at: Variant) -> bool: return at is Array and at.size() == 2 and typeof(at[0]) == TYPE_INT and typeof(at[1]) == TYPE_INT)
	return false


## 저장에서 읽은 것이 제 모양인가
static func sound(play: Variant) -> bool:
	if not play is Dictionary or not play.get("kind") is String or play["kind"] not in KINDS or not play.get("of") is String or play["of"].length() > WHO:
		return false
	for key: String in ["id", "tier", "ease", "mark", "fuel", "tries", "wins"]:
		if not _between(play.get(key), 0, 1 << 30):
			return false
	if play["ease"] >= EASES.size() or play["tier"] > 2 or not play.get("spots") is Array or play["spots"].size() > STOPS[1] or not play.get("top") is Dictionary:
		return false
	var top: Dictionary = play["top"]
	if not top.is_empty() and (not _between(top.get("mark"), 0, 1 << 30) or not top.get("who") is String or top["who"].length() > WHO):
		return false
	return play["spots"].all(func(spot: Variant) -> bool:
		return typeof(spot) == TYPE_INT if play["kind"] == "route" else (spot is Array and spot.size() == 2 and typeof(spot[0]) == TYPE_INT and typeof(spot[1]) == TYPE_INT))


## 놀러 온 이웃이 해 본 결과 [이겼는가, 기록]. 같은 때에 같은 이웃이 하면 어느 컴퓨터에서나 같다
static func neighbour_try(play: Dictionary, salt: int) -> Array:
	var luck := posmod(salt, 100)
	var spare := posmod(salt / 100, 20)
	var aim := goal(play)
	match play["kind"]:
		"game":
			return [true, mini(aim + spare % 2, 3)] if luck < [90, 65, 40][aim - 1] else [false, aim - 1]
		"route":
			return [true, maxi(aim * (99 - spare) / 100, 1)] if luck < [40, 65, 80][int(play["ease"])] else [false, aim * (102 + spare) / 100 + 1]
	return [true, aim] if luck < 70 else [false, aim - 1]


static func _between(value: Variant, least: int, most: int) -> bool:
	return typeof(value) == TYPE_INT and value >= least and value <= most
