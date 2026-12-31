extends Node
## 겹침 검사. 세계를 하나씩 지어 놓고 모형의 실제 모양으로 파묻힌 곳, 떠 있는 곳, 서로 파고든 곳을 잰다.
##   godot --path . -- --overlap=<폴더>[:<할 일>+<할 일>…[:<세계>+<세계>…]]
## 할 일: stand(땅과의 틈), things(물건끼리), walk(주인공이 닿는 데까지 다가가 보기), folk(이웃이 혼자 노닐 때),
##       trip(주인공이 돌아다닐 때), dance(함께 출 때), pose(모든 이웃 × 모든 춤을 평지에서),
##       room(내 행성에서 물건마다 놓을 수 있는 자리가 얼마나 되나),
##       games(모든 놀이를 스스로 하는 동안. 세계 자리에 놀이 이름을 적는다), base(기지를 키운 다음에 나머지를 잰다), crew(네 사람이 함께 내렸을 때)
## 재는 법: 한쪽 모형의 꼭짓점이 다른 쪽 모형의 속에 들어 있으면, 겉까지 가장 가까운 거리를 파고든 깊이(m)로 본다.

const Shots := preload("res://src/dev/shots.gd")
const Schema := preload("res://src/contracts/schema.gd")
const Clay := preload("res://scenes/common/clay.gd")
const PlanetMap := preload("res://scenes/surface/planet_projection.gd")
const Figure := preload("res://scenes/characters/figure.gd")
const Neighbours := preload("res://scenes/surface/neighbours.gd")
const ExoLooks := preload("res://scenes/surface/exo_looks.gd")
const ExoWorlds := preload("res://src/content/exo_worlds.gd")
const Maker := preload("res://src/content/maker.gd")
const Dances := preload("res://src/content/dances.gd")
const Beat := preload("res://src/ui/beat.gd")
const GamesCheck := preload("res://src/dev/games_check.gd")
const Games := preload("res://scenes/games/registry.gd")
const Things := preload("res://src/content/home_things.gd")
const MINE := "mine"              ## 내 행성. mine0 은 별에 가장 가까운 땅, mine4 는 가장 먼 땅. 물건을 모두 놓고 잰다
const ALL := "stand+things+walk+folk+trip+dance+pose"
const DRAWN: Dictionary = {"stone_a": "그은 징검돌", "stone_b": "그은 징검돌", "stone_c": "그은 징검돌", "post": "그은 울타리 기둥", "gate": "그은 울타리 기둥", "rail": "그은 울타리 살",
		"pole": "그은 등불 기둥", "wire": "그은 등불 줄", "bulb": "그은 등불 줄", "deck": "그은 다리"}
const LOW := 0.30                ## 이보다 깊이 묻히거나 파고들면 눈에 띈다(m). 인형의 키는 7 m쯤이다
const RAYS: Array = [Vector3(0.05, 1.0, 0.03), Vector3(-0.04, -1.0, 0.06), Vector3(1.0, 0.05, -0.04), Vector3(-1.0, 0.03, 0.05), Vector3(0.06, -0.04, 1.0), Vector3(-0.03, 0.05, -1.0)]


## 모형 한 조각: 속인지 알아보는 삼각형들과, 겉에서 고르게 뽑은 점들
class Shape:
	var tri := TriangleMesh.new()
	var faces: PackedVector3Array
	var points := PackedVector3Array()
	var box: AABB
	var turn := 0.0                  ## 삼각형이 바깥을 보는 쪽(1 또는 -1). 0 이면 속이 없는 모형

	func _init(mesh: Mesh, many: int) -> void:
		faces = mesh.get_faces()
		box = mesh.get_aabb()
		if faces.is_empty():
			return
		tri.create_from_faces(faces)
		var stride := maxi(faces.size() / many, 1)
		for index: int in range(0, faces.size(), stride):
			points.append(faces[index])
		# 끝점(가장 멀리 나온 곳)은 꼭 넣는다
		var fine := maxi(faces.size() / 1800, 1)
		for x: int in [-1, 0, 1]:
			for y: int in [-1, 0, 1]:
				for z: int in [-1, 0, 1]:
					var way := Vector3(x, y, z)
					if way == Vector3.ZERO:
						continue
					var best := faces[0]
					for index: int in range(0, faces.size(), fine):
						if faces[index].dot(way) > best.dot(way):
							best = faces[index]
					points.append(best)
		var reach := box.size.length() + 1.0
		var votes := 0
		for ray: Vector3 in RAYS:
			var way := ray.normalized()
			var hit := tri.intersect_ray(box.get_center() - way * reach, way)
			if not hit.is_empty():
				votes += -1 if _slope(int(hit["face_index"]), way) > 0.0 else 1
		turn = signf(votes)

	func _slope(face: int, way: Vector3) -> float:
		return (faces[face * 3 + 1] - faces[face * 3]).cross(faces[face * 3 + 2] - faces[face * 3]).dot(way)

	## 이 점이 속에 있으면 겉까지의 거리, 밖이면 0
	func depth(point: Vector3) -> float:
		if turn == 0.0 or not box.has_point(point):
			return 0.0
		var least := INF
		for ray: Vector3 in RAYS:
			var hit := tri.intersect_ray(point, ray)
			if hit.is_empty() or _slope(int(hit["face_index"]), ray) * turn <= 0.0:
				return 0.0
			least = minf(least, point.distance_to(hit["position"]))
		return least


