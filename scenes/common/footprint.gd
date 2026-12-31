extends RefCounted
## 모형이 땅에서 차지하는 자리. 모형의 실제 꼭짓점으로 셈해 두고 함께 쓴다.
## 집배원은 머리가 발보다 크다. 그래서 높이마다 몸 너비만큼 부풀려, 어디에 부딪혀도 얼굴이 벽을 파고들지 않는 자리를 구한다.

const Clay := preload("res://scenes/common/clay.gd")

const FEET := 1.2              ## 걷는 이의 발이 차지하는 반지름(m). 막는 원의 바깥에 이만큼 더 비워 둔다
const BODY: Array = [1.2, 1.2, 1.9, 2.2, 2.2, 2.2, 2.2, 2.4, 2.6, 2.7, 2.7, 2.6, 2.4, 2.2, 1.9, 1.5]      ## 집배원의 반지름(m). 0.5 m 높이마다
const BRUSH := 0.35            ## 귀나 손끝이 스치는 것은 봐준다(m)
const STEP_OVER := 0.3         ## 이보다 낮은 것은 밟고 지나간다(m)
const CELL := 0.6
const MOST := 8                ## 한 모형을 덮는 원의 수
const PLENTY := 7000           ## 꼭짓점이 이보다 많으면 솎아서 본다

static var _feet: Dictionary = {}
static var _circles: Dictionary = {}
static var _points: Dictionary = {}


## 모형의 꼭짓점들(크기 1). 유리와 빛은 뺀다.
static func points(name: String) -> PackedVector3Array:
	if _points.has(name):
		return _points[name]
	var out := PackedVector3Array()
	var bundle: Dictionary = Clay.bundle(name)
	if not bundle.is_empty():
		var pivots: Dictionary = bundle["rig"].get("pivots", {})
		for part: String in bundle["parts"]:
			if bundle["materials"][part] == "glass":
				continue
			var shift := Clay.to_vector(pivots[part]) if pivots.has(part) else Vector3.ZERO
			var mesh: ArrayMesh = bundle["parts"][part]
			for surface: int in range(mesh.get_surface_count()):
				var spots: PackedVector3Array = mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
				for index: int in range(0, spots.size(), maxi(spots.size() / PLENTY, 1)):
					out.append(spots[index] + shift)
	_points[name] = out
	return out


## 땅에 닿는 밑동의 반지름(크기 1)
static func foot(name: String) -> float:
	if not _feet.has(name):
		var spots := points(name)
		var high := 0.01
		for spot: Vector3 in spots:
			high = maxf(high, spot.y)
		var wide := 0.05
		for spot: Vector3 in spots:
			if spot.y < high * 0.06 + 0.01:
				wide = maxf(wide, Vector2(spot.x, spot.z).length())
		_feet[name] = [wide, high]
	return _feet[name][0]


## 몸통이 옆으로 나온 만큼(크기 1). 치렁치렁한 끈처럼 바닥에 깔린 것은 빼고 잰다.
static func girth(name: String) -> float:
	var wide := 0.0
	for spot: Vector3 in points(name):
		if spot.y > 0.15 and spot.y < 2.0:
			wide = maxf(wide, Vector2(spot.x, spot.z).length())
	return wide


## 키(크기 1)
static func tall(name: String) -> float:
	foot(name)
	return _feet[name][1]


## 들어가지 못하게 막을 원들 [[가운데(모형의 x, z. m), 반지름(m)], …]. 둥근 것은 하나, 긴 집은 몇 개로 덮는다.
## rise: 둘레의 땅이 물건의 밑동보다 높은 만큼(m). 비탈에 선 집배원은 그만큼 위에서 물건과 만난다.
static func circles(name: String, size: float, most: int = MOST, rise: float = 0.0) -> Array:
	var near := snappedf(size, 0.25)
	var steps := clampi(ceili(rise * 2.0), 0, 12)
	var key := "%s|%.2f|%d|%d" % [name, near, most, steps]
	if not _circles.has(key):
		_circles[key] = _cover(_shade(points(name), near, steps), most)
	return _circles[key]


## 몸 너비만큼 부풀린 그림자가 덮는 칸들
static func _shade(spots: PackedVector3Array, size: float, steps: int = 0) -> Dictionary:
	var seen := {}
	for spot: Vector3 in spots:
		var high := spot.y * size
		if high > STEP_OVER and high < (BODY.size() + steps) * 0.5:
			seen[Vector3i(roundi(spot.x * size / CELL), int(high * 2.0), roundi(spot.z * size / CELL))] = true
	var out := {}
	for key: Vector3i in seen:
		var wide := 0.0
		for up: int in range(maxi(key.y - steps, 0), mini(key.y, BODY.size() - 1) + 1):      # 평평한 데서 비탈 위까지, 그 높이에 올 수 있는 몸
			wide = maxf(wide, float(BODY[up]))
		var more := maxf(wide - BRUSH - FEET, 0.0) / CELL
		var span := int(more)
		for x: int in range(-span, span + 1):
			for z: int in range(-span, span + 1):
				if x * x + z * z <= more * more:
					out[Vector2i(key.x + x, key.z + z)] = true
	return _fill(out)


## 벽으로 둘러싸인 속도 채운다
static func _fill(cells: Dictionary) -> Dictionary:
	if cells.is_empty():
		return cells
	var low := Vector2i(1 << 20, 1 << 20)
	var high := -low
	for cell: Vector2i in cells:
		low = low.min(cell)
		high = high.max(cell)
	low -= Vector2i.ONE
	high += Vector2i.ONE
	var outside := {low: true}
	var fresh: Array = [low]
	while not fresh.is_empty():
		var here: Vector2i = fresh.pop_back()
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next := here + step
			if next.x < low.x or next.y < low.y or next.x > high.x or next.y > high.y or cells.has(next) or outside.has(next):
				continue
			outside[next] = true
			fresh.append(next)
	for x: int in range(low.x, high.x + 1):
		for y: int in range(low.y, high.y + 1):
			if not outside.has(Vector2i(x, y)):
				cells[Vector2i(x, y)] = true
	return cells


## 큰 원부터 하나씩 놓아 칸들을 덮는다
static func _cover(cells: Dictionary, most: int) -> Array:
	var rim: Array = []
	for cell: Vector2i in cells:
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if not cells.has(cell + step):
				rim.append(cell)
				break
	var room := {}
	for cell: Vector2i in cells:
		var least := INF
		for edge: Vector2i in rim:
			least = minf(least, (cell - edge).length_squared())
		room[cell] = sqrt(least)
	var left := cells.duplicate()
	var out: Array = []
	while out.size() < most and left.size() > cells.size() * 0.28 / most:
		var best: Vector2i = left.keys()[0]
		for cell: Vector2i in left:
			if room[cell] > room[best]:
				best = cell
		# 가장자리의 한 칸 남짓은 덮은 것으로 친다. 자잘한 원이 늘어서지 않는다.
		var reach: float = room[best] + 1.45
		for cell: Vector2i in left.keys():
			if (cell - best).length_squared() <= reach * reach:
				left.erase(cell)
		out.append([Vector2(best) * CELL, (room[best] + 0.9) * CELL])
	return out
