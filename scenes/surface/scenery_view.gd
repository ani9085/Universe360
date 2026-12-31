extends Node3D
## 산과 강을 둥근 땅 위에 빚는다. 자리는 src/colony/scenery.gd 가 정한다.
## 산은 땅을 솟게 하고(걸어서 오를 수 있다), 강은 땅을 파고 그 위에 띠를 얹는다. 빙하는 띠가 땅 위로 부푼다.

const Scenery := preload("res://src/colony/scenery.gd")
const SceneryLooks := preload("res://scenes/surface/scenery_looks.gd")
const PlanetMap := preload("res://scenes/surface/planet_projection.gd")
const Clay := preload("res://scenes/common/clay.gd")
const Puffs := preload("res://scenes/common/puffs.gd")
const Settings := preload("res://src/ui/settings.gd")
const StreamShader := preload("res://scenes/surface/shaders/stream.gdshader")
const BankShader := preload("res://scenes/surface/shaders/bank.gdshader")

const LIP := Scenery.LIP
const BUCKET := 14.0
const BLEND := 11.0               ## 강둑 바깥이 본디 땅으로 돌아가는 거리(깊이 파인 곳은 더 멀리)
const BLEND_FAR := 24.0
const WADE := 1.25                ## 걸어서 건널 때 발이 잠기는 깊이
const KINDS := {"water": 0, "methane": 1, "lava": 2, "cream": 3, "stars": 4, "ink": 5, "ice": 6, "frozen": 7, "dry": 8}
const LEAP: Array = ["lava", "methane"]              ## 발을 담그지 않고 뛰어넘는 강
const FIRM: Array = ["ice", "frozen", "dry"]         ## 그대로 걸어서 건너는 강
## 강둑의 옆모습 [강가에서 바깥으로 m, 강물 위로 m]
const CURB: Array = [[-0.5, -0.7], [0.25, 0.32], [1.15, 0.62], [2.1, 0.42], [LIP + 1.4, -1.5]]
const DRY: Array = [[0.0, -1.05], [0.55, -0.92], [1.0, -0.25]]

var hills: Array = []             ## [{way, radius, high, kind, …}]
var streams: Array = []           ## [{kind, ways, highs, wides, lake, …}]
var bridges: Array = []
var look: Dictionary = {}

var _buckets: Dictionary = {}     ## 땅을 주사위 모양으로 나눈 칸 → 가까운 강 마디 [강 번호, 마디 번호]
var _lava_lights := 0
var _sea := -1000.0
var _ground := Callable()
var _vents: Array = []            ## 연기가 피어오르는 분화구 [자리, 다음 연기까지]
var _smoke: Node3D


func setup(place: String, plan: Dictionary, world_look: Dictionary) -> void:
	name = "Scenery"
	look = SceneryLooks.of(place, world_look)
	for hill: Dictionary in plan["hills"]:
		var way := PlanetMap.normal_at(hill["flat"].x, hill["flat"].y)
		var side := way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized()
		var made := hill.duplicate()
		made.merge({"way": way, "u": side, "v": way.cross(side), "edge": cos(float(hill["radius"]) / PlanetMap.radius)})
		hills.append(made)
	for stream: Dictionary in plan["streams"]:
		var ways := PackedVector3Array()
		for flat: Vector2 in stream["points"]:
			ways.append(PlanetMap.normal_at(flat.x, flat.y))
		streams.append({"kind": stream["kind"], "ways": ways, "flats": stream["points"], "wide": float(stream["wide"]), "lake": stream["lake"].duplicate(), "highs": PackedFloat32Array(), "wides": PackedFloat32Array()})
	bridges = plan["bridges"].map(func(bridge: Dictionary) -> Dictionary: return bridge.duplicate())


# ───────────────────────── 땅의 높이 ─────────────────────────

## 산이 땅을 밀어 올린 높이(m)
func lift(way: Vector3) -> float:
	var most := 0.0
	for hill: Dictionary in hills:
		var near := way.dot(hill["way"])
		if near > float(hill["edge"]):
			most = maxf(most, _rise(hill, way, acos(minf(near, 1.0)) * PlanetMap.radius / float(hill["radius"])))
	return most


