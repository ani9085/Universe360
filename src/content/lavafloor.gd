extends RefCounted
## 이오에서 하는 '바닥은 용암'의 규칙. 화면 없이 돌판과 두 사람만 셈한다.
##
## 돌은 밟고 나서 조금 뒤에 가라앉고, 쉬었다가 다시 떠오른다. 이따금 용암의 식은 껍질이 서쪽(왼쪽)부터 차례로
## 뒤집히는데, 그때는 줄마다 단단한 돌 둘만 남는다. 진짜 이오의 로키 파테라에서 본 일에서 착안했다.
## 설탕은 언제나 SHOWN 개가 놓여 있고, 나오는 차례는 씨앗으로 정해져 두 컴퓨터에서 똑같다.
## 힘 모으기에서는 쌍둥이 설탕이 멀리 떨어진 두 돌에 놓이고, 둘이 저마다의 돌에 함께 서 있어야 집는다.

const COLS := 7
const ROWS := 5
const NEED := 8
const SHOWN := 2
const HOP := 0.34                        ## 옆 돌로 건너뛰는 시간
const HOLD := [2.6, 2.1, 1.6]            ## 밟고 나서 가라앉기까지
const REST := 2.8                        ## 가라앉아 있는 시간
const WAVE_FIRST := 8.0
const WAVE_GAP := 13.0
const WARN := [2.0, 1.7, 1.4]            ## 물결이 오기 전 흔들리는 시간
const SWEEP := 0.28                      ## 물결이 한 줄 옆으로 가는 시간
const SINKING := 0.6                     ## 빠졌을 때
const LIFTING := 1.1                     ## 비눗방울이 건져 올릴 때
const PAUSE := [1.05, 0.80, 0.58]        ## 이웃이 다음 돌을 고르는 데 걸리는 시간
const START := [Vector2i(1, 2), Vector2i(5, 2)]
const WAYS := {"left": Vector2i(-1, 0), "right": Vector2i(1, 0), "up": Vector2i(0, -1), "down": Vector2i(0, 1)}
const NEVER := 1.0e9
const PAIRS := 6                         ## 힘 모으기에서 집을 쌍둥이 설탕
const APART := 4                         ## 쌍둥이가 떨어져 있는 칸 수(적어도)

var tier := 0
var easy := false
var clock := 0.0
var sink: Array = []                     ## 돌마다 가라앉는 때
var back: Array = []                     ## 돌마다 다시 떠오르는 때
var steady: Array = []                   ## 이때까지는 밟아도 가라앉지 않는다(물결 때의 단단한 돌)
var runners: Array = []
var waves := 0
var sugar: Array = []                    ## 설탕이 나올 돌의 차례
var claims: Dictionary = {}              ## {설탕 번호: [왼쪽이 집은 때, 오른쪽이 집은 때]} 집지 않았으면 -1
var twins: Array = []                    ## 쌍둥이 설탕이 놓일 돌 [[왼쪽 자리의 돌, 오른쪽 자리의 돌], …]. 겨루기에서는 비어 있다
var joined := 0                          ## 지금까지 함께 집은 쌍둥이
var _luck := RandomNumberGenerator.new()


func setup(tier_: int, easy_: bool, seed_: int) -> RefCounted:
	tier = tier_
	easy = easy_
	_luck.seed = seed_
	clock = 0.0
	waves = 0
	claims = {}
	twins = []
	joined = 0
	sink = []
	back = []
	steady = []
	for _n: int in range(COLS * ROWS):
		sink.append(NEVER)
		back.append(NEVER)
		steady.append(0.0)
	sugar = []
	while sugar.size() < 80:
		var next := _luck.randi() % (COLS * ROWS)
		if next in sugar.slice(-7) or (sugar.size() < SHOWN and next in START.map(number)):
			continue
		sugar.append(next)
	runners = []
	for who: int in range(2):
		runners.append({"cell": START[who], "from": START[who], "state": "stand", "left": 0.0, "falls": 0, "want": Vector2i.ZERO})
		_touch(number(START[who]), 2.0)
	return self


## 힘 모으기로 바꾼다. 두 사람이 가야 할 길이를 서로 다르게 놓아, 먼저 닿은 쪽이 때를 기다리게 한다.
func pair_up() -> void:
	twins = []
	joined = 0
	var last: Array = [number(START[0]), number(START[1])]
	while twins.size() < PAIRS:
		var next: Array = [_luck.randi() % (COLS * ROWS), _luck.randi() % (COLS * ROWS)]
		var roads: Array = [steps_between(last[0], next[0]), steps_between(last[1], next[1])]
		if steps_between(next[0], next[1]) < APART or roads.min() < 2 or roads.max() > 6 or roads[0] == roads[1]:
			continue
		twins.append(next)
		last = next


