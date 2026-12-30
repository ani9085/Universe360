extends SubViewportContainer
## 종이 위에 붙는 인형 한 명의 3D 모습. 작은 무대를 따로 차려 그린다.

const Figure := preload("res://scenes/characters/figure.gd")

var figure: Node3D
var stage: Node3D
var camera: Camera3D
var _viewport: SubViewport


## options: look(figure 설정), frame("bust"|"full"), yaw(도), size(Vector2)
func setup(model: String, options: Dictionary = {}) -> SubViewportContainer:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = options.get("size", Vector2(260, 300))
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(_viewport)
	stage = Node3D.new()
	_viewport.add_child(stage)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#cfdfee")
	environment.ambient_light_energy = 0.5
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world := WorldEnvironment.new()
	world.environment = environment
	stage.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 150, 0)
	sun.light_color = Color("#fff3df")
	sun.light_energy = 0.95
	stage.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-10, -140, 0)
	fill.light_color = Color("#bcd9ff")
	fill.light_energy = 0.28
	stage.add_child(fill)
	camera = Camera3D.new()
	camera.fov = 24.0
	stage.add_child(camera)
	if not model.is_empty():
		show_figure(model, options.get("look", {}), float(options.get("yaw", 0.0)))
	aim(options.get("frame", "bust"))
	return self


## 한 번만 그리고 멈춘다. 여럿이 줄지어 있는 종이에 쓴다
func still() -> void:
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


## 한 장면씩 찍은 점토 인형극처럼 초당 rate 장만 그린다. 늘 떠 있는 작은 그림에 쓴다.
func stop_motion(rate: float) -> void:
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	var beat := Timer.new()
	beat.wait_time = 1.0 / rate
	beat.autostart = true
	beat.timeout.connect(func() -> void:
		if is_visible_in_tree():
			_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	)
	add_child(beat)


## 지금 모습을 한 장만 그린다. 움직이게 하려면 그때그때 다시 부른다.
func once() -> void:
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func show_figure(model: String, look: Dictionary = {}, yaw: float = 0.0) -> Node3D:
	if figure != null:
		figure.queue_free()
	figure = Figure.new()
	figure.setup(model, look)
	figure.rotation_degrees.y = yaw
	stage.add_child(figure)
	return figure


## bust: 얼굴과 가슴, full: 온몸
func aim(frame: String) -> void:
	if frame == "full":
		camera.look_at_from_position(Vector3(0, 1.35, -6.6), Vector3(0, 1.06, 0))
	else:
		camera.look_at_from_position(Vector3(0, 1.62, -4.9), Vector3(0, 1.26, 0))


## 키가 크든 옆으로 길든 그림 칸에 맞게 담는다. part: 위에서부터 보일 키의 비율, wide: 칸의 가로÷세로
func frame_face(part: float, wide: float) -> void:
	var box := AABB()
	for skin: MeshInstance3D in figure.find_children("*", "MeshInstance3D", true, false):
		if skin.mesh == null or not skin.visible:
			continue
		var place := Transform3D.IDENTITY
		var step: Node = skin
		while step != figure:
			place = (step as Node3D).transform * place
			step = step.get_parent()
		var own := place * skin.get_aabb()
		box = own if box.size == Vector3.ZERO else box.merge(own)
	var high := maxf(box.size.y * part, box.size.x / wide) * 1.10
	var at := box.end.y - high * 0.455 if high < box.size.y * 1.1 else box.get_center().y
	var middle := Vector3(box.get_center().x, at, 0)
	camera.look_at_from_position(middle + Vector3(0, high * 0.10, -high * 0.5 / tan(deg_to_rad(camera.fov * 0.5)) + box.position.z * 0.5), middle)


## 카메라가 그 자리에 놓인 뒤에야 look_at 을 쓸 수 있어 조금 늦춰 겨눈다.
func _ready() -> void:
	camera.make_current()
