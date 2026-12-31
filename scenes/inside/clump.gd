extends RefCounted
## 점토 덩이를 그 자리에서 빚는다. 방에 놓는 가구와 오브제는 모두 이것으로 만든다: 구운 모형이 없으므로 모양을 얼마든지 바꿔도 앱이 커지지 않는다.
## 단위는 인형과 같다(사람 키 2). 앞은 +Z(방에서 카메라 쪽). 덩이마다 칠(skin)이 있고, 같은 칠끼리 한 겹으로 묶어 그린다.
## 꼭짓점 색의 알파에는 구운 모형처럼 그늘을 적는다(clay.gdshader).

const Skins := preload("res://scenes/inside/skins.gd")
const FINE := 14                    ## 둥근 것을 한 바퀴 나누는 수

var at := Transform3D.IDENTITY      ## 지금부터 붙이는 덩이의 자리
var skin: Array = [0, 0]            ## 지금부터 붙이는 덩이의 칠 [잉크, 포장지]
var dim := 1.0                      ## 지금부터 붙이는 덩이의 밝기(안쪽, 밑면)
var grounded := true                ## 바닥에 서는 것인가. 벽이나 천장에 거는 것은 밑이 어두워지지 않는다
var _layers: Dictionary = {}        ## {칠: {"v", "n", "c", "i"}}
var _open: Dictionary
var _ink := Color.WHITE


# ── 붙이는 자리와 칠 ──

func with(next: Array, light: float = 1.0) -> RefCounted:
	skin = next
	dim = light
	return self


func move(x: float, y: float, z: float, turn: Vector3 = Vector3.ZERO) -> RefCounted:
	at = Transform3D(Basis.from_euler(turn), Vector3(x, y, z))
	return self


func _begin() -> void:
	var key := Skins.key_of(skin)
	if not _layers.has(key):
		_layers[key] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "i": PackedInt32Array()}
	_open = _layers[key]
	_ink = Skins.vertex_ink(skin)


func _dot(point: Vector3, normal: Vector3) -> int:
	var here := at * point
	var way := (at.basis * normal).normalized()
	_open["v"].append(here)
	_open["n"].append(way)
	# 바닥에 가까울수록, 아래를 볼수록 그늘진다
	var shade := (lerpf(0.55, 1.0, smoothstep(-0.05, 0.7, here.y)) if grounded else 1.0) * lerpf(0.62, 1.0, smoothstep(-1.0, 0.1, way.y)) * dim
	var ink := _ink
	ink.a = clampf(shade, 0.0, 1.0)
	_open["c"].append(ink)
	return _open["v"].size() - 1


## 겉이 언제나 바깥을 보게 한다(고도의 앞면은 시계 방향)
func _tri(a: int, b: int, c: int) -> void:
	var spots: PackedVector3Array = _open["v"]
	var ways: PackedVector3Array = _open["n"]
	var face := (spots[b] - spots[a]).cross(spots[c] - spots[a])
	if face.length_squared() < 1e-12:
		return
	var out := face.dot(ways[a] + ways[b] + ways[c]) > 0.0
	_open["i"].append(a)
	_open["i"].append(c if out else b)
	_open["i"].append(b if out else c)


## 네 점을 두 세모로. 밖에서 볼 때 시계 방향(고도의 앞면)
func _quad(a: int, b: int, c: int, d: int) -> void:
	_tri(a, b, c)
	_tri(a, c, d)


# ── 덩이 ──

