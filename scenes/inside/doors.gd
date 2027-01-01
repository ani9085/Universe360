extends Node
## 집에 드나들기. 바깥(surface_view)은 문 앞에서 무엇을 할 수 있는지만 묻고(uses), 들어가면(enter) 나올 때까지 이쪽이 화면을 맡는다.
##   home  내 행성에 놓은 집. 꾸밀 수 있다     post  별빛 우체국     inn  마을에서 놀러 갈 수 있는 한 채(inn.gd)

const DecorSheet := preload("res://scenes/inside/decor_sheet.gd")
const BenchSheet := preload("res://scenes/inside/bench_sheet.gd")
const Inn := preload("res://scenes/inside/inn.gd")
const Inns := preload("res://src/content/inns.gd")
const InsideView := preload("res://scenes/inside/inside_view.gd")
const Visit := preload("res://scenes/inside/visit.gd")
const Mates := preload("res://scenes/inside/mates.gd")
const Props := preload("res://scenes/inside/props.gd")
const Lookout := preload("res://scenes/surface/lookout.gd")
const Neighbours := preload("res://scenes/surface/neighbours.gd")
const Figure := preload("res://scenes/characters/figure.gd")
const PlanetMap := preload("res://scenes/surface/planet_projection.gd")
const Goods := preload("res://src/content/goods.gd")
const Rooms := preload("res://src/content/rooms.gd")
const Inside := preload("res://src/home/rooms.gd")
const Indoors := preload("res://src/home/indoors.gd")
const FirstLetterSheet := preload("res://scenes/ui/first_letter_sheet.gd")
const InnSlip := preload("res://scenes/ui/inn_slip.gd")
const PostRoom := preload("res://src/content/post_room.gd")
const LostMail := preload("res://src/content/lost_mail.gd")
const Schema := preload("res://src/contracts/schema.gd")
const Own := preload("res://src/content/own_world.gd")
const Say := preload("res://src/core/say.gd")
const Sfx := preload("res://src/ui/sfx.gd")

const REACH := 6.0
const CLEAR := 4.2                  ## 문 앞에서 이웃이 비켜서는 거리
const PATH := 6.0                   ## 착륙장 쪽에서 문이 보이게, 문 앞에서 이만큼 나온 길목도 비운다
const FRONT := 8.0                  ## 마을 집의 한가운데에서 문 앞까지
const PHOTO := Vector2i(512, 400)

var inside: Control                 ## 지금 들어와 있는 방. 밖이면 null
var where: Dictionary = {}          ## {"kind": home | post | inn, "id"}
var busy := false                   ## 문을 여닫는 중

var inn: RefCounted                 ## 마을의 집이나 우체국에 들어와 있을 때 그 방의 살림
var visit: Node                     ## 나를 따라 들어온 손님. 없으면 null
var _view: Node3D
var _session: RefCounted
var _main: Node
var _ui: Control
var _window: Image                  ## 지금 방의 창에 걸린 풍경


func setup(view: Node3D, session: RefCounted, main: Node, ui: Control) -> void:
	_view = view
	_session = session
	_main = main
	_ui = ui


func _exit_tree() -> void:
	if inside != null and is_instance_valid(inside):
		inside.queue_free()


## 문 앞의 자리(평면). 없으면 INF
func _porch(kind: String) -> Vector2:
	if kind == "post" and _view.world.id == Schema.EARTH and _view.world.landmark != Vector2.INF:
		var at: Vector2 = _view.world.landmark
		return at - at.normalized() * (float(_view.world.landmark_radius) + 1.5)
	if kind == "inn" and _view.garden == null:
		var home := Inn.open_home(_session, _view.world.id)
		if home >= 0 and home < _view.world.homes.size():
			var stood: Transform3D = _view.world.homes[home]["node"].transform
			return PlanetMap.from_sphere(stood.origin - stood.basis.z.normalized() * FRONT)
	return Vector2.INF


