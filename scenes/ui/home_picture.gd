extends SubViewportContainer
## 빚는 중인 별과 행성을 작은 무대에 차려 보여 준다. 고른 것이 바로 모습에 드러난다:
## 별의 빛깔과 크기, 별이 다가오고 물러나는 거리, 축의 기울기, 달의 수.

const Ui := preload("res://src/ui/ui_kit.gd")
const Own := preload("res://src/content/own_world.gd")
const BodyStyle := preload("res://scenes/space/body_style.gd")
const ExoLooks := preload("res://scenes/surface/exo_looks.gd")
const StarField := preload("res://scenes/common/star_field.gd")
const SystemScene := preload("res://scenes/cosmos/system_scene.gd")

const NEAR := Vector3(-2.0, 1.95, -3.2)         ## 가장 가까운 별의 자리
const FAR := Vector3(-6.0, 5.0, -21.0)          ## 가장 먼 별의 자리
const STAR_SIZE := {"red": 0.62, "orange": 0.86, "yellow": 1.0, "white": 1.32}
const MOON_SIZE: Array = [0.2, 0.13, 0.085]
const MOON_ROOM: Array = [1.95, 1.62, 1.36]

var _camera: Camera3D
var _star: Node3D
var _planet: Node3D
var _pole: Node3D
var _spin: Node3D
var _moons: Node3D
var _light: DirectionalLight3D
var _paint: ShaderMaterial
var _away := -1.0                 ## 별까지의 거리(걸음). 바꾸면 미끄러져 간다
var _lean := 0.0
var _kind := ""
var _ground := ""
var _imagined: Dictionary = {}
var _tween: Tween


func setup(big: Vector2) -> SubViewportContainer:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = big
	var port := SubViewport.new()
	port.own_world_3d = true
	port.msaa_3d = Viewport.MSAA_4X
	port.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(port)
	var stage := Node3D.new()
	port.add_child(stage)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#060b18")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#7f93b8")
	environment.ambient_light_energy = 0.62
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.glow_enabled = true
	environment.glow_intensity = 0.5
	environment.glow_hdr_threshold = 1.15
	var world := WorldEnvironment.new()
	world.environment = environment
	stage.add_child(world)
	stage.add_child(StarField.create(Vector3.ZERO, SystemScene.galactic_turn(), 900.0, {"faint": 5.6, "gain": 0.75}))
	_star = Node3D.new()
	stage.add_child(_star)
	_planet = Node3D.new()
	_planet.position = Vector3(0.25, -0.3, 0.0)
	stage.add_child(_planet)
	_pole = Node3D.new()
	_planet.add_child(_pole)
	_moons = Node3D.new()
	_moons.rotation = Vector3(0.34, 0.0, 0.1)
	_planet.add_child(_moons)
	_camera = Camera3D.new()
	_camera.fov = 42.0
	_camera.near = 0.02
	_camera.far = 6400.0
	_camera.position = Vector3(0, 0, 6.4)
	stage.add_child(_camera)
	return self


func _ready() -> void:
	_camera.make_current()


## 멀리서 곁으로 다가간다(planet_picture.gd 와 같다).
func dive() -> void:
	if Ui.Settings.value("calm"):
		return
	var near := _camera.position
	_camera.position = near * 2.6
	create_tween().tween_property(_camera, "position", near, 1.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)


