extends RefCounted
## 숨은 행성(만든이의 책상): 블랙홀로 끌려가기, 할 일과 점수, 소원, 하얀 구멍으로 나오기.

const Schema := preload("res://src/contracts/schema.gd")
const JsonUtil := preload("res://src/core/json_util.gd")
const Maker := preload("res://src/content/maker.gd")
const Wire := preload("res://src/link/wire.gd")
const Demo := preload("res://src/core/demo.gd")
const Ground := preload("res://src/content/home_ground.gd")
const Race := preload("res://src/content/race.gd")
const Scenery := preload("res://src/colony/scenery.gd")
const Way := preload("res://src/navigation/way.gd")
const PlaceSheet := preload("res://scenes/ui/place_sheet.gd")
const Korean := preload("res://src/core/korean.gd")
const Say := preload("res://src/core/say.gd")

const HOLE := "gaiabh1"
const OWNER := "The Prime Architect"


static func run(t: RefCounted) -> void:
	_owner(t)
	_words(t)
	_falling(t)
	_tasks(t)
	_wishes(t)
	_saving(t)
	_around(t)


## 주인의 이름은 어느 말에서나 그대로 적힌다
static func _owner(t: RefCounted) -> void:
	var kept: String = Say.tongue
	Say.use("ko")
	t.eq(Korean.josa(OWNER, "이"), OWNER + "가", "아키텍트로 읽어 조사를 붙인다")
	t.eq(Korean.josa(OWNER, "와"), OWNER + "와", "아키텍트와")
	for tongue: String in Say.TONGUES:
		Say.use(tongue)
		var people: Array = t.session().worlds.neighbours(Maker.PLACE, "")
		t.eq(people[0]["name"], OWNER, "%s: 주인의 이름" % tongue)
		t.eq(Say.named(people[0]["name"]), OWNER, "%s: 문장 속에서도 그대로" % tongue)
		t.ok(OWNER in Maker.body()["name"], "%s: 행성의 이름" % tongue)
	Say.use(kept)


## 블랙홀 곁에 떠 있는 세션
static func _near(t: RefCounted, place: String = HOLE) -> RefCounted:
	var game: RefCounted = t.session()
	t.teleport(game, place, false)
	return game


static func _fallen(t: RefCounted) -> RefCounted:
	var game := _near(t)
	game.dispatch({"type": "HOLE"})
	return game


## 점수를 채운 세션
static func _full(t: RefCounted) -> RefCounted:
	var game := _fallen(t)
	for key: String in Maker.KEYS:
		if not Maker.NEED.has(key):
			game.dispatch({"type": "MAKER_MARK", "key": key, "stars": 3})
	return game


static func _words(t: RefCounted) -> void:
	var game: RefCounted = t.session()
	t.ok(Maker.KEYS.size() * 100 == 1000 and Maker.HALF < Maker.GOAL and Maker.GOAL < 1000, "할 일 열 가지는 1,000점이고, 다 잘하지 않아도 소원에 닿는다")
	for key: String in Maker.KEYS:
		t.ok(not Maker.about(key).is_empty() and (key.begins_with("game") or not Maker.name_of(key).is_empty()), "할 일 %s 에 이름과 설명이 있다" % key)
	for id: String in Maker.POOL:
		t.ok(id in Race.SINGLES, "%s 는 혼자서도 겨룰 수 있는 놀이다" % id)
	var kelvins: Dictionary = Maker.kelvins(game.catalog)
	for id: String in Maker.DRAWN:
		t.ok(game.catalog.has_body(id) and float(kelvins[id]) > 2000.0, "%s 의 온도가 카탈로그에 있다" % id)
	var seen_games := {}
	var seen_asks := {}
	for round_: int in range(1, 41):
		var games: Array = Maker.games(round_)
		var asks: Array = Maker.quiz(round_)
		var stars: Array = Maker.drawn(round_, kelvins)
		for id: String in games:
			seen_games[id] = true
		for ask: Dictionary in asks:
			seen_asks[ask["ask"]] = ask["answers"][ask["right"]]
		var one := {}
		for thing: Variant in games + stars:
			one[thing] = true
		var paints := {}
		for id: String in stars:
			paints[Maker.paint_for(float(kelvins[id]))] = true
		if one.size() != games.size() + stars.size() or asks.size() != 5 or paints.size() != 4 or stars.size() != 5:
			t.ok(false, "%d번째 판을 고르게 뽑는다" % round_)
	t.ok(seen_games.size() == Maker.POOL.size() and seen_asks.size() == Maker.QUIZ.size(), "여러 판을 하면 놀이와 물음이 모두 나온다")
	for item: Array in Maker.QUIZ:
		t.ok(seen_asks[item[0]] == item[1][0], "맞는 답이 섞인 뒤에도 맞다: %s" % item[0])
	t.ok(JSON.stringify(Maker.quiz(3)) == JSON.stringify(Maker.quiz(3)) and Maker.games(1) != Maker.games(2), "같은 판은 똑같고 다음 판은 다르다")
	for index: int in range(Maker.LETTERS):
		t.ok(not Maker.letter(index).is_empty(), "편지 %d" % index)
	for round_: int in range(1, 6):
		for index: int in range(Maker.HEAPS):
			var goods: Dictionary = Maker.heap(round_, index)
			t.ok(goods["cargo"][0] in Schema.RESOURCES and Ground.has(goods["stock"]), "상자 %d-%d 에 든 것이 진짜 있는 자원이다" % [round_, index])
	# 다니는 행성의 목록에는 나오지 않는다
	t.ok(Maker.PLACE not in game.worlds.world_ids() and Maker.PLACE not in game.catalog.ids() and game.worlds.has_world(Maker.PLACE), "목록에는 없고 찾으면 있다")
	t.ok(game.catalog.is_imagined(Maker.PLACE) and not game.balance.has_route(Maker.PLACE), "지어낸 곳이고 길이 없다")
	t.eq(game.worlds.neighbours(Maker.PLACE).size(), 5, "이웃 다섯")
	t.near(Scenery.radius_of(Maker.PLACE), Maker.RADIUS, 0.01, "다른 행성의 두 배")
	t.near(Scenery.radius_of("sol.mars"), 160.0, 0.01, "다른 행성은 그대로")


