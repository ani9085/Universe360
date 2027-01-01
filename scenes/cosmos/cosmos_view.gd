extends Node3D
## 우주 지도이자 배달선의 창밖. 떠 있을 때, 지도를 펼쳤을 때, 날아가는 동안의 화면을 모두 맡는다.
##
## 넓이는 여덟 단계(STOPS)로 이어진다. 아래 두 단계는 한 식구를 줄여 그린 그림(system_scene.gd)이고,
## 그 위는 태양을 가운데 둔 진짜 축척의 지도(deep_map.gd)이다. 화면은 상태를 고치지 않고 명령만 보낸다.

const Say := preload("res://src/core/say.gd")
const Exo := preload("res://src/catalog/exo_catalog.gd")
const Own := preload("res://src/content/own_world.gd")
const Schema := preload("res://src/contracts/schema.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Settings := preload("res://src/ui/settings.gd")
const Finish := preload("res://src/ui/finish.gd")
const Touch := preload("res://src/ui/touch.gd")
const Korean := preload("res://src/core/korean.gd")
const Clay := preload("res://scenes/common/clay.gd")
const Flame := preload("res://scenes/common/flame.gd")
const Cosmos := preload("res://src/catalog/cosmos.gd")
const BodyStyle := preload("res://scenes/space/body_style.gd")
const SpaceScale := preload("res://scenes/space/space_scale.gd")
const SystemScene := preload("res://scenes/cosmos/system_scene.gd")
const DeepMap := preload("res://scenes/cosmos/deep_map.gd")
const Ribbon := preload("res://scenes/cosmos/ribbon.gd")
const Labels := preload("res://scenes/cosmos/chart_labels.gd")
const Ruler := preload("res://scenes/cosmos/ruler.gd")
const PlaceCard := preload("res://scenes/cosmos/place_card.gd")
const PlaceNotes := preload("res://scenes/cosmos/place_notes.gd")
const Maker := preload("res://src/content/maker.gd")
const HoleFall := preload("res://scenes/cosmos/hole_fall.gd")
const Flight := preload("res://scenes/cosmos/flight.gd")
const Games := preload("res://scenes/games/registry.gd")
const LostMail := preload("res://src/content/lost_mail.gd")

const STOPS := [
	{"id": "near"}, {"id": "family"},
	{"id": "stars", "name": "이웃 별", "zoom": 1.95, "size": "90광년"},
	{"id": "arm", "name": "오리온팔", "zoom": 3.5, "size": "3천 광년"},
	{"id": "galaxy", "name": "우리 은하", "zoom": 4.85, "size": "7만 광년"},
	{"id": "group", "name": "이웃 은하", "zoom": 6.45, "size": "280만 광년"},
	{"id": "web", "name": "은하 그물", "zoom": 8.7, "size": "5억 광년"},
	{"id": "all", "name": "보이는 우주", "zoom": 10.75, "size": "465억 광년"},
]
const DEEP_AWAY := 10.0
const DEEP_YAW := -1.2         ## 케플러가 바라본 하늘과 안드로메다가 왼쪽에, 은하 가운데가 저 너머에 오는 방향
const LEVELS := {"near": [-1.0, 2.7], "milkyway": [2.3, 5.3], "galaxies": [5.0, 9.4]}   ## 표지마다 보일 넓이

var camera: Camera3D
var system: Node3D
var deep: Node3D
var flight: Node3D
var fall: Node                 ## 블랙홀에 끌려가는 길
var ship: Node3D
var tail: MeshInstance3D
var flame: MeshInstance3D         ## 날아가는 동안의 불꽃
var light: DirectionalLight3D
var labels: Control
var ruler: Control
var card: Control
var pick := ""                 ## 고른 것. 천체 id | mark:<표지> | host:<번호> | voyager1
var place := ""                ## 지금 있는 천체
var leaving := false
var _session: RefCounted
var _main: Node
var _ui: Control
var _notes: RefCounted
var _blind: ColorRect
var _route: MeshInstance3D
var _is_deep := false
var _focus_id := ""
var _focus := Vector3.ZERO
var _yaw := 0.7
var _yaw_to := 0.7
var _tilt := 0.5
var _tilt_to := 0.5
var _reach := 100.0
var _reach_to := 100.0
var _zoom_to := 1.75
var _lon := 1.0                ## 배달선이 떠 있는 자리(경도·위도, 라디안)
var _lat := 0.2
var _head := Vector3.RIGHT
var _steered := 0.0
var _press_at := Vector2.INF
var _moved := 0.0
var _mode := ""
var _land_words := ""            ## 막 닿은 곳에서 할 일(아래 가운데에 적는다)
var _root_spots: Dictionary = {}
var _help_key := ""
var _quality_wait := 0.0
var _sunk := 0.0               ## 블랙홀 쪽으로 내려간 걸음(0~2). 걸음이 바뀌면 미끄러지듯 따라간다
var _dived := 0.0              ## 까만 원으로 떨어진 만큼(0~1)
var _own_turn := -1            ## 지금 화면의 내 별을 그린 때(own_world.gd 의 turn)


func setup(session: RefCounted, ui: Control, main: Node) -> void:
	_session = session
	_main = main
	_ui = ui
	_notes = PlaceNotes.new(session)
	_build_stage()
	_build_paper()
	fall = HoleFall.new().setup(self, session, main)
	add_child(fall)
	var state: Dictionary = session.state()
	place = state["ship"]["body_id"]
	_mode = state["ship"]["mode"]
	if _mode == Schema.FLIGHT:
		_begin_flight(state)
		return
	_arrive(state)
	if _mode == Schema.ORBIT:
		_restore_pose(state)


func _exit_tree() -> void:
	if get_viewport() != null:
		get_viewport().scaling_3d_scale = Settings.sharpness()


func _build_stage() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#04070f")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#7f93b8")
	environment.ambient_light_energy = 0.62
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
	camera.fov = 40.0
	camera.near = 0.02
	camera.far = 6400.0
	add_child(camera)
	camera.make_current()
	light = DirectionalLight3D.new()
	light.light_energy = 1.25
	light.light_color = Color("#fff1dc")
	add_child(light)
	ship = Node3D.new()
	ship.add_child(Clay.prop("ship"))
	tail = BodyStyle.glow_quad(3.4, Color("#ffc27a"), 0.9, 2.2)
	tail.position = Vector3(0, -0.5, 0)
	ship.add_child(tail)
	flame = Flame.make(0.92, 3.6)
	flame.position.y = 0.36
	flame.visible = false
	ship.add_child(flame)
	add_child(ship)
	_route = Ribbon.new().setup(Ui.POSTBOX, 5.0, 1)
	_route.paint.set_shader_parameter("second", Color("#6f9fd8"))
	_route.paint.set_shader_parameter("march", 0.0 if Settings.value("calm") else 0.7)
	var arc := PackedVector3Array()
	for step: int in range(97):
		var t := step / 96.0
		arc.append(Vector3(t, sin(PI * t), 0))
	_route.draw_line(arc)
	add_child(_route)
	_route.visible = false


func _build_paper() -> void:
	_blind = ColorRect.new()
	_blind.color = Color(Ui.NIGHT, 0.0)
	Ui.full(_blind)
	_ui.add_child(_blind)
	labels = Labels.new()
	labels.left_edge = 420.0
	labels.right_edge = 490.0
	_ui.add_child(labels)
	ruler = Ruler.new().setup(STOPS.size())
	ruler.chosen.connect(func(stop: int) -> void: go_stop(stop))
	_ui.add_child(ruler)
	card = PlaceCard.new()
	card.browsed.connect(browse)
	_ui.add_child(card)
	for index: int in range(2, STOPS.size()):
		ruler.name_row(index, Say.t(STOPS[index]["name"]), Say.t(STOPS[index]["size"]))


# ───────────────────────── 상태 ─────────────────────────

func on_state(state: Dictionary) -> void:
	var now: Dictionary = state["ship"]
	var mode: String = now["mode"]
	if mode == Schema.FLIGHT:
		if flight == null:
			place = now["body_id"]
			_begin_flight(state)
		elif not flight.refresh(state):
			# 구하러 온 이웃이 다른 곳으로 데려간다: 새 길을 짓는다
			flight.finish()
			remove_child(flight)
			flight.queue_free()
			_begin_flight(state)
			blink()
		_mode = mode
		return
	var landed_here := flight != null
	if landed_here:
		_end_flight()
	var moved: bool = now["body_id"] != place
	place = now["body_id"]
	if moved or landed_here:
		_arrive(state)
	elif system != null and system.root_id == Own.STAR and _own_turn != Own.turn:
		var deep_now := _is_deep
		_show_system(Own.STAR)              # 별을 다시 빚었거나 철이 바뀌었다
		if deep_now:
			_show_deep()
	_mode = mode
	_refresh_card()


## 어딘가에 막 닿았거나 지도를 막 펼쳤을 때.
func _arrive(state: Dictionary) -> void:
	var post: Dictionary = _session.bond.delivery(state)
	if state["ship"]["mode"] == Schema.SURFACE and not post.is_empty() and post["to"] != place:
		# 바로 떠날 수 없으면, 할 일 종이가 먼저 들르라는 마을을 고른다
		var stop: String = _session.navigation.stopover(state)
		pick = str(post["to"]) if stop.is_empty() else stop
		_frame_pick()
		_settle()
	else:
		pick = place
		go_stop(0)
		_face_day()
		_settle()
	_refresh_card()


func on_sheet_closed() -> void:
	_show_papers(flight == null)
	_refresh_card()


## 지도 위의 종이와 이름표를 한꺼번에 보이거나 감춘다.
func _show_papers(on: bool) -> void:
	labels.visible = on
	ruler.visible = on
	if not on:
		card.hide_card()


func prepare_save() -> void:
	if _mode != Schema.ORBIT:
		return
	_session.dispatch({"type": "SET_POSE", "position": [ship.position.x, ship.position.y, ship.position.z], "rotation": [_lat, _lon, 0.0]})


## 끄기 전에 배가 떠 있던 자리로 돌아가, 배가 있는 쪽에서 바라본다.
func _restore_pose(state: Dictionary) -> void:
	var turned: Array = state["ship"]["local_pose"].get("rotation", [0.0, 0.0, 0.0])
	if turned.size() < 2:
		return
	if absf(float(turned[0])) + absf(float(turned[1])) > 0.001:
		_lat = clampf(float(turned[0]), -1.1, 1.1)
		_lon = float(turned[1])
		_yaw_to = _lon + 0.42 if system.kind == "blackhole" else _lon - 0.3
		_settle()


## 눈앞의 것을 바로 제자리에(부드럽게 옮기지 않고) 놓는다.
func _settle() -> void:
	_yaw = _yaw_to
	_tilt = _tilt_to
	if not _is_deep:
		_reach = _reach_to * (1.0 if Settings.value("calm") else 1.35)
		_focus = system.spot(_focus_id)
	else:
		deep.zoom = _zoom_to


# ───────────────────────── 넓이 ─────────────────────────

## 고른 것이 천체이면 그것, 아니면 지금 있는 곳.
func body_pick() -> String:
	return pick if _session.catalog.has_body(pick) else place


func go_stop(stop: int) -> void:
	if stop < 0 and _by_hole():
		fall.pull(HoleFall.PULL)
		_reach_to = _closest()
		return
	fall.let_go()
	stop = clampi(stop, 0, STOPS.size() - 1)
	if stop <= 1:
		var id := body_pick()
		var was_deep := _is_deep
		_show_system(_session.catalog.system_of(id))
		if stop == 0:
			_focus_id = id if system.bodies.has(id) else system.root_id
			_reach_to = near_reach(_focus_id)
			_tilt_to = 0.24 if system.kind == "blackhole" else 0.2
			if was_deep:
				_face_day()
		else:
			_focus_id = system.root_id
			_reach_to = family_reach()
			_tilt_to = 0.2 if system.kind == "blackhole" else 0.72
		if was_deep:
			_focus = system.spot(_focus_id)
			_reach = _reach_to * 3.0
	else:
		if not _is_deep:
			_yaw_to = DEEP_YAW
			_yaw = DEEP_YAW - 0.35
		_show_deep()
		_zoom_to = STOPS[stop]["zoom"]
		_tilt_to = 0.85 if stop in [3, 4] else 0.5
	_refresh_help()
	_refresh_card()


func near_reach(id: String) -> float:
	if system.kind == "blackhole":
		return 18.5
	return system.own_radius(id) * (6.2 if BodyStyle.style(id).has("ring") else 5.2)


func family_reach() -> float:
	if system.kind == "blackhole":
		return 34.0
	return maxf(system.reach * 3.0, 14.0)


func _show_system(root: String) -> void:
	var fresh: bool = system == null or system.root_id != root or (root == Own.STAR and _own_turn != Own.turn)
	_own_turn = Own.turn
	if fresh:
		if system != null:
			remove_child(system)
			system.queue_free()
		system = SystemScene.new()
		add_child(system)
		system.build(root, _session.catalog, _session.ephemeris, _session.current_jd())
	system.visible = true
	if deep != null:
		deep.visible = false
	if fresh or _is_deep:
		blink()
	_is_deep = false
	var count: int = system.bodies.size()
	ruler.name_row(0, Say.t("%s 곁") % Say.named(_short(body_pick())), "")
	ruler.name_row(1, _notes.family_name(root), _notes.family_size(root) if count > 1 else "")


func _show_deep() -> void:
	if deep == null:
		deep = DeepMap.new()
		add_child(deep)
		deep.build(root_at("andromeda"))
	if not _is_deep:
		blink()
		deep.zoom = 0.9 if system == null or system.root_id == "sol" else maxf(log(root_at(system.root_id).length()) / log(10.0) - 0.8, 0.9)
	deep.visible = true
	if system != null:
		system.visible = false
	_is_deep = true


## 화면이 바뀌는 사이를 짧게 가린다.
func blink(color: Color = Ui.NIGHT) -> void:
	_blind.color = color
	_blind.create_tween().tween_property(_blind, "color:a", 0.0, 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)


func zoom_by(notch: float) -> void:
	if _is_deep:
		_zoom_to = minf(_zoom_to + notch * 0.13, DeepMap.HIGHEST)
		if _zoom_to < DeepMap.LOWEST:
			go_stop(1)
			_reach_to = family_reach() * 1.4
			_reach = _reach_to * 1.8
		return
	var widest := family_reach() * (1.0 if system.kind == "blackhole" else 1.75)
	if notch < 0.0 and _by_hole() and _reach_to <= _closest() + 0.01:
		fall.pull(-notch)
	elif notch > 0.0:
		fall.let_go()
	_reach_to = maxf(_reach_to * pow(1.16, notch), _closest())
	if _reach_to > widest and notch > 0.0:
		_show_deep()
		_zoom_to = deep.zoom + 0.35
		_yaw_to = DEEP_YAW
		_yaw = DEEP_YAW - 0.35
		_tilt_to = 0.5
		_refresh_help()
		return
	# 가까이 당길수록 고른 천체를 가운데로, 멀어지면 식구 전체를 가운데로
	_focus_id = body_pick() if _reach_to < family_reach() * 0.5 and system.bodies.has(body_pick()) else system.root_id


## 두 손가락을 벌리고 오므리기
func pinch(times: float) -> void:
	if flight == null:
		_moved = 100.0                    # 손가락을 뗄 때 별을 누른 것으로 치지 않는다
		zoom_by(log(times) / log(1.16))


func _closest() -> float:
	return fall.closest() if system.kind == "blackhole" else system.own_radius(_focus_id) * 2.6


## 배가 떠 있는 블랙홀을 바로 곁에서 보고 있는가
func _by_hole() -> bool:
	return not _is_deep and flight == null and system != null and system.kind == "blackhole" and _mode == Schema.ORBIT and _focus_id == place and _reach < near_reach(place) * 1.3


## 까만 원을 눌렀는가
func _on_hole(at: Vector2) -> bool:
	if not _by_hole():
		return false
	var spot: Vector3 = system.spot(place)
	var middle := camera.unproject_position(spot)
	return at.distance_to(middle) < middle.distance_to(camera.unproject_position(spot + camera.global_basis.x * 2.6))


## 지평선을 넘는다. 배가 앞장서고 카메라가 그 뒤를 따라 까만 원 속으로 들어간다
func dive(long: float) -> void:
	labels.visible = false
	var from := _reach
	var tween := create_tween()
	tween.tween_method(func(part: float) -> void:
		_reach = lerpf(from, 1.15, part)
		_reach_to = _reach
		_dived = part
	, 0.0, 1.0, long).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)