## 이웃이 서지 않을 문 앞 [{normal, angle, near}]. 문을 막고 서면 들어가기보다 말 걸기가 먼저 골라진다
func kept_clear() -> Array:
	var out: Array = []
	for kind: String in ["post", "inn"]:
		var porch := _porch(kind)
		if porch == Vector2.INF:
			continue
		for spot: Vector2 in [porch] if kind == "inn" else [porch, porch - porch.normalized() * PATH]:
			out.append({"normal": PlanetMap.normal_at(spot.x, spot.y), "angle": CLEAR / PlanetMap.radius, "near": cos(CLEAR / PlanetMap.radius)})
	return out


## 여기서 들어갈 수 있는 문 [{kind, door, words, far, house}]. 문 앞까지 온 것이니 문을 곱절 가까이 있는 것으로 친다.
## 곁에 이웃도 서 있으면 집(house)과 이웃 가운데 바라보는 쪽이 먼저다(surface_view.gd 의 _uses)
func uses(here: Vector2) -> Array:
	var porch := _porch("post")
	if porch != Vector2.INF and here.distance_to(porch) < REACH:
		return [{"kind": "door", "door": {"kind": "post"}, "words": Say.t("우체국에 들어가기"), "far": here.distance_to(porch) / REACH * 0.5,
				"house": PlanetMap.normal_at(_view.world.landmark.x, _view.world.landmark.y)}]
	porch = _porch("inn")
	if porch != Vector2.INF and here.distance_to(porch) < REACH:
		return [{"kind": "door", "door": {"kind": "inn"}, "words": Say.t("집 안에 들어가기"), "far": here.distance_to(porch) / REACH * 0.5,
				"house": (_view.world.homes[Inn.open_home(_session, _view.world.id)]["node"] as Node3D).transform.origin.normalized()}]
	return []


## 바깥에서 보이는 이름표. 가까이 왔을 때만
func pins(here: Vector2) -> Array:
	var hall := _porch("post")
	if hall != Vector2.INF and here.distance_to(hall) < 34.0:
		var door: Vector3 = _view.world.symbol.transform * Vector3(0.0, 2.2, -2.3)
		return [{"key": "hall", "slide": true, "at": door, "up": door.normalized(), "icon": "door", "words": Say.t("들어가기")}]
	var porch := _porch("inn")
	if porch == Vector2.INF or here.distance_to(porch) > 34.0:
		return []
	var home: int = Inns.of(_view.world.id)["home"]
	var side: Vector2 = porch + (_view.world.homes[home]["door"] as Vector2).orthogonal() * (-5.5 if home % 2 == 0 else 5.5)          # 주인이 선 쪽의 반대
	return [{"key": "inn", "slide": true, "at": PlanetMap.to_sphere(side.x, side.y, 5.0), "up": PlanetMap.normal_at(porch.x, porch.y), "icon": "door", "words": Say.t("놀러 오세요")}]


## 누르면 걸어가서 들어가는 것 [글쇠, 자리, 높이, 반지름]. 우체국은 파란 문만 문이고, 지붕과 간판은 '이곳은' 이야기다.
## 마을 집은 따로 읽을 이야기가 없으므로 집을 통째로 문으로 친다
func bodies() -> Array:
	if _porch("post") != Vector2.INF:
		return [["hall", PlanetMap.from_sphere(_view.world.symbol.transform * Vector3(0.0, 0.3, -2.0)), 5.0, 2.4]]
	if _porch("inn") != Vector2.INF:
		return [["inn", PlanetMap.from_sphere((_view.world.homes[Inns.of(_view.world.id)["home"]]["node"] as Node3D).transform.origin), 8.0, 4.0]]
	return []


func porch_way(kind: String) -> Vector3:
	var porch := _porch(kind)
	return PlanetMap.normal_at(porch.x, porch.y)


## 방 안에서 지도를 펴면 바깥까지 통째로 치워진다. 접었을 때 그 방 그 자리로 돌아올 수 있게 적어 둔다
func mark_map() -> Dictionary:
	if inside == null or busy:
		return {}
	return {"where": where.duplicate(true), "photo": _window, "at": inside.mark_place()}


