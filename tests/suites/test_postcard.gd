extends RefCounted
## 그림 엽서: 뭉개진 글을 되살리는 셈, 무늬 띠를 줄이고 눌러 담아도 읽는 것, 행성을 담고 푸는 것, 답장과 상.

const Mend := preload("res://src/home/mend.gd")
const Weave := preload("res://src/home/weave.gd")
const Ribbon := preload("res://src/ui/ribbon.gd")
const Postcard := preload("res://src/home/postcard.gd")
const Cards := preload("res://src/home/cards.gd")
const Stand := preload("res://src/home/stand.gd")
const Schema := preload("res://src/contracts/schema.gd")
const Session := preload("res://src/core/session.gd")
const Own := preload("res://src/content/own_world.gd")
const Things := preload("res://src/content/home_things.gd")
const Lines := preload("res://src/content/home_lines.gd")
const Ground := preload("res://src/content/home_ground.gd")
const Guests := preload("res://src/content/home_guests.gd")
const Race := preload("res://src/content/race.gd")
const Nicknames := preload("res://src/content/nicknames.gd")
const Goods := preload("res://src/content/goods.gd")
const Papers := preload("res://src/content/papers.gd")
const Rooms := preload("res://src/content/rooms.gd")
const Inside := preload("res://src/home/rooms.gd")


static func run(t: RefCounted) -> void:
	_mend(t)
	_weave(t)
	_lists(t)
	_pack(t)
	_rooms(t)
	_visit(t)
	_send_and_reply(t)
	_kept(t)
	Own.show({"home": {}, "ship": {}, "tick": 0}, 1.0)


static func _words(count: int, seed_: int) -> PackedByteArray:
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_
	var out := PackedByteArray()
	for _index: int in range(count):
		out.append(dice.randi() & 255)
	return out


static func _mend(t: RefCounted) -> void:
	t.suite("postcard — 되살리는 셈")
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	var good := 0
	for round_: int in range(12):
		var words := _words([3, 40, 150, 200][round_ % 4], round_)
		var line := words.duplicate()
		line.append_array(Mend.patch(words, 40))
		var hurt := line.duplicate()
		for _index: int in range([0, 7, 20][round_ % 3]):
			hurt[dice.randi() % hurt.size()] = dice.randi() & 255
		good += int(Mend.mend(hurt, 40) == words)
	t.eq(good, 12, "스무 바이트까지 틀려도 제자리로 돌려놓는다")
	var line := _words(100, 9)
	line.append_array(Mend.patch(line, 40))
	for index: int in range(50):
		line[index * 2] ^= 0x5A
	t.ok(Mend.mend(line, 40).is_empty(), "너무 많이 틀리면 지어내지 않고 못 읽었다고 한다")


## 메신저가 하는 일: 줄이고, 눌러 담는다
static func _send(image: Image, wide: int, quality: float) -> Image:
	var sent := image.duplicate() as Image
	if wide > 0:
		sent.resize(wide, sent.get_height() * wide / sent.get_width(), Image.INTERPOLATE_BILINEAR if wide > sent.get_width() / 2 else Image.INTERPOLATE_TRILINEAR)
	var back := Image.new()
	back.load_jpg_from_buffer(sent.save_jpg_to_buffer(quality))
	return back


static func _weave(t: RefCounted) -> void:
	t.suite("postcard — 무늬 띠")
	for count: int in [1, 90, 260, 700]:
		var words := _words(count, count)
		var image := Ribbon.image(words)
		t.eq(Weave.read(image), words, "%d바이트를 짜고 그대로 읽는다" % count)
		for way: Array in [[0, 0.9], [1080, 0.75], [960, 0.7], [800, 0.6], [720, 0.75]]:
			t.eq(Weave.read(_send(image, way[0], way[1])), words, "%d바이트: 폭 %d, 품질 %d로 보내도 읽는다" % [count, way[0], int(way[1] * 100)])
	# 엽서를 연 화면을 찍은 그림: 큰 그림 한구석에 다른 것과 함께 있다
	var words := _words(200, 3)
	var ribbon := Ribbon.image(words)
	var screen := Image.create_empty(2400, 1080, false, Image.FORMAT_RGB8)
	screen.fill(Color.BLACK)
	screen.fill_rect(Rect2i(300, 40, 1500, 700), Color(0.4, 0.6, 0.3))
	screen.blit_rect(ribbon, Rect2i(Vector2i.ZERO, ribbon.get_size()), Vector2i(333, 811))
	t.eq(Weave.read(_send(screen, 0, 0.8)), words, "화면을 찍은 그림 속에서도 찾아 읽는다")
	t.eq(Weave.read(_send(screen, 1600, 0.7)), words, "그 그림을 줄여 보내도 읽는다")
	var bare := Image.create_empty(1200, 900, false, Image.FORMAT_RGB8)
	bare.fill(Color(0.3, 0.5, 0.7))
	t.ok(Weave.read(bare).is_empty(), "무늬가 없는 그림은 엽서가 아니라고 한다")
	t.ok(Weave.read(null).is_empty(), "그림이 없어도 멈추지 않는다")
	var torn := ribbon.duplicate() as Image
	torn.fill_rect(Rect2i(200, 0, 900, 200), Color.WHITE)
	t.ok(Weave.read(torn).is_empty(), "무늬를 많이 가리면 못 읽었다고 한다")


