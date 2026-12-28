extends Node3D
## 한 식구(별과 그 둘레의 행성·달)를 그린다. 천체가 있는 방향은 그날의 진짜 방향이고, 거리와 크기는 보기 쉽게 줄인다.
## 거리는 제곱근으로(먼 것일수록 많이), 크기는 0.4제곱으로 줄인다. 달은 부모 곁에 안쪽부터 차례로 둔다.
## 블랙홀 식구는 빛이 휘는 하늘 한 장(blackhole.gdshader)으로 그린다. 그때 길이 1은 슈바르츠실트 반지름이다.

const SpaceScale := preload("res://scenes/space/space_scale.gd")
const BodyStyle := preload("res://scenes/space/body_style.gd")
const StarField := preload("res://scenes/common/star_field.gd")
const Cosmos := preload("res://src/catalog/cosmos.gd")
const Ribbon := preload("res://scenes/cosmos/ribbon.gd")
const Dots := preload("res://scenes/cosmos/dots.gd")
const Finish := preload("res://src/ui/finish.gd")
const NoiseTable := preload("res://scenes/common/noise_table.gd")
const Looks := preload("res://scenes/surface/world_looks.gd")
const DomeShader := preload("res://scenes/common/shaders/dome.gdshader")
const GalaxyShader := preload("res://scenes/common/shaders/galaxy.gdshader")
const HoleShader := preload("res://scenes/cosmos/shaders/blackhole.gdshader")
const BeamShader := preload("res://scenes/cosmos/shaders/beam.gdshader")

const SKY := 5200.0
const LINE := Color(0.80, 0.89, 0.96, 0.10)   ## 밝기는 빛의 양으로 섞이므로 눈에는 훨씬 진하게 보인다
## 식구마다 가장 먼 궤도를 놓을 거리(화면 단위)
const REACH := {"proxima": 34.0, "trappist1": 66.0, "kepler16": 58.0, "psr1257": 46.0, "gaiabh1": 30.0,
		"sirius": 56.0, "tauceti": 30.0, "altair": 36.0, "vega": 40.0, "pleiades": 56.0, "polaris": 90.0, "betelgeuse": 190.0}
## 블랙홀마다 다른 모습. 짝별·별떼·제트의 자리는 그림이다.
const HOLES := {
	"gaiabh1": {"disc": 0.0, "star_at": Vector3(21, 3.5, -15), "star_size": 3.6, "temperature": 5850.0, "crowd": 1.0, "band": 1.0},
	"cygx1": {"disc": 1.0, "star_at": Vector3(16.5, 0.0, -12.5), "star_size": 7.2, "temperature": 30000.0, "stream": 1.0, "crowd": 1.2, "band": 1.3,
			"hot": "#fff3e0", "cool": "#e0562a"},
	"sgra": {"disc": 0.72, "outer": 7.0, "crowd": 3.4, "band": 2.6, "band_color": "#8a6a48", "hot": "#ffdca0", "cool": "#c4481c"},
	"m87": {"disc": 1.0, "outer": 10.5, "jet": 1.0, "crowd": 0.8, "band": 0.7, "band_color": "#6d5a44", "hot": "#ffe2ae", "cool": "#c93f18", "reach": 20.0},
}

var root_id := ""
var kind := "star"
var reach := 100.0             ## 한눈에 볼 때의 반지름
var bodies: Dictionary = {}    ## id → {node(그 자리), ball, radius, parent, kind, apart(부모에게서 떨어진 거리; 달만)}
var marks: Dictionary = {}     ## 천체가 아닌 표시(보이저 1호) id → 자리
var _catalog: RefCounted
var _ephemeris: RefCounted
var _unit := 40.0
var _sky: Node3D
var _spinners: Array = []      ## [{node, axis, speed}]
var _ball: SphereMesh
var _hole: ShaderMaterial
var _moon_lines: Dictionary = {}   ## 부모 id → 달길 선들
var _swarm: Array = []         ## 궁수자리 A* 둘레를 도는 별들 [{node, path, at, speed}]
var _time := 0.0