var _main: Node
var _folder := ""
var _jobs: PackedStringArray = []
var _places: PackedStringArray = []
var _shots: Node
var _shapes: Dictionary = {}         ## Mesh → Shape
var _names: Dictionary = {}          ## Mesh → "모형/조각"
var _lines: PackedStringArray = []
var _ground: TriangleMesh
var _game_things: Array = []         ## 지금 놀이의 [놀이 화면, 둘레의 물건들]
var _found: Dictionary = {}          ## "할 일|무엇" → {depth, count, place, more}


func setup(main: Node, argument: String) -> void:
	_main = main
	var rest := argument.trim_prefix("--overlap=")
	# 폴더에 드라이브 글자("C:")가 있으므로 뒤에서부터 자른다
	var parts := rest.split(":")
	var from := 2 if parts[0].length() == 1 else 1
	_folder = ":".join(parts.slice(0, from))
	_jobs = (parts[from] if parts.size() > from else ALL).split("+")
	if parts.size() > from + 1:
		_places = parts[from + 1].split("+")


func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 60
	DirAccess.make_dir_recursive_absolute(_folder)
	_shots = Shots.new()
	_shots.quiet = true
	_shots.setup(_main, "--shots=%s:x" % _folder)
	add_child(_shots)
	await get_tree().create_timer(0.8).timeout
	for job: String in _jobs:
		if (job not in ALL.split("+") and job not in ["base", "games", "crew", "room"]) or ("games" in _jobs and job not in ["games", "pose"]) or ("crew" in _jobs and _jobs.size() != 1):
			print("실패  겹침 검사 이름이나 묶음을 확인한다: %s" % job)
			get_tree().quit(1)
			return
	if "pose" in _jobs:
		await _pose()
	if "games" in _jobs:
		if not await _games():
			print("실패  놀이를 끝까지 확인하지 못했다")
			get_tree().quit(1)
			return
		_sum_up()
		get_tree().quit()
		return
	var places: Array = Array(_places) if not _places.is_empty() else _main.session.worlds.world_ids() + [Maker.PLACE, "exo~Kepler-186_f", "exo~HD_189733_b", "exo~TOI-700_d", "exo~55_Cnc_e"] + range(5).map(func(reach: int) -> String: return MINE + str(reach))
	if _jobs != PackedStringArray(["pose"]):
		for place: String in places:
			var id := place.replace("~", ":").replace("_", " ") if place.begins_with("exo") else place
			if not id.begins_with(MINE) and not _main.session.worlds.has_world(id):
				print("실패  모르는 마을 %s" % id)
				get_tree().quit(1)
				return
			if "crew" in _jobs:
				if not await _crew(id):
					print("실패  네 사람이 함께 내리지 못했다: %s" % id)
					get_tree().quit(1)
					return
			else:
				await _world(id)
	_sum_up()
	get_tree().quit()


func _say(words: String) -> void:
	print(words)
	_lines.append(words)


## 찾은 것 하나. 같은 것은 가장 깊은 하나만 남기고 몇 번인지 센다.
func _note(job: String, what: String, depth: float, place: String, more: String = "") -> void:
	var key := "%s|%s" % [job, what]
	if not _found.has(key):
		_found[key] = {"depth": depth, "count": 1, "place": place, "more": more}
	else:
		var one: Dictionary = _found[key]
		one["count"] += 1
		if depth <= float(one["depth"]):
			return
		one.merge({"depth": depth, "place": place, "more": more}, true)
	if job.begins_with("놀이") and depth > 0.4:
		_picture(what)


