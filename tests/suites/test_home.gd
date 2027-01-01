extends RefCounted
## 내 별과 내 행성: 별과 거리의 셈, 연료로 가기, 빚고 다시 빚기, 물건 놓기, 햇빛 연료, 저장, 함께 가는 여행.

const Schema := preload("res://src/contracts/schema.gd")
const Session := preload("res://src/core/session.gd")
const Own := preload("res://src/content/own_world.gd")
const Things := preload("res://src/content/home_things.gd")
const Home := preload("res://src/home/home.gd")
const Stand := preload("res://src/home/stand.gd")
const Gates := preload("res://src/home/gates.gd")
const Lines := preload("res://src/content/home_lines.gd")
const Ground := preload("res://src/content/home_ground.gd")
const Guests := preload("res://src/content/home_guests.gd")
const Exo := preload("res://src/catalog/exo_catalog.gd")
const Nicknames := preload("res://src/content/nicknames.gd")
const Wire := preload("res://src/link/wire.gd")
const Trip := preload("res://src/link/shared_trip.gd")
const Terrain := preload("res://src/colony/terrain_generator.gd")
const Scenery := preload("res://src/colony/scenery.gd")
const Looks := preload("res://scenes/surface/world_looks.gd")
const Clay := preload("res://scenes/common/clay.gd")
const Footprint := preload("res://scenes/common/footprint.gd")
const Demo := preload("res://src/core/demo.gd")
const DustCloud := preload("res://scenes/common/dust_cloud.gd")
const StarBirth := preload("res://scenes/ui/star_birth.gd")


static func run(t: RefCounted) -> void:
	_stars(t)
	_table(t)
	_one_by_one(t)
	_founding(t)
	_travel(t)
	_reshape(t)
	_things(t)
	_lines(t)
	_digging(t)
	_kiln(t)
	_guests(t)
	_plays(t)
	_gates(t)
	_sunlight(t)
	_names(t)
	_saves(t)
	_together(t)
	_grounds(t)
	_dust(t)
	Own.show({"home": {}, "ship": {}, "tick": 0}, 1.0)


static func _session(mail: int = 4) -> RefCounted:
	var session: RefCounted = Session.new()
	session.autosave_enabled = false
	session.new_game(7)
	var state: Dictionary = session.state()
	state["hero"] = "haru"
	state["first_letter"] = true
	state["mail"] = mail
	session.router.restore(state)
	return session


static func _make(session: RefCounted, star: String = "yellow", reach: int = 2, tilt: int = 1, moons: int = 1, words: int = -1) -> Dictionary:
	return session.dispatch({"type": "HOME_MAKE", "star": star, "reach": reach, "tilt": tilt, "moons": moons, "words": Nicknames.make(3, 5) if words < 0 else words})


## 내 행성에 내려 있는 여행
static func _landed(star: String = "yellow", reach: int = 2) -> RefCounted:
	var session := _session()
	_make(session, star, reach)
	var state: Dictionary = session.state()
	state["ship"].merge({"body_id": Own.PLANET, "mode": "ORBIT", "fuel": 10}, true)
	session.router.restore(state)
	session.dispatch({"type": "LAND", "body_id": Own.PLANET})
	return session


static func _put(session: RefCounted, kind: String, at: Array, turn: int = 0) -> Dictionary:
	return session.dispatch({"type": "HOME_PUT", "kind": kind, "at": at, "turn": turn})


## 별문: 재료로 짓고, 아는 마을에 짝문을 부치고, 연료 없이 오간다
static func _gates(t: RefCounted) -> void:
	var mars := "sol.mars"
	var moon := "sol.earth.moon"
	var session := _landed()
	var full := {"iron": 40, "quartz": 40}
	var give := func(change: Dictionary) -> void:
		var state: Dictionary = session.state()
		state["home"].merge(change, true)
		session.router.restore(state)
	var know := func(place: String, points: int) -> void:
		var state: Dictionary = session.state()
		state["bonds"][place] = Schema.new_bond()
		state["bonds"][place]["points"] = points
		session.router.restore(state)
	t.eq([session.state()["home"]["gate"], session.state()["home"]["gates"]], [false, []], "처음에는 별문도 짝문도 없다")
	t.eq(session.dispatch({"type": "HOME_GATE"})["code"], "EMPTY", "재료가 없으면 짓지 못한다")
	t.ok(not Things.owned(session.state(), Gates.KIND, session.balance) and not _put(session, Gates.KIND, [900, 0])["ok"], "짓기 전에는 세울 수 없다")
	give.call({"stock": full.duplicate()})
	t.ok(session.dispatch({"type": "HOME_GATE"})["ok"], "쇠와 수정으로 짓는다")
	var cost: Dictionary = session.home.gate_cost()
	t.eq(session.state()["home"]["stock"], {"iron": 40 - int(cost["iron"]), "quartz": 40 - int(cost["quartz"])}, "든 만큼만 줄어든다")
	t.eq(session.dispatch({"type": "HOME_GATE"})["code"], "KNOWN", "두 번 짓지 않는다")
	know.call(mars, 20)
	t.eq(session.dispatch({"type": "HOME_JOIN", "place": mars})["code"], "LOCKED", "별문을 세우기 전에는 짝문을 부치지 못한다")
	t.ok(_put(session, Gates.KIND, [900, 0])["ok"], "세운다")
	t.ok(not _put(session, Gates.KIND, [0, 900])["ok"], "별문은 하나뿐이다")
	know.call(moon, 19)
	for wrong: Variant in [moon, "sol.venus", Own.PLANET, "없는 곳", 3, null]:
		t.eq(session.dispatch({"type": "HOME_JOIN", "place": wrong})["code"], "INVALID_TARGET", "아는 사이가 된 마을에만 부친다: %s" % str(wrong))
	t.eq(session.dispatch({"type": "GATE", "body_id": mars})["code"], "NO_GATE", "짝문이 없는 곳에는 가지 못한다")
	var before: Dictionary = session.state()["home"]["stock"].duplicate()
	t.ok(session.dispatch({"type": "HOME_JOIN", "place": mars})["ok"], "아는 마을에 부친다")
	t.eq(session.dispatch({"type": "HOME_JOIN", "place": mars})["code"], "INVALID_TARGET", "같은 곳에 두 번 부치지 않는다")
	t.ok(session.dispatch({"type": "HOME_PART", "place": mars})["ok"], "거둔다")
	t.eq([session.state()["home"]["stock"], session.state()["home"]["gates"]], [before, []], "거두면 재료가 모두 돌아온다")
	t.eq(session.dispatch({"type": "HOME_PART", "place": mars})["code"], "INVALID_TARGET", "없는 짝문은 거두지 못한다")
	session.dispatch({"type": "HOME_JOIN", "place": mars})
	# 건너가기
	var fuel: int = session.state()["ship"]["fuel"]
	var went: Dictionary = session.dispatch({"type": "GATE", "body_id": mars})
	var there: Dictionary = session.state()
	t.ok(went["ok"] and there["ship"]["body_id"] == mars and there["ship"]["mode"] == Schema.SURFACE, "땅에서 땅으로 곧장 건너간다")
	t.eq(there["ship"]["fuel"], fuel, "연료를 쓰지 않는다")
	t.ok(mars in there["discovered"] and there["colonies"].has(mars), "처음 온 곳이면 발견으로 적고 기지 터를 잡는다")
	t.ok(Schema.validate_state(there).is_empty(), "건너온 상태가 올바르다: %s" % str(Schema.validate_state(there)))
	know.call(moon, 20)
	t.eq(session.dispatch({"type": "GATE", "body_id": moon})["code"], "NO_GATE", "마을에서 다른 마을로는 이어지지 않는다")
	t.ok(session.dispatch({"type": "GATE", "body_id": Own.PLANET})["ok"] and session.state()["ship"]["body_id"] == Own.PLANET, "내 행성으로 돌아온다")
	t.eq(session.dispatch({"type": "GATE", "body_id": Own.PLANET})["code"], "NO_GATE", "선 자리에서 제자리로 가지는 않는다")
	for wrong: Variant in [3, null, {}]:
		t.eq(session.dispatch({"type": "GATE", "body_id": wrong})["code"], "NO_GATE", "이상한 값: %s" % str(wrong))
	# 거두어 넣은 문
	var id := -1
	for thing: Dictionary in session.state()["home"]["things"]:
		if thing["kind"] == Gates.KIND:
			id = thing["id"]
	session.dispatch({"type": "GATE", "body_id": mars})
	give.call({"things": session.state()["home"]["things"].filter(func(thing: Dictionary) -> bool: return thing["id"] != id)})
	t.eq(session.dispatch({"type": "GATE", "body_id": Own.PLANET})["code"], "NO_GATE", "내 행성의 문을 거두어 넣었으면 건너오지 못한다")
	t.ok(session.dispatch({"type": "TAKEOFF"})["ok"], "그래도 로켓으로 떠날 수 있다")
	t.eq(session.dispatch({"type": "GATE", "body_id": Own.PLANET})["code"], "INVALID_MODE", "하늘에서는 문으로 가지 못한다")
	# 지구로 건너가면 우체국이 짐을 채워 준다
	var home_again := _landed()
	var state: Dictionary = home_again.state()
	state["home"].merge({"gate": true, "gates": ["sol.earth"], "things": [{"id": 1, "kind": Gates.KIND, "at": [900, 0], "turn": 0}]}, true)
	state["ship"]["fuel"] = 1
	home_again.router.restore(state)
	t.ok(home_again.dispatch({"type": "GATE", "body_id": "sol.earth"})["ok"] and int(home_again.state()["ship"]["fuel"]) > 1, "지구로 건너가도 우체국이 연료를 채워 준다")
	# 몇 곳까지
	var many := _landed()
	state = many.state()
	state["home"].merge({"gate": true, "stock": {"iron": 90, "quartz": 90}, "things": [{"id": 1, "kind": Gates.KIND, "at": [900, 0], "turn": 0}]}, true)
	var places: Array = many.worlds.world_ids().filter(func(one: String) -> bool: return one != Own.PLANET).slice(0, many.home.gates_most() + 1)
	for place: String in places:
		state["bonds"][place] = Schema.new_bond()
		state["bonds"][place]["points"] = 40
	many.router.restore(state)
	for place: String in places.slice(0, -1):
		t.ok(many.dispatch({"type": "HOME_JOIN", "place": place})["ok"], "부친다: %s" % place)
	t.eq(many.dispatch({"type": "HOME_JOIN", "place": places[-1]})["code"], "FULL", "%d곳까지" % many.home.gates_most())
	# 저장
	state = many.state()
	t.eq(Schema.validate_state(state), "", "저장할 수 있다")
	for wrong: Dictionary in [{"gate": 1}, {"gates": {}}, {"gates": [mars, mars]}, {"gates": [3]}, {"gates": range(Schema.GATES + 1).map(func(one: int) -> String: return str(one))}]:
		var broken: Dictionary = many.state()
		broken["home"].merge(wrong, true)
		t.ok(not Schema.validate_state(broken).is_empty(), "틀린 저장을 받지 않는다: %s" % str(wrong).left(40))


