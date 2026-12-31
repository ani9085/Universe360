extends Node
## 만든 것(도안)을 카드에 얹을 작은 그림으로 찍는다. 한 번에 몇 장씩 나누어 찍어 종이를 펼 때 멈칫하지 않게 한다.
## 같은 도안은 한 번만 찍는다.

const Goods := preload("res://src/content/goods.gd")
const Maker := preload("res://scenes/inside/goods_maker.gd")

const SIDE := 176
const AT_ONCE := 4
const CELL := 3.9                    ## 그림에 담기는 폭
const FILL := 3.3                    ## 그 안에서 물건이 차지하는 폭
const KEEP := 220

static var _kept: Dictionary = {}

var _line: Array = []
var _booths: Array = []
var _busy := false


static func forget() -> void:
	_kept.clear()


## 칸(rect)에 이 도안의 그림을 얹는다. 아직 없으면 찍는 대로 얹는다
func show_in(rect: TextureRect, design: Dictionary) -> void:
	var key := Goods.key_of(design)
	if _kept.has(key):
		rect.texture = _kept[key]
		return
	_line.append([weakref(rect), design.duplicate(true), key])


func _process(_delta: float) -> void:
	if not _busy and not _line.is_empty():
		_shoot()


func _shoot() -> void:
	_busy = true
	var now: Array = []
	while now.size() < AT_ONCE and not _line.is_empty():
		var one: Array = _line.pop_front()
		if one[0].get_ref() == null:
			continue
		if _kept.has(one[2]):
			(one[0].get_ref() as TextureRect).texture = _kept[one[2]]
			continue
		now.append(one)
	for index: int in range(now.size()):
		var booth := _booth(index)
		var node := pose(now[index][1])
		booth["port"].add_child(node)
		booth["node"] = node
		booth["port"].render_target_update_mode = SubViewport.UPDATE_ONCE
	if not now.is_empty():
		await RenderingServer.frame_post_draw
		if not is_inside_tree():
			return
	if _kept.size() > KEEP:
		_kept.clear()
	for index: int in range(now.size()):
		var booth: Dictionary = _booths[index]
		var image: Image = (booth["port"] as SubViewport).get_texture().get_image()
		image.generate_mipmaps()
		_kept[now[index][2]] = ImageTexture.create_from_image(image)
		booth["node"].queue_free()
		booth["port"].remove_child(booth["node"])
		var rect := now[index][0].get_ref() as TextureRect
		if rect != null:
			rect.texture = _kept[now[index][2]]
	_busy = false


## 그림 한가운데에 앉힌 도안
static func pose(design: Dictionary) -> Node3D:
	var node: Node3D = Maker.node(design)
	var place := Goods.place_of(design)
	var room := Goods.room_of(design)
	var grow := minf(FILL / maxf(maxf(room.x, room.z), room.y), 4.4 if Goods.is_small(design) else 2.6)
	if place == "rug":
		grow = FILL / maxf(room.x, room.y)
	node.scale = Vector3.ONE * grow
	node.rotation = Vector3(0.36, -0.5, 0) if place in ["floor", "hang"] else Vector3(0.10, -0.35, 0)
	if place == "rug":
		node.rotation = Vector3(0.95, 0, 0)
	elif place == "floor":
		node.position.y = -room.z * grow * 0.5
	elif place == "hang":
		node.position.y = room.z * grow * 0.5
	if design["kind"] == Goods.OWN:                      # 조각은 어느 쪽으로 퍼질지 모르므로, 보이는 폭을 재서 한가운데에 맞춘다
		var seen := Rect2()
		var body: Node3D = node.get_node("body")
		var turned := Basis.from_euler(node.rotation)
		for index: int in range(design["bits"].size()):
			var box := Goods.bit_box(design["bits"][index])
			for corner: int in range(8):
				var spot := turned * (body.transform * box.get_endpoint(corner))
				seen = Rect2(Vector2(spot.x, spot.y), Vector2.ZERO) if index + corner == 0 else seen.expand(Vector2(spot.x, spot.y))
		grow = minf(FILL / maxf(seen.size.x, seen.size.y), 2.6)
		node.scale = Vector3.ONE * grow
		node.position = Vector3(-seen.get_center().x, -seen.get_center().y, 0) * grow
	return node


func _booth(index: int) -> Dictionary:
	while _booths.size() <= index:
		var port := SubViewport.new()
		port.own_world_3d = true
		port.transparent_bg = true
		port.msaa_3d = Viewport.MSAA_4X
		port.size = Vector2i(SIDE, SIDE)
		port.render_target_update_mode = SubViewport.UPDATE_DISABLED
		light(port)
		var camera := Camera3D.new()
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = CELL
		camera.position = Vector3(0, 0, 20)
		port.add_child(camera)
		add_child(port)
		camera.make_current()
		_booths.append({"port": port, "node": null})
	return _booths[index]


static func light(port: SubViewport) -> void:
	var air := Environment.new()
	air.background_mode = Environment.BG_CLEAR_COLOR
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = Color("#dfe9f5")
	air.ambient_light_energy = 0.62
	air.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var world := WorldEnvironment.new()
	world.environment = air
	port.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("#fff0d8")
	sun.light_energy = 0.95
	sun.rotation = Vector3(deg_to_rad(-40.0), deg_to_rad(-30.0), 0)
	port.add_child(sun)


## 카드에 얹을 빈 칸
static func rect(side: float) -> TextureRect:
	var made := TextureRect.new()
	made.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	made.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	made.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	made.custom_minimum_size = Vector2(side, side)
	made.size = Vector2(side, side)
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return made
