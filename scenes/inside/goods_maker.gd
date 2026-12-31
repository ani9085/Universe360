extends RefCounted
## 도안(src/content/goods.gd)대로 가구와 오브제를 빚는다. 바닥에 놓는 것은 밑면이 y=0, 벽에 거는 것은 등이 z=0 이고 가운데가 y=0, 천장에 다는 것은 위가 y=0.
## 앞은 +Z(방에서 카메라 쪽). 같은 도안은 한 번만 빚어 함께 쓴다.

const Goods := preload("res://src/content/goods.gd")
const Clump := preload("res://scenes/inside/clump.gd")
const Skins := preload("res://scenes/inside/skins.gd")
const CREAM: Array = [1, 0]
const DARK: Array = [14, 0]
const LEAF: Array = [18, 0]
const EARTH: Array = [22, 0]
const BRASS: Array = [4, 0]
const SPINES: Array = [7, 13, 3, 16, 8, 14, 5, 1, 10, 18]      ## 책등의 색
const LAY := Vector3(PI * 0.5, 0, 0)

static var _made: Dictionary = {}


## 방에 세울 마디. 창문이면 유리 자리(pane)가 따로 있다
static func node(design: Dictionary) -> Node3D:
	var root := Node3D.new()
	var body := MeshInstance3D.new()
	body.name = "body"
	body.mesh = mesh(design)
	body.scale = Vector3.ONE * Goods.scale_of(design)
	root.add_child(body)
	if design["kind"] == Goods.OWN:                  # 조각을 어디에 쌓았든 한가운데로(벽에 거는 것은 등을 벽에) 맞춘다
		var frame := Goods.bounds(design["bits"])
		var middle := frame.get_center()
		body.position = -Vector3(middle.x, middle.y if Goods.place_of(design) == "wall" else 0.0, frame.position.z if Goods.place_of(design) == "wall" else middle.z) * Goods.scale_of(design)
	if design["kind"] == "window":
		var glass := MeshInstance3D.new()
		glass.name = "pane"
		glass.mesh = pane(design)
		glass.scale = body.scale
		glass.position.z = 0.05 * Goods.scale_of(design)
		glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(glass)
	return root


## 보통 크기의 모형
static func mesh(design: Dictionary) -> ArrayMesh:
	var key := Goods.key_of(design)
	if not _made.has(key):
		var clump: RefCounted = Clump.new()
		clump.grounded = Goods.place_of(design) in ["floor", "rug"]
		if design["kind"] == Goods.OWN:
			for bit: Array in design["bits"]:
				_bit(clump, bit)
		else:
			var picks: Array = []
			for index: int in range(design["parts"].size()):
				picks.append(Goods.option(design, index))
			_make(str(design["kind"]), clump, picks, design["skins"])
		_made[key] = clump.bake()
	return _made[key]


## 미리보기에서 만들다 만 모양까지 쌓이지 않게 비운다
static func forget() -> void:
	if _made.size() > 160:
		_made.clear()


static func _make(kind: String, c: RefCounted, o: Array, s: Array) -> void:
	match kind:
		"chair": _chair(c, o, s)
		"sofa": _sofa(c, o, s)
		"table": _table(c, o, s)
		"bed": _bed(c, o, s)
		"shelf": _shelf(c, o, s)
		"drawers": _drawers(c, o, s)
		"lamp": _lamp(c, o, s)
		"rug": _rug(c, o, s)
		"plant": _plant(c, o, s)
		"stove": _stove(c, o, s)
		"cushion": _cushion(c, o, s)
		"tank": _tank(c, o, s)
		"small": _small(c, o, s)
		"frame": _frame(c, o, s)
		"ledge": _ledge(c, o, s)
		"clock": _clock(c, o, s)
		"window": _window(c, o, s)
		"mobile": _mobile(c, o, s)


static func _lit(skin: Array) -> Array:
	return [skin[0], 0, 1]


static func _legs(c: RefCounted, x: float, z: float, high: float, r: float, splay: float = 0.05) -> void:
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			c.move(0, 0, 0).bent([Vector3(sx * (x + splay), r, sz * (z + splay)), Vector3(sx * x, high, sz * z)], r)


# ───────────────────────── 앉고 눕는 것 ─────────────────────────

static func _chair(c: RefCounted, o: Array, s: Array) -> void:
	c.with(s[2])
	match o[2]:
		"four":
			_legs(c, 0.42, 0.40, 0.70, 0.065)
		"post":
			c.move(0, 0, 0).turned([Vector2(0, 0), Vector2(0.44, 0), Vector2(0.44, 0.07), Vector2(0.10, 0.18), Vector2(0.09, 0.60), Vector2(0.22, 0.70), Vector2(0, 0.70)])
		"rocker":
			for side: float in [-0.44, 0.44]:
				var line: Array = []
				for step: int in range(9):
					var t := step / 4.0 - 1.0
					line.append(Vector3(side, 0.06 + 0.13 * t * t, 0.62 * t))
				c.move(0, 0, 0).bent(line, 0.055)
				for z: float in [-0.36, 0.36]:
					c.move(0, 0, 0).bent([Vector3(side, 0.11, z), Vector3(side * 0.95, 0.70, z * 0.95)], 0.052)
		"box":
			c.move(0, 0.34, 0).box(Vector3(0.50, 0.34, 0.48), 0.07)
	c.with(s[1])
	match o[1]:
		"square": c.move(0, 0.74, 0).box(Vector3(0.58, 0.08, 0.56), 0.075)
		"round": c.move(0, 0.66, 0).post(0.60, 0.16, -1.0, 0.07, 20)
		"cushion": c.move(0, 0.76, 0).box(Vector3(0.60, 0.13, 0.58), 0.125)
		"flower": c.move(0, 0.66, 0).lay(Clump.petals(0.66, 7, 0.14), 0.16, 0.07)
	c.with(s[0])
	var lean := Vector3(-0.13, 0, 0)
	match o[0]:
		"round": c.move(0, 1.33, -0.55, lean).cut(Clump.arch(Vector2(0.54, 0.62)), 0.14, 0.06)
		"square": c.move(0, 1.33, -0.55, lean).box(Vector3(0.56, 0.60, 0.075), 0.07)
		"heart": c.move(0, 1.34, -0.55, lean).cut(Clump.heart(0.64), 0.16, 0.07)
		"star": c.move(0, 1.32, -0.55, lean).cut(Clump.star(0.68, 5, 0.58), 0.16, 0.07)
		"ears": c.move(0, 1.34, -0.55, lean).cut(Clump.ears(Vector2(0.54, 0.64)), 0.15, 0.065)
		"shell":
			for index: int in range(5):
				var turn := (index - 2) * 0.36
				c.move(sin(turn) * 0.34, 0.90 + cos(turn) * 0.40, -0.52 - 0.02 * index, Vector3(-0.13, 0, -turn)).box(Vector3(0.15, 0.50 - 0.05 * absf(index - 2), 0.085), 0.08)
		"slats":
			for side: float in [-0.48, 0.48]:
				c.move(0, 0, 0).bent([Vector3(side, 0.70, -0.46), Vector3(side, 1.94, -0.62)], 0.062)
			for index: int in range(3):
				c.move(0, 1.10 + index * 0.33, -0.515 - index * 0.042, lean).box(Vector3(0.47, 0.095, 0.045), 0.044)


static func _sofa(c: RefCounted, o: Array, s: Array) -> void:
	c.with(s[2])
	match o[2]:
		"feet":
			for x: float in [-1.22, 1.22]:
				for z: float in [-0.52, 0.52]:
					c.move(x, 0, z).post(0.09, 0.24, 0.12)
		"box": c.move(0, 0.12, 0).box(Vector3(1.32, 0.12, 0.64), 0.05)
		"sled":
			for x: float in [-1.15, 1.15]:
				c.move(0, 0, 0).bent([Vector3(x, 0.24, 0.60), Vector3(x, 0.06, 0.66), Vector3(x, 0.06, -0.66), Vector3(x, 0.24, -0.60)], 0.055)
	c.with(s[0])
	c.move(0, 0.39, 0.02).box(Vector3(1.38, 0.18, 0.70), 0.10)
	for side: float in [-1.0, 1.0]:
		c.move(side * 0.605, 0.68, 0.10).box(Vector3(0.60, 0.155, 0.62), 0.14)
	match o[0]:
		"low": c.move(0, 0.86, -0.56, Vector3(-0.10, 0, 0)).box(Vector3(1.38, 0.44, 0.17), 0.16)
		"high":
			for side: float in [-1.0, 1.0]:
				c.move(side * 0.69, 1.06, -0.57, Vector3(-0.10, 0, 0)).box(Vector3(0.69, 0.64, 0.17), 0.16)
		"shell":
			for index: int in range(7):
				var off := (index - 3) / 3.0
				c.move(off * 1.17, 0.98 - 0.16 * off * off, -0.56, Vector3(-0.10, 0, -off * 0.16)).box(Vector3(0.215, 0.62 - 0.16 * off * off, 0.17), 0.165)
		"cloud": c.move(0, 1.04, -0.57, Vector3(-0.08, 0, 0)).cut(Clump.cloud(Vector2(1.42, 0.66)), 0.34, 0.15)
		"ears":
			c.move(0, 0.92, -0.57, Vector3(-0.10, 0, 0)).box(Vector3(1.36, 0.50, 0.17), 0.16)
			for side: float in [-1.0, 1.0]:
				c.move(side * 0.98, 1.42, -0.50).ball(0.25)
	c.with(s[1])
	for side: float in [-1.0, 1.0]:
		match o[1]:
			"round": c.move(side * 1.30, 0.62, 0.06).box(Vector3(0.155, 0.40, 0.68), 0.15)
			"square": c.move(side * 1.32, 0.58, 0.06).box(Vector3(0.12, 0.40, 0.68), 0.05)
			"roll":
				c.move(side * 1.32, 0.52, 0.06).box(Vector3(0.10, 0.34, 0.64), 0.06)
				c.move(side * 1.30, 0.90, -0.62, LAY).post(0.17, 1.36, -1.0, 0.08)


