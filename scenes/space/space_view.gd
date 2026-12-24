extends Node3D
## 3D 우주 지도·비행 화면.
##  - 태양계: 태양, 8행성, 달을 실제 방향(단순 궤도 모델)과 압축한 거리·크기로 보여 준다.
##  - 인근 항성 지도: 태양 주변 3개 항성을 실제 방향과 거리(광년)로 보여 준다.
##  - 우주선: 궤도 대기, 자동 항법 비행, 수동 조종(WASD).
## 상태는 읽기만 하고, 변경은 모두 세션에 명령을 보내서 한다.

const Schema := preload("res://src/contracts/schema.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Settings := preload("res://src/ui/settings.gd")
const SpaceScale := preload("res://scenes/space/space_scale.gd")
const BodyStyle := preload("res://scenes/space/body_style.gd")
const ShipModel := preload("res://scenes/space/ship_model.gd")
const InfoPanel := preload("res://scenes/space/info_panel.gd")
const Overlay := preload("res://scenes/space/space_overlay.gd")
const SkyShader := preload("res://scenes/space/shaders/sky.gdshader")

const MIN_DISTANCE := 2.2
const MAX_DISTANCE := 520.0
const STARS_DISTANCE := 640.0
const ORBIT_SEGMENTS := 180
const LEASH := 7.0
const PILOT_ACCELERATION := 7.0
const PILOT_MAX_SPEED := 9.0
const HELP_TEXT := "왼쪽 드래그: 시점 회전  ·  휠: 확대/축소  ·  클릭: 천체 선택  ·  F: 시점 이동\nV: 수동 조종  ·  WASD: 이동/회전  ·  Q/E: 하강/상승  ·  Space: 정지\nM: 인근 항성 지도  ·  C: 문명 현황  ·  H: 도움말 숨기기  ·  Esc: 메뉴"
const SCALE_TEXT := "축척 안내 — 거리와 크기는 보기 쉽게 압축했습니다(실제 비율 아님). 방향과 위치는 JPL 근사 궤도요소로 계산한 모델값입니다."
const STARS_TEXT := "인근 항성 지도 — 1 광년 간격의 고리. 방향·거리는 Gaia DR3 / Hipparcos 시차 관측값입니다. 태양계는 중심의 한 점입니다."

var _session: RefCounted
var _main: Node
var _ui_parent: Control
var _ui: Control
var _state: Dictionary = {}

var _camera: Camera3D
var _system: Node3D
var _stars: Node3D
var _ship: Node3D
var _bodies: Dictionary = {}
var _order: Array = []
var _star_ids: Array = []
var _moon_orbit: MeshInstance3D
var _moon_orbit_tick := -100000

var _stars_mode := false
var _pilot := false
var _selected := ""
var _focus := "body:sol.earth"
var _camera_yaw := 0.6
var _camera_pitch := 0.5
var _camera_distance := 16.0
var _camera_distance_target := 16.0
var _camera_offset := Vector3.ZERO
var _camera_point := Vector3.ZERO
var _saved_system_distance := 16.0
var _dragging := false
var _drag_travel := 0.0

var _ship_offset := Vector3(1.6, 0.35, 0.9)
var _ship_velocity := Vector3.ZERO
var _ship_yaw := 0.0
var _ship_position := Vector3.ZERO
var _ship_forward := Vector3.FORWARD
var _flight_start := Vector3.ZERO
var _weave := Vector2.ZERO
var _last_mode := ""
var _travel_cooldown := 0.0
var _hint_cooldown := 0.0

var _labels: Dictionary = {}
var _label_layer: Control
var _overlay: Control
var _info: PanelContainer
var _help: PanelContainer
var _notice: Label
var _pilot_button: Button
var _stars_button: Button
var _pilot_banner: PanelContainer
var _list_buttons: Dictionary = {}
var _panel_cooldown := 0.0


func setup(session: RefCounted, ui_parent: Control, main: Node) -> void:
	_session = session
	_ui_parent = ui_parent
	_main = main


func _ready() -> void:
	_state = _session.state()
	_build_environment()
	_build_system()
	_build_stars()
	_build_ship()
	_build_ui()
	_restore_pose()
	var ship: Dictionary = _state["ship"]
	_last_mode = ship["mode"]
	_selected = str(ship["target_id"]) if ship["target_id"] != null else ship["body_id"]
	_focus = "ship" if ship["mode"] == Schema.FLIGHT else "body:%s" % ship["body_id"]
	_camera_distance_target = 9.0 if ship["mode"] != Schema.FLIGHT else 12.0
	_camera_distance = _camera_distance_target
	_update_world(0.0)
	_camera_point = _focus_point()
	_update_camera(1.0)
	_refresh_panels(true)


func _exit_tree() -> void:
	if _ui != null and is_instance_valid(_ui):
		_ui.queue_free()


func on_state(state: Dictionary) -> void:
	_state = state
	var ship: Dictionary = state["ship"]
	if ship["mode"] != _last_mode:
		if ship["mode"] == Schema.FLIGHT:
			_flight_start = _ship_offset
			_ship_velocity = Vector3.ZERO
			_weave = Vector2.ZERO
			_focus = "ship"
			_selected = str(ship["destination_id"])
			_set_stars_mode(false)
			_camera_distance_target = clampf(_camera_distance_target, 6.0, 16.0)
		elif _last_mode == Schema.FLIGHT:
			_ship_offset = _ship_position - _body_position(ship["body_id"])
			_ship_velocity = Vector3.ZERO
			_focus = "body:%s" % ship["body_id"]
			_selected = ship["body_id"]
			_camera_offset = _camera_point - _focus_point()
		_last_mode = ship["mode"]
		_refresh_panels(true)


## 저장 직전에 우주선의 화면 위치를 상태에 기록한다.
func prepare_save() -> void:
	var offset := _flight_start if _state["ship"]["mode"] == Schema.FLIGHT else _ship_offset
	_session.dispatch({"type": "SET_POSE", "position": [offset.x, offset.y, offset.z], "rotation": [0.0, _ship_yaw, 0.0]})


# ───────────────────────── 장면 구성 ─────────────────────────

func _build_environment() -> void:
	var sky_material := ShaderMaterial.new()
	sky_material.shader = SkyShader
	var sky := Sky.new()
	sky.sky_material = sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.32, 0.38, 0.5)
	environment.ambient_light_energy = 0.45
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.glow_enabled = true
	environment.glow_intensity = 0.9
	environment.glow_strength = 1.05
	environment.glow_bloom = 0.08
	environment.glow_hdr_threshold = 1.0
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)

	_camera = Camera3D.new()
	_camera.fov = 50.0
	_camera.near = 0.05
	_camera.far = 8000.0
	add_child(_camera)
	_camera.make_current()

	var sunlight := OmniLight3D.new()
	sunlight.omni_range = 4000.0
	sunlight.omni_attenuation = 0.0
	sunlight.light_energy = 2.4
	sunlight.light_color = Color(1.0, 0.97, 0.9)
	sunlight.shadow_enabled = false
	add_child(sunlight)