## 자 위의 자리(0~7)
func level() -> float:
	if not _is_deep:
		var near := near_reach(_focus_id if _focus_id != system.root_id else body_pick() if system.bodies.has(body_pick()) else system.root_id)
		var far := family_reach()
		return clampf(log(_reach / near) / log(maxf(far / near, 1.2)), -0.3, 1.4)
	var zoom: float = deep.zoom
	if zoom < STOPS[2]["zoom"]:
		return 1.0 + clampf(inverse_lerp(DeepMap.LOWEST, STOPS[2]["zoom"], zoom), 0.1, 1.0)
	for index: int in range(2, STOPS.size() - 1):
		if zoom <= STOPS[index + 1]["zoom"]:
			return index + inverse_lerp(STOPS[index]["zoom"], STOPS[index + 1]["zoom"], zoom)
	return STOPS.size() - 1.0


func stop_now() -> int:
	var at := int(round(level()))
	return clampi(at, 2, 7) if _is_deep else clampi(at, 0, 1)


# ───────────────────────── 고르기 ─────────────────────────

func select(key: String, frame: bool = false) -> void:
	if key.is_empty() or key == pick:
		if frame:
			_frame_pick()
		return
	pick = key
	Sfx.play("tick")
	if frame:
		_frame_pick()
	elif system != null and not _is_deep:
		ruler.name_row(0, Say.t("%s 곁") % Say.named(_short(body_pick())), "")
	_refresh_card()


