extends Node3D
## 행성 오르골. 카메라가 하늘로 올라 행성을 한 바퀴 돌고, 놓아 둔 물건이 화면 가운데를 지날 때마다 제 소리를 낸다.
## 착륙장(극)에서 멀수록 낮은 소리다. 악보를 그리는 것이 아니라, 꾸민 모습이 그대로 노래가 된다.

const PlanetMap := preload("res://scenes/surface/planet_projection.gd")
const Things := preload("res://src/content/home_things.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Settings := preload("res://src/ui/settings.gd")

const STEPS := 48                 ## 한 바퀴를 나눈 박자
const BEAT := 0.27                ## 한 박자(초)
const HIGH := 0.72                ## 카메라가 올려다보는 위도(라디안)
const AWAY := 3.05                ## 행성 반지름의 몇 배 떨어져서 보는가
const FARTHEST := 300.0           ## 이보다 먼 것은 가장 낮은 소리
const DEGREES := 12

var camera: Camera3D
var up := Vector3.UP
var played := 0
var _world: Node3D
var _beats: Array = []            ## 박자 → [[물건, 음의 높이]…]
var _turn := 0.0                  ## 지금 지나는 박자(소수)
var _last := -1
var _rise := 0.0
var _from: Transform3D
var _music: Node
var _comb: MeshInstance3D         ## 화면 가운데를 지나는 가는 빛줄. 물건이 여기를 지날 때 울린다


## things: garden.gd 의 물건들. from: 걷던 카메라. music: 배경 음악(오르골이 도는 동안 쉰다)
func setup(world: Node3D, things: Array, from: Camera3D, music: Node) -> void:
	_world = world
	_music = music
	_from = from.global_transform
	for _index: int in range(STEPS):
		_beats.append([])
	for thing: Dictionary in things:
		_beats[beat_of(thing["flat"])].append([thing, degree_of(thing["flat"])])
	_turn = STEPS * fposmod(atan2(_from.origin.z, _from.origin.x) / TAU, 1.0)
	_last = int(_turn)
	camera = Camera3D.new()
	camera.fov = 46.0
	camera.near = 0.5
	camera.far = from.far
	add_child(camera)
	camera.global_transform = _from
	camera.make_current()
	_draw_comb()
	if _music != null:
		_music.hush(true)


## 극에서 적도 너머까지, 땅 위에 뜬 가는 빛줄
func _draw_comb() -> void:
	const PARTS := 40
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for index: int in range(PARTS + 1):
		var part := float(index) / PARTS
		var down := lerpf(0.12, PI * 0.56, part)
		mesh.set_color(Color(1.0, 0.95, 0.78, 0.5 * sin(PI * part)))
		mesh.add_vertex(Vector3(sin(down), cos(down), 0.0) * (PlanetMap.radius + 14.0) + Vector3(0, 0, -0.55))
		mesh.set_color(Color(1.0, 0.95, 0.78, 0.5 * sin(PI * part)))
		mesh.add_vertex(Vector3(sin(down), cos(down), 0.0) * (PlanetMap.radius + 14.0) + Vector3(0, 0, 0.55))
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.vertex_color_use_as_albedo = true
	paint.no_depth_test = true
	_comb = MeshInstance3D.new()
	_comb.mesh = mesh.commit()
	_comb.material_override = paint
	_comb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_comb)


static func beat_of(flat: Vector2) -> int:
	return int(round(fposmod(flat.angle() / TAU, 1.0) * STEPS)) % STEPS


static func degree_of(flat: Vector2) -> int:
	return roundi((1.0 - clampf(flat.length() / FARTHEST, 0.0, 1.0)) * DEGREES)


func update(delta: float) -> void:
	_rise = minf(_rise + delta / 1.6, 1.0) if not Settings.value("calm") else 1.0
	_turn = fposmod(_turn + delta / BEAT, float(STEPS))
	var way := TAU * _turn / STEPS
	var eye := Vector3(cos(way) * cos(HIGH), sin(HIGH), sin(way) * cos(HIGH))
	var goal := Transform3D(Basis.IDENTITY, eye * PlanetMap.radius * AWAY).looking_at(Vector3.DOWN * PlanetMap.radius * 0.12, Vector3.UP)
	var share := smoothstep(0.0, 1.0, _rise)
	camera.global_transform = _from.interpolate_with(goal, share) if share < 1.0 else goal
	up = camera.global_position.normalized()
	_comb.rotation.y = -way
	_comb.visible = share > 0.6
	_world.clear_sky = share          # 하늘 밖에서 보는 셈이라 별이 보인다
	_world.follow(camera.global_transform, up, up * PlanetMap.radius, delta)
	var beat := int(_turn)
	if beat != _last:
		_last = beat
		_ring(beat)


func _ring(beat: int) -> void:
	for index: int in range(mini(_beats[beat].size(), 4)):
		var thing: Dictionary = _beats[beat][index][0]
		if not is_instance_valid(thing["node"]):
			continue
		Sfx.pluck(Things.of(thing["kind"])["voice"], _beats[beat][index][1], 0.8)
		played += 1
		if Settings.value("calm"):
			continue
		var node: Node3D = thing["node"]
		var stood: Transform3D = thing["stood"]
		var high := Transform3D(stood.basis * 1.22, stood.origin + stood.origin.normalized() * 2.4)
		var hop := node.create_tween()
		hop.tween_property(node, "transform", high, 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		hop.tween_property(node, "transform", stood, 0.3).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func finish() -> void:
	_world.clear_sky = 0.0
	if _music != null:
		_music.hush(false)
