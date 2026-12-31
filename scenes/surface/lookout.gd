extends Node3D
## 행성을 바라보는 카메라. 걷는 카메라와 따로 두고, 잠깐 화면을 맡는다. 그림 엽서의 사진을 찍고, 가만히 보기의 눈이 된다.
##   far 하늘 밖에서 행성 전체 · near 주인공 곁에서 땅과 하늘

const PlanetMap := preload("res://scenes/surface/planet_projection.gd")
const FAR := {"high": 0.92, "away": 2.95, "fov": 46.0}
const NEAR := {"reach": 17.0, "tall": 6.0, "fov": 50.0, "aim": 5.2}
const SKY := 12000.0               ## 하늘까지 담는 거리
const CLEAR := 5.0                 ## 가까이서 볼 때 카메라가 땅에서 떨어지는 높이

var _world: Node3D
var _hero: Node3D
var _walls: Array = []              ## 가리는 것들 [{normal, angle}] (walker.gd 의 walls)


func setup(world: Node3D, hero: Node3D, walls: Array = []) -> Node3D:
	_world = world
	_hero = hero
	_walls = walls
	return self


## 하늘 밖에서 보는 자리. way 는 행성을 도는 각도, high 는 위도(라디안), away 는 반지름의 몇 배
static func far_eye(way: float, high: float = FAR["high"], away: float = FAR["away"]) -> Transform3D:
	var eye := Vector3(cos(way) * cos(high), sin(high), sin(way) * cos(high))
	return Transform3D(Basis.IDENTITY, eye * PlanetMap.radius * away).looking_at(Vector3.DOWN * PlanetMap.radius * 0.12, Vector3.UP)


## 주인공 곁에서 보는 자리. way 는 주인공을 도는 각도. 언덕 속에 들지 않게 땅 위로 올린다
func near_eye(way: float) -> Transform3D:
	var up := _hero.global_position.normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized().rotated(up, way)
	var eye: Vector3 = _hero.global_position + side * float(NEAR["reach"]) + up * float(NEAR["tall"])
	var flat := PlanetMap.from_sphere(eye)
	var floor_: float = PlanetMap.radius + _world.height_at(flat.x, flat.y) + CLEAR
	if eye.length() < floor_:
		eye = eye.normalized() * floor_
	return Transform3D(Basis.IDENTITY, eye).looking_at(_hero.global_position + up * float(NEAR["aim"]), up)


## 이쪽에서 주인공이 보이는가. 사이에 물건이나 언덕이 서 있으면 아니다
func _clear(way: float) -> bool:
	var eye := near_eye(way).origin
	var hero: Vector3 = _hero.global_position
	for step: int in range(1, 6):
		var at := eye.lerp(hero, step / 6.0)
		var flat := PlanetMap.from_sphere(at)
		if at.length() < PlanetMap.radius + _world.height_at(flat.x, flat.y) + 1.0:
			return false
	for wall: Dictionary in _walls:
		var foot: Vector3 = wall["normal"] * hero.length()
		var beside := Geometry3D.get_closest_point_to_segment(foot, eye - eye.normalized() * (eye.length() - hero.length()), hero)
		if beside.distance_to(foot) < float(wall["angle"]) * PlanetMap.radius + 1.2 and beside.distance_to(hero) > 2.5:
			return false
	return true


## turn 에서 가장 가까운, 가리지 않는 쪽
func near_way(turn: float) -> float:
	for step: int in range(16):
		var way := TAU * (turn + step / 16.0)
		if _clear(way):
			return way
	return TAU * turn


## 사진 한 장. 화면에는 아무 일도 없다. turn 은 0~1 로 한 바퀴
func photograph(view: String, turn: float, size: Vector2i) -> Image:
	var room := SubViewport.new()
	room.size = size
	room.msaa_3d = Viewport.MSAA_4X
	room.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(room)
	var lens := Camera3D.new()
	room.add_child(lens)
	lens.near = 0.4
	lens.far = SKY
	var far: bool = view == "far"
	lens.fov = float(FAR["fov"] if far else NEAR["fov"])
	lens.global_transform = far_eye(TAU * turn) if far else near_eye(near_way(turn))
	lens.make_current()
	var stood := _hero.global_transform
	var was: float = _world.clear_sky
	_world.clear_sky = 1.0 if far else was
	var up: Vector3 = lens.global_position.normalized() if far else _hero.global_position.normalized()
	if far:
		_hero.visible = false            # 하늘 밖에서는 점으로도 보이지 않는다. 그림자만 남는 일이 없게 한다
	else:
		_hero.global_transform = Transform3D(_facing(up, lens.global_position - _hero.global_position).scaled(stood.basis.get_scale()), stood.origin)
	for _frame: int in range(3):
		_world.follow(lens.global_transform, up, up * PlanetMap.radius if far else _hero.global_position, 0.0)
		await RenderingServer.frame_post_draw
	var image := room.get_texture().get_image()
	_hero.visible = true
	_hero.global_transform = stood
	_world.clear_sky = was
	room.queue_free()
	return image


## 이 자리에서 이쪽을 본 풍경 한 장(집의 창밖). 주인공은 그대로 서 있다
func vista(eye: Transform3D, size: Vector2i) -> Image:
	var room := SubViewport.new()
	room.size = size
	room.msaa_3d = Viewport.MSAA_4X
	room.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(room)
	var lens := Camera3D.new()
	room.add_child(lens)
	lens.near = 0.4
	lens.far = SKY
	lens.fov = 52.0
	lens.global_transform = eye
	lens.make_current()
	for _frame: int in range(3):
		_world.follow(eye, eye.origin.normalized(), _hero.global_position, 0.0)
		await RenderingServer.frame_post_draw
	var image := room.get_texture().get_image()
	room.queue_free()
	return image


static func _facing(up: Vector3, toward: Vector3) -> Basis:
	var ahead := (toward - up * toward.dot(up)).normalized()
	return Basis.looking_at(ahead, up)