## 앞뒤 목적지로 넘긴다(가까운 곳부터 차례로).
func browse(step: int) -> void:
	var all: Array = _session.balance.route_bodies()
	if _own_shown():
		all.append(Own.PLANET)
	var at := all.find(pick)
	if at < 0:
		at = all.find(place)
	select(all[posmod(at + step, all.size())], true)


## 지금 있는 곳과 고른 곳이 한눈에 들어오는 넓이로.
func _frame_pick() -> void:
	var id := body_pick()
	var root: String = _session.catalog.system_of(id)
	if root != _session.catalog.system_of(place):
		_show_deep()
		var far := maxf(root_at(root).length(), root_at(_session.catalog.system_of(place)).length())
		_zoom_to = clampf(log(maxf(far * 1.45, 3.0)) / log(10.0), DeepMap.LOWEST, DeepMap.HIGHEST)
		_tilt_to = 0.75
		_turn_beside(DeepMap.lay(root_at(root)))
	else:
		var was_deep := _is_deep
		_show_system(root)
		var head := _family_head(id)
		if head == _family_head(place) and system.family_width(head) > 0.0 and system.kind != "blackhole":
			_focus_id = head
			_reach_to = maxf(system.family_width(head) * 3.4, near_reach(head))
			_tilt_to = 0.5
		else:
			_focus_id = system.root_id
			var far := maxf(system.spot(id).length(), system.spot(place).length())
			_reach_to = clampf(far * 3.0, near_reach(system.root_id), family_reach())
			_tilt_to = 0.72
			_turn_beside(system.spot(id))
		if was_deep:
			_focus = system.spot(_focus_id)
			_reach = _reach_to * 2.4
	_refresh_help()


