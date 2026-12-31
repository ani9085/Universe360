extends Node
## 처음 온 별의 첫인상. 로켓에서 내리면 그 별의 명물을 한 바퀴 비추고, 만나야 할 이웃이 손을 흔드는 모습을 보여 준 뒤 주인공에게 돌아온다.
## 아무 단추나 누르면 다음 장면으로 넘어간다. 움직임을 줄였거나 친구들과 함께 온 때에는 하지 않는다(surface_view.gd 가 고른다).

signal over
signal showed(what: String)         ## "place" 명물, "friend" 이웃

const PlanetMap := preload("res://scenes/surface/planet_projection.gd")

const PLACE_SECONDS := 5.2
const FRIEND_SECONDS := 2.8
const AROUND := 0.5                 ## 명물을 비추며 도는 각도(라디안)

var focus: Array = []              ## 지금 가리지 않고 보여야 하는 자리
var up := Vector3.UP                 ## 지금 보고 있는 땅의 위쪽

var _world: Node3D
var _walker: Node3D
var _shots: Array = []
var _now := -1
var _time := 0.0


## person: 이웃(neighbours.gd 의 people 가운데 하나). 없으면 빈 사전
func setup(world: Node3D, walker: Node3D, person: Dictionary) -> Node:
	_world = world
	_walker = walker
	if world.landmark != Vector2.INF and world.symbol != null:
		_shots.append(_place_shot())
	if not person.is_empty():
		_shots.append(_friend_shot(person))
	return self


func begin() -> void:
	_next()


func skip() -> void:
	_next()


func stop() -> void:
	_now = _shots.size()
	_walker.held = {}
	set_process(false)


func _next() -> void:
	_now += 1
	_time = 0.0
	if _now >= _shots.size():
		stop()
		over.emit()
		return
	var shot: Dictionary = _shots[_now]
	up = shot["up"]
	focus = shot["focus"]
	if shot.has("begin"):
		shot["begin"].call()
	showed.emit(shot["what"])
	_look()


func _process(delta: float) -> void:
	if _now < 0 or _now >= _shots.size():
		return
	_time += delta
	if _time >= float(_shots[_now]["seconds"]):
		_next()
	else:
		_look()


func _look() -> void:
	var shot: Dictionary = _shots[_now]
	var part := clampf(_time / float(shot["seconds"]), 0.0, 1.0)
	_walker.held = shot["see"].call(part * (2.0 - part))      # 천천히 멈춘다


## 명물이 화면 아래 삼분의 이를 채우고, 위쪽 하늘에는 이름이 들어간다
func _place_shot() -> Dictionary:
	var way := PlanetMap.normal_at(_world.landmark.x, _world.landmark.y)
	var foot: Vector3 = way * (PlanetMap.radius + _world.height_at(_world.landmark.x, _world.landmark.y))
	var tall := 14.0
	var wide := 6.0
	for skin: MeshInstance3D in _world.symbol.find_children("*", "MeshInstance3D", true, false):
		var box: AABB = skin.global_transform * skin.get_aabb()
		for index: int in range(8):
			var off := box.get_endpoint(index) - foot
			tall = maxf(tall, off.dot(way))
			wide = maxf(wide, (off - way * off.dot(way)).length() * 0.75)
	var far := clampf(maxf(tall * 2.0, wide * 2.3), 30.0, 80.0)
	var home := PlanetMap.normal_at(0.0, 0.0)
	var side := _open_side(way, far, _lying(home - way, way), AROUND * 0.5)
	return {"what": "place", "seconds": PLACE_SECONDS, "up": way, "focus": [foot + side * wide * 1.1 + way * tall * 0.4], "see": func(part: float) -> Dictionary:
		var turn := side.rotated(way, (part - 0.5) * AROUND)
		var eye := foot + turn * far * (1.06 - 0.12 * part) + way * (tall * 0.22 + 3.0 + part * 2.0)
		return {"eye": eye, "at": foot + way * tall * 0.66, "up": way}}


## 이웃을 앞에서 조금 비켜 본다. 그동안 그 자리에 서서 손을 흔든다
func _friend_shot(person: Dictionary) -> Dictionary:
	var flat: Vector2 = person["flat"]
	var node: Node3D = person["node"]
	var way := PlanetMap.normal_at(flat.x, flat.y)
	var foot: Vector3 = way * (PlanetMap.radius + _world.height_at(flat.x, flat.y))
	var size: float = node.scale.x
	var face := _lying(PlanetMap.to_sphere(flat.x + person["way"].x, flat.y + person["way"].y) - PlanetMap.to_sphere(flat.x, flat.y), way)
	var side := _open_side(way, 20.0, face, 0.0, 0.7)
	return {"what": "friend", "seconds": FRIEND_SECONDS, "up": way, "focus": [foot + way * size * 1.4],
		"begin": func() -> void:
			person["goal"] = person["flat"]
			person["wait"] = FRIEND_SECONDS + 2.0
			person["way"] = PlanetMap.from_sphere(way + side.rotated(way, -0.28) * 0.06) - PlanetMap.from_sphere(way)
			person["way"] = (person["way"] as Vector2).normalized()
			node.wave(FRIEND_SECONDS)
			node.feel("happy", FRIEND_SECONDS + 1.0),
		"see": func(part: float) -> Dictionary:
			return {"eye": foot + side * (24.0 - 3.6 * part) + way * size * 1.55, "at": foot + way * size * 1.02 + side.cross(way) * 0.6, "up": way}}


func _lying(vector: Vector3, normal: Vector3) -> Vector3:
	var flat := vector - normal * vector.dot(normal)
	return flat.normalized() if flat.length() > 0.001 else normal.cross(Vector3.RIGHT).normalized()


## 집과 산에 가리지 않고 되도록 해를 받는 쪽. want 에서 most 보다 더 돌아가지는 않는다
func _open_side(way: Vector3, far: float, want: Vector3, swing: float, most: float = PI) -> Vector3:
	var best := want
	var best_worth := -INF
	var sun := _lying(_world.sun_way, way)
	for step: int in range(-6, 7):
		var turn := step * most / 6.0
		var side := want.rotated(way, turn)
		var room := 9.0
		for lean: float in ([-swing, 0.0, swing] if swing > 0.0 else [0.0]):
			for part: float in [0.4, 0.6, 0.8, 1.0]:
				var spot := (way * PlanetMap.radius + side.rotated(way, lean) * far * part).normalized()
				for wall: Dictionary in _walker.walls:
					room = minf(room, PlanetMap.radius * (spot.angle_to(wall["normal"]) - float(wall["angle"])))
				for hill: Dictionary in _world.scenery.hills:
					room = minf(room, PlanetMap.radius * spot.angle_to(hill["way"]) - float(hill["radius"]) * 0.8)
		var worth := minf(room, 4.0) * 1.2 + side.dot(sun) * 1.6 - absf(turn) * 0.7
		if worth > best_worth:
			best_worth = worth
			best = side
	return best