func _build_system() -> void:
	_system = Node3D.new()
	_system.name = "System"
	add_child(_system)
	var catalog: RefCounted = _session.catalog
	for id: String in catalog.ids():
		var body: Dictionary = catalog.get_body(id)
		if not _session.ephemeris.has_position(id):
			_star_ids.append(id)
			continue
		var radius: float = SpaceScale.body_radius(body.get("radius_km"))
		var pivot := Node3D.new()
		pivot.name = id.replace(".", "_")
		_system.add_child(pivot)
		var sphere := SphereMesh.new()
		sphere.radius = 1.0
		sphere.height = 2.0
		sphere.radial_segments = 64
		sphere.rings = 32
		var mesh := MeshInstance3D.new()
		mesh.mesh = sphere
		mesh.scale = Vector3.ONE * radius
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if id == "sol":
			mesh.material_override = BodyStyle.sun_material()
			pivot.add_child(BodyStyle.glow_quad(radius * 7.5, Color(1.0, 0.72, 0.35), 0.75, 2.6))
			pivot.add_child(BodyStyle.glow_quad(radius * 3.2, Color(1.0, 0.92, 0.7), 1.1, 1.6))
		else:
			mesh.material_override = BodyStyle.planet_material(id)
			var look: Dictionary = BodyStyle.style(id)
			mesh.rotation_degrees = Vector3(0.0, 0.0, float(look.get("tilt", 0.0)))
			if look.has("ring"):
				var quad := QuadMesh.new()
				quad.size = Vector2(radius * 4.6, radius * 4.6)
				var ring := MeshInstance3D.new()
				ring.mesh = quad
				ring.material_override = BodyStyle.ring_material(look["ring"])
				ring.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
				ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				var tilt := Node3D.new()
				tilt.rotation_degrees = Vector3(0.0, 0.0, float(look.get("tilt", 0.0)))
				tilt.add_child(ring)
				pivot.add_child(tilt)
		pivot.add_child(mesh)
		_bodies[id] = {"id": id, "body": body, "node": pivot, "radius": radius, "parent": body.get("parent_id"), "kind": body["kind"]}
		_order.append(id)
	var jd: float = _session.current_jd()
	for id: String in _order:
		var entry: Dictionary = _bodies[id]
		if entry["kind"] != "planet":
			continue
		var points := PackedVector3Array()
		for point: PackedFloat64Array in _session.ephemeris.orbit_points_km(id, jd, ORBIT_SEGMENTS):
			points.append(SpaceScale.compress(point, _session.ephemeris.au_km()))
		_system.add_child(_line_loop(points, Color(0.45, 0.68, 1.0, 0.42)))


