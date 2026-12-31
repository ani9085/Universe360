extends Node3D
## 내 행성에 그은 선을 땅에 놓는다. 징검돌, 울타리, 등불 줄, 시내.
## 선은 서로를 안다: 길이 시내를 건너면 다리가 놓이고, 울타리를 지나면 문이 열린다. 물건과 집이 있는 자리에서는 조각이 비켜 간다.
## 규칙(src/home/home.gd)은 선의 모양만 적어 두고, 무엇이 어디에 놓이는지는 여기서 땅을 보고 셈한다.

const Lines := preload("res://src/content/home_lines.gd")
const PlanetMap := preload("res://scenes/surface/planet_projection.gd")
const Scenery := preload("res://scenes/surface/scenery_view.gd")
const Clay := preload("res://scenes/common/clay.gd")
const Settings := preload("res://src/ui/settings.gd")
const Ui := preload("res://src/ui/ui_kit.gd")

const STEP := 1.5                 ## 선을 재는 걸음(m)
const CELL := 6.0
const ROOM := 13.0                ## 나무와 돌을 치울 때 쓰는 큰 칸(m)
const PATH := 2.3                 ## 징검돌 길 너비의 절반(m)
const STONE_GAP := 3.4
const RAISED := 0.34              ## 물 위의 징검돌이 물낯보다 높은 만큼
const BROOK := 2.1                ## 시내 너비의 절반
const POND := 4.4                 ## 아래쪽 끝에 고이는 못의 반지름
const LIFT := 0.16                ## 물낯이 땅보다 높은 만큼
const BANK: Array = [[-0.4, -0.6], [0.2, 0.26], [0.75, 0.44], [1.35, 0.26], [2.1, -1.2]]      ## 시냇가 자갈 [물가에서(m), 물낯에서(m)]
const DECK := 2.7                 ## 다리 너비의 절반
const POST_GAP := 4.6
const RAIL_TOP := 2.0             ## 울타리의 윗가로대 높이
const GATE := PATH + 1.1          ## 길 한가운데에서 문기둥까지
const POLE_GAP := 15.0
const POLE := 9.9                 ## 등불 줄이 집배원의 머리(7.2 m) 위로 지나가게
const SAG := 1.2
const BULBS := 5
const HUES: Array = ["#ffd277", "#ff9d6e", "#ffe9b0", "#f7b7a3", "#ffd277"]
const POP := 0.28                 ## 새 조각이 돋아나는 시간(초)
const STANDING := ["post", "rail", "gate", "pole", "wire", "bulb"]
const LAMPS := 3                  ## 밤에 곁의 등불에 켜는 진짜 빛의 수

var solid: Array = []             ## 등불 기둥이 막는 자리(walls 와 같은 꼴)
var decks: Array = []             ## 시내에 놓인 다리 {way, along, side, half, from, to, arch, line, pos}
var bars: Array = []              ## 울타리의 가로대 [방향, 방향]
var gates := 0
var _world: Node3D
var _lines: Array = []            ## 놓은 선 {kind, key, root, ways, high, water, shut, half, level, …}
var _ids: Dictionary = {}         ## 선의 열쇠 → 규칙이 붙인 번호
var _blocks: Array = []
var _known: Dictionary = {}       ## 선의 열쇠 → 한 번 셈한 것. 바뀐 선과 그 둘레만 다시 셈한다
var _slots: Dictionary = {}       ## 칸에 적힌 번호 → 선
var _next_slot := 1
var _rooms: Dictionary = {}       ## 큰 칸 → [[자리, 너비, 낮은 것도 비키는가, 선의 지문]]
var _claims: Dictionary = {}      ## 선의 지문 → 그 선이 적힌 큰 칸들
var _cells: Dictionary = {"stones": {}, "fence": {}, "brook": {}}      ## 종류 → 칸 → [Vector2i(선, 걸음)]
var _pieces: Dictionary = {}      ## 모형 이름 → [[자리, 빛깔, 열쇠, 선의 열쇠, 돋아난 때]]
var _shown: Dictionary = {}       ## 모형 이름 → 지난번에 그린 조각들
var _made: Dictionary = {}        ## 지금 놓고 있는 선이 만든 것 {pieces, decks, bars, solid, bulbs, gates}
var _many: Dictionary = {}        ## 모형 이름 → MultiMeshInstance3D
var _flows: Dictionary = {}       ## 시내의 열쇠 → 마디
var _planks: MeshInstance3D
var _planks_key := ""
var _born: Dictionary = {}        ## 조각의 열쇠 → 돋아난 때. 긋는 동안 다시 놓여도 또 돋아나지 않게
var _growing: Array = []
var _marked := ""
var _bulbs: Array = []
var _lamps: Array = []
var _lamp_wait := 0.0
var _paints: Dictionary = {}
var _red: StandardMaterial3D

static var _shapes: Dictionary = {}


func setup(world: Node3D) -> void:
	_world = world
	_red = StandardMaterial3D.new()
	_red.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_red.albedo_color = Color(Ui.POSTBOX, 0.5)


## 물을 건너는 시내의 이름. 이 행성의 강과 같은 것이 흐른다
func brook_kind() -> String:
	var streams: Array = _world.scenery.streams
	return Lines.brook_of(streams[0]["kind"] if not streams.is_empty() else "water")


# ───────────────────────── 놓기 ─────────────────────────

const STAGES: Array = ["brook", "stones", "fence", "lights"]      ## 놓는 차례. 뒤에 놓는 것이 앞의 것을 보고 비켜 간다


## lines: 상태에 적힌 선들. blocks: 비켜 갈 자리 [{flat, radius}]. draft: 지금 긋고 있는 선. lively: 새 조각이 돋아나게 한다
func sync(lines: Array, blocks: Array, draft: Dictionary = {}, lively: bool = true) -> void:
	_blocks = blocks.map(func(spot: Dictionary) -> Array: return [PlanetMap.normal_at(spot["flat"].x, spot["flat"].y), (float(spot["radius"]) + 1.0) / PlanetMap.radius])
	var walls := hash(_blocks)
	var used: Dictionary = {}
	var now: Array = []
	_ids = {}
	for line: Dictionary in lines + ([] if draft.is_empty() else [draft]):
		var key := "%s%d" % [line["kind"], hash(line["pts"])]
		if used.has(key):
			continue
		var one: Dictionary = _known.get(key, {})
		if one.is_empty():
			one = _survey(line["pts"])
			one.merge({"kind": line["kind"], "key": key, "root": hash(str(line["pts"][0]) + str(line["kind"])), "slot": _next_slot, "cells": []})
			_next_slot += 1
		used[key] = one
		_ids[key] = line["id"]
		if one["ways"].size() < 2:
			continue
		if one.get("walls", 0) != walls:
			one["walls"] = walls
			var shut := _shut(one["ways"], one["middle"], one["wide"])
			if not one.has("shut") or one["shut"] != shut:
				_forget(one)
				one["shut"] = shut
				one["mark"] = hash([key, shut])
				if one["kind"] == "brook":
					_pour(one)
				if one["kind"] != "lights":
					_note(one)
		now.append(one)
	for key: String in _known:
		if not used.has(key):
			_forget(_known[key])
	_known = used
	_lines = []
	for kind: String in STAGES:
		_lines.append_array(now.filter(func(one: Dictionary) -> bool: return one["kind"] == kind))
	_weave(lively and not Settings.value("calm"))