func build(root: String, catalog: RefCounted, ephemeris: RefCounted, jd: float) -> void:
	root_id = root
	_catalog = catalog
	_ephemeris = ephemeris
	kind = str(catalog.get_body(root)["kind"])
	_ball = SphereMesh.new()
	_ball.radius = 1.0
	_ball.height = 2.0
	_ball.radial_segments = 56
	_ball.rings = 28
	_measure()
	_build_sky()
	match kind:
		"blackhole":
			_build_hole()
		"galaxy":
			_build_library()
		_:
			_build_family()
	set_time(jd)


## 지금 화면에 그린 반지름(부풀린 만큼까지)
func radius_of(id: String) -> float:
	if not bodies.has(id):
		return 0.0
	var body: Dictionary = bodies[id]
	var grown: float = body.get("grow", 1.0)
	if bodies.has(body["parent"]) and body.has("apart"):
		grown = bodies[body["parent"]].get("grow", 1.0)
	return float(body["radius"]) * grown


func own_radius(id: String) -> float:
	return float(bodies[id]["radius"]) if bodies.has(id) else 1.0


## 달 식구가 부모에게서 가장 멀리 떨어진 거리. 달이 없으면 0.
func family_width(id: String) -> float:
	return bodies[id].get("family", 0.0) if bodies.has(id) else 0.0


## 멀리서 봐도 점으로 사라지지 않게, 화면에서 작아지면 그만큼 부풀려 그린다(크기 순서는 지킨다).
func swell(camera: Camera3D, high: float) -> void:
	var per := 2.0 * tan(deg_to_rad(camera.fov) * 0.5) / high
	for id: String in bodies:
		var body: Dictionary = bodies[id]
		if body["ball"] == null or body.has("apart"):
			continue
		var node: Node3D = body["node"]
		var radius: float = body["radius"]
		var least := minf(7.0 + 4.2 * radius, 27.0)
		var unit := camera.global_position.distance_to(node.global_position) * per   # 화면의 1픽셀이 여기서는 얼마인지
		body["grow"] = maxf(1.0, least * unit / radius)
		node.scale = Vector3.ONE * float(body["grow"])
		# 달길은 식구가 넉넉히 크게 보일 때만 긋는다
		var seen := smoothstep(46.0, 120.0, family_width(id) * float(body["grow"]) / unit) if _moon_lines.has(id) else 0.0
		for line: MeshInstance3D in _moon_lines.get(id, []):
			line.visible = seen > 0.02
			line.paint.set_shader_parameter("color", Color(LINE, LINE.a * 0.8 * seen))


func spot(id: String) -> Vector3:
	if bodies.has(id):
		return (bodies[id]["node"] as Node3D).global_position
	return marks.get(id, Vector3.ZERO)


## 햇빛이 오는 곳
func sun_at() -> Vector3:
	match kind:
		"galaxy":
			return Vector3(-70, 34, 46)
		"blackhole":
			var hole: Dictionary = HOLES[root_id]
			return hole.get("star_at", Vector3(-6, 14, 10))
	return Vector3.ZERO


# ───────────────────────── 자리 ─────────────────────────

func _measure() -> void:
	var far := 0.0
	for id: String in _catalog.system_bodies(root_id):
		var body: Dictionary = _catalog.get_body(id)
		if body.get("parent_id") == root_id and body.get("orbit_radius_km") != null:
			far = maxf(far, float(body["orbit_radius_km"]) / _ephemeris.au_km())
	if root_id == "sol":
		_unit = SpaceScale.ORBIT_UNIT
		reach = _unit * sqrt(31.0)
	elif far > 0.0 and kind != "blackhole":
		reach = float(REACH.get(root_id, 60.0))
		_unit = reach / sqrt(far)
	else:
		reach = 22.0


