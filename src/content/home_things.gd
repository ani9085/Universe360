extends RefCounted
## 내 행성에 놓는 물건 마흔여섯 가지. 여덟 가지와 손님맞이 다섯은 처음부터 있고, 열여섯 가지는 이웃과 아는 사이가 되면 선물로 받고, 가마는 땅을 처음 파면 생기고, 열다섯 가지는 가마에서 만들고, 별문은 쇠와 수정으로 짓는다.
## model 모형, size 크기, room 둘레에 비워 둘 반지름(0.1 m), from 선물하는 이웃이 사는 곳, voice 오르골에서 내는 소리, guest 손님맞이 쪽에 두는 것, one 하나만 놓을 수 있는 큰 것,
## made 가마에 넣는 재료 둘, tale 만들면 읽는 이야기(실제 사실. 근거는 docs/data-sources.md).

const Say := preload("res://src/core/say.gd")
const Schema := preload("res://src/contracts/schema.gd")
const Ground := preload("res://src/content/home_ground.gd")

const THINGS := {
	"tree": {"name": "사과나무", "model": "tree", "size": 3.4, "room": 30, "voice": "wood"},
	"flowers": {"name": "꽃", "model": "flowers", "size": 3.4, "room": 18, "voice": "round"},
	"house": {"name": "빨간 집", "model": "mailhouse", "size": 3.0, "room": 58, "voice": "drum"},
	"lamp": {"name": "가로등", "model": "lamp", "size": 3.2, "room": 16, "voice": "glass"},
	"bell": {"name": "종", "model": "bell", "size": 3.0, "room": 25, "voice": "bell"},
	"postbox": {"name": "꼬마 우체통", "model": "postbox", "size": 3.2, "room": 18, "voice": "drum"},
	"potted": {"name": "화분", "model": "potted", "size": 2.6, "room": 25, "voice": "pluck"},
	"tent": {"name": "천막", "model": "tent", "size": 2.6, "room": 78, "voice": "round"},
	"bench": {"name": "긴 의자", "model": "longbench", "size": 2.6, "room": 42, "voice": "wood", "guest": true},
	"mat": {"name": "소풍 돗자리", "model": "picnicmat", "size": 2.8, "room": 50, "voice": "round", "guest": true},
	"guestbook": {"name": "방명록", "model": "guestbook", "size": 3.0, "room": 31, "voice": "pluck", "guest": true, "one": true},
	"playstand": {"name": "놀이 푯말", "model": "playstand", "size": 3.0, "room": 36, "voice": "drum", "guest": true},
	"bouncer": {"name": "방방", "model": "bouncer", "size": 3.0, "room": 42, "voice": "round", "guest": true},
	"stargate": {"name": "별문", "model": "stargate", "size": 3.1, "room": 64, "voice": "bell", "guest": true, "one": true},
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
	"kiln": {"name": "가마", "model": "kiln", "size": 3.0, "room": 58, "voice": "drum", "one": true},
	"jar": {"name": "장독", "model": "jar", "size": 3.0, "room": 42, "voice": "drum", "made": ["clay", "sand"],
		"tale": "진흙만 구우면 줄어들다가 갈라져요. 모래를 섞으면 덜 갈라져서, 옛날 사람들도 모래 섞은 흙으로 그릇을 구웠어요."},
	"stonearch": {"name": "돌문", "model": "stonearch", "size": 3.0, "room": 54, "voice": "wood", "made": ["sand", "sand"],
		"tale": "모래알이 눌리고 서로 붙으면 사암이 돼요. 비와 얼음이 사암을 오래 깎으면 이런 돌문이 생겨요."},
	"hourglass": {"name": "모래시계", "model": "hourglass", "size": 2.8, "room": 26, "voice": "glass", "made": ["sand", "quartz"],
		"tale": "바닷가 모래알에는 잘게 부서진 수정이 많아요. 모래를 아주 뜨겁게 녹였다가 식히면 유리가 돼요."},
	"lantern": {"name": "유리 등", "model": "lanternpole", "size": 3.2, "room": 16, "voice": "glass", "made": ["sand", "obsidian"],
		"tale": "흑요석은 용암이 재빨리 식어서 생긴 천연 유리예요. 사람이 유리를 만들기 훨씬 전부터 있었어요."},
	"telescope": {"name": "망원경", "model": "telescope", "size": 3.0, "room": 32, "voice": "pluck", "made": ["sand", "iron"],
		"tale": "유리를 볼록하게 갈아 통에 끼우면 망원경이에요. 갈릴레이는 1610년에 망원경으로 목성의 달 넷을 찾았어요."},
	"comet": {"name": "혜성 모형", "model": "comet", "size": 2.6, "room": 46, "voice": "bell", "made": ["sand", "ice"],
		"tale": "혜성은 얼음에 먼지가 섞인 덩어리라서 '더러운 눈덩이'라고도 불러요. 해에 가까워지면 꼬리가 생겨요."},
	"snowman": {"name": "눈사람", "model": "snowman", "size": 3.0, "room": 26, "voice": "round", "made": ["clay", "ice"],
		"tale": "명왕성 너머의 아로코스는 눈사람처럼 두 덩이가 붙어 있어요. 둘이 아주 천천히 다가가 맞닿았대요."},
	"igloo": {"name": "이글루", "model": "igloo", "size": 2.6, "room": 62, "voice": "round", "made": ["ice", "ice"],
		"tale": "갓 내린 눈은 거의 다 공기예요. 갇힌 공기가 열을 붙잡아서 눈 속은 바깥보다 덜 추워요."},
	"crystals": {"name": "수정 동산", "model": "silicon", "size": 2.6, "room": 38, "voice": "glass", "made": ["quartz", "quartz"],
		"tale": "수정은 육각기둥 모양으로 자라고 끝이 뾰족해요. 빈 자리가 있어야 이렇게 곧게 자라요."},
	"fork": {"name": "소리굽쇠", "model": "tuningfork", "size": 3.0, "room": 16, "voice": "bell", "made": ["quartz", "iron"],
		"tale": "손목시계 안에는 소리굽쇠처럼 생긴 작은 수정이 있어요. 1초에 32,768번 떨어서 시간을 알려 줘요."},
	"mirror": {"name": "검은 거울", "model": "mirror", "size": 2.8, "room": 28, "voice": "glass", "made": ["obsidian", "obsidian"],
		"tale": "8천 년도 더 전에 사람들은 흑요석을 매끈하게 갈아서 거울로 썼어요."},
	"volcano": {"name": "꼬마 화산", "model": "lavaspout", "size": 3.0, "room": 32, "voice": "drum", "made": ["obsidian", "olivine"],
		"tale": "감람석이 많은 맨틀 바위가 조금 녹으면 마그마가 돼요. 하와이의 화산도 그렇게 생긴 마그마를 뿜어요."},
	"mars": {"name": "화성 지구의", "model": "marsglobe", "size": 2.8, "room": 24, "voice": "pluck", "made": ["clay", "iron"],
		"tale": "화성이 붉은 것은 흙과 먼지에 든 쇠가 녹슬었기 때문이에요."},
	"pallasite": {"name": "팔라사이트", "model": "pallasite", "size": 3.0, "room": 30, "voice": "bell", "made": ["olivine", "iron"],
		"tale": "쇠 속에 감람석이 박힌 드문 별똥돌이에요. 부서진 소행성의 핵과 맨틀 사이에서 왔을지 몰라요."},
	"compass": {"name": "나침반", "model": "compass", "size": 2.8, "room": 24, "voice": "pluck", "made": ["iron", "iron"],
		"tale": "지구 핵의 녹은 쇠가 흐르면서 큰 자석 같은 힘을 만들어요. 나침반의 바늘은 그 힘을 따라 북쪽을 봐요."},
}
## 파서 생긴 자리 셋. 놓는 물건이 아니라 HOME_DIG 로만 생기고 깊어진다. 깊어져도 옆의 것과 겹치지 않게 room 이 같다.
const DUG := {
	"pit": {"name": "구덩이", "model": "pit", "size": 3.0, "room": 45, "voice": "drum"},
	"shaft": {"name": "깊은 구덩이", "model": "shaft", "size": 3.0, "room": 45, "voice": "drum"},
	"pond": {"name": "연못", "model": "pond", "size": 3.0, "room": 45, "voice": "round"},
}


