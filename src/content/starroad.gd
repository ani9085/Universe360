extends RefCounted
## 별길 달리기의 규칙. 행성 위에 뜬 편지 봉투 길을 한 바퀴 달린다. 화면 없이 길과 달리는 사람만 셈한다.
##
## 길 좌표: s 착륙장에서 길을 따라간 거리(m), x 길 한가운데에서 오른쪽(m), y 길 위의 높이(m).
## 길은 씨앗으로만 짜므로 두 컴퓨터에서 똑같다. 저마다 제 집배원만 셈하고, 친구의 자리는 받아서 그린다.
## 뛰는 높이와 거리는 그 행성의 진짜 중력에서 온다. 너무 세거나 약하면 놀 수 있는 만큼으로 줄인다.

const LAP := TAU * 160.0                 ## 행성 한 바퀴
const START := 14.0
const FINISH := LAP - 16.0
const HALF := 7.0                        ## 온전한 길의 반 폭
const SPEED := 25.0
const STEER := 17.0
const JUMP := 21.0
const PULL := 46.0                       ## 지구에서 내려오는 빠르기의 변화(m/s²). 인형이 크므로 진짜보다 세다
const SOFT := 0.5                        ## 중력은 지구의 이만큼까지만 약해진다
const HARD := 1.25
const EARTH := 9.8
const GATES := 7                         ## 별문. 마지막이 결승문
const EDGE := 0.7                        ## 발끝이 이만큼 나가도 아직 길 위
const PLANK := 5.6                       ## 봉투 한 장의 길이
const COYOTE := 0.11                     ## 길을 벗어나고도 뛸 수 있는 시간
const EARLY := 0.14                      ## 내려앉기 조금 전에 눌러도 뛴다
const DROP := 0.85                       ## 떨어지는 시간
const LIFT := 0.95                       ## 거품이 길로 데려오는 시간
const LANE := 2.6                        ## 저마다의 줄. 왼쪽 사람은 왼쪽, 오른쪽 사람은 오른쪽
const SHOVE := 9.0                       ## 부딪혀 옆으로 밀리는 빠르기
const FAR := 34.0                        ## 둘이 할 때 이만큼 뒤처지면 거품이 앞으로 데려간다
const KINDS := ["gap", "half", "bar", "moon", "ferry", "boost"]

var tier := 0
var easy := false
var gravity := 1.0                       ## 놀이에서 쓰는 중력(지구 = 1)
var speed := SPEED
var air := 0.9                           ## 한 번 뛰어 떠 있는 시간
var leap := 22.0                         ## 그동안 나아가는 거리
var things: Array = []                   ## 길 위의 일들 [{kind, from, to, …}] 앞에서부터
var gates: Array = []                    ## 별문의 자리
var runners: Array = []
var time := 0.0


## real: 그 행성의 표면 중력(m/s²). 재어 보지 못한 곳은 0
func setup(seed: int, tier_: int, real: float, easy_: bool = false) -> RefCounted:
	tier = tier_
	easy = easy_
	gravity = clampf(real / EARTH, SOFT, HARD) if real > 0.0 else 1.0
	speed = SPEED * (0.84 if easy else 1.0)
	air = 2.0 * JUMP / (PULL * gravity)
	leap = speed * air
	gates = []
	for number: int in range(GATES):
		gates.append(lerpf(START, FINISH, (number + 1.0) / GATES))
	_lay(seed)
	runners = [_runner(-LANE), _runner(LANE)]
	time = 0.0
	return self


static func _runner(x: float) -> Dictionary:
	return {"s": START - 8.0, "x": x, "home": x, "y": 0.0, "vx": 0.0, "vy": 0.0, "state": "run", "left": 0.0, "boost": 0.0, "dizzy": 0.0, "off": 0.0, "wish": 0.0,
			"safe": START, "gate": 0, "falls": 0, "steer": 0.0, "done": -1.0, "from": Vector3.ZERO}


# ───────────────────────── 길 짜기 ─────────────────────────