static func _bed(c: RefCounted, o: Array, s: Array) -> void:
	c.with(s[2])
	match o[2]:
		"legs":
			for x: float in [-0.92, 0.92]:
				for z: float in [-1.50, 1.50]:
					c.move(x, 0, z).post(0.075, 0.40, 0.095)
			c.move(0, 0.46, 0).box(Vector3(1.03, 0.13, 1.62), 0.06)
		"box": c.move(0, 0.31, 0).box(Vector3(1.03, 0.31, 1.62), 0.07)
		"boat":
			c.move(0, 0.30, 0).box(Vector3(0.98, 0.28, 1.45), 0.20)
			for side: float in [-1.0, 1.0]:
				c.move(0, 0, 0).bent([Vector3(side * 0.62, 0.82, 1.60), Vector3(side * 0.98, 0.62, 1.25), Vector3(side * 1.03, 0.58, 0), Vector3(side * 0.98, 0.62, -1.40)], 0.065)
			c.move(0, 0.55, 1.60).cut(Clump.arch(Vector2(0.64, 0.36)), 0.12, 0.05)
		"cloud":
			c.move(0, 0.30, 0).box(Vector3(0.90, 0.26, 1.50), 0.20)
			for index: int in range(4):
				for side: float in [-1.0, 1.0]:
					c.move(side * 0.80, 0.28, -1.20 + index * 0.80).ball(0.30 if index % 2 == 0 else 0.35, 0.86)
			for x: float in [-0.42, 0.42]:
				c.move(x, 0.28, 1.36).ball(0.32, 0.86)
	c.with(CREAM)
	c.move(0, 0.70, 0.02).box(Vector3(0.96, 0.17, 1.55), 0.12)
	c.move(0, 0.94, -1.12, Vector3(0.10, 0, 0)).box(Vector3(0.62, 0.13, 0.33), 0.125)
	c.with(s[1])
	match o[1]:
		"flat": c.move(0, 0.73, 0.48).box(Vector3(1.01, 0.215, 1.12), 0.12)
		"fold":
			c.move(0, 0.73, 0.52).box(Vector3(1.01, 0.215, 1.08), 0.12)
			c.with(CREAM).move(0, 0.90, -0.52).box(Vector3(1.02, 0.075, 0.20), 0.07)
		"puffy":
			for x: int in range(3):
				for z: int in range(4):
					c.move((x - 1) * 0.66, 0.80, -0.32 + z * 0.56).box(Vector3(0.35, 0.17, 0.30), 0.155)
	c.with(s[0])
	match o[0]:
		"round": c.move(0, 0.96, -1.60).cut(Clump.arch(Vector2(1.03, 0.94)), 0.16, 0.07)
		"square": c.move(0, 0.94, -1.60).box(Vector3(1.03, 0.80, 0.085), 0.08)
		"heart": c.move(0, 1.10, -1.60).cut(Clump.heart(1.02), 0.18, 0.08)
		"star": c.move(0, 1.06, -1.60).cut(Clump.star(1.08, 5, 0.60), 0.18, 0.08)
		"ears": c.move(0, 0.97, -1.60).cut(Clump.ears(Vector2(1.0, 0.95)), 0.17, 0.075)
		"moon": c.move(0.08, 1.08, -1.60, Vector3(0, 0, 0.5)).cut(Clump.moon(0.98), 0.18, 0.08)


static func _cushion(c: RefCounted, o: Array, s: Array) -> void:
	c.with(s[0])
	match o[0]:
		"round": c.move(0, 0, 0).turned([Vector2(0, 0), Vector2(0.42, 0), Vector2(0.50, 0.15), Vector2(0.40, 0.29), Vector2(0, 0.30)], 20, 0.12)
		"square": c.move(0, 0.15, 0).box(Vector3(0.48, 0.15, 0.48), 0.145)
		"heart": c.move(0, 0, 0).lay(Clump.heart(0.54), 0.30, 0.14)
		"star": c.move(0, 0, 0).lay(Clump.star(0.58, 5, 0.62), 0.30, 0.14)
		"flower": c.move(0, 0, 0).lay(Clump.petals(0.52, 6, 0.20), 0.30, 0.14)
	c.with(s[1])
	match o[1]:
		"button": c.move(0, 0.30, 0).ball(0.085, 0.55)
		"tassel":
			for index: int in range(4):
				var turn := PI * 0.25 + PI * 0.5 * index
				var far := 0.60 if o[0] == "square" else 0.50
				c.move(cos(turn) * far, 0.13, sin(turn) * far).ball(0.075)


# ───────────────────────── 놓고 담는 것 ─────────────────────────

static func _table(c: RefCounted, o: Array, s: Array) -> void:
	var far := {"square": Vector2(0.98, 0.64), "round": Vector2(0.50, 0.50), "flower": Vector2(0.48, 0.48), "cloud": Vector2(0.72, 0.36), "star": Vector2(0.42, 0.42)}
	var foot: Vector2 = far[o[0]]
	c.with(s[1])
	match o[1]:
		"four": _legs(c, foot.x, foot.y, 1.02, 0.075, 0.04)
		"post": c.move(0, 0, 0).turned([Vector2(0, 0), Vector2(0.52, 0), Vector2(0.52, 0.08), Vector2(0.13, 0.22), Vector2(0.11, 0.84), Vector2(0.30, 1.01), Vector2(0, 1.01)], 18)
		"panels":
			for side: float in [-1.0, 1.0]:
				c.move(side * foot.x, 0.51, 0).box(Vector3(0.06, 0.51, foot.y + 0.06), 0.05)
			c.move(0, 0.34, 0).box(Vector3(foot.x, 0.09, 0.05), 0.04)
		"stump": c.move(0, 0, 0).turned([Vector2(0, 0), Vector2(foot.y + 0.10, 0), Vector2(foot.y, 0.20), Vector2(foot.y - 0.02, 1.01), Vector2(0, 1.01)], 18, 0.08)
	c.with(s[0])
	match o[0]:
		"square": c.move(0, 1.055, 0).box(Vector3(1.18, 0.065, 0.83), 0.06)
		"round": c.move(0, 0.99, 0).post(0.84, 0.13, -1.0, 0.055, 26)
		"flower": c.move(0, 0.99, 0).lay(Clump.petals(0.85, 7, 0.13), 0.13, 0.055)
		"cloud": c.move(0, 0.99, 0).lay(Clump.cloud(Vector2(1.18, 0.83)), 0.13, 0.055)
		"star": c.move(0, 0.99, 0).lay(Clump.star(0.92, 5, 0.70), 0.13, 0.055)
	c.with(s[2])
	match o[2]:
		"cloth":
			if o[0] == "square":
				c.move(0, 1.122, 0).box(Vector3(0.46, 0.012, 0.845), 0.01)
				for side: float in [-1.0, 1.0]:
					c.move(0, 0.94, side * 0.848).box(Vector3(0.46, 0.19, 0.012), 0.01)
			else:
				c.move(0, 1.112, 0).lay(Clump.petals(0.52, 12, 0.08), 0.022, 0.008)
		"drawer":
			var depth := minf(foot.y + 0.02, 0.6)
			c.move(0, 0.87, 0.02).box(Vector3(minf(foot.x - 0.10, 0.62), 0.125, depth), 0.04)
			c.with(BRASS).move(0, 0.87, depth + 0.07).ball(0.055)
		"shelf": c.move(0, 0.36, 0).box(Vector3(foot.x - 0.02, 0.04, foot.y - 0.02), 0.035)