## 지도를 접었다. 문을 여닫는 장면 없이 있던 자리에 다시 선다
func fold_map(step: Dictionary) -> void:
	where = step["where"]
	if where["kind"] == "home" and (_view.garden == null or not _view.garden.things.has(where["id"])):
		where = {}                     # 지도를 보던 사이에 집이 치워졌다
		return
	_open(step["photo"])
	if inside == null:
		where = {}
		return
	inside.take_place(step["at"])


## 꾸며 둔 집 안. 아직 들어간 적이 없으면 빈 것
func room() -> Dictionary:
	return Indoors.room_of(_session.state()["home"], where.get("id", 0))


## 들어갈 수 있는 내 집인가. 친구의 행성에서는 주인이 꾸며 둔 집만
func opens(thing: Dictionary) -> bool:
	return Rooms.has(thing["kind"]) and (_view.garden.mine() or Indoors.room_at(_session.state()["home"], thing["id"]) >= 0)


func enter(door: Dictionary) -> void:
	if busy or inside != null:
		return
	busy = true
	where = door
	_view.walker.stop()
	Sfx.play("hatch", 0.5)
	if door["kind"] == "home" and room().is_empty():
		var opened: Dictionary = _session.dispatch({"type": "HOME_OPEN", "id": door["id"]})
		if not opened["ok"]:
			_main.toast(opened["message"])
			busy = false
			return
	if _main.sheet() != null:                # 땅 파기나 짓기처럼 걸어 다니며 쓰는 종이는 문밖에서 접는다. 방 안에서 바깥 땅을 파는 일이 없게
		_main.close_sheet()
	var photo: Image = await _photo()
	if not is_inside_tree():
		return
	_main.blink(_open.bind(photo), true)


## 들어와 있는 집이 선 쪽. 친구가 같은 집에 있는지 이것으로 안다
func way() -> Vector3:
	return _stood().origin.normalized()


func _stood() -> Transform3D:
	if where["kind"] == "inn":
		return _view.world.homes[Inns.of(_view.world.id)["home"]]["node"].transform
	return _view.world.symbol.transform if where["kind"] == "post" else _view.garden.things[where["id"]]["stood"]


## 집 뒤쪽의 풍경을 찍어 창에 건다. 그래서 창밖에 지금의 철과 날씨와 달이 보인다
func _photo() -> Image:
	if DisplayServer.get_name() == "headless":          # 창 없이 돌리는 검사에서는 찍을 화면이 없다
		var plain := Image.create(PHOTO.x, PHOTO.y, false, Image.FORMAT_RGB8)
		plain.fill(Color("#cfe3ee"))
		return plain
	var stood: Transform3D = _stood()
	var flat := PlanetMap.from_sphere(stood.origin)
	var away := (PlanetMap.from_sphere(stood.origin + stood.basis.z.normalized()) - flat).normalized()          # 모형의 앞은 -Z 다
	var spot := flat + away * 9.0
	var up := PlanetMap.normal_at(spot.x, spot.y)
	var ahead := (PlanetMap.normal_at(spot.x + away.x * 4.0, spot.y + away.y * 4.0) - up).slide(up).normalized()
	var eye := up * (PlanetMap.radius + float(_view.world.height_at(spot.x, spot.y)) + 7.0)
	var lens: Node3D = Lookout.new().setup(_view.world, _view.walker.hero, _view.walker.walls)
	_view.add_child(lens)
	_view.posing = true
	_view.walker.camera.make_current()
	var image: Image = await lens.vista(Transform3D(Basis.IDENTITY, eye).looking_at(eye + ahead * 10.0 - up * 0.9, up), PHOTO)
	_view.posing = false
	lens.queue_free()
	return image


## 창밖 하늘에서 방을 감싸는 빛깔을 얻는다
static func _sky_of(photo: Image) -> Color:
	var sum := Color(0, 0, 0)
	for index: int in range(24):
		sum += photo.get_pixel((index % 8) * 60 + 30, 20 + floori(index / 8.0) * 30)
	return (sum / 24.0).lerp(Color("#efe4d2"), 0.30)