func _lay(seed: int) -> void:
	var deal := RandomNumberGenerator.new()
	deal.seed = seed
	things = []
	var bag: Array = []
	var last := ""
	var from := START + 34.0                # 처음에는 달리기부터 익힌다
	for number: int in range(GATES):
		var stop: float = gates[number] - 12.0
		while true:
			if bag.is_empty():
				bag = _bag()
			var slot := deal.randi() % bag.size()
			if bag[slot] == last:
				slot = (slot + 1) % bag.size()
			var kind: String = bag[slot]
			var made := _make(kind, from, deal)
			if made["to"] + _rest(kind) > stop:
				break
			bag.remove_at(slot)
			last = kind
			things.append(made)
			from = made["to"] + _rest(kind) + deal.randf_range(0.0, 8.0)
		from = maxf(from, gates[number] + 14.0)


## 어려울수록 움직이는 것이 많이 섞인다. 첫 단계에는 배와 달이 한 번씩만 나온다.
func _bag() -> Array:
	return [["gap", "gap", "half", "bar", "boost", "gap", "moon", "ferry"], ["gap", "half", "bar", "moon", "ferry", "boost", "gap", "bar"], ["gap", "half", "bar", "moon", "ferry", "boost", "ferry", "moon", "bar", "gap"]][tier]


## 그 일이 끝나고 다시 달릴 채비를 할 거리
func _rest(kind: String) -> float:
	return (10.0 if kind == "boost" else 16.0) + speed * (0.42 - tier * 0.06)


func _make(kind: String, from: float, deal: RandomNumberGenerator) -> Dictionary:
	var side := 1.0 if deal.randf() < 0.5 else -1.0
	match kind:
		"gap":
			return {"kind": kind, "from": from, "to": from + leap * ([0.42, 0.50, 0.58][tier] + deal.randf_range(-0.04, 0.04))}
		"half":          # 반쪽 길. 한쪽으로 달리다가 반대쪽으로 건너간다
			var long := PLANK * (5 if tier == 0 else 4)
			return {"kind": kind, "from": from, "to": from + long * 2.0, "turn": from + long, "side": side}
		"bar":           # 빙글빙글 도는 밀대. 뛰어넘는다
			return {"kind": kind, "from": from, "to": from + 14.0, "at": from + 7.0, "spin": side * [0.9, 1.25, 1.6][tier], "phase": deal.randf() * TAU}
		"moon":          # 좌우로 오가는 작은 달. 비켜 간다
			return {"kind": kind, "from": from, "to": from + 8.0, "at": from + 4.0, "pace": [0.95, 1.3, 1.65][tier], "phase": deal.randf() * TAU}
		"ferry":         # 옆으로 움직이는 봉투
			return {"kind": kind, "from": from, "to": from + PLANK * 5.0, "pace": [0.75, 1.0, 1.3][tier], "phase": deal.randf() * TAU, "reach": [2.6, 3.4, 4.0][tier]}
	return {"kind": "boost", "from": from, "to": from + 9.0, "x": side * 2.6}


## 그 자리의 길: [왼쪽 끝, 오른쪽 끝]. 길이 없으면 빈 배열
func road(s: float, at: float) -> Array:
	var thing := thing_at(s)
	match thing.get("kind", ""):
		"gap":
			return []
		"half":
			var side: float = thing["side"] * (1.0 if s < thing["turn"] else -1.0)
			# 건너가는 한 장은 온전하다
			if absf(s - thing["turn"]) < PLANK * 0.5:
				return [-HALF, HALF]
			return [0.0, HALF] if side > 0.0 else [-HALF, 0.0]
		"ferry":
			var middle := ferry_x(thing, s, at)
			return [middle - FERRY, middle + FERRY]
	return [-HALF, HALF]


const FERRY := 4.4


## 움직이는 봉투의 한가운데. 이웃한 봉투끼리 물결처럼 조금씩 어긋난다.
static func ferry_x(thing: Dictionary, s: float, at: float) -> float:
	var number := floorf((s - float(thing["from"])) / PLANK)
	return sin(at * float(thing["pace"]) + float(thing["phase"]) + number * 0.35) * float(thing["reach"])


static func moon_x(thing: Dictionary, at: float) -> float:
	return sin(at * float(thing["pace"]) + float(thing["phase"])) * 8.5


static func bar_angle(thing: Dictionary, at: float) -> float:
	return float(thing["phase"]) + at * float(thing["spin"])