func _size_of(body: Dictionary) -> float:
	if body["kind"] == "pulsar":
		return 1.0
	if body["kind"] == "imagined":
		return 0.62 if body["id"] == "kepler16.moon" else 1.5
	return SpaceScale.body_radius(body.get("radius_km"))


func set_time(jd: float) -> void:
	for id: String in bodies:
		var body: Dictionary = bodies[id]
		if body["parent"] == "":
			continue
		var node: Node3D = body["node"]
		if body.has("apart"):
			node.position = _way_from_parent(id, jd) * float(body["apart"])
		else:
			node.position = _compress(_ephemeris.position_km(id, jd))


func _way_from_parent(id: String, jd: float) -> Vector3:
	var way := SpaceScale.to_world(_ephemeris.relative_position_km(id, jd))
	return way.normalized() if way.length() > 1.0 else Vector3.RIGHT


func _compress(km: PackedFloat64Array) -> Vector3:
	if km.size() < 3:
		return Vector3.ZERO
	var distance := sqrt(km[0] * km[0] + km[1] * km[1] + km[2] * km[2])
	if distance < 1.0:
		return Vector3.ZERO
	var scale_: float = _unit * sqrt(distance / _ephemeris.au_km()) / distance
	return Vector3(km[0] * scale_, km[2] * scale_, -km[1] * scale_)


# ───────────────────────── 별과 행성 ─────────────────────────

func _build_family() -> void:
	_add_star(root_id)
	var children: Array = _catalog.system_bodies(root_id).filter(func(id: String) -> bool: return _catalog.get_body(id).get("parent_id") == root_id)
	for id: String in children:
		if _catalog.get_body(id)["kind"] == "star":
			_add_star(id)
		else:
			_add_planet(id, self)
		_add_orbit(id)
		_add_moons(id)
	if root_id == "sol":
		_add_belt(2.15, 3.3, 1500, 0.10, Color("#a99a86"))
		_add_belt(37.0, 48.0, 2200, 0.13, Color("#8ba3b8"))
		# JPL Horizons, 2027-01-01 의 해 중심 황도 좌표(km)
		marks["voyager1"] = _compress(PackedFloat64Array([-4.827969e9, -2.057686e10, 1.488762e10]))


func _add_star(id: String) -> void:
	var body: Dictionary = _catalog.get_body(id)
	var node := Node3D.new()
	node.name = id.validate_node_name()
	add_child(node)
	var size := _size_of(body)
	var temperature: float = float(body["temperature_k"]) if body.get("temperature_k") != null else (5772.0 if body["kind"] == "star" else 40000.0)
	var ball := MeshInstance3D.new()
	ball.mesh = _ball
	ball.scale = Vector3.ONE * size
	ball.material_override = BodyStyle.sun_material(temperature)
	var village := id + ".isle"
	if _catalog.has_body(village) and Looks.of(village)["sun"].has("face"):
		# 정거장에서 올려다본 얼굴 그대로: 납작한 별, 거품이 이는 별, 얼룩진 별
		var setting: Dictionary = Looks.of(village)["sun"]
		var paint := BodyStyle.face_material(setting)
		paint.set_shader_parameter("energy", float(setting["face"].get("energy", 1.2)) * 1.25)
		ball.material_override = paint
		ball.scale.y *= float(setting["face"].get("flat", 1.0))
		ball.rotation.z = deg_to_rad(float(setting["face"].get("tilt", 0.0)))
	node.add_child(ball)
	var color := BodyStyle.star_color(temperature)
	node.add_child(BodyStyle.glow_quad(size * 7.0, color, 0.62, 3.0))
	node.add_child(BodyStyle.glow_quad(size * 3.4, color.lerp(Color.WHITE, 0.3), 0.75, 1.6))
	bodies[id] = {"node": node, "ball": ball, "radius": size, "parent": "" if id == root_id else str(body["parent_id"]), "kind": body["kind"]}
	if body["kind"] == "pulsar":
		_add_beams(node, size)