static func _lists(t: RefCounted) -> void:
	t.suite("postcard — 번호표")
	t.ok(Things.order().all(func(kind: String) -> bool: return kind in Postcard.THINGS) and Things.DUG.keys().all(func(kind: String) -> bool: return kind in Postcard.THINGS), "놓을 수 있는 물건과 판 자리에는 모두 번호가 있다")
	t.ok(Postcard.THINGS.all(func(kind: String) -> bool: return Things.has(kind) or Things.is_dug(kind)), "번호표에 없는 물건이 적혀 있지 않다")
	t.eq([Postcard.LINES, Postcard.STARS], [Lines.order(), Own.STAR_ORDER], "선과 별의 번호")
	t.ok(Race.SINGLES.all(func(game: String) -> bool: return game in Postcard.GAMES), "푯말에 거는 놀이에는 모두 번호가 있다")
	t.ok(Guests.GUESTS.keys().all(func(place: String) -> bool: return place in Postcard.GUESTS) and Guests.GUESTS.size() == Postcard.GUESTS.size(), "손님이 오는 마을의 번호")
	t.ok(Ground.STUFF.keys().all(func(stuff: String) -> bool: return stuff in Postcard.STUFF), "재료의 번호")
	t.eq(Postcard.HEROES, Session.new().worlds.hero_ids(), "집배원의 번호")
	t.ok(Goods.KIND_LIST.all(func(kind: String) -> bool: return kind in Postcard.GOODS) and Postcard.GOODS.size() == Goods.KIND_LIST.size() and Postcard.GOODS.size() <= 32, "가구의 번호")
	t.ok(Goods.BITS.size() <= 32 and Goods.BITS_MOST < 32 and Goods.PLOT_HIGH < 16 and Goods.PLOT * 2 < 16, "조각의 번호와 자리")
	t.ok(Postcard.THINGS.size() <= 128 and Postcard.GAMES.size() <= 64 and Postcard.LINES.size() <= 8, "번호가 자리에 들어간다")


## 물건과 선과 놀이가 있는 내 행성
static func _planet() -> RefCounted:
	var session: RefCounted = Session.new()
	session.autosave_enabled = false
	session.new_game(4242)
	var state: Dictionary = session.state()
	state["hero"] = "nabi"
	state["first_letter"] = true
	state["mail"] = 4
	state["discovered"].append(Own.PLANET)
	state["ship"]["mode"] = Schema.SURFACE
	state["ship"]["body_id"] = Own.PLANET
	state["home"] = {"star": "orange", "reach": 1, "tilt": 2, "moons": 2, "words": Nicknames.make(4, 7), "name": "비밀 이름", "since": 0, "fuel_at": 0, "next": 50}
	state["home"].merge(Schema.home_blank())
	state["home"]["things"] = [{"id": 9, "kind": "playstand", "at": [-400, 300], "turn": 23}, {"id": 1, "kind": "tree", "at": [300, -4700], "turn": 0}, {"id": 2, "kind": "bell", "at": [600, 5], "turn": 12},
		{"id": 5, "kind": "pond", "at": [-900, 0], "turn": 0}, {"id": 12, "kind": "playstand", "at": [0, 700], "turn": 3}, {"id": 14, "kind": "playstand", "at": [900, 700], "turn": 3}]
	state["home"]["lines"] = [{"id": 7, "kind": "fence", "pts": [[100, 200], [150, 210], [190, 260], [120, 300]]}, {"id": 3, "kind": "brook", "pts": [[-1000, -1000], [-1118, -1002]]}]
	state["home"]["plays"] = [{"id": 9, "kind": "route", "of": "", "tier": 0, "ease": 1, "mark": 312, "spots": [1, -2, 2], "fuel": 8, "tries": 4, "wins": 1, "top": {"mark": 300, "who": "bori"}},
		{"id": 12, "kind": "game", "of": "jegi", "tier": 2, "ease": 0, "mark": 3, "spots": [], "fuel": 0, "tries": 0, "wins": 0, "top": {}},
		{"id": 14, "kind": "stars", "of": "", "tier": 0, "ease": 0, "mark": 3, "spots": [[500, 500], [-500, 500], [500, -500]], "fuel": 5, "tries": 0, "wins": 0, "top": {}}]
	state["home"]["book"] = {"sol.mars": 2, "psr1257.c": 1}
	session.router.restore(state)
	return session


