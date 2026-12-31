extends RefCounted
## 별문. 내 행성에 세운 문과 이웃 마을에 부친 짝문을 잇는다. 연료를 쓰지 않고 곧장 건너가지만,
## 이미 아는 사이가 된 마을에만 부칠 수 있어서 처음 가는 길은 늘 로켓으로 난다. 문은 내 행성을 거쳐서만 이어진다.
##   home.gate  별문을 지을 줄 아는가,  home.gates  짝문이 서 있는 마을들

const Say := preload("res://src/core/say.gd")
const Own := preload("res://src/content/own_world.gd")

const KIND := "stargate"


## 내 행성에 별문이 서 있는가
static func stands(state: Dictionary) -> bool:
	return state["home"].get("things", []).any(func(thing: Dictionary) -> bool: return thing["kind"] == KIND)


static func links(state: Dictionary) -> Array:
	return state["home"].get("gates", [])


## 그 마을에 짝문이 서 있는가
static func at(state: Dictionary, place: String) -> bool:
	return place in links(state)


## 지금 있는 곳에서 문으로 target 에 갈 수 없는 까닭. 갈 수 있으면 빈 글
static func why_not(state: Dictionary, target: Variant) -> String:
	var here: String = state["ship"]["body_id"]
	if not target is String or target == here or (here != Own.PLANET and target != Own.PLANET) or not at(state, here if target == Own.PLANET else target):
		return Say.t("그곳에는 짝문이 없어요.")
	if not stands(state):
		return Say.t("내 행성에 별문이 없어요. 가방에 있는 별문을 먼저 세워요.")
	return ""


## 재료가 모자라지 않은가. cost {재료: 수}
static func affords(stock: Dictionary, cost: Dictionary) -> bool:
	return cost.keys().all(func(stuff: String) -> bool: return int(stock.get(stuff, 0)) >= int(cost[stuff]))