static func _falling(t: RefCounted) -> void:
	var game: RefCounted = t.session()
	t.eq(game.dispatch({"type": "HOLE"})["code"], "INVALID_MODE", "지구에서는 끌려가지 않는다")
	t.ok(not game.maker.open(game.state()), "블랙홀 곁이 아니면 닫혀 있다")
	game = _near(t)
	Demo.on = true
	t.ok(not game.maker.open(game.state()), "맛보기에서는 닫혀 있다")
	Demo.on = false
	var fuel: int = game.state()["ship"]["fuel"]
	var known: Array = game.state()["discovered"]
	t.ok(game.dispatch({"type": "HOLE"})["ok"], "블랙홀로 끌려간다")
	var state: Dictionary = game.state()
	t.ok(Maker.here(state) and state["maker"]["from"] == HOLE and state["maker"]["visits"] == 1, "숨은 행성에 내렸다")
	t.ok(state["ship"]["fuel"] == fuel and state["discovered"] == known, "연료를 쓰지 않고, 다닌 곳에도 적지 않는다")
	t.ok(state["colonies"].has(Maker.PLACE), "땅이 생긴다")
	t.ok(not game.navigation.quote(state, "sol.earth")["ok"], "여기서는 길을 떠날 수 없다")
	t.ok(game.dispatch({"type": "GREET", "place_id": Maker.PLACE, "neighbour_id": 0})["ok"], "The Prime Architect와 인사한다")
	t.eq(game.dispatch({"type": "HOLE"})["code"], "INVALID_MODE", "내려 있을 때는 끌려가지 않는다")
	t.ok(game.dispatch({"type": "TAKEOFF"})["ok"], "로켓을 타면")
	state = game.state()
	t.ok(state["ship"]["body_id"] == HOLE and state["ship"]["mode"] == Schema.ORBIT, "들어온 블랙홀 곁으로 나온다")
	t.ok(game.dispatch({"type": "HOLE"})["ok"] and game.state()["maker"]["visits"] == 2, "다시 들어갈 수 있다")
	# 다른 블랙홀로 들어가면 그쪽으로 나온다
	for hole: String in ["cygx1", "sgra"]:
		if not game.catalog.has_body(hole):
			continue
		var other := _near(t, hole)
		if other.catalog.get_body(hole).get("kind") == "blackhole":
			other.dispatch({"type": "HOLE"})
			other.dispatch({"type": "TAKEOFF"})
			t.eq(other.state()["ship"]["body_id"], hole, "%s 로 들어가면 거기로 나온다" % hole)
	t.ok(Wire.may_ask({"type": "MAKER_MARK", "key": "run", "stars": 1}) and Wire.may_ask({"type": "MAKER_PICK", "what": "heaps", "index": 1}), "친구도 할 일을 한다")
	t.ok(not Wire.may_ask({"type": "HOLE"}) and not Wire.may_ask({"type": "MAKER_WISH", "wish": "fuel"}), "끌려가는 일과 소원은 선장이 정한다")


