extends RefCounted
## 진짜 외계행성에 지은 마을: 자료의 모든 행성에 이름·글·땅·놀이가 있고, 우체통이 서면 연료와 편지가 온다.

const Schema := preload("res://src/contracts/schema.gd")
const Terrain := preload("res://src/colony/terrain_generator.gd")
const Exo := preload("res://src/catalog/exo_catalog.gd")
const ExoWorlds := preload("res://src/content/exo_worlds.gd")
const ExoLooks := preload("res://scenes/surface/exo_looks.gd")
const Games := preload("res://scenes/games/registry.gd")
const PlaceSheet := preload("res://scenes/ui/place_sheet.gd")


static func run(t: RefCounted) -> void:
	_everyone(t)
	_book(t)
	_ground(t)
	_mailbox(t)


static func _everyone(t: RefCounted) -> void:
	t.suite("exo — 외계행성 모두")
	var game: RefCounted = t.session()
	var ids: Array = Exo.ids()
	t.eq(Exo.count(), 6460, "거리를 아는 외계행성의 수")
	t.eq(ids.size(), 6457, "손으로 만든 세 곳을 빼고 모두 마을이 있다")
	var stiff := RegEx.create_from_string("습니다|입니다|을\\(를\\)|이\\(가\\)|은\\(는\\)|%|null|nan|\\binf\\b|  ")
	var wrong := {"body": [], "world": [], "text": [], "game": [], "look": [], "fare": [], "name": []}
	var names := {}
	var models := {}
	var folk := {}
	var climates := {}
	var climate_names := ExoLooks.CLIMATES.keys()
	for id: String in ids:
		var made := Exo.traits(id)
		climates[made["climate"]] = true
		if names.has(made["name"]) or str(made["name"]).is_empty():
			wrong["name"].append(id)
		names[made["name"]] = true
		if not game.catalog.has_body(id) or not game.catalog.problems_of(id).is_empty() or not game.catalog.get_body(id)["landable"]:
			wrong["body"].append(id)
		var world: Dictionary = game.worlds.world(id)
		var people: Array = game.worlds.neighbours(id, "haru")
		if people.size() != 3 or world["found"]["items"].size() != 3 or not _all_different(people.map(func(one: Dictionary) -> String: return one["name"])) \
				or not _all_different(world["found"]["items"].map(func(one: Array) -> String: return one[1])):
			wrong["world"].append(id)
		var text := "%s|%s|%s|%s" % [world["title"], world["arrive"], world["found"], people]
		if stiff.search(text) != null:
			wrong["text"].append(id)
		if not Games.GAMES.has(world["game"]):
			wrong["game"].append(id)
		var look: Dictionary = ExoLooks.of(id)
		if made["climate"] not in climate_names or look.is_empty():
			wrong["look"].append(id)
		else:
			models[look["house"]] = true
			models[look["landmark"]] = true
			for entry: Array in look["scatter"]:
				models[entry[0]] = true
			for index: int in range(3):
				folk[ExoLooks.folk(id, index, 1.0)[0]] = true
		var route: Dictionary = game.balance.route("sol.earth", id)
		if route.is_empty() or int(route["fuel"]) < 140 or int(route["fuel"]) > 262 or int(route["ticks"]) < 30:
			wrong["fare"].append(id)
	for key: String in wrong:
		t.eq(wrong[key].slice(0, 5), [], {"body": "카탈로그에 올바르게 올라 있다", "world": "이웃 셋과 물건 셋이 서로 다르다", "text": "글에 빈자리나 딱딱한 말투가 없다",
				"game": "놀이가 있다", "look": "꾸밈이 있다", "fare": "우표값이 손닿는 데 있다", "name": "이름이 겹치지 않는다"}[key])
	t.eq(climates.size(), climate_names.size(), "날씨 %d가지를 모두 쓴다" % climate_names.size())
	for model: String in models.keys() + folk.keys():
		t.ok(ResourceLoader.exists("res://assets/models/%s.res" % model), "모형이 있다: %s" % model)


static func _all_different(list: Array) -> bool:
	var seen := {}
	for one: Variant in list:
		seen[one] = true
	return seen.size() == list.size()


static func _book(t: RefCounted) -> void:
	t.suite("exo — 이름으로 찾기")
	for id: String in ExoWorlds.famous():
		t.ok(Exo.has(id), "이름난 행성이 자료에 있다: %s" % id)
	t.eq(Exo.search("케플러-186 f"), [Exo.id_of("Kepler-186 f")], "우리말 이름으로 찾는다")
	t.eq(Exo.search("kepler186f"), [Exo.id_of("Kepler-186 f")], "자료의 이름으로도, 빈칸 없이도 찾는다")
	t.eq(Exo.search("케플러-9")[0], Exo.id_of("Kepler-9 b"), "적은 이름과 똑같은 별이 먼저 나온다")
	t.eq(Exo.search("없는별"), [], "없는 이름은 빈 목록")
	t.eq(Exo.traits(Exo.sorted("near")[0])["star_name"], "프록시마", "가장 가까운 별")
	for key: String in ["near", "hot", "cold", "big", "small"]:
		var rows: Array = Exo.sorted(key)
		t.eq(rows.size(), 108, "%s: 여섯 장" % key)
	var hot: Array = Exo.sorted("hot").map(func(id: String) -> float: return float(Exo.traits(id)["warmth"]))
	t.ok(hot[0] >= hot[1] and hot[1] >= hot[107] and hot[0] > 3000.0, "뜨거운 차례(%d K)" % int(hot[0]))
	var small: Array = Exo.sorted("small")
	t.ok(small.all(func(id: String) -> bool: return Exo.traits(id)["sized"]), "작은 차례에는 크기를 잰 행성만 있다")
	var game: RefCounted = t.session()
	var facts: Array = PlaceSheet.facts(game, Exo.id_of("Kepler-186 f"))
	t.ok(facts.any(func(row: Array) -> bool: return "1.2배" in str(row[1])), "크기를 적는다: %s" % str(facts))
	t.ok(facts.any(func(row: Array) -> bool: return "다투고" in str(row[1])), "의심받는 행성은 그렇다고 적는다")
	var unsized: Array = PlaceSheet.facts(game, Exo.id_of("51 Peg b"))
	t.ok(unsized.any(func(row: Array) -> bool: return row[0] == "크기" and "재지 못했어요" in str(row[1])), "크기를 재지 못한 행성은 지어내지 않는다")