## 가장 깊이 겹친 순간의 화면을 남긴다.
func _picture(what: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(_folder.path_join(what.replace(":", "").replace("/", "_").replace(" ", "_").replace("×", "x") + ".jpg"), 0.8)


func _sum_up() -> void:
	var keys: Array = _found.keys()
	keys.sort_custom(func(a: String, b: String) -> bool:
		var one := a.get_slice("|", 0)
		var two := b.get_slice("|", 0)
		return float(_found[a]["depth"]) > float(_found[b]["depth"]) if one == two else one < two)
	_say("겹침 검사: 눈에 띄는 것 %d가지" % keys.size())
	for key: String in keys:
		var one: Dictionary = _found[key]
		_say("%-7s %5.2f m  %4d번  %-46s %s  %s" % [key.get_slice("|", 0), one["depth"], one["count"], key.get_slice("|", 1), one["place"], one["more"]])
	var file := FileAccess.open(_folder.path_join("overlap.txt"), FileAccess.WRITE)
	file.store_string("\n".join(_lines))
	file.close()


# ───────────────────────── 모양 ─────────────────────────

func _shape(mesh: Mesh, many: int = 160) -> Shape:
	if not _shapes.has(mesh):
		_shapes[mesh] = Shape.new(mesh, many)
	return _shapes[mesh]


func _part(mesh: Mesh, at: Transform3D) -> Dictionary:
	return {"shape": _shape(mesh), "at": at, "back": at.affine_inverse(), "size": at.basis.x.length(), "box": at * mesh.get_aabb()}


## 마디 밑의 보이는 모형을 모은다. 빛무리, 그림자, 유리(투구)는 뺀다.
func _gather(name_: String, node: Node3D) -> Dictionary:
	var parts: Array = []
	for skin: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if skin.mesh == null or not skin.is_visible_in_tree() or skin.mesh is QuadMesh or skin.mesh is PlaneMesh:
			continue
		if skin.material_override == Clay.material("glass") or skin.has_meta("mark"):
			continue
		var one := _part(skin.mesh, skin.global_transform)
		one["name"] = str(skin.name)
		parts.append(one)
	return _thing(name_, parts, node.global_position)


func _thing(name_: String, parts: Array, foot: Vector3) -> Dictionary:
	var box := AABB()
	for index: int in range(parts.size()):
		box = parts[index]["box"] if index == 0 else box.merge(parts[index]["box"])
	return {"name": name_, "parts": parts, "foot": foot, "box": box, "middle": box.get_center(), "reach": box.size.length() * 0.5}


## a 의 점이 b 의 속에 가장 깊이 들어간 만큼(m)과 그 자리
func _into(a: Dictionary, b: Dictionary) -> Array:
	var most := 0.0
	var spot := Vector3.ZERO
	for one: Dictionary in a["parts"]:
		if not (one["box"] as AABB).intersects(b["box"]):
			continue
		for other: Dictionary in b["parts"]:
			if not (one["box"] as AABB).intersects(other["box"]):
				continue
			var shape: Shape = other["shape"]
			var across: Transform3D = other["back"] * one["at"]
			for point: Vector3 in (one["shape"] as Shape).points:
				var there := across * point
				if shape.box.has_point(there):
					var deep := shape.depth(there) * float(other["size"])
					if deep > most:
						most = deep
						spot = one["at"] * point
	return [most, spot]


func _touch(a: Dictionary, b: Dictionary) -> Array:
	if (a["middle"] as Vector3).distance_to(b["middle"]) > float(a["reach"]) + float(b["reach"]) or not (a["box"] as AABB).intersects(b["box"]):
		return [0.0, Vector3.ZERO]
	var one := _into(a, b)
	var two := _into(b, a)
	return one if one[0] >= two[0] else two


## 그려진 땅에서 이 점이 얼마나 위에 있는가(아래면 음수)
func _above(point: Vector3) -> float:
	var up := point.normalized()
	var hit := _ground.intersect_ray(up * (PlanetMap.radius + 95.0), -up)
	return point.length() - (hit["position"] as Vector3).length() if not hit.is_empty() else 0.0


# ───────────────────────── 한 세계 ─────────────────────────

## 걸음을 떼기 전, 같은 로켓에서 내린 네 사람의 몸과 둘레의 물건을 잰다.
func _crew(place: String) -> bool:
	await _shots._go("friends=%s/land" % place.replace(":", "~").replace(" ", "_"))
	var view: Node = _main.view
	if view.crew == null or view.crew.people.size() != 3:
		return false
	var bodies := [_gather("선장", view.walker.hero)]
	for seat: int in range(1, 4):
		if not view.crew.people.has(seat):
			return false
		bodies.append(_gather("친구%d" % seat, view.crew.people[seat]["node"]))
	var things := _things(view, place)
	var gap := INF
	for index: int in range(bodies.size()):
		var body: Dictionary = bodies[index]
		if body["parts"].is_empty():
			return false
		var near := _near(things, body["middle"], body["reach"])
		for next: int in range(index + 1, bodies.size()):
			gap = minf(gap, PlanetMap.radius * (body["foot"] as Vector3).angle_to(bodies[next]["foot"]))
			near.append(bodies[next])
		for other: Dictionary in near:
			var met := _touch(body, other)
			if met[0] > LOW:
				_note("함께 내림", "%s × %s" % [body["name"], other["name"]], met[0], place)
	_say("함께 내림 %s 네 자리의 가장 짧은 간격 %.2f m" % [place, gap])
	return true


func _world(place: String) -> void:
	if place.begins_with(MINE):
		await _shots._mine("land", PackedStringArray(["land", "reach=" + place.trim_prefix(MINE), "things=%d" % Things.order().size(), "holes=6", "all"] + (["draw"] if not OS.has_environment("BARE") else [])))      # BARE=1 이면 선을 긋지 않은 땅을 재어 견준다
	else:
		_shots._stage(place, true, func(state: Dictionary) -> void:              # 마을에는 별문의 짝문도 세워 두고 잰다
			state["home"] = {"star": "yellow", "reach": 2, "tilt": 1, "moons": 1, "words": 312, "name": "", "since": 0, "fuel_at": 0, "next": 1}.merged(Schema.home_blank())
			if place != Maker.PLACE:                  # 숨은 행성에는 별문이 이어지지 않는다
				state["home"].merge({"gate": true, "gates": [place]}, true))
	await get_tree().create_timer(0.3).timeout
	var view: Node = _main.view
	for _wait: int in range(900):
		if not view._landing:
			break
		await get_tree().process_frame
	if "base" in _jobs:
		if view.yard == null:
			return
		_shots._grow(9000)
	await get_tree().create_timer(1.6).timeout
	view.set_process(false)
	if view.yard != null:
		view.yard.sync(_main.session.state(), true)          # 그사이 자동 관리가 지은 시설까지 다 자란 모습으로
		view._refresh_walls()
	_ground = TriangleMesh.new()
	_ground.create_from_faces(view.world.ground_faces())
	var began := Time.get_ticks_msec()
	var things := _things(view, place)
	if "room" in _jobs and view.garden != null:
		_count_room(view, place)
	if "base" in _jobs:
		print("기지 %s: 시설 %d채, 돌림판 %s, 별길 문 %s, 가장 가까운 시설 %.1f / %.1f m" % [place, view.yard._nodes.size(), view.world.wheel.round(), view.world.road_door.round(),
				_nearest(view, view.world.wheel), _nearest(view, view.world.road_door)])
	if "stand" in _jobs:
		_check_stand(place, view, things)
	if "things" in _jobs:
		_check_things(place, things)
	if "walk" in _jobs:
		_check_walk(place, view, things)
	if "folk" in _jobs:
		_check_folk(place, view, things)
	if "trip" in _jobs:
		_check_trip(place, view, things)
	if "dance" in _jobs:
		await _check_dance(place, view, things)
	print("잼  %-20s 물건 %d개, %.1f초" % [place, things.size(), (Time.get_ticks_msec() - began) * 0.001])


## 착륙장에서 100 m 안쪽의 자리 삼백 곳 가운데 놓을 수 있는 곳의 비율
func _count_room(view: Node, place: String) -> void:
	var words: PackedStringArray = []
	for kind: String in Things.order():
		var free := 0
		for step: int in range(300):
			free += int(view.garden.why_not(kind, Vector2.from_angle(step * 2.4) * (21.0 + step * 0.26)).is_empty())
		words.append("%s %d%%" % [Things.of(kind)["name"], roundi(free / 3.0)])
	_say("자리 %s  %s" % [place, ", ".join(words)])


func _nearest(view: Node, flat: Vector2) -> float:
	var least := INF
	for building: Dictionary in _main.session.state()["colonies"].get(view._place, {}).get("buildings", []):
		var at: Vector2 = PlanetMap.cell_center(int(building["grid_x"]), int(building["grid_y"]))
		least = minf(least, view.world.gap(at, flat))
	return least


func _things(view: Node, place: String) -> Array:
	var world: Node3D = view.world
	var out: Array = []
	for index: int in range(world.homes.size()):
		out.append(_gather("집", world.homes[index]["node"]))
	if world.symbol != null:
		out.append(_gather("상징물", world.symbol))
	if view.garden == null:
		out.append(_gather("돌림판", view._wheel))
		out.append(_gather("놀이 보따리", view._mat))
	if view._gate != null:
		out.append(_gather("짝문", view._gate))
	elif view.garden != null:
		out.append(_gather("행성 오르골", view.garden.fixed[0]))
		out.append(_gather("햇빛 모으개", view.garden.fixed[1]))
	for piece: Node3D in view._road_door.get_children() if view._road_door != null else []:
		out.append(_gather("별길 문" if piece.position.z > -2.0 else "봉투 계단", piece))
	out.append(_gather("로켓", view._ship.body))
	for pad: Node in world.get_children():
		if pad.get_script() == world.LandingPad:
			out.append(_gather("착륙장", pad))
	for thing: Dictionary in view._hidden:
		out.append(_gather("숨은 물건", thing["node"]))
	for bridge: Node in world.scenery.find_children("Bridge*", "MeshInstance3D", true, false):
		out.append(_gather("다리", bridge))
		out.back()["foot"] = (bridge as MeshInstance3D).mesh.get_aabb().get_center()
	if view.garden != null:
		for one: Dictionary in view.garden.things.values():
			out.append(_gather("꾸민 " + Things.of(one["kind"])["name"], one["node"]))
		var laid: Node3D = view.garden.laid
		for name_: String in laid._pieces:
			for piece: Array in laid._pieces[name_]:
				out.append(_thing(DRAWN[name_], [_part(laid.shape(name_), piece[0])], (piece[0] as Transform3D).origin))
		if laid._planks != null:
			out.append(_thing(DRAWN["deck"], [_part(laid._planks.mesh, laid._planks.global_transform)], laid._planks.mesh.get_aabb().get_center()))
	if view.yard != null:
		for pile: Node in view.yard.get_children():
			if pile is Node3D and not pile is MeshInstance3D and (pile as Node3D).visible and not pile in view.yard._nodes.values():
				out.append(_gather("광물 더미", pile))
		var types: Dictionary = {}
		for building: Dictionary in _main.session.state()["colonies"].get(place, {}).get("buildings", []):
			types[building["id"]] = building["type"]
		for id: String in view.yard._nodes:
			out.append(_gather("시설 " + str(types.get(id, "")), view.yard._nodes[id]))
	var names: Dictionary = {}
	for kind: Array in world.look["scatter"] + [[world.look["house"]]]:
		var bundle := Clay.bundle(str(kind[0]))
		for part: String in bundle.get("parts", {}):
			names[bundle["parts"][part]] = str(kind[0])
	for item: Dictionary in world._props:
		if item["gone"]:
			continue
		var parts: Array = []
		var name_ := "먼 집"
		var own: Transform3D = item["transform"]
		for ref: Array in item["refs"]:
			parts.append(_part((ref[0] as MultiMesh).mesh, own))
			name_ = names.get((ref[0] as MultiMesh).mesh, "?")
		if parts.is_empty():
			var bundle := Clay.bundle(str(world.look["house"]))
			var pivots: Dictionary = bundle["rig"].get("pivots", {})
			for part: String in bundle["parts"]:
				parts.append(_part(bundle["parts"][part], own.translated_local(Clay.to_vector(pivots[part]) if pivots.has(part) else Vector3.ZERO)))
		var thing := _thing(name_, parts, own.origin)
		thing["prop"] = true
		thing["size"] = item["size"]
		out.append(thing)
	return out


## 강이나 못 위에 놓인 자리인가. 그은 길이 받쳐 주는 곳도 물로 친다
func _afloat(world: Node3D, foot: Vector3) -> bool:
	var flat := PlanetMap.from_sphere(foot)
	return world.is_sea(flat) or not world.scenery.liquid(foot.normalized(), flat).is_empty()


## 물건의 발치가 땅에 닿아 있는가: 둘레를 열둘로 나눠 저마다 가장 낮은 점의 높이를 본다.
func _check_stand(place: String, view: Node, things: Array) -> void:
	for thing: Dictionary in things:
		if thing["name"] in ["다리", "봉투 계단", "로켓", "착륙장", DRAWN["wire"], DRAWN["rail"], DRAWN["deck"]] or thing["name"] in DRAWN.values() and _afloat(view.world, thing["foot"]):
			continue
		var up := (thing["foot"] as Vector3).normalized()
		var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.UP).normalized()
		var other := up.cross(side)
		var lows: Array = []
		lows.resize(12)
		lows.fill(INF)
		var points: Array = []
		var tall := 0.0
		for part: Dictionary in thing["parts"]:
			var own: Vector3 = (part["at"] as Transform3D).basis.y.normalized()      # 비탈에 붙어 기운 바위는 제 위쪽으로 잰다
			for point: Vector3 in (part["shape"] as Shape).points:
				var at: Vector3 = part["at"] * point
				var off := at - (thing["foot"] as Vector3)
				tall = maxf(tall, off.dot(own))
				points.append([at, off.dot(own), Vector2(off.dot(side), off.dot(other))])
		for one: Array in points:
			if one[1] > maxf(tall * 0.10, 0.25):
				continue
			# 모형이 본디 땅에서 들려 있는 만큼은 뺀다
			var sector := int(fposmod((one[2] as Vector2).angle(), TAU) / TAU * 12.0) % 12
			lows[sector] = minf(lows[sector], _above(one[0]) - float(one[1]))
		var highest := -INF
		var lowest := INF
		for low: float in lows:
			if low < INF:
				highest = maxf(highest, low)
				lowest = minf(lowest, low)
		if highest > LOW:
			_note("뜸", thing["name"], highest, place, "발치 둘레 %.1f ~ %.1f m, 자리 %s" % [lowest, highest, PlanetMap.from_sphere(thing["foot"]).round()])
		if tall > 0.0 and -lowest > maxf(tall * 0.22, 0.8):
			_note("묻힘", thing["name"], -lowest, place, "키 %.1f m, 자리 %s" % [tall, PlanetMap.from_sphere(thing["foot"]).round()])