func _build_stars() -> void:
	_stars = Node3D.new()
	_stars.name = "NearbyStars"
	_stars.visible = false
	add_child(_stars)
	var marker := Node3D.new()
	marker.add_child(BodyStyle.glow_quad(26.0, Color(1.0, 0.86, 0.5), 1.4, 2.2))
	marker.add_child(BodyStyle.glow_quad(8.0, Color(1.0, 0.98, 0.9), 2.2, 1.4))
	_stars.add_child(marker)
	for light_years: int in range(1, 10):
		var points := PackedVector3Array()
		for index: int in range(120):
			var angle := TAU * index / 120.0
			points.append(Vector3(cos(angle), 0.0, sin(angle)) * light_years * SpaceScale.LY_UNIT)
		var strong: bool = light_years % 2 == 0
		_stars.add_child(_line_loop(points, Color(0.45, 0.68, 1.0, 0.38 if strong else 0.16)))
	for id: String in _star_ids:
		var body: Dictionary = _session.catalog.get_body(id)
		var position_ly: PackedFloat64Array = _session.ephemeris.star_position_ly(id)
		if position_ly.is_empty():
			continue
		var at: Vector3 = SpaceScale.star_position(position_ly)
		var pivot := Node3D.new()
		pivot.position = at
		var color: Color = BodyStyle.star_color(id)
		pivot.add_child(BodyStyle.glow_quad(34.0, color, 1.3, 2.4))
		pivot.add_child(BodyStyle.glow_quad(9.0, Color.WHITE.lerp(color, 0.3), 2.4, 1.3))
		_stars.add_child(pivot)
		var foot := Vector3(at.x, 0.0, at.z)
		_stars.add_child(_line_strip(PackedVector3Array([at, foot]), Color(color.r, color.g, color.b, 0.55)))
		_stars.add_child(_line_strip(PackedVector3Array([Vector3.ZERO, foot]), Color(0.45, 0.68, 1.0, 0.28)))
		_bodies[id] = {"id": id, "body": body, "node": pivot, "radius": 4.0, "parent": null, "kind": "star", "nearby": true}


func _build_ship() -> void:
	_ship = ShipModel.new()
	_ship.name = "Ship"
	_ship.scale = Vector3.ONE * 0.85
	add_child(_ship)


func _build_ui() -> void:
	_ui = Control.new()
	_ui.name = "SpaceUI"
	_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_parent.add_child(_ui)

	_overlay = Overlay.new()
	_ui.add_child(_overlay)
	_label_layer = Control.new()
	_label_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_label_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_label_layer)
	var label_ids: Array = _order.duplicate()
	label_ids.append_array(_star_ids)
	for id: String in label_ids:
		if not _bodies.has(id):
			continue
		var chosen := id
		var tag := Button.new()
		tag.text = _session.catalog.short_name(id)
		tag.flat = true
		tag.focus_mode = Control.FOCUS_NONE
		tag.add_theme_font_size_override("font_size", 18)
		tag.add_theme_color_override("font_color", BodyStyle.kind_color(_bodies[id]["kind"]))
		tag.add_theme_color_override("font_hover_color", Color.WHITE)
		tag.add_theme_constant_override("outline_size", 5)
		tag.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		tag.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		tag.add_theme_stylebox_override("hover", Ui.box(Color(0.1, 0.2, 0.35, 0.6), 5, 6))
		tag.add_theme_stylebox_override("pressed", Ui.box(Color(0.1, 0.2, 0.35, 0.8), 5, 6))
		tag.pressed.connect(func() -> void: _select(chosen, false))
		_label_layer.add_child(tag)
		_labels[id] = tag

	# 왼쪽: 천체 목록과 보기 전환
	var left := Ui.panel()
	left.set_anchors_preset(Control.PRESET_TOP_LEFT)
	left.offset_left = 16
	left.offset_top = 96
	_ui.add_child(left)
	var list := Ui.vbox(4)
	left.add_child(list)
	list.add_child(Ui.label("천체 목록", 20, Color.WHITE))
	for id: String in _order:
		list.add_child(_list_button(id, "   └ " if _bodies[id]["kind"] == "moon" else ""))
	list.add_child(Ui.separator())
	list.add_child(Ui.label("인근 항성", 18, Ui.DIM))
	for id: String in _star_ids:
		if _bodies.has(id):
			list.add_child(_list_button(id, ""))
	list.add_child(Ui.separator())
	var ship_button := Ui.button("우주선 보기", func() -> void: _focus_ship(), 18)
	list.add_child(ship_button)
	_pilot_button = Ui.button("수동 조종 (V)", func() -> void: _toggle_pilot(), 18)
	_pilot_button.tooltip_text = "WASD 로 우주선을 직접 몰아 목적지 쪽으로 나아가면 출발합니다."
	list.add_child(_pilot_button)
	_stars_button = Ui.button("인근 항성 지도 (M)", func() -> void: _set_stars_mode(not _stars_mode), 18)
	list.add_child(_stars_button)

	# 오른쪽: 선택한 천체 정보
	_info = InfoPanel.new()
	_info.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_info.offset_top = 96
	_info.offset_right = -16
	_info.offset_left = -506
	_info.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_ui.add_child(_info)
	_info.setup(_session)
	_info.travel_requested.connect(func(body_id: String) -> void: _session.dispatch({"type": "TRAVEL", "body_id": body_id}))
	_info.land_requested.connect(func(body_id: String) -> void: _land(body_id))
	_info.resupply_requested.connect(func() -> void: _session.dispatch({"type": "RESUPPLY"}))
	_info.focus_requested.connect(func(body_id: String) -> void: _select(body_id, true))

	# 아래: 도움말, 축척 안내, 수동 조종 안내
	_help = Ui.panel(Ui.box(Ui.PANEL, 8, 14, Ui.LINE, 10))
	_help.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_help.offset_left = 16
	_help.offset_bottom = -52
	_help.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_help.add_child(Ui.label(HELP_TEXT, 17, Ui.TEXT))
	_help.visible = Settings.value("show_help")
	_ui.add_child(_help)

	_notice = Ui.label(SCALE_TEXT, 16, Ui.DIM)
	_notice.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_notice.offset_top = -40
	_notice.offset_bottom = -12
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.add_theme_constant_override("outline_size", 4)
	_notice.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_ui.add_child(_notice)

	_pilot_banner = Ui.panel(Ui.box(Color(0.05, 0.16, 0.12, 0.92), 8, 16, Ui.GOOD, 9))
	_pilot_banner.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_pilot_banner.offset_bottom = -70
	_pilot_banner.offset_left = -420
	_pilot_banner.offset_right = 420
	_pilot_banner.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_pilot_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	var banner_text := Ui.label("수동 조종 중 — W/S 전진·후진, A/D 회전, Q/E 하강·상승, Space 정지. 달·화성·지구 쪽으로 나아가면 그곳으로 출발합니다.", 18, Ui.TEXT)
	banner_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	banner_text.custom_minimum_size.x = 800
	banner_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pilot_banner.add_child(banner_text)
	_pilot_banner.visible = false
	_ui.add_child(_pilot_banner)


