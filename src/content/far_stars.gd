extends RefCounted
## 아직 아무도 못 본 별. 번호 하나로 별과 행성을 셈해 낸다. 같은 번호는 언제 어디서나 같은 별이라 저장할 것이 없다.
## 진짜 자료가 아니라 상상이다. 엽서마다 그렇게 적고, 사람이 찾은 행성의 수에 넣지 않는다.
## 번호는 천억까지다. NASA 는 우리은하에 별이 천억 개 넘게 있다고 적는다(docs/data-sources.md).

const Own := preload("res://src/content/own_world.gd")
const Nicknames := preload("res://src/content/nicknames.gd")

const HEAD := "far:"
const MOST := 100_000_000_000
## 백 장에 몇 장인가. 붉은 별은 진짜 우리은하의 몫(75%)을 따르고, 나머지는 게임에서 정했다
const SHARES := {"red": 75, "orange": 13, "yellow": 9, "white": 3}


static func is_far(id: Variant) -> bool:
	return id is String and id.begins_with(HEAD) and id.substr(HEAD.length()).is_valid_int()


static func id_of(number: int) -> String:
	return HEAD + str(number)


static func number_of(id: String) -> int:
	return int(id.substr(HEAD.length()))


## 번호에서 뽑은 주사위. 0 이상 sides 미만
static func roll(number: int, salt: int, sides: int) -> int:
	var x := (number * 0x1E3779B97F4A7C15 + salt * 0x3F58476D1CE4E5B9) & 0x7FFFFFFFFFFFFFFF
	x = ((x ^ (x >> 30)) * 0x3F58476D1CE4E5B9) & 0x7FFFFFFFFFFFFFFF
	x = ((x ^ (x >> 27)) * 0x14D049BB133111EB) & 0x7FFFFFFFFFFFFFFF
	return (x ^ (x >> 31)) % sides


## 그 번호의 별과 행성. 내 별(상태의 home)과 같은 꼴이다
static func home_of(number: int) -> Dictionary:
	var out := Own.FIRST.duplicate()
	var share := roll(number, 1, 100)
	for star: String in SHARES:
		share -= int(SHARES[star])
		if share < 0:
			out["star"] = star
			break
	out["reach"] = roll(number, 2, Own.SHINE.size())
	out["tilt"] = roll(number, 3, Own.TILTS.size())
	out["moons"] = roll(number, 4, Own.MOONS.size() + 1)
	out["words"] = Nicknames.make(roll(number, 5, 9973), roll(number, 6, 9973))
	if Own.facing(out):
		out["tilt"] = 0
		out["moons"] = 0
	return out


## 그림에 쓰는 성질. 같은 날씨라도 번호마다 빛깔과 무늬가 다르다
static func traits(number: int) -> Dictionary:
	var made := Own.traits_of(home_of(number))
	made.erase("own")
	made["official"] = id_of(number)
	made["seed"] = 1 + roll(number, 7, 1 << 40)
	return made


static func name_of(number: int) -> String:
	return Nicknames.read(int(home_of(number)["words"]))