static func _tasks(t: RefCounted) -> void:
	var game: RefCounted = t.session()
	t.eq(game.dispatch({"type": "MAKER_MARK", "key": "run", "stars": 3})["code"], "INVALID_MODE", "다른 곳에서는 점수가 붙지 않는다")
	game = _fallen(t)
	t.ok(game.dispatch({"type": "MAKER_MARK", "key": "run", "stars": 2})["ok"] and Maker.score(game.state()["maker"]) == 70, "별 둘은 70점")
	game.dispatch({"type": "MAKER_MARK", "key": "run", "stars": 1})
	t.eq(Maker.score(game.state()["maker"]), 70, "더 못한 결과로는 줄지 않는다")
	game.dispatch({"type": "MAKER_MARK", "key": "run", "stars": 3})
	t.eq(Maker.score(game.state()["maker"]), 100, "더 잘하면 오른다")
	for bad: Dictionary in [{"key": "post", "stars": 3}, {"key": "x", "stars": 1}, {"key": "run", "stars": 4}, {"key": "run", "stars": 1.0}, {"key": 3, "stars": 1}, {}]:
		bad["type"] = "MAKER_MARK"
		t.ok(not game.dispatch(bad)["ok"], "받지 않는 결과: %s" % bad)
	for bad: Dictionary in [{"what": "letters", "index": 12}, {"what": "heaps", "index": -1}, {"what": "x", "index": 0}, {"what": "heaps", "index": "1"}, {}]:
		bad["type"] = "MAKER_PICK"
		t.ok(not game.dispatch(bad)["ok"], "주울 수 없는 것: %s" % bad)
	for index: int in range(4):
		game.dispatch({"type": "MAKER_PICK", "what": "letters", "index": index})
	t.eq(Maker.score(game.state()["maker"]), 140, "편지 네 통에 별 하나")
	t.eq(game.dispatch({"type": "MAKER_PICK", "what": "letters", "index": 0})["code"], "ALREADY", "같은 편지는 한 번만")
	var goods: Dictionary = Maker.heap(1, 0)
	var had: int = Schema.amount(game.state()["ship"]["cargo"], goods["cargo"][0])
	game.dispatch({"type": "MAKER_PICK", "what": "heaps", "index": 0})
	t.eq(Schema.amount(game.state()["ship"]["cargo"], goods["cargo"][0]), had + int(goods["cargo"][1]), "상자에 든 것이 가방에 담긴다")
	# 가방이 가득 차도 연 것으로 친다
	t.patch(game, func(state: Dictionary) -> void: state["ship"]["cargo"]["metal"] = int(state["ship"]["cargo"]["metal"]) + game.balance.cargo_capacity() - Schema.total(state["ship"]["cargo"]))
	t.ok(game.dispatch({"type": "MAKER_PICK", "what": "heaps", "index": 1})["ok"] and game.state()["maker"]["heaps"].size() == 2, "가방이 가득 차도 상자는 열린다")
	t.eq(Schema.total(game.state()["ship"]["cargo"]), game.balance.cargo_capacity(), "가방은 넘치지 않는다")
	t.eq(Maker.score(game.state()["maker"]), 210, "상자 둘에 별 둘. 셋을 열면 다 받고, 나머지 여섯은 덤이다")
	# 절반을 넘기면 연료 선물
	t.fuel(game, 10)
	for key: String in ["seek"]:
		game.dispatch({"type": "MAKER_MARK", "key": key, "stars": 3})
	t.ok(not game.state()["maker"]["half"] and game.state()["ship"]["fuel"] == 10, "310점까지는 선물이 없다")
	game.dispatch({"type": "MAKER_MARK", "key": "paint", "stars": 3})
	t.ok(game.state()["maker"]["half"] and game.state()["ship"]["fuel"] == mini(10 + Maker.HALF_FUEL, game.balance.fuel_capacity_for(game.state())), "400점을 넘기면 연료를 받는다")
	t.fuel(game, 10)
	game.dispatch({"type": "MAKER_MARK", "key": "game0", "stars": 3})
	t.eq(game.state()["ship"]["fuel"], 10, "선물은 한 판에 한 번")