## off 0 은 꼭대기, 1 은 산자락
static func _rise(hill: Dictionary, way: Vector3, off: float) -> float:
	var high: float = hill["high"]
	var turn := atan2(way.dot(hill["v"]), way.dot(hill["u"])) + float(hill["phase"])
	match str(hill["kind"]):
		"dome":
			var lump := (1.0 + 0.07 * sin(turn * 3.0) + 0.04 * sin(turn * 5.0 + 1.0)) / 1.11
			return high * pow(maxf(1.0 - off * off / (lump * lump), 0.0), 1.12)
		"mesa":
			var edge := 1.0 - off * (1.15 + 0.10 * sin(turn * 4.0) + 0.05 * sin(turn * 7.0))
			return high * (0.62 * smoothstep(0.0, 0.26, edge) + 0.38 * smoothstep(0.36, 0.56, edge))
		"shield":
			var wide := pow(maxf(1.0 - off * off, 0.0), 1.35)
			return high * (wide - 0.13 * smoothstep(0.24, 0.12, off))
		"volcano":
			if off < RIM:
				return high * (1.0 - 0.10 * (1.0 - pow(off / RIM, 2.0)))
			var out := maxf(1.0 - off, 0.0) / (1.0 - RIM)
			return high * (0.62 * out + 0.38 * smoothstep(0.0, 1.0, out)) * (1.0 + 0.07 * sin(turn * 6.0) * out * (1.0 - out) * 4.0)
		"fold":
			# 종이를 접은 듯한 다섯모 산
			var piece := TAU / 5.0
			var bend := off * cos(fposmod(turn, piece) - piece * 0.5) / cos(piece * 0.5) * 0.94
			return high * maxf(1.0 - sqrt(bend * bend + 0.004), 0.0)
		_:
			var ridge := 1.0 + 0.11 * sin(turn * 5.0) + 0.06 * sin(turn * 9.0 + 2.0)
			var t := clampf(1.0 - (sqrt(off * off + 0.010) - 0.05), 0.0, 1.0)
			return high * (0.52 * t + 0.48 * t * t * (3.0 - 2.0 * t)) * lerpf(1.0, ridge, clampf(t * (1.0 - t) * 4.0, 0.0, 1.0))


const RIM := 0.25


## 강마다 물 높이를 정한다. base(flat) 은 산까지 얹은 땅의 높이. sea 는 바다 높이(없으면 아주 낮은 수)
func settle(base: Callable, sea: float) -> void:
	_sea = sea
	for number: int in range(streams.size()):
		var stream: Dictionary = streams[number]
		var kind: String = stream["kind"]
		var flats: PackedVector2Array = stream["flats"]
		var many := flats.size()
		var raw := PackedFloat32Array()
		for flat: Vector2 in flats:
			raw.append(base.call(flat.x, flat.y))
		var highs := PackedFloat32Array()
		var wides := PackedFloat32Array()
		for index: int in range(many):
			var sum := 0.0
			var count := 0
			for near: int in range(maxi(index - 2, 0), mini(index + 3, many)):
				sum += raw[near]
				count += 1
			highs.append(sum / count if kind == "ice" else maxf(sum / count - 0.75, sea + 0.7))
			wides.append(1.0)
		if kind != "ice":
			highs = _downhill(highs)
		var volcano: bool = hills.any(func(hill: Dictionary) -> bool: return hill["kind"] == "volcano" and hill["flat"].distance_to(flats[0]) < 8.0)
		for index: int in range(many):
			var from := index * 4.0
			var left := (many - 1 - index) * 4.0
			if kind == "ice":
				wides[index] = lerpf(0.55, 1.0, smoothstep(0.0, 26.0, from)) * sqrt(clampf(1.0 - pow(maxf(1.0 - left / 15.0, 0.0), 2.0), 0.0, 1.0))
			else:
				wides[index] = lerpf(0.55 if volcano else 0.30, 1.0, smoothstep(0.0, 30.0, from))
				if stream["lake"].is_empty() and sea < -500.0:
					wides[index] *= lerpf(0.12, 1.0, smoothstep(0.0, 26.0, left))
		if sea > -500.0:
			# 바다에 닿으면 물 아래로 숨는다
			for index: int in range(many):
				if raw[index] < sea - 1.6:
					highs[index] = sea - 0.5
		stream["highs"] = highs
		stream["wides"] = wides
		if not stream["lake"].is_empty():
			var lake: Dictionary = stream["lake"]
			lake["way"] = PlanetMap.normal_at(lake["flat"].x, lake["flat"].y)
			var low := highs[-1]
			for step: int in range(12):
				var rim: Vector2 = lake["flat"] + Vector2.from_angle(TAU * step / 12.0) * (float(lake["radius"]) + LIP)
				low = minf(low, float(base.call(rim.x, rim.y)) + 0.1)
			lake["high"] = low
			for index: int in range(many):
				highs[index] = lerpf(highs[index], minf(highs[index], low), smoothstep(40.0, 8.0, (many - 1 - index) * 4.0))
			stream["highs"] = highs
		for index: int in range(many - 1):
			_note(number, index, (stream["ways"][index] + stream["ways"][index + 1]).normalized())


