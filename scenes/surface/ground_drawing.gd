extends Node3D
## 첫인사 때 땅에 그리는 그림. 주인공이 우체통을 그리면 이웃이 저마다의 방법으로 거든다.
## 달은 발자국 두 개를 찍고, 금성은 그림을 거꾸로 돌려 놓고, 다른 곳은 저마다의 그림(src/content/doodles.gd)을 우체통 옆이나 위에 그린다.
## 선은 손으로 긋듯 한 획씩 나타난다. 이웃과 헤어지면 천천히 지워진다.

const PlanetMap := preload("res://scenes/surface/planet_projection.gd")
const Greetings := preload("res://src/content/greetings.gd")
const Doodles := preload("res://src/content/doodles.gd")

const RADIUS := PlanetMap.RADIUS
const WIDTH := 0.17            ## 선의 굵기(m)
const SPEED := 15.0            ## 1초에 긋는 길이(m)
const HIGH := 0.10             ## 땅에서 띄우는 높이(m)
const REPLY := 0.7             ## 주인공이 다 그린 다음 이웃이 거들 때까지(초)

## 우체통: 둥근 지붕, 몸통, 편지 넣는 틈, 봉투, 다리
const POSTBOX: Array = [
	[[-1.1, 1.0], [-1.1, 3.3], [-0.95, 3.95], [-0.5, 4.35], [0.0, 4.45], [0.5, 4.35], [0.95, 3.95], [1.1, 3.3], [1.1, 1.0], [-1.1, 1.0]],
	[[-0.62, 3.25], [0.62, 3.25]],
	[[-0.6, 1.55], [0.6, 1.55], [0.6, 2.5], [-0.6, 2.5], [-0.6, 1.55]],
	[[-0.6, 2.5], [0.0, 1.98], [0.6, 2.5]],
	[[-0.3, 1.0], [-0.3, 0.0]], [[0.3, 1.0], [0.3, 0.0]], [[-0.8, 0.0], [0.8, 0.0]],
]
## 지구: 동그라미와 땅 두 덩이
const EARTH: Array = [
	[[1.3, 0.0], [1.13, 0.65], [0.65, 1.13], [0.0, 1.3], [-0.65, 1.13], [-1.13, 0.65], [-1.3, 0.0], [-1.13, -0.65], [-0.65, -1.13], [0.0, -1.3], [0.65, -1.13], [1.13, -0.65], [1.3, 0.0]],
	[[-0.85, 0.55], [-0.3, 0.8], [0.05, 0.4], [-0.35, 0.1], [-0.6, -0.35], [-0.85, 0.0], [-0.85, 0.55]],
	[[0.35, 0.05], [0.8, 0.2], [0.75, -0.35], [0.35, -0.75], [0.15, -0.35], [0.35, 0.05]],
]
const HOUSE: Array = [
	[[-1.2, 0.0], [-1.2, 1.7], [1.2, 1.7], [1.2, 0.0], [-1.2, 0.0]], [[-1.6, 1.55], [0.0, 3.1], [1.6, 1.55]],
	[[-0.35, 0.0], [-0.35, 0.95], [0.35, 0.95], [0.35, 0.0]],
]

var _world: Node3D
var _centre := Vector2.ZERO
var _right := Vector2.RIGHT        ## 카메라에서 본 오른쪽(평면)
var _up := Vector2.UP              ## 카메라에서 본 위쪽(평면)
var _strokes: Array = []           ## [{points, long, from(언제부터), solid}]
var _paint: StandardMaterial3D
var _mesh := ImmediateMesh.new()
var _time := 0.0
var _end := 0.0
var _reply := 0.0                  ## 이웃이 거들기 시작하는 때
var _turn := 0.0                   ## 그림이 돌아간 각도(금성은 거꾸로, 천왕성은 옆으로)
var _turn_to := 0.0
var _turn_at := -1.0
var _pivot := Vector2(0, 2.2)
var _fading := false


## at 그림이 놓일 자리, lens 카메라가 있는 쪽. 카메라에서 바로 보이게 눕힌다.
func setup(world: Node3D, at: Vector2, lens: Vector2, place: String, ink: Color) -> Node3D:
	_world = world
	_up = (at - lens).normalized()
	_right = _up.orthogonal() * -1.0
	_centre = at
	_paint = StandardMaterial3D.new()
	_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	_paint.albedo_color = Color(ink, 0.85)
	var node := MeshInstance3D.new()
	node.mesh = _mesh
	node.material_override = _paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3.ONE * -200.0, Vector3.ONE * 400.0)
	add_child(node)
	var theirs := Doodles.of(Greetings.home(place))
	if theirs.is_empty():
		_add(EARTH, Vector2(-3.1, 2.3), 0.0)
	_add(POSTBOX, Vector2(0, 0), 0.0)
	_end += REPLY
	_reply = _end
	if place == Greetings.MOON:
		_print(Vector2(2.6, 1.0), 0.16)
		_print(Vector2(3.9, 1.9), 0.16)
	elif theirs.is_empty():
		_add(HOUSE, Vector2(3.4, 0.0), 0.05)
	elif theirs.has("on"):
		_add(theirs["on"], Vector2.ZERO, 0.05)
	else:
		_add(theirs["lines"], Doodles.BESIDE, 0.05)
	if theirs.has("turn"):
		_turn_to = deg_to_rad(float(theirs["turn"]))
		_turn_at = _end + 0.1
		_end = _turn_at + 0.9
	return self