## 선이 지나는 땅: 고르게 찍은 자리와 높이, 물, 그리고 선을 모두 품는 동그라미
func _survey(points: Array) -> Dictionary:
	var ways := Lines.smooth(points, STEP)
	var high := PackedFloat32Array()
	var water := PackedByteArray()             # 0 땅, 1 건널 수 있는 강, 2 깊은 물, 3 행성에 처음부터 있던 다리
	var middle := Vector3.ZERO
	for way: Vector3 in ways:
		middle += way
		var flat := PlanetMap.from_sphere(way)
		var ground: float = _world.scenery.footing(way, flat, _world.height_at(flat.x, flat.y))
		if _world.scenery.on_bridge(flat) > -500.0:
			water.append(3)
		elif not _world.scenery.liquid(way, flat).is_empty():
			water.append(1)
			ground = _world.scenery.nearest(way)["high"]
		elif _world.look.has("water") and ground < _world.level + 0.35 and not (flat.length() < _world.shore() and _world.scenery.by_stream(way, 5.0)):
			water.append(2)
			ground = _world.level
		else:
			water.append(0)
		high.append(ground)
	middle = middle.normalized()
	var wide := 0.0
	for way: Vector3 in ways:
		wide = maxf(wide, middle.angle_to(way))
	return {"ways": ways, "high": high, "water": water, "middle": middle, "wide": wide}


## 물건과 붙박이에 막힌 걸음들. 선을 품는 동그라미에 닿는 것만 본다
func _shut(ways: PackedVector3Array, middle: Vector3, wide: float) -> PackedByteArray:
	var by: Array = []
	for block: Array in _blocks:
		if middle.angle_to(block[0]) < wide + float(block[1]):
			by.append([block[0], cos(block[1])])
	var out := PackedByteArray()
	out.resize(ways.size())
	if by.is_empty():
		return out
	for index: int in range(ways.size()):
		for block: Array in by:
			if ways[index].dot(block[0]) > block[1]:
				out[index] = 1
				break
	return out


## 놓인 것 전부의 지문. 조금씩 고친 것과 처음부터 놓은 것이 같은지 견줄 때 쓴다
func print_of() -> int:
	var all: Array = []
	for name_: String in _pieces:
		all.append([name_, _pieces[name_].map(func(piece: Array) -> Array: return [piece[0], piece[1], piece[2]])])
	all.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return hash([all, decks.map(func(deck: Dictionary) -> Vector3: return deck["way"]), bars, solid, gates, _flows.keys().size()])


## 차례로 놓는다. 앞에 놓인 둘레의 선이 그대로면 지난번에 놓은 것을 그대로 쓴다
func _weave(lively: bool) -> void:
	_pieces = {}
	decks = []
	bars = []
	solid = []
	gates = 0
	_bulbs = []
	var flowing: Dictionary = {}
	for number: int in range(_lines.size()):
		var line: Dictionary = _lines[number]
		line["turn"] = number
		if line["kind"] == "brook":
			line["leans"] = line["mark"]
			flowing[line["mark"]] = true
			if not _flows.has(line["mark"]):
				_flows[line["mark"]] = _build_brook(line, line["flows"])
				_flows[line["mark"]].set_meta("key", line["key"])
				add_child(_flows[line["mark"]])
			continue
		var by: Array = _lines.slice(0, number).filter(func(other: Dictionary) -> bool: return line["middle"].angle_to(other["middle"]) < float(line["wide"]) + float(other["wide"]) + 9.0 / PlanetMap.radius)
		var leans := hash([line["mark"]] + by.map(func(other: Dictionary) -> int: return other["leans"]))      # 이웃이 기댄 것까지 따라간다
		if line.get("leans", 0) != leans:
			line["leans"] = leans
			_made = {"pieces": {}, "decks": [], "bars": [], "solid": [], "bulbs": [], "gates": 0}
			match line["kind"]:
				"stones":
					_bridge(line)
					_lay_stones(line, by)
				"fence":
					_fence(line)
				"lights":
					_hang(line)
			line["made"] = _made
		var made: Dictionary = line["made"]
		for name_: String in made["pieces"]:
			if not _pieces.has(name_):
				_pieces[name_] = []
			_pieces[name_].append_array(made["pieces"][name_])
		decks.append_array(made["decks"])
		bars.append_array(made["bars"])
		solid.append_array(made["solid"])
		_bulbs.append_array(made["bulbs"])
		gates += int(made["gates"])
	for mark_: int in _flows.keys():
		if not flowing.has(mark_):
			_flows[mark_].queue_free()
			_flows.erase(mark_)
	_build_decks()
	_show(lively)


## 선의 걸음들을 칸에 적어 둔다. 가까운 선을 찾을 때 한 칸만 본다
func _note(line: Dictionary) -> void:
	var cells: Dictionary = _cells[line["kind"]]
	var shut: PackedByteArray = line.get("dry", line["shut"])
	var ways: PackedVector3Array = line["ways"]
	var slot: int = line["slot"]
	_slots[slot] = line
	var seen: Dictionary = {}
	for index: int in range(ways.size() - 1):
		if shut[index] == 1 or shut[index + 1] == 1:
			continue
		var here := Vector3i((ways[index] * PlanetMap.radius / CELL).floor())
		var pair := Vector2i(slot, index)
		for x: int in range(-1, 2):
			for y: int in range(-1, 2):
				for z: int in range(-1, 2):
					var key := Vector3i(here.x + x, here.y + y, here.z + z)
					var list: Variant = cells.get(key)
					if list == null:
						cells[key] = [pair]
					else:
						list.append(pair)
					seen[key] = true
	line["cells"] = seen.keys()


## 칸에서 지운다
func _forget(line: Dictionary) -> void:
	if line["cells"].is_empty():
		return
	var cells: Dictionary = _cells[line["kind"]]
	var slot: int = line["slot"]
	for key: Vector3i in line["cells"]:
		var left: Array = cells[key].filter(func(pair: Vector2i) -> bool: return pair.x != slot)
		if left.is_empty():
			cells.erase(key)
		else:
			cells[key] = left
	line["cells"] = []
	_slots.erase(slot)


## 가장 가까운 선까지 [거리(m), 선, 걸음(소수)]. CELL 안에 없으면 []
func near(kind: String, way: Vector3) -> Array:
	var at := way * PlanetMap.radius
	var least := INF
	var best: Array = []
	for pair: Vector2i in _cells[kind].get(Vector3i((at / CELL).floor()), []):
		var ways: PackedVector3Array = _slots[pair.x]["ways"]
		var a := ways[pair.y] * PlanetMap.radius
		var b := ways[pair.y + 1] * PlanetMap.radius
		var share := clampf((at - a).dot(b - a) / maxf((b - a).length_squared(), 0.001), 0.0, 1.0)
		var off := at.distance_squared_to(a.lerp(b, share))
		if off < least:
			least = off
			best = [0.0, pair.x, pair.y + share]
	if not best.is_empty():
		best[0] = sqrt(least)
		best[1] = _slots[best[1]]
	return best