## 물은 거꾸로 오르지 않는다. 오르막이 나오면 앞뒤를 고르게 맞춰, 한쪽만 깊이 파이지 않게 한다.
static func _downhill(raw: PackedFloat32Array) -> PackedFloat32Array:
	var blocks: Array = []
	for high: float in raw:
		blocks.append([high, 1])
		while blocks.size() > 1 and blocks[-1][0] > blocks[-2][0]:
			var last: Array = blocks.pop_back()
			var before: Array = blocks[-1]
			before[0] = (before[0] * before[1] + last[0] * last[1]) / (before[1] + last[1])
			before[1] += last[1]
	var out := PackedFloat32Array()
	for block: Array in blocks:
		for _index: int in range(block[1]):
			out.append(block[0])
	# 계단처럼 끊긴 자리를 여울로 눕힌다
	for _round: int in range(4):
		var soft := out.duplicate()
		for index: int in range(1, out.size() - 1):
			soft[index] = (out[index - 1] + out[index] * 2.0 + out[index + 1]) * 0.25
		out = soft
	return out


func _note(number: int, index: int, way: Vector3) -> void:
	var middle := way * PlanetMap.radius
	var far: float = float(streams[number]["wide"]) * 0.5 + LIP + BLEND_FAR + 2.0
	var cell := Vector3i((middle / BUCKET).floor())
	var span := int(ceil(far / BUCKET))
	for x: int in range(-span, span + 1):
		for y: int in range(-span, span + 1):
			for z: int in range(-span, span + 1):
				var key := cell + Vector3i(x, y, z)
				if (Vector3(key) + Vector3.ONE * 0.5).distance_to(middle / BUCKET) * BUCKET > far + BUCKET * 0.87:
					continue
				if not _buckets.has(key):
					_buckets[key] = []
				_buckets[key].append(Vector2i(number, index))


## way 에서 가장 가까운 강 {kind, off(강 한가운데서 m), half(강 너비의 절반), high(물 높이), stream}. 멀면 빈 것
func nearest(way: Vector3) -> Dictionary:
	var best := {}
	var least := INF
	var here := way * PlanetMap.radius
	for pair: Vector2i in _buckets.get(Vector3i((here / BUCKET).floor()), []):
		var stream: Dictionary = streams[pair.x]
		var a: Vector3 = stream["ways"][pair.y] * PlanetMap.radius
		var b: Vector3 = stream["ways"][pair.y + 1] * PlanetMap.radius
		var t := clampf((here - a).dot(b - a) / maxf((b - a).length_squared(), 0.001), 0.0, 1.0)
		var off := here.distance_to(a.lerp(b, t))
		var half: float = float(stream["wide"]) * 0.5 * lerpf(stream["wides"][pair.y], stream["wides"][pair.y + 1], t)
		if off - half < least:
			least = off - half
			best = {"kind": stream["kind"], "off": off, "half": half, "high": lerpf(stream["highs"][pair.y], stream["highs"][pair.y + 1], t), "stream": pair.x}
	for number: int in range(streams.size()):
		var lake: Dictionary = streams[number]["lake"]
		if lake.is_empty():
			continue
		var off := here.distance_to((lake["way"] as Vector3) * PlanetMap.radius)
		if off > float(lake["radius"]) * 1.15 + LIP + BLEND_FAR:
			continue
		var half := _lake_edge(lake, way)
		if off - half < least:
			least = off - half
			best = {"kind": streams[number]["kind"], "off": off, "half": half, "high": lake["high"], "stream": number}
	return best


static func _lake_edge(lake: Dictionary, way: Vector3) -> float:
	var up: Vector3 = lake["way"]
	var side := up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized()
	var turn := atan2(way.dot(up.cross(side)), way.dot(side)) + float(lake["phase"])
	return float(lake["radius"]) * (1.0 + 0.09 * sin(turn * 3.0) + 0.05 * sin(turn * 5.0 + 1.3))


## 강바닥을 판 땅의 높이. 강둑 띠가 늘 땅 위로 드러나게 띠 아래는 낮춘다.
func carve(way: Vector3, high: float, found: Dictionary) -> float:
	if found.is_empty():
		return high
	var out: float = float(found["off"]) - float(found["half"])
	var level: float = found["high"]
	if found["kind"] == "ice":
		return lerpf(minf(high, level - 0.9), high, smoothstep(0.0, LIP + 1.5, out))
	var shore := level + 0.15
	var blend := clampf(absf(high - shore) * 2.6, BLEND, BLEND_FAR)
	if out > LIP + blend:
		return high
	var low := level - (2.2 if found["kind"] != "dry" else 1.9)
	if level > _sea:
		low = maxf(low, _sea + 0.04)        # 바다보다 깊이 파면 강둑 밖으로 바닷물이 비친다
	if out < 0.0:
		return minf(low, high)
	if out < LIP:
		return lerpf(low, shore, smoothstep(0.0, LIP, out))
	return lerpf(shore, high, smoothstep(LIP, LIP + blend, out))


