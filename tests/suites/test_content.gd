extends RefCounted
## 글과 우주 데이터: 세계 25곳, 주인공, 편지, 배달, 은하 지도 파일이 서로 맞물리는지.

const Catalog := preload("res://src/catalog/catalog.gd")
const Cosmos := preload("res://src/catalog/cosmos.gd")
const SkyShapes := preload("res://src/content/sky_shapes.gd")

const RESOURCES: Array = ["ore", "metal", "ice", "silicon", "parts"]


static func run(t: RefCounted) -> void:
	_worlds(t)
	_letters(t)
	_deliveries(t)
	_travel(t)
	_cosmos(t)
	_skies(t)
	_options(t)
	_weights(t)
	_voice(t)
	_star_trips(t)


static func _worlds(t: RefCounted) -> void:
	t.suite("content — 세계 25곳")
	var game: RefCounted = t.session()
	var ids: Array = game.worlds.world_ids()
	t.eq(game.worlds.errors, [], "세계·주인공·배달 파일을 모두 읽었다")
	t.eq(ids.size(), 25, "내릴 수 있는 세계 25곳")
	var games := {}
	var species := {}
	for id: String in ids:
		var world: Dictionary = game.worlds.world(id)
		t.ok(game.catalog.has_body(id) and game.catalog.get_body(id)["landable"], "%s: 카탈로그에 있고 내릴 수 있다" % id)
		games[world["game"]] = true
		species[world["species"]] = true
		var full := true
		for key: String in ["title", "concept", "species", "arrive", "game"]:
			full = full and str(world.get(key, "")).length() > 1
		var people: Array = game.worlds.neighbours(id, "haru")
		for person: Dictionary in people:
			for key: String in ["name", "word", "meaning", "hello", "talk"]:
				full = full and not str(person.get(key, "")).is_empty()
		t.ok(full and people.size() == game.balance.folk_count(id), "%s: 이웃 모두와 글이 모두 있다" % id)
		var items: Array = world["found"]["items"]
		var ok := items.size() == 5
		for item: Array in items:
			ok = ok and item.size() == 2 and str(item[0]).length() > 0 and str(item[1]).length() > 5
		t.ok(ok, "%s: 숨은 물건 다섯과 이야기" % id)
		var wish: Dictionary = world.get("wish", {})
		t.ok(wish.is_empty() or (wish["resource"] in RESOURCES and int(wish["amount"]) > 0), "%s: 부탁이 올바르다" % id)
	t.eq(games.size(), 25, "놀이가 모두 다르다")
	t.ok(species.size() == 25, "이웃의 종이 모두 다르다 (%d)" % species.size())
	t.eq(game.worlds.hero_ids().size(), 6, "주인공 여섯")
	for hero_id: String in game.worlds.hero_ids():
		t.ok(not game.balance.data["heroes"].get(hero_id, {}).is_empty(), "%s: 특기 수치가 있다" % hero_id)


static func _letters(t: RefCounted) -> void:
	t.suite("content — 우주가 보낸 편지 99통")
	var game: RefCounted = t.session()
	t.eq(game.letters.errors, [], "편지 파일을 읽었다")
	var per_sheet := {}
	for id: String in game.letters.ids():
		var letter: Dictionary = game.letters.letter(id)
		per_sheet[letter["sheet"]] = int(per_sheet.get(letter["sheet"], 0)) + 1
		var place: String = str(letter["on"]).get_slice(":", 1)
		var known: bool = game.catalog.has_body(place) or letter["on"] == "gaze" or letter["on"] in ["way:swingby", "way:sail", "way:friend"] \
				or (str(letter["on"]).get_slice(":", 0) in ["trips", "exo", "drift", "tank"] and place.is_valid_int())
		var fine: bool = known and letter["choices"].size() == 3 and int(letter["right"]) in [0, 1, 2] \
				and str(letter["body"]).length() > 40 and str(letter["source"]["url"]).begins_with("https://") \
				and letter["status"] in ["fact", "theory", "open", "idea"] and letter["stamp"]["art"].size() > 0
		if not fine:
			t.ok(false, "편지 %s 의 내용이 올바르다" % id)
	t.eq(per_sheet.size(), 11, "우표첩 열한 장")
	t.ok(per_sheet.values().all(func(count: int) -> bool: return count == 9), "한 장에 아홉 통씩")
	for id: String in game.worlds.world_ids():
		for kind: String in ["arrive", "stars", "level3"]:
			if game.letters.letter_for("%s:%s" % [kind, id]).is_empty():
				t.ok(false, "%s:%s 편지가 있다" % [kind, id])
	for id: String in game.worlds.waypoint_ids():
		t.ok(not game.letters.letter_for("arrive:%s" % id).is_empty(), "%s 도착 편지" % id)


