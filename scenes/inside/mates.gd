extends Node
## 같은 방에 들어와 있는 친구들. 자리는 바깥의 걷기와 같은 길로 오가고(crew.gd), 여기서는 방 안의 모습만 세운다.
## 방 안의 자리는 바라보는 쪽을 적는 칸에 반구로 접어 담는다. 그래서 말의 모양(wire.gd)을 늘리지 않는다.

const Figure := preload("res://scenes/characters/figure.gd")
const Goods := preload("res://src/content/goods.gd")
const Inside := preload("res://src/home/rooms.gd")
const Sfx := preload("res://src/ui/sfx.gd")

const SPAN := 14.0                 ## 접어 담을 수 있는 방의 반 폭
const NEAR := 1.15                 ## 이보다 가까이 서면 겹쳐 보인다
const SAME := 0.012                ## 문의 자리가 이만큼(라디안) 안이면 같은 집이다

var _view: Node3D
var _room: Control
var _door := Vector3.UP
var _here: Dictionary = {}         ## 자리 → {"node", "flat", "goal", "high", "heading", "seat"}


## 방 안의 자리를 방향 하나로 접는다
static func fold(flat: Vector2) -> Vector3:
	var side := (flat / SPAN).limit_length(0.99)
	return Vector3(side.x, sqrt(1.0 - side.length_squared()), side.y)


static func unfold(way: Vector3) -> Vector2:
	return Vector2(way.x, way.z) * SPAN


func setup(view: Node3D, room: Control, door: Vector3) -> Node:
	_view = view
	_room = room
	_door = door
	return self


func _process(delta: float) -> void:
	var crew: Node3D = _view.crew
	for seat: int in _here.keys():
		if crew == null or not _beside_me(crew.people.get(seat, {}), crew):
			_room.people.erase(_here[seat])
			_here[seat]["node"].queue_free()
			_here.erase(seat)
			Sfx.play("hatch", 0.3)
	if crew == null:
		_room.tags = []
		return
	for seat: int in crew.people:
		if _beside_me(crew.people[seat], crew):
			_move(seat, crew.people[seat], crew, delta)
	_room.tags = _tags(crew)


func _beside_me(person: Dictionary, crew: Node3D) -> bool:
	return not person.is_empty() and person["doing"] in [crew.ROOM, crew.ROOM_SIT] and (person["goal"] as Vector3).angle_to(_door) < SAME


func _move(seat: int, person: Dictionary, crew: Node3D, delta: float) -> void:
	var goal := unfold(person["room"])
	if not _here.has(seat):
		var body: Node3D = Figure.new()
		body.setup(person["hero"], {"size": 1.0, "seed": 2.3 * seat, "helmet": false})
		_here[seat] = {"node": body, "flat": goal, "moving": true, "heading": PI, "friend": seat}
		_room.add_person(body, goal, PI, _here[seat])
		body.wave(1.4)
		Sfx.play("hatch", 0.4)
	var one: Dictionary = _here[seat]
	var node: Node3D = one["node"]
	if person["doing"] == crew.ROOM_SIT:
		var id := _seat_near(goal)
		if id != 0:
			one["flat"] = goal
			if one.get("seat", 0) != id:
				one["seat"] = id
				one["side"] = _room.free_side(id, one)
				Sfx.play("wood", 0.4)
				if _room.seat == id:
					_room.sync(_room.scene.room, _room.scene.designs)
			_room.seat_figure(node, id, one["side"])
			return
	one.erase("seat")
	node.seated = 0.0
	var before: Vector2 = one["flat"]
	one["flat"] = before.lerp(goal, 1.0 - exp(-10.0 * delta)) if before.distance_to(goal) < 5.0 else goal
	var step: Vector2 = one["flat"] - before
	if step.length() > 0.004:
		one["heading"] = lerp_angle(one["heading"], atan2(-step.x, -step.y), minf(delta * 10.0, 1.0))
	# 가만히 선 친구와 겹치면 내가 조금 비켜 선다. 친구의 화면에서도 서로 그렇게 한다
	var gap: Vector2 = _room.flat - one["flat"]
	if gap.length() < NEAR and _room.seat == 0 and not _room.airborne():
		var aside: Vector2 = _room.flat + (gap.normalized() if gap.length() > 0.05 else Vector2.RIGHT.rotated(seat)) * minf(delta * 2.0, NEAR - gap.length())
		if _room._roomy(aside):
			_room.flat = aside
	node.walk_speed = person["speed"]
	node.transform = Transform3D(Basis(Vector3.UP, one["heading"]), Vector3(one["flat"].x, person["up"], one["flat"].y))


func _seat_near(at: Vector2) -> int:
	var best := 1.2
	var found := 0
	for item: Dictionary in _room.scene.room["items"]:
		if Goods.seat_of(Inside.design_of(_room.scene.designs, item["design"])) <= 0.0:
			continue
		var stood: Vector3 = _room.scene.nodes[item["id"]].position
		if Vector2(stood.x, stood.z).distance_to(at) < best:
			best = Vector2(stood.x, stood.z).distance_to(at)
			found = item["id"]
	return found


func _tags(crew: Node3D) -> Array:
	return _here.keys().map(func(seat: int) -> Dictionary:
		var node: Node3D = _here[seat]["node"]
		return {"key": "mate%d" % seat, "at": node.position + Vector3(0, 2.5, 0), "words": crew.name_of(seat), "ink": crew.INKS[seat], "filled": true})
