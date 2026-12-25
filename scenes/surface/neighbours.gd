extends Node3D
## 그곳에 사는 이웃 다섯. 집 앞을 서성이다가 주인공이 오면 돌아보고 손을 흔든다.

const PlanetMap := preload("res://scenes/surface/planet_projection.gd")
const Figure := preload("res://scenes/characters/figure.gd")
const Exo := preload("res://src/catalog/exo_catalog.gd")
const ExoLooks := preload("res://scenes/surface/exo_looks.gd")
const RADIUS := PlanetMap.RADIUS
const SIZE := 3.5
const FIGURES := {
	"sol.earth": "chief", "sol.earth.moon": "rabbit", "sol.mars": "dokkaebi", "sol.venus": "upside", "sol.mercury": "wanderer",
	"sol.jupiter.io": "swan", "sol.jupiter.europa": "beluga", "sol.saturn.titan": "bean", "sol.pluto": "yeti",
	"proxima.b": "potted", "trappist1.e": "bell", "kepler16.moon": "shadowfolk", "psr1257.c": "keeper", "andromeda.library": "bookworm",
	"sol.jupiter": "spinner", "sol.saturn": "hula", "sol.uranus": "sleepy", "sol.neptune": "kitefolk",
	"sirius.isle": "wolfpup", "tauceti.isle": "listener", "altair.isle": "calf", "vega.isle": "yarnfolk",
	"pleiades.isle": "seedling", "polaris.isle": "compassfolk", "betelgeuse.isle": "balloonfolk",
}
## 이웃마다 [꾸밈, 크기]. 같은 종족 다섯을 알아보게 한다.
const DRESS := {
	"sol.earth": [["", 1.06]],
	"sol.earth.moon": [["mallet", 1.0], ["flower", 0.94], ["band", 1.08], ["leafcrown", 0.88], ["ribbon", 0.98]],
	"sol.mars": [["goggles", 1.0], ["band", 0.9], ["beanie", 1.06], ["tophat", 0.94], ["mallet", 1.08]],
	"sol.venus": [["ribbon", 1.0], ["flower", 0.92], ["band", 1.06], ["leafcrown", 1.0], ["tophat", 0.95]],
	"sol.mercury": [["straw", 1.0], ["band", 1.05], ["beanie", 0.9], ["lantern", 1.0], ["tophat", 0.96]],
	"sol.jupiter": [["", 1.0], ["star", 0.92], ["flower", 1.0], ["goggles", 1.06], ["ribbon", 0.9]],
	"sol.saturn": [["band", 1.0], ["ribbon", 0.86], ["flower", 1.05], ["tophat", 1.02], ["beanie", 0.95]],
	"sol.uranus": [["", 1.0], ["books", 1.04], ["star", 0.92], ["ribbon", 0.96], ["flower", 1.05]],
	"sol.neptune": [["", 1.0], ["goggles", 0.95], ["flower", 1.05], ["ribbon", 0.92], ["star", 1.0]],
	"sirius.isle": [["band", 1.0], ["ribbon", 0.86], ["beanie", 1.06], ["goggles", 0.95], ["leafcrown", 1.0]],
	"tauceti.isle": [["leafcrown", 1.0], ["band", 0.92], ["beanie", 1.05], ["flower", 0.9], ["tophat", 1.0]],
	"altair.isle": [["straw", 1.05], ["flower", 0.92], ["band", 1.0], ["leafcrown", 0.96], ["ribbon", 0.9]],
	"vega.isle": [["ribbon", 1.0], ["flower", 0.94], ["", 1.06], ["star", 0.96], ["band", 1.0]],
	"pleiades.isle": [["flower", 1.04], ["star", 0.92], ["ribbon", 0.95], ["leafcrown", 1.0], ["beanie", 0.92]],
	"polaris.isle": [["beanie", 1.0], ["band", 0.94], ["star", 0.92], ["tophat", 1.02], ["ribbon", 0.96]],
	"betelgeuse.isle": [["", 1.0], ["beanie", 0.95], ["goggles", 1.04], ["ribbon", 0.92], ["star", 1.0]],
	"sol.jupiter.io": [["beanie", 1.0], ["ribbon", 0.92], ["flower", 1.05], ["band", 0.9], ["goggles", 1.06]],
	"sol.jupiter.europa": [["shell", 1.0], ["star", 0.92], ["ribbon", 1.06], ["straw", 0.96], ["beanie", 1.0]],
	"sol.saturn.titan": [["goggles", 1.05], ["leafcrown", 0.92], ["beanie", 1.0], ["flower", 0.88], ["straw", 1.02]],
	"sol.pluto": [["band", 1.05], ["ribbon", 0.96], ["beanie", 1.0], ["star", 0.78], ["tophat", 1.0]],
	"proxima.b": [["flower", 0.86], ["parasol", 1.04], ["straw", 1.0], ["ribbon", 0.95], ["star", 0.92]],
	"trappist1.e": [["ribbon", 1.0], ["flower", 0.92], ["tophat", 1.05], ["lantern", 0.95], ["goggles", 1.0]],
	"kepler16.moon": [["tophat", 1.05], ["band", 1.0], ["ribbon", 0.94], ["star", 0.9], ["beanie", 1.0]],
	"psr1257.c": [["", 1.0], ["tophat", 1.05], ["shell", 0.92], ["band", 1.08], ["star", 0.95]],
	"andromeda.library": [["books", 1.0], ["tophat", 1.04], ["goggles", 0.95], ["ribbon", 0.94], ["star", 0.82]],
}