## 등대별의 두 빛기둥. 진짜는 1초에 161바퀴를 돌지만, 눈으로 볼 수 있게 아주 천천히 돌린다.
func _add_beams(node: Node3D, size: float) -> void:
	var spin := Node3D.new()
	node.add_child(spin)
	spin.rotation = Vector3(0.24, 0, 0.12)
	var tilt := Node3D.new()
	tilt.rotation = Vector3(0, 0, deg_to_rad(62))
	spin.add_child(tilt)
	var paint := ShaderMaterial.new()
	paint.shader = BeamShader
	paint.set_shader_parameter("strength", 1.5)
	for side: float in [1.0, -1.0]:
		var cone := CylinderMesh.new()
		cone.top_radius = 3.4
		cone.bottom_radius = 0.10
		cone.height = 30.0
		cone.radial_segments = 40
		cone.cap_top = false
		cone.cap_bottom = false
		var beam := MeshInstance3D.new()
		beam.mesh = cone
		beam.material_override = paint
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.position = Vector3(0, side * (15.0 + size * 0.9), 0)
		beam.rotation.x = 0.0 if side > 0.0 else PI
		tilt.add_child(beam)
	_spinners.append({"node": spin, "speed": 1.9})


func _add_planet(id: String, parent: Node3D) -> Node3D:
	var body: Dictionary = _catalog.get_body(id)
	var size := _size_of(body)
	var look: Dictionary = BodyStyle.style(id)
	var node := Node3D.new()
	node.name = id.validate_node_name()
	parent.add_child(node)
	var lean := Node3D.new()
	lean.rotation = Vector3(0.10, 0.0, deg_to_rad(float(look.get("tilt", 0.0))))
	node.add_child(lean)
	var ball := MeshInstance3D.new()
	ball.mesh = _ball
	ball.scale = Vector3.ONE * size
	var paint: ShaderMaterial = BodyStyle.planet_material(id)
	paint.set_shader_parameter("sun_position", sun_at())
	ball.material_override = paint
	lean.add_child(ball)
	if look.has("ring"):
		# 토성 고리: 안쪽 가장자리와 바깥 가장자리의 비를 실제대로(약 0.55)
		var plane := PlaneMesh.new()
		plane.size = Vector2.ONE * size * 2.0 * 2.27
		var ring := MeshInstance3D.new()
		ring.mesh = plane
		ring.material_override = BodyStyle.ring_material(Color(str(look["ring"])))
		lean.add_child(ring)
	bodies[id] = {"node": node, "ball": ball, "radius": size, "parent": str(body.get("parent_id", "")), "kind": body["kind"], "tilt": lean}
	return node


## 달은 안쪽부터 한 칸씩 띄워 둔다(방향만 진짜).
func _add_moons(parent_id: String) -> void:
	var moons: Array = _catalog.system_bodies(root_id).filter(func(id: String) -> bool: return _catalog.get_body(id).get("parent_id") == parent_id)
	moons.sort_custom(func(a: String, b: String) -> bool: return float(_catalog.get_body(a)["orbit_radius_km"]) < float(_catalog.get_body(b)["orbit_radius_km"]))
	var parent: Dictionary = bodies[parent_id]
	var apart: float = float(parent["radius"]) * (2.55 if BodyStyle.style(parent_id).has("ring") else 1.5) + 0.75
	for id: String in moons:
		var node := _add_planet(id, parent["node"])
		var size: float = bodies[id]["radius"]
		apart += size
		bodies[id]["apart"] = apart
		var turns := PackedVector3Array()
		for point: PackedFloat64Array in _ephemeris.orbit_points_km(id, 2461406.5, 96):
			turns.append(SpaceScale.to_world(point).normalized() * apart)
		var line: MeshInstance3D = Ribbon.new().setup(LINE, 1.2)
		line.draw_line(turns, true)
		(parent["node"] as Node3D).add_child(line)
		if not _moon_lines.has(parent_id):
			_moon_lines[parent_id] = []
		_moon_lines[parent_id].append(line)
		node.name = id.validate_node_name()
		parent["family"] = apart + size
		apart += size + 0.45