func _list_button(id: String, prefix: String) -> Button:
	var chosen := id
	var entry := Ui.button(prefix + _session.catalog.short_name(id), func() -> void: _select(chosen, true), 18)
	entry.alignment = HORIZONTAL_ALIGNMENT_LEFT
	entry.custom_minimum_size.x = 210
	entry.add_theme_stylebox_override("normal", Ui.box(Color(0, 0, 0, 0), 5, 10, Color(0, 0, 0, 0), 4))
	entry.add_theme_stylebox_override("hover", Ui.box(Ui.BUTTON_HOVER, 5, 10, Color(0, 0, 0, 0), 4))
	entry.add_theme_stylebox_override("pressed", Ui.box(Ui.BUTTON_PRESSED, 5, 10, Color(0, 0, 0, 0), 4))
	_list_buttons[id] = entry
	return entry


func _restore_pose() -> void:
	var ship: Dictionary = _state["ship"]
	var stored: Array = ship["local_pose"].get("position", [0.0, 0.0, 0.0])
	var offset := Vector3(float(stored[0]), float(stored[1]), float(stored[2])) if stored.size() >= 3 else Vector3.ZERO
	if offset.length() < 0.05:
		offset = _parking_offset(ship["body_id"], Vector3(1.0, 0.25, 0.6))
	_ship_offset = offset
	_flight_start = offset
	var rotation: Array = ship["local_pose"].get("rotation", [0.0, 0.0, 0.0])
	_ship_yaw = float(rotation[1]) if rotation.size() >= 2 else 0.0


# ───────────────────────── 매 프레임 ─────────────────────────

func _process(delta: float) -> void:
	_travel_cooldown = maxf(_travel_cooldown - delta, 0.0)
	_hint_cooldown = maxf(_hint_cooldown - delta, 0.0)
	_update_world(delta)
	_update_camera(delta)
	_update_labels()
	_panel_cooldown -= delta
	if _panel_cooldown <= 0.0:
		_refresh_panels(false)


func _update_world(delta: float) -> void:
	var jd: float = _session.current_jd()
	var ephemeris: RefCounted = _session.ephemeris
	for id: String in _order:
		var entry: Dictionary = _bodies[id]
		var pivot: Node3D = entry["node"]
		if id == "sol":
			continue
		if entry["kind"] == "moon":
			var parent: Dictionary = _bodies[entry["parent"]]
			pivot.position = parent["node"].position + SpaceScale.satellite_offset(
					ephemeris.relative_position_km(id, jd), parent["radius"])
		else:
			pivot.position = SpaceScale.compress(ephemeris.position_km(id, jd), ephemeris.au_km())
	_update_moon_orbit(jd)
	_update_ship(delta)


