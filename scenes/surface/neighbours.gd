extends Node3D
## 그곳에 사는 이웃 다섯(지구는 여섯). 집 앞을 서성이다가 주인공이 오면 돌아보고 손을 흔든다.

const PlanetMap := preload("res://scenes/surface/planet_projection.gd")
const Figure := preload("res://scenes/characters/figure.gd")
const Settings := preload("res://src/ui/settings.gd")
const Dances := preload("res://src/content/dances.gd")
const Exo := preload("res://src/catalog/exo_catalog.gd")
const Maker := preload("res://src/content/maker.gd")
const ExoLooks := preload("res://scenes/surface/exo_looks.gd")
const Walker := preload("res://scenes/surface/walker.gd")
const Footprint := preload("res://scenes/common/footprint.gd")
const SIZE := 3.5
const ELBOW := 1.0            ## 이웃끼리 비켜 서는 틈(m)
const SHOULDER := 5.4        ## 춤추러 함께 달려올 때 서로 비켜 가는 거리(m)
const GIVE_WAY := 8.0        ## 이만큼 달려도 못 닿았으면 더는 비키지 않고 제자리로 간다(초)
const BRIDGE_ROOM := 11.0    ## 다리에서 이만큼 떨어져 선다(m)
const AWAKE := 95.0          ## 이보다 먼 이웃은 딴청을 부려도 안 보이므로 가만히 둔다(m)
const FIGURES := {
	"sol.earth": "chief", "sol.earth.moon": "rabbit", "sol.mars": "dokkaebi", "sol.venus": "upside", "sol.mercury": "wanderer",
	"sol.jupiter.io": "swan", "sol.jupiter.europa": "beluga", "sol.saturn.titan": "bean", "sol.pluto": "yeti",
	"proxima.b": "potted", "trappist1.e": "bell", "kepler16.moon": "shadowfolk", "psr1257.c": "keeper", "andromeda.library": "bookworm",
	"sol.jupiter": "spinner", "sol.saturn": "hula", "sol.uranus": "sleepy", "sol.neptune": "kitefolk",
	"sirius.isle": "wolfpup", "tauceti.isle": "listener", "altair.isle": "calf", "vega.isle": "yarnfolk",
	"pleiades.isle": "seedling", "polaris.isle": "compassfolk", "betelgeuse.isle": "balloonfolk", "maker.desk": "draft",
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
	"maker.desk": [["", 1.06], ["star", 0.92], ["beanie", 1.0], ["ribbon", 0.95], ["leafcrown", 0.98]],
	"andromeda.library": [["books", 1.0], ["tophat", 1.04], ["goggles", 0.95], ["ribbon", 0.94], ["star", 0.82]],
}

var people: Array = []     ## [{index, name, node, flat, home, way(지금 방향), goal, wait, seen, wide(몸통 반지름), walls}]

var find_way := Callable()  ## 두 자리(단위 벡터) 사이의 길목을 찾아 주는 walker.find_way
var audience := Vector3.INF ## 춤추는 동안 바라볼 카메라 자리(단위 벡터)
var lens := Vector3.INF          ## 이야기하는 동안 카메라가 있는 자리. 말하는 이웃이 이쪽으로 몸을 조금 돌린다
var _world: Node3D
var _dance := ""            ## 이곳의 춤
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
	return ["beaver" if place == Maker.PLACE and index == 0 else FIGURES.get(place, "rabbit"), look]


