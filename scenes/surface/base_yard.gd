extends Node3D
## 기지 마당: 자원 더미, 시설, 지을 때 보이는 격자와 미리보기. 규칙은 모두 세션 명령과 colony 모듈이 정한다.

const Say := preload("res://src/core/say.gd")
const Schema := preload("res://src/contracts/schema.gd")
const Terrain := preload("res://src/colony/terrain_generator.gd")
const Scenery := preload("res://src/colony/scenery.gd")
const PlanetMap := preload("res://scenes/surface/planet_projection.gd")
const Models := preload("res://scenes/surface/building_models.gd")
const Settings := preload("res://src/ui/settings.gd")
const Ui := preload("res://src/ui/ui_kit.gd")

const GRID := 32
const CELL := 16.0
const HALF := 256.0
const RADIUS := PlanetMap.RADIUS

var build_type := ""
var hover := Vector2i(-1, -1)
var report: Dictionary = {}
var piles: Array[Node3D] = []   ## 광물 더미만 따로 둔다. 시설과 건설 표시는 건드리지 않는다.
var walls: Array = []            ## 시설과 더미가 막는 자리 [{flat, radius}]
var see_through: RefCounted      ## 카메라를 막는 시설을 비쳐 보이게 하는 도우미
var show_off := false            ## 추천한 자리에 막 지었다. 안 보이는 곳이면 카메라가 가서 본다
var go_see: Callable             ## go_see(자리: Vector2) -> bool  카메라가 보러 가면 참

var _session: RefCounted
var _world: Node3D
var _place := ""
var _nodes: Dictionary = {}
var _grid: MeshInstance3D
var _blocked: MeshInstance3D
var _open: MeshInstance3D        ## 채굴기를 지을 수 있는 칸
var _open_key := ""
var _mark: MeshInstance3D
var _ghost: Node3D
var _ghost_type := ""
var _time := 0.0


func setup(session: RefCounted, world: Node3D, place: String) -> void:
	_session = session
	_world = world
	_place = place
	var colony := land()
	for deposit: Dictionary in colony.get("deposits", []):
		var pile := Models.deposit(deposit["resource"], hash(deposit["id"]))
		_seat(pile, deposit["resource"], _center(deposit), 0.8, Vector2.ZERO, Models.PILE_SIZE)
		add_child(pile)
		piles.append(pile)
	_build_grid(colony)
	sync(session.state(), true)


## 비탈에서 한쪽이 들뜨지 않게 앉힌다. 모형의 크기(size)는 마디 안에서 이미 곱해져 있다.
func _seat(node: Node3D, model: String, flat: Vector2, lean: float, toward: Vector2, size: float) -> void:
	var at: Transform3D = _world.seat(model, flat, lean, toward, 0.0, size)[0]
	node.transform = Transform3D(at.basis.orthonormalized(), at.origin)


func land() -> Dictionary:
	return _session.state()["colonies"].get(_place, {})


static func _center(item: Dictionary) -> Vector2:
	return PlanetMap.cell_center(int(item["grid_x"]), int(item["grid_y"]))


