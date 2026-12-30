extends MultiMeshInstance3D
## 별이 될 먼지 구름. 덩이 하나가 알갱이 여럿을 데리고 가운데를 돈다(그래서 셈은 덩이 몇백 번이면 된다).
## 저으면 서로 부딪쳐 도는 힘을 잃고 가운데로 떨어진다. 많이 모일수록 가만히 두어도 끌려온다.
## 별이 켜지면(clear_out) 남은 먼지가 고리가 되었다가 한곳에 뭉쳐 행성이 된다.

const DustShader := preload("res://scenes/common/shaders/dust.gdshader")

const GRAINS := 13             ## 덩이 하나의 알갱이
const WIDE := 3.5              ## 구름의 반지름
const REACH := 1.0             ## 손이 닿는 반지름
const SPARE := 0.14            ## 별이 되지 않고 행성 몫으로 남는 먼지
const FLYING := Vector2(0.2, 0.08)      ## 한꺼번에 떨어지는 덩이는 별의 이 몫까지(처음, 붉은 별부터). 손을 떼면 이만큼만 더 모인다
const RING := 2.45             ## 행성이 태어나는 자리
const ORBIT := 0.32            ## 고리와 행성이 도는 빠르기(1초에 라디안)
const GATHERS := 2.7           ## 고리가 되고 이만큼 지나면 한곳에 뭉치기 시작한다
const TINTS: Array = ["#d98a6a", "#c9708c", "#7f86d6", "#5f9fc9", "#e3b36c"]
const HOT := Color("#ffd9a0")

enum { FREE, FALLING, GONE }

var heap := 0.0                ## 가운데 모인 몫. 0 에서 1
var grown := 0.0               ## 행성으로 뭉친 몫. 0 에서 1
var lump := 0.0                ## 행성이 있는 쪽의 각
var core := 0.12               ## 이만큼 가까이 오면 가운데에 먹힌다

var _count := 0
var _room := 1                 ## 별이 다 먹을 수 있는 덩이의 수
var _eaten := 0
var _flying := 0               ## 지금 떨어지는 덩이의 수
var _ring := -1.0              ## 고리가 된 지 몇 초. 별이 켜지기 전에는 -1
var _ring_all := 1
var _state := PackedByteArray()
var _turn := PackedFloat32Array()
var _far := PackedFloat32Array()
var _high := PackedFloat32Array()
var _size := PackedFloat32Array()
var _need := PackedFloat32Array()      ## 이만큼 부딪치면 떨어진다
var _felt := PackedFloat32Array()
var _off := PackedVector3Array()       ## 손에 밀려난 만큼
var _tint := PackedColorArray()
var _buffer := PackedFloat32Array()


func setup(count: int) -> Node3D:
	_count = count
	_room = maxi(roundi(count * (1.0 - SPARE)), 1)
	var dice := RandomNumberGenerator.new()
	dice.seed = 360
	var knots: Array = []              # 구름은 고르지 않고 군데군데 짙다
	for index: int in range(11):
		knots.append(Vector3(dice.randf_range(0.0, TAU), WIDE * sqrt(dice.randf_range(0.08, 0.92)), dice.randf_range(-0.8, 0.8)))
	_state.resize(count)
	_turn.resize(count)
	_far.resize(count)
	_high.resize(count)
	_size.resize(count)
	_need.resize(count)
	_felt.resize(count)
	_off.resize(count)
	_tint.resize(count)
	_buffer.resize(count * 16)
	for index: int in range(count):
		var knot: Vector3 = knots[index % knots.size()]
		var near := index % 3 > 0
		var far: float = clampf(knot.y + dice.randfn(0.0, 0.42), 0.55, WIDE * 1.12) if near else WIDE * sqrt(dice.randf_range(0.04, 1.2))
		_far[index] = far
		_turn[index] = knot.x + dice.randfn(0.0, 0.5) / maxf(far * 0.6, 0.6) if near else dice.randf_range(0.0, TAU)
		_high[index] = (knot.z if near else 0.0) * 0.8 + dice.randfn(0.0, 0.45)
		_size[index] = dice.randf_range(0.16, 0.42)
		_need[index] = dice.randf_range(0.5, 1.5)
		_felt[index] = 0.0
		_off[index] = Vector3.ZERO
		_state[index] = FREE
		var tint := Color(str(TINTS[(index % knots.size()) % TINTS.size()])).lerp(Color(str(TINTS[dice.randi() % TINTS.size()])), 0.35)
		_tint[index] = Color(tint, dice.randf_range(0.35, 1.0))
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = _flock(dice)
	multimesh.instance_count = count
	var paint := ShaderMaterial.new()
	paint.shader = DustShader
	material_override = paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3.ONE * -9.0, Vector3.ONE * 18.0)
	return self