## 고른 곳이 종이에 가리지 않게, 화면의 왼쪽 위로 오도록 돌린다.
func _turn_beside(way: Vector3) -> void:
	if Vector2(way.x, way.z).length() < 0.001:
		return
	var angle := atan2(way.x, way.z)
	_yaw_to = angle + PI * 0.78


func _family_head(id: String) -> String:
	var body: Dictionary = _session.catalog.get_body(id)
	var parent: Variant = body.get("parent_id")
	if parent != null and _session.catalog.get_body(parent).get("parent_id") != null:
		return parent
	return id


## 별빛이 드는 쪽이 보이게 선다.
func _face_day() -> void:
	if _is_deep:
		return
	if system.kind == "blackhole":
		_yaw_to = 0.35
		_lon = _yaw_to - 0.42
		_lat = 0.34
		return
	var way: Vector3 = system.sun_at() - system.spot(_focus_id)
	if Vector2(way.x, way.z).length() < 0.01:
		_yaw_to = 0.7
		return
	_yaw_to = atan2(way.x, way.z) + 0.72
	_step_aside()
	if absf(_steered) < 0.01:
		_lon = _yaw_to + 0.45


## 달이 바로 앞을 가로막는 자리라면 덜 가리는 쪽으로 돌아선다.
func _step_aside() -> void:
	var from := _yaw_to
	var least := INF
	for turn: float in [0.0, 0.35, -0.35, 0.7, -0.7, 1.05, -1.05, 1.4, -1.4]:
		var score := _crowding(from + turn) + absf(turn) * 0.05
		if score < least:
			least = score
			_yaw_to = from + turn


## 그쪽에 섰을 때 고른 천체 앞으로 끼어드는 다른 천체들의 크기(라디안) 합
func _crowding(yaw: float) -> float:
	var way := Vector3(sin(yaw) * cos(_tilt_to), sin(_tilt_to), cos(yaw) * cos(_tilt_to))
	var eye: Vector3 = system.spot(_focus_id) + way * _reach_to
	var sum := 0.0
	for id: String in system.bodies:
		if id == _focus_id:
			continue
		var gap: Vector3 = system.spot(id) - eye
		var ahead := -gap.dot(way)
		if ahead <= 0.0 or ahead > _reach_to:
			continue
		var wide := atan(float(system.radius_of(id)) / gap.length())
		if (-way).angle_to(gap) < 0.6 + wide:
			sum += wide
	return sum


# ───────────────────────── 매 프레임 ─────────────────────────

func _process(delta: float) -> void:
	if flight != null:
		flight.update(delta)
		return
	if system == null and deep == null:
		return
	var quick := 1.0 if Settings.value("calm") else 1.0 - exp(-delta * 5.5)
	_yaw = lerp_angle(_yaw, _yaw_to, quick)
	_tilt = lerpf(_tilt, _tilt_to, quick)
	var way := Vector3(sin(_yaw) * cos(_tilt), sin(_tilt), cos(_yaw) * cos(_tilt))
	if _is_deep:
		deep.zoom = lerpf(deep.zoom, _zoom_to, quick * 0.8)
		deep.apply()
		camera.position = way * DEEP_AWAY
		camera.look_at(Vector3.ZERO)
		ship.visible = false
	else:
		system.set_time(_session.current_jd())
		_reach = exp(lerpf(log(_reach), log(_reach_to), quick))
		_focus = _focus.lerp(system.spot(_focus_id), quick)
		camera.position = _focus + way * _reach
		camera.look_at(_focus)
		system.swell(camera, size_y())
		system.follow(camera)
		_fly(delta)
	_draw_route()
	if not _main.overlay_open():
		var papers: Array = _main.hud.papers()
		papers.append_array([ruler.get_rect(), card.get_rect()])
		labels.show_marks(_marks(), camera, papers)
	labels.visible = not _main.time_held() and not fall.diving
	_ui.visible = not (_main.sheet() != null and _main.sheet().has_method("start_play")) and not fall.diving        # 놀이 뒤에는 지도의 종이를 치운다
	ruler.show_level(level(), stop_now(), _notes.about(STOPS[stop_now()]["id"], system.root_id if system != null else "sol", body_pick()))
	card.set_top(_main.hud.task_bottom() + 16.0)
	# 막 닿은 곳에서 할 일은 땅에서처럼 아래 가운데에도 적어 준다
	if not Touch.on:                      # 손가락으로 노는 기기에서는 종이의 빨간 단추가 바로 옆에 있다
		_main.hud.prompt(_land_words if card.visible and not _main.overlay_open() and not fall.diving else "")
	else:
		card.fit(size_y() - 28.0)
	_keep_pace(delta)


func size_y() -> float:
	return get_viewport().get_visible_rect().size.y