func _open(photo: Image) -> void:
	busy = false
	var state: Dictionary = _session.state()
	var post: bool = where["kind"] == "post"
	var home: bool = where["kind"] == "home"
	if home and room().is_empty():
		return
	var place: String = _view.world.id
	var plan: Array = [room(), state["home"]["designs"]] if home else Inside.furnished(PostRoom.ROOM if post else Inns.of(place))
	if not photo.has_mipmaps():
		photo.generate_mipmaps()
	_window = photo
	inside = InsideView.new()
	inside.setup(_main, plan[0]["kind"], {"hero": state["hero"], "helmet": false, "gravity": _weight(), "sky": _sky_of(photo), "photo": ImageTexture.create_from_image(photo)})
	_ui.add_child(inside)
	if post:
		_dress_post()
	inside.sync(plan[0], plan[1])
	if not home:
		inn = Inn.new().setup(_main, _session, inside, place)
		inside.spots = _post_spots() if post else inn.spots()
	elif _view.guest != null and _view.guest.ready_to_talk() and _view.guest.of(state).get("done", false):          # 부탁을 들어준 손님은 따라 들어온다
		visit = Visit.new().setup(_main, _session, inside, _view.guest.of(state))
		inside.add_child(visit)
	inside.add_child(Mates.new().setup(_view, inside, way()))
	inside.left.connect(leave)
	inside.used.connect(_on_used)
	_main.hud.indoors(true, mine())
	_view.on_inside(true)


## 이곳의 무게(지구 = 1). 바깥에서는 걷기 좋게 조금 다듬지만, 방 안에서는 잰 그대로 뛴다
func _weight() -> float:
	return _session.worlds.weight(_view.world.id, _session.catalog.get_body(_view.world.id).get("surface_gravity_ms2"))


func _dress_post() -> void:
	for row: Array in PostRoom.ROOM["props"]:
		var made := Props.node(row[0])
		if Props.FEET.has(row[0]):
			inside.scene.add_prop(made, Transform3D(Basis(Vector3.UP, deg_to_rad(row[3])), Vector3(row[1], 0, row[2])), Props.FEET[row[0]])
		else:
			var spot: Array = Rooms.wall_spot(inside.scene.shell, row[1])
			inside.scene.add_prop(made, Transform3D(Basis(Vector3.UP, atan2(spot[1].x, spot[1].y)), Vector3(spot[0].x, row[2], spot[0].y)))
	var people: Array = _session.worlds.neighbours(Schema.EARTH, str(_session.state()["hero"]))
	if not people.is_empty():
		var look: Array = Neighbours.figure_of(Schema.EARTH, 0, people[0])
		var chief: Node3D = Figure.new()
		chief.setup(look[0], look[1].merged({"size": 1.4}, true))
		var front: Array = PostRoom.SPOTS.filter(func(row: Array) -> bool: return row[0] == "keeper")[0]
		inside.add_person(chief, Vector2(PostRoom.KEEPER[0], PostRoom.KEEPER[1]), PI, {"call": "keeper", "stand": Vector2(front[1], front[2])})
	inside.spots = _post_spots()


## 지금 할 수 있는 일만 이름표를 단다
func _post_spots() -> Array:
	var state: Dictionary = _session.state()
	var words := {"planets": [Say.t("별의 기억 돌려 보기"), Say.t("별의 기억"), "planet"], "cards": [Say.t("받은 엽서 보기"), Say.t("받은 엽서"), "letter"], "stamps": [Say.t("우표첩 펴기"), Say.t("우표첩"), "album"],
			"night": [Say.t("망원경 들여다보기"), Say.t("오늘 밤하늘"), "search"]}
	if LostMail.open(state, _session.worlds.world_ids()):
		words["lost"] = [Say.t("지워진 편지 살펴보기"), Say.t("지워진 편지"), "letter"]
	if _main.can_light():
		words["light"] = [Say.t("빛 편지 부치기"), Say.t("빛 편지"), "star"]
	else:                              # 첫 편지를 받기 전에 문부터 연 집배원도 여기서 국장님과 이야기한다
		var chief: String = _session.worlds.neighbour(Schema.EARTH, 0, _session.captain_id())["name"]
		words["keeper"] = [Say.t("%s에게 말 걸기") % chief, chief, "talk"]
	var out: Array = []
	for row: Array in PostRoom.SPOTS:
		if words.has(row[0]):
			out.append({"key": row[0], "at": Vector2(row[1], row[2]), "pin": Vector2(PostRoom.KEEPER[0], PostRoom.KEEPER[1]) if row[0] == "keeper" else Vector2(row[1], row[2]), "reach": row[3], "high": row[4], "words": words[row[0]][0], "tag": words[row[0]][1], "icon": words[row[0]][2]})
	return out


