extends Node3D
## 다른 컴퓨터에서 함께 여행하는 친구들. 같은 별에 있는 사람만 세운다.
## 자리는 1초에 열두 번쯤 띄엄띄엄 오므로 그사이를 부드럽게 잇는다.

const PlanetMap := preload("res://scenes/surface/planet_projection.gd")
const Figure := preload("res://scenes/characters/figure.gd")
const Walker := preload("res://scenes/surface/walker.gd")
const Seats := preload("res://scenes/games/seats.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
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
const HOP := 16                        ## 뛰는 중이면 더한다
const ICONS := {READ: "book", TALK: "talk", PLAY: "game", GAZE: "star_line", MAP: "map"}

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
	person["goal_heading"] = pose["heading"]
	person["goal_up"] = pose["up"]
	person["speed"] = pose["speed"]
	person["doing"] = int(pose["doing"]) & 15
	if RADIUS * (person["way"] as Vector3).angle_to(pose["way"]) > FAR:
		person["way"] = pose["way"]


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
		var flat := PlanetMap.from_sphere(way)
		node.transform = Transform3D(PlanetMap.basis_for(way, person["heading"]) * Basis.from_scale(Vector3.ONE * Walker.SIZE),
				way * (RADIUS + _world.foot_at(flat.x, flat.y) + float(person["up"])))
		node.visible = person["doing"] != AWAY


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
				"words": name_ if gap < 40.0 else "%s %d m" % [name_, int(gap)]}
		if ICONS.has(person["doing"]):
			pin["icon"] = ICONS[person["doing"]]
		out.append(pin)
	return out


func head(seat: int) -> Vector3:
	var person: Dictionary = people[seat]
	return (person["node"] as Node3D).global_position + (person["way"] as Vector3) * Walker.SIZE * 2.75
