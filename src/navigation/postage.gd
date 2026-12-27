extends RefCounted
## 우체국의 우표 도움. 맡은 편지를 전하러 가는데 연료가 모자라면, 모자란 만큼은 우체국이 낸다.
## 다만 그 편지를 맡긴 마을에서 놀이 한 판을 하고 다른 일도 하나 했을 때만이다. 같은 놀이를 되풀이하지 않고도 이야기를 끝까지 따라갈 수 있게 하고,
## 놀이 말고 이웃과 하는 다른 일에도 까닭이 생기게 하는 규칙이다. 편지와 상관없는 여행에는 없다.
## 로켓이 어디에 있든 편지를 맡긴 마을만 본다: 지구에서 한 번 해 둔 일로 다음 편지들까지 도움을 받을 수는 없고, 해낸 다음에는 다른 곳에 들렀다 가도 그대로다.
## 편지를 맡기는 마을은 편지마다 달라서(tests 의 navigation 이 지킨다) 예전 편지 때 한 일이 섞이지 않는다. 저장하는 값은 없고 상태에서 바로 셈한다.

const Schema := preload("res://src/contracts/schema.gd")
const AGAIN := 3                 ## 도움을 받을 일은 하지 않은 채 같은 마을에서 이만큼 놀았으면 국장님이 쪽지를 보낸다(첫 판 + 두 판 더)

var _balance: RefCounted
var _worlds: RefCounted


func _init(balance: RefCounted, worlds: RefCounted) -> void:
	_balance = balance
	_worlds = worlds


## 지금 든 편지를 맡긴 마을. 첫 편지는 지구의 국장님이, 그다음부터는 앞 편지를 받은 이웃이 맡긴다.
func giver(state: Dictionary) -> String:
	var mail: int = int(state["mail"])
	return Schema.EARTH if mail == 0 else str(_worlds.delivery(mail - 1).get("to", Schema.EARTH))


## 도움을 받을 수 있는 여행인지(맡은 편지의 받는 곳으로 가는지)
func covers(state: Dictionary, target: String) -> bool:
	var post: Dictionary = _worlds.delivery(int(state["mail"]))
	return not post.is_empty() and post["to"] == target


## 편지를 맡긴 마을에서 놀이 한 판을 했는지. 별을 하나도 못 땄어도 함께 논 것이다.
func played(state: Dictionary) -> bool:
	return int(Schema.bond_of(state, giver(state))["plays"]) > 0


## 놀이 말고 그 마을 이웃과 할 수 있는 일 [[일, 했는지], …]. 이름은 탐험 수첩의 칸과 같다. 아직 할 수 없는 일은 빠진다.
func ways(state: Dictionary) -> Array:
	var place := giver(state)
	var bond := Schema.bond_of(state, place)
	var out: Array = [["greet", bond["greeted"].size() > 1], ["dance", bond["danced"]], ["found", not bond["found"].is_empty()]]
	if bond["gazed"] or _balance.bond_level(int(bond["points"])) >= _balance.gaze_level():
		out.append(["sky", bond["gazed"]])
	if not _worlds.wish(place).is_empty():
		out.append(["wish", bond["gift"]])
	return out


func ready(state: Dictionary, target: String) -> bool:
	return covers(state, target) and played(state) and ways(state).any(func(way: Array) -> bool: return way[1])


## 연료는 모자란데 다른 일은 하지 않고 같은 마을에서 거듭 놀고 있는지. 그러면 국장님이 쪽지를 한 번 보낸다.
func stuck(state: Dictionary) -> bool:
	var place := giver(state)
	var post: Dictionary = _worlds.delivery(int(state["mail"]))
	if "neighbour" in state["slips"] or post.is_empty() or state["ship"]["body_id"] != place or post["to"] == _balance.emergency_body():
		return false
	if int(Schema.bond_of(state, place)["plays"]) < AGAIN or ready(state, post["to"]):
		return false
	return int(state["ship"]["fuel"]) < int(_balance.route(place, post["to"], str(state["hero"])).get("fuel", 0))