func _on_used(key: String) -> void:
	match key:
		"planets": _main.open_planets()
		"cards": _main.open_cards()
		"stamps": _main.open_album()
		"night": _main.open_tonight()
		"lost": _main.open_lost()
		"light": _main.open_light()
		"keeper": _hear_chief()
		Visit.KEY: visit.talk()
		_: inn.used(key)


## 책상 너머의 국장님. 첫 편지가 아직 국장님에게 있으면 여기서 건네고, 받은 다음에는 이제 어디로 갈지 말해 준다
func _hear_chief() -> void:
	inside.face(inside.people[0])
	if not _session.state()["first_letter"]:
		_main.open_sheet(FirstLetterSheet.new().setup_first(_main, func() -> void:
			_main.close_sheet()
			_hear_chief.call_deferred(), true))
		return
	var person: Dictionary = _session.worlds.neighbour(Schema.EARTH, 0, _session.captain_id())
	var task: Dictionary = _session.missions.current(_session.state())
	var one: Dictionary = inside.people[0]
	var slip: Control = InnSlip.new()
	slip.setup_host(_session, inside, Schema.EARTH, person, person["talk"] if task.is_empty() else "%s. %s" % [task["title"], task["hint"]])
	slip.speech.spoke.connect(func(seconds: float) -> void: one["node"].talk(seconds))
	one["node"].talk(2.6)
	one["node"].wave(1.4)
	_main.open_sheet(slip)


# ───────────────────────── 꾸미기 ─────────────────────────

## 지금 들어와 있는 방이 내 것인가
func mine() -> bool:
	return where.get("kind") == "home" and _view.garden != null and _view.garden.mine()


func toggle_decor() -> void:
	if _main.sheet() is DecorSheet:
		_main.close_sheet()
	elif inside != null and mine():
		decorate()


func decorate() -> Control:
	var sheet := DecorSheet.new()
	sheet.setup_decor(_main, self)
	_main.open_sheet(sheet, false)
	return sheet


## 공작대를 편다. target 을 주면 놓인 그것을 고치고, 아니면 만든 것을 방에 놓아 준다
func open_bench(start: Dictionary, target: Dictionary) -> void:
	var sheet := BenchSheet.new()
	sheet.setup_bench(_main, start, target)
	sheet.closed.connect(func() -> void: decorate.call_deferred(), CONNECT_ONE_SHOT)
	sheet.made.connect(func(id: int) -> void:
		_main.close_sheet()
		refresh()
		var shelf := decorate()
		if target.is_empty():
			shelf.put(id)
		else:
			shelf.choose(target["item"])
	, CONNECT_ONE_SHOT)
	_main.open_sheet(sheet)


## 상태가 바뀌었다
func refresh() -> void:
	if inside == null:
		return
	if inn != null:
		inn.refresh()
	if where["kind"] == "post":
		inside.spots = _post_spots()
	elif where["kind"] == "inn":
		inside.spots = inn.spots()
	elif room().is_empty():
		leave()                        # 그사이에 집이 치워졌다
	else:
		inside.sync(room(), _session.state()["home"]["designs"])
		if visit != null:
			visit.sync()


func leave() -> void:
	if inside == null or busy:
		return
	busy = true
	Sfx.play("hatch", 0.5)
	_main.blink(_close, true)


func _close() -> void:
	busy = false
	if inside == null:
		return
	_ui.remove_child(inside)
	inside.queue_free()
	inside = null
	_window = null
	inn = null
	if visit != null and _view.guest != null:                  # 손님도 문 앞으로 나온다
		_view.guest.step_out(_stood())
	visit = null
	where = {}
	_main.hud.indoors(false)
	_view.on_inside(false)
