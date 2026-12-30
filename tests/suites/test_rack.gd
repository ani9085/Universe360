extends RefCounted
## 엽서 회전대: 가는 길의 셈(지금 갈 수 있음·모으면·아직 먼 곳), 목표 꽂기와 소인, 저장, 함께 가는 여행, 끝없는 상상의 별.

const Schema := preload("res://src/contracts/schema.gd")
const Way := preload("res://src/navigation/way.gd")
const Goal := preload("res://src/navigation/goal.gd")
const Far := preload("res://src/content/far_stars.gd")
const Own := preload("res://src/content/own_world.gd")
const Exo := preload("res://src/catalog/exo_catalog.gd")
const Nicknames := preload("res://src/content/nicknames.gd")
const Wire := preload("res://src/link/wire.gd")
const Trip := preload("res://src/link/shared_trip.gd")
const Demo := preload("res://src/core/demo.gd")
const Cards := preload("res://scenes/ui/rack_cards.gd")
const Sheet := preload("res://scenes/ui/rack_sheet.gd")
const EARTH := "sol.earth"
const MARS := "sol.mars"
const PLUTO := "sol.pluto"


static func run(t: RefCounted) -> void:
	_steps(t)
	_tips(t)
	_goal(t)
	_saves(t)
	_together(t)
	_lists(t)
	_far(t)
	_cards(t)
	Own.show({"home": {}, "ship": {}, "tick": 0}, 1.0)


## 편지와 상관없는 여행. 새 게임은 지구의 땅 위에서 시작한다
static func _session(t: RefCounted, fuel: int = 20) -> RefCounted:
	var session: RefCounted = t.session(360, false)
	t.fuel(session, fuel)
	return session


static func _steps(t: RefCounted) -> void:
	var session := _session(t)
	t.eq(Way.of(session, EARTH)["step"], "here", "지금 있는 곳")
	t.eq(Way.of(session, Own.PLANET)["step"], "unmade", "아직 빚지 않은 내 별")
	# 어디를 보든 지도에서 떠날 수 있는지와 같은 답을 한다
	for fuel: int in [0, 3, 20, 40]:
		t.fuel(session, fuel)
		var wrong: Array = []
		for id: String in session.balance.route_bodies() + Exo.sorted("near", 40):
			if id == EARTH or Own.is_own(id):
				continue
			var way := Way.of(session, id)
			var quote: Dictionary = session.navigation.quote(session.state(), id)
			var tank: int = session.balance.fuel_capacity_for(session.state())
			if (way["step"] == "ready") != quote["ok"]:
				wrong.append(id)
			elif way["step"] == "far" and (way["need"] <= tank or tank + way["levels"] * 10 < way["need"] or tank + (way["levels"] - 1) * 10 >= way["need"]):
				wrong.append("%s far" % id)
			elif way["step"] == "gather" and (way["short"] != way["need"] - fuel or way["need"] > tank):
				wrong.append("%s gather" % id)
			elif way["step"] != "ready" and (way["tip"].get("words", "") == "" or Way.cells(way) >= Way.CELLS):
				wrong.append("%s tip" % id)
		t.eq(wrong, [], "연료 %d: 지도와 같은 답" % fuel)
	t.fuel(session, 0)
	t.eq(Way.cells(Way.of(session, PLUTO)), 0, "빈 통이면 빈 칸")
	# 연료가 없어도 지구로는 언제나 돌아갈 수 있다
	var away := _session(t, 0)
	t.teleport(away, MARS)
	t.eq([Way.of(away, EARTH)["step"], Way.of(away, EARTH)["free"]], ["ready", true], "지구로는 천천히 떠서")
	# 가는 중
	var flying := _session(t, 40)
	flying.dispatch({"type": "TRAVEL", "body_id": MARS})
	t.eq(Way.of(flying, MARS)["step"], "flying", "가고 있는 곳")
	t.eq(Way.of(flying, PLUTO)["need"], int(flying.balance.route(MARS, PLUTO, "haru")["fuel"]), "가는 중에는 닿을 곳에서 떠나는 셈")
	Demo.on = true
	t.eq(Way.of(session, PLUTO)["step"], "demo", "체험판에서는 못 가는 곳")
	t.ok(not session.dispatch({"type": "GOAL", "place_id": PLUTO})["ok"], "체험판에서는 꽂지 못한다")
	Demo.on = false