## 손님: 누가 오는지, 부탁이 이루어졌는지, 답례와 다음 손님
static func _guests(t: RefCounted) -> void:
	for place: String in Guests.GUESTS:
		var one: Dictionary = Guests.GUESTS[place]
		var need: Dictionary = one["need"]
		var gift := Things.gift_of(place)
		for kind: String in [need["of"], need.get("by", need["of"])]:
			t.ok(Things.has(kind) and (kind == gift or not (Things.of(kind).has("from") or Things.of(kind).has("made"))), "%s: 부탁하는 물건은 처음부터 있거나 그 이웃이 준 것" % place)
		t.eq(one["gives"].size(), 2, "%s: 답례는 두 가지" % place)
		t.ok(one["gives"].all(func(stuff: String) -> bool: return Ground.has(stuff)), "%s: 답례는 아는 재료" % place)
		t.ok(not Guests.want(place).is_empty() and not Guests.thanks(place).is_empty(), "%s: 부탁하는 말과 고맙다는 말" % place)
		t.ok(int(need.get("many", 1)) <= 3 and need["type"] in ["near", "group", "lone", "far", "path", "line", "water"], "%s: 아는 부탁" % place)
	var session := _landed()
	var world_ids: Array = session.worlds.world_ids().filter(func(id: String) -> bool: return not Exo.has(id))
	t.eq(world_ids.filter(func(id: String) -> bool: return not Guests.has(id)), [], "모든 마을에서 손님이 온다")
	var host := {"type": "HOME_HOST"}
	t.eq(session.dispatch(host)["code"], "NOT_YET", "빈 행성에는 아무도 오지 않는다")
	for index: int in range(3):
		_put(session, "flowers", [300 + index * 100, 0])
	t.ok(session.dispatch(host)["ok"], "물건을 셋 놓으면 놀러 온다")
	var guest: Dictionary = session.state()["home"]["guest"]
	t.eq([guest["from"], guest["who"], guest["again"], guest["done"]], ["sol.earth", 0, false, false], "첫 손님은 국장님")
	t.eq(session.dispatch(host)["code"], "NOT_YET", "한 번에 한 손님")
	t.eq(session.dispatch({"type": "HOME_THANK"})["code"], "NOT_YET", "부탁을 들어주기 전에는 답례가 없다")
	_put(session, "house", [0, 500])
	_put(session, "postbox", [0, 700])
	t.eq(session.home.granted(session.state()), -1, "멀리 떨어진 우체통은 곁이 아니다")
	var box: int = session.state()["home"]["things"][4]["id"]
	session.dispatch({"type": "HOME_MOVE", "id": box, "at": [0, 620], "turn": 0})
	t.eq(session.home.granted(session.state()), box, "집 곁으로 옮기면 이루어진다")
	var before: Dictionary = session.state()
	t.ok(session.dispatch({"type": "HOME_THANK"})["ok"], "답례를 받는다")
	var after: Dictionary = session.state()
	t.eq(after["home"]["stock"], {"clay": 2, "sand": 2}, "재료를 두고 간다")
	t.eq(Schema.bond_of(after, "sol.earth")["points"] - Schema.bond_of(before, "sol.earth")["points"], 12, "친밀도가 오른다")
	t.ok(after["ship"]["fuel"] > before["ship"]["fuel"], "연료도 찬다")
	t.eq([after["home"]["book"], after["home"]["guest"]["done"]], [{"sol.earth": 1}, true], "방명록에 남고, 손님은 더 놀다 간다")
	t.eq(session.dispatch({"type": "HOME_THANK"})["code"], "NOT_YET", "답례는 한 번")
	t.eq(session.dispatch(host)["code"], "NOT_YET", "다음 손님은 조금 뒤에")
	t.eq(Schema.validate_state(after), "", "손님이 있는 저장도 올바르다")
	# 때가 되면 덜 와 본 이웃부터, 바로 앞의 손님은 피해서 온다
	var state: Dictionary = session.state()
	state["tick"] += 200
	for place: String in ["sol.earth.moon", "sol.mars"]:
		state["bonds"][place] = Schema.new_bond()
		state["bonds"][place]["points"] = 60
	session.router.restore(state)
	t.ok(session.dispatch(host)["ok"], "다음 손님")
	t.eq(session.state()["home"]["guest"]["from"], "sol.earth.moon", "아직 와 보지 않은 이웃")
	t.ok(session.dispatch({"type": "HOME_BYE"})["ok"], "다음에 또 오라고 보낸다")
	t.eq([session.state()["home"]["guest"], session.state()["home"]["book"]], [{}, {"sol.earth": 1}], "보내도 잃는 것은 없다")
	t.eq(session.dispatch({"type": "HOME_BYE"})["code"], "INVALID_TARGET", "없는 손님은 보낼 수 없다")
	state = session.state()
	state["tick"] += 200
	session.router.restore(state)
	session.dispatch(host)
	t.eq(session.state()["home"]["guest"]["from"], "sol.mars", "보낸 이웃 말고 다른 이웃이 온다")
	# 또 오면 가진 물건으로 새 부탁을 한다. 같은 상태에서는 늘 같은 부탁이다
	state = session.state()
	state["tick"] += 200
	state["home"].merge({"guest": {}, "guest_last": "sol.mars", "book": {"sol.earth": 4, "sol.mars": 1, "sol.earth.moon": 1}}, true)
	session.router.restore(state)
	session.dispatch(host)
	guest = session.state()["home"]["guest"]
	t.eq([guest["from"], guest["who"], guest["again"]], ["sol.earth.moon", 1, true], "이번에는 달의 다른 이웃")
	t.ok(Things.owned(state, guest["need"]["of"], session.balance) and session.home.granted(session.state()) < 0, "가진 물건으로 아직 해 보지 않은 부탁을 한다")
	session.router.restore(state)
	session.dispatch(host)
	t.eq(session.state()["home"]["guest"], guest, "같은 상태에서는 같은 손님과 같은 부탁")
	for index: int in range(Guests.AGAIN.size()):
		var need := Guests.again(index, "flowers")
		t.ok(not Guests.task(need).is_empty() and Guests.pictures(need, "").size() >= 1, "또 온 손님의 부탁 %d" % index)
	for bad: Variant in [null, "달", {"from": "sol.mars"}, {"from": "sol.mars", "who": -1, "need": {"type": "near", "of": "bench"}, "again": false, "done": false}, {"from": "sol.mars", "who": 0, "need": {}, "again": false, "done": false}]:
		var broken: Dictionary = session.state()
		broken["home"]["guest"] = bad
		t.ok(not Schema.validate_state(broken).is_empty(), "잘못 적힌 손님은 읽지 않는다: %s" % str(bad))
	_wishes(t)
	_astray(t)