## 발이 닿는 높이: 다리, 빙하, 언 강, 강둑을 셈에 넣는다. high 는 height_at 이 준 땅의 높이
func footing(way: Vector3, flat: Vector2, high: float) -> float:
	var deck := on_bridge(flat)
	if deck > -500.0:
		return maxf(deck, high)
	var found := nearest(way)
	if found.is_empty():
		return high
	var out: float = float(found["off"]) - float(found["half"])
	if out > LIP + 1.4:
		return high
	var level: float = found["high"]
	match str(found["kind"]):
		"ice":
			return maxf(high, level + _dome(float(found["off"]) / maxf(float(found["half"]), 0.1)))
		"dry":
			return maxf(high, level + (_profile(DRY, float(found["off"]) / maxf(float(found["half"]), 0.1)) if out < 0.0 else _profile(CURB, out)))
		"frozen":
			return maxf(high, level + 0.05 if out < 0.0 else level + _profile(CURB, out))
	return maxf(high, level - WADE if out < -0.6 else level + lerpf(-WADE, _profile(CURB, maxf(out, 0.25)), smoothstep(-0.6, 0.6, out)))


static func _profile(shape: Array, at: float) -> float:
	for index: int in range(shape.size() - 1):
		if at <= shape[index + 1][0]:
			return lerpf(shape[index][1], shape[index + 1][1], clampf((at - shape[index][0]) / (shape[index + 1][0] - shape[index][0]), 0.0, 1.0))
	return shape[-1][1]


## 빙하의 등: 가운데가 부풀고 가장자리로 내려간다. across 0 한가운데, 1 가장자리
static func _dome(across: float) -> float:
	return 2.1 * (1.0 - pow(minf(absf(across), 1.0), 2.6)) - 0.15


## 발이 젖는(뛰어넘는) 강이면 그 이름, 아니면 ""
func liquid(way: Vector3, flat: Vector2) -> String:
	if on_bridge(flat) > -500.0:
		return ""
	var found := nearest(way)
	if found.is_empty() or found["kind"] in FIRM or float(found["off"]) > float(found["half"]):
		return ""
	return found["kind"]


## 강 가운데나 강둑에 있는가
func by_stream(way: Vector3, room: float) -> bool:
	var found := nearest(way)
	return not found.is_empty() and float(found["off"]) - float(found["half"]) < room


## 강과 산에서 room m 넘게 떨어져 있는가
func clear_of(way: Vector3, room: float, share: float = 0.9) -> bool:
	for hill: Dictionary in hills:
		if PlanetMap.radius * way.angle_to(hill["way"]) < float(hill["radius"]) * share + room:
			return false
	var found := nearest(way)
	return found.is_empty() or float(found["off"]) - float(found["half"]) > room


## 산에서 얼마나 올라왔나: 0 산 밖, 1 꼭대기
func climb(way: Vector3) -> float:
	var most := 0.0
	for hill: Dictionary in hills:
		most = maxf(most, 1.0 - PlanetMap.radius * way.angle_to(hill["way"]) / float(hill["radius"]))
	return most


## 물방울 빛깔
func tint_of(kind: String) -> Color:
	return Color(str(look.get(kind, ["", "#8fcbd6"])[1])).lightened(0.25)


# ───────────────────────── 다리 ─────────────────────────

const DECK := 2.9                 ## 다리 너비의 절반(m)


func on_bridge(flat: Vector2) -> float:
	for bridge: Dictionary in bridges:
		var off: Vector2 = flat - bridge["flat"]
		var along := off.dot(bridge["way"])
		var half: float = float(bridge["long"]) * 0.5
		if absf(along) < half and absf(off.cross(bridge["way"])) < DECK:
			return _deck(bridge, along / half)
	return -1000.0


## 가장 가까운 다리의 가장자리까지(m). 다리 위에서는 0 이다.
func off_bridge(flat: Vector2) -> float:
	var least := 999.0
	for bridge: Dictionary in bridges:
		var off: Vector2 = flat - bridge["flat"]
		var past := Vector2(maxf(absf(off.dot(bridge["way"])) - float(bridge["long"]) * 0.5, 0.0), maxf(absf(off.cross(bridge["way"])) - DECK, 0.0))
		least = minf(least, past.length())
	return least