func _check_things(place: String, things: Array) -> void:
	for one: int in range(things.size()):
		for two: int in range(one + 1, things.size()):
			var a: Dictionary = things[one]
			var b: Dictionary = things[two]
			if (a["middle"] as Vector3).distance_to(b["middle"]) > float(a["reach"]) + float(b["reach"]):
				continue
			if a["name"] == "별길 문" and b["name"] in ["별길 문", "봉투 계단"] or a["name"] == "봉투 계단" and b["name"] == "봉투 계단" or a["name"] == "로켓" and b["name"] == "착륙장":
				continue
			if a["name"] in DRAWN.values() and b["name"] in DRAWN.values():
				continue
			var met := _touch(a, b)
			if met[0] > LOW:
				_note("물건끼리", "%s × %s" % [a["name"], b["name"]], met[0], place, "(%s)" % PlanetMap.from_sphere(b["foot"]).round())


# ───────────────────────── 주인공이 다가가 보기 ─────────────────────────

func _check_walk(place: String, view: Node, things: Array) -> void:
	var walker: Node3D = view.walker
	var hero: Node3D = walker.hero
	walker.company = []
	walker.elbows = []
	var kinds: Dictionary = {}
	for thing: Dictionary in things:
		if thing["name"] in ["착륙장", "봉투 계단", "숨은 물건"] + view.world.SOFT or thing["name"] in DRAWN.values() and thing["name"] != DRAWN["pole"]:
			continue                          # 울타리는 뛰어넘고 징검돌은 딛는다
		# 같은 나무는 큰 것과 작은 것 몇 그루만 본다
		var key := "%s%d" % [thing["name"], int(float(thing.get("size", 0.0)) * 1.5)]
		kinds[key] = int(kinds.get(key, 0)) + 1
		if kinds[key] > 3:
			continue
		var tall := 0.0
		var up := (thing["foot"] as Vector3).normalized()
		for part: Dictionary in thing["parts"]:
			for point: Vector3 in (part["shape"] as Shape).points:
				tall = maxf(tall, _above(part["at"] * point))
		var most := 0.0
		var at := Vector2.ZERO
		var center := false
		for turn: int in range(8):
			var way := PlanetMap.basis_for(up).z.rotated(up, TAU * turn / 8.0)
			var far: float = thing["reach"] + 6.0
			var last := Vector3.INF
			# 밖에서 안으로 0.5 m 씩 들어간다. 벽이 밀어내거나 물이면 멈춘다.
			while far >= 0.0:
				var spot := (up + way * far / PlanetMap.radius).normalized()
				if walker._push_out(spot).angle_to(spot) * PlanetMap.radius > 0.02 or view.world.is_deep(PlanetMap.from_sphere(spot)):
					break
				last = spot
				far -= 0.5
			if last == Vector3.INF:
				continue
			if far < 0.0:
				center = true
			walker.normal = last
			walker.heading = walker.tangent(up - last, last) if last.angle_to(up) > 0.001 else walker.tangent(way, last)
			walker._snap = true
			walker._stand()
			var met := _touch(_gather("주인공", hero), thing)
			if met[0] > most:
				most = met[0]
				at = PlanetMap.from_sphere(last)
		if most > LOW:
			_note("다가감", "%s%s" % [thing["name"], " (그대로 통과)" if center else ""], most, place, "키 %.1f m, 크기 %.1f, 선 자리 %s, 물건 자리 %s" % [tall, thing.get("size", 0.0), at.snappedf(0.1), PlanetMap.from_sphere(thing["foot"]).snappedf(0.1)])


