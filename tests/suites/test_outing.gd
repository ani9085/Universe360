extends RefCounted
## 보물찾기, 행성 돌림판, 탐험 수첩, 행성 카드의 규칙과 글.

const Schema := preload("res://src/contracts/schema.gd")
const Say := preload("res://src/core/say.gd")
const Treasures := preload("res://src/content/treasures.gd")
const Card := preload("res://src/content/planet_card.gd")
const Exo := preload("res://src/catalog/exo_catalog.gd")
const Wheel := preload("res://scenes/ui/wheel_sheet.gd")

const MOON := "sol.earth.moon"
const MARS := "sol.mars"
const EARTH := "sol.earth"


static func run(t: RefCounted) -> void:
	_dig(t)
	_spin(t)
	_stamps(t)
	_old_saves(t)
	_treasure_words(t)
	_cards(t)
	_turning(t)


static func _dig(t: RefCounted) -> void:
	t.suite("outing — 보물 지도를 받아야 보물을 팔 수 있다")
	var game: RefCounted = t.session(360, false)
	t.patch(game, func(state: Dictionary) -> void: state["hero"] = "nabi")
	t.teleport(game, MOON)
	t.fuel(game, 0)
	var dig := {"type": "DIG", "place_id": MOON}
	var before: Dictionary = game.router.snapshot()
	t.code(game.dispatch(dig), "LOCKED", "아무도 만나지 않으면 지도가 없다")
	t.code(game.dispatch({"type": "DIG", "place_id": MARS}), "INVALID_MODE", "다른 곳의 보물은 팔 수 없다")
	t.eq(game.router.snapshot(), before, "거부 후 상태 불변")
	game.dispatch({"type": "GREET", "place_id": MOON, "neighbour_id": 0})
	t.ok(not game.bond.hunting(game.state(), MOON), "다른 이웃은 지도를 갖고 있지 않다")
	var keeper: int = game.bond.map_keeper(MOON)
	t.eq(keeper, game.balance.native_count(MOON) - 1, "지도는 떨어져 사는 마지막 이웃에게 있다")
	game.dispatch({"type": "GREET", "place_id": MOON, "neighbour_id": keeper})
	t.ok(game.bond.hunting(game.state(), MOON), "그 이웃과 인사하면 보물찾기가 시작된다")
	var points: int = Schema.bond_of(game.state(), MOON)["points"]
	t.ok(game.dispatch(dig)["ok"], "보물을 판다")
	t.eq(int(Schema.bond_of(game.state(), MOON)["points"]) - points, game.balance.bond_points("treasure"), "친밀도가 오른다")
	t.ok(Schema.bond_of(game.state(), MOON)["dug"] and not game.bond.hunting(game.state(), MOON), "찾은 다음에는 끝난다")
	t.code(game.dispatch(dig), "INVALID_TARGET", "한 곳에 보물은 하나")


