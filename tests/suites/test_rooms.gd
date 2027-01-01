extends RefCounted
## 집 안 꾸미기: 도안이 제대로 생겼는지, 서로 파고들지 않는 자리 셈, 만들고 놓고 옮기고 치우는 명령, 벽지와 포장지, 저장, 빚은 모형.

const Schema := preload("res://src/contracts/schema.gd")
const Indoors := preload("res://src/home/indoors.gd")
const Goods := preload("res://src/content/goods.gd")
const Papers := preload("res://src/content/papers.gd")
const Rooms := preload("res://src/content/rooms.gd")
const Inside := preload("res://src/home/rooms.gd")
const Maker := preload("res://scenes/inside/goods_maker.gd")
const Skins := preload("res://scenes/inside/skins.gd")
const HomeTest := preload("res://tests/suites/test_home.gd")
const Inns := preload("res://src/content/inns.gd")
const PostRoom := preload("res://src/content/post_room.gd")
const Props := preload("res://scenes/inside/props.gd")
const Own := preload("res://src/content/own_world.gd")
const BenchSheet := preload("res://scenes/inside/bench_sheet.gd")


static func run(t: RefCounted) -> void:
	_lists(t)
	_shells(t)
	_places(t)
	_halls(t)
	_opening(t)
	_making(t)
	_placing(t)
	_papering(t)
	_saving(t)
	_models(t)


## 집을 하나 놓고 문을 연 여행. [여행, 집의 id]
static func _housed(kind: String = "house") -> Array:
	var session: RefCounted = HomeTest._landed()
	var state: Dictionary = session.state()
	state["home"]["things"].append({"id": state["home"]["next"], "kind": kind, "at": [900, 0], "turn": 0})
	state["home"]["next"] += 1
	session.router.restore(state)
	var id: int = session.state()["home"]["things"][-1]["id"]
	return [session, id]


static func _lists(t: RefCounted) -> void:
	t.eq([Goods.PAINTS.size(), Goods.STUFF.size(), Goods.STUFF_INKS.size()], [24, 7, 7], "잉크 스물네 가지와 땅에서 판 재료 일곱 가지")
	t.ok(Goods.inks() <= 32 and Papers.size() <= 64, "번호가 엽서에 담는 칸을 넘지 않는다")
	for kind: String in Goods.GOODS:
		t.ok(Goods.sound(Goods.fresh(kind), Papers.size()), "%s의 첫 모양이 제대로 생겼다" % kind)
		for part: Array in Goods.of(kind)["parts"]:
			t.ok(part[1].size() <= 8, "%s의 모양은 여덟 가지까지(엽서의 칸)" % kind)
	t.ok(Goods.KIND_LIST.all(Goods.has) and Goods.KIND_LIST.size() == Goods.GOODS.size() + 1, "종류의 차례에 빠진 것이 없다")
	var bad := Goods.fresh("chair")
	bad["parts"][0] = 9
	t.ok(not Goods.sound(bad, Papers.size()) and not Goods.sound({"kind": "own", "size": 1, "parts": [0], "skins": [], "bits": []}, Papers.size()) and not Goods.sound({"kind": "throne"}, Papers.size()), "모르는 모양과 빈 조각은 받지 않는다")
	var places: Array = []
	for number: int in range(Papers.BASIC, Papers.size()):
		places.append(Papers.place_of(number))
		t.ok(ResourceLoader.exists(Papers.path(number)) and Papers.of_place(places[-1]) == number, "%s의 무늬 그림이 있다" % places[-1])
	t.eq(places.size(), 25, "마을마다 포장지 하나")
	t.eq(Goods.cost({"kind": "chair", "size": 1, "parts": [0, 0, 0], "skins": [[24, 0], [24, 0], [3, 0]]}), {"clay": 1}, "특별한 칠은 가짓수마다 재료 하나")