## 배달선은 천체 둘레를 천천히 돌고, WASD 로 몰 수 있다.
func _fly(delta: float) -> void:
	ship.visible = _mode == Schema.ORBIT and system.bodies.has(place)
	if not ship.visible:
		return
	var push := Vector2.ZERO
	if not _main.overlay_open() and _focus_id == place:
		push = steering()
	var near: bool = system.kind == "blackhole"
	if push.length() > 0.05:
		_steered = 1.6
		_lon += push.x * delta * 0.95
		_lat = clampf(_lat + push.y * delta * 0.8, -1.1, 1.1)
		var apart := angle_difference(_yaw_to, _lon)
		if absf(apart) > 0.42:
			_yaw_to += apart - signf(apart) * 0.42
		_tilt_to = clampf(lerpf(_tilt_to, _lat * 0.6 + 0.12, delta * 2.0), -0.9, 1.2)
	else:
		_steered = maxf(_steered - delta, 0.0)
		if near:
			# 블랙홀 화면은 하늘 전체가 한 장의 그림이라, 배는 늘 이쪽에 떠 있게 한다
			# 바짝 다가가면 화면 밖으로 밀려나므로, 가까울수록 까만 원의 앞쪽으로 데려온다
			var apart_ := clampf((_reach - 7.0) / 10.0, 0.0, 1.0)
			var haste := delta * (0.8 if fall.step == 0 else 3.0)
			_lon = lerp_angle(_lon, _yaw - lerpf(0.14, 0.42, apart_) * (1.0 - sqrt(_dived)) + 0.16 * apart_ * sin(Time.get_ticks_msec() * 0.00023), haste)
			_lat = lerpf(_lat, lerpf(_tilt + 0.05, 0.34, apart_) + 0.05 * apart_ * sin(Time.get_ticks_msec() * 0.00041), haste)
		elif _steered <= 0.0 and not Settings.value("calm"):
			_lon += delta * 0.10
			_lat = lerpf(_lat, 0.22, delta * 0.12)
	var out := Vector3(sin(_lon) * cos(_lat), sin(_lat), cos(_lon) * cos(_lat))
	var east := Vector3(cos(_lon), 0, -sin(_lon))
	var north := out.cross(east)
	var head := east if push.length() <= 0.05 else (east * push.x + north * push.y).normalized()
	_head = _head.lerp(head, 1.0 - exp(-delta * 4.0))
	if _head.length() < 0.01:
		_head = east
	var nose := (_head - out * _head.dot(out)).normalized()
	var unit: float = 2.4 if near else system.radius_of(place)
	var unit_ := unit
	_sunk = lerpf(_sunk, minf(fall.step, 2.0), 1.0 - exp(-3.0 * delta))
	if near:
		unit_ *= 1.0 - 0.28 * _sunk          # 멀어질수록 작아 보인다
	var high := lerpf(3.1 - 0.85 * _sunk, 0.12, sqrt(_dived)) if near else (2.75 if BodyStyle.style(place).has("ring") else 1.55)
	ship.basis = Basis(nose.cross(-out), nose, -out).orthonormalized().scaled(Vector3.ONE * unit_ * 0.055)
	if _dived > 0.0:
		# 뾰족한 코부터 떨어지며 국수처럼 길쭉해진다
		var fallen := sqrt(_dived)
		var tip := nose.lerp(-out, minf(fallen * 1.6, 1.0)).normalized()
		var flank := tip.cross(east if absf(tip.dot(east)) < 0.9 else north).normalized()
		ship.basis = Basis(flank, tip, flank.cross(tip)).scaled_local(Vector3(1.0 - 0.6 * fallen, 1.0 + 1.4 * fallen, 1.0 - 0.6 * fallen) * unit_ * 0.055)
	ship.position = system.spot(place) + out * unit * high
	tail.scale = Vector3.ONE * (0.7 + 0.9 * push.length() + 0.08 * sin(Time.get_ticks_msec() * 0.02))
	aim_light(system.sun_at(), ship.position)


func aim_light(from: Vector3, to: Vector3) -> void:
	if from.distance_to(to) > 0.01:
		light.look_at_from_position(from, to, Vector3.UP if absf((to - from).normalized().y) < 0.98 else Vector3.RIGHT)


func notes() -> RefCounted:
	return _notes


## WASD 와 왼쪽 스틱. 화살표는 목적지를 고르는 데 쓴다.
static func steering() -> Vector2:
	var push := Vector2.ZERO
	push.x = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
	push.y = float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S))
	for pad: int in Input.get_connected_joypads():
		var stick := Vector2(Input.get_joy_axis(pad, JOY_AXIS_LEFT_X), -Input.get_joy_axis(pad, JOY_AXIS_LEFT_Y))
		if stick.length() > 0.25:
			push += stick
	return push.limit_length(1.0)


## 여기서 고른 곳까지 항공 줄무늬 길을 긋는다.
func _draw_route() -> void:
	_route.visible = false
	if pick == place or not _session.balance.has_route(pick):
		return
	var from: Vector3
	var to: Vector3
	if _is_deep:
		var one: String = _session.catalog.system_of(place)
		var two: String = _session.catalog.system_of(pick)
		if one == two:
			return
		from = deep.at(root_at(one))
		to = deep.at(root_at(two))
	else:
		if not system.bodies.has(place) or not system.bodies.has(pick):
			return
		from = system.spot(place)
		to = system.spot(pick)
	var along := to - from
	var far := along.length()
	if far < 0.0001:
		return
	_route.visible = true
	_route.transform = Transform3D(Basis(along, Vector3.UP * far * 0.16, along.cross(Vector3.UP).normalized() * far), from)
	var a := camera.unproject_position(from)
	var b := camera.unproject_position(to)
	_route.paint.set_shader_parameter("dashes", clampf(roundf(a.distance_to(b) / 30.0), 4.0, 90.0))


## 블랙홀 화면은 셈이 많다. 느린 그래픽 카드에서는 3D 만 조금 거칠게 그려 빠르기를 지킨다.
func _keep_pace(delta: float) -> void:
	var viewport := get_viewport()
	if _is_deep or system == null or system.kind != "blackhole":
		viewport.scaling_3d_scale = Settings.sharpness()
		_quality_wait = 0.0
		return
	_quality_wait += delta
	if _quality_wait < 1.5:
		return
	_quality_wait = 0.0
	# 휴대폰과 태블릿은 화면의 점이 촘촘해서 조금 더 거칠게 그려도 눈에 띄지 않는다
	var least := 0.33 if Finish.handheld() else 0.4
	if Engine.get_frames_per_second() < 42.0 and viewport.scaling_3d_scale > least + 0.01:
		viewport.scaling_3d_scale = maxf(viewport.scaling_3d_scale - 0.2, least)


# ───────────────────────── 이름표 ─────────────────────────

## 다른 별·은하의 자리(광년, 은하 좌표). 태양은 0.
func root_at(root: String) -> Vector3:
	if not _root_spots.has(root):
		_root_spots[root] = Vector3.ZERO if root == "sol" else Cosmos.from_ecliptic(_session.ephemeris.star_position_ly(root))
	return _root_spots[root]


func _short(id: String) -> String:
	return _session.catalog.short_name(id)


func _aim() -> String:
	var post: Dictionary = _session.bond.delivery(_session.state())
	return "" if post.is_empty() else str(post["to"])


func _marks() -> Array:
	labels.selected = pick
	return _marks_deep() if _is_deep else _marks_system()