static func _deck(bridge: Dictionary, share: float) -> float:
	return lerpf(bridge["from"], bridge["to"], share * 0.5 + 0.5) + float(bridge["arch"]) * (1.0 - share * share) + 0.25


## 다리의 두 끝을 강둑에 얹는다. ground(flat) 은 강을 판 땅의 높이
func rest_bridges(ground: Callable) -> void:
	for bridge: Dictionary in bridges:
		var half: Vector2 = bridge["way"] * float(bridge["long"]) * 0.5
		var a: Vector2 = bridge["flat"] - half
		var b: Vector2 = bridge["flat"] + half
		bridge["from"] = ground.call(a.x, a.y)
		bridge["to"] = ground.call(b.x, b.y)
		var stream: Dictionary = nearest(PlanetMap.normal_at(bridge["flat"].x, bridge["flat"].y))
		var level: float = stream.get("high", 0.0)
		# 한가운데가 물 위로 넉넉히 뜨게 둥글게 휜다
		bridge["arch"] = maxf(1.7, level + 1.9 - (float(bridge["from"]) + float(bridge["to"])) * 0.5)


func _build_bridges() -> void:
	var tint := Color(str(look["bridge"]))
	for bridge: Dictionary in bridges:
		var long: float = bridge["long"]
		var boards := int(long / 1.55)
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var side: Vector2 = (bridge["way"] as Vector2).orthogonal()
		var seat := func(share: float, across: float, up: float) -> Vector3:
			var flat: Vector2 = bridge["flat"] + bridge["way"] * share * long * 0.5 + side * across
			return PlanetMap.to_sphere(flat.x, flat.y, _deck(bridge, share) + up)
		for index: int in range(boards):
			var a := -1.0 + 2.0 * (index + 0.06) / boards
			var b := -1.0 + 2.0 * (index + 0.94) / boards
			var wide := DECK + 0.25 + 0.16 * sin(index * 2.4)
			_slab(tool, [seat.call(a, -wide, 0.0), seat.call(b, -wide, 0.0), seat.call(b, wide, 0.0), seat.call(a, wide, 0.0)], 0.42, tint.lerp(tint.darkened(0.16), fposmod(index * 0.37, 1.0)))
		var posts := maxi(int(long / 4.2), 3)
		for edge: float in [-DECK, DECK]:
			var last := Vector3.INF
			for index: int in range(posts + 1):
				var share := lerpf(-0.95, 0.95, float(index) / posts)
				var foot: Vector3 = seat.call(share, edge, -0.5)
				var top: Vector3 = seat.call(share, edge, 2.15)
				_rod(tool, foot, top, 0.27, tint.darkened(0.26))
				_ball(tool, top, 0.42, tint.lightened(0.22))
				if last != Vector3.INF:
					var before := lerpf(-0.95, 0.95, (index - 1.0) / posts)
					var sag: Vector3 = seat.call((share + before) * 0.5, edge, 1.35)
					_rod(tool, last - last.normalized() * 0.35, sag, 0.15, tint.lightened(0.34))
					_rod(tool, sag, top - top.normalized() * 0.35, 0.15, tint.lightened(0.34))
				last = top
		tool.index()
		var node := MeshInstance3D.new()
		node.name = "Bridge"
		node.mesh = tool.commit()
		node.material_override = Clay.material("clay")
		add_child(node)


## 윗면 네 점(시계 방향)과 두께로 널빤지 하나
static func _slab(tool: SurfaceTool, top: Array, thick: float, color: Color) -> void:
	var up: Vector3 = (top[0] as Vector3).normalized()
	var low: Array = top.map(func(corner: Vector3) -> Vector3: return corner - up * thick)
	var middle: Vector3 = (top[0] + top[1] + top[2] + top[3] + low[0] + low[1] + low[2] + low[3]) / 8.0
	_face(tool, [top[0], top[1], top[2], top[3]], middle, color)
	_face(tool, [low[3], low[2], low[1], low[0]], middle, color.darkened(0.3))
	for index: int in range(4):
		var next := (index + 1) % 4
		_face(tool, [top[index], low[index], low[next], top[next]], middle, color.darkened(0.18))


static func _face(tool: SurfaceTool, corners: Array, inside: Vector3, color: Color) -> void:
	var normal: Vector3 = (corners[1] - corners[0]).cross(corners[2] - corners[0]).normalized()
	var middle: Vector3 = (corners[0] + corners[2]) * 0.5
	var order := [0, 2, 1, 0, 3, 2]
	if normal.dot(middle - inside) < 0.0:
		normal = -normal
		order = [0, 1, 2, 0, 2, 3]
	for index: int in order:
		tool.set_color(color)
		tool.set_normal(normal)
		tool.add_vertex(corners[index])


