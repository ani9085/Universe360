extends RefCounted
## 타이탄에서 하는 '달려서 날아오르기'의 규칙. 화면 없이 나는 사람 하나만 셈한다.
##
## 길이와 빠르기는 모두 진짜 크기(m, m/s)다. 커다란 날개옷(4.7 m²)을 입고 초속 6 m 로 달리면 타이탄에서는 몸이 뜬다는
## 레스터 대학교 학생들의 셈(2014)에서 LIFT 를 가져왔다. 뜬 다음의 활공은 놀이에 맞게 정한 값이다.
## 나루의 끝이 0 이고 호수 쪽이 +다.

const SHOW := 3.5
const PIER := 26.0                       ## 활주로 길이
const LIFT := 6.0                        ## 저절로 뜨는 빠르기
const FASTEST := 7.6
const KICK := 0.82                       ## 한 발에 빨라지는 만큼
const DRAG := 0.35
const CRUISE := 6.2
const CLIMB := 1.55                      ## 날갯짓으로 오르는 빠르기
const FALL := 0.95                       ## 활짝 펴고 가만히 있을 때 내려오는 빠르기
const TIRE := 0.19                       ## 날갯짓 1초에 줄어드는 힘
const TRIES := 3
const TARGETS := [[24.0, 34.0, 44.0], [28.0, 42.0, 54.0], [34.0, 48.0, 62.0]]
const INNER := 1.7                       ## 과녁 한가운데
const RAFT := 4.5                        ## 뗏목
const WIND := [[0.0, 0.0, 0.0], [0.0, 0.7, -0.7], [0.8, -0.8, 1.0]]      ## + 는 뒤에서 미는 바람

var tier := 0
var easy := false
var turn := 0
var target := 24.0
var wind := 0.0
var state := "run"                       ## run → air → down | short(뗏목 전 나루 끝에서 못 뜸)
var s := -PIER
var y := 0.0
var v := 0.0
var vy := 0.0
var power := 1.0
var _foot := ""


func setup(tier_: int, easy_: bool) -> RefCounted:
	tier = tier_
	easy = easy_
	return ready(0)


## reach: 몇 번째 거리의 뗏목인지. 적지 않으면 차례와 같다
func ready(turn_: int, reach: int = -1) -> RefCounted:
	turn = turn_
	target = TARGETS[tier][turn if reach < 0 else reach]
	wind = float(WIND[tier][turn]) * (0.6 if easy else 1.0)
	state = "run"
	s = -PIER
	y = 0.0
	v = 0.0
	vy = 0.0
	power = 1.0
	_foot = ""
	return self


## 한 발 내딛는다. 같은 발을 거푸 내디디면 빨라지지 않는다. 빨라졌으면 참
func step(foot: String) -> bool:
	if state != "run" or foot == _foot:
		return false
	_foot = foot
	v = minf(v + KICK * (1.3 if easy else 1.0), FASTEST)
	return true


## 시간을 보낸다. 돌려주는 값: 일어난 일 "up" | "down" | "short"
func advance(delta: float, flap: bool) -> Array:
	var told: Array = []
	match state:
		"run":
			v = maxf(v - v * DRAG * delta, 0.0)
			s += v * delta
			if v >= LIFT:
				state = "air"
				vy = 1.3
				told.append("up")
			elif s >= -0.3:
				s = -0.3
				v = 0.0
				state = "short"
				told.append("short")
		"air":
			_glide(delta, flap)
			if y <= 0.0 and vy < 0.0:
				y = 0.0
				if s < 1.0:
					vy = 1.0                    # 아직 나루 위다. 발을 한 번 더 구른다
				else:
					state = "down"
					told.append("down")
	return told


func _glide(delta: float, flap: bool) -> void:
	var beating := flap and power > 0.0
	if beating:
		power = maxf(power - TIRE * (0.8 if easy else 1.0) * delta, 0.0)
	vy = move_toward(vy, CLIMB if beating else -FALL, delta * (3.4 if beating else 1.9))
	v = move_toward(v, CRUISE * (0.93 if beating else 1.0), delta * 0.6)
	s += (v + wind) * delta
	y += vy * delta


## 이제부터 날갯짓을 하지 않으면 내려앉을 자리
func landing() -> float:
	return path()[-1].x


## 이제부터 날갯짓을 하지 않으면 지나갈 길(s, y). 0.2초마다 한 점, 마지막이 내려앉을 자리
func path() -> PackedVector2Array:
	var out := PackedVector2Array()
	var kept := [s, y, v, vy, power]
	for n: int in range(400):
		_glide(0.05, false)
		if y <= 0.0 and vy < 0.0 and s >= 1.0:
			break
		if n % 4 == 3:
			out.append(Vector2(s, y))
	out.append(Vector2(s, 0.0))
	s = kept[0]
	y = kept[1]
	v = kept[2]
	vy = kept[3]
	power = kept[4]
	return out


## 내려앉은 자리의 점수: 과녁 한가운데 2, 뗏목 위 1, 호수 -1
func judge() -> int:
	var gap := absf(s - target)
	return 2 if gap <= INNER * (1.3 if easy else 1.0) else (1 if gap <= RAFT else -1)


## 다음 뗏목의 거리. 쉬운 단계에서는 닿아야 멀어진다. 못 닿았는데 더 멀어지면 배울 틈이 없다.
static func reach_after(marks: Array, tier_: int) -> int:
	return marks.filter(func(mark: int) -> bool: return mark > 0).size() if tier_ == 0 else marks.size()


static func stars(marks: Array) -> int:
	var sum := 0
	for mark: int in marks:
		sum += maxi(mark, 0)
	return 3 if sum >= 5 else (2 if sum >= 3 else 1)