static func _shelf(c: RefCounted, o: Array, s: Array) -> void:
	var lift := 0.22
	c.with(s[2])
	match o[2]:
		"legs":
			for x: float in [-0.92, 0.92]:
				for z: float in [-0.30, 0.30]:
					c.move(x, 0, z).post(0.05, 0.26, 0.075)
		"box": c.move(0, 0.12, 0).box(Vector3(1.0, 0.12, 0.36), 0.04)
		"wheels":
			for x: float in [-0.80, 0.80]:
				for z: float in [-0.34, 0.34]:
					c.move(x, 0.13, z - 0.04, LAY).post(0.13, 0.08, -1.0, 0.03)
	c.with(s[0])
	var rooms: Array = []                    # 칸 [왼쪽, 오른쪽, 바닥, 천장]
	match o[0]:
		"square", "arch", "house":
			var high := 3.02 if o[0] == "square" else 2.36
			c.move(0, (lift + high) * 0.5, -0.37).box(Vector3(1.02, (high - lift) * 0.5, 0.04), 0.035)
			for side: float in [-1.0, 1.0]:
				c.move(side * 1.03, (lift + high) * 0.5, 0).box(Vector3(0.055, (high - lift) * 0.5, 0.41), 0.05)
			var many := 4 if o[0] == "square" else 3
			for index: int in range(many + 1):
				c.move(0, lift + 0.05 + (high - lift - 0.10) * index / many, 0).box(Vector3(1.03, 0.05, 0.40), 0.045)
				if index < many:
					rooms.append([-0.97, 0.97, lift + 0.10 + (high - lift - 0.10) * index / many, (high - lift - 0.10) / many - 0.10])
			if o[0] == "arch":
				var bow: Array = []
				for step: int in range(13):
					bow.append(Vector3(cos(PI * step / 12.0) * 1.02, high - 0.06 + sin(PI * step / 12.0) * 0.68, 0))
				for z: float in [-0.30, 0.0, 0.30]:
					c.move(0, 0, z).bent(bow, 0.075)
				c.move(0, high + 0.28, -0.36).cut(Clump.arch(Vector2(0.98, 0.36)) if false else _half_round(1.0, 0.66), 0.06, 0.02)
				rooms.append([-0.62, 0.62, high, 0.45])
			elif o[0] == "house":
				for side: float in [-1.0, 1.0]:
					c.move(side * 0.57, high + 0.30, 0, Vector3(0, 0, -side * 0.56)).box(Vector3(0.70, 0.055, 0.45), 0.05)
				c.move(0, high + 0.30, -0.34).cut(PackedVector2Array([Vector2(-1.0, -0.32), Vector2(1.0, -0.32), Vector2(0, 0.32)]), 0.06, 0.02)
				rooms.append([-0.34, 0.34, high, 0.40])
		"stairs":
			for index: int in range(3):
				var x := (index - 1) * 0.72
				var top := 1.14 + index * 0.92
				c.move(x, (lift + top) * 0.5, -0.36).box(Vector3(0.36, (top - lift) * 0.5, 0.045), 0.04)
				for side: float in [-1.0, 1.0]:
					c.move(x + side * 0.335, (lift + top) * 0.5, 0).box(Vector3(0.045, (top - lift) * 0.5, 0.40), 0.04)
				for floor_: int in range(index + 2):
					c.move(x, lift + 0.05 + 0.92 * floor_ - (0.05 if floor_ == index + 1 else 0.0) + (0.0 if floor_ < index + 1 else 0.05), 0).box(Vector3(0.37, 0.05, 0.40), 0.045)
					if floor_ < index + 1:
						rooms.append([x - 0.28, x + 0.28, lift + 0.10 + 0.92 * floor_, 0.76])
	for index: int in range(rooms.size()):
		_goods_on(c, o[1], s[1], rooms[index], index)