static func _rod(tool: SurfaceTool, from: Vector3, to: Vector3, thick: float, color: Color) -> void:
	var way := (to - from).normalized()
	var u := way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := way.cross(u)
	for index: int in range(7):
		var a := u * cos(TAU * index / 7.0) + v * sin(TAU * index / 7.0)
		var b := u * cos(TAU * (index + 1) / 7.0) + v * sin(TAU * (index + 1) / 7.0)
		for corner: Array in [[from, a], [to, b], [from, b], [from, a], [to, a], [to, b]]:
			tool.set_color(color)
			tool.set_normal(corner[1])
			tool.add_vertex(corner[0] + corner[1] * thick)


static func _ball(tool: SurfaceTool, at: Vector3, size: float, color: Color) -> void:
	for ring: int in range(5):
		for step: int in range(8):
			var corners: Array = []
			for pair: Array in [[ring, step], [ring + 1, step], [ring + 1, step + 1], [ring, step + 1]]:
				var tall: float = PI * pair[0] / 5.0
				var turn: float = TAU * pair[1] / 8.0
				corners.append(Vector3(sin(tall) * cos(turn), cos(tall), sin(tall) * sin(turn)))
			for index: int in [0, 2, 1, 0, 3, 2]:
				tool.set_color(color)
				tool.set_normal(corners[index])
				tool.add_vertex(at + corners[index] * size)


# ───────────────────────── 강의 띠 ─────────────────────────

## ground(x, z): 그려진 땅의 높이. 강둑과 분화구 테두리의 바깥 자락을 땅까지 내리는 데 쓴다
func build(ground: Callable = Callable()) -> void:
	_ground = ground
	for number: int in range(streams.size()):
		_build_stream(number)
	for hill: Dictionary in hills:
		if hill["kind"] == "volcano":
			var pool := {"way": hill["way"], "radius": float(hill["radius"]) * RIM * 0.80, "phase": hill["phase"], "high": _summit(hill)}
			_build_pool(pool, "lava", -1, 1.0)
			_vents.append([hill["way"] * (PlanetMap.radius + float(pool["high"]) + 0.5), randf() * 2.0, pool["radius"]])
			_light(hill["way"] * (PlanetMap.radius + float(pool["high"]) + 9.0), 46.0)
	_build_bridges()
	if not _vents.is_empty():
		_smoke = Puffs.new().setup(60)
		add_child(_smoke)


## 분화구에서 몽글몽글 연기가 피어오른다
func _process(delta: float) -> void:
	if _smoke == null or Settings.value("calm"):
		return
	for vent: Array in _vents:
		vent[1] = float(vent[1]) - delta
		if vent[1] > 0.0:
			continue
		vent[1] = randf_range(0.55, 1.1)
		var up: Vector3 = (vent[0] as Vector3).normalized()
		var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.UP).normalized().rotated(up, randf() * TAU)
		_smoke.puff(vent[0] + side * randf() * float(vent[2]) * 0.6, up * randf_range(3.0, 4.6) + side * 0.7, randf_range(1.1, 2.3), randf_range(3.4, 5.0), Color("#fff3e2").lerp(Color("#c9a58c"), randf()), 0.12, 0.35)


## 화산 웅덩이의 높이. 산이 얹힌 땅은 world_scene 이 hill["foot"] 에 적어 둔다
static func _summit(hill: Dictionary) -> float:
	return float(hill.get("foot", 0.0)) + float(hill["high"]) * 0.985


func _paint(kind: String, wide: float) -> ShaderMaterial:
	var inks: Array = look.get(kind, look.get("water", ["#2f7596", "#8fcbd6"]))
	if kind == "lava" and not look.has("lava"):
		inks = ["#a02c0a", "#ffb03c"]
	var paint := ShaderMaterial.new()
	paint.shader = StreamShader
	paint.set_shader_parameter("kind", KINDS[kind])
	paint.set_shader_parameter("deep", Color(str(inks[0])))
	paint.set_shader_parameter("light", Color(str(inks[1])))
	paint.set_shader_parameter("wide", wide)
	return paint


func _bank_paint(kind: String) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = BankShader
	var inks: Array = look["dry"] if kind == "dry" else look["bank"]
	paint.set_shader_parameter("stone_a", Color(str(look["bank"][0])))
	paint.set_shader_parameter("stone_b", Color(str(look["bank"][1])))
	paint.set_shader_parameter("bed", Color(str(inks[0])))
	paint.set_shader_parameter("bed_light", Color(str(inks[1])))
	paint.set_shader_parameter("frost", 1.0 if kind == "ice" else 0.0)
	return paint


