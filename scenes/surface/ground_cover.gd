extends RefCounted
## 발치에 까는 작은 것들(풀포기, 조약돌, 얼음 조각, 설탕 조각, 종잇조각…). 셈으로 만든 가벼운 그물이다.
## 아래쪽 색에서 위쪽 색으로 물들인다. 크기는 약 1 m.

static var _made: Dictionary = {}


static func mesh(kind: String, low: Color, high: Color) -> ArrayMesh:
	var key := "%s|%s|%s" % [kind, low.to_html(), high.to_html()]
	if _made.has(key):
		return _made[key]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var random := RandomNumberGenerator.new()
	random.seed = hash(kind)
	match kind:
		"grass":
			for index: int in range(7):
				var turn := TAU * index / 7.0 + random.randf() * 0.6
				_blade(tool, Vector3(cos(turn), 0, sin(turn)), random.randf_range(0.45, 0.85), random.randf_range(0.18, 0.42), 0.075, low, high)
		"curl":
			for index: int in range(4):
				var turn := TAU * index / 4.0 + random.randf()
				_blade(tool, Vector3(cos(turn), 0, sin(turn)), random.randf_range(0.5, 0.8), random.randf_range(0.5, 0.7), 0.1, low, high)
		"daisy":
			_blade(tool, Vector3(0.2, 0, 0.1), 0.52, 0.05, 0.035, low, low)
			_ball(tool, Vector3(0.012, 0.54, 0.006), Vector3(0.075, 0.05, 0.075), Color("#f0b429"), Color("#f7cf5c"), 6, 3)
			for index: int in range(7):
				var turn := TAU * index / 7.0
				_ball(tool, Vector3(cos(turn) * 0.13, 0.53, sin(turn) * 0.13), Vector3(0.075, 0.022, 0.075), high.darkened(0.08), high, 5, 2)
		"pebble":
			_ball(tool, Vector3(0, 0.10, 0), Vector3(0.34, 0.22, 0.28), low, high, 8, 4)
			_ball(tool, Vector3(0.42, 0.05, 0.12), Vector3(0.17, 0.12, 0.15), low, high, 7, 3)
			_ball(tool, Vector3(-0.22, 0.04, 0.38), Vector3(0.13, 0.09, 0.12), low, high, 6, 3)
		"puff":
			_ball(tool, Vector3(0, 0.12, 0), Vector3(0.36, 0.24, 0.32), low, high, 9, 4)
			_ball(tool, Vector3(0.36, 0.08, 0.06), Vector3(0.22, 0.16, 0.2), low, high, 8, 4)
			_ball(tool, Vector3(-0.3, 0.06, 0.16), Vector3(0.18, 0.13, 0.17), low, high, 7, 3)
		"shard":
			for index: int in range(3):
				var turn := TAU * index / 3.0 + 0.5
				_spike(tool, Vector3(cos(turn) * 0.2, 0, sin(turn) * 0.2), Vector3(cos(turn) * 0.34, random.randf_range(0.5, 0.95), sin(turn) * 0.34), 0.13, low, high)
		"cube":
			_block(tool, Transform3D(Basis.from_euler(Vector3(0.1, 0.4, 0.05)), Vector3(0, 0.17, 0)), 0.36, low, high)
			_block(tool, Transform3D(Basis.from_euler(Vector3(0, 1.1, 0.25)), Vector3(0.42, 0.11, 0.14)), 0.25, low, high)
			_block(tool, Transform3D(Basis.from_euler(Vector3(0.2, 0.2, 0)), Vector3(-0.12, 0.09, 0.4)), 0.2, low, high)
		"peg":
			_ball(tool, Vector3(0, 0.92, 0), Vector3(0.12, 0.12, 0.12), high, high, 8, 4)
			_spike(tool, Vector3.ZERO, Vector3(0, 2.6, 0), 0.07, low, low.lerp(high, 0.6), 0.86)
		"dot":
			for index: int in range(3):
				var turn := TAU * index / 3.0
				var tall := random.randf_range(0.35, 0.8)
				var lean := Vector3(cos(turn) * 0.22, 0, sin(turn) * 0.22)
				_blade(tool, lean.normalized(), tall, 0.16, 0.03, low, low)
				_ball(tool, lean.normalized() * 0.16 + Vector3(0, tall, 0), Vector3(0.075, 0.075, 0.075), high * 1.25, high * 1.5, 6, 3)
		"scrap":
			_sheet(tool, Transform3D(Basis.from_euler(Vector3(0.12, 0.3, 0.1)), Vector3(0, 0.06, 0)), Vector2(0.62, 0.82), low, high)
			_sheet(tool, Transform3D(Basis.from_euler(Vector3(-0.1, 1.5, -0.08)), Vector3(0.4, 0.05, 0.36)), Vector2(0.5, 0.66), low, high)
	# 멀리 있는 포기는 성기게 그리도록 먼 모습도 함께 만든다
	tool.index()
	var draft := ImporterMesh.new()
	draft.add_surface(Mesh.PRIMITIVE_TRIANGLES, tool.commit_to_arrays())
	draft.generate_lods(60.0, 25.0, [])
	var made := draft.get_mesh()
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 0.95
	paint.metallic_specular = 0.15
	paint.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	if kind in ["grass", "curl", "daisy", "scrap", "dot"]:
		paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	made.surface_set_material(0, paint)
	_made[key] = made
	return made