## 적어 준 방법대로 하면 정말 떠날 수 있게 된다
static func _tips(t: RefCounted) -> void:
	var session := _session(t, 0)
	t.teleport(session, MARS)
	var target := "sol.venus"
	var way := Way.of(session, target)
	t.eq([way["step"], way["tip"]["kind"]], ["gather", "greet"], "처음 온 마을에서는 인사부터 권한다")
	for index: int in range(session.balance.native_count(MARS)):
		t.ok(session.dispatch({"type": "GREET", "place_id": MARS, "neighbour_id": index})["ok"], "인사한다")
	t.fuel(session, 0)
	t.eq(Way.of(session, target)["tip"].get("kind"), "play", "인사를 다 하면 놀이를 권한다")
	# 큰 탱크로 별의 수를 맞혀 본다
	var rich := _session(t, 0)
	t.patch(rich, func(state: Dictionary) -> void:
		for place: String in [PLUTO, "sol.venus", "sol.mercury"]:
			state["bonds"][place] = Schema.new_bond()
			state["bonds"][place]["points"] = 140
	)
	t.teleport(rich, MARS)
	t.patch(rich, func(state: Dictionary) -> void:
		state["bonds"][MARS] = Schema.new_bond()
		state["bonds"][MARS]["greeted"] = range(rich.balance.native_count(MARS))
	)
	way = Way.of(rich, PLUTO)
	t.eq([way["step"], way["tip"]["kind"]], ["gather", "play"], "탱크가 크면 모으기만 하면 된다")
	var told := int(RegEx.create_from_string("\\d+").search(way["tip"]["words"]).get_string())
	var stars := 0
	while Way.of(rich, PLUTO)["step"] == "gather" and stars < 200:
		t.ok(rich.dispatch({"type": "PLAY", "place_id": MARS, "stars": 3})["ok"], "놀이 한 판") if stars == 0 else rich.dispatch({"type": "PLAY", "place_id": MARS, "stars": 3})
		stars += 3
		rich.router.step_ticks(rich.balance.game_rest_ticks("haru") + 1)
	t.eq(Way.of(rich, PLUTO)["step"], "ready", "놀다 보면 떠날 수 있다")
	t.ok(stars <= told + 2, "적어 준 별의 수(%d)를 넘기지 않는다: %d" % [told, stars])
	# 내 행성의 햇빛
	var home := _session(t, 0)
	t.patch(home, func(state: Dictionary) -> void: state["mail"] = 3)
	home.dispatch({"type": "HOME_MAKE", "star": "yellow", "reach": 2, "tilt": 1, "moons": 1, "words": Nicknames.make(3, 5)})
	t.teleport(home, Own.PLANET)
	home.router.step_ticks(60)
	t.eq(Way.of(home, MARS)["tip"].get("kind", Way.of(home, MARS)["step"]), "sun", "내 행성에서는 햇빛 모으개를 알려 준다")
	# 먼 곳: 다음 단계가 가장 가까운 이웃
	var far := _session(t, 20)
	t.patch(far, func(state: Dictionary) -> void:
		state["bonds"][MARS] = Schema.new_bond()
		state["bonds"][MARS]["points"] = 47
	)
	way = Way.of(far, PLUTO)
	t.eq([way["step"], way["tip"].get("place")], ["far", MARS], "한 단계가 가장 가까운 이웃을 알려 준다")
	t.ok("3" in way["tip"]["words"], "남은 점수를 적는다")


