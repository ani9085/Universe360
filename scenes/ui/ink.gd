extends RefCounted
## 여러 획과 얼룩을 세모 한 뭉치로 모아 한 번에 그린다. draw_polyline 을 획마다 부르면 그리기 횟수가 획의 수만큼 늘어 휴대폰이 힘들어한다.
## 가장자리는 1 px 만큼 옅어지게 덧대어 계단이 지지 않는다. 담은 차례대로 겹친다.
##   var ink := Ink.new();  ink.line(…);  ink.blob(…);  ink.flush(self)

const SOFT := 1.0              ## 옅어지는 폭

var within := Rect2()          ## 넓이가 있으면 이 안에만 그린다(봉투 밖으로 얼룩이 번지지 않게)
var _spots := PackedVector2Array()
var _colors := PackedColorArray()
var _corners := PackedInt32Array()


## 이어진 획. 꺾인 곳은 두 토막의 가운데 쪽으로 어긋나게 잇는다
func line(points: PackedVector2Array, color: Color, wide: float) -> void:
	var count := points.size()
	if count < 2:
		return
	var clear := Color(color, 0.0)
	var half := wide * 0.5
	var out := half + SOFT * 0.5
	var inside := maxf(half - SOFT * 0.5, 0.0)
	var first := _spots.size()
	for index: int in range(count):
		var before := (points[index] - points[index - 1]).normalized() if index > 0 else Vector2.ZERO
		var after := (points[index + 1] - points[index]).normalized() if index < count - 1 else Vector2.ZERO
		if before == Vector2.ZERO:
			before = after
		if after == Vector2.ZERO:
			after = before
		var side := (before + after).normalized().orthogonal()
		if side == Vector2.ZERO:
			side = before.orthogonal()
		var grow := 1.0 / maxf(side.dot(before.orthogonal()), 0.5)
		for step: Array in [[-out, clear], [-inside, color], [inside, color], [out, clear]]:
			_spots.append(points[index] + side * float(step[0]) * grow)
			_colors.append(step[1])
	for index: int in range(count - 1):
		var at := first + index * 4
		for lane: int in range(3):
			_corners.append_array([at + lane, at + lane + 1, at + lane + 5, at + lane, at + lane + 5, at + lane + 4])


## 속이 찬 둥근 모양. middle 에서 모든 점이 보여야 한다
func blob(middle: Vector2, points: PackedVector2Array, color: Color) -> void:
	var first := _spots.size()
	var clear := Color(color, 0.0)
	var count := points.size()
	_spots.append(middle)
	_colors.append(color)
	for point: Vector2 in points:
		var way := (point - middle).normalized() * SOFT * 0.5
		_spots.append(point - way)
		_colors.append(color)
		_spots.append(point + way)
		_colors.append(clear)
	for index: int in range(count):
		var one := first + 1 + index * 2
		var two := first + 1 + (index + 1) % count * 2
		_corners.append_array([first, one, two, one, one + 1, two + 1, one, two + 1, two])


func dot(at: Vector2, radius: float, color: Color) -> void:
	var steps := clampi(int(radius * 2.0) + 6, 7, 28)
	var points := PackedVector2Array()
	for index: int in range(steps):
		points.append(at + Vector2.from_angle(TAU * index / steps) * radius)
	blob(at, points, color)


## 모서리가 또렷한 네모꼴. 점 넷은 둘레를 따라 준다
func quad(points: PackedVector2Array, color: Color) -> void:
	var first := _spots.size()
	for point: Vector2 in points:
		_spots.append(point)
		_colors.append(color)
	_corners.append_array([first, first + 1, first + 2, first, first + 2, first + 3])


func flush(to: CanvasItem) -> void:
	if within.has_area():
		for index: int in range(_spots.size()):
			_spots[index] = _spots[index].clamp(within.position, within.end)
	if not _corners.is_empty():
		RenderingServer.canvas_item_add_triangle_array(to.get_canvas_item(), _corners, _spots, _colors)
	_spots = PackedVector2Array()
	_colors = PackedColorArray()
	_corners = PackedInt32Array()
