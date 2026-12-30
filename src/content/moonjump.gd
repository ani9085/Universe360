extends RefCounted
## 달에서 하는 세 걸음 멀리뛰기의 규칙. 화면 없이 뛰는 사람 하나만 셈한다.
##
## 길이는 모두 진짜 크기(m)다. 인형은 진짜보다 SHOW 배 크게 서 있으므로, 화면은 이 길이에 SHOW 를 곱해 그린다.
## 구르는 때가 맞을수록 높고 빠르게 뛴다. 떠 있는 시간은 그 천체의 진짜 중력에서 나온다.
## 구름선이 0 이고 앞쪽이 +다. 일찍 구르면 그만큼 손해지만, 선을 밟아도 무효로 하지는 않는다.

const SHOW := 3.5
const RUN := 8.5                         ## 도움닫기 길이. 길면 뛰기 전에 지루하다
const TOP := 5.0                         ## 가장 빨리 달릴 때(m/s)
const GAIN := 4.0                        ## 빨라지는 정도(m/s²)
const HOPS := 3
const HIGH := 2.3                        ## 꼭 맞게 굴렀을 때 솟는 빠르기(m/s)
const LOW := 1.3                         ## 엇나갔을 때
const KEEP := Vector2(0.70, 0.97)        ## 구를 때마다 남는 앞으로 가는 빠르기의 몫
const EARLY := 0.85                      ## 땅에 닿기 전에 이만큼 안에 누른 것부터 센다
const HOLD := 0.34                       ## 닿고 나서 이만큼은 기다려 준다
const EARTH := 9.80665
const PERFECT := [0.10, 0.08, 0.065]
const REACH := [0.50, 0.42, 0.36]
const MARKS := [22.0, 30.0, 36.0]        ## 이웃의 기록(m). 셋 다 꼭 맞추면 41 m 를 간다

var tier := 0
var easy := false
var gravity := 1.624
var s := -RUN
var y := 0.0
var v := 0.0
var state := "set"                       ## set → run → air ⇄ crouch → slide → done
var hop := 0                             ## 지금까지 구른 횟수
var left := 0.0                          ## 그 상태로 있은 시간
var air := 0.0                           ## 이번 걸음에 떠 있는 시간
var hops: Array = []                     ## 걸음마다 {from, to, q, seconds}
var _vy := 0.0
var _from := 0.0
var _saved := -1.0                       ## 떠 있는 동안 미리 누른 것의 맞음새


func setup(tier_: int, easy_: bool, real_gravity: float) -> RefCounted:
	tier = tier_
	easy = easy_
	gravity = real_gravity
	return ready()


func ready() -> RefCounted:
	s = -RUN
	y = 0.0
	v = 0.0
	state = "set"
	hop = 0
	left = 0.0
	hops = []
	_saved = -1.0
	return self


func run() -> void:
	state = "run"
	left = 0.0


## 딱 맞은 때에서 gap 초 어긋났을 때의 맞음새 0~1
static func quality(gap: float, tier_: int, easy_: bool = false) -> float:
	var wide := 1.35 if easy_ else 1.0
	var best: float = PERFECT[tier_] * wide
	return clampf(1.0 - (absf(gap) - best) / (REACH[tier_] * wide - best), 0.0, 1.0)


## 구르기까지 남은 시간(초). 지나쳤으면 음수. 구를 일이 없으면 INF
func due_in() -> float:
	match state:
		"run":
			return -s / maxf(v, 0.8)
		"air":
			return air - left if hop < HOPS else INF
		"crouch":
			return -left
	return INF


## 눌렀다. 지금 굴러야 하면 맞음새를, 아직 떠 있으면(적어 두고) -1 을 돌려준다.
func press() -> float:
	var gap := due_in()
	match state:
		"run":
			if gap < EARLY:
				return quality(gap, tier, easy)
		"crouch":
			return quality(gap, tier, easy)
		"air":
			if gap < EARLY and _saved < 0.0:
				_saved = quality(gap, tier, easy)
	return -1.0


func pressed_early() -> bool:
	return _saved >= 0.0


## q 의 힘으로 at 에서 구른다.
func launch(q: float, at: float) -> void:
	s = at
	_from = at
	v = maxf(v, TOP * 0.35) * lerpf(KEEP.x, KEEP.y if hop > 0 else 1.0, q)
	_vy = lerpf(LOW, HIGH, q)
	air = 2.0 * _vy / gravity
	hops.append({"from": at, "to": at + v * air, "q": q, "seconds": air})
	hop += 1
	left = 0.0
	y = 0.0
	_saved = -1.0
	state = "air"


## 시간을 보낸다. own 이면 때를 놓쳤을 때 저절로 구른다. 돌려주는 값: 일어난 일 [["due", 맞음새] | ["land"] | ["end"]]
func step(delta: float, own: bool = true) -> Array:
	var told: Array = []
	left += delta
	match state:
		"run":
			v = minf(v + GAIN * delta, TOP)
			s += v * delta
			if own and s > v * 0.12:
				s = 0.0
				told.append(["due", 0.0])
			elif not own:
				s = minf(s, 0.0)
		"air":
			if left >= air:
				s = hops[-1]["to"]
				y = 0.0
				left -= air
				state = "crouch" if hop < HOPS else "slide"
				told.append(["land"])
				if own and hop < HOPS and _saved >= 0.0:
					told.append(["due", _saved])
			else:
				s = _from + v * left
				y = _vy * left - 0.5 * gravity * left * left
		"crouch":
			if own and left > HOLD:
				told.append(["due", 0.0])
		"slide":
			if left > 0.7:
				state = "done"
				told.append(["end"])
	return told


## 구름선에서 마지막에 내린 자리까지
func length() -> float:
	return maxf(hops[-1]["to"], 0.0) if hop > 0 else 0.0


## 처음 발을 뗀 곳에서 마지막에 내린 자리까지. 기록은 구름선부터 재지만, 지구와 견줄 때는 이 길이로 견준다.
func flown() -> float:
	return float(hops[-1]["to"]) - float(hops[0]["from"]) if hop > 0 else 0.0


## 같은 힘으로 지구에서 뛰었다면 날았을 길이. 앞으로 가는 빠르기는 같고 떠 있는 시간만 중력에 반비례해 줄어든다.
## 구름선부터 재면 선보다 일찍 뛴 사람에게 '지구였다면 0.0 m' 라고 하게 된다.
func on_earth() -> float:
	return flown() * gravity / EARTH


## 지구에서 똑같이 굴렀을 때의 걸음들 [{from, to, high}] 굴러 낸 힘은 같고 떠 있는 시간과 높이만 줄어든다.
func earth_hops() -> Array:
	var out: Array = []
	var at: float = hops[0]["from"] if hop > 0 else 0.0
	for one: Dictionary in hops:
		var far := (float(one["to"]) - float(one["from"])) * gravity / EARTH
		var up := gravity * float(one["seconds"]) * 0.5
		out.append({"from": at, "to": at + far, "high": up * up / (2.0 * EARTH)})
		at += far
	return out


## 걸음마다 가장 높이 뜬 높이(m)
func high_of(one: Dictionary) -> float:
	var up := gravity * float(one["seconds"]) * 0.5
	return up * up / (2.0 * gravity)


static func mark(tier_: int, easy_: bool = false) -> float:
	return MARKS[tier_] * (0.85 if easy_ else 1.0)


## 가장 멀리 뛴 기록으로 받는 별
static func stars(best: float, goal: float) -> int:
	return 3 if best >= goal else (2 if best >= goal * 0.75 else 1)