func _add_orbit(id: String) -> void:
	var turns := PackedVector3Array()
	for point: PackedFloat64Array in _ephemeris.orbit_points_km(id, 2461406.5, 240):
		turns.append(_compress(point))
	if turns.is_empty():
		return
	var line: MeshInstance3D = Ribbon.new().setup(LINE, 1.4)
	line.draw_line(turns, true)
	line.name = "Orbit"
	add_child(line)


## 소행성대·카이퍼대: 있는 자리만 알려 주는 꾸밈 점.
func _add_belt(from: float, to: float, count: int, thick: float, color: Color) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = int(from * 100.0)
	var values := PackedFloat32Array()
	for _index: int in range(count):
		var far := _unit * sqrt(random.randf_range(from, to))
		var turn := random.randf() * TAU
		values.append_array([cos(turn) * far, random.randfn(0.0, thick * 0.5) * far, sin(turn) * far, pow(random.randf(), 3.0)])
	var belt: MultiMeshInstance3D = Dots.new().setup(values, {"color": color, "sizes": Vector2(2.4, 4.6), "strength": 0.55, "fade": Vector2(9000, 9001)})
	add_child(belt)


# ───────────────────────── 하늘 ─────────────────────────

func _build_sky() -> void:
	_sky = Node3D.new()
	_sky.name = "Sky"
	add_child(_sky)
	if kind == "blackhole":
		return
	var turn := galactic_turn()
	var dome := _shell(DomeShader, -120)
	var paint: ShaderMaterial = dome.material_override
	for name_: String in ["zenith", "horizon", "below"]:
		paint.set_shader_parameter(name_, Color("#04070f"))
	paint.set_shader_parameter("band_axis", turn * Vector3(0, 0, 1))
	paint.set_shader_parameter("band_center", turn * Vector3(1, 0, 0))
	paint.set_shader_parameter("dust", 0.8)
	if kind == "galaxy":
		paint.set_shader_parameter("band", 0.0)
		paint.set_shader_parameter("dust", 2.2)
		return
	var here := Vector3.ZERO
	if root_id != "sol":
		here = Cosmos.from_ecliptic(_ephemeris.star_position_ly(root_id))
	_sky.add_child(StarField.create(here, turn, SKY * 0.96, {"faint": 6.2, "gain": 0.9}))


func _shell(shader: Shader, order: int) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = SKY
	mesh.height = SKY * 2.0
	mesh.radial_segments = 48
	mesh.rings = 24
	var node := MeshInstance3D.new()
	node.mesh = mesh
	var paint := ShaderMaterial.new()
	paint.shader = shader
	paint.render_priority = order
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sky.add_child(node)
	return node


## 은하 좌표 → 화면 좌표. 화면은 황도면을 바닥에 눕힌 것이라, 태양계의 별자리가 진짜 자리에 온다.
static func galactic_turn() -> Basis:
	var rows: Array = Cosmos.facts().get("ecliptic_to_galactic", [])
	if rows.size() < 3:
		return Basis.IDENTITY
	var sides: Array = []
	for row: Array in rows:
		sides.append(Vector3(float(row[0]), float(row[2]), -float(row[1])))
	return Basis(sides[0], sides[1], sides[2])


# ───────────────────────── 블랙홀 ─────────────────────────

