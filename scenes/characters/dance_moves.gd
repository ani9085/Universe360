extends RefCounted
## 춤의 몸짓. 박(b)을 받아 그 순간의 자세를 셈한다. 춤의 이름과 이야기는 src/content/dances.gd 에 있다.
## 태양계와 별나라의 춤은 그곳의 과학에서 따왔다: 금성은 거꾸로 돌고, 펄서는 똑딱거리고, 북극성은 제자리를 지킨다.
## 팔다리가 없는 이웃도 있으므로 몸통만으로도 무슨 춤인지 보이게 한다.

class Pose:
	var lift := 0.0              ## 땅에서 뜬 높이
	var side := 0.0              ## 옆으로(제 왼쪽·오른쪽)
	var ahead := 0.0             ## 앞뒤로
	var yaw := 0.0               ## 제자리에서 돈 만큼
	var roll := 0.0              ## 옆으로 기운 만큼
	var pitch := 0.0             ## 앞뒤로 기운 만큼
	var twist := 0.0             ## 기운 채로 제 허리를 축으로 돈 만큼
	var tall := 0.0              ## 늘어난 만큼(-는 납작)
	var size := 1.0
	var out_r := 0.0             ## 팔을 옆으로 든 각도. 1.5 수평, 2.8 머리 위
	var out_l := 0.0
	var fwd_r := 0.0             ## 팔을 앞으로 든 각도
	var fwd_l := 0.0
	var leg_r := 0.0
	var leg_l := 0.0
	var head := Vector3.ZERO     ## 고개(끄덕, 돌리기, 갸웃)

	func reset() -> void:
		lift = 0.0
		side = 0.0
		ahead = 0.0
		yaw = 0.0
		roll = 0.0
		pitch = 0.0
		twist = 0.0
		tall = 0.0
		size = 1.0
		out_r = 0.0
		out_l = 0.0
		fwd_r = 0.0
		fwd_l = 0.0
		leg_r = 0.0
		leg_l = 0.0
		head = Vector3.ZERO

	func out(right: float, left: float) -> void:
		out_r = right
		out_l = left

	func fwd(right: float, left: float) -> void:
		fwd_r = right
		fwd_l = left

	func kick(right: float, left: float) -> void:
		leg_r = right
		leg_l = left


## 뚝뚝 끊어 옮긴다: 박이 바뀔 때 quick 만큼의 시간 동안만 움직이고 멈춘다. 돌려주는 값은 0, 1, 2, … 사이의 이음
static func snap(b: float, quick: float = 0.3) -> float:
	return floorf(b) + smoothstep(0.0, quick, fposmod(b, 1.0)) - 1.0


## 두 자세를 번갈아. -1 과 1 사이
static func flip(b: float, quick: float = 0.3) -> float:
	var step := snap(b, quick)
	var low := floorf(step)
	var from := 1.0 if posmod(int(low), 2) == 0 else -1.0
	return lerpf(from, -from, step - low)


