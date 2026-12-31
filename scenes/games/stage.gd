extends Node3D
## 놀이 무대. 착륙장(북극점) 위에 주인공과 이웃을 세우고, 그 별의 상징물을 뒤로 둔 자리에 카메라를 놓는다.
## 무대 좌표: x 오른쪽, y 위, z 카메라 쪽. (0,0,0)은 착륙장 윗면 한가운데. 단위는 m, 인형 키는 약 7.

const PlanetMap := preload("res://scenes/surface/planet_projection.gd")
const Figure := preload("res://scenes/characters/figure.gd")
const Neighbours := preload("res://scenes/surface/neighbours.gd")
const Settings := preload("res://src/ui/settings.gd")
const Footprint := preload("res://scenes/common/footprint.gd")
const PAD := 10.2

var top := PlanetMap.radius + 0.55      ## 행성 한가운데에서 착륙장 윗면까지
var world: Node3D
var camera := Camera3D.new()
var hero: Node3D
var guest: Node3D
var host: Node3D                ## 둘이 할 때 뒤로 물러나 구경하는 이웃. 혼자 할 때는 없다
var crowd: Array = []
var props := Node3D.new()      ## 놀이마다 갈아 끼우는 물건. reset() 이 비운다.
var ahead := Vector2(0, -1)    ## 카메라가 바라보는 쪽(평면 좌표)

var _info: Dictionary = {}
var _friend := ""
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _goal_from := Vector3.ZERO
var _goal_to := Vector3.ZERO
var _speed := 0.0
var _shake := 0.0
var _flying := false           ## 카메라를 놀이가 직접 옮길 때(날기)
var _up := Vector3.UP
var _focus := Vector3.ZERO
var _lamp := OmniLight3D.new()
var _lean := 0.0               ## 화면 왼쪽을 이만큼(px) 가린 종이를 비켜 무대를 오른쪽에 보인다
var _lean_goal := 0.0
var _finish_edge := -1.0
var _finish_camera: Transform3D
var _finish_tilt := 0.0
var _finish_goal := 0.0


## info: place, hero, helmet(bool), gravity(지구=1), person, index, people(이웃 목록)
func setup(world_: Node3D, info: Dictionary) -> Node3D:
	world = world_
	_info = info
	ahead = _pick_way()
	var forward := Vector3(ahead.x, 0, ahead.y)
	transform = Transform3D(Basis(forward.cross(Vector3.UP).normalized(), Vector3.UP, -forward), Vector3(0, top, 0))
	world.clear_band(Vector2.ZERO, -ahead * 38.0, 13.0)
	add_child(props)
	camera.fov = 40.0
	camera.far = 9000.0
	camera.near = 0.3
	add_child(camera)
	_lamp.light_energy = 0.55
	_lamp.light_color = Color("#fff1dc")
	_lamp.omni_range = 46.0
	_lamp.omni_attenuation = 0.7
	_lamp.position = Vector3(-7, 15, 17)
	add_child(_lamp)
	hero = _figure([info["hero"], {"size": Neighbours.SIZE, "seed": 0.3, "helmet": info.get("helmet", false)}])
	var person: Dictionary = info.get("person", {})
	guest = _figure(Neighbours.figure_of(info["place"], int(info.get("index", 0)), person))
	view(Vector3(0, 8.5, 31), Vector3(0, 5.2, 0))
	camera.make_current()
	return self


## 상징물을 등지는 쪽을 고르되, 카메라 길목에 집이 있으면 조금씩 돌린다.
func _pick_way() -> Vector2:
	var way := Vector2(0, -1)
	if world.landmark != Vector2.INF:
		way = world.landmark.normalized()
	var walls: Array = world.big_spots()
	for turn: float in [0.0, 25.0, -25.0, 50.0, -50.0, 80.0, -80.0, 120.0, -120.0, 180.0]:
		var tried := way.rotated(deg_to_rad(turn))
		var free := true
		for spot: Dictionary in walls:
			var flat: Vector2 = spot["flat"]
			if flat.length() < 4.0:
				continue
			if flat.distance_to(Geometry2D.get_closest_point_to_segment(flat, Vector2.ZERO, -tried * 38.0)) < float(spot["radius"]) + 7.0:
				free = false
				break
		if free:
			return tried
	return way


