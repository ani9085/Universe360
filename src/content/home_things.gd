extends RefCounted
## 내 행성에 놓는 물건 스물네 가지. 여덟 가지는 처음부터 있고, 열여섯 가지는 이웃과 아는 사이가 되면 선물로 받는다.
## model 모형, size 크기, room 둘레에 비워 둘 반지름(0.1 m), from 선물하는 이웃이 사는 곳, voice 오르골에서 내는 소리, one 하나만 놓을 수 있는 큰 것.

const Say := preload("res://src/core/say.gd")
const Schema := preload("res://src/contracts/schema.gd")

const THINGS := {
	"tree": {"name": "사과나무", "model": "tree", "size": 3.4, "room": 30, "voice": "wood"},
	"flowers": {"name": "꽃", "model": "flowers", "size": 3.4, "room": 18, "voice": "round"},
	"house": {"name": "빨간 집", "model": "mailhouse", "size": 3.0, "room": 58, "voice": "drum"},
	"lamp": {"name": "가로등", "model": "lamp", "size": 3.2, "room": 16, "voice": "glass"},
	"bell": {"name": "종", "model": "bell", "size": 3.0, "room": 25, "voice": "bell"},
	"postbox": {"name": "우체통", "model": "postbox", "size": 3.2, "room": 18, "voice": "drum"},
	"potted": {"name": "화분", "model": "potted", "size": 2.6, "room": 25, "voice": "pluck"},
	"tent": {"name": "천막", "model": "tent", "size": 2.6, "room": 78, "voice": "round"},
	"laurel": {"name": "계수나무", "model": "laurel", "size": 3.4, "room": 32, "voice": "wood", "from": "sol.earth.moon"},
	"rover": {"name": "탐사차", "model": "rover", "size": 3.0, "room": 38, "voice": "drum", "from": "sol.mars"},
	"clock": {"name": "시계탑", "model": "clocktower", "size": 2.2, "room": 50, "voice": "bell", "from": "sol.venus", "one": true},
	"sundial": {"name": "해시계", "model": "sundial", "size": 3.6, "room": 20, "voice": "pluck", "from": "sol.mercury"},
	"carousel": {"name": "회전목마", "model": "carousel", "size": 2.4, "room": 97, "voice": "round", "from": "sol.jupiter", "one": true},
	"lollipop": {"name": "막대사탕", "model": "lollipop", "size": 3.4, "room": 18, "voice": "glass", "from": "sol.jupiter.io"},
	"icebell": {"name": "얼음 종", "model": "icebell", "size": 3.2, "room": 20, "voice": "bell", "from": "sol.jupiter.europa"},
	"sheep": {"name": "달양", "model": "moonsheep", "size": 3.2, "room": 22, "voice": "pluck", "from": "sol.saturn"},
	"windvane": {"name": "풍향계", "model": "windvane", "size": 3.4, "room": 20, "voice": "wood", "from": "sol.saturn.titan"},
	"pillows": {"name": "베개 더미", "model": "pillowpile", "size": 3.0, "room": 25, "voice": "drum", "from": "sol.uranus"},
	"pinwheel": {"name": "바람개비", "model": "pinwheel", "size": 3.2, "room": 21, "voice": "wood", "from": "sol.neptune"},
	"heart": {"name": "하트 문", "model": "heartarch", "size": 2.0, "room": 68, "voice": "bell", "from": "sol.pluto", "one": true},
	"parasol": {"name": "파라솔", "model": "parasolstand", "size": 3.0, "room": 33, "voice": "pluck", "from": "proxima.b"},
	"persimmon": {"name": "감나무", "model": "persimmon", "size": 3.2, "room": 35, "voice": "wood", "from": "altair.isle"},
	"chime": {"name": "풍경", "model": "chime", "size": 3.2, "room": 25, "voice": "glass", "from": "trappist1.e"},
	"lighthouse": {"name": "등대", "model": "lighthouse", "size": 2.6, "room": 78, "voice": "bell", "from": "psr1257.c", "one": true},
}


static func has(kind: Variant) -> bool:
	return kind is String and THINGS.has(kind)


static func of(kind: String) -> Dictionary:
	return THINGS[kind]


static func name_of(kind: String) -> String:
	return Say.t(THINGS[kind]["name"])


static func order() -> Array:
	return THINGS.keys()


## 가지고 있는가. level: 선물로 받으려면 있어야 하는 친밀도 단계.
static func owned(state: Dictionary, kind: String, balance: RefCounted) -> bool:
	var from := str(THINGS[kind].get("from", ""))
	return from.is_empty() or balance.bond_level(int(Schema.bond_of(state, from)["points"])) >= int(balance.home().get("gift_level", 1))


static func all_owned(state: Dictionary, balance: RefCounted) -> Array:
	return order().filter(func(kind: String) -> bool: return owned(state, kind, balance))


## 이곳의 이웃이 선물하는 물건. 없으면 빈 글.
static func gift_of(place: String) -> String:
	for kind: String in THINGS:
		if THINGS[kind].get("from", "") == place:
			return kind
	return ""