static func steps_between(a: int, b: int) -> int:
	var gap := cell_of(a) - cell_of(b)
	return absi(gap.x) + absi(gap.y)


## who 가 제 쌍둥이 돌에 서 있는가
func on_twin(who: int) -> bool:
	return joined < twins.size() and runners[who]["state"] == "stand" and number(runners[who]["cell"]) == twins[joined][who] and solid(twins[joined][who])


static func number(cell: Vector2i) -> int:
	return cell.y * COLS + cell.x


static func cell_of(n: int) -> Vector2i:
	return Vector2i(n % COLS, n / COLS)


static func inside(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < COLS and cell.y >= 0 and cell.y < ROWS


func hold() -> float:
	return float(HOLD[tier]) * (1.4 if easy else 1.0)


func solid(n: int, at: float = -1.0) -> bool:
	var when := clock if at < 0.0 else at
	return when < sink[n] or when >= back[n]


func _touch(n: int, more: float = 0.0) -> void:
	if sink[n] >= NEVER:
		sink[n] = maxf(clock, steady[n]) + hold() + more
		back[n] = sink[n] + REST


# ── 설탕 ──

## 지금 놓여 있는 설탕의 번호들
func shown() -> Array:
	var out: Array = []
	var n := 0
	while out.size() < SHOWN and n < sugar.size():
		if not claims.has(n):
			out.append(n)
		n += 1
	return out


func claim(who: int, n: int, at: float) -> void:
	if n < 0 or n >= sugar.size():
		return
	if not claims.has(n):
		claims[n] = [-1.0, -1.0]
	if claims[n][who] < 0.0:
		claims[n][who] = at


## 먼저 집은 자리. 똑같으면 왼쪽
func owner_of(n: int) -> int:
	if not claims.has(n):
		return -1
	var pair: Array = claims[n]
	if pair[0] < 0.0 or pair[1] < 0.0:
		return 0 if pair[1] < 0.0 else 1
	return 0 if pair[0] <= pair[1] else 1


func score(who: int) -> int:
	return claims.keys().filter(func(n: int) -> bool: return owner_of(n) == who).size()


# ── 두 사람 ──

## 옆 돌로 뛴다. 공중에서 누른 것은 하나만 적어 두었다가 내려서 뛴다. 뛰었으면 참
func hop(who: int, way: Vector2i) -> bool:
	var one: Dictionary = runners[who]
	var there: Vector2i = one["cell"] + way
	if one["state"] == "hop" and one["left"] < HOP * 0.7:
		one["want"] = way
		return false
	if one["state"] != "stand" or not inside(there) or (easy and not solid(number(there), clock + HOP)):
		return false
	leap(who, there)
	return true


func leap(who: int, there: Vector2i) -> void:
	var one: Dictionary = runners[who]
	one["from"] = one["cell"]
	one["cell"] = there
	one["state"] = "hop"
	one["left"] = HOP
	one["want"] = Vector2i.ZERO


func drop(who: int) -> void:
	var one: Dictionary = runners[who]
	one["state"] = "sink"
	one["left"] = SINKING
	one["want"] = Vector2i.ZERO
	one["falls"] += 1


## 비눗방울이 건져서 there 에 내려놓는다.
func lift(who: int, there: Vector2i) -> void:
	var one: Dictionary = runners[who]
	one["from"] = one["cell"]
	one["cell"] = there
	one["state"] = "lift"
	one["left"] = LIFTING


## 가장 가까우면서 오래 떠 있을 돌
func haven(who: int) -> Vector2i:
	var here: Vector2i = runners[who]["cell"]
	var best := here
	var least := INF
	for n: int in range(COLS * ROWS):
		var cell := cell_of(n)
		var away := absi(cell.x - here.x) + absi(cell.y - here.y)
		var cost := float(away) + (0.0 if _lasts(n, clock + LIFTING, 1.5) else 100.0)
		if cost < least:
			least = cost
			best = cell
	return best


## 시간을 보낸다. own: 이 컴퓨터가 셈하는 자리인가 [왼쪽, 오른쪽]
## 돌려주는 값: 일어난 일 [["wave"], ["down", 돌], ["up", 돌], ["land"|"fall"|"lift"|"back"|"next", 자리], ["join", 몇 번째 쌍둥이], …]
func advance(delta: float, own: Array = [true, true]) -> Array:
	var told: Array = []
	var before := clock
	clock += delta
	if clock >= WAVE_FIRST + waves * WAVE_GAP:
		_wave()
		waves += 1
		told.append(["wave"])
	for n: int in range(COLS * ROWS):
		if sink[n] > before and sink[n] <= clock:
			told.append(["down", n])
		if back[n] <= clock:
			sink[n] = NEVER
			back[n] = NEVER
			told.append(["up", n])
	for who: int in range(2):
		var one: Dictionary = runners[who]
		one["left"] = maxf(one["left"] - delta, 0.0)
		var n := number(one["cell"])
		match one["state"]:
			"stand":
				if own[who] and not solid(n):
					told.append(["fall", who])
				elif solid(n):
					_touch(n)
			"hop":
				if one["left"] <= 0.0:
					one["state"] = "stand"
					if own[who] and not solid(n):
						told.append(["fall", who])
						continue
					_touch(n)
					told.append(["land", who])
					if own[who] and one["want"] != Vector2i.ZERO:
						told.append(["next", who])
			"sink":
				if one["left"] <= 0.0 and own[who]:
					told.append(["lift", who])
			"lift":
				if one["left"] <= 0.0:
					one["state"] = "stand"
					if solid(n):
						sink[n] = NEVER
						_touch(n, 0.8)
					told.append(["back", who])
	if on_twin(0) and on_twin(1):
		told.append(["join", joined])
		joined += 1
	return told


## 용암의 껍질이 왼쪽부터 뒤집힌다. 줄마다 단단한 돌 둘만 남는다.
func _wave() -> void:
	for col: int in range(COLS):
		var safe: Array = [[0, 2], [1, 3], [2, 4], [0, 3], [1, 4]][_luck.randi() % 5]
		var when: float = clock + float(WARN[tier]) * (1.3 if easy else 1.0) + col * SWEEP
		for row: int in range(ROWS):
			var n := number(Vector2i(col, row))
			if row in safe:
				if solid(n):
					sink[n] = NEVER
					back[n] = NEVER
				steady[n] = when + REST + 0.5
			elif solid(n):
				sink[n] = minf(sink[n], when)
				back[n] = sink[n] + REST


## 물결의 앞머리가 지나는 자리(돌 줄 단위, 왼쪽 못 가는 -1.6). since 는 흔들리기 시작하고 흐른 시간
func crest(since: float) -> float:
	var warn := float(WARN[tier]) * (1.3 if easy else 1.0)
	return lerpf(-1.6, -0.5, smoothstep(0.0, warn, since)) if since < warn else -0.5 + (since - warn) / SWEEP


func is_steady(n: int) -> bool:
	return clock < steady[n]


## 곧 가라앉을 돌이 흔들리는 정도 0~1
func shiver(n: int) -> float:
	return clampf(1.0 - (sink[n] - clock) / 1.3, 0.0, 1.0) if solid(n) and sink[n] < NEVER else 0.0


# ── 이웃의 생각 ──

func _lasts(n: int, from: float, long: float) -> bool:
	return solid(n, from) and (solid(n, from + long) or sink[n] >= NEVER)


## 다음에 뛸 쪽. 뛰지 않는 것이 나으면 ZERO
func think(who: int) -> Vector2i:
	var here: Vector2i = runners[who]["cell"]
	var goals: Array = shown().map(func(n: int) -> int: return sugar[n]) if twins.is_empty() else ([twins[joined][who]] if joined < twins.size() else [])
	var own := number(here)
	var doomed: bool = sink[own] - clock < 0.75
	var wave: bool = steady.any(func(until: float) -> bool: return clock < until - REST - 0.5)
	if wave:
		goals = range(COLS * ROWS).filter(func(n: int) -> bool: return is_steady(n))
		if is_steady(own) and solid(own):
			return Vector2i.ZERO
	var seen := {here: Vector2i.ZERO}
	var line: Array = [[here, 0]]
	while not line.is_empty():
		var step: Array = line.pop_front()
		var cell: Vector2i = step[0]
		if number(cell) in goals and cell != here:
			return seen[cell]
		for way: Vector2i in WAYS.values():
			var next: Vector2i = cell + way
			if not inside(next) or seen.has(next) or not _lasts(number(next), clock + HOP * (step[1] + 1), 0.55):
				continue
			seen[next] = way if cell == here else seen[cell]
			line.append([next, int(step[1]) + 1])
	if not doomed:
		return Vector2i.ZERO
	var best := Vector2i.ZERO
	var longest := -INF
	for way: Vector2i in WAYS.values():
		var next: Vector2i = here + way
		if inside(next) and solid(number(next), clock + HOP) and float(sink[number(next)]) > longest:
			longest = sink[number(next)]
			best = way
	return best


## 힘을 모아 다 집었을 때. 둘이 빠진 횟수를 더해 본다
static func stars_together(falls: int) -> int:
	return 3 if falls <= 3 else 2


static func stars(own: int, other: int, falls: int) -> int:
	if own < NEED or own < other:
		return 1
	return 3 if falls <= 1 or other <= NEED - 3 else 2