func _update_moon_orbit(jd: float) -> void:
	var tick: int = int(_state["tick"])
	if _bodies.has("sol.earth.moon") and (_moon_orbit == null or absi(tick - _moon_orbit_tick) >= 240):
		_moon_orbit_tick = tick
		if _moon_orbit != null:
			_moon_orbit.queue_free()
		var parent: Dictionary = _bodies["sol.earth"]
		var points := PackedVector3Array()
		for point: PackedFloat64Array in _session.ephemeris.orbit_points_km("sol.earth.moon", jd, 96):
			points.append(SpaceScale.satellite_offset(point, parent["radius"]))
		_moon_orbit = _line_loop(points, Color(0.8, 0.82, 0.9, 0.4))
		_system.add_child(_moon_orbit)
	if _moon_orbit != null:
		_moon_orbit.position = _bodies["sol.earth"]["node"].position


func _update_ship(delta: float) -> void:
	var ship: Dictionary = _state["ship"]
	var previous := _ship_position
	var thrust := 0.0
	if ship["mode"] == Schema.FLIGHT and ship["origin_id"] != null:
		var total: float = maxf(float(ship["travel_ticks_total"]), 1.0)
		var progress := clampf(1.0 - (float(ship["travel_ticks_remaining"]) - _session.router.tick_fraction()) / total, 0.0, 1.0)
		var eased := progress * progress * progress * (progress * (progress * 6.0 - 15.0) + 10.0)
		var origin := _body_position(str(ship["origin_id"]))
		var target := _body_position(str(ship["destination_id"]))
		var start := origin + _flight_start
		var finish := target + _parking_offset(str(ship["destination_id"]), origin - target)
		var arc := Vector3.UP * sin(PI * eased) * minf(start.distance_to(finish) * 0.07, 5.0)
		if _pilot:
			var steer := Vector2(Input.get_axis("u360_left", "u360_right"), Input.get_axis("u360_back", "u360_forward"))
			_weave = _weave.lerp(steer * 1.6, 1.0 - exp(-3.0 * delta))
		else:
			_weave = _weave.lerp(Vector2.ZERO, 1.0 - exp(-3.0 * delta))
		var heading := (finish - start).normalized() if start.distance_to(finish) > 0.01 else Vector3.FORWARD
		var side := heading.cross(Vector3.UP).normalized()
		var fade := sin(PI * progress)
		_ship_position = start.lerp(finish, eased) + arc + (side * _weave.x + Vector3.UP * _weave.y) * fade
		thrust = 0.35 + 0.65 * fade
	else:
		var center := _body_position(ship["body_id"])
		if _pilot and not _stars_mode and not _main.overlay_open():
			thrust = _pilot_step(delta, ship)
		else:
			_ship_velocity = _ship_velocity.lerp(Vector3.ZERO, 1.0 - exp(-4.0 * delta))
			_ship_offset = _ship_offset.rotated(Vector3.UP, delta * 0.1)
			var tangent := Vector3.UP.cross(_ship_offset).normalized()
			if tangent.length() > 0.5:
				_ship_yaw = atan2(-tangent.x, -tangent.z)
		_ship_position = center + _ship_offset
	var moved := _ship_position - previous
	if ship["mode"] == Schema.FLIGHT and moved.length() > 0.0005:
		_ship_forward = _ship_forward.lerp(moved.normalized(), 1.0 - exp(-6.0 * delta)).normalized()
	elif ship["mode"] != Schema.FLIGHT:
		_ship_forward = Vector3(-sin(_ship_yaw), 0.0, -cos(_ship_yaw))
	_ship.position = _ship_position
	if _ship_forward.length() > 0.5 and absf(_ship_forward.dot(Vector3.UP)) < 0.98:
		_ship.look_at(_ship_position + _ship_forward, Vector3.UP)
	_ship.visible = not _stars_mode
	_ship.call("set_thrust", thrust)


## 수동 조종 한 프레임. 엔진 출력을 돌려준다.
func _pilot_step(delta: float, ship: Dictionary) -> float:
	var turn := Input.get_axis("u360_right", "u360_left")
	var drive := Input.get_axis("u360_back", "u360_forward")
	var lift := Input.get_axis("u360_down", "u360_up")
	_ship_yaw += turn * 1.9 * delta
	var forward := Vector3(-sin(_ship_yaw), 0.0, -cos(_ship_yaw))
	_ship_velocity += (forward * drive + Vector3.UP * lift) * PILOT_ACCELERATION * delta
	if Input.is_action_pressed("u360_brake"):
		_ship_velocity = _ship_velocity.lerp(Vector3.ZERO, 1.0 - exp(-7.0 * delta))
	else:
		_ship_velocity = _ship_velocity.lerp(Vector3.ZERO, 1.0 - exp(-0.7 * delta))
	if _ship_velocity.length() > PILOT_MAX_SPEED:
		_ship_velocity = _ship_velocity.normalized() * PILOT_MAX_SPEED
	_ship_offset += _ship_velocity * delta
	var radius: float = _bodies[ship["body_id"]]["radius"]
	if _ship_offset.length() < radius * 1.15:
		_ship_offset = _ship_offset.normalized() * radius * 1.15
		_ship_velocity = _ship_velocity.slide(_ship_offset.normalized())
	_check_departure(ship)
	return clampf(absf(drive) + absf(lift) * 0.6, 0.0, 1.0)