static func _half_round(wide: float, high: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for step: int in range(17):
		out.append(Vector2(cos(PI * step / 16.0) * wide, sin(PI * step / 16.0) * high - high * 0.5))
	return out


## 칸 하나에 놓인 것들. room [왼쪽, 오른쪽, 바닥, 높이]
static func _goods_on(c: RefCounted, what: String, skin: Array, room: Array, seed_: int) -> void:
	var from: float = room[0]
	var to: float = room[1]
	var floor_: float = room[2]
	var high: float = room[3]
	match what:
		"books":
			var x := from + 0.04
			var index := seed_ * 3
			while x < to - 0.16:
				var thick: float = [0.055, 0.075, 0.048, 0.066, 0.058][index % 5]
				var tall: float = high * [0.40, 0.36, 0.43, 0.33, 0.39, 0.42, 0.35][index % 7]
				if index % 11 == 7:                    # 기댄 책 하나, 그리고 빈자리
					c.with([SPINES[index % 10], 0]).move(x + 0.12, floor_ + tall * 0.97, 0.02, Vector3(0, 0, 0.24)).box(Vector3(thick, tall, 0.23), 0.02)
					x += 0.34
				else:
					c.with(skin if index % 3 == 0 else [SPINES[(index * 3 + seed_) % 10], 0]).move(x + thick, floor_ + tall, 0.02).box(Vector3(thick, tall, 0.24), 0.02)
					x += thick * 2.0 + 0.012
				index += 1
		"jars":
			var many := maxi(int((to - from) / 0.42), 1)
			for index: int in range(many):
				var x := lerpf(from, to, (index + 0.5) / many)
				var r := 0.145 if (index + seed_) % 2 == 0 else 0.12
				var tall := high * (0.62 if (index + seed_) % 3 != 1 else 0.44)
				c.with(skin if (index + seed_) % 2 == 0 else [SPINES[(index * 3 + seed_ + 1) % 10], 0]).move(x, floor_, 0.04).turned([Vector2(0, 0), Vector2(r, 0), Vector2(r, tall * 0.76), Vector2(r * 0.72, tall * 0.86), Vector2(0, tall * 0.86)], 12, 0.04)
				c.with(CREAM).move(x, floor_ + tall * 0.84, 0.04).post(r * 0.80, tall * 0.15, -1.0, 0.02, 12)
		"toys":
			var many := maxi(int((to - from) / 0.52), 1)
			for index: int in range(many):
				var x := lerpf(from, to, (index + 0.5) / many)
				c.with(skin if (index + seed_) % 2 == 0 else [SPINES[(index * 7 + seed_ * 3) % 10], 0])
				match (index * 2 + seed_) % 5:
					0: c.move(x, floor_ + 0.17, 0.06).ball(0.17)
					1: c.move(x, floor_ + 0.19, 0.08, Vector3(-0.2, 0, 0)).cut(Clump.star(0.21), 0.10, 0.04)
					2:
						c.move(x, floor_ + 0.12, 0.04, Vector3(0, 0.3, 0)).box(Vector3(0.12, 0.12, 0.12), 0.025)
						c.with([SPINES[(index + seed_ + 4) % 10], 0]).move(x + 0.02, floor_ + 0.33, 0.04, Vector3(0, -0.2, 0)).box(Vector3(0.09, 0.09, 0.09), 0.02)
					3: c.move(x, floor_, 0.05).turned([Vector2(0, 0), Vector2(0.12, 0), Vector2(0.10, 0.20), Vector2(0, 0.42)], 12, 0.05)
					4: c.move(x, floor_ + 0.19, 0.08, Vector3(-0.2, 0, 0)).cut(Clump.heart(0.20), 0.10, 0.04)


static func _drawers(c: RefCounted, o: Array, s: Array) -> void:
	c.with(s[2])
	match o[2]:
		"legs":
			for x: float in [-0.76, 0.76]:
				for z: float in [-0.36, 0.36]:
					c.move(x, 0, z).post(0.05, 0.28, 0.075)
		"box": c.move(0, 0.11, 0).box(Vector3(0.84, 0.11, 0.42), 0.04)
		"feet":
			for x: float in [-0.74, 0.74]:
				for z: float in [-0.34, 0.34]:
					c.move(x, 0.12, z).ball(0.125)
	var fronts: Array = []                    # 서랍 앞판 [x, y, 반 폭, 반 높이]
	c.with(s[0])
	match o[0]:
		"two", "three", "post":
			c.move(0, 0.89, -0.02).box(Vector3(0.93, 0.68, 0.48), 0.07)
			c.move(0, 1.555, -0.01).box(Vector3(0.95, 0.045, 0.51), 0.04)
			if o[0] == "post":
				for x: int in range(4):
					for y: int in range(4):
						fronts.append([(x - 1.5) * 0.44, 0.40 + y * 0.31, 0.19, 0.128])
			else:
				var many := 2 if o[0] == "two" else 3
				var high := 1.24 / many
				for index: int in range(many):
					fronts.append([0.0, 0.27 + high * (index + 0.5), 0.80, high * 0.5 - 0.035])
		"chest":
			c.move(0, 0.60, -0.02).box(Vector3(0.93, 0.40, 0.48), 0.06)
			c.move(-0.93, 1.02, -0.02, Vector3(0, 0, -PI * 0.5)).turned([Vector2(0, 0), Vector2(0.49, 0), Vector2(0.49, 1.86), Vector2(0, 1.86)], 22, 0.06)
			c.with(s[1])
			for x: float in [-0.60, 0.60]:
				c.move(x - 0.06, 1.02, -0.02, Vector3(0, 0, -PI * 0.5)).turned([Vector2(0, 0), Vector2(0.505, 0), Vector2(0.505, 0.12), Vector2(0, 0.12)], 22, 0.01)
				c.move(x, 0.60, -0.02).box(Vector3(0.06, 0.405, 0.495), 0.012)
			fronts.append([0.0, 0.98, 0.0, 0.0])
	c.with(s[0], 0.90)
	for front: Array in fronts:
		if front[2] > 0.0:
			c.move(front[0], front[1], 0.47).box(Vector3(front[2], front[3], 0.035), 0.03)
	c.with(s[1])
	for front: Array in fronts:
		var grow := 0.62 if o[0] == "post" else 1.0
		var sides: Array = [0.0] if o[0] != "two" else [-0.42, 0.42]
		for x: float in sides:
			match o[1]:
				"ball": c.move(front[0] + x, front[1], 0.55).ball(0.085 * grow)
				"star": c.move(front[0] + x, front[1], 0.54).cut(Clump.star(0.14 * grow), 0.08, 0.03)
				"heart": c.move(front[0] + x, front[1], 0.54).cut(Clump.heart(0.13 * grow), 0.08, 0.03)
				"ring":
					c.move(front[0] + x, front[1] + 0.03, 0.51).ball(0.045 * grow)
					c.move(front[0] + x, front[1] - 0.05 * grow, 0.54, LAY).ring(0.085 * grow, 0.022 * grow, 14)


# ───────────────────────── 불빛 ─────────────────────────

static func _lamp(c: RefCounted, o: Array, s: Array) -> void:
	c.with(s[2])
	match o[2]:
		"disc": c.move(0, 0, 0).turned([Vector2(0, 0), Vector2(0.36, 0), Vector2(0.36, 0.06), Vector2(0.06, 0.13), Vector2(0, 0.13)], 18, 0.04)
		"three":
			for index: int in range(3):
				var turn := TAU * index / 3.0 + PI * 0.5
				c.move(0, 0, 0).bent([Vector3(cos(turn) * 0.38, 0.045, sin(turn) * 0.38), Vector3(cos(turn) * 0.04, 0.42, sin(turn) * 0.04)], 0.042)
		"box": c.move(0, 0.11, 0).box(Vector3(0.28, 0.11, 0.28), 0.05)
	c.with(s[1])
	var top := 2.12
	var x := 0.0
	match o[1]:
		"straight": c.move(0, 0.05, 0).post(0.045, top - 0.03, -1.0, 0.02, 10)
		"bent":
			var line: Array = [Vector3(-0.22, 0.08, 0), Vector3(-0.28, 1.60, 0)]
			for step: int in range(8):
				var turn := PI * (1.0 - step / 7.0)
				line.append(Vector3(-0.11 + cos(turn) * 0.17, 2.24 + sin(turn) * 0.24, 0))
			c.move(0, 0, 0).bent(line, 0.045)
			x = 0.05
			top = 1.56
		"beads":
			for index: int in range(9):
				c.move(0, 0.22 + index * 0.225, 0).ball(0.125 if index % 2 == 0 else 0.095)
		"short":
			top = 0.72
			c.move(0, 0.05, 0).turned([Vector2(0, 0), Vector2(0.13, 0), Vector2(0.17, 0.26), Vector2(0.06, 0.52), Vector2(0.05, 0.70), Vector2(0, 0.70)], 14, 0.06)
	var warm: Array = Skins.GLOW
	match o[0]:
		"cone":
			c.with(warm).move(x, top + 0.16, 0).ball(0.17)
			c.with(s[0]).move(x, top - 0.02, 0).turned([Vector2(0.415, 0), Vector2(0.43, 0.015), Vector2(0.22, 0.62), Vector2(0.17, 0.63), Vector2(0, 0.63)], 20, 0.02)
			c.with(_lit(s[0])).move(x, top - 0.02, 0).turned([Vector2(0.17, 0.60), Vector2(0.21, 0.60), Vector2(0.413, 0.0)], 20, 0.0)
		"ball": c.with(_lit(s[0])).move(x, top + 0.34, 0).ball(0.38)
		"tulip":
			c.with(warm).move(x, top + 0.20, 0).ball(0.15)
			c.with(s[0])
			for index: int in range(5):
				var turn := TAU * index / 5.0
				c.move(x + cos(turn) * 0.20, top + 0.28, sin(turn) * 0.20, Vector3(0.20, PI * 0.5 - turn, 0)).cut(Clump.leaf(Vector2(0.21, 0.34)), 0.07, 0.03)
		"star": c.with(_lit(s[0])).move(x, top + 0.34, 0).cut(Clump.star(0.45), 0.22, 0.09)
		"moon": c.with(_lit(s[0])).move(x + 0.05, top + 0.36, 0, Vector3(0, 0, 0.4)).cut(Clump.moon(0.42), 0.20, 0.08)
		"paper":
			c.with(_lit(s[0])).move(x, top + 0.34, 0).ball(0.42, 0.86)
			c.with(s[1])
			for index: int in range(3):
				c.move(x, top + 0.18 + index * 0.16, 0).ring([0.375, 0.425, 0.375][index], 0.012, 22)
			c.move(x, top + 0.66, 0).post(0.13, 0.05, -1.0, 0.01)


static func _stove(c: RefCounted, o: Array, s: Array) -> void:
	c.with(s[2])
	match o[2]:
		"legs": _legs(c, 0.40, 0.36, 0.30, 0.055, 0.06)
		"box": c.move(0, 0.12, 0).box(Vector3(0.66, 0.12, 0.58), 0.04)
	c.with(s[0])
	var front := 0.56
	match o[0]:
		"round": c.move(0, 0.24, 0).turned([Vector2(0, 0), Vector2(0.58, 0), Vector2(0.60, 0.90), Vector2(0.52, 0.98), Vector2(0, 0.98)], 22, 0.07)
		"square": c.move(0, 0.72, 0).box(Vector3(0.70, 0.49, 0.54), 0.10)
		"pot":
			c.move(0, 0.24, 0).turned([Vector2(0, 0), Vector2(0.40, 0), Vector2(0.64, 0.38), Vector2(0.42, 0.84), Vector2(0.50, 0.92), Vector2(0.46, 0.99), Vector2(0, 0.99)], 22, 0.10)
			front = 0.58
	c.with(s[1]).move(0, 0.66, front - 0.02).cut(Clump.arch(Vector2(0.27, 0.27)), 0.10, 0.035)
	c.with(Skins.GLOW).move(0, 0.655, front + 0.035).cut(Clump.arch(Vector2(0.19, 0.19)), 0.03, 0.01)
	c.with(s[1])
	for x: float in [-0.065, 0.065]:
		c.move(x, 0.655, front + 0.055).box(Vector3(0.014, 0.19, 0.012), 0.01)
	c.with(s[1])
	match o[1]:
		"straight": c.move(0, 1.18, -0.20).turned([Vector2(0, 0), Vector2(0.13, 0), Vector2(0.13, 0.52), Vector2(0.18, 0.53), Vector2(0.18, 0.62), Vector2(0, 0.62)], 14, 0.02)
		"bent": c.move(0, 0, 0).bent([Vector3(0, 1.10, -0.10), Vector3(0, 1.46, -0.10), Vector3(0, 1.60, -0.16), Vector3(0, 1.66, -0.30), Vector3(0, 1.66, -0.62)], 0.12, 12)
	if o[1] == "none":                    # 굴뚝이 없으면 주전자를 올려 둔다
		_teapot(c, s[1], Vector3(0, 1.21, 0), 1.0)


# ───────────────────────── 꾸미는 것 ─────────────────────────

static func _rug(c: RefCounted, o: Array, s: Array) -> void:
	var outline: PackedVector2Array
	match o[0]:
		"square": outline = Clump.oblong(Vector2(1.76, 1.26), 0.22)
		"round": outline = Clump.circle(1.27, 36)
		"star": outline = Clump.star(1.42, 5, 0.62)
		"flower": outline = Clump.petals(1.29, 8, 0.14)
		"heart": outline = Clump.heart(1.36)
		"cloud": outline = Clump.cloud(Vector2(1.76, 1.26))
	if o[1] == "border":
		c.with(s[1]).move(0, 0, 0).lay(outline, 0.045, 0.02)
		c.with(s[0]).move(0, 0.03, 0).lay(_shrunk(outline, 0.87), 0.03, 0.012)
	else:
		c.with(s[0]).move(0, 0, 0).lay(outline, 0.055, 0.022)
	if o[1] == "fringe":
		c.with(s[1])
		var length := 0.0
		for index: int in range(outline.size()):
			var from := outline[index]
			var to := outline[(index + 1) % outline.size()]
			var span := from.distance_to(to)
			var way := (to - from).normalized().orthogonal()
			while length < span:
				var spot := from.lerp(to, length / maxf(span, 0.001)) - way * 0.055
				c.move(spot.x, 0.028, -spot.y).ball(0.05, 0.6)
				length += 0.20
			length -= span
	c.with(s[2])
	match o[2]:
		"dot": c.move(0, 0.05, 0).lay(Clump.circle(0.42, 26), 0.026, 0.01)
		"ring":
			var rows: Array = [[0.66, 0.045]]
			for row: Array in rows:
				c.move(0, 0.055, 0).ring(row[0], row[1], 34)
		"star": c.move(0, 0.05, 0).lay(Clump.star(0.52), 0.026, 0.01)


static func _shrunk(outline: PackedVector2Array, by: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for point: Vector2 in outline:
		out.append(point * by)
	return out


static func _plant(c: RefCounted, o: Array, s: Array) -> void:
	c.with(s[1])
	match o[1]:
		"round": c.move(0, 0, 0).turned([Vector2(0, 0), Vector2(0.27, 0), Vector2(0.38, 0.46), Vector2(0.42, 0.47), Vector2(0.42, 0.58), Vector2(0.36, 0.58), Vector2(0.34, 0.50), Vector2(0, 0.50)], 20, 0.03)
		"square":
			c.move(0, 0.26, 0).box(Vector3(0.35, 0.26, 0.35), 0.05)
			c.move(0, 0.53, 0).box(Vector3(0.40, 0.05, 0.40), 0.035)
		"wavy": c.move(0, 0, 0).lay(Clump.petals(0.44, 9, 0.13), 0.56, 0.05)
		"feet":
			c.move(0, 0.14, 0).turned([Vector2(0, 0), Vector2(0.24, 0), Vector2(0.42, 0.18), Vector2(0.38, 0.44), Vector2(0.32, 0.44), Vector2(0.30, 0.38), Vector2(0, 0.38)], 20, 0.07)
			for index: int in range(3):
				var turn := TAU * index / 3.0 + PI * 0.5
				c.move(cos(turn) * 0.22, 0.09, sin(turn) * 0.22).ball(0.095)
	c.with(EARTH).move(0, 0.47, 0).post(0.32 if o[1] != "square" else 0.30, 0.09, -1.0, 0.03)
	c.with(s[0])
	match o[0]:
		"cactus":
			c.move(0, 0.44, 0).turned([Vector2(0, 0), Vector2(0.20, 0.02), Vector2(0.23, 0.70), Vector2(0.14, 0.94), Vector2(0, 1.0)], 14, 0.12)
			c.move(0, 0, 0).bent([Vector3(0.12, 0.88, 0), Vector3(0.36, 0.90, 0), Vector3(0.38, 1.14, 0)], 0.085)
			c.move(0, 0, 0).bent([Vector3(-0.12, 0.76, 0.04), Vector3(-0.35, 0.80, 0.04), Vector3(-0.36, 1.00, 0.04)], 0.075)
			c.with([8, 0]).move(0, 1.44, 0).lay(Clump.petals(0.12, 5, 0.3), 0.07, 0.03)
		"round":
			for spot: Array in [[0, 0.84, 0, 0.36], [0.24, 0.74, 0.12, 0.24], [-0.24, 0.76, 0.08, 0.25], [0.04, 1.12, 0.02, 0.25], [0.05, 0.72, 0.26, 0.20]]:
				c.move(spot[0], spot[1], spot[2]).ball(spot[3], 0.92)
		"long":
			for index: int in range(9):
				var turn := TAU * index / 9.0 + 0.3
				var tilt := 0.12 + 0.36 * float(index % 3) / 2.0
				var high := 1.30 - tilt * 0.75
				c.at = Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, tilt), Vector3(sin(turn) * 0.10, 0.48, cos(turn) * 0.10)) * Transform3D(Basis.IDENTITY, Vector3(0, high * 0.5, 0))
				c.cut(Clump.leaf(Vector2(0.115, high * 0.52)), 0.045, 0.02)
		"flower":
			for index: int in range(3):
				var x: float = [-0.17, 0.05, 0.20][index]
				var z: float = [0.05, -0.08, 0.12][index]
				var high: float = [1.02, 1.32, 0.86][index]
				c.with(LEAF).move(0, 0, 0).bent([Vector3(x * 0.4, 0.5, z * 0.4), Vector3(x, high, z)], 0.03, 6)
				c.with(s[0]).move(x, high, z + 0.03, Vector3(-0.35, 0, 0)).cut(Clump.petals(0.19, 6, 0.30), 0.08, 0.035)
				c.with([3, 0]).move(x, high + 0.02, z + 0.085, Vector3(-0.35, 0, 0)).ball(0.06, 0.9)
			c.with(LEAF)
			for side: float in [-1.0, 1.0]:
				c.move(side * 0.15, 0.68, 0.10, Vector3(0.2, 0, -side * 0.9)).cut(Clump.leaf(Vector2(0.075, 0.19)), 0.035, 0.015)
		"tree":
			c.with([21, 0]).move(0, 0.5, 0).post(0.055, 0.70, 0.045, 0.02, 10)
			c.with(s[0])
			for spot: Array in [[0, 1.40, 0, 0.36], [0.19, 1.24, 0.12, 0.23], [-0.21, 1.27, 0.06, 0.24], [0.02, 1.67, 0, 0.22]]:
				c.move(spot[0], spot[1], spot[2]).ball(spot[3], 0.92)
		"mushroom":
			for spot: Array in [[0.0, 0.66, -0.02, 0.36], [0.24, 0.34, 0.12, 0.20], [-0.22, 0.26, 0.14, 0.17]]:
				c.with(CREAM).move(spot[0], 0.50, spot[2]).post(spot[3] * 0.30, spot[1], spot[3] * 0.24, 0.02, 10)
				c.with(s[0]).move(spot[0], 0.44 + spot[1], spot[2]).turned([Vector2(0, 0.02), Vector2(spot[3], 0), Vector2(spot[3] * 0.80, spot[3] * 0.56), Vector2(0, spot[3] * 0.80)], 16, 0.12)
				c.with(CREAM)
				for index: int in range(4):
					var turn := 0.5 + index * 1.45
					c.move(spot[0] + sin(turn) * spot[3] * 0.62, 0.44 + spot[1] + spot[3] * 0.53, spot[2] + cos(turn) * spot[3] * 0.62).ball(spot[3] * 0.15, 0.6)
	c.with(s[2])
	match o[2]:
		"stones":
			for index: int in range(7):
				var turn := TAU * index / 7.0
				c.move(cos(turn) * 0.24, 0.57, sin(turn) * 0.24).ball(0.075, 0.6)
		"ribbon":
			var r := 0.385 if o[1] != "square" else 0.43
			if o[1] == "square":
				c.move(0, 0.30, 0).box(Vector3(0.365, 0.04, 0.365), 0.02)
			else:
				c.move(0, 0.34, 0).ring(r - 0.02, 0.032, 22)
			for side: float in [-1.0, 1.0]:
				c.move(side * 0.10, 0.33, r + 0.02, Vector3(0, 0, side * 0.3)).box(Vector3(0.10, 0.065, 0.03), 0.028)
			c.move(0, 0.33, r + 0.04).ball(0.048)