static func _deliveries(t: RefCounted) -> void:
	t.suite("content — 배달 편지 25통")
	var game: RefCounted = t.session()
	t.eq(game.worlds.delivery_count(), 25, "편지 25통")
	var from := "sol.earth"
	for index: int in range(game.worlds.delivery_count()):
		var post: Dictionary = game.worlds.delivery(index)
		var names: Array = game.worlds.neighbours(post["to"], "haru").map(func(person: Dictionary) -> String: return person["name"])
		t.ok(post["to_name"] in names, "%s: 받는 이 %s 이(가) 그곳에 산다" % [post["id"], post["to_name"]])
		t.ok(_lives_at(game, from, post["from"]), "%s: 보낸 이(%s)는 바로 앞에 들른 곳에 산다" % [post["id"], post["from"]])
		t.ok(not game.balance.route(from, post["to"]).is_empty(), "%s: %s → %s 길이 있다" % [post["id"], from, post["to"]])
		from = post["to"]
	t.eq(from, "sol.earth", "마지막 편지는 지구로 돌아온다")


## "화성, 망치" 처럼 적은 보낸 이가 정말 그곳의 이웃인지. 첫 편지는 지구의 아이가 쓴다.
static func _lives_at(game: RefCounted, place: String, from: String) -> bool:
	if place == "sol.earth":
		return from.begins_with("지구")
	var who := from.get_slice(", ", 1)
	return game.worlds.neighbours(place, "haru").any(func(person: Dictionary) -> bool: return person["name"] == who)


static func _travel(t: RefCounted) -> void:
	t.suite("content — 갈 수 있는 곳 29곳")
	var game: RefCounted = t.session()
	var places: Array = game.balance.route_bodies()
	t.eq(places.size(), 29, "우체국 길 29곳")
	var last := 0
	for id: String in places:
		t.ok(game.catalog.has_body(id), "%s: 카탈로그에 있다" % id)
		t.ok(game.worlds.has_world(id) or not game.worlds.waypoint(id).is_empty(), "%s: 도착 글이 있다" % id)
		var fuel: int = int(game.balance.data["travel"]["places"][id]["fuel"])
		last = maxi(last, fuel)
	t.ok(last <= 40 + 25 * 4 * 10, "가장 먼 곳의 우표값 %d 은 다 친해졌을 때의 탱크보다 작다" % last)


static func _cosmos(t: RefCounted) -> void:
	t.suite("content — 은하 지도 데이터")
	var cosmos: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/cosmos/cosmos.json"))
	t.eq(FileAccess.get_file_as_bytes("res://data/cosmos/sky.bin").size(), int(cosmos["counts"]["sky_stars"]) * 20, "맨눈 별 파일 크기")
	t.eq(FileAccess.get_file_as_bytes("res://data/cosmos/galaxies.bin").size(), int(cosmos["counts"]["galaxies"]) * 16, "은하 파일 크기")
	t.ok(int(cosmos["counts"]["planets"]) > 6000, "외계행성 %d개" % int(cosmos["counts"]["planets"]))
	var hosts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/cosmos/hosts.json"))
	t.eq(hosts["stars"].size(), int(cosmos["counts"]["mapped_hosts"]), "행성을 거느린 별의 수")
	var planets := 0
	for star: Array in hosts["stars"]:
		planets += star[4].size()
	t.ok(planets <= int(cosmos["counts"]["planets"]) and planets > 6000, "지도에 올린 행성 %d개" % planets)
	t.ok(cosmos["constellations"].size() >= 5, "별자리 %d개" % cosmos["constellations"].size())