static func _goal(t: RefCounted) -> void:
	var session := _session(t, 40)
	t.eq(Goal.of(session.state()), "", "처음에는 목표가 없다")
	t.eq(session.dispatch({"type": "GOAL_TOLD"})["code"], "INVALID_TARGET", "없는 목표를 알릴 수는 없다")
	for wrong: Variant in [EARTH, "nowhere", 3, null, Own.PLANET]:
		t.ok(not session.dispatch({"type": "GOAL", "place_id": wrong})["ok"], "꽂을 수 없는 곳: %s" % str(wrong))
	t.ok(session.dispatch({"type": "GOAL", "place_id": PLUTO})["ok"], "명왕성을 꽂는다")
	t.ok(session.dispatch({"type": "GOAL_TOLD"})["ok"], "다 모였다고 알린다")
	session.dispatch({"type": "GOAL", "place_id": PLUTO})
	t.eq(session.state()["goal"], {"place": PLUTO, "told": true}, "같은 것을 다시 꽂아도 그대로")
	t.ok(session.dispatch({"type": "GOAL", "place_id": MARS})["ok"], "바꿔 꽂는다")
	t.eq(session.state()["goal"], {"place": MARS, "told": false}, "하나만 꽂힌다")
	# 다른 곳에 들러도 그대로 있고, 닿으면 소인이 찍힌다
	t.arrive(session, Schema.MOON)
	t.eq(Goal.of(session.state()), MARS, "다른 곳에 닿아도 남아 있다")
	t.fuel(session, 40)
	t.arrive(session, MARS)
	var state: Dictionary = session.state()
	t.eq([state["goal"], state["reached"].keys()], [{}, [MARS]], "닿으면 목표를 비우고 소인을 찍는다")
	t.near(state["reached"][MARS], state["tick"], 1.0, "닿은 날을 적는다")
	t.ok(state["log"].any(func(entry: Dictionary) -> bool: return entry["kind"] == "GOAL"), "소식에도 남는다")
	session.dispatch({"type": "GOAL", "place_id": PLUTO})
	t.ok(session.dispatch({"type": "GOAL", "place_id": ""})["ok"] and Goal.of(session.state()).is_empty(), "뺄 수 있다")


static func _saves(t: RefCounted) -> void:
	var session := _session(t, 40)
	session.dispatch({"type": "GOAL", "place_id": MARS})
	t.arrive(session, MARS)
	session.dispatch({"type": "GOAL", "place_id": Exo.sorted("near")[0]})
	var back: Variant = load("res://src/core/json_util.gd").parse(JSON.stringify(session.state()))["data"]
	t.eq(Schema.validate_state(back), "", "저장했다 읽어도 맞는 상태")
	t.eq([back["goal"], back["reached"]], [session.state()["goal"], session.state()["reached"]], "목표와 소인이 그대로")
	var old: Dictionary = session.state()
	old.erase("goal")
	old.erase("reached")
	old = Schema.normalize(old)
	t.eq([old["goal"], old["reached"], Schema.validate_state(old)], [{}, {}, ""], "옛 저장도 읽는다")
	for change: Dictionary in [{"goal": []}, {"goal": {"place": MARS}}, {"goal": {"place": 3, "told": true}}, {"goal": {"place": MARS, "told": 1}}, {"reached": []}, {"reached": {MARS: "어제"}}, {"reached": {MARS: -1}}]:
		var bad: Dictionary = session.state()
		bad.merge(change, true)
		t.ok(not Schema.validate_state(bad).is_empty(), "틀린 값은 알아본다: %s" % str(change))


static func _together(t: RefCounted) -> void:
	for type: String in ["GOAL", "GOAL_TOLD"]:
		t.ok(not Wire.may_ask({"type": type}), "목표는 선장이 정한다: %s" % type)
		t.ok("선장" in Trip.refusal("CAPTAIN_ONLY", type), "까닭을 알려 준다")


## 칸마다 꽂힌 엽서: 사람이 찾은 행성은 하나도 빠지지 않는다
static func _lists(t: RefCounted) -> void:
	var all := Exo.sorted("all")
	t.eq(all.size(), Exo.count(), "사람이 찾은 행성 모두(%d)" % Exo.count())
	var once := {}
	for id: String in all:
		once[id] = true
	t.eq(once.size(), all.size(), "겹치지 않는다")
	t.ok(all.all(func(id: String) -> bool: return Exo.is_real(id)), "모두 진짜다")
	t.ok(all.slice(0, 40) == Exo.sorted("near", 40), "가까운 별부터")
	t.eq(Exo.sorted("near").size(), 108, "가까운 곳은 백여덟 장 그대로")