static func _tank(c: RefCounted, o: Array, s: Array) -> void:
	var lift := 0.0
	c.with(s[2])
	match o[2]:
		"stand":
			lift = 0.88
			_legs(c, 0.34, 0.30, 0.82, 0.05, 0.06)
			c.move(0, 0.82, 0).post(0.52, 0.07, -1.0, 0.03, 20)
		"box":
			lift = 0.88
			c.move(0, 0.44, 0).box(Vector3(0.56, 0.44, 0.44), 0.06)
	var water: Array = [s[0][0], 0, 1]
	var mid := lift + 0.46
	match o[0]:
		"round":
			c.with(water).move(0, lift + 0.35, -0.16).cut(Clump.circle(0.41, 26, 0.76), 0.05, 0.02)
			c.move(0, lift + 0.62, 0).post(0.40, 0.02, -1.0, 0.008, 22)
			c.with(Skins.GLASS).move(0, lift, 0).turned([Vector2(0, 0), Vector2(0.30, 0), Vector2(0.50, 0.34), Vector2(0.38, 0.82), Vector2(0.44, 0.90)], 22, 0.14)
			mid = lift + 0.36
		"square":
			c.with(water).move(0, lift + 0.36, -0.30).box(Vector3(0.53, 0.31, 0.02), 0.015)
			c.move(0, lift + 0.67, 0).box(Vector3(0.53, 0.012, 0.36), 0.01)
			c.with(Skins.GLASS).move(0, lift + 0.42, 0).box(Vector3(0.54, 0.38, 0.385), 0.02)
			c.with(s[2])
			c.move(0, lift + 0.03, 0).box(Vector3(0.58, 0.03, 0.42), 0.025)
			for x: float in [-0.56, 0.56]:
				for z: float in [-0.40, 0.40]:
					c.move(x, lift + 0.44, z).box(Vector3(0.022, 0.42, 0.022), 0.015)
			for y: float in [0.86]:
				for z: float in [-0.40, 0.40]:
					c.move(0, lift + y, z).box(Vector3(0.58, 0.022, 0.022), 0.015)
				for x: float in [-0.56, 0.56]:
					c.move(x, lift + y, 0).box(Vector3(0.022, 0.022, 0.42), 0.015)
			mid = lift + 0.38
		"dome":
			c.with(s[2]).move(0, lift, 0).post(0.50, 0.09, -1.0, 0.03, 22)
			c.with(water).move(0, lift + 0.09, 0).post(0.40, 0.05, -1.0, 0.02, 20)
			c.with(Skins.GLASS).move(0, lift + 0.09, 0).turned([Vector2(0.43, 0), Vector2(0.44, 0.45), Vector2(0.34, 0.78), Vector2(0, 0.90)], 22, 0.20)
	var z := 0.04
	c.with(s[1])
	match o[1]:
		"fish":
			for spot: Array in [[-0.10, 0.02, 1.0], [0.19, 0.16, -0.7]]:
				var g: float = absf(spot[2])
				var way := signf(spot[2])
				c.move(spot[0], mid + spot[1], z).cut(Clump.circle(0.115 * g, 16, 0.66), 0.075, 0.03)
				c.move(spot[0] - way * 0.145 * g, mid + spot[1], z, Vector3(0, 0, way * PI * 0.5)).cut(PackedVector2Array([Vector2(0, -0.06) * g, Vector2(0.075, 0.07) * g, Vector2(-0.075, 0.07) * g]), 0.05, 0.018)
				c.with(DARK).move(spot[0] + way * 0.06 * g, mid + spot[1] + 0.018, z + 0.04).ball(0.016)
				c.with(s[1])
		"jelly":
			c.move(0, mid + 0.06, z).turned([Vector2(0, 0.02), Vector2(0.15, 0), Vector2(0.13, 0.10), Vector2(0, 0.16)], 14, 0.05)
			for index: int in range(4):
				var x := (index - 1.5) * 0.07
				c.move(0, 0, 0).bent([Vector3(x, mid + 0.06, z), Vector3(x + 0.03, mid - 0.04, z), Vector3(x - 0.02, mid - 0.13, z)], 0.016, 6)
		"house":
			c.move(0, mid - 0.10, z).box(Vector3(0.12, 0.11, 0.09), 0.02)
			c.with(CREAM).move(0, mid + 0.075, z).cut(PackedVector2Array([Vector2(-0.18, -0.07), Vector2(0.18, -0.07), Vector2(0, 0.10)]), 0.22, 0.02)
			c.with(Skins.GLOW).move(0, mid - 0.12, z + 0.095).box(Vector3(0.035, 0.05, 0.01), 0.008)
		"planet":
			c.move(0, mid, z).ball(0.15)
			c.with(CREAM).move(0, mid, z, Vector3(0.35, 0, 0.35)).ring(0.23, 0.022, 24)
	c.with([2, 0]).move(0, lift + (0.05 if o[0] != "dome" else 0.13), 0).post(0.28, 0.05, 0.20, 0.03)