static func _shells(t: RefCounted) -> void:
	var box := Rooms.shell("house")
	t.ok(Rooms.on_floor(box, Vector2(6.5, 4.5)) and not Rooms.on_floor(box, Vector2(6.8, 0)), "네모난 방의 안과 밖")
	t.eq(Rooms.wall_spot(box, 0.0), [Vector2(0, -4.5), Vector2.DOWN], "뒷벽 가운데")
	t.eq(Rooms.wall_spot(box, -6.5 - 4.5)[1], Vector2.RIGHT, "왼쪽 벽은 오른쪽을 본다")
	var round_ := Rooms.shell("igloo")
	t.ok(Rooms.wall_spot(round_, 3.0, 2.0)[0].length() < 5.25 and is_equal_approx(Rooms.wall_spot(round_, 3.0)[0].length(), 5.25), "둥근 벽에 넓은 것을 걸면 그만큼 앞으로 나온다")
	t.ok(Rooms.ceiling(round_, Vector2.ZERO) > Rooms.ceiling(round_, Vector2(5, 0)) and Rooms.ceiling(Rooms.shell("tent"), Vector2(5, 0)) < 1.5, "천장이 가장자리로 갈수록 낮아진다")
	for kind: String in Rooms.SHELLS:
		var room := {"id": 1, "kind": kind, "wall": Rooms.FIRST[kind]["wall"], "floor": Rooms.FIRST[kind]["floor"], "items": []}
		var designs: Array = []
		for row: Array in Rooms.FIRST[kind]["items"]:
			designs.append({"id": designs.size() + 1}.merged(Rooms.first_design(row)))
			var item := {"id": designs.size(), "design": designs.size(), "at": row[2], "turn": row[3], "on": 0}
			t.eq(Inside.why_not(room, designs, item), "", "%s의 첫 가구 %s 이(가) 제자리에 놓인다" % [kind, row[0]])
			room["items"].append(item)


## 겹침: 바닥끼리, 벽과 높은 가구, 탁자 위
static func _places(t: RefCounted) -> void:
	var designs: Array = [{"id": 1}.merged(Goods.fresh("table")), {"id": 2}.merged(Goods.fresh("small")), {"id": 3}.merged(Goods.fresh("shelf")), {"id": 4}.merged(Goods.fresh("frame")), {"id": 5}.merged(Goods.fresh("rug")), {"id": 6}.merged(Goods.fresh("mobile"))]
	var room := {"id": 1, "kind": "house", "wall": [0, 0], "floor": [0, 0], "items": [{"id": 1, "design": 1, "at": [0, 0], "turn": 0, "on": 0}]}
	var why := func(design: int, at: Array, turn: int = 0, on: int = 0, id: int = 9) -> bool:
		return Inside.why_not(room, designs, {"id": id, "design": design, "at": at, "turn": turn, "on": on}).is_empty()
	t.ok(not why.call(1, [6, 0]) and why.call(1, [10, 0]), "탁자끼리 겹치지 않는다")
	t.ok(not why.call(1, [9, 0], 1) and why.call(1, [9, 0], 2), "비스듬히 돌리면 튀어나온 모서리까지 잰다")
	t.ok(why.call(5, [0, 0]), "깔개는 탁자 밑에 깔린다")
	t.ok(not why.call(2, [0, 0]) and why.call(2, [0, 0], 0, 1), "찻잔은 탁자 속이 아니라 위에 놓인다")
	t.ok(not why.call(2, [6, 0], 0, 1), "탁자 끝에 걸치지 않는다")
	t.ok(not why.call(1, [0, 15]), "드나드는 자리는 비워 둔다")
	t.ok(not why.call(1, [24, 0]) and not why.call(3, [0, -17]) and why.call(3, [0, -16]), "벽을 뚫고 나가지 않는다")
	t.ok(why.call(4, [0, 10]) and not why.call(4, [25, 10]) and not why.call(4, [0, 1]), "액자는 벽 하나 안에, 바닥에 닿지 않게")
	room["items"].append({"id": 2, "design": 3, "at": [0, -16], "turn": 0, "on": 0})
	t.ok(not why.call(4, [0, 10]) and why.call(4, [0, 17]) and why.call(4, [10, 10]), "액자는 책장 뒤에 숨거나 파고들지 않는다")
	t.ok(why.call(6, [0, 0]) and Inside.why_not({"id": 1, "kind": "igloo", "items": []}, designs, {"id": 1, "design": 3, "at": [0, -19], "turn": 0, "on": 0}) != "", "모빌은 천장에. 이글루 가장자리에는 높은 책장이 들어가지 않는다")
	room["items"].append({"id": 3, "design": 2, "at": [2, 1], "turn": 0, "on": 1})
	t.eq(Inside.rest_on(room, designs, designs[1], Vector2(-0.5, 0.2), 9), [1, [-2, 1]], "탁자 위를 가리키면 탁자에서 잰 자리가 된다")
	var there := Inside.place(Rooms.shell("house"), room, designs, room["items"][2]).origin
	t.ok(there.is_equal_approx(Vector3(0.5, 1.12, 0.25)), "얹은 것은 상판 높이에 선다")
	t.ok(not Inside.find_place(room, designs, {"id": 9, "design": 1, "at": [0, 0], "turn": 0, "on": 0}, [0, 0]).is_empty(), "빈자리를 스스로 찾는다")
	# 조각 작품: 넓은 판 위에는 얹을 수 있다
	var own := {"id": 7, "kind": "own", "size": 1, "parts": [0], "skins": [], "bits": [[0, 0, 0, 0, 0, 0, 1, 3, 0], [1, 0, 4, 0, 0, 0, 1, 5, 0]]}
	t.ok(Goods.sound(own, Papers.size()) and Goods.top_of(own)[0] > 1.2, "조각을 쌓은 받침에도 물건을 얹는다")
	t.eq(Goods.room_of(own), Vector3(1.5, 1.0, 1.25), "조각 작품의 크기는 조각들이 정한다")