static func _pack(t: RefCounted) -> void:
	t.suite("postcard — 행성을 접고 펴기")
	var session := _planet()
	t.eq(Schema.validate_state(session.state()), "", "본보기 행성이 올바르다")
	var plate := Nicknames.make(2, 3)
	var words := Postcard.pack(session.state(), 777, plate, 2, true)
	var card := Postcard.unpack(words)
	var home: Dictionary = session.state()["home"]
	t.eq([card.get("kind"), card.get("id"), card.get("hero"), card.get("plate"), card.get("seed"), card.get("season")], ["planet", 777, "nabi", plate, 4242, 2], "누가 어디에서 부쳤는지")
	if card.is_empty():
		return
	t.eq(["star", "reach", "tilt", "moons", "words"].map(func(key: String) -> Variant: return card["home"][key]), ["star", "reach", "tilt", "moons", "words"].map(func(key: String) -> Variant: return home[key]), "별과 행성")
	t.eq(card["home"]["name"], "", "직접 적은 이름은 담지 않는다")
	var sorted: Array = home["things"].duplicate()
	sorted.sort_custom(func(one: Dictionary, two: Dictionary) -> bool: return one["id"] < two["id"])
	t.eq(card["home"]["things"], sorted, "물건이 번호와 자리와 방향까지 같다")
	var near := true
	for line: Dictionary in card["home"]["lines"]:
		var real: Dictionary = home["lines"].filter(func(one: Dictionary) -> bool: return one["id"] == line["id"])[0]
		near = near and line["kind"] == real["kind"] and line["pts"].size() == real["pts"].size()
		for index: int in range(line["pts"].size()):
			near = near and absi(line["pts"][index][0] - real["pts"][index][0]) <= 1 and absi(line["pts"][index][1] - real["pts"][index][1]) <= 1
	t.ok(near and card["home"]["lines"].size() == 2, "선은 0.1 m 안에서 같다")
	t.eq(card["home"]["plays"].map(func(play: Dictionary) -> Array: return [play["id"], play["kind"], play["of"], play["tier"], play["ease"], play["mark"], play["spots"], play["fuel"]]),
		home["plays"].map(func(play: Dictionary) -> Array: return [play["id"], play["kind"], play["of"], play["tier"], play["ease"], play["mark"], play["spots"], play["fuel"]]), "놀이와 기록과 상자의 연료")
	t.eq(card["home"]["book"].keys(), ["sol.mars", "psr1257.c"], "방명록의 마을")
	t.eq(Postcard.unpack(Postcard.pack(session.state(), 777, plate, 2, false))["home"]["plays"].map(func(play: Dictionary) -> int: return play["fuel"]), [0, 0, 0], "연료를 담지 않고도 부친다")
	t.ok(words.size() < 140, "작은 행성은 짧다(%d바이트)" % words.size())
	# 가장 크게 꾸민 행성
	var big: Dictionary = session.router.snapshot()
	var dice := RandomNumberGenerator.new()
	dice.seed = 3
	for index: int in range(40 - big["home"]["things"].size()):
		big["home"]["things"].append({"id": 60 + index * 2, "kind": "flowers", "at": [dice.randi_range(-4700, 4700), dice.randi_range(-4700, 4700)], "turn": dice.randi_range(0, 23)})
	big["home"]["lines"] = []
	for index: int in range(40):
		var pts: Array = [[dice.randi_range(-3000, 3000), dice.randi_range(-3000, 3000)]]
		for _step: int in range(8):
			pts.append([pts[-1][0] + dice.randi_range(-50, 50), pts[-1][1] + dice.randi_range(-50, 50)])
		big["home"]["lines"].append({"id": 200 + index, "kind": "stones", "pts": pts})
	var full := Postcard.pack(big, 5, -1, 0, true)
	t.ok(full.size() <= Weave.LONGEST and Postcard.unpack(full).get("home", {}).get("things", []).size() == 40, "물건 마흔과 선 마흔도 한 장에 든다(%d바이트, %d줄)" % [full.size(), Weave.make(full)["rows"]])
	var through := Weave.read(_send(Ribbon.image(full), 960, 0.7))
	t.eq(through, full, "그것도 줄이고 눌러 담은 그림에서 읽는다")
	# 망가지거나 지어낸 것
	var broken := 0
	for round_: int in range(300):
		var hurt := words.duplicate()
		hurt[dice.randi() % hurt.size()] = dice.randi() & 255
		if round_ % 3 == 0:
			hurt.resize(dice.randi_range(0, hurt.size()))
		var read := Postcard.unpack(hurt)
		if read.get("kind") == "planet" and Schema.validate_state(Postcard.visit(read, session.balance)) != "":
			broken += 1
	t.eq(broken, 0, "망가진 엽서를 펴도 올바르지 않은 여행이 되지 않는다")
	t.ok(Postcard.unpack(PackedByteArray()).is_empty() and Postcard.unpack(PackedByteArray([0x20, 0, 0])).is_empty(), "빈 것과 다른 판의 것은 열지 않는다")