# ───────────────────────── 이웃이 혼자 노닐 때 ─────────────────────────

func _near(things: Array, at: Vector3, reach: float) -> Array:
	return things.filter(func(thing: Dictionary) -> bool: return (thing["middle"] as Vector3).distance_to(at) < float(thing["reach"]) + reach and thing["name"] != "착륙장")


## 인형의 가장 낮은 점이 디딘 곳보다 얼마나 아래(음수)인가. 다리와 얼음 위도 셈한다.
func _sole(person: Dictionary, world: Node3D) -> float:
	var low := INF
	for part: Dictionary in person["parts"]:
		for point: Vector3 in (part["shape"] as Shape).points:
			var at: Vector3 = part["at"] * point
			var flat := PlanetMap.from_sphere(at)
			low = minf(low, at.length() - PlanetMap.radius - maxf(world.height_at(flat.x, flat.y), world.foot_at(flat.x, flat.y) if world.scenery.on_bridge(flat) > -500.0 else -INF))
	return low


func _check_folk(place: String, view: Node, things: Array) -> void:
	var far := Vector3.DOWN
	var folk: Node3D = view.folk
	var world: Node3D = view.world
	for person: Dictionary in folk.people:
		person["wait"] = 0.2
	for step: int in range(2400):
		folk.update(0.1, far, -1)
		if step % 6 != 0:
			continue
		var bodies: Array = []
		for person: Dictionary in folk.people:
			bodies.append(_gather("이웃", person["node"]))
		for index: int in range(bodies.size()):
			var body: Dictionary = bodies[index]
			var flat: Vector2 = folk.people[index]["flat"]
			if world.scenery.on_bridge(flat) > -500.0 or world.is_wet(flat):
				_note("이웃", "강이나 다리에 들어섬", world.foot_at(flat.x, flat.y) - world.height_at(flat.x, flat.y), place, str(flat.round()))
			for thing: Dictionary in _near(things, body["middle"], body["reach"]):
				var met := _touch(body, thing)
				if met[0] > LOW:
					_note("이웃", "× " + str(thing["name"]), met[0], place, "%d번째 이웃, %s" % [index + 1, flat.round()])
			for other: int in range(index + 1, bodies.size()):
				var met := _touch(body, bodies[other])
				if met[0] > LOW:
					_note("이웃", "× 이웃", met[0], place, "%d, %d번째" % [index + 1, other + 1])