func _build_grid(colony: Dictionary) -> void:
	var lines := PackedVector3Array()
	for index: int in range(GRID + 1):
		var fixed := index * CELL - HALF
		for segment: int in range(GRID * 2):
			var from := segment * 0.5 * CELL - HALF
			var to := from + CELL * 0.5
			lines.append_array([_world.point(from, fixed, 0.6), _world.point(to, fixed, 0.6), _world.point(fixed, from, 0.6), _world.point(fixed, to, 0.6)])
	_grid = _primitive(lines, Mesh.PRIMITIVE_LINES, Color("#f7fbfd", 0.5))
	add_child(_grid)
	var seed: int = int(colony.get("seed", 0))
	var version: int = int(colony.get("generator_version", Terrain.GENERATOR_VERSION))
	var mask: PackedByteArray = Terrain.buildable_mask(_place, seed, version)
	var closed: Dictionary = Terrain.native_cells(_place, seed, version, _session.balance.native_count(_place), colony.get("deposits", [])).duplicate()
	closed.merge(Scenery.cells(_place, seed, version, _session.balance.native_count(_place), colony.get("deposits", [])))
	closed.merge(Scenery.stand_cells(_place, seed, version, _session.balance.native_count(_place), colony.get("deposits", [])))
	var spot: Vector2i = Terrain.landmark_spot(_place, seed, version, _session.balance.native_count(_place), colony.get("deposits", []))
	if spot.x >= 0:
		for x: int in range(2):
			for y: int in range(2):
				closed[(spot.y + y) * GRID + spot.x + x] = true
	var faces := PackedVector3Array()
	for cell: int in range(GRID * GRID):
		if mask[cell] == 0 or closed.has(cell):
			faces.append_array(_quad(cell % GRID, int(cell / GRID), 0.7))
	_blocked = _primitive(faces, Mesh.PRIMITIVE_TRIANGLES, Color("#c73429", 0.26))
	add_child(_blocked)
	_open = _primitive(_quad(0, 0, 0.75), Mesh.PRIMITIVE_TRIANGLES, Color(Ui.STAR, 0.6))
	add_child(_open)
	_open.visible = false
	_mark = MeshInstance3D.new()
	_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mark)
	_grid.visible = false
	_blocked.visible = false
	_mark.visible = false


func _quad(grid_x: int, grid_y: int, lift: float) -> PackedVector3Array:
	var x0 := grid_x * CELL - HALF + 0.5
	var z0 := grid_y * CELL - HALF + 0.5
	var a: Vector3 = _world.point(x0, z0, lift)
	var b: Vector3 = _world.point(x0 + CELL - 1.0, z0, lift)
	var c: Vector3 = _world.point(x0, z0 + CELL - 1.0, lift)
	var d: Vector3 = _world.point(x0 + CELL - 1.0, z0 + CELL - 1.0, lift)
	return PackedVector3Array([a, b, d, a, d, c])