static func _spin(t: RefCounted) -> void:
	t.suite("outing — 행성 돌림판: 꽝이 없고, 쉬었다 다시 돌린다")
	var game: RefCounted = t.session(360, false)
	t.patch(game, func(state: Dictionary) -> void: state["hero"] = "nabi")
	t.teleport(game, EARTH)
	var slots: Array = game.balance.wheel()["slots"]
	t.eq(slots.size(), 8, "여덟 칸")
	var seen := {}
	for _turn: int in range(120):
		t.fuel(game, 0)
		var state: Dictionary = game.state()
		var at: int = game.bond.next_slot(state, EARTH)
		seen[at] = int(seen.get(at, 0)) + 1
		var kind: String = slots[at]["kind"]
		var was: Dictionary = Schema.bond_of(state, EARTH).duplicate(true)
		var cargo: int = Schema.total(state["ship"]["cargo"])
		var result: Dictionary = game.dispatch({"type": "SPIN", "place_id": EARTH})
		if not result["ok"]:
			t.ok(false, "돌리기 %s" % result["message"])
			return
		var now: Dictionary = game.state()
		var gained: bool = int(now["ship"]["fuel"]) > 0 or int(Schema.bond_of(now, EARTH)["points"]) > int(was["points"]) or Schema.total(now["ship"]["cargo"]) > cargo
		if not gained and kind != "again":
			t.ok(false, "%s 칸에서 아무것도 받지 못했다" % kind)
			return
		if kind == "again":
			t.eq(game.bond.spin_wait(now, EARTH), 0, "'한 번 더'는 쉬지 않는다")
		else:
			if game.bond.spin_wait(now, EARTH) != int(game.balance.wheel()["rest_ticks"]):
				t.ok(false, "돌린 다음에는 쉰다")
				return
			if game.dispatch({"type": "SPIN", "place_id": EARTH})["ok"]:
				t.ok(false, "쉬는 동안에는 돌릴 수 없다")
				return
			game.router.step_ticks(int(game.balance.wheel()["rest_ticks"]))
	t.eq(seen.size(), 8, "여덟 칸이 모두 나온다")
	t.ok(seen.values().min() >= 5 and seen.values().max() <= 30, "한쪽으로 치우치지 않는다 (120번 가운데 %d~%d번)" % [seen.values().min(), seen.values().max()])
	t.ok(not game.bond.spin_words(game.state()).is_empty(), "받은 것을 알리는 글이 있다")
	# 탱크가 거의 찼을 때는 들어간 만큼만 말하고, 왜 적은지도 알려 준다
	for _turn: int in range(60):
		var brim: int = game.balance.fuel_capacity_for(game.state())
		t.fuel(game, brim - 3)
		var filled: bool = slots[game.bond.next_slot(game.state(), EARTH)]["kind"] == "fuel"
		game.dispatch({"type": "SPIN", "place_id": EARTH})
		if filled:
			t.eq(game.bond.spin_words(game.state()), Say.t("연료 +%d. 이제 연료 탱크가 가득해요.") % 3, "덜 들어간 까닭을 알려 준다")
			break
		game.router.step_ticks(int(game.balance.wheel()["rest_ticks"]))
	# 판 한가운데로 튀어나오는 상품도 알리는 글과 같아야 한다
	game.router.step_ticks(int(game.balance.wheel()["rest_ticks"]))
	for room: int in [0, 3, 40]:
		for _turn: int in range(60):
			t.fuel(game, game.balance.fuel_capacity_for(game.state()) - room)
			var was: Dictionary = game.state()
			var slot: Dictionary = slots[game.bond.next_slot(was, EARTH)]
			game.dispatch({"type": "SPIN", "place_id": EARTH})
			var got: Dictionary = Wheel.received(slot, was, game.state(), EARTH)
			game.router.step_ticks(int(game.balance.wheel()["rest_ticks"]))
			if slot["kind"] == "fuel":
				t.eq(got["kind"], "bond" if room == 0 else "fuel", "빈 자리 %d: 보여 주는 상품" % room)
				t.ok(str(game.bond.spin_words(game.state())).contains("+%d" % got["amount"]), "빈 자리 %d: 상품과 글의 수가 같다(+%d)" % [room, got["amount"]])
				break
	var other: RefCounted = t.session(360, false)
	t.teleport(other, EARTH)
	var third: RefCounted = t.session(360, false)
	t.teleport(third, EARTH)
	t.eq(other.bond.next_slot(other.state(), EARTH), third.bond.next_slot(third.state(), EARTH), "같은 저장에서는 같은 칸")


