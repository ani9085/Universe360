extends Node3D
## 별자리 편지 길의 무대. 별들을 진짜 자리(태양에서 본 3차원 위치)에 놓고, 배가 이어진 선을 따라 하나씩 들른다.
## 길이만 화면에 맞게 줄였고, 별은 보이도록 크게 그렸다. 큰 별일수록 크게 그리지만 비율은 실제보다 훨씬 작다.
## 화면 좌표: 지구에서 볼 때 앞이 -Z, 북쪽이 +Y. 그래서 태양 자리에서 보면 낯익은 모양이 된다.

const Say := preload("res://src/core/say.gd")
const Settings := preload("res://src/ui/settings.gd")
const Finish := preload("res://src/ui/finish.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Trips := preload("res://src/content/star_trips.gd")
const Shapes := preload("res://src/content/sky_shapes.gd")
const StarField := preload("res://scenes/common/star_field.gd")
const Ribbon := preload("res://scenes/cosmos/ribbon.gd")
const BodyStyle := preload("res://scenes/space/body_style.gd")
const Clay := preload("res://scenes/common/clay.gd")
const Flame := preload("res://scenes/common/flame.gd")
const SpeckShader := preload("res://scenes/cosmos/shaders/speck.gdshader")
const HoopShader := preload("res://scenes/cosmos/shaders/hoop.gdshader")
const MilkyWay := preload("res://scenes/cosmos/shaders/milky_way.gdshader")
const CosmosView := preload("res://scenes/cosmos/cosmos_view.gd")

signal reached(order: int)            ## 몇 번째 별에 닿았는가
signal caught(count: int)             ## 별가루를 모두 몇 개 모았는가
signal arrived_all

const SPAN := 1000.0                  ## 별자리가 화면에서 차지하는 길이
const AHEAD := 9.0
const LANE := 2.7                     ## 길에서 비켜날 수 있는 폭
const HOOP := 4.3
const DUST_PER_LEG := 5
const FAST := 2.3
const SKY := 4200.0

var made: Dictionary = {}
var stars: Array = []                 ## star_trips.stars 에 spot(화면 자리), size, color, node, glow 를 더한 것
var order: Array = []
var camera: Camera3D
var ship: Node3D
var auto := false
var fast := false                     ## 빨리 날기(누르고 있거나 단추로 켠다)
var paused := false
var mode := "fly"                     ## fly | side | home
var leg := 0
var part := 0.0                       ## 이번 구간에서 온 정도 0~1
var dust_seen := 0
var dust_caught := 0
var _legs: Array = []
var _lines: Array = []                ## [{node, a, b, shown}]
var _light: DirectionalLight3D
var _tail: Node3D
var _flame: MeshInstance3D
var _specks: Array = []
var _speck_paint: ShaderMaterial
var _flow := 0.0
var _skies: Array = []
var _sun := Vector3.ZERO
var _sun_ball: Node3D
var _sights: Array = []
var _push := Vector2.ZERO
var _off := Vector2.ZERO
var _lean := 0.0
var _up := Vector3.UP
var _pace := 0.0
var _shake := 0.0
var _shot := 1.0
var _shot_from := Transform3D()
var _shot_to := Transform3D()
var _fov_from := 40.0
var _fov_to := 40.0


func setup(id: String) -> Node3D:
	made = Trips.of(id)
	stars = Trips.stars(made)
	order = Trips.route(made)
	_build_room()
	_build_stars()
	_build_lines()
	_build_path()
	_build_ship()
	update(0.0)
	return self


# ───────────────────────── 짓기 ─────────────────────────

func _build_room() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#04070f")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#8fa3c8")
	environment.ambient_light_energy = 0.70
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	Finish.glow(environment)
	environment.glow_intensity = 0.5
	environment.glow_bloom = 0.0
	environment.glow_hdr_threshold = 1.15
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	camera = Camera3D.new()
	camera.fov = 48.0
	camera.near = 0.05
	camera.far = 9000.0
	add_child(camera)
	camera.make_current()
	_light = DirectionalLight3D.new()
	_light.light_energy = 1.3
	add_child(_light)
	_speck_paint = ShaderMaterial.new()
	_speck_paint.shader = SpeckShader
	var plate := QuadMesh.new()
	var random := RandomNumberGenerator.new()
	random.seed = 3
	for _number: int in range(46):
		var speck := MeshInstance3D.new()
		speck.mesh = plate
		speck.material_override = _speck_paint
		speck.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		speck.custom_aabb = AABB(Vector3.ONE * -1.0e5, Vector3.ONE * 2.0e5)
		var way := Vector2.from_angle(random.randf() * TAU) * random.randf_range(4.0, 26.0)
		speck.position = Vector3(way.x, way.y, random.randf() * 120.0)
		add_child(speck)
		_specks.append(speck)


func _build_stars() -> void:
	var centre := Vector3.ZERO
	for star: Dictionary in stars:
		centre += (star["at"] as Vector3).normalized()
	centre = centre.normalized()
	var north := Shapes.from_equator(0.0, 90.0)
	var top := (north - centre * north.dot(centre)).normalized()
	var turn := Basis(centre.cross(top), top, -centre).transposed()
	var low := Vector3.INF
	var high := -Vector3.INF
	var middle := Vector3.ZERO
	for star: Dictionary in stars:
		star["spot"] = turn * (star["at"] as Vector3)
		low = low.min(star["spot"])
		high = high.max(star["spot"])
		middle += (star["at"] as Vector3) / stars.size()
	var scale_ := SPAN / maxf(maxf(high.x - low.x, high.y - low.y), maxf(high.z - low.z, 1.0))
	var shift := (low + high) * 0.5
	_sun = -shift * scale_
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 48
	ball.rings = 24
	var random := RandomNumberGenerator.new()
	random.seed = 5
	for star: Dictionary in stars:
		star["spot"] = ((star["spot"] as Vector3) - shift) * scale_
	for index: int in range(stars.size()):
		var star: Dictionary = stars[index]
		var gap := INF
		for other: int in range(stars.size()):
			if other != index:
				gap = minf(gap, (star["spot"] as Vector3).distance_to(stars[other]["spot"]))
		# 태양의 몇 배인가를 로그로 눌러 그린다. 바싹 붙은 별끼리는 겹치지 않게 줄인다.
		star["size"] = clampf(2.4 + 2.5 * log(maxf(float(star["wide"]), 1.0)) / log(10.0), 2.0, 9.5)
		star["size"] = maxf(minf(star["size"], gap * 0.24), 1.2)
		# 눈으로 보는 별빛보다 빛깔을 조금 진하게 칠한다
		var color := BodyStyle.star_color(star["heat"])
		color = Color.from_hsv(color.h, minf(color.s * 1.55 + 0.04, 0.72), 1.0)
		star["color"] = color
		var node := MeshInstance3D.new()
		node.mesh = ball
		var dim := color.darkened(0.55).lerp(Color("#c8451f"), 0.45)
		node.material_override = BodyStyle.face_material({"color": "#" + color.to_html(false), "face": {"cool": "#" + dim.to_html(false),
				"energy": 1.12, "boil": 0.75 if float(star["tint"]) > 1.35 else 0.0}})
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.position = star["spot"]
		node.scale = Vector3.ONE * float(star["size"])
		node.rotation = Vector3(random.randf(), random.randf() * TAU, 0)
		add_child(node)
		var glow := BodyStyle.glow_quad(1.0, color, 0.85, 2.4)
		glow.position = star["spot"]
		add_child(glow)
		star["node"] = node
		star["glow"] = glow
	_sun_ball = Node3D.new()
	_sun_ball.add_child(BodyStyle.glow_quad(60.0, Color("#ffe2a0"), 1.4, 2.2))
	_sun_ball.position = _sun
	_sun_ball.visible = false
	add_child(_sun_ball)
	# 별자리 한가운데의 하늘과 지구의 하늘. 돌아온 뒤에는 지구의 하늘로 바꾼다.
	var own: Array = made["stars"].map(func(row: Array) -> Vector3: return Vector3(row[0], row[1], row[2]))
	_skies = [StarField.create(middle, turn, SKY, {"faint": 6.4, "gain": 1.0, "omit": own}), StarField.create(Vector3.ZERO, turn, SKY, {"faint": 5.8, "gain": 0.9, "omit": own})]
	for sky: MeshInstance3D in _skies:
		add_child(sky)
	_skies[1].visible = false
	_build_milky_way(turn)


## 은하수. 별이 놓인 은하 좌표에 맞추어 진짜 방향에 두른다.
func _build_milky_way(turn: Basis) -> void:
	var ball := SphereMesh.new()
	ball.radius = SKY * 1.05
	ball.height = SKY * 2.1
	ball.radial_segments = 48
	ball.rings = 24
	var band := MeshInstance3D.new()
	band.mesh = ball
	var paint := ShaderMaterial.new()
	paint.shader = MilkyWay
	paint.set_shader_parameter("to_galaxy", turn.transposed())
	paint.render_priority = -101
	band.material_override = paint
	band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(band)
	_skies.append(band)


func _build_lines() -> void:
	for line: Array in made["lines"]:
		var a: Vector3 = stars[int(line[0])]["spot"]
		var b: Vector3 = stars[int(line[1])]["spot"]
		var node: MeshInstance3D = Ribbon.new().setup(Color(Ui.PAPER, 0.20), 2.5, 2)
		node.paint.set_shader_parameter("dashes", clampf(a.distance_to(b) / 9.0, 4.0, 90.0))
		node.draw_line(PackedVector3Array([a, a.lerp(b, 0.25), a.lerp(b, 0.5), a.lerp(b, 0.75), b]))
		add_child(node)
		_lines.append({"node": node, "a": int(line[0]), "b": int(line[1]), "sewn": false})


## 별 곁을 스치는 부드러운 길. 구간마다 양 끝에서 천천히, 가운데에서 빠르게 난다.
func _build_path() -> void:
	var count := order.size()
	var spots: Array = order.map(func(index: int) -> Vector3: return stars[index]["spot"])
	var first: Vector3 = spots[0]
	var start := first + ((first - (spots[1] as Vector3)).normalized() + Vector3(0.35, 0.25, 0.5)).normalized() * 190.0
	var ways: Array = []
	for step: int in range(count):
		var before: Vector3 = (spots[step] - (spots[step - 1] if step > 0 else start)).normalized()
		var after: Vector3 = (spots[step + 1] - spots[step]).normalized() if step < count - 1 else before
		var way := before + after
		if way.length() < 0.35:
			way = before.cross(Vector3.UP) if absf(before.y) < 0.95 else before.cross(Vector3.RIGHT)
		ways.append(way.normalized())
	var gates: Array = []
	for step: int in range(count):
		var side := (ways[step] as Vector3).cross(Vector3.UP)
		side = side.normalized() if side.length() > 0.05 else Vector3.RIGHT
		var size_: float = stars[order[step]]["size"]
		gates.append((spots[step] as Vector3) + (side * (1.0 if step % 2 == 0 else -1.0) + Vector3(0, 0.28, 0)).normalized() * (size_ * 1.45 + HOOP + 0.8))
	var ring := TorusMesh.new()
	ring.inner_radius = HOOP - 0.34
	ring.outer_radius = HOOP
	ring.rings = 72
	ring.ring_segments = 14
	var grain := _star_mesh()
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Ui.STAR
	gold.emission_enabled = true
	gold.emission = Color("#ffb62e")
	gold.emission_energy_multiplier = 0.75
	gold.roughness = 0.45
	var random := RandomNumberGenerator.new()
	random.seed = made["id"].hash()
	for step: int in range(count):
		var from: Vector3 = start if step == 0 else gates[step - 1]
		var to: Vector3 = gates[step]
		var reach := from.distance_to(to)
		var out: Vector3 = (to - from).normalized() if step == 0 else ways[step - 1]
		var points := PackedVector3Array()
		var sums := PackedFloat32Array([0.0])
		for tick: int in range(65):
			points.append(_hermite(from, out * reach * 0.75, to, (ways[step] as Vector3) * reach * 0.75, tick / 64.0))
			if tick > 0:
				sums.append(sums[-1] + points[tick].distance_to(points[tick - 1]))
		var hoop := MeshInstance3D.new()
		hoop.mesh = ring
		var paint := ShaderMaterial.new()
		paint.shader = HoopShader
		hoop.material_override = paint
		hoop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(hoop)
		var axis: Vector3 = ways[step]
		var across := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
		hoop.transform = Transform3D(Basis(across, axis, across.cross(axis)), to)
		hoop.visible = false
		var dust: Array = []
		# 별가루는 한쪽에서 다른 쪽으로 물결처럼 이어진다
		var swing := random.randf_range(0.55, 0.95) * (1.0 if random.randf() < 0.5 else -1.0)
		var wave := random.randf_range(1.6, 3.4)
		for number: int in range(DUST_PER_LEG):
			var at := lerpf(0.24, 0.80, number / float(DUST_PER_LEG - 1))
			var node := MeshInstance3D.new()
			node.mesh = grain
			node.material_override = gold
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.visible = false
			add_child(node)
			dust.append({"node": node, "at": at, "state": 0, "gone": 0.0, "side": Vector2(swing * cos(wave * number * 0.55), 0.62 * swing * sin(wave * number * 0.5 + 0.6))})
		_legs.append({"points": points, "sums": sums, "long": sums[-1], "hoop": hoop, "dust": dust,
				"seconds": clampf(3.9 + sums[-1] / 130.0, 4.6, 7.6) + (0.8 if step == 0 else 0.0)})


static func _hermite(p0: Vector3, m0: Vector3, p1: Vector3, m1: Vector3, t: float) -> Vector3:
	var t2 := t * t
	var t3 := t2 * t
	return p0 * (2.0 * t3 - 3.0 * t2 + 1.0) + m0 * (t3 - 2.0 * t2 + t) + p1 * (-2.0 * t3 + 3.0 * t2) + m1 * (t3 - t2)


## 도톰한 다섯모 별
static func _star_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index: int in range(10):
		var a := Vector2.from_angle(PI / 2 + TAU * index / 10.0) * (0.62 if index % 2 == 0 else 0.30)
		var b := Vector2.from_angle(PI / 2 + TAU * (index + 1) / 10.0) * (0.30 if index % 2 == 0 else 0.62)
		for face: float in [1.0, -1.0]:
			var tip := Vector3(0, 0, 0.24 * face)
			var one := Vector3(a.x, a.y, 0)
			var two := Vector3(b.x, b.y, 0)
			for corner: Vector3 in ([tip, two, one] if face > 0.0 else [tip, one, two]):
				tool.add_vertex(corner)
	tool.generate_normals()
	return tool.commit()


func _build_ship() -> void:
	ship = Node3D.new()
	ship.add_child(Clay.prop("ship"))
	_tail = BodyStyle.glow_quad(3.4, Color("#ffc27a"), 0.9, 2.2)
	_tail.position = Vector3(0, -0.5, 0)
	ship.add_child(_tail)
	_flame = Flame.make(0.92, 3.6)
	_flame.position.y = 0.36
	ship.add_child(_flame)
	add_child(ship)


# ───────────────────────── 날기 ─────────────────────────

## 이 구간에서 u(길이의 비율)만큼 간 곳
func _spot(step: int, u: float) -> Vector3:
	var info: Dictionary = _legs[step]
	var sums: PackedFloat32Array = info["sums"]
	var points: PackedVector3Array = info["points"]
	var far: float = clampf(u, 0.0, 1.0) * float(info["long"])
	var at := clampi(sums.bsearch(far), 1, 64)
	return points[at - 1].lerp(points[at], inverse_lerp(sums[at - 1], maxf(sums[at], sums[at - 1] + 0.0001), far))


func _way(step: int, u: float) -> Vector3:
	return (_spot(step, minf(u + 0.012, 1.0)) - _spot(step, maxf(u - 0.012, 0.0))).normalized()


static func _ease(t: float) -> float:
	return lerpf(t, t * t * (3.0 - 2.0 * t), 0.72)


func update(delta: float) -> void:
	match mode:
		"fly":
			if not paused:
				_fly(delta)
		_:
			_glide(delta)
	for star: Dictionary in stars:
		var away := camera.position.distance_to(star["spot"])
		var near := smoothstep(float(star["size"]) * 2.0, float(star["size"]) * 9.0, away)
		var size_: float = star["size"]
		if mode == "home":
			# 태양에서 볼 때는 가까운 별이 뒤의 별을 가리지 않게 보이는 크기를 줄인다
			size_ = lerpf(size_, minf(size_, away * tan(deg_to_rad(camera.fov * 0.5)) * 0.032), _shot)
			(star["node"] as Node3D).scale = Vector3.ONE * size_
		(star["glow"] as Node3D).scale = Vector3.ONE * maxf(size_ * lerpf(3.4, 5.4, near), away * 0.030 * (camera.fov / 48.0))
		(star["node"] as Node3D).rotate_object_local(Vector3.UP, delta * 0.05)
	for sky: Node3D in _skies:
		sky.position = camera.position
	for line: Dictionary in _lines:
		if line["sewn"]:
			var shown := move_toward(float(line["shown"]), 1.0, delta * 1.3)
			line["shown"] = shown
			(line["node"].paint as ShaderMaterial).set_shader_parameter("color", Color(Ui.PAPER.lerp(Ui.STAR, 0.25), lerpf(0.2, 0.95, shown)))


func _steer(delta: float) -> void:
	var want := CosmosView.steering()
	want.x += float(Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_LEFT))
	want.y += float(Input.is_physical_key_pressed(KEY_UP)) - float(Input.is_physical_key_pressed(KEY_DOWN))
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and hand_free:
		var way := get_viewport().get_mouse_position() - camera.unproject_position(ship.position)
		want += Vector2(way.x, -way.y).limit_length(160.0) / 160.0
	if auto:
		want = Vector2.ZERO
		for grain: Dictionary in _legs[leg]["dust"]:
			if grain["state"] == 0:
				want = ((grain["side"] as Vector2) - _off) * 5.0
				break
	_push = _push.lerp(want.limit_length(1.0), 1.0 - exp(-delta * 7.0))
	_off += _push * delta * Vector2(1.6, 1.4)
	_off = Vector2(clampf(_off.x, -1.15, 1.15), clampf(_off.y, -0.8, 0.8))
	_lean = lerpf(_lean, -_push.x * 0.55, 1.0 - exp(-delta * 6.0))


