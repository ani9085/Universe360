extends RefCounted
## 내 행성의 땅속과 가마. 어디를 파면 무엇이 나오는지, 재료 둘을 넣으면 무엇이 되는지는 모두 셈으로 정해져 있다(뽑기가 아니다).
## 층의 차례(겉껍질·맨틀·핵)와 층마다 많은 것은 실제 바위 행성을 따르고, 이 작은 행성에서 핵까지 금방 닿는 것은 상상이다. 근거는 docs/data-sources.md.

const Say := preload("res://src/core/say.gd")

const STUFF := {
	"clay": {"name": "진흙"},
	"sand": {"name": "모래"},
	"ice": {"name": "얼음"},
	"quartz": {"name": "수정"},
	"obsidian": {"name": "흑요석"},
	"olivine": {"name": "감람석"},
	"iron": {"name": "쇠"},
}
const LAYERS: Array = ["겉껍질", "맨틀", "핵"]
## 겉껍질에 무엇이 많은가. 별까지의 거리 다섯 걸음마다 [진흙, 모래, 얼음, 수정, 흑요석]의 몫(합 100)
const CRUST: Array = ["clay", "sand", "ice", "quartz", "obsidian"]
const SHARE: Array = [
	[8, 20, 4, 18, 50],
	[12, 48, 6, 20, 14],
	[42, 22, 8, 18, 10],
	[20, 20, 34, 18, 8],
	[8, 10, 60, 16, 6],
]
const TILE := 240                 ## 땅속이 같은 한 칸(0.1 m)
const MOST := 99                  ## 재료 하나를 가지고 있을 수 있는 수
const STAGES: Array = ["pit", "shaft", "pond"]


static func has(stuff: Variant) -> bool:
	return stuff is String and STUFF.has(stuff)


static func order() -> Array:
	return STUFF.keys()


static func name_of(stuff: String) -> String:
	return Say.t(STUFF[stuff]["name"])


## 그 자리의 세 층에서 나오는 것 [{재료: 수}, …]. 겉껍질만 자리마다 다르고, 맨틀에는 감람석이, 핵에는 쇠가 있다.
static func under(home: Dictionary, at: Array) -> Array:
	var share: Array = SHARE[clampi(int(home["reach"]), 0, SHARE.size() - 1)]
	var cell := [floori(float(at[0]) / TILE), floori(float(at[1]) / TILE)]
	var pick := _mix(cell[0], cell[1], int(home["reach"]) + 1) % 100
	var main := 0
	while pick >= share[main]:
		pick -= share[main]
		main += 1
	var side := (main + 1 + _mix(cell[0], cell[1], int(home["reach"]) + 17) % (CRUST.size() - 1)) % CRUST.size()
	return [{CRUST[main]: 2, CRUST[side]: 1}, {"olivine": 2}, {"iron": 2}]


## 정수를 고르게 흩는다. 기기가 달라도 같은 값이 나오도록 정수로만 셈한다.
static func _mix(x: int, y: int, salt: int) -> int:
	var value := (x * 374761393 + y * 668265263 + salt * 1442695041) & 0x7fffffff
	value = ((value ^ (value >> 13)) * 1274126177) & 0x7fffffff
	return value ^ (value >> 16)


## 판 자리의 다음 모습. 더 팔 수 없으면 빈 글.
static func next_stage(kind: String) -> String:
	var at := STAGES.find(kind)
	return STAGES[at + 1] if at >= 0 and at + 1 < STAGES.size() else ""


## 연못 모형에는 네 가지가 함께 들어 있다. 그 행성의 시내와 같은 것 하나만 남긴다
static func fill(pond: Node, stream: String) -> void:
	for part: String in ["water", "ice", "lava", "dry"]:
		pond.get_node(part).visible = part == ("ice" if stream == "frozen" else stream)


## 판 자리의 그림 이름
static func picture(kind: String, stream: String) -> String:
	return "dug_" + (stream if kind == "pond" else kind)


## 다 판 자리에 고인 것의 이름. stream 은 시내와 같다(water, frozen, dry, lava)
static func pond_name(stream: String) -> String:
	match stream:
		"frozen":
			return Say.t("언 연못")
		"dry":
			return Say.t("마른 연못")
		"lava":
			return Say.t("용암 연못")
	return Say.t("연못")


## 판 층의 이야기. deep 은 0 겉껍질, 1 맨틀, 2 핵. 별에 바짝 붙은 행성에서 얼음이 나오면 그 까닭을 말한다.
static func tale(deep: int, home: Dictionary = {}, found: Dictionary = {}) -> String:
	match deep:
		0:
			if found.has("ice") and int(home.get("reach", 2)) <= 1:
				return Say.t("별 가까이에서도 늘 그늘진 구덩이에는 얼음이 남을 수 있어요. 수성의 극지방에도 있을지 몰라요.")
			return Say.t("바위 행성의 겉은 얇은 껍질이에요. 지구에서는 땅 밑으로 30 km쯤이고, 바다 밑은 5 km쯤이에요.")
		1:
			return Say.t("가장 두꺼운 층은 맨틀이에요. 지구의 맨틀 윗부분에 가장 많은 광물이 이 초록 감람석이에요.")
	return Say.t("행성이 녹아 있던 옛날, 무거운 쇠가 가운데로 가라앉아 핵이 되었어요. 그래서 깊은 곳에 쇠가 있어요.")


# ───────────────────────── 가마 ─────────────────────────

## 두 재료의 짝을 적는 글. 넣은 차례는 상관없다.
static func pair(one: String, two: String) -> String:
	return "%s+%s" % ([one, two] if order().find(one) <= order().find(two) else [two, one])


## 있는 재료로 넣을 수 있는가
static func enough(stock: Dictionary, one: String, two: String) -> bool:
	return int(stock.get(one, 0)) >= (2 if one == two else 1) and int(stock.get(two, 0)) >= 1