## 수동 조종으로 다른 천체에 다가가거나 현재 천체를 벗어나면 TRAVEL 명령을 보낸다.
func _check_departure(ship: Dictionary) -> void:
	if _travel_cooldown > 0.0 or _ship_velocity.length() < 0.4:
		return
	var here: Vector3 = _body_position(ship["body_id"]) + _ship_offset
	var heading := _ship_velocity.normalized()
	var best := ""
	var best_alignment := 0.8
	for id: String in _session.balance.route_bodies():
		if id == ship["body_id"] or not _bodies.has(id) or _session.balance.route(ship["body_id"], id).is_empty():
			continue
		var to_body: Vector3 = _body_position(id) - here
		var alignment := heading.dot(to_body.normalized())
		if to_body.length() < float(_bodies[id]["radius"]) * 2.2 + 0.6 and alignment > 0.2:
			best = id
			break
		if alignment > best_alignment:
			best_alignment = alignment
			best = id
	var leash: float = float(_bodies[ship["body_id"]]["radius"]) * 2.0 + LEASH
	var outside := _ship_offset.length() > leash
	var approaching := not best.is_empty() and (_body_position(best) - here).length() < float(_bodies[best]["radius"]) * 2.2 + 0.6
	if not approaching and not outside:
		return
	if best.is_empty():
		_ship_offset = _ship_offset.normalized() * leash
		_ship_velocity = _ship_velocity.slide(_ship_offset.normalized()) * 0.5
		if _hint_cooldown <= 0.0:
			_hint_cooldown = 4.0
			_main.toast("이 방향에는 갈 수 있는 곳이 없습니다. 달·화성·지구 쪽으로 나아가세요.", "warm")
		return
	_travel_cooldown = 2.5
	var result: Dictionary = _session.dispatch({"type": "TRAVEL", "body_id": best})
	if not result["ok"]:
		_ship_offset = _ship_offset.normalized() * minf(_ship_offset.length(), leash)
		_ship_velocity = -_ship_velocity * 0.4


func _update_camera(delta: float) -> void:
	var smoothing := 1.0 - exp(-9.0 * delta)
	_camera_distance = lerpf(_camera_distance, _camera_distance_target, smoothing)
	_camera_offset = _camera_offset.lerp(Vector3.ZERO, 1.0 - exp(-5.0 * delta))
	var target := _focus_point()
	_camera_point = target + _camera_offset
	if _pilot and not _stars_mode:
		var back := -_ship_forward
		var chase := _ship_position + back * 3.4 + Vector3.UP * 1.25
		_camera.position = _camera.position.lerp(chase, 1.0 - exp(-6.0 * delta))
		_camera.look_at(_ship_position + _ship_forward * 2.5, Vector3.UP)
		return
	var direction := Vector3(cos(_camera_pitch) * sin(_camera_yaw), sin(_camera_pitch), cos(_camera_pitch) * cos(_camera_yaw))
	_camera.position = _camera_point + direction * _camera_distance
	_camera.look_at(_camera_point, Vector3.UP)


func _update_labels() -> void:
	var viewport_size: Vector2 = _label_layer.size
	var placed: Array = []
	var ordered: Array = _bodies.keys()
	ordered.sort_custom(func(a: String, b: String) -> bool: return _label_priority(a) > _label_priority(b))
	for id: String in ordered:
		var entry: Dictionary = _bodies[id]
		var tag: Button = _labels.get(id)
		if tag == null:
			continue
		var in_layer: bool = entry.get("nearby", false) == _stars_mode
		if id == "sol":
			in_layer = true
		var world: Vector3 = Vector3.ZERO if (id == "sol" and _stars_mode) else entry["node"].global_position
		if not in_layer or _camera.is_position_behind(world):
			tag.visible = false
			continue
		var screen: Vector2 = _camera.unproject_position(world)
		var radius_px := _screen_radius(world, 9.0 if (id == "sol" and _stars_mode) else float(entry["radius"]))
		var size: Vector2 = tag.size
		var at := Vector2(screen.x - size.x * 0.5, screen.y + radius_px + 2.0)
		var rect := Rect2(at, size)
		var blocked := screen.x < -50.0 or screen.y < 60.0 or screen.x > viewport_size.x + 50.0 or screen.y > viewport_size.y
		for other: Rect2 in placed:
			if rect.intersects(other.grow(2.0)):
				blocked = true
				break
		tag.visible = not blocked
		if blocked:
			continue
		placed.append(rect)
		tag.position = at
		if _stars_mode and entry.get("nearby", false):
			tag.text = "%s  %.2f 광년" % [_session.catalog.short_name(id), float(entry["body"]["distance_ly"])]
		elif _stars_mode and id == "sol":
			tag.text = "태양 (우리 태양계)"
		else:
			tag.text = _session.catalog.short_name(id)
	_update_overlay()