static func _stamps(t: RefCounted) -> void:
	t.suite("outing — 탐험 수첩: 해낸 일에만 도장을 찍는다")
	var game: RefCounted = t.session(360, false)
	t.patch(game, func(state: Dictionary) -> void: state["hero"] = "nabi")
	t.teleport(game, MOON)
	t.patch(game, func(state: Dictionary) -> void:
		if MOON not in state["discovered"]:
			state["discovered"].append(MOON)
	)
	t.fuel(game, 0)
	t.eq(game.bond.kinds(MOON).size(), 10, "달에는 열 칸")
	t.eq(game.bond.kinds(Exo.id_of("51 Peg b")).size(), 9, "외계행성 마을에는 아홉 칸(부탁이 없다)")
	t.eq(game.bond.kinds("cygx1").size(), 3, "중계소에는 세 칸")
	t.code(game.dispatch({"type": "STAMP", "place_id": MOON, "kind": "greet"}), "LOCKED", "아직 해내지 못한 일")
	var part: Vector2i = game.bond.stamp_part(game.state(), MOON, "greet")
	t.eq(part, Vector2i(Schema.bond_of(game.state(), MOON)["greeted"].size(), game.balance.native_count(MOON)), "인사 도장 칸은 몇 명과 인사했는지 알려 준다")
	t.code(game.dispatch({"type": "STAMP", "place_id": MOON, "kind": "sling"}), "INVALID_TARGET", "그곳에 없는 도장")
	t.code(game.dispatch({"type": "STAMP", "place_id": "nowhere", "kind": "arrive"}), "INVALID_TARGET", "없는 곳")
	t.ok(game.dispatch({"type": "READ_CARD", "place_id": MARS})["ok"], "가 보지 않은 곳의 카드도 읽을 수 있다")
	t.code(game.dispatch({"type": "READ_CARD", "place_id": 3}), "INVALID_TARGET", "잘못된 곳")
	game.dispatch({"type": "READ_CARD", "place_id": MOON})
	game.dispatch({"type": "READ_CARD", "place_id": MOON})
	t.eq(game.state()["cards"].count(MOON), 1, "같은 카드는 한 번만 적힌다")
	t.ok("arrive" in game.bond.waiting(game.state(), MOON) and "card" in game.bond.waiting(game.state(), MOON), "도착과 행성 카드 도장이 기다린다")
	t.eq(game.bond.waiting(game.state(), MARS), [], "가 보지 않은 곳은 수첩에 없다")
	t.ok(game.dispatch({"type": "STAMP", "place_id": MOON, "kind": "arrive"})["ok"], "도장을 찍는다")
	t.eq(game.state()["ship"]["fuel"], game.balance.stamps()["fuel"], "도장 하나에 연료가 조금")
	t.code(game.dispatch({"type": "STAMP", "place_id": MOON, "kind": "arrive"}), "INVALID_TARGET", "같은 도장은 한 번만")
	t.patch(game, func(state: Dictionary) -> void:
		var bond := Schema.new_bond()
		bond.merge({"points": 60, "greeted": range(game.balance.native_count(MOON)), "found": range(game.balance.found_count(MOON)), "best": 2, "plays": 1, "gift": true, "gazed": true, "dug": true, "spins": 1, "danced": true}, true)
		state["bonds"][MOON] = bond
	)
	t.eq(game.bond.waiting(game.state(), MOON).size(), 9, "나머지 아홉 개를 모두 찍을 수 있다")
	t.fuel(game, 0)
	var last: Dictionary = {}
	for kind: String in game.bond.waiting(game.state(), MOON):
		last = game.dispatch({"type": "STAMP", "place_id": MOON, "kind": kind})
	t.ok(str(last["message"]).contains("모두 모았어요"), "한 쪽을 다 채우면 알려 준다")
	t.eq(game.state()["ship"]["fuel"], 9 * int(game.balance.stamps()["fuel"]) + int(game.balance.stamps()["page_fuel"]), "한 쪽을 다 채우면 연료를 더 받는다")
	t.eq(game.bond.stamp_count(game.state()), 10, "모은 도장 열 개")
	t.eq(game.bond.rank(game.state())["name"], "별빛 산책가", "도장 다섯 개부터 새 이름")
	t.eq(game.bond.rank(game.state())["next"], 15, "다음 이름까지의 수")
	var most := 0
	for id: String in game.worlds.world_ids():
		most += game.bond.kinds(id).size()
	most += 4 * 3
	t.ok(int(game.balance.stamps()["ranks"][-1]["from"]) <= most, "가장 높은 이름에 닿을 수 있다 (모두 %d개)" % most)


static func _old_saves(t: RefCounted) -> void:
	t.suite("outing — 예전 저장도 그대로 열린다")
	var game: RefCounted = t.session(360, false)
	t.teleport(game, MOON)
	game.dispatch({"type": "GREET", "place_id": MOON, "neighbour_id": 0})
	var old: Dictionary = game.router.snapshot()
	old.erase("cards")
	old.erase("stamps")
	for bond: Dictionary in old["bonds"].values():
		for key: String in ["dug", "spins", "last_spin"]:
			bond.erase(key)
	t.ok(game.router.restore(Schema.normalize(old)), "새 칸이 없는 저장을 연다")
	t.eq(game.state()["cards"], [], "카드는 아직 없다")
	t.eq(Schema.bond_of(game.state(), MOON)["last_spin"], -1, "돌림판은 바로 돌릴 수 있다")
	for broken: Array in [["cards", "x"], ["cards", [3]], ["stamps", []], ["stamps", {MOON: "arrive"}]]:
		var bad: Dictionary = game.router.snapshot()
		bad[broken[0]] = broken[1]
		t.ok(not game.router.restore(bad), "망가진 %s 는 거른다" % broken[0])


