extends RefCounted
## 방 안의 자리 셈. 방 {"kind", "wall": [잉크, 포장지], "floor": [잉크, 포장지], "items": [{"id", "design": 도안의 번호, "at": [가로, 세로], "turn": 0~7, "on": 얹은 가구의 id 또는 0}, …]}
## 자리는 모두 STEP(0.25)씩 센 정수: 바닥과 천장의 것은 방 가운데에서 [오른쪽, 앞], 벽의 것은 [벽을 펼친 띠, 바닥에서 가운데까지의 높이],
## 가구 위에 얹은 것은 그 가구의 가운데에서 그 가구의 방향으로 잰다(가구를 옮기면 함께 간다).
## 서로 파고들지 않는다: 바닥의 것끼리, 벽의 것끼리, 벽의 것과 바닥의 높은 것, 얹은 것끼리. 깔개는 무엇과도 겹쳐도 된다.

const Say := preload("res://src/core/say.gd")
const Goods := preload("res://src/content/goods.gd")
const Rooms := preload("res://src/content/rooms.gd")
const STEP := Goods.STEP
const SLACK := 0.04                 ## 이만큼은 닿아도 겹친 것으로 보지 않는다
const LOW := 0.12                   ## 벽에 거는 것의 가장 낮은 밑변


static func design_of(designs: Array, id: Variant) -> Dictionary:
	for design: Dictionary in designs:
		if design["id"] == id:
			return design
	return {}


static func item_of(room: Dictionary, id: Variant) -> Dictionary:
	for item: Dictionary in room["items"]:
		if item["id"] == id:
			return item
	return {}


## 물건이 선 자리(방 좌표). 앞은 +Z
static func place(shell: Dictionary, room: Dictionary, designs: Array, item: Dictionary) -> Transform3D:
	var design := design_of(designs, item["design"])
	var at := Vector2(item["at"][0], item["at"][1]) * STEP
	var turn := Basis(Vector3.UP, TAU * int(item["turn"]) / Goods.TURNS)
	match Goods.place_of(design):
		"wall":
			var spot: Array = Rooms.wall_spot(shell, at.x, Goods.room_of(design).x)
			var inward: Vector2 = spot[1]
			return Transform3D(Basis(Vector3.UP, atan2(inward.x, inward.y)), Vector3(spot[0].x, at.y, spot[0].y))
		"hang":
			return Transform3D(turn, Vector3(at.x, Rooms.ceiling(shell, at), at.y))
	if int(item["on"]) != 0:
		var under := item_of(room, item["on"])
		var top: Array = Goods.top_of(design_of(designs, under["design"]))
		return place(shell, room, designs, under) * Transform3D(turn, Vector3(at.x, top[0], at.y))
	return Transform3D(turn, Vector3(at.x, 0, at.y))


## 차지하는 자리 {"foot": 바닥에 비친 네 모서리, "low", "high"}
static func body(shell: Dictionary, room: Dictionary, designs: Array, item: Dictionary) -> Dictionary:
	var design := design_of(designs, item["design"])
	var size := Goods.room_of(design)
	var here := place(shell, room, designs, item)
	var kind := Goods.place_of(design)
	var from := 0.0 if kind == "wall" else -size.y * 0.5
	var foot := PackedVector2Array()
	for corner: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(1, 1), Vector2(-1, 1)]:
		var at := here * Vector3(corner.x * size.x * 0.5, 0, from + corner.y * size.y)
		foot.append(Vector2(at.x, at.z))
	var low := here.origin.y
	if kind == "wall":
		low -= size.z * 0.5
	elif kind == "hang":
		low -= size.z
	return {"foot": foot, "low": low, "high": low + size.z}


## 두 네모가 SLACK 보다 깊이 겹치는가
static func crosses(one: PackedVector2Array, two: PackedVector2Array) -> bool:
	for shape: PackedVector2Array in [one, two]:
		for index: int in range(2):
			var way := (shape[index + 1] - shape[index]).normalized()
			var a := _span(one, way)
			var b := _span(two, way)
			if minf(a.y, b.y) - maxf(a.x, b.x) < SLACK:
				return false
	return true


static func _span(shape: PackedVector2Array, way: Vector2) -> Vector2:
	var out := Vector2(INF, -INF)
	for point: Vector2 in shape:
		out = Vector2(minf(out.x, point.dot(way)), maxf(out.y, point.dot(way)))
	return out


static func hits(one: Dictionary, two: Dictionary) -> bool:
	return minf(one["high"], two["high"]) - maxf(one["low"], two["low"]) > SLACK and crosses(one["foot"], two["foot"])