var hand_free := true                 ## 마우스가 종이 위에 있지 않다(화면이 알려 준다)


func _fly(delta: float) -> void:
	_steer(delta)
	var info: Dictionary = _legs[leg]
	var hurry := move_toward(_pace, FAST if fast else 1.0, delta * 3.0) if delta > 0.0 else 1.0
	_pace = hurry
	var before := _ease(part)
	part = minf(part + delta * hurry / float(info["seconds"]), 1.0)
	var u := _ease(part)
	var here := _spot(leg, u)
	var f := _way(leg, u)
	if delta == 0.0 and leg == 0 and part == 0.0:
		_up = Vector3.UP
	_up = (_up - f * _up.dot(f)).normalized()
	_up = _up.lerp((Vector3.UP - f * f.y), minf(delta * 0.5, 1.0)).normalized()
	var r := f.cross(_up).normalized()
	var spot := here + (r * _off.x + _up * _off.y) * LANE
	_place_ship(spot, f, r, _up)
	# 다음 별이 화면 안에 들도록 눈길을 조금 돌린다
	var goal: Vector3 = stars[order[leg]]["spot"]
	var toward := (goal - here).normalized()
	var look := f.lerp(toward, 0.42 * (1.0 - smoothstep(0.80, 1.0, part))).normalized()
	var rest := here + (r * _off.x + _up * _off.y) * LANE * 0.45
	var from := rest - look * AHEAD + _up * 1.7
	if _shake > 0.0 and not Settings.value("calm"):
		from += (r * sin(_shake * 41.0) + _up * cos(_shake * 53.0)) * _shake * 0.12
	_shake = maxf(_shake - delta * 2.4, 0.0)
	camera.position = from
	camera.look_at(rest + look * 12.0 - _up * 0.9, _up)
	camera.fov = lerpf(camera.fov, 48.0 + (0.0 if Settings.value("calm") else 7.0 * (hurry - 1.0) / (FAST - 1.0)), 1.0 - exp(-delta * 3.0))
	var speed := (u - before) * float(info["long"]) / maxf(delta, 0.0001) if delta > 0.0 else 0.0
	var flowing := minf(speed, 60.0) * (0.35 if Settings.value("calm") else 1.0)
	_flow += flowing * delta
	_speck_paint.set_shader_parameter("flow", _flow)
	_speck_paint.set_shader_parameter("long", 0.4 + flowing * 0.10)
	_aim_light(spot)
	_show_hoops()
	_move_dust(delta, r)
	if part >= 1.0:
		_reach()