func _marks_system() -> Array:
	var out: Array = []
	var aim := _aim()
	var routes: Array = _session.balance.route_bodies()
	for id: String in system.bodies:
		var body: Dictionary = system.bodies[id]
		var spot: Vector3 = system.spot(id)
		var radius: float = system.radius_of(id)
		var mark := {"key": id, "at": spot, "words": _short(id), "radius": radius, "kind": "name", "rank": 6.0}
		var moon: bool = body.has("apart")
		var near_enough := true
		if moon:
			var unit := camera.position.distance_to(spot) * 2.0 * tan(deg_to_rad(camera.fov) * 0.5) / size_y()
			near_enough = spot.distance_to(system.spot(body["parent"])) / unit > 62.0
		if id == place:
			mark.merge({"kind": "here", "rank": 1.0, "note": Say.t("지금 여기")}, true)
			if _focus_id == place and _reach < near_reach(place) * 1.6:
				continue   # 눈앞에 크게 보이는 곳에는 이름표를 달지 않는다
		elif id == aim:
			mark.merge({"kind": "aim", "rank": 0.0, "icon": "letter"}, true)
		elif _session.balance.has_route(id):
			mark.merge({"kind": "stop", "rank": 3.0 + (routes.find(id) if id in routes else 40) * 0.01 + (0.5 if moon else 0.0)}, true)
		elif body["kind"] == "star" or body["kind"] == "pulsar":
			mark["rank"] = 4.5
		elif body["kind"] == "dwarf":
			mark["rank"] = 7.0
		elif moon:
			mark["rank"] = 8.0
		if id == pick and id != aim and id != place:
			mark["rank"] = 2.0
		if moon and not near_enough and id not in [pick, aim, place]:
			continue
		out.append(mark)
	for id: String in system.marks:
		out.append({"key": id, "at": system.marks[id], "words": Say.t("보이저 1호"), "kind": "name", "rank": 7.5, "radius": 0.0})
	if not aim.is_empty() and _session.catalog.system_of(aim) != system.root_id and system.root_id != "andromeda":
		var way: PackedFloat64Array = _session.ephemeris.star_direction(_session.catalog.system_of(aim))
		if not way.is_empty() and system.root_id == "sol":
			out.append({"key": aim, "at": camera.position + SpaceScale.to_world(way) * 4000.0, "words": _short(aim), "kind": "aim", "rank": 0.5, "icon": "letter", "edge": true})
	# 나중에 빚겠다고 미뤄 둔 별은 가장자리에 걸어 둔다. 우리은하까지 넓혀야만 보여서 찾지 못했다(2027-01-01, 아홉 번째 심사)
	if system.root_id == "sol" and not Own.settled() and _own_shown() and _session.state()["slips"].has("home"):
		out.append({"key": Own.PLANET, "at": camera.position + SpaceScale.to_world(_session.ephemeris.star_direction(Own.STAR)) * 4000.0, "words": _short(Own.STAR), "kind": "stop", "rank": 2.6, "icon": "star", "edge": true})
	return out


func _marks_deep() -> Array:
	var out: Array = []
	var aim := _aim()
	var here_root: String = _session.catalog.system_of(place)
	var edge: float = pow(10.0, deep.zoom) * 2.6
	var seen := {}
	for id: String in _session.balance.route_bodies():
		var root: String = _session.catalog.system_of(id)
		if seen.has(root) or (root == "sol" and here_root != "sol" and aim.begins_with("sol") and id != aim):
			continue
		var at := root_at(root)
		seen[root] = true
		var mark := {"key": id, "at": deep.at(at), "words": _short(id), "kind": "stop", "rank": 3.0 + at.length() * 1.0e-9, "radius": 0.0}
		if root == "sol":
			mark["words"] = Say.t("태양계")
			mark["key"] = "sol" if here_root == "sol" else (aim if aim.begins_with("sol") else "sol.earth")
		if root == "andromeda":
			mark["words"] = Say.t("안드로메다 은하의 %s") % _short(id)
			mark["radius"] = deep.disc_radius("andromeda") * 0.6
		if root == here_root:
			mark.merge({"kind": "here", "note": Say.t("지금 여기"), "rank": 1.0}, true)
			if root != "sol":
				mark["key"] = place
		elif not aim.is_empty() and root == _session.catalog.system_of(aim):
			mark.merge({"kind": "aim", "icon": "letter", "rank": 0.0, "words": _short(aim), "key": aim}, true)
		elif at.length() > edge and id != pick:
			continue
		# 아주 가까이 모여 점 하나로 보일 때는 가까운 것만 적는다
		if root != here_root and id != pick and mark["kind"] == "stop" and at.distance_to(root_at(here_root)) * deep.per_ly() < 0.12:
			continue
		out.append(mark)
	if _own_shown() and (here_root == Own.STAR or root_at(Own.STAR).length() < edge or pick == Own.PLANET):
		var mark := {"key": Own.PLANET, "at": deep.at(root_at(Own.STAR)), "words": _short(Own.PLANET) if Own.settled() else _short(Own.STAR), "kind": "stop", "icon": "star", "rank": 2.4, "radius": 0.0}
		if here_root == Own.STAR:
			mark.merge({"kind": "here", "note": Say.t("지금 여기"), "rank": 1.0}, true)
		out.append(mark)
	for level_: String in LEVELS:
		var show: Array = LEVELS[level_]
		if deep.zoom < show[0] or deep.zoom > show[1]:
			continue
		for mark_: Dictionary in Cosmos.landmarks(level_):
			var spot := DeepMap.vector(mark_["xyz"]) * (1.0e6 if level_ == "galaxies" else 1.0)
			if spot.length() < edge and spot.length() * deep.per_ly() > 0.16:
				out.append({"key": "mark:" + str(mark_["id"]), "at": deep.at(spot), "words": mark_["name"], "kind": "name", "rank": 6.0 + spot.length() * 1.0e-10,
						"radius": deep.disc_radius(str(mark_["id"])) * 0.6, "dot": level_ != "near"})
	if deep.zoom < 1.7:
		var hosts := Cosmos.hosts()
		for index: int in range(26):
			if Cosmos.POSTED.has(hosts[index][0]):
				continue
			var spot := DeepMap.vector(hosts[index][1])
			out.append({"key": "host:%d" % index, "at": deep.at(spot), "words": _notes.host_name(hosts[index][0]), "kind": "name", "rank": 8.0 + index * 0.01, "radius": 0.0})
	# 우체통을 세운 외계행성, 지금 있는 곳, 고른 곳
	var marked := {}
	for id: String in [place, pick] + _session.balance.boxes(_session.state()):
		var root: String = _session.catalog.system_of(id) if Exo.is_real(id) else ""
		if root.is_empty() or seen.has(root) or marked.has(root):
			continue
		marked[root] = true
		var spot := root_at(root)
		var mark := {"key": id, "at": deep.at(spot), "words": _short(id), "kind": "stop", "rank": 2.0 if id == pick else 3.5, "radius": 0.0}
		if id == place:
			mark.merge({"kind": "here", "note": Say.t("지금 여기"), "rank": 1.0}, true)
		elif spot.length() > edge and id != pick:
			continue
		out.append(mark)
	if pick.begins_with("host:"):
		var star: Array = Cosmos.hosts()[int(pick.get_slice(":", 1))]
		out.append({"key": pick, "at": deep.at(DeepMap.vector(star[1])), "words": _notes.host_name(star[0]), "kind": "name", "rank": 2.0, "radius": 0.0})
	if deep.zoom > 9.6:
		out.append({"key": "mark:momz14", "at": deep.at(_notes.farthest_at()), "words": "MoM-z14", "kind": "name", "rank": 6.0, "radius": 0.0, "dot": true})
	var turned := _yaw + 0.55
	for ly: float in deep.rings():
		if deep.ring_shown(ly) > 0.45:
			out.append({"key": "ring:%d" % int(log(ly) / log(10.0)), "at": Vector3(sin(turned), 0, cos(turned)) * ly * deep.per_ly(), "words": Say.fit(Say.t("%s 광년") % Ui.korean_number(ly)) if ly >= 1.0e4 else Say.fit(Say.t("%s광년") % Ui.korean_number(ly)), "kind": "scale", "rank": 9.0, "radius": 0.0})
	return out