## 고른 대로 다시 차린다. 바뀐 것만 새로 만든다.
## made: 내 별이 아니라 상상의 별이면 그 성질(far_stars.gd 의 traits). 빛깔과 무늬를 거기서 고른다
func show_home(home: Dictionary, made: Dictionary = {}) -> void:
	_imagined = made
	var calm: bool = Ui.Settings.value("calm") or not is_inside_tree() or _away < 0.0
	if _kind != home["star"]:
		_kind = home["star"]
		_dress_star(float(Own.STARS[_kind]["kelvin"]), float(STAR_SIZE[_kind]))
	var ground := "%s|%d|%d" % [Own.climate(home), int(Own.facing(home)), int(made.get("seed", 0))]
	if ground != _ground:
		_ground = ground
		_dress_planet(home)
	_dress_moons(0 if Own.facing(home) else int(home["moons"]))
	if _tween != null:
		_tween.kill()
	var lean := deg_to_rad(float(Own.tilt_degrees(home)))
	if calm:
		_slide(float(home["reach"]))
		_tip(lean)
		return
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_method(_slide, _away, float(home["reach"]), 0.7)
	_tween.tween_method(_tip, _lean, lean, 0.7)


func _slide(away: float) -> void:
	_away = away
	_star.position = NEAR.lerp(FAR, pow(away / 4.0, 0.8))
	if _paint != null:
		_paint.set_shader_parameter("sun_position", _lit_from())


## 별은 행성 뒤쪽에 떠 있지만, 앞면이 보이도록 앞에서 비스듬히 비춘다
func _lit_from() -> Vector3:
	return Vector3(_star.position.x, _star.position.y, absf(_star.position.x) * 0.9) * 40.0


func _tip(lean: float) -> void:
	_lean = lean
	_pole.rotation = Vector3(0.12, 0.0, -lean)


func _dress_star(kelvin: float, size_: float) -> void:
	Ui.clear(_star)
	var color := BodyStyle.star_color(kelvin)
	var paint := BodyStyle.sun_material(kelvin)
	paint.set_shader_parameter("energy", 1.12)
	paint.set_shader_parameter("color_hot", color.lerp(Color.WHITE, 0.3))
	paint.set_shader_parameter("color_cool", color.darkened(0.16))
	_star.add_child(_ball(size_ * 0.62, paint))
	_star.add_child(BodyStyle.glow_quad(size_ * 5.2, color, 0.75, 2.8))


func _dress_planet(home: Dictionary) -> void:
	Ui.clear(_pole)
	_paint = BodyStyle.material_of(ExoLooks.body_of(Own.traits_of(home) if _imagined.is_empty() else _imagined))
	_spin = _ball(1.0, _paint)
	_pole.add_child(_spin)
	# 기울기를 볼 수 있게 축에 막대를 꽂는다
	var stick := CylinderMesh.new()
	stick.top_radius = 0.016
	stick.bottom_radius = 0.016
	stick.height = 2.62
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color = Ui.PAPER
	var pole := MeshInstance3D.new()
	pole.mesh = stick
	pole.material_override = ink
	_pole.add_child(pole)
	for side: float in [-1.31, 1.31]:
		var knob := _ball(0.045, ink)
		knob.position.y = side
		_pole.add_child(knob)


func _dress_moons(count: int) -> void:
	while _moons.get_child_count() > count:
		var last := _moons.get_child(-1)
		_moons.remove_child(last)
		last.queue_free()
	while _moons.get_child_count() < count:
		var index := _moons.get_child_count()
		var arm := Node3D.new()
		arm.rotation.y = [0.6, 2.9, 5.0][index]
		var paint := BodyStyle.material_of(ExoLooks.MOON_LOOKS[index])
		paint.set_shader_parameter("sun_position", _lit_from())
		var ball := _ball(MOON_SIZE[index], paint)
		ball.position.x = MOON_ROOM[index]
		arm.add_child(ball)
		_moons.add_child(arm)


static func _ball(radius: float, paint: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 64
	mesh.rings = 32
	var ball := MeshInstance3D.new()
	ball.mesh = mesh
	ball.material_override = paint
	return ball


func _process(delta: float) -> void:
	if Ui.Settings.value("calm"):
		return
	if _spin != null:
		_spin.rotate_y(delta * 0.16)
	for index: int in range(_moons.get_child_count()):
		(_moons.get_child(index) as Node3D).rotate_y(delta * [0.16, 0.24, 0.36][index])