static func _ground(t: RefCounted) -> void:
	t.suite("exo — 땅")
	var game: RefCounted = t.session()
	var ids: Array = Exo.ids()
	var poor: Array = []
	var stray: Array = []
	for step: int in range(40):
		var id: String = ids[(step * 163 + 5) % ids.size()]
		t.teleport(game, id)
		var state: Dictionary = game.state()
		if state["ship"]["mode"] != Schema.SURFACE or not state["colonies"].has(id):
			stray.append(id)
			continue
		var colony: Dictionary = state["colonies"][id]
		var spots: Array = Terrain.native_spots(id, colony["seed"], colony["generator_version"], game.balance.native_count(id), colony["deposits"])
		if spots.size() != 3 or Terrain.landmark_spot(id, colony["seed"], colony["generator_version"], 3, colony["deposits"]).x < 0 \
				or Terrain.treasure_spots(id, colony["seed"], colony["generator_version"], 3, 30, 120).size() != 3:
			poor.append(id)
	t.eq(stray, [], "어디에든 내린다")
	t.eq(poor, [], "집 셋과 우체통 자리, 물건 셋의 자리가 있다")
	t.eq(Schema.validate_state(game.router.snapshot()), "", "여러 행성에 다녀온 상태도 스키마를 통과한다")
	var name_: String = Exo.id_of("Kepler-22 b")
	t.eq(Terrain.fingerprint(name_, 77, 1, {"metal_ore": 4}, 100), Terrain.fingerprint(name_, 77, 1, {"metal_ore": 4}, 100), "같은 씨앗이면 같은 땅")


static func _mailbox(t: RefCounted) -> void:
	t.suite("exo — 우체통")
	var game: RefCounted = t.session(360, false)
	var places: Array = ["51 Peg b", "Kepler-22 b", "WASP-39 b"].map(func(name: String) -> String: return Exo.id_of(name))
	var gift: int = game.balance.box_fuel()
	for index: int in range(3):
		var id: String = places[index]
		t.teleport(game, id)
		var before: int = game.balance.total_levels(game.state())
		for person: int in range(3):
			t.ok(game.dispatch({"type": "GREET", "place_id": id, "neighbour_id": person})["ok"], "이웃과 인사한다")
		t.code(game.dispatch({"type": "GREET", "place_id": id, "neighbour_id": 3}), "INVALID_TARGET", "넷째 이웃은 없다")
		t.eq(game.balance.boxes(game.state()).size(), index, "인사만으로는 우체통이 서지 않는다")
		t.fuel(game, 0)
		var played: Dictionary = game.dispatch({"type": "PLAY", "place_id": id, "neighbour_id": 0, "stars": 2})
		t.ok(played["ok"] and "우체통" in str(played["message"]), "놀이까지 하면 우체통이 선다: %s" % played["message"])
		t.eq(game.balance.boxes(game.state()).size(), index + 1, "우체통 %d곳" % (index + 1))
		t.ok(int(game.state()["ship"]["fuel"]) >= gift, "우체통 선물로 연료 %d" % gift)
		t.eq(game.balance.total_levels(game.state()) - before, 1 if index == 2 else 0, "우체통 세 곳마다 탱크가 한 단계 커진다")
		var again: int = game.state()["ship"]["fuel"]
		t.ok(again <= game.balance.fuel_capacity_for(game.state()), "탱크보다 많이 차지 않는다")
	t.ok(game.letters.letter_for("exo:1") in game.state()["letters"]["received"], "첫 우체통을 세우면 편지가 온다")
	t.ok(game.letters.letter_for("exo:5") not in game.state()["letters"]["received"], "다섯 번째 편지는 아직이다")
	t.ok(game.state()["log"].any(func(entry: Dictionary) -> bool: return entry["kind"] == "BOX"), "일지에 남는다")
	t.eq(Schema.validate_state(game.router.snapshot()), "", "우체통이 있는 상태도 스키마를 통과한다")
	var quote: Dictionary = game.navigation.quote(game.state(), "exo:없는 행성")
	t.ok(not quote["ok"], "없는 행성으로는 떠나지 못한다")
	var near: Dictionary = game.balance.route(Exo.id_of("Kepler-90 b") if Exo.has(Exo.id_of("Kepler-90 b")) else Exo.id_of("KOI-351 b"), Exo.id_of("KOI-351 h"))
	t.eq(near["fuel"], 5, "같은 별을 도는 형제 행성은 가깝다")
