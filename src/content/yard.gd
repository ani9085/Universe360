extends RefCounted
## 마당 놀이 다섯의 규칙: 제기차기, 비석치기, 투호, 널뛰기, 그네뛰기. 화면 없이 셈만 한다.
##
## 길이는 진짜 크기(m)이고, 떨어지는 것은 모두 그 천체의 진짜 중력을 따른다.
## 중력이 아주 약하거나 센 곳에서는 기다리다 지치거나 눈 깜짝할 사이에 끝나므로, 시간을 빠르거나 느리게 보여 주고(pace) 화면에 그렇게 적는다.

const EARTH := 9.80665
const LIST: Array = ["jegi", "bisa", "tuho", "neol", "geune"]
## 놀이 보따리에 든 마당 놀이 여덟. 셋은 목성, 천왕성, 명왕성의 이웃이 이미 배워 간 놀이다.
const BUNDLE: Array = ["jegi", "tops", "gonggi", "ddakji", "bisa", "tuho", "neol", "geune"]


## 높이 h 까지 솟았다가 되돌아오는 데 걸리는 시간(초)
static func air_time(high: float, g: float) -> float:
	return 2.0 * sqrt(2.0 * high / g)


## 진짜로 seconds 걸리는 일을 least~most 초 안에 보여 주려면 시간을 몇 배로 돌려야 하는가. 1이면 진짜 빠르기
static func pace(seconds: float, least: float, most: float) -> float:
	return seconds / clampf(seconds, least, most)


## 딱 맞은 때에서 off 초 어긋났을 때의 맞음새 0~1. best 안이면 1, wide 를 넘으면 0
static func quality(off: float, best: float, wide: float) -> float:
	return clampf(1.0 - (absf(off) - best) / maxf(wide - best, 0.001), 0.0, 1.0)


# ───────────────────────── 제기차기 ─────────────────────────

## 땅강아지(한 발로 차고 딛기) → 어지자지(두 발 번갈아) → 헐랭이(발을 땅에 대지 않고 빠르게). 놓치면 그 판이 끝난다.
class Jegi:
	const ROUNDS := 3
	const CAP := 10                          ## 한 판에 세는 데까지
	const HIGH := [1.15, 1.05, 0.62]         ## 차올리는 높이(m)
	const LEAST := [0.86, 0.86, 0.60]        ## 떠 있는 시간은 이 사이로 찬다(약한 별에서는 살살, 센 별에서는 세게)
	const MOST := [1.95, 1.95, 1.25]
	const WIDE := [0.23, 0.19, 0.16]         ## 이만큼 어긋나면 놓친다(초)
	const BEST := [0.085, 0.07, 0.055]
	const GOALS := [15, 19, 23]
	const HAND := 0.2                        ## 손에서 던져 올리는 때. 떠 있는 시간 가운데 이만큼 지난 높이에서 놓는다
	const WARM := 3                          ## 이만큼도 못 차고 떨어뜨리면 그 판에서 한 번은 다시 한다

	var tier := 0
	var easy := false
	var g := 9.80665
	var round_ := 0
	var count := 0
	var state := "hold"                      ## hold(손에 들고 있다) → air ⇄ → down
	var left := 0.0
	var air := 1.0
	var side := 0                            ## 떨어질 쪽의 발. 0 왼쪽(화면에서) 1 오른쪽
	var x := 0.0                             ## 떨어질 자리(m, 몸 가운데에서)
	var from := 0.0
	var spared := false

	func setup(tier_: int, easy_: bool, g_: float) -> RefCounted:
		tier = tier_
		easy = easy_
		g = g_
		return self

	func start(number: int, again: bool = false) -> void:
		round_ = number
		count = 0
		state = "hold"
		left = 0.0
		side = 1
		x = 0.0
		from = 0.0
		if not again:
			spared = false

	func next_air() -> float:
		var natural := 2.0 * sqrt(2.0 * float(HIGH[round_]) / g)
		var out := clampf(natural, LEAST[round_], MOST[round_])
		if round_ == 2:
			out *= pow(0.965, count)           # 헐랭이는 점점 빨라진다
		return out * (1.12 if easy else 1.0)

	## 이번에 솟는 높이(m)
	func high() -> float:
		return g * air * air / 8.0

	func wide() -> float:
		return WIDE[tier] * (1.4 if easy else 1.0)

	func best() -> float:
		return BEST[tier] * (1.4 if easy else 1.0)

	## 발에 닿기까지 남은 시간(초). 지나쳤으면 음수
	func due_in() -> float:
		return air - left if state == "air" else INF

	## 처음 손에서 살짝 던져 올린다. 올라갔다 내려오는 동안 발을 준비할 틈이 있다.
	func toss() -> void:
		state = "air"
		air = next_air()
		left = air * HAND

	## 눌렀다. 너무 이르면 -1(세지 않는다), 아니면 맞음새 0~1. 0이면 헛발
	func press(foot: int) -> float:
		var off := due_in()
		if off == INF or off > wide() * 1.8:
			return -1.0
		if foot != side:
			return 0.0
		var on := best()
		return clampf(1.0 - (absf(off) - on) / (wide() - on), 0.0, 1.0)

	## q 로 찼다. to 는 다음에 떨어질 자리
	func kick(q: float, to: float) -> void:
		if q <= 0.0:
			drop()
			return
		count += 1
		from = x
		x = to
		left = 0.0
		air = next_air()
		if round_ == 1:
			side = 1 - side
		if count >= CAP:
			state = "done"

	func drop() -> void:
		state = "down"
		left = 0.0

	## 한 판이 끝나지 않고 다시 할 수 있는가(몸풀기)
	func spare() -> bool:
		return state == "down" and count < WARM and not spared

	## 내가 맡지 않은 자리는 소식이 올 때까지 발끝에서 기다린다. 땅에 떨어졌으면 true
	func step(delta: float, mine: bool = true) -> bool:
		left += delta
		if state == "air" and left > air + wide():
			if mine:
				return true
			left = air
		return false

	## 지금 높이(m, 발에서). 떨어진 다음에는 음수로 내려간다
	func y() -> float:
		return 0.5 * g * left * (air - left)

	static func goal(tier_: int, easy_: bool) -> int:
		return roundi(float(GOALS[tier_]) * (0.8 if easy_ else 1.0))