## 함께 보는 별자리: 말이 셈한 결과와 맞는지까지 본다.
static func _skies(t: RefCounted) -> void:
	t.suite("content — 세계마다 올려다보는 별자리")
	var game: RefCounted = t.session()
	var own := {}
	for id: String in game.worlds.world_ids():
		var sky: Dictionary = game.worlds.sky(id)
		var root: String = game.catalog.system_of(id)
		var here := Vector3.ZERO if root in ["sol", "andromeda"] else Cosmos.from_ecliptic(game.ephemeris.star_position_ly(root))
		if sky.get("galaxy", false):
			t.ok(str(sky["open"]).length() > 20, "%s: 우리 은하를 올려다본다" % id)
			continue
		var shapes: Array = SkyShapes.of_place(id, sky, here)
		var fine: bool = str(sky.get("open", "")).length() > 20 and shapes.size() >= 2
		for shape: Dictionary in shapes:
			fine = fine and str(shape["words"]).length() > 10 and absf((shape["centre"] as Vector3).length() - 1.0) < 0.001
			for line: Array in shape["lines"]:
				fine = fine and int(line[0]) < shape["ways"].size() and int(line[1]) < shape["ways"].size() and line[0] != line[1]
			if shape["own"]:
				own[shape["name"]] = true
				fine = fine and shape["faint"] == 0
			if here == Vector3.ZERO:
				fine = fine and shape["bend"] < 0.01
		t.ok(fine, "%s: 별자리 %s" % [id, ", ".join(shapes.map(func(shape: Dictionary) -> String: return shape["name"]))])
		for shape: Dictionary in shapes:
			if here == Vector3.ZERO or shape["own"] or shape["id"] == "sun":
				continue
			var words: String = shape["words"]
			var bend: float = shape["bend"]
			var said := "해" if shape["sun"] else ("거의 똑같" if bend < 2.0 else ("찌그러" if bend < 12.0 else "흩어"))
			t.ok(words.contains(said), "%s의 %s: 어긋남 %.1f도에 맞는 말" % [id, shape["name"], bend])
			t.eq(words.contains("안 보여"), int(shape["faint"]) > 0, "%s의 %s: 안 보이는 별 %d개" % [id, shape["name"], shape["faint"]])
			if shape["bend"] < 40.0 and not shape["sun"]:
				var now: PackedVector2Array = SkyShapes.flatten(shape["ways"], shape["centre"], shape["up"])
				var along := 0.0
				var across := 0.0
				for index: int in range(now.size()):
					var before: Vector2 = shape["sketch"][shape["kept"][index]]
					along += now[index].dot(before)
					across += before.cross(now[index])
				t.ok(absf(atan2(across, along)) < 0.35, "%s의 %s: 지구에서 본 그림과 같은 쪽으로 선다" % [id, shape["name"]])
	t.eq(own.size(), 21, "이웃들이 그린 별자리 스물한 가지: %s" % ", ".join(own.keys()))
	var proxima := Cosmos.from_ecliptic(game.ephemeris.star_position_ly("proxima"))
	t.near(SkyShapes.sun_light(proxima), 0.4, 0.1, "프록시마에서 본 해의 밝기(등급)")
	var cassiopeia: Dictionary = SkyShapes.of_place("proxima.b", game.worlds.sky("proxima.b"), proxima)[1]
	t.ok(cassiopeia["sun"] and cassiopeia["lines"][-1] == [4, 5], "프록시마 b 에서는 해가 카시오페이아 끝에 이어진다")
	var trappist := Cosmos.from_ecliptic(game.ephemeris.star_position_ly("trappist1"))
	t.ok(SkyShapes.sun_light(trappist) < SkyShapes.SEEN and SkyShapes.sun_light(trappist) > 5.0, "TRAPPIST-1 에서 해는 겨우 보인다 (%.1f등급)" % SkyShapes.sun_light(trappist))
	# 우리 새와 지구의 사냥꾼은 별 넷을 함께 쓴다.
	var bird: Array = SkyShapes.own_shapes()["kepler16.moon"]["stars"].map(func(star: Array) -> Vector3: return Cosmos.vector(star))
	var hunter: Array = Cosmos.constellations().filter(func(made: Dictionary) -> bool: return made["id"] == "orion")[0]["stars"]
	t.eq(hunter.filter(func(star: Array) -> bool: return bird.any(func(own_star: Vector3) -> bool: return own_star.distance_to(Cosmos.vector(star)) < 0.5)).size(), 4, "새 그림자자리와 오리온이 함께 쓰는 별")