func _place_ship(at: Vector3, f: Vector3, r: Vector3, h: Vector3) -> void:
	var nose := (f + r * _push.x * 0.28 + h * _push.y * 0.24).normalized()
	var side := nose.cross(h).normalized()
	var lift := side.cross(nose).rotated(nose, _lean)
	ship.basis = Basis(nose.cross(lift), nose, lift).orthonormalized().scaled(Vector3.ONE * 0.30)
	ship.position = at
	_tail.scale = Vector3.ONE * (1.2 + 0.5 * (_pace - 1.0) + 0.12 * sin(Time.get_ticks_msec() * 0.03))
	Flame.burn(_flame, 0.75 + 0.35 * (_pace - 1.0) + 0.15 * _push.length())


## 가장 가까운 별의 빛깔로 배를 비춘다.
func _aim_light(spot: Vector3) -> void:
	var near: Dictionary = stars[order[leg]]
	if leg > 0 and part < 0.5:
		near = stars[order[leg - 1]]
	var from: Vector3 = near["spot"]
	_light.light_color = _light.light_color.lerp(Color(1, 1, 1).lerp(near["color"], 0.6), 0.06)
	if from.distance_to(spot) > 0.1:
		var way := (spot - from).normalized()
		_light.look_at_from_position(Vector3.ZERO, way, Vector3.UP if absf(way.y) < 0.98 else Vector3.RIGHT)