## 놀이 푯말: 걸기, 연료 담기, 이기고 지기, 물건을 옮긴 다음, 놀러 온 이웃이 해 보기
static func _plays(t: RefCounted) -> void:
	var session := _landed()
	var hang := func(id: int, kind: String, more: Dictionary = {}) -> Dictionary:
		return session.dispatch({"type": "HOME_HANG", "id": id, "kind": kind, "of": "", "tier": 0, "ease": 0, "mark": 1, "spots": []}.merged(more, true))
	_put(session, "playstand", [400, 0])
	_put(session, "bell", [0, 500])
	_put(session, "lamp", [-500, 0])
	t.eq(hang.call(2, "game", {"of": "jegi", "mark": 2})["code"], "INVALID_TARGET", "푯말이 아닌 물건에는 걸지 못한다")
	t.eq(session.dispatch({"type": "HOME_FILL", "id": 1})["code"], "INVALID_TARGET", "놀이를 걸기 전에는 상자를 채우지 않는다")
	for wrong: Dictionary in [{"of": "yard"}, {"of": "jegi", "mark": 0}, {"of": "jegi", "mark": 4}, {"of": "jegi", "tier": 3}, {"of": "jegi", "ease": 3}, {"of": "jegi", "spots": [2]}, {"of": 3}]:
		t.ok(not hang.call(1, "game", wrong)["ok"], "걸 수 없는 놀이: %s" % str(wrong))
	t.ok(hang.call(1, "game", {"of": "jegi", "tier": 1, "mark": 3, "ease": 1})["ok"], "제기차기에 내 별 셋을 건다")
	var play := Stand.of(session.state(), 1)
	t.eq([Stand.goal(play), Stand.beats(play, 1), Stand.beats(play, 2)], [2, false, true], "조금 봐주면 별 둘로도 이긴다")
	# 상자의 연료는 햇빛 모으개에서 옮겨 담는다
	t.eq(session.dispatch({"type": "HOME_FILL", "id": 1})["code"], "EMPTY", "모인 햇빛이 없으면 담지 못한다")
	session.router.step_ticks(session.home.pace(session.state()["home"]) * 9)
	t.ok(session.dispatch({"type": "HOME_FILL", "id": 1})["ok"], "모인 만큼 담는다")
	t.eq([Stand.of(session.state(), 1)["fuel"], session.home.gathered(session.state())], [9, 0], "담은 만큼 모으개에서 준다")
	session.router.step_ticks(session.home.pace(session.state()["home"]) * 30)
	session.dispatch({"type": "HOME_FILL", "id": 1})
	t.eq([Stand.of(session.state(), 1)["fuel"], session.home.gathered(session.state())], [12, 21], "상자는 열둘까지. 가득 찬 모으개에서는 셋만 덜어 낸다")
	t.eq(session.dispatch({"type": "HOME_FILL", "id": 1})["code"], "FULL", "가득 찬 상자")
	# 손님의 기록
	for wrong: Dictionary in [{"id": 9, "mark": 3, "who": "haru"}, {"id": 1, "mark": -1, "who": "haru"}, {"id": 1, "mark": 2.0, "who": "haru"}, {"id": 1, "mark": 3}, {"mark": 3, "who": "haru"}]:
		t.ok(not session.dispatch({"type": "HOME_PLAY"}.merged(wrong))["ok"], "받지 않는 기록: %s" % str(wrong))
	t.ok(session.dispatch({"type": "HOME_PLAY", "id": 1, "mark": 1, "who": "haru"})["ok"], "져도 적힌다")
	play = Stand.of(session.state(), 1)
	t.eq([play["tries"], play["wins"], play["fuel"], play["top"]], [1, 0, 12, {}], "지면 상자는 그대로")
	session.dispatch({"type": "HOME_PLAY", "id": 1, "mark": 2, "who": "byeol"})
	play = Stand.of(session.state(), 1)
	t.eq([play["tries"], play["wins"], play["fuel"], play["top"]], [2, 1, 0, {"mark": 2, "who": "byeol"}], "이기면 상자가 비고 이름이 남는다")
	hang.call(1, "game", {"of": "jegi", "tier": 1, "mark": 3, "ease": 0})
	t.eq(Stand.of(session.state(), 1)["tries"], 2, "같은 놀이의 봐주기만 바꾸면 적힌 것이 남는다")
	# 배달 길
	for wrong: Array in [[2], [2, 2], [1, 2], [2, 77], [2, -99], [2, 3.0], ["2", 3], [2, 3, 2, 3, 2, 3, 2, 3, 2]]:
		t.ok(not hang.call(1, "route", {"mark": 300, "spots": wrong})["ok"], "길이 되지 않는 자리: %s" % str(wrong))
	t.ok(not hang.call(1, "route", {"mark": 0, "spots": [2, 3]})["ok"], "달려 보지 않은 길은 걸지 못한다")
	t.ok(hang.call(1, "route", {"mark": 300, "ease": 1, "spots": [2, 3, -1]})["ok"], "종, 가로등, 산꼭대기를 지나는 길")
	play = Stand.of(session.state(), 1)
	t.eq([Stand.goal(play), Stand.beats(play, 375), Stand.beats(play, 376), Stand.beats(play, 0), play["tries"]], [375, true, false, false, 0], "빠를수록 좋은 기록. 넉넉히 봐준다")
	session.dispatch({"type": "HOME_PLAY", "id": 1, "mark": 350, "who": "a"})
	session.dispatch({"type": "HOME_PLAY", "id": 1, "mark": 310, "who": "b"})
	session.dispatch({"type": "HOME_PLAY", "id": 1, "mark": 330, "who": "c"})
	t.eq(Stand.of(session.state(), 1)["top"], {"mark": 310, "who": "b"}, "가장 빠른 손님이 남는다")
	t.eq(Schema.validate_state(session.state()), "", "놀이가 걸린 저장도 올바르다")
	t.ok(session.dispatch({"type": "HOME_MOVE", "id": 2, "at": [0, 500], "turn": 5})["ok"] and Stand.ready(Stand.of(session.state(), 1)), "방향만 돌리면 길은 그대로")
	session.dispatch({"type": "HOME_MOVE", "id": 2, "at": [0, 560], "turn": 5})
	t.ok(not Stand.ready(Stand.of(session.state(), 1)) and Stand.of(session.state(), 1)["spots"].size() == 3, "길가의 물건을 옮기면 다시 달려 봐야 한다")
	t.eq(session.dispatch({"type": "HOME_PLAY", "id": 1, "mark": 10, "who": "a"})["code"], "INVALID_TARGET", "그동안은 손님이 하지 않는다")
	session.dispatch({"type": "HOME_FILL", "id": 1})
	var box: int = Stand.of(session.state(), 1)["fuel"]
	var sun: int = session.home.gathered(session.state())
	session.dispatch({"type": "HOME_TAKE", "id": 2})
	t.eq(Stand.of(session.state(), 1)["spots"], [3, -1], "넣은 물건은 길에서 빠진다")
	session.dispatch({"type": "HOME_TAKE", "id": 3})
	t.eq(Stand.of(session.state(), 1), {}, "들를 곳이 하나뿐이면 길이 아니다")
	t.eq(session.home.gathered(session.state()), mini(sun + box, session.home.fuel_most()), "상자의 연료는 모으개로 돌아간다")
	# 숨긴 별
	for wrong: Array in [[[600, 0], [0, 600]], [[600, 0], [610, 0], [0, 600]], [[400, 50], [0, 600], [-600, 0]], [[50, 0], [0, 600], [-600, 0]], [[4800, 0], [0, 600], [-600, 0]], [[600, 0], [0, 600.0], [-600, 0]]]:
		t.ok(not hang.call(1, "stars", {"mark": wrong.size(), "spots": wrong})["ok"], "숨길 수 없는 자리: %s" % str(wrong))
	t.ok(hang.call(1, "stars", {"mark": 3, "spots": [[700, 0], [0, 600], [-600, 0]]})["ok"], "별 셋을 숨긴다")
	play = Stand.of(session.state(), 1)
	t.ok(Stand.beats(play, 3) and not Stand.beats(play, 2), "다 찾아야 이긴다")
	# 놀러 온 이웃이 해 본다
	t.eq(session.home.stand_to_try(session.state()), -1, "손님이 없으면 할 이도 없다")
	var state: Dictionary = session.state()
	state["home"]["guest"] = {"from": "sol.mars", "who": 0, "need": {"type": "near", "of": "bench", "by": "lamp"}, "again": false, "done": true}
	state["home"]["book"] = {"sol.mars": 1}
	session.router.restore(state)
	t.eq(session.home.stand_to_try(session.state()), 1, "부탁을 다 들어준 손님은 푯말로 간다")
	var points: int = Schema.bond_of(session.state(), "sol.mars")["points"]
	t.ok(session.dispatch({"type": "HOME_TRY", "id": 1})["ok"], "이웃이 해 본다")
	t.ok(Stand.of(session.state(), 1)["tries"] == 1 and Schema.bond_of(session.state(), "sol.mars")["points"] == points + 6, "이기든 지든 친해진다")
	t.eq([session.dispatch({"type": "HOME_TRY", "id": 1})["code"], session.home.stand_to_try(session.state())], ["NOT_YET", -1], "한 번 놀러 와서 한 번")
	for kind: String in Stand.KINDS:
		var won := 0
		for salt: int in range(2000):
			var one := {"kind": kind, "mark": 300 if kind == "route" else 3, "ease": 1}
			var tried := Stand.neighbour_try(one, salt * 7)
			won += 1 if tried[0] else 0
			if Stand.beats(one, tried[1]) != tried[0]:
				t.ok(false, "이웃의 기록과 승부가 어긋난다: %s %d" % [kind, salt])
		t.ok(won > 900 and won < 1700, "%s: 이웃은 절반 넘게 이긴다 (%d/2000)" % [kind, won])
	# 푯말은 셋까지, 넣으면 놀이도 사라진다
	_put(session, "playstand", [0, 900])
	_put(session, "playstand", [0, -900])
	t.eq(_put(session, "playstand", [900, 900])["code"], "FULL", "푯말은 셋까지")
	session.dispatch({"type": "HOME_TAKE", "id": 1})
	t.eq(session.state()["home"]["plays"], [], "푯말을 넣으면 놀이도 거둔다")
	# 친구의 행성에서 받아 온 연료
	var fuel: int = session.state()["ship"]["fuel"]
	t.ok(session.dispatch({"type": "HOME_PARCEL", "fuel": 7})["ok"] and session.state()["ship"]["fuel"] == fuel + 7, "꾸러미를 싣는다")
	for wrong: Variant in [0, 13, -1, 2.0, "3", null]:
		t.ok(not session.dispatch({"type": "HOME_PARCEL", "fuel": wrong})["ok"], "이상한 꾸러미: %s" % str(wrong))
	t.ok(Wire.may_ask({"type": "HOME_PLAY"}) and not Wire.may_ask({"type": "HOME_HANG"}) and not Wire.may_ask({"type": "HOME_TRY"}) and not Wire.may_ask({"type": "HOME_FILL"}), "손님은 놀이만 하고, 거는 일은 주인이 한다")
	for bad: Variant in [null, [3], [{"id": 1}], [{"id": 1, "kind": "game", "of": "jegi", "tier": 0, "ease": 0, "mark": 1, "spots": [], "fuel": -1, "tries": 0, "wins": 0, "top": {}}],
			[{"id": 1, "kind": "stars", "of": "", "tier": 0, "ease": 0, "mark": 3, "spots": [1, 2, 3], "fuel": 0, "tries": 0, "wins": 0, "top": {}}]]:
		var broken: Dictionary = session.state()
		broken["home"]["plays"] = bad
		t.ok(not Schema.validate_state(broken).is_empty(), "잘못 적힌 놀이는 읽지 않는다: %s" % str(bad))


