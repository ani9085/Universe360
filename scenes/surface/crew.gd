extends Node3D
## 다른 컴퓨터에서 함께 여행하는 친구들. 같은 별에 있는 사람만 세운다.
## 자리는 1초에 열두 번쯤 띄엄띄엄 오므로 그사이를 부드럽게 잇는다.

const Say := preload("res://src/core/say.gd")
const PlanetMap := preload("res://scenes/surface/planet_projection.gd")
const Figure := preload("res://scenes/characters/figure.gd")
const Walker := preload("res://scenes/surface/walker.gd")
const Seats := preload("res://scenes/games/seats.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Dances := preload("res://src/content/dances.gd")
const RADIUS := PlanetMap.RADIUS
const FAR := 60.0                      ## 한 번에 이보다 멀리 옮겨 갔으면 잇지 않고 바로 옮긴다(m)
const INKS: Array = [Seats.INKS[0], Seats.INKS[1], Ui.STAR_DEEP, Ui.INK]      ## 자리마다의 이름표 색
## 지금 하는 일. 몸짓과 함께 숫자로 오간다
const WALK := 0
const READ := 1
const TALK := 2
const PLAY := 3
const GAZE := 4
const MAP := 5
const AWAY := 6                         ## 로켓 안
const SIT := 7                          ## 내 행성의 의자에 앉아 쉰다
const ROOM := 8                          ## 집 안. 바라보는 쪽 칸에 방 안의 자리가 담겨 온다(scenes/inside/mates.gd)
const ROOM_SIT := 9                      ## 집 안의 의자에 앉아 있다
const HOP := 16                        ## 뛰는 중이면 더한다
const KEEP := 9.0                      ## 춤추는 동안 4초마다 다시 알려 오므로, 이만큼 소식이 없으면 그만둔 것으로 본다(초)
const ICONS := {READ: "book", TALK: "talk", PLAY: "game", GAZE: "star_line", MAP: "map", ROOM: "door", ROOM_SIT: "door"}

var people: Dictionary = {}            ## 자리 → {node, hero, way, heading, goal, goal_heading, up, speed, doing}

var _world: Node3D
var _link: Node
var _place := ""


func setup(world: Node3D, place: String, link: Node) -> Node3D:
	_world = world
	_place = place
	_link = link
	link.posed.connect(_on_posed)
	link.crew_changed.connect(_on_crew)
	link.moved.connect(_on_moved)
	return self


func _on_crew() -> void:
	for seat: int in people.keys():
		if _link.crew.get(seat, "") != people[seat]["hero"]:
			_drop(seat)


func _drop(seat: int) -> void:
	people[seat]["node"].queue_free()
	people.erase(seat)


func _on_posed(seat: int, place: String, pose: Dictionary) -> void:
	if place != _place or not _link.crew.has(seat):
		if people.has(seat):
			_drop(seat)
		return
	var fresh := not people.has(seat)
	if fresh:
		var hero: String = _link.crew[seat]
		var node := Figure.new()
		add_child(node)
		node.setup(hero, {"size": Walker.SIZE, "seed": 2.3 * seat, "helmet": _world.look.get("helmet", true) and hero not in ["dalgrak", "kkomul"]})
		people[seat] = {"node": node, "hero": hero, "way": pose["way"], "heading": pose["heading"], "up": pose["up"]}
	var person: Dictionary = people[seat]
	var hopping: bool = int(pose["doing"]) & HOP != 0
	if hopping and not person.get("hopping", false) and pose["up"] < 1.5:
		person["node"].hop(0.62)
	person["hopping"] = hopping
	person["goal"] = pose["way"]
	var within: bool = int(pose["doing"]) & 15 in [ROOM, ROOM_SIT]
	if within:
		person["room"] = pose["heading"]
	else:
		person["goal_heading"] = pose["heading"]
	person["goal_heading"] = person.get("goal_heading", person["heading"])
	person["goal_up"] = pose["up"]
	person["speed"] = pose["speed"]
	person["doing"] = int(pose["doing"]) & 15
	if RADIUS * (person["way"] as Vector3).angle_to(pose["way"]) > FAR:
		person["way"] = pose["way"]


## 친구가 추는 춤과 짓는 표정. 모르는 번호는 못 본 척한다.
func _on_moved(seat: int, dance: int, face: int) -> void:
	if not people.has(seat):
		return
	var node: Node3D = people[seat]["node"]
	if Dances.has(dance):
		node.dance(Dances.id_at(dance), KEEP)
	else:
		node.stop_dance()
	if face >= 0 and face < Dances.FACES.size():
		node.feel(Dances.FACES[face], KEEP)
	elif Dances.has(dance):
		node.feel("hum", KEEP)
	else:
		node.relax()


func update(delta: float) -> void:
	var pull := 1.0 - exp(-10.0 * delta)
	for seat: int in people:
		var person: Dictionary = people[seat]
		var node: Node3D = person["node"]
		var way: Vector3 = (person["way"] as Vector3).slerp(person["goal"], pull).normalized()
		person["way"] = way
		person["heading"] = Walker.tangent((person["heading"] as Vector3).lerp(person["goal_heading"], pull), way)
		person["up"] = lerpf(person["up"], person["goal_up"], pull)
		node.walk_speed = person["speed"]
		node.seated = move_toward(node.seated, 1.0 if person["doing"] == SIT else 0.0, delta * 4.0)
		if person["speed"] > 0.05 and not node.dancing().is_empty():
			node.stop_dance()
			node.relax()
		var flat := PlanetMap.from_sphere(way)
		var ground: Array = _world.foothold(flat)
		person["lean"] = (person.get("lean", ground[0]) as Vector3).lerp(ground[0], pull).normalized()
		node.transform = Transform3D(Basis(Quaternion(way, person["lean"])) * PlanetMap.basis_for(way, person["heading"]) * Basis.from_scale(Vector3.ONE * Walker.SIZE),
				way * (RADIUS + float(ground[1]) + float(person["up"])))
		node.visible = not person["doing"] in [AWAY, ROOM, ROOM_SIT]


## 머리 위 이름표. 멀거나 화면 밖이면 가장자리에서 어느 쪽인지 알려 준다.
func pins(walker: Node3D) -> Array:
	var out: Array = []
	for seat: int in people:
		var person: Dictionary = people[seat]
		if person["doing"] == AWAY:
			continue
		var way: Vector3 = person["way"]
		var gap: float = walker.distance_to(way)
		var name_: String = _link.seat_name(seat)
		var pin := {"key": "crew%d-%d" % [seat, person["doing"]], "at": head(seat), "up": way, "ink": INKS[seat], "filled": true, "edge": gap > 18.0,
				"words": name_ if gap < 40.0 else "%s %s" % [name_, Say.metres(str(int(gap)))]}
		if ICONS.has(person["doing"]):
			pin["icon"] = ICONS[person["doing"]]
		out.append(pin)
	return out


## 이 행성에 서 있는 친구들의 자리
func ways() -> Array:
	return people.values().filter(func(person: Dictionary) -> bool: return not person["doing"] in [AWAY, ROOM, ROOM_SIT]).map(func(person: Dictionary) -> Vector3: return person["way"])


func name_of(seat: int) -> String:
	return _link.seat_name(seat)


func head(seat: int) -> Vector3:
	var person: Dictionary = people[seat]
	return (person["node"] as Node3D).global_position + (person["way"] as Vector3) * Walker.SIZE * 2.75