func thing_at(s: float) -> Dictionary:
	for thing: Dictionary in things:
		if s < thing["from"]:
			break
		if s <= thing["to"]:
			return thing
	return {}


## s 보다 앞에 있는 첫 일
func next_thing(s: float) -> Dictionary:
	for thing: Dictionary in things:
		if thing["to"] >= s:
			return thing
	return {}


# ───────────────────────── 달리기 ─────────────────────────

func advance(delta: float) -> void:
	time += delta


func want_jump(who: int) -> void:
	runners[who]["wish"] = EARLY


## 한 사람을 delta 만큼 달리게 한다. 돌려주는 값: 그동안 일어난 일들(jump land fall lift back hit boost gate finish)
func run(who: int, delta: float) -> Array:
	var one: Dictionary = runners[who]
	var told: Array = []
	# 떨어지거나 거품을 탄 동안에도 눌렀던 때는 멀어진다.
	var elapsed := minf(delta, one["left"]) if one["state"] == "lift" else delta
	one["wish"] = maxf(one["wish"] - elapsed, 0.0)
	match one["state"]:
		"run": _run(one, delta, told)
		"fall":
			one["left"] -= delta
			one["vy"] -= PULL * gravity * delta
			one["y"] += one["vy"] * delta
			one["s"] += speed * 0.35 * delta
			if one["left"] <= 0.0:
				_lift(one, one["safe"], told)
		"lift":
			one["left"] -= delta
			var t := smoothstep(0.0, 1.0, 1.0 - maxf(one["left"], 0.0) / LIFT)
			var from: Vector3 = one["from"]
			one["s"] = lerpf(from.x, one["safe"], t)
			one["x"] = lerpf(from.y, one["home"], t)
			one["y"] = lerpf(from.z, 0.0, t) + sin(t * PI) * 7.0
			if one["left"] <= 0.0:
				one.merge({"state": "run", "y": 0.0, "vy": 0.0, "vx": 0.0, "off": 0.0, "dizzy": 0.0, "boost": 0.0}, true)
				told.append("back")
				_take_jump(one, told)
		"done":
			one["s"] += speed * 0.5 * delta * clampf((LAP + 2.0 - one["s"]) / 10.0, 0.0, 1.0)
			one["vy"] -= PULL * gravity * delta
			one["y"] = maxf(one["y"] + one["vy"] * delta, 0.0)
			one["x"] = lerpf(one["x"], one["home"], minf(delta * 2.0, 1.0))
	return told


## 땅을 밟은 바로 그 장에서 한 번만 뛴다. 거품에서 내려올 때도 같다.
static func _take_jump(one: Dictionary, told: Array) -> void:
	if one["wish"] > 0.0 and one["y"] <= 0.0 and one["vy"] <= 0.0:
		one["vy"] = JUMP
		one["wish"] = 0.0
		one["off"] = 0.0
		told.append("jump")


func _run(one: Dictionary, delta: float, told: Array) -> void:
	var before: float = one["s"]
	one["boost"] = maxf(one["boost"] - delta, 0.0)
	one["dizzy"] = maxf(one["dizzy"] - delta, 0.0)
	var pace := speed * (1.45 if one["boost"] > 0.0 else 1.0) * (0.45 if one["dizzy"] > 0.0 else 1.0)
	one["s"] += pace * delta
	var flying: bool = one["y"] > 0.0 or one["vy"] > 0.0
	one["vx"] = lerpf(one["vx"], clampf(one["steer"], -1.0, 1.0) * STEER, 1.0 - exp(-delta * (4.0 if flying else 9.0)))
	one["x"] = clampf(one["x"] + one["vx"] * delta, -HALF - 3.0, HALF + 3.0)
	var lane := road(one["s"], time)
	var held: bool = not lane.is_empty() and one["x"] > lane[0] - EDGE and one["x"] < lane[1] + EDGE
	if flying:
		one["vy"] -= PULL * gravity * delta
		one["y"] += one["vy"] * delta
		if one["y"] <= 0.0:
			if held:
				one["y"] = 0.0
				one["vy"] = 0.0
				one["off"] = 0.0
				told.append("land")
			else:
				_fall(one, told)
				return
	elif not held:
		one["off"] += delta
		# 이 걸음 전에 뛸 수 있을 때 눌렀다면, 한 장 더 그리느라 늦어져도 뛰게 한다.
		if one["wish"] <= 0.0 and one["off"] > COYOTE * (1.6 if easy else 1.0):
			_fall(one, told)
			return
	else:
		one["off"] = 0.0
		# 떨어지면 이 자리로 돌아온다. 험한 곳 앞의 넉넉한 길만 적어 둔다.
		var next := next_thing(one["s"])
		if next.is_empty() or one["s"] < float(next["from"]) - 18.0:
			one["safe"] = one["s"]
	_take_jump(one, told)
	_touch(one, told)
	for number: int in range(one["gate"], GATES):
		if before < gates[number] and one["s"] >= gates[number]:
			one["gate"] = number + 1
			told.append("gate")
			if number == GATES - 1:
				one["done"] = time
				one["state"] = "done"
				told.append("finish")