## 두 선이 엇갈리는 자리들 [{pos, line, other, sine}]
func _meet(line: Dictionary, kind: String) -> Array:
	var out: Array = []
	var ways: PackedVector3Array = line["ways"]
	var cells: Dictionary = _cells[kind]
	for index: int in range(ways.size() - 1):
		if line["shut"][index] == 1:
			continue
		for pair: Vector2i in cells.get(Vector3i((ways[index] * PlanetMap.radius / CELL).floor()), []):
			if pair.x == line["slot"]:
				continue
			var by: Dictionary = _slots[pair.x]
			var others: PackedVector3Array = by["ways"]
			if ways[index].distance_squared_to(others[pair.y]) * PlanetMap.radius * PlanetMap.radius > STEP * STEP * 4.4:
				continue
			var hit := Lines.cross(ways[index], ways[index + 1], others[pair.y], others[pair.y + 1])
			if hit.is_empty() or out.any(func(one: Dictionary) -> bool: return is_same(one["line"], by) and absf(one["pos"] - index - hit[0]) < 1.5):
				continue
			var way := (ways[index + 1] - ways[index]).normalized()
			out.append({"pos": index + float(hit[0]), "line": by, "other": pair.y + float(hit[1]), "sine": way.cross((others[pair.y + 1] - others[pair.y]).normalized()).length()})
	return out


static func _at(line: Dictionary, pos: float) -> Vector3:
	var ways: PackedVector3Array = line["ways"]
	var index := clampi(int(pos), 0, ways.size() - 2)
	return ways[index].lerp(ways[index + 1], clampf(pos - index, 0.0, 1.0)).normalized()


static func _value(list: PackedFloat32Array, pos: float) -> float:
	var index := clampi(int(pos), 0, list.size() - 2)
	return lerpf(list[index], list[index + 1], clampf(pos - index, 0.0, 1.0))


static func _ahead(line: Dictionary, pos: float) -> Vector3:
	var ways: PackedVector3Array = line["ways"]
	var index := clampi(int(pos), 0, ways.size() - 2)
	return PlanetMap.basis_for(ways[index], ways[index + 1] - ways[index]).z * -1.0


func _ground(way: Vector3) -> float:
	var flat := PlanetMap.from_sphere(way)
	return _world.scenery.footing(way, flat, _world.height_at(flat.x, flat.y))


## 0~1 의 늘 같은 우연. 선과 차례로 정해진다
static func _roll(root: int, number: int) -> float:
	return float(absi(hash(Vector2i(root, number))) % 1000) / 999.0


func _put(name_: String, at: Transform3D, ink: Color, key: String, line: String) -> void:
	if not _made["pieces"].has(name_):
		_made["pieces"][name_] = []
	_made["pieces"][name_].append([at, ink, key, line, -1.0])


# ── 징검돌과 다리 ──

func _bridge(line: Dictionary) -> void:
	var reach := float(line["ways"].size() - 1)
	for hit: Dictionary in _meet(line, "brook"):
		if hit["sine"] < 0.42:
			continue                    # 시내를 따라가다시피 하는 길은 다리 대신 물속의 징검돌로 간다
		var stream: Dictionary = hit["line"]
		var half := minf((_value(stream["half"], hit["other"]) + 2.3) / float(hit["sine"]), 11.0)
		var a := _at(line, maxf(hit["pos"] - half / STEP, 0.0))
		var b := _at(line, minf(hit["pos"] + half / STEP, reach))
		if a.distance_to(b) * PlanetMap.radius < half * 1.3:
			continue                    # 길이 시내에서 끝난다
		var way := (a + b).normalized()
		var along := (b - a - way * (b - a).dot(way)).normalized()
		var level: float = _value(stream["level"], hit["other"])
		var long := a.distance_to(b) * PlanetMap.radius * 0.5
		var from := _ground(a)
		var to := _ground(b)
		_made["decks"].append({"way": way, "along": along, "side": along.cross(way).normalized(), "half": long, "from": from, "to": to, "arch": maxf(0.9, level + 1.1 - (from + to) * 0.5), "pos": hit["pos"],
				"near": cos((long + DECK + 1.0) / PlanetMap.radius)})


static func _deck_high(deck: Dictionary, share: float) -> float:
	return lerpf(deck["from"], deck["to"], share * 0.5 + 0.5) + float(deck["arch"]) * (1.0 - share * share) + 0.22


## 그 자리에 놓인 다리의 바닥 높이. 다리 위가 아니면 -1000
func _on_deck(way: Vector3) -> float:
	for deck: Dictionary in decks:
		if way.dot(deck["way"]) < deck["near"]:
			continue
		var off: Vector3 = (way - deck["way"]) * PlanetMap.radius
		var share: float = off.dot(deck["along"]) / float(deck["half"])
		if absf(share) < 1.0 and absf(off.dot(deck["side"])) < DECK:
			return _deck_high(deck, share)
	return -1000.0


func _lay_stones(line: Dictionary, by: Array) -> void:
	var root: int = line["root"]
	var inks: Array = _world.scenery.look["bank"]
	var bright := Color(str(inks[0])).get_luminance() > 0.62
	var slab := Color("#8f9bab") if bright else Color("#d3c5b1")          # 눈밭에서는 짙은 돌, 풀밭과 흙에서는 밝은 돌이라야 길이 보인다
	var spans: Array = _made["decks"]
	var last := float(line["ways"].size() - 1)
	var placed: Array = []
	for other: Dictionary in by:
		if other["kind"] == "stones":
			for name_: String in other["made"]["pieces"]:
				placed.append_array(other["made"]["pieces"][name_])
	var step := STONE_GAP / STEP
	var pos := 0.0
	var turn := 0
	while pos <= last + 0.01:
		var here := pos
		pos += step
		turn += 1
		var index := clampi(roundi(here), 0, int(last))
		if line["shut"][index] == 1 or line["water"][index] == 3 or spans.any(func(deck: Dictionary) -> bool: return absf(here - deck["pos"]) * STEP < float(deck["half"]) + 1.0):
			continue
		var ahead := _ahead(line, here)
		var middle := _at(line, here)
		var side := ahead.cross(middle).normalized()
		var way := (middle + side * (0.42 if turn % 2 == 0 else -0.42) * (0.6 + 0.8 * _roll(root, turn)) / PlanetMap.radius).normalized()
		var spot := way * PlanetMap.radius
		if placed.any(func(piece: Array) -> bool: return (piece[0] as Transform3D).origin.normalized().distance_squared_to(way) * PlanetMap.radius * PlanetMap.radius < 5.3):
			continue                    # 다른 길의 돌이 이미 있다
		var high := _ground(way)
		var tall := 1.0
		var up := way
		var wet := _wet_top(way, line, index)
		if wet > -500.0:
			high = wet + RAISED - 0.24
			tall = 2.6
		else:
			up = _slope(way, ahead, side, high)
		var basis := PlanetMap.basis_for(up, ahead).rotated(up, _roll(root, turn + 500) * TAU)
		var size := 0.88 + 0.22 * _roll(root, turn + 900)
		basis = basis * Basis.from_scale(Vector3(size, tall, size * (0.9 + 0.2 * _roll(root, turn + 1300))))
		var ink := Color(str(inks[0])).lerp(Color(str(inks[1])), _roll(root, turn + 1700)).lightened(0.16).lerp(slab, 0.55)
		_put(["stone_a", "stone_b", "stone_c"][turn % 3], Transform3D(basis, spot + way * high), ink, "%d|s%d" % [root, turn], line["key"])


