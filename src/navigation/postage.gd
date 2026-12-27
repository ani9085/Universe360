extends RefCounted
## 우체국의 우표 도움. 맡은 편지를 전하러 가는데 연료가 모자라면, 모자란 만큼은 우체국이 낸다.
## 다만 지금 있는 마을에서 놀이 한 판을 하고 다른 일도 하나 했을 때만이다. 같은 놀이를 되풀이하지 않고도 이야기를 끝까지 따라갈 수 있게 하고,
## 놀이 말고 이웃과 하는 다른 일에도 까닭이 생기게 하는 규칙이다. 편지와 상관없는 여행에는 없다. 저장하는 값은 없고 상태에서 바로 셈한다.

const Schema := preload("res://src/contracts/schema.gd")

var _balance: RefCounted
var _worlds: RefCounted


func _init(balance: RefCounted, worlds: RefCounted) -> void:
	_balance = balance
	_worlds = worlds


## 지금 있는 곳에서 이 목적지로 가는 데 도움을 받을 수 있는 여행인지(맡은 편지의 받는 곳이고, 이웃이 사는 곳에서 떠나는지)
func covers(state: Dictionary, target: String) -> bool:
	var post: Dictionary = _worlds.delivery(int(state["mail"]))
	return not post.is_empty() and post["to"] == target and _worlds.has_world(str(state["ship"]["body_id"]))


## 이 마을에서 놀이 한 판을 했는지. 별을 하나도 못 땄어도 함께 논 것이다.
func played(state: Dictionary) -> bool:
	return int(Schema.bond_of(state, state["ship"]["body_id"])["plays"]) > 0


## 놀이 말고 이웃과 할 수 있는 일 [[일, 했는지], …]. 이름은 탐험 수첩의 칸과 같다. 아직 할 수 없는 일은 빠진다.
func ways(state: Dictionary) -> Array:
	var place: String = state["ship"]["body_id"]
	var bond := Schema.bond_of(state, place)
	var out: Array = [["greet", bond["greeted"].size() > 1], ["dance", bond["danced"]], ["found", not bond["found"].is_empty()]]
	if bond["gazed"] or _balance.bond_level(int(bond["points"])) >= _balance.gaze_level():
		out.append(["sky", bond["gazed"]])
	if not _worlds.wish(place).is_empty():
		out.append(["wish", bond["gift"]])
	return out


func ready(state: Dictionary, target: String) -> bool:
	return covers(state, target) and played(state) and ways(state).any(func(way: Array) -> bool: return way[1])