static func _teapot(c: RefCounted, skin: Array, spot: Vector3, grow: float) -> void:
	c.with(skin).move(spot.x, spot.y, spot.z)
	c.turned([Vector2(0, 0), Vector2(0.14, 0) * grow, Vector2(0.23, 0.15) * grow, Vector2(0.13, 0.32) * grow, Vector2(0, 0.33) * grow], 16, 0.09 * grow)
	c.move(spot.x, spot.y + 0.35 * grow, spot.z).ball(0.045 * grow)
	c.move(spot.x, spot.y, spot.z).bent([Vector3(0.17, 0.12, 0) * grow, Vector3(0.27, 0.17, 0) * grow, Vector3(0.33, 0.29, 0) * grow], 0.036 * grow)
	c.bent([Vector3(-0.15, 0.25, 0) * grow, Vector3(-0.29, 0.27, 0) * grow, Vector3(-0.30, 0.13, 0) * grow, Vector3(-0.18, 0.08, 0) * grow], 0.026 * grow)


static func _small(c: RefCounted, o: Array, s: Array) -> void:
	c.with(s[1])
	var y := 0.0
	match o[1]:
		"saucer":
			c.move(0, 0, 0).turned([Vector2(0, 0), Vector2(0.20, 0), Vector2(0.33, 0.045), Vector2(0.31, 0.065), Vector2(0.20, 0.03), Vector2(0, 0.03)], 20, 0.015)
			y = 0.03
		"cloth":
			c.move(0, 0, 0).lay(Clump.petals(0.34, 10, 0.10), 0.02, 0.008)
			y = 0.02
	c.with(s[0])
	match o[0]:
		"cup":
			c.move(0, y, 0).turned([Vector2(0, 0), Vector2(0.11, 0), Vector2(0.17, 0.26), Vector2(0.15, 0.26), Vector2(0.14, 0.21), Vector2(0, 0.21)], 16, 0.03)
			c.move(0.20, y + 0.14, 0, LAY).ring(0.07, 0.022, 12)
			c.with([22, 0]).move(0, y + 0.205, 0).post(0.135, 0.012, -1.0, 0.004)
		"teapot": _teapot(c, s[0], Vector3(0, y, 0), 0.95)
		"books":
			for index: int in range(3):
				c.with(s[0] if index == 1 else [SPINES[index * 3], 0]).move([0.0, 0.02, -0.02][index], y + 0.055 + index * 0.11, 0, Vector3(0, [0.12, -0.18, 0.30][index], 0)).box(Vector3(0.24 - index * 0.02, 0.05, 0.17), 0.018)
		"cake":
			c.move(0, y, 0).post(0.24, 0.19, -1.0, 0.03, 20)
			c.with(CREAM).move(0, y + 0.17, 0).lay(Clump.petals(0.26, 9, 0.12), 0.05, 0.02)
			c.with([7, 0]).move(0, y + 0.27, 0).ball(0.055)
			c.with([3, 0]).move(0.12, y + 0.22, 0.05).post(0.014, 0.14, -1.0, 0.005, 8)
			c.with(Skins.GLOW).move(0.12, y + 0.39, 0.05).ball(0.026, 1.4)
		"candle":
			c.move(0, y, 0).post(0.10, 0.27, -1.0, 0.03)
			c.with(Skins.GLOW).move(0, y + 0.345, 0).ball(0.045, 1.55)
		"basket":
			c.move(0, y, 0).turned([Vector2(0, 0), Vector2(0.19, 0), Vector2(0.26, 0.19), Vector2(0.23, 0.20), Vector2(0.20, 0.14), Vector2(0, 0.14)], 18, 0.02)
			var bow: Array = []
			for step: int in range(9):
				bow.append(Vector3(cos(PI * step / 8.0) * 0.24, 0.19 + sin(PI * step / 8.0) * 0.27, 0))
			c.move(0, y, 0).bent(bow, 0.02, 6)
			for index: int in range(4):
				c.with([[7, 0], [5, 0], [17, 0], [3, 0]][index]).move([-0.10, 0.09, 0.01, -0.02][index], y + 0.20, [0.04, 0.07, -0.08, 0.10][index]).ball(0.085)
		"globe":
			c.move(0, y, 0).turned([Vector2(0, 0), Vector2(0.15, 0), Vector2(0.13, 0.05), Vector2(0.025, 0.09), Vector2(0.02, 0.16), Vector2(0, 0.16)], 16, 0.02)
			c.with([12, 0]).move(0, y + 0.36, 0).ball(0.19)
			c.with([18, 0])
			for spot: Array in [[0.4, 0.3, 0.085], [-0.6, -0.1, 0.10], [0.1, -0.5, 0.06], [1.6, 0.1, 0.09], [-1.9, 0.3, 0.08]]:
				var way := Vector3(sin(spot[0]) * cos(spot[1]), sin(spot[1]), cos(spot[0]) * cos(spot[1]))
				c.move(way.x * 0.145, y + 0.36 + way.y * 0.145, way.z * 0.145).ball(spot[2] * 0.78)
			c.with(s[0]).move(0, y + 0.36, 0, Vector3(PI * 0.5, 0, 0.41)).ring(0.215, 0.014, 22)
		"clock":
			c.move(0, y + 0.23, 0, LAY).move(0, y + 0.23, -0.07, LAY).post(0.18, 0.14, -1.0, 0.03, 20)
			c.with(CREAM).move(0, y + 0.23, 0.065, LAY).post(0.145, 0.015, -1.0, 0.004, 20)
			c.with(DARK).move(0, y + 0.265, 0.09).box(Vector3(0.010, 0.045, 0.006), 0.004)
			c.move(0.035, y + 0.23, 0.09).box(Vector3(0.040, 0.010, 0.006), 0.004)
			c.with(BRASS)
			for side: float in [-1.0, 1.0]:
				c.move(side * 0.11, y + 0.425, 0).ball(0.062, 0.8)
				c.move(0, y, 0).bent([Vector3(side * 0.13, 0.02, 0), Vector3(side * 0.09, 0.10, 0)], 0.02, 6)


# ───────────────────────── 거는 것 ─────────────────────────

static func _frame(c: RefCounted, o: Array, s: Array) -> void:
	var outline: PackedVector2Array
	var inner := 0.80
	match o[0]:
		"square": outline = Clump.oblong(Vector2(0.75, 0.64), 0.07)
		"round": outline = Clump.circle(0.68, 32)
		"heart":
			outline = Clump.heart(0.76)
			inner = 0.78
		"star":
			outline = Clump.star(0.72, 5, 0.70)
			inner = 0.76
		"cloud": outline = Clump.cloud(Vector2(0.78, 0.60))
		"stamp":
			outline = PackedVector2Array()
			for side: int in range(4):                    # 톱니 가장자리
				var many := 9 if side % 2 == 0 else 7
				var wide := 0.72 if side % 2 == 0 else 0.60
				var far := 0.60 if side % 2 == 0 else 0.72
				for step: int in range(many * 2):
					outline.append(Vector2(lerpf(-wide, wide, (step + 0.5) / (many * 2.0)), -far + (0.045 if step % 2 == 0 else 0.0)).rotated(PI * 0.5 * side))
	c.with(s[0]).move(0, 0, 0.055).cut(outline, 0.11, 0.035)
	c.with(s[1]).move(0, 0, 0.105).cut(_shrunk(outline, inner) if o[0] != "stamp" else Clump.oblong(Vector2(0.58, 0.46), 0.03), 0.03, 0.008)
	_picture(c, o[1], 0.125, 0.80 if o[0] in ["square", "stamp", "round"] else 0.62)


