extends RefCounted
## 점토 모형 조각을 한 번 찍어 작은 그림(Texture2D)으로 쓴다. 단추 위의 손 모양처럼 3D 와 같은 모습의 그림이 필요할 때.

const Clay := preload("res://scenes/common/clay.gd")


## host 에 작은 무대를 달아 두고 그 화면을 그림으로 돌려준다. wide: 모형에서 담을 폭(모형 단위)
static func texture(host: Node, model: String, part: String, wide: float = 1.8, high: float = 0.75, turn: Vector3 = Vector3.ZERO, pixels: int = 192) -> Texture2D:
	var view := SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	view.size = Vector2i(pixels, pixels)
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	var room := Node3D.new()
	view.add_child(room)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#cfdfee")
	environment.ambient_light_energy = 0.5
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world := WorldEnvironment.new()
	world.environment = environment
	room.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 150, 0)
	sun.light_color = Color("#fff3df")
	sun.light_energy = 0.9
	room.add_child(sun)
	var node := Clay.part(model, part)
	node.rotation_degrees = turn
	room.add_child(node)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = wide
	camera.position = Vector3(0, high, -6)
	camera.rotation_degrees.y = 180.0
	room.add_child(camera)
	camera.current = true
	host.add_child(view)
	return view.get_texture()