## 놓을 수 없는 까닭. 괜찮으면 빈 글. item 은 {"id", "design", "at", "turn", "on"}, 방에 이미 있는 같은 id 는 자기 자신으로 본다
static func why_not(room: Dictionary, designs: Array, item: Dictionary) -> String:
	var shell := Rooms.shell(room["kind"])
	var design := design_of(designs, item["design"])
	if design.is_empty() or not item["at"] is Array or item["at"].size() != 2 or not item["at"].all(func(value: Variant) -> bool: return typeof(value) == TYPE_INT and absi(value) < 200) \
			or typeof(item["turn"]) != TYPE_INT or item["turn"] < 0 or item["turn"] >= Goods.TURNS or typeof(item["on"]) != TYPE_INT:
		return Say.t("자리를 다시 골라 주세요.")
	var kind := Goods.place_of(design)
	var size := Goods.room_of(design)
	var others: Array = room["items"].filter(func(other: Dictionary) -> bool: return other["id"] != item["id"])
	if item["on"] != 0:
		return _why_not_on(room, designs, item, design, others)
	match kind:
		"rug":
			var spread := body(shell, room, designs, item)
			if not Array(spread["foot"]).all(func(corner: Vector2) -> bool: return Rooms.on_floor(shell, corner * (0.80 if shell["shape"] == "round" else 1.0))):
				return Say.t("방 안에 놓아 주세요.")
			return ""
		"wall":
			return _why_not_wall(shell, room, designs, item, size, others)
	var mine := body(shell, room, designs, item)
	for corner: Vector2 in mine["foot"]:
		if not Rooms.on_floor(shell, corner):
			return Say.t("방 안에 놓아 주세요.")
	if kind == "hang":
		if mine["low"] < 2.3:
			return Say.t("천장이 낮아서 머리에 부딪혀요.")
	else:
		for corner: Vector2 in mine["foot"]:
			if Rooms.ceiling(shell, corner) < size.z:
				return Say.t("천장이 낮아서 들어가지 않아요.")
		var door := Rooms.doorway(shell)
		if crosses(mine["foot"], PackedVector2Array([door.position, door.position + Vector2(door.size.x, 0), door.end, door.position + Vector2(0, door.size.y)])):
			return Say.t("드나드는 자리는 비워 두어요.")
	for other: Dictionary in others:
		if Goods.place_of(design_of(designs, other["design"])) != "rug" and hits(mine, body(shell, room, designs, other)):
			return Say.t("다른 물건과 겹쳐요.")
	return ""


static func _why_not_on(room: Dictionary, designs: Array, item: Dictionary, design: Dictionary, others: Array) -> String:
	var under := item_of(room, item["on"])
	if under.is_empty() or under["id"] == item["id"] or under["on"] != 0 or not Goods.is_small(design):
		return Say.t("그 위에는 놓을 수 없어요.")
	if room["items"].any(func(other: Dictionary) -> bool: return other["on"] == item["id"]):
		return Say.t("위에 놓인 것을 먼저 내려 주세요.")
	var top: Array = Goods.top_of(design_of(designs, under["design"]))
	if top.is_empty():
		return Say.t("그 위에는 놓을 수 없어요.")
	var mine := _foot_on(item, design)
	for corner: Vector2 in mine:
		if absf(corner.x) > top[1] + 0.13 or absf(corner.y) > top[2] + 0.13:
			return Say.t("떨어지지 않게 안쪽에 놓아 주세요.")
	for other: Dictionary in others:
		if other["on"] == under["id"] and crosses(mine, _foot_on(other, design_of(designs, other["design"]))):
			return Say.t("다른 물건과 겹쳐요.")
	return ""


static func _foot_on(item: Dictionary, design: Dictionary) -> PackedVector2Array:
	var size := Goods.room_of(design)
	var turn := -TAU * int(item["turn"]) / Goods.TURNS
	var out := PackedVector2Array()
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		out.append((corner * Vector2(size.x, size.y) * 0.5).rotated(turn) + Vector2(item["at"][0], item["at"][1]) * STEP)
	return out


static func _why_not_wall(shell: Dictionary, room: Dictionary, designs: Array, item: Dictionary, size: Vector3, others: Array) -> String:
	var along: float = item["at"][0] * STEP
	var high: float = item["at"][1] * STEP
	var from := along - size.x * 0.5
	var to := along + size.x * 0.5
	if not Rooms.strips(shell).any(func(strip: Array) -> bool: return from >= strip[0] - 0.001 and to <= strip[1] + 0.001):
		return Say.t("벽 안에 걸어 주세요.")
	if high - size.z * 0.5 < LOW or high + size.z * 0.5 > minf(Rooms.wall_top(shell, from), Rooms.wall_top(shell, to)):
		return Say.t("벽 안에 걸어 주세요.")
	var mine := body(shell, room, designs, item)
	for other: Dictionary in others:
		var design := design_of(designs, other["design"])
		if Goods.place_of(design) == "wall":
			var size_ := Goods.room_of(design)
			if absf(other["at"][0] * STEP - along) < (size.x + size_.x) * 0.5 - SLACK and absf(other["at"][1] * STEP - high) < (size.z + size_.z) * 0.5 - SLACK:
				return Say.t("다른 물건과 겹쳐요.")
		elif Goods.place_of(design) != "rug" and hits(mine, body(shell, room, designs, other)):
			return Say.t("다른 물건과 겹쳐요.")
	return ""