## 글로 적어 둔 방: 놓은 것끼리도, 우체국에만 있는 것과도 파고들지 않는다
static func _halls(t: RefCounted) -> void:
	_check_plan(t, "우체국", PostRoom.ROOM)
	var shell := Rooms.shell("hall")
	for row: Array in PostRoom.SPOTS:
		t.ok(Rooms.on_floor(shell, Vector2(row[1], row[2]), 0.42), "우체국의 %s 앞에 설 수 있다" % row[0])
	for place: String in Inns.INNS:
		_check_inn(t, place, Inns.of(place))


## 마을의 집 한 채: 가구, 주인이 선 자리, 천장에 붙은 가구, 이야기가 있는 물건, 두루마리
static func _check_inn(t: RefCounted, place: String, plan: Dictionary) -> void:
	_check_plan(t, place, plan)
	var shell := Rooms.shell(plan["kind"])
	var made := Inside.furnished(plan)
	var room: Dictionary = made[0]
	var host := Vector2(plan["host"][0], plan["host"][1])
	t.ok(Rooms.on_floor(shell, host, 0.42), "%s: 주인이 방 안에 서 있다" % place)
	t.ok(int(plan["thing"][0]) >= 1 and int(plan["thing"][0]) <= room["items"].size(), "%s: 이야기가 있는 물건이 있다" % place)
	var roll := Vector2(plan["roll"][0], plan["roll"][1])
	t.ok(Rooms.on_floor(shell, roll, 0.42), "%s: 두루마리 밑에 설 수 있다" % place)
	for item: Dictionary in room["items"]:
		var design := Inside.design_of(made[1], item["design"])
		if item["on"] != 0 or Goods.place_of(design) != "floor":
			continue
		var foot: PackedVector2Array = Inside.body(shell, room, made[1], item)["foot"]
		t.ok(not Inside.crosses(foot, _square(host, 0.45)), "%s: 주인이 %s 속에 서 있지 않다" % [place, design["kind"]])
		if Goods.seat_of(design) <= 0.0 or Goods.is_bed(design) or not Goods.is_small(design):
			t.ok(not Inside.crosses(foot, _square(roll, 0.45)), "%s: 두루마리 밑을 %s 이(가) 막지 않는다" % [place, design["kind"]])
	if plan.has("loft"):
		var loft: Dictionary = plan["loft"]
		var area := Rect2(loft["area"][0], loft["area"][1], loft["area"][2], loft["area"][3])
		t.ok(Rooms.on_floor(shell, area.position) and Rooms.on_floor(shell, area.end), "%s: 다락이 벽을 뚫지 않는다" % place)
		t.ok(float(loft["high"]) + 2.2 < float(shell["high"]) and float(loft["high"]) > 2.3, "%s: 다락의 위와 아래에 설 수 있다" % place)
		for row: Array in loft["items"]:
			t.ok(Goods.sound(Rooms.first_design(row), Papers.size()), "%s: 다락의 %s 이(가) 제대로 생겼다" % [place, row[0]])
			t.ok(area.grow(-0.3).has_point(Vector2(row[2][0], row[2][1]) * 0.25), "%s: 다락의 %s 이(가) 다락 위에 있다" % [place, row[0]])
	for row: Array in plan.get("up", []):
		t.ok(Goods.sound(Rooms.first_design(row), Papers.size()), "%s: 천장의 %s 이(가) 제대로 생겼다" % [place, row[0]])


