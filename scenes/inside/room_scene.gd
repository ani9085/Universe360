extends Node3D
## 방 하나: 벽과 바닥과 놓인 것들. 앞벽은 인형 집처럼 떼어 놓아, 잘린 자리에 크림빛 단면이 보인다.
## 방의 자료는 src/home/rooms.gd 의 꼴 그대로이고, 물건의 자리도 그 셈을 그대로 쓴다. sync() 를 부르면 달라진 것만 다시 세운다.

const Goods := preload("res://src/content/goods.gd")
const Papers := preload("res://src/content/papers.gd")
const Rooms := preload("res://src/content/rooms.gd")
const Inside := preload("res://src/home/rooms.gd")
const Maker := preload("res://scenes/inside/goods_maker.gd")
const Skins := preload("res://scenes/inside/skins.gd")
const Clay := preload("res://scenes/common/clay.gd")
const Touch := preload("res://src/ui/touch.gd")
const Settings := preload("res://src/ui/settings.gd")
const Ui := preload("res://src/ui/ui_kit.gd")

const THICK := 0.26                  ## 벽의 두께
const SLAB := 0.42
const CUT := Color("#f6ecd8")        ## 잘린 단면
const WALL_REPEAT := 2.4             ## 벽지 한 장의 크기
const FLOOR_REPEAT := 2.8
const LIGHTS := 4                    ## 켜 두는 불빛의 수. 넘으면 갓만 빛난다
const SPAN := 1.92                   ## 둥근 벽이 이어지는 각(뒤에서부터 좌우로)

var shell: Dictionary = {}
var room: Dictionary = {}
var designs: Array = []
var photo: Texture2D                 ## 창밖
var trim := Color("#d9ab78")         ## 걸레받이와 문턱
var nodes: Dictionary = {}           ## {물건의 id: Node3D}
var props: Array = []                ## 가구가 아닌 것 [{node, foot}]. 이야기가 있는 방에만 선다
var _shapes: Dictionary = {}         ## {물건의 id: 도안의 글쇠}
var _walls: Array = []               ## 벽지를 바른 면들
var _floor: MeshInstance3D
var _lights: Array = []
var _spinning: Array = []
var _shadow_mesh := QuadMesh.new()
var _shadow_ink: StandardMaterial3D
var _calm := false
var _marked := 0                     ## 고른 물건. 빛깔이 숨 쉬듯 바뀐다
var _glow := StandardMaterial3D.new()
var _time := 0.0


func setup(kind: String, look: Dictionary = {}) -> Node3D:
	shell = Rooms.shell(kind)
	photo = look.get("photo")
	trim = look.get("trim", trim)
	_calm = Settings.value("calm")
	_shadow_mesh.orientation = PlaneMesh.FACE_Y
	_shadow_ink = _blot()
	_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	match str(shell["shape"]):
		"box": _build_box()
		"tent": _build_tent()
		"round": _build_round()
	_build_mat()
	return self


func _process(delta: float) -> void:
	if _calm:
		return
	_time += delta
	if _marked != 0:
		_glow.albedo_color.a = 0.26 + 0.12 * sin(_time * 4.0)
	for index: int in range(_spinning.size()):
		_spinning[index].rotation.y = sin(_time * 0.24 + index) * 0.9


# ───────────────────────── 벽과 바닥 ─────────────────────────

func _part(mesh: Mesh, material: Material, spot: Vector3 = Vector3.ZERO, shadows: bool = false) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = spot
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


static func _plain(color: Color, rough: float = 0.85) -> StandardMaterial3D:
	var made := StandardMaterial3D.new()
	made.albedo_color = color
	made.roughness = rough
	made.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	made.cull_mode = BaseMaterial3D.CULL_DISABLED
	return made


## 네 점으로 만든 판. 그림 자리(uv)는 길이 단위 그대로여서 벽마다 무늬의 크기가 같다
static func _sheet(quads: Array) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for quad: Array in quads:                       # [[점 넷], [uv 넷], 방향]. 방향이 배열이면 점마다 하나씩
		for index: int in [0, 1, 2, 0, 2, 3]:
			tool.set_normal(quad[2][index] if quad[2] is Array else quad[2])
			tool.set_uv(quad[1][index])
			tool.add_vertex(quad[0][index])
	return tool.commit()