func _update_overlay() -> void:
	var ship: Dictionary = _state["ship"]
	_overlay.selection = {}
	_overlay.destination = {}
	_overlay.ship = {}
	_overlay.route = PackedVector2Array()
	if _bodies.has(_selected):
		var entry: Dictionary = _bodies[_selected]
		var visible_here: bool = entry.get("nearby", false) == _stars_mode
		var world: Vector3 = entry["node"].global_position
		if visible_here and not _camera.is_position_behind(world):
			_overlay.selection = {"position": _camera.unproject_position(world), "radius": _screen_radius(world, float(entry["radius"]))}
	if _stars_mode:
		return
	if not _camera.is_position_behind(_ship_position):
		var ship_screen: Vector2 = _camera.unproject_position(_ship_position)
		_overlay.ship = {"position": ship_screen, "show_marker": _screen_radius(_ship_position, 0.45) < 14.0 and not _pilot,
				"label": "우주선"}
		if ship["mode"] == Schema.FLIGHT and ship["destination_id"] != null:
			var target: Vector3 = _body_position(str(ship["destination_id"]))
			if not _camera.is_position_behind(target):
				var target_screen: Vector2 = _camera.unproject_position(target)
				_overlay.destination = {"position": target_screen, "radius": _screen_radius(target, float(_bodies[str(ship["destination_id"])]["radius"]))}
				var points := PackedVector2Array()
				for index: int in range(25):
					points.append(ship_screen.lerp(target_screen, index / 24.0))
				_overlay.route = points


func _refresh_panels(force: bool) -> void:
	_panel_cooldown = 0.25
	if force:
		_info.invalidate()
	if _selected.is_empty() or not _session.catalog.has_body(_selected):
		_info.visible = false
	else:
		_info.show_body(_state, _selected)
	for id: String in _list_buttons:
		var entry: Button = _list_buttons[id]
		var color: Color = Ui.TEXT
		if id == _selected:
			color = Ui.ACCENT
		elif id == _state["ship"]["body_id"]:
			color = Ui.GOOD
		entry.add_theme_color_override("font_color", color)
	_pilot_button.text = "수동 조종 끄기 (V)" if _pilot else "수동 조종 (V)"
	_pilot_button.add_theme_color_override("font_color", Ui.GOOD if _pilot else Ui.TEXT)
	_stars_button.text = "태양계로 돌아가기 (M)" if _stars_mode else "인근 항성 지도 (M)"
	_pilot_banner.visible = _pilot and not _stars_mode
	_notice.text = STARS_TEXT if _stars_mode else SCALE_TEXT
	_help.visible = Settings.value("show_help")


# ───────────────────────── 입력 ─────────────────────────

func _unhandled_input(event: InputEvent) -> void:
	if _main.overlay_open():
		return
	if event is InputEventMouseButton:
		var button: InputEventMouseButton = event
		if button.button_index == MOUSE_BUTTON_WHEEL_UP and button.pressed:
			_zoom(0.87)
		elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN and button.pressed:
			_zoom(1.15)
		elif button.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			if button.pressed:
				_dragging = true
				_drag_travel = 0.0
			else:
				if _dragging and _drag_travel < 7.0 and button.button_index == MOUSE_BUTTON_LEFT:
					_pick(button.position, button.double_click)
				_dragging = false
			if button.button_index == MOUSE_BUTTON_LEFT and button.double_click and button.pressed:
				_pick(button.position, true)
	elif event is InputEventMouseMotion and _dragging:
		var motion: InputEventMouseMotion = event
		_drag_travel += motion.relative.length()
		_camera_yaw -= motion.relative.x * 0.0055
		_camera_pitch = clampf(_camera_pitch + motion.relative.y * 0.0055, -1.45, 1.45)
	elif event.is_action_pressed("u360_focus"):
		if _selected.is_empty():
			_focus_ship()
		else:
			_select(_selected, true)
	elif event.is_action_pressed("u360_pilot"):
		_toggle_pilot()
	elif event.is_action_pressed("u360_stars"):
		_set_stars_mode(not _stars_mode)
	elif event.is_action_pressed("u360_help"):
		Settings.set_value("show_help", not Settings.value("show_help"))
		_refresh_panels(false)


func _zoom(factor: float) -> void:
	var lower := 60.0 if _stars_mode else MIN_DISTANCE
	var upper := 1400.0 if _stars_mode else MAX_DISTANCE
	_camera_distance_target = clampf(_camera_distance_target * factor, lower, upper)