## 둑의 바깥 자락이 땅 위에 떠 있으면 땅속까지 끌어내린다. 산꼭대기에서는 땅이 가팔라 테두리가 모자처럼 떠 있었다.
func _root(at: Vector3, step: int) -> Vector3:
	if step < CURB.size() - 1 or not _ground.is_valid():
		return at
	var flat := PlanetMap.from_sphere(at)
	var low: float = PlanetMap.radius + float(_ground.call(flat.x, flat.y)) - 0.7
	return at.normalized() * low if at.length() > low else at


func _build_stream(number: int) -> void:
	var stream: Dictionary = streams[number]
	var kind: String = stream["kind"]
	var ways: PackedVector3Array = stream["ways"]
	var highs: PackedFloat32Array = stream["highs"]
	var wides: PackedFloat32Array = stream["wides"]
	var top := _Strip.new()
	var curb := _Strip.new()
	var lake: Dictionary = stream["lake"]
	var crater: Dictionary = {}
	for hill: Dictionary in hills:
		if hill["kind"] == "volcano" and ways[0].angle_to(hill["way"]) * PlanetMap.radius < 8.0:
			crater = hill
	for index: int in range(ways.size()):
		var before := ways[maxi(index - 1, 0)]
		var after := ways[mini(index + 1, ways.size() - 1)]
		var up := ways[index]
		var ahead := (after - before)
		ahead = (ahead - up * ahead.dot(up)).normalized()
		var side := ahead.cross(up).normalized()
		var half: float = float(stream["wide"]) * 0.5 * wides[index]
		var high := highs[index]
		var at := func(off: float, lift_: float) -> Vector3: return (up + side * off / PlanetMap.radius).normalized() * (PlanetMap.radius + high + lift_)
		var along := index * 4.0
		var row: Array = []
		if kind == "ice":
			for step: int in range(-6, 7):
				var across := step / 6.0
				row.append([at.call(across * (half + 0.4), _dome(across) - (1.4 if absf(across) > 0.99 else 0.0)), Vector2(across * half, along), 1.0 - absf(across)])
		elif kind != "dry":
			for step: int in range(-3, 4):
				var across := step / 3.0
				row.append([at.call(across * (half + 0.3), 0.0), Vector2(across * half, along), 1.0 - absf(across)])
		if not row.is_empty():
			top.add(row)
		if kind == "ice":
			continue
		# 호수와 분화구 안에서는 강둑을 가라앉힌다
		var sunk := 0.0
		if not lake.is_empty() and up.distance_to(lake["way"]) * PlanetMap.radius < float(lake["radius"]) + 1.0:
			sunk = 2.4
		if not crater.is_empty() and up.angle_to(crater["way"]) * PlanetMap.radius < float(crater["radius"]) * RIM * 0.9:
			sunk = 2.4
		var bank: Array = []
		for step: int in range(CURB.size() - 1, -1, -1):
			var jag := 0.22 * sin(along * 0.9 + step) + 0.16 * sin(along * 0.37 + 2.0)
			bank.append([_root(at.call(-half - CURB[step][0] - jag, CURB[step][1] - sunk), step), Vector2(-half - CURB[step][0], along), 1.0])
		if kind == "dry":
			for step: int in range(-4, 5):
				var across := step / 4.0
				bank.append([at.call(across * half * 0.98, _profile(DRY, absf(across)) + 0.1 * sin(along * 0.31 + step * 1.7)), Vector2(across * half, along), 0.0])
		else:
			bank.append([at.call(0.0, -1.6), Vector2(0.0, along), 1.0])
		for step: int in range(CURB.size()):
			var jag := 0.22 * sin(along * 0.83 + step + 1.0) + 0.16 * sin(along * 0.41)
			bank.append([_root(at.call(half + CURB[step][0] + jag, CURB[step][1] - sunk), step), Vector2(half + CURB[step][0], along), 1.0])
		curb.add(bank)
	_show(top, _paint(kind, stream["wide"]), "Stream")
	_show(curb, _bank_paint(kind), "Bank")
	if not lake.is_empty():
		_build_pool(lake, kind, number, 1.0)
	if kind == "lava":
		for index: int in range(6, ways.size(), 16):
			_light(ways[index] * (PlanetMap.radius + highs[index] + 6.0), 34.0)