static func _square(at: Vector2, half: float) -> PackedVector2Array:
	return PackedVector2Array([at + Vector2(-half, -half), at + Vector2(half, -half), at + Vector2(half, half), at + Vector2(-half, half)])


static func _check_plan(t: RefCounted, name: String, plan: Dictionary) -> void:
	var made := Inside.furnished(plan)
	var shell := Rooms.shell(plan["kind"])
	var room: Dictionary = made[0]
	var stands: Array = []
	for row: Array in plan.get("props", []):
		if not Props.FEET.has(row[0]):
			continue
		var foot: Array = Props.FEET[row[0]]
		var spot := Transform3D(Basis(Vector3.UP, deg_to_rad(row[3])), Vector3(row[1], 0, row[2]))
		var shape := PackedVector2Array()
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var at := spot * Vector3(corner.x * foot[0] * 0.5, 0, corner.y * foot[1] * 0.5)
			shape.append(Vector2(at.x, at.z))
			t.ok(Rooms.on_floor(shell, shape[-1]), "%s: %s 이(가) 벽을 뚫지 않는다" % [name, row[0]])
		for other: Array in stands:
			t.ok(not Inside.crosses(shape, other[1]), "%s: %s 과(와) %s 이(가) 겹치지 않는다" % [name, row[0], other[0]])
		stands.append([row[0], shape])
	for design: Dictionary in made[1]:
		t.ok(Goods.sound(design, Papers.size()), "%s: %s 이(가) 제대로 생겼다" % [name, design["kind"]])
	for item: Dictionary in room["items"]:
		var design := Inside.design_of(made[1], item["design"])
		t.eq(Inside.why_not(room, made[1], item), "", "%s: %s 이(가) 제자리에 놓인다" % [name, design["kind"]])
		if Goods.place_of(design) != "floor" or item["on"] != 0:
			continue
		for other: Array in stands:
			t.ok(not Inside.crosses(Inside.body(shell, room, made[1], item)["foot"], other[1]), "%s: %s 과(와) %s 이(가) 겹치지 않는다" % [name, design["kind"], other[0]])


static func _opening(t: RefCounted) -> void:
	for kind: String in Rooms.SHELLS:
		var got := _housed(kind)
		var session: RefCounted = got[0]
		t.ok(session.dispatch({"type": "HOME_OPEN", "id": got[1]})["ok"], "%s에 들어가 본다" % kind)
		var home: Dictionary = session.state()["home"]
		t.eq([home["rooms"].size(), home["rooms"][0]["items"].size()], [1, Rooms.FIRST[kind]["items"].size()], "%s에 첫 가구가 모두 놓여 있다" % kind)
		t.eq(session.dispatch({"type": "HOME_OPEN", "id": got[1]})["code"], "ALREADY", "두 번 열지 않는다")
	var other := _housed("kiln")
	t.eq(other[0].dispatch({"type": "HOME_OPEN", "id": other[1]})["code"], "INVALID_TARGET", "가마에는 들어갈 수 없다")
	# 집을 넣었다가 다시 놓으면 방이 돌아온다
	var got := _housed()
	var session: RefCounted = got[0]
	session.dispatch({"type": "HOME_OPEN", "id": got[1]})
	var many: int = session.state()["home"]["rooms"][0]["items"].size()
	session.dispatch({"type": "HOME_TAKE", "id": got[1]})
	t.eq(session.state()["home"]["rooms"][0]["id"], 0, "집을 넣어도 방은 남아 있다")
	t.ok(HomeTest._put(session, "house", [900, 0])["ok"], "집을 다시 놓는다")
	var home: Dictionary = session.state()["home"]
	t.eq([home["rooms"].size(), home["rooms"][0]["id"], home["rooms"][0]["items"].size()], [1, home["things"][-1]["id"], many], "꾸민 방이 그대로 돌아온다")


