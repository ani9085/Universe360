extends RefCounted
## 글과 우주 데이터: 세계 14곳, 주인공, 편지, 배달, 은하 지도 파일이 서로 맞물리는지.

const Catalog := preload("res://src/catalog/catalog.gd")

const RESOURCES: Array = ["ore", "metal", "ice", "silicon", "parts"]


static func run(t: RefCounted) -> void:
	_worlds(t)
	_letters(t)
	_deliveries(t)
	_travel(t)
	_cosmos(t)
	_voice(t)


static func _worlds(t: RefCounted) -> void:
	t.suite("content — 세계 14곳")
	var game: RefCounted = t.session()
	var ids: Array = game.worlds.world_ids()
	t.eq(game.worlds.errors, [], "세계·주인공·배달 파일을 모두 읽었다")
	t.eq(ids.size(), 14, "내릴 수 있는 세계 14곳")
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
		t.ok(full and people.size() == 5, "%s: 이웃 다섯과 글이 모두 있다" % id)
		var items: Array = world["found"]["items"]
		var ok := items.size() == 5
		for item: Array in items:
			ok = ok and item.size() == 2 and str(item[0]).length() > 0 and str(item[1]).length() > 5
		t.ok(ok, "%s: 숨은 물건 다섯과 이야기" % id)
		var wish: Dictionary = world.get("wish", {})
		t.ok(wish.is_empty() or (wish["resource"] in RESOURCES and int(wish["amount"]) > 0), "%s: 부탁이 올바르다" % id)
	t.eq(games.size(), 14, "놀이가 모두 다르다")
	t.ok(species.size() >= 13, "이웃의 종이 모두 다르다 (%d)" % species.size())
	t.eq(game.worlds.hero_ids().size(), 5, "주인공 다섯")
	for hero_id: String in game.worlds.hero_ids():
		t.ok(not game.balance.data["heroes"].get(hero_id, {}).is_empty(), "%s: 특기 수치가 있다" % hero_id)


static func _letters(t: RefCounted) -> void:
	t.suite("content — 우주가 보낸 편지 54통")
	var game: RefCounted = t.session()
	t.eq(game.letters.errors, [], "편지 파일을 읽었다")
	var per_sheet := {}
	for id: String in game.letters.ids():
		var letter: Dictionary = game.letters.letter(id)
		per_sheet[letter["sheet"]] = int(per_sheet.get(letter["sheet"], 0)) + 1
		var place: String = str(letter["on"]).get_slice(":", 1)
		var fine: bool = game.catalog.has_body(place) and letter["choices"].size() == 3 and int(letter["right"]) in [0, 1, 2] \
				and str(letter["body"]).length() > 40 and str(letter["source"]["url"]).begins_with("https://") \
				and letter["status"] in ["fact", "theory", "open", "idea"] and letter["stamp"]["art"].size() > 0
		if not fine:
			t.ok(false, "편지 %s 의 내용이 올바르다" % id)
	t.eq(per_sheet.size(), 6, "우표첩 여섯 장")
	t.ok(per_sheet.values().all(func(count: int) -> bool: return count == 9), "한 장에 아홉 통씩")
	for id: String in game.worlds.world_ids():
		for kind: String in ["arrive", "stars", "level3"]:
			if game.letters.letter_for("%s:%s" % [kind, id]).is_empty():
				t.ok(false, "%s:%s 편지가 있다" % [kind, id])
	for id: String in game.worlds.waypoint_ids():
		t.ok(not game.letters.letter_for("arrive:%s" % id).is_empty(), "%s 도착 편지" % id)


static func _deliveries(t: RefCounted) -> void:
	t.suite("content — 배달 편지 14통")
	var game: RefCounted = t.session()
	t.eq(game.worlds.delivery_count(), 14, "편지 14통")
	var from := "sol.earth"
	for index: int in range(game.worlds.delivery_count()):
		var post: Dictionary = game.worlds.delivery(index)
		var names: Array = game.worlds.neighbours(post["to"], "haru").map(func(person: Dictionary) -> String: return person["name"])
		t.ok(post["to_name"] in names, "%s: 받는 이 %s 이(가) 그곳에 산다" % [post["id"], post["to_name"]])
		t.ok(not game.balance.route(from, post["to"]).is_empty(), "%s: %s → %s 길이 있다" % [post["id"], from, post["to"]])
		from = post["to"]
	t.eq(from, "sol.earth", "마지막 편지는 지구로 돌아온다")


static func _travel(t: RefCounted) -> void:
	t.suite("content — 갈 수 있는 곳 22곳")
	var game: RefCounted = t.session()
	var places: Array = game.balance.route_bodies()
	t.eq(places.size(), 22, "우체국 길 22곳")
	var last := 0
	for id: String in places:
		t.ok(game.catalog.has_body(id), "%s: 카탈로그에 있다" % id)
		t.ok(game.worlds.has_world(id) or not game.worlds.waypoint(id).is_empty(), "%s: 도착 글이 있다" % id)
		var fuel: int = int(game.balance.data["travel"]["places"][id]["fuel"])
		last = maxi(last, fuel)
	t.ok(last <= 40 + 14 * 4 * 10, "가장 먼 곳의 우표값 %d 은 다 친해졌을 때의 탱크보다 작다" % last)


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


## 화면에 나오는 글은 모두 해요체이고, 조사는 '을(를)'처럼 비워 두지 않는다.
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
	for path: String in ["balance/balance", "post/deliveries", "heroes", "cosmos/sights"]:
		for line: String in FileAccess.get_file_as_string("res://data/%s.json" % path).split("\n"):
			# note 는 만드는 사람이 읽는 설명이라 화면에 나오지 않는다.
			if "\"note\"" not in line and stiff.search(line) != null:
				left.append(line.strip_edges())
	t.eq(left, [], "자료 파일의 글도 해요체이다")