## 숨은 행성이 다른 화면과 규칙에 섞여 들지 않는가
static func _around(t: RefCounted) -> void:
	var names := {}
	for index: int in range(Maker.STATIONS):
		names[Maker.stop_name(index)] = true
	t.eq(names.size(), Maker.STATIONS, "정거장마다 이름이 다르다")
	t.eq(range(6).map(func(right: int) -> int: return Maker.right_stars(right)), [0, 0, 0, 1, 2, 3], "셋부터 별을 받는다")
	var game := _fallen(t)
	t.eq(Way.of(game, "sol.mars")["step"], "hidden", "숨은 행성에서는 다른 곳까지의 연료를 셈하지 않는다")
	t.patch(game, func(state: Dictionary) -> void: state["bonds"][Maker.PLACE] = Schema.new_bond().merged({"points": 100}, true))
	t.ok(not game.home.can_join(game.state(), Maker.PLACE), "별문은 숨은 행성으로 이어지지 않는다")
	var told: Array = PlaceSheet.facts(game, Maker.PLACE).map(func(fact: Array) -> String: return fact[1])
	t.ok(told.size() == 3 and told.all(func(words: String) -> bool: return "0.0" not in words), "이곳은 종이에 엉뚱한 거리를 적지 않는다")
	# 탱크가 가득 차 있으면 연료 선물을 아껴 둔다
	game = _fallen(t)
	t.fuel(game, game.balance.fuel_capacity_for(game.state()))
	var told_ := ""
	for key: String in ["run", "seek", "quiz", "paint"]:
		told_ = game.dispatch({"type": "MAKER_MARK", "key": key, "stars": 3})["message"]
	t.ok(Maker.score(game.state()["maker"]) >= Maker.HALF and not game.state()["maker"]["half"], "탱크가 가득하면 선물이 남아 있다")
	t.ok("맡아 두었어요" in told_ and game.maker.keeps(game.state()["maker"]), "선물을 맡아 두었다고 알려 준다")
	var kept: Dictionary = game.dispatch({"type": "MAKER_PICK", "what": "letters", "index": 1})
	t.ok(not "맡아" in kept["message"], "맡아 두었다는 말은 한 번만 한다")
	var again: Dictionary = game.state()
	t.fuel(game, 5)
	game.dispatch({"type": "MAKER_PICK", "what": "letters", "index": 0})
	t.ok(game.state()["maker"]["half"] and int(game.state()["ship"]["fuel"]) > 5, "탱크에 자리가 나면 다음 할 일을 할 때 받는다")
	# 맡겨 둔 채로 떠났다가 다시 떨어지면, 소원을 빌어 판이 바뀌더라도 받는다
	for wished: bool in [false, true]:
		game = _near(t)
		t.patch(game, func(state: Dictionary) -> void:
			state["maker"] = again["maker"].duplicate(true)
			state["maker"]["wished"] = wished
			state["ship"]["fuel"] = 5)
		var back: Dictionary = game.dispatch({"type": "HOLE"})
		t.ok(int(game.state()["ship"]["fuel"]) > 5 and "선물했어요" in back["message"], "다시 떨어지면 맡아 둔 연료를 받는다(소원 %s)" % wished)
		t.eq(int(game.state()["maker"]["round"]), 2 if wished else 1, "판은 소원을 빈 다음에만 바뀐다")


