extends Node3D
## 행성 표면·기지 화면. 512 m × 512 m 착륙 구역의 생성 지형 위에 격자 건설을 한다.
## 지형과 자원 배치는 (천체, seed, 생성기 버전)으로 다시 만들며, 상태에는 저장하지 않는다.
## 상태는 읽기만 하고, 건설·이전·이륙은 모두 세션에 명령을 보내서 한다.

const Schema := preload("res://src/contracts/schema.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Settings := preload("res://src/ui/settings.gd")
const Terrain := preload("res://src/colony/terrain_generator.gd")
const Colony := preload("res://src/colony/colony.gd")
const Models := preload("res://scenes/surface/building_models.gd")
const BodyStyle := preload("res://scenes/space/body_style.gd")
const SkyShader := preload("res://scenes/space/shaders/sky.gdshader")

const RESOLUTION := 128
const SIZE := 512.0
const HALF := 256.0
const CELL := 16.0
const GRID := 32
const HELP_TEXT := "W/A/S/D: 시점 이동  ·  휠: 확대/축소  ·  오른쪽 드래그·Q/E: 회전  ·  Space: 착륙장으로\n시설 버튼 → 격자 칸 클릭: 건설  ·  오른쪽 클릭: 취소  ·  C: 문명 현황  ·  Esc: 메뉴"
const LOOKS := {
	"sol.earth.moon": {
		"base": Color(0.43, 0.43, 0.45), "light": Color(0.62, 0.62, 0.64), "dark": Color(0.25, 0.25, 0.28),
		"haze": 0.0, "horizon": Color(0, 0, 0), "zenith": Color(0, 0, 0), "stars": 1.0,
		"sun_energy": 1.7, "sun_color": Color(1.0, 0.98, 0.95), "sun_angles": Vector3(-34.0, 48.0, 0.0),
		"ambient": Color(0.2, 0.22, 0.28), "ambient_energy": 0.35, "fog": 0.0, "earth": true,
	},
	"sol.mars": {
		"base": Color(0.63, 0.34, 0.21), "light": Color(0.8, 0.49, 0.31), "dark": Color(0.4, 0.2, 0.13),
		"haze": 1.0, "horizon": Color(0.82, 0.6, 0.44), "zenith": Color(0.5, 0.36, 0.3), "stars": 0.0,
		"sun_energy": 1.25, "sun_color": Color(1.0, 0.9, 0.78), "sun_angles": Vector3(-46.0, -35.0, 0.0),
		"ambient": Color(0.75, 0.55, 0.42), "ambient_energy": 0.55, "fog": 0.0011, "earth": false,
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
var _focus := Vector3.ZERO
var _yaw := 0.7
var _pitch := 0.75
var _distance := 150.0
var _distance_target := 150.0
var _rotating := false
var _rotate_travel := 0.0

var _building_nodes: Dictionary = {}
var _deposit_labels: Dictionary = {}
var _grid_material: StandardMaterial3D
var _blocked: MeshInstance3D
var _hover: MeshInstance3D
var _ghost: Node3D
var _ghost_type := ""
var _hover_cell := Vector2i(-1, -1)
var _lander: Node3D
var _lander_tween: Tween
var _departing := false

var _build_type := ""
var _selected_cell := Vector2i(-1, -1)
var _build_buttons: Dictionary = {}
var _left: VBoxContainer
var _cell_info: Label
var _right: VBoxContainer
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
	_build_environment()
	_build_terrain()
	_build_fixtures()
	_build_ui()
	_sync_buildings()
	_update_camera(1.0)
	_play_landing()


func _exit_tree() -> void:
	if _ui != null and is_instance_valid(_ui):
		_ui.queue_free()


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
	sky_material.set_shader_parameter("star_brightness", 1.0)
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
	environment.glow_intensity = 0.7
	environment.glow_hdr_threshold = 1.1
	if float(_look["fog"]) > 0.0:
		environment.fog_enabled = true
		environment.fog_light_color = _look["horizon"]
		environment.fog_density = float(_look["fog"])
		environment.fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = _look["sun_angles"]
	sun.light_energy = float(_look["sun_energy"])
	sun.light_color = _look["sun_color"]
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 900.0
	sun.shadow_blur = 1.2
	add_child(sun)
	var to_sun: Vector3 = sun.global_transform.basis.z
	var disc := BodyStyle.glow_quad(900.0, _look["sun_color"], 2.4, 3.2)
	disc.position = to_sun * 5200.0
	add_child(disc)
	if _look["earth"]:
		var sphere := SphereMesh.new()
		sphere.radius = 330.0
		sphere.height = 660.0
		var earth := MeshInstance3D.new()
		earth.mesh = sphere
		var material: ShaderMaterial = BodyStyle.planet_material("sol.earth")
		earth.position = Vector3(-0.55, 0.36, -0.75).normalized() * 5600.0
		material.set_shader_parameter("sun_position", earth.position + to_sun * 100000.0)
		material.set_shader_parameter("spin", 0.004)
		earth.material_override = material
		earth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(earth)

	_camera = Camera3D.new()
	_camera.fov = 48.0
	_camera.near = 0.5
	_camera.far = 9000.0
	add_child(_camera)
	_camera.make_current()


func _build_terrain() -> void:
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
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	vertices.resize(stride * stride)
	normals.resize(stride * stride)
	colors.resize(stride * stride)
	var base: Color = _look["base"]
	var light: Color = _look["light"]
	var dark: Color = _look["dark"]
	for row: int in range(stride):
		for column: int in range(stride):
			var index := row * stride + column
			var height := _heights[index]
			vertices[index] = Vector3(column * step - HALF, height, row * step - HALF)
			var left := _heights[row * stride + maxi(column - 1, 0)]
			var right := _heights[row * stride + mini(column + 1, RESOLUTION)]
			var up := _heights[maxi(row - 1, 0) * stride + column]
			var down := _heights[mini(row + 1, RESOLUTION) * stride + column]
			var normal := Vector3(left - right, 2.0 * step, up - down).normalized()
			normals[index] = normal
			var speckle := float(Terrain.hash32(seed ^ (index * 2654435761))) / 4294967295.0
			var tone := clampf(0.5 + height * 0.035 + (speckle - 0.5) * 0.35, 0.0, 1.0)
			var shade := base.lerp(light, tone) if tone > 0.5 else dark.lerp(base, tone * 2.0)
			colors[index] = shade.lerp(dark, clampf((1.0 - normal.y) * 3.0, 0.0, 0.7))
	for row: int in range(RESOLUTION):
		for column: int in range(RESOLUTION):
			var a := row * stride + column
			var b := a + 1
			var c := a + stride
			var d := c + 1
			indices.append_array(PackedInt32Array([a, b, d, a, d, c]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var ground := StandardMaterial3D.new()
	ground.vertex_color_use_as_albedo = true
	ground.roughness = 1.0
	ground.metallic = 0.0
	var terrain := MeshInstance3D.new()
	terrain.mesh = mesh
	terrain.material_override = ground
	add_child(terrain)

	# 구역 밖 평원과 먼 능선(장식).
	var plain := PlaneMesh.new()
	plain.size = Vector2(16000.0, 16000.0)
	var far_material := StandardMaterial3D.new()
	far_material.albedo_color = base.lerp(dark, 0.25)
	far_material.roughness = 1.0
	var plain_instance := MeshInstance3D.new()
	plain_instance.mesh = plain
	plain_instance.material_override = far_material
	plain_instance.position = Vector3(0, -0.15, 0)
	add_child(plain_instance)
	add_child(_ridge(seed, base.lerp(dark, 0.45)))

	# 격자선과 건설 불가 칸.
	var lines := PackedVector3Array()
	for index: int in range(GRID + 1):
		for segment: int in range(GRID * 2):
			var from := segment * 0.5 * CELL - HALF
			var to := from + CELL * 0.5
			var fixed := index * CELL - HALF
			lines.append(Vector3(from, _height_at(from, fixed) + 0.3, fixed))
			lines.append(Vector3(to, _height_at(to, fixed) + 0.3, fixed))
			lines.append(Vector3(fixed, _height_at(fixed, from) + 0.3, from))
			lines.append(Vector3(fixed, _height_at(fixed, to) + 0.3, to))
	_grid_material = StandardMaterial3D.new()
	_grid_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_grid_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_grid_material.albedo_color = Color(0.45, 0.85, 1.0, 0.1)
	add_child(_primitive(lines, Mesh.PRIMITIVE_LINES, _grid_material))
	var mask: PackedByteArray = Terrain.buildable_mask(_body_id, seed, version)
	var blocked := PackedVector3Array()
	for cell: int in range(GRID * GRID):
		if mask[cell] == 0:
			blocked.append_array(_cell_quad(cell % GRID, int(cell / GRID), 0.35))
	var blocked_material := StandardMaterial3D.new()
	blocked_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	blocked_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	blocked_material.albedo_color = Color(1.0, 0.25, 0.2, 0.22)
	blocked_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_blocked = _primitive(blocked, Mesh.PRIMITIVE_TRIANGLES, blocked_material)
	_blocked.visible = false
	add_child(_blocked)
	var border := PackedVector3Array()
	for index: int in range(64):
		var along := index * 8.0 - HALF
		if index % 2 == 0:
			for side: float in [-HALF, HALF]:
				border.append_array([Vector3(along, 0.5, side), Vector3(along + 8.0, 0.5, side),
						Vector3(side, 0.5, along), Vector3(side, 0.5, along + 8.0)])
	var border_material := StandardMaterial3D.new()
	border_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	border_material.albedo_color = Color(0.4, 0.9, 1.0)
	add_child(_primitive(border, Mesh.PRIMITIVE_LINES, border_material))


func _ridge(seed: int, color: Color) -> MeshInstance3D:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var segments := 96
	for index: int in range(segments):
		var a0 := TAU * index / segments
		var a1 := TAU * (index + 1) / segments
		var h0 := 60.0 + 260.0 * float(Terrain.hash32(seed + index * 7919) % 1000) / 1000.0
		var h1 := 60.0 + 260.0 * float(Terrain.hash32(seed + ((index + 1) % segments) * 7919) % 1000) / 1000.0
		var inner0 := Vector3(cos(a0), 0, sin(a0)) * 1500.0
		var inner1 := Vector3(cos(a1), 0, sin(a1)) * 1500.0
		var peak0 := Vector3(cos(a0), 0, sin(a0)) * 2300.0 + Vector3.UP * h0
		var peak1 := Vector3(cos(a1), 0, sin(a1)) * 2300.0 + Vector3.UP * h1
		var outer0 := Vector3(cos(a0), 0, sin(a0)) * 3600.0
		var outer1 := Vector3(cos(a1), 0, sin(a1)) * 3600.0
		for triangle: Array in [[inner0, peak1, peak0], [inner0, inner1, peak1], [peak0, outer1, outer0], [peak0, peak1, outer1]]:
			var normal: Vector3 = (triangle[2] - triangle[0]).cross(triangle[1] - triangle[0]).normalized()
			for point: Vector3 in triangle:
				vertices.append(point)
				normals.append(normal)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance


func _build_fixtures() -> void:
	var pad := Models.landing_pad()
	pad.position = Vector3(0, 0.2, 0)
	add_child(pad)
	_lander = Models.lander()
	_lander.position = Vector3(0, 0.5, 0)
	add_child(_lander)
	for deposit: Dictionary in _colony().get("deposits", []):
		var node := Models.deposit(deposit["resource"], Terrain.hash_string("%s:%s" % [_body_id, deposit["id"]]))
		node.position = _cell_center(int(deposit["grid_x"]), int(deposit["grid_y"]))
		add_child(node)
	_hover = MeshInstance3D.new()
	_hover.visible = false
	add_child(_hover)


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
		var tag := Ui.label("", 16, Ui.resource_color(deposit["resource"]))
		tag.add_theme_constant_override("outline_size", 5)
		tag.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		_label_layer.add_child(tag)
		_deposit_labels[deposit["id"]] = tag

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
	right_panel.offset_left = -516
	right_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_ui.add_child(right_panel)
	_right = Ui.vbox(6)
	_right.custom_minimum_size.x = 480
	right_panel.add_child(_right)

	var help := Ui.panel(Ui.box(Ui.PANEL, 8, 14, Ui.LINE, 10))
	help.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	help.offset_left = 16
	help.offset_bottom = -52
	help.grow_vertical = Control.GROW_DIRECTION_BEGIN
	help.add_child(Ui.label(HELP_TEXT, 17, Ui.TEXT))
	help.visible = Settings.value("show_help")
	help.name = "Help"
	_ui.add_child(help)

	var notice := Ui.label("생성 지형 안내 — 이 지형과 자원 배치는 seed 로 만든 가상의 착륙 구역입니다(실측 지형 아님). 구역 512 m × 512 m, 격자 한 칸 16 m.", 16, Ui.DIM)
	notice.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	notice.offset_top = -40
	notice.offset_bottom = -12
	notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice.add_theme_constant_override("outline_size", 4)
	notice.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_ui.add_child(notice)
	_rebuild_left()


# ───────────────────────── 매 프레임 ─────────────────────────

func _process(delta: float) -> void:
	_update_input(delta)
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


func _update_input(delta: float) -> void:
	if _main.overlay_open():
		return
	var pan := Vector2(Input.get_axis("u360_left", "u360_right"), Input.get_axis("u360_forward", "u360_back"))
	if pan.length() > 0.0:
		var forward := Vector3(-sin(_yaw), 0, -cos(_yaw))
		var right := Vector3(cos(_yaw), 0, -sin(_yaw))
		var speed := _distance * 0.9
		_focus += (right * pan.x - forward * pan.y) * speed * delta
		_focus.x = clampf(_focus.x, -300.0, 300.0)
		_focus.z = clampf(_focus.z, -300.0, 300.0)
	_yaw += Input.get_axis("u360_up", "u360_down") * 1.4 * delta
	if Input.is_action_just_pressed("u360_brake"):
		_focus = Vector3.ZERO
		_distance_target = 150.0


func _update_camera(delta: float) -> void:
	_distance = lerpf(_distance, _distance_target, 1.0 - exp(-9.0 * delta))
	_focus.y = lerpf(_focus.y, _height_at(_focus.x, _focus.z), 1.0 - exp(-6.0 * delta))
	var direction := Vector3(cos(_pitch) * sin(_yaw), sin(_pitch), cos(_pitch) * cos(_yaw))
	var position_wanted := _focus + direction * _distance
	position_wanted.y = maxf(position_wanted.y, _height_at(position_wanted.x, position_wanted.z) + 3.0)
	_camera.position = position_wanted
	_camera.look_at(_focus, Vector3.UP)


func _animate(delta: float) -> void:
	for building_id: String in _building_nodes:
		var node: Node3D = _building_nodes[building_id]
		if not node.get_meta("running", false):
			continue
		for spinner: Array in node.get_meta("spinners", []):
			var part: Node3D = spinner[0]
			part.rotate(spinner[1], float(spinner[2]) * delta)


func _update_labels() -> void:
	var colony: Dictionary = _colony()
	for deposit: Dictionary in colony.get("deposits", []):
		var tag: Label = _deposit_labels.get(deposit["id"])
		if tag == null:
			continue
		var world := _cell_center(int(deposit["grid_x"]), int(deposit["grid_y"])) + Vector3(0, 9.0, 0)
		if _camera.is_position_behind(world):
			tag.visible = false
			continue
		var screen: Vector2 = _camera.unproject_position(world)
		tag.visible = _distance < 420.0
		tag.text = "%s %d" % [Schema.resource_name(deposit["resource"]), int(deposit["remaining"])]
		tag.position = screen - Vector2(tag.size.x * 0.5, tag.size.y)


# ───────────────────────── 상태 → 화면 ─────────────────────────

func _sync_buildings() -> void:
	var colony: Dictionary = _colony()
	if colony.is_empty():
		return
	_report = _session.colony.evaluate(_state, _colony_id)
	var present := {}
	for building: Dictionary in colony["buildings"]:
		var building_id: String = building["id"]
		present[building_id] = true
		if not _building_nodes.has(building_id):
			var node := Models.create(building["type"])
			node.position = _cell_center(int(building["grid_x"]), int(building["grid_y"]))
			node.scale = Vector3.ONE * 0.05
			add_child(node)
			node.create_tween().tween_property(node, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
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


func _rebuild_left() -> void:
	Ui.clear(_left)
	_build_buttons.clear()
	var colony: Dictionary = _colony()
	_left.add_child(Ui.label("건설", 24, Color.WHITE))
	_left.add_child(Ui.label("시설을 고르고 격자 칸을 클릭하세요. 비용은 기지 재고에서 냅니다.", 15, Ui.DIM))
	var unlocked: Array = _session.unlocked()
	for type: String in _session.balance.build_menu():
		var definition: Dictionary = _session.balance.building(type)
		var required: String = _session.balance.required_upgrade(type)
		var locked: bool = not required.is_empty() and required not in unlocked
		var shortage: Dictionary = _session.colony.cost_shortage(colony, type) if not colony.is_empty() else {}
		var power: int = int(definition.get("power", 0))
		var power_text := "전력 %+d" % power if power != 0 else "전력 0"
		var chosen := type
		var entry := Ui.button("", func() -> void: _choose_build(chosen), 17)
		entry.alignment = HORIZONTAL_ALIGNMENT_LEFT
		entry.text = "%s   %s\n%s  ·  %s" % [definition["name"], definition.get("summary", ""),
				Colony.format_cost(definition.get("cost", {})), power_text]
		entry.custom_minimum_size.x = 330
		if locked:
			var upgrade: Dictionary = _session.balance.upgrade(required)
			entry.disabled = true
			entry.text = "🔒 %s\n연구 %d '%s' 에서 해금" % [definition["name"], int(upgrade.get("research", 0)), upgrade.get("name", "")]
		elif not shortage.is_empty():
			entry.add_theme_color_override("font_color", Ui.DIM)
			entry.tooltip_text = "기지 재고 부족: %s" % Colony.format_cost(shortage)
		if type == _build_type:
			entry.add_theme_stylebox_override("normal", Ui.box(Ui.BUTTON_PRESSED, 7, 12, Ui.ACCENT, 8))
			entry.add_theme_color_override("font_color", Color.WHITE)
		_build_buttons[type] = entry
		_left.add_child(entry)
	if not _build_type.is_empty():
		_left.add_child(Ui.button("건설 취소 (오른쪽 클릭)", func() -> void: _choose_build(""), 17))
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

	# 재고
	var used: int = int(_report["used"])
	var capacity: int = int(_report["capacity"])
	_right.add_child(Ui.label("재고  %d / %d" % [used, capacity], 18, Ui.BAD if used >= capacity else Ui.TEXT))
	_right.add_child(Ui.bar(float(capacity), float(used), Ui.BAD if used >= capacity else Ui.WARM, 9.0))
	var power_ok: bool = int(_report["power_supply"]) >= int(_report["power_demand"])
	_right.add_child(Ui.label("전력  사용 %d / 발전 %d  (수요 %d)" % [_report["power_used"], _report["power_supply"], _report["power_demand"]],
			18, Ui.GOOD if power_ok else Ui.BAD))

	# 자원 이전
	_right.add_child(Ui.separator())
	var transfer_header := Ui.hbox(8)
	transfer_header.add_child(Ui.label("자원 이전", 20, Color.WHITE))
	transfer_header.add_child(Ui.label("우주선 %d / %d" % [Schema.total(ship["cargo"]), _session.balance.cargo_capacity()], 16, Ui.DIM))
	transfer_header.add_child(Ui.spacer())
	transfer_header.add_child(Ui.button("전부 내리기", func() -> void: _unload_all(), 16))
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
		var ship_amount := Ui.label("선 %d" % on_ship, 17, Ui.TEXT)
		ship_amount.custom_minimum_size.x = 58
		line.add_child(ship_amount)
		var moved := resource
		line.add_child(_small_button("▶10", func() -> void: _transfer(moved, 10, "ship_to_colony"), "우주선 → 기지 10"))
		line.add_child(_small_button("▶▶", func() -> void: _transfer(moved, -1, "ship_to_colony"), "우주선 → 기지 전부"))
		var colony_text := "기지 %d" % in_colony
		if rate != 0:
			colony_text += " (%+d)" % rate
		var colony_amount := Ui.label(colony_text, 17, Ui.TEXT)
		colony_amount.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		colony_amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.add_child(colony_amount)
		line.add_child(_small_button("◀10", func() -> void: _transfer(moved, 10, "colony_to_ship"), "기지 → 우주선 10"))
		line.add_child(_small_button("◀◀", func() -> void: _transfer(moved, -1, "colony_to_ship"), "기지 → 우주선 전부"))
		_right.add_child(line)
	var fuel: int = Schema.amount(colony["inventory"], "fuel")
	if fuel > 0 or int(_report["rates"].get("fuel", 0)) != 0:
		var fuel_line := Ui.hbox(8)
		fuel_line.add_child(Ui.label("연료  기지 %d  ·  우주선 %d / %d" % [fuel, ship["fuel"], _session.balance.fuel_capacity()], 17,
				Ui.resource_color("fuel")))
		fuel_line.add_child(Ui.spacer())
		fuel_line.add_child(Ui.button("우주선에 주유", func() -> void: _refuel(), 16))
		_right.add_child(fuel_line)

	# 시설
	_right.add_child(Ui.separator())
	var counts: Array = []
	for type: String in _session.balance.build_menu():
		var count: int = int(_report["counts"].get(type, 0))
		if count > 0:
			counts.append("%s %d" % [_session.balance.building_name(type), count])
	_right.add_child(Ui.paragraph("시설  " + (" · ".join(counts) if not counts.is_empty() else "아직 없음"), 17, Ui.TEXT, 480))
	var stopped: Dictionary = _report["stopped"]
	if not stopped.is_empty():
		var reasons: Array = []
		for reason: String in stopped:
			reasons.append("%s %d곳" % [Colony.reason_text(reason), int(stopped[reason])])
		var serious: bool = stopped.has("NO_POWER") or stopped.has("NO_INPUT") or stopped.has("STORAGE_FULL") or stopped.has("DEPOSIT_EMPTY")
		_right.add_child(Ui.paragraph("멈춘 시설  " + " · ".join(reasons), 17, Ui.BAD if serious else Ui.WARM, 480))
	elif not colony["buildings"].is_empty():
		_right.add_child(Ui.label("모든 시설 가동 중", 17, Ui.GOOD))
	if int(_report["research_rate"]) > 0:
		_right.add_child(Ui.label("연구 +%d/초  (이 기지 누적 %d)" % [int(_report["research_rate"]), int(colony["research"])], 17, Ui.ACCENT))

	# 추천과 자율 운영
	_right.add_child(Ui.separator())
	var advice: Array = _session.advisor.recommend(_state, _colony_id)
	if advice.is_empty():
		_right.add_child(Ui.label("추천  지금은 더 지을 것이 없습니다.", 17, Ui.DIM))
	else:
		var top: Dictionary = advice[0]
		_right.add_child(Ui.paragraph("추천  %s — %s" % [top["name"], top["reason"]], 17, Ui.ACCENT, 480))
		var line := Ui.hbox(8)
		if top["affordable"]:
			var command: Dictionary = top["command"]
			line.add_child(Ui.button("추천대로 건설", func() -> void: _session.dispatch(command), 17))
		else:
			line.add_child(Ui.label("자재 부족: %s" % Colony.format_cost(top["shortage"]), 16, Ui.WARM))
		var cell := Vector2i(int(top["grid_x"]), int(top["grid_y"]))
		line.add_child(Ui.button("위치 보기", func() -> void: _look_at_cell(cell), 17))
		_right.add_child(line)
	var autopilot_unlocked: bool = _session.governor.is_unlocked(_state)
	var autopilot := CheckButton.new()
	autopilot.text = "자율 운영 — 기지가 스스로 시설을 늘립니다"
	autopilot.focus_mode = Control.FOCUS_NONE
	autopilot.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	autopilot.button_pressed = colony.get("autopilot", false)
	autopilot.disabled = not autopilot_unlocked
	autopilot.add_theme_font_size_override("font_size", 17)
	autopilot.tooltip_text = "" if autopilot_unlocked else "연구 60 '자율 건설'을 해금하면 쓸 수 있습니다."
	autopilot.toggled.connect(func(pressed: bool) -> void:
		_session.dispatch({"type": "SET_AUTOPILOT", "colony_id": _colony_id, "enabled": pressed})
	)
	_right.add_child(autopilot)

	_right.add_child(Ui.separator())
	var takeoff := Ui.primary_button("이륙하기 — 궤도로 돌아가 다른 천체로", func() -> void: _take_off(), 20)
	takeoff.disabled = _departing
	_right.add_child(takeoff)
	_right.add_child(Ui.label("떠나 있어도 기지는 계속 생산합니다.", 15, Ui.DIM))


func _small_button(text: String, callback: Callable, tooltip: String) -> Button:
	var created := Ui.button(text, callback, 15)
	created.add_theme_stylebox_override("normal", Ui.box(Ui.BUTTON, 5, 7, Ui.LINE, 4))
	created.add_theme_stylebox_override("hover", Ui.box(Ui.BUTTON_HOVER, 5, 7, Ui.ACCENT, 4))
	created.add_theme_stylebox_override("pressed", Ui.box(Ui.BUTTON_PRESSED, 5, 7, Ui.ACCENT, 4))
	created.tooltip_text = tooltip
	return created


func _cell_text() -> String:
	var colony: Dictionary = _colony()
	var cell := _hover_cell if _hover_cell.x >= 0 else _selected_cell
	if cell.x < 0 or colony.is_empty():
		return "격자 칸 위에 마우스를 올리면 정보가 나옵니다."
	var text := "칸 (%d, %d)" % [cell.x, cell.y]
	var deposit: Dictionary = Colony.find_deposit_at(colony, cell.x, cell.y)
	if not deposit.is_empty():
		text += "\n%s 노드 — 남은 매장량 %d" % [Schema.resource_name(deposit["resource"]), int(deposit["remaining"])]
		if deposit["resource"] != "ore" and str(_session.balance.mineable(deposit["resource"])["upgrade"]) not in _session.unlocked():
			text += "\n(연구 40 '확장 산업' 이후 채굴 가능)"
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
			text += "\n건설 가능" if shortage.is_empty() else "\n자재 부족: %s" % Colony.format_cost(shortage)
		else:
			text += "\n%s" % problem["message"]
	return text


# ───────────────────────── 입력 ─────────────────────────

func _unhandled_input(event: InputEvent) -> void:
	if _main.overlay_open():
		return
	if event is InputEventMouseButton:
		var button: InputEventMouseButton = event
		if button.button_index == MOUSE_BUTTON_WHEEL_UP and button.pressed:
			_distance_target = clampf(_distance_target * 0.87, 35.0, 620.0)
		elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN and button.pressed:
			_distance_target = clampf(_distance_target * 1.15, 35.0, 620.0)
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
				_refresh_hover(true)
			if _cell_info != null:
				_cell_info.text = _cell_text()
	elif event is InputEventMouseMotion:
		var motion: InputEventMouseMotion = event
		if _rotating:
			_rotate_travel += motion.relative.length()
			_yaw -= motion.relative.x * 0.006
			_pitch = clampf(_pitch + motion.relative.y * 0.006, 0.28, 1.45)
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
	_grid_material.albedo_color = Color(0.45, 0.85, 1.0, 0.4 if not _build_type.is_empty() else 0.1)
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
	var color := Color(0.4, 0.9, 1.0, 0.28)
	if not _build_type.is_empty():
		color = Color(0.3, 1.0, 0.5, 0.4) if valid else Color(1.0, 0.3, 0.25, 0.45)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = color
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _cell_quad(cell.x, cell.y, 0.5)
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
	_ghost.position = _cell_center(cell.x, cell.y)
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
	for resource: String in ["parts", "metal", "ice", "silicon", "ore"]:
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
		_main.toast("내릴 화물이 없거나 기지 저장 공간이 가득 찼습니다.", "warm")


func _refuel() -> void:
	var colony: Dictionary = _colony()
	var amount: int = mini(Schema.amount(colony["inventory"], "fuel"), _session.balance.fuel_capacity() - int(_state["ship"]["fuel"]))
	_session.dispatch({"type": "TRANSFER", "colony_id": _colony_id, "resource": "fuel", "amount": maxi(amount, 1),
			"direction": "colony_to_ship"})


func _look_at_cell(cell: Vector2i) -> void:
	_focus = _cell_center(cell.x, cell.y)
	_distance_target = minf(_distance_target, 130.0)
	_selected_cell = cell


func _take_off() -> void:
	if _departing:
		return
	_departing = true
	if not _build_type.is_empty():
		_choose_build("")
	var flame := _lander.get_node_or_null("Flame")
	if flame != null:
		flame.visible = true
	if _lander_tween != null:
		_lander_tween.kill()
	_lander_tween = create_tween()
	_lander_tween.tween_property(_lander, "position:y", 150.0, 1.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_lander_tween.tween_callback(func() -> void: _session.dispatch({"type": "TAKEOFF"}))


func _play_landing() -> void:
	var flame := _lander.get_node_or_null("Flame")
	_lander.position = Vector3(0, 110.0, 0)
	if flame != null:
		flame.visible = true
	_lander_tween = create_tween()
	_lander_tween.tween_property(_lander, "position:y", 0.5, 2.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_lander_tween.tween_callback(func() -> void:
		if flame != null:
			flame.visible = false
	)


# ───────────────────────── 지형 도우미 ─────────────────────────

## 화면용 지형 높이(m). 구역 밖은 0.
func _height_at(x: float, z: float) -> float:
	var step := SIZE / RESOLUTION
	var column := (x + HALF) / step
	var row := (z + HALF) / step
	if column < 0.0 or row < 0.0 or column > RESOLUTION or row > RESOLUTION or _heights.is_empty():
		return 0.0
	var c0 := mini(int(column), RESOLUTION - 1)
	var r0 := mini(int(row), RESOLUTION - 1)
	var fx := column - c0
	var fy := row - r0
	var stride := RESOLUTION + 1
	var top := lerpf(_heights[r0 * stride + c0], _heights[r0 * stride + c0 + 1], fx)
	var bottom := lerpf(_heights[(r0 + 1) * stride + c0], _heights[(r0 + 1) * stride + c0 + 1], fx)
	return lerpf(top, bottom, fy)


func _cell_center(grid_x: int, grid_y: int) -> Vector3:
	var x := (grid_x + 0.5) * CELL - HALF
	var z := (grid_y + 0.5) * CELL - HALF
	return Vector3(x, _height_at(x, z), z)


## 격자 칸을 덮는 사각형(삼각형 2개). 지형을 따라 lift 만큼 띄운다.
func _cell_quad(grid_x: int, grid_y: int, lift: float) -> PackedVector3Array:
	var x0 := grid_x * CELL - HALF + 0.4
	var x1 := x0 + CELL - 0.8
	var z0 := grid_y * CELL - HALF + 0.4
	var z1 := z0 + CELL - 0.8
	var a := Vector3(x0, _height_at(x0, z0) + lift, z0)
	var b := Vector3(x1, _height_at(x1, z0) + lift, z0)
	var c := Vector3(x0, _height_at(x0, z1) + lift, z1)
	var d := Vector3(x1, _height_at(x1, z1) + lift, z1)
	return PackedVector3Array([a, b, d, a, d, c])


## 화면 좌표 아래의 격자 칸. 구역 밖이면 (-1, -1).
func _cell_under(screen: Vector2) -> Vector2i:
	var origin := _camera.project_ray_origin(screen)
	var direction := _camera.project_ray_normal(screen)
	if direction.y >= -0.001:
		return Vector2i(-1, -1)
	var travelled := 0.0
	var previous := origin
	while travelled < 3000.0:
		var step := maxf(2.0, travelled * 0.01)
		var point := previous + direction * step
		travelled += step
		if point.y <= _height_at(point.x, point.z):
			var low := previous
			var high := point
			for _iteration: int in range(8):
				var middle := (low + high) * 0.5
				if middle.y <= _height_at(middle.x, middle.z):
					high = middle
				else:
					low = middle
			var grid_x := int(floor((high.x + HALF) / CELL))
			var grid_y := int(floor((high.z + HALF) / CELL))
			if Terrain.in_grid(grid_x, grid_y):
				return Vector2i(grid_x, grid_y)
			return Vector2i(-1, -1)
		previous = point
	return Vector2i(-1, -1)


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
