extends RefCounted
## 윷놀이 규칙. 화면 없이 말을 옮기고 잡고 업는 일만 한다.
##
## 자리 번호: 0 참먹이(나는 곳), 1~5 오른쪽 변(5 = 모), 6~10 윗변(10 = 뒷모), 11~15 왼쪽 변(15 = 찌모), 16~19 아랫변,
## 20~21 모에서 가운데로, 22 방(가운데), 23~24 방에서 찌모로, 25~26 뒷모에서 방으로, 27~28 방에서 참먹이로. 모두 스물아홉.
## 말이 지나온 자리를 차례로 적어 두므로(길), 뒷도는 길을 한 칸 되짚는다.

const POINTS := 29
const CENTER := 22
const HOME := -1                          ## 아직 나가지 않은 말
const DONE := 99                          ## 난 말
const MARKS := {-1: "뒷도", 1: "도", 2: "개", 3: "걸", 4: "윷", 5: "모"}
const FLAT_CHANCE := 0.56                 ## 가락 하나가 배를 위로 보일 확률
const CARE: Array = [0.3, 0.7, 1.0]       ## 이웃이 수를 꼼꼼히 셈하는 정도(어려움 단계)
const ROUTE_A: Array = [5, 20, 21, 22, 23, 24, 15]        ## 모에서 꺾은 길
const ROUTE_B: Array = [10, 25, 26, 22, 27, 28, 0]        ## 뒷모에서 꺾은 길


## 판에 말을 놓기 전 모습. sides: 두 편, pieces: 한 편의 말 수
static func fresh(pieces: int) -> Array:
	var out: Array = []
	for _side: int in range(2):
		var own: Array = []
		for _piece: int in range(pieces):
			own.append([])
		out.append(own)
	return out


## 말의 지금 자리. 길이 비면 아직 안 나간 말.
static func spot(path: Array) -> int:
	return HOME if path.is_empty() else int(path[-1])


## 던진 네 가락(true = 배가 위로) → 이름의 값. 첫 가락에 뒷도 표시가 있다.
static func value_of(sticks: Array) -> int:
	var flat := sticks.count(true)
	if flat == 1 and sticks[0]:
		return -1
	return 5 if flat == 0 else flat


## 네 가락을 던진다. aimed: 바늘을 노란 칸에 맞췄으면 두 번 던져 나은 쪽을 고른 만큼 잘 나온다.
static func toss(roll: Callable, aimed: bool) -> Array:
	var best: Array = range(4).map(func(_stick: int) -> bool: return roll.call() < FLAT_CHANCE)
	if aimed:
		var other: Array = range(4).map(func(_stick: int) -> bool: return roll.call() < FLAT_CHANCE)
		if value_of(other) > value_of(best):
			return other
	return best


static func again(value: int) -> bool:
	return value >= 4


## 한 칸 앞. start: 이번에 출발한 자리(모퉁이에 딱 섰을 때만 지름길로 꺾는다)
static func _step(path: Array, start: int) -> int:
	var here := spot(path)
	if here == HOME:
		return 1
	if here == 0:
		return DONE
	if here == 5 and start == 5:
		return 20
	if here == 10 and start == 10:
		return 25
	if here == CENTER:
		# 방에 딱 섰으면 곧장 나는 길로. 모에서 와서 지나칠 때는 찌모 쪽으로 곧게 간다.
		return 27 if start == CENTER or 26 in path else 23
	for route: Array in [ROUTE_A, ROUTE_B]:
		var at := route.find(here)
		if at > 0 and at < route.size() - 1:
			return route[at + 1]
	return 0 if here == 19 else here + 1


## 말을 value 만큼 옮긴 다음의 길. 난 말은 [DONE]. 움직일 수 없으면 빈 배열과 같은 길을 돌려준다.
static func moved(path: Array, value: int) -> Array:
	var out := path.duplicate()
	if value < 0:
		if out.size() > 1:
			out.pop_back()
		elif out.size() == 1:
			out = [0]
		return out
	var start := spot(path)
	for _count: int in range(value):
		var next := _step(out, start)
		if next == DONE:
			return [DONE]
		out.append(next)
	return out