# ───────────────────────── 주인공이 돌아다닐 때 ─────────────────────────

func _check_trip(place: String, view: Node, things: Array) -> void:
	var walker: Node3D = view.walker
	var random := RandomNumberGenerator.new()
	random.seed = hash(place)
	walker.company = view.folk.ways()
	walker.elbows = view.folk.rooms()
	walker.put(Vector2(12, 0), Vector2(1, 0))
	for goal: int in range(14):
		# 집과 이웃 둘레를 오간다. 내 행성에서는 놓아 둔 물건 둘레를 오간다
		var stops: Array = view.world.homes if view.garden == null else view.garden.things.values()
		var home: Dictionary = stops[goal * 5 % stops.size() if view.garden != null else goal % stops.size()]
		var flat: Vector2 = home["flat"] + Vector2.from_angle(random.randf() * TAU) * random.randf_range(7.0, 34.0)
		if view.world.is_wet(flat):
			continue
		walker.walk_to(PlanetMap.normal_at(flat.x, flat.y))
		for step: int in range(1260):
			walker.update(1.0 / 60.0)
			if walker.goal == Vector3.INF:
				break
			if step % 15 != 0:
				continue
			var body := _gather("주인공", walker.hero)
			for thing: Dictionary in _near(things, body["middle"], body["reach"]):
				if thing["name"] == "숨은 물건" or thing["name"] in view.world.SOFT:
					continue
				var met := _touch(body, thing)
				if met[0] > LOW:
					_note("걷기", "주인공 × " + str(thing["name"]), met[0], place, "%s 크기 %.1f" % [walker.flat().round(), thing.get("size", 0.0)])
			for person: Dictionary in view.folk.people:
				var met := _touch(body, _gather("이웃", person["node"]))
				if met[0] > LOW:
					_note("걷기", "주인공 × 이웃", met[0], place, str(walker.flat().round()))
			var low := _sole(body, view.world)
			if low < (-0.45 if view.world.scenery.climb(walker.normal) <= 0.0 else -1.5) and view.world.stream_at(walker.flat()).is_empty() and not walker.hero.is_hopping():
				_note("걷기", "주인공 발이 땅에 묻힘 " + place, -low, place, "%s 강 %s 산 %.2f" % [walker.flat().round(), view.world.scenery.nearest(walker.normal), view.world.scenery.climb(walker.normal)])


