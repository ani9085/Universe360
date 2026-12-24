extends Node3D
## 꼬마 행성 표면·기지 화면.
## 512 m × 512 m 착륙 구역(평면 격자)을 작은 공 모양 행성에 둥글게 입혀 보여 주고,
## 꼬마 우주비행사가 그 위를 걸어 다니며 기지를 짓는다. 원주민과 개척자 캐릭터가 함께 돌아다닌다.
## 지형·자원 배치는 (천체, seed, 생성기 버전)으로 다시 만들며, 상태에는 저장하지 않는다.
## 상태는 읽기만 하고, 건설·이전·인사·이륙은 모두 세션에 명령을 보내서 한다.

const Schema := preload("res://src/contracts/schema.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Settings := preload("res://src/ui/settings.gd")
const Terrain := preload("res://src/colony/terrain_generator.gd")
const Colony := preload("res://src/colony/colony.gd")
const Models := preload("res://scenes/surface/building_models.gd")
const PlanetMap := preload("res://scenes/surface/planet_projection.gd")
const CuteCharacter := preload("res://scenes/characters/cute_character.gd")
const ShipModel := preload("res://scenes/space/ship_model.gd")
const BodyStyle := preload("res://scenes/space/body_style.gd")
const SkyShader := preload("res://scenes/space/shaders/sky.gdshader")
const Sfx := preload("res://src/ui/sfx.gd")
const ExchangeGame := preload("res://scenes/surface/exchange_game.gd")
const Decor := preload("res://scenes/surface/decor_models.gd")
const Merger := preload("res://scenes/common/mesh_merger.gd")

const RESOLUTION := 128
const SIZE := 512.0
const HALF := 256.0
const CELL := 16.0
const GRID := 32
const RADIUS := PlanetMap.RADIUS
const RINGS := 120
const SECTORS := 240
const WALK_SPEED := 36.0
const PLAYER_SCALE := 1.35
const HELP_TEXT := "W/A/S/D: 걷기  ·  Space: 점프  ·  휠: 확대/축소 (멀리 빼면 행성 전체)  ·  오른쪽 드래그·Q/E: 둘러보기\n시설 버튼 → 땅 클릭: 짓기  ·  오른쪽 클릭: 취소  ·  C: 문명 현황  ·  Esc: 메뉴"
const NOTICE_TEXT := "이 작은 행성은 상상으로 꾸민 놀이터예요 — 실제 지형·크기가 아니고(seed 로 만든 생성 지형), 원주민도 상상 속 친구예요. 건설 구역 512 m × 512 m, 한 칸 16 m."
const LOOKS := {
	"sol.earth.moon": {
		"base": Color(0.6, 0.63, 0.82), "alt": Color(0.8, 0.8, 0.93), "dark": Color(0.38, 0.4, 0.6),
		"haze": 0.0, "horizon": Color(0.1, 0.14, 0.35), "zenith": Color(0.02, 0.03, 0.1),
		"halo": Color(0.6, 0.75, 1.0), "sun_energy": 0.95, "sun_color": Color(1.0, 0.98, 0.94),
		"ambient": Color(0.6, 0.66, 0.9), "ambient_energy": 0.42, "earth": true, "plant": Color(0.55, 0.85, 1.0),
	},
	"sol.mars": {
		"base": Color(0.88, 0.5, 0.36), "alt": Color(0.98, 0.7, 0.46), "dark": Color(0.6, 0.3, 0.27),
		"haze": 0.5, "horizon": Color(0.98, 0.62, 0.48), "zenith": Color(0.35, 0.16, 0.26),
		"halo": Color(1.0, 0.62, 0.42), "sun_energy": 0.9, "sun_color": Color(1.0, 0.93, 0.84),
		"ambient": Color(0.95, 0.72, 0.62), "ambient_energy": 0.42, "earth": false, "plant": Color(1.0, 0.85, 0.4),
	},
	"sol.mercury": {
		"base": Color(0.5, 0.62, 0.72), "alt": Color(0.84, 0.8, 0.68), "dark": Color(0.32, 0.38, 0.5),
		"haze": 0.12, "horizon": Color(0.5, 0.35, 0.2), "zenith": Color(0.03, 0.03, 0.06),
		"halo": Color(1.0, 0.86, 0.62), "sun_energy": 1.05, "sun_color": Color(1.0, 0.95, 0.85),
		"ambient": Color(0.75, 0.74, 0.8), "ambient_energy": 0.4, "earth": false, "plant": Color(0.5, 1.0, 0.95), "sun_size": 2.6,
	},
	"sol.venus": {
		"base": Color(0.95, 0.76, 0.4), "alt": Color(0.98, 0.6, 0.42), "dark": Color(0.72, 0.48, 0.26),
		"haze": 0.8, "horizon": Color(1.0, 0.86, 0.52), "zenith": Color(0.72, 0.5, 0.3),
		"halo": Color(1.0, 0.9, 0.5), "sun_energy": 0.8, "sun_color": Color(1.0, 0.92, 0.75),
		"ambient": Color(1.0, 0.86, 0.6), "ambient_energy": 0.45, "earth": false, "plant": Color(1.0, 0.9, 0.55), "clouds": true,
	},
}

var _session: RefCounted
var _main: Node
var _ui_parent: Control
var _ui: Control
var _state: Dictionary = {}
var _body_id := ""
var _colony_id := ""
var _look: Dictionary = {}

var _camera: Camera3D
var _heights: PackedFloat32Array = PackedFloat32Array()
var _camera_forward := Vector3.FORWARD
var _elevation := 0.66
var _distance := 105.0
var _distance_target := 105.0
var _rotating := false
var _rotate_travel := 0.0

var _player: Node3D
var _player_normal := Vector3.UP
var _player_heading := Vector3.FORWARD
var _natives: Array = []
var _pioneers: Array = []
var _random := RandomNumberGenerator.new()
var _greet_cooldown := 0.0
var _solid: Dictionary = {}
var _treasures: Array = []
var _treasure_label: Label
var _companions: Array = []
var _exchange: Control
var _planet: Dictionary = {}
var _cell_props: Dictionary = {}
var _house_cells: Dictionary = {}
var _cloud_ring: Node3D

var _building_nodes: Dictionary = {}
var _deposit_labels: Dictionary = {}
var _native_labels: Array = []
var _grid: MeshInstance3D
var _blocked: MeshInstance3D
var _hover: MeshInstance3D
var _ghost: Node3D
var _ghost_type := ""
var _hover_cell := Vector2i(-1, -1)
var _rocket: Node3D
var _rocket_tween: Tween
var _departing := false
var _marker: Node3D
var _marker_label: Label
var _marker_cell := Vector2i(-1, -1)
var _marker_text := ""
var _time := 0.0

var _build_type := ""
var _selected_cell := Vector2i(-1, -1)
var _left: VBoxContainer
var _cell_info: Label
var _right: VBoxContainer
var _right_scroll: ScrollContainer
var _label_layer: Control
var _dirty := true
var _cooldown := 0.0
var _report: Dictionary = {}


func setup(session: RefCounted, ui_parent: Control, main: Node) -> void:
	_session = session
	_ui_parent = ui_parent
	_main = main


func _ready() -> void:
	_state = _session.state()
	_body_id = _state["ship"]["body_id"]
	_colony_id = _body_id
	_look = LOOKS.get(_body_id, LOOKS["sol.earth.moon"])
	_planet = _session.balance.planet(_body_id)
	_random.seed = Terrain.hash_string(_body_id) + 17
	_build_environment()
	_build_planet()
	_build_fixtures()
	_build_characters()
	_build_treasures()
	_build_companions()
	_build_ui()
	_sync_buildings()
	_main.toast("%s — %s" % [_planet.get("title", ""), _planet.get("trait", "")], "info")
	_update_camera(1.0)
	_play_landing()


func _exit_tree() -> void:
	if _ui != null and is_instance_valid(_ui):
		_ui.queue_free()
	if _exchange != null and is_instance_valid(_exchange):
		_exchange.queue_free()


func on_state(state: Dictionary) -> void:
	_state = state
	_dirty = true


func prepare_save() -> void:
	pass


func _colony() -> Dictionary:
	return _state["colonies"].get(_colony_id, {})


# ───────────────────────── 장면 구성 ─────────────────────────

func _build_environment() -> void:
	var sky_material := ShaderMaterial.new()
	sky_material.shader = SkyShader
	sky_material.set_shader_parameter("haze", float(_look["haze"]))
	sky_material.set_shader_parameter("horizon_color", _look["horizon"])
	sky_material.set_shader_parameter("zenith_color", _look["zenith"])
	sky_material.set_shader_parameter("star_brightness", 1.15)
	var sky := Sky.new()
	sky.sky_material = sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = _look["ambient"]
	environment.ambient_light_energy = float(_look["ambient_energy"])
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.glow_enabled = true
	environment.glow_intensity = 0.75
	environment.glow_hdr_threshold = 1.1
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52.0, 38.0, 0.0)
	sun.light_energy = float(_look["sun_energy"])
	sun.light_color = _look["sun_color"]
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 700.0
	sun.shadow_blur = 2.0
	add_child(sun)
	var to_sun: Vector3 = sun.global_transform.basis.z
	var disc := BodyStyle.glow_quad(1100.0 * float(_look.get("sun_size", 1.0)), _look["sun_color"], 2.2, 3.4)
	disc.position = to_sun * 5200.0
	add_child(disc)
	add_child(BodyStyle.glow_quad(RADIUS * 3.3, _look["halo"], 0.42, 1.5))
	if _look["earth"]:
		var sphere := SphereMesh.new()
		sphere.radius = 420.0
		sphere.height = 840.0
		var earth := MeshInstance3D.new()
		earth.mesh = sphere
		var material: ShaderMaterial = BodyStyle.planet_material("sol.earth")
		earth.position = Vector3(-0.6, 0.42, -0.68).normalized() * 5200.0
		material.set_shader_parameter("sun_position", earth.position + to_sun * 100000.0)
		material.set_shader_parameter("spin", 0.01)
		earth.material_override = material
		earth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(earth)

	_camera = Camera3D.new()
	_camera.fov = 50.0
	_camera.near = 0.5
	_camera.far = 9000.0
	add_child(_camera)
	_camera.make_current()