# ───────────────────────── 종이 ─────────────────────────

func _refresh_card() -> void:
	if flight != null or card == null:
		return
	var state: Dictionary = _session.state()
	var data: Dictionary = _notes.describe(pick, state)
	if pick.begins_with("host:"):
		var star: Array = Cosmos.hosts()[int(pick.get_slice(":", 1))]
		data["pick"] = func(planet: Array) -> void: select(Exo.id_in(star, planet), true)
		data["note"] = Say.t("행성을 하나 고르면 그곳으로 떠날 수 있어요.")
	if _session.balance.has_route(pick):
		data["browse"] = pick in _session.balance.route_bodies() or pick == Own.PLANET
		if pick != Own.PLANET:
			data["card"] = func() -> void: _main.open_card(pick)
		_add_actions(data, state)
	card.show_card(data)
	_main.hud.picked()
	_land_words = ""
	if pick == place and _mode == Schema.ORBIT and data.has("action") and not data["action"].get("off", false):
		_land_words = data["action"]["words"]


func _add_actions(data: Dictionary, state: Dictionary) -> void:
	var here: bool = pick == place
	if pick == Own.PLANET and not Own.settled():
		data["action"] = {"words": Say.t("내 별로 만들기"), "call": _main.open_home}
		return
	if here and _mode == Schema.SURFACE:
		data["action"] = {"words": Say.t("지도 접기"), "call": _main.close_map}
	elif here and _session.worlds.is_relay(pick):
		var wait: int = _session.bond.relay_wait(state, pick)
		data["action"] = {"words": Say.t("편지 새총 쏘기") if wait == 0 else Say.t("편지를 싣는 중 (%d초)") % wait, "call": play_slingshot, "off": wait > 0}
		data["second"] = {"words": Say.t("시간 우체통"), "call": open_capsule}
		if Maker.found(state) and fall.open():
			data["note"] = Say.t("까만 원을 거듭 누르면 The Prime Architect의 행성으로 떨어져요.")
	elif here and _session.catalog.get_body(pick)["landable"]:
		data["action"] = {"words": Say.t("%s에 내리기") % Say.named(_short(pick)), "call": func() -> void: _session.dispatch({"type": "LAND", "body_id": pick})}
	elif not here:
		var quote: Dictionary = _session.navigation.quote(state, pick)
		var fare: int = int(quote["fuel"]) + int(quote["help"])
		if quote["code"] != "DEMO":
			data["rows"].append([Say.t("우표값"), Say.t("연료 %d. 지금 %d 있어요.") % [fare, int(state["ship"]["fuel"])] if not quote["emergency"] else Say.t("받지 않아요.")])
		data["paid"] = int(quote["help"]) > 0
		var note := _postage_note(state, pick, quote, _session.worlds.has_world(pick))
		if not note.is_empty():
			data["note"] = note
		data["action"] = {"words": Say.t("%s 떠나기") % Korean.josa(_short(pick), "으로"), "call": func() -> void: _main.depart(pick), "off": not quote["ok"]}
		if quote["short"]:
			data["second"] = {"words": Say.t("그래도 떠나기"), "call": func() -> void: _main.depart(pick, true)}
	if pick == Own.PLANET and not data.has("second") and not _session.visiting():
		data["second"] = {"words": Say.t("다시 빚기"), "call": _main.open_home}


## 지도에 내 별 자리를 보일 때인가. 편지를 몇 통 전하기 전에는 보이지 않는다
func _own_shown() -> bool:
	return Own.settled() or (_session.home.open(_session.state()) and not _session.visiting())


static func _postage_note(state: Dictionary, target: String, quote: Dictionary, village: bool) -> String:
	var fare := int(quote["fuel"]) + int(quote["help"])
	var note: String = quote["message"] if str(quote["tip"]).is_empty() else quote["tip"]
	# 우체국이 보태 주거나 연료가 모자란 채로 떠나도 첫 방문은 단서만 받는다.
	if village and fare > 0 and (quote["ok"] or quote["short"]) and LostMail.only_clue(state, target):
		var first := Say.t("처음 가는 곳이에요. 지워진 편지를 보여 주면 단서만 받고, 우표값은 돌려받지 않아요.")
		return first if note.is_empty() else note + "\n" + first
	if not note.is_empty():
		return note
	if quote["ok"] and fare > 0 and LostMail.refunds(state, target):
		return Say.t("전에 만난 마을이에요. 지워진 편지의 주인이 아니어도 우표값은 돌려받아요.")
	return ""


func use() -> void:
	if flight == null:
		card.act()


