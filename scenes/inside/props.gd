extends RefCounted
## 별빛 우체국 안에만 서는 것들. 가구와 같은 흙으로 빚어 한 방에서 어울린다.
## 바닥에 서는 것은 밑면이 y=0, 벽에 거는 것은 뒤가 z=0 이고 가운데가 원점. 앞은 +Z.

const Clump := preload("res://scenes/inside/clump.gd")
const Skins := preload("res://scenes/inside/skins.gd")

## 이름 → 바닥에서 차지하는 [폭, 깊이]. 벽에 거는 것은 없다
const FEET := {"rack": [1.9, 1.9], "sorting": [3.7, 1.0], "desk": [3.4, 1.3], "scope": [1.3, 1.3]}
const WOOD: Array = [21, 0]
const PALE: Array = [20, 0]
const CREAM: Array = [1, 0]
const NAVY: Array = [14, 0]
const BLUE: Array = [13, 0]
const RED: Array = [7, 0]
const GOLD: Array = [4, 0]
const LETTERS: Array = [[1, 0], [12, 0], [3, 0], [8, 0], [16, 0], [0, 0], [11, 0]]

static var _meshes: Dictionary = {}


static func node(name: String) -> Node3D:
	if not _meshes.has(name):
		var clump: RefCounted = Clump.new()
		clump.grounded = FEET.has(name)
		match name:
			"rack": _rack(clump)
			"sorting": _sorting(clump)
			"desk": _desk(clump)
			"scope": _scope(clump)
			"stamps": _stamps(clump)
			"cards": _cards(clump)
			"horn": _horn(clump)
		_meshes[name] = clump.bake()
	var body := MeshInstance3D.new()
	body.name = name
	body.mesh = _meshes[name]
	return body


## 별의 기억: 엽서를 꽂아 돌려 보는 세 층 회전대
static func _rack(c: RefCounted) -> void:
	c.with(WOOD).move(0, 0, 0).turned([Vector2(0.0, 0.0), Vector2(0.72, 0.0), Vector2(0.76, 0.10), Vector2(0.60, 0.20), Vector2(0.14, 0.26), Vector2(0.0, 0.26)])
	c.with(CREAM).move(0, 0.2, 0).post(0.07, 2.75)
	c.with(GOLD).move(0, 3.02, 0).cut(Clump.star(0.20, 5, 0.5), 0.07, 0.03)
	for tier: int in range(3):
		var high := 0.62 + tier * 0.78
		c.with(BLUE).move(0, high, 0).ring(0.62, 0.035, 30)
		for index: int in range(9):
			var turn := TAU * index / 9.0 + tier * 0.35
			var skin: Array = LETTERS[(index * 2 + tier * 3) % LETTERS.size()]
			c.with(skin).move(sin(turn) * 0.70, high + 0.33, cos(turn) * 0.70, Vector3(-0.13, turn, 0)).box(Vector3(0.20, 0.27, 0.018), 0.012)
			var ink: Array = [NAVY, RED, BLUE, [17, 0], [6, 0], [10, 0]][(index + tier * 2) % 6]
			c.with(ink).move(sin(turn) * 0.722, high + 0.38, cos(turn) * 0.722, Vector3(-0.13, turn, 0)).ball(0.105, 1.0)


## 지워진 편지를 꽂는 분류대. 칸 열둘
static func _sorting(c: RefCounted) -> void:
	c.with(WOOD).move(0, 1.75, -0.36).box(Vector3(1.75, 1.45, 0.07), 0.04)
	for column: int in range(5):
		c.with(WOOD).move(-1.68 + column * 0.84, 1.75, 0).box(Vector3(0.055, 1.45, 0.42), 0.035)
	for row: int in range(4):
		c.with(WOOD).move(0, 0.36 + row * 0.93, 0).box(Vector3(1.78, 0.055, 0.44), 0.035)
	c.with(WOOD).move(0, 0.17, 0).box(Vector3(1.6, 0.16, 0.36), 0.05)
	c.with(CREAM).move(0, 3.42, 0.05).box(Vector3(1.05, 0.21, 0.06), 0.05)
	c.with(RED).move(0, 3.42, 0.12).box(Vector3(0.86, 0.035, 0.02), 0.012)
	var filled: Array = [2, 1, 0, 3, 1, 2, 2, 0, 1, 1, 3, 0]
	for cell: int in range(12):
		for one: int in range(filled[cell]):
			var x := -1.26 + (cell % 4) * 0.84 + (one - 1) * 0.12
			var y := 0.70 + floori(cell / 4.0) * 0.93
			c.with(LETTERS[(cell * 3 + one * 2) % LETTERS.size()]).move(x, y, 0.12, Vector3(0.10, 0.5 - one * 0.22, 0.05)).box(Vector3(0.27, 0.20, 0.014), 0.01)