## 방의 모습만 남긴 것. 도안의 번호와 물건의 번호는 엽서에서 새로 매기므로 견주지 않는다
static func _look(home: Dictionary, room: Dictionary) -> Array:
	var out: Array = [room["kind"], room["wall"], room["floor"]]
	var laid: Array = room["items"].map(func(item: Dictionary) -> String:
		var under := Inside.item_of(room, item["on"])
		return "%s %s %s / %s" % [Goods.key_of(Inside.design_of(home["designs"], item["design"])), item["at"], item["turn"], "" if under.is_empty() else str(under["at"])])
	laid.sort()
	return out + laid


## 집 두 채를 꾸민 행성. 빨간 집에는 직접 지은 것이 탁자 위에 있고, 탁자를 그것보다 나중에 놓았다
static func _furnished() -> Dictionary:
	var state: Dictionary = _planet().router.snapshot()
	var home: Dictionary = state["home"]
	home["next"] = 100
	home["things"] += [{"id": 20, "kind": "house", "at": [2000, 0], "turn": 0}, {"id": 21, "kind": "igloo", "at": [-2000, 0], "turn": 0}]
	for house: Array in [[20, "house"], [21, "igloo"]]:
		var first: Dictionary = Rooms.FIRST[house[1]]
		var room := {"id": house[0], "kind": house[1], "wall": first["wall"].duplicate(), "floor": first["floor"].duplicate(), "items": []}
		for row: Array in first["items"]:
			home["designs"].append({"id": home["next"]}.merged(Rooms.first_design(row)))
			room["items"].append({"id": home["next"] + 1, "design": home["next"], "at": row[2].duplicate(), "turn": row[3], "on": 0})
			home["next"] += 2
		home["rooms"].append(room)
	var red: Dictionary = home["rooms"][0]
	red["wall"] = [23, Papers.size() - 1]
	var table: Dictionary = red["items"].filter(func(item: Dictionary) -> bool: return Inside.design_of(home["designs"], item["design"])["kind"] == "table")[0]
	home["designs"].append({"id": 90, "kind": Goods.OWN, "size": 0, "parts": [0], "skins": [], "bits": [[0, 0, 0, 0, 0, 0, 1, 3, 0], [3, -1, 4, 1, 7, 2, 0, 30, 35]]})
	red["items"].push_front({"id": 91, "design": 90, "at": [0, 0], "turn": 5, "on": table["id"]})
	return state