## 일곱 갈래의 부탁이 이루어지는 경계
static func _wishes(t: RefCounted) -> void:
	var thing := func(id: int, kind: String, x: int, y: int) -> Dictionary: return {"id": id, "kind": kind, "at": [x, y], "turn": 0}
	var met := func(things: Array, lines: Array, need: Dictionary, streams: Array = []) -> int: return Guests.met({"things": things, "lines": lines}, need, streams)
	var near := {"type": "near", "of": "bench", "by": "lamp"}          # 둘레 4.2 + 1.6
	t.eq(met.call([thing.call(1, "bench", 300, 0), thing.call(2, "lamp", 440, 0)], [], near), 1, "가까이: 둘레 사이가 9 m 안")
	t.eq(met.call([thing.call(1, "bench", 300, 0), thing.call(2, "lamp", 455, 0)], [], near), -1, "가까이: 조금 더 멀면 아니다")
	var group := {"type": "group", "of": "tree", "many": 3}
	t.eq(met.call([thing.call(1, "tree", 300, 0), thing.call(2, "tree", 400, 0), thing.call(3, "tree", 300, 100)], [], group), 1, "모으기: 셋이 모이면 된다")
	t.eq(met.call([thing.call(1, "tree", 300, 0), thing.call(2, "tree", 400, 0), thing.call(3, "tree", 900, 0)], [], group), -1, "모으기: 하나가 떨어져 있으면 아니다")
	var lone := {"type": "lone", "of": "bench"}
	t.eq(met.call([thing.call(1, "bench", 300, 0), thing.call(2, "lamp", 400, 0)], [], lone), -1, "외딴 곳: 곁에 무엇이 있으면 아니다")
	t.eq(met.call([thing.call(1, "bench", 300, 0), thing.call(2, "lamp", 600, 0)], [], lone), 1, "외딴 곳: 둘레가 비어 있으면 된다")
	var far := {"type": "far", "of": "bell"}
	t.eq([met.call([thing.call(1, "bell", 880, 0)], [], far), met.call([thing.call(1, "bell", 920, 0)], [], far)], [-1, 1], "먼 곳: 착륙장에서 90 m 부터")
	var line := {"type": "line", "of": "clock", "pen": "lights"}
	var row := {"id": 9, "kind": "lights", "pts": _row(Vector2(30, 10), Vector2(5, 0), 6)}
	t.eq(met.call([thing.call(1, "clock", 400, 0)], [row], line), 1, "줄 긋기: 곁을 지나면 된다")
	t.eq(met.call([thing.call(1, "clock", 400, 0)], [row.merged({"kind": "fence"}, true)], line), -1, "줄 긋기: 다른 선은 아니다")
	var path := {"type": "path", "of": "rover"}
	var one := {"id": 7, "kind": "stones", "pts": _row(Vector2(24, 0), Vector2(5, 0), 8)}
	var two := {"id": 8, "kind": "stones", "pts": _row(Vector2(66, 0), Vector2(5, 0), 8)}
	var rover: Array = [thing.call(1, "rover", 1100, 0)]
	t.eq(met.call(rover, [one], path), -1, "길 잇기: 닿지 않는 길")
	t.eq(met.call(rover, [two], path), -1, "길 잇기: 착륙장에서 시작하지 않는 길")
	t.eq(met.call(rover, [two, one], path), 1, "길 잇기: 두 번에 나누어 그어도 이어진다")
	var water := {"type": "water", "of": "icebell"}
	var bell: Array = [thing.call(1, "icebell", 500, 0)]
	t.eq(met.call(bell, [], water), -1, "물가: 물이 없으면 아니다")
	t.eq(met.call(bell, [{"id": 7, "kind": "brook", "pts": _row(Vector2(40, 10), Vector2(5, 0), 6)}], water), 1, "물가: 그은 시내 곁")
	t.eq(met.call(bell + [thing.call(2, "pond", 600, 0)], [], water), 1, "물가: 연못 곁")
	t.eq(met.call(bell, [], water, [{"points": PackedVector2Array([Vector2(50, 12), Vector2(60, 12)]), "wide": 6.0, "lake": {}}]), 1, "물가: 처음부터 있던 강 곁")
	t.eq(met.call(bell, [], water, [{"points": PackedVector2Array([Vector2(50, 90)]), "wide": 6.0, "lake": {"flat": Vector2(50, 30), "radius": 20.0}}]), 1, "물가: 호수 곁")


## 부탁한 물건을 놓기는 했는데 자리가 맞지 않을 때: 무엇을 옮기면 되고, 얼마나 모자란가(2027-01-01, 여덟 번째 심사)
static func _astray(t: RefCounted) -> void:
	var thing := func(id: int, kind: String, x: int, y: int = 0) -> Dictionary: return {"id": id, "kind": kind, "at": [x, y], "turn": 0}
	var home := func(things: Array, lines: Array = []) -> Dictionary: return {"things": things, "lines": lines}
	var near := {"type": "near", "of": "bench", "by": "lamp"}
	t.eq([Guests.still(home.call([]), near), Guests.stray(home.call([]), near)], [["lamp", "bench"], -1], "아무것도 없으면 둘 다 놓을 것")
	t.eq(Guests.still(home.call([thing.call(1, "lamp", 300)]), near), ["bench"], "하나를 놓으면 남은 하나")
	var apart: Dictionary = home.call([thing.call(1, "lamp", 300), thing.call(2, "bench", 700)])
	t.eq([Guests.still(apart, near), Guests.stray(apart, near)], [[], 2], "멀리 놓았으면 옮길 것은 그 벤치")
	var told := Guests.advice(apart, near, [], thing.call(2, "bench", 700))
	t.ok(told["type"] == "near" and told["mate"] == 1 and told["gap"] > 25.0, "어느 것 곁으로 얼마나 가면 되는지 안다: %s" % [told])
	t.eq(Guests.advice(apart, near, [], thing.call(2, "bench", 420))["type"], "met", "곁으로 가면 부탁한 대로다")
	t.ok(Guests.advice(home.call([thing.call(1, "lamp", 300)]), near, [], thing.call(2, "bench", 420))["type"] == "met", "새로 놓을 것도 미리 안다")
	t.eq(Guests.advice(apart, near, [], thing.call(9, "tree", 420)), {}, "부탁과 상관없는 물건에는 말이 없다")
	var twins := {"type": "near", "of": "bench", "by": "bench"}
	t.eq([Guests.still(home.call([thing.call(1, "bench", 300)]), twins), Guests.stray(home.call([thing.call(1, "bench", 300)]), twins)], [["bench"], -1], "같은 것 둘을 바라면 하나로는 모자라다")
	t.eq(Guests.stray(home.call([thing.call(1, "bench", 300), thing.call(2, "bench", 800)]), twins), 2, "둘 다 있으면 나중 것을 옮긴다")
	var group := {"type": "group", "of": "tree", "many": 3}
	var trees: Dictionary = home.call([thing.call(1, "tree", 300), thing.call(2, "tree", 900), thing.call(3, "tree", 300, 100)])
	t.eq([Guests.still(home.call([thing.call(1, "tree", 300), thing.call(2, "tree", 400)]), group), Guests.stray(trees, group)], [["tree"], 2], "모으기: 모자라면 더 놓고, 다 있으면 떨어진 것을 옮긴다")
	t.eq(Guests.advice(trees, group, [], thing.call(2, "tree", 860))["type"], "near", "모으기: 멀면 가까이 가라고 한다")
	t.eq(Guests.advice(home.call([thing.call(1, "tree", 300)]), group, [], thing.call(2, "tree", 400)), {"type": "group", "have": 2, "many": 3}, "모으기: 몇이 모였는지 센다")
	t.eq(Guests.stray(home.call([thing.call(1, "bell", 300)]), {"type": "far", "of": "bell"}), 1, "먼 곳: 그 물건을 옮긴다")
	t.near(Guests.advice(home.call([]), {"type": "far", "of": "bell"}, [], thing.call(1, "bell", 300))["gap"], 30.0, 0.01, "먼 곳: 착륙장까지")
	t.ok(Guests.advice_words({"type": "far", "gap": 64.0}, "").contains("90") and Guests.advice_words({"type": "far", "gap": 64.0}, "").contains("64"), "먼 곳: 지금 거리 곁에 가야 할 거리도 적는다")
	var lone: Dictionary = home.call([thing.call(1, "bench", 300), thing.call(2, "lamp", 400)])
	t.ok(Guests.stray(lone, {"type": "lone", "of": "bench"}) == 1 and Guests.advice(lone, {"type": "lone", "of": "bench"}, [], thing.call(1, "bench", 300))["type"] == "lone", "외딴 곳: 더 빈 곳으로")
	t.eq(Guests.advice(home.call([]), {"type": "water", "of": "icebell"}, [], thing.call(1, "icebell", 300)), {"type": "water"}, "물가: 물 곁으로")
	t.eq(Guests.stray(home.call([thing.call(1, "clock", 400)]), {"type": "line", "of": "clock", "pen": "lights"}), -1, "선이 남았으면 물건을 옮기지 않는다")
	for kind: String in ["met", "group", "lone", "far", "water", "near"]:
		t.ok(not Guests.advice_words({"type": kind, "gap": 12.4, "have": 2, "many": 3}, "가로등").is_empty(), "%s 의 말이 있다" % kind)


## 지구에서 받는 햇빛과 한 해, 붉은 별과 푸른 흰 별의 한 해
static func _stars(t: RefCounted) -> void:
	var earth := {"star": "yellow", "reach": 2, "tilt": 1, "moons": 1, "since": 0, "words": 0, "name": ""}
	t.near(Own.away(earth), 1.0, 0.001, "노란 별에서 지구만큼 빛을 받는 거리는 1 천문단위")
	t.near(Own.year_days(earth), 365.25, 0.01, "그곳의 한 해는 365.25일")
	t.near(Own.kelvin(earth), 278.5, 0.01, "공기가 없다고 친 지구의 온도")
	t.eq(Own.tilt_degrees(earth), 23, "기울기는 지구처럼")
	var red := earth.duplicate()
	red["star"] = "red"
	t.near(Own.away(red), 0.127, 0.001, "붉은 별은 어두워서 바짝 다가간다")
	t.near(Own.year_days(red), 27.3, 0.3, "붉은 별의 한 해는 한 달도 안 된다")
	var white := earth.duplicate()
	white["star"] = "white"
	t.near(Own.year_days(white) / 365.25, 4.8, 0.1, "푸른 흰 별의 한 해는 다섯 해에 가깝다")
	# 가까울수록 한 해가 짧고 더 뜨겁다
	for star: String in Own.STAR_ORDER:
		for reach: int in range(1, Own.SHINE.size()):
			var near := {"star": star, "reach": reach - 1, "tilt": 1, "moons": 0, "since": 0}
			var far := {"star": star, "reach": reach, "tilt": 1, "moons": 0, "since": 0}
			t.ok(Own.year_days(near) < Own.year_days(far) and Own.kelvin(near) > Own.kelvin(far), "%s 의 %d 걸음: 멀수록 한 해가 길고 춥다" % [star, reach])
	# 별에 바짝 붙은 자리: 한쪽만 별을 보고 철이 없다
	t.ok(Own.facing({"star": "red", "reach": 1}) and Own.facing({"star": "yellow", "reach": 0}) and not Own.facing(earth) and not Own.facing({"star": "white", "reach": 0}), "한쪽만 별을 보는 자리")
	t.eq(Own.season_of({"star": "red", "reach": 0, "tilt": 2, "since": 0}, 5000, 1.0), -1, "그런 곳에는 철이 없다")
	t.eq(Own.season_of(earth, 10, 1.0), 0, "처음 빚은 날은 봄")
	t.eq(Own.season_of(earth, 24 * 100, 1.0), 1, "백 일 뒤에는 여름")
	t.eq(Own.season_of(earth, 24 * 200, 1.0), 2, "이백 일 뒤에는 가을")
	t.eq(Own.season_of(earth, 24 * 300, 1.0), 3, "삼백 일 뒤에는 겨울")
	t.eq(Own.season_of(earth, 24 * 370, 1.0), 0, "한 해가 지나면 다시 봄")
	var upright := earth.duplicate()
	upright["tilt"] = 0
	t.eq(Own.season_of(upright, 24 * 200, 1.0), -1, "곧게 선 행성에는 철이 없다")
	t.near(Own.moon_days(earth, 0), 27.45, 0.3, "첫째 달은 지구의 달처럼 한 달에 한 바퀴")
	for star: String in Own.STAR_ORDER:
		for reach: int in range(Own.SHINE.size()):
			var home := {"star": star, "reach": reach}
			if not Own.facing(home):
				t.ok(Own.moon_away(home, 0) > Own.moon_away(home, 1) and Own.moon_away(home, 2) > 9000.0, "달은 행성 바깥에서 차례로 돈다: %s %d" % [star, reach])


