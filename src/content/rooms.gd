extends RefCounted
## 들어갈 수 있는 방의 생김새. 방은 바깥과 따로 있어서 집의 크기와 상관없이 정한다. 길이는 사람 키를 2로 본 단위이고, 자리는 STEP(0.25)씩 센 정수다.
##   box  네모난 방. 왼쪽 벽 · 뒷벽 · 오른쪽 벽     round  둥근 벽을 두른 방(천장은 둥글게 덮인다)     tent  천이 양쪽으로 비스듬히 내려오는 천막. 뒷벽만 있다
## 앞은 +Z 이고 앞벽은 인형 집처럼 떼어 놓았다. 사람은 앞 가운데로 드나든다.
## 벽의 자리는 벽을 펼친 띠 위의 수다. 뒷벽 가운데가 0, 왼쪽이 음수.

const Goods := preload("res://src/content/goods.gd")
const STEP := Goods.STEP
const ARC := 1.80                    ## 둥근 방에서 벽에 걸 수 있는 곳(뒤에서부터 좌우로, 라디안)

const SHELLS := {
	"house": {"shape": "box", "x": 6.5, "z": 4.5, "high": 5.6, "wall": 5.6},
	"tent": {"shape": "tent", "x": 5.25, "z": 4.25, "high": 6.0, "wall": 6.0, "low": 0.7},
	"igloo": {"shape": "round", "x": 5.25, "z": 5.25, "high": 5.4, "wall": 2.75},
	"lighthouse": {"shape": "round", "x": 4.75, "z": 4.75, "high": 6.6, "wall": 5.6},
}
## 꾸미는 집이 아니라 이야기가 있는 방들. 들어갈 수만 있다
const HALLS := {
	"hall": {"shape": "box", "x": 8.5, "z": 4.75, "high": 5.8, "wall": 5.8},
	"tall": {"shape": "box", "x": 5.75, "z": 4.75, "high": 8.2, "wall": 8.2},
}
## 처음 들어갔을 때의 벽과 바닥 [잉크, 포장지], 그리고 놓여 있는 것 [도안, 자리, 돌림]
const FIRST := {
	"house": {"wall": [16, 0], "floor": [20, 9], "items": [["rug", {}, [0, 1], 0], ["table", {"parts": [1, 1, 0]}, [0, 0], 0], ["chair", {}, [-9, 0], 2], ["chair", {}, [9, 0], 6], ["lamp", {}, [-22, -14], 0], ["window", {}, [0, 13], 0]]},
	"tent": {"wall": [2, 1], "floor": [17, 0], "items": [["rug", {"parts": [0, 2, 0]}, [0, 1], 0], ["cushion", {}, [-8, 0], 0], ["cushion", {}, [8, 0], 0], ["lamp", {"parts": [5, 3, 0]}, [0, -9], 0]]},
	"igloo": {"wall": [12, 0], "floor": [1, 10], "items": [["rug", {"parts": [1, 1, 2]}, [0, 0], 0], ["stove", {}, [0, -14], 0], ["cushion", {}, [-7, 0], 0], ["cushion", {}, [7, 0], 0]]},
	"lighthouse": {"wall": [1, 0], "floor": [21, 9], "items": [["rug", {"parts": [1, 1, 2]}, [0, 0], 0], ["table", {"parts": [1, 1, 0]}, [0, -4], 0], ["chair", {}, [0, 4], 4], ["window", {"parts": [1, 0, 0]}, [0, 17], 0]]},
}


static func has(kind: Variant) -> bool:
	return kind is String and SHELLS.has(kind)


static func shell(kind: String) -> Dictionary:
	return SHELLS[kind] if SHELLS.has(kind) else HALLS[kind]


## 첫 물건의 도안
static func first_design(row: Array) -> Dictionary:
	var made := Goods.fresh(row[0])
	made.merge(row[1].duplicate(true), true)
	return made


## 집에 처음 들어갈 때 놓여 있는 것과 같은 도안인가. 내가 만든 것이 아니다
static func is_first(design: Dictionary) -> bool:
	return FIRST.values().any(func(plan: Dictionary) -> bool: return plan["items"].any(func(row: Array) -> bool: return Goods.key_of(first_design(row)) == Goods.key_of(design)))


# ── 모양 ──

## 바닥 안인가. 옆벽과 뒷벽에서 room 만큼 떨어져서
static func on_floor(shell_: Dictionary, spot: Vector2, room: float = 0.0) -> bool:
	if shell_["shape"] == "round":
		return spot.length() <= shell_["x"] - room + 0.001
	return absf(spot.x) <= shell_["x"] - room + 0.001 and spot.y >= -shell_["z"] + room - 0.001 and spot.y <= shell_["z"] + 0.001


## 그 자리의 천장 높이
static func ceiling(shell_: Dictionary, spot: Vector2) -> float:
	match str(shell_["shape"]):
		"round":
			var far := clampf(spot.length() / shell_["x"], 0.0, 1.0)
			return shell_["wall"] + (shell_["high"] - shell_["wall"]) * sqrt(1.0 - far * far)
		"tent":
			return lerpf(shell_["high"], shell_["low"], clampf(absf(spot.x) / shell_["x"], 0.0, 1.0))
	return shell_["high"]


## 사람이 드나드는 앞 가운데. 비워 둔다
static func doorway(shell_: Dictionary) -> Rect2:
	return Rect2(-1.0, shell_["z"] - 1.75, 2.0, 1.75)


## 벽을 펼친 띠의 토막들 [[처음, 끝], …]. 한 물건은 한 토막 안에 든다
static func strips(shell_: Dictionary) -> Array:
	var x: float = shell_["x"]
	var z: float = shell_["z"]
	match str(shell_["shape"]):
		"round": return [[-x * ARC, x * ARC]]
		"tent": return [[-x, x]]
	return [[-x - z * 2.0, -x], [-x, x], [x, x + z * 2.0]]


## 띠 위의 자리 → [바닥에서의 자리, 방 안쪽을 보는 방향]. wide 는 거는 것의 폭(둥근 벽에서 뒤가 파고들지 않게 그만큼 띄운다)
static func wall_spot(shell_: Dictionary, along: float, wide: float = 0.0) -> Array:
	var x: float = shell_["x"]
	var z: float = shell_["z"]
	if shell_["shape"] == "round":
		var turn := along / x
		var way := Vector2(sin(turn), -cos(turn))
		return [way * sqrt(maxf(x * x - wide * wide * 0.25, 0.01)), -way]
	if along < -x:
		return [Vector2(-x, -z + (-x - along)), Vector2.RIGHT]
	if along > x:
		return [Vector2(x, -z + (along - x)), Vector2.LEFT]
	return [Vector2(along, -z), Vector2.DOWN]


## 띠 위의 그 자리에서 벽이 닿는 높이
static func wall_top(shell_: Dictionary, along: float) -> float:
	return ceiling(shell_, Vector2(along, 0)) if shell_["shape"] == "tent" else float(shell_["wall"])
