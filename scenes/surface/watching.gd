extends Node3D
## 가만히 보기. 글과 단추를 걷고, 카메라가 행성 곁을 천천히 지나간다. 이웃과 손님은 하던 대로 노닌다.
## 장면: self 주인공 곁에서 떠오르며 · river 물길을 따라 · far 하늘 밖에서 · friend 이웃 곁에서 · peak 산꼭대기에서 · sky 하늘에 뜬 것을 · village 마을(내 행성은 꾸민 곳) 둘레
## 한 장면에 STAY 초 머물고, 넘어갈 때는 눈을 한 번 감았다 뜬다(main.blink).
## 카메라 길은 시각만 넣으면 나오는 셈이라(look), 화면 없이도 땅에 묻히는지 잴 수 있다.

const PlanetMap := preload("res://scenes/surface/planet_projection.gd")
const Lookout := preload("res://scenes/surface/lookout.gd")

const STAY := 20.0
const TAIL := 1.6                ## 눈을 감는 동안에도 카메라는 멈추지 않는다
const FLOOR := 3.0               ## 카메라가 땅에서 떨어지는 가장 낮은 높이(m)
const GLIDE := 4.0               ## 물길을 따라가는 빠르기(m/초)
const GLIDE_HIGH := 10.0
const OVER_TREES := 19.0         ## 나무가 바짝 선 곳에서는 이만큼 올라간다
const RISE_TIME := 5.0
const SKY_TILT := 0.36           ## 하늘에 뜬 것을 이 높이(라디안)에 두고 본다
const WAYS := 24                 ## 가리지 않는 쪽을 고를 때 둘러보는 수

signal turned                    ## 한 장면이 끝났다. 받는 쪽이 눈을 감고 step() 을 부른다

var camera: Camera3D
var kinds: Array = []            ## 이 세계에서 볼 수 있는 장면의 차례
var kind := ""
var seen: Dictionary = {}        ## 본 장면들. 돌아갈 때 들려줄 말을 고른다
var up := Vector3.UP
var _world: Node3D
var _hero: Node3D
var _people: Array = []          ## [{node}]
var _dear: Array = []            ## 꾸민 물건의 평면 자리
var _walls: Array = []
var _from := Transform3D.IDENTITY
var _shot: Dictionary = {}
var _index := -1
var _seconds := 0.0
var _asked := false
var _aim := Vector3.ZERO         ## 이웃을 부드럽게 따라가는 눈길


## people: folk.gd 의 이웃들. dear: 내 행성에 놓은 물건의 자리(다른 행성에서는 빈 것)
func setup(world: Node3D, hero: Node3D, people: Array, dear: Array, walls: Array, from: Transform3D) -> Node3D:
	_world = world
	_hero = hero
	_people = people
	_dear = dear
	_walls = walls
	_from = from
	kinds = _choose()
	camera = Camera3D.new()
	camera.near = 0.4
	camera.far = Lookout.SKY
	add_child(camera)
	return self


func _choose() -> Array:
	var out := ["self"]
	if not _river().is_empty():
		out.append("river")
	out.append("far")
	if not _people.is_empty():
		out.append("friend")
	if not _peak().is_empty():
		out.append("peak")
	if not _sky_way().is_zero_approx():
		out.append("sky")
	out.append("village")
	return out


## 다음 장면으로. 첫 장면은 지금 보던 자리에서 이어진다
func step(to: String = "") -> void:
	_index += 1
	_seconds = 0.0
	_asked = false
	kind = to if not to.is_empty() else str(kinds[_index % kinds.size()])
	@warning_ignore("integer_division")
	_shot = frame(kind, _index / kinds.size())
	_shot["joined"] = _index == 0 and kind == "self"
	_aim = Vector3.ZERO
	seen[kind] = true
	camera.make_current()


func update(delta: float) -> void:
	_seconds += delta
	if kind == "friend":
		_follow(delta)
	camera.fov = float(_shot["fov"])
	camera.global_transform = look(_shot, _seconds)
	var far := kind == "far"
	_world.clear_sky = 1.0 if far else 0.0
	up = camera.global_position.normalized()
	_world.follow(camera.global_transform, up, up * PlanetMap.radius if far else camera.global_position - camera.global_basis.z * 16.0, delta)
	_world.part_view(camera.global_position, [_aim] if kind == "friend" else [], delta)
	if _seconds >= STAY and not _asked:
		_asked = true
		turned.emit()


func finish() -> void:
	_world.clear_sky = 0.0
	_world.part_view(Vector3.UP * PlanetMap.radius * 9.0, [], 1.0)


# ───────────────────────── 장면 짓기 ─────────────────────────