static func _making(t: RefCounted) -> void:
	var got := _housed()
	var session: RefCounted = got[0]
	session.dispatch({"type": "HOME_OPEN", "id": got[1]})
	var sofa := Goods.fresh("sofa")
	var before: int = session.state()["home"]["designs"].size()
	t.ok(not BenchSheet.knows_own(session.state()), "처음부터 놓여 있던 가구만으로는 조각 쌓기가 나오지 않는다")
	t.ok(session.dispatch({"type": "HOME_DESIGN", "design": sofa})["ok"], "소파를 만든다")
	t.ok(BenchSheet.knows_own(session.state()), "가구를 하나 만들고 나면 조각 쌓기가 나온다")
	t.eq(session.dispatch({"type": "HOME_DESIGN", "design": sofa})["code"], "ALREADY", "똑같은 것은 다시 만들지 않는다")
	sofa["skins"][0] = [13, Papers.of_place("sol.mars")]
	t.eq(session.dispatch({"type": "HOME_DESIGN", "design": sofa})["code"], "LOCKED", "얻지 못한 포장지는 쓸 수 없다")
	sofa["skins"][0] = [24, 0]
	t.eq(session.dispatch({"type": "HOME_DESIGN", "design": sofa})["code"], "NO_STUFF", "흙이 없으면 흙칠을 할 수 없다")
	var state: Dictionary = session.state()
	state["home"]["stock"]["clay"] = 2
	session.router.restore(state)
	t.ok(session.dispatch({"type": "HOME_DESIGN", "design": sofa})["ok"] and session.state()["home"]["stock"]["clay"] == 1, "흙칠은 흙 하나를 쓴다")
	var home: Dictionary = session.state()["home"]
	t.eq(home["designs"].size(), before + 2, "도안 두 가지가 늘었다")
	t.ok(session.dispatch({"type": "HOME_UNMAKE", "id": home["designs"][-1]["id"]})["ok"] and session.state()["home"]["stock"]["clay"] == 2, "버리면 흙이 돌아온다")
	# 놓인 의자를 그 자리에서 고친다
	home = session.state()["home"]
	var room: Dictionary = home["rooms"][0]
	var chair: Dictionary = Inside.design_of(home["designs"], room["items"][2]["design"])
	t.eq(chair["kind"], "chair", "셋째는 의자")
	var new_chair := chair.duplicate(true)
	new_chair.erase("id")
	new_chair["parts"][0] = 4
	t.ok(session.dispatch({"type": "HOME_DESIGN", "design": new_chair, "room": got[1], "item": room["items"][2]["id"]})["ok"], "의자 하나를 하트 등받이로 고친다")
	home = session.state()["home"]
	t.eq([Inside.design_of(home["designs"], home["rooms"][0]["items"][2]["design"])["parts"][0], Inside.design_of(home["designs"], home["rooms"][0]["items"][3]["design"])["parts"][0]], [4, chair["parts"][0]], "고른 의자만 바뀐다")
	var count: int = home["designs"].size()
	new_chair["parts"][0] = 5
	session.dispatch({"type": "HOME_DESIGN", "design": new_chair, "room": got[1], "item": room["items"][2]["id"]})
	t.eq(session.state()["home"]["designs"].size(), count, "아무 데도 남지 않은 옛 도안은 저절로 버려진다")
	var bed := Goods.fresh("bed")
	bed["size"] = 2
	t.eq(session.dispatch({"type": "HOME_DESIGN", "design": bed, "room": got[1], "item": room["items"][2]["id"]})["code"], "BLOCKED", "그 자리에 들어가지 않는 것으로는 고칠 수 없다")
	t.eq(session.state()["home"]["designs"].size(), count, "막히면 도안도 늘지 않는다")
	# 재료로 칠한 것을 고칠 때는 그것에 든 재료를 다시 쓴다
	var target := {"room": got[1], "item": room["items"][2]["id"]}
	new_chair["skins"][1] = [Goods.PAINTS.size(), 0]
	session.dispatch({"type": "HOME_DESIGN", "design": new_chair}.merged(target))
	session.state()["home"]["stock"] = {}
	new_chair["parts"][0] = 6
	t.eq([Indoors.lacks(session.state(), new_chair), Indoors.lacks(session.state(), new_chair, target)], [[Goods.STUFF[0]], []], "새로 만들 재료는 없어도 고칠 재료는 있다")
	t.ok(session.dispatch({"type": "HOME_DESIGN", "design": new_chair}.merged(target))["ok"] and int(session.state()["home"]["stock"].get(Goods.STUFF[0], 0)) == 0, "고치면 돌아온 재료를 다시 쓴다")