func _show_hoops() -> void:
	for step: int in range(_legs.size()):
		(_legs[step]["hoop"] as Node3D).visible = absi(step - leg) <= 1


func _move_dust(delta: float, _r: Vector3) -> void:
	var now := Time.get_ticks_msec() * 0.001
	for step: int in range(_legs.size()):
		for grain: Dictionary in _legs[step]["dust"]:
			var node: MeshInstance3D = grain["node"]
			if step < leg or step > leg + 1:
				node.visible = false
				continue
			var at: float = grain["at"]
			var u := _ease(at)
			var way := _way(step, u)
			var up := (_up - way * _up.dot(way)).normalized()
			var side: Vector2 = grain["side"]
			var spot := _spot(step, u) + (way.cross(up).normalized() * side.x + up * side.y) * LANE
			if step == leg and grain["state"] == 0 and part >= at:
				dust_seen += 1
				if _off.distance_to(side) < (0.85 if Settings.value("easy") else 0.52):
					grain["state"] = 1
					dust_caught += 1
					caught.emit(dust_caught)
				else:
					grain["state"] = 2
			var size_ := 0.85
			if grain["state"] == 1:
				grain["gone"] = minf(float(grain["gone"]) + delta * 4.0, 1.0)
				spot = spot.lerp(ship.position, 0.9)
				size_ *= 1.0 - float(grain["gone"])
			node.visible = size_ > 0.02 and grain["state"] != 2
			if node.visible:
				node.position = spot
				node.basis = (camera.basis * Basis(Vector3.UP, sin(now * 2.2 + at * 20.0) * 0.7)).scaled(Vector3.ONE * size_)


