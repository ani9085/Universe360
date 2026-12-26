extends RefCounted
## 길동무 하나의 걸음. 주인공 곁의 제자리로 가되, 집이나 나무가 막으면 주인공이 눌러서 걸을 때와 같은 셈으로 돌아간다.

const PlanetMap := preload("res://scenes/surface/planet_projection.gd")
const PACE := 27.0             ## 걷는 빠르기(m/s)
const NEAR := 2.0              ## 이만큼 가까우면 다 온 것
const LOST := 40.0             ## 이보다 뒤처지면 막힌 것을 질러 온다
const PATIENCE := 2.0          ## 이만큼(초) 돌아도 가까워지지 않으면 질러 온다. 건물에 둘러싸인 자리에서 맴돌지 않게

var _guide: Node3D             ## 길잡이(walker.gd). 어느 쪽으로 돌고 있었는지 기억한다
var _best := INF
var _tired := 0.0
var _cutting := false


func setup(guide: Node3D) -> RefCounted:
	_guide = guide
	return self


## way 에서 spot 쪽으로 한 걸음 옮긴 자리
func step(way: Vector3, spot: Vector3, walls: Array, delta: float) -> Vector3:
	var gap := PlanetMap.RADIUS * way.angle_to(spot)
	if gap <= NEAR:
		_rest()
		return way
	var length := minf(PACE * delta, gap)
	var ahead := way.slerp(spot, length / gap).normalized()
	_cutting = _cutting or gap > LOST or _tired > PATIENCE
	if _cutting:
		return ahead
	_guide.walls = walls
	# 돌아가는 길은 막혔을 때만 셈한다
	if _guide._side == 0 and _guide.beside_walls(ahead) == ahead:
		_tired = maxf(_tired - delta, 0.0)
		if _tired == 0.0:
			_best = INF
		return ahead
	if gap < _best - 0.5:
		_best = gap
		_tired = 0.0
	_tired += delta
	_guide.normal = way
	return _guide.beside_walls((way + _guide._way_around(spot) * length / PlanetMap.RADIUS).normalized())


func _rest() -> void:
	_best = INF
	_tired = 0.0
	_cutting = false
	_guide._side = 0
