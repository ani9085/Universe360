extends RefCounted
## 미란다의 절벽(베로나 루페스)에서 하는 '느린 낙하'의 규칙. 화면 없이 셈한다.
##
## 진짜 셈: 높이 20 km, 중력 0.077 m/s² → 바닥까지 약 12분, 닿을 때 시속 약 200 km. 놀이는 이 12분을 GAME 초로 줄여 보여 준다.
## 함께 떨어지는 것은 무엇이든 똑같이 빨라지므로, 떨어지는 사람에게는 편지도 이웃도 둥둥 떠 있는 것처럼 보인다.
## 그래서 자리(at)는 모두 '함께 떨어지는 틀'의 화면 좌표(x 오른쪽, y 위)로 셈하고, 절벽과 얼음 선반만 아래에서 위로 지나간다.

const HEIGHT := 20000.0
const GAME := 52.0
const FIELD := Vector2(19.0, 10.5)       ## 움직일 수 있는 반 너비, 반 높이
const PUSH := 25.0                       ## 훅 뿜어서 빨라지는 정도
const TOP := 13.0
const SLOW := 0.55
const REACH := 3.3                       ## 편지에 손이 닿는 거리
const SCROLL := Vector2(8.0, 62.0)       ## 절벽이 지나가는 빠르기(처음, 끝)
const BELOW := 34.0                      ## 선반이 나타나는 깊이
const NOTICE := 1.25                     ## 화면에 들어오기 전에 미리 알리는 시간
const LAST := 4.0                        ## 바닥이 보이고 나서 닿기까지
const TOUCH := -5.0                      ## 내려앉는 화면 높이
const BEST := 0.9                        ## 베개를 펼 가장 좋은 때(닿기 전 초)
const LETTERS := [14, 16, 18]
const DRIFT := [2.2, 2.9, 3.6]
const LEDGES := [4.6, 3.7, 3.0]          ## 선반 사이의 시간
const FINE := [0.32, 0.26, 0.20]
const GOOD := [0.75, 0.62, 0.52]

var tier := 0
var easy := false
var gravity := 0.0773
var t := 0.0
var at := Vector2(-6.0, 0.0)
var vel := Vector2.ZERO
var bag := Vector2(7.0, 2.0)             ## 편지가 새는 이웃의 가방
var letters: Array = []                  ## {at, vel, when, state: wait|float|got|lost}
var ledges: Array = []                   ## {x, wide, when, y, hit, done}
var hits := 0
var dizzy := 0.0
var pillow := -1.0                       ## 베개를 편 때의 맞음새 0~2. 아직이면 -1
var landed := false
var _luck := RandomNumberGenerator.new()


func setup(tier_: int, easy_: bool, real_gravity: float, seed_: int) -> RefCounted:
	tier = tier_
	easy = easy_
	gravity = real_gravity
	_luck.seed = seed_
	t = 0.0
	at = Vector2(-6.0, 0.0)
	vel = Vector2(1.5, 0.0)
	bag = Vector2(7.0, 2.0)
	hits = 0
	dizzy = 0.0
	pillow = -1.0
	landed = false
	letters = []
	var many: int = LETTERS[tier]
	for number: int in range(many):
		letters.append({"at": Vector2.ZERO, "vel": Vector2.ZERO, "state": "wait", "when": 0.6 + number * (GAME - LAST - 7.0) / many})
	ledges = []
	var when := 7.0
	while when < GAME - LAST - 1.5:
		var wide := _luck.randf_range(9.0, 13.0 + tier * 2.0) * (0.85 if easy else 1.0)
		ledges.append({"x": _luck.randf_range(-FIELD.x + 2.0, FIELD.x - 2.0), "wide": wide, "when": when, "y": -INF, "hit": false, "done": false})
		when += float(LEDGES[tier]) * (1.35 if easy else 1.0) * _luck.randf_range(0.8, 1.2)
	return self


# ── 진짜 셈 ──

## 진짜로 걸리는 시간(초)
func real_time() -> float:
	return sqrt(2.0 * HEIGHT / gravity)


func share() -> float:
	return clampf(t / GAME, 0.0, 1.0)


## 남은 높이(m)
func height() -> float:
	return HEIGHT * (1.0 - share() * share())


## 지금 빠르기(시속 km)
func speed() -> float:
	return gravity * real_time() * share() * 3.6


## 절벽이 화면을 지나가는 빠르기
func scroll() -> float:
	return lerpf(SCROLL.x, SCROLL.y, share())


func ground_in() -> float:
	return GAME - t


# ── 놀이 ──