# ───────────────────────── 함께 출 때 ─────────────────────────

func _check_dance(place: String, view: Node, things: Array) -> void:
	view.set_process(true)
	var folk: Node3D = view.folk
	for index: int in range(mini(folk.people.size(), 3)):
		var flat: Vector2 = folk.people[index]["home"]
		var way: Vector2 = view.world.homes[index]["door"]
		view.walker.put(view.world.dry_near(flat + way * 9.0), -way)      # 걸어서 닿을 수 있는 빈 자리
		view.walker.company = folk.ways()
		view.walker.elbows = folk.rooms()
		view.walker.normal = view.walker._push_out(view.walker.normal)          # 노닐던 이웃이 그 자리에 서 있을 수 있다. 걸어서는 겹쳐 설 수 없다
		view.walker._snap = true
		await get_tree().create_timer(0.5).timeout
		view.toggle_dance()
		Engine.time_scale = 2.0
		for step: int in range(66):
			await get_tree().create_timer(0.31).timeout
			var bodies: Array = [_gather("주인공", view.walker.hero)]
			for person: Dictionary in folk.people:
				if person["called"]:
					bodies.append(_gather("이웃", person["node"]))
			for one: int in range(bodies.size()):
				var body: Dictionary = bodies[one]
				var low := _sole(body, view.world)
				if low < -LOW:
					_note("춤", "%s 몸이 땅에 묻힘" % body["name"], -low, place, "%d번째 이웃 앞" % (index + 1))
				for thing: Dictionary in _near(things, body["middle"], body["reach"]):
					var met := _touch(body, thing)
					if met[0] > LOW:
						_note("춤", "%s × %s" % [body["name"], thing["name"]], met[0], place, "%s 크기 %.1f" % [PlanetMap.from_sphere(body["foot"]).round(), thing.get("size", 0.0)])
				for two: int in range(one + 1, bodies.size()):
					var met := _touch(body, bodies[two])
					if met[0] > LOW:
						_note("춤", "%s × %s" % [body["name"], bodies[two]["name"]], met[0], place, "%d번째 이웃 앞" % (index + 1))
		Engine.time_scale = 1.0
		view.floor_.stop()
		view.toggle_dance()
		if view.walker.dancing:
			view.toggle_dance()
		_main.close_sheet()
		folk.dismiss()
		await get_tree().create_timer(0.3).timeout


# ───────────────────────── 놀이하는 동안 ─────────────────────────

func _games() -> bool:
	var names: Array = Array(_places) if not _places.is_empty() else Games.GAMES.keys()
	var check := GamesCheck.new()
	check.setup(_main, "--games=" + ",".join(names))
	check.watch = _look_at_game
	add_child(check)
	await check.tree_exiting
	return check._failed == 0 and check._passed + check._lost > 0