# ───────────────────────── 비석치기 ─────────────────────────

## 던져서 맞히기 한 번, 몸에 얹고 가서 떨어뜨려 맞히기 다섯 번. 얹은 돌은 거꾸로 선 막대처럼 기운 쪽으로 점점 더 기운다.
class Bisa:
	const PARTS := ["throw", "foot", "knee", "belly", "shoulder", "head"]
	const SWING := [0.42, 0.36, 0.31]        ## 던질 때 이만큼 빗나가도 맞는다(-1~1 가운데)
	const LEAN := [2.0, 2.3, 2.6, 3.0, 3.5]  ## 부위마다 기우는 빠르기
	const PUSH := 8.0
	const CALM := 3.6                        ## 흔들림이 잦아드는 빠르기. 작으면 한 번 누른 힘이 오래 남아, 손이 느린 사람은 되밀다가 떨어뜨린다
	const FAR := 4.4                         ## 금에서 비석까지(m)
	const WALK := 0.92                       ## 걷는 빠르기(m/s)
	const NEAR := [0.46, 0.38, 0.32]         ## 이만큼 가까이에서 떨어뜨리면 맞는다(m)

	var tier := 0
	var easy := false
	var g := 9.80665
	var at := 0
	var state := "ready"                     ## ready → aim(던지기) | carry(얹고 가기) → fly → hit | miss
	var left := 0.0
	var lean := 0.0                          ## 기울기 -1~1. 넘으면 떨어진다
	var turn := 0.0
	var gone := 0.0                          ## 걸어온 거리
	var gust := 0.0

	func setup(tier_: int, easy_: bool, g_: float) -> RefCounted:
		tier = tier_
		easy = easy_
		g = g_
		return self

	func start(number: int, tilt: float) -> void:
		at = number
		left = 0.0
		lean = tilt
		turn = 0.0
		gone = 0.0
		state = "aim" if number == 0 else "carry"

	## 던질 때 팔이 흔들리는 자리 -1~1. 0이 비석 쪽
	func swing() -> float:
		return sin(left * (1.9 if easy else 2.3) + 1.2)

	func to_go() -> float:
		return FAR - gone

	func near() -> float:
		return NEAR[tier] * (1.35 if easy else 1.0)

	## 누른 순간 맞는가
	func let_go() -> bool:
		if state == "aim":
			return absf(swing()) <= SWING[tier] * (1.3 if easy else 1.0)
		return absf(to_go()) <= near()

	## push -1 왼쪽, 1 오른쪽. 돌려주는 값: "" | "fall"(돌이 몸에서 떨어졌다) | "past"(지나쳤다)
	func step(delta: float, push: float) -> String:
		left += delta
		if state != "carry":
			return ""
		var weight := clampf(sqrt(g / 9.80665), 0.55, 1.35)      # 약한 별에서는 천천히 기운다
		var pull: float = LEAN[at - 1] * [0.85, 1.0, 1.2][tier] * (0.72 if easy else 1.0) * weight
		turn += (lean * pull * 1.7 + push * PUSH * weight + gust * 1.5) * delta
		turn *= exp(-delta * CALM)
		lean += turn * delta * 0.62
		gone += WALK * delta
		if absf(lean) >= 1.0:
			return "fall"
		if to_go() < -near() - 0.12:
			return "past"
		return ""

	static func stars(down: int) -> int:
		return 3 if down >= 5 else (2 if down >= 3 else 1)