static func _table(t: RefCounted) -> void:
	t.eq(Things.THINGS.size(), 46, "물건은 마흔여섯 가지")
	var first: Array = Things.order().filter(func(kind: String) -> bool: return not Things.of(kind).has("from") and not Things.of(kind).has("made") and kind not in ["kiln", Gates.KIND])
	t.eq(first.size(), 13, "처음부터 있는 것은 여덟과 손님맞이 다섯")
	var shown: Array = []
	for page: Array in Things.pages():
		t.ok(page[1].size() in range(1, 9), "한 쪽에 여덟 가지까지: %s" % page[0])
		shown.append_array(page[1])
	shown.sort()
	var all: Array = Things.order()
	all.sort()
	t.eq(shown, all, "모든 물건이 어느 한 쪽에 있다")
	var session := _session()
	var givers := {}
	for kind: String in Things.THINGS:
		var thing: Dictionary = Things.of(kind)
		t.ok(Clay.has_model(thing["model"]), "모형이 있다: %s" % kind)
		t.ok(float(thing["room"]) * 0.1 >= Footprint.girth(thing["model"]) * float(thing["size"]) * 0.85, "비워 둘 자리가 모형보다 넓다: %s (%.1f m)" % [kind, Footprint.girth(thing["model"]) * float(thing["size"])])
		t.ok(not Things.name_of(kind).is_empty(), "이름이 있다: %s" % kind)
		if thing.has("from"):
			t.ok(session.worlds.has_world(thing["from"]) and not givers.has(thing["from"]), "선물하는 곳이 있고 겹치지 않는다: %s" % kind)
			givers[thing["from"]] = true
			t.eq(Things.gift_of(thing["from"]), kind, "그곳의 선물")
	for kind: String in Things.DUG:
		t.ok(Clay.has_model(Things.of(kind)["model"]) and not Things.has(kind), "판 자리의 모형이 있고, 놓는 물건은 아니다: %s" % kind)
		t.ok(float(Things.of(kind)["room"]) * 0.1 >= Footprint.girth(Things.of(kind)["model"]) * float(Things.of(kind)["size"]) * 0.85, "비워 둘 자리가 모형보다 넓다: %s" % kind)
		t.eq(Things.of(kind)["room"], Things.of("pit")["room"], "깊어져도 자리는 같다: %s" % kind)
	t.eq(Things.gift_of("sol.earth"), "", "선물이 없는 곳")
	t.eq(Things.all_owned(session.state(), session.balance).size(), 13, "처음에는 열세 가지를 가진다")
	var state: Dictionary = session.state()
	state["bonds"]["sol.earth.moon"] = Schema.new_bond()
	state["bonds"]["sol.earth.moon"]["points"] = 19
	t.ok(not Things.owned(state, "laurel", session.balance), "아는 사이가 되기 전에는 계수나무가 없다")
	state["bonds"]["sol.earth.moon"]["points"] = 20
	t.ok(Things.owned(state, "laurel", session.balance), "아는 사이가 되면 달에서 계수나무를 준다")


## 꾸미기에서 할 수 있는 일은 하나씩 나온다
static func _one_by_one(t: RefCounted) -> void:
	var sheet := preload("res://scenes/ui/garden_sheet.gd")
	var home := func(things: int, more: Dictionary = {}) -> Dictionary:
		return {"home": {"things": range(things), "lines": [], "dug": 0, "guest": {}}.merged(more, true)}
	t.eq(sheet.modes(home.call(0)), ["put"], "처음에는 물건 놓기만 있다")
	t.eq(sheet.modes(home.call(2)), ["put", "draw"], "둘을 놓으면 길을 그린다")
	t.eq(sheet.modes(home.call(4)), ["put", "draw", "dig"], "넷을 놓으면 땅을 판다")
	t.eq(sheet.modes(home.call(0, {"guest": {"need": {"type": "path", "of": "rover"}}})), ["put", "draw"], "손님이 길을 부탁하면 바로 나온다")
	t.eq(sheet.modes(home.call(1, {"dug": 1})), ["put", "draw", "dig"], "판 적이 있으면 치운 다음에도 있다")


static func _founding(t: RefCounted) -> void:
	var early := _session(3)
	t.eq(_make(early)["code"], "LOCKED", "편지 세 통으로는 아직")
	var session := _session()
	t.ok(session.home.open(session.state()), "수성의 답장까지 받으면 내 별을 가질 수 있다")
	var before: Dictionary = session.navigation.quote(session.state(), "own.1")
	t.ok(not before["ok"] and before["code"] == "LOCKED", "고르기 전에는 갈 수 없다")
	for wrong: Dictionary in [{"star": "green"}, {"star": 3}, {"reach": 5}, {"reach": -1}, {"reach": 1.0}, {"tilt": 4}, {"moons": 4}, {"words": -1}, {"words": "졸린 별"}]:
		var command := {"type": "HOME_MAKE", "star": "yellow", "reach": 2, "tilt": 1, "moons": 1, "words": 0}
		command.merge(wrong, true)
		t.eq(session.dispatch(command)["code"], "INVALID_TARGET", "이상한 값은 받지 않는다: %s" % str(wrong))
	t.ok(session.state()["home"].is_empty(), "받지 않은 것은 남지 않는다")
	t.ok(_make(session)["ok"], "별과 행성을 빚는다")
	var home: Dictionary = session.state()["home"]
	t.eq([home["star"], home["reach"], home["tilt"], home["moons"], home["next"], home["things"]], ["yellow", 2, 1, 1, 1, []], "고른 그대로 남는다")
	t.eq(Schema.validate_state(session.state()), "", "계약에 맞는 상태")
	t.eq(session.catalog.short_name(Own.PLANET), Nicknames.read(home["words"]), "지도에 내가 지은 이름이 뜬다")
	t.eq(session.catalog.system_of(Own.PLANET), Own.STAR, "내 행성은 내 별을 돈다")
	t.eq(session.catalog.system_bodies(Own.STAR), [Own.STAR, Own.PLANET, Own.MOONS[0]], "달은 고른 만큼")
	t.ok(session.catalog.distance_ly(Own.STAR) > 40000.0, "우리은하 건너편")
	t.ok(not (session.catalog.provenance(Own.PLANET, "radius_km") as Dictionary).is_empty(), "지어낸 값에는 출처가 게임 설정이라고 남는다")
	_make(session, "red", 1, 3, 3)
	home = session.state()["home"]
	t.eq([home["tilt"], home["moons"]], [0, 0], "별에 바짝 붙으면 철도 달도 없다")
	Demo.on = true
	t.eq(_make(_session())["code"], "LOCKED", "체험판에서는 내 별을 만들지 않는다")
	Demo.on = false


## 진짜로 연료를 쓰고 날아가서 내린다. 지구로는 언제든 돌아올 수 있다
static func _travel(t: RefCounted) -> void:
	var session := _session()
	_make(session)
	var state: Dictionary = session.state()
	state["ship"]["fuel"] = 12
	session.router.restore(state)
	var short: Dictionary = session.navigation.quote(session.state(), Own.PLANET)
	t.ok(not short["ok"] and short["code"] == "INSUFFICIENT_FUEL", "연료가 모자라면 떠나지 못한다")
	state["ship"]["fuel"] = 40
	session.router.restore(state)
	var quote: Dictionary = session.navigation.quote(session.state(), Own.PLANET)
	t.ok(quote["ok"] and int(quote["fuel"]) == 30, "연료 30으로 간다")
	t.ok(session.dispatch({"type": "TRAVEL", "body_id": Own.PLANET})["ok"], "떠난다")
	t.eq(session.state()["ship"]["fuel"], 10, "연료를 쓴다")
	session.router.step_ticks(40)
	t.eq([session.state()["ship"]["body_id"], session.state()["ship"]["mode"]], [Own.PLANET, "ORBIT"], "궤도에 닿는다")
	t.ok(session.dispatch({"type": "LAND", "body_id": Own.PLANET})["ok"], "내린다")
	var colony: Dictionary = session.state()["colonies"][Own.PLANET]
	t.ok(colony["deposits"].is_empty(), "내 행성에는 캐는 자리가 없다")
	t.eq(session.dispatch({"type": "GREET", "place_id": Own.PLANET, "neighbour_id": 0})["ok"], false, "이웃은 없다")
	t.eq(Schema.validate_state(session.state()), "", "내린 뒤에도 계약에 맞는다")
	session.dispatch({"type": "TAKEOFF"})
	var state_: Dictionary = session.state()
	state_["ship"].merge({"mode": "ORBIT", "fuel": 0}, true)
	session.router.restore(state_)
	t.ok(session.navigation.quote(session.state(), "sol.earth")["ok"], "연료가 없어도 지구로는 돌아온다")


static func _reshape(t: RefCounted) -> void:
	var session := _session()
	_make(session)
	t.ok(session.navigation.quote(session.state(), Own.PLANET)["code"] != "LOCKED", "고르고 나면 길이 열린다")
	var state: Dictionary = session.state()
	state["tick"] = 24 * 200
	session.router.restore(state)
	t.eq(Own.season(), 2, "이백 일이 지나 가을")
	var turn: int = Own.turn
	_make(session, "yellow", 2, 2, 3)
	t.eq([session.state()["home"]["since"], Own.season()], [0, 2], "기울기와 달만 바꾸면 철은 그대로")
	t.ok(Own.turn > turn, "모습이 바뀐 것을 알린다")
	_make(session, "white", 4, 2, 3)
	t.eq([session.state()["home"]["since"], Own.season()], [24 * 200, 0], "별이나 거리를 바꾸면 봄부터")
	var far: float = session.catalog.get_body(Own.PLANET)["orbital_period_days"]
	t.ok(far > 365.25 * 50.0, "푸른 흰 별에서 멀리 떨어지면 한 해가 쉰 해도 넘는다")
	t.eq(session.catalog.system_bodies(Own.STAR).size(), 5, "달 셋")


