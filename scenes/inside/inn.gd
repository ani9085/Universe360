extends RefCounted
## 마을의 집 한 채의 속: 주인과 이야기가 있는 물건, 천장에 매단 포장지. 방의 꼴은 src/content/inns.gd 에 있다.
## doors.gd 가 드나들기를 맡고, 여기서는 들어선 방을 채우고 할 일을 알려 준다.

const Inns := preload("res://src/content/inns.gd")
const Papers := preload("res://src/content/papers.gd")
const Rooms := preload("res://src/content/rooms.gd")
const Goods := preload("res://src/content/goods.gd")
const PostRoom := preload("res://src/content/post_room.gd")
const Schema := preload("res://src/contracts/schema.gd")
const Figure := preload("res://scenes/characters/figure.gd")
const Neighbours := preload("res://scenes/surface/neighbours.gd")
const GuestBody := preload("res://scenes/surface/guest.gd")
const Maker := preload("res://scenes/inside/goods_maker.gd")
const Skins := preload("res://scenes/inside/skins.gd")
const InnSlip := preload("res://scenes/ui/inn_slip.gd")
const Say := preload("res://src/core/say.gd")

const NEAR := 1.9
const TALL := 1.4

var place := ""
var _main: Node
var _session: RefCounted
var _room: Control
var _plan: Dictionary = {}
var _person: Dictionary = {}


func setup(main: Node, session: RefCounted, room: Control, place_: String) -> RefCounted:
	_main = main
	_session = session
	_room = room
	place = place_
	_hang_paper()
	if Inns.has(place):
		_plan = Inns.of(place)
		_furnish()
	return self


## 이 마을에서 놀러 갈 수 있는 집의 번호. 주인과 아직 인사하지 않았으면 -1
static func open_home(session: RefCounted, place_: String) -> int:
	if not Inns.has(place_):
		return -1
	var home: int = Inns.of(place_)["home"]
	return home if home in Schema.bond_of(session.state(), place_)["greeted"] else -1


func _furnish() -> void:
	var people: Array = _session.worlds.neighbours(place, _session.captain_id())
	_person = people[_plan["home"]]
	var look: Array = Neighbours.figure_of(place, _plan["home"], _person)
	var host: Node3D = Figure.new()
	host.setup(look[0], look[1].merged({"size": TALL * (float(look[1]["size"]) / Neighbours.SIZE)}, true))
	_room.add_person(host, Vector2(_plan["host"][0], _plan["host"][1]), PI, {"call": "host", "wide": 1.15} if place in GuestBody.LONG else {"call": "host"})
	for row: Array in _plan.get("up", []):                     # 천장에 거꾸로 붙은 가구
		var node: Node3D = Maker.node(Rooms.first_design(row))
		_room.scene.add_prop(node, Transform3D(Basis(Vector3.BACK, PI) * Basis(Vector3.UP, TAU * row[3] / Goods.TURNS), Vector3(row[2][0] * 0.25, float(_room.scene.shell["high"]) - 0.16, row[2][1] * 0.25)))
	if _plan.has("up"):
		_room.scene.add_board(Rect2(-3.6, -3.4, 8.2, 3.6), float(_room.scene.shell["high"]), 0.16)
	if _plan.has("loft"):
		var loft: Dictionary = _plan["loft"]
		var area := Rect2(loft["area"][0], loft["area"][1], loft["area"][2], loft["area"][3])
		_room.scene.add_board(area, loft["high"], 0.2, true)
		_room.deck = {"area": area, "high": float(loft["high"])}
		for row: Array in loft["items"]:
			_room.scene.add_prop(Maker.node(Rooms.first_design(row)), Transform3D(Basis(Vector3.UP, TAU * row[3] / Goods.TURNS), Vector3(row[2][0] * 0.25, float(loft["high"]), row[2][1] * 0.25)))
	if _plan.get("twin", false):
		_room.cast_twice(_plan["items"].filter(func(row: Array) -> bool: return row[0] == "lamp").map(func(row: Array) -> Vector2: return Vector2(row[2][0], row[2][1]) * 0.25))


## 이곳의 포장지를 천장에 매단다. 벌써 가졌으면 없다
func _hang_paper() -> void:
	var number := Papers.of_place(place)
	if number == 0 or place in _session.state()["papers"]:
		return
	var at: Array = Inns.of(place)["roll"] if Inns.has(place) else PostRoom.ROLL
	_room.hang_roll(paper_roll(number), Vector2(at[0], at[1]), Papers.name_of(number))
	_room.caught.connect(_on_caught.bind(number), CONNECT_ONE_SHOT)


## 끈으로 묶은 두루마리
static func paper_roll(number: int) -> Node3D:
	var root := Node3D.new()
	for part: Array in [[0.21, 1.05, Skins.papered(Papers.own_ink(number), number, 0.8)], [0.17, 1.09, Skins.papered(1, 0, 1.0)], [0.225, 0.10, Skins.papered(4, 0, 1.0)]]:
		var mesh := CylinderMesh.new()
		mesh.top_radius = part[0]
		mesh.bottom_radius = part[0]
		mesh.height = part[1]
		mesh.radial_segments = 24
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.material_override = part[2]
		node.rotation.z = PI * 0.5
		root.add_child(node)
	return root