# ───────────────────────── 투호 ─────────────────────────

## 힘을 모아 던진 화살은 포물선을 그린다. 항아리 입에 들어가면 한 점, 목에 달린 귀에 걸리면 두 점.
class Tuho:
	const HAND := 1.15                       ## 놓는 높이(m)
	const MOUTH := 1.05                      ## 항아리 입의 높이
	const RISE := 0.90                       ## 던지는 각(라디안)
	const HOLE := 0.105                      ## 입의 반지름
	const EAR := 0.186                       ## 가운데에서 귀까지
	const EAR_HOLE := 0.045
	const KIND := [0.085, 0.055, 0.030]      ## 봐주는 폭
	const SPOTS := [2.2, 2.2, 2.7, 2.7, 1.8, 3.1, 2.4, 2.9]
	const DUO_SPOTS := [2.2, 2.7, 1.9, 3.1, 2.5]
	const GOALS := [5, 6, 7]
	const CHARGE := 2.1                      ## 힘이 가득 차는 데 걸리는 시간

	## d m 떨어진 입에 꼭 맞게 넣는 빠르기
	static func speed_for(d: float, g: float) -> float:
		return sqrt(g * d * d / (2.0 * pow(cos(RISE), 2.0) * (d * tan(RISE) + HAND - MOUTH)))

	static func speed_of(power: float, g: float) -> float:
		return lerpf(speed_for(1.3, g), speed_for(3.7, g), clampf(power, 0.0, 1.0))

	static func power_for(d: float, g: float) -> float:
		return inverse_lerp(speed_for(1.3, g), speed_for(3.7, g), speed_for(d, g))

	## 입 높이까지 내려오는 데 걸리는 시간
	static func flight(speed: float, g: float) -> float:
		var up := speed * sin(RISE)
		return (up + sqrt(maxf(up * up + 2.0 * g * (HAND - MOUTH), 0.0))) / g

	static func reach(speed: float, g: float) -> float:
		return speed * cos(RISE) * flight(speed, g)

	## off: 입 가운데에서 벗어난 거리(m, +면 너무 멀리). 돌려주는 값 {points, spot} spot 은 화살이 꽂힐 자리
	static func judge(off: float, tier_: int, easy_: bool) -> Dictionary:
		var kind: float = KIND[tier_] * (1.35 if easy_ else 1.0)
		for sign_: float in [-1.0, 1.0]:
			# 귀는 좁다. 거의 꼭 맞아야 걸린다
			if absf(off - sign_ * EAR) <= EAR_HOLE * 0.55:
				return {"points": 2, "spot": sign_ * EAR}
		if absf(off) <= HOLE + kind:
			return {"points": 1, "spot": clampf(off, -HOLE * 0.6, HOLE * 0.6)}
		return {"points": 0, "spot": off}