static func has(kind: Variant) -> bool:
	return kind is String and THINGS.has(kind)


static func of(kind: String) -> Dictionary:
	return DUG[kind] if DUG.has(kind) else THINGS[kind]


static func name_of(kind: String) -> String:
	return Say.t(of(kind)["name"])


## 땅을 파서 생긴 자리인가
static func is_dug(kind: String) -> bool:
	return DUG.has(kind)


## 가마에서 만드는 것 전부
static func crafts() -> Array:
	return order().filter(func(kind: String) -> bool: return THINGS[kind].has("made"))


## 재료 둘을 가마에 넣으면 나오는 것. 없으면 빈 글.
static func craft(one: String, two: String) -> String:
	for kind: String in crafts():
		if Ground.pair(THINGS[kind]["made"][0], THINGS[kind]["made"][1]) == Ground.pair(one, two):
			return kind
	return ""


static func tale_of(kind: String) -> String:
	return Say.t(THINGS[kind].get("tale", ""))


static func order() -> Array:
	return THINGS.keys()


## 꾸미기 종이의 쪽들 [[쪽 이름, [물건들]], …]. 한 쪽에 여덟 가지까지
static func pages() -> Array:
	var piles := {"first": [], "guest": [], "from": [], "made": []}
	for kind: String in THINGS:
		var one: Dictionary = THINGS[kind]
		piles["guest" if one.get("guest", false) else ("from" if one.has("from") else ("made" if one.has("made") or kind == "kiln" else "first"))].append(kind)
	return [["처음부터 있는 물건", piles["first"]], ["손님맞이", piles["guest"]], ["가까운 이웃의 선물", piles["from"].slice(0, 8)], ["먼 이웃의 선물", piles["from"].slice(8)],
			["가마에서 만든 것", piles["made"].slice(0, 8)], ["가마에서 만든 것", piles["made"].slice(8)]]


## 가지고 있는가. 가마는 땅을 한 번이라도 파면, 별문은 지으면, 가마의 물건은 한 번 만들면 있다. 선물은 이웃과 아는 사이가 되면 받는다.
static func owned(state: Dictionary, kind: String, balance: RefCounted) -> bool:
	if kind == "kiln":
		return int(state["home"].get("dug", 0)) > 0
	if kind == "stargate":
		return state["home"].get("gate", false)
	if THINGS[kind].has("made"):
		return kind in state["home"].get("made", [])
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