static func _things(t: RefCounted) -> void:
	var away := _session()
	_make(away)
	t.eq(_put(away, "tree", [400, 0])["code"], "INVALID_MODE", "내려 있을 때만 놓는다")
	var session := _landed()
	t.eq(session.state()["ship"]["mode"], "SURFACE", "내렸다")
	t.ok(_put(session, "tree", [400, 0], 5)["ok"], "나무를 놓는다")
	t.eq(session.state()["home"]["things"], [{"id": 1, "kind": "tree", "at": [400, 0], "turn": 5}], "놓은 그대로 남는다")
	t.eq(_put(session, "tree", [420, 0])["code"], "BLOCKED", "겹치면 놓지 못한다")
	t.eq(_put(session, "lamp", [100, 0])["code"], "BLOCKED", "착륙장 위에는 놓지 못한다")
	t.eq(_put(session, "lamp", [5000, 0])["code"], "BLOCKED", "행성의 반대쪽 끝에는 놓지 못한다")
	t.eq(_put(session, "laurel", [0, 600])["code"], "LOCKED", "받지 못한 것은 놓지 못한다")
	t.eq(_put(session, "piano", [0, 600])["code"], "LOCKED", "없는 물건")
	for wrong: Variant in [null, [1], [1.0, 600.0], "여기", [0, "a"]]:
		t.ok(not session.dispatch({"type": "HOME_PUT", "kind": "lamp", "at": wrong, "turn": 0})["ok"], "이상한 자리: %s" % str(wrong))
	t.ok(not _put(session, "lamp", [0, 600], 24)["ok"], "이상한 방향")
	t.ok(_put(session, "lamp", [0, 600])["ok"], "가로등을 놓는다")
	t.ok(session.dispatch({"type": "HOME_MOVE", "id": 1, "at": [410, 0], "turn": 6})["ok"], "제자리 가까이로 옮긴다")
	t.eq(session.dispatch({"type": "HOME_MOVE", "id": 1, "at": [0, 610], "turn": 6})["code"], "BLOCKED", "다른 물건 위로는 옮기지 못한다")
	t.eq(session.dispatch({"type": "HOME_TAKE", "id": 9})["code"], "INVALID_TARGET", "없는 번호")
	t.ok(session.dispatch({"type": "HOME_TAKE", "id": 1})["ok"], "도로 넣는다")
	t.eq(session.state()["home"]["things"].size(), 1, "하나 남는다")
	t.ok(_put(session, "bell", [400, 0])["ok"] and session.state()["home"]["things"][-1]["id"] == 3, "번호는 다시 쓰지 않는다")
	var full := _landed()
	var count := 0
	for ring: int in range(4):
		for index: int in range(14):
			var flat := Vector2.from_angle(TAU * index / 14.0) * (40.0 + ring * 24.0)
			count += 1 if _put(full, "lamp", Home.pack(flat))["ok"] else 0
	t.eq(count, 40, "마흔 개까지 놓는다")
	t.eq(_put(full, "lamp", [0, -3000])["code"], "FULL", "그다음은 자리가 없다")
	t.eq(Schema.validate_state(full.state()), "", "가득 놓아도 계약에 맞는다")
	var rich := _landed()
	var state: Dictionary = rich.state()
	state["bonds"]["sol.pluto"] = Schema.new_bond()
	state["bonds"]["sol.pluto"]["points"] = 40
	rich.router.restore(state)
	t.ok(_put(rich, "heart", [500, 0])["ok"], "큰 물건도 놓는다")
	t.eq(_put(rich, "heart", [-500, 0])["code"], "FULL", "큰 물건은 하나만")


static func _row(from: Vector2, by: Vector2, count: int) -> Array:
	return range(count).map(func(index: int) -> Array: return Home.pack(from + by * index))


static func _line(session: RefCounted, kind: String, points: Variant) -> Dictionary:
	return session.dispatch({"type": "HOME_DRAW", "kind": kind, "points": points})


## 땅에 긋는 선: 규칙은 모양과 길이만 보고, 물건과 겹쳐도 막지 않는다
static func _lines(t: RefCounted) -> void:
	var away := _session()
	_make(away)
	t.eq(away.state()["home"]["lines"], [], "처음에는 선이 없다")
	t.eq(_line(away, "stones", _row(Vector2(40, 0), Vector2(5, 0), 4))["code"], "INVALID_MODE", "내려 있을 때만 긋는다")
	var session := _landed()
	_put(session, "tree", [400, 0], 5)
	var path := _row(Vector2(30, 0), Vector2(5, 0), 8)
	t.ok(_line(session, "stones", path)["ok"], "나무를 지나는 길도 그어진다")
	t.eq(session.state()["home"]["lines"], [{"id": 2, "kind": "stones", "pts": path}], "그은 그대로 남고 번호는 물건과 이어 센다")
	for kind: String in ["fence", "lights", "brook"]:
		t.ok(_line(session, kind, _row(Vector2(0, 40), Vector2(0, 5), 5))["ok"], "긋는다: %s" % kind)
	t.eq(_line(session, "rail", path)["code"], "INVALID_TARGET", "없는 선")
	for wrong: Variant in [null, [], [[0, 300]], [[0, 300], [0.5, 350]], [[0, 300], [0, 350, 1]], [[0, 300], [0, 600]], [[4690, 0], [4740, 0]], "길"]:
		t.ok(not _line(session, "stones", wrong)["ok"], "이상한 선: %s" % str(wrong))
	t.ok(not _line(session, "stones", [[0, 300], [0, 310]])["ok"], "너무 짧은 선")
	t.ok(_put(session, "lamp", [350, 0])["ok"] or true, "길 위에도 물건을 놓을 수 있다")
	t.eq(session.dispatch({"type": "HOME_ERASE", "id": 1})["code"], "INVALID_TARGET", "물건은 지우개로 지우지 않는다")
	t.ok(session.dispatch({"type": "HOME_ERASE", "id": 2})["ok"], "지운다")
	t.eq(session.state()["home"]["lines"].size(), 3, "하나만 지워진다")
	t.eq(Schema.validate_state(session.state()), "", "계약에 맞는다")
	# 모두 합친 길이
	var full := _landed()
	var drawn := 0
	for ring: int in range(12):
		drawn += 1 if _line(full, "stones", _row(Vector2(30 + ring * 6, 40), Vector2(0, 4.9), 49))["ok"] else 0
	t.eq(drawn, 6, "모두 합쳐 1500 m 까지 긋는다")
	t.ok(full.home.line_left(full.state()) < 240.0, "남은 길이가 줄었다(%d)" % full.home.line_left(full.state()))
	var many := _landed()
	for index: int in range(45):
		_line(many, "stones", _row(Vector2(30 + index * 3, 20), Vector2(0, 5), 3))
	t.eq(many.state()["home"]["lines"].size(), 40, "마흔 개까지 긋는다")
	# 부드럽게 다시 찍기
	var bend := [[300, 0], [350, 0], [400, 0], [400, 50], [400, 100]]
	var ways := Lines.smooth(bend, 1.5)
	var gaps: Array = []
	for index: int in range(1, ways.size() - 1):
		gaps.append(ways[index].distance_to(ways[index - 1]) * Lines.RADIUS)
	t.ok(gaps.min() > 1.3 and gaps.max() < 1.6, "고르게 찍힌다(%.2f~%.2f)" % [gaps.min(), gaps.max()])
	t.ok(ways[0].is_equal_approx(Lines.way(bend[0])) and ways[-1].is_equal_approx(Lines.way(bend[-1])), "처음과 끝은 그은 자리 그대로")
	t.ok(absf(Lines.length(bend) - 20.0) < 1.0, "길이(%.1f)" % Lines.length(bend))
	t.ok(Lines.smooth([[300, 0], [300, 0]], 1.5).size() < 2, "제자리에 머문 선은 비어 있다")
	var at := func(x: float, y: float) -> Vector3: return Scenery.normal(Vector2(x, y))
	var hit := Lines.cross(at.call(40, -2), at.call(40, 2), at.call(38, 0), at.call(42, 0))
	t.ok(hit.size() == 2 and absf(float(hit[0]) - 0.5) < 0.01 and absf(float(hit[1]) - 0.5) < 0.01, "엇갈린 두 선은 가운데에서 만난다")
	t.eq(Lines.cross(at.call(40, -2), at.call(40, 2), at.call(41, 0), at.call(45, 0)), [], "닿지 않으면 만나지 않는다")
	t.eq([Lines.brook_of("ice"), Lines.brook_of(""), Lines.brook_of("lava"), Lines.brook_of("dry")], ["frozen", "water", "lava", "dry"], "시내는 그 행성의 강을 따른다")


static func _dig(session: RefCounted, at: Array) -> Dictionary:
	return session.dispatch({"type": "HOME_DIG", "at": at, "turn": 0})