## 그 자리의 물낯(강, 깊은 물, 그어 놓은 시내). 물이 아니면 -1000
func _wet_top(way: Vector3, line: Dictionary, index: int) -> float:
	if line["water"][index] in [1, 2]:
		return line["high"][index]
	var hit := near("brook", way)
	if not hit.is_empty() and hit[0] < _value(hit[1]["half"], hit[2]) + 0.5:
		return _value(hit[1]["level"], hit[2])
	return -1000.0


func _slope(way: Vector3, ahead: Vector3, side: Vector3, high: float) -> Vector3:
	const NEAR := 1.2
	var fore := _ground((way + ahead * NEAR / PlanetMap.radius).normalized()) - _ground((way - ahead * NEAR / PlanetMap.radius).normalized())
	var across := _ground((way + side * NEAR / PlanetMap.radius).normalized()) - _ground((way - side * NEAR / PlanetMap.radius).normalized())
	return (way - (ahead * fore + side * across) * 0.5 / NEAR).normalized()


func _build_decks() -> void:
	var key := str(decks.map(func(deck: Dictionary) -> Array: return [deck["way"], deck["half"], deck["arch"]]))
	if key == _planks_key:
		return
	_planks_key = key
	if _planks != null:
		_planks.queue_free()
		_planks = null
	if decks.is_empty():
		return
	var tint := Color(str(_world.scenery.look["bridge"]))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for deck: Dictionary in decks:
		var long: float = float(deck["half"]) * 2.0
		var seat := func(share: float, across: float, up: float) -> Vector3:
			var way: Vector3 = (deck["way"] + (deck["along"] * share * long * 0.5 + deck["side"] * across) / PlanetMap.radius).normalized()
			return way * (PlanetMap.radius + _deck_high(deck, share) + up)
		var boards := maxi(int(long / 1.3), 4)
		for index: int in range(boards):
			var a := -1.0 + 2.0 * (index + 0.05) / boards
			var b := -1.0 + 2.0 * (index + 0.95) / boards
			var wide := DECK + 0.12 * sin(index * 2.4)
			Scenery._slab(tool, [seat.call(a, -wide, 0.0), seat.call(b, -wide, 0.0), seat.call(b, wide, 0.0), seat.call(a, wide, 0.0)], 0.32, tint.lerp(tint.darkened(0.16), fposmod(index * 0.37, 1.0)))
		for edge: float in [-DECK + 0.1, DECK - 0.1]:
			var last := Vector3.INF
			for share: float in [-0.92, -0.31, 0.31, 0.92]:
				var top: Vector3 = seat.call(share, edge, 1.55)
				Scenery._rod(tool, seat.call(share, edge, -0.5), top, 0.2, tint.darkened(0.26))
				Scenery._ball(tool, top, 0.31, tint.lightened(0.22))
				if last != Vector3.INF:
					Scenery._rod(tool, last - last.normalized() * 0.3, top - top.normalized() * 0.3, 0.12, tint.lightened(0.34))
				last = top
	tool.index()
	_planks = MeshInstance3D.new()
	_planks.name = "Planks"
	_planks.mesh = tool.commit()
	_planks.material_override = Clay.material("clay")
	add_child(_planks)


# ── 울타리와 문 ──

func _fence(line: Dictionary) -> void:
	var root: int = line["root"]
	var last := float(line["ways"].size() - 1)
	var wood := Color(str(_world.scenery.look["bridge"])).lightened(0.12)
	var gaps: Array = []                       # [시작, 끝, 문인가]
	var stands: Array = []                     # [자리, 이름]
	for hit: Dictionary in _meet(line, "stones"):
		var half := GATE / maxf(float(hit["sine"]), 0.5) / STEP
		gaps.append([hit["pos"] - half, hit["pos"] + half, true])
	for hit: Dictionary in _meet(line, "brook"):
		var half := (_value(hit["line"]["half"], hit["other"]) + 1.9) / maxf(float(hit["sine"]), 0.5) / STEP
		gaps.append([hit["pos"] - half, hit["pos"] + half, false])
	var free := func(pos: float) -> bool: return gaps.all(func(gap: Array) -> bool: return pos < gap[0] - 0.3 or pos > gap[1] + 0.3)
	var step := POST_GAP / STEP
	var count := int(last / step)
	for index: int in range(count + 1):
		stands.append([index * step, "post"])
	if last - count * step > step * 0.4:
		stands.append([last, "post"])
	elif count > 0:
		stands[-1][0] = last
	stands = stands.filter(func(stand: Array) -> bool: return free.call(stand[0]))
	for hit: Dictionary in _meet(line, "fence"):
		if hit["line"].get("turn", 999) < line["turn"] and free.call(hit["pos"]):
			stands = stands.filter(func(stand: Array) -> bool: return absf(stand[0] - hit["pos"]) > 0.8)
			stands.append([hit["pos"], "post"])        # 두 울타리가 엇갈리는 자리에는 기둥을 하나 세워 묶는다
	for gap: Array in gaps:
		for index: int in range(2):
			var edge: float = gap[index]
			if edge >= 0.0 and edge <= last and gaps.all(func(other: Array) -> bool: return other == gap or edge < other[0] or edge > other[1]):
				stands.append([edge, "gate" if gap[2] else "post"])
		_made["gates"] += 1 if gap[2] else 0
	stands.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var before: Array = []
	for stand: Array in stands:
		var pos: float = stand[0]
		var way := _at(line, pos)
		if not _dry(line, pos) or not _clear_of_path(way, 0.5) or _in_brook(way, 0.7):
			before = []
			continue
		var high := _ground(way)
		var name_: String = stand[1]
		var ahead := _ahead(line, pos)
		var key := "%d|f%d" % [root, roundi(pos * 10.0)]
		_put(name_, Transform3D(PlanetMap.basis_for(way, ahead), way * (PlanetMap.radius + high)), wood.darkened(0.2) if name_ == "post" else wood.darkened(0.32), key, line["key"])
		if not before.is_empty() and not _parted(line, before[0], pos, gaps):
			for level: float in [RAIL_TOP * 0.45, RAIL_TOP]:
				var from: Vector3 = before[1] * (PlanetMap.radius + float(before[2]) + level)
				var to := way * (PlanetMap.radius + high + level)
				_put("rail", _stretch(from, to), wood.lightened(0.05 * (0.5 + 0.5 * sin(pos * 3.0 + level))), "%s|%d" % [key, int(level * 10.0)], line["key"])
			_made["bars"].append([before[1], way])
		before = [pos, way, high]