# ───────────────────────── 널뛰기 ─────────────────────────

## 내려앉으며 구른 힘이 맞은편을 띄운다. 둘이 번갈아 받아 주며 점점 높이 오른다.
class Neol:
	const START := 0.42                      ## 지구에서라면 이만큼 뜨는 힘(m)
	const TOP := 1.75
	const GAIN := 0.17
	const LOSS := 0.70
	const MARKS := [0.75, 1.10, 1.45]        ## 등불이 달린 높이(지구에서의 높이로)
	const MOST_TIMES := 8.0                  ## 지구에서보다 이만큼까지만 높이 뛴다. 그보다 약한 별에서는 힘을 빼고 살살 구른다
	const HOPS := 9                          ## 한 사람이 구르는 횟수
	const WIDE := [0.30, 0.25, 0.21]
	const BEST := [0.09, 0.075, 0.06]
	const LEAST := 0.95
	const MOST := 1.75

	var tier := 0
	var easy := false
	var g := 9.80665
	var power := START
	var who := 1                             ## 지금 떠 있는 자리. 0 왼쪽, 1 오른쪽
	var left := 0.0                          ## 보여 주는 시간으로 떠 있은 지(초)
	var saved := -1.0                        ## 이번에 구를 맞음새. 아직이면 음수
	var turns := 0                           ## 누군가 내려앉아 맞은편을 띄운 횟수
	var given: Array = [0.0, 0.0]            ## 자리마다 지금까지 보탠 맞음새의 합
	var state := "air"                       ## air → sink(내려앉았는데 아직 구르지 않았다) → air …

	func setup(tier_: int, easy_: bool, g_: float) -> RefCounted:
		tier = tier_
		easy = easy_
		g = g_
		return self

	func over() -> bool:
		return turns >= HOPS * 2

	static func high_of(power_: float, g_: float) -> float:
		return power_ * minf(9.80665 / g_, MOST_TIMES)

	func high() -> float:
		return high_of(power, g)

	func real() -> float:
		return 2.0 * sqrt(2.0 * high() / g)

	## 그만큼 구른 힘이면 지구에서는 얼마나 뜨는가(m)
	func on_earth() -> float:
		return high() * g / 9.80665

	func shown() -> float:
		return clampf(real(), LEAST, MOST)

	func due_in() -> float:
		return shown() - left if state == "air" else -left

	## 떠 있는 사람의 높이(m)
	func height() -> float:
		if state != "air":
			return 0.0
		var t := clampf(left / shown(), 0.0, 1.0)
		return high() * 4.0 * t * (1.0 - t)

	func wide() -> float:
		return WIDE[tier] * (1.4 if easy else 1.0)

	func best() -> float:
		return BEST[tier] * (1.4 if easy else 1.0)

	## seat 이 굴렀다. 떠 있는 사람이 아니거나 너무 이르면 -1, 아니면 맞음새 0~1
	func press(seat: int) -> float:
		var off := due_in()
		if who != seat or saved >= 0.0 or off > wide() * 1.5:
			return -1.0
		return clampf(1.0 - (absf(off) - best()) / (wide() - best()), 0.0, 1.0)

	func take(q: float) -> void:
		saved = clampf(q, 0.0, 1.0)

	## 돌려주는 값: "" | "land"(내려앉아 맞은편을 띄웠다) | "late"(때를 놓쳤다. take(0) 을 불러 준다)
	func step(delta: float) -> String:
		left += delta
		if state == "air" and left >= shown():
			state = "sink"
			left -= shown()
		if state != "sink":
			return ""
		if saved >= 0.0:
			_send(saved)
			return "land"
		return "late" if left > wide() else ""

	func _send(q: float) -> void:
		given[who] += q
		power = clampf(lerpf(power * LOSS, power + GAIN, q), START * 0.8, TOP)
		who = 1 - who
		turns += 1
		left = 0.0
		saved = -1.0
		state = "air"

	static func mark(number: int, tier_: int, easy_: bool) -> float:
		return MARKS[number] * [0.92, 1.0, 1.08][tier_] * (0.86 if easy_ else 1.0)