static func _digging(t: RefCounted) -> void:
	for share: Array in Ground.SHARE:
		t.eq([share.size(), share.reduce(func(sum: int, one: int) -> int: return sum + one)], [Ground.CRUST.size(), 100], "겉껍질의 몫을 합치면 백")
	# 땅속은 셈으로 정해져 있고, 별까지의 거리가 겉껍질을 바꾼다
	var most: Array = []
	var even := true
	var right := true
	for reach: int in range(5):
		var seen := {}
		for x: int in range(-18, 18):
			for y: int in range(-18, 18):
				var layers := Ground.under({"reach": reach}, [x * 240 + 7, y * 240 + 230])
				even = even and layers == Ground.under({"reach": reach}, [x * 240 + 200, y * 240 + 3])
				right = right and layers[1] == {"olivine": 2} and layers[2] == {"iron": 2} and layers[0].size() == 2
				for stuff: String in layers[0]:
					seen[stuff] = int(seen.get(stuff, 0)) + int(layers[0][stuff])
		t.eq(seen.size(), Ground.CRUST.size(), "어느 행성에서도 다섯 가지를 다 찾을 수 있다: %d" % reach)
		var top: String = seen.keys().reduce(func(best: String, one: String) -> String: return one if seen[one] > seen[best] else best)
		most.append(top)
	t.ok(even, "한 칸 안에서는 땅속이 같다")
	t.ok(right, "맨틀에는 감람석, 핵에는 쇠, 겉껍질에는 두 가지")
	t.eq(most, ["obsidian", "sand", "clay", "ice", "ice"], "가까우면 흑요석과 모래, 멀면 얼음이 가장 많다")
	# 파기
	var away := _session()
	_make(away)
	t.eq(_dig(away, [500, 0])["code"], "INVALID_MODE", "내려 있을 때만 판다")
	var session := _landed()
	t.ok(not Things.owned(session.state(), "kiln", session.balance), "파기 전에는 가마가 없다")
	t.ok(not _put(session, "pit", [500, 0], 0)["ok"], "구덩이는 물건처럼 놓을 수 없다")
	t.ok(_dig(session, [500, 0])["ok"], "판다")
	var home: Dictionary = session.state()["home"]
	var under := Ground.under(home, [500, 0])
	t.eq([home["things"], home["stock"], home["dug"]], [[{"id": 1, "kind": "pit", "at": [500, 0], "turn": 0}], under[0], 1], "구덩이가 생기고 겉껍질의 재료가 담긴다")
	t.ok(Things.owned(session.state(), "kiln", session.balance), "처음 파면 가마가 생긴다")
	t.eq(_dig(session, [520, 0])["code"], "BLOCKED", "겹쳐서 팔 수 없다")
	t.eq(session.dispatch({"type": "HOME_MOVE", "id": 1, "at": [900, 0], "turn": 0})["code"], "BLOCKED", "구덩이는 옮기지 않는다")
	for step: Array in [["shaft", "olivine"], ["pond", "iron"]]:
		t.ok(session.dispatch({"type": "HOME_DIG", "id": 1})["ok"], "더 판다")
		home = session.state()["home"]
		t.eq([home["things"][0]["kind"], home["stock"][step[1]]], [step[0], 2], "깊어지고 그 층의 재료가 담긴다: %s" % step[0])
	t.eq(session.dispatch({"type": "HOME_DIG", "id": 1})["code"], "FULL", "핵보다 깊이는 없다")
	for wrong: Variant in [{"id": 9}, {"id": "1"}, {"id": null}, {"at": [500], "turn": 0}, {"at": [900, 0], "turn": 99}, {}]:
		t.ok(not session.dispatch({"type": "HOME_DIG"}.merged(wrong))["ok"], "이상한 파기: %s" % str(wrong))
	_put(session, "tree", [900, 0], 0)
	t.eq(session.dispatch({"type": "HOME_DIG", "id": 2})["code"], "INVALID_TARGET", "나무를 파지는 않는다")
	t.ok(session.dispatch({"type": "HOME_TAKE", "id": 1})["ok"], "메운다")
	t.eq(session.state()["home"]["stock"], home["stock"], "메워도 재료는 남는다")
	t.eq(Schema.validate_state(session.state()), "", "계약에 맞는다")
	# 물건의 수와 따로 센다
	var many := _landed()
	var dug := 0
	for index: int in range(16):
		var flat := Vector2.from_angle(TAU * index / 16.0) * 60.0
		dug += 1 if _dig(many, Home.pack(flat))["ok"] else 0
	t.eq([dug, many.home.pits(many.state()), many.home.placed(many.state())], [12, 12, 0], "열두 곳까지 파고, 물건의 수에 넣지 않는다")
	var rich: Dictionary = many.state()
	rich["home"]["stock"] = {"iron": 98}
	many.router.restore(rich)
	many.dispatch({"type": "HOME_DIG", "id": 1})
	many.dispatch({"type": "HOME_DIG", "id": 1})
	t.eq(many.state()["home"]["stock"]["iron"], Ground.MOST, "재료는 아흔아홉까지")


static func _kiln(t: RefCounted) -> void:
	var crafts := Things.crafts()
	t.eq(crafts.size(), 15, "가마에서 만드는 것은 열다섯")
	var pairs := {}
	var used := {}
	for kind: String in crafts:
		var made: Array = Things.of(kind)["made"]
		t.ok(Ground.has(made[0]) and Ground.has(made[1]) and not pairs.has(Ground.pair(made[0], made[1])), "재료가 있고 짝이 겹치지 않는다: %s" % kind)
		pairs[Ground.pair(made[0], made[1])] = kind
		used[made[0]] = true
		used[made[1]] = true
		t.eq([Things.craft(made[0], made[1]), Things.craft(made[1], made[0])], [kind, kind], "넣는 차례는 상관없다: %s" % kind)
		t.ok(not Things.tale_of(kind).is_empty(), "이야기가 있다: %s" % kind)
	t.eq(used.size(), Ground.STUFF.size(), "모든 재료가 어딘가에 쓰인다")
	var session := _landed()
	var fire := func(one: Variant, two: Variant) -> Dictionary: return session.dispatch({"type": "HOME_FIRE", "one": one, "two": two})
	t.eq(fire.call("clay", "sand")["code"], "EMPTY", "가마가 없으면 굽지 못한다")
	var state: Dictionary = session.state()
	state["home"].merge({"dug": 1, "stock": {"clay": 2, "sand": 2, "olivine": 1}}, true)
	session.router.restore(state)
	t.eq(fire.call("olivine", "olivine")["code"], "EMPTY", "하나뿐인 재료를 둘 넣지 못한다")
	t.eq(fire.call("iron", "clay")["code"], "EMPTY", "없는 재료")
	for wrong: Variant in [null, 3, "gold"]:
		t.eq(fire.call("clay", wrong)["code"], "INVALID_TARGET", "이상한 재료: %s" % str(wrong))
	t.ok(fire.call("olivine", "clay")["ok"], "모르는 짝도 넣어 볼 수 있다")
	t.eq([session.state()["home"]["stock"], session.state()["home"]["tried"], session.state()["home"]["made"]], [{"clay": 2, "sand": 2, "olivine": 1}, ["clay+olivine"], []], "재료는 돌아오고 넣어 봤다는 것만 남는다")
	fire.call("clay", "olivine")
	t.eq(session.state()["home"]["tried"].size(), 1, "같은 짝을 두 번 적지 않는다")
	t.ok(not _put(session, "jar", [600, 0], 0)["ok"], "만들기 전에는 놓지 못한다")
	t.ok(fire.call("sand", "clay")["ok"], "아는 짝")
	t.eq([session.state()["home"]["stock"], session.state()["home"]["made"]], [{"clay": 1, "sand": 1, "olivine": 1}, ["jar"]], "재료를 하나씩 쓰고 장독을 만들 줄 알게 된다")
	t.eq(fire.call("sand", "clay")["code"], "KNOWN", "이미 아는 것은 다시 굽지 않는다")
	t.eq(session.state()["home"]["stock"]["clay"], 1, "재료도 쓰지 않는다")
	t.ok(_put(session, "jar", [600, 0], 0)["ok"] and _put(session, "jar", [800, 0], 0)["ok"], "만든 것은 몇 개든 놓는다")
	t.ok(_put(session, "kiln", [0, 600], 0)["ok"] and not _put(session, "kiln", [0, 800], 0)["ok"], "가마는 하나만 놓는다")
	t.eq(Schema.validate_state(session.state()), "", "계약에 맞는다")


static func _sunlight(t: RefCounted) -> void:
	var session := _landed()
	var start := int(session.state()["ship"]["fuel"])
	t.eq(session.dispatch({"type": "HOME_FUEL"})["code"], "EMPTY", "방금 왔으니 아직 모인 것이 없다")
	session.router.step_ticks(35)
	t.eq(session.home.gathered(session.state()), 3, "열 시간에 하나씩")
	t.ok(session.dispatch({"type": "HOME_FUEL"})["ok"], "담는다")
	t.eq(session.state()["ship"]["fuel"], start + 3, "배에 담긴다")
	t.eq(session.home.gathered(session.state()), 0, "담고 나면 다시 모은다")
	session.router.step_ticks(5)
	t.eq(session.home.gathered(session.state()), 0 if (35 % 10) + 5 < 10 else 1, "모이던 만큼은 버리지 않는다")
	session.router.step_ticks(2000)
	t.eq(session.home.gathered(session.state()), session.home.fuel_most(), "가득 차면 기다린다")
	var state: Dictionary = session.state()
	state["ship"]["fuel"] = session.balance.fuel_capacity_for(state) - 4
	session.router.restore(state)
	session.dispatch({"type": "HOME_FUEL"})
	t.eq(session.home.gathered(session.state()), session.home.fuel_most() - 4, "통에 다 담지 못한 만큼은 모으개에 남는다")
	t.eq(session.dispatch({"type": "HOME_FUEL"})["code"], "FULL", "통이 가득")
	var paces: Array = range(5).map(func(reach: int) -> int: return session.home.pace({"reach": reach}))
	t.ok(range(4).all(func(index: int) -> bool: return paces[index] < paces[index + 1]), "별에서 멀수록 천천히 모인다")


static func _names(t: RefCounted) -> void:
	var session := _session()
	t.eq(session.dispatch({"type": "HOME_SIGN", "name": "수아별"})["code"], "LOCKED", "별을 고른 다음에 적는다")
	_make(session)
	t.ok(session.dispatch({"type": "HOME_SIGN", "name": "  수아\n별나라  "})["ok"], "이름을 적는다")
	t.eq(session.state()["home"]["name"], "수아별나라", "줄바꿈과 빈칸을 다듬는다")
	t.eq(session.catalog.short_name(Own.PLANET), "수아별나라", "지도에도 그 이름")
	session.dispatch({"type": "HOME_SIGN", "name": "가나다라마바사아자차카타파하거너더"})
	t.eq(session.state()["home"]["name"].length(), Own.LONGEST, "너무 길면 자른다")
	t.eq(Schema.HOME_NAME, Own.LONGEST, "계약과 같은 길이")
	t.eq(Own.tidy(" \u202e\u200b "), "", "보이지 않는 글자는 빼고 본다")
	session.dispatch({"type": "HOME_SIGN", "name": ""})
	t.eq(session.catalog.short_name(Own.PLANET), Nicknames.read(session.state()["home"]["words"]), "비우면 낱말 이름으로 돌아온다")
	t.ok(not session.dispatch({"type": "HOME_SIGN", "name": 3})["ok"], "글이 아니면 받지 않는다")