func setup(world: Node3D, place: String, neighbours: Array) -> void:
	_world = world
	_dance = Dances.of_place(place)
	_random.seed = hash(place)
	for index: int in range(neighbours.size()):
		if index >= world.homes.size():
			# 지구의 여섯째 집배원은 제 집 대신 우체국 옆에서 지낸다.
			if world.landmark != Vector2.INF:
				var out: Vector2 = -world.landmark.normalized()
				_add(figure_of(place, index, neighbours[index]), neighbours[index]["name"], world.landmark + out * 15.0 + out.orthogonal() * 13.0, out)
			continue
		var home: Dictionary = world.homes[index]
		var spot: Vector2 = home["flat"] + home["door"] * 10.5 + home["door"].orthogonal() * (2.4 if index % 2 == 0 else -2.4)
		if place == "sol.earth" and index == 0 and world.landmark != Vector2.INF:
			# 국장님은 우체국 문 옆을 지킨다. 문 바로 앞에 서면 문을 눌러도 말 걸기가 된다
			var out: Vector2 = -world.landmark.normalized()
			spot = world.landmark + out * 15.0 - out.orthogonal() * 7.5
		_add(figure_of(place, index, neighbours[index]), neighbours[index]["name"], spot, home["door"])


func _add(made: Array, name_: String, spot: Vector2, way: Vector2) -> Dictionary:
	var node := Figure.new()
	add_child(node)
	node.setup(made[0], made[1])
	node.north = _world.sun_way        # 나침이의 바늘은 늘 북극성을 가리킨다
	var person := {"index": people.size(), "name": name_, "node": node, "flat": spot, "home": spot, "way": way,
			"goal": spot, "wait": _random.randf_range(1.0, 5.0), "seen": false, "route": [], "called": false, "fun": _random.randf_range(2.0, 14.0),
			"wide": Footprint.girth(made[0]) * float(made[1]["size"]), "walls": []}
	people.append(person)
	_stand(person)
	return person


## 내 행성에 놀러 온 손님 하나를 세운다. 마을의 이웃처럼 서성이고 돌아본다. 하늘에서 내려오고 의자에 앉는 일은 guest.gd 가 맡는다.
func host(place: String, who: int, neighbour: Dictionary, spot: Vector2, way: Vector2) -> Dictionary:
	part()
	_dance = Dances.of_place(place)
	return _add(figure_of(place, who, neighbour), neighbour["name"], spot, way)


func part() -> void:
	for person: Dictionary in people:
		person["node"].queue_free()
	people = []


## 지도 한 장을 펴는 동안의 산책이다. 인형이나 옛 화면을 붙잡지 않는다.
func mark_map() -> Dictionary:
	var spots: Array = []
	for person: Dictionary in people:
		spots.append({"flat": person["flat"], "way": person["way"], "goal": person["goal"],
				"seen": person["seen"], "wait": person["wait"], "fun": person["fun"],
				"route": [] if person["called"] else person["route"].duplicate()})
	return {"people": spots, "random": _random.state}


func fold_map(mark: Dictionary) -> void:
	if mark["people"].size() != people.size():
		return
	_random.state = mark["random"]
	for index: int in range(people.size()):
		var person: Dictionary = people[index]
		person.merge(mark["people"][index], true)
		_stand(person)


## 지나갈 수 없는 것들을 알려 준다. walls: 주인공의 것과 같은 [{normal, angle}]. 서 있던 자리가 막혔으면 가장 가까운 빈자리로 옮긴다.
func mind(walls: Array) -> void:
	for person: Dictionary in people:
		var home: Vector2 = person["home"]
		var here := PlanetMap.normal_at(home.x, home.y)
		person["walls"] = walls.filter(func(wall: Dictionary) -> bool: return PlanetMap.radius * (here.angle_to(wall["normal"]) - float(wall["angle"])) < 24.0)
		# 다리 바로 앞에 서면 주인공이 다리 위에서 이야기하게 되어 난간이 둘을 가린다. 되도록 다리에서 떨어진 자리를 찾는다
		var spot := _settle(person, home)
		if spot == home:
			continue
		if (person["flat"] as Vector2).distance_to(home) < 0.1:
			person["flat"] = spot
			_stand(person)
		person["home"] = spot
		person["goal"] = spot


