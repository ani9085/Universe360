extends SubViewportContainer
## 행성 카드에 붙는 그림. 진짜 사진이 없는 곳은 게임에서 그린 모습을 작은 무대에 차려 보여 준다.

const Ui := preload("res://src/ui/ui_kit.gd")
const Exo := preload("res://src/catalog/exo_catalog.gd")
const BodyStyle := preload("res://scenes/space/body_style.gd")
const Looks := preload("res://scenes/surface/world_looks.gd")
const StarField := preload("res://scenes/common/star_field.gd")
const SystemScene := preload("res://scenes/cosmos/system_scene.gd")

const SUN := Vector3(-60, 26, 58)
const HOLE_AWAY := 19.0

var _stage: Node3D
var _camera: Camera3D
var _spin: Node3D
var _system: Node3D


func setup(session: RefCounted, id: String, subject: String, big: Vector2) -> SubViewportContainer:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = big
	var port := SubViewport.new()
	port.own_world_3d = true
	port.msaa_3d = Viewport.MSAA_4X
	port.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(port)
	_stage = Node3D.new()
	port.add_child(_stage)
	_light_up()
	var body: Dictionary = session.catalog.get_body(subject)
	match str(body["kind"]):
		"blackhole":
			_whole_scene(session, subject)
			_camera.position = Vector3(sin(0.5) * cos(0.22), sin(0.22), cos(0.5) * cos(0.22)) * HOLE_AWAY
		"galaxy":
			_whole_scene(session, subject)
			_camera.position = Vector3(3.0, 2.2, 12.0)
		_:
			_stage.add_child(StarField.create(Vector3.ZERO, SystemScene.galactic_turn(), 900.0, {"faint": 5.6, "gain": 0.75}))
			if body["kind"] == "star":
				_star(session, id, body)
			else:
				_ball(session, subject, body)
	return self


func _light_up() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#04070f")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#7f93b8")
	environment.ambient_light_energy = 0.62
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.glow_enabled = true
	environment.glow_intensity = 0.5
	environment.glow_bloom = 0.0
	environment.glow_hdr_threshold = 1.15
	var world := WorldEnvironment.new()
	world.environment = environment
	_stage.add_child(world)
	_camera = Camera3D.new()
	_camera.fov = 30.0
	_camera.near = 0.02
	_camera.far = 6400.0
	_stage.add_child(_camera)


## 블랙홀과 은하는 지도의 장면을 그대로 빌려 온다.
func _whole_scene(session: RefCounted, id: String) -> void:
	_system = SystemScene.new()
	_stage.add_child(_system)
	_system.build(id, session.catalog, session.ephemeris, session.current_jd())
	_camera.fov = 40.0
	for made: String in _system.bodies:
		# 이야기로 지은 곳(안드로메다 책방)은 진짜 모습을 보이는 그림에 넣지 않는다
		if made != id and session.catalog.is_imagined(made):
			(_system.bodies[made]["node"] as Node3D).visible = false


func _sphere(radius: float, paint: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 72
	mesh.rings = 36
	var ball := MeshInstance3D.new()
	ball.mesh = mesh
	ball.material_override = paint
	return ball


func _ball(session: RefCounted, id: String, body: Dictionary) -> void:
	var look: Dictionary = BodyStyle.style(id)
	var lean := _planet(id, 1.0)
	_stage.add_child(lean)
	_spin = lean.get_child(0)
	_camera.position = Vector3(0, 0.75 if look.has("ring") else 0.0, 11.4 if look.has("ring") else 4.9)
	var parent: Dictionary = session.catalog.get_body(str(body["parent_id"]))
	if body["kind"] == "moon":
		# 어미 행성을 멀찍이 뒤에 둔다
		var back := _planet(parent["id"], 3.4 if parent["id"] != "sol.earth" else 0.62)
		back.position = Vector3(-7.4, 3.2, -20.0)
		_stage.add_child(back)
		_camera.position = Vector3(0, 0, 5.6)
		return
	if not str(body["id"]).begins_with("sol."):
		# 그 행성의 해를 그 색으로 켠다
		var kelvin: Variant = Exo.traits(id)["kelvin"] if Exo.has(id) else parent.get("temperature_k")
		var color := BodyStyle.star_color(float(kelvin) if kelvin != null else (40000.0 if parent["kind"] == "pulsar" else 5000.0))
		var spots: Array = [Vector3(-9.6, 4.1, -26.0)]
		if body["id"] == "kepler16.b" or (Exo.has(id) and Exo.traits(id)["around_two"]):
			spots.append(Vector3(-7.0, 4.9, -27.0))
		for index: int in range(spots.size()):
			var glow := BodyStyle.glow_quad(6.4 if index == 0 else 3.8, color if index == 0 else BodyStyle.star_color(3100.0), 1.5, 2.6)
			glow.position = spots[index]
			_stage.add_child(glow)


func _planet(id: String, radius: float) -> Node3D:
	var look: Dictionary = BodyStyle.style(id)
	var lean := Node3D.new()
	lean.rotation = Vector3(0.12, 0.0, deg_to_rad(float(look.get("tilt", 0.0))))
	var paint: ShaderMaterial = BodyStyle.planet_material(id)
	paint.set_shader_parameter("sun_position", SUN)
	lean.add_child(_sphere(radius, paint))
	if look.has("ring"):
		var plane := PlaneMesh.new()
		plane.size = Vector2.ONE * radius * 2.0 * 2.27
		var ring := MeshInstance3D.new()
		ring.mesh = plane
		ring.material_override = BodyStyle.ring_material(Color(str(look["ring"])))
		lean.add_child(ring)
	return lean


func _star(_session: RefCounted, id: String, body: Dictionary) -> void:
	var kelvin := float(body["temperature_k"])
	var color := BodyStyle.star_color(kelvin)
	var paint_ := BodyStyle.sun_material(kelvin)
	paint_.set_shader_parameter("energy", 1.12)                 # 카드에서는 얼굴이 보일 만큼만 켠다
	paint_.set_shader_parameter("color_hot", color.lerp(Color.WHITE, 0.3))
	paint_.set_shader_parameter("color_cool", color.darkened(0.16))
	var ball := _sphere(1.0, paint_)
	var sky: Dictionary = Looks.of(id)["sun"]
	if sky.has("face"):
		var paint := BodyStyle.face_material(sky)
		paint.set_shader_parameter("energy", float(sky["face"].get("energy", 1.2)) * 1.25)
		ball.material_override = paint
		ball.scale.y = float(sky["face"].get("flat", 1.0))
		ball.rotation.z = deg_to_rad(float(sky["face"].get("tilt", 0.0)))
	_stage.add_child(ball)
	_stage.add_child(BodyStyle.glow_quad(7.0, color, 0.62, 3.0))
	_stage.add_child(BodyStyle.glow_quad(3.4, color.lerp(Color.WHITE, 0.3), 0.75, 1.6))
	_camera.position = Vector3(0, 0, 6.4)


func _ready() -> void:
	_camera.make_current()
	_camera.look_at(Vector3.ZERO)
	if _system != null:
		_system.follow(_camera)


## 멀리서 곁으로 다가간다. 회전대에서 엽서를 고른 때에 쓴다.
func dive() -> void:
	if Ui.Settings.value("calm") or _system != null:
		return
	var near := _camera.position
	_camera.position = near * 3.4
	create_tween().tween_property(_camera, "position", near, 1.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)


func _process(delta: float) -> void:
	if _spin != null and not Ui.Settings.value("calm"):
		_spin.rotate_y(delta * 0.07)