## 액자 속의 그림. 종이를 오려 붙인 것처럼 얇게
static func _picture(c: RefCounted, what: String, z: float, grow: float) -> void:
	var thin := 0.022
	match what:
		"saturn":
			c.with([2, 0]).move(0, 0.02, z).cut(Clump.circle(0.24 * grow, 26), thin, 0.008)
			for part: Array in [[PI, TAU, 0.020], [0.42, 0.0, 0.0], [PI, PI - 0.42, 0.0]]:          # 앞을 지나는 고리와, 뒤에서 양옆으로 나온 끝
				var arc: Array = []
				for step: int in range(15):
					var turn := lerpf(part[0], part[1], step / 14.0)
					arc.append(Vector3(cos(turn) * 0.44 * grow, sin(turn) * 0.12 * grow, part[2]))
				c.with([21, 0]).move(0, 0.02, z, Vector3(0, 0, 0.28)).bent(arc, 0.017, 6)
			c.with([3, 0]).move(-0.36 * grow, 0.32 * grow, z).cut(Clump.star(0.06), thin, 0.005)
		"hills":
			c.with([17, 0]).move(-0.16 * grow, -0.24 * grow, z).cut(_half_round(0.34 * grow, 0.34 * grow), thin, 0.008)
			c.with([18, 0]).move(0.20 * grow, -0.28 * grow, z + 0.01).cut(_half_round(0.30 * grow, 0.26 * grow), thin, 0.008)
			c.with([3, 0]).move(0.26 * grow, 0.24 * grow, z).cut(Clump.circle(0.11 * grow, 20), thin, 0.008)
		"letter":
			c.with(CREAM).move(0, 0, z, Vector3(0, 0, 0.10)).cut(Clump.oblong(Vector2(0.38, 0.25) * grow, 0.02), thin, 0.006)
			c.with([7, 0]).move(0, -0.02, z + 0.018).cut(Clump.heart(0.085 * grow), thin, 0.006)
		"rocket":
			c.with(CREAM).move(0, 0.03, z, Vector3(0, 0, -0.45)).cut(Clump.leaf(Vector2(0.15, 0.38) * grow), thin, 0.008)
			c.with([7, 0]).move(-0.17 * grow, -0.26 * grow, z, Vector3(0, 0, -0.45)).cut(Clump.star(0.14 * grow, 3, 0.6), thin, 0.006)
			c.with([13, 0]).move(0.04 * grow, 0.10 * grow, z + 0.014).cut(Clump.circle(0.055 * grow, 16), thin, 0.006)
		"flower":
			c.with(LEAF).move(0, -0.20 * grow, z).box(Vector3(0.018, 0.22 * grow, 0.010), 0.008)
			c.with([9, 0]).move(0, 0.10 * grow, z + 0.006).cut(Clump.petals(0.25 * grow, 6, 0.28), thin, 0.008)
			c.with([3, 0]).move(0, 0.10 * grow, z + 0.022).cut(Clump.circle(0.085 * grow, 16), thin, 0.006)
		"moon":
			c.with([3, 0]).move(0.02, 0.02, z, Vector3(0, 0, 0.4)).cut(Clump.moon(0.30 * grow), thin, 0.008)
			for spot: Array in [[0.24, 0.26, 0.055], [-0.34, -0.24, 0.045], [0.30, -0.18, 0.04]]:
				c.with(CREAM).move(spot[0] * grow, spot[1] * grow, z).cut(Clump.star(spot[2]), thin, 0.005)


static func _ledge(c: RefCounted, o: Array, s: Array) -> void:
	var y := -0.22
	c.with(s[0])
	match o[0]:
		"flat": c.move(0, y, 0.29).box(Vector3(0.98, 0.05, 0.28), 0.04)
		"cloud": c.move(0, y - 0.05, 0.28).lay(Clump.cloud(Vector2(0.98, 0.27)), 0.10, 0.04)
		"round": c.move(0, y - 0.05, 0.0).lay(_half_disc(0.98, 0.56), 0.10, 0.04)
	c.with(s[2])
	for side: float in [-0.62, 0.62]:
		match o[2]:
			"triangle":
				c.move(0, 0, 0).bent([Vector3(side, y - 0.26, 0.04), Vector3(side, y - 0.06, 0.40)], 0.032, 8)
				c.bent([Vector3(side, y - 0.28, 0.04), Vector3(side, y - 0.02, 0.04)], 0.032, 8)
			"round": c.move(side, y - 0.10, 0.10).ball(0.105)
			"rope":
				c.move(0, 0, 0).bent([Vector3(side * 1.36, y, 0.46), Vector3(side * 1.36, 0.46, 0.05)], 0.018, 6)
				c.bent([Vector3(side * 1.36, y, 0.05), Vector3(side * 1.36, 0.46, 0.05)], 0.018, 6)
				c.move(side * 1.36, 0.46, 0.05).ball(0.05)
	match o[1]:
		"books", "jars": _goods_on_at(c, o[1], s[1], [-0.70, 0.70, y + 0.05, 0.58], 1, 0.26)
		"plants":
			for index: int in range(3):
				var x := (index - 1) * 0.52
				c.with([[6, 0], [1, 0], [12, 0]][index]).move(x, y + 0.05, 0.28).turned([Vector2(0, 0), Vector2(0.10, 0), Vector2(0.14, 0.18), Vector2(0, 0.18)], 14, 0.02)
				c.with(s[1])
				if index == 1:
					for leaf: int in range(6):
						var turn := TAU * leaf / 6.0
						c.at = Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, 0.45), Vector3(x, y + 0.20, 0.28)) * Transform3D(Basis.IDENTITY, Vector3(0, 0.16, 0))
						c.cut(Clump.leaf(Vector2(0.055, 0.18)), 0.03, 0.012)
				else:
					c.move(x, y + 0.32, 0.28).ball(0.15, 0.95)
					c.move(x + 0.10, y + 0.27, 0.34).ball(0.09)


static func _goods_on_at(c: RefCounted, what: String, skin: Array, room: Array, seed_: int, z: float) -> void:
	var small: RefCounted = Clump.new()
	_goods_on(small, what, skin, room, seed_)
	c.take(small, Transform3D(Basis.IDENTITY.scaled(Vector3(1, 1, 0.9)), Vector3(0, 0, z)))