func _build_hole() -> void:
	var look: Dictionary = HOLES[root_id]
	var dome := _shell(HoleShader, -120)
	_hole = dome.material_override
	NoiseTable.fill(_hole)
	_hole.set_shader_parameter("stride", 2.0 if Finish.handheld() else 1.0)
	for key: String in ["disc", "outer", "jet", "star_at", "star_size", "stream", "crowd", "band", "reach"]:
		if look.has(key):
			_hole.set_shader_parameter(key, look[key])
	for key: String in ["hot", "cool", "band_color"]:
		if look.has(key):
			_hole.set_shader_parameter(key, Color(look[key]))
	if look.has("temperature"):
		_hole.set_shader_parameter("star_color", BodyStyle.star_color(float(look["temperature"])))
	var node := Node3D.new()
	add_child(node)
	bodies[root_id] = {"node": node, "ball": null, "radius": 2.6, "parent": "", "kind": "blackhole"}
	reach = 24.0
	if root_id == "sgra":
		_add_swarm()


## 궁수자리 A* 둘레를 길쭉하게 도는 별들(그림). 진짜 별 S2 는 16년에 한 바퀴를 돈다.
func _add_swarm() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 430
	for number: int in range(9):
		var wide := random.randf_range(15.0, 34.0)
		var round_ := random.randf_range(0.42, 0.88)
		var lean := Basis.from_euler(Vector3(random.randf_range(-0.9, 0.9), random.randf() * TAU, random.randf_range(-0.9, 0.9)))
		var focus := wide * round_
		var path := PackedVector3Array()
		for step: int in range(160):
			var turn := TAU * step / 160.0
			path.append(lean * Vector3(cos(turn) * wide - focus, 0, sin(turn) * wide * sqrt(1.0 - round_ * round_)))
		var line: MeshInstance3D = Ribbon.new().setup(Color(0.95, 0.85, 0.7, 0.045), 1.2)
		line.draw_line(path, true)
		add_child(line)
		var star := BodyStyle.glow_quad(1.9, Color("#cfe0ff") if number % 3 else Color("#ffd9a0"), 1.6, 2.2)
		add_child(star)
		_swarm.append({"node": star, "lean": lean, "wide": wide, "round": round_, "at": random.randf() * TAU, "speed": 26.0 / pow(wide, 1.5)})


func _move_swarm(delta: float) -> void:
	for star: Dictionary in _swarm:
		star["at"] = fposmod(star["at"] + delta * star["speed"], TAU)
		# 케플러 식: 가까울 때 빠르다
		var lean: Basis = star["lean"]
		var round_: float = star["round"]
		var turn: float = star["at"]
		for _pass: int in range(5):
			turn -= (turn - round_ * sin(turn) - star["at"]) / (1.0 - round_ * cos(turn))
		var wide: float = star["wide"]
		(star["node"] as Node3D).position = lean * Vector3((cos(turn) - round_) * wide, 0, sin(turn) * wide * sqrt(1.0 - round_ * round_))


# ───────────────────────── 맨뒷장 ─────────────────────────

## 안드로메다 은하 가장자리의 상상 속 별. 뒤로 은하 전체가 펼쳐진다.
func _build_library() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(5200, 5200)
	var disc := MeshInstance3D.new()
	disc.mesh = plane
	var paint := ShaderMaterial.new()
	paint.shader = GalaxyShader
	paint.set_shader_parameter("strength", 0.85)
	paint.render_priority = -110
	disc.material_override = paint
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	disc.position = Vector3(-300, -900, -2300)
	disc.rotation = Vector3(0.62, 0.3, 0.34)
	_sky.add_child(disc)
	var node := Node3D.new()
	add_child(node)
	bodies[root_id] = {"node": node, "ball": null, "radius": 1.5, "parent": "", "kind": "galaxy"}
	_add_planet("andromeda.library", self)
	bodies["andromeda.library"]["parent"] = ""
	reach = 16.0


func _process(delta: float) -> void:
	_time += delta
	for spinner: Dictionary in _spinners:
		(spinner["node"] as Node3D).rotate_y(delta * float(spinner["speed"]))
	_move_swarm(delta)


## 하늘은 늘 카메라를 따라다닌다.
func follow(camera: Camera3D) -> void:
	_sky.global_position = camera.global_position