static func _placing(t: RefCounted) -> void:
	var got := _housed()
	var session: RefCounted = got[0]
	var id: int = got[1]
	session.dispatch({"type": "HOME_OPEN", "id": id})
	session.dispatch({"type": "HOME_DESIGN", "design": Goods.fresh("small")})
	var home: Dictionary = session.state()["home"]
	var cup: int = home["designs"][-1]["id"]
	var table: int = home["rooms"][0]["items"][1]["id"]
	t.ok(session.dispatch({"type": "HOME_SET", "room": id, "design": cup, "at": [1, 1], "turn": 0, "on": table})["ok"], "탁자 위에 찻잔을 놓는다")
	var cup_item: int = session.state()["home"]["rooms"][0]["items"][-1]["id"]
	t.eq(session.dispatch({"type": "HOME_SET", "room": id, "design": cup, "at": [1, 1], "turn": 0, "on": table})["code"], "BLOCKED", "같은 자리에 둘은 안 된다")
	t.ok(session.dispatch({"type": "HOME_SHIFT", "room": id, "id": table, "at": [2, 0], "turn": 0, "on": 0})["ok"], "탁자를 조금 옮긴다")
	t.eq(Inside.item_of(session.state()["home"]["rooms"][0], cup_item)["at"], [1, 1], "찻잔은 탁자를 따라간다")
	t.eq(session.dispatch({"type": "HOME_SHIFT", "room": id, "id": table, "at": [60, 0], "turn": 0, "on": 0})["code"], "BLOCKED", "방 밖으로는 옮기지 못한다")
	t.ok(session.dispatch({"type": "HOME_CLEAR", "room": id, "id": table})["ok"], "탁자를 치운다")
	t.ok(Inside.item_of(session.state()["home"]["rooms"][0], cup_item).is_empty(), "얹혀 있던 찻잔도 함께 치워진다")
	var most: int = session.balance.home()["items_most"]
	var rug: int = 0
	for design: Dictionary in session.state()["home"]["designs"]:
		if design["kind"] == "rug":
			rug = design["id"]
	for _index: int in range(most):
		session.dispatch({"type": "HOME_SET", "room": id, "design": rug, "at": [0, 0], "turn": 0, "on": 0})
	t.eq([session.state()["home"]["rooms"][0]["items"].size(), session.dispatch({"type": "HOME_SET", "room": id, "design": rug, "at": [0, 0], "turn": 0, "on": 0})["code"]], [most, "FULL"], "방 하나에 놓는 수에는 끝이 있다")


static func _papering(t: RefCounted) -> void:
	var got := _housed()
	var session: RefCounted = got[0]
	session.dispatch({"type": "HOME_OPEN", "id": got[1]})
	t.ok(session.dispatch({"type": "HOME_PAPER", "room": got[1], "side": "wall", "skin": [12, 4]})["ok"], "벽지를 바른다")
	t.eq(session.state()["home"]["rooms"][0]["wall"], [12, 4], "별무늬 벽")
	var mars := Papers.of_place("sol.mars")
	t.eq(session.dispatch({"type": "HOME_PAPER", "room": got[1], "side": "floor", "skin": [6, mars]})["code"], "LOCKED", "화성의 무늬는 화성에서 얻어야 한다")
	t.eq(session.dispatch({"type": "PAPER_GET", "place": "sol.mars"})["code"], "INVALID_MODE", "그곳에 내려 있어야 얻는다")
	t.eq(session.dispatch({"type": "PAPER_GET", "place": Own.PLANET})["code"], "INVALID_TARGET", "내 행성에는 포장지가 없다")
	var state: Dictionary = session.state()
	state["ship"].merge({"body_id": "sol.mars", "mode": "SURFACE"}, true)
	session.router.restore(state)
	t.ok(session.dispatch({"type": "PAPER_GET", "place": "sol.mars"})["ok"], "화성에서 모래 언덕 무늬를 얻는다")
	t.eq(session.dispatch({"type": "PAPER_GET", "place": "sol.mars"})["code"], "ALREADY", "한 번만 얻는다")
	t.ok(mars in Papers.owned(session.state()), "가진 포장지에 들어 있다")
	state = session.state()
	state["ship"].merge({"body_id": Own.PLANET, "mode": "SURFACE"}, true)
	session.router.restore(state)
	t.ok(session.dispatch({"type": "HOME_PAPER", "room": got[1], "side": "floor", "skin": [6, mars]})["ok"], "이제 바닥에 바를 수 있다")