static func _rooms(t: RefCounted) -> void:
	t.suite("postcard — 집 안을 접고 펴기")
	var state := _furnished()
	var home: Dictionary = state["home"]
	t.eq(Schema.validate_state(state), "", "본보기 집이 올바르다")
	var words := Postcard.pack(state, 5, -1, 0, true)
	var card := Postcard.unpack(words)
	if not t.ok(card.get("home", {}).get("rooms", []).size() == 2, "방 둘이 담긴다"):
		return
	for room: Dictionary in card["home"]["rooms"]:
		t.eq(_look(card["home"], room), _look(home, home["rooms"].filter(func(one: Dictionary) -> bool: return one["id"] == room["id"])[0]), "%s 안의 벽지와 가구가 그대로다" % room["kind"])
	t.eq(Postcard.rooms_in(words), 2, "몇 채가 담겼는지 센다")
	var visited := Postcard.visit(card, _planet().balance)
	t.eq(Schema.validate_state(visited), "", "방이 있는 엽서의 행성에 내린다")
	t.ok(words.size() < 320, "방 둘까지 담아도 짧다(%d바이트)" % words.size())
	# 처음 판의 엽서: 방명록에서 끝난다
	var plain := state.duplicate(true)
	plain["home"]["rooms"] = []
	var old := Postcard.pack(plain, 5, -1, 0, true)
	t.ok(old == words.slice(0, old.size() - 1) + old.slice(old.size() - 1) and Postcard.unpack(old)["home"]["rooms"].is_empty() and Postcard.unpack(old)["home"]["designs"].is_empty(), "방이 없던 때의 엽서도 연다")
	# 다 들어가지 않으면 살림이 적은 방부터 뺀다
	var big := state.duplicate(true)
	var dice := RandomNumberGenerator.new()
	dice.seed = 8
	var red: Dictionary = big["home"]["rooms"][0]
	for index: int in range(30):
		var bits: Array = []
		for _bit: int in range(Goods.BITS_MOST):
			bits.append([dice.randi_range(0, 15), dice.randi_range(-7, 7), dice.randi_range(0, 14), dice.randi_range(-7, 7), dice.randi_range(0, 7), dice.randi_range(0, 2), dice.randi_range(0, 2), dice.randi_range(0, 23), dice.randi_range(1, 30)])
		big["home"]["designs"].append({"id": 200 + index, "kind": Goods.OWN, "size": 0, "parts": [0], "skins": [], "bits": bits})
		red["items"].append({"id": 300 + index, "design": 200 + index, "at": [-24, 14], "turn": 0, "on": 0})
	var full := Postcard.pack(big, 5, -1, 0, true)
	var left: Array = Postcard.unpack(full)["home"]["rooms"].map(func(room: Dictionary) -> int: return room["id"])
	t.ok(full.size() <= Weave.LONGEST and left.size() < 2, "넘치는 살림은 빼고 부친다(%d바이트, 남은 방 %s)" % [full.size(), left])
	# 망가진 것
	var broken := 0
	for round_: int in range(400):
		var hurt := words.duplicate()
		hurt[dice.randi_range(old.size() - 1, hurt.size() - 1)] = dice.randi() & 255
		if round_ % 4 == 0:
			hurt.resize(dice.randi_range(old.size(), hurt.size()))
		var read := Postcard.unpack(hurt)
		if read.get("kind") == "planet" and Schema.validate_state(Postcard.visit(read, _planet().balance)) != "":
			broken += 1
	t.eq(broken, 0, "망가진 방을 펴도 올바르지 않은 여행이 되지 않는다")


static func _visit(t: RefCounted) -> void:
	t.suite("postcard — 친구의 행성에 내리기")
	var session := _planet()
	for season: int in range(4):
		var card := Postcard.unpack(Postcard.pack(session.state(), 1, 0, season, true))
		var state := Postcard.visit(card, session.balance)
		t.eq([Schema.validate_state(state), Own.season_of(state["home"], state["tick"], session.balance.hours_per_tick()), state["ship"]["body_id"], state["world_seed"]], ["", season, Own.PLANET, 4242], "철 %d 의 행성에 내린다" % season)