## 밀대와 달에 부딪히거나 바람 봉투를 밟는다.
func _touch(one: Dictionary, told: Array) -> void:
	var thing := thing_at(one["s"])
	match thing.get("kind", ""):
		"boost":
			if one["y"] <= 0.2 and absf(one["x"] - float(thing["x"])) < 3.4 and one["boost"] < 0.8:
				one["boost"] = 1.2
				told.append("boost")
		"bar":
			if one["dizzy"] <= 0.0 and one["y"] < 2.0 and _bar_hits(thing, one):
				_knock(one, signf(one["x"]) if absf(one["x"]) > 0.5 else 1.0, told)
		"moon":
			var gap: float = one["x"] - moon_x(thing, time)
			if one["dizzy"] <= 0.0 and one["y"] < 5.2 and Vector2(gap, one["s"] - float(thing["at"])).length() < 3.7:
				_knock(one, signf(gap) if gap != 0.0 else 1.0, told)


func _bar_hits(thing: Dictionary, one: Dictionary) -> bool:
	var spot := Vector2(one["x"], one["s"] - float(thing["at"]))
	var along := Vector2.RIGHT.rotated(bar_angle(thing, time))
	return absf(spot.dot(along)) < 6.4 and absf(spot.cross(along)) < 1.3


## 비틀거리며 옆으로 밀린다. 한동안은 다시 부딪히지 않는다.
func _knock(one: Dictionary, way: float, told: Array) -> void:
	one["dizzy"] = 0.8
	one["boost"] = 0.0
	one["vx"] = way * STEER * 0.9
	told.append("hit")


func _fall(one: Dictionary, told: Array) -> void:
	one["state"] = "fall"
	one["left"] = DROP
	one["vy"] = minf(one["vy"], 0.0)
	one["falls"] += 1
	told.append("fall")


func _lift(one: Dictionary, to: float, told: Array) -> void:
	one["state"] = "lift"
	one["left"] = LIFT
	one["safe"] = to
	one["from"] = Vector3(one["s"], one["x"], one["y"])
	told.append("lift")


## 둘이 할 때 너무 뒤처지면 거품이 앞 친구 가까이로 데려간다. 데려갈 넉넉한 길이 있을 때만.
func keep_up(who: int, ahead: float) -> Array:
	var one: Dictionary = runners[who]
	var told: Array = []
	if one["state"] != "run" or ahead - one["s"] < FAR or one["y"] > 0.0:
		return told
	var to := calm_spot(minf(ahead - 9.0, FINISH - 6.0))       # 결승문은 제 발로 지난다
	if to > one["s"] + 6.0:
		_lift(one, to, told)
		for number: int in range(one["gate"], GATES):
			if gates[number] <= to:
				one["gate"] = number + 1
	return told


## s 나 그 뒤에서 가장 가까운 온전한 길
func calm_spot(s: float) -> float:
	for step: int in range(40):
		var at := s - step * 2.0
		var here := thing_at(at)
		var next := next_thing(at)
		if here.is_empty() and (next.is_empty() or at < float(next["from"]) - 10.0):
			return maxf(at, START)
	return START


