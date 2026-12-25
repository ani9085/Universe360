extends RefCounted
## 그 별에서 올려다본 별자리. 별은 모두 진짜(히파르코스 목록)이고, 보는 자리에 맞춰 방향과 밝기를 다시 셈한다.
## 이웃들이 이어 그린 그림과 이름만 상상이다(data/worlds/skies.json, tools/build_skies.py).
##
## 모양 하나: {id, name, own(이웃들의 별자리인지), words, ways[은하 좌표 단위 벡터], lights[그 자리에서 본 등급], lines[[a, b]…],
##   centre, up(그림의 위쪽), wide(가운데에서 가장 먼 별까지, 도), bend(지구에서 본 모양과 어긋난 정도, 도),
##   faint(맨눈에 안 보이는 별 수), sketch[지구에서 본 자리(Vector2, 위가 +y)], sketch_lines, kept[ways 의 별이 sketch 에서 몇 번인지],
##   home(지금 서 있는 별이 sketch 에서 몇 번인지. 없으면 -1), tags[{way, words, soft}], sun(해가 이어 붙었는지)}
## 지금 서 있는 별은 하늘에 없다. 그래서 시리우스에서 본 큰개자리에는 시리우스가 빠져 있다.

const Say := preload("res://src/core/say.gd")
const JsonUtil := preload("res://src/core/json_util.gd")
const Cosmos := preload("res://src/catalog/cosmos.gd")

const PATH := "res://data/worlds/skies.json"
const SEEN := 6.2              ## 맨눈에 보이는 가장 어두운 등급
const SUN_ABSOLUTE := 4.83
const SUN_REACH := 8.0         ## 해가 별자리에 이어 붙을 만큼 가까운 각도
const HOME := 0.05             ## 이보다 가까우면 태양계 안(광년)
const OWN := 0.12              ## 이보다 가까운 별은 지금 서 있는 곳의 해다(광년). star_field.gd 와 같은 값
const SUN_NAME := "우리 해"

static var _own: Dictionary = {}


static func own_shapes() -> Dictionary:
	if _own.is_empty():
		var loaded: Dictionary = JsonUtil.read(PATH)
		if loaded["ok"]:
			_own = loaded["data"].get("shapes", {})
		else:
			push_error("이웃들의 별자리를 읽지 못했습니다: %s" % loaded["error"])
	return _own


## place 에서 차례로 볼 별자리들. sky: stargazing.json 의 한 칸. here: 그 별의 자리(광년, 은하 좌표). 태양계는 원점.
static func of_place(place: String, sky: Dictionary, here: Vector3) -> Array:
	var out: Array = []
	var known := {}
	for made: Dictionary in Cosmos.constellations():
		known[made["id"]] = made
	if own_shapes().has(place):
		var made: Dictionary = own_shapes()[place]
		out.append(_shape("own", made["name"], sky["own"], made["stars"], made["lines"], here, Cosmos.vector(made["up"]), true))
		_name_star(out[0], sky.get("mark", []))
	elif sky.has("alias"):
		# 지구의 별자리와 똑같은 별을 이웃들도 이어 그린 곳
		var made: Dictionary = known[sky["alias"][0]]
		out.append(_shape("own", sky["alias"][1], sky["own"], made["stars"], made["lines"], here, _north(), true))
	for entry: Dictionary in sky.get("known", []):
		if entry["id"] == "sun":
			out.append(_sun_alone(entry["words"], here))
			continue
		var made: Dictionary = known[entry["id"]]
		var shape := _shape(entry["id"], made["name"], entry["words"], made["stars"], made["lines"], here, _north(), false)
		_join_sun(shape, here)
		_name_star(shape, entry.get("mark", []))
		if entry.has("spot"):
			shape["tags"].append({"way": from_equator(float(entry["spot"][0]), float(entry["spot"][1])), "words": entry["spot"][2], "soft": true})
		if sky.get("flip", false):
			shape["up"] = -(shape["up"] as Vector3)
		out.append(shape)
	return out


## 그 자리에서 본 해의 등급
static func sun_light(here: Vector3) -> float:
	return -26.7 if here.length() < HOME else SUN_ABSOLUTE + 5.0 * log(here.length() / 32.6156) / log(10.0)


## 적경·적위(도) → 은하 좌표 방향
static func from_equator(ra: float, dec: float) -> Vector3:
	var way := Vector3(cos(deg_to_rad(dec)) * cos(deg_to_rad(ra)), cos(deg_to_rad(dec)) * sin(deg_to_rad(ra)), sin(deg_to_rad(dec)))
	var rows: Array = Cosmos.facts()["icrs_to_galactic"]
	return Vector3(Cosmos.vector(rows[0]).dot(way), Cosmos.vector(rows[1]).dot(way), Cosmos.vector(rows[2]).dot(way))


static func _north() -> Vector3:
	return from_equator(0.0, 90.0)