## 벽 한 토막. from 에서 to 로(방 안에서 볼 때 왼쪽에서 오른쪽), along 은 펼친 띠에서의 처음 자리
static func _panel(from: Vector2, to: Vector2, low: float, high_from: float, high_to: float, along: float) -> Array:
	var wide := from.distance_to(to)
	var way := (to - from).normalized().orthogonal()
	var inward := Vector3(-way.x, 0, -way.y)
	return [[Vector3(from.x, low, from.y), Vector3(from.x, high_from, from.y), Vector3(to.x, high_to, to.y), Vector3(to.x, low, to.y)],
			[Vector2(along, -low), Vector2(along, -high_from), Vector2(along + wide, -high_to), Vector2(along + wide, -low)], inward]


func _build_box() -> void:
	var x: float = shell["x"]
	var z: float = shell["z"]
	var high: float = shell["high"]
	_floor = _part(_sheet([[[Vector3(-x, 0, z), Vector3(-x, 0, -z), Vector3(x, 0, -z), Vector3(x, 0, z)], [Vector2(-x, z), Vector2(-x, -z), Vector2(x, -z), Vector2(x, z)], Vector3.UP]]), null)
	_walls = [_part(_sheet([_panel(Vector2(-x, z), Vector2(-x, -z), 0, high, high, -x - z * 2.0), _panel(Vector2(-x, -z), Vector2(x, -z), 0, high, high, -x), _panel(Vector2(x, -z), Vector2(x, z), 0, high, high, x)]), null)]
	var cut := _plain(CUT)
	var out := x + THICK
	_part(_box(Vector3(out * 2.0, SLAB, z * 2.0 + THICK)), cut, Vector3(0, -SLAB * 0.5 - 0.005, -THICK * 0.5), true)
	for side: float in [-1.0, 1.0]:
		_part(_box(Vector3(THICK, high, z * 2.0 + THICK)), cut, Vector3(side * (x + THICK * 0.5 + 0.004), high * 0.5, -THICK * 0.5))
		_part(_box(Vector3(0.10, 0.34, z * 2.0)), _plain(trim, 0.6), Vector3(side * (x - 0.05), 0.17, 0))
	_part(_box(Vector3(out * 2.0, high, THICK)), cut, Vector3(0, high * 0.5, -z - THICK * 0.5 - 0.004))
	_part(_box(Vector3(x * 2.0, 0.34, 0.10)), _plain(trim, 0.6), Vector3(0, 0.17, -z + 0.05))
	_part(_box(Vector3(x * 2.0, 0.16, 0.14)), cut, Vector3(0, high - 0.08, -z + 0.07))


static func _box(size: Vector3) -> BoxMesh:
	var made := BoxMesh.new()
	made.size = size
	return made


func _build_tent() -> void:
	var x: float = shell["x"]
	var z: float = shell["z"]
	var high: float = shell["high"]
	var low: float = shell["low"]
	_floor = _part(_sheet([[[Vector3(-x, 0, z), Vector3(-x, 0, -z), Vector3(x, 0, -z), Vector3(x, 0, z)], [Vector2(-x, z), Vector2(-x, -z), Vector2(x, -z), Vector2(x, z)], Vector3.UP]]), null)
	var slope := Vector2(x, high - low).length()
	var sides: Array = []
	for side: float in [-1.0, 1.0]:
		var edge := side * x
		var inward := Vector3(-side * (high - low), -x, 0).normalized()
		sides.append([[Vector3(edge, 0, z), Vector3(edge, low, z), Vector3(edge, low, -z), Vector3(edge, 0, -z)], [Vector2(z, 0), Vector2(z, -low), Vector2(-z, -low), Vector2(-z, 0)], Vector3(-side, 0, 0)])
		sides.append([[Vector3(edge, low, z), Vector3(0, high, z), Vector3(0, high, -z), Vector3(edge, low, -z)], [Vector2(z, -low), Vector2(z, -low - slope), Vector2(-z, -low - slope), Vector2(-z, -low)], inward])
	_walls = [_part(_sheet([_panel(Vector2(-x, -z), Vector2(0, -z), 0, low, high, -x), _panel(Vector2(0, -z), Vector2(x, -z), 0, high, low, 0)] + sides), null)]
	var cut := _plain(CUT)
	_part(_box(Vector3(x * 2.0 + 0.5, SLAB, z * 2.0 + 0.3)), cut, Vector3(0, -SLAB * 0.5 - 0.005, 0), true)
	var wood := _plain(trim, 0.6)
	for depth: float in [-z + 0.12, z - 0.04]:          # 천을 받치는 장대
		for side: float in [-1.0, 1.0]:
			_pole(Vector3(side * (x + 0.05), -0.05, depth), Vector3(-side * 0.35, high + 0.42, depth), 0.09, wood)
	_pole(Vector3(0, high + 0.02, -z - 0.1), Vector3(0, high + 0.02, z + 0.35), 0.08, wood)