## 가까운 곳에서 놓을 수 있는 자리를 찾는다. 없으면 빈 배열. near 는 처음 볼 자리
static func find_place(room: Dictionary, designs: Array, item: Dictionary, near: Array, reach: int = 26) -> Array:
	var trial := item.duplicate(true)
	for ring: int in range(0, reach + 1):
		var best: Array = []
		var least := INF
		for x: int in range(-ring, ring + 1):
			for y: int in ([-ring, ring] if absi(x) != ring else range(-ring, ring + 1)):
				trial["at"] = [near[0] + x, near[1] + y]
				var far := Vector2(x, y).length()
				if far < least and why_not(room, designs, trial).is_empty():
					least = far
					best = trial["at"].duplicate()
		if not best.is_empty():
			return best
	return []


## 그 자리에 세울 때, 밑에 얹을 수 있는 가구가 있으면 [가구의 id, 그 가구에서 잰 자리]. 없으면 [0, 자리]
static func rest_on(room: Dictionary, designs: Array, design: Dictionary, spot: Vector2, own_id: int) -> Array:
	var flat := [roundi(spot.x / STEP), roundi(spot.y / STEP)]
	if not Goods.is_small(design):
		return [0, flat]
	var shell := Rooms.shell(room["kind"])
	for item: Dictionary in room["items"]:
		if item["id"] == own_id or item["on"] != 0:
			continue
		var under := design_of(designs, item["design"])
		var top: Array = Goods.top_of(under)
		if top.is_empty() or Goods.place_of(under) != "floor":
			continue
		var local := place(shell, room, designs, item).affine_inverse() * Vector3(spot.x, 0, spot.y)
		if absf(local.x) <= top[1] and absf(local.z) <= top[2]:
			return [item["id"], [roundi(local.x / STEP), roundi(local.z / STEP)]]
	return [0, flat]


## 저장된 방이 제대로 생겼는가. known 은 도안의 번호들
static func sound(room: Variant, known: Array, papers: int, most: int) -> bool:
	if not room is Dictionary or typeof(room.get("id")) != TYPE_INT or room["id"] < 0 or not Rooms.has(room.get("kind")) or not paper_sound(room.get("wall"), papers) or not paper_sound(room.get("floor"), papers) \
			or not room.get("items") is Array or room["items"].size() > most:
		return false
	var seen := {}
	for item: Variant in room["items"]:
		if not item is Dictionary or typeof(item.get("id")) != TYPE_INT or item["id"] < 1 or seen.has(item["id"]) or item.get("design") not in known or not item.get("at") is Array or item["at"].size() != 2 \
				or not item["at"].all(func(value: Variant) -> bool: return typeof(value) == TYPE_INT and absi(value) < 200) or typeof(item.get("turn")) != TYPE_INT or item["turn"] < 0 or item["turn"] >= Goods.TURNS \
				or typeof(item.get("on")) != TYPE_INT:
			return false
		seen[item["id"]] = item
	return room["items"].all(func(item: Dictionary) -> bool: return item["on"] == 0 or (item["on"] != item["id"] and seen.has(item["on"]) and seen[item["on"]]["on"] == 0))


static func paper_sound(skin: Variant, papers: int) -> bool:
	return Goods.skin_sound(skin, papers) and not Goods.is_stuff(skin[0])


## 글로 적어 둔 방(우체국, 마을의 집)을 저장과 같은 꼴로 편다. 다섯째 칸이 있으면 그 차례(1부터)의 가구 위에 얹는다. [방, 도안들]
static func furnished(plan: Dictionary) -> Array:
	var room := {"id": 1, "kind": plan["kind"], "wall": plan["wall"], "floor": plan["floor"], "items": []}
	var designs: Array = []
	for row: Array in plan["items"]:
		var design := Rooms.first_design(row)
		var known := 0
		for other: Dictionary in designs:
			if Goods.key_of(other) == Goods.key_of(design):
				known = other["id"]
		if known == 0:
			known = designs.size() + 1
			designs.append({"id": known}.merged(design))
		room["items"].append({"id": room["items"].size() + 1, "design": known, "at": row[2], "turn": row[3], "on": row[4] if row.size() > 4 else 0})
	return [room, designs]