## 행성을 한 바퀴 도는 놀이의 길. 집과 상징물이 길을 막지 않는 쪽을 고른다(전역 방향).
## swept: 길을 땅에 그리며 나무·바위와 딸린 집을 치우는 놀이(show_lap). 치워질 것은 따지지 않고, 치울 수 없는 마을 집과 상징물만 피한다.
func pick_lap(room: float = 16.0, swept: bool = false) -> Vector3:
	var best := Vector3.FORWARD
	var least := INF
	var walls: Array = world.big_spots()
	if swept:
		walls = walls.filter(func(spot: Dictionary) -> bool: return (spot.get("item", {}) as Dictionary).is_empty() and not spot.get("hut", false))
	for step: int in range(90):
		var flat := ahead.rotated(deg_to_rad(30.0 + step * 4.0))
		var way := Vector3(flat.x, 0, flat.y)
		var side := way.cross(Vector3.UP)
		var cost := absf(step - 4.0) * 0.005
		for spot: Dictionary in walls:
			var at: Vector2 = spot["flat"]
			if at.length() < 14.0:
				continue
			var gap: float = absf(asin(clampf(PlanetMap.normal_at(at.x, at.y).dot(side), -1.0, 1.0))) * PlanetMap.radius - float(spot["radius"])
			if gap < room:
				cost += (room - gap) * (3.0 if float(spot["radius"]) > 10.0 else 1.0)
		for hill: Dictionary in world.scenery.hills:
			var off: float = absf(asin(clampf((hill["way"] as Vector3).dot(side), -1.0, 1.0))) * PlanetMap.radius - float(hill["radius"]) * 0.8
			if off < 7.0:
				cost += (7.0 - off) * 0.5
		if cost < least:
			least = cost
			best = way
	return best


## 한쪽으로 long m 를 달려 나가는 놀이의 길 [방향(전역), 착륙장에서 그 길로 얼마 간 데서 시작하는가(m)].
## 행성을 빙 둘러보며 햇빛이 들고, 산·강이 room 안에 없고, 길에서 오른쪽으로 eye m 떨어진 카메라까지 집이 가리지 않는 곳을 고른다.
## 카메라가 길을 한눈에 보려고 더 물러서는 놀이는 far 를 준다. 길 오른쪽으로 far m 까지 산이 없는 곳을 먼저 고른다.
func pick_run(long: float, room: float, eye: float = 28.0, far: float = 0.0) -> Array:
	const HILL := 0.6     # 산이 길과 나란히 1 m 를 차지할 때마다
	const GAP := 14.0
	const WAYS := 40
	const ASIDE := 12.0   # 지붕과 장식은 막는 자리보다 넓다
	var cells := int((TAU * PlanetMap.radius - 40.0) / GAP)
	var many := int(ceil(long / GAP)) + 1
	var walls: Array = world.big_spots().map(func(spot: Dictionary) -> Array:
		return [PlanetMap.normal_at(spot["flat"].x, spot["flat"].y), float(spot["radius"]), cos((float(spot["radius"]) + maxf(room, ASIDE)) / PlanetMap.radius)])
	var tries: Array = []    # [집과 햇빛만 따진 값, 방향 번호, 시작 칸]
	for step: int in range(WAYS):
		var way := _run_way(step, WAYS)
		var right := way.cross(Vector3.UP)
		var costs: Array = []
		for number: int in range(cells):
			var up := _run_up(way, 20.0 + number * GAP)
			var cost := 9.0 * (1.0 - smoothstep(-0.05, 0.4, world.sun_way.dot(up)))
			for share: float in [0.0, 0.35, 0.7, 1.0]:
				var at := up * cos(eye * share / PlanetMap.radius) + right * sin(eye * share / PlanetMap.radius)
				for wall: Array in walls:
					var near: float = at.dot(wall[0])
					if near > wall[2]:
						cost += maxf((room if share == 0.0 else ASIDE) - (acos(minf(near, 1.0)) * PlanetMap.radius - float(wall[1])), 0.0) * 4.0
			costs.append(cost)
		var hills: Array = []     # [길을 따라 어디부터 어디까지]
		for hill: Dictionary in world.scenery.hills if far > 0.0 else []:
			var top: Vector3 = hill["way"]
			var wide := float(hill["radius"])
			var side := asin(clampf(top.dot(right), -1.0, 1.0)) * PlanetMap.radius
			if side + wide > 0.0 and side - wide < far:
				var middle := fposmod(atan2(top.dot(way), top.y), TAU) * PlanetMap.radius
				hills.append([middle - wide, middle + wide])
		for from: int in range(cells - many):
			var total := from * 0.02
			for hill: Array in hills:
				total += maxf(minf(hill[1], 20.0 + from * GAP + long) - maxf(hill[0], 20.0 + from * GAP), 0.0) * HILL
			for number: int in range(many):
				total += float(costs[from + number])
			tries.append([total, step, from])
	tries.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	# 산과 강은 살피는 데 오래 걸리므로, 좋은 차례대로 보다가 더 나아질 수 없으면 멈춘다
	var best: Array = [Vector3.FORWARD, 24.0]
	var least := INF
	var seen: Dictionary = {}
	for tried: Array in tries:
		if float(tried[0]) >= least:
			break
		var way := _run_way(tried[1], WAYS)
		var right := way.cross(Vector3.UP)
		var total := float(tried[0])
		for number: int in range(many):
			var cell := int(tried[1]) * 1000 + int(tried[2]) + number
			if not seen.has(cell):
				var up := _run_up(way, 20.0 + (int(tried[2]) + number) * GAP)
				var there := up * cos(eye / PlanetMap.radius) + right * sin(eye / PlanetMap.radius)
				seen[cell] = (0.0 if world.open_at(PlanetMap.from_sphere(up), room) else 12.0) + (0.0 if world.open_at(PlanetMap.from_sphere(there), 8.0) else 4.0)
			total += float(seen[cell])
			if total >= least:
				break
		if total < least:
			least = total
			best = [way, 20.0 + int(tried[2]) * GAP]
	return best