func _pole(from: Vector3, to: Vector3, r: float, material: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = r
	mesh.bottom_radius = r
	mesh.height = from.distance_to(to)
	mesh.radial_segments = 10
	var node := _part(mesh, material, (from + to) * 0.5)
	var way := (to - from).normalized()
	node.quaternion = Quaternion(Vector3.UP, way) if absf(way.dot(Vector3.UP)) < 0.999 else Quaternion.IDENTITY


func _build_round() -> void:
	var r: float = shell["x"]
	var wall: float = shell["wall"]
	var high: float = shell["high"]
	var rows: Array = []
	var many := 44
	for index: int in range(many):                     # 바닥
		var a := TAU * index / many
		var b := TAU * (index + 1) / many
		var p := Vector2(sin(a), cos(a)) * r
		var q := Vector2(sin(b), cos(b)) * r
		rows.append([[Vector3.ZERO, Vector3(q.x, 0, q.y), Vector3(p.x, 0, p.y), Vector3.ZERO], [Vector2.ZERO, q, p, Vector2.ZERO], Vector3.UP])
	_floor = _part(_sheet(rows), null)
	var quads: Array = []
	var steps := 40
	var spot := func(turn: float, far: float, tall: float) -> Vector3: return Vector3(sin(turn) * far, tall, -cos(turn) * far)
	var caps: Array = []
	var out := r + THICK
	for index: int in range(steps):
		var a := lerpf(-SPAN, SPAN, index / float(steps))
		var b := lerpf(-SPAN, SPAN, (index + 1) / float(steps))
		var ways: Array = [-spot.call(a, 1.0, 0.0), -spot.call(a, 1.0, 0.0), -spot.call(b, 1.0, 0.0), -spot.call(b, 1.0, 0.0)]
		quads.append([[spot.call(a, r, 0.0), spot.call(a, r, wall), spot.call(b, r, wall), spot.call(b, r, 0.0)], [Vector2(a * r, 0), Vector2(a * r, -wall), Vector2(b * r, -wall), Vector2(b * r, 0)], ways])
		caps.append([[spot.call(a, out, 0.0), spot.call(a, out, wall), spot.call(b, out, wall), spot.call(b, out, 0.0)], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], [spot.call(a, 1.0, 0.0), spot.call(a, 1.0, 0.0), spot.call(b, 1.0, 0.0), spot.call(b, 1.0, 0.0)]])
		if high - wall < 1.5:                       # 낮은 천장은 벽만 두르고 위를 단면으로 닫는다
			caps.append([[spot.call(a, r, wall), spot.call(a, out, wall), spot.call(b, out, wall), spot.call(b, r, wall)], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], Vector3.UP])
	if high - wall >= 1.5:                          # 둥글게 덮는 천장. 앞은 비스듬히 잘라 속이 보인다
		var tiers := 8
		for tier: int in range(tiers):
			var low := PI * 0.5 * tier / tiers * 0.80
			var top := PI * 0.5 * (tier + 1) / tiers * 0.80
			var reach_low := SPAN * lerpf(1.0, 0.72, tier / float(tiers))
			var reach_top := SPAN * lerpf(1.0, 0.72, (tier + 1) / float(tiers))
			for index: int in range(steps):
				var t := index / float(steps) * 2.0 - 1.0
				var u := (index + 1) / float(steps) * 2.0 - 1.0
				var tall_low := wall + sin(low) * (high - wall)
				var tall_top := wall + sin(top) * (high - wall)
				var corners: Array = [spot.call(t * reach_low, r * cos(low), tall_low), spot.call(t * reach_top, r * cos(top), tall_top), spot.call(u * reach_top, r * cos(top), tall_top), spot.call(u * reach_low, r * cos(low), tall_low)]
				var middle := Vector3(0, wall * 0.6, 0)
				quads.append([corners, [Vector2(t * reach_low * r, -wall - low * r), Vector2(t * reach_top * r, -wall - top * r), Vector2(u * reach_top * r, -wall - top * r), Vector2(u * reach_low * r, -wall - low * r)],
						corners.map(func(corner: Vector3) -> Vector3: return (middle - corner).normalized())])
				var outs: Array = corners.map(func(corner: Vector3) -> Vector3: return corner + (corner - middle).normalized() * THICK)
				caps.append([outs, [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], (corners[0] - middle).normalized()])
				if index == 0:
					caps.append([[corners[0], outs[0], outs[1], corners[1]], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], Vector3.BACK])
				if index == steps - 1:
					caps.append([[corners[3], outs[3], outs[2], corners[2]], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], Vector3.BACK])
				if tier == tiers - 1:
					caps.append([[corners[1], outs[1], outs[2], corners[2]], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], Vector3.UP])
	for turn: float in [-SPAN, SPAN]:
		caps.append([[spot.call(turn, r, 0.0), spot.call(turn, r, wall), spot.call(turn, out, wall), spot.call(turn, out, 0.0)], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], Vector3.BACK])
	_walls = [_part(_sheet(quads), null)]
	_part(_sheet(caps), _plain(CUT))
	var slab := CylinderMesh.new()
	slab.top_radius = out
	slab.bottom_radius = out
	slab.height = SLAB
	slab.radial_segments = many
	_part(slab, _plain(CUT), Vector3(0, -SLAB * 0.5 - 0.005, 0), true)
	var skirt: Array = []
	for index: int in range(steps):
		var a := lerpf(-SPAN, SPAN, index / float(steps))
		var b := lerpf(-SPAN, SPAN, (index + 1) / float(steps))
		var near := r - 0.09
		skirt.append([[spot.call(a, near, 0.0), spot.call(a, near, 0.32), spot.call(b, near, 0.32), spot.call(b, near, 0.0)], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], [-spot.call(a, 1.0, 0.0), -spot.call(a, 1.0, 0.0), -spot.call(b, 1.0, 0.0), -spot.call(b, 1.0, 0.0)]])
		skirt.append([[spot.call(a, near, 0.32), spot.call(a, r, 0.32), spot.call(b, r, 0.32), spot.call(b, near, 0.32)], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], Vector3.UP])
	_part(_sheet(skirt), _plain(trim, 0.6))


