extends Node3D
## 내 행성의 땅 위. 놓아 둔 물건과 햇빛 모으개, 행성 오르골을 세우고, 새 물건을 놓을 자리를 보여 준다.
## 규칙은 src/home/home.gd 가 정한다. 여기서는 땅을 보고 물속과 가파른 비탈만 더 거른다.

const Say := preload("res://src/core/say.gd")
const Own := preload("res://src/content/own_world.gd")
const Things := preload("res://src/content/home_things.gd")
const Home := preload("res://src/home/home.gd")
const Indoors := preload("res://src/home/indoors.gd")
const Ground := preload("res://src/content/home_ground.gd")
const Lines := preload("res://src/content/home_lines.gd")
const Laid := preload("res://scenes/surface/laid.gd")
const Stargate := preload("res://scenes/surface/stargate.gd")
const Korean := preload("res://src/core/korean.gd")
const PlanetMap := preload("res://scenes/surface/planet_projection.gd")
const Footprint := preload("res://scenes/common/footprint.gd")
const Clay := preload("res://scenes/common/clay.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Settings := preload("res://src/ui/settings.gd")

const REACH := 7.5                 ## 이만큼 다가서면 옮기거나 넣을 수 있다(물건의 가장자리에서 잰 거리)
const AHEAD := 10.0                ## 걷는 이의 앞, 이만큼 떨어진 곳에 놓을 자리를 보여 준다
const TILT := 0.9                  ## 물건을 든 동안 카메라가 내려다보는 각도. 낮게 보면 놓을 자리가 걷는 이의 등에 가린다
const SUNK := [0.6, 0.9]           ## 비탈에서 키의 5분의 1보다 깊이 묻히면 놓지 않는다. 그 깊이의 가장 작은 값과 큰 값(m). 집이 더 기울면 위쪽에서 다가온 머리가 지붕에 닿는다
const CIRCLES := 14                ## 물건 하나를 막는 원의 수. 등대처럼 울퉁불퉁한 것도 귀퉁이까지 막는다
const BESIDE := 5.0              ## 물건 곁에 선 이의 발이 놓이는 거리(m). 여기 땅이 더 높으면 그만큼 위까지 막는다
const LEANS := 0.35
const SNAP := 5.0                  ## 같은 선의 끝에서 이만큼 가까이 긋기 시작하거나 끝내면 거기에 잇는다(m)
const LAZY := 1.3                  ## 붓이 손끝을 이만큼 늦게 따라온다. 손이 떨려도 선은 매끈하다(m)
const OPEN: Array = ["bench", "mat", "guestbook", "playstand"]      ## 놀러 온 친구도 쓸 수 있는 물건
const RUB := "rub"                 ## 지우개
const GOOD := Color("#fff3cf")
const BAD := Color("#e0705c")

signal drawn                       ## 선 하나를 다 그었거나 지웠다
signal changed                     ## 세운 것이 바뀌어 지나갈 수 없는 자리도 바뀌었다

var solid: Array = []              ## 놓아 둔 물건이 막는 자리(walls 와 같은 꼴)
var mats: Array = []               ## 밟으면 튀어 오르는 것. 막지 않는다
var fixed: Array = []              ## 처음부터 있는 [오르골, 햇빛 모으개]
var things: Dictionary = {}        ## id → {node, flat, kind, at, turn, spin[[조각, 빠르기]]}
var kind := ""                     ## 지금 놓으려는 물건. 비어 있으면 놓는 중이 아니다
var moving := -1                   ## 옮기는 중인 물건의 번호. 새 물건이면 -1
var turn := 0
var flat := Vector2.INF
var problem := ""                  ## 지금 자리에 놓을 수 없는 까닭
var laid: Node3D                   ## 그은 선들이 놓인 자리
var pen := ""                      ## 지금 긋는 선의 종류나 지우개. 비어 있으면 긋는 중이 아니다
var stroke: Array = []             ## 긋고 있는 선의 점들
var pacing := false                ## 걸은 자리를 따라 긋는 중
var _brush := Vector3.ZERO         ## 붓의 자리
var _draft_wait := 0.0
var _draft_dirty := false
var _rubbed := false
var _session: RefCounted
var _world: Node3D
var _see: RefCounted
var _ghost: Node3D
var _mat: StandardMaterial3D
var _ring: MeshInstance3D          ## 놓을 자리의 땅에 그리는 둥근 금
var _ring_mat: StandardMaterial3D
var _held := Vector2.INF           ## 손이나 마우스로 짚은 자리. 걸으면 다시 걷는 이의 앞을 따른다
var _held_from := Vector2.INF
var _spin: Array = []
var _resting := false
var _tilt := -1.0                  ## 물건을 들기 전에 내려다보던 각도
var mate := -1                     ## 손님의 부탁에 맞추려면 곁으로 가야 하는 물건의 번호. 없으면 -1
var hole := -1                     ## 들여다보는 구덩이의 번호. 없으면 -1
var shape := ""                    ## 놓인 물건들의 짜임새. 이것이 바뀌면 지나갈 수 없는 자리도 다시 잰다


func setup(session: RefCounted, world: Node3D, see: RefCounted) -> void:
	_session = session
	_world = world
	_see = see
	for spot: Array in [[world.WHEEL_MINE, world.wheel_at], [world.MAT_MINE, world.mat_at]]:
		var node := Clay.prop(spot[0])
		add_child(node)
		node.transform = spot[1]
		fixed.append(node)
		_see.add(node)
		_spin.append_array(_movers(node, spot[0]))
	_mat = StandardMaterial3D.new()
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ring_mat = _mat.duplicate()
	_ring_mat.no_depth_test = true
	_ring = MeshInstance3D.new()
	_ring.material_override = _ring_mat
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.visible = false
	add_child(_ring)
	laid = Laid.new()
	add_child(laid)
	laid.setup(world)
	world.laid = laid
	sync(session.state(), false)


## 이 행성을 꾸밀 수 있는 사람인가. 함께 온 친구는 구경만 한다
func mine() -> bool:
	return not _session.visiting()


## 상태에 맞춰 세우고 거둔다. 바뀐 것만 손댄다.
func sync(state: Dictionary, lively: bool = true) -> void:
	var home: Dictionary = state["home"]
	var now := str(home.get("things", [])) + str(home.get("lines", []))
	for id: int in things:
		if things[id]["kind"] == Stargate.MODEL:
			Stargate.light(things[id]["node"], not home.get("gates", []).is_empty())
	if now == shape:
		return
	shape = now
	var left := things.duplicate()
	for thing: Dictionary in home.get("things", []):
		var id: int = thing["id"]
		left.erase(id)
		var old: Dictionary = things.get(id, {})
		if old.is_empty():
			_stand(thing, lively)
		elif old["at"] != thing["at"] or old["turn"] != thing["turn"] or old["kind"] != thing["kind"]:
			old["node"].queue_free()
			_stand(thing, lively)
	for id: int in left:
		things[id]["node"].queue_free()
		things.erase(id)
	solid = []
	mats = []
	for id: int in things:
		if things[id]["kind"] == "bouncer":
			mats.append({"id": id, "way": PlanetMap.normal_at(things[id]["flat"].x, things[id]["flat"].y), "radius": 3.4, "high": 0.34})
		else:
			solid.append_array(_circles(things[id]))
	_lay(lively)
	solid.append_array(laid.solid)
	_world.make_room(things.values().map(func(one: Dictionary) -> Dictionary: return {"flat": one["flat"], "radius": float(Things.of(one["kind"])["room"]) * 0.1}))
	changed.emit()


## 선을 땅에 놓는다. 놓아 둔 물건과 붙박이가 있는 자리에서는 조각이 비켜 간다
func _lay(lively: bool) -> void:
	var blocks: Array = things.values().map(func(one: Dictionary) -> Dictionary: return {"flat": one["flat"], "radius": float(Things.of(one["kind"])["room"]) * 0.1})
	blocks.append({"flat": Vector2.ZERO, "radius": 13.0})
	for spot: Array in [[_world.wheel, 5.0], [_world.mat, 6.0], [_world.landmark, 7.5]]:
		if spot[0] != Vector2.INF:
			blocks.append({"flat": spot[0], "radius": spot[1]})
	for wall: Dictionary in _world.clear_spots:
		if (wall.get("item", {}) as Dictionary).is_empty():
			blocks.append(wall)
	var draft := {} if stroke.size() < 2 else {"id": 0, "kind": pen, "pts": stroke}
	laid.sync(_session.state()["home"].get("lines", []), blocks, draft, lively)


func _stand(thing: Dictionary, lively: bool) -> void:
	var made: Dictionary = Things.of(thing["kind"])
	var spot := Home.spot(thing["at"])
	if _world.is_wet(spot):
		spot = _world.dry_near(spot)          # 다시 빚은 행성에서 그 자리가 물이 되었으면 가까운 마른 땅에 세운다
	var node := Clay.prop(made["model"])
	if thing["kind"] == "pond":
		Ground.fill(node, laid.brook_kind())
	elif thing["kind"] == Stargate.MODEL:
		Stargate.light(node, not _session.state()["home"]["gates"].is_empty())
	add_child(node)
	var stood: Transform3D = _seat(thing["kind"], spot, thing["turn"])[0]
	node.transform = stood
	_see.add(node)
	things[thing["id"]] = {"id": thing["id"], "node": node, "flat": spot, "kind": thing["kind"], "at": thing["at"], "turn": thing["turn"], "stood": stood, "spin": _movers(node, made["model"]), "tall": _tall(node) * float(made["size"])}
	if lively and not Settings.value("calm"):
		node.transform = Transform3D(stood.basis * 0.2, stood.origin)
		node.create_tween().tween_property(node, "transform", stood, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _seat(what: String, spot: Vector2, turned: int) -> Array:
	var made: Dictionary = Things.of(what)
	return _world.seat(made["model"], spot, LEANS, Vector2.ZERO, TAU * turned / Home.TURNS, float(made["size"]))


static func _movers(node: Node3D, model: String) -> Array:
	var rig: Dictionary = Clay.bundle(model)["rig"]
	return rig.get("turn", []).map(func(part: String) -> Array: return [node.get_node(part), float(rig["turn_speed"])])


static func _tall(node: Node3D) -> float:
	var top := 1.0
	for skin: Node in node.find_children("*", "MeshInstance3D", true, false):
		top = maxf(top, ((skin as MeshInstance3D).transform * (skin as MeshInstance3D).get_aabb()).end.y)
	return top


func _circles(one: Dictionary) -> Array:
	var bare := Transform3D(one["stood"].basis.orthonormalized(), one["stood"].origin)
	var rise := -INF
	var uphill := Vector2.ZERO
	for step: int in range(8):
		var way := Vector2.from_angle(TAU * step / 8.0)
		var high: float = _world.foothold(one["flat"] + way * BESIDE)[1]
		if high > rise:
			rise = high
			uphill = way
	rise -= bare.origin.length() - PlanetMap.radius
	if rise < 0.6:
		rise = 0.0
	var lean := rise * 0.3                       # 비탈에 선 이는 아래쪽으로 몸이 기운다. 비탈 쪽으로만 그만큼 더 비운다
	return Footprint.circles(Things.of(one["kind"])["model"], float(Things.of(one["kind"])["size"]), CIRCLES, rise).map(func(circle: Array) -> Dictionary:
		var at := PlanetMap.from_sphere(bare * Vector3(circle[0].x, 0.0, circle[0].y)) + uphill * lean
		return {"flat": at, "way": PlanetMap.normal_at(at.x, at.y), "radius": float(circle[1]) + lean, "small": false, "item": {}}
	)


func _process(delta: float) -> void:
	_draft_wait -= delta
	if _draft_dirty and _draft_wait <= 0.0:
		_draft_dirty = false
		var from := Time.get_ticks_usec()
		var before: int = laid.count()
		_lay(true)
		if laid.count() > before:
			Sfx.play({"stones": "stone", "fence": "wood", "lights": "glass", "brook": "wade"}[pen], 0.42, randf_range(0.92, 1.12))
		_draft_wait = maxf((Time.get_ticks_usec() - from) * 0.000004, 0.05)      # 긋는 동안 셈에 쓰는 시간은 넷 가운데 하나를 넘지 않는다
	if Settings.value("calm"):
		return
	for mover: Array in _spin:
		(mover[0] as Node3D).rotate_object_local(Vector3.UP, float(mover[1]) * delta)
	for id: int in things:
		for mover: Array in things[id]["spin"]:
			(mover[0] as Node3D).rotate_object_local(Vector3.UP, float(mover[1]) * delta)


# ── 할 수 있는 일 ──

func uses(here: Vector2) -> Array:
	var out: Array = []
	var state: Dictionary = _session.state()
	var box: float = here.distance_to(_world.wheel) / 9.0
	if box < 1.0:
		out.append({"kind": "music", "words": Say.t("행성 오르골 틀기"), "far": box})
	var near := nearest(here)
	if near >= 0 and (mine() or things[near]["kind"] in OPEN or Indoors.room_at(state["home"], near) >= 0):          # 친구의 집은 주인이 꾸며 둔 것만 들어간다
		var one: Dictionary = things[near]
		out.append({"kind": "thing", "index": near, "words": _call(one["kind"]), "far": 0.5 + rim(one, here) / REACH * 0.5})
	if not mine():
		return out
	var sun: float = here.distance_to(_world.mat) / 10.0
	if sun < 1.0:
		var ready: int = _session.home.gathered(state)
		out.append({"kind": "sun", "words": Say.t("햇빛 연료 %d 담기") % ready if ready > 0 else Say.t("햇빛 모으개 살펴보기"), "far": sun})
	if _world.landmark != Vector2.INF and here.distance_to(_world.landmark) < 14.0:
		out.append({"kind": "home", "words": Say.t("별과 행성 다시 빚기"), "far": 1.5})
	return out


func _call(what: String) -> String:
	match what:
		"kiln":
			return Say.t("가마에 불 넣기")
		"house", "tent", "igloo", "lighthouse":
			return Say.t("집 안에 들어가기")
		"bench", "mat":
			return Say.t("앉아서 쉬기")
		"guestbook":
			return Say.t("방명록 펴기")
		"playstand":
			return Say.t("놀이 푯말 보기")
		"stargate":
			return Say.t("별문 노선도 펴기")
	return (Say.t("%s 살펴보기") if Things.is_dug(what) else Say.t("%s 옮기기")) % name_of(what)


## 연못은 그 행성에 따라 다르게 부른다
func name_of(what: String) -> String:
	return Ground.pond_name(laid.brook_kind()) if what == "pond" else Things.name_of(what)


## 물건의 가장자리까지 남은 거리(m)
func rim(one: Dictionary, here: Vector2) -> float:
	return maxf(PlanetMap.normal_at(here.x, here.y).angle_to(PlanetMap.normal_at(one["flat"].x, one["flat"].y)) * PlanetMap.radius - float(Things.of(one["kind"])["room"]) * 0.1, 0.0)


func nearest(here: Vector2) -> int:
	var best := -1
	var least := REACH
	for id: int in things:
		var gap := rim(things[id], here)
		if gap < least:
			least = gap
			best = id
	return best


func pins(walker: Node3D) -> Array:
	var out: Array = []
	var here: Vector2 = walker.flat()
	if here.distance_to(_world.wheel) < 40.0:
		out.append({"key": "music", "at": _high(_world.wheel, 11.0), "up": _high(_world.wheel, 0.0).normalized(), "words": Say.t("행성 오르골")})
	if things.has(mate):
		var one: Dictionary = things[mate]
		out.append({"key": "mate", "at": _high(one["flat"], float(one["tall"]) + 1.6), "up": _high(one["flat"], 0.0).normalized(), "icon": "talk", "ink": Ui.AIRBLUE, "filled": true, "edge": true, "words": name_of(one["kind"])})
	if mine():
		if _world.landmark != Vector2.INF and here.distance_to(_world.landmark) < 34.0:
			out.append({"key": "home", "at": _high(_world.landmark, 15.0), "up": _high(_world.landmark, 0.0).normalized(), "words": Say.t("날개 우체통")})
		var ready: int = _session.home.gathered(_session.state())
		if here.distance_to(_world.mat) < 40.0 or ready >= _session.home.fuel_most() / 2:
			var pin := {"key": "sun", "at": _high(_world.mat, 9.5), "up": _high(_world.mat, 0.0).normalized(), "words": Say.t("햇빛 연료 %d") % ready if ready > 0 else Say.t("햇빛 모으개")}
			if ready > 0:
				pin.merge({"icon": "fuel", "ink": Ui.STAR_DEEP})
			out.append(pin)
	return out


## 눌러서 다가갈 수 있는 것들 [이름표 글쇠, 자리, 높이, 반 너비]
func bodies() -> Array:
	var out: Array = [["music", _world.wheel, 10.0, 4.6]]
	for id: int in things:
		if mine() or things[id]["kind"] in OPEN:
			out.append(["g%d" % id, things[id]["flat"], things[id]["tall"], maxf(float(Things.of(things[id]["kind"])["room"]) * 0.08, 1.8)])
	if not mine():
		return out
	out.append(["sun", _world.mat, 8.0, 4.0])
	if _world.landmark != Vector2.INF:
		out.append(["home", _world.landmark, 13.0, 5.0])
	return out


func _high(at: Vector2, up: float) -> Vector3:
	return PlanetMap.to_sphere(at.x, at.y, _world.height_at(at.x, at.y) + up)


# ── 놓기 ──

## 무엇을 들었거나 긋는 중인가. 그동안에는 땅을 눌러도 걸어가지 않는다
func busy() -> bool:
	return not kind.is_empty() or not pen.is_empty()


## 물건을 손에 든다. id 를 주면 놓여 있던 것을 옮긴다. fetched 면 멀리 있던 것을 걷는 이의 앞으로 불러온다
func take(what: String, id: int = -1, fetched: bool = false) -> void:
	drop()
	kind = what
	moving = id
	turn = things[id]["turn"] if id >= 0 else turn
	_held = things[id]["flat"] if id >= 0 and not fetched else Vector2.INF
	_held_from = Vector2.INF
	if id >= 0:
		things[id]["node"].visible = false
	_ghost = Clay.prop(Things.of(what)["model"])
	add_child(_ghost)
	for skin: Node in _ghost.find_children("*", "MeshInstance3D", true, false):
		(skin as MeshInstance3D).material_overlay = _mat
		(skin as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## 들고 있던 것을 내려놓지 않고 그만둔다. 옮기던 것은 제자리에 남는다
func drop() -> void:
	hole = -1
	mate = -1
	if moving >= 0 and things.has(moving):
		things[moving]["node"].visible = true
	if _ghost != null:
		_ghost.queue_free()
		_ghost = null
	_ring.visible = false
	hold_pen("")
	kind = ""
	_resting = false
	moving = -1
	flat = Vector2.INF
	problem = ""


## 막 놓은 다음. 걷거나 다른 땅을 짚을 때까지 손에 든 것을 감춘다(방금 놓은 것과 겹쳐 빨갛게 보이지 않게)
func rest() -> void:
	_resting = true
	_ghost.visible = false
	_ring.visible = false
	problem = ""


func rotate_ghost() -> void:
	turn = (turn + 2) % Home.TURNS
	Sfx.play("tick", 0.7)


## 손끝이나 마우스가 짚은 땅에 놓을 자리를 둔다
func point(at: Vector2, walker: Node3D) -> void:
	if _resting and at.distance_to(flat) < 4.0:
		return
	_wake()
	_held = at
	_held_from = walker.flat()


func _wake() -> void:
	_resting = false
	if _ghost != null:
		_ghost.visible = true


## 놓을 자리를 다시 잡는다. 걷는 이의 앞이거나, 짚어 둔 자리다.
func aim(walker: Node3D) -> void:
	laid.light_up(walker.normal)
	if not pen.is_empty():
		_aim_pen(walker)
		return
	if _ghost == null:
		if hole >= 0:                      # 구덩이를 들여다보는 동안에도 위에서 본다
			if _tilt < 0.0:
				_tilt = walker.tilt
				walker.tilt = maxf(walker.tilt, TILT)
		elif _tilt >= 0.0:
			walker.tilt = _tilt
			_tilt = -1.0
		return
	if _tilt < 0.0:
		_tilt = walker.tilt
		walker.tilt = maxf(walker.tilt, TILT)
	if _held_from == Vector2.INF:
		_held_from = walker.flat()
	if _resting:
		if walker.flat().distance_to(_held_from) < 3.0:
			return
		_wake()
	if _held == Vector2.INF or walker.flat().distance_to(_held_from) > 2.0:
		_held = Vector2.INF
		_held_from = walker.flat()
		var ahead: Vector3 = (walker.normal + walker.heading * (AHEAD + float(Things.of(kind)["room"]) * 0.1) / PlanetMap.radius).normalized()
		flat = PlanetMap.from_sphere(ahead)
	else:
		flat = _held
	var seat := _seat(kind, flat, turn)
	_ghost.transform = seat[0]
	problem = why_not(kind, flat, turn, moving, float(seat[1]))
	_mat.albedo_color = Color(GOOD if problem.is_empty() else BAD, 0.42)
	_ring_mat.albedo_color = Color(Ui.PAPER if problem.is_empty() else BAD, 0.92)
	_draw_ring(flat, float(Things.of(kind)["room"]) * 0.1 + 0.6)


## 땅의 높낮이를 따라 도는 둥근 금. 위에서 내려다보아도 어디에 놓일지 보인다
func _draw_ring(at: Vector2, wide: float) -> void:
	const PARTS := 36
	var up := PlanetMap.normal_at(at.x, at.y)
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	var front := up.cross(side)
	var draw := SurfaceTool.new()
	draw.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for index: int in range(PARTS + 1):
		var way := side * cos(TAU * index / PARTS) + front * sin(TAU * index / PARTS)
		for far: float in [wide, wide + 0.34]:
			var spot := PlanetMap.from_sphere((up + way * far / PlanetMap.radius).normalized())
			draw.add_vertex(PlanetMap.to_sphere(spot.x, spot.y, _world.height_at(spot.x, spot.y) + 0.12))
	_ring.mesh = draw.commit()
	_ring.visible = true


## 그 자리에 놓을 수 없는 까닭. 규칙(home.gd)이 보는 것에 물과 비탈, 붙박이 물건을 더한다. sunk 를 모르면 -1
func why_not(what: String, at: Vector2, turned: int = 0, own_id: int = -1, sunk: float = -1.0) -> String:
	var words: String = _session.home.why_not(_session.state(), what, Home.pack(at), turned, own_id)
	if not words.is_empty():
		return words
	if _world.is_wet(at):
		return Say.t("물 위에는 놓을 수 없어요.")
	if sunk < 0.0:
		sunk = float(_seat(what, at, turned)[1])
	if sunk > clampf(Footprint.tall(Things.of(what)["model"]) * float(Things.of(what)["size"]) * 0.2, SUNK[0], SUNK[1]):
		return Say.t("너무 가팔라요. 조금 더 평평한 곳에 놓아요.")
	var room := float(Things.of(what)["room"]) * 0.1
	for spot: Array in [[_world.wheel, 5.0], [_world.mat, 6.0], [_world.landmark, 7.5]]:
		if spot[0] != Vector2.INF and spot[0].distance_to(at) < room + float(spot[1]):
			return Say.t("다른 물건과 겹쳐요. 조금 떨어진 곳에 놓아요.")
	return ""


## 지금 자리에 놓는다. 놓았으면 빈 글, 아니면 까닭
func put() -> String:
	if _resting or _ghost == null:
		return ""
	if not problem.is_empty():
		Sfx.play("error", 0.6)
		return problem
	if Things.is_dug(kind):
		return dig({"at": Home.pack(flat), "turn": turn})
	var command := {"type": "HOME_PUT", "kind": kind, "at": Home.pack(flat), "turn": turn} if moving < 0 else {"type": "HOME_MOVE", "id": moving, "at": Home.pack(flat), "turn": turn}
	var done: Dictionary = _session.dispatch(command)
	if not done["ok"]:
		return done["message"]
	Sfx.play("wood")
	return ""


## 땅을 판다. where 는 새 자리 {at, turn} 이거나 파던 자리 {id}. 팠으면 빈 글이고 hole 이 그 자리의 번호가 된다
func dig(where: Dictionary) -> String:
	var done: Dictionary = _session.dispatch({"type": "HOME_DIG"}.merged(where))
	if not done["ok"]:
		return done["message"]
	var list: Array = _session.state()["home"]["things"]
	var id: int = where["id"] if where.has("id") else int(list[-1]["id"])
	drop()
	hole = id
	sync(_session.state())
	_send_mole(things[id])
	return ""


## 두더지가 드릴 모자를 돌리며 솟아올라 흙을 튀기고 다시 들어간다
func _send_mole(one: Dictionary) -> void:
	for beat: int in range(3):
		get_tree().create_timer(0.16 * beat + 0.02).timeout.connect(func() -> void: Sfx.play("stone", 0.6, 0.8 + 0.12 * beat))
	if Settings.value("calm"):
		return
	var base: Transform3D = Transform3D(one["stood"].basis.orthonormalized(), one["stood"].origin)
	var mole := Clay.prop("mole")
	add_child(mole)
	_see.add(mole)
	var low := base * Transform3D(Basis.from_scale(Vector3.ONE * 1.9), Vector3(0, -6.4, 0))
	var high := base * Transform3D(Basis.from_scale(Vector3.ONE * 1.9), Vector3(0, 0.5, 0))
	mole.transform = low
	var spin: Node3D = mole.get_node("spin")
	var go := mole.create_tween()
	go.tween_property(mole, "transform", high, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	go.tween_interval(0.75)
	go.tween_property(mole, "transform", low, 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	go.tween_callback(mole.queue_free)
	mole.create_tween().tween_property(spin, "rotation:y", TAU * 7.0, 1.4)
	var clod := SphereMesh.new()
	clod.radius = 0.30
	clod.height = 0.52
	clod.radial_segments = 8
	clod.rings = 4
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Ui.WOOD_DEEP.lerp(Ui.SOIL, 0.35)
	for index: int in range(12):
		var bit := MeshInstance3D.new()
		bit.mesh = clod
		bit.material_override = paint
		add_child(bit)
		var way := Vector2.from_angle(TAU * index / 12.0 + randf() * 0.4) * randf_range(2.4, 5.0)
		var up := randf_range(3.0, 5.6)
		var big := randf_range(0.6, 1.3)
		var fly := bit.create_tween()
		fly.tween_method(func(t: float) -> void: bit.transform = base * Transform3D(Basis.from_scale(Vector3.ONE * big * (1.0 - t * t * 0.7)), Vector3(way.x * t, 0.6 + up * 4.0 * t * (1.0 - t), way.y * t))
		, 0.0, 1.0, randf_range(0.5, 0.8)).set_delay(0.06 * (index % 4))
		fly.tween_callback(bit.queue_free)
		bit.transform = base


func put_away(id: int) -> void:
	drop()
	if _session.dispatch({"type": "HOME_TAKE", "id": id})["ok"]:
		Sfx.play("pop")


# ── 긋기 ──

## 붓을 든다. 빈 글이면 내려놓는다. 긋던 선은 거기까지 남긴다
func hold_pen(what: String) -> void:
	if pen == what:
		return
	lift_brush()
	pen = what
	pacing = false
	laid.mark(-1)
	_ring.visible = false


## 땅의 한 점에 붓을 댄다
func touch_brush(at: Vector2) -> void:
	if pen.is_empty():
		return
	_rubbed = false
	if pen == RUB:
		rub(at)
		return
	lift_brush()
	var way := PlanetMap.normal_at(at.x, at.y)
	var joint := _joint(way, [])
	stroke = [joint if not joint.is_empty() else Home.pack(at)]
	_brush = Lines.way(stroke[0])


## 붓이 손끝을 따라간다. 손끝이 멀리 건너뛰어도 그 사이를 고르게 잇는다
func draw_to(at: Vector2) -> void:
	if pen == RUB:
		rub(at)
		return
	if stroke.is_empty():
		return
	var goal := PlanetMap.normal_at(at.x, at.y)
	_ring.visible = true
	for _step: int in range(200):
		var far := _brush.distance_to(goal) * PlanetMap.radius
		if far <= LAZY:
			break
		var next := _brush.lerp(goal, minf((far - LAZY) / far, 0.8 / far)).normalized()
		if PlanetMap.from_sphere(next).length() * 10.0 > Home.EDGE - 5:
			break
		_brush = next
		if _brush.distance_to(Lines.way(stroke[-1])) * PlanetMap.radius >= Lines.STEP:
			if Lines.length(stroke) + Lines.STEP > _session.home.line_left(_session.state()):
				break                       # 남은 길이를 다 그었다
			stroke.append(Home.pack(PlanetMap.from_sphere(_brush)))
			_draft_dirty = true
			if Lines.length(stroke) > _session.home.line_each() - Lines.STEP or stroke.size() >= Lines.MOST - 1:
				var last: Array = stroke[-1]
				_commit()                   # 길어지면 거기까지 남기고 그 끝에서 이어 긋는다
				stroke = [last]


## 붓을 뗀다. 그은 것이 짧으면 남기지 않는다. 남겼으면 참
func lift_brush() -> bool:
	_rubbed = false
	if stroke.is_empty():
		return false
	if _brush.distance_to(Lines.way(stroke[-1])) * PlanetMap.radius > 1.2:
		stroke.append(Home.pack(PlanetMap.from_sphere(_brush)))
	var joint := _joint(_brush, stroke[0] if Lines.length(stroke) > 20.0 else [])
	if not joint.is_empty() and stroke.size() > 2 and joint != stroke[0] or not joint.is_empty() and Lines.length(stroke) > 20.0:
		if Lines.way(stroke[-1]).distance_to(Lines.way(joint)) * PlanetMap.radius < Lines.STEP * 0.6 and stroke.size() > 2:
			stroke.pop_back()
		stroke.append(joint)
	return _commit()


## 긋다가 두 손가락으로 화면을 돌리면 긋던 것을 버린다
func forget_stroke() -> void:
	if stroke.is_empty():
		return
	stroke = []
	_draft_dirty = false
	_lay(false)


func _commit() -> bool:
	var points := stroke
	stroke = []
	_draft_dirty = false
	var done := false
	if points.size() >= 2 and Lines.length(points) >= Lines.SHORTEST:
		done = _session.dispatch({"type": "HOME_DRAW", "kind": pen, "points": points})["ok"]
	if done:
		drawn.emit()
	else:
		_lay(false)
	return done


## 같은 선의 끝점이 가까이 있으면 그 점. own 은 긋고 있는 선의 첫 점(한 바퀴 돌아와 닫을 때)
func _joint(way: Vector3, own: Array) -> Array:
	var best: Array = []
	var least := SNAP
	var ends: Array = [own] if not own.is_empty() else []
	for line: Dictionary in _session.state()["home"].get("lines", []):
		if line["kind"] == pen:
			ends.append_array([line["pts"][0], line["pts"][-1]])
	for end: Array in ends:
		var off := Lines.way(end).distance_to(way) * PlanetMap.radius
		if off < least:
			least = off
			best = end
	return best.duplicate()


## 지우개로 문지른다. 닿은 선은 통째로 지워진다
func rub(at: Vector2) -> void:
	var id: int = laid.pick(PlanetMap.normal_at(at.x, at.y))
	if id > 0 and _session.dispatch({"type": "HOME_ERASE", "id": id})["ok"]:
		_rubbed = true
		Sfx.play("pop")
		drawn.emit()


## 걸은 자리를 따라 긋기를 시작하거나 그친다
func pace(walker: Node3D) -> void:
	if pen.is_empty() or pen == RUB:
		return
	if pacing:
		pacing = false
		lift_brush()
	else:
		touch_brush(walker.flat())
		pacing = true
		Sfx.play("tick")


## 붓을 든 동안: 카메라를 조금 높이 두고, 붓이 닿을 땅에 둥근 금을 그린다
func _aim_pen(walker: Node3D) -> void:
	if _tilt < 0.0:
		_tilt = walker.tilt
		walker.tilt = maxf(walker.tilt, TILT)
	if pacing:
		draw_to(walker.flat())
	if stroke.is_empty() and flat == Vector2.INF:
		_ring.visible = false
		return
	var at := PlanetMap.from_sphere(_brush) if not stroke.is_empty() else flat
	_ring_mat.albedo_color = Color(BAD if pen == RUB else Ui.PAPER, 0.92)
	_draw_ring(at, 3.0 if pen == RUB else 1.5)


## 마우스가 가리키는 땅. 누르지 않고 지나가기만 할 때
func hover(at: Vector2) -> void:
	flat = at
	if pen == RUB:
		laid.mark(laid.pick(PlanetMap.normal_at(at.x, at.y)))