func _reach() -> void:
	var here: int = order[leg]
	(_legs[leg]["hoop"].material_override as ShaderMaterial).set_shader_parameter("stamped", 1.0)
	stars[here]["met"] = true
	_shake = 1.0
	for line: Dictionary in _lines:
		if not line["sewn"] and stars[line["a"]].get("met", false) and stars[line["b"]].get("met", false):
			line["sewn"] = true
			line["shown"] = 0.0
			(line["node"].paint as ShaderMaterial).set_shader_parameter("pattern", 0)
	reached.emit(leg)
	if leg == _legs.size() - 1:
		arrived_all.emit()
		return
	leg += 1
	part = 0.0


func dust_total() -> int:
	return _legs.size() * DUST_PER_LEG


## 지금까지 온 정도(별 하나가 1)
func progress() -> float:
	return (leg + part) / _legs.size()


## 검사와 화면 찍기용: 정한 자리로 옮긴다.
func jump(step: int, t: float) -> void:
	for number: int in range(step):
		leg = number
		_reach()
	leg = step
	part = t


# ───────────────────────── 마무리: 옆에서, 그리고 지구에서 ─────────────────────────

func _start_shot(to: Transform3D, fov: float) -> void:
	_shot_from = camera.transform
	_shot_to = to
	_fov_from = camera.fov
	_fov_to = fov
	_shot = 0.0