## 장면 하나를 짓는다. round 는 몇 바퀴째인가(같은 장면도 다른 쪽에서 본다)
func frame(of: String, round_: int) -> Dictionary:
	match of:
		"far":
			return {"kind": of, "fov": 48.0, "way": 0.9 + round_ * 2.1, "high": [0.72, 0.34, 1.05][round_ % 3]}
		"river":
			return _river(round_).merged({"kind": of, "fov": 56.0})
		"friend":
			var node: Node3D = _people[round_ % _people.size()]["node"]
			var ring := {"kind": of, "fov": 44.0, "node": node, "center": node.global_position, "reach": 15.0, "tall": 4.2, "aim": 4.4, "turn": 0.016}
			ring["way"] = _open_way(ring, round_)
			return ring
		"peak":
			return _peak(round_).merged({"kind": of, "fov": 58.0})
		"sky":
			return _sky(round_).merged({"kind": of, "fov": 54.0})
		"village":
			var heart: Array = _heart(round_)
			var ring := {"kind": of, "fov": 54.0, "center": _on_ground(heart[0]), "reach": float(heart[1]) + 32.0, "tall": 14.0, "aim": 8.0, "turn": 0.02}
			ring["way"] = _open_way(ring, round_)
			return ring
		_:
			var ring := {"kind": "self", "fov": 50.0, "center": _hero.global_position, "reach": 25.0, "tall": 11.0, "aim": 4.5, "turn": 0.018}
			ring["way"] = _open_way(ring, round_, _from)
			return ring


## 장면의 카메라 자리. seconds 는 그 장면이 시작된 뒤의 시간
func look(shot: Dictionary, seconds: float) -> Transform3D:
	match str(shot["kind"]):
		"far":
			return Lookout.far_eye(float(shot["way"]) + seconds * 0.028, float(shot["high"]), 3.1 - smoothstep(0.0, 1.0, seconds / (STAY + TAIL)) * 0.3)
		"river":
			return _glide(shot, seconds)
		"peak", "sky":
			var pan := lerpf(-0.5, 0.5, seconds / (STAY + TAIL)) * float(shot["pan"])
			var level: Vector3 = (shot["ahead"] as Vector3).rotated(shot["up"], pan)
			var tilt := float(shot["tilt"]) + float(shot["lift"]) * smoothstep(0.0, 1.0, seconds / STAY)
			var ahead := level * cos(tilt) + (shot["up"] as Vector3) * sin(tilt)
			return Transform3D(Basis.looking_at(ahead, shot["up"]), shot["eye"])
		_:
			var goal := _ring(shot, float(shot["way"]) + seconds * float(shot["turn"]))
			if shot.get("joined", false) and seconds < RISE_TIME:
				return _from.interpolate_with(goal, smoothstep(0.0, 1.0, seconds / RISE_TIME))
			return goal


## 가운데를 도는 자리. 언덕 속에 들지 않게 땅 위로 올린다
func _ring(shot: Dictionary, way: float) -> Transform3D:
	var center: Vector3 = shot["center"]
	var over := center.normalized()
	var eye := _above(center + _side(over, way) * float(shot["reach"]) + over * float(shot["tall"]), FLOOR)
	return Transform3D(Basis.IDENTITY, eye).looking_at(center + over * float(shot["aim"]), over)