## 그림을 그릴 만한 자리. at 이 다리나 물에 걸치거나 울퉁불퉁하면 둘레에서 가장 반반한 곳을 고른다. 멀리 갈수록 손해다.
static func spot_for(world: Node3D, at: Vector2, lens: Vector2) -> Vector2:
	var up := (at - lens).normalized()
	var right := up.orthogonal() * -1.0
	var best := at
	var least := INF
	for ahead: float in [0.0, -1.5, 1.5, -3.0]:
		for side: float in [0.0, 1.6, -1.6, 3.2, -3.2, 5.0, -5.0]:
			var spot := at + right * side + up * ahead
			var cost := (absf(side) + absf(ahead)) * 0.5
			var level: float = world.foot_at(spot.x + up.x * 2.2, spot.y + up.y * 2.2)
			for x: float in [-3.6, -1.2, 1.2, 3.0, 4.4]:
				for y: float in [0.0, 2.2, 4.4]:
					var here := spot + right * x + up * y
					cost += clampf(absf(world.foot_at(here.x, here.y) - level) - 0.35, 0.0, 2.0)
					cost += (1.0 if world.scenery.off_bridge(here) < 0.6 else 0.0) + (1.0 if world.is_wet(here) else 0.0)
			if cost < least:
				least = cost
				best = spot
	return best


## 다 그릴 때까지 걸리는 시간. 이웃이 언제 거드는지 맞출 때 쓴다.
func reply_at() -> float:
	return _reply


func fade() -> void:
	if _fading:
		return
	_fading = true
	var tween := create_tween()
	tween.tween_property(_paint, "albedo_color:a", 0.0, 1.6)
	tween.tween_callback(queue_free)


func _add(lines: Array, at: Vector2, rest: float) -> void:
	for line: Array in lines:
		var points := PackedVector2Array()
		var long := 0.0
		for spot: Array in line:
			var here := at + Vector2(spot[0], spot[1])
			if not points.is_empty():
				long += points[-1].distance_to(here)
			points.append(here)
		_strokes.append({"points": points, "long": long, "from": _end, "solid": false})
		_end += long / SPEED + rest


## 발자국: 갸름한 발바닥 하나와 앞쪽의 둥근 자국
func _print(at: Vector2, rest: float) -> void:
	for blob: Array in [[Vector2(0, 0), Vector2(0.46, 0.8)], [Vector2(0, 1.12), Vector2(0.38, 0.32)]]:
		var points := PackedVector2Array()
		for index: int in range(14):
			points.append(at + blob[0] + Vector2.from_angle(TAU * index / 14.0) * blob[1])
		_strokes.append({"points": points, "long": 0.0, "from": _end, "solid": true})
	_end += rest + 0.25


func _process(delta: float) -> void:
	if _time > _end + 1.2:
		return
	_time += delta
	if _turn_at >= 0.0 and _time > _turn_at:
		_turn = _turn_to * smoothstep(0.0, 1.0, (_time - _turn_at) / 0.9)
	_mesh.clear_surfaces()
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for stroke: Dictionary in _strokes:
		var since: float = _time - float(stroke["from"])
		if since <= 0.0:
			continue
		var points: PackedVector2Array = stroke["points"]
		if stroke["solid"]:
			for index: int in range(1, points.size() - 1):
				for corner: int in [0, index, index + 1]:
					_mesh.surface_add_vertex(_spot(points[corner]))
			continue
		var left := since * SPEED
		for index: int in range(points.size() - 1):
			var a := points[index]
			var b := points[index + 1]
			var step := a.distance_to(b)
			if left <= 0.0:
				break
			b = a.lerp(b, minf(left / step, 1.0))
			left -= step
			_line(a, b)
	_mesh.surface_end()


func _line(a: Vector2, b: Vector2) -> void:
	if a.distance_to(b) < 0.001:
		return
	var way := (b - a).normalized() * WIDTH * 0.5
	var side := way.orthogonal()
	a -= way
	b += way
	# 땅이 울퉁불퉁해도 파묻히지 않게 짧게 끊는다
	var parts := maxi(ceili(a.distance_to(b) / 0.8), 1)
	for part: int in range(parts):
		var from := a.lerp(b, float(part) / parts)
		var to := a.lerp(b, float(part + 1) / parts)
		for corner: Vector2 in [from - side, to - side, to + side, from - side, to + side, from + side]:
			_mesh.surface_add_vertex(_spot(corner))


func _spot(at: Vector2) -> Vector3:
	var turned := (at - _pivot).rotated(_turn) + _pivot
	var flat := _centre + _right * turned.x + _up * turned.y
	return PlanetMap.to_sphere(flat.x, flat.y, maxf(_world.height_at(flat.x, flat.y), _world.foot_at(flat.x, flat.y)) + HIGH)