## 태양에서 별들까지를 옆에서 본다.
func show_side() -> void:
	mode = "side"
	_sun_ball.visible = true
	for speck: Node3D in _specks:
		speck.visible = false
	for info: Dictionary in _legs:
		(info["hoop"] as Node3D).visible = false
		for grain: Dictionary in info["dust"]:
			(grain["node"] as Node3D).visible = false
	for star: Dictionary in stars:
		var node: MeshInstance3D = Ribbon.new().setup(Color(Ui.PAPER_EDGE, 0.34), 1.5, 2)
		node.paint.set_shader_parameter("dashes", clampf(_sun.distance_to(star["spot"]) / 12.0, 8.0, 160.0))
		node.draw_line(PackedVector3Array([_sun, _sun.lerp(star["spot"], 0.5), star["spot"]]))
		add_child(node)
		_sights.append(node)
	var low := _sun
	var high := _sun
	for star: Dictionary in stars:
		low = low.min(star["spot"])
		high = high.max(star["spot"])
	var middle := (low + high) * 0.5
	var wide := (high.z - low.z) * 0.5
	var tall := maxf((high.y - low.y) * 0.5, (high.x - low.x) * 0.35)
	var away := maxf(wide / 0.647 / 0.80, tall / 0.364 / 0.52) + (high.x - low.x) * 0.5
	var way := Vector3(0.93, 0.30, 0.0).normalized()
	var at := middle + way * away
	# 아래쪽 종이에 가리지 않게 조금 위에 놓는다
	_start_shot(Transform3D(Basis(), at).looking_at(middle - Vector3(0, away * 0.10, 0), Vector3.UP), 40.0)