## 호수나 화산 웅덩이 하나
func _build_pool(lake: Dictionary, kind: String, number: int, curb_size: float) -> void:
	var up: Vector3 = lake["way"]
	var side := up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized()
	var other := up.cross(side)
	var face := _Strip.new()
	var curb := _Strip.new()
	var spokes := 56
	for spoke: int in range(spokes + 1):
		var turn := TAU * (spoke % spokes) / spokes
		var out := side * cos(turn) + other * sin(turn)
		var edge := _lake_edge(lake, (up + out * 0.05).normalized())
		var spot := func(off: float, lift_: float) -> Vector3: return (up * cos(off / PlanetMap.radius) + out * sin(off / PlanetMap.radius)) * (PlanetMap.radius + float(lake["high"]) + lift_)
		var row: Array = []
		for step: int in range(5):
			var share := step / 4.0
			row.append([spot.call(share * (edge + 0.3), -0.03), Vector2(cos(turn), sin(turn)) * share * edge, 1.0 - share])
		var bank: Array = []
		var mouth := 0.0
		for index: int in ([number] if number >= 0 else range(streams.size())):
			for step: int in range(1, (streams[index]["ways"] as PackedVector3Array).size()):
				var far: float = (up * cos(edge / PlanetMap.radius) + out * sin(edge / PlanetMap.radius)).distance_to(streams[index]["ways"][step]) * PlanetMap.radius
				if far < float(streams[index]["wide"]) * 0.5 * float(streams[index]["wides"][step]) + 1.6:
					mouth = 2.0
		# 흘러 나가는 어귀에서는 아래로 넘쳐흐르는 자락을 단다. 물낯이 강보다 높은 분화구에서는 그 사이가 벌어져 보였다.
		row.append([spot.call(edge + 0.7, -0.10 - mouth * 0.10), Vector2(cos(turn), sin(turn)) * (edge + 0.7), 0.0])
		row.append([spot.call(edge + 1.2, -0.30 - mouth * 1.30), Vector2(cos(turn), sin(turn)) * (edge + 2.6), 0.0])
		face.add(row)
		for step: int in range(CURB.size()):
			var jag := 0.2 * sin(turn * 11.0 + step)
			bank.append([_root(spot.call(edge + (CURB[step][0] + jag) * curb_size, CURB[step][1] - mouth), step), Vector2(CURB[step][0], turn * edge), 1.0])
		curb.add(bank)
	var paint := _paint(kind, 30.0)
	paint.set_shader_parameter("still", 1.0)
	_show(face, paint, "Pool")
	_show(curb, _bank_paint(kind), "Bank")


func _light(at: Vector3, reach: float) -> void:
	if _lava_lights >= 7:
		return
	_lava_lights += 1
	var lamp := OmniLight3D.new()
	lamp.light_color = Color("#ff9446")
	lamp.light_energy = 2.2
	lamp.omni_range = reach
	lamp.omni_attenuation = 1.5
	lamp.position = at
	add_child(lamp)


func _show(strip: _Strip, paint: Material, title: String) -> void:
	var mesh := strip.mesh()
	if mesh == null:
		return
	var node := MeshInstance3D.new()
	node.name = title
	node.mesh = mesh
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


## 줄을 차례로 쌓아 만드는 띠. 점 하나는 [자리, UV, 붉은 값(가운데 1, 가장자리 0)]
class _Strip:
	var rows: Array = []

	func add(row: Array) -> void:
		rows.append(row)

	func mesh() -> ArrayMesh:
		if rows.size() < 2:
			return null
		var wide: int = rows[0].size()
		var points := PackedVector3Array()
		var uvs := PackedVector2Array()
		var shades := PackedColorArray()
		var normals := PackedVector3Array()
		for row: int in range(rows.size()):
			for column: int in range(wide):
				var here: Array = rows[row][column]
				points.append(here[0])
				uvs.append(here[1])
				shades.append(Color(here[2], 0.0, 0.0))
				var along: Vector3 = rows[mini(row + 1, rows.size() - 1)][column][0] - rows[maxi(row - 1, 0)][column][0]
				var across: Vector3 = rows[row][mini(column + 1, wide - 1)][0] - rows[row][maxi(column - 1, 0)][0]
				var normal := along.cross(across).normalized()
				if normal.length() < 0.5:
					normal = (here[0] as Vector3).normalized()
				normals.append(normal if normal.dot(here[0]) > 0.0 else -normal)
		var order := PackedInt32Array()
		for row: int in range(rows.size() - 1):
			for column: int in range(wide - 1):
				var a := row * wide + column
				for corner: int in [a, a + wide, a + wide + 1, a, a + wide + 1, a + 1]:
					order.append(corner)
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_COLOR] = shades
		arrays[Mesh.ARRAY_INDEX] = order
		var made := ArrayMesh.new()
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return made