static func _side(over: Vector3, way: float) -> Vector3:
	return over.cross(Vector3.FORWARD if absf(over.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized().rotated(over, way)


func _above(eye: Vector3, room: float) -> Vector3:
	var least := _ground(eye) + room
	return eye if eye.length() >= least else eye.normalized() * least


func _ground(at: Vector3) -> float:
	var flat := PlanetMap.from_sphere(at.normalized())
	return PlanetMap.radius + maxf(_world.height_at(flat.x, flat.y), _world.level)


func _on_ground(flat: Vector2) -> Vector3:
	var way := PlanetMap.normal_at(flat.x, flat.y)
	return way * _ground(way)


## 도는 동안 언덕이나 집에 가리지 않는 쪽을 고른다. from 을 주면 그 자리에서 가까운 쪽부터 본다
func _open_way(shot: Dictionary, round_: int, from: Transform3D = Transform3D.IDENTITY) -> float:
	var over: Vector3 = (shot["center"] as Vector3).normalized()
	var start := round_ * 2.4
	if from != Transform3D.IDENTITY:
		var toward: Vector3 = (from.origin - (shot["center"] as Vector3)).slide(over)
		if toward.length() > 0.5:
			start = _side(over, 0.0).signed_angle_to(toward.normalized(), over)
	var best := start
	var least := INF
	for index: int in range(WAYS):
		@warning_ignore("integer_division")
		var way := start + TAU / WAYS * ((index + 1) / 2) * (1.0 if index % 2 == 0 else -1.0)
		var cost := index * 0.02
		for part: int in range(4):
			cost += _hidden(_ring(shot, way + float(shot["turn"]) * STAY * part / 3.0).origin, shot["center"] + over * float(shot["aim"]))
		if cost < least:
			least = cost
			best = way
	return best


## 눈과 보는 곳 사이를 얼마나 가리는가. 0 이면 트여 있다
func _hidden(eye: Vector3, to: Vector3) -> float:
	var out := 0.0
	for part: int in range(1, 7):
		var at := eye.lerp(to, part / 8.0)
		out += clampf(_ground(at) + 1.0 - at.length(), 0.0, 4.0)
	var low := to.length()
	for wall: Dictionary in _walls:
		var foot: Vector3 = (wall["normal"] as Vector3) * low
		if foot.distance_squared_to(to) > 3600.0:
			continue
		var beside := Geometry3D.get_closest_point_to_segment(foot, eye.normalized() * low, to)
		if beside.distance_to(foot) < float(wall["angle"]) * PlanetMap.radius + 1.0 and beside.distance_to(to) > 4.0:
			out += 0.6
	return out


## 노니는 이웃을 부드럽게 따라간다. 카메라 자리는 천천히, 눈길은 조금 빨리
func _follow(delta: float) -> void:
	var node: Node3D = _shot["node"]
	if not is_instance_valid(node):
		return
	var at := node.global_position
	if _aim.is_zero_approx():
		_aim = at + at.normalized() * float(_shot["aim"])
	var center: Vector3 = _shot["center"]
	_shot["center"] = center.lerp(at, 1.0 - exp(-0.9 * delta))
	_aim = at + at.normalized() * float(_shot["aim"])


# ── 물길을 따라 ──

## 가장 긴 물길의 자리들. 없으면 빈 것
func _river(round_: int = 0) -> Dictionary:
	var long: Array = _world.scenery.streams.filter(func(stream: Dictionary) -> bool: return (stream["ways"] as PackedVector3Array).size() >= 12) if _world.scenery != null else []
	if long.is_empty():
		return {}
	long.sort_custom(func(one: Dictionary, other: Dictionary) -> bool: return one["ways"].size() > other["ways"].size())
	var ways: PackedVector3Array = long[round_ % long.size()]["ways"]
	var path := PackedVector3Array()
	for index: int in range(ways.size()):
		var sum := Vector3.ZERO
		for near: int in range(maxi(index - 4, 0), mini(index + 5, ways.size())):
			sum += ways[near]
		path.append(sum.normalized())
	var far := PackedFloat32Array([0.0])
	for index: int in range(1, path.size()):
		far.append(far[index - 1] + PlanetMap.radius * path[index - 1].angle_to(path[index]))
	var highs := PackedFloat32Array()
	for way: Vector3 in path:
		highs.append(_ground(way) + (OVER_TREES if _crowded(way) else GLIDE_HIGH))
	for _again: int in range(3):               # 오르내림을 고르게 편다. 땅보다 낮아지지는 않는다
		var even := highs.duplicate()
		for index: int in range(highs.size()):
			var sum := 0.0
			var count := 0
			for near: int in range(maxi(index - 3, 0), mini(index + 4, highs.size())):
				sum += highs[near]
				count += 1
			even[index] = maxf(sum / count, _ground(path[index]) + FLOOR * 2.0)
		highs = even
	var room := far[far.size() - 1]
	var bend := 0.0                            # 굽이가 심한 물길은 천천히 지난다
	for index: int in range(4, path.size() - 4):
		bend = maxf(bend, (path[index] - path[index - 4]).angle_to(path[index + 4] - path[index]))
	var run := minf(GLIDE * (1.0 - clampf(bend - 0.5, 0.0, 1.2) * 0.4) * (STAY + TAIL), room * 0.72)
	return {"path": path, "far": far, "highs": highs, "from": clampf(room * 0.16, 0.0, room - run), "speed": run / (STAY + TAIL)}


## 이 자리 곁에 큰 나무나 집이 바짝 서 있는가
func _crowded(way: Vector3) -> bool:
	for wall: Dictionary in _walls:
		if way.angle_to(wall["normal"]) < float(wall["angle"]) + 3.0 / PlanetMap.radius:
			return true
	return false


## 물길 위 자리: [단위 벡터, 가운데에서 잰 높이]. 끝을 지나면 가던 쪽으로 곧게 잇는다
static func _along(shot: Dictionary, at: float) -> Array:
	var path: PackedVector3Array = shot["path"]
	var far: PackedFloat32Array = shot["far"]
	var last := path.size() - 1
	if at >= far[last]:
		var axis := path[last - 1].cross(path[last]).normalized()
		return [path[last].rotated(axis, (at - far[last]) / PlanetMap.radius) if not axis.is_zero_approx() else path[last], shot["highs"][last]]
	var index := clampi(far.bsearch(at), 1, last)
	var share := inverse_lerp(far[index - 1], far[index], at)
	return [path[index - 1].slerp(path[index], share), lerpf(shot["highs"][index - 1], shot["highs"][index], share)]


func _glide(shot: Dictionary, seconds: float) -> Transform3D:
	var at: float = shot["from"] + seconds * float(shot["speed"])
	var here := _along(shot, at)
	var eye: Vector3 = here[0] * float(here[1])
	var ahead := Vector3.ZERO
	for reach: float in [14.0, 22.0, 30.0, 38.0, 46.0]:      # 앞의 여러 곳을 함께 보아 굽이에서 고개를 천천히 돌린다
		ahead += _along(shot, at + reach)[0]
	ahead = ahead.normalized()
	return Transform3D(Basis.IDENTITY, eye).looking_at(ahead * (float(here[1]) - GLIDE_HIGH * 0.85), here[0])


# ── 산꼭대기 ──

func _peak(round_: int = 0) -> Dictionary:
	var hills: Array = _world.scenery.hills.filter(func(hill: Dictionary) -> bool: return not hill.get("island", false) and (hill["flat"] as Vector2).length() < 190.0) if _world.scenery != null else []
	if hills.is_empty():
		return {}
	hills.sort_custom(func(one: Dictionary, other: Dictionary) -> bool: return one["flat"].length() < other["flat"].length())
	var hill: Dictionary = hills[round_ % mini(hills.size(), 3)]
	var toward := _on_ground(_heart(0)[0])
	var top: Vector3 = hill["way"]
	# 분화구 안이 아니라 마을 쪽 턱에 선다
	var over := (top + toward.slide(top).normalized() * float(hill["radius"]) * 0.3 / PlanetMap.radius).normalized()
	var ahead := toward.slide(over).normalized()
	var eye := over * (_ground(over) + 5.0)
	for part: int in range(1, 8):               # 앞의 울퉁불퉁한 턱에 가리지 않을 만큼 올라선다
		var spot := (over + ahead * 1.5 * part / PlanetMap.radius).normalized()
		eye = over * maxf(eye.length(), _ground(spot) + 5.0 - 0.6 * part)
	return {"up": over, "eye": eye, "ahead": ahead, "tilt": -0.38, "lift": 0.1, "pan": 0.5}


# ── 하늘에 뜬 것 ──

## 하늘에서 가장 크게 보이는 것의 방향. 없으면 해, 두꺼운 구름에 가리는 곳에서는 0
func _sky_way() -> Vector3:
	if float(_world.look.get("air", 0.0)) >= 1.35:
		return Vector3.ZERO
	var best := Vector3.ZERO
	var most := 1.5
	for body: Dictionary in _world.bodies:
		if float(body["degrees"]) > most:
			most = float(body["degrees"])
			best = body["way"]
	return best if not best.is_zero_approx() else _world.sun_way


## 하늘에 뜬 것이 지평선 위 스무 도쯤에 걸리는 자리들 가운데, 앞이 트이고 마을에 가까운 곳에 선다
func _sky(round_: int) -> Dictionary:
	var body := _sky_way()
	if body.is_zero_approx():
		return {}
	var axis := _side(body, 0.0)
	var best := {}
	var least := INF
	for index: int in range(WAYS * 2):
		var over := body.rotated(axis.rotated(body, TAU * index / (WAYS * 2.0)), PI * 0.5 - SKY_TILT).normalized()
		var flat := PlanetMap.from_sphere(over)
		if _world.is_wet(flat) or _crowded(over):
			continue
		var ahead := body.slide(over).normalized()
		var eye := over * (_ground(over) + FLOOR + 0.6)
		var cost := flat.length() / 260.0 + float((index + round_ * 7) % 5) * 0.03
		for part: int in range(1, 9):
			var at := eye + ahead * part * 7.0
			cost += maxf(_ground(at) + 0.5 - at.length() - part * 0.9, 0.0) * 0.5
		if cost < least:
			least = cost
			best = {"up": over, "eye": eye, "ahead": ahead, "tilt": 0.06, "lift": 0.2, "pan": 0.16}
	return best


# ── 마을의 한가운데 ──

## [평면 자리, 반지름]. 마을은 상징물, 내 행성은 물건이 가장 모인 곳, 아무것도 없으면 로켓
func _heart(round_: int) -> Array:
	if _world.landmark != Vector2.INF:
		return [_world.landmark, _world.landmark_radius]
	var best := Vector2.ZERO
	var most := 0
	for one: Vector2 in _dear:
		var near := _dear.filter(func(other: Vector2) -> bool: return one.distance_to(other) < 18.0).size()
		if near > most:
			most = near
			best = one
	return [best if round_ % 2 == 0 or most == 0 else Vector2.ZERO, 6.0]
