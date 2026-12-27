extends RefCounted
## 투호 화살 하나가 손을 떠나 꽂히거나 튕겨 눕기까지의 길. 항아리 한가운데 바닥이 원점인 무대 좌표로 셈한다.
## 손을 떠날 때는 화살 가운데가, 항아리에 닿을 때는 촉이 포물선 위에 있다. 들어간 화살은 촉부터 입으로 들어가 목 안을 따라 미끄러지며 바로 선다.
## 그래서 어느 순간에도 화살이 항아리 벽을 뚫고 나오지 않는다(tests/suites/test_yard.gd 가 진짜 모형으로 잰다).

const Yard := preload("res://src/content/yard.gd")

const SHOW := 3.5                         ## 진짜 1 m 가 무대에서 이만큼이다(yard_sheet.gd 와 같다)
const TIP := 1.38                         ## 화살 가운데에서 촉 끝까지
const MOUTH := Yard.Tuho.MOUTH * SHOW
const NECK := 1.03                        ## 입에 들어간 촉이 내려가는 깊이
const SHOULDER := 1.55                    ## 귀에 걸린 촉이 내려가는 깊이. 항아리 어깨에 닿는다
const EAR := 0.71                         ## 귀 고리의 가운데보다 조금 바깥. 병 입술에 스치지 않는다
const IN := -1.10                         ## 입으로 들어갈 때의 기울기(라디안). 포물선 끝에서 촉이 살짝 숙는다
const DOWN := -1.50                       ## 귀로 들어갈 때의 기울기
const LEAN := 0.16                        ## 꽂힌 화살이 입에서 비켜선 거리. 저마다 다른 쪽으로 기댄다
const HOP := 0.15                         ## 바닥에 닿고 한 번 톡 튀는 시간(초)
const HEAVY := 30.0                       ## 튕긴 화살이 떨어지는 빠르기(보이는 값)
## 항아리 바깥의 반지름을 바닥부터 [높이, 반지름]으로(tools/models/yard.py 의 모형 × 2.45)
const SIDE: Array = [[0.0, 0.85], [0.2, 0.80], [0.64, 1.10], [1.13, 1.22], [1.67, 1.02], [2.06, 0.62], [2.5, 0.45], [3.43, 0.45], [3.60, 0.62], [3.76, 0.62]]

var hit := false
var long := 1.0                           ## 촉이 입 높이에 오는 때(진짜 시간, 초)
var touch := 1.0                          ## 꽂히기 시작하거나 어딘가에 부딪히는 때(진짜 시간, 초)
var glass := false                        ## 항아리에 부딪혔는가. 아니면 무대에 닿은 것이다
var rest_time := 0.4                      ## 닿은 뒤 멈출 때까지(보이는 시간, 초)

var _far := 1.0
var _g := 9.8
var _ahead := 1.0                         ## 앞으로 가는 빠르기(무대, 1초에)
var _up := 1.0
var _lane := 0.0
var _slot := 0
var _ear := 0.0                           ## -1 왼쪽 귀, 1 오른쪽 귀, 0 입
var _gate := Vector3.ZERO                 ## 촉이 입 높이를 지나는 자리
var _drop := 0.2                          ## 미끄러져 내려가는 시간
var _from := Vector3.ZERO
var _dir := Vector3.RIGHT
var _lie := Vector3.ZERO
var _flat := Vector3.RIGHT


## far 항아리까지(m), speed 던진 빠르기, verdict 는 Yard.Tuho.judge 의 답, slot 은 몇 번째 화살인가, pace 는 시간을 보여 주는 배
func setup(far: float, speed: float, g: float, verdict: Dictionary, slot: int, lane: float, pace: float) -> RefCounted:
	aim(far, speed, g, lane)
	_slot = slot
	hit = int(verdict["points"]) > 0
	if hit:
		var spot := float(verdict["spot"]) * SHOW
		_ear = signf(spot) if int(verdict["points"]) > 1 else 0.0
		_gate = Vector3(_ear * EAR if _ear != 0.0 else clampf(spot * 0.6, -0.15, 0.0), MOUTH, 0)
		# 봐주는 만큼은 앞으로 가는 빠르기를 조금 바꿔 맞춘다. 그래도 같은 중력의 포물선이다
		_ahead = (_far + _gate.x) / long
		touch = long
		_drop = clampf(2.0 * _deep() / maxf((_g * long - _up) * SHOW * pace, 0.1), 0.17, 0.34)
		rest_time = _drop + HOP
	else:
		_find_touch()
	var last := fly(touch)
	_from = last.origin
	_dir = last.basis.x
	if not hit:
		_plan_fall()
	return self


## 던질 때의 포물선만 정한다. 점선은 이것만으로 그린다
func aim(far: float, speed: float, g: float, lane: float) -> RefCounted:
	_far = far * SHOW
	_g = g
	_lane = lane
	_ahead = speed * cos(Yard.Tuho.RISE) * SHOW
	_up = speed * sin(Yard.Tuho.RISE)
	long = Yard.Tuho.flight(speed, g)
	return self


func _deep() -> float:
	return NECK if _ear == 0.0 else SHOULDER