func _refresh_help() -> void:
	if not Settings.value("show_help"):
		_main.hud.hide_help()
		return
	var near: bool = _mode == Schema.ORBIT and not _is_deep and _focus_id == place
	var key := "near" if near else "map"
	if key == _help_key:
		return
	_help_key = key
	var lines: Array = [[["←", "→"], Say.t("목적지")], [["↑", "↓"], Say.t("넓이")], [["F"], Say.t("빨간 단추")]]
	if Touch.on:
		lines = [[["tap"], Say.t("별 고르기")], [["drag"], Say.t("둘러보기")], [["pinch"], Say.t("넓이")]]
	if near:
		if not Touch.on:
			lines.push_front([["W", "A", "S", "D"], Say.t("둘레 날기")])
	_main.hud.show_help(lines)


# ───────────────────────── 중계소 ─────────────────────────

func play_slingshot(forced_tier: int = -1) -> void:
	var state: Dictionary = _session.state()
	var best: int = int(state["relays"].get(place, {}).get("best", 0))
	var game := Games.create("slingshot")
	game.setup_game(_main, {"place": place, "hero": _session.hero_id(), "tier": forced_tier if forced_tier >= 0 else clampi(best, 0, 2)})
	game.pay = func(stars: int) -> Dictionary: return {"type": "SLINGSHOT", "place_id": place, "stars": stars}
	game.finished.connect(func(stars: int) -> void:
		_main.hush(false)
		_main.close_sheet()
		if stars >= 0:
			_session.dispatch(game.pay.call(stars))
	)
	game.wants_fresh.connect(func() -> void: _main.blink(play_slingshot.bind(forced_tier), true))
	_show_papers(false)
	_main.open_sheet(game)
	_main.hush(game.quiet_music)


func open_capsule() -> void:
	_main.open_capsule(place)


# ───────────────────────── 날아가기 ─────────────────────────

func _begin_flight(state: Dictionary) -> void:
	_mode = Schema.FLIGHT
	_show_papers(false)
	_main.hud.prompt("")
	_route.visible = false
	_main.hud.hide_help()
	_help_key = ""
	var now: Dictionary = state["ship"]
	# 도착하기 전까지는 배의 주소도 출발지다. 별도로 적어 둔 출발지가 없으면 이쪽을 쓴다.
	var origin: String = now["origin_id"] if now["origin_id"] != null else now["body_id"]
	_show_system(_session.catalog.system_of(origin))
	flight = Flight.new()
	add_child(flight)
	flight.setup(self, _session, _main, _ui, origin, str(now["destination_id"]))


func _end_flight() -> void:
	flight.finish()
	remove_child(flight)
	flight.queue_free()
	flight = null
	ship.visible = false
	labels.visible = true
	ruler.visible = true
	blink()
	get_viewport().scaling_3d_scale = Settings.sharpness()
	if int(_session.state()["speed"]) != 1:
		_session.dispatch.call_deferred({"type": "SET_SPEED", "speed": 1})


# ───────────────────────── 입력 ─────────────────────────

func _unhandled_input(event: InputEvent) -> void:
	if _main.overlay_open() or fall.diving:
		return
	# '떠나기'를 누르면 이 화면이 창에서 떨어져 나가므로 창을 먼저 잡아 둔다.
	var port := get_viewport()
	if flight != null:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_F, KEY_ENTER, KEY_KP_ENTER]:
			flight.toggle_fast()
			port.set_input_as_handled()
		return
	if event is InputEventMouseButton:
		_on_button(event)
	elif event is InputEventMouseMotion:
		if _press_at != Vector2.INF:
			_moved += event.relative.length()
			if _moved > 6.0:
				_yaw_to -= event.relative.x * 0.0058
				_tilt_to = clampf(_tilt_to + event.relative.y * 0.0048, -1.2 if _is_deep or system.kind == "blackhole" else -0.6, 1.5)
				_yaw = _yaw_to
				_tilt = _tilt_to
		else:
			var over: String = labels.hover(event.position)
			Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if not over.is_empty() else Input.CURSOR_ARROW)
	elif event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_LEFT:
				browse(-1)
			KEY_RIGHT:
				browse(1)
			KEY_UP, KEY_PAGEUP:
				go_stop(stop_now() + 1)
			KEY_DOWN, KEY_PAGEDOWN:
				go_stop(stop_now() - 1)
			KEY_F, KEY_ENTER, KEY_KP_ENTER:
				if event.echo or not card.act():
					return
			_:
				return
		port.set_input_as_handled()
	elif event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_DPAD_LEFT:
				browse(-1)
			JOY_BUTTON_DPAD_RIGHT:
				browse(1)
			JOY_BUTTON_DPAD_UP:
				go_stop(stop_now() + 1)
			JOY_BUTTON_DPAD_DOWN:
				go_stop(stop_now() - 1)
			JOY_BUTTON_A, JOY_BUTTON_X:
				card.act()
			_:
				return
		port.set_input_as_handled()


func _on_button(event: InputEventMouseButton) -> void:
	match event.button_index:
		MOUSE_BUTTON_WHEEL_UP:
			if event.pressed:
				zoom_by(-1.0)
		MOUSE_BUTTON_WHEEL_DOWN:
			if event.pressed:
				zoom_by(1.0)
		MOUSE_BUTTON_LEFT:
			if event.pressed:
				_press_at = event.position
				_moved = 0.0
				if event.double_click and not labels.pick(event.position).is_empty():
					go_stop(0)
			elif _press_at != Vector2.INF:
				_press_at = Vector2.INF
				if _moved <= 6.0:
					_click(event.position)
		_:
			return
	get_viewport().set_input_as_handled()


func _click(at: Vector2) -> void:
	var key: String = labels.pick(at)
	if key.is_empty() and _on_hole(at):
		fall.pull(HoleFall.PULL)
		_reach_to = minf(_reach_to, _closest())
		return
	if key.is_empty() and _is_deep and deep.zoom < 5.2:
		key = _host_under(at)
	select(key)


## 누른 자리에서 가장 가까운 '행성을 거느린 별'
func _host_under(at: Vector2) -> String:
	var hosts := Cosmos.hosts()
	var best := -1
	var nearest := 13.0
	for index: int in range(hosts.size()):
		var spot: Vector3 = deep.at(DeepMap.vector(hosts[index][1]))
		if camera.is_position_behind(spot):
			continue
		var away := camera.unproject_position(spot).distance_to(at)
		if away < nearest:
			nearest = away
			best = index
	if best < 0:
		return ""
	return str(Cosmos.POSTED.get(hosts[best][0], "host:%d" % best))