static func _primitive(points: PackedVector3Array, kind: int, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if points.is_empty():
		return node
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(kind, arrays)
	node.mesh = mesh
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.albedo_color = color
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	node.material_override = paint
	return node


## 상태에 맞춰 시설을 세우고 치운다.
func sync(state: Dictionary, at_once: bool = false) -> void:
	var colony: Dictionary = state["colonies"].get(_place, {})
	if colony.is_empty():
		return
	report = _session.colony.evaluate(state, _place)
	walls = []
	for deposit: Dictionary in colony["deposits"]:
		walls.append({"flat": _center(deposit), "radius": 4.6})
	var present := {}
	for building: Dictionary in colony["buildings"]:
		var id: String = building["id"]
		present[id] = true
		walls.append({"flat": _center(building), "radius": 7.0})
		if not _nodes.has(id):
			var node := Models.create(building["type"])
			add_child(node)
			_seat(node, building["type"], _center(building), 0.0, -_center(building), Models.SIZE)
			_world.clear_cell(int(building["grid_y"]) * GRID + int(building["grid_x"]))
			_nodes[id] = node
			node.set_meta("flat", _center(building))
			if see_through != null:
				see_through.add(node)
			if not at_once and not Settings.value("calm"):
				var full := node.scale
				node.scale = full * 0.05
				var grow := node.create_tween()
				if show_off and go_see.is_valid() and go_see.call(_center(building)):
					grow.tween_interval(0.55)          # 카메라가 닿은 다음에 자란다
				grow.tween_property(node, "scale", full, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var reason: String = report["statuses"].get(id, "")
		var kind := "running" if reason.is_empty() else ("waiting" if reason in ["RESERVE", "STOCKED"] else "stopped")
		_nodes[id].set_meta("reason", reason)
		if _nodes[id].get_meta("status_kind", "") != kind:
			Models.set_status(_nodes[id], kind)
			_nodes[id].set_meta("status_kind", kind)
	_mark_piles()
	for id: String in _nodes.keys():
		if not present.has(id):
			_nodes[id].queue_free()
			_nodes.erase(id)
	show_off = false


func _process(delta: float) -> void:
	_time += delta
	var calm: bool = Settings.value("calm")
	for id: String in _nodes:
		Models.animate(_nodes[id], _time, delta, calm)


## 멈춘 까닭마다 가장 가까운 시설 하나에만 표시를 띄운다. 큰 기지가 느낌표로 뒤덮이지 않게 한다.
func mark_nearest(hero: Vector2) -> void:
	var best := {}
	for id: String in _nodes:
		var reason: String = _nodes[id].get_meta("reason", "")
		if reason.is_empty():
			continue
		var gap: float = hero.distance_to(_nodes[id].get_meta("flat"))
		if not best.has(reason) or gap < best[reason][0]:
			best[reason] = [gap, id]
	var chosen: Array = best.values().map(func(pair: Array) -> String: return pair[1])
	for id: String in _nodes:
		Models.show_mark(_nodes[id], id in chosen)


# ── 짓기 ──

func choose(type: String) -> void:
	build_type = "" if type == build_type else type
	_grid.visible = not build_type.is_empty()
	var mining: bool = not build_type.is_empty() and _session.balance.building(build_type).get("needs_deposit", false)
	_blocked.visible = not build_type.is_empty() and not mining
	_open.visible = mining
	_mark_piles()
	show_hover(hover)


func show_hover(cell: Vector2i) -> void:
	hover = cell
	if build_type.is_empty() or cell.x < 0:
		_mark.visible = false
		if _ghost != null:
			_ghost.queue_free()
			_ghost = null
		return
	var fits := problem(cell).is_empty()
	var fresh := _primitive(_quad(cell.x, cell.y, 0.9), Mesh.PRIMITIVE_TRIANGLES, Color("#efb229", 0.5) if fits else Color("#c73429", 0.5))
	_mark.mesh = fresh.mesh
	_mark.material_override = fresh.material_override
	fresh.free()
	_mark.visible = true
	if _ghost == null or _ghost_type != build_type:
		if _ghost != null:
			_ghost.queue_free()
		_ghost = Models.create(build_type)
		_ghost_type = build_type
		add_child(_ghost)
	Models.make_ghost(_ghost, fits)
	var flat := PlanetMap.cell_center(cell.x, cell.y)
	_world.place(_ghost, flat, 0.0, -flat)


## 채굴기를 고른 동안, 지금 캘 수 있는 빈 더미들. 가까운 것부터. {id, name, way, first}
func open_piles() -> Array:
	if not _open.visible:
		return []
	var out: Array = []
	for deposit: Dictionary in _free_piles():
		var flat := _center(deposit)
		out.append({"id": deposit["id"], "name": Schema.resource_name(deposit["resource"]), "way": PlanetMap.normal_at(flat.x, flat.y),
				"first": out.is_empty(), "far": flat.length()})
	return out


func _free_piles() -> Array:
	var out: Array = []
	var colony := land()
	for deposit: Dictionary in colony.get("deposits", []):
		var placing: Dictionary = _session.colony.placement_problem(_session.state(), _place, build_type, int(deposit["grid_x"]), int(deposit["grid_y"]))
		if placing["code"] == "OK":
			out.append(deposit)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _center(a).length() < _center(b).length())
	return out


func _mark_piles() -> void:
	if not _open.visible:
		return
	var faces := PackedVector3Array()
	for deposit: Dictionary in _free_piles():
		faces.append_array(_quad(int(deposit["grid_x"]), int(deposit["grid_y"]), 0.75))
	var key := str(faces.size())
	if key == _open_key:
		return
	_open_key = key
	var fresh := _primitive(faces, Mesh.PRIMITIVE_TRIANGLES, Color(Ui.STAR, 0.6))
	_open.mesh = fresh.mesh
	fresh.free()


## 그 칸에 지을 수 없는 까닭. 지을 수 있으면 빈 글.
func problem(cell: Vector2i) -> String:
	var state: Dictionary = _session.state()
	var placing: Dictionary = _session.colony.placement_problem(state, _place, build_type, cell.x, cell.y)
	if placing["code"] != "OK":
		return str(placing["message"])
	var short: Dictionary = _session.colony.cost_shortage(land(), build_type)
	return "" if short.is_empty() else Say.t("재료가 모자라요.")


func build_at(cell: Vector2i) -> bool:
	return _session.dispatch({"type": "BUILD", "colony_id": _place, "building_type": build_type, "grid_x": cell.x, "grid_y": cell.y})["ok"]