## 모서리가 둥근 상자. half 는 반 크기, r 은 모서리 반지름
func box(half: Vector3, r: float = 0.08) -> RefCounted:
	_begin()
	r = minf(r, minf(half.x, minf(half.y, half.z)) * 0.98)
	var steps := 1 if r < 0.07 else 2
	var inner := half - Vector3.ONE * r
	for axis: int in range(3):
		for sign_: float in [-1.0, 1.0]:
			var u := (axis + 1) % 3
			var v := (axis + 2) % 3
			var us := _marks(inner[u], r, steps)
			var vs := _marks(inner[v], r, steps)
			var first: int = _open["v"].size()
			for vv: float in vs:
				for uu: float in us:
					var p := Vector3.ZERO
					p[axis] = half[axis] * sign_
					p[u] = uu
					p[v] = vv
					var core := p.clamp(-inner, inner)
					var way := (p - core).normalized()
					_dot(core + way * r, way)
			var wide := us.size()
			for j: int in range(vs.size() - 1):
				for i: int in range(wide - 1):
					var a := first + j * wide + i
					if sign_ > 0.0:
						_quad(a, a + wide, a + wide + 1, a + 1)
					else:
						_quad(a, a + 1, a + wide + 1, a + wide)
	return self


static func _marks(inner: float, r: float, steps: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for step: int in range(steps, -1, -1):
		out.append(-inner - r * tan(PI * 0.25 * step / steps))
	for step: int in range(steps + 1):
		out.append(inner + r * tan(PI * 0.25 * step / steps))
	return out


## 돌려 빚은 것. profile 은 [반지름, 높이]를 아래에서 위로. 꺾인 곳은 round 만큼 둥글린다
func turned(profile: Array, sides: int = FINE, round_: float = 0.05) -> RefCounted:
	_begin()
	var line := _rounded(profile, round_)
	var rings: Array = []
	for index: int in range(line.size()):
		var before: Vector2 = line[maxi(index - 1, 0)]
		var after: Vector2 = line[mini(index + 1, line.size() - 1)]
		var along := (after - before).normalized()
		var way := Vector2(along.y, -along.x)
		if index == 0 and line[0].x < 0.001:
			way = Vector2(0, -1)
		elif index == line.size() - 1 and line[index].x < 0.001:
			way = Vector2(0, 1)
		var ring: Array = []
		for side: int in range(sides + 1):
			var angle := TAU * side / sides
			var out := Vector3(cos(angle), 0, sin(angle))
			ring.append(_dot(out * line[index].x + Vector3.UP * line[index].y, out * way.x + Vector3.UP * way.y))
		rings.append(ring)
	for index: int in range(rings.size() - 1):
		for side: int in range(sides):
			_quad(rings[index][side], rings[index][side + 1], rings[index + 1][side + 1], rings[index + 1][side])
	return self


## 꺾인 곳을 둥글게 다듬은 옆모습
static func _rounded(points: Array, r: float) -> PackedVector2Array:
	var out := PackedVector2Array([points[0]])
	for index: int in range(1, points.size() - 1):
		var here: Vector2 = points[index]
		var back: Vector2 = points[index - 1] - here
		var on: Vector2 = points[index + 1] - here
		var cut := minf(r, minf(back.length(), on.length()) * 0.46)
		if cut < 0.004 or absf(back.normalized().dot(on.normalized())) > 0.985:
			out.append(here)
			continue
		var from := here + back.normalized() * cut
		var to := here + on.normalized() * cut
		for step: int in range(4):
			var t := step / 3.0
			out.append(from.lerp(here, t).lerp(here.lerp(to, t), t))
	out.append(points[-1])
	return out


func ball(r: float, squash: float = 1.0) -> RefCounted:
	var profile: Array = []
	for step: int in range(9):
		var angle := PI * (step / 8.0 - 0.5)
		profile.append(Vector2(maxf(cos(angle), 0.0) * r, sin(angle) * r * squash))
	return turned(profile, FINE, 0.0)


## 밑면이 y=0 인 기둥
func post(r: float, high: float, top: float = -1.0, round_: float = 0.05, sides: int = FINE) -> RefCounted:
	var upper := r if top < 0.0 else top
	return turned([Vector2(0, 0), Vector2(r, 0), Vector2(upper, high), Vector2(0, high)], sides, round_)


## 고리. big 은 가운데까지, small 은 굵기
func ring(big: float, small: float, sides: int = 18) -> RefCounted:
	_begin()
	var rows: Array = []
	for index: int in range(sides + 1):
		var angle := TAU * index / sides
		var out := Vector3(cos(angle), 0, sin(angle))
		var row: Array = []
		for side: int in range(9):
			var turn := TAU * side / 8.0
			var way := out * cos(turn) + Vector3.UP * sin(turn)
			row.append(_dot(out * big + way * small, way))
		rows.append(row)
	for index: int in range(sides):
		for side: int in range(8):
			_quad(rows[index][side], rows[index + 1][side], rows[index + 1][side + 1], rows[index][side + 1])
	return self


## 구부러진 막대. 끝은 둥글다
func bent(points: Array, r: float, sides: int = 8) -> RefCounted:
	_begin()
	var rows: Array = []
	var side_way := Vector3.RIGHT
	for index: int in range(points.size()):
		var along: Vector3 = (points[mini(index + 1, points.size() - 1)] - points[maxi(index - 1, 0)]).normalized()
		if absf(along.dot(side_way)) > 0.95:
			side_way = Vector3.FORWARD
		side_way = (side_way - along * side_way.dot(along)).normalized()
		var up := along.cross(side_way)
		var row: Array = []
		for side: int in range(sides + 1):
			var turn := TAU * side / sides
			var way := side_way * cos(turn) + up * sin(turn)
			row.append(_dot(points[index] + way * r, way))
		rows.append(row)
	for index: int in range(rows.size() - 1):
		for side: int in range(sides):
			_quad(rows[index][side], rows[index][side + 1], rows[index + 1][side + 1], rows[index + 1][side])
	var keep := at
	for end: int in [0, points.size() - 1]:
		at = keep * Transform3D(Basis.IDENTITY, points[end])
		var profile: Array = []
		for step: int in range(5):
			var angle := PI * (step / 4.0 - 0.5)
			profile.append(Vector2(maxf(cos(angle), 0.0) * r, sin(angle) * r))
		turned(profile, sides, 0.0)
	at = keep
	return self


## 납작하게 오린 것(별, 하트, 구름…). 그림은 XY 평면에 서 있고 두께는 Z. 테두리를 round 만큼 둥글린다
func cut(outline: PackedVector2Array, thick: float, round_: float = 0.05) -> RefCounted:
	_begin()
	if Geometry2D.is_polygon_clockwise(outline):
		outline = outline.duplicate()
		outline.reverse()
	var many := outline.size()
	var outs: Array = []                  # 꼭짓점마다 바깥쪽
	for index: int in range(many):
		var before := (outline[index] - outline[posmod(index - 1, many)]).normalized()
		var after := (outline[(index + 1) % many] - outline[index]).normalized()
		var mean := Vector2(before.y, -before.x) + Vector2(after.y, -after.x)
		outs.append(mean.normalized() if mean.length() > 0.01 else Vector2(before.y, -before.x))
	round_ = minf(round_, thick * 0.49)
	var half := thick * 0.5
	var rows: Array = []
	# 뒷면 테두리에서 옆을 돌아 앞면 테두리까지. [안으로 들어간 만큼, z, 바깥쪽, z 쪽]
	for step: Array in [[1.0, -half, 0.0, -1.0], [0.3, -half + round_ * 0.3, 0.7, -0.7], [0.0, -half + round_, 1.0, 0.0], [0.0, half - round_, 1.0, 0.0], [0.3, half - round_ * 0.3, 0.7, 0.7], [1.0, half, 0.0, 1.0]]:
		var row: Array = []
		for index: int in range(many + 1):
			var out: Vector2 = outs[index % many]
			var p := outline[index % many] - out * round_ * float(step[0])
			row.append(_dot(Vector3(p.x, p.y, step[1]), Vector3(out.x * step[2], out.y * step[2], step[3])))
		rows.append(row)
	for index: int in range(rows.size() - 1):
		for side: int in range(many):
			_quad(rows[index][side], rows[index + 1][side], rows[index + 1][side + 1], rows[index][side + 1])
	var flat := PackedVector2Array()
	for index: int in range(many):
		flat.append(outline[index] - outs[index] * round_)
	var tris := Geometry2D.triangulate_polygon(outline)          # 안으로 당긴 테두리는 홈에서 스스로를 넘을 수 있다. 처음 그림으로 나눈다
	for face: int in [0, 1]:
		var first: int = _open["v"].size()
		for p: Vector2 in flat:
			_dot(Vector3(p.x, p.y, half if face == 1 else -half), Vector3(0, 0, 1 if face == 1 else -1))
		for index: int in range(0, tris.size(), 3):
			var a := first + tris[index]
			var b := first + tris[index + 1]
			var c := first + tris[index + 2]
			var turn := (flat[tris[index + 1]] - flat[tris[index]]).cross(flat[tris[index + 2]] - flat[tris[index]])
			if (turn > 0.0) == (face == 1):
				_tri(a, c, b)
			else:
				_tri(a, b, c)
	return self


## 눕혀 놓은 납작한 것(깔개, 상판). 밑면이 y=0
func lay(outline: PackedVector2Array, thick: float, round_: float = 0.05) -> RefCounted:
	var keep := at
	at = keep * Transform3D(Basis.from_euler(Vector3(-PI * 0.5, 0, 0)), Vector3(0, thick * 0.5, 0))
	cut(outline, thick, round_)
	at = keep
	return self


# ── 오려 낼 그림 ──

static func star(r: float, points: int = 5, deep: float = 0.52) -> PackedVector2Array:
	var out := PackedVector2Array()
	for index: int in range(points * 2):
		var far := r if index % 2 == 0 else r * deep
		var here := Vector2.UP.rotated(PI * index / points) * far * Vector2(1, -1)
		var before := Vector2.UP.rotated(PI * (index - 1) / points) * (r * deep if index % 2 == 0 else r) * Vector2(1, -1)
		var after := Vector2.UP.rotated(PI * (index + 1) / points) * (r * deep if index % 2 == 0 else r) * Vector2(1, -1)
		if index % 2 == 0:                    # 끝은 뭉툭하게
			for t: float in [0.22, 0.0, -0.22]:
				out.append(here.lerp(before if t > 0.0 else after, absf(t)) * (0.93 if t == 0.0 else 1.0))
		else:
			out.append(here)
	return out


static func heart(r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for index: int in range(28):
		var t := TAU * (index + 0.5) / 28.0
		out.append(Vector2(16.0 * pow(sin(t), 3.0), 13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t) + 2.0) / 16.5 * r)
	return out


static func circle(r: float, sides: int = 22, squash: float = 1.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for index: int in range(sides):
		out.append(Vector2(cos(TAU * index / sides), sin(TAU * index / sides) * squash) * r)
	return out


## 꽃잎이나 조개처럼 둘레가 볼록볼록한 것
static func petals(r: float, many: int = 6, deep: float = 0.16) -> PackedVector2Array:
	var out := PackedVector2Array()
	for index: int in range(many * 6):
		var angle := TAU * index / (many * 6)
		out.append(Vector2(cos(angle), sin(angle)) * r * (1.0 - deep + deep * absf(sin(angle * many * 0.5)) * 1.0))
	return out


static func oblong(half: Vector2, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	r = minf(r, minf(half.x, half.y) * 0.98)
	for corner: int in range(4):
		var middle := (half - Vector2.ONE * r) * Vector2(1 if corner in [0, 3] else -1, 1 if corner in [0, 1] else -1)
		for step: int in range(5):
			out.append(middle + Vector2.RIGHT.rotated(PI * 0.5 * (corner + step / 4.0)) * r)
	return out


## 납작한 밑 위에 뭉게뭉게. half 안에 꼭 찬다
static func cloud(half: Vector2) -> PackedVector2Array:
	var bumps: Array = [[-0.62, -0.30, 0.38], [-0.20, 0.22, 0.56], [0.34, 0.10, 0.50], [0.68, -0.34, 0.32]]
	var out := PackedVector2Array()
	for index: int in range(40):
		var angle := TAU * index / 40.0
		var way := Vector2(cos(angle), sin(angle))
		var far := 0.0
		for bump: Array in bumps:
			var c := Vector2(bump[0], bump[1])
			var along := c.dot(way)
			var gap: float = float(bump[2]) * float(bump[2]) - (c.length_squared() - along * along)
			if gap > 0.0:
				far = maxf(far, along + sqrt(gap))
		var p := way * maxf(far, 0.3)
		p.y = maxf(p.y, -0.62)
		out.append(Vector2(p.x, (p.y + 0.62) / 1.40 * 2.0 - 1.0) * half)
	return out


## 초승달
static func moon(r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for step: int in range(17):
		out.append(Vector2.RIGHT.rotated(deg_to_rad(50.0 + 260.0 * step / 16.0)) * r)
	for step: int in range(1, 12):
		out.append(Vector2(r * 0.42, 0) + Vector2.RIGHT.rotated(deg_to_rad(284.0 - 208.0 * step / 12.0)) * r * 0.80)
	return out


## 위가 둥근 문 모양
static func arch(half: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array([Vector2(-half.x, -half.y), Vector2(half.x, -half.y)])
	var spring := half.y - half.x
	for step: int in range(13):
		out.append(Vector2(0, spring) + Vector2.RIGHT.rotated(PI * step / 12.0) * half.x)
	return out


## 귀 달린 것(곰)
static func ears(half: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array([Vector2(-half.x, -half.y), Vector2(half.x, -half.y), Vector2(half.x, half.y * 0.42)])
	var ear := half.x * 0.36
	for side: float in [1.0, -1.0]:
		var middle := Vector2(half.x * 0.66 * side, half.y - ear)
		for step: int in range(9):
			var turn := -20.0 + 200.0 * step / 8.0
			out.append(middle + Vector2.RIGHT.rotated(deg_to_rad(turn)) * ear)
		if side > 0.0:
			out.append(Vector2(half.x * 0.24, half.y * 0.62))
			out.append(Vector2(-half.x * 0.24, half.y * 0.62))
	out.append(Vector2(-half.x, half.y * 0.42))
	return out


static func house(half: Vector2) -> PackedVector2Array:
	return PackedVector2Array([Vector2(-half.x, -half.y), Vector2(half.x, -half.y), Vector2(half.x, half.y * 0.3), Vector2(half.x * 0.08, half.y), Vector2(-half.x * 0.08, half.y), Vector2(-half.x, half.y * 0.3)])


static func leaf(half: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for step: int in range(10):
		var t := step / 9.0
		out.append(Vector2(sin(PI * pow(t, 0.8)) * half.x + 0.012, lerpf(-half.y, half.y, t)))
	for step: int in range(10):
		var t := 1.0 - step / 9.0
		out.append(Vector2(-sin(PI * pow(t, 0.8)) * half.x - 0.012, lerpf(-half.y, half.y, t)))
	return out


# ── 굳히기 ──

## 따로 빚은 덩이를 옮겨 붙인다
func take(other: RefCounted, spot: Transform3D) -> void:
	for key: String in other._layers:
		var from: Dictionary = other._layers[key]
		if not _layers.has(key):
			_layers[key] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "i": PackedInt32Array()}
		var to: Dictionary = _layers[key]
		var first: int = to["v"].size()
		for index: int in range(from["v"].size()):
			to["v"].append(spot * from["v"][index])
			to["n"].append((spot.basis * from["n"][index]).normalized())
		to["c"].append_array(from["c"])
		for index: int in from["i"]:
			to["i"].append(first + index)


## 칠마다 한 겹인 모형
func bake() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for key: String in _layers:
		var layer: Dictionary = _layers[key]
		if layer["i"].is_empty():
			continue
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = layer["v"]
		arrays[Mesh.ARRAY_NORMAL] = layer["n"]
		arrays[Mesh.ARRAY_COLOR] = layer["c"]
		arrays[Mesh.ARRAY_INDEX] = layer["i"]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, Skins.material(key))
	return mesh
