extends Node3D
## 지구 우체국 앞의 분류대. 칸 열둘에 주인을 찾은 편지의 봉투가 하나씩 꽂힌다. 앞턱에는 아직 주인을 못 찾은 편지가 쌓여 있다.
## 앞면이 -Z 를 본다. 원점은 땅에 닿는 밑면의 한가운데.

const Ui := preload("res://src/ui/ui_kit.gd")
const Clay := preload("res://scenes/common/clay.gd")
const Crayon := preload("res://scenes/ui/crayon.gd")
const LostMail := preload("res://src/content/lost_mail.gd")

const COLUMNS := 4
const ROWS := 3
const PITCH := Vector2(2.3, 1.72)         ## 칸 하나의 너비와 높이(m)
const FLOOR := 2.3                        ## 맨 아래 칸의 바닥 높이
const DEEP := 1.7
const WIDE := COLUMNS * PITCH.x
const HIGH := ROWS * PITCH.y
const TALL := 9.6                         ## 꼭대기까지의 높이
const WOOD := Color("#c58a56")
const WOOD_DEEP := Color("#9c6538")
const CREAM := Color("#fbf3e0")
const BLOCKS: Array = [[Vector2(-3.5, 0.0), 1.7], [Vector2(0.0, 0.0), 1.7], [Vector2(3.5, 0.0), 1.7]]      ## 걸어 들어갈 수 없는 자리 [옆과 앞뒤, 반지름]

static var _meshes: Dictionary = {}

var _mails: Array = []          ## 꽂힌 봉투들
var _pile: Node3D


func _init() -> void:
	name = "lostrack"
	add_child(_node(_frame()))
	_pile = Node3D.new()
	for index: int in range(4):
		var mail := _node(_mail(Color("#a7a39b"), true))
		mail.transform = Transform3D(Basis.from_euler(Vector3(PI * 0.5, 0.35 - index * 0.27, 0.0)), Vector3(-1.9 + index * 0.13, FLOOR - 0.42 + index * 0.11, -DEEP * 0.5 - 0.62))
		_pile.add_child(mail)
	add_child(_pile)


## 상태에 맞춰 봉투를 꽂는다. 이미 분류대에 꽂힌 만큼(shelf)만 보인다
func fill(state: Dictionary, places: Array) -> void:
	_pile.visible = LostMail.open(state, places) and not LostMail.waiting(state).is_empty()
	var done: Array = state["lost"]["done"]
	for number: int in range(_mails.size(), mini(int(state["lost"]["shelf"]), done.size())):
		_put(number, done[number])