## 두 기둥 사이에 가로대를 걸지 않는 까닭: 문이 있거나, 너무 멀거나, 사이에 물건이 있다
func _parted(line: Dictionary, from: float, to: float, gaps: Array) -> bool:
	if (to - from) * STEP > 12.0:
		return true
	for gap: Array in gaps:
		if gap[2] and from < (gap[0] + gap[1]) * 0.5 and to > (gap[0] + gap[1]) * 0.5:
			return true
	for index: int in range(ceili(from), floori(to) + 1):
		if line["shut"][index] == 1 or line["water"][index] >= 2:
			return true
	return false


## 길이가 1 인 막대를 두 자리 사이에 늘여 놓는다
static func _stretch(from: Vector3, to: Vector3) -> Transform3D:
	var along := to - from
	var ahead := along.normalized()
	var side := ahead.cross(from.normalized()).normalized()
	return Transform3D(Basis(along, side.cross(ahead).normalized(), side), from)


func _dry(line: Dictionary, pos: float) -> bool:
	var index := clampi(roundi(pos), 0, line["water"].size() - 1)
	return line["water"][index] == 0 and line["shut"][index] == 0


func _clear_of_path(way: Vector3, room: float) -> bool:
	var hit := near("stones", way)
	return hit.is_empty() or hit[0] > PATH + room


func _in_brook(way: Vector3, room: float) -> bool:
	var hit := near("brook", way)
	return not hit.is_empty() and hit[0] < _value(hit[1]["half"], hit[2]) + room


# ── 등불 줄 ──

func _hang(line: Dictionary) -> void:
	var root: int = line["root"]
	var last := float(line["ways"].size() - 1)
	var wood := Color(str(_world.scenery.look["bridge"])).darkened(0.28)
	var step := POLE_GAP / STEP
	var spots: Array = range(int(last / step) + 1).map(func(index: int) -> float: return index * step)
	if last - spots[-1] > step * 0.4 or spots.size() == 1:
		spots.append(last)
	else:
		spots[-1] = last
	var before: Array = []
	for order: int in range(spots.size()):
		var way := _pole_at(line, spots[order])
		if way == Vector3.ZERO:
			before = []
			continue
		var high := _ground(way)
		var key := "%d|l%d" % [root, order]
		_put("pole", Transform3D(PlanetMap.basis_for(way, _ahead(line, spots[order])), way * (PlanetMap.radius + high)), wood, key, line["key"])
		var flat := PlanetMap.from_sphere(way)
		_made["solid"].append({"flat": flat, "way": way, "radius": 0.5, "small": false, "item": {}})
		if not before.is_empty() and before[1].distance_to(way) * PlanetMap.radius < POLE_GAP * 1.75 and not _things_between(line, before[0], spots[order]):
			_garland(before[1] * (PlanetMap.radius + float(before[2]) + POLE - 0.25), way * (PlanetMap.radius + high + POLE - 0.25), key, line["key"])
		before = [spots[order], way, high]


## 기둥이 설 자리. 길이나 시내나 울타리 위면 옆으로 비켜선다. 설 데가 없으면 ZERO
func _pole_at(line: Dictionary, pos: float) -> Vector3:
	var middle := _at(line, pos)
	var side := _ahead(line, pos).cross(middle).normalized()
	for off: float in [0.0, 1.5, -1.5, 3.0, -3.0, 4.5, -4.5, 6.0, -6.0]:
		var way := (middle + side * off / PlanetMap.radius).normalized()
		var flat := PlanetMap.from_sphere(way)
		if _shut(PackedVector3Array([way]), way, 0.0)[0] == 1 or _world.scenery.on_bridge(flat) > -500.0 or _world.is_sea(flat) or not _world.scenery.liquid(way, flat).is_empty():
			continue
		var fence := near("fence", way)
		if _clear_of_path(way, 0.9) and not _in_brook(way, 1.9) and (fence.is_empty() or fence[0] > 1.0) and _on_deck(way) < -500.0 \
				and (solid + _made["solid"]).all(func(other: Dictionary) -> bool: return other["way"].distance_to(way) * PlanetMap.radius > 4.0):
			return way
	return Vector3.ZERO


func _things_between(line: Dictionary, from: float, to: float) -> bool:
	for index: int in range(ceili(from), floori(to) + 1):
		if line["shut"][index] == 1:
			return true
	return false


## 두 기둥 사이에 늘어진 줄과 등불
func _garland(from: Vector3, to: Vector3, key: String, id: String) -> void:
	const PARTS := 6
	var up := (from + to).normalized()
	var seat := func(share: float) -> Vector3: return from.lerp(to, share) - up * SAG * 4.0 * share * (1.0 - share)
	for part: int in range(PARTS):
		_put("wire", _stretch(seat.call(float(part) / PARTS), seat.call((part + 1.0) / PARTS)), Color("#3b3440"), "%s|w%d" % [key, part], id)
	for index: int in range(BULBS):
		var at: Vector3 = seat.call((index + 0.5) / BULBS)
		_put("bulb", Transform3D(PlanetMap.basis_for(up, to - from), at - up * 0.1), Color(str(HUES[index % HUES.size()])), "%s|b%d" % [key, index], id)
	_made["bulbs"].append(seat.call(0.5) - up * 0.6)


# ── 시내 ──

## 물건과 바다에서 끊긴 토막마다 물과 자갈둑을 깐다. 위쪽 끝은 샘, 아래쪽 끝은 작은 못이다
func _pour(line: Dictionary) -> void:
	var count: int = line["ways"].size()
	var half := PackedFloat32Array()
	var level := PackedFloat32Array()
	half.resize(count)
	level.resize(count)
	line["half"] = half
	line["level"] = level
	var run: Array = []
	var runs: Array = []
	for index: int in range(count + 1):
		var open: bool = index < count and line["shut"][index] == 0 and line["water"][index] != 3 and (line["water"][index] == 0 or index > 0 and line["water"][index - 1] == 0 or index + 1 < count and line["water"][index + 1] == 0)
		if open:
			run.append(index)
		elif not run.is_empty():
			if run.size() >= 4:
				runs.append(run)
			run = []
	var shut: PackedByteArray = line["shut"].duplicate()
	for index: int in range(count):
		shut[index] = 1
	var flows: Array = []
	for one: Array in runs:
		flows.append(_shape(line, one, half, level))
		for index: int in one:
			shut[index] = 0
	line["half"] = half
	line["level"] = level
	line["flows"] = flows
	line["dry"] = shut                          # 물이 흐르지 않는 걸음들


