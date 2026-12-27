extends Node3D
## 오프닝에만 나오는 손바닥만 한 행성. 점토 공 하나에 집과 나무와 이웃을 세운다.
## 땅은 꼭짓점 색으로 칠하고, 집을 세울 자리는 편평하게 깎아 모형의 밑동이 뜨지 않게 한다.

const Clay := preload("res://scenes/common/clay.gd")
const PlanetMap := preload("res://scenes/surface/planet_projection.gd")

var radius := 4.0

var _inks: Array = []           ## [바탕, 밝은 데, 어두운 데, 가장자리]
var _flats: Array = []          ## [{way, near(깎기 시작하는 각의 코사인), high}]
var _sea: Array = []            ## [깊은 물, 얕은 물]. 비었으면 마른 땅
var _lumps := FastNoiseLite.new()
var _patches := FastNoiseLite.new()


## options: flats [[방향, 반지름(m)]], sea [색, 색], bumps(울퉁불퉁한 만큼), rings [[안, 밖, 색], …], tilt(고리의 기울기)
func setup(size: float, inks: Array, options: Dictionary = {}) -> Node3D:
	radius = size
	_inks = inks.map(func(ink: String) -> Color: return Color(ink))
	_sea = options.get("sea", []).map(func(ink: String) -> Color: return Color(ink))
	for flat: Array in options.get("flats", []):
		var wide: float = flat[1]
		_flats.append({"way": (flat[0] as Vector3).normalized(), "near": cos(wide / radius), "high": radius * cos(wide / radius)})
	for noise: FastNoiseLite in [_lumps, _patches]:
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.fractal_octaves = 2
		noise.seed = int(options.get("seed", 5))
	_lumps.frequency = 1.5
	_patches.frequency = 0.85
	_patches.fractal_gain = 0.35
	var ground := MeshInstance3D.new()
	ground.mesh = _ball(float(options.get("bumps", 0.035)))
	ground.material_override = Clay.material("clay")
	if not _sea.is_empty():
		var shore := ShaderMaterial.new()
		shore.shader = preload("res://scenes/title/small_planet.gdshader")
		shore.set_shader_parameter("sand", _inks[3])
		shore.set_shader_parameter("shallow", _sea[1])
		shore.set_shader_parameter("deep", _sea[0])
		ground.material_override = shore
	add_child(ground)
	if options.has("rings"):
		var hoop := MeshInstance3D.new()
		hoop.mesh = _hoop(options["rings"])
		hoop.material_override = Clay.material("clay")
		hoop.rotation = options.get("tilt", Vector3.ZERO)
		add_child(hoop)
	return self


## 그쪽 땅의 높이(가운데에서 잰 거리)
func high(way: Vector3) -> float:
	var out := radius
	for flat: Dictionary in _flats:
		var facing := way.dot(flat["way"])
		if facing > float(flat["near"]):
			out = minf(out, float(flat["high"]) / facing)
	return out


## 땅에 세운다. toward: 바라보는 쪽(행성 좌표), lift: 띄우는 높이
func stand(node: Node3D, way: Vector3, toward: Vector3, size: float = 1.0, lift: float = 0.0) -> Node3D:
	way = way.normalized()
	if node.get_parent() == null:
		add_child(node)
	# 편평한 자리에서는 그 자리의 위쪽으로 선다
	var up := way
	for flat: Dictionary in _flats:
		if way.dot(flat["way"]) > float(flat["near"]):
			up = flat["way"]
	node.transform = Transform3D(PlanetMap.basis_for(up, toward).scaled(Vector3.ONE * size), way * (high(way) + lift))
	return node


func put(model: String, way: Vector3, toward: Vector3, size: float = 1.0) -> Node3D:
	return stand(Clay.prop(model), way, toward, size, -0.03 * size)


# ───────────────────────── 모양 ─────────────────────────

## 물의 깊이. 0 이 해안선이고 물속은 0 보다 작다
func _deep(way: Vector3) -> float:
	if _sea.is_empty():
		return 1.0
	var deep := _patches.get_noise_3dv(way * 1.0 + Vector3(3.1, 0.7, 1.9))
	for flat: Dictionary in _flats:            # 집 둘레는 늘 뭍이다
		deep += smoothstep(float(flat["near"]) - 0.34, float(flat["near"]), way.dot(flat["way"])) * 0.9
	return deep


func _wet(way: Vector3) -> float:
	return smoothstep(0.055, -0.055, _deep(way))


## 뭍의 색. 바다와 모래는 small_planet.gdshader 가 점마다 칠한다
func _paint(way: Vector3) -> Color:
	var here := _patches.get_noise_3dv(way * 1.7 + Vector3(9.0, 4.0, 2.0))
	var ink: Color = _inks[0]
	ink = ink.lerp(_inks[1], smoothstep(0.08, 0.26, here))
	ink = ink.lerp(_inks[2], smoothstep(0.12, 0.32, -here) * 0.7)
	return ink


func _ball(bumps: float) -> ArrayMesh:
	var around := 192 if radius > 7.0 else 104
	var down := int(around * 0.5)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row: int in range(down + 1):
		var fall := PI * row / down
		for column: int in range(around):
			var turn := TAU * column / around
			var way := Vector3(sin(fall) * cos(turn), cos(fall), sin(fall) * sin(turn))
			var out := high(way)
			if out > radius - 0.001:
				out += radius * bumps * _lumps.get_noise_3dv(way) - radius * 0.02 * _wet(way)
				for flat: Dictionary in _flats:      # 깎은 자리의 가장자리는 높이가 이어지게
					out = lerpf(radius, out, smoothstep(float(flat["near"]), float(flat["near"]) - 0.12, way.dot(flat["way"])))
			tool.set_color(Color(_paint(way), 1.0))
			tool.set_uv(Vector2(_deep(way), 0.0))
			tool.add_vertex(way * out)
	for row: int in range(down):
		for column: int in range(around):
			var a := row * around + column
			var b := row * around + (column + 1) % around
			for step: int in [a, b, a + around, b, b + around, a + around]:
				tool.add_index(step)
	tool.generate_normals()
	return tool.commit()


## 토성의 고리: 도톰한 테 여러 겹
func _hoop(bands: Array) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var around := 96
	for band: Array in bands:
		var inner: float = band[0]
		var outer: float = band[1]
		var half := 0.07
		var edge: Array = [Vector2(inner, half), Vector2(outer, half), Vector2(outer, -half), Vector2(inner, -half)]
		var ink := Color(str(band[2]))
		for side: int in range(4):
			var from: Vector2 = edge[side]
			var to: Vector2 = edge[(side + 1) % 4]
			var out := Vector2(-(to - from).y, (to - from).x).normalized()
			for sector: int in range(around):
				var turns: Array = [TAU * sector / around, TAU * (sector + 1) / around]
				var spot := func(at: Vector2, turn: float) -> Vector3: return Vector3(cos(turn) * at.x, at.y, sin(turn) * at.x)
				for corner: Array in [[from, 0], [to, 0], [to, 1], [from, 0], [to, 1], [from, 1]]:
					var turn: float = turns[corner[1]]
					tool.set_color(Color(ink, 1.0))
					tool.set_normal(Vector3(cos(turn) * out.x, out.y, sin(turn) * out.x))
					tool.add_vertex(spot.call(corner[0], turn))
	return tool.commit()