## 새로 주인을 찾은 봉투를 하나씩 꽂는다. 다 꽂는 데 걸리는 시간(초)을 돌려준다
func add_new(state: Dictionary, on_put: Callable = Callable()) -> float:
	var done: Array = state["lost"]["done"]
	var wait := 0.0
	for number: int in range(_mails.size(), done.size()):
		var mail := _put(number, done[number])
		var home := mail.transform
		mail.position += Vector3(0.0, 0.9, -4.0)
		mail.scale = Vector3.ONE * 0.05
		var tween := create_tween()
		tween.tween_interval(wait)
		tween.tween_property(mail, "scale", Vector3.ONE * 1.35, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_interval(0.12)
		tween.tween_property(mail, "transform", home, 0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		if on_put.is_valid():
			tween.tween_callback(on_put)
		wait += 0.5
	return wait + 0.4 if wait > 0.0 else 0.0


func _put(number: int, id: String) -> MeshInstance3D:
	var place: String = LostMail.of(id).get("to", "")
	var mail := _node(_mail(Crayon.STICKS[(place.hash() & 0xFFFF) % Crayon.STICKS.size()], false))
	mail.transform = Transform3D(Basis.from_euler(Vector3(0.16, 0.0, 0.05 * (number % 3 - 1))), hole(number) + Vector3(0.0, 0.0, -0.42))
	add_child(mail)
	_mails.append(mail)
	return mail


## number 번째 칸의 한가운데. 앞에서 볼 때 윗줄 왼쪽부터 찬다(앞에서 보면 +X 가 왼쪽이다)
static func hole(number: int) -> Vector3:
	return Vector3(((COLUMNS - 1) * 0.5 - number % COLUMNS) * PITCH.x, FLOOR + (ROWS - 0.5 - number / COLUMNS) * PITCH.y, 0.0)


static func _node(mesh: Mesh) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = Clay.material("clay")
	return node


# ───────────────────────── 모형 ─────────────────────────

static func _frame() -> ArrayMesh:
	if _meshes.has("frame"):
		return _meshes["frame"]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var middle := FLOOR + HIGH * 0.5
	# 뒤판과 칸막이
	_board(tool, Vector3(0, middle, DEEP * 0.5 - 0.1), Vector3(WIDE, HIGH, 0.2), Color(CREAM.darkened(0.12), 0.72), 0.05)
	for column: int in range(1, COLUMNS):
		_board(tool, Vector3((column - COLUMNS * 0.5) * PITCH.x, middle, 0.0), Vector3(0.16, HIGH, DEEP), WOOD, 0.06)
	for row: int in range(1, ROWS):
		_board(tool, Vector3(0, FLOOR + row * PITCH.y, 0.0), Vector3(WIDE, 0.16, DEEP), WOOD, 0.06)
	# 테두리와 다리
	for side: float in [-1.0, 1.0]:
		_board(tool, Vector3(side * (WIDE * 0.5 + 0.2), (FLOOR + HIGH) * 0.5 + 0.1, 0.0), Vector3(0.44, FLOOR + HIGH + 0.4, DEEP + 0.2), WOOD_DEEP, 0.12)
		_board(tool, Vector3(side * (WIDE * 0.5 + 0.2), 0.12, 0.0), Vector3(0.7, 0.34, DEEP + 0.9), WOOD_DEEP.darkened(0.12), 0.12)
	_board(tool, Vector3(0, FLOOR + HIGH + 0.1, 0.0), Vector3(WIDE + 0.5, 0.36, DEEP + 0.3), WOOD_DEEP, 0.12)
	# 편지를 올려 두는 앞턱과 그 밑의 우편 자루 칸
	_board(tool, Vector3(0, FLOOR - 0.6, -0.55), Vector3(WIDE + 0.3, 0.26, DEEP + 1.3), WOOD, 0.1)
	_board(tool, Vector3(0, (FLOOR - 0.7) * 0.5 + 0.1, 0.1), Vector3(WIDE, FLOOR - 0.8, DEEP - 0.4), Ui.POSTBOX.lerp(CREAM, 0.08), 0.1)
	for index: int in range(3):
		_board(tool, Vector3((index - 1) * 2.9, (FLOOR - 0.7) * 0.5 + 0.1, -DEEP * 0.5 + 0.28), Vector3(2.4, FLOOR - 1.3, 0.12), CREAM, 0.05)
	# 항공우편 줄무늬 차양: 앞으로 비스듬히 내려온다
	var stripes := 12
	var step := (WIDE + 1.1) / stripes
	for index: int in range(stripes):
		var color: Color = [Ui.POSTBOX, CREAM, Ui.AIRBLUE, CREAM][index % 4]
		var x := (index - (stripes - 1) * 0.5) * step
		_board(tool, Vector3(x, FLOOR + HIGH + 0.74, -0.42), Vector3(step, 0.2, DEEP + 1.5), color, 0.06, 0.32)
		_board(tool, Vector3(x, FLOOR + HIGH + 0.18, -DEEP * 0.5 - 1.0), Vector3(step, 0.52, 0.16), color, 0.07, 0.0)
	# 꼭대기의 동그란 소인: 별 하나
	_medal(tool, Vector3(0, TALL - 1.0, -0.2), 0.95)
	var mesh := tool.commit()
	_meshes["frame"] = mesh
	return mesh


## 봉투 한 장. smudged 면 받는 이가 있던 자리가 뿌옇게 뭉개져 있다
static func _mail(stamp: Color, smudged: bool) -> ArrayMesh:
	var key := "%s %s" % [stamp.to_html(), smudged]
	if _meshes.has(key):
		return _meshes[key]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var size := Vector2(1.72, 1.12)
	var paper := CREAM if not smudged else CREAM.darkened(0.1)
	_board(tool, Vector3.ZERO, Vector3(size.x, size.y, 0.12), paper, 0.04)
	var front := -0.075
	for index: int in range(8):
		var color: Color = [Ui.POSTBOX, Ui.AIRBLUE][index % 2]
		for side: float in [-1.0, 1.0]:
			_board(tool, Vector3((index - 3.5) * 0.205, side * (size.y * 0.5 - 0.07), front), Vector3(0.12, 0.09, 0.03), color, 0.01)
	if smudged:
		for index: int in range(3):
			_board(tool, Vector3(-0.1 + index * 0.24, -0.1 + (index % 2) * 0.12, front), Vector3(0.36, 0.26, 0.03), stamp.darkened(index * 0.12), 0.012)
	else:
		_board(tool, Vector3(-0.56, 0.2, front), Vector3(0.36, 0.42, 0.04), stamp, 0.012)
		for index: int in range(2):
			_board(tool, Vector3(0.18, 0.06 - index * 0.2, front), Vector3(0.86 - index * 0.26, 0.055, 0.03), Color("#7c89ad"), 0.01)
	var mesh := tool.commit()
	_meshes[key] = mesh
	return mesh


## 모서리를 둥글린 널빤지. lean 은 앞이 내려가게 기울인 각(라디안)
static func _board(tool: SurfaceTool, at: Vector3, size: Vector3, color: Color, bevel: float, lean: float = 0.0) -> void:
	var half := size * 0.5
	var turn := Basis(Vector3.RIGHT, -lean)
	var spot := func(corner: Vector3, axis: int) -> Vector3:
		var out := corner * (half - Vector3.ONE * bevel)
		out[axis] = corner[axis] * half[axis]
		return at + turn * out
	var way := func(corner: Vector3, axis: int) -> Vector3:
		var out := Vector3.ZERO
		out[axis] = corner[axis]
		return turn * out
	for axis: int in range(3):
		var one := (axis + 1) % 3
		var two := (axis + 2) % 3
		for side: float in [-1.0, 1.0]:
			# 넓은 면
			var ring: Array = []
			for pair: Array in [[-1.0, -1.0], [1.0, -1.0], [1.0, 1.0], [-1.0, 1.0]]:
				var corner := Vector3.ZERO
				corner[axis] = side
				corner[one] = pair[0]
				corner[two] = pair[1]
				ring.append([spot.call(corner, axis), way.call(corner, axis)])
			_quad(tool, ring, color)
			# 모서리: axis 를 따라 뻗은 네 줄 가운데 둘(다른 둘은 side 가 바뀔 때)
			for other: float in [-1.0, 1.0]:
				var low := Vector3.ZERO
				low[one] = side
				low[two] = other
				low[axis] = -1.0
				var high := low
				high[axis] = 1.0
				_quad(tool, [[spot.call(low, one), way.call(low, one)], [spot.call(high, one), way.call(high, one)], [spot.call(high, two), way.call(high, two)], [spot.call(low, two), way.call(low, two)]], color)
	for index: int in range(8):
		var corner := Vector3(1.0 if index & 1 else -1.0, 1.0 if index & 2 else -1.0, 1.0 if index & 4 else -1.0)
		_triangle(tool, [spot.call(corner, 0), way.call(corner, 0)], [spot.call(corner, 1), way.call(corner, 1)], [spot.call(corner, 2), way.call(corner, 2)], color)


## 도톰한 동그라미에 별 하나. 앞뒤에 같은 그림이 있다
static func _medal(tool: SurfaceTool, at: Vector3, radius: float) -> void:
	var around := 28
	for side: float in [-1.0, 1.0]:
		var way := Vector3(0, 0, side)
		for index: int in range(around):
			var one := Vector2.from_angle(TAU * index / around)
			var two := Vector2.from_angle(TAU * (index + 1) / around)
			var rim := func(spin: Vector2, far: float, deep: float) -> Vector3: return at + Vector3(spin.x * far, spin.y * far, side * deep)
			_triangle(tool, [at + way * 0.24, way], [rim.call(one, radius * 0.9, 0.24), way], [rim.call(two, radius * 0.9, 0.24), way], CREAM)
			_quad(tool, [[rim.call(one, radius * 0.9, 0.24), way], [rim.call(two, radius * 0.9, 0.24), way], [rim.call(two, radius, 0.12), Vector3(two.x, two.y, 0)], [rim.call(one, radius, 0.12), Vector3(one.x, one.y, 0)]], Ui.POSTBOX)
			if side > 0.0:
				_quad(tool, [[rim.call(one, radius, 0.12), Vector3(one.x, one.y, 0)], [rim.call(two, radius, 0.12), Vector3(two.x, two.y, 0)], [rim.call(two, radius, -0.12), Vector3(two.x, two.y, 0)], [rim.call(one, radius, -0.12), Vector3(one.x, one.y, 0)]], Ui.POSTBOX)
		for index: int in range(10):
			var spins: Array = [index, index + 1].map(func(number: int) -> Vector3:
				var spin := Vector2.from_angle(PI * 0.5 + number * PI / 5.0) * radius * (0.66 if number % 2 == 0 else 0.29)
				return at + Vector3(spin.x, spin.y, side * 0.27))
			_triangle(tool, [at + way * 0.27, way], [spins[0], way], [spins[1], way], Ui.STAR_DEEP)


static func _quad(tool: SurfaceTool, ring: Array, color: Color) -> void:
	_triangle(tool, ring[0], ring[1], ring[2], color)
	_triangle(tool, ring[0], ring[2], ring[3], color)


## [자리, 바깥쪽] 셋. 바깥에서 볼 때 시계 방향이 되게 차례를 맞춘다
static func _triangle(tool: SurfaceTool, one: Array, two: Array, three: Array, color: Color) -> void:
	var out: Vector3 = one[1] + two[1] + three[1]
	var corners: Array = [one, two, three]
	if (three[0] - one[0]).cross(two[0] - one[0]).dot(out) < 0.0:
		corners = [one, three, two]
	for corner: Array in corners:
		tool.set_color(color)
		tool.set_normal(corner[1])
		tool.add_vertex(corner[0])
