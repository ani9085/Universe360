extends Node3D
## 이웃과 나란히 앉아 별 보기. 해가 진 쪽 빈터에 돗자리를 펴고, 별자리가 똑바로 서도록 하늘을 돌린다.
## 자리 좌표: x 오른쪽, y 위, z 카메라 쪽. (0,0,0)은 돗자리 한가운데 땅. 단위는 m, 인형 키는 약 7.
## 별은 모두 실제 별이고(star_field), 여기서는 선과 은은한 빛만 보탠다.

const PlanetMap := preload("res://scenes/surface/planet_projection.gd")
const WorldScene := preload("res://scenes/surface/world_scene.gd")
const Looks := preload("res://scenes/surface/world_looks.gd")
const Neighbours := preload("res://scenes/surface/neighbours.gd")
const Figure := preload("res://scenes/characters/figure.gd")
const Ribbon := preload("res://scenes/cosmos/ribbon.gd")
const BodyStyle := preload("res://scenes/space/body_style.gd")
const Clay := preload("res://scenes/common/clay.gd")
const Settings := preload("res://src/ui/settings.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const SkyShapes := preload("res://src/content/sky_shapes.gd")

const AIM := Vector2(0.47, 0.34)     ## 별자리 한가운데가 놓이는 화면 자리(비율). 오른쪽 아래에는 쪽지가 놓인다
const BACK := 34.0                   ## 카메라가 물러선 거리
const SIDE := 10.0                   ## 카메라가 비켜선 거리. 둘이 화면 왼쪽에 앉는다
const EYE := 6.0                     ## 카메라 높이(그 자리 땅에서)
const EYE_TOP := 15.0
const MAT_LOW := 20.0                ## 돗자리가 화면 한가운데보다 이만큼(도) 아래에 온다
const FOV := 56.0
const FOV_NEAR := 48.0               ## 작은 별자리는 조금 당겨 본다
const FOV_TOP := 74.0
const RISE := 95.0                   ## 안개 위로 올라가는 높이(타이탄)
const DUSK := -0.36                  ## 해가 이만큼 진 곳부터 자리를 편다(해 쪽과 위쪽의 내적)
const GALAXY_HIGH := 25.0            ## 도서관에서 우리 은하를 올려다보는 높이(도)
const LINE_REACH := 6800.0
const LINE_SECONDS := 0.34
const TURN_SECONDS := 1.7

var world: Node3D
var camera := Camera3D.new()
var hero: Node3D
var guest: Node3D
var shape: Dictionary = {}           ## 지금 보고 있는 별자리(sky_shapes 의 모양). 없으면 하늘만 본다

var _seat := Vector3.UP              ## 돗자리가 있는 쪽(단위 벡터)
var _ahead := Vector3.FORWARD        ## 바라보는 쪽(땅에 붙은 단위 벡터)
var _glance := Vector2.ZERO          ## 끌어서 둘러본 각도(라디안)
var _eye := Vector3.ZERO             ## 카메라 자리
var _pitch := 0.0                    ## 카메라가 올려다보는 각도(라디안)
var _fov_to := FOV
var _rises := false                  ## 안개를 걷는 대신 안개 위로 올라간다
var _from := Quaternion.IDENTITY
var _to := Quaternion.IDENTITY
var _now := Quaternion.IDENTITY
var _turning := 1.0                  ## 하늘이 도는 정도(0~1)
var _picture: Node3D                 ## 지금 별자리의 선과 빛
var _lines: Array = []               ## [{node, from, to}] 차례로 그어지는 선
var _glows: Array = []               ## 별마다 은은한 빛 [{node, size}]
var _lit: Dictionary = {}
var _drawn := 0.0
var _notes: Array = []


## info: place, hero, helmet, person, index, gravity, friends[{model, look}]
func setup(world_: Node3D, info: Dictionary) -> Node3D:
	world = world_
	_find_seat(info.get("walls", []), info.get("galaxy", false))
	_rises = info.get("rise", false)
	transform = _seat_frame()
	var here := PlanetMap.from_sphere(_seat)
	world.clear_band(PlanetMap.from_sphere(_along(-BACK - 4.0)), here, 15.0)
	world.clear_band(here, PlanetMap.from_sphere(_along(26.0)), 13.0)
	camera.fov = FOV
	camera.near = 0.3
	camera.far = 9000.0
	add_child(camera)
	_place_eye()
	_aim()
	_spread_mat()
	hero = _seat_figure([info["hero"], {"size": Neighbours.SIZE, "seed": 0.3, "helmet": info.get("helmet", false)}], -2.7, 0.10)
	guest = _seat_figure(Neighbours.figure_of(info["place"], int(info.get("index", 0)), info["person"]), 2.7, -0.10)
	var spots: Array = [-8.2, 8.2, -12.6]
	for index: int in range(mini(info.get("friends", []).size(), spots.size())):
		_seat_figure(info["friends"][index], spots[index], signf(-spots[index]) * 0.16)
	for body: Dictionary in world.bodies:
		# 별자리 앞을 막는 큰 천체는 잠깐 치워 둔다. 우리 은하는 도서관에서 볼 바로 그것이라 남긴다.
		if not info.get("galaxy", false) and _view_way(AIM).angle_to(body["way"]) < deg_to_rad(38.0 + float(body["degrees"]) * 0.5):
			(body["node"] as Node3D).visible = false
	world.show_suns(false)
	world.show_motes(info.get("galaxy", false))
	world.show_clouds(info.get("veiled", false))
	var tune: Dictionary = world.look["tune"]
	for octave: int in range(3):
		for step: int in tune["scale"]:
			_notes.append(440.0 * pow(2.0, (float(tune["root"]) + step + octave * 12 - 57.0) / 12.0))
	camera.make_current()
	return self


func _exit_tree() -> void:
	if not is_instance_valid(world):
		return
	_clear_picture()
	world.turn_stars(Basis.IDENTITY)
	world.clear_sky = 0.0
	world.show_suns(true)
	world.show_motes(true)
	world.show_clouds(true)
	for body: Dictionary in world.bodies:
		(body["node"] as Node3D).visible = true


# ───────────────────────── 자리 잡기 ─────────────────────────

## 해가 진 쪽에서 집과 물을 피해 앞이 트인 자리를 고른다. 같은 세계에서는 늘 같은 자리다.
## 도서관(galaxy)에서는 우리 은하가 별자리 자리에 뜨는 곳을 고른다.
func _find_seat(more: Array, galaxy: bool) -> void:
	var suns: Array = [world.sun_way]
	if world.look.has("sun2"):
		suns.append(Looks.direction(world.look["sun2"]["way"]))
	var walls: Array = world.big_spots().map(func(spot: Dictionary) -> Array: return [PlanetMap.normal_at(spot["flat"].x, spot["flat"].y), float(spot["radius"])])
	walls.append([Vector3.UP, 12.0])
	for hill: Dictionary in world.scenery.hills:
		walls.append([hill["way"], float(hill["radius"]) * 0.9])
	for spot: Dictionary in more:
		walls.append([PlanetMap.normal_at(spot["flat"].x, spot["flat"].y), float(spot["radius"])])
	# 시설이 빼곡해 어두운 빈터가 없으면 조금 밝은 데라도 자리를 편다.
	for dusk: float in [DUSK, -0.1, 2.0]:
		if _search_seat(walls, suns, dusk, galaxy):
			return


func _search_seat(walls: Array, suns: Array, dusk: float, galaxy: bool) -> bool:
	var best := -INF
	for ring: int in range(7, 20):
		for step: int in range(30):
			var flat := Vector2.from_angle(TAU * step / 30.0) * ring * 13.0
			var up := PlanetMap.normal_at(flat.x, flat.y)
			var high := -1.0
			for sun: Vector3 in suns:
				high = maxf(high, up.dot(sun))
			if galaxy:
				var lift := absf(rad_to_deg(up.angle_to(world.bodies[0]["way"])) - 90.0 + GALAXY_HIGH)
				if lift > 5.0 or high > maxf(dusk, 0.2):
					continue
			elif high > dusk:
				continue
			if world.is_wet(flat) or not world.open_at(flat, 5.0):
				continue
			var room := 40.0
			for wall: Array in walls:
				room = minf(room, up.angle_to(wall[0]) * PlanetMap.radius - float(wall[1]))
			if room < 13.0:
				continue
			for turn: int in range(1 if galaxy else 12):
				var ahead: Vector3 = PlanetMap.basis_for(up, Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).rotated(up, TAU * turn / 12.0) * Vector3.FORWARD
				if galaxy:
					ahead = (world.bodies[0]["way"] - up * up.dot(world.bodies[0]["way"])).normalized()
				var score := room * 0.25 - absf(high + 0.5) * 12.0 - flat.length() * 0.02
				if world.is_wet(PlanetMap.from_sphere(_step(up, ahead, -BACK))):
					score -= 20.0
				# 해가 진 쪽을 등지면 하늘이 더 어둡다.
				score -= maxf(ahead.dot(suns[0] - up * up.dot(suns[0])), 0.0) * 10.0
				for wall: Array in walls:
					var gap: float = up.angle_to(wall[0]) * PlanetMap.radius
					var way: Vector3 = (wall[0] - up * up.dot(wall[0])).normalized()
					if gap < 80.0 and way.dot(ahead) > 0.62:
						score -= (80.0 - gap) * 0.35
					if gap < BACK + 12.0 and way.dot(-ahead) > 0.8:
						score -= 30.0
				var look: Vector3 = (ahead * cos(0.2) + up * sin(0.2)).normalized()
				for body: Dictionary in ([] if galaxy else world.bodies):
					var wide: float = body["degrees"]
					if (body["way"] as Vector3).dot(up) > -0.35 or wide > 30.0:
						score -= maxf(1.0 - rad_to_deg(look.angle_to(body["way"])) / (60.0 + (wide if wide > 30.0 else 0.0)), 0.0) * (14.0 if wide < 30.0 else 60.0)
				if world.ring_up != Vector3.ZERO:
					# 고리 판이 별자리 앞을 가로막지 않는 쪽으로 앉는다
					var high_look: Vector3 = (ahead * cos(0.6) + up * sin(0.6)).normalized()
					var over := signf(up.dot(world.ring_up))
					score -= maxf(0.75 - high_look.dot(world.ring_up) * over, 0.0) * 80.0
					if _step(up, ahead, -BACK).dot(world.ring_up) * over * PlanetMap.radius < 18.0:
						score -= 100.0      # 카메라가 고리 판 건너편으로 넘어가면 온통 뿌옇다
				if score <= best:
					continue
				score -= _bumps(up, ahead)
				if score > best:
					best = score
					_seat = up
					_ahead = ahead
	return best > -INF


## 카메라와 자리 사이, 자리 앞의 땅이 얼마나 가로막는지. 클수록 나쁘다.
func _bumps(up: Vector3, ahead: Vector3) -> float:
	var flat := PlanetMap.from_sphere(up)
	var ground: float = world.height_at(flat.x, flat.y)
	var high := func(meters: float) -> float:
		var spot := PlanetMap.from_sphere(_step(up, ahead, meters))
		return world.height_at(spot.x, spot.y) - ground
	var side := PlanetMap.from_sphere(_step(up, ahead.cross(up).normalized(), 7.0))
	var total: float = absf(world.height_at(side.x, side.y) - ground) * 2.0
	for back: float in [10.0, 18.0, 26.0]:
		total += maxf(high.call(-back) - 0.6, 0.0) * 5.0
	for front: float in [14.0, 26.0]:
		total += maxf(high.call(front) - 1.6, 0.0) * 4.0
	return total


## 카메라를 세운다. 사이의 땅이 돗자리를 가리면 그만큼 높이 든다.
func _place_eye() -> void:
	var tall := _floor(SIDE, BACK) + EYE
	for back: float in [8.0, 13.0, 18.0, 23.0, 28.0]:
		var ground := maxf(_floor(SIDE * back / BACK, back), _floor(SIDE * back / BACK - 4.0, back))
		tall = maxf(tall, 0.4 + (ground + 0.9 - 0.4) * (BACK - 2.0) / (back - 2.0))
	_eye = Vector3(SIDE, minf(tall, EYE_TOP), BACK)
	_pitch = deg_to_rad(MAT_LOW) - atan2(_eye.y, BACK)


static func _step(up: Vector3, ahead: Vector3, meters: float) -> Vector3:
	return up.rotated(ahead.cross(up).normalized(), -meters / PlanetMap.radius)


func _along(meters: float) -> Vector3:
	return _step(_seat, _ahead, meters)


func _seat_frame() -> Transform3D:
	var flat := PlanetMap.from_sphere(_seat)
	return Transform3D(PlanetMap.basis_for(_seat, _ahead), _seat * (PlanetMap.radius + world.height_at(flat.x, flat.y)))


## 자리 좌표 (x, z) 의 땅 높이
func _floor(x: float, z: float) -> float:
	var flat := PlanetMap.from_sphere(to_global(Vector3(x, 0, z)))
	return to_local(PlanetMap.to_sphere(flat.x, flat.y, world.height_at(flat.x, flat.y))).y


func _seat_figure(made: Array, x: float, turn: float) -> Node3D:
	var node := Figure.new()
	add_child(node)
	node.setup(made[0], made[1])
	node.position = Vector3(x, _floor(x, 0.0) + 0.1, 0.0)
	node.rotation.y = turn
	node.seated = 1.0
	node.look(0.0, 0.34)
	return node


## 항공 봉투 무늬를 두른 돗자리. 땅의 굽음을 따라 깔린다.
func _spread_mat() -> void:
	const WIDE := 9.4
	const DEEP := 5.6
	const ACROSS := 94
	const DOWN := 56
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row: int in range(DOWN + 1):
		for column: int in range(ACROSS + 1):
			var x := (float(column) / ACROSS - 0.5) * WIDE
			var z := (float(row) / DOWN - 0.5) * DEEP + 0.4
			var edge := minf(WIDE * 0.5 - absf(x), DEEP * 0.5 - absf(z - 0.4))
			var color := Color("#dfe8ea")
			if edge < 0.55 and edge > 0.12:
				var beat := fposmod((x + z) * 0.72, 3.0)
				color = Color("#c73429") if beat < 1.0 else (Color("#dfe8ea") if beat < 1.5 else (Color("#285b9a") if beat < 2.5 else Color("#dfe8ea")))
			tool.set_color(color)
			tool.set_normal(Vector3.UP)
			tool.add_vertex(Vector3(x, _floor(x, z) + 0.14 + sin(x * 1.7 + z) * 0.02, z))
	for row: int in range(DOWN):
		for column: int in range(ACROSS):
			var first := row * (ACROSS + 1) + column
			for corner: int in [first, first + 1, first + ACROSS + 1, first + 1, first + ACROSS + 2, first + ACROSS + 1]:
				tool.add_index(corner)
	var cloth := MeshInstance3D.new()
	cloth.mesh = tool.commit()
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 1.0
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	cloth.material_override = paint
	add_child(cloth)
	var lantern := Clay.part("trinkets", "lantern")
	lantern.scale = Vector3.ONE * 5.0
	lantern.position = Vector3(0.0, _floor(0.0, 1.3) + 0.62, 1.3)
	add_child(lantern)
	var light := OmniLight3D.new()
	light.light_color = Color("#ffce86")
	light.light_energy = 2.2
	light.omni_range = 17.0
	light.omni_attenuation = 1.1
	light.position = lantern.position + Vector3(0, 1.7, 1.6)
	add_child(light)


# ───────────────────────── 카메라 ─────────────────────────

## 끌어서 둘러보기(화면 픽셀).
func glance(by: Vector2) -> void:
	_glance.x = clampf(_glance.x + by.x * 0.0016, -0.9, 0.9)
	_glance.y = clampf(_glance.y + by.y * 0.0016, -0.25, 0.75)
	_aim()


func _aim() -> void:
	camera.transform = Transform3D(Basis(Vector3.UP, _glance.x) * Basis(Vector3.RIGHT, _pitch + _glance.y), _eye)


## 둘러보지 않을 때 화면의 그 자리가 가리키는 방향(전역)
func _view_way(at: Vector2) -> Vector3:
	var area := get_viewport().get_visible_rect().size
	var half := tan(deg_to_rad(_fov_to) * 0.5)
	var local := Vector3((at.x * 2.0 - 1.0) * half * area.x / maxf(area.y, 1.0), (1.0 - at.y * 2.0) * half, -1.0).normalized()
	return (global_basis * Basis(Vector3.RIGHT, _pitch) * local).normalized()


# ───────────────────────── 하늘 ─────────────────────────

## 구름을 걷거나(금성) 안개 위로 올라간다(타이탄).
func lift_veil() -> void:
	world.clear_sky = 1.0
	world.show_clouds(false)
	if not _rises:
		return
	position += _seat * RISE
	# 뭉게구름을 깔고 앉는다.
	for index: int in range(17):
		var puff := Clay.prop("cloud")
		var turn := index * 2.4
		var far := sqrt(index) * 3.1
		var size := 4.4 + (index * 7 % 5) * 0.6
		puff.position = Vector3(cos(turn) * far * 1.35, -size * 0.92 - far * 0.10, sin(turn) * far * 0.7 + 0.4)
		puff.scale = Vector3.ONE * size
		puff.rotation.y = index * 1.3
		add_child(puff)


## 별자리 하나를 앞에 세우고 선을 긋는다. 빈 사전이면 하늘만 본다.
func show_shape(next: Dictionary) -> void:
	_clear_picture()
	shape = next
	_drawn = 0.0
	if next.is_empty():
		_fov_to = FOV
		return
	_from = _now
	_to = _standing(next).get_rotation_quaternion()
	_turning = 1.0 if Settings.value("calm") else 0.0
	if Settings.value("calm"):
		_now = _to
		world.turn_stars(Basis(_now))
	_draw_picture()
	guest.wave(1.0)


## 별자리 그림의 한가운데가 AIM 자리에 오고 그림의 위쪽이 화면 위로 오게 하는 회전. 넓게 흩어진 별자리는 화각을 넓혀 담는다.
func _standing(made: Dictionary) -> Basis:
	var centre: Vector3 = made["centre"]
	var up: Vector3 = made["up"]
	var spots: PackedVector2Array = SkyShapes.flatten(made["ways"], centre, up)
	var low := spots[0]
	var high := spots[0]
	for spot: Vector2 in spots:
		low = low.min(spot)
		high = high.max(spot)
	var middle := (low + high) * 0.5
	var top := (up - centre * up.dot(centre)).normalized()
	if middle.length() < 0.6:
		centre = (centre + centre.cross(top) * middle.x + top * middle.y).normalized()
	_fov_to = clampf(rad_to_deg(2.0 * atan(maxf(high.y - low.y, (high.x - low.x) * 0.72) / 1.16)), FOV_NEAR, FOV_TOP)
	var way := _view_way(AIM)
	var over: Vector3 = global_basis * Basis(Vector3.RIGHT, _pitch) * Vector3.UP
	return _frame(way, over) * _frame(world.sky_turn * centre, world.sky_turn * up).inverse()


static func _frame(way: Vector3, up: Vector3) -> Basis:
	var top := (up - way * up.dot(way)).normalized()
	return Basis(way.cross(top), top, -way)


func _clear_picture() -> void:
	if _picture != null and is_instance_valid(_picture):
		_picture.queue_free()
	_picture = null
	_lines.clear()
	_glows.clear()
	_lit.clear()


func _draw_picture() -> void:
	_picture = Node3D.new()
	_picture.basis = Basis(_now)
	world.sky_root().add_child(_picture)
	var ways: PackedVector3Array = shape["ways"]
	for line: Array in shape["lines"]:
		var from: Vector3 = world.sky_turn * ways[int(line[0])]
		var to: Vector3 = world.sky_turn * ways[int(line[1])]
		var gap := from.angle_to(to)
		# 별에 닿기 조금 앞에서 멈춰 별이 또렷이 남게 한다.
		var trim := minf(deg_to_rad(0.75) / maxf(gap, 0.001), 0.3)
		var points := PackedVector3Array()
		var count := maxi(int(rad_to_deg(gap) / 3.0), 2)
		for index: int in range(count + 1):
			points.append(from.slerp(to, lerpf(trim, 1.0 - trim, float(index) / count)) * LINE_REACH)
		var node := Ribbon.new()
		node.setup(Color(Ui.STAR, 0.75), 2.6)
		node.draw_line(points)
		node.extra_cull_margin = LINE_REACH
		node.paint.set_shader_parameter("shown", 0.0)
		_picture.add_child(node)
		_lines.append({"node": node, "from": int(line[0]), "to": int(line[1])})
	for index: int in range(ways.size()):
		var bright := clampf((6.4 - float(shape["lights"][index])) / 6.0, 0.12, 1.0)
		var tint := Color("#ffd98a") if shape["sun"] and index == ways.size() - 1 else Color("#fff0cd")
		var glow := BodyStyle.glow_quad(LINE_REACH * lerpf(0.022, 0.05, bright), tint, 0.9, 2.6)
		glow.position = world.sky_turn * ways[index] * LINE_REACH
		glow.scale = Vector3.ONE * 0.001
		_picture.add_child(glow)
		_glows.append(glow)
	for tag: Dictionary in shape["tags"]:
		if tag.get("soft", false):
			var smudge := BodyStyle.glow_quad(LINE_REACH * 0.075, Color("#bcd2f2"), 0.5, 2.0)
			smudge.position = world.sky_turn * (tag["way"] as Vector3) * LINE_REACH
			_picture.add_child(smudge)
	if Settings.value("calm"):
		_drawn = 99.0


## 선이 닿은 별에 빛을 켜고 음을 하나 낸다.
func _light(index: int) -> void:
	if _lit.has(index) or index >= _glows.size():
		return
	_lit[index] = 0.0
	if not Settings.value("calm") and not _notes.is_empty():
		Sfx.note(_notes[mini(_lit.size() - 1, _notes.size() - 1)], 0.6, 0.3)


## 이름표를 붙일 자리 [{at(화면 좌표), words}]. 카메라 뒤에 있는 것은 뺀다.
func tags() -> Array:
	var out: Array = []
	if shape.is_empty() or _turning < 1.0 or not drawn():
		return out
	for tag: Dictionary in shape["tags"]:
		var spot: Vector3 = camera.global_position + Basis(_now) * (world.sky_turn * (tag["way"] as Vector3)) * LINE_REACH
		if not camera.is_position_behind(spot):
			out.append({"at": camera.unproject_position(spot), "words": tag["words"]})
	return out


## 선을 다 그었는지
func drawn() -> bool:
	return _turning >= 1.0 and _drawn >= _lines.size() * LINE_SECONDS + 0.2


func update(delta: float) -> void:
	camera.fov = _fov_to if Settings.value("calm") else lerpf(camera.fov, _fov_to, 1.0 - exp(-delta * 3.0))
	if _turning < 1.0:
		_turning = minf(_turning + delta / TURN_SECONDS, 1.0)
		_now = _from.slerp(_to, smoothstep(0.0, 1.0, _turning))
		world.turn_stars(Basis(_now))
		if _picture != null:
			_picture.basis = Basis(_now)
	elif _picture != null:
		_drawn += delta
		if _lines.is_empty():
			_light(0)
		for index: int in range(_lines.size()):
			var share := clampf(_drawn / LINE_SECONDS - index, 0.0, 1.0)
			var line: Dictionary = _lines[index]
			(line["node"] as MeshInstance3D).paint.set_shader_parameter("shown", share)
			if share > 0.0:
				_light(line["from"])
			if share >= 1.0:
				_light(line["to"])
		for index: int in _lit:
			_lit[index] = minf(float(_lit[index]) + delta * 3.0, 1.0)
			(_glows[index] as Node3D).scale = Vector3.ONE * maxf(smoothstep(0.0, 1.0, _lit[index]), 0.001)
	world.follow(camera.global_transform, _seat, global_position, delta)
	world.part_view(camera.global_position, [hero.global_position + _seat * 4.0, guest.global_position + _seat * 4.0], delta)


## 인형 머리가 화면 어디에 보이는지.
func head_of(node: Node3D) -> Vector2:
	return camera.unproject_position(node.global_position + _seat * node.scale.x * 1.8)