## 국장님의 책상: 편지 저울, 도장, 잉크, 쌓인 편지, 작은 종
static func _desk(c: RefCounted) -> void:
	c.with(PALE).move(0, 1.18, 0).box(Vector3(1.70, 0.07, 0.65), 0.05)
	for side: float in [-1.0, 1.0]:
		c.with(WOOD).move(side * 1.18, 0.57, 0).box(Vector3(0.44, 0.55, 0.54), 0.06)
		for row: int in range(2):
			c.with(PALE).move(side * 1.18, 0.82 - row * 0.46, 0.53).box(Vector3(0.35, 0.18, 0.03), 0.03)
			c.with(GOLD).move(side * 1.18, 0.82 - row * 0.46, 0.60).ball(0.055)
	c.with(WOOD).move(0, 0.80, -0.35).box(Vector3(0.80, 0.33, 0.04), 0.03)
	for one: int in range(4):          # 쌓인 편지
		c.with(LETTERS[one]).move(-1.10 + one * 0.03, 1.275 + one * 0.05, 0.04, Vector3(0, 0.25 - one * 0.19, 0)).box(Vector3(0.33, 0.022, 0.22), 0.012)
	c.with(RED).move(-1.02, 1.462, 0.05).ball(0.05, 0.5)
	c.with(NAVY).move(-0.25, 1.25, 0.12).turned([Vector2(0.0, 0.0), Vector2(0.15, 0.0), Vector2(0.16, 0.12), Vector2(0.08, 0.18), Vector2(0.0, 0.18)])          # 잉크병
	c.with(CREAM).move(-0.22, 1.38, 0.12, Vector3(0, 0, -0.45)).post(0.022, 0.46, 0.05)          # 깃펜
	c.with(GOLD).move(0.45, 1.25, 0.18).turned([Vector2(0.0, 0.0), Vector2(0.17, 0.0), Vector2(0.15, 0.10), Vector2(0.07, 0.17), Vector2(0.0, 0.18)])          # 종
	c.with(GOLD).move(0.45, 1.47, 0.18).ball(0.035)
	c.with(WOOD).move(1.02, 1.25, 0.02).post(0.13, 0.05)          # 도장
	c.with(RED).move(1.02, 1.29, 0.02).turned([Vector2(0.0, 0.0), Vector2(0.11, 0.0), Vector2(0.06, 0.12), Vector2(0.05, 0.22), Vector2(0.09, 0.32), Vector2(0.0, 0.38)])


## 창가의 망원경
static func _scope(c: RefCounted) -> void:
	for leg: int in range(3):
		var turn := TAU * leg / 3.0 + 0.5
		c.with(WOOD).move(0, 0, 0).bent([Vector3(sin(turn) * 0.55, 0.04, cos(turn) * 0.55), Vector3(sin(turn) * 0.05, 1.32, cos(turn) * 0.05)], 0.05, 8)
	c.with(GOLD).move(0, 1.32, 0).ball(0.12)
	var way := Vector3(0, 0.42, -0.9).normalized()
	c.with(BLUE).move(0, 0, 0).bent([Vector3(0, 1.52, 0) - way * 0.55, Vector3(0, 1.52, 0) + way * 0.45], 0.13, 14)
	c.with(CREAM).move(0, 0, 0).bent([Vector3(0, 1.52, 0) + way * 0.40, Vector3(0, 1.52, 0) + way * 0.95], 0.18, 14)
	c.with(GOLD).move(0, 0, 0).bent([Vector3(0, 1.52, 0) - way * 0.78, Vector3(0, 1.52, 0) - way * 0.5], 0.075, 12)