## 토막 하나의 너비와 물낯. 두 끝은 둥글다: 위쪽 끝은 샘, 아래쪽 끝은 못. 강이나 바다로 이어지는 끝은 그대로 열어 둔다
func _shape(line: Dictionary, run: Array, half: PackedFloat32Array, level: PackedFloat32Array) -> Dictionary:
	var raw: Array = []
	for index: int in run:
		var way: Vector3 = line["ways"][index]
		var side := _ahead(line, index).cross(way).normalized()
		var top: float = line["high"][index]
		if line["water"][index] == 0:
			for off: float in [-BROOK - 0.6, -BROOK * 0.5, BROOK * 0.5, BROOK + 0.6]:
				top = maxf(top, _ground((way + side * off / PlanetMap.radius).normalized()))
		raw.append(top + LIFT)
	for _pass: int in range(4):
		var next := raw.duplicate()
		for index: int in range(1, raw.size() - 1):
			next[index] = maxf(raw[index], (raw[index - 1] + raw[index] + raw[index + 1]) / 3.0)
		raw = next
	var down: bool = raw[0] >= raw[-1]
	var long := (run.size() - 1) * STEP
	var pond := minf(POND, long * 0.3)
	var flow := {"run": run, "long": long, "down": down, "root": float(line["root"] % 7),
			"head": 0.0 if line["water"][run[0]] != 0 else (BROOK if down else pond), "tail": 0.0 if line["water"][run[-1]] != 0 else (pond if down else BROOK)}
	# 못의 물낯은 평평하다
	if float(flow["tail"] if down else flow["head"]) > 0.0:
		var order: Array = range(raw.size() - 1, -1, -1) if down else range(raw.size())
		var still := -1000.0
		for index: int in order:
			if absf(float(index - order[0])) * STEP <= pond * 2.0:
				still = maxf(still, raw[index])
		for index: int in order:
			var far := absf(float(index - order[0])) * STEP
			raw[index] = lerpf(maxf(still, raw[index]) if far <= pond * 2.0 else raw[index], raw[index], smoothstep(pond * 1.6, pond * 2.6, far))
	for order: int in range(run.size()):
		half[run[order]] = _wide(flow, order * STEP, 0.0)
		level[run[order]] = raw[order]
	return flow


## 위쪽 끝에서 at m 내려온 자리에서, 물가보다 out m 바깥에 있는 금까지의 거리. 두 끝에서는 둥글게 오므라든다
static func _wide(flow: Dictionary, at: float, out: float) -> float:
	var wide := BROOK * (0.92 + 0.1 * sin(at * 0.533 + float(flow["root"]))) + out
	for end: Array in [[at, flow["head"]], [float(flow["long"]) - at, flow["tail"]]]:
		var round_: float = end[1]
		if round_ <= 0.0:
			continue
		var arc := sqrt(maxf(pow(round_ + out, 2.0) - pow(round_ - float(end[0]), 2.0), 0.0))
		wide = arc if end[0] < round_ else maxf(wide, arc)
	return wide


func _build_brook(line: Dictionary, flows: Array) -> Node3D:
	var made := Node3D.new()
	made.name = "Brook"
	var kind := brook_kind()
	var ways: PackedVector3Array = line["ways"]
	for flow: Dictionary in flows:
		var top := Scenery._Strip.new()
		var curb := Scenery._Strip.new()
		var from: int = flow["run"][0]
		var long: float = flow["long"]
		# 둥근 끝에는 줄을 촘촘히 놓는다. 자갈둑의 금마다 끝나는 자리가 다르다
		var spots: Array = range(flow["run"].size()).map(func(order: int) -> float: return order * STEP)
		for end: Array in [[flow["head"], 0.0, 1.0], [flow["tail"], long, -1.0]]:
			if float(end[0]) <= 0.0:
				continue
			for ring: Array in BANK + [[0.0, 0.0]]:
				for past: float in [0.0, 0.1, 0.35, 0.8]:
					spots.append(float(end[1]) + float(end[2]) * (past - float(ring[0])))
		spots.sort()
		var last := -INF
		for at: float in spots:
			if at - last < 0.05:
				continue
			last = at
			var inside := clampf(at, 0.0, long)
			var pos := from + inside / STEP
			var ahead := _ahead(line, pos)
			var up := (_at(line, pos) + ahead * (at - inside) / PlanetMap.radius).normalized()
			var side := ahead.cross(up).normalized()
			var level := _value(line["level"], pos)
			var along: float = at if flow["down"] else long - at
			var seat := func(off: float, lift_: float) -> Vector3: return (up + side * off / PlanetMap.radius).normalized() * (PlanetMap.radius + level + lift_)
			var half := _wide(flow, at, 0.12)
			var water: Array = []
			for step: int in range(-2, 3):
				var across := step / 2.0
				water.append([seat.call(across * half, 0.0), Vector2(across * maxf(half, 0.4), along), 1.0 - absf(across)])
			if half > 0.0:
				top.add(water)
			var bank: Array = []
			for sign_: float in [-1.0, 1.0]:
				var part: Array = []
				for step: int in range(BANK.size()):
					var out: float = BANK[step][0]
					var jag := 0.13 * sin(along * 1.1 + step * 1.7 + sign_) + 0.08 * sin(along * 0.43 + 2.0)
					var off := _wide(flow, at, out)
					if step > 0 and off > 0.6:
						off += jag
					var spot: Vector3 = seat.call(sign_ * off, float(BANK[step][1]) if off > 0.0 or step == BANK.size() - 1 else -0.6)
					if step >= BANK.size() - 2:
						spot = _sunk(spot, 0.6 if step == BANK.size() - 1 else -0.12)
					part.append([spot, Vector2(sign_ * (BROOK + out), along), 1.0])
				# 물이 없는 줄에서는 안쪽 금들이 가장 안쪽에 남은 금에 모인다
				for step: int in range(BANK.size() - 2, -1, -1):
					if _wide(flow, at, BANK[step][0]) <= 0.0:
						part[step][0] = part[step + 1][0]
				if sign_ < 0.0:
					part.reverse()
				bank.append_array(part)
				if sign_ < 0.0:
					bank.append([seat.call(0.0, -1.3) if half > 0.0 else part[-1][0], Vector2(0.0, along), 1.0])
			curb.add(bank)
		for piece: Array in [[top, _paint(kind, true)], [curb, _paint(kind, false)]]:
			var mesh: ArrayMesh = piece[0].mesh()
			if mesh == null:
				continue
			var node := MeshInstance3D.new()
			node.mesh = mesh
			node.material_override = piece[1]
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			made.add_child(node)
	return made


## 둑의 바깥 자락을 땅에 묻는다. deep 만큼 땅보다 낮게
func _sunk(at: Vector3, deep: float) -> Vector3:
	var way := at.normalized()
	var low := PlanetMap.radius + _ground(way) - deep
	return way * low if at.length() > low else at


func _paint(kind: String, water: bool) -> Material:
	var name_ := kind + ("" if water else "|bank")
	if not _paints.has(name_):
		_paints[name_] = _world.scenery._paint(kind, BROOK * 2.0) if water else _world.scenery._bank_paint(kind)
	return _paints[name_]


# ───────────────────────── 그리기 ─────────────────────────

func _show(lively: bool) -> void:
	var now := Time.get_ticks_msec() * 0.001
	var seen: Dictionary = {}
	_growing = []
	for name_: String in _many:
		if not _pieces.has(name_):
			_many[name_].visible = false
			_shown.erase(name_)
	for name_: String in _pieces:
		var list: Array = _pieces[name_]
		if not _many.has(name_):
			_many[name_] = _crowd(name_)
		var many: MultiMesh = _many[name_].multimesh
		var before: Array = _shown.get(name_, [])
		_many[name_].visible = true
		if many.instance_count < list.size():
			many.instance_count = list.size() + 40          # 수를 늘리면 자리가 모두 지워진다
			before = []
		many.visible_instance_count = list.size()
		for index: int in range(list.size()):
			var piece: Array = list[index]
			var key: String = piece[2]
			if piece[4] < 0.0:
				piece[4] = _born.get(key, now if lively else 0.0)
			seen[key] = piece[4]
			if index >= before.size() or not is_same(before[index], piece):
				many.set_instance_transform(index, piece[0])
				many.set_instance_color(index, piece[1])
			if now - float(piece[4]) < POP:
				_growing.append([many, index, piece[0], piece[4]])
		_shown[name_] = list
	_born = seen
	if not _marked.is_empty():
		_marked = ""
		_shown = {}
	_grow()