static func _wishes(t: RefCounted) -> void:
	var game := _fallen(t)
	t.eq(game.dispatch({"type": "MAKER_WISH", "wish": "fuel"})["code"], "LOCKED", "점수가 모자라면 소원을 빌 수 없다")
	game = _full(t)
	t.eq(Maker.score(game.state()["maker"]), 800, "편지와 상자를 빼도 여덟 가지를 잘하면 소원에 닿는다")
	t.fuel(game, 3)
	t.eq(game.dispatch({"type": "MAKER_WISH", "wish": "gold"})["code"], "INVALID_TARGET", "없는 소원")
	t.ok(not game.state()["maker"]["wished"], "잘못 고르면 소원이 남아 있다")
	t.fuel(game, game.balance.fuel_capacity_for(game.state()))
	t.ok(not game.maker.gives(game.state(), "fuel") and game.maker.gives(game.state(), "place"), "가득 찬 탱크에는 받을 연료가 없다")
	t.eq(game.dispatch({"type": "MAKER_WISH", "wish": "fuel"})["code"], "FULL", "탱크가 가득하면 연료 소원을 헛쓰지 않는다")
	t.ok(not game.state()["maker"]["wished"], "그 소원은 그대로 남아 있다")
	t.fuel(game, 3)
	t.ok(game.maker.gives(game.state(), "fuel") and game.dispatch({"type": "MAKER_WISH", "wish": "fuel"})["ok"], "연료 가득")
	t.eq(game.state()["ship"]["fuel"], game.balance.fuel_capacity_for(game.state()), "탱크가 찼다")
	t.eq(game.dispatch({"type": "MAKER_WISH", "wish": "armful"})["code"], "ALREADY", "소원은 한 판에 하나")
	# 다시 오면 새 판
	game.dispatch({"type": "TAKEOFF"})
	game.dispatch({"type": "HOLE"})
	var maker: Dictionary = game.state()["maker"]
	t.ok(maker["round"] == 2 and Maker.score(maker) == 0 and not maker["wished"] and not maker["half"] and maker["visits"] == 2, "소원을 빈 다음에 오면 새 판이다")
	# 가고 싶은 곳으로
	game = _full(t)
	var fuel: int = game.state()["ship"]["fuel"]
	for bad: Variant in ["sol", Maker.PLACE, "nowhere", null, 3, "gaiabh1"]:
		t.ok(not game.dispatch({"type": "MAKER_WISH", "wish": "place", "body_id": bad})["ok"], "데려다줄 수 없는 곳: %s" % str(bad))
	t.ok(game.dispatch({"type": "MAKER_WISH", "wish": "place", "body_id": "andromeda.library"})["ok"], "안드로메다까지도 간다")
	var state: Dictionary = game.state()
	t.ok(state["ship"]["body_id"] == "andromeda.library" and state["ship"]["mode"] == Schema.SURFACE and state["ship"]["fuel"] == fuel, "연료를 쓰지 않고 땅에 내렸다")
	t.ok("andromeda.library" in state["discovered"] and state["colonies"].has("andromeda.library"), "다녀온 곳에 적히고 땅이 생긴다")
	t.ok(game.dispatch({"type": "GREET", "place_id": "andromeda.library", "neighbour_id": 0})["ok"], "그곳 이웃과 바로 인사한다")
	# 재료 한 아름
	game = _full(t)
	var before: Dictionary = game.state()["ship"]["cargo"]
	t.ok(game.dispatch({"type": "MAKER_WISH", "wish": "armful"})["ok"], "재료 한 아름")
	var after: Dictionary = game.state()["ship"]["cargo"]
	t.ok(Schema.total(after) == mini(Schema.total(before) + 120, game.balance.cargo_capacity()), "가방이 받는 만큼 담긴다")
	game = _full(t)
	t.patch(game, func(state_: Dictionary) -> void: state_["ship"]["cargo"]["metal"] = int(state_["ship"]["cargo"]["metal"]) + game.balance.cargo_capacity() - Schema.total(state_["ship"]["cargo"]))
	t.ok(not game.maker.gives(game.state(), "armful"), "가득 찬 가방에는 담을 것이 없다")
	t.eq(game.dispatch({"type": "MAKER_WISH", "wish": "armful"})["code"], "FULL", "가방이 가득 차 있으면 소원을 아껴 준다")
	t.ok(not game.state()["maker"]["wished"], "소원이 남아 있다")


static func _saving(t: RefCounted) -> void:
	var game := _full(t)
	game.dispatch({"type": "MAKER_PICK", "what": "letters", "index": 7})
	var state: Dictionary = game.state()
	t.eq(Schema.validate_state(state), "", "담은 상태가 올바르다")
	var back: Dictionary = JsonUtil.parse(JSON.stringify(state))["data"]
	Schema.normalize(back)
	t.ok(Schema.validate_state(back) == "" and back["maker"] == state["maker"], "저장했다 불러도 같다")
	var old: Dictionary = state.duplicate(true)
	old.erase("maker")
	old["ship"]["body_id"] = "sol.earth"
	Schema.normalize(old)
	t.ok(Schema.validate_state(old) == "" and old["maker"] == {}, "숨은 행성이 없던 때의 저장도 열린다")
	for wrong: Variant in [3, {"from": 1}, {"from": HOLE, "visits": 0, "round": 1, "marks": {}, "letters": [], "heaps": [], "half": false, "wished": false},
			{"from": HOLE, "visits": 1, "round": 1, "marks": {"run": 9}, "letters": [], "heaps": [], "half": false, "wished": false},
			{"from": HOLE, "visits": 1, "round": 1, "marks": {}, "letters": [2, 2], "heaps": [], "half": false, "wished": false}]:
		var broken: Dictionary = state.duplicate(true)
		broken["maker"] = wrong
		t.ok(Schema.validate_state(broken) != "", "망가진 기록은 받지 않는다: %s" % str(wrong).left(60))