## 덩이 하나의 모양: 제자리 둘레에 흩어진 네모 알갱이들. 크기와 밝기는 UV2 에 담는다.
static func _flock(dice: RandomNumberGenerator) -> ArrayMesh:
	var spots := PackedVector3Array()
	var corners := PackedVector2Array()
	var sizes := PackedVector2Array()
	var order := PackedInt32Array()
	for grain: int in range(GRAINS):
		var at := Vector3(dice.randfn(0.0, 0.55), dice.randfn(0.0, 0.55), dice.randfn(0.0, 0.55))
		var size := dice.randf_range(0.4, 1.0) if grain > 0 else 5.0         # 하나는 크고 흐려서 구름처럼 이어 준다
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			spots.append(at)
			corners.append(corner)
			sizes.append(Vector2(size, 1.0 if grain > 0 else 0.16))
		for step: int in [0, 1, 2, 0, 2, 3]:
			order.append(grain * 4 + step)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = spots
	arrays[Mesh.ARRAY_TEX_UV] = corners
	arrays[Mesh.ARRAY_TEX_UV2] = sizes
	arrays[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## 별이 켜졌다. 남은 먼지는 고리가 된다. toward: 행성이 뭉칠 쪽의 각
func clear_out(toward: float) -> void:
	_ring = 0.0
	lump = toward
	_ring_all = maxi(_count - _eaten, 1)


## 한 걸음. right, up: 화면의 오른쪽과 위. hand: 화면에서 본 손의 자리, way: 손이 움직이는 빠르기(1초에). 손을 떼면 way 는 0.
func step(delta: float, right: Vector3, up: Vector3, hand: Vector2, way: Vector2) -> void:
	var speed := minf(way.length(), 7.0)
	var push := right * way.x + up * way.y
	var calm_down := exp(-1.9 * delta)
	var ringed := _ring >= 0.0
	if ringed:
		_ring += delta
		lump += delta * ORBIT
	var warm := smoothstep(0.06, 0.4, heap)
	var most := maxi(roundi(_room * lerpf(FLYING.x, FLYING.y, smoothstep(0.02, 0.24, heap))), 1)
	for index: int in range(_count):
		var state := _state[index]
		var at := index * 16
		if state == GONE:
			continue
		var far := _far[index]
		var turn := _turn[index]
		var high := _high[index]
		var long := 1.25
		var size := _size[index]
		var shown := 1.0
		if ringed:
			far = lerpf(far, RING, 1.0 - exp(-1.7 * delta))
			high *= exp(-2.2 * delta)
			var gap := wrapf(turn + delta * ORBIT - lump, -PI, PI) * (exp(-1.5 * delta) if _ring > GATHERS else 1.0)
			turn = lump + gap if _ring > GATHERS else turn + delta * ORBIT
			long = 1.7
			if _ring > GATHERS:
				shown = smoothstep(0.06, 0.6, absf(gap))         # 뭉치는 곳에 가까울수록 작고 흐려져 행성 속으로 스민다
				size *= shown
			if _ring > GATHERS and absf(gap) < 0.07:
				_vanish(index)
				_eaten += 1
				grown = clampf(1.0 - float(_count - _eaten) / _ring_all, 0.0, 1.0)
				continue
		elif state == FALLING:
			far -= delta * (0.9 + 1.7 * heap) * (0.45 + 0.6 / (0.4 + far))
			high *= exp(-1.7 * delta)
			turn += delta * (0.5 + 1.5 * heap) / (0.22 + far)
			long = 1.4 + 1.1 / (0.6 + far)
			if far <= core:
				_vanish(index)
				_eaten += 1
				_flying -= 1
				heap = clampf(float(_eaten) / _room, 0.0, 1.0)
				continue
		else:
			turn += delta * (0.12 + 0.55 * heap) / (0.4 + far)
			high *= 1.0 - minf(delta * 0.14 * heap, 0.5)
			_felt[index] += delta * heap * 0.07 / (0.4 + far)
		_far[index] = far
		_turn[index] = turn
		_high[index] = high
		var c := cos(turn)
		var s := sin(turn)
		var off := _off[index]
		var spot := Vector3(c * far, high, s * far) + off
		if speed > 0.05 and not ringed:
			var gap := Vector2(spot.dot(right), spot.dot(up)) - hand
			var near := 1.0 - gap.length_squared() / (REACH * REACH)
			if near > 0.0:
				off += push * (delta * near * 0.6)
				_felt[index] += near * speed * delta * 0.55
		if state == FREE and not ringed and _felt[index] >= _need[index] and _eaten < _room:
			if _flying < most:
				_state[index] = FALLING
				_flying += 1
			else:
				_felt[index] = _need[index] * 0.5         # 자리가 없으면 다시 저어야 한다. 줄을 세워 두면 손을 뗀 뒤에 한꺼번에 떨어진다
		_off[index] = off * calm_down
		var glow := clampf(1.25 - far, 0.0, 1.0) * warm
		var tint := _tint[index].lerp(Color(HOT, 1.0), glow)
		var wide := size * long * (1.0 if index & 1 else -1.0)         # 덩이마다 뒤집어, 같은 모양이 겹쳐 보이지 않게 한다
		var deep := size * 0.62 * (1.0 if index & 2 else -1.0)
		_buffer[at] = -s * wide
		_buffer[at + 1] = 0.0
		_buffer[at + 2] = c * deep
		_buffer[at + 3] = spot.x
		_buffer[at + 4] = 0.0
		_buffer[at + 5] = size * (0.7 if index & 4 else -0.7)
		_buffer[at + 6] = 0.0
		_buffer[at + 7] = spot.y
		_buffer[at + 8] = c * wide
		_buffer[at + 9] = 0.0
		_buffer[at + 10] = s * deep
		_buffer[at + 11] = spot.z
		_buffer[at + 12] = tint.r
		_buffer[at + 13] = tint.g
		_buffer[at + 14] = tint.b
		_buffer[at + 15] = tint.a * (1.0 + glow) * shown
	multimesh.buffer = _buffer


func _vanish(index: int) -> void:
	_state[index] = GONE
	for slot: int in range(16):
		_buffer[index * 16 + slot] = 0.0