func _crowd(name_: String) -> MultiMeshInstance3D:
	var made := MultiMeshInstance3D.new()
	made.name = name_.capitalize()
	made.multimesh = MultiMesh.new()
	made.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	made.multimesh.use_colors = true
	made.multimesh.mesh = shape(name_)
	made.material_override = Clay.material("glow" if name_ == "bulb" else "clay")
	if name_ in ["wire", "bulb", "stone_a", "stone_b", "stone_c"]:
		made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(made)
	return made


func _process(delta: float) -> void:
	if not _growing.is_empty():
		_grow()
	_lamp_wait -= delta


func _grow() -> void:
	var now := Time.get_ticks_msec() * 0.001
	var left: Array = []
	for one: Array in _growing:
		var share := clampf((now - float(one[3])) / POP, 0.0, 1.0)
		var full: Transform3D = one[2]
		var size := maxf(1.0 + 2.2 * pow(share - 1.0, 3.0) + 1.2 * pow(share - 1.0, 2.0), 0.02)      # 살짝 넘쳤다 돌아온다
		one[0].set_instance_transform(one[1], Transform3D(full.basis * size, full.origin))
		if share < 1.0:
			left.append(one)
	_growing = left


## 서 있는 것들(울타리와 등불 줄). 이 자리에서 놀이를 하는 동안 치워 둔다
func standing() -> Array:
	return STANDING.filter(func(name_: String) -> bool: return _pieces.has(name_) and _many.has(name_)).map(func(name_: String) -> Node3D: return _many[name_])


## 놓인 조각의 수
func count() -> int:
	var sum := 0
	for name_: String in _pieces:
		sum += _pieces[name_].size()
	for line: Dictionary in _lines:
		if line["kind"] == "brook":
			sum += line["ways"].size() / 3
	return sum


## 지우개가 짚은 선을 붉게 물들인다. -1 이면 모두 제 빛깔로
func mark(id: int) -> void:
	var key := ""
	for one: String in _ids:
		if _ids[one] == id:
			key = one
	if key == _marked:
		return
	for name_: String in _pieces:
		var many: MultiMesh = _many[name_].multimesh
		for index: int in range(_pieces[name_].size()):
			var piece: Array = _pieces[name_][index]
			if piece[3] == key or piece[3] == _marked:
				many.set_instance_color(index, (piece[1] as Color).lerp(Ui.POSTBOX, 0.75) if piece[3] == key else piece[1])
	for mark_: int in _flows:
		for skin: MeshInstance3D in _flows[mark_].get_children():
			skin.material_overlay = _red if _flows[mark_].get_meta("key") == key else null
	_marked = key


## way 에서 room m 안에 있는 가장 가까운 선의 번호. 없으면 -1
func pick(way: Vector3, room: float = 3.5) -> int:
	var best := -1
	var least := INF
	for line: Dictionary in _lines:
		if way.angle_to(line["middle"]) > float(line["wide"]) + (room + BROOK) / PlanetMap.radius:
			continue
		var extra := BROOK if line["kind"] == "brook" else 0.0
		for there: Vector3 in line["ways"]:
			var off: float = there.distance_to(way) * PlanetMap.radius - extra
			if off < least and off < room:
				least = off
				best = _ids[line["key"]]
	return best


## 곁에 있는 등불에 진짜 빛을 켠다. 어두운 쪽에 있을 때만
func light_up(way: Vector3) -> void:
	if _lamp_wait > 0.0:
		return
	_lamp_wait = 0.4
	var night := smoothstep(0.12, -0.1, way.dot(_world.sun_way)) if not _bulbs.is_empty() else 0.0
	while _lamps.size() < LAMPS and night > 0.0:
		var lamp := OmniLight3D.new()
		lamp.light_color = Color("#ffb766")
		lamp.omni_range = 20.0
		lamp.omni_attenuation = 0.9
		add_child(lamp)
		_lamps.append(lamp)
	var near_: Array = _bulbs.duplicate()
	near_.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.normalized().distance_squared_to(way) < b.normalized().distance_squared_to(way))
	for index: int in range(_lamps.size()):
		_lamps[index].visible = night > 0.02 and index < near_.size()
		if index < near_.size():
			_lamps[index].position = near_[index]
			_lamps[index].light_energy = 6.5 * night


# ───────────────────────── 발밑 ─────────────────────────

## 그어 놓은 길이 물 위로 발을 받쳐 주는가
func carries(way: Vector3) -> bool:
	if _lines.is_empty():
		return false
	var hit := near("stones", way)
	return not hit.is_empty() and hit[0] < PATH or _on_deck(way) > -500.0


## 발밑에 그어 놓은 시내가 있으면 그 이름
func brook_at(way: Vector3) -> String:
	if _lines.is_empty() or not _in_brook(way, 0.0) or carries(way):
		return ""
	return brook_kind()


## 발이 닿는 높이. high 는 행성에 처음부터 있던 땅과 강과 다리까지 셈한 것. over 가 참이면 울타리를 넘는 몫도 넣는다
func foot(way: Vector3, flat: Vector2, high: float, over: bool = true) -> float:
	if _lines.is_empty():
		return high
	var deck := _on_deck(way)
	if deck > -500.0:
		return maxf(deck, high)
	var hit := near("stones", way)
	if not hit.is_empty() and hit[0] < PATH:
		var line: Dictionary = hit[1]
		var index := clampi(roundi(hit[2]), 0, line["water"].size() - 1)
		var top := _wet_top(way, line, index)
		if top > -500.0:
			return maxf(high, top + RAISED)
		return high + 0.24 * smoothstep(PATH, PATH - 0.8, hit[0])
	hit = near("brook", way)
	if not hit.is_empty():
		var line: Dictionary = hit[1]
		var half := _value(line["half"], hit[2])
		var level := _value(line["level"], hit[2])
		var out: float = float(hit[0]) - half
		if out < float(BANK[-1][0]):
			if out < 0.0:
				high = maxf(high, level - (0.0 if brook_kind() in Scenery.FIRM else 0.5) * smoothstep(0.0, -0.8, out))
			else:
				high = maxf(high, level + lerpf(0.3, 0.0, clampf(out / float(BANK[-1][0]), 0.0, 1.0)) - maxf(out - 1.0, 0.0) * 0.5)
	if over:
		hit = near("fence", way)
		if not hit.is_empty() and hit[0] < 1.4 and blocked(way, 1.4):
			high += (RAIL_TOP + 0.4) * (1.0 - pow(hit[0] / 1.4, 2.0))
	return high


