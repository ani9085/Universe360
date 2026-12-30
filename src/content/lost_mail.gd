extends RefCounted
## 주소가 지워진 편지 열두 통. 오는 길에 봉투가 상해서 받는 이를 알 수 없다. 남은 그림과 글자와 편지 글을 가방 속 이웃들과 견주어 제 주인을 찾는다.
## 글은 data/post/lost.json 에 있고, 규칙은 src/bond/lost_post.gd 가 이것을 쓴다.
##   state["lost"] = {"held": 들고 있는 편지, "asked": {편지: [보여 준 곳]}, "spent": 들고서 아는 마을로 마지막에 날아온 연료, "done": [주인을 찾은 편지], "shelf": 분류대에 꽂은 수}

const JsonUtil := preload("res://src/core/json_util.gd")
const Say := preload("res://src/core/say.gd")
const Schema := preload("res://src/contracts/schema.gd")
const Demo := preload("res://src/core/demo.gd")

const PATH := "res://data/post/lost.json"
const STAINS: Array = ["dust", "acid", "smear", "rain", "burn", "frost", "bleach"]
const FROM_MAIL := 3          ## 첫 편지 길에서 이만큼 전한 다음에 국장님이 처음 맡긴다
const ENOUGH := 3             ## 견주어 볼 이웃 마을이 적어도 이만큼은 있어야 한다

static var _all: Array = []
static var _tongue := ""


static func all() -> Array:
	if _all.is_empty() or _tongue != Say.tongue:
		_tongue = Say.tongue
		var loaded: Dictionary = JsonUtil.read(PATH)
		_all = loaded["data"]["letters"] if loaded["ok"] else []
	return _all


## 그 편지. 없으면 빈 사전
static func of(id: Variant) -> Dictionary:
	for letter: Dictionary in all():
		if letter["id"] == id:
			return letter
	return {}


# ── 글 ──

## 얼룩이 걷힌 글
static func bare(body: String) -> String:
	return body.replace("[[", "").replace("]]", "")


## 얼룩에 가리는 글자들의 자리. bare 의 [처음, 끝)
static func blots(body: String) -> Array:
	var out: Array = []
	var taken := 0
	var from := body.find("[[")
	while from >= 0:
		var to := body.find("]]", from)
		if to < 0:
			break
		out.append([from - taken, to - taken - 2])
		taken += 4
		from = body.find("[[", to)
	return out


# ── 단서 ──

## 봉투에 남은 단서. 다른 이웃에게 보여 줄 때마다 얼룩을 조금씩 닦아 주어 단서가 하나씩 는다.
## {"doodle": 그림이 얼마나 보이는가(0, 0.5, 1), "word": 그곳 글자가 보이는가}
static func clues(letter: Dictionary, wrong: int) -> Dictionary:
	match int(letter["stars"]):
		1: return {"doodle": 1.0, "word": true}
		2: return {"doodle": 1.0 if wrong >= 2 else 0.5, "word": wrong >= 1}
	return {"doodle": clampf((wrong - 1) * 0.5, 0.0, 1.0), "word": wrong >= 1}


## 받는 이와 닮은 마을에 잘못 보여 주었을 때, 그곳 이웃이 무엇이 다른지 짚어 주는 말. 닮은 곳이 아니면 빈 글
static func alike(letter: Dictionary, place: String) -> String:
	var one: Dictionary = letter.get("alike", {})
	return str(one["says"]) if one.get("place", "") == place else ""


## 그 이웃에게 힌트를 더 달라고 하면 들려주는 말. 어느 쪽인지까지 알려 주는 말은 청할 때만 한다. 없으면 빈 글
static func more(letter: Dictionary, place: String) -> String:
	var one: Dictionary = letter.get("alike", {})
	return str(one.get("more", "")) if one.get("place", "") == place else ""


# ── 상태 ──

## 이곳을 잘못 찾아가면 우표값을 돌려받는가. 편지의 주인은 만난 이웃 가운데 있으므로, 떠날 때 이미 알던 마을만 그렇다.
## 처음 가는 곳까지 돌려주었더니, 편지를 일부러 아무에게나 보여 주며 이야기 길을 거저 가는 편이 이로웠다.
static func refunds(state: Dictionary, place: String) -> bool:
	return state["lost"]["held"] != "" and place != Schema.EARTH and not Schema.bond_of(state, place)["greeted"].is_empty() and place not in asked(state, state["lost"]["held"])


## 지워진 편지를 들고 처음 가는 마을인가. 주인은 만난 이웃 가운데 있으니, 거기서는 단서만 받는다.
static func only_clue(state: Dictionary, place: String) -> bool:
	return state["lost"]["held"] != "" and place != Schema.EARTH and Schema.bond_of(state, place)["greeted"].is_empty()


static func held(state: Dictionary) -> Dictionary:
	return of(state["lost"]["held"])


static func asked(state: Dictionary, id: String) -> Array:
	return state["lost"]["asked"].get(id, [])


## 인사를 나눈 이웃 마을들. 지구는 뺀다
static func met(state: Dictionary, places: Array) -> Array:
	return places.filter(func(place: String) -> bool: return place != Schema.EARTH and not Schema.bond_of(state, place)["greeted"].is_empty())


## 지금 주인을 찾을 수 있는가. 받는 이가 사는 곳의 이웃을 만난 적이 있어야 한다
static func can_find(state: Dictionary, letter: Dictionary) -> bool:
	return letter["id"] not in state["lost"]["done"] and not Schema.bond_of(state, letter["to"])["greeted"].is_empty()


static func waiting(state: Dictionary) -> Array:
	return all().filter(func(letter: Dictionary) -> bool: return can_find(state, letter))


## 분류대를 쓸 수 있는가
static func open(state: Dictionary, places: Array) -> bool:
	return not Demo.on and int(state["mail"]) >= FROM_MAIL and met(state, places).size() >= ENOUGH


## 국장님이 첫 지워진 편지를 맡길 때인가. 지금 서 있는 곳의 편지는 너무 쉬우니 다음으로 미룬다
static func first(state: Dictionary, places: Array) -> Dictionary:
	if not open(state, places) or "lost" in state["slips"] or not state["lost"]["done"].is_empty() or state["lost"]["held"] != "":
		return {}
	for letter: Dictionary in waiting(state):
		if letter["to"] != state["ship"]["body_id"]:
			return letter
	return {}