func _on_caught(number: int) -> void:
	_session.dispatch({"type": "PAPER_GET", "place": place})
	await _room.hero.landed
	while is_instance_valid(_room) and _room.is_inside_tree() and _room.airborne():
		await _room.get_tree().process_frame
	if not is_instance_valid(_room) or not _room.is_inside_tree():
		return
	await _room.get_tree().create_timer(0.5).timeout
	if not is_instance_valid(_room) or not _room.is_inside_tree() or _main.overlay_open():
		return
	var slip: Control = InnSlip.new()
	slip.setup_paper(_room, number, how_high(_session, place))
	_main.open_sheet(slip)


## 여기서 뛰면 지구에서보다 얼마나 높이 오르는가. 중력을 잰 곳만 말한다
static func how_high(session: RefCounted, place_: String) -> String:
	var real: Variant = session.catalog.get_body(place_).get("surface_gravity_ms2")
	if real == null or place_ == Schema.EARTH or not session.worlds.afloat(place_).is_empty() or not place_.begins_with("sol."):
		return ""
	var share := float(real) / 9.80665
	if absf(share - 1.0) < 0.06:
		return Say.t("이곳의 중력은 지구와 거의 같아요. 그래서 뛰는 느낌도 지구와 비슷해요.")
	if share < 1.0:
		return Say.t("이곳의 중력은 지구의 %d%%예요. 같은 힘으로 뛰면 지구에서보다 %s배 높이 올라요.") % [roundi(share * 100.0), _times(1.0 / share)]
	return Say.t("이곳의 중력은 지구의 %s배예요. 같은 힘으로 뛰어도 지구에서만큼 높이 오르지 못해요.") % _times(share)


static func _times(value: float) -> String:
	return Say.fit(("%.1f" % value).trim_suffix(".0"))


## 상태가 바뀌었다. 함께 온 친구가 포장지를 먼저 잡았으면 내 화면에서도 사라진다
func refresh() -> void:
	if place in _session.state()["papers"] and _room.hero != null and not _room.airborne():
		_room.drop_roll()


## 할 일이 있는 자리들
func spots() -> Array:
	if _plan.is_empty():
		return []
	var out: Array = [{"key": "host", "at": Vector2(_plan["host"][0], _plan["host"][1]), "reach": NEAR, "high": TALL * 2.0 + 0.5, "words": Say.t("%s에게 말 걸기") % _person["name"], "tag": _person["name"], "icon": "talk"}]
	var id: int = _plan["thing"][0]
	var stood: Vector3 = _room.scene.nodes[id].position
	var design := _thing()
	var tall := Goods.room_of(design).z
	var wall := Goods.place_of(design) == "wall"
	var deep := 0.4 if wall else Goods.room_of(design).y * 0.5 + 0.5
	out.append(_look_at("thing", Vector2(stood.x, stood.z), deep, stood.y + (tall * 0.5 if wall else tall) + 0.45, Inns.thing_name(place), false))
	if _plan.has("loft"):
		var loft: Dictionary = _plan["loft"]
		var row: Array = loft["items"][loft["thing"][0]]
		out.append(_look_at("loft", Vector2(row[2][0], row[2][1]) * 0.25, 0.7, float(loft["high"]) + Goods.room_of(Rooms.first_design(row)).z + 0.4, Say.t(loft["thing"][1]), true))
	return out


## 물건의 앞(보는 쪽)에 선다. 이름표는 물건 위에 뜬다
func _look_at(key: String, at: Vector2, ahead: float, high: float, name: String, up: bool) -> Dictionary:
	return {"key": key, "at": at + Vector2(0, ahead), "pin": at, "reach": 1.7 if up else 1.9, "high": high, "words": Say.t("%s 살펴보기") % name, "tag": name, "icon": "search", "deck": up}


func _thing() -> Dictionary:
	var item: Dictionary = _room.scene.room["items"][int(_plan["thing"][0]) - 1]
	return _room.scene.designs.filter(func(one: Dictionary) -> bool: return one["id"] == item["design"])[0]


func used(key: String) -> void:
	var slip: Control = InnSlip.new()
	match key:
		"host":
			var one: Dictionary = _room.people[0]
			_room.face(one)
			slip.setup_host(_session, _room, place, _person, Inns.hello(place))
			slip.speech.spoke.connect(func(seconds: float) -> void: one["node"].talk(seconds))
			one["node"].talk(2.6)
			one["node"].wave(1.4)
		"thing":
			slip.setup_thing(_room, Inns.thing_name(place), Inns.thing_words(place), _thing())
		"loft":
			var loft: Dictionary = _plan["loft"]
			slip.setup_thing(_room, Say.t(loft["thing"][1]), Say.t(loft["thing"][2]), Rooms.first_design(loft["items"][loft["thing"][0]]))
	_main.open_sheet(slip)