static func _shape(id: String, name: String, words: String, stars: Array, lines: Array, here: Vector3, up: Vector3, own: bool) -> Dictionary:
	var ways := PackedVector3Array()
	var from_earth := PackedVector3Array()
	var seen_from_earth := PackedVector3Array()
	var lights := PackedFloat32Array()
	var kept := PackedInt32Array()
	var home := -1
	var faint := 0
	for index: int in range(stars.size()):
		var place := Cosmos.vector(stars[index])
		var away := place - here
		from_earth.append(place.normalized())
		if away.length() < OWN:
			home = index
			continue
		kept.append(index)
		ways.append(away.normalized())
		seen_from_earth.append(place.normalized())
		var light := float(stars[index][3]) + 5.0 * log(maxf(away.length(), 0.02) / maxf(place.length(), 0.01)) / log(10.0)
		lights.append(light)
		if light > SEEN:
			faint += 1
	var here_lines: Array = []
	for line: Array in lines:
		var a := kept.find(int(line[0]))
		var b := kept.find(int(line[1]))
		if a >= 0 and b >= 0:
			here_lines.append([a, b])
	var centre := _middle(ways)
	var sketch := flatten(from_earth, _middle(from_earth), up)
	var shape := {"id": id, "name": name, "own": own, "words": words, "ways": ways, "lights": lights, "lines": here_lines,
			"centre": centre, "up": up, "wide": _reach(ways, centre), "bend": bend(seen_from_earth, ways), "faint": faint, "sketch": sketch,
			"sketch_lines": lines.duplicate(true), "kept": kept, "home": home, "tags": [], "sun": false}
	if here.length() > HOME and not own:
		var spots := PackedVector2Array()
		for index: int in kept:
			spots.append(sketch[index])
		shape["up"] = _match_up(ways, centre, up, spots)
	return shape


static func _sun_alone(words: String, here: Vector3) -> Dictionary:
	var way := -here.normalized()
	return {"id": "sun", "name": Say.t(SUN_NAME), "own": false, "words": words, "ways": PackedVector3Array([way]), "lights": PackedFloat32Array([sun_light(here)]),
			"lines": [], "centre": way, "up": _north(), "wide": 4.0, "bend": 0.0, "faint": 0, "sketch": PackedVector2Array(),
			"sketch_lines": [], "kept": PackedInt32Array(), "home": -1,
			"tags": [{"way": way, "words": Say.t(SUN_NAME)}], "sun": true}


static func _name_star(shape: Dictionary, mark: Array) -> void:
	if not mark.is_empty():
		shape["tags"].append({"way": shape["ways"][(shape["kept"] as PackedInt32Array).find(int(mark[0]))], "words": mark[1]})


## 별자리의 가운데. 뿔뿔이 흩어진 모양에서는 별이 가장 많이 모인 쪽을 쓴다.
static func _middle(ways: PackedVector3Array) -> Vector3:
	var total := Vector3.ZERO
	for way: Vector3 in ways:
		total += way
	if total.length() > 0.6 * ways.size():
		return total.normalized()
	var best := ways[0]
	var most := -INF
	for way: Vector3 in ways:
		var score := 0.0
		for other: Vector3 in ways:
			score += maxf(way.dot(other), 0.0) ** 4
		if score > most:
			most = score
			best = way
	return best


static func _reach(ways: PackedVector3Array, centre: Vector3) -> float:
	var far := 0.0
	for way: Vector3 in ways:
		far = maxf(far, rad_to_deg(centre.angle_to(way)))
	return far


## centre 를 바라볼 때 up 이 위로 오는 평면에 펼친 자리(x 오른쪽, y 위).
static func flatten(ways: PackedVector3Array, centre: Vector3, up: Vector3) -> PackedVector2Array:
	var top := (up - centre * up.dot(centre)).normalized()
	var side := centre.cross(top)
	var out := PackedVector2Array()
	for way: Vector3 in ways:
		out.append(Vector2(way.dot(side), way.dot(top)) / maxf(way.dot(centre), 0.08))
	return out


## 지구에서 본 모양과 되도록 같은 쪽으로 서게 하는 위쪽
static func _match_up(ways: PackedVector3Array, centre: Vector3, up: Vector3, sketch: PackedVector2Array) -> Vector3:
	var now := flatten(ways, centre, up)
	var along := 0.0
	var across := 0.0
	for index: int in range(now.size()):
		if ways[index].dot(centre) > 0.3:
			along += now[index].dot(sketch[index])
			across += sketch[index].cross(now[index])
	var turn := atan2(across, along)
	return up.rotated(centre, -turn) if absf(turn) > 0.001 else up


## 별 사이 각도가 지구에서 볼 때와 얼마나 달라졌는지(도, 제곱평균제곱근)
static func bend(before: PackedVector3Array, after: PackedVector3Array) -> float:
	var total := 0.0
	var count := 0
	for a: int in range(before.size()):
		for b: int in range(a + 1, before.size()):
			total += pow(rad_to_deg(before[a].angle_to(before[b]) - after[a].angle_to(after[b])), 2.0)
			count += 1
	return sqrt(total / maxi(count, 1))


## 해가 별자리의 별 가까이 보이면 그 별에 이어 붙인다(프록시마 b 의 카시오페이아).
static func _join_sun(shape: Dictionary, here: Vector3) -> void:
	if here.length() < HOME or sun_light(here) > SEEN:
		return
	var way := -here.normalized()
	var best := -1
	var closest := deg_to_rad(SUN_REACH)
	for index: int in range(shape["ways"].size()):
		var gap: float = way.angle_to(shape["ways"][index])
		if gap < closest:
			closest = gap
			best = index
	if best < 0:
		return
	shape["ways"].append(way)
	shape["lights"].append(sun_light(here))
	shape["lines"].append([best, shape["ways"].size() - 1])
	shape["tags"].append({"way": way, "words": Say.t(SUN_NAME)})
	shape["sun"] = true
	shape["wide"] = maxf(float(shape["wide"]), rad_to_deg(way.angle_to(shape["centre"])))