static func _saving(t: RefCounted) -> void:
	var got := _housed()
	got[0].dispatch({"type": "HOME_OPEN", "id": got[1]})
	var state: Dictionary = got[0].state()
	t.eq(Schema.validate_state(state), "", "꾸민 집이 담긴 저장은 바르다")
	var old := state.duplicate(true)
	old.erase("papers")
	old["home"].erase("designs")
	old["home"].erase("rooms")
	Schema.normalize(old)
	t.eq([Schema.validate_state(old), old["papers"], old["home"]["rooms"]], ["", [], []], "집 안이 생기기 전의 저장도 읽는다")
	for change: Callable in [func(home: Dictionary) -> void: home["designs"][0]["parts"] = [99], func(home: Dictionary) -> void: home["rooms"][0]["items"][0]["design"] = 999,
			func(home: Dictionary) -> void: home["rooms"][0]["kind"] = "cave", func(home: Dictionary) -> void: home["rooms"][0]["items"][0]["on"] = 12345, func(home: Dictionary) -> void: home["rooms"][0]["wall"] = [0, 999]]:
		var broken := state.duplicate(true)
		change.call(broken["home"])
		t.ok(not Schema.validate_state(broken).is_empty(), "망가진 집 안은 받지 않는다")


## 빚은 모형이 규칙이 아는 크기 안에 드는가. 넘치면 겹침을 잘못 재게 된다
static func _models(t: RefCounted) -> void:
	for kind: String in Goods.GOODS:
		var parts: Array = Goods.of(kind)["parts"]
		for part: int in range(parts.size()):
			for option: int in range(parts[part][1].size()):
				var design := Goods.fresh(kind)
				design["parts"][part] = option
				var box: AABB = Maker.mesh(design).get_aabb()
				var size := Goods.room_of(design)
				var over := maxf(maxf(box.end.x, -box.position.x) - size.x * 0.5, 0.0)
				var tall := box.end.y - size.z
				match Goods.place_of(design):
					"wall":
						over = maxf(over, box.end.z - size.y)
						tall = maxf(box.end.y, -box.position.y) - size.z * 0.5
					"hang":
						over = maxf(over, maxf(box.end.z, -box.position.z) - size.y * 0.5)
						tall = -box.position.y - size.z
					_:
						over = maxf(over, maxf(box.end.z, -box.position.z) - size.y * 0.5)
				t.ok(over < 0.10 and tall < 0.10 and (Goods.place_of(design) in ["wall", "hang"] or box.position.y > -0.03), "%s(%s=%s)이 제 크기 안에 든다: 옆 %.2f 위 %.2f" % [kind, parts[part][0], parts[part][1][option], over, tall])
	for index: int in range(Goods.BITS.size()):
		for lying: int in range(3):
			for turn: int in [0, 1, 2]:
				var bit: Array = [index, 0, 0, 0, turn, lying, 1, 3, 0]
				var box: AABB = Maker.mesh({"kind": "own", "size": 1, "parts": [0], "skins": [], "bits": [bit]}).get_aabb()
				t.ok(Goods.bit_box(bit).grow(0.03).encloses(box), "조각 %s(%d, %d)이 제 칸 안에 든다" % [Goods.BITS[index], turn, lying])