## 이웃집과 다리가 가까워 11 m를 다 비울 수 없더라도 다리 끝을 막지 않도록 가장 넓은 자리를 고른다.
func _settle(person: Dictionary, home: Vector2) -> Vector2:
	var best := home
	var room: float = _world.scenery.off_bridge(home) if _is_free(person, home) else -1.0
	if room >= BRIDGE_ROOM:
		return best
	for ring: int in range(1, 11):
		for turn: int in range(12):
			var spot: Vector2 = home + Vector2.from_angle(TAU * turn / 12.0 + ring) * ring * 1.2
			var gap: float = _world.scenery.off_bridge(spot)
			if gap <= room or not _is_free(person, spot):
				continue
			if gap >= BRIDGE_ROOM:
				return spot
			best = spot
			room = gap
	return best


## 이 이웃이 설 수 있는 빈자리인가: 집, 나무, 바위, 강, 다리, 다른 이웃을 피한다.
func _is_free(person: Dictionary, flat: Vector2) -> bool:
	var way := PlanetMap.normal_at(flat.x, flat.y)
	var more := maxf(float(person["wide"]) - Footprint.FEET - 0.2, 0.0) / PlanetMap.radius
	for wall: Dictionary in person["walls"]:
		if way.angle_to(wall["normal"]) < float(wall["angle"]) + more:
			return false
	for other: Dictionary in people:
		if other["index"] != person["index"]:
			var room: float = float(other["wide"]) + float(person["wide"]) + ELBOW
			for spot: Vector2 in [other["flat"], other["goal"]]:
				if PlanetMap.radius * way.angle_to(PlanetMap.normal_at(spot.x, spot.y)) < room:
					return false
	return not _world.is_wet(flat) and _world.scenery.on_bridge(flat) < -500.0


## 집 앞에서 다음으로 서성일 자리. 가는 길까지 트여 있어야 한다. 마땅한 데가 없으면 그 자리에 있는다.
func _next_goal(person: Dictionary) -> Vector2:
	var here: Vector2 = person["flat"]
	var room := maxf(BRIDGE_ROOM * 0.5, _passage(person))
	for _try: int in range(8):
		var goal: Vector2 = person["home"] + Vector2.from_angle(_random.randf() * TAU) * _random.randf_range(2.0, 6.5)
		var steps := int(ceil(here.distance_to(goal)))
		var open := true
		for step: int in range(1, steps + 1):
			var spot := here.lerp(goal, float(step) / steps)
			if not _is_free(person, spot) or _world.scenery.off_bridge(spot) < room:
				open = false
				break
		if open:
			return goal
	return here


func update(delta: float, player: Vector3, talking: int) -> void:
	for person: Dictionary in people:
		var node: Node3D = person["node"]
		var here: Vector2 = person["flat"]
		var normal := PlanetMap.normal_at(here.x, here.y)
		var gap := PlanetMap.radius * normal.angle_to(player)
		var walking := false
		if person.has("lift") or person.has("seat"):
			node.walk_speed = 0.0          # 편지를 타고 오르내리거나 의자에 앉아 있다
			_stand(person, delta)
			continue
		if not (person["route"] as Array).is_empty() and person["index"] != talking:
			walking = _hurry(person, delta)
		elif person["index"] == talking or gap < 24.0 or person["called"]:
			var toward := PlanetMap.from_sphere(player) - here
			if person["index"] == talking and lens != Vector3.INF:
				toward = toward.normalized().rotated(Walker.stage_turn(toward.angle_to(PlanetMap.from_sphere(lens) - here)))
			elif audience != Vector3.INF and not node.dancing().is_empty():
				toward = toward.normalized() * 0.45 + (PlanetMap.from_sphere(audience) - here).normalized()
			if toward.length() > 0.5:
				person["way"] = (person["way"] as Vector2).slerp(toward.normalized(), 1.0 - exp(-delta * 6.0)) if (person["way"] as Vector2).dot(toward) > -0.98 * toward.length() \
						else (person["way"] as Vector2).rotated(delta * 4.0)
			if not person["seen"]:
				person["seen"] = true
				node.wave(1.8)
				node.feel("happy", 2.2)
		else:
			if gap > 60.0:
				person["seen"] = false
			var goal: Vector2 = person["goal"]
			if here.distance_to(person["home"]) > 9.0 and find_way.is_valid():
				# 춤추러 왔던 길을 되짚어 집으로 간다
				person["goal"] = person["home"]
				person["route"] = find_way.call(normal, PlanetMap.normal_at(person["home"].x, person["home"].y))
			elif here.distance_to(goal) < 0.6:
				person["wait"] = float(person["wait"]) - delta
				if float(person["wait"]) <= 0.0:
					person["wait"] = _random.randf_range(2.5, 7.0)
					person["goal"] = _next_goal(person)
			else:
				var way := (goal - here).normalized()
				person["flat"] = here + way * 5.5 * delta
				person["way"] = way
				walking = node.dancing().is_empty()
				if not walking:
					person["flat"] = here          # 춤추는 동안에는 제자리
		if gap < AWAKE and person["index"] != talking and not walking:
			_have_fun(person, gap, delta)
		node.walk_speed = 0.0 if not walking else (1.0 if person["called"] else 0.55)
		_stand(person, delta)