## 별자리 편지 길: 모든 별을 한 번씩 들르고, 별마다 할 말이 있다.
static func _star_trips(t: RefCounted) -> void:
	t.suite("content — 별자리 편지 길")
	var Trips: GDScript = load("res://src/content/star_trips.gd")
	t.eq(Trips.ids().size(), 25, "별자리 스물다섯")
	var wrong: Array = []
	var blank: Array = []
	for made: Dictionary in Trips.all():
		var stars: Array = Trips.stars(made)
		var order: Array = Trips.route(made)
		var seen := {}
		for index: int in order:
			seen[index] = true
		if order.size() != stars.size() or seen.size() != stars.size():
			wrong.append(made["id"])
		for star: Dictionary in stars:
			var words: String = Trips.lines_of(star, 2026)
			if words.is_empty() or "%" in words or "null" in words or Trips.title(star).is_empty() or not (star["at"] as Vector3).is_finite() or star["wide"] <= 0.0:
				blank.append([made["id"], star["hip"], words])
		if (Trips.stamp(made)["picture"] as Texture2D).get_width() < 100:
			blank.append([made["id"], "우표"])
	t.eq(wrong, [], "들르는 차례는 모든 별을 꼭 한 번씩 지난다")
	t.eq(blank, [], "별마다 이름과 소개가 있다")
	var orion: Array = Trips.stars(Trips.of("orion"))
	var red: Dictionary = orion.filter(func(star: Dictionary) -> bool: return star["hip"] == 27989)[0]
	t.near(red["far"], 548.0, 5.0, "베텔기우스까지의 거리는 더 나은 측정값을 쓴다")
	t.ok(red["heat"] < 4200.0, "베텔기우스는 붉은 별이다")


## 걸을 때 느끼는 무게: 진짜 중력을 따르고, 고리 위나 별 곁의 정거장처럼 함께 도는 곳에서는 둥실거린다.
static func _weights(t: RefCounted) -> void:
	t.suite("content — 걷는 무게")
	var game: RefCounted = t.session()
	var felt := func(id: String) -> float: return game.worlds.weight(id, game.catalog.get_body(id).get("surface_gravity_ms2"))
	t.near(felt.call("sol.earth"), 1.0, 0.02, "지구에서는 1")
	t.near(felt.call("sol.earth.moon"), 1.62 / 9.80665, 0.01, "달에서는 6분의 1")
	t.ok(felt.call("sol.pluto") < felt.call("sol.earth.moon"), "명왕성은 달보다 가볍다")
	for id: String in game.worlds.world_ids():
		var weight: float = felt.call(id)
		t.ok(weight > 0.03 and weight < 3.0, "%s 에서 걸을 수 있다(%.2f)" % [id, weight])
		if not game.worlds.afloat(id).is_empty():
			t.near(weight, 0.12, 0.0001, "%s 는 둥실거린다" % id)