static func _treasure_words(t: RefCounted) -> void:
	t.suite("treasures — 어디에나 보물 이야기가 있다")
	var game: RefCounted = t.session(360, false)
	var ids: Array = game.worlds.world_ids()
	ids.append_array(["51 Peg b", "Kepler-186 f", "Kepler-452 b"].map(func(name_: String) -> String: return Exo.id_of(name_)))
	var short := []
	for id: String in ids:
		var found := Treasures.of(game, id)
		if str(found["name"]).is_empty() or str(found["where"]).is_empty() or found["words"].size() != 2 or found["inks"].size() != 2 or found["art"].is_empty():
			short.append(id)
		for words: String in found["words"] + [found["where"]]:
			if not (words.ends_with("요.") or words.ends_with("요!")) or "합니다" in words:
				short.append("%s: %s" % [id, words])
	t.eq(short, [], "이름, 두 문장, 그림, 어디에 있는지가 모두 있고 해요체다")
	t.eq(ids.filter(Treasures.is_thing).size(), 13, "태양계 열세 곳에는 사람이 남긴 물건")
	var jd: float = game.current_jd()
	for row: Array in [["proxima.b", 4.24, 2022], ["altair.isle", 16.77, 2008], ["trappist1.e", 40.5, 1986], ["polaris.isle", 446.5, 1572], ["andromeda.library", 2.51e6, -2500000]]:
		t.eq(int(Treasures.news(row[0], row[1], jd)["year"]), row[2], "%s 에 닿는 옛 빛은 %d년" % [row[0], row[2]])
	var years: Array = Treasures.data()["light"].map(func(row: Dictionary) -> int: return int(row["year"]))
	var sorted_ := years.duplicate()
	sorted_.sort()
	t.ok(years == sorted_ or years.duplicate().map(func(year: int) -> int: return -year) == sorted_.map(func(year: int) -> int: return -year) or years.size() == 52, "지구 소식 %d개" % years.size())


static func _cards(t: RefCounted) -> void:
	t.suite("cards — 모든 곳에 행성 카드가 있다")
	var game: RefCounted = t.session(360, false)
	var ids: Array = game.worlds.world_ids() + game.worlds.waypoint_ids().filter(func(id: String) -> bool: return game.worlds.is_relay(id))
	t.eq(ids.size(), 29, "세계 스물다섯과 중계소 넷")
	var short := []
	for id: String in ids + [Exo.id_of("Kepler-452 b"), Exo.id_of("51 Peg b")]:
		var rows: Array = Card.rows(game, id)
		if not Card.has(id) or rows.size() < 2 or Card.words(game, id).is_empty() or Card.source(id).is_empty():
			short.append(id)
		for words: String in Card.words(game, id):
			if not (words.ends_with("요.") or words.ends_with("요!")):
				short.append("%s: %s" % [id, words])
	t.eq(short, [], "값 두 개 이상, 설명, 숫자가 온 곳")
	for row: Array in [["sirius.isle", 2], ["vega.isle", 8], ["altair.isle", 9], ["betelgeuse.isle", 2], ["andromeda.library", 11], ["tauceti.isle", 12], ["pleiades.isle", 1]]:
		var place: Dictionary = Card.where(game, row[0])
		t.eq(Card.month_high(float(place["ra"])), row[1], "%s 가 밤 아홉 시쯤 높이 뜨는 달" % row[0])


static func _turning(t: RefCounted) -> void:
	t.suite("wheel — 진짜 자전을 따라 돈다")
	var game: RefCounted = t.session(360, false)
	for row: Array in [[EARTH, 1], ["sol.jupiter", 1], ["sol.venus", -1], ["sol.uranus", -1], ["sol.pluto", -1], [MOON, 1], ["vega.isle", 1], ["proxima.b", 0], ["tauceti.isle", 0]]:
		t.eq(int(signf(Wheel.spin_fact(game, row[0])["days"])), row[1], "%s 도는 쪽" % row[0])
	t.ok(Wheel.laps(Wheel.spin_fact(game, "sol.jupiter")["days"]) > Wheel.laps(1.0) and Wheel.laps(1.0) > Wheel.laps(58.6), "빨리 도는 행성에서는 더 여러 바퀴")
	t.eq([Wheel.laps(0.01), Wheel.laps(243.0)], [8, 2], "너무 많이도 적게도 돌지 않는다")
