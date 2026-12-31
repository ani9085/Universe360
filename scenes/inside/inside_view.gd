extends Control
## 집 안. 바깥 세계는 그대로 두고, 앞벽을 뗀 방 하나를 따로 그려 그 안을 걷는다.
## 들어오고 나가는 일은 surface_view 가 한다(enter_room, _leave_room). 이 화면은 걷기, 앉기, 눈앞의 것 고르기까지만 안다.
## 바깥은 가려지므로 그동안 그리지 않는다. 그래서 휴대폰에서도 밖보다 가볍다.

signal left                    ## 문밖으로 나간다
signal used(key: String)       ## 할 일이 있는 자리(spots)를 골랐다

const RoomScene := preload("res://scenes/inside/room_scene.gd")
const Goods := preload("res://src/content/goods.gd")
const Rooms := preload("res://src/content/rooms.gd")
const Inside := preload("res://src/home/rooms.gd")
const Figure := preload("res://scenes/characters/figure.gd")
const Pins := preload("res://scenes/ui/pins.gd")
const Finish := preload("res://src/ui/finish.gd")
const Settings := preload("res://src/ui/settings.gd")
const Say := preload("res://src/core/say.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Touch := preload("res://src/ui/touch.gd")
const Ui := preload("res://src/ui/ui_kit.gd")

const SPEED := 4.6
const ROUND := 0.42            ## 주인공 둘레의 반지름
const STEP := 0.25             ## 길을 찾는 모눈
const HEAD := 1.75             ## 천장이 이보다 낮은 곳에는 들어가지 않는다
const FOV := 25.0
const TILT := 0.235
const DOOR := "door"

var scene: Node3D
var hero: Node3D
var camera: Camera3D
var flat := Vector2.ZERO
var heading := 0.0
var spots: Array = []          ## [{key, at(Vector2), reach, words, icon, high}]
var people: Array = []         ## 방에 있는 다른 이 [{node, flat}]
var seat := 0                  ## 앉아 있는 가구의 id
var still := false             ## 꾸미는 동안에는 걷지 않는다
var clear_area := Rect2(0, 0, 1, 1)  ## 종이에 가리지 않는 화면의 자리(0에서 1)
var gravity := 1.0

var _main: Node
var _port: SubViewport
var _pins: Control
var _blot: MeshInstance3D
var _walls: Array = []
var _grid := AStarGrid2D.new()
var _route: Array = []
var _then := Callable()
var _use: Dictionary = {}
var _press := Vector2.INF
var _eye := Transform3D.IDENTITY
var _settled := false
var _calm := false


## look: {hero, seed, helmet, gravity, sky, trim, photo}
func setup(main: Node, kind: String, look: Dictionary) -> Control:
	_main = main
	_calm = Settings.value("calm")
	gravity = look.get("gravity", 1.0)
	Ui.full(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_port = SubViewport.new()
	_port.own_world_3d = true
	_port.handle_input_locally = false
	_port.gui_disable_input = true
	_port.msaa_3d = get_tree_root().msaa_3d
	_port.mesh_lod_threshold = get_tree_root().mesh_lod_threshold
	_port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_port)
	var picture := TextureRect.new()
	Ui.full(picture)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_SCALE
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.texture = _port.get_texture()
	add_child(picture)
	_light(look.get("sky", Color("#a9c7da")))
	scene = RoomScene.new()
	_port.add_child(scene)
	scene.setup(kind, look)
	camera = Camera3D.new()
	camera.fov = FOV
	camera.near = 0.5
	camera.far = 120.0
	_port.add_child(camera)
	hero = Figure.new()
	_port.add_child(hero)
	hero.setup(look.get("hero", "haru"), {"size": 1.0, "seed": 1.0, "helmet": look.get("helmet", false)})
	hero.gravity_scale = gravity
	hero.stepped.connect(func(_left: bool) -> void: Sfx.pace(look.get("hero", "haru"), "wood"))
	hero.landed.connect(func() -> void: Sfx.play("land", 0.5))
	_blot = MeshInstance3D.new()
	_blot.mesh = scene._shadow_mesh
	_blot.material_override = scene._shadow_ink
	_blot.scale = Vector3(1.15, 1, 1.0)
	_blot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_port.add_child(_blot)
	_pins = Pins.new()
	add_child(_pins)
	flat = scene.doormat() + Vector2(-1.35, -1.0)
	heading = PI + 0.5
	return self


static func get_tree_root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func _ready() -> void:
	get_tree().root.disable_3d = true
	resized.connect(_fit)
	_fit()
	camera.make_current()


func _exit_tree() -> void:
	get_tree().root.disable_3d = false


## 그림의 점 수를 창에 맞춘다. 캔버스는 1920 폭이지만 창은 더 클 수 있다
func _fit() -> void:
	var dots := Vector2(get_tree().root.size) * minf(Finish.sharpness(), 1.0)
	_port.size = Vector2i(maxi(int(dots.x), 320), maxi(int(dots.y), 180))
	_pins.ratio = size / Vector2(_port.size)
	_settled = false


func _light(sky: Color) -> void:
	var air := Environment.new()
	air.background_mode = Environment.BG_COLOR
	air.background_color = sky
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = Color("#efe6ee")
	air.ambient_light_energy = 0.55
	air.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var world := WorldEnvironment.new()
	world.environment = air
	_port.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("#fff1dc")
	sun.light_energy = 0.72
	sun.rotation = Vector3(deg_to_rad(-52.0), deg_to_rad(24.0), 0.0)
	sun.shadow_enabled = not Touch.on and not Settings.value("light")
	sun.shadow_blur = 1.6
	sun.shadow_opacity = 0.55
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 60.0
	_port.add_child(sun)


## 방이 달라졌다. 벽지, 가구, 부딪히는 자리를 다시 맞춘다
func sync(room: Dictionary, designs: Array) -> void:
	scene.sync(room, designs)
	_refresh_walls()
	if seat != 0 and Inside.item_of(scene.room, seat).is_empty():
		stand_up()
	if seat != 0:
		_place_on_seat()
	elif not _roomy(flat):
		flat = _nearest_free(flat)


func add_person(figure: Node3D, at: Vector2, turn: float) -> void:
	_port.add_child(figure)
	figure.position = Vector3(at.x, 0, at.y)
	figure.rotation.y = turn
	people.append({"node": figure, "flat": at})
	if not scene.room.is_empty():
		_refresh_walls()


# ───────────────────────── 걷기 ─────────────────────────

func _refresh_walls() -> void:
	_walls = scene.walls()
	for one: Dictionary in people:
		var ring := PackedVector2Array()
		for index: int in range(8):
			ring.append(one["flat"] + Vector2.from_angle(TAU * index / 8.0) * 0.42)
		_walls.append(ring)
	var x := ceili(float(scene.shell["x"]) / STEP)
	var z := ceili(float(scene.shell["z"]) / STEP)
	_grid.region = Rect2i(-x, -z, x * 2 + 1, z * 2 + 1)
	_grid.cell_size = Vector2.ONE * STEP
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	for row: int in range(-z, z + 1):
		for column: int in range(-x, x + 1):
			_grid.set_point_solid(Vector2i(column, row), not _roomy(Vector2(column, row) * STEP))


## 여기 서 있을 수 있는가
func _roomy(at: Vector2, slack: float = 0.03) -> bool:
	if not Rooms.on_floor(scene.shell, at, ROUND - slack) or at.y > float(scene.shell["z"]) - 0.3 or Rooms.ceiling(scene.shell, at) < HEAD:
		return false
	for shape: PackedVector2Array in _walls:
		if Geometry2D.is_point_in_polygon(at, shape) or _edge(at, shape).distance_to(at) < ROUND - slack:
			return false
	return true


static func _edge(at: Vector2, shape: PackedVector2Array) -> Vector2:
	var best := Vector2.INF
	for index: int in range(shape.size()):
		var near := Geometry2D.get_closest_point_to_segment(at, shape[index], shape[(index + 1) % shape.size()])
		if best == Vector2.INF or near.distance_squared_to(at) < best.distance_squared_to(at):
			best = near
	return best


## 가구에 닿으면 미끄러지듯 비켜 간다
func _push_out(at: Vector2) -> Vector2:
	for _turn: int in range(4):
		var moved := false
		for shape: PackedVector2Array in _walls:
			var near := _edge(at, shape)
			var inside := Geometry2D.is_point_in_polygon(at, shape)
			var far := near.distance_to(at)
			if inside or far < ROUND:
				var way := (at - near).normalized() if far > 0.001 else Vector2.DOWN
				at = near + (-way if inside else way) * ROUND
				moved = true
		if not moved:
			break
	return at


func _step(way: Vector2, length: float) -> bool:
	var before := flat
	var next := flat + way * length
	next = _push_out(next)
	if not _roomy(next, 0.08):
		var best := flat
		for part: Vector2 in [Vector2(next.x, flat.y), Vector2(flat.x, next.y)]:          # 벽을 따라 미끄러진다
			var slid := _push_out(part)
			if _roomy(slid, 0.08) and slid.distance_to(flat + way * length) < best.distance_to(flat + way * length):
				best = slid
		next = best
	flat = next
	heading = lerp_angle(heading, atan2(-way.x, -way.y), 0.25)
	return flat.distance_to(before) > length * 0.15


func _cell(at: Vector2) -> Vector2i:
	return Vector2i((at / STEP).round()).clamp(_grid.region.position, _grid.region.end - Vector2i.ONE)


func _nearest_free(at: Vector2) -> Vector2:
	var best: Vector2 = scene.doormat() + Vector2(0, -0.8)
	for row: int in range(_grid.region.position.y, _grid.region.end.y):
		for column: int in range(_grid.region.position.x, _grid.region.end.x):
			var spot := Vector2(column, row) * STEP
			if not _grid.is_point_solid(Vector2i(column, row)) and spot.distance_squared_to(at) < best.distance_squared_to(at):
				best = spot
	return best


## 그 자리(에 가장 가까운 곳)까지 걸어간 다음 then 을 부른다
func walk_to(at: Vector2, then: Callable = Callable()) -> void:
	stand_up()
	var goal := at if _roomy(at) else _nearest_free(at)
	var path := _grid.get_point_path(_cell(_nearest_free(flat)), _cell(_nearest_free(goal)), true)
	_route.clear()
	for point: Vector2 in path:
		_route.append(point)
	if _roomy(goal):
		_route.append(goal)
	_then = then


func stop() -> void:
	_route.clear()
	_then = Callable()


func jump() -> void:
	if still or seat != 0 or hero.is_hopping():
		return
	hero.hop(0.9)
	Sfx.play("hop")


## 뛰어오른 발의 높이
func lift() -> float:
	return hero.lifted() if hero.has_method("lifted") else 0.0


# ───────────────────────── 앉기 ─────────────────────────

func sit_on(id: int) -> void:
	stop()
	seat = id
	_place_on_seat()
	Sfx.play("wood", 0.6)
	hero.feel("sleep" if _on_bed() else "calm", 5.0)


func _on_bed() -> bool:
	return Goods.is_bed(Inside.design_of(scene.designs, Inside.item_of(scene.room, seat)["design"]))


func _place_on_seat() -> void:
	seat_figure(hero, seat)
	var spot: Transform3D = scene.nodes[seat].transform
	flat = Vector2(spot.origin.x, spot.origin.z)
	_blot.visible = false


## 인형 하나를 앉힌다. 침대에는 머리판 쪽에 머리를 두고 눕는다
func seat_figure(figure: Node3D, id: int, side: float = 0.0) -> void:
	var design := Inside.design_of(scene.designs, Inside.item_of(scene.room, id)["design"])
	var here: Transform3D = scene.nodes[id].transform
	var high := Goods.seat_of(design)
	var size := Goods.room_of(design)
	if Goods.is_bed(design):
		figure.seated = 0.0
		var lying := Basis(-here.basis.x.normalized(), -here.basis.z.normalized(), -here.basis.y.normalized())
		figure.transform = Transform3D(lying, here * Vector3(side, high + 0.30, 0.95))
	else:
		figure.seated = 1.0
		figure.transform = Transform3D(here.basis.orthonormalized().rotated(Vector3.UP, PI), here * Vector3(side, high, size.y * 0.06))


func stand_up() -> void:
	if seat == 0:
		return
	var item := Inside.item_of(scene.room, seat)
	var ahead := flat
	if not item.is_empty() and scene.nodes.has(seat):
		var here: Transform3D = scene.nodes[seat].transform
		var size := Goods.room_of(Inside.design_of(scene.designs, item["design"]))
		var out: Vector3 = here * Vector3(size.x * 0.5 + 0.6 if _on_bed() else 0.0, 0, 0.0 if _on_bed() else size.y * 0.5 + 0.6)
		ahead = Vector2(out.x, out.z)
	seat = 0
	hero.seated = 0.0
	flat = ahead if _roomy(ahead) else _nearest_free(ahead)
	_blot.visible = true
	_stand()


func _stand() -> void:
	hero.transform = Transform3D(Basis(Vector3.UP, heading), Vector3(flat.x, 0, flat.y))
	_blot.position = Vector3(flat.x, 0.085, flat.y)


# ───────────────────────── 매 순간 ─────────────────────────

func _process(delta: float) -> void:
	get_tree().root.disable_3d = true          # 방 위에 폈던 종이가 닫히며 되돌려 놓기도 한다
	var walking := false
	var held: bool = still or _main.overlay_open()
	if held:
		stop()
	else:
		walking = _walk(delta)
	hero.walk_speed = 1.0 if walking else 0.0
	if seat == 0:
		_stand()
	_follow(delta)
	_find_use(held)


func _walk(delta: float) -> bool:
	var steer := Vector2(Input.get_axis("u360_left", "u360_right"), Input.get_axis("u360_forward", "u360_back"))
	if Input.is_action_just_pressed("u360_jump"):
		if seat != 0:
			stand_up()
		else:
			jump()
	if steer.length() > 0.1:
		stop()
		stand_up()
		steer = steer.limit_length(1.0)
		_step(steer.normalized(), SPEED * steer.length() * delta)
		return true
	if _route.is_empty():
		return false
	while _route.size() > 1 and _open(flat, _route[1]):          # 곧장 갈 수 있으면 모눈을 따라 꺾지 않는다
		_route.remove_at(0)
	var way: Vector2 = _route[0] - flat
	var length := SPEED * delta
	if way.length() <= length:
		flat = _route[0] if _roomy(_route[0], 0.08) else flat
		_route.remove_at(0)
		if _route.is_empty():
			_arrive()
		return true
	if not _step(way.normalized(), length):
		_route.clear()
		_arrive()
	return true


func _open(from: Vector2, to: Vector2) -> bool:
	var many := ceili(from.distance_to(to) / 0.2)
	for index: int in range(1, many + 1):
		if not _roomy(from.lerp(to, index / float(many)), 0.06):
			return false
	return true


func _arrive() -> void:
	var then := _then
	_then = Callable()
	if then.is_valid():
		then.call()


## 방 전체가 보이도록 카메라를 물리고, 걷는 쪽으로 아주 조금만 따라간다
func _follow(delta: float) -> void:
	var goal := _frame()
	if not still and not _calm:
		goal.origin += goal.basis.x * flat.x * 0.07
	_eye = goal if not _settled else _eye.interpolate_with(goal, 1.0 - exp(-5.0 * delta))
	_settled = true
	camera.transform = _eye


## clear_area 안에 방이 꽉 차는 자리
func _frame() -> Transform3D:
	var shell: Dictionary = scene.shell
	var x := float(shell["x"]) + 0.5
	var z := float(shell["z"])
	var high := float(shell["high"]) + 0.3
	var basis_ := Basis(Vector3.RIGHT, -TILT)
	var tall := tan(deg_to_rad(FOV) * 0.5)
	var wide := tall * _port.size.x / float(_port.size.y)
	var back := basis_.inverse()
	var origin := basis_.z * 30.0 + Vector3(0, high * 0.45, 0)
	var middle := clear_area.get_center() * 2.0 - Vector2.ONE
	for _turn: int in range(6):
		var low := Vector2.INF
		var top := -Vector2.INF
		var deep := 0.0
		for corner: Vector3 in [Vector3(-x, 0, z), Vector3(x, 0, z), Vector3(-x, -0.4, z), Vector3(x, -0.4, z), Vector3(-x, high, -z), Vector3(x, high, -z), Vector3(0, high, 0)]:
			var seen := back * (corner - origin)
			var at := Vector2(seen.x / (-seen.z * wide), seen.y / (seen.z * tall))
			low = low.min(at)
			top = top.max(at)
			deep = maxf(deep, -seen.z)
		var grow := maxf((top.x - low.x) / (clear_area.size.x * 2.0 * 0.95), (top.y - low.y) / (clear_area.size.y * 2.0 * 0.93))
		var off := (low + top) * 0.5 - middle * 1.0
		origin += basis_.x * off.x * wide * deep - basis_.y * off.y * tall * deep
		origin += basis_.z * deep * (grow - 1.0)
	return Transform3D(basis_, origin)


# ───────────────────────── 고르기 ─────────────────────────

func _all_spots() -> Array:
	var door := {"key": DOOR, "at": scene.doormat(), "reach": 1.15, "words": Say.t("밖으로 나가기"), "tag": Say.t("나가기"), "icon": "door", "high": 0.0, "pin": Vector2(0, scene.shell["z"] + 0.15)}
	return [door] + spots


func _find_use(held: bool) -> void:
	_use = {}
	if not held:
		if seat != 0:
			_use = {"key": "rise", "words": Say.t("일어나기")}
		else:
			var best := 1.0
			for spot: Dictionary in _all_spots():
				var far: float = flat.distance_to(spot["at"]) / float(spot["reach"])
				if far < best:
					best = far
					_use = spot
			for item: Dictionary in scene.room["items"]:
				var design := Inside.design_of(scene.designs, item["design"])
				if Goods.seat_of(design) <= 0.0 or best < 0.75 or _taken(item["id"]):
					continue
				var shape: PackedVector2Array = Inside.body(scene.shell, scene.room, scene.designs, item)["foot"]
				var far := _edge(flat, shape).distance_to(flat) / 1.0
				if far < best:
					best = far
					_use = {"key": "sit", "id": item["id"], "words": Say.t("누워서 쉬기") if Goods.is_bed(design) else Say.t("앉아서 쉬기")}
	_main.hud.prompt(_use.get("words", ""))
	var pins: Array = []
	if not held and seat == 0:
		for spot: Dictionary in _all_spots():
			if _use.get("key") != spot["key"]:
				pins.append({"key": spot["key"], "at": Vector3(spot.get("pin", spot["at"]).x, spot.get("high", 1.6), spot.get("pin", spot["at"]).y), "words": spot.get("tag", spot["words"]), "icon": spot["icon"]})
	_pins.show_pins(pins, camera, _main.hud.covers())


func _taken(id: int) -> bool:
	return people.any(func(one: Dictionary) -> bool: return one.get("seat", 0) == id)


func use() -> void:
	match str(_use.get("key", "")):
		"": return
		"rise": stand_up()
		"sit": sit_on(_use["id"])
		DOOR: left.emit()
		_: used.emit(_use["key"])


func _unhandled_input(event: InputEvent) -> void:
	if still or _main.overlay_open():
		return
	if event.is_action_pressed("u360_use"):
		use()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:          # 손가락도 Fingers 가 마우스로 바꿔 준다
		if event.pressed:
			_press = event.position
			return
		if _press == Vector2.INF or _press.distance_to(event.position) > 14.0:
			_press = Vector2.INF
			return
		_press = Vector2.INF
		tap(event.position)
	else:
		return
	if is_inside_tree():
		get_viewport().set_input_as_handled()


## 화면의 점이 방의 어디를 가리키는가 [시작, 방향]
func ray(at: Vector2) -> Array:
	var dot := at * Vector2(_port.size) / size
	return [camera.project_ray_origin(dot), camera.project_ray_normal(dot)]


## 바닥(high 높이)의 자리
func floor_at(at: Vector2, high: float = 0.0) -> Vector2:
	var line := ray(at)
	var hit: Variant = Plane(Vector3.UP, high).intersects_ray(line[0], line[1])
	return Vector2(hit.x, hit.z) if hit != null else Vector2.INF


## 방 안의 한 점이 화면의 어디에 보이는가
func spot_on_screen(spot: Vector3) -> Vector2:
	return camera.unproject_position(spot) * size / Vector2(_port.size)


## 화면의 점에 이 도안을 두면 들어갈 칸 [얹은 가구, [가로, 세로]]. 벽을 벗어난 점이면 가장 가까운 칸
func cell_at(at: Vector2, design: Dictionary, own_id: int) -> Array:
	var shell: Dictionary = scene.shell
	match Goods.place_of(design):
		"wall":
			var wide := Goods.room_of(design).x
			var near := INF
			var best: Array = []
			for strip: Array in Rooms.strips(shell):
				for step: int in range(ceili((strip[0] + wide * 0.5) / STEP), floori((strip[1] - wide * 0.5) / STEP) + 1):
					var spot: Vector2 = Rooms.wall_spot(shell, step * STEP, wide)[0]
					var foot := spot_on_screen(Vector3(spot.x, 0, spot.y))
					var head := spot_on_screen(Vector3(spot.x, 4, spot.y))
					var high := clampf((at - foot).dot(head - foot) / (head - foot).length_squared(), 0.0, 2.0)
					var far := foot.lerp(head, high).distance_to(at)
					if far < near:
						near = far
						best = [0, [step, roundi(high * 4.0 / STEP)]]
			return best
		"hang":
			var high: float = shell["high"]
			var spot := Vector2.INF
			for _turn: int in range(3):
				spot = floor_at(at, high)
				if spot == Vector2.INF:
					return []
				high = Rooms.ceiling(shell, spot)
			return [0, _cell_of(spot)]
	var line := ray(at)
	if Goods.is_small(design):                   # 탁자나 서랍장 위를 가리키면 그 위에
		var best: Array = []
		var near := INF
		for item: Dictionary in scene.room["items"]:
			var top: Array = Goods.top_of(Inside.design_of(scene.designs, item["design"]))
			if item["id"] == own_id or item["on"] != 0 or top.is_empty():
				continue
			var here: Transform3D = scene.nodes[item["id"]].transform
			var hit: Variant = Plane(Vector3.UP, here.origin.y + top[0]).intersects_ray(line[0], line[1])
			if hit == null:
				continue
			var local := here.affine_inverse() * (hit as Vector3)
			if absf(local.x) <= top[1] + 0.1 and absf(local.z) <= top[2] + 0.1 and (hit as Vector3).distance_to(line[0]) < near:
				near = (hit as Vector3).distance_to(line[0])
				var room := Goods.room_of(design)
				var slack := Vector2(maxf(top[1] - room.x * 0.5 + 0.12, 0.0), maxf(top[2] - room.y * 0.5 + 0.12, 0.0))
				best = [item["id"], [roundi(clampf(local.x, -slack.x, slack.x) / STEP), roundi(clampf(local.z, -slack.y, slack.y) / STEP)]]
		if not best.is_empty():
			return best
	var flat_spot := floor_at(at)
	return [0, _cell_of(flat_spot)] if flat_spot != Vector2.INF else []


func _cell_of(spot: Vector2) -> Array:
	var shell: Dictionary = scene.shell
	return [roundi(clampf(spot.x, -shell["x"], shell["x"]) / STEP), roundi(clampf(spot.y, -shell["z"], shell["z"]) / STEP)]


func tap(at: Vector2) -> void:
	if still or _main.overlay_open():
		return
	var key: String = _pins.key_at(at)
	for spot: Dictionary in _all_spots():
		if spot["key"] == key:
			walk_to(spot["at"], func() -> void:
				if key == DOOR:
					left.emit()
				else:
					used.emit(key)
			)
			return
	var line := ray(at)
	var id: int = scene.pick(line[0], line[1])
	if id != 0:
		var design := Inside.design_of(scene.designs, Inside.item_of(scene.room, id)["design"])
		if Goods.seat_of(design) > 0.0 and not _taken(id):
			var here: Transform3D = scene.nodes[id].transform
			var front: Vector3 = here * Vector3(0, 0, Goods.room_of(design).y * 0.5 + 0.5)
			walk_to(Vector2(front.x, front.z), sit_on.bind(id))
			return
	var spot := floor_at(at)
	if spot != Vector2.INF:
		walk_to(spot.clamp(-Vector2(scene.shell["x"], scene.shell["z"]), Vector2(scene.shell["x"], scene.shell["z"])))
		Sfx.play("tick", 0.4)