static func _run_way(step: int, ways: int) -> Vector3:
	var flat := Vector2.UP.rotated(TAU * step / ways)
	return Vector3(flat.x, 0, flat.y)


static func _run_up(way: Vector3, meters: float) -> Vector3:
	return Vector3.UP * cos(meters / PlanetMap.radius) + way * sin(meters / PlanetMap.radius)


func _figure(made: Array) -> Node3D:
	var node := Figure.new()
	add_child(node)
	var look: Dictionary = made[1].duplicate()
	node.setup(made[0], look)
	node.north = world.sun_way        # 놀이 무대에서도 나침이의 바늘은 북극성을 가리킨다
	# 무대에서는 폴짝 뛰어도 화면 안에 남게 중력을 조금 올려 잡는다(물건이 떨어지는 빠르기는 놀이마다 실제 값을 쓴다).
	node.gravity_scale = clampf(float(_info.get("gravity", 1.0)), 0.42, 1.3)
	return node


## 무대 좌표의 바닥 높이. 착륙장 밖은 땅을 따라 낮아진다.
func floor_at(x: float, z: float) -> float:
	var flat := to_flat(x, z)
	if flat.length() < PAD:
		return 0.0
	return to_local(PlanetMap.to_sphere(flat.x, flat.y, world.height_at(flat.x, flat.y))).y


func to_flat(x: float, z: float) -> Vector2:
	return ahead.orthogonal() * -x - ahead * z


## 인형을 세우고 (look_x, look_z) 쪽을 바라보게 한다.
func put(node: Node3D, x: float, z: float, look_x: float, look_z: float) -> void:
	# 착륙장 턱에 걸쳐 서면 한 발은 묻히고 한 발은 뜨므로, 턱 앞뒤로 조금씩 나누어 오르내린다
	var edge := smoothstep(PAD - 0.2, PAD + 2.0, Vector2(x, z).length())
	var high := floor_at(x, z)
	if edge > 0.0 and edge < 1.0:
		var out := Vector2(x, z).normalized() * (PAD + 2.0)
		high = lerpf(floor_at(0.0, 0.0), floor_at(out.x, out.y), edge)
	node.position = Vector3(x, high, z)
	node.rotation = Vector3(0, atan2(-(look_x - x), -(look_z - z)), 0)