func _pick(screen: Vector2, focus: bool) -> void:
	var best := ""
	var best_distance := 1.0e9
	for id: String in _bodies:
		var entry: Dictionary = _bodies[id]
		if entry.get("nearby", false) != _stars_mode:
			continue
		var world: Vector3 = entry["node"].global_position
		if _camera.is_position_behind(world):
			continue
		var distance: float = _camera.unproject_position(world).distance_to(screen)
		var reach := maxf(_screen_radius(world, float(entry["radius"])) + 6.0, 24.0)
		if distance < reach and distance < best_distance:
			best_distance = distance
			best = id
	if not best.is_empty():
		_select(best, focus)
	elif not _stars_mode and not _camera.is_position_behind(_ship_position) \
			and _camera.unproject_position(_ship_position).distance_to(screen) < 26.0:
		_focus_ship()


func _select(id: String, focus: bool) -> void:
	if not _bodies.has(id):
		return
	_selected = id
	var nearby: bool = _bodies[id].get("nearby", false)
	if focus:
		if nearby != _stars_mode:
			_set_stars_mode(nearby)
		if not nearby:
			var before := _camera_point
			_focus = "body:%s" % id
			_camera_offset = before - _focus_point()
			_camera_distance_target = clampf(float(_bodies[id]["radius"]) * 6.0 + 3.0, MIN_DISTANCE, 60.0)
			_pilot = false
	_refresh_panels(true)


func _focus_ship() -> void:
	_set_stars_mode(false)
	var before := _camera_point
	_focus = "ship"
	_camera_offset = before - _focus_point()
	_camera_distance_target = clampf(_camera_distance_target, 4.0, 14.0)
	_refresh_panels(false)


func _toggle_pilot() -> void:
	_pilot = not _pilot
	if _pilot:
		_set_stars_mode(false)
		_focus = "ship"
		_ship_velocity = Vector3.ZERO
	else:
		_camera_offset = Vector3.ZERO
		_camera_distance_target = clampf(_camera_distance_target, 5.0, 14.0)
	_refresh_panels(false)


func _set_stars_mode(enabled: bool) -> void:
	if enabled == _stars_mode:
		return
	_stars_mode = enabled
	_system.visible = not enabled
	_stars.visible = enabled
	if enabled:
		_pilot = false
		_saved_system_distance = _camera_distance_target
		_camera_distance_target = STARS_DISTANCE
		_camera_distance = STARS_DISTANCE * 0.6
		_camera_offset = Vector3.ZERO
		_camera_pitch = maxf(_camera_pitch, 0.55)
	else:
		_camera_distance_target = _saved_system_distance
		_camera_distance = minf(_saved_system_distance * 3.0, MAX_DISTANCE)
		_camera_offset = Vector3.ZERO
		if _bodies.has(_selected) and _bodies[_selected].get("nearby", false):
			_selected = _state["ship"]["body_id"]
	_refresh_panels(true)


func _land(body_id: String) -> void:
	prepare_save()
	_session.dispatch({"type": "LAND", "body_id": body_id})


# ───────────────────────── 도우미 ─────────────────────────

func _focus_point() -> Vector3:
	if _stars_mode:
		return Vector3.ZERO
	if _focus == "ship":
		return _ship_position
	var id := _focus.trim_prefix("body:")
	return _body_position(id)


func _body_position(id: String) -> Vector3:
	if _bodies.has(id) and not _bodies[id].get("nearby", false):
		return _bodies[id]["node"].position
	return Vector3.ZERO


func _parking_offset(body_id: String, toward: Vector3) -> Vector3:
	var radius: float = float(_bodies[body_id]["radius"]) if _bodies.has(body_id) else 1.0
	var direction := toward.normalized() if toward.length() > 0.001 else Vector3(1.0, 0.0, 0.0)
	direction = (direction * 0.9 + Vector3.UP * 0.28).normalized()
	return direction * (radius * 1.6 + 0.45)


func _screen_radius(world: Vector3, radius: float) -> float:
	var distance := _camera.global_position.distance_to(world)
	if distance < 0.001:
		return 0.0
	var viewport_height: float = _label_layer.size.y if _label_layer != null else 1080.0
	return radius / (distance * tan(deg_to_rad(_camera.fov) * 0.5)) * viewport_height * 0.5


func _label_priority(id: String) -> int:
	if id == _selected:
		return 100
	if id == _state["ship"]["body_id"] or id == _state["ship"]["destination_id"]:
		return 90
	var kind: String = _bodies[id]["kind"]
	if id == "sol":
		return 80
	return 50 if kind == "planet" else (40 if kind == "star" else 20)


func _line_loop(points: PackedVector3Array, color: Color) -> MeshInstance3D:
	var closed := points.duplicate()
	if closed.size() > 0:
		closed.append(closed[0])
	return _line_strip(closed, color)


func _line_strip(points: PackedVector3Array, color: Color) -> MeshInstance3D:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINE_STRIP, arrays)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance
