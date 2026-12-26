extends MultiMeshInstance3D
## 점토 연기 덩이. 몽글몽글 부풀었다가 작아지며 사라진다. 흐려지지 않으므로 찰흙 인형 곁에서도 같은 재질로 보인다.
## glowing 으로 만들면 불티가 된다.

var floor_radius := 0.0        ## 0 보다 크면 원점에서 이 거리 아래(땅속)로 내려가지 않는다

var _count := 0
var _next := 0
var _spots := PackedVector3Array()
var _ways := PackedVector3Array()
var _ages := PackedFloat32Array()
var _lives := PackedFloat32Array()
var _sizes := PackedFloat32Array()
var _drags := PackedFloat32Array()
var _rises := PackedFloat32Array()
var _colors := PackedColorArray()
var _buffer := PackedFloat32Array()
var _busy := false


func setup(count: int, glowing: bool = false) -> Node3D:
	_count = count
	_spots.resize(count)
	_ways.resize(count)
	_ages.resize(count)
	_lives.resize(count)
	_sizes.resize(count)
	_drags.resize(count)
	_rises.resize(count)
	_colors.resize(count)
	_buffer.resize(count * 16)
	_ages.fill(1.0)
	_lives.fill(0.5)
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 8 if glowing else 14
	ball.rings = 4 if glowing else 7
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = ball
	multimesh.instance_count = count
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	if glowing:
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.albedo_color = Color(1.6, 1.6, 1.6)
	else:
		paint.roughness = 1.0
		paint.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
		paint.albedo_color = Color(0.93, 0.93, 0.95)
		paint.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	material_override = paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3.ONE * -600.0, Vector3.ONE * 1200.0)
	visible = false
	return self


## rise: 위로 뜨는 빠르기(m/s²). 원점에서 멀어지는 쪽이 위다.
func puff(at: Vector3, way: Vector3, size: float, life: float, color: Color, drag: float = 1.6, rise: float = 0.0) -> void:
	_spots[_next] = at
	_ways[_next] = way
	_ages[_next] = 0.0
	_lives[_next] = life
	_sizes[_next] = size
	_colors[_next] = color
	_drags[_next] = drag
	_rises[_next] = rise
	_next = (_next + 1) % _count
	_busy = true
	visible = true


func _process(delta: float) -> void:
	if not _busy:
		return
	_busy = false
	for index: int in range(_count):
		var at := index * 16
		var age := _ages[index] + delta
		var life := _lives[index]
		_ages[index] = age
		if age >= life:
			_buffer[at] = 0.0
			_buffer[at + 5] = 0.0
			_buffer[at + 10] = 0.0
			continue
		_busy = true
		var t := age / life
		var way := _ways[index]
		var spot := _spots[index]
		var up := spot.normalized() if floor_radius > 0.0 else Vector3.UP
		way = way * exp(-_drags[index] * delta) + up * _rises[index] * delta
		spot += way * delta
		var size := _sizes[index] * (0.35 + 0.65 * smoothstep(0.0, 0.3, t)) * (1.0 - smoothstep(0.5, 1.0, t))
		if floor_radius > 0.0:
			var low := floor_radius + size * 0.35
			if spot.length() < low:
				spot = spot.normalized() * low
				way -= up * minf(way.dot(up), 0.0)
		_spots[index] = spot
		_ways[index] = way
		var color := _colors[index]
		_buffer[at] = size
		_buffer[at + 3] = spot.x
		_buffer[at + 5] = size * 0.94
		_buffer[at + 7] = spot.y
		_buffer[at + 10] = size
		_buffer[at + 11] = spot.z
		_buffer[at + 12] = color.r
		_buffer[at + 13] = color.g
		_buffer[at + 14] = color.b
		_buffer[at + 15] = 1.0
	multimesh.buffer = _buffer
	visible = _busy