# ───────────────────────── 그네뛰기 ─────────────────────────

## 양 끝에서 웅크렸다가 맨 아래를 지날 때 일어서면 몸의 무게가 줄 쪽으로 올라가며 그네가 더 크게 흔들린다.
class Geune:
	const ROPE := 4.35                       ## 줄의 길이(m)
	const START := 0.26
	const TOP := 1.50                        ## 줄이 거의 눕는 데까지. 끝까지 잇달아 맞춰야 닿는다
	const GAIN := 0.115
	const DRAG := 0.030
	const WIDE := [0.42, 0.35, 0.29]
	const BEST := [0.13, 0.11, 0.09]
	const CROUCH := 0.22                     ## 적어도 이만큼은 웅크려야 구른 것으로 친다(초)
	const MARKS := [0.62, 0.90, 1.14]        ## 방울이 달린 각
	const SWINGS := 26                       ## 한쪽 끝에서 한쪽 끝까지를 한 번으로 세어
	const LEAST := 3.3
	const MOST := 4.4

	var tier := 0
	var easy := false
	var g := 9.80665
	var wide := START                        ## 흔들리는 폭(라디안)
	var phase := 0.0                         ## sin(phase) 가 1이면 맨 앞, -1이면 맨 뒤
	var swings := 0
	var held := -1.0                         ## 웅크린 지(초). 서 있으면 -1
	var pumped := -1                         ## 마지막으로 구른 때의 swings
	var top := 0.0                           ## 앞으로 가장 멀리 간 각

	func setup(tier_: int, easy_: bool, g_: float) -> RefCounted:
		tier = tier_
		easy = easy_
		g = g_
		phase = -PI * 0.5
		return self

	## 진짜로 한 번 갔다 오는 데 걸리는 시간. 흔들리는 폭과 거의 상관없이 줄의 길이와 중력으로 정해진다
	static func period_of(g_: float) -> float:
		return TAU * sqrt(ROPE / g_)

	func shown() -> float:
		return clampf(period_of(g), LEAST, MOST) * (1.1 if easy else 1.0)

	func angle() -> float:
		return wide * sin(phase)

	## 맨 아래를 지나기까지 남은 시간(초). 막 지났으면 음수
	func due_in() -> float:
		var part := fposmod(phase + PI * 0.5, PI) - PI * 0.5      # -π/2~π/2, 0이 맨 아래
		return -part / TAU * shown()

	func crouch() -> void:
		if held < 0.0:
			held = 0.0

	## 일어섰다. 돌려주는 값: 맞음새 0~1, 너무 짧게 웅크렸으면 -1
	func stand() -> float:
		var long := held
		held = -1.0
		if long < CROUCH or pumped == swings:
			return -1.0
		pumped = swings
		var ease_ := 1.35 if easy else 1.0
		var q := clampf(1.0 - (absf(due_in()) - BEST[tier] * ease_) / ((WIDE[tier] - BEST[tier]) * ease_), 0.0, 1.0)
		wide = minf(wide + GAIN * q, TOP)
		return q

	## 돌려주는 값: "" | "front"(맨 앞에 닿았다) | "back"
	func step(delta: float) -> String:
		if held >= 0.0:
			held += delta
		var before := floori((phase + PI * 0.5) / PI)
		phase += delta * TAU / shown()
		var after := floori((phase + PI * 0.5) / PI)
		if after == before:
			return ""
		swings += 1
		wide = maxf(wide - DRAG * (0.5 + wide), 0.18)
		if posmod(after, 2) == 1:
			top = maxf(top, wide)
			return "front"
		return "back"

	## 그 각에서 발판이 맨 아래보다 얼마나 높은가(m)
	static func high_at(angle_: float) -> float:
		return ROPE * (1.0 - cos(angle_))

	static func mark(number: int, tier_: int, easy_: bool) -> float:
		return MARKS[number] * [0.94, 1.0, 1.04][tier_] * (0.9 if easy_ else 1.0)