## 길목을 따라 간다. 춤추러 부른 이웃은 총총 달려온다.
func _hurry(person: Dictionary, delta: float) -> bool:
	var route: Array = person["route"]
	var left: float = (12.0 if person["called"] else 5.5) * delta
	var here := way_of(person["index"])
	while not route.is_empty() and left > 0.0:
		var next: Vector3 = route[0]
		var gap := PlanetMap.radius * here.angle_to(next)
		if gap <= left:
			here = next
			left -= gap
			route.pop_front()
		else:
			here = here.slerp(next, left / gap)
			left = 0.0
	if person["called"]:
		person["late"] = float(person.get("late", 0.0)) + delta
		if not route.is_empty() and person["late"] < GIVE_WAY:
			here = _past_others(person["index"], here)
	var before: Vector2 = person["flat"]
	person["flat"] = PlanetMap.from_sphere(here)
	if person["flat"].distance_to(before) > 0.001:
		person["way"] = (person["flat"] - before).normalized()
	return not route.is_empty()


## 함께 달려오는 이웃을 비켜 간다. 마주 보고 멈추지 않게 조금 옆으로 민다
func _past_others(index: int, here: Vector3) -> Vector3:
	for other: Dictionary in people:
		if other["index"] == index or not other["called"]:
			continue
		var there := way_of(other["index"])
		if here.angle_to(there) * PlanetMap.radius < SHOULDER:
			var away := (here - there).slide(there).normalized().rotated(there, 0.12)
			here = (there + away * SHOULDER / PlanetMap.radius).normalized()
	return here


## 춤추러 오라고 부른다. route 가 비었으면 그 자리에서 춘다.
func summon(index: int, route: Array) -> void:
	people[index]["called"] = true
	people[index]["late"] = 0.0
	people[index]["route"] = route


func has_come(index: int) -> bool:
	return people[index]["called"] and (people[index]["route"] as Array).is_empty()


## 춤이 끝났다. 주인공이 멀어지면 저마다 집으로 돌아간다.
func dismiss() -> void:
	audience = Vector3.INF
	for person: Dictionary in people:
		person["called"] = false
		person["route"] = []