## 드나드는 자리의 깔개
func _build_mat() -> void:
	var mesh := Maker.mesh({"kind": "rug", "size": 1, "parts": [0, 1, 0], "skins": [[4, 0], [22, 0], [0, 0]]})
	var mat := MeshInstance3D.new()
	mat.mesh = mesh
	mat.scale = Vector3(0.44, 0.8, 0.34)
	mat.position = Vector3(0, 0.004, float(shell["z"]) - 0.55)
	add_child(mat)


func doormat() -> Vector2:
	return Vector2(0, float(shell["z"]) - 0.55)


## 벽지나 바닥지를 바른 재질. 그림 자리가 길이 단위여서 되풀이만 정하면 된다
static func _papered(skin: Array, repeat: float) -> StandardMaterial3D:
	var made := Skins.papered(int(skin[0]), int(skin[1]), repeat)
	made.uv1_triplanar = false
	made.cull_mode = BaseMaterial3D.CULL_DISABLED
	made.rim_enabled = false
	return made


# ───────────────────────── 물건 ─────────────────────────

func sync(next: Dictionary, next_designs: Array) -> void:
	var before := room
	room = next.duplicate(true)
	designs = next_designs.duplicate(true)
	if before.get("wall") != room["wall"]:
		for wall: MeshInstance3D in _walls:
			wall.material_override = _papered(room["wall"], WALL_REPEAT)
	if before.get("floor") != room["floor"]:
		_floor.material_override = _papered(room["floor"], FLOOR_REPEAT)
	var left: Array = nodes.keys()
	for order: int in range(room["items"].size()):
		var item: Dictionary = room["items"][order]
		var design := Inside.design_of(designs, item["design"])
		var key := Goods.key_of(design)
		left.erase(item["id"])
		if _shapes.get(item["id"]) != key:
			_remove(item["id"])
			nodes[item["id"]] = _stand(design)
			_shapes[item["id"]] = key
		_settle(nodes[item["id"]], item, design, order)
	for id: int in left:
		_remove(id)
	_light_up()