## 나머지 이웃이 구경하러 모인다.
func gather(back: float = -13.0, wide: float = 22.0) -> void:
	var people: Array = _info.get("people", [])
	var others: Array = []
	for index: int in range(people.size()):
		if index != int(_info.get("index", 0)):
			others.append(index)
	var made: Array = others.map(func(index: int) -> Array: return Neighbours.figure_of(_info["place"], index, people[index]))
	# 솜사탕 볼이나 연 날개처럼 옆으로 넓은 이웃은 그만큼 자리를 더 주고, 한 줄에 다 못 서면 둘째 줄에 엇갈려 선다
	var girths: Array = made.map(func(one: Array) -> float: return Footprint.girth(one[0]) * float(one[1]["size"]))
	var rows: Array = [range(others.size())]
	if girths.reduce(func(sum: float, girth: float) -> float: return sum + girth * 2.0 + 0.8, 0.0) > wide * 1.2 and others.size() > 2:
		rows = [range(0, others.size(), 2), range(1, others.size(), 2)]
	for row: int in range(rows.size()):
		var line: Array = rows[row]
		var full := 0.0
		for slot: int in line:
			full += girths[slot] * 2.0
		var gap := maxf((wide - full) / line.size(), 0.8)
		var x := -(full + gap * (line.size() - 1)) * 0.5 + row * 2.6
		for slot: int in line:
			x += girths[slot]
			var node := _figure(made[slot])
			var z := back - row * 8.5 + absf(x) * 0.22 - maxf(girths[slot] - 2.6, 0.0)
			while Vector2(x, z).length() < PAD + girths[slot] and Vector2(x, z).length() > PAD - 3.0:
				z -= 0.4        # 착륙장 턱에 발이 걸치지 않게
			put(node, x, z, x * 0.25, 6.0)
			node.set_meta("hero", str(people[others[slot]].get("hero", "")))
			crowd.append(node)
			x += girths[slot] + gap


## 둘이 할 때: 이웃이 서던 오른쪽 자리에 다른 집배원을 세우고, 이웃은 at 으로 물러나 구경한다. at 이 INF 면 잠깐 자리를 비운다.
func invite(id: String, at: Vector2) -> void:
	var place_ := guest.transform
	if host == null:
		host = guest
	else:
		guest.queue_free()
	guest = _figure([id, {"size": Neighbours.SIZE, "seed": 0.7, "helmet": world.look.get("helmet", true) and id not in ["dalgrak", "kkomul"]}])
	guest.transform = place_
	_friend = id
	seat_host(at)


func seat_host(at: Vector2) -> void:
	if host == null:
		return
	# 지구에서는 다른 집배원들이 이웃이다. 함께 노는 친구가 구경꾼 틈에 또 서 있지 않게 한다.
	host.visible = at != Vector2.INF and str(_info.get("person", {}).get("hero", "")) != _friend
	if host.visible:
		put(host, at.x, at.y, 0.0, 8.0)
	for node: Node3D in crowd:
		node.visible = str(node.get_meta("hero", "")) != _friend or _friend.is_empty()


## 다시 이웃과 둘이서만 한다.
func send_home() -> void:
	if host == null:
		return
	host.transform = guest.transform
	host.visible = true
	guest.queue_free()
	guest = host
	host = null
	for node: Node3D in crowd:
		node.visible = true


## 말하는 이웃
func speaker() -> Node3D:
	return host if host != null else guest


func cheer_crowd() -> void:
	if host != null and host.visible:
		host.cheer(randf_range(0.9, 1.5))
	for node: Node3D in crowd:
		node.cheer(randf_range(0.9, 1.5))


## 카메라를 옮긴다. seconds 가 0 이면 바로.
func view(from: Vector3, to: Vector3, seconds: float = 0.0, fov: float = 0.0) -> void:
	_goal_from = from
	_goal_to = to
	if fov > 0.0:
		camera.fov = fov
	if seconds <= 0.0 or Settings.value("calm"):
		_from = from
		_to = to
		_speed = 0.0
	else:
		_speed = 3.2 / seconds
	_aim_camera()


## 화면 왼쪽을 px 만큼 종이가 가리고 있다. 남은 자리의 가운데에 무대가 보이게 비켜 선다.
func lean(px: float, now: bool = false) -> void:
	_lean_goal = px
	if now or Settings.value("calm"):
		_lean = px
		_sidestep()