static func strike(id: String, b: float, p: Pose) -> void:
	p.reset()
	var swing := sin(PI * b)                  # 두 박에 한 번 왔다 갔다
	var slow := sin(PI * b * 0.5)             # 네 박에 한 번
	var slow_c := cos(PI * b * 0.5)
	var bounce := absf(swing)                 # 박마다 통통
	match id:
		"sol.earth":
			# 하루에 한 바퀴. 네 박에 한 번 돈다
			p.yaw = TAU * b / 4.0
			p.lift = bounce * 0.10
			p.out(1.45 + 0.25 * swing, 1.45 - 0.25 * swing)
			p.kick(swing * 0.45, -swing * 0.45)
		"sol.earth.moon":
			# 두 박 동안 둥실 떠 있다가 절구를 찧듯 내려온다
			var t := fposmod(b, 2.0) / 2.0
			p.lift = 3.4 * t * (1.0 - t)
			var pound := smoothstep(0.55, 0.95, t)
			p.out(0.25, 0.25)
			p.fwd(lerpf(2.7, 0.7, pound), lerpf(2.7, 0.7, pound))
			p.pitch = lerpf(0.10, -0.22, pound)
			p.tall = 0.08 - 0.22 * maxf(smoothstep(0.9, 1.0, t), 1.0 - smoothstep(0.0, 0.12, t))
			p.kick(0.3, -0.3)
		"sol.mars":
			# 네 박을 걷고 한 박을 더 논다
			var m := fposmod(b, 5.0)
			if m < 4.0:
				p.kick(swing * 0.9, -swing * 0.9)
				p.fwd(-swing * 1.3, swing * 1.3)
				p.lift = bounce * 0.12
				p.roll = swing * 0.10
			else:
				var extra := sin((m - 4.0) * PI)
				p.lift = extra * 0.45
				p.out(2.6 * extra, 2.6 * extra)
				p.head = Vector3(0, 0, 0.35 * extra)
				p.kick(0.5 * extra, -0.5 * extra)
		"sol.venus":
			# 모두와 반대쪽으로, 아주 느리게
			p.yaw = -TAU * b / 8.0
			p.out(2.5 + 0.2 * slow, 1.1 - 0.2 * slow)
			p.roll = 0.13 * slow
			p.lift = bounce * 0.05
			p.kick(-maxf(swing, 0.0) * 0.6, -maxf(-swing, 0.0) * 0.6)
		"sol.mercury":
			# 긴긴 밤에 웅크렸다가 긴긴 낮에 기지개
			var day := 0.5 - 0.5 * cos(TAU * b / 8.0)
			p.tall = lerpf(-0.26, 0.20, day)
			p.pitch = lerpf(-0.42, 0.10, day)
			p.out(lerpf(0.1, 2.35, day), lerpf(0.1, 2.35, day))
			p.head = Vector3(lerpf(-0.3, 0.25, day), 0, 0)
			p.side = 0.05 * swing * day
		"sol.jupiter":
			# 세 박 동안 팽이처럼 돌고 한 박 멈춘다
			var j := fposmod(b, 4.0)
			var turned := smoothstep(0.0, 3.0, j)
			p.yaw = TAU * 3.0 * turned
			var busy := sin(turned * PI)
			p.tall = 0.10 * busy
			p.lift = 0.12 * busy + (0.30 * sin((j - 3.0) * PI) if j > 3.0 else 0.0)
			p.out(2.75 if j < 3.0 else 1.6, 2.75 if j < 3.0 else 1.6)
			p.kick(0.7 * busy, 0.0)
		"sol.saturn":
			# 고리를 돌리듯 허리를 돌린다
			p.side = 0.13 * cos(PI * b)
			p.ahead = 0.13 * swing
			p.roll = -0.20 * cos(PI * b)
			p.pitch = 0.16 * swing
			p.out(1.55 + 0.30 * slow, 1.55 - 0.30 * slow)
			p.head = Vector3(0, 0, 0.18 * cos(PI * b))
		"sol.uranus":
			# 98도쯤 누워서 데굴데굴
			p.roll = deg_to_rad(98.0)
			p.twist = TAU * b / 4.0
			p.lift = 0.56
			p.side = 0.55 * slow + 0.7
			p.out(0.5, 0.5)
			p.kick(0.25 * swing, -0.25 * swing)
		"sol.neptune":
			# 소리보다 빠른 바람에 이리저리
			var gust := sin(b * TAU * 1.5) * 0.05
			p.roll = 0.40 * slow + gust
			p.side = -0.35 * slow
			p.yaw = 0.55 * sin(PI * b / 4.0)
			p.lift = 0.10 + 0.10 * absf(slow)
			p.out(1.6 + 0.5 * slow + gust * 4.0, 1.6 - 0.5 * slow - gust * 4.0)
			p.kick(0.4 * slow + gust * 3.0, 0.4 * slow - gust * 3.0)
		"sol.jupiter.io":
			# 땅이 부풀었다 가라앉는다
			p.tall = 0.30 * slow
			p.out(1.4 + 1.3 * slow, 1.4 + 1.3 * slow)
			p.head = Vector3(0.22 * slow, 0, 0)
			p.lift = 0.04 * bounce
		"sol.jupiter.europa":
			# 얼음 밑의 바다가 팔에서 팔로 흐른다
			p.side = 0.25 * slow
			p.roll = 0.22 * slow_c
			p.pitch = 0.10 * swing
			p.out(1.5 + 0.7 * slow, 1.5 + 0.7 * sin(PI * b * 0.5 - 1.9))
			p.head = Vector3(0, 0, 0.25 * sin(PI * b * 0.5 - 0.9))
		"sol.saturn.titan":
			# 두 팔을 퍼덕여 떠올랐다가 네 박 만에 내려앉는다
			var up := sin(fposmod(b, 4.0) / 4.0 * PI)
			p.lift = 1.05 * up + 0.05 * sin(TAU * b)
			p.out(1.45 + 0.95 * sin(TAU * b), 1.45 + 0.95 * sin(TAU * b))
			p.kick(0.35 + 0.2 * swing, 0.35 - 0.2 * swing)
			p.pitch = -0.18 * up
		"sol.pluto":
			# 서로 얼굴을 마주 본 채 옆으로 옆으로. 두 팔은 머리 위 하트
			p.side = 0.50 * slow
			p.lift = bounce * 0.10
			p.roll = -0.14 * slow
			p.out(2.85, 2.85)
			p.kick(0.25 * swing, -0.25 * swing)
		"proxima.b":
			# 늘 같은 쪽으로 별을 본다. 돌지 않고 잎만 살랑
			p.roll = 0.17 * slow
			p.tall = 0.08 + 0.04 * swing
			p.out(2.35 + 0.35 * swing, 2.35 - 0.35 * swing)
			p.head = Vector3(0.20, 0, -0.16 * slow)
		"trappist1.e":
			# 일곱 형제의 일곱 박. 마지막 박에 다 함께 폴짝
			var beat := posmod(int(floorf(b)), 7)
			var hit := exp(-fposmod(b, 1.0) * 3.0)
			if beat < 6:
				var right := beat % 2 == 0
				p.out(0.5 + (1.9 if right else 0.0) * hit, 0.5 + (0.0 if right else 1.9) * hit)
				p.lift = 0.16 * sin(fposmod(b, 1.0) * PI)
				p.roll = (0.16 if right else -0.16) * hit
				p.yaw = deg_to_rad((beat - 2.5) * 12.0)
			else:
				p.lift = 0.62 * sin(fposmod(b, 1.0) * PI)
				p.out(2.7, 2.7)
				p.kick(0.5, -0.5)
		"kepler16.moon":
			# 해가 둘이라 그림자도 둘. 이쪽 그림자, 저쪽 그림자
			var shade := flip(b * 0.5, 0.18)
			p.roll = 0.30 * shade
			p.side = 0.22 * shade
			p.yaw = 0.50 * shade
			p.out(2.3 if shade > 0.0 else 0.9, 0.9 if shade > 0.0 else 2.3)
			p.kick(0.6 * maxf(shade, 0.0), 0.6 * maxf(-shade, 0.0))
			p.lift = 0.05 * bounce
		"psr1257.c":
			# 펄서처럼 한 치도 흐트러지지 않는 똑, 딱
			var tick := flip(b, 0.09)
			p.roll = 0.17 * tick
			p.out(1.4 + 1.2 * tick, 1.4 - 1.2 * tick)
			p.head = Vector3(0, 0.45 * tick, -0.20 * tick)
			p.kick(0.45 * maxf(tick, 0.0), 0.45 * maxf(-tick, 0.0))
		"andromeda.library":
			# 빛이 늦게 닿듯 팔이 한 박 늦게 따라온다
			p.roll = 0.20 * slow
			p.side = 0.15 * slow
			p.head = Vector3(0, 0, 0.24 * sin(PI * (b - 0.5) * 0.5))
			var late := sin(PI * (b - 1.0) * 0.5)
			p.out(1.5 + 1.1 * late, 1.5 - 1.1 * late)
			p.lift = 0.05 * bounce
		"sirius.isle":
			# 짝별과 마주 보며 한 점을 돈다
			var around := TAU * b / 8.0
			p.side = 0.60 * cos(around)
			p.ahead = 0.60 * sin(around)
			p.yaw = -around + PI * 0.5
			p.lift = bounce * 0.13
			p.out(1.6, 0.6 + 0.4 * swing)
			p.kick(swing * 0.5, -swing * 0.5)
		"tauceti.isle":
			# 이쪽에 귀, 저쪽에 귀, 그리고 인사
			var ear := flip(b * 0.5, 0.25)
			p.roll = 0.24 * ear
			p.head = Vector3(0, -0.35 * ear, 0.20 * ear)
			p.out(2.55 * maxf(ear, 0.0) + 0.2, 2.55 * maxf(-ear, 0.0) + 0.2)
			p.fwd(0.35 * maxf(ear, 0.0), 0.35 * maxf(-ear, 0.0))
			p.tall = 0.05 * bounce
		"altair.isle":
			# 너무 빨리 돌아서 허리가 납작하게 퍼진다
			var rush := 0.5 - 0.5 * cos(TAU * b / 8.0)
			p.yaw = TAU * (b * 0.5 - sin(TAU * b / 8.0) * 4.0 / TAU * 0.45)
			p.tall = lerpf(0.04, -0.26, rush)
			p.out(lerpf(0.6, 1.75, rush), lerpf(0.6, 1.75, rush))
			p.lift = 0.05 * bounce
		"vega.isle":
			# 멈추려는 팽이처럼 축이 크게 원을 그린다
			var axis := TAU * b / 8.0
			p.roll = 0.36 * cos(axis)
			p.pitch = 0.36 * sin(axis)
			p.twist = TAU * b / 2.0
			p.out(1.5, 1.5)
		"pleiades.isle":
			# 올망졸망 모여서 콩콩콩콩
			p.lift = 0.17 * absf(sin(TAU * b))
			p.yaw = 0.45 * flip(b, 0.4)
			p.tall = -0.06 + 0.10 * absf(sin(TAU * b))
			p.out(0.8 + 0.4 * sin(TAU * b * 2.0), 0.8 - 0.4 * sin(TAU * b * 2.0))
			p.head = Vector3(0, 0, 0.16 * swing)
		"polaris.isle":
			# 몸은 꼼짝도 않고 두 팔만 별처럼 돈다
			p.fwd(wrapf(TAU * b / 4.0, -PI, PI), wrapf(TAU * b / 4.0 + PI, -PI, PI))
			p.out(0.35, 0.35)
			p.tall = 0.02 * bounce
		"betelgeuse.isle":
			# 천천히 부풀었다가 푸슈슈
			var t := fposmod(b, 4.0)
			var full := smoothstep(0.0, 3.0, t) * (1.0 - smoothstep(3.0, 3.8, t))
			p.size = 1.0 + 0.34 * full
			p.out(0.5 + 1.3 * full, 0.5 + 1.3 * full)
			p.lift = 0.06 * full
			if t > 3.0:
				p.side = sin(b * TAU * 3.0) * 0.07 * (4.0 - t)
			p.head = Vector3(0.15 * full, 0, 0)
		"haru":
			# 쾅, 쾅, 빙글, 만세
			var h := fposmod(b, 4.0)
			var press := exp(-fposmod(b, 1.0) * 4.0)
			if h < 2.0:
				var first := h < 1.0
				p.fwd(lerpf(2.4, 0.9, press) if first else 0.4, 0.4 if first else lerpf(2.4, 0.9, press))
				p.pitch = -0.16 * press
				p.tall = -0.10 * press
			elif h < 3.0:
				p.yaw = TAU * smoothstep(0.0, 1.0, h - 2.0)
				p.out(1.3, 1.3)
				p.lift = 0.15 * sin((h - 2.0) * PI)
			else:
				p.lift = 0.42 * sin((h - 3.0) * PI)
				p.out(2.6, 2.6)
				p.kick(0.4, -0.4)
		"bori":
			# 꼬리를 잡으려고 뱅글뱅글, 못 잡아서 반대로
			var way := fposmod(b, 8.0)
			p.yaw = TAU * (way if way < 4.0 else 8.0 - way) * 0.75
			p.roll = (0.22 if way < 4.0 else -0.22)
			p.side = 0.25
			p.lift = 0.10 * absf(sin(TAU * b))
			p.kick(sin(TAU * b) * 0.8, -sin(TAU * b) * 0.8)
			p.fwd(0.8, 0.8)
			p.head = Vector3(0, -0.6 if way < 4.0 else 0.6, 0)
		"nabi":
			# 사뿐, 사뿐, 발끝으로
			var paw := flip(b, 0.5)
			p.fwd(1.3 + 0.5 * paw, 1.3 - 0.5 * paw)
			p.out(0.25, 0.25)
			p.lift = 0.10 + 0.06 * bounce
			p.kick(0.7 * maxf(paw, 0.0), 0.7 * maxf(-paw, 0.0))
			p.roll = 0.12 * paw
			p.yaw = 0.40 * slow
			p.head = Vector3(0, 0, -0.22 * paw)
		"dalgrak":
			# 삐걱, 삐걱. 마디마다 멈춘다
			var gear := flip(b, 0.14)
			var half := flip(b * 0.5, 0.10)
			p.yaw = 0.55 * half
			p.out(1.57, 1.57)
			p.fwd(0.85 * gear, -0.85 * gear)
			p.tall = -0.07 * maxf(gear, 0.0)
			p.head = Vector3(0, -0.7 * half, 0)
			p.side = 0.10 * gear
		"kkomul":
			# 꼬물꼬물 물결치는 허리
			p.tall = 0.11 * sin(TAU * b)
			p.roll = 0.22 * swing
			p.side = -0.12 * swing
			p.out(0.9 + 0.5 * sin(TAU * b), 0.9 - 0.5 * sin(TAU * b))
			p.head = Vector3(0, 0, -0.26 * swing)
			p.kick(0.2 * swing, -0.2 * swing)
		"moa":
			# 봉투에 귀를 대고, 등 뒤에 감추고 딴청, 두 손으로 쓱
			var act := fposmod(b, 6.0)
			if act < 2.0:
				p.out(1.75, 0.15)
				p.fwd(-0.85, 0.0)
				p.head = Vector3(0.05, 0.12, -0.26 + 0.05 * sin(TAU * b))
				p.roll = -0.05
				p.tall = 0.02 * bounce
			elif act < 4.0:
				p.fwd(0.95, 0.95)
				p.out(0.30, 0.30)
				p.side = 0.07 * sin(PI * act)
				p.roll = 0.09 * sin(PI * act)
				p.head = Vector3(0.16, 0.55, 0.12 * sin(PI * act))
				p.kick(0.25 * maxf(sin(PI * act), 0.0), 0.25 * maxf(-sin(PI * act), 0.0))
			else:
				var give := smoothstep(4.0, 4.35, act) * (1.0 - smoothstep(5.75, 6.0, act))
				p.fwd(-1.15 * give, -1.15 * give)
				p.out(-0.62 * give, -0.62 * give)
				p.pitch = -0.10 * give
				p.lift = 0.26 * absf(sin(PI * act)) * give
				p.head = Vector3(-0.08 * give, 0, 0.10 * sin(PI * act))
		"ember":
			# 불똥이 톡, 톡, 퍽
			var spit := fposmod(b, 4.0)
			var t := fposmod(b, 1.0)
			var tall := 0.75 if spit >= 3.0 else 0.22
			p.lift = tall * sin(minf(t * 1.5, 1.0) * PI)
			p.tall = -0.20 * (1.0 - smoothstep(0.0, 0.2, t)) + 0.12 * sin(minf(t * 1.5, 1.0) * PI)
			var burst := sin(minf(t * 1.5, 1.0) * PI)
			p.out(0.3 + 2.2 * burst, 0.3 + 2.2 * burst)
			p.kick(0.6 * burst, -0.6 * burst)
		"gecko":
			# 뜨거운 모래에서는 한 발씩
			var foot := flip(b, 0.35)
			p.kick(1.1 * maxf(foot, 0.0), 1.1 * maxf(-foot, 0.0))
			p.roll = -0.20 * foot
			p.lift = 0.10 * bounce
			p.out(1.4 - 0.7 * foot, 1.4 + 0.7 * foot)
			p.head = Vector3(0, 0.25 * foot, 0)
		"pebble":
			# 데구루루 이쪽, 데구루루 저쪽
			p.roll = 0.75 * slow
			p.side = -0.55 * slow
			p.lift = 0.10 * slow * slow
			p.yaw = 0.3 * slow_c
			p.out(0.8 + 0.5 * swing, 0.8 - 0.5 * swing)
		"moss":
			# 바람에 눕는 풀처럼 살랑
			p.roll = 0.20 * slow
			p.tall = 0.05 * swing
			p.out(2.2 + 0.4 * sin(PI * b * 0.5 - 0.7), 2.2 - 0.4 * sin(PI * b * 0.5 - 0.7))
			p.head = Vector3(0, 0, 0.22 * sin(PI * b * 0.5 - 0.9))
			p.lift = 0.05 * bounce
		"owl":
			# 갸웃, 갸웃, 파드득
			var o := fposmod(b, 4.0)
			var tilt := flip(b, 0.2)
			if o < 3.0:
				p.head = Vector3(0, 0, 0.55 * tilt)
				p.roll = -0.10 * tilt
				p.out(0.3, 0.3)
				p.tall = 0.04 * bounce
			else:
				var flap := sin((o - 3.0) * PI)
				p.out(1.9 * flap + 0.4 * sin(b * TAU * 3.0), 1.9 * flap + 0.4 * sin(b * TAU * 3.0))
				p.lift = 0.45 * flap
		"hedgehog":
			# 오들오들 떨다가 활짝
			var c := fposmod(b, 4.0)
			if c < 2.8:
				p.side = sin(b * TAU * 5.0) * 0.035
				p.tall = -0.16 * smoothstep(0.0, 0.6, c)
				p.fwd(1.2, 1.2)
				p.pitch = -0.14
			else:
				var wide := sin((c - 2.8) / 1.2 * PI)
				p.lift = 0.45 * wide
				p.out(2.5 * wide, 2.5 * wide)
				p.tall = 0.10 * wide
		"jelly":
			# 물주머니처럼 출렁
			p.tall = 0.24 * swing
			p.side = 0.22 * slow
			p.roll = 0.16 * slow
			p.lift = 0.12 * maxf(swing, 0.0)
			p.out(1.4 + 0.8 * swing, 1.4 + 0.8 * swing)
		"ray":
			# 구름 사이를 8자로 미끄러진다
			var glide := PI * b / 4.0
			p.side = 0.65 * sin(glide)
			p.ahead = 0.32 * sin(glide * 2.0)
			p.roll = -0.42 * cos(glide)
			p.yaw = -0.35 * cos(glide)
			p.lift = 0.30 + 0.10 * swing
			p.out(1.5 + 0.35 * swing, 1.5 + 0.35 * swing)
		_:
			p.lift = bounce * 0.12
			p.roll = 0.14 * swing
			p.out(1.5 + 0.6 * swing, 1.5 - 0.6 * swing)