static func is_done(path: Array) -> bool:
	return spot(path) == DONE


static func won(board: Array, side: int) -> bool:
	return board[side].all(func(path: Array) -> bool: return is_done(path))


## 이 값으로 옮길 수 있는 말의 번호들. 업힌 말은 앞 번호 하나만 고른다.
static func movable(board: Array, side: int, value: int) -> Array:
	var out: Array = []
	var seen: Array = []
	for index: int in range(board[side].size()):
		var here := spot(board[side][index])
		if here == DONE or here in seen or (value < 0 and here == HOME):
			continue
		seen.append(here)
		out.append(index)
	return out


## 한 수를 둔다. 돌려주는 값: {board, moved: 함께 간 말, caught: 잡힌 말 수, stacked: 업었는가, done: 난 말 수, path: 지나간 자리}
static func play(board: Array, side: int, index: int, value: int) -> Dictionary:
	var next := board.duplicate(true)
	var here := spot(board[side][index])
	var group: Array = [index]
	if here != HOME:
		group = []
		for other: int in range(board[side].size()):
			if spot(board[side][other]) == here:
				group.append(other)
	var before: Array = board[side][index]
	var after := moved(before, value)
	var there := spot(after)
	for other: int in group:
		next[side][other] = after.duplicate()
	var caught := 0
	var stacked := false
	if there != DONE and there != HOME:
		for other: int in range(next[1 - side].size()):
			if spot(next[1 - side][other]) == there:
				next[1 - side][other] = []
				caught += 1
		for other: int in range(next[side].size()):
			if other not in group and spot(next[side][other]) == there:
				stacked = true
	var walked: Array = []
	if value < 0:
		walked = [there]
	else:
		var trail := before.duplicate()
		for _count: int in range(value):
			var step := _step(trail, here)
			walked.append(step)
			if step == DONE:
				break
			trail.append(step)
	return {"board": next, "moved": group, "caught": caught, "stacked": stacked, "done": group.size() if there == DONE else 0, "path": walked}


## 나기까지 남은 칸(지름길을 생각한 값). 이웃이 수를 고를 때 쓴다.
static func left(path: Array) -> int:
	var here := spot(path)
	if here == DONE:
		return 0
	if here == HOME:
		return 21
	var trail := path.duplicate()
	var count := 0
	var start := here
	while spot(trail) != DONE and count < 40:
		var next := _step(trail, start)
		count += 1
		if next == DONE:
			break
		trail.append(next)
		start = -5
	return count


## 이웃의 셈: 둘 수 있는 수 가운데 가장 나은 것. care 0 = 아무렇게나, 1 = 꼼꼼하게. roll 은 0..1 의 값을 주는 함수.
static func choose(board: Array, side: int, values: Array, care: float, roll: Callable) -> Array:
	var best: Array = []
	var most := -INF
	for slot: int in range(values.size()):
		for index: int in movable(board, side, values[slot]):
			var made := play(board, side, index, values[slot])
			var worth: float = _worth(made["board"], side) + made["caught"] * 9.0 + made["done"] * 6.0 + (2.0 if made["stacked"] else 0.0)
			worth = worth * care + roll.call() * 14.0 * (1.0 - care)
			if worth > most:
				most = worth
				best = [slot, index]
	return best


static func _worth(board: Array, side: int) -> float:
	var sum := 0.0
	for path: Array in board[side]:
		sum -= left(path) * 0.8
		var here := spot(path)
		if here in [HOME, DONE]:
			continue
		# 바로 뒤에 상대가 있으면 불안하다
		for other: Array in board[1 - side]:
			var gap := left(other) - left(path)
			if gap >= 1 and gap <= 3 and spot(other) != DONE:
				sum -= 1.6
	return sum