## 끌고 있는 것을 옮겨 보인다. 저장된 방은 그대로다. 위에 얹힌 것도 함께 간다
func shift(item: Dictionary) -> void:
	for order: int in range(room["items"].size()):
		if room["items"][order]["id"] == item["id"]:
			room["items"][order] = item.duplicate(true)
	for order: int in range(room["items"].size()):
		var one: Dictionary = room["items"][order]
		if one["id"] == item["id"] or one["on"] == item["id"]:
			_settle(nodes[one["id"]], one, Inside.design_of(designs, one["design"]), order)


## 고른 물건에 빛깔을 덧씌운다. 놓을 수 없는 자리면 붉게
func mark(id: int, fine: bool = true) -> void:
	_glow.albedo_color = Color(Ui.AIRBLUE, 0.34) if fine else Color(Ui.POSTBOX, 0.5)
	_marked = id if fine else 0
	for one: int in nodes:
		(nodes[one].get_node("body") as MeshInstance3D).material_overlay = _glow if one == id else null


func _remove(id: int) -> void:
	if nodes.has(id):
		_spinning.erase(nodes[id].get_node("body"))
		nodes[id].queue_free()
		remove_child(nodes[id])
		nodes.erase(id)
		_shapes.erase(id)


func _stand(design: Dictionary) -> Node3D:
	var node: Node3D = Maker.node(design)
	var place := Goods.place_of(design)
	if place == "floor":
		var size := Goods.room_of(design)
		var blot := MeshInstance3D.new()
		blot.name = "blot"
		blot.mesh = _shadow_mesh
		blot.material_override = _shadow_ink
		blot.scale = Vector3(size.x * 1.24, 1, size.y * 1.24)
		blot.position.y = 0.07
		blot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(blot)
	if design["kind"] == "window":
		(node.get_node("pane") as MeshInstance3D).material_override = _view_out()
	if design["kind"] == "mobile":
		_spinning.append(node.get_node("body"))
	if place in ["rug"]:
		(node.get_node("body") as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


func _settle(node: Node3D, item: Dictionary, design: Dictionary, order: int) -> void:
	node.transform = Inside.place(shell, room, designs, item)
	if Goods.place_of(design) == "rug":
		node.position.y += 0.006 + order * 0.004          # 겹친 깔개끼리 번쩍이지 않게
	var blot: Node3D = node.get_node_or_null("blot")
	if blot != null:
		blot.visible = item["on"] == 0
		blot.position.y = 0.075 + order * 0.0005


## 창밖 풍경. 아직 없으면 하늘빛
func _view_out() -> StandardMaterial3D:
	var made := StandardMaterial3D.new()
	made.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if photo != null:
		made.albedo_texture = photo
		made.albedo_color = Color(0.96, 0.96, 0.96)
	else:
		made.albedo_color = Color("#bfe0f2")
	made.cull_mode = BaseMaterial3D.CULL_DISABLED
	return made


## 물건이 바닥에 닿은 자리의 옅은 그늘
static func _blot(dark: float = 0.34) -> StandardMaterial3D:
	var size := 48
	var image := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	for y: int in range(size):
		for x: int in range(size):
			var far := Vector2(maxf(absf(x - size * 0.5 + 0.5) / (size * 0.5) - 0.62, 0.0), maxf(absf(y - size * 0.5 + 0.5) / (size * 0.5) - 0.62, 0.0)).length() / 0.38
			image.set_pixel(x, y, Color(0.18, 0.13, 0.16, dark * pow(clampf(1.0 - far, 0.0, 1.0), 1.5)))
	var made := StandardMaterial3D.new()
	made.albedo_texture = ImageTexture.create_from_image(image)
	made.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	made.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return made


## 등과 난로의 불빛. 큰 것부터 몇 개만 진짜로 비춘다
func _light_up() -> void:
	for light: Variant in _lights:                 # 불빛은 물건에 붙어 있어서 물건과 함께 사라졌을 수 있다
		if is_instance_valid(light):
			light.queue_free()
			light.get_parent().remove_child(light)
	_lights.clear()
	for item: Dictionary in room["items"]:
		var design := Inside.design_of(designs, item["design"])
		var high := Goods.light_of(design)
		if high <= 0.0 or _lights.size() >= (2 if Touch.on else LIGHTS):
			continue
		var light := OmniLight3D.new()
		light.light_color = Color("#ffca7e")
		light.light_energy = 1.15
		light.omni_range = 5.5
		light.omni_attenuation = 1.1
		light.light_specular = 0.2
		light.position = Vector3(0, high, 0.55 if design["kind"] == "stove" else 0.0)
		nodes[item["id"]].add_child(light)
		_lights.append(light)


# ───────────────────────── 걷고 고르기 ─────────────────────────

## 걷다가 부딪히는 바닥의 모양들. 깔개와 낮은 방석과 얹힌 것은 빼고
func walls() -> Array:
	var out: Array = []
	for item: Dictionary in room["items"]:
		var design := Inside.design_of(designs, item["design"])
		if Goods.place_of(design) == "floor" and item["on"] == 0 and Goods.room_of(design).z > 0.45:
			out.append(Inside.body(shell, room, designs, item)["foot"])
	for prop: Dictionary in props:
		if not prop["foot"].is_empty():
			out.append(prop["foot"])
	return out


## 가구 아닌 것을 세운다. foot 은 바닥에서 차지하는 [폭, 깊이]. 비었으면 벽에 걸린 것이라 부딪히지 않는다
func add_prop(node: Node3D, spot: Transform3D, foot: Array = []) -> void:
	add_child(node)
	node.transform = spot
	var shape := PackedVector2Array()
	if not foot.is_empty():
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var at := spot * Vector3(corner.x * foot[0] * 0.5, 0, corner.y * foot[1] * 0.5)
			shape.append(Vector2(at.x, at.z))
		var blot := MeshInstance3D.new()
		blot.mesh = _shadow_mesh
		blot.material_override = _shadow_ink
		blot.scale = Vector3(foot[0] * 1.2, 1, foot[1] * 1.3)
		blot.position.y = 0.072
		blot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(blot)
	props.append({"node": node, "foot": shape})


## 공중에 걸린 널. 다락의 바닥이거나, 거꾸로 붙인 가구를 받친다. rail 을 주면 난간 기둥과 받침대가 있다
func add_board(area: Rect2, high: float, thick: float, rail: bool = false) -> void:
	var middle := area.get_center()
	_part(_box(Vector3(area.size.x, thick, area.size.y)), _papered([20, 9], FLOOR_REPEAT), Vector3(middle.x, high - thick * 0.5, middle.y), true)
	if not rail:
		return
	var wood := _plain(trim, 0.6)
	_part(_box(Vector3(area.size.x, 0.12, 0.10)), wood, Vector3(middle.x, high - 0.04, area.end.y - 0.02))
	for index: int in range(2):                    # 벽에서 비스듬히 받친 나무
		var x := lerpf(area.position.x + 0.35, area.end.x - 0.35, index)
		_pole(Vector3(x, high - 1.25, -float(shell["z"]) + 0.05), Vector3(x, high - thick, area.end.y - 0.35), 0.08, wood)


## 화면의 한 점이 가리키는 물건의 id. 없으면 0
func pick(from: Vector3, way: Vector3) -> int:
	var best := 0
	var near := INF
	for id: int in nodes:
		var body: MeshInstance3D = nodes[id].get_node("body")
		var back := body.global_transform.affine_inverse()
		var box := body.mesh.get_aabb().grow(0.05)
		var a := back * from
		var hit: Variant = box.intersects_segment(a, back * (from + way * 80.0))
		if hit != null:
			var far := (body.global_transform * (hit as Vector3)).distance_to(from)
			if Goods.place_of(Inside.design_of(designs, Inside.item_of(room, id)["design"])) == "rug":
				far += 6.0                         # 깔개 위의 것을 먼저 고른다
			if far < near:
				near = far
				best = id
	return best