## 태양 자리로 가서 앞을 본다. 흩어져 있던 별이 낯익은 모양으로 겹친다.
func show_home() -> void:
	mode = "home"
	for node: MeshInstance3D in _sights:
		node.create_tween().tween_method(func(alpha: float) -> void: node.paint.set_shader_parameter("color", Color(Ui.PAPER_EDGE, alpha)), 0.34, 0.0, 1.2)
	_sun_ball.visible = false
	var low := Vector2.INF
	var high := -Vector2.INF
	for star: Dictionary in stars:
		var way: Vector3 = (star["spot"] as Vector3) - _sun
		low = low.min(Vector2(way.x, way.y) / -way.z)
		high = high.max(Vector2(way.x, way.y) / -way.z)
	var middle := (low + high) * 0.5
	var half := maxf((high.y - low.y) * 0.5 / 0.50, (high.x - low.x) * 0.5 / 1.778 / 0.72)
	var look := Vector3(middle.x, middle.y - half * 0.27, -1.0).normalized()
	_start_shot(Transform3D(Basis(), _sun).looking_at(_sun + look, Vector3.UP), clampf(rad_to_deg(atan(half)) * 2.0, 6.0, 88.0))


func _glide(delta: float) -> void:
	if _shot < 1.0:
		_shot = minf(_shot + delta / (1.6 if Settings.value("calm") else 3.4), 1.0)
		var t := _shot * _shot * (3.0 - 2.0 * _shot)
		camera.transform = _shot_from.interpolate_with(_shot_to, t)
		camera.fov = lerpf(_fov_from, _fov_to, t)
		if mode == "home" and _shot > 0.72 and not _skies[1].visible:
			_skies[0].visible = false
			_skies[1].visible = true
	ship.visible = mode == "side" and _shot < 0.5


func settled() -> bool:
	return mode != "fly" and _shot >= 1.0


## 화면에 붙일 이름표 [{words, at}]
func tags() -> Array:
	var out: Array = []
	if mode == "fly":
		var next: Dictionary = stars[order[leg]]
		if part < 0.80:
			_tag(out, Trips.title(next), next["spot"], next["size"])
	elif mode == "side" and settled():
		var near: Dictionary = stars[0]
		var far: Dictionary = stars[0]
		for star: Dictionary in stars:
			near = star if star["far"] < near["far"] else near
			far = star if star["far"] > far["far"] else far
		_tag(out, Say.t("태양"), _sun, 0.0)
		_tag(out, "%s, %s" % [Trips.title(near), Trips.far_words(near["far"])], near["spot"], near["size"])
		_tag(out, "%s, %s" % [Trips.title(far), Trips.far_words(far["far"])], far["spot"], far["size"])
	return out


## 이름은 별의 오른쪽 위 가장자리에 붙인다.
func _tag(out: Array, words: String, spot: Vector3, size_: float) -> void:
	if not camera.is_position_behind(spot):
		out.append({"words": words, "at": camera.unproject_position(spot + (camera.basis.x + camera.basis.y) * size_ * 0.72)})


## 가장 가까운 별과 가장 먼 별
func ends() -> Array:
	var sorted := stars.duplicate()
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["far"] < b["far"])
	return [sorted[0], sorted[-1]]