## 화면에 나오는 글은 모두 해요체이고, 조사는 '을(를)'처럼 비워 두지 않는다.
static func _options(t: RefCounted) -> void:
	t.suite("content — 설정")
	const Settings := preload("res://src/ui/settings.gd")
	const Finish := preload("res://src/ui/finish.gd")
	const Menu := preload("res://scenes/ui/pause_sheet.gd")
	var shown: Array = Menu.OPTIONS.map(func(option: Array) -> String: return option[0])
	t.eq(shown.filter(func(key: String) -> bool: return not Settings.DEFAULTS.has(key)), [], "메뉴의 설정은 모두 기본값이 있다")
	t.eq(shown.size(), Menu.OPTIONS.reduce(func(seen: Dictionary, option: Array) -> Dictionary: seen[option[1]] = true; return seen, {}).size(), "설정 이름이 겹치지 않는다")
	var before: bool = Settings.value("light")
	Settings.preview_light(true)
	t.near(Settings.sharpness(), Finish.DESK[1]["scale"], 0.0001, "가볍게 그리면 3D 배율이 낮아진다")
	Settings.preview_light(false)
	t.near(Settings.sharpness(), 1.0, 0.0001, "보통으로 되돌리면 3D 배율이 1이다")
	Settings.preview_light(before)
	# 휴대폰이 스스로 찾는 단계: 버거우면 내리고, 넉넉하면 올리고, 버거웠던 단계로는 돌아가지 않는다
	const Pace := preload("res://scenes/main/pace.gd")
	var last := Finish.HAND.size() - 1
	t.eq(Pace.judge(38.0, 24.0, 60.0, 1, 0, last), 1, "1초에 38장이면 한 단계 가볍게 한다")
	t.eq(Pace.judge(38.0, 24.0, 60.0, last, 0, last), 0, "가장 가벼운 단계에서는 더 내릴 것이 없다")
	t.eq(Pace.judge(60.0, 3.0, 60.0, 1, 0, last), -1, "아주 넉넉하면 한 단계 곱게 해 본다")
	t.eq(Pace.judge(60.0, 3.0, 60.0, 1, 1, last), 0, "버거웠던 단계로는 다시 올리지 않는다")
	t.eq(Pace.judge(60.0, 0.0, 60.0, 1, 0, last), 0, "그리는 시간을 알려 주지 않는 기기에서는 올려 보지 않는다")
	t.eq(Pace.judge(60.0, 9.0, 60.0, 1, 0, last), 0, "알맞으면 그대로 둔다")
	for index: int in range(last):
		t.ok(Finish.HAND[index]["dots"] > Finish.HAND[index + 1]["dots"], "그리기 단계 %d번보다 %d번이 가볍다" % [index, index + 1])


static func _voice(t: RefCounted) -> void:
	t.suite("content — 글투")
	var stiff := RegEx.create_from_string("\\\"[^\\\"]*(습니다|입니다|을\\(를\\)|이\\(가\\)|은\\(는\\)|해금)[^\\\"]*\\\"")
	var found: Array = []
	for folder: String in ["src/colony", "src/autonomy", "src/bond", "src/navigation", "src/letters", "src/ui", "scenes/ui", "scenes/cosmos", "scenes/surface", "scenes/games", "scenes/title", "scenes/main"]:
		for file: String in DirAccess.get_files_at("res://" + folder):
			if not file.ends_with(".gd"):
				continue
			for line: String in FileAccess.get_file_as_string("res://%s/%s" % [folder, file]).split("\n"):
				if line.strip_edges().begins_with("#") or "push_error" in line or "무궁화 꽃이 피었습니다" in line:
					continue
				if stiff.search(line) != null:
					found.append("%s: %s" % [file, line.strip_edges()])
	t.eq(found, [], "딱딱한 말투나 채우지 않은 조사가 없다")
	var left: Array = []
	for path: String in ["balance/balance", "post/deliveries", "post/lost", "heroes", "cosmos/sights", "worlds/stargazing"]:
		for line: String in FileAccess.get_file_as_string("res://data/%s.json" % path).split("\n"):
			# note 는 만드는 사람이 읽는 설명이라 화면에 나오지 않는다.
			if "\"note\"" not in line and stiff.search(line) != null:
				left.append(line.strip_edges())
	t.eq(left, [], "자료 파일의 글도 해요체이다")