static func _send_and_reply(t: RefCounted) -> void:
	t.suite("postcard — 부치기와 답장")
	var session := _planet()
	t.ok(session.dispatch({"type": "HOME_POST", "id": 10, "gift": false})["ok"], "연료를 담지 않고 부친다")
	t.eq(Stand.of(session.state(), 9)["fuel"], 8, "상자는 그대로다")
	t.ok(session.dispatch({"type": "HOME_POST", "id": 11, "gift": true})["ok"], "연료를 담아 부친다")
	t.eq([Stand.of(session.state(), 9)["fuel"], Stand.of(session.state(), 14)["fuel"], session.state()["home"]["sent"]], [0, 0, [10, 11]], "상자의 연료가 엽서로 나갔다")
	t.code(session.dispatch({"type": "HOME_POST", "id": -4, "gift": true}), "INVALID_TARGET", "엉뚱한 번호는 거절한다")
	var plate := Nicknames.make(1, 1)
	var reply := Postcard.unpack(Postcard.pack_reply(11, 99, "bori", plate, [[9, 280], [12, 2], [77, 3]], "quartz"))
	t.eq(reply, {"kind": "reply", "id": 99, "hero": "bori", "plate": plate, "to": 11, "stuff": "quartz", "marks": [[9, 280], [12, 2], [77, 3]]}, "답장을 접고 편다")
	var command := {"type": "HOME_REPLY", "to": 11, "id": 99, "who": "bori", "plate": plate, "stuff": "quartz", "marks": reply["marks"]}
	var tries: int = Stand.of(session.state(), 9)["tries"]
	t.ok(session.dispatch(command)["ok"], "답장을 받는다")
	var play := Stand.of(session.state(), 9)
	t.eq([play["tries"], play["top"], session.state()["home"]["stock"].get("quartz"), session.state()["home"]["friends"].size()], [tries + 1, {"mark": 280, "who": "#%d" % plate}, 2, 1], "기록과 재료와 방명록에 남는다")
	t.eq(Schema.validate_state(session.state()), "", "그래도 올바른 저장이다")
	t.code(session.dispatch(command), "ALREADY", "같은 답장은 한 번만 받는다")
	t.code(session.dispatch(command.merged({"to": 5555, "id": 100}, true)), "INVALID_TARGET", "내가 부치지 않은 엽서의 답장은 받지 않는다")
	t.code(session.dispatch(command.merged({"id": 100, "stuff": "gold"}, true)), "INVALID_TARGET", "모르는 재료는 받지 않는다")
	for index: int in range(70):
		session.dispatch({"type": "HOME_POST", "id": 1000 + index, "gift": false})
	t.eq([session.state()["home"]["sent"].size(), session.state()["home"]["sent"][-1]], [Schema.CARDS, 1069], "부친 엽서는 마지막 예순넷을 기억한다")


static func _kept(t: RefCounted) -> void:
	t.suite("postcard — 받은 엽서 모으기")
	var was := Cards.path
	Cards.use("user://test_postcards.cfg")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Cards.path))
	Cards.use(Cards.path)
	var session := _planet()
	for id: int in range(1, 28):
		Cards.add(id, Postcard.pack(session.state(), id, 0, 0, true), 1000 + id)
	t.eq([Cards.all().size(), Cards.all()[0]["id"]], [Cards.MOST, 27], "스물네 장까지, 새로 받은 것부터")
	Cards.add(20, Postcard.pack(session.state(), 20, 0, 0, true), 5000)
	t.eq([Cards.all()[0]["id"], Cards.all().size()], [20, Cards.MOST], "또 열면 앞으로 온다")
	var play: Dictionary = Postcard.unpack(Cards.of(20)["words"])["home"]["plays"][0]
	t.eq([Cards.played(20, play, 9999), Cards.played(20, play, 200), Cards.played(20, play, 150)], [0, 8, 0], "상은 엽서마다 한 번만 받는다")
	var reply: int = Cards.of(20)["reply"]
	Cards.use(Cards.path)
	t.eq([Cards.of(20)["marks"], Cards.of(20)["won"], Cards.of(20)["reply"]], [{9: 150}, [9], reply], "껐다 켜도 남고, 답장의 번호도 그대로다")
	var other: Dictionary = Postcard.unpack(Cards.of(21)["words"])["home"]["plays"][0]
	Cards.mine(21)
	Cards.use(Cards.path)
	t.eq([Cards.is_mine(21), Cards.is_mine(20), Cards.played(21, other, 1)], [true, false, 0], "내가 부친 엽서로는 상을 받지 않는다")
	var answer := Postcard.pack_reply(20, 777, "haru", -1, [[9, 150]], "clay")
	Cards.hold_reply(answer)
	Cards.hold_reply(answer)
	Cards.use(Cards.path)
	t.eq(Cards.replies(), [answer], "답장은 껐다 켜도 기다리고, 두 번 열어도 하나다")
	Cards.drop_reply(answer)
	Cards.use(Cards.path)
	t.eq(Cards.replies(), [], "여행에 적은 답장은 치운다")
	Cards.drop(20)
	Cards.use(Cards.path)
	t.ok(Cards.of(20).is_empty(), "치운 엽서는 없다")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Cards.path))
	Cards.use(was)