func _build_planet() -> void:
	var colony: Dictionary = _colony()
	var seed: int = int(colony.get("seed", 0))
	var version: int = int(colony.get("generator_version", Terrain.GENERATOR_VERSION))
	var raw: PackedInt32Array = Terrain.height_grid(_body_id, seed, version, RESOLUTION)
	var stride := RESOLUTION + 1
	var step := SIZE / RESOLUTION
	_heights.resize(stride * stride)
	for row: int in range(stride):
		for column: int in range(stride):
			var edge := minf(minf(column, RESOLUTION - column), minf(row, RESOLUTION - row)) * step
			var blend := clampf(edge / 28.0, 0.0, 1.0)
			blend = blend * blend * (3.0 - 2.0 * blend)
			_heights[row * stride + column] = raw[row * stride + column] * 0.01 * blend

	var ring_stride := SECTORS + 1
	var positions := PackedVector3Array()
	var flats := PackedVector2Array()
	positions.resize((RINGS + 1) * ring_stride)
	flats.resize(positions.size())
	for ring: int in range(RINGS + 1):
		var reach := PI * RADIUS * ring / RINGS
		for sector: int in range(ring_stride):
			var angle := TAU * sector / SECTORS
			var flat := Vector2(cos(angle), sin(angle)) * reach
			var index := ring * ring_stride + sector
			flats[index] = flat
			positions[index] = PlanetMap.to_sphere(flat.x, flat.y, _height_at(flat.x, flat.y))
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	normals.resize(positions.size())
	colors.resize(positions.size())
	var base: Color = _look["base"]
	var alt: Color = _look["alt"]
	var dark: Color = _look["dark"]
	for ring: int in range(RINGS + 1):
		for sector: int in range(ring_stride):
			var index := ring * ring_stride + sector
			var radial := positions[index].normalized()
			var normal := radial
			if ring > 0 and ring < RINGS:
				var east := positions[ring * ring_stride + (sector + 1) % SECTORS] - positions[ring * ring_stride + (sector + SECTORS - 1) % SECTORS]
				var south := positions[(ring + 1) * ring_stride + sector] - positions[(ring - 1) * ring_stride + sector]
				var crossed := east.cross(south)
				if crossed.length() > 0.0001:
					normal = crossed.normalized()
					if normal.dot(radial) < 0.0:
						normal = -normal
			normals[index] = normal
			var flat := flats[index]
			var patch := 0.5 + 0.5 * sin(flat.x * 0.013 + 1.3) * cos(flat.y * 0.016 - 0.4) + 0.18 * sin(flat.x * 0.045 + flat.y * 0.038)
			var tone := base.lerp(alt, smoothstep(0.5, 0.62, patch))
			var slope := clampf((1.0 - normal.dot(radial)) * 9.0, 0.0, 0.75)
			var depth := clampf(-_height_at(flat.x, flat.y) * 0.09, 0.0, 0.45)
			colors[index] = tone.lerp(dark, maxf(slope, depth))
	var indices := PackedInt32Array()
	for ring: int in range(RINGS):
		for sector: int in range(SECTORS):
			var a := ring * ring_stride + sector
			var b := a + 1
			var c := a + ring_stride
			var d := c + 1
			indices.append_array(PackedInt32Array([a, c, d, a, d, b]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var ground := StandardMaterial3D.new()
	ground.vertex_color_use_as_albedo = true
	ground.vertex_color_is_srgb = true
	ground.roughness = 0.95
	ground.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	ground.cull_mode = BaseMaterial3D.CULL_DISABLED
	var planet := MeshInstance3D.new()
	planet.mesh = mesh
	planet.material_override = ground
	add_child(planet)

	# 격자선(건설할 때만 보인다)과 건설 불가 칸.
	var lines := PackedVector3Array()
	for index: int in range(GRID + 1):
		var fixed := index * CELL - HALF
		for segment: int in range(GRID * 2):
			var from := segment * 0.5 * CELL - HALF
			var to := from + CELL * 0.5
			lines.append_array([_point(from, fixed, 0.7), _point(to, fixed, 0.7), _point(fixed, from, 0.7), _point(fixed, to, 0.7)])
	var grid_material := StandardMaterial3D.new()
	grid_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	grid_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	grid_material.albedo_color = Color(1.0, 1.0, 1.0, 0.42)
	_grid = _primitive(lines, Mesh.PRIMITIVE_LINES, grid_material)
	_grid.visible = false
	add_child(_grid)
	var mask: PackedByteArray = Terrain.buildable_mask(_body_id, seed, version)
	var blocked := PackedVector3Array()
	for cell: int in range(GRID * GRID):
		if mask[cell] == 0:
			blocked.append_array(_cell_quad(cell % GRID, int(cell / GRID), 0.8))
	var blocked_material := StandardMaterial3D.new()
	blocked_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	blocked_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	blocked_material.albedo_color = Color(1.0, 0.3, 0.3, 0.3)
	blocked_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_blocked = _primitive(blocked, Mesh.PRIMITIVE_TRIANGLES, blocked_material)
	_blocked.visible = false
	add_child(_blocked)

	# 꾸밈: 행성마다 다른 풍경. 구역 밖과 급경사 칸에는 큰 소품, 구역 안 빈 칸에는 작은 소품, 원주민 자리에는 집.
	var decor := RandomNumberGenerator.new()
	decor.seed = seed + 99
	var homes: Dictionary = Terrain.native_cells(_body_id, seed, version, _session.balance.native_count(), colony.get("deposits", []))
	var reserved: Dictionary = homes.duplicate()
	for deposit: Dictionary in colony.get("deposits", []):
		reserved[int(deposit["grid_y"]) * GRID + int(deposit["grid_x"])] = true
	var scenery: Array = []
	var placed := 0
	var attempts := 0
	while placed < 150 and attempts < 4000:
		attempts += 1
		var angle := decor.randf() * TAU
		var reach := sqrt(decor.randf()) * PI * RADIUS * 0.97
		var flat := Vector2(cos(angle), sin(angle)) * reach
		var cell := PlanetMap.cell_of(flat)
		if cell.x >= 0 and mask[cell.y * GRID + cell.x] == 1:
			continue
		var prop := Decor.prop(_body_id, decor, dark)
		_place(prop, flat, float(prop.get_meta("lift", 0.0)), decor.randf() * TAU, decor.randf_range(1.7, 2.6))
		add_child(prop)
		scenery.append(prop)
		placed += 1
	for _index: int in range(130):
		var cell_index := decor.randi() % (GRID * GRID)
		var grid_x := cell_index % GRID
		var grid_y := int(cell_index / GRID)
		if mask[cell_index] != 1 or reserved.has(cell_index) or Terrain.is_pad(grid_x, grid_y) or _cell_props.has(cell_index):
			continue
		var small := Decor.small_prop(_body_id, decor, dark)
		_place(small, PlanetMap.cell_center(grid_x, grid_y) + Vector2(decor.randf_range(-4.0, 4.0), decor.randf_range(-4.0, 4.0)),
				0.0, decor.randf() * TAU, decor.randf_range(1.5, 2.1))
		Merger.merge(small)
		for part: Node in small.get_children():
			if part is MeshInstance3D:
				(part as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(small)
		_cell_props[cell_index] = small
	for cell_index: int in homes:
		var home := Decor.house(_body_id, decor)
		_place(home, PlanetMap.cell_center(cell_index % GRID, int(cell_index / GRID)), 0.0, decor.randf() * TAU, 1.45)
		add_child(home)
		scenery.append(home)
		_house_cells[cell_index] = true
	# 움직이지 않는 큰 소품과 집은 한 덩어리로 합쳐 그린다(그리기 호출 수백 번 → 2번).
	var batch := Node3D.new()
	add_child(batch)
	Merger.merge_many(scenery, batch)
	_build_ambience(decor)


## 분위기: 떠다니는 반짝이, 금성의 구름 띠.
func _build_ambience(random: RandomNumberGenerator) -> void:
	var motes := CPUParticles3D.new()
	motes.amount = 170
	motes.lifetime = 8.0
	motes.preprocess = 8.0
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE
	motes.emission_sphere_radius = RADIUS + 15.0
	motes.gravity = Vector3.ZERO
	motes.direction = Vector3.UP
	motes.spread = 180.0
	motes.initial_velocity_min = 0.5
	motes.initial_velocity_max = 2.0
	motes.scale_amount_min = 0.5
	motes.scale_amount_max = 1.5
	var spark := QuadMesh.new()
	spark.size = Vector2(2.4, 2.4)
	spark.material = BodyStyle.glow_material(_look["plant"], 1.2, 2.0)
	motes.mesh = spark
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(motes)
	if _look.get("clouds", false):
		_cloud_ring = Node3D.new()
		add_child(_cloud_ring)
		for _index: int in range(18):
			var puff: Node3D = Decor.cloud(random)
			puff.scale = Vector3.ONE * random.randf_range(1.6, 2.8)
			var direction := Vector3(random.randf_range(-1, 1), random.randf_range(-0.7, 0.9), random.randf_range(-1, 1)).normalized()
			puff.transform = Transform3D(PlanetMap.basis_for(direction).scaled(puff.scale), direction * (RADIUS + random.randf_range(58.0, 96.0)))
			_cloud_ring.add_child(puff)
		Merger.merge(_cloud_ring)


func _build_fixtures() -> void:
	var pad := Models.landing_pad()
	_place(pad, Vector2.ZERO, 0.3)
	add_child(pad)
	_rocket = ShipModel.new()
	_rocket.scale = Vector3.ONE * 15.0
	_rocket.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_rocket.position = Vector3(0, RADIUS + 9.6, 0)
	add_child(_rocket)
	for deposit: Dictionary in _colony().get("deposits", []):
		var node := Models.deposit(deposit["resource"], Terrain.hash_string("%s:%s" % [_body_id, deposit["id"]]))
		_place(node, PlanetMap.cell_center(int(deposit["grid_x"]), int(deposit["grid_y"])), 0.0)
		add_child(node)
	_hover = MeshInstance3D.new()
	_hover.visible = false
	add_child(_hover)
	_marker = Node3D.new()
	var arrow := CylinderMesh.new()
	arrow.top_radius = 2.4
	arrow.bottom_radius = 0.0
	arrow.height = 4.2
	var arrow_material := StandardMaterial3D.new()
	arrow_material.albedo_color = Color(1.0, 0.85, 0.25)
	arrow_material.emission_enabled = true
	arrow_material.emission = Color(1.0, 0.8, 0.2)
	arrow_material.emission_energy_multiplier = 1.6
	var arrow_instance := MeshInstance3D.new()
	arrow_instance.mesh = arrow
	arrow_instance.material_override = arrow_material
	arrow_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arrow_instance.name = "Arrow"
	_marker.add_child(arrow_instance)
	_marker.visible = false
	add_child(_marker)


func _build_characters() -> void:
	_player = CuteCharacter.new()
	_player.call("configure", "astronaut", {"suit": Color(1.0, 0.62, 0.2)})
	_player.scale = Vector3.ONE * PLAYER_SCALE
	add_child(_player)
	# 중력이 약한 행성일수록 높이 뛴다(카탈로그의 표면 중력 값 사용).
	var gravity: Variant = _session.catalog.get_body(_body_id).get("surface_gravity_ms2")
	if gravity != null and float(gravity) > 0.0:
		_player.call("set_jump_scale", sqrt(9.8 / float(gravity)))
	_player_normal = PlanetMap.normal_at(14.0, 20.0)
	_player_heading = Vector3(0.3, 0.0, 1.0)
	_camera_forward = Vector3(-0.35, 0.0, -1.0)
	var colony: Dictionary = _colony()
	if colony.is_empty():
		return
	var spots: Array = Terrain.native_spots(_body_id, int(colony["seed"]), int(colony["generator_version"]),
			_session.balance.native_count(), colony["deposits"])
	var look: Dictionary = CuteCharacter.NATIVE_LOOKS.get(_body_id, CuteCharacter.DEFAULT_LOOK)
	for index: int in range(spots.size()):
		var spot: Vector2i = spots[index]
		var native := CuteCharacter.new()
		native.call("configure", "native", look)
		add_child(native)
		var home := PlanetMap.cell_center(spot.x, spot.y)
		_natives.append({"node": native, "id": index, "home": home, "flat": home, "target": home,
				"wait": _random.randf_range(0.5, 3.0), "facing": Vector2(0, 1)})


# ───────────────────────── UI ─────────────────────────

func _build_ui() -> void:
	_ui = Control.new()
	_ui.name = "SurfaceUI"
	_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_parent.add_child(_ui)
	_label_layer = Control.new()
	_label_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_label_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_label_layer)
	for deposit: Dictionary in _colony().get("deposits", []):
		var tag := _floating_label(Ui.resource_color(deposit["resource"]), 17)
		_deposit_labels[deposit["id"]] = tag
	for native: Dictionary in _natives:
		_native_labels.append(_floating_label(Color(1.0, 0.9, 0.95), 17))
	_marker_label = _floating_label(Ui.WARM, 20)
	_treasure_label = _floating_label(Color(0.7, 1.0, 0.95), 18)

	var left_panel := Ui.panel()
	left_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	left_panel.offset_left = 16
	left_panel.offset_top = 96
	_ui.add_child(left_panel)
	_left = Ui.vbox(6)
	_left.custom_minimum_size.x = 330
	left_panel.add_child(_left)

	var right_panel := Ui.panel()
	right_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	right_panel.offset_top = 96
	right_panel.offset_right = -16
	right_panel.offset_left = -548
	right_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_ui.add_child(right_panel)
	# 내용이 길어지면 화면 밖으로 넘치지 않게 스크롤한다.
	_right_scroll = ScrollContainer.new()
	_right_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_right_scroll.custom_minimum_size.x = 496
	right_panel.add_child(_right_scroll)
	_right = Ui.vbox(6)
	_right.custom_minimum_size.x = 480
	_right_scroll.add_child(_right)

	var help := Ui.panel(Ui.box(Ui.PANEL, 10, 14, Ui.LINE, 10))
	help.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	help.offset_left = 16
	help.offset_bottom = -52
	help.grow_vertical = Control.GROW_DIRECTION_BEGIN
	help.add_child(Ui.label(HELP_TEXT, 17, Ui.TEXT))
	help.visible = Settings.value("show_help")
	_ui.add_child(help)

	var notice := Ui.label(NOTICE_TEXT, 16, Color(0.9, 0.92, 0.97))
	notice.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	notice.offset_top = -40
	notice.offset_bottom = -12
	notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice.add_theme_constant_override("outline_size", 3)
	notice.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	_ui.add_child(notice)
	_rebuild_left()


func _floating_label(color: Color, size: int) -> Label:
	var tag := Ui.label("", size, color)
	tag.add_theme_constant_override("outline_size", 6)
	tag.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	tag.visible = false
	_label_layer.add_child(tag)
	return tag


# ───────────────────────── 매 프레임 ─────────────────────────

func _process(delta: float) -> void:
	_time += delta
	_greet_cooldown = maxf(_greet_cooldown - delta, 0.0)
	_update_player(delta)
	_update_natives(delta)
	_update_pioneers(delta)
	_update_treasures(delta)
	_update_companions(delta)
	_update_camera(delta)
	_animate(delta)
	_update_labels()
	_cooldown -= delta
	if _dirty and _cooldown <= 0.0:
		_dirty = false
		_cooldown = 0.35
		_sync_buildings()
		_rebuild_left()
		_rebuild_right()


func _update_player(delta: float) -> void:
	var walking := false
	if not _main.overlay_open() and not _departing and _exchange == null:
		var steer := Vector2(Input.get_axis("u360_left", "u360_right"), Input.get_axis("u360_back", "u360_forward"))
		var turn := Input.get_axis("u360_up", "u360_down")
		if absf(turn) > 0.0:
			_camera_forward = _camera_forward.rotated(_player_normal, -turn * 1.5 * delta)
		if steer.length() > 0.1:
			var forward := _tangent(_camera_forward, _player_normal)
			var right := forward.cross(_player_normal).normalized()
			var direction := (forward * steer.y + right * steer.x).normalized()
			var stride := WALK_SPEED * delta / RADIUS
			# 건물·자원 더미·로켓은 통과하지 못한다. 막히면 한쪽 방향으로만 미끄러져 본다.
			for attempt: Vector3 in [direction, forward * signf(steer.y), right * signf(steer.x)]:
				if attempt.length() < 0.5:
					continue
				var candidate := (_player_normal + attempt.normalized() * stride).normalized()
				if not _is_blocked(candidate) or _is_blocked(_player_normal):
					_player_normal = candidate
					break
			_player_heading = _tangent(direction, _player_normal)
			walking = true
		if Input.is_action_just_pressed("u360_brake") and not _player.call("is_hopping"):
			_player.call("hop")
			Sfx.play("hop")
	_camera_forward = _tangent(_camera_forward, _player_normal)
	_player_heading = _tangent(_player_heading, _player_normal)
	var flat := PlanetMap.from_sphere(_player_normal)
	_player.global_transform = Transform3D(
			PlanetMap.basis_for(_player_normal, _player_heading).scaled(Vector3.ONE * PLAYER_SCALE),
			_player_normal * (RADIUS + _height_at(flat.x, flat.y)))
	_player.call("set_walking", walking)


func _update_natives(delta: float) -> void:
	var colony: Dictionary = _colony()
	var friends: Array = colony.get("friends", [])
	var player_flat := PlanetMap.from_sphere(_player_normal)
	for native: Dictionary in _natives:
		var node: Node3D = native["node"]
		var flat: Vector2 = native["flat"]
		var to_player: Vector2 = player_flat - flat
		var near := to_player.length()
		var is_friend: bool = native["id"] in friends
		var walking := false
		if near < 30.0:
			native["facing"] = to_player.normalized() if near > 0.5 else native["facing"]
			if near < 15.0 and not node.call("is_hopping"):
				node.call("hop")
			if near < 12.0 and not is_friend and _greet_cooldown <= 0.0 and not _main.overlay_open():
				_greet_cooldown = 1.2
				_session.dispatch({"type": "BEFRIEND", "colony_id": _colony_id, "native_id": native["id"]})
				_state = _session.state()
		else:
			native["wait"] = float(native["wait"]) - delta
			var target: Vector2 = native["target"]
			if float(native["wait"]) <= 0.0 and flat.distance_to(target) < 1.0:
				var roam := Vector2(_random.randf_range(-22.0, 22.0), _random.randf_range(-22.0, 22.0))
				native["target"] = native["home"] + roam
				native["wait"] = _random.randf_range(2.0, 6.0)
			elif flat.distance_to(target) >= 1.0:
				var step: Vector2 = (target - flat).normalized()
				flat += step * 7.0 * delta
				native["flat"] = flat
				native["facing"] = step
				walking = true
		node.call("set_walking", walking)
		node.call("show_heart", is_friend)
		var facing: Vector2 = native["facing"]
		var normal := PlanetMap.normal_at(flat.x, flat.y)
		var ahead := PlanetMap.to_sphere(flat.x + facing.x, flat.y + facing.y) - PlanetMap.to_sphere(flat.x, flat.y)
		node.global_transform = Transform3D(PlanetMap.basis_for(normal, ahead), normal * (RADIUS + _height_at(flat.x, flat.y)))


func _update_pioneers(delta: float) -> void:
	var colony: Dictionary = _colony()
	var wanted: int = mini(colony.get("buildings", []).size(), 8)
	while _pioneers.size() < wanted:
		var pioneer := CuteCharacter.new()
		pioneer.call("configure", "pioneer", {"suit": CuteCharacter.SUIT_COLORS[(_pioneers.size() + 1) % CuteCharacter.SUIT_COLORS.size()]})
		pioneer.scale = Vector3.ONE * 0.85
		add_child(pioneer)
		var start := Vector2(_random.randf_range(-12.0, 12.0), _random.randf_range(-12.0, 12.0))
		_pioneers.append({"node": pioneer, "flat": start, "target": start, "wait": 0.0, "facing": Vector2(0, 1)})
	for pioneer: Dictionary in _pioneers:
		var node: Node3D = pioneer["node"]
		var flat: Vector2 = pioneer["flat"]
		var target: Vector2 = pioneer["target"]
		var walking := false
		if flat.distance_to(target) < 1.5:
			pioneer["wait"] = float(pioneer["wait"]) - delta
			if float(pioneer["wait"]) <= 0.0:
				var buildings: Array = colony.get("buildings", [])
				var goal := Vector2.ZERO
				if not buildings.is_empty() and _random.randf() < 0.8:
					var building: Dictionary = buildings[_random.randi() % buildings.size()]
					goal = PlanetMap.cell_center(int(building["grid_x"]), int(building["grid_y"]))
				var around := Vector2.RIGHT.rotated(_random.randf() * TAU) * _random.randf_range(9.5, 13.0)
				pioneer["target"] = goal + around
				pioneer["wait"] = _random.randf_range(1.5, 4.5)
		else:
			var step: Vector2 = (target - flat).normalized()
			flat += step * 11.0 * delta
			pioneer["flat"] = flat
			pioneer["facing"] = step
			walking = true
		node.call("set_walking", walking)
		var facing: Vector2 = pioneer["facing"]
		var normal := PlanetMap.normal_at(flat.x, flat.y)
		var ahead := PlanetMap.to_sphere(flat.x + facing.x, flat.y + facing.y) - PlanetMap.to_sphere(flat.x, flat.y)
		node.global_transform = Transform3D(PlanetMap.basis_for(normal, ahead).scaled(Vector3.ONE * 0.85),
				normal * (RADIUS + _height_at(flat.x, flat.y)))


func _update_camera(delta: float) -> void:
	_distance = lerpf(_distance, _distance_target, 1.0 - exp(-8.0 * delta))
	var up := _player_normal
	var forward := _tangent(_camera_forward, up)
	var target := _player.global_position + up * 5.0 if _player != null else up * RADIUS
	# 멀리 빼면 행성 중심 쪽을 바라봐서 행성 전체가 보인다.
	var wide := smoothstep(260.0, 620.0, _distance)
	target = target.lerp(Vector3.ZERO, wide)
	var eye := _player_normal * (RADIUS + 5.0) + (-forward * cos(_elevation) + up * sin(_elevation)) * _distance
	_camera.look_at_from_position(eye, target, up)


func _animate(delta: float) -> void:
	for building_id: String in _building_nodes:
		var node: Node3D = _building_nodes[building_id]
		if not node.get_meta("running", false):
			continue
		for spinner: Array in node.get_meta("spinners", []):
			var part: Node3D = spinner[0]
			part.rotate_object_local(spinner[1], float(spinner[2]) * delta)
	if _cloud_ring != null:
		_cloud_ring.rotate_y(delta * 0.025)
	if _marker.visible:
		var flat := PlanetMap.cell_center(_marker_cell.x, _marker_cell.y)
		var normal := PlanetMap.normal_at(flat.x, flat.y)
		_marker.global_transform = Transform3D(PlanetMap.basis_for(normal),
				normal * (RADIUS + _height_at(flat.x, flat.y) + 19.0 + sin(_time * 4.0) * 1.6))
		_marker.rotate_object_local(Vector3.UP, _time * 2.0)


func _update_labels() -> void:
	var colony: Dictionary = _colony()
	var camera_position := _camera.global_position
	for deposit: Dictionary in colony.get("deposits", []):
		var tag: Label = _deposit_labels.get(deposit["id"])
		if tag == null:
			continue
		var flat := PlanetMap.cell_center(int(deposit["grid_x"]), int(deposit["grid_y"]))
		tag.text = "%s %d" % [Schema.resource_name(deposit["resource"]), int(deposit["remaining"])]
		_position_label(tag, PlanetMap.to_sphere(flat.x, flat.y, 10.0), camera_position, _distance < 330.0)
	var friends: Array = colony.get("friends", [])
	var native_name: String = _session.balance.native_name(_body_id)
	for index: int in range(_natives.size()):
		var native: Dictionary = _natives[index]
		var tag: Label = _native_labels[index]
		var flat: Vector2 = native["flat"]
		tag.text = "%s ♥" % native_name if native["id"] in friends else "%s — 다가가서 인사해요" % native_name
		_position_label(tag, PlanetMap.to_sphere(flat.x, flat.y, 9.5), camera_position, _distance < 260.0)
	if _marker.visible:
		var flat := PlanetMap.cell_center(_marker_cell.x, _marker_cell.y)
		var player_flat := PlanetMap.from_sphere(_player_normal)
		_marker_label.text = "%s  %d m" % [_marker_text, int(player_flat.distance_to(flat))]
		_position_label(_marker_label, PlanetMap.to_sphere(flat.x, flat.y, 26.0), camera_position, true)
	else:
		_marker_label.visible = false


## 그 자리에 건물·자원 더미·로켓이 있어 걸어 들어갈 수 없는지.
func _is_blocked(normal: Vector3) -> bool:
	var flat := PlanetMap.from_sphere(normal)
	if flat.length() < 6.5:
		return true
	var cell := PlanetMap.cell_of(flat)
	if cell.x < 0:
		return false
	var key := cell.y * GRID + cell.x
	if not _solid.has(key):
		return false
	var center := PlanetMap.cell_center(cell.x, cell.y)
	return maxf(absf(flat.x - center.x), absf(flat.y - center.y)) < float(_solid[key])


## 3D 위치 위에 글자를 띄운다. 행성 뒤편이면 숨긴다.
func _position_label(tag: Label, world: Vector3, camera_position: Vector3, allowed: bool) -> void:
	var facing := world.normalized().dot((camera_position - world).normalized())
	if not allowed or facing < 0.05 or _camera.is_position_behind(world):
		tag.visible = false
		return
	tag.visible = true
	var screen: Vector2 = _camera.unproject_position(world)
	tag.position = screen - Vector2(tag.size.x * 0.5, tag.size.y)


# ───────────────────────── 상태 → 화면 ─────────────────────────

func _sync_buildings() -> void:
	var colony: Dictionary = _colony()
	if colony.is_empty():
		return
	_report = _session.colony.evaluate(_state, _colony_id)
	_solid.clear()
	for deposit: Dictionary in colony["deposits"]:
		_solid[int(deposit["grid_y"]) * GRID + int(deposit["grid_x"])] = 5.0
	for home: int in _house_cells:
		_solid[home] = 6.0
	for building: Dictionary in colony["buildings"]:
		var key: int = int(building["grid_y"]) * GRID + int(building["grid_x"])
		_solid[key] = 7.2
		if _cell_props.has(key):
			_cell_props[key].queue_free()
			_cell_props.erase(key)
	var present := {}
	for building: Dictionary in colony["buildings"]:
		var building_id: String = building["id"]
		present[building_id] = true
		if not _building_nodes.has(building_id):
			var node := Models.create(building["type"])
			add_child(node)
			_place(node, PlanetMap.cell_center(int(building["grid_x"]), int(building["grid_y"])), 0.0)
			var full := node.scale
			node.scale = full * 0.05
			node.create_tween().tween_property(node, "scale", full, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			_building_nodes[building_id] = node
		var reason: String = _report["statuses"].get(building_id, "")
		var kind := "running"
		if reason in ["RESERVE", "STOCKED"]:
			kind = "waiting"
		elif not reason.is_empty():
			kind = "stopped"
		if _building_nodes[building_id].get_meta("status_kind", "") != kind:
			Models.set_status(_building_nodes[building_id], kind)
			_building_nodes[building_id].set_meta("status_kind", kind)
	for building_id: String in _building_nodes.keys():
		if not present.has(building_id):
			_building_nodes[building_id].queue_free()
			_building_nodes.erase(building_id)
	var advice: Array = _session.advisor.recommend(_state, _colony_id)
	if advice.is_empty():
		_marker.visible = false
	else:
		_marker.visible = true
		_marker_cell = Vector2i(int(advice[0]["grid_x"]), int(advice[0]["grid_y"]))
		_marker_text = "여기에 %s" % advice[0]["name"]


func _rebuild_left() -> void:
	Ui.clear(_left)
	var colony: Dictionary = _colony()
	_left.add_child(Ui.label("짓기", 26, Color.WHITE))
	_left.add_child(Ui.label("시설을 고르고 땅을 눌러요. 재료는 기지 창고에서 써요.", 15, Ui.DIM))
	var unlocked: Array = _session.unlocked()
	for type: String in _session.balance.build_menu():
		var definition: Dictionary = _session.balance.building(type)
		var required: String = _session.balance.required_upgrade(type)
		var locked: bool = not required.is_empty() and required not in unlocked
		var shortage: Dictionary = _session.colony.cost_shortage(colony, type) if not colony.is_empty() else {}
		var power: int = int(definition.get("power", 0))
		var power_text := "전기 %+d" % power if power != 0 else "전기 0"
		var chosen := type
		var entry := Ui.button("", func() -> void: _choose_build(chosen), 17)
		entry.alignment = HORIZONTAL_ALIGNMENT_LEFT
		entry.text = "%s   %s\n%s  ·  %s" % [definition["name"], definition.get("summary", ""),
				Colony.format_cost(definition.get("cost", {})), power_text]
		entry.custom_minimum_size.x = 330
		if locked:
			var upgrade: Dictionary = _session.balance.upgrade(required)
			entry.disabled = true
			entry.text = "[잠김] %s\n연구 %d '%s' 에서 열려요" % [definition["name"], int(upgrade.get("research", 0)), upgrade.get("name", "")]
		elif not shortage.is_empty():
			entry.add_theme_color_override("font_color", Ui.DIM)
			entry.tooltip_text = "기지 재료가 모자라요: %s" % Colony.format_cost(shortage)
		if type == _build_type:
			entry.add_theme_stylebox_override("normal", Ui.box(Ui.BUTTON_PRESSED, 10, 12, Ui.ACCENT, 8))
			entry.add_theme_color_override("font_color", Color.WHITE)
		_left.add_child(entry)
	if not _build_type.is_empty():
		_left.add_child(Ui.button("짓기 그만 (오른쪽 클릭)", func() -> void: _choose_build(""), 17))
	_left.add_child(Ui.separator())
	_cell_info = Ui.paragraph(_cell_text(), 16, Ui.TEXT, 330)
	_left.add_child(_cell_info)


func _rebuild_right() -> void:
	Ui.clear(_right)
	var colony: Dictionary = _colony()
	if colony.is_empty() or _report.is_empty():
		return
	var ship: Dictionary = _state["ship"]
	var header := Ui.hbox(12)
	header.add_child(Ui.label(_session.colony.colony_name(_colony_id), 26, Color.WHITE))
	header.add_child(Ui.label(str(_report["stage_name"]), 18, Ui.WARM))
	_right.add_child(header)

	var used: int = int(_report["used"])
	var capacity: int = int(_report["capacity"])
	_right.add_child(Ui.label("창고  %d / %d" % [used, capacity], 18, Ui.BAD if used >= capacity else Ui.TEXT))
	_right.add_child(Ui.bar(float(capacity), float(used), Ui.BAD if used >= capacity else Ui.WARM, 9.0))
	var power_ok: bool = int(_report["power_supply"]) >= int(_report["power_demand"])
	_right.add_child(Ui.label("전기  쓰는 중 %d / 만드는 중 %d  (필요 %d)" % [_report["power_used"], _report["power_supply"], _report["power_demand"]],
			18, Ui.GOOD if power_ok else Ui.BAD))
	var friends: int = colony.get("friends", []).size()
	var native_name: String = _session.balance.native_name(_body_id)
	_right.add_child(Ui.paragraph("%s · %s" % [_planet.get("title", ""), _planet.get("trait", "")], 16, Ui.DIM, 480))
	_right.add_child(Ui.label("%s 친구 %d / %d   ·   %s %d / %d" % [native_name, friends, _session.balance.native_count(),
			_planet.get("treasure", "보물"), colony.get("found", []).size(), _session.balance.treasure_count()], 17, Color(1.0, 0.7, 0.8)))
	# 소원과 문화교류: 원주민과 서로 돕는다.
	var wish: Dictionary = _session.balance.wish(_body_id)
	if colony.get("helped", false):
		_right.add_child(Ui.paragraph("♥ %s의 소원을 들어줬어요. 채굴을 도와주고 길동무가 되었어요." % native_name, 16, Ui.GOOD, 480))
	elif not wish.is_empty():
		var wish_line := Ui.hbox(8)
		var wish_text := "%s의 소원: %s (%s %d개)" % [native_name, wish["text"], Schema.resource_name(wish["resource"]), int(wish["amount"])] \
				if friends > 0 else "%s와(과) 인사하면 소원을 알려 줘요." % native_name
		var wish_label := Ui.paragraph(wish_text, 16, Ui.WARM, 360)
		wish_line.add_child(wish_label)
		if friends > 0:
			wish_line.add_child(Ui.primary_button("선물하기", func() -> void: _session.dispatch({"type": "GIFT", "colony_id": _colony_id}), 17))
		_right.add_child(wish_line)
	var game_info: Dictionary = _planet.get("exchange", {})
	if not game_info.is_empty():
		var wait: int = _session.colony.exchange_wait(_state, _colony_id)
		var stars: int = int(colony.get("stars", 0))
		var play_text := "문화교류 하기 — %s" % game_info["name"]
		if wait > 0:
			play_text = "%s가 쉬는 중 (%d초 뒤)" % [native_name, wait]
		var play := Ui.primary_button(play_text, func() -> void: _open_exchange(), 18)
		play.disabled = wait > 0 or friends == 0
		play.tooltip_text = "먼저 인사해서 친구가 되어야 해요." if friends == 0 else "놀이를 잘할수록 연료가 많이 차고, 최고 별만큼 연료 탱크가 커져요."
		_right.add_child(play)
		_right.add_child(Ui.label("최고 기록 %s  ·  연료 %d / %d" % ["★".repeat(stars) + "☆".repeat(3 - stars), ship["fuel"],
				_session.balance.fuel_capacity_for(_state)], 16, Ui.resource_color("fuel")))

	_right.add_child(Ui.separator())
	var transfer_header := Ui.hbox(8)
	transfer_header.add_child(Ui.label("짐 옮기기", 20, Color.WHITE))
	transfer_header.add_child(Ui.label("로켓 %d / %d" % [Schema.total(ship["cargo"]), _session.balance.cargo_capacity()], 16, Ui.DIM))
	transfer_header.add_child(Ui.spacer())
	transfer_header.add_child(Ui.button("건설 재료 내리기", func() -> void: _unload_all(), 17))
	_right.add_child(transfer_header)
	for resource: String in Schema.CARGO_RESOURCES:
		var on_ship: int = Schema.amount(ship["cargo"], resource)
		var in_colony: int = Schema.amount(colony["inventory"], resource)
		var rate: int = int(_report["rates"].get(resource, 0))
		if on_ship == 0 and in_colony == 0 and rate == 0:
			continue
		var line := Ui.hbox(5)
		var name := Ui.label(Schema.resource_name(resource), 17, Ui.resource_color(resource))
		name.custom_minimum_size.x = 58
		line.add_child(name)
		var ship_amount := Ui.label("로켓 %d" % on_ship, 16, Ui.TEXT)
		ship_amount.custom_minimum_size.x = 72
		line.add_child(ship_amount)
		var moved := resource
		line.add_child(_small_button("▶10", func() -> void: _transfer(moved, 10, "ship_to_colony"), "로켓 → 기지 10"))
		line.add_child(_small_button("▶▶", func() -> void: _transfer(moved, -1, "ship_to_colony"), "로켓 → 기지 전부"))
		var colony_text := "기지 %d" % in_colony
		if rate != 0:
			colony_text += " (%+d)" % rate
		var colony_amount := Ui.label(colony_text, 16, Ui.TEXT)
		colony_amount.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		colony_amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.add_child(colony_amount)
		line.add_child(_small_button("◀10", func() -> void: _transfer(moved, 10, "colony_to_ship"), "기지 → 로켓 10"))
		line.add_child(_small_button("◀◀", func() -> void: _transfer(moved, -1, "colony_to_ship"), "기지 → 로켓 전부"))
		_right.add_child(line)
	var fuel: int = Schema.amount(colony["inventory"], "fuel")
	if fuel > 0 or int(_report["rates"].get("fuel", 0)) != 0:
		var fuel_line := Ui.hbox(8)
		fuel_line.add_child(Ui.label("연료  기지 %d  ·  로켓 %d / %d" % [fuel, ship["fuel"], _session.balance.fuel_capacity_for(_state)], 17,
				Ui.resource_color("fuel")))
		fuel_line.add_child(Ui.spacer())
		fuel_line.add_child(Ui.button("로켓에 넣기", func() -> void: _refuel(), 16))
		_right.add_child(fuel_line)

	_right.add_child(Ui.separator())
	var counts: Array = []
	for type: String in _session.balance.build_menu():
		var count: int = int(_report["counts"].get(type, 0))
		if count > 0:
			counts.append("%s %d" % [_session.balance.building_name(type), count])
	_right.add_child(Ui.paragraph("시설  " + (" · ".join(counts) if not counts.is_empty() else "아직 없어요"), 17, Ui.TEXT, 480))
	var stopped: Dictionary = _report["stopped"]
	if not stopped.is_empty():
		var reasons: Array = []
		for reason: String in stopped:
			reasons.append("%s %d곳" % [Colony.reason_text(reason), int(stopped[reason])])
		var serious: bool = stopped.has("NO_POWER") or stopped.has("NO_INPUT") or stopped.has("STORAGE_FULL") or stopped.has("DEPOSIT_EMPTY")
		_right.add_child(Ui.paragraph("쉬는 시설  " + " · ".join(reasons), 17, Ui.BAD if serious else Ui.WARM, 480))
	elif not colony["buildings"].is_empty():
		_right.add_child(Ui.label("모든 시설이 일하고 있어요", 17, Ui.GOOD))
	if int(_report["research_rate"]) > 0:
		_right.add_child(Ui.label("연구 +%d/초  (이 기지에서 모은 연구 %d)" % [int(_report["research_rate"]), int(colony["research"])], 17, Ui.ACCENT))

	_right.add_child(Ui.separator())
	var advice: Array = _session.advisor.recommend(_state, _colony_id)
	if advice.is_empty():
		_right.add_child(Ui.label("도우미  지금은 더 지을 것이 없어요.", 17, Ui.DIM))
	else:
		var top: Dictionary = advice[0]
		_right.add_child(Ui.paragraph("도우미  %s — %s" % [top["name"], top["reason"]], 17, Ui.ACCENT, 480))
		var line := Ui.hbox(8)
		if top["affordable"]:
			var command: Dictionary = top["command"]
			line.add_child(Ui.button("도우미 말대로 짓기", func() -> void: _session.dispatch(command), 17))
		else:
			line.add_child(Ui.label("재료가 모자라요: %s" % Colony.format_cost(top["shortage"]), 16, Ui.WARM))
		var cell := Vector2i(int(top["grid_x"]), int(top["grid_y"]))
		line.add_child(Ui.button("어디지?", func() -> void: _face_cell(cell), 17))
		_right.add_child(line)
	var autopilot_unlocked: bool = _session.governor.is_unlocked(_state)
	var autopilot := CheckButton.new()
	autopilot.text = "자율 운영 — 기지가 스스로 자라요"
	autopilot.focus_mode = Control.FOCUS_NONE
	autopilot.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	autopilot.button_pressed = colony.get("autopilot", false)
	autopilot.disabled = not autopilot_unlocked
	autopilot.add_theme_font_size_override("font_size", 17)
	autopilot.tooltip_text = "" if autopilot_unlocked else "연구 %d '자율 건설'을 해금하면 쓸 수 있어요." % _session.balance.upgrade_research("autonomous_construction")
	autopilot.toggled.connect(func(pressed: bool) -> void:
		_session.dispatch({"type": "SET_AUTOPILOT", "colony_id": _colony_id, "enabled": pressed})
	)
	_right.add_child(autopilot)

	_right.add_child(Ui.separator())
	var takeoff := Ui.primary_button("이륙하기 — 다른 행성으로 떠나요", func() -> void: _take_off(), 20)
	takeoff.disabled = _departing
	_right.add_child(takeoff)
	_right.add_child(Ui.label("떠나 있어도 기지는 계속 일해요.", 15, Ui.DIM))
	_fit_right_panel.call_deferred()


func _fit_right_panel() -> void:
	if _right_scroll == null or not is_instance_valid(_right_scroll):
		return
	var limit: float = _ui.size.y - 96.0 - 96.0
	_right_scroll.custom_minimum_size.y = minf(_right.get_combined_minimum_size().y, limit)


func _small_button(text: String, callback: Callable, tooltip: String) -> Button:
	var created := Ui.button(text, callback, 15)
	created.add_theme_stylebox_override("normal", Ui.box(Ui.BUTTON, 6, 7, Ui.LINE, 4))
	created.add_theme_stylebox_override("hover", Ui.box(Ui.BUTTON_HOVER, 6, 7, Ui.ACCENT, 4))
	created.add_theme_stylebox_override("pressed", Ui.box(Ui.BUTTON_PRESSED, 6, 7, Ui.ACCENT, 4))
	created.tooltip_text = tooltip
	return created


func _cell_text() -> String:
	var colony: Dictionary = _colony()
	var cell := _hover_cell if _hover_cell.x >= 0 else _selected_cell
	if cell.x < 0 or colony.is_empty():
		return "땅 위에 마우스를 올리면 그 칸의 정보가 나와요."
	var text := "칸 (%d, %d)" % [cell.x, cell.y]
	var deposit: Dictionary = Colony.find_deposit_at(colony, cell.x, cell.y)
	if not deposit.is_empty():
		text += "\n%s 더미 — 남은 양 %d" % [Schema.resource_name(deposit["resource"]), int(deposit["remaining"])]
		if deposit["resource"] != "ore" and str(_session.balance.mineable(deposit["resource"])["upgrade"]) not in _session.unlocked():
			text += "\n(연구 %d '확장 산업' 뒤에 캘 수 있어요)" % _session.balance.upgrade_research("advanced_industry")
	for building: Dictionary in colony["buildings"]:
		if building["grid_x"] == cell.x and building["grid_y"] == cell.y:
			var reason: String = _report.get("statuses", {}).get(building["id"], "")
			text += "\n%s — %s" % [_session.balance.building_name(building["type"]), Colony.reason_text(reason)]
	if Terrain.is_pad(cell.x, cell.y):
		text += "\n착륙장"
	elif not _build_type.is_empty():
		var problem: Dictionary = _session.colony.placement_problem(_state, _colony_id, _build_type, cell.x, cell.y)
		if problem["code"] == "OK":
			var shortage: Dictionary = _session.colony.cost_shortage(colony, _build_type)
			text += "\n여기에 지을 수 있어요" if shortage.is_empty() else "\n재료가 모자라요: %s" % Colony.format_cost(shortage)
		else:
			text += "\n%s" % problem["message"]
	return text


# ───────────────────────── 입력 ─────────────────────────

func _unhandled_input(event: InputEvent) -> void:
	if _main.overlay_open() or _exchange != null:
		return
	if event is InputEventMouseButton:
		var button: InputEventMouseButton = event
		if button.button_index == MOUSE_BUTTON_WHEEL_UP and button.pressed:
			_distance_target = clampf(_distance_target * 0.87, 30.0, 760.0)
		elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN and button.pressed:
			_distance_target = clampf(_distance_target * 1.15, 30.0, 760.0)
		elif button.button_index == MOUSE_BUTTON_RIGHT or button.button_index == MOUSE_BUTTON_MIDDLE:
			if button.pressed:
				_rotating = true
				_rotate_travel = 0.0
			else:
				if _rotating and _rotate_travel < 6.0 and button.button_index == MOUSE_BUTTON_RIGHT and not _build_type.is_empty():
					_choose_build("")
				_rotating = false
		elif button.button_index == MOUSE_BUTTON_LEFT and button.pressed:
			var cell := _cell_under(button.position)
			if cell.x < 0:
				return
			_selected_cell = cell
			if not _build_type.is_empty():
				_session.dispatch({"type": "BUILD", "colony_id": _colony_id, "building_type": _build_type,
						"grid_x": cell.x, "grid_y": cell.y})
				_state = _session.state()
				_refresh_hover(true)
			if _cell_info != null:
				_cell_info.text = _cell_text()
	elif event is InputEventMouseMotion:
		var motion: InputEventMouseMotion = event
		if _rotating:
			_rotate_travel += motion.relative.length()
			_camera_forward = _camera_forward.rotated(_player_normal, -motion.relative.x * 0.006)
			_elevation = clampf(_elevation + motion.relative.y * 0.006, 0.16, 1.5)
		else:
			var cell := _cell_under(motion.position)
			if cell != _hover_cell:
				_hover_cell = cell
				_refresh_hover(false)
				if _cell_info != null:
					_cell_info.text = _cell_text()


func _choose_build(type: String) -> void:
	_build_type = "" if type == _build_type else type
	_blocked.visible = not _build_type.is_empty()
	_grid.visible = not _build_type.is_empty()
	_refresh_hover(true)
	_rebuild_left()


func _refresh_hover(force: bool) -> void:
	var cell := _hover_cell
	if cell.x < 0:
		_hover.visible = false
		if _ghost != null:
			_ghost.visible = false
		return
	var valid := true
	if not _build_type.is_empty():
		valid = _session.colony.placement_problem(_state, _colony_id, _build_type, cell.x, cell.y)["code"] == "OK" \
				and _session.colony.cost_shortage(_colony(), _build_type).is_empty()
	var color := Color(1.0, 1.0, 1.0, 0.25)
	if not _build_type.is_empty():
		color = Color(0.3, 1.0, 0.5, 0.45) if valid else Color(1.0, 0.3, 0.3, 0.5)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = color
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _cell_quad(cell.x, cell.y, 1.0)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_hover.mesh = mesh
	_hover.material_override = material
	_hover.visible = true
	if _build_type.is_empty():
		if _ghost != null:
			_ghost.visible = false
		return
	if _ghost == null or _ghost_type != _build_type or force:
		if _ghost != null:
			_ghost.queue_free()
		_ghost = Models.create(_build_type)
		_ghost_type = _build_type
		add_child(_ghost)
	Models.make_ghost(_ghost, valid)
	_place(_ghost, PlanetMap.cell_center(cell.x, cell.y), 0.0)
	_ghost.visible = true


func _transfer(resource: String, amount: int, direction: String) -> void:
	var colony: Dictionary = _colony()
	var ship: Dictionary = _state["ship"]
	var wanted := amount
	if direction == "ship_to_colony":
		var available: int = Schema.amount(ship["cargo"], resource)
		var free: int = int(colony["capacity"]) - Schema.total(colony["inventory"])
		wanted = mini(available, free) if amount < 0 else mini(amount, maxi(available, 1))
	else:
		var available: int = Schema.amount(colony["inventory"], resource)
		var room: int = _session.balance.cargo_capacity() - Schema.total(ship["cargo"])
		wanted = mini(available, room) if amount < 0 else mini(amount, maxi(available, 1))
	if wanted <= 0:
		wanted = 1
	_session.dispatch({"type": "TRANSFER", "colony_id": _colony_id, "resource": resource, "amount": wanted, "direction": direction})


func _unload_all() -> void:
	var moved := false
	for resource: String in ["parts", "metal"]:
		var colony: Dictionary = _colony()
		var available: int = Schema.amount(_state["ship"]["cargo"], resource)
		var free: int = int(colony["capacity"]) - Schema.total(colony["inventory"])
		var amount: int = mini(available, free)
		if amount > 0:
			_session.dispatch({"type": "TRANSFER", "colony_id": _colony_id, "resource": resource, "amount": amount,
					"direction": "ship_to_colony"})
			_state = _session.state()
			moved = true
	if not moved:
		_main.toast("내릴 금속·부품이 없거나 기지 창고가 가득 찼어요.", "warm")


func _refuel() -> void:
	var colony: Dictionary = _colony()
	var amount: int = mini(Schema.amount(colony["inventory"], "fuel"), _session.balance.fuel_capacity_for(_state) - int(_state["ship"]["fuel"]))
	_session.dispatch({"type": "TRANSFER", "colony_id": _colony_id, "resource": "fuel", "amount": maxi(amount, 1),
			"direction": "colony_to_ship"})


## 문화교류 미니게임을 연다. 끝나면 받은 별을 EXCHANGE 명령으로 보낸다.
func _open_exchange() -> void:
	if _exchange != null:
		return
	_exchange = ExchangeGame.new()
	_exchange.call("setup", _planet.get("exchange", {}), _session.balance.native_name(_body_id))
	_main.call("top_layer").add_child(_exchange)
	_exchange.connect("finished", func(stars: int) -> void:
		_exchange.queue_free()
		_exchange = null
		_session.dispatch({"type": "EXCHANGE", "colony_id": _colony_id, "stars": stars})
		for native: Dictionary in _natives:
			native["node"].call("hop")
	)


## 행성 곳곳에 숨은 보물을 놓는다(아직 못 찾은 것만).
func _build_treasures() -> void:
	var colony: Dictionary = _colony()
	if colony.is_empty():
		return
	var spots: Array = Terrain.treasure_spots(_body_id, int(colony["seed"]), int(colony["generator_version"]),
			_session.balance.treasure_count(), 60, int(PI * RADIUS * 0.92))
	var color: Color = _look["plant"]
	for index: int in range(spots.size()):
		if index in colony.get("found", []):
			continue
		var spot: Vector2i = spots[index]
		var angle := deg_to_rad(spot.y * 0.1)
		var flat := Vector2(cos(angle), sin(angle)) * float(spot.x)
		var node := Node3D.new()
		var gem_material := StandardMaterial3D.new()
		gem_material.albedo_color = color.lightened(0.4)
		gem_material.emission_enabled = true
		gem_material.emission = color
		gem_material.emission_energy_multiplier = 2.2
		for turn: int in range(2):
			var shard := PrismMesh.new()
			shard.size = Vector3(2.6, 2.6, 2.6)
			var shard_instance := MeshInstance3D.new()
			shard_instance.mesh = shard
			shard_instance.material_override = gem_material
			shard_instance.rotation_degrees = Vector3(180.0 * turn, 45.0 * turn, 0.0)
			shard_instance.position = Vector3(0, 1.3 if turn == 0 else -1.3, 0)
			shard_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.add_child(shard_instance)
		node.add_child(BodyStyle.glow_quad(13.0, color, 1.1, 2.0))
		add_child(node)
		_treasures.append({"id": index, "node": node, "flat": flat})


func _update_treasures(_delta: float) -> void:
	var nearest := -1
	var nearest_distance := 1.0e9
	var player_position := _player.global_position
	for index: int in range(_treasures.size() - 1, -1, -1):
		var treasure: Dictionary = _treasures[index]
		var flat: Vector2 = treasure["flat"]
		var normal := PlanetMap.normal_at(flat.x, flat.y)
		var node: Node3D = treasure["node"]
		node.global_transform = Transform3D(PlanetMap.basis_for(normal).rotated(normal, _time * 1.6),
				normal * (RADIUS + _height_at(flat.x, flat.y) + 5.5 + sin(_time * 2.4 + index) * 0.9))
		var distance := RADIUS * _player_normal.angle_to(normal)
		if distance < 9.0 and not _main.overlay_open() and _exchange == null:
			if _session.dispatch({"type": "COLLECT", "colony_id": _colony_id, "item_id": treasure["id"]})["ok"]:
				_state = _session.state()
				Sfx.play("friend")
				node.queue_free()
				_treasures.remove_at(index)
				continue
		if distance < nearest_distance:
			nearest_distance = distance
			nearest = index
	if nearest >= 0 and nearest < _treasures.size():
		var flat: Vector2 = _treasures[nearest]["flat"]
		_treasure_label.text = "%s  %d m" % [_planet.get("treasure", "보물"), int(nearest_distance)]
		_position_label(_treasure_label, PlanetMap.to_sphere(flat.x, flat.y, 13.0), _camera.global_position, _distance < 420.0)
	else:
		_treasure_label.visible = false
	var _unused := player_position


## 소원을 들어준 다른 행성의 친구들이 길동무로 따라온다.
func _build_companions() -> void:
	var helped: Array = []
	for other_id: String in _state["colonies"]:
		if other_id != _body_id and _state["colonies"][other_id].get("helped", false):
			helped.append(other_id)
	helped.sort()
	for index: int in range(helped.size()):
		var companion := CuteCharacter.new()
		companion.call("configure", "native", CuteCharacter.NATIVE_LOOKS.get(helped[index], CuteCharacter.DEFAULT_LOOK))
		companion.scale = Vector3.ONE * 0.8
		add_child(companion)
		_companions.append({"node": companion, "normal": _player_normal, "slot": index})


func _update_companions(delta: float) -> void:
	for companion: Dictionary in _companions:
		var slot: int = companion["slot"]
		var side := _player_heading.cross(_player_normal).normalized()
		var behind := -_player_heading * (11.0 + slot * 7.0) + side * (6.0 if slot % 2 == 0 else -6.0)
		var target := (_player_normal + behind / RADIUS).normalized()
		var normal: Vector3 = companion["normal"]
		var gap := RADIUS * normal.angle_to(target)
		var walking := gap > 1.5
		if walking:
			normal = normal.slerp(target, minf(26.0 * delta / gap, 1.0)).normalized()
			companion["normal"] = normal
		var node: Node3D = companion["node"]
		node.call("set_walking", walking)
		node.call("show_heart", true)
		if _player.call("is_hopping") and not node.call("is_hopping"):
			node.call("hop")
		var flat := PlanetMap.from_sphere(normal)
		var toward := _tangent(_player.global_position - normal * RADIUS, normal)
		node.global_transform = Transform3D(PlanetMap.basis_for(normal, toward).scaled(Vector3.ONE * 0.8),
				normal * (RADIUS + _height_at(flat.x, flat.y)))


## 카메라를 그 칸 쪽으로 돌린다.
func _face_cell(cell: Vector2i) -> void:
	var flat := PlanetMap.cell_center(cell.x, cell.y)
	var toward := PlanetMap.to_sphere(flat.x, flat.y) - _player_normal * RADIUS
	var direction := _tangent(toward, _player_normal)
	if direction.length() > 0.5:
		_camera_forward = direction
	_selected_cell = cell


func _take_off() -> void:
	if _departing:
		return
	_departing = true
	if not _build_type.is_empty():
		_choose_build("")
	_rocket.call("set_thrust", 1.0)
	Sfx.play("launch")
	if _rocket_tween != null:
		_rocket_tween.kill()
	_rocket_tween = create_tween()
	_rocket_tween.tween_property(_rocket, "position:y", RADIUS + 190.0, 1.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_rocket_tween.tween_callback(func() -> void: _session.dispatch({"type": "TAKEOFF"}))


func _play_landing() -> void:
	_rocket.position = Vector3(0, RADIUS + 150.0, 0)
	_rocket.call("set_thrust", 1.0)
	_rocket_tween = create_tween()
	_rocket_tween.tween_property(_rocket, "position:y", RADIUS + 9.6, 2.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_rocket_tween.tween_callback(func() -> void: _rocket.call("set_thrust", 0.0))


# ───────────────────────── 도우미 ─────────────────────────

## 화면용 높이(m). 건설 구역 안은 생성 지형, 밖은 완만한 언덕.
func _height_at(x: float, z: float) -> float:
	var outside := maxf(maxf(absf(x) - HALF, absf(z) - HALF), 0.0)
	if outside > 0.0 or _heights.is_empty():
		return 2.4 * sin(x * 0.031) * cos(z * 0.027) * clampf(outside / 40.0, 0.0, 1.0)
	var step := SIZE / RESOLUTION
	var column := (x + HALF) / step
	var row := (z + HALF) / step
	var c0 := clampi(int(column), 0, RESOLUTION - 1)
	var r0 := clampi(int(row), 0, RESOLUTION - 1)
	var fx := column - c0
	var fy := row - r0
	var stride := RESOLUTION + 1
	var top := lerpf(_heights[r0 * stride + c0], _heights[r0 * stride + c0 + 1], fx)
	var bottom := lerpf(_heights[(r0 + 1) * stride + c0], _heights[(r0 + 1) * stride + c0 + 1], fx)
	return lerpf(top, bottom, fy)


## 평면 좌표의 행성 위 점(지형 높이 + lift).
func _point(x: float, z: float, lift: float) -> Vector3:
	return PlanetMap.to_sphere(x, z, _height_at(x, z) + lift)


## 물체를 행성 위 평면 좌표에 세운다.
func _place(node: Node3D, flat: Vector2, lift: float, spin: float = 0.0, size: float = 1.0) -> void:
	var normal := PlanetMap.normal_at(flat.x, flat.y)
	var basis := PlanetMap.basis_for(normal).rotated(normal, spin).scaled(Vector3.ONE * size)
	node.transform = Transform3D(basis, normal * (RADIUS + _height_at(flat.x, flat.y) + lift))


func _cell_quad(grid_x: int, grid_y: int, lift: float) -> PackedVector3Array:
	var x0 := grid_x * CELL - HALF + 0.5
	var x1 := x0 + CELL - 1.0
	var z0 := grid_y * CELL - HALF + 0.5
	var z1 := z0 + CELL - 1.0
	var a := _point(x0, z0, lift)
	var b := _point(x1, z0, lift)
	var c := _point(x0, z1, lift)
	var d := _point(x1, z1, lift)
	return PackedVector3Array([a, b, d, a, d, c])


## 화면 좌표 아래의 격자 칸. 건설 구역 밖이면 (-1, -1).
func _cell_under(screen: Vector2) -> Vector2i:
	var origin := _camera.project_ray_origin(screen)
	var direction := _camera.project_ray_normal(screen)
	var hit := PlanetMap.ray_hit(origin, direction, RADIUS + 1.0)
	if hit == Vector3.INF:
		return Vector2i(-1, -1)
	return PlanetMap.cell_of(PlanetMap.from_sphere(hit))


## 벡터를 접평면에 눕힌 단위 벡터.
func _tangent(vector: Vector3, normal: Vector3) -> Vector3:
	var flat := vector - normal * vector.dot(normal)
	if flat.length() < 0.0001:
		flat = Vector3.RIGHT - normal * Vector3.RIGHT.dot(normal)
	return flat.normalized()


func _primitive(points: PackedVector3Array, primitive: int, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if points.is_empty():
		return instance
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(primitive, arrays)
	instance.mesh = mesh
	instance.material_override = material
	return instance