## 혼자 있을 때의 딴청: 콧노래, 이곳의 춤 한 자락, 꾸벅꾸벅. 주인공이 곁에 있으면 졸지 않는다.
func _have_fun(person: Dictionary, gap: float, delta: float) -> void:
	person["fun"] = float(person["fun"]) - delta
	var node: Node3D = person["node"]
	if float(person["fun"]) > 0.0 or not node.dancing().is_empty() or not node.feeling().is_empty() or Settings.value("calm"):
		return
	person["fun"] = _random.randf_range(9.0, 20.0)
	var what := _random.randf()
	if gap > 30.0 and what < 0.22:
		node.feel("sleep", 6.0)
		person["wait"] = maxf(float(person["wait"]), 6.5)
	elif what < 0.6 and not _dance.is_empty() and _has_room(person["flat"]):
		node.dance(_dance, 5.5)
		node.feel("hum", 5.5)
		person["wait"] = maxf(float(person["wait"]), 6.0)
	else:
		node.feel("hum", 3.6)


## 이곳의 춤을 출 자리가 있는가. 누워 구르는 천왕성의 춤은 양옆이 7 m 넘게 비어야 집에 파묻히지 않는다.
func _has_room(flat: Vector2) -> bool:
	return _dance != Dances.LYING or _world.walls().all(func(wall: Dictionary) -> bool: return _world.gap(flat, wall["flat"]) > float(wall["radius"]) + 7.0)


## 발이 닿는 높이에 세운다. 다리 끝이나 강둑처럼 뚝 끊긴 곳은 훌쩍 오르내린 듯 잇는다.
func _stand(person: Dictionary, delta: float = 0.0) -> void:
	var node: Node3D = person["node"]
	var size: float = node.scale.x
	if person.has("seat"):
		node.transform = (person["seat"] as Transform3D).scaled_local(Vector3.ONE * size)
		return
	var flat: Vector2 = person["flat"]
	if person.get("stood", Vector2.INF) != flat:
		person["stood"] = flat
		person["ground"] = _world.foothold(flat)
	var up: Vector3 = person["ground"][0]
	var floor_: float = person["ground"][1]
	var lag: float = person.get("lag", 0.0)
	if delta <= 0.0:
		lag = 0.0
	elif absf(floor_ - float(person["floor"])) > 0.8:
		lag += float(person["floor"]) - floor_
	person["lag"] = lag * exp(-13.0 * delta)
	person["floor"] = floor_
	var here: Transform3D = _world.stand(flat, 0.0, person["way"])
	var lean: Vector3 = up if delta <= 0.0 else (person.get("up", up) as Vector3).lerp(up, 1.0 - exp(-10.0 * delta)).normalized()
	person["up"] = lean
	node.transform = Transform3D(Basis(Quaternion(PlanetMap.normal_at(flat.x, flat.y), lean)) * here.basis.orthonormalized() * Basis.from_scale(Vector3.ONE * size),
			PlanetMap.to_sphere(flat.x, flat.y, floor_ + float(person["lag"]) + float(person.get("lift", 0.0))))


## 모두가 서 있는 자리(단위 벡터)
func ways() -> Array:
	return people.map(func(person: Dictionary) -> Vector3: return way_of(person["index"]))


## 주인공이 저마다 비켜 갈 거리(m)
static func _passage(person: Dictionary) -> float:
	if person.has("lift") or person.has("seat"):
		return 0.0
	return maxf(Walker.ELBOW, float(person["wide"]) + 2.6)


func rooms() -> Array:
	return people.map(_passage)


func way_of(index: int) -> Vector3:
	var flat: Vector2 = people[index]["flat"]
	return PlanetMap.normal_at(flat.x, flat.y)


func find(name_: String) -> int:
	for person: Dictionary in people:
		if person["name"] == name_:
			return person["index"]
	return -1


## 주인공에게 가장 가까운 이웃. within 보다 멀면 -1. 하늘에 있거나 앉아 있는 손님은 세지 않는다.
func nearest(player: Vector3, within: float) -> int:
	var best := -1
	var closest := within
	for person: Dictionary in people:
		if person.has("lift") or person.has("seat"):
			continue
		var gap := PlanetMap.radius * way_of(person["index"]).angle_to(player)
		if gap < closest:
			closest = gap
			best = person["index"]
	return best