## 번호 하나가 늘 같은 별이고, 끝 번호까지 있고, 붉은 별이 넷에 셋이다
static func _far(t: RefCounted) -> void:
	var reds := 0
	var kinds := {}
	var names := {}
	for number: int in range(1, 4001):
		var home := Far.home_of(number)
		reds += int(home["star"] == "red")
		kinds["%s%d" % [home["star"], home["reach"]]] = true
		names[home["words"]] = true
		if not Nicknames.known(home["words"]) or (Own.facing(home) and home["moons"] > 0):
			t.ok(false, "%d번이 이상하다: %s" % [number, home])
	t.near(reds / 4000.0, 0.75, 0.03, "붉은 별이 넷에 셋쯤")
	t.eq(kinds.size(), 20, "별 넷과 거리 다섯이 모두 나온다")
	t.ok(names.size() > 300, "이름이 고루 나온다: %d" % names.size())
	for number: int in [1, 48_291_003_377, Far.MOST]:
		t.eq(Far.home_of(number), Far.home_of(number), "늘 같은 별")
		var id := Far.id_of(number)
		t.ok(Far.is_far(id) and Far.number_of(id) == number, "번호와 이름표가 오간다: %s" % id)
		t.ok(not Exo.is_real(id), "진짜 자료가 아니다")
	t.ok(Far.home_of(7) != Far.home_of(8) or Far.home_of(8) != Far.home_of(9), "이웃한 번호도 다르다")
	for wrong: Variant in ["far:", "far:별", "exo:7", 7, null]:
		t.ok(not Far.is_far(wrong), "상상의 별이 아니다: %s" % str(wrong))
	# 마음에 들면 그대로 내 별로 삼을 수 있다
	var session: RefCounted = t.session(360, false)
	t.patch(session, func(state: Dictionary) -> void: state["mail"] = 3)
	var home := Far.home_of(48_291_003_377)
	t.ok(session.dispatch({"type": "HOME_MAKE", "star": home["star"], "reach": home["reach"], "tilt": home["tilt"], "moons": home["moons"], "words": home["words"]})["ok"], "상상한 별을 내 별로")


## 회전대에 꽂힌 차례: 어느 곳이든 제 자리가 하나 있고, 찾은 행성의 끝에서 상상의 별로 이어진다
static func _cards(t: RefCounted) -> void:
	var session := _session(t)
	var cards := Cards.new(session)
	t.eq([cards.real_size(0), cards.real_size(1)], [session.balance.route_bodies().size(), Exo.sorted("all").size()], "이야기가 있는 곳과 찾은 행성이 모두 꽂혀 있다")
	for id: String in session.balance.route_bodies() + Exo.sorted("near", 30) + [Exo.id_of("Kepler-186 f"), "far:1", "far:48291003377", Cards.MINE]:
		var spot: Array = cards.place_of(id)
		if spot.is_empty() or cards.id_at(spot[0], spot[1]) != id:
			t.ok(false, "제자리가 없다: %s %s" % [id, spot])
	t.eq(cards.place_of("sol.nowhere"), [], "없는 곳은 자리도 없다")
	var last: int = cards.real_size(1) - 1
	t.ok(Exo.is_real(cards.id_at(1, last)) and cards.id_at(1, last + 1) == "far:1", "마지막 행성 다음은 상상의 별 1번이다")
	t.eq(cards.size_of(1), Exo.sorted("all").size() + Far.MOST, "그 뒤로 천억 장이 이어진다")
	t.ok(not cards.loops(1) and cards.loops(0), "찾은 행성은 처음으로 돌아가지 않고 이어진다")
	t.ok(not cards.sort_by("been") and cards.order == "all", "다녀온 곳이 없으면 차례를 바꾸지 않는다")
	for key: String in ["famous", "hot", "cold", "big", "small"]:
		t.ok(cards.sort_by(key) and Exo.is_real(cards.id_at(1, 0)) and cards.size_of(1) == cards.real_size(1), "차례 바꾸기: %s" % key)
	t.eq(cards.place_of(Exo.sorted("all")[5000]), [1, 5000], "지금 차례에 없는 행성을 찾으면 처음 차례로 돌아간다")
	# 엽서의 이야기는 비지 않고, 자료에서 온 행성은 남다른 사실을 먼저 적는다
	var bare: Array = (session.balance.route_bodies() + Exo.sorted("near", 60) + Exo.sorted("big", 20)).filter(func(id: String) -> bool: return Sheet.story_of(session, id).is_empty() or str(Sheet.story_of(session, id)[0]).is_empty())
	t.eq(bare, [], "이야기가 빈 엽서가 없다")
	t.ok(Sheet.story_of(session, Exo.id_of("51 Peg b")).size() == 2, "찾은 행성에는 사실 하나와 찾은 해가 있다")
	for number: int in range(1, 60):
		if Sheet.home_words(Far.home_of(number)).size() != 2 or Far.traits(number).has("own"):
			t.ok(false, "%d번 별의 글" % number)
	for step: String in ["here", "flying", "unmade", "gather", "far", "ready"]:
		t.ok(not Sheet.state_words({"step": step, "need": 30, "short": 5, "help": 0, "free": false}).is_empty(), "상태를 말로 적는다: %s" % step)