static func _half_disc(wide: float, deep: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for step: int in range(17):
		out.append(Vector2(cos(PI * step / 16.0) * wide, -sin(PI * step / 16.0) * deep))
	return out


static func _clock(c: RefCounted, o: Array, s: Array) -> void:
	var y := 0.12
	c.with(s[0])
	match o[0]:
		"round": c.move(0, y, 0.06).cut(Clump.circle(0.47, 30), 0.12, 0.04)
		"square": c.move(0, y, 0.06).box(Vector3(0.44, 0.44, 0.06), 0.05)
		"star": c.move(0, y, 0.06).cut(Clump.star(0.60, 5, 0.70), 0.12, 0.04)
		"house":
			c.move(0, y - 0.02, 0.06).cut(Clump.house(Vector2(0.46, 0.50)), 0.12, 0.03)
			c.with(s[2])
			for side: float in [-1.0, 1.0]:
				c.move(side * 0.25, y + 0.34, 0.10, Vector3(0, 0, -side * 0.63)).box(Vector3(0.34, 0.035, 0.12), 0.03)
		"flower": c.move(0, y, 0.06).cut(Clump.petals(0.55, 8, 0.18), 0.12, 0.04)
	var face := 0.34
	c.with(s[1]).move(0, y, 0.118).cut(Clump.circle(face, 28), 0.03, 0.01)
	c.with(DARK)
	for index: int in range(12):
		var turn := TAU * index / 12.0
		c.move(sin(turn) * face * 0.82, y + cos(turn) * face * 0.82, 0.136).ball(0.020 if index % 3 == 0 else 0.011, 1.0)
	c.with(s[2] if o[1] != "plain" else DARK)
	# 열 시 십 분. 시계 가게의 바늘
	for hand: Array in [[-PI / 3.0, 0.16, 0.022], [PI / 3.0, 0.24, 0.016]]:
		var way := Vector3(sin(hand[0]), cos(hand[0]), 0)
		c.move(way.x * hand[1] * 0.5, y + way.y * hand[1] * 0.5, 0.146, Vector3(0, 0, -hand[0])).box(Vector3(hand[2], hand[1] * 0.56, 0.008), 0.006)
		if o[1] == "arrow":
			c.move(way.x * hand[1], y + way.y * hand[1], 0.148, Vector3(0, 0, -hand[0])).cut(PackedVector2Array([Vector2(-0.05, -0.02), Vector2(0.05, -0.02), Vector2(0, 0.07)]), 0.018, 0.004)
		elif o[1] == "rocket":
			c.move(way.x * hand[1], y + way.y * hand[1], 0.150, Vector3(0, 0, -hand[0])).cut(Clump.leaf(Vector2(0.04, 0.085)), 0.022, 0.008)
	c.with(s[2]).move(0, y, 0.150).ball(0.03, 1.0)
	match o[2]:
		"swing":
			c.move(0, 0, 0).bent([Vector3(0, y - 0.40, 0.05), Vector3(0.05, y - 0.68, 0.05)], 0.014, 6)
			c.move(0.055, y - 0.70, 0.05).cut(Clump.circle(0.10, 18), 0.05, 0.02)
		"bells":
			for side: float in [-1.0, 1.0]:
				c.move(0, 0, 0).bent([Vector3(side * 0.18, y - 0.38, 0.05), Vector3(side * 0.18, y - 0.54, 0.05)], 0.010, 6)
				c.move(side * 0.18, y - 0.70, 0.07).turned([Vector2(0, 0.0), Vector2(0.10, 0), Vector2(0.06, 0.12), Vector2(0, 0.17)], 12, 0.03)


static func _pane_shape(shape: String) -> PackedVector2Array:
	match shape:
		"round": return Clump.circle(0.88, 34)
		"arch": return Clump.arch(Vector2(0.84, 0.94))
		"heart": return Clump.heart(0.98)
		"star": return Clump.star(1.10, 5, 0.68)
	return Clump.oblong(Vector2(0.92, 0.86), 0.05)


## 창문의 유리. 바깥 풍경을 붙이는 자리(가로세로 0~1 의 그림 자리가 있다)
static func pane(design: Dictionary) -> ArrayMesh:
	var shape := _pane_shape(Goods.option(design, 0))
	var points := PackedVector3Array()
	var spots := PackedVector2Array()
	var ways := PackedVector3Array()
	for point: Vector2 in shape:
		points.append(Vector3(point.x, point.y, 0))
		spots.append(Vector2(point.x / 2.24 + 0.5, 0.5 - point.y / 2.24))
		ways.append(Vector3.BACK)
	var tris := Geometry2D.triangulate_polygon(shape)
	for index: int in range(0, tris.size(), 3):
		if (shape[tris[index + 1]] - shape[tris[index]]).cross(shape[tris[index + 2]] - shape[tris[index]]) > 0.0:
			var keep := tris[index + 1]
			tris[index + 1] = tris[index + 2]
			tris[index + 2] = keep
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = ways
	arrays[Mesh.ARRAY_TEX_UV] = spots
	arrays[Mesh.ARRAY_INDEX] = tris
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return made


static func _window(c: RefCounted, o: Array, s: Array) -> void:
	var shape := _pane_shape(o[0])
	c.with(s[0])
	var line: Array = []
	for index: int in range(shape.size() + 1):                    # 유리를 두르는 틀
		var point := shape[index % shape.size()]
		line.append(Vector3(point.x, point.y, 0.06))
	if o[0] == "square":
		for side: float in [-1.0, 1.0]:
			c.move(side * 0.95, 0, 0.07).box(Vector3(0.075, 0.96, 0.07), 0.05)
			c.move(0, side * 0.89, 0.07).box(Vector3(1.0, 0.075, 0.07), 0.05)
	else:
		c.move(0, 0, 0).bent(line, 0.085, 8)
	var low := -0.98 if o[0] != "star" else -1.0
	c.with(s[1])
	match o[1]:
		"cross":
			c.move(0, 0, 0.055).box(Vector3(0.032, 0.86, 0.03), 0.025)
			c.move(0, 0.02, 0.055).box(Vector3(0.82, 0.032, 0.03), 0.025)
		"slats":
			for index: int in range(3):
				c.move((index - 1) * 0.42, 0, 0.055).box(Vector3(0.026, 0.80 if index == 1 else 0.70, 0.026), 0.02)
	c.with(s[0]).move(0, low, 0.13).box(Vector3(0.98 if o[0] == "square" else 0.62, 0.05, 0.13), 0.04)
	c.with(s[2])
	match o[2]:
		"flowers":
			c.with([21, 0]).move(0, low + 0.10, 0.16).box(Vector3(0.56, 0.09, 0.09), 0.03)
			for index: int in range(5):
				var x := (index - 2) * 0.23
				c.with(LEAF).move(x, low + 0.22, 0.16).ball(0.10, 0.8)
				c.with(s[2]).move(x + 0.02, low + 0.33 + 0.03 * (index % 2), 0.19).cut(Clump.petals(0.09, 5, 0.3), 0.05, 0.02)
		"curtain":
			c.with(BRASS).move(-1.12, 1.0, 0.17, Vector3(0, 0, -PI * 0.5)).post(0.028, 2.24, -1.0, 0.01, 8)
			c.with(s[2])
			for side: float in [-1.0, 1.0]:
				for index: int in range(3):
					c.move(side * (1.02 - index * 0.155), 0.10 + 0.02 * index, 0.165, Vector3(0, 0, side * 0.03 * index)).box(Vector3(0.095, 0.93 - 0.05 * index, 0.05), 0.048)


static func _mobile(c: RefCounted, o: Array, s: Array) -> void:
	c.with(s[1])
	c.move(0, -0.30, 0).post(0.016, 0.30, -1.0, 0.004, 6)
	var hang: Array = []
	match o[1]:
		"ring":
			c.move(0, -0.34, 0).ring(0.70, 0.035, 28)
			c.move(0, -0.32, 0).box(Vector3(0.68, 0.02, 0.02), 0.015)
			c.box(Vector3(0.02, 0.02, 0.68), 0.015)
			for index: int in range(5):
				hang.append(Vector2(cos(TAU * index / 5.0 + 0.3), sin(TAU * index / 5.0 + 0.3)) * 0.70)
		"cross":
			c.move(0, -0.32, 0, Vector3(0, 0.5, 0)).box(Vector3(0.78, 0.028, 0.028), 0.024)
			c.move(0, -0.32, 0, Vector3(0, 0.5, 0)).box(Vector3(0.028, 0.028, 0.78), 0.024)
			for index: int in range(4):
				hang.append(Vector2.RIGHT.rotated(TAU * index / 4.0 - 0.5) * 0.74)
			hang.append(Vector2.ZERO)
		"cloud":
			c.move(0, -0.40, 0).cut(Clump.cloud(Vector2(0.62, 0.26)), 0.26, 0.11)
			for index: int in range(5):
				hang.append(Vector2((index - 2) * 0.25, 0.08 * (index % 2)))
	for index: int in range(hang.size()):
		var spot: Vector2 = hang[index]
		var low: float = -[0.92, 1.24, 1.02, 1.36, 0.86][index]
		var from := -0.34 if o[1] != "cloud" else -0.55
		c.with(CREAM).move(spot.x, low + 0.10, spot.y).post(0.010, from - low - 0.10, -1.0, 0.002, 5)
		c.with(s[0] if index % 2 == 0 else [SPINES[(index * 3 + 2) % 10], 0]).move(spot.x, low, spot.y, Vector3(0, 0.5 * index, 0))
		match o[0]:
			"stars": c.cut(Clump.star(0.19), 0.08, 0.035)
			"hearts": c.cut(Clump.heart(0.17), 0.08, 0.035)
			"clouds": c.cut(Clump.cloud(Vector2(0.23, 0.13)), 0.10, 0.045)
			"letters":
				c.with(CREAM).cut(Clump.oblong(Vector2(0.19, 0.125), 0.02), 0.03, 0.01)
				c.with([7, 0]).cut(Clump.heart(0.055), 0.05, 0.01)
			"planets":
				var r: float = [0.17, 0.11, 0.14, 0.12, 0.09][index]
				c.ball(r)
				if index in [0, 3]:
					c.with(CREAM).move(spot.x, low, spot.y, Vector3(0.4, 0, 0.3)).ring(r * 1.55, 0.016, 22)


# ───────────────────────── 조각 ─────────────────────────

static func _bit(c: RefCounted, bit: Array) -> void:
	var kind: String = Goods.BITS[bit[0]]
	var base: Array = Goods.BIT_SIZES[kind]
	var half := Vector3(base[0], base[1], base[2]) * Goods.STEP * 0.5
	var box := Goods.bit_box(bit)
	var lying := Basis.IDENTITY
	match int(bit[5]):
		1: lying = Basis(Vector3.RIGHT, PI * 0.5)
		2: lying = Basis(Vector3.BACK, PI * 0.5)
	var turned := Basis(Vector3.UP, -PI * 0.25 * int(bit[4])) * lying
	c.with([bit[7], bit[8]])
	c.at = Transform3D(turned * Basis.IDENTITY.scaled(Vector3.ONE * float(Goods.GROWS[bit[6]])), box.get_center())
	var here: Transform3D = c.at
	match kind:
		"block": c.box(half, 0.07)
		"board": c.box(half, 0.05)
		"stick": c.at = here * Transform3D(Basis.IDENTITY, Vector3(0, -half.y, 0))
		"ball": c.ball(half.x)
		"bowl", "drum", "cone": c.at = here * Transform3D(Basis.IDENTITY, Vector3(0, -half.y, 0))
		"ring": c.ring(half.x - half.y, half.y, 24)
		"star": c.cut(_fit(Clump.star(1.0), half), half.z * 2.0, 0.07)
		"heart": c.cut(_fit(Clump.heart(1.0), half), half.z * 2.0, 0.07)
		"flower": c.cut(_fit(Clump.petals(1.0, 6, 0.24), half), half.z * 2.0, 0.07)
		"moon": c.cut(_fit(Clump.moon(1.0), half), half.z * 2.0, 0.07)
		"leaf": c.cut(_fit(Clump.leaf(Vector2(0.5, 1.0)), half), half.z * 1.2, 0.05)
		"cloud": c.cut(_fit(Clump.cloud(Vector2.ONE), half), half.z * 2.0, 0.14)
		"roof": c.cut(PackedVector2Array([Vector2(-half.x, -half.y), Vector2(half.x, -half.y), Vector2(half.x * 0.06, half.y), Vector2(-half.x * 0.06, half.y)]), half.z * 2.0, 0.05)
		"arch": c.cut(_bridge(half), half.z * 2.0, 0.045)
	match kind:
		"stick": c.post(half.x, half.y * 2.0, -1.0, 0.06, 12)
		"drum": c.post(half.x, half.y * 2.0, -1.0, 0.07, 20)
		"cone": c.turned([Vector2(0, 0), Vector2(half.x, 0), Vector2(0.03, half.y * 2.0), Vector2(0, half.y * 2.0)], 20, 0.06)
		"bowl": c.turned([Vector2(0, 0), Vector2(half.x * 0.50, 0), Vector2(half.x * 0.92, half.y), Vector2(half.x, half.y * 2.0), Vector2(half.x - 0.07, half.y * 2.0), Vector2(half.x * 0.76, half.y * 0.9), Vector2(0, half.y * 0.45)], 20, 0.05)


## 그림을 칸에 꼭 맞춘다
static func _fit(outline: PackedVector2Array, half: Vector3) -> PackedVector2Array:
	var low := outline[0]
	var high := outline[0]
	for point: Vector2 in outline:
		low = low.min(point)
		high = high.max(point)
	var out := PackedVector2Array()
	for point: Vector2 in outline:
		out.append(((point - low) / (high - low) * 2.0 - Vector2.ONE) * Vector2(half.x, half.y))
	return out


static func _bridge(half: Vector3) -> PackedVector2Array:
	var out := PackedVector2Array([Vector2(half.x, -half.y), Vector2(half.x, half.y), Vector2(-half.x, half.y), Vector2(-half.x, -half.y)])
	var r := half.x * 0.60
	for step: int in range(15):
		var turn := PI * (1.0 - step / 14.0)
		out.append(Vector2(cos(turn) * r, -half.y + sin(turn) * half.y * 1.36))
	return out