static func _point(tool: SurfaceTool, at: Vector3, normal: Vector3, color: Color) -> void:
	tool.set_normal(normal)
	tool.set_color(color)
	tool.add_vertex(at)


## 휘어진 풀잎. 빛을 부드럽게 받도록 법선은 위를 향한다.
static func _blade(tool: SurfaceTool, way: Vector3, tall: float, bend: float, width: float, low: Color, high: Color) -> void:
	var side := way.cross(Vector3.UP).normalized() * width
	var normal := (Vector3.UP * 1.5 + way * 0.4).normalized()
	var steps := 4
	for index: int in range(steps):
		var a := float(index) / steps
		var b := float(index + 1) / steps
		var pa := way * (0.05 + bend * a * a) + Vector3.UP * tall * a
		var pb := way * (0.05 + bend * b * b) + Vector3.UP * tall * b
		var wa := side * (1.0 - a * a)
		var wb := side * (1.0 - b * b)
		var ca := low.lerp(high, a)
		var cb := low.lerp(high, b)
		_point(tool, pa - wa, normal, ca)
		_point(tool, pb - wb, normal, cb)
		_point(tool, pa + wa, normal, ca)
		if index < steps - 1:
			_point(tool, pa + wa, normal, ca)
			_point(tool, pb - wb, normal, cb)
			_point(tool, pb + wb, normal, cb)


static func _ball(tool: SurfaceTool, at: Vector3, size: Vector3, low: Color, high: Color, around: int, rings: int) -> void:
	var spot := func(ring: int, sector: int) -> Array:
		var a := PI * ring / rings
		var t := TAU * sector / around
		var unit := Vector3(sin(a) * cos(t), cos(a), sin(a) * sin(t))
		return [at + unit * size, (unit / size).normalized(), low.lerp(high, clampf(unit.y * 0.6 + 0.5, 0.0, 1.0))]
	for ring: int in range(rings):
		for sector: int in range(around):
			var a: Array = spot.call(ring, sector)
			var b: Array = spot.call(ring, sector + 1)
			var c: Array = spot.call(ring + 1, sector)
			var d: Array = spot.call(ring + 1, sector + 1)
			for vertex: Array in ([a, b, d] if ring > 0 else []) + ([a, d, c] if ring < rings - 1 or true else []):
				_point(tool, vertex[0], vertex[1], vertex[2])


## 뾰족한 조각(또는 top 비율에서 잘린 막대)
static func _spike(tool: SurfaceTool, base: Vector3, tip: Vector3, radius: float, low: Color, high: Color, cut: float = -1.0) -> void:
	var axis := (tip - base).normalized()
	var u := axis.cross(Vector3(0.3, 0.1, 0.9)).normalized()
	var v := axis.cross(u)
	var sides := 6
	var reach := tip - base
	if cut > 0.0:
		reach = reach * 0.35
	for index: int in range(sides):
		var a := TAU * index / sides
		var b := TAU * (index + 1) / sides
		var ra := (u * cos(a) + v * sin(a)) * radius
		var rb := (u * cos(b) + v * sin(b)) * radius
		var normal := ((ra + rb) * 0.5).normalized()
		if cut > 0.0:
			_point(tool, base + ra, normal, low)
			_point(tool, base + reach + rb * cut, normal, high)
			_point(tool, base + rb, normal, low)
			_point(tool, base + ra, normal, low)
			_point(tool, base + reach + ra * cut, normal, high)
			_point(tool, base + reach + rb * cut, normal, high)
		else:
			var shoulder := base + reach * 0.72
			_point(tool, base + ra * 0.8, normal, low)
			_point(tool, shoulder + rb, normal, low.lerp(high, 0.7))
			_point(tool, base + rb * 0.8, normal, low)
			_point(tool, base + ra * 0.8, normal, low)
			_point(tool, shoulder + ra, normal, low.lerp(high, 0.7))
			_point(tool, shoulder + rb, normal, low.lerp(high, 0.7))
			_point(tool, shoulder + ra, (normal + axis).normalized(), low.lerp(high, 0.7))
			_point(tool, base + reach, (normal + axis).normalized(), high)
			_point(tool, shoulder + rb, (normal + axis).normalized(), low.lerp(high, 0.7))


static func _block(tool: SurfaceTool, where: Transform3D, size: float, low: Color, high: Color) -> void:
	var h := size * 0.5
	for axis: int in range(3):
		for sign_: float in [1.0, -1.0]:
			var normal := Vector3.ZERO
			normal[axis] = sign_
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = 1.0
			var v := normal.cross(u)
			var corners: Array = [normal - u - v, normal - u + v, normal + u + v, normal + u - v]
			for step: int in [0, 1, 2, 0, 2, 3]:
				var corner: Vector3 = corners[step] * h
				_point(tool, where * corner, where.basis * normal, low.lerp(high, clampf(corner.y / size + 0.6, 0.0, 1.0)))


static func _sheet(tool: SurfaceTool, where: Transform3D, size: Vector2, low: Color, high: Color) -> void:
	var a := Vector3(-size.x, 0.05, -size.y) * 0.5
	var b := Vector3(size.x, 0.16, -size.y) * 0.5
	var c := Vector3(size.x, 0.05, size.y) * 0.5
	var d := Vector3(-size.x, 0.16, size.y) * 0.5
	for corner: Array in [[a, low], [b, high], [c, high], [a, low], [c, high], [d, high]]:
		_point(tool, where * (corner[0] as Vector3), Vector3.UP, corner[1])