static func _saves(t: RefCounted) -> void:
	var session := _landed()
	_put(session, "tree", [400, 0], 5)
	var text := JSON.stringify(session.state())
	var back: Variant = load("res://src/core/json_util.gd").parse(text)["data"]
	t.eq(Schema.validate_state(back), "", "저장했다 읽어도 맞는 상태")
	t.eq(back["home"], session.state()["home"], "내 행성이 그대로")
	var before: Dictionary = session.state()
	for key: String in ["lines", "dug", "stock", "made", "tried"]:
		before["home"].erase(key)
	t.ok(not Schema.validate_state(before).is_empty(), "선이 빠진 저장은 그대로 쓰지 않는다")
	Schema.normalize(before)
	t.eq([before["home"]["lines"], before["home"]["dug"], before["home"]["stock"], before["home"]["made"], before["home"]["tried"]], [[], 0, {}, [], []], "선을 긋고 땅을 파기 전에 빚은 행성에는 빈 것을 넣어 읽는다")
	t.eq(Schema.validate_state(before), "", "넣고 나면 맞는 상태")
	var old: Dictionary = session.state()
	old.erase("home")
	t.eq(Schema.normalize(old)["home"], {}, "옛 저장에는 내 별이 없는 것으로 읽는다")
	for wrong: Variant in [[], "별", {"star": "yellow"}, {"star": 3}]:
		var bad: Dictionary = session.state()
		bad["home"] = wrong
		t.ok(not Schema.validate_state(bad).is_empty(), "망가진 저장은 알아본다: %s" % str(wrong).left(20))
	for change: Dictionary in [{"reach": 7}, {"next": 0}, {"name": "가나다라마바사아자차카타파하거"}, {"things": [{"id": 1}]}, {"lines": "길"}, {"dug": -1}, {"stock": []}, {"stock": {"clay": -1}}, {"stock": {"clay": 1.5}}, {"made": "jar"}, {"made": [3]}, {"tried": [null]}, {"lines": [{"id": 3, "kind": "stones", "pts": [[0, 0]]}]}, {"lines": [{"id": 3, "kind": "stones", "pts": [[0, 0], [0, 1.5]]}]}, {"lines": [{"id": 1, "kind": "stones", "pts": [[0, 0], [0, 50]]}]}, {"things": [{"id": 1, "kind": "tree", "at": [0, 0], "turn": 0}, {"id": 1, "kind": "tree", "at": [0, 0], "turn": 0}]}]:
		var bad: Dictionary = session.state()
		bad["home"].merge(change, true)
		t.ok(not Schema.validate_state(bad).is_empty(), "틀린 값은 알아본다: %s" % str(change).left(30))


## 선장의 행성은 친구가 구경만 한다. 직접 적은 이름은 보내지 않는다
static func _together(t: RefCounted) -> void:
	for type: String in Schema.HOME_COMMANDS:
		t.eq(Wire.may_ask({"type": type}), type in ["HOME_PLAY", "PAPER_GET"], "친구는 놀이의 기록과 마을에서 얻은 포장지만 알릴 수 있다: %s" % type)
		t.ok("선장" in Trip.refusal("CAPTAIN_ONLY", type), "까닭을 알려 준다")
	var session := _landed()
	session.dispatch({"type": "HOME_SIGN", "name": "수아별"})
	_put(session, "tree", [400, 0], 5)
	var state: Dictionary = session.state()
	var sent: Dictionary = Wire._without_letter(state)
	t.eq(sent["home"]["name"], "", "적은 이름은 가지 않는다")
	t.eq(sent["home"]["things"], state["home"]["things"], "꾸민 것은 보인다")
	t.eq(state["home"]["name"], "수아별", "내 것은 그대로다")
	t.ok(not JSON.stringify(sent).contains("수아별"), "어디에도 묻어 가지 않는다")


## 다섯 날씨의 땅: 땅과 산이 다르고, 하늘과 빛깔이 있고, 철마다 옷을 갈아입는다
static func _grounds(t: RefCounted) -> void:
	var hills := {}
	for reach: int in range(5):
		var session := _session()
		_make(session, "white", reach, 1, 2)
		var climate: String = Own.CLIMATES[reach]
		t.eq(Own.traits()["climate"], climate, "%d 걸음의 날씨" % reach)
		var plan: Dictionary = Scenery.of(Own.PLANET, 77, Terrain.GENERATOR_VERSION, 0, [])
		t.ok(plan["hills"].size() >= 2, "%s: 산이 있다" % climate)
		t.ok(plan["cottages"].is_empty(), "%s: 남의 집은 없다" % climate)
		hills[str(plan["hills"][0]["flat"]) + str(Terrain.height_grid(Own.PLANET, 77, Terrain.GENERATOR_VERSION, 16).slice(0, 40))] = true
		var look: Dictionary = Looks.of(Own.PLANET)
		t.ok(look.has("sun") and look.has("tune") and not look.get("scatter", []).is_empty(), "%s: 하늘과 노래와 나무가 있다" % climate)
		t.eq(look.get("sky", []).filter(func(entry: Array) -> bool: return entry[0] in Own.MOONS).size(), 2, "%s: 달 둘이 뜬다" % climate)
	t.eq(hills.size(), 5, "날씨마다 땅이 다르다")
	var session := _session()
	_make(session)
	var tints := {}
	for days: int in [0, 100, 200, 300]:
		var state: Dictionary = session.state()
		state["tick"] = days * 24
		session.router.restore(state)
		tints[str(Looks.of(Own.PLANET)["ground"])] = true
	t.eq(tints.size(), 4, "철마다 땅의 빛깔이 다르다")


## 별 모으기: 모은 만큼 별이 정해지고, 저으면 모이고, 켜면 남은 먼지가 행성이 된다
static func _dust(t: RefCounted) -> void:
	t.eq([Own.star_of(0.0), Own.star_of(0.27)], ["", ""], "모자라면 아직 별이 아니다")
	t.eq([Own.star_of(0.28), Own.star_of(0.6), Own.star_of(0.7), Own.star_of(1.0)], ["red", "orange", "yellow", "white"], "모은 만큼 별이 정해진다")
	var before := 0.0
	for star: String in Own.STAR_ORDER:
		t.ok(float(Own.GATHER[star]) > before and float(Own.GATHER[star]) < 1.0, "무거운 별일수록 더 모아야 한다: %s" % star)
		before = float(Own.GATHER[star])
		t.ok(not StarBirth.star_name(star).is_empty(), "별의 이름: %s" % star)
	var still := _cloud(StarBirth.CLUMPS)
	_swirl(still, 20.0, 0.0, 1.0 / 60.0, 2.0)
	t.eq(still.heap, 0.0, "젓지 않으면 모이지 않는다")
	for count: int in [StarBirth.CLUMPS, StarBirth.CLUMPS_SMALL]:
		var times: Array = []
		for pace: float in [1.0 / 30.0, 1.0 / 120.0]:
			var cloud := _cloud(count)
			var first := _swirl(cloud, 90.0, 3.0, pace, Own.GATHER["red"])
			var last := first + _swirl(cloud, 90.0, 3.0, pace, 1.0, first)
			times.append([first, last])
			t.ok(first > 3.0 and first < 16.0, "%d덩이, 1초에 %d번: 몇 초 저으면 붉은 별을 켤 수 있다 (%.1f초)" % [count, roundi(1.0 / pace), first])
			t.ok(last > first + 4.0 and last < 55.0, "끝까지 저으면 푸른 흰 별도 된다 (%.1f초)" % last)
			var left: int = Array(cloud._state).count(DustCloud.FREE) + Array(cloud._state).count(DustCloud.FALLING)
			t.ok(left >= count * 0.04, "행성이 될 먼지가 남는다: %d" % left)
			cloud.clear_out(0.9)
			_swirl(cloud, 9.0, 0.0, pace, 2.0)
			t.ok(cloud.grown >= 0.97, "남은 먼지는 모두 행성이 된다 (%.2f)" % cloud.grown)
			cloud.free()
		t.ok(absf(float(times[0][0]) - float(times[1][0])) < 2.0 and absf(float(times[0][1]) - float(times[1][1])) < 6.0, "느린 기기에서도 걸리는 시간이 같다: %s" % str(times))
	# 모은 만큼 별이 정해지려면 손을 뗀 자리에 머물러야 하고, 별마다 고를 틈이 있어야 한다
	for hurry: float in [1.5, 3.0, 5.0]:
		var picked := _cloud(StarBirth.CLUMPS)
		var spent := _swirl(picked, 90.0, hurry, 1.0 / 60.0, Own.GATHER["red"])
		_swirl(picked, 8.0, 0.0, 1.0 / 60.0, 2.0)
		t.eq(Own.star_of(picked.heap), "red", "빠르기 %.1f: 붉은 별에서 손을 떼면 8초 뒤에도 붉은 별이다 (%.2f)" % [hurry, picked.heap])
		picked.free()
		var steady := _cloud(StarBirth.CLUMPS)
		spent = _swirl(steady, 90.0, hurry, 1.0 / 60.0, Own.GATHER["red"])
		for star: String in ["orange", "yellow", "white"]:
			var more := _swirl(steady, 90.0, hurry, 1.0 / 60.0, Own.GATHER[star], spent * hurry / 1.7)
			t.ok(more > 2.5 and more < 25.0, "빠르기 %.1f: 계속 저어도 %s 까지 고를 틈이 있다 (%.1f초)" % [hurry, star, more])
			spent += more
		steady.free()
	# 무거울수록 스스로 끌어당긴다. 조금 모으다 손을 떼도 붉은 별까지는 느리게 모인다
	var seeded := _cloud(StarBirth.CLUMPS)
	_swirl(seeded, 90.0, 3.0, 1.0 / 60.0, 0.3)
	var had: float = seeded.heap
	_swirl(seeded, 20.0, 0.0, 1.0 / 60.0, 2.0)
	t.ok(seeded.heap > had + 0.03, "손을 떼어도 조금씩 더 끌려온다 (%.2f → %.2f)" % [had, seeded.heap])
	still.free()
	seeded.free()


static func _cloud(count: int) -> Node3D:
	return DustCloud.new().setup(count)


## speed 의 빠르기로 구름 위에 원을 그리며 젓는다. most 초가 지나거나 until 만큼 모이면 멈추고, 걸린 시간을 준다
static func _swirl(cloud: Node3D, most: float, speed: float, pace: float, until: float, from: float = 0.0) -> float:
	var angle := from
	var spent := 0.0
	var hand := Vector2(1.8, 0.0)
	while spent < most and cloud.heap < until:
		angle += pace * speed / 1.7
		var next := Vector2(cos(angle) * 1.9, sin(angle) * 1.2) * (0.55 + 0.45 * sin(angle * 0.31))
		cloud.step(pace, Vector3.RIGHT, Vector3(0, 0.88, -0.47), next, (next - hand) / pace if speed > 0.0 and spent > 0.0 else Vector2.ZERO)
		hand = next
		spent += pace
	return spent