## 포물선 위의 점. 옆으로는 손에서 항아리 줄까지 부드럽게 옮겨 간다
func point(t: float) -> Vector3:
	var x := _ahead * t
	return Vector3(x - _far, (Yard.Tuho.HAND + _up * t - 0.5 * _g * t * t) * SHOW, _lane * (1.0 - smoothstep(0.0, 1.0, x / _far)))


## 날아가는 동안의 화살. 촉은 +x 쪽이다
func fly(t: float) -> Transform3D:
	var step := long * 0.004
	var way := (point(t + step) - point(t - step)).normalized()
	if hit:
		var nose := smoothstep(0.60 * long, long, t)
		var tilt := lerpf(atan2(way.y, way.x), IN if _ear == 0.0 else DOWN, nose)
		way = Vector3(cos(tilt), sin(tilt), way.z * (1.0 - nose)).normalized()
	return _placed(point(t) - way * TIP * smoothstep(0.0, 0.4 * long, t), way)


## 닿은 뒤의 화살. clock 은 닿고 나서 지난 시간(보이는 시간, 초)
func after(clock: float) -> Transform3D:
	return _sink(clock) if hit else _fall(clock)


func _placed(at: Vector3, way: Vector3) -> Transform3D:
	return Transform3D(Basis(Quaternion(Vector3.RIGHT, way)), at)


## 촉이 깊이 h 까지 내려간 모습. 촉이 있는 자리와 살이 입을 지나는 자리를 이으면 기울기가 나온다
func _sink(clock: float) -> Transform3D:
	var deep := _deep()
	var left := 1.0 - clampf(clock / _drop, 0.0, 1.0)
	var h := deep * (1.0 - left * left)
	if clock > _drop:
		h = deep - 0.10 * sin(PI * clampf((clock - _drop) / HOP, 0.0, 1.0))
	if h < 0.001:
		return fly(touch)
	var turn := PI + (_slot * 3 % 10) * TAU / 10.0
	var lean := Vector3(cos(turn), 0, sin(turn))
	var mouth := lean * LEAN
	var tip := lean * -0.05
	if _ear != 0.0:
		mouth = Vector3(_ear * EAR, 0, 0.04)
		tip = Vector3(_ear * (EAR + 0.02), 0, -0.04)
	var set_in := smoothstep(0.0, 0.75, h / deep)
	var start := Vector3(_gate.x, 0, 0)
	var free := start + Vector3(h / tan(-(IN if _ear == 0.0 else DOWN)), 0, 0)
	var low := free.lerp(tip, set_in)
	var high := start.lerp(mouth, set_in)
	var way := (low - high + Vector3(0, -h, 0)).normalized()
	return _placed(low + Vector3(0, MOUTH - h, 0) - way * TIP, way)


# ───────────────────────── 빗나간 화살 ─────────────────────────

static func side(y: float) -> float:
	for step: int in range(1, SIDE.size()):
		if y <= SIDE[step][0]:
			return remap(y, SIDE[step - 1][0], SIDE[step][0], SIDE[step - 1][1], SIDE[step][1])
	return 0.0


## 화살이 항아리에 닿았는가
static func bumps(arrow: Transform3D) -> bool:
	for step: int in range(13):
		var along := lerpf(-1.0, TIP - 0.05, step / 12.0)
		var thick := 0.10 if along > 1.0 else (0.16 if along < -0.55 else 0.05)
		var at := arrow * Vector3(along, 0, 0)
		if at.y > 0.0 and at.y < 3.76 and Vector2(at.x, at.z).length() < side(at.y) + thick:
			return true
		var ring := Vector2(absf(at.x) - 0.65, at.z).length()
		if absf(at.y - 3.11) < 0.10 + thick and ring < 0.36 + thick:
			return true
	return false


func _find_touch() -> void:
	var step := long / 160.0
	touch = long * 0.4
	while touch < long * 4.0:
		var next := fly(touch + step)
		glass = bumps(next)
		if glass or (next * Vector3(TIP, 0, 0)).y < 0.08:
			return
		touch += step


## 튕긴 화살이 누울 자리. 못 미친 것은 던진 쪽으로, 넘어간 것은 건너편으로 눕는다
func _plan_fall() -> void:
	var back := glass and _from.x < -0.9
	var room := 1.22 + TIP + 0.35
	var beside := ((_slot * 2) % 3 - 1) * 0.5
	_lie = Vector3(minf(_from.x - 0.9, -room), 0.17, beside) if back else Vector3(maxf(_from.x + 1.5, room + 1.2), 0.17, beside)
	if not glass and _from.x < 0.0 and (_from + _dir * TIP).x < -1.3:
		# 항아리에 닿지도 못한 화살은 닿은 자리 가까이에 눕는다
		_lie = Vector3(minf(_from.x + 0.5, -room), 0.17, beside)
	_flat = Vector3(cos(0.22 * beside), -0.05, sin(0.5 * beside)).normalized()
	rest_time = 0.44 + 0.055 * _from.y


func _fall(clock: float) -> Transform3D:
	var c := minf(clock, rest_time)
	var part := c / rest_time
	var kick := (_lie.y - _from.y + 0.5 * HEAVY * rest_time * rest_time) / rest_time
	var at := _from.lerp(_lie, part)
	at.y = _from.y + kick * c - 0.5 * HEAVY * c * c
	return _placed(at, _dir.slerp(_flat, part * part * (3.0 - 2.0 * part)).normalized())