## 무대에 선 인형끼리, 인형과 둘레의 집·나무, 인형과 놀이 물건이 파고드는지 본다.
func _look_at_game(game: Control) -> void:
	var stage: Node3D = game.get("stage")
	if stage == null or not is_instance_valid(stage) or not stage.is_inside_tree():
		return
	var view: Node = _main.view
	var world: Node3D = stage.world
	if _game_things.is_empty() or _game_things[0] != game:
		_ground = TriangleMesh.new()
		_ground.create_from_faces(world.ground_faces())
		_game_things = [game, _things(view, view.get("_place")) if view.get("_ship") != null else []]
	var who: String = "%s %d" % [game._id(), int(game.get("tier"))]
	var bodies: Array = []
	var dolls: Array = stage.find_children("*", "Node3D", true, false).filter(func(node: Node) -> bool: return node.get_script() == Figure and (node as Node3D).is_visible_in_tree())
	for doll: Node3D in dolls:
		if stage.camera.global_position.distance_to(doll.global_position) < 1.0:
			continue
		var role := "주인공" if doll == stage.hero else "상대" if doll == stage.guest else "진행하는 이웃" if doll == stage.host else "구경꾼" if doll in stage.crowd else "다른 이"
		var body := _gather(role, doll)
		body["model"] = doll.model
		bodies.append(body)
	var toys: Array = []
	for skin: MeshInstance3D in stage.find_children("*", "MeshInstance3D", true, false):
		if skin.mesh == null or skin.mesh is QuadMesh or skin.mesh is PlaneMesh or not skin.is_visible_in_tree() or dolls.any(func(doll: Node) -> bool: return doll.is_ancestor_of(skin)):
			continue
		var one := _part(skin.mesh, skin.global_transform)
		toys.append(_thing("%s/%s" % [skin.get_parent().name, skin.name], [one], skin.global_position))
	for one: int in range(bodies.size()):
		var body: Dictionary = bodies[one]
		if (body["parts"] as Array).is_empty():
			continue
		var low := INF
		for part: Dictionary in body["parts"]:
			for point: Vector3 in (part["shape"] as Shape).points:
				var at: Vector3 = part["at"] * point
				var flat := PlanetMap.from_sphere(at)
				low = minf(low, at.length() - PlanetMap.radius - (0.55 if flat.length() < stage.PAD else world.height_at(flat.x, flat.y)))
		if low < -0.45:
			_note("놀이", "%s: %s 땅에 묻힘" % [who, body["name"]], -low, "", "%.1f초, 자리 %s, 산 %.2f, 강 %s" % [float(game.time), PlanetMap.from_sphere(body["foot"]).round(),
					world.scenery.climb((body["foot"] as Vector3).normalized()), world.scenery.nearest((body["foot"] as Vector3).normalized()).get("kind", "")])
		for two: int in range(one + 1, bodies.size()):
			var met := _touch(body, bodies[two])
			if met[0] > LOW:
				_note("놀이", "%s: %s × %s" % [who, body["name"], bodies[two]["name"]], met[0], "", "%.1f초 %s × %s, 무대 %s" % [float(game.time), body["model"], bodies[two]["model"], stage.to_local(met[1]).snapped(Vector3.ONE * 0.01)])
		for thing: Dictionary in _near(_game_things[1], body["middle"], body["reach"]):
			if thing["name"] in world.SOFT or thing["name"] in ["숨은 물건", "로켓"]:
				continue
			var met := _touch(body, thing)
			if met[0] > LOW:
				_note("놀이", "%s: %s × 둘레의 %s" % [who, body["name"], thing["name"]], met[0], "", "%.1f초" % float(game.time))
		for toy: Dictionary in _near(toys, body["middle"], body["reach"]):
			var met := _touch(body, toy)
			if met[0] > 0.6:
				_note("놀이 물건", "%s: %s × %s" % [who, body["name"], toy["name"]], met[0], "", "%.1f초 %s, 무대 %s" % [float(game.time), body["model"], stage.to_local(met[1]).snapped(Vector3.ONE * 0.01)])


# ───────────────────────── 모든 이웃 × 모든 춤 ─────────────────────────

## 평지에 세워 놓고 춤의 처음부터 끝까지 가장 낮은 점을 본다. 크기 1(키 2)로 재서 m 로 바꾼다.
func _pose() -> void:
	var stage := Node3D.new()
	add_child(stage)
	stage.position = Vector3(0, 5000, 0)
	var looks: Dictionary = {}
	for hero: String in ["haru", "bori", "nabi", "dalgrak", "kkomul", "moa"]:
		looks[hero] = [hero, {"seed": 1.0, "helmet": true}]
	for place: String in _main.session.worlds.world_ids():
		var made: Array = Neighbours.figure_of(place, 0, {})
		looks[made[0]] = [made[0], {"seed": 1.0}]
	for place: String in ExoWorlds.famous():
		var made: Array = Neighbours.figure_of(place, 0, {})
		looks[made[0]] = [made[0], {"seed": 1.0}]
	print("이웃 %d종류 × 춤 %d가지" % [looks.size(), Dances.LIST.size()])
	for key: String in looks:
		var doll := Figure.new()
		stage.add_child(doll)
		doll.setup(looks[key][0], looks[key][1])
		doll.set_process(false)
		for _settle: int in range(20):
			doll._process(0.05)
		var rest := _lowest(doll)
		for index: int in range(Dances.LIST.size()):
			var dance: String = Dances.id_at(index)
			doll.dance(dance)
			var least := 0.0
			var when := 0.0
			for step: int in range(8 + 64):
				Beat.set_now(step * 0.125, 88.0)
				doll._process(0.085)
				if step < 8:
					continue
				var low := _lowest(doll) - minf(rest, 0.0)
				if low < least:
					least = low
					when = step * 0.125
			if -least * 3.6 > LOW:
				_note("자세", "%s · %s" % [key, Dances.LIST[index][1]], -least * 3.6, "박 %.1f" % when, "선 자세의 발끝 %.2f" % rest)
			doll.stop_dance()
			for _settle: int in range(12):
				doll._process(0.08)
		for way: Array in [["걷기", "walk_speed"], ["앉기", "seated"], ["줄 당기기", "tugging"], ["날기", "flying"]]:
			doll.set(way[1], 1.0)
			var least := 0.0
			for step: int in range(48):
				doll._process(0.05)
				if step > 8:
					least = minf(least, _lowest(doll) - minf(rest, 0.0))
			if -least * 3.6 > LOW:
				_note("자세", "%s · %s" % [key, way[0]], -least * 3.6, "", "선 자세의 발끝 %.2f" % rest)
			doll.set(way[1], 0.0)
			for _settle: int in range(12):
				doll._process(0.08)
		doll.queue_free()
		await get_tree().process_frame
	stage.queue_free()


func _lowest(doll: Node3D) -> float:
	var low := INF
	var base := doll.global_transform.affine_inverse()
	for skin: MeshInstance3D in doll.find_children("*", "MeshInstance3D", true, false):
		if skin.mesh == null or not skin.is_visible_in_tree() or skin.mesh is QuadMesh or skin.material_override == Clay.material("glass"):
			continue
		var at := base * skin.global_transform
		for point: Vector3 in _shape(skin.mesh).points:
			low = minf(low, (at * point).y)
	return low