## way 에서 room m 안에 울타리의 가로대가 있는가(문은 비어 있다)
func blocked(way: Vector3, room: float) -> bool:
	var at := way * PlanetMap.radius
	for bar: Array in bars:
		if (bar[0] as Vector3).dot(way) < 0.9962:             # 14 m 밖
			continue
		var a: Vector3 = bar[0] * PlanetMap.radius
		var b: Vector3 = bar[1] * PlanetMap.radius
		var share := clampf((at - a).dot(b - a) / maxf((b - a).length_squared(), 0.001), 0.0, 1.0)
		if at.distance_squared_to(a.lerp(b, share)) < room * room:
			return true
	return false


## 선들이 차지한 자리를 칸에 적어 두고, 지난번과 달라진 칸들을 돌려준다. 나무와 돌을 치우기 바로 앞에 한 번 부른다
func map_room() -> Dictionary:
	var stale: Dictionary = {}
	var live: Dictionary = {}
	for line: Dictionary in _lines:
		live[line["mark"]] = line
	for mark_: int in _claims.keys():
		if live.has(mark_):
			continue
		for key: Vector3i in _claims[mark_]:
			stale[key] = true
			_rooms[key] = _rooms[key].filter(func(spot: Array) -> bool: return spot[3] != mark_)
			if _rooms[key].is_empty():
				_rooms.erase(key)
		_claims.erase(mark_)
	for mark_: int in live:
		if _claims.has(mark_):
			continue
		var line: Dictionary = live[mark_]
		var mine: Dictionary = {}
		for index: int in range(0, line["ways"].size(), 3):
			if line["shut"][index] == 1:
				continue
			var way: Vector3 = line["ways"][index]
			var wide: float = {"stones": PATH, "fence": 0.4, "lights": 1.6, "brook": maxf(BROOK, line["half"][index]) + 1.6 if line.has("half") else 0.0}[line["kind"]]
			var spot: Array = [way, wide, line["kind"] in ["stones", "brook"], mark_]
			var here := room_of(way)
			for x: int in range(-1, 2):
				for y: int in range(-1, 2):
					for z: int in range(-1, 2):
						var key := Vector3i(here.x + x, here.y + y, here.z + z)
						var list: Variant = _rooms.get(key)
						if list == null:
							_rooms[key] = [spot]
						else:
							list.append(spot)
						mine[key] = true
		_claims[mark_] = mine.keys()
		stale.merge(mine)
	return stale


static func room_of(way: Vector3) -> Vector3i:
	return Vector3i((way * PlanetMap.radius / ROOM).floor())


## 비켜 주어야 할 만큼 가까이 지나가는 선이 있는가. low 는 풀포기처럼 낮은 것: 울타리와 등불 줄 밑에는 그대로 둔다
func covers(way: Vector3, room: float, low: bool = false) -> bool:
	for spot: Array in _rooms.get(room_of(way), []):
		if (spot[2] or not low) and way.distance_to(spot[0]) * PlanetMap.radius < room + float(spot[1]) + (0.2 if low else 1.0):
			return true
	return false


# ───────────────────────── 모형 ─────────────────────────

static func shape(name_: String) -> Mesh:
	if _shapes.has(name_):
		return _shapes[name_]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	match name_:
		"stone_a", "stone_b", "stone_c":
			_pebble(tool, ["stone_a", "stone_b", "stone_c"].find(name_))
		"post":
			Scenery._rod(tool, Vector3.DOWN * 0.8, Vector3.UP * 2.45, 0.27, Color.WHITE)
			Scenery._ball(tool, Vector3.UP * 2.45, 0.36, Color.WHITE)
		"gate":
			Scenery._rod(tool, Vector3.DOWN * 0.8, Vector3.UP * 4.0, 0.38, Color.WHITE)
			Scenery._ball(tool, Vector3.UP * 4.25, 0.62, Color("#ffe2a0"))
			_disc(tool, 4.0, 0.62, 0.22)
		"rail":
			Scenery._rod(tool, Vector3.ZERO, Vector3.RIGHT, 0.17, Color.WHITE)
		"wire":
			Scenery._rod(tool, Vector3.ZERO, Vector3.RIGHT, 0.055, Color.WHITE)
		"pole":
			Scenery._rod(tool, Vector3.DOWN * 0.9, Vector3.UP * POLE, 0.24, Color.WHITE)
			Scenery._ball(tool, Vector3.UP * POLE, 0.42, Color.WHITE)
			_disc(tool, 0.05, 0.62, 0.5)
		"bulb":
			Scenery._ball(tool, Vector3.DOWN * 0.42, 0.42, Color.WHITE)
			Scenery._rod(tool, Vector3.DOWN * 0.15, Vector3.UP * 0.14, 0.13, Color(0.3, 0.28, 0.33))
	tool.index()
	_shapes[name_] = tool.commit()
	return _shapes[name_]


## 납작한 둥근 받침
static func _disc(tool: SurfaceTool, at: float, wide: float, thick: float) -> void:
	Scenery._rod(tool, Vector3.UP * (at - thick * 0.5), Vector3.UP * (at + thick * 0.5), wide, Color.WHITE)
	for index: int in range(7):
		for face: Array in [[thick * 0.5, 1.0], [-thick * 0.5, -1.0]]:
			var a := Vector3(cos(TAU * index / 7.0), 0.0, sin(TAU * index / 7.0)) * wide
			var b := Vector3(cos(TAU * (index + 1) / 7.0), 0.0, sin(TAU * (index + 1) / 7.0)) * wide
			var up: Vector3 = Vector3.UP * (at + float(face[0]))
			for corner: Vector3 in ([up, up + a, up + b] if face[1] > 0.0 else [up, up + b, up + a]):
				tool.set_color(Color.WHITE)
				tool.set_normal(Vector3.UP * face[1])
				tool.add_vertex(corner)


## 모서리가 둥근 납작한 디딤돌. 저마다 조금씩 이지러졌다
static func _pebble(tool: SurfaceTool, number: int) -> void:
	const SIDES := 14
	const RINGS: Array = [[0.0, 0.26], [0.62, 0.27], [0.86, 0.22], [0.98, 0.10], [1.04, -0.10], [0.98, -0.9]]
	var spot := func(ring: int, side: int) -> Vector3:
		var turn := TAU * (side % SIDES) / SIDES
		var wide: float = 1.52 * (1.0 + 0.09 * sin(turn * 2.0 + number * 1.9) + 0.05 * sin(turn * 3.0 + number * 4.1))
		return Vector3(cos(turn) * wide * RINGS[ring][0], RINGS[ring][1], sin(turn) * wide * RINGS[ring][0])
	var normal := func(ring: int, side: int) -> Vector3:
		if ring <= 1:
			return Vector3.UP
		var turn := TAU * (side % SIDES) / SIDES
		return Vector3(cos(turn), [1.0, 1.0, 1.5, 0.5, 0.0, 0.0][ring], sin(turn)).normalized()
	for ring: int in range(RINGS.size() - 1):
		for side: int in range(SIDES):
			for corner: Array in [[ring, side], [ring + 1, side], [ring + 1, side + 1], [ring, side], [ring + 1, side + 1], [ring, side + 1]]:
				tool.set_color(Color.WHITE)
				tool.set_normal(normal.call(corner[0], corner[1]))
				tool.add_vertex(spot.call(corner[0], corner[1]))