## 우표첩의 우표를 크게 걸어 둔 판
static func _stamps(c: RefCounted) -> void:
	c.with(WOOD).move(0, 0, 0.05).box(Vector3(1.62, 1.02, 0.05), 0.05)
	c.with([0, 0]).move(0, 0, 0.10).box(Vector3(1.50, 0.90, 0.02), 0.02)
	var inks: Array = [[12, 13], [6, 7], [3, 5], [11, 10], [16, 18], [8, 9], [2, 21], [12, 14], [17, 19], [4, 22], [15, 1], [6, 1]]
	for index: int in range(12):
		var x := -1.12 + (index % 4) * 0.745
		var y := 0.55 - floori(index / 4.0) * 0.55
		c.with(CREAM).move(x, y, 0.13, Vector3(0, 0, sin(index * 2.3) * 0.05)).box(Vector3(0.27, 0.22, 0.012), 0.008)
		c.with([inks[index][0], 0]).move(x, y, 0.145, Vector3(0, 0, sin(index * 2.3) * 0.05)).box(Vector3(0.22, 0.17, 0.008), 0.006)
		c.with([inks[index][1], 0]).move(x + 0.03, y - 0.01, 0.155).ball(0.085, 1.0)


## 줄에 집게로 매단 받은 엽서
static func _cards(c: RefCounted) -> void:
	for row: int in range(2):
		var y := 0.52 - row * 0.92
		var line: Array = []
		for step: int in range(13):
			var t := step / 12.0 * 2.0 - 1.0
			line.append(Vector3(t * 1.75, y - (1.0 - t * t) * 0.13, 0.08))
		c.with(WOOD).move(0, 0, 0).bent(line, 0.016, 6)
		for side: float in [-1.0, 1.0]:
			c.with(GOLD).move(side * 1.75, y, 0.08).ball(0.055)
		for index: int in range(4):
			var t := (index - 1.5) * 0.46 + (0.06 if row == 1 else -0.05)
			var top := y - (1.0 - t * t) * 0.13
			var lean := sin(index * 1.9 + row * 1.3) * 0.07
			c.with(CREAM).move(t * 1.75, top - 0.27, 0.10, Vector3(0, 0, lean)).box(Vector3(0.33, 0.24, 0.012), 0.008)
			c.with([[12, 6, 16, 3, 11, 8, 17, 5][index + row * 4], 0]).move(t * 1.75, top - 0.27, 0.115, Vector3(0, 0, lean)).box(Vector3(0.28, 0.19, 0.006), 0.005)
			c.with([[18, 7, 13, 21, 14, 9, 19, 22][index + row * 4], 0]).move(t * 1.75 + 0.05, top - 0.33, 0.124, Vector3(0, 0, lean)).ball(0.10, 0.75)
			c.with(RED if index % 2 == 0 else BLUE).move(t * 1.75, top - 0.02, 0.12).box(Vector3(0.028, 0.065, 0.028), 0.012)


## 벽에 건 우편 나팔
static func _horn(c: RefCounted) -> void:
	var loop: Array = []
	for step: int in range(25):
		var turn := step / 24.0 * TAU * 1.12
		loop.append(Vector3(cos(turn) * 0.42, sin(turn) * 0.42, 0.12 + step * 0.004))
	loop.append(Vector3(0.18, 0.62, 0.22))
	c.with(GOLD).move(0, 0, 0).bent(loop, 0.05, 10)
	c.with(GOLD).move(0.30, 0.52, 0.22, Vector3(0, 0, -2.0)).turned([Vector2(0.05, 0.0), Vector2(0.09, 0.22), Vector2(0.24, 0.48), Vector2(0.20, 0.48), Vector2(0.06, 0.2)])
	c.with(RED).move(-0.40, -0.12, 0.12).ball(0.09)