func _sidestep() -> void:
	var far := camera.global_position.distance_to(_focus) if _flying else _from.distance_to(_to)
	var high := maxf(get_viewport().get_visible_rect().size.y, 1.0)
	camera.h_offset = -_lean * 0.5 / high * 2.0 * far * tan(deg_to_rad(camera.fov * 0.5))


func shake(amount: float) -> void:
	if not Settings.value("calm"):
		_shake = maxf(_shake, amount)


## 카메라를 전역 좌표로 직접 놓는다. 행성을 한 바퀴 도는 놀이가 쓴다.
func fly(where: Transform3D, up: Vector3, focus: Vector3) -> void:
	_flying = true
	if _shake > 0.001:
		where.origin += where.basis * Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _shake
	camera.global_transform = where
	_up = up
	_focus = focus
	_lamp.global_position = focus + up * 13.0 + where.basis.z * 9.0


func land() -> void:
	_flying = false
	_lamp.position = Vector3(-7, 15, 17)


func update(delta: float) -> void:
	if _lean != _lean_goal or _lean > 0.0:
		_lean = lerpf(_lean, _lean_goal, 1.0 - exp(-delta * 7.0))
		if absf(_lean - _lean_goal) < 0.5:
			_lean = _lean_goal
		_sidestep()
	if _flying:
		_shake = move_toward(_shake, 0.0, delta * maxf(_shake * 5.0, 0.4))
		world.follow(camera.global_transform, _up, _focus, delta)
		return
	if _speed > 0.0:
		var pull := 1.0 - exp(-delta * _speed)
		_from = _from.lerp(_goal_from, pull)
		_to = _to.lerp(_goal_to, pull)
	_shake = move_toward(_shake, 0.0, delta * maxf(_shake * 5.0, 0.4))
	_aim_camera()
	world.follow(camera.global_transform, Vector3.UP, global_position, delta)


func _aim_camera() -> void:
	var jolt := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _shake if _shake > 0.001 else Vector3.ZERO
	camera.transform = Transform3D(Basis.looking_at((_to - _from).normalized(), Vector3.UP), _from + jolt)


## 결과 종이가 턱을 가릴 때만 그만큼 내려다본다. 새로 그릴 때마다 각도가 더해지지 않게 끝난 자리에서 잰다.
func show_finish(edge: float, delta: float) -> void:
	if _finish_edge < 0.0:
		_finish_camera = camera.transform
	if absf(edge - _finish_edge) > 0.002:
		_finish_edge = edge
		var half := tan(deg_to_rad(camera.fov * 0.5))
		var bottom := atan((1.0 - 2.0 * (edge - 0.04)) * half)
		var top := atan(0.92 * half)
		var want := 0.0
		var limit := INF
		var lens := (global_transform * _finish_camera).affine_inverse()
		for doll: Node3D in [hero, guest]:
			if not doll.is_visible_in_tree():
				continue
			var here := lens * doll.global_transform
			var chin := here * (Vector3.UP * float(doll.chin()))
			var high := here * (Vector3.UP * float(doll.crown()))
			if chin.z >= -camera.near or high.z >= -camera.near:
				continue
			want = maxf(want, bottom - atan2(chin.y, -chin.z))
			limit = minf(limit, top - atan2(high.y, -high.z))
		_finish_goal = clampf(want, 0.0, maxf(limit, 0.0))
	_finish_tilt = lerpf(_finish_tilt, _finish_goal, 1.0 if Settings.value("calm") else 1.0 - exp(-7.0 * delta))
	camera.transform = _finish_camera.rotated_local(Vector3.RIGHT, -_finish_tilt)


func reset() -> void:
	if _finish_edge >= 0.0:
		camera.transform = _finish_camera
		_finish_edge = -1.0
		_finish_tilt = 0.0
	for child: Node in props.get_children():
		props.remove_child(child)
		child.queue_free()


## 무대의 한 점이 화면 어디에 보이는지.
func on_screen(point: Vector3) -> Vector2:
	return camera.unproject_position(to_global(point))


func head_of(node: Node3D) -> Vector2:
	return camera.unproject_position(node.global_transform * Vector3(0, 2.15, 0))


## 캐릭터가 화면에서 차지하는 네모.
func shape_of(node: Node3D) -> Rect2:
	var top := head_of(node)
	var foot := camera.unproject_position(node.global_position)
	return Rect2(top, Vector2.ZERO).expand(foot).grow(top.distance_to(foot) * 0.32)