var people: Array = []     ## [{index, name, node, flat, home, way(지금 방향), goal, wait, seen}]

var _world: Node3D
var _random := RandomNumberGenerator.new()


static func figure_of(place: String, index: int, person: Dictionary) -> Array:
	if person.has("hero"):
		return [person["hero"], {"size": SIZE, "seed": index * 1.7}]
	if Exo.has(place):
		return ExoLooks.folk(place, index, SIZE)
	var dress: Array = DRESS.get(place, [["", 1.0]])
	var own: Array = dress[index % dress.size()]
	var look := {"size": SIZE * float(own[1]), "seed": index * 1.7 + 0.4}
	if not str(own[0]).is_empty():
		look["accessory"] = own[0]
	return [FIGURES.get(place, "rabbit"), look]


func setup(world: Node3D, place: String, neighbours: Array) -> void:
	_world = world
	_random.seed = hash(place)
	for index: int in range(mini(neighbours.size(), world.homes.size())):
		var made: Array = figure_of(place, index, neighbours[index])
		var node := Figure.new()
		add_child(node)
		node.setup(made[0], made[1])
		node.north = world.sun_way        # 나침이의 바늘은 늘 북극성을 가리킨다
		var home: Dictionary = world.homes[index]
		var spot: Vector2 = home["flat"] + home["door"] * 10.5 + home["door"].orthogonal() * (2.4 if index % 2 == 0 else -2.4)
		if place == "sol.earth" and index == 0 and world.landmark != Vector2.INF:
			# 국장님은 우체국 앞을 지킨다.
			spot = world.landmark - world.landmark.normalized() * 16.0
		people.append({"index": index, "name": neighbours[index]["name"], "node": node, "flat": spot, "home": spot, "way": home["door"],
				"goal": spot, "wait": _random.randf_range(1.0, 5.0), "seen": false})
		_stand(people[index])


func update(delta: float, player: Vector3, talking: int) -> void:
	for person: Dictionary in people:
		var node: Node3D = person["node"]
		var here: Vector2 = person["flat"]
		var normal := PlanetMap.normal_at(here.x, here.y)
		var gap := RADIUS * normal.angle_to(player)
		var walking := false
		if person["index"] == talking or gap < 24.0:
			var toward := PlanetMap.from_sphere(player) - here
			if toward.length() > 0.5:
				person["way"] = (person["way"] as Vector2).slerp(toward.normalized(), 1.0 - exp(-delta * 6.0)) if (person["way"] as Vector2).dot(toward) > -0.98 * toward.length() \
						else (person["way"] as Vector2).rotated(delta * 4.0)
			if not person["seen"]:
				person["seen"] = true
				node.wave(1.8)
		else:
			if gap > 60.0:
				person["seen"] = false
			var goal: Vector2 = person["goal"]
			if here.distance_to(goal) < 0.6:
				person["wait"] = float(person["wait"]) - delta
				if float(person["wait"]) <= 0.0:
					person["wait"] = _random.randf_range(2.5, 7.0)
					person["goal"] = person["home"] + Vector2.from_angle(_random.randf() * TAU) * _random.randf_range(2.0, 6.5)
			else:
				var way := (goal - here).normalized()
				person["flat"] = here + way * 5.5 * delta
				person["way"] = way
				walking = true
		node.walk_speed = 0.55 if walking else 0.0
		_stand(person)


func _stand(person: Dictionary) -> void:
	var node: Node3D = person["node"]
	var size: float = node.scale.x
	var here: Transform3D = _world.stand(person["flat"], 0.0, person["way"])
	node.transform = Transform3D(here.basis.orthonormalized() * Basis.from_scale(Vector3.ONE * size), here.origin)


## 모두가 서 있는 자리(단위 벡터)
func ways() -> Array:
	return people.map(func(person: Dictionary) -> Vector3: return way_of(person["index"]))


func way_of(index: int) -> Vector3:
	var flat: Vector2 = people[index]["flat"]
	return PlanetMap.normal_at(flat.x, flat.y)


func find(name_: String) -> int:
	for person: Dictionary in people:
		if person["name"] == name_:
			return person["index"]
	return -1


## 주인공에게 가장 가까운 이웃. within 보다 멀면 -1.
func nearest(player: Vector3, within: float) -> int:
	var best := -1
	var closest := within
	for person: Dictionary in people:
		var gap := RADIUS * way_of(person["index"]).angle_to(player)
		if gap < closest:
			closest = gap
			best = person["index"]
	return best