## 둘이 바짝 붙으면 서로 살짝 밀린다. 똑같은 자리에 겹쳤으면 저마다 제 줄 쪽으로 갈라진다.
func bump(who: int, x: float, s: float, y: float) -> bool:
	var one: Dictionary = runners[who]
	if one["state"] != "run" or absf(s - one["s"]) > 2.6 or absf(x - one["x"]) > 2.9 or absf(y - one["y"]) > 4.0:
		return false
	var way := signf(one["home"]) if is_equal_approx(one["x"], x) else signf(one["x"] - x)
	if one["vx"] * way < SHOVE:
		one["vx"] = way * SHOVE
	return true


## 몸이 겹치지 않게 비켜 준다. 옆에 설 자리가 있으면 옆으로, 길이 좁으면 앞뒤로 벌어진다. reach: 두 사람의 몸통 반지름을 더한 값(m)
func part(who: int, x: float, s: float, y: float, reach: float, delta: float) -> bool:
	const QUICK := 13.0        # 옆으로 비켜 서는 빠르기(m/s)
	const SLOW := 9.0          # 뒤로 처지거나 앞서 나가는 빠르기(m/s)
	var one: Dictionary = runners[who]
	var along := absf(s - one["s"])
	if one["state"] not in ["run", "done"] or along >= reach or absf(y - one["y"]) > 4.0:
		return false
	var need := sqrt(reach * reach - along * along) - absf(one["x"] - x)
	if need <= 0.0:
		return false
	var lane := road(one["s"], time)
	var left: float = -HALF if lane.is_empty() else lane[0]
	var right: float = HALF if lane.is_empty() else lane[1]
	var way := signf(one["home"]) if absf(one["x"] - x) < 0.05 else signf(one["x"] - x)
	var room := right - x if way > 0.0 else x - left
	if room < reach * 0.8 and right - left - room > room:
		way = -way             # 그쪽은 길이 모자란다. 더 넓은 쪽으로 돌아 비킨다
		room = right - left - room
	var goal := clampf(one["x"] + way * minf(need, QUICK * delta), minf(left, one["x"]), maxf(right, one["x"]))
	one["x"] = goal
	if one["vx"] * way < 0.0:
		one["vx"] = 0.0
	if room < reach * 0.8 and not lane.is_empty() and one["state"] == "run":
		one["s"] += (SLOW if one["s"] > s else -SLOW) * delta
	return true


# ───────────────────────── 스스로 달리기 ─────────────────────────

## 이웃과 검사용 자동 달리기의 머리. 앞을 보고 옆으로 비키거나 뛸 때를 고른다. 돌려주는 값: 뛸까
func think(who: int) -> bool:
	var one: Dictionary = runners[who]
	if one["state"] != "run":
		one["steer"] = 0.0
		return false
	var s: float = one["s"]
	var pace := speed * (1.45 if one["boost"] > 0.0 else 1.0)
	var grounded: bool = one["y"] <= 0.0 and one["vy"] <= 0.0
	var next := next_thing(s)
	var goal := clampf(one["x"], -3.0, 3.0)
	var jump := false
	if not next.is_empty() and float(next["from"]) - s < 30.0 + pace * 0.4:
		match next["kind"]:
			"gap":
				goal = clampf(one["x"], -4.0, 4.0)
				jump = float(next["from"]) - s < pace * 0.07
			"half":
				var later := s + pace * 0.42
				var side: float = next["side"] * (1.0 if later < float(next["turn"]) else -1.0)
				goal = side * 3.2
			"bar":
				# 한가운데를 뛰어넘을 때 가장 높이 떠 있게 한다
				jump = float(next["at"]) - s < maxf(pace * air * 0.42, 6.0) and s < float(next["at"]) - 5.0
				goal = clampf(one["x"], -4.0, 4.0)
			"moon":
				var when := time + maxf(float(next["at"]) - s, 0.0) / pace
				goal = -4.6 * (signf(moon_x(next, when)) if moon_x(next, when) != 0.0 else 1.0)
				if s > float(next["at"]) + 3.0:
					goal = clampf(one["x"], -4.0, 4.0)
			"ferry":
				var soon := clampf(s + pace * 0.22, float(next["from"]), float(next["to"]))
				goal = ferry_x(next, soon, time + 0.22)
			"boost":
				goal = next["x"]
	var gap: float = goal - one["x"] - one["vx"] * 0.09
	one["steer"] = clampf(gap / 1.6, -1.0, 1.0)
	return jump and grounded
