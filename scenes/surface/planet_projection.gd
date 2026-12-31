extends RefCounted
## 평면 착륙 구역(512 m × 512 m, 중심이 착륙장)을 작은 공 모양 행성에 둥글게 입히는 변환.
## 게임 규칙은 평면 격자 그대로이고, 이 변환은 화면 표현에만 쓴다.
## 착륙장이 행성의 꼭대기(+Y)이고, 착륙장에서의 거리가 그대로 구면 위 거리(호의 길이)가 된다.

const USUAL := 160.0          ## 행성들의 반지름(m)
const HALF := 256.0
const CELL := 16.0

## 지금 서 있는 행성의 반지름(m). world_scene.build 가 정한다. 숨은 행성만 두 배 크다
static var radius := USUAL


## 평면 좌표 (x, z) 미터와 높이 → 행성 위 3D 위치.
static func to_sphere(x: float, z: float, height: float = 0.0) -> Vector3:
	return normal_at(x, z) * (radius + height)


## 그 지점의 바깥쪽 방향(위).
static func normal_at(x: float, z: float) -> Vector3:
	var distance := sqrt(x * x + z * z)
	if distance < 0.0001:
		return Vector3.UP
	var angle := distance / radius
	var sine := sin(angle)
	return Vector3(x / distance * sine, cos(angle), z / distance * sine)


## 행성 위(또는 근처) 3D 위치 → 평면 좌표 (x, z).
static func from_sphere(point: Vector3) -> Vector2:
	var normal := point.normalized()
	var angle := acos(clampf(normal.y, -1.0, 1.0))
	var flat := Vector2(normal.x, normal.z)
	if flat.length() < 0.000001:
		return Vector2.ZERO
	return flat.normalized() * angle * radius


static func in_zone(flat: Vector2) -> bool:
	return absf(flat.x) < HALF and absf(flat.y) < HALF


static func cell_of(flat: Vector2) -> Vector2i:
	if not in_zone(flat):
		return Vector2i(-1, -1)
	return Vector2i(int(floor((flat.x + HALF) / CELL)), int(floor((flat.y + HALF) / CELL)))


static func cell_center(grid_x: int, grid_y: int) -> Vector2:
	return Vector2((grid_x + 0.5) * CELL - HALF, (grid_y + 0.5) * CELL - HALF)


## 위쪽이 normal 이고 forward 를 바라보는 방향 기저.
static func basis_for(normal: Vector3, forward_hint: Vector3 = Vector3.FORWARD) -> Basis:
	var up := normal.normalized()
	var forward := forward_hint - up * forward_hint.dot(up)
	if forward.length() < 0.001:
		forward = Vector3.RIGHT - up * Vector3.RIGHT.dot(up)
	forward = forward.normalized()
	var right := forward.cross(up).normalized()
	return Basis(right, up, -forward)


## 둥근 땅에 가리지 않고 보이는가. 발밑이 땅 너머에 있어도 머리가 보이면 그 머리의 자리로 묻는다.
static func in_sight(eye: Vector3, at: Vector3) -> bool:
	return Geometry3D.get_closest_point_to_segment(Vector3.ZERO, eye, at).length() > radius - 0.6


## 반지름 ball 인 구와 광선의 가장 가까운 교점. 만나지 않으면 Vector3.INF.
static func ray_hit(origin: Vector3, direction: Vector3, ball: float = radius) -> Vector3:
	var b := origin.dot(direction)
	var c := origin.dot(origin) - ball * ball
	var discriminant := b * b - c
	if discriminant < 0.0:
		return Vector3.INF
	var travel := -b - sqrt(discriminant)
	if travel < 0.0:
		return Vector3.INF
	return origin + direction * travel


const TALLEST := 90.0          ## 가장 높은 산보다 넉넉히 높은 곳. 여기서부터 땅을 찾아 내려간다.
const DEEPEST := 30.0


## 광선이 산과 언덕까지 셈한 진짜 땅에 처음 닿는 점. height(flat: Vector2) -> float 는 그 자리의 땅 높이(m).
## 땅에 닿지 않고 하늘로 나가면 Vector3.INF.
static func land_hit(origin: Vector3, direction: Vector3, height: Callable) -> Vector3:
	var travel := 0.0
	if origin.length() > radius + TALLEST:
		var enter := ray_hit(origin, direction, radius + TALLEST)
		if enter == Vector3.INF:
			return Vector3.INF
		travel = origin.distance_to(enter)
	var before := travel
	for _index: int in range(600):
		var at := origin + direction * travel
		var gap: float = at.length() - radius - float(height.call(from_sphere(at)))
		if gap <= 0.0:
			# 땅을 막 지나쳤다. 지나치기 앞과 뒤 사이를 반씩 좁혀 간다.
			var after := travel
			for _half: int in range(12):
				var middle := (before + after) * 0.5
				var spot := origin + direction * middle
				if spot.length() - radius > float(height.call(from_sphere(spot))):
					before = middle
				else:
					after = middle
			return origin + direction * after
		if at.length() > radius + TALLEST + 1.0 and at.dot(direction) > 0.0 or at.length() < radius - DEEPEST:
			return Vector3.INF
		before = travel
		travel += clampf(gap * 0.5, 0.5, 12.0)
	return Vector3.INF