## 시간을 보낸다. way: 뿜는 쪽. 돌려주는 값: 일어난 일 [["letter", n] | ["leak", n] | ["lost", n] | ["bump", n] | ["down"]]
func advance(delta: float, way: Vector2) -> Array:
	var told: Array = []
	if landed:
		return told
	t += delta
	dizzy = maxf(dizzy - delta, 0.0)
	var push := way.limit_length(1.0) if dizzy <= 0.0 and pillow < 0.0 else Vector2.ZERO
	vel += push * PUSH * delta
	vel -= vel * minf(SLOW * delta, 1.0)
	vel = vel.limit_length(TOP)
	at += vel * delta
	# 바닥이 다가오면 둘 다 화면 아래쪽 같은 높이로 내려와 나란히 내려앉는다
	if ground_in() < LAST:
		var pull := 1.0 - exp(-delta * 1.7)
		at.y = lerpf(at.y, TOUCH, pull)
		vel.y *= 1.0 - pull
	for axis: int in range(2):
		if absf(at[axis]) > FIELD[axis]:
			at[axis] = clampf(at[axis], -FIELD[axis], FIELD[axis])
			vel[axis] *= -0.25
	_move_bag(delta)
	for number: int in range(letters.size()):
		var one: Dictionary = letters[number]
		if one["state"] == "wait" and t >= one["when"]:
			one["state"] = "float"
			one["at"] = bag
			var out := Vector2.from_angle(_luck.randf() * TAU)
			# 화면 가장자리에 붙은 가방에서는 안쪽으로 흘러나온다
			if bag.dot(out) > 0.0 and bag.length() > 6.0:
				out = -out
			one["vel"] = Vector2(out.x, out.y * 0.6) * float(DRIFT[tier]) * _luck.randf_range(0.75, 1.25) * (0.75 if easy else 1.0)
			told.append(["leak", number])
		elif one["state"] == "float":
			# 가방에서 톡 튀어나왔다가 천천히 흘러간다. 막 나온 것은 아직 잡히지 않는다
			var age: float = t - one["when"]
			one["at"] += one["vel"] * delta * (1.0 + 3.4 * exp(-age * 2.4))
			if (one["at"] as Vector2).distance_to(at) < REACH and age > 0.8 and dizzy <= 0.0:
				one["state"] = "got"
				told.append(["letter", number])
			elif absf(one["at"].x) > FIELD.x + 5.0 or absf(one["at"].y) > FIELD.y + 5.0:
				one["state"] = "lost"
				told.append(["lost", number])
	for number: int in range(ledges.size()):
		var ledge: Dictionary = ledges[number]
		if ledge["done"] or t < ledge["when"]:
			continue
		if ledge["y"] == -INF:
			ledge["y"] = -BELOW - scroll() * NOTICE
		ledge["y"] += scroll() * delta
		if ledge["y"] > BELOW:
			ledge["done"] = true
		elif not ledge["hit"] and absf(ledge["y"] - (at.y - 1.5)) < 1.6 + scroll() * delta and absf(ledge["x"] - at.x) < ledge["wide"] * 0.5 + 1.3:
			ledge["hit"] = true
			hits += 1
			dizzy = 0.8
			vel = Vector2(signf(at.x - ledge["x"]) * 9.0, 7.0)
			told.append(["bump", number])
	if t >= GAME:
		landed = true
		if pillow < 0.0:
			pillow = 0.0
		told.append(["down"])
	return told


func _move_bag(delta: float) -> void:
	var goal := Vector2(9.0 * sin(t * 0.31 + 1.2), 4.5 * sin(t * 0.47 + 0.6))
	for ledge: Dictionary in ledges:
		if not ledge["done"] and ledge["y"] > -BELOW - scroll() * NOTICE and ledge["y"] < 6.0 and absf(ledge["x"] - bag.x) < ledge["wide"] * 0.5 + 4.0:
			goal.x = ledge["x"] + (ledge["wide"] * 0.5 + 6.0) * (1.0 if ledge["x"] < 0.0 else -1.0)
	# 바짝 붙으면 슬그머니 비켜난다
	var gap := bag - at
	if gap.length() < 11.0:
		var out := gap.normalized() if gap.length() > 0.1 else Vector2.RIGHT
		# 가장자리에 몰렸으면 돌아서 빠져나간다
		if absf(at.x + out.x * 11.0) > FIELD.x and absf(at.y + out.y * 11.0) > FIELD.y:
			out = out.rotated(0.9)
		goal = goal.lerp(at + out * 12.0, 0.75)
	goal = goal.clamp(-FIELD * 0.94, FIELD * 0.94)
	if ground_in() < LAST:
		goal.y = TOUCH
	bag = bag.lerp(goal, 1.0 - exp(-delta * 2.2))


## 베개를 편다. 돌려주는 값: 2 딱 맞음, 1 괜찮음, 0 너무 이르거나 늦음, -1 아직 펼 수 없음
func puff() -> int:
	if pillow >= 0.0 or landed or ground_in() > LAST:
		return -1
	var gap := absf(ground_in() - BEST) / (1.3 if easy else 1.0)
	pillow = 2.0 if gap <= FINE[tier] else (1.0 if gap <= GOOD[tier] else 0.0)
	return int(pillow)


func got() -> int:
	return letters.filter(func(one: Dictionary) -> bool: return one["state"] == "got").size()


func stars() -> int:
	var part := float(got()) / letters.size()
	var ease_ := 0.08 if easy else 0.0
	if part >= 0.65 - ease_ and pillow >= 1.0 and hits <= 2:
		return 3
	return 2 if part >= 0.4 - ease_ else 1


# ── 스스로 해 보기 ──

func think() -> Vector2:
	for ledge: Dictionary in ledges:
		if ledge["done"] or ledge["hit"] or ledge["y"] == -INF or ledge["y"] > at.y + 1.0:
			continue
		var near: float = ledge["wide"] * 0.5 + 3.2
		var off: float = at.x - ledge["x"]
		if absf(off) < near:
			var side := signf(off) if off != 0.0 else 1.0
			if absf(ledge["x"] + side * near) > FIELD.x:
				side = -side
			return Vector2(side, 0.0)
	var best := Vector2.ZERO
	var least := INF
	for one: Dictionary in letters:
		if one["state"] != "float":
			continue
		var goal: Vector2 = one["at"] + one["vel"] * 0.6
		if goal.distance_to(at) < least and absf(goal.x) < FIELD.x + 2.0:
			least = goal.distance_to(at)
			best = goal
	if least == INF:
		best = -bag * 0.4
	var want := (best - at) * 1.6 - vel
	return want.limit_length(6.0) / 6.0
