extends RefCounted
## 이웃과의 사이(친밀도)·연료·배달·편지·블랙홀 중계소 규칙.

const Schema := preload("res://src/contracts/schema.gd")
const Korean := preload("res://src/core/korean.gd")
const Greetings := preload("res://src/content/greetings.gd")
const Doodles := preload("res://src/content/doodles.gd")
const Envelope := preload("res://scenes/ui/memory_envelope.gd")
const Picture := preload("res://scenes/ui/homecoming_picture.gd")
const Talk := preload("res://scenes/ui/talk_sheet.gd")

const EARTH := "sol.earth"
const MOON := "sol.earth.moon"
const MARS := "sol.mars"


static func run(t: RefCounted) -> void:
	_greet_and_levels(t)
	_hello(t)
	_play(t)
	_rest(t)
	_gaze(t)
	_gift(t)
	_collect(t)
	_deliver(t)
	_letters(t)
	_relay(t)
	_trips(t)
	_heroes(t)
	_korean(t)


static func _greet_and_levels(t: RefCounted) -> void:
	t.suite("bond — 인사하면 친해지고, 친해진 만큼 연료가 찬다")
	var game: RefCounted = t.session(360, false)
	t.patch(game, func(state: Dictionary) -> void: state["hero"] = "nabi")
	t.teleport(game, MOON)
	t.fuel(game, 0)
	t.eq(game.bond.level(game.state(), MOON), 0, "처음에는 낯선 사이")
	var before: Dictionary = game.router.snapshot()
	t.code(game.dispatch({"type": "GREET", "place_id": MOON, "neighbour_id": 5}), "INVALID_TARGET", "없는 이웃")
	t.code(game.dispatch({"type": "GREET", "place_id": MOON, "neighbour_id": "a"}), "INVALID_TARGET", "잘못된 번호")
	t.code(game.dispatch({"type": "GREET", "place_id": MARS, "neighbour_id": 0}), "INVALID_MODE", "다른 곳의 이웃에게는 인사할 수 없다")
	t.eq(game.router.snapshot(), before, "거부 후 상태 불변")
	var result: Dictionary = game.dispatch({"type": "GREET", "place_id": MOON, "neighbour_id": 0})
	t.ok(result["ok"], "절구와 인사")
	t.ok(str(result["message"]).begins_with("절구와 인사했어요"), "이름에 맞는 조사 (절구와)")
	t.eq(Schema.bond_of(game.state(), MOON)["points"], 6, "친밀도 +6")
	t.eq(game.state()["ship"]["fuel"], 6, "낯선 사이에서는 연료도 6")
	t.eq(game.state()["research"], 3, "이웃에게 듣고 배워 연구 +3")
	t.code(game.dispatch({"type": "GREET", "place_id": MOON, "neighbour_id": 0}), "INVALID_TARGET", "같은 이웃과는 한 번만")
	for index: int in [1, 2]:
		game.dispatch({"type": "GREET", "place_id": MOON, "neighbour_id": index})
	t.eq(game.state()["ship"]["fuel"], 18, "18점: 아직 낯선 사이")
	game.dispatch({"type": "GREET", "place_id": MOON, "neighbour_id": 3})
	t.eq(game.bond.level(game.state(), MOON), 1, "24점: 아는 사이")
	t.eq(game.state()["ship"]["fuel"], 27, "단계가 오르는 순간부터 1.5배 (18 + 9)")
	t.eq(game.balance.fuel_capacity_for(game.state()), 50, "연료 탱크 40 → 50")
	var levelled := false
	for entry: Dictionary in game.state()["log"]:
		levelled = levelled or (entry["kind"] == "LEVEL" and str(entry["text"]).contains("아는 사이"))
	t.ok(levelled, "단계가 오르면 기록에 남는다")
	t.eq(game.balance.bond_level(0), 0, "0점 낯선 사이")
	t.eq(game.balance.bond_level(20), 1, "20점 아는 사이")
	t.eq(game.balance.bond_level(50), 2, "50점 친구")
	t.eq(game.balance.bond_level(90), 3, "90점 단짝")
	t.eq(game.balance.bond_level(9999), 4, "가장 높은 단계는 식구")
	t.eq(game.balance.next_level_points(24), 50, "다음 단계까지의 점수")
	t.eq(game.balance.next_level_points(200), -1, "마지막 단계 다음은 없다")


static func _hello(t: RefCounted) -> void:
	t.suite("bond — 첫인사의 몸짓을 기억한다")
	var game: RefCounted = t.session()
	t.teleport(game, MARS)
	t.eq(Schema.bond_of(game.state(), MARS)["hello"], {}, "만나기 전에는 비어 있다")
	game.dispatch({"type": "GREET", "place_id": MARS, "neighbour_id": 2, "hello": "draw"})
	t.eq(Schema.bond_of(game.state(), MARS)["hello"], {"kind": "draw", "who": 2}, "처음 만난 이웃과 그때의 몸짓이 남는다")
	game.dispatch({"type": "GREET", "place_id": MARS, "neighbour_id": 0, "hello": "wave"})
	t.eq(Schema.bond_of(game.state(), MARS)["hello"], {"kind": "draw", "who": 2}, "다음 이웃과 인사해도 바뀌지 않는다")
	t.teleport(game, MOON)
	t.ok(game.dispatch({"type": "GREET", "place_id": MOON, "neighbour_id": 0, "hello": "모르는 몸짓"})["ok"], "모르는 몸짓이어도 인사는 된다")
	t.eq(Schema.bond_of(game.state(), MOON)["hello"], {}, "모르는 몸짓은 남기지 않는다")
	var state: Dictionary = game.state().duplicate(true)
	t.eq(Schema.validate_state(state), "", "올바른 상태")
	state["bonds"][MARS].erase("hello")
	t.ok(not Schema.validate_state(state).is_empty(), "첫인사 기록이 없으면 옛 저장이다")
	t.eq(Schema.validate_state(Schema.normalize(state)), "", "옛 저장은 빈 기록을 채워 이어 한다")
	for wrong: Variant in [[], {"kind": "draw"}, {"kind": "hug", "who": 1}, {"kind": "draw", "who": -1}, {"kind": "draw", "who": "0"}, {"kind": "draw", "who": 1, "more": 2}, null]:
		state["bonds"][MARS]["hello"] = wrong
		t.ok(not Schema.validate_state(state).is_empty(), "틀린 기록 %s 은 걸러진다" % str(wrong))
	t.eq(Greetings.KINDS.keys(), Schema.HELLOS, "종이의 몸짓과 상태의 몸짓이 같다")
	for place: String in Greetings.HERE:
		t.ok(game.worlds.has_world(place), "%s 에 이웃이 산다" % place)
		t.eq(Greetings.HERE[place].keys(), Schema.HELLOS, "%s 의 대답이 몸짓마다 있다" % place)
		for kind: String in Schema.HELLOS:
			t.eq(Greetings.HERE[place][kind].count("%s"), 1, "%s · %s 대답에 이웃 이름이 한 번 들어간다" % [place, kind])
	var said := {}
	for place: String in game.worlds.world_ids():
		if place == Schema.EARTH:
			continue
		t.ok(Doodles.has(place), "%s 에 손그림이 있다" % place)
		t.ok(Greetings.HERE.has(place) or Greetings.THEIRS.has(place), "%s 만의 대답이 있다" % place)
		for kind: String in Schema.HELLOS:
			var words := Greetings.told(place, kind, "아무개가")
			t.ok(words.contains("아무개가") and not words.contains("%s"), "%s · %s 대답에 이웃 이름이 들어간다" % [place, kind])
			t.ok(not said.has(words), "%s · %s 대답은 다른 곳과 겹치지 않는다" % [place, kind])
			said[words] = true
	for theirs: String in Greetings.THEIRS:
		for kind: String in Greetings.THEIRS[theirs]:
			t.eq(Greetings.THEIRS[theirs][kind].count("%s"), 1, "%s · %s 대답에 이름 자리가 하나다" % [theirs, kind])


static func _play(t: RefCounted) -> void:
	t.suite("bond — 놀이: 새로 딴 별은 크게, 다시 딴 별은 조금")
	var game: RefCounted = t.session(360, false)
	t.patch(game, func(state: Dictionary) -> void: state["hero"] = "nabi")
	t.teleport(game, MOON)
	var play := {"type": "PLAY", "place_id": MOON, "stars": 2}
	var before: Dictionary = game.router.snapshot()
	t.code(game.dispatch(play), "LOCKED", "인사하기 전에는 함께 놀 수 없다")
	t.eq(game.router.snapshot(), before, "거부 후 상태 불변")
	game.dispatch({"type": "GREET", "place_id": MOON, "neighbour_id": 0})
	t.fuel(game, 0)
	t.ok(game.dispatch({"type": "PLAY", "place_id": MOON, "stars": 0})["ok"], "별 0개도 괜찮다")
	t.eq(game.state()["ship"]["fuel"], 0, "별 0개는 연료 변화 없음")
	t.eq(game.bond.game_wait(game.state(), MOON), 0, "별 0개는 쉬지 않고 바로 다시")
	t.ok(game.dispatch(play)["ok"], "별 2개")
	t.eq(Schema.bond_of(game.state(), MOON)["points"], 26, "친밀도 6 + 20")
	t.eq(game.state()["ship"]["fuel"], 30, "20점 × 1.5배")
	t.eq(game.bond.game_wait(game.state(), MOON), 30, "이웃은 30 tick 쉰다")
	t.code(game.dispatch(play), "LOCKED", "쉬는 동안에는 할 수 없다")
	game.router.step_ticks(30)
	t.fuel(game, 0)
	var was: Dictionary = game.router.snapshot()
	var promised: Dictionary = game.foresee({"type": "PLAY", "place_id": MOON, "stars": 3})
	t.eq(game.router.snapshot(), was, "받을 것을 미리 셈해도 여행은 그대로다")
	t.ok(game.dispatch({"type": "PLAY", "place_id": MOON, "stars": 3})["ok"], "다시 해서 별 3개")
	t.eq([promised["points"], promised["fuel"]], [int(Schema.bond_of(game.state(), MOON)["points"]) - int(Schema.bond_of(was, MOON)["points"]), int(game.state()["ship"]["fuel"]) - int(was["ship"]["fuel"])], "결과 종이에 적은 만큼 받는다")
	t.eq(game.foresee({"type": "PLAY", "place_id": MOON, "stars": 3}), {}, "이웃이 쉬는 동안에는 받을 것이 없다")
	t.eq(Schema.bond_of(game.state(), MOON)["points"], 44, "새 별 10 + 이미 딴 별 2×4 = 18")
	t.eq(Schema.bond_of(game.state(), MOON)["best"], 3, "가장 좋은 기록 3")
	t.eq(Schema.bond_of(game.state(), MOON)["plays"], 3, "함께 논 횟수")
	game.router.step_ticks(30)
	game.dispatch({"type": "PLAY", "place_id": MOON, "stars": 1})
	t.eq(Schema.bond_of(game.state(), MOON)["best"], 3, "낮은 점수로 기록이 내려가지 않는다")
	t.fuel(game, 45)
	game.router.step_ticks(30)
	game.dispatch({"type": "PLAY", "place_id": MOON, "stars": 3})
	t.eq(game.state()["ship"]["fuel"], game.balance.fuel_capacity_for(game.state()), "연료는 탱크만큼만 찬다")
	for wrong: Variant in [4, -1, "많이", null]:
		t.code(game.dispatch({"type": "PLAY", "place_id": MOON, "stars": wrong}), "INVALID_TARGET", "잘못된 별 %s" % str(wrong))
	game.dispatch({"type": "TAKEOFF"})
	t.code(game.dispatch(play), "INVALID_MODE", "궤도에서는 놀 수 없다")


## 이웃이 쉬기 전에 시작한 판은 늦게 끝나도 받아 준다. 쉬는 시간이 끝나도 이야기 종이의 단추는 그 자리에 그대로 있다.
static func _rest(t: RefCounted) -> void:
	t.suite("bond — 이웃이 쉬는 동안")
	var game: RefCounted = t.session(360, false)
	t.teleport(game, MOON)
	game.router.step_ticks(5)
	game.dispatch({"type": "GREET", "place_id": MOON, "neighbour_id": 0})
	var began := int(game.state()["tick"])
	game.router.step_ticks(20)
	t.ok(game.dispatch({"type": "PLAY", "place_id": MOON, "stars": 2, "began": began})["ok"], "친구가 먼저 끝냈다")
	game.router.step_ticks(4)
	for wrong: Variant in [began + 21, -1, "처음", null]:
		t.code(game.dispatch({"type": "PLAY", "place_id": MOON, "stars": 3, "began": wrong}), "LOCKED", "쉬는 동안 시작한 판은 안 된다(%s)" % str(wrong))
	var points: int = Schema.bond_of(game.state(), MOON)["points"]
	t.ok(game.dispatch({"type": "PLAY", "place_id": MOON, "stars": 3, "began": began})["ok"], "쉬기 전에 시작한 판은 받아 준다")
	t.eq(Schema.bond_of(game.state(), MOON)["points"], points + 18, "늦게 끝내도 친밀도와 연료를 받는다")
	# 이야기 종이
	var stub := Stub.new()
	stub.session = game
	var talk: Control = Talk.new()
	talk.setup_talk(stub, MOON, 0)
	t.eq(talk._acts.get_child_count(), 2, "전할 편지가 있으면 고를 것은 편지와 '다른 이야기' 둘뿐이다")
	talk._show_choices(true)
	var before: Array = talk._acts.get_children()
	var play: Button = before.filter(func(one: Node) -> bool: return one.has_meta("wait"))[0]
	t.ok(play.disabled, "쉬는 동안에는 놀이 단추가 꺼져 있다")
	var resting := play.text
	game.router.step_ticks(1)
	talk.on_state(game.state())
	t.ok(play.disabled and play.text != resting, "남은 시간이 줄어든다")
	game.router.step_ticks(30)
	talk.on_state(game.state())
	t.ok(not play.disabled and "쉬는" not in play.text, "다 쉬면 놀이 단추가 켜진다(%s)" % play.text)
	t.eq(talk._acts.get_children(), before, "단추는 하나도 새로 만들지 않는다")
	talk._show_letter()
	t.ok(stub.quiet and talk.quiet_toasts, "편지를 읽는 동안에는 알림과 이름표를 물린다")
	talk._show_choices()
	t.ok(not stub.quiet and not talk.quiet_toasts, "다 읽으면 돌아온다")
	talk.free()
	stub.free()


class Stub extends Node:
	var session: RefCounted
	var quiet := false

	func read_quietly(on: bool) -> void:
		quiet = on


static func _gaze(t: RefCounted) -> void:
	t.suite("bond — 나란히 앉아 별 보기")
	var game: RefCounted = t.session(360, false)
	t.patch(game, func(state: Dictionary) -> void: state["hero"] = "nabi")
	t.teleport(game, MOON)
	var gaze := {"type": "GAZE", "place_id": MOON}
	var before: Dictionary = game.router.snapshot()
	var refused: Dictionary = game.dispatch(gaze)
	t.code(refused, "LOCKED", "낯선 사이에는 아직 함께 보지 않는다")
	t.ok(str(refused["message"]).contains("아는 사이"), "언제 볼 수 있는지 알려 준다")
	t.eq(game.router.snapshot(), before, "거부 후 상태 불변")
	t.patch(game, func(state: Dictionary) -> void:
		state["bonds"][MOON] = Schema.new_bond()
		state["bonds"][MOON]["points"] = 20
		state["bonds"][MOON]["greeted"] = [0]
	)
	t.fuel(game, 0)
	t.ok(game.dispatch(gaze)["ok"], "아는 사이면 함께 본다")
	t.eq(Schema.bond_of(game.state(), MOON)["points"], 30, "처음 함께 보면 친밀도 +10")
	t.eq(game.state()["ship"]["fuel"], 15, "10점 × 1.5배")
	t.eq(Schema.bond_of(game.state(), MOON)["gazed"], true, "함께 본 기록")
	var meteor: String = game.letters.letter_for("gaze")
	t.ok(meteor in game.state()["letters"]["received"], "처음 별을 본 날 별똥별이 편지를 보낸다")
	t.eq(game.state()["letters"]["received"].count(meteor), 1, "한 통만 온다")
	var older: Dictionary = game.router.snapshot()
	older["letters"]["received"].erase(meteor)
	game.letters.backfill(older, game.balance)
	t.ok(meteor in older["letters"]["received"], "전에 별을 본 저장에도 편지를 채워 준다")
	before = game.router.snapshot()
	t.ok(game.dispatch(gaze)["ok"], "또 봐도 된다")
	t.eq(game.router.snapshot(), before, "두 번째부터는 점수를 주지 않는다")
	game.dispatch({"type": "TAKEOFF"})
	t.code(game.dispatch(gaze), "INVALID_MODE", "궤도에서는 나란히 앉을 수 없다")


static func _gift(t: RefCounted) -> void:
	t.suite("bond — 부탁: 앞 이웃의 답례가 다음 이웃의 부탁이 된다")
	var game: RefCounted = t.landed(360, MOON, false)
	var gift := {"type": "GIFT", "place_id": MOON}
	var before: Dictionary = game.router.snapshot()
	t.code(game.dispatch(gift), "LOCKED", "인사하기 전에는 부탁을 모른다")
	t.eq(game.router.snapshot(), before, "거부 후 상태 불변")
	game.dispatch({"type": "GREET", "place_id": MOON, "neighbour_id": 0})
	var research_before: int = game.state()["research"]
	t.ok(game.dispatch(gift)["ok"], "달토끼에게 얼음 10")
	t.eq(game.state()["ship"]["cargo"]["ice"], 10, "우주선 얼음 20 → 10")
	t.eq(game.state()["ship"]["cargo"]["metal"], 60, "답례 금속 +10")
	t.eq(Schema.bond_of(game.state(), MOON)["gift"], true, "부탁 완료 기록")
	t.eq(game.state()["research"] - research_before, 10, "연구 +10")
	before = game.router.snapshot()
	t.code(game.dispatch(gift), "INVALID_TARGET", "부탁은 한 번만")
	t.eq(game.router.snapshot(), before, "거부 후 상태 불변")

	game = t.landed(360, MARS, false)
	game.dispatch({"type": "GREET", "place_id": MARS, "neighbour_id": 1})
	t.patch(game, func(state: Dictionary) -> void:
		state["ship"]["cargo"]["metal"] = 5
		state["colonies"][MARS]["inventory"]["metal"] = 8
	)
	before = game.router.snapshot()
	var refused: Dictionary = game.dispatch({"type": "GIFT", "place_id": MARS})
	t.code(refused, "INSUFFICIENT_RESOURCE", "금속 13 으로는 20 을 줄 수 없다")
	t.ok(str(refused["message"]).contains("20개 가운데 13개"), "얼마나 있는지 알려 준다")
	t.eq(game.router.snapshot(), before, "거부 후 상태 불변 (조금만 빠지는 일 없음)")
	t.patch(game, func(state: Dictionary) -> void:
		state["colonies"][MARS]["inventory"]["metal"] = 30
	)
	t.ok(game.dispatch({"type": "GIFT", "place_id": MARS})["ok"], "우주선과 기지의 금속을 합쳐 낸다")
	t.eq(game.state()["ship"]["cargo"]["metal"], 0, "우주선 것을 먼저 쓴다")
	t.eq(t.inventory(game, "metal", MARS), 15, "모자란 만큼만 기지에서")
	t.eq(game.state()["ship"]["cargo"]["ice"], 30, "화성의 답례 얼음 +10")


static func _collect(t: RefCounted) -> void:
	t.suite("bond — 숨은 물건 찾기")
	var game: RefCounted = t.landed()
	var research_before: int = game.state()["research"]
	var result: Dictionary = game.dispatch({"type": "COLLECT", "place_id": MOON, "item_id": 3})
	t.ok(result["ok"], "물건 줍기")
	var item: String = game.worlds.found(MOON)["items"][3][0]
	t.ok(str(result["message"]).contains(item) and str(result["message"]).contains("(1/5)"), "이름과 찾은 수를 알려 준다")
	t.eq(Schema.bond_of(game.state(), MOON)["found"], [3], "찾은 물건 기록")
	t.eq(Schema.bond_of(game.state(), MOON)["points"], 3, "친밀도 +3")
	t.eq(game.state()["research"] - research_before, 2, "연구 +2")
	var before: Dictionary = game.router.snapshot()
	t.code(game.dispatch({"type": "COLLECT", "place_id": MOON, "item_id": 3}), "INVALID_TARGET", "같은 물건은 한 번만")
	t.code(game.dispatch({"type": "COLLECT", "place_id": MOON, "item_id": 5}), "INVALID_TARGET", "없는 물건")
	t.code(game.dispatch({"type": "COLLECT", "place_id": MOON, "item_id": -1}), "INVALID_TARGET", "음수 번호")
	t.eq(game.router.snapshot(), before, "거부 후 상태 불변")


static func _deliver(t: RefCounted) -> void:
	t.suite("bond — 편지 배달")
	var game: RefCounted = t.landed(360, MARS)
	var before: Dictionary = game.router.snapshot()
	var refused: Dictionary = game.dispatch({"type": "DELIVER", "place_id": MARS})
	t.code(refused, "INVALID_TARGET", "첫 편지는 달로 가는 편지")
	t.ok(str(refused["message"]).contains("절구"), "누구에게 갈 편지인지 알려 준다")
	t.eq(game.router.snapshot(), before, "거부 후 상태 불변")
	t.teleport(game, MOON)
	t.code(game.dispatch({"type": "MARK", "mark": "hands"}), "INVALID_TARGET", "첫 편지를 전하기 전에는 봉투에 그리지 않는다")
	t.ok(game.dispatch({"type": "DELIVER", "place_id": MOON})["ok"], "절구에게 첫 편지")
	t.code(game.dispatch({"type": "MARK", "mark": "모르는 그림"}), "INVALID_TARGET", "모르는 그림은 그리지 않는다")
	t.eq(Envelope.gather(game)[0]["lines"], [], "고르기 전에는 한가운데가 비어 있다")
	t.eq(Envelope.drawn(game), 0, "빈칸은 그림으로 세지 않는다")
	t.ok(game.dispatch({"type": "MARK", "mark": "hands"})["ok"], "봉투 한가운데의 그림을 고른다")
	t.eq(game.state()["mark"], "hands", "고른 그림이 남는다")
	t.eq(Envelope.drawn(game), 1, "고르면 한 장이 된다")
	t.code(game.dispatch({"type": "MARK", "mark": "steps"}), "INVALID_TARGET", "그림은 한 번만 고른다")
	t.eq(game.state()["mail"], 1, "다음 편지를 맡는다")
	t.eq(Schema.bond_of(game.state(), MOON)["points"], 25, "친밀도 +25")
	t.code(game.dispatch({"type": "DELIVER", "place_id": MOON}), "INVALID_TARGET", "같은 편지를 두 번 전하지 않는다")
	for index: int in range(1, game.worlds.delivery_count()):
		var post: Dictionary = game.worlds.delivery(index)
		t.teleport(game, post["to"])
		t.ok(game.dispatch({"type": "DELIVER", "place_id": post["to"]})["ok"], "%d번째 편지: %s에게" % [index + 1, post["to_name"]])
	t.eq(game.state()["mail"], 25, "편지 스물다섯 통을 모두 전했다")
	t.eq(game.state()["ship"]["body_id"], EARTH, "마지막 편지는 지구로 돌아온다")
	t.code(game.dispatch({"type": "DELIVER", "place_id": EARTH}), "INVALID_TARGET", "더 전할 편지는 없다")
	t.ok(game.missions.current(game.state()).is_empty(), "배달 길의 할 일을 모두 마쳤다")
	var drawn: Array = Envelope.gather(game)
	t.eq(drawn.size(), 24, "봉투에는 국장님을 뺀 스물네 이웃의 그림이 있다")
	t.ok(drawn.all(func(one: Dictionary) -> bool: return not one["lines"].is_empty()), "빈 그림이 없다")
	t.ok(range(1, 24).all(func(one: int) -> bool: return range(one + 1, 24).all(func(other: int) -> bool:
		return Envelope._seat(one).distance_to(Envelope._seat(other)) > 30.0 and Picture.star_seat(one).distance_to(Picture.star_seat(other)) > 60.0)), "그림끼리 겹치지 않는다")
	var state: Dictionary = game.state().duplicate(true)
	state.erase("mark")
	t.ok(not Schema.validate_state(state).is_empty(), "그림 자리가 없으면 옛 저장이다")
	t.eq(Schema.normalize(state)["mark"], "", "옛 저장은 빈 봉투로 이어 한다")
	state["mark"] = "별"
	t.ok(not Schema.validate_state(state).is_empty(), "모르는 그림은 걸러진다")


static func _letters(t: RefCounted) -> void:
	t.suite("bond — 우주가 보낸 편지")
	var game: RefCounted = t.session(360, false)
	t.eq(game.letters.ids().size(), 99, "편지 99통")
	t.patch(game, func(state: Dictionary) -> void: state["hero"] = "nabi")
	t.fuel(game, 30)
	t.arrive(game, MOON)
	var arrive_id: String = game.letters.letter_for("arrive:%s" % MOON)
	t.eq(game.state()["letters"]["received"], [arrive_id], "달에 도착하면 편지 한 통")
	t.eq(game.letters.unread(game.state()), [arrive_id], "아직 안 읽음")
	t.arrive(game, EARTH)
	game.dispatch({"type": "LAND", "body_id": EARTH})
	t.eq(game.state()["letters"]["received"].size(), 2, "지구에 처음 내려도 한 통")
	t.arrive(game, MOON)
	t.eq(game.state()["letters"]["received"].size(), 2, "다시 가도 같은 편지는 또 오지 않는다")
	game.dispatch({"type": "LAND", "body_id": MOON})
	var right: int = game.letters.letter(arrive_id)["right"]
	var before: Dictionary = game.router.snapshot()
	t.code(game.dispatch({"type": "READ_LETTER", "letter_id": "없는편지"}), "INVALID_TARGET", "받지 않은 편지는 읽을 수 없다")
	t.eq(game.router.snapshot(), before, "거부 후 상태 불변")
	t.ok(game.dispatch({"type": "READ_LETTER", "letter_id": arrive_id, "choice": (right + 1) % 3})["ok"], "읽고 다른 답을 골라도 괜찮다")
	t.eq(game.state()["letters"]["right"], [], "소인은 아직 없다")
	t.eq(game.letters.unread(game.state()).size(), 1, "읽은 편지로 바뀐다")
	game.dispatch({"type": "READ_LETTER", "letter_id": arrive_id, "choice": right})
	t.eq(game.state()["letters"]["right"], [arrive_id], "다시 골라 맞히면 소인이 찍힌다")
	game.dispatch({"type": "GREET", "place_id": MOON, "neighbour_id": 0})
	game.dispatch({"type": "PLAY", "place_id": MOON, "stars": 3})
	t.ok(game.letters.letter_for("stars:%s" % MOON) in game.state()["letters"]["received"], "별 3개를 따면 편지")
	t.ok(game.letters.letter_for("level3:%s" % MOON) not in game.state()["letters"]["received"], "아직 단짝은 아니다")
	game.dispatch({"type": "DELIVER", "place_id": MOON})
	game.dispatch({"type": "GIFT", "place_id": MOON})
	for index: int in range(1, 5):
		game.dispatch({"type": "GREET", "place_id": MOON, "neighbour_id": index})
	t.eq(game.bond.level(game.state(), MOON), 3, "단짝이 되었다")
	t.ok(game.letters.letter_for("level3:%s" % MOON) in game.state()["letters"]["received"], "단짝이 되면 편지")


static func _relay(t: RefCounted) -> void:
	t.suite("bond — 블랙홀 중계소: 편지 새총과 시간 우체통")
	var game: RefCounted = t.session(360, false)
	var shoot := {"type": "SLINGSHOT", "place_id": "gaiabh1", "stars": 2}
	t.code(game.dispatch(shoot), "INVALID_MODE", "지구에서는 쏠 수 없다")
	t.teleport(game, "gaiabh1", false)
	t.fuel(game, 0)
	t.ok(game.dispatch(shoot)["ok"], "가이아 BH1 에서 별 2개")
	t.eq(game.state()["ship"]["fuel"], 40, "새 별마다 연료 20")
	t.code(game.dispatch(shoot), "LOCKED", "다음 편지를 싣는 동안 기다린다")
	game.router.step_ticks(20)
	t.fuel(game, 0)
	shoot["stars"] = 3
	game.dispatch(shoot)
	t.eq(game.state()["ship"]["fuel"], 36, "새 별 20 + 이미 딴 별 2×8")
	t.ok(game.letters.letter_for("stars:gaiabh1") in game.state()["letters"]["received"], "별 3개면 편지")
	t.eq(Schema.validate_state(game.router.snapshot()), "", "중계소 기록도 스키마를 통과한다")
	t.code(game.dispatch({"type": "SLINGSHOT", "place_id": "sol.jupiter", "stars": 1}), "INVALID_MODE", "목성에는 중계소가 없다")

	var write := {"type": "WRITE_CAPSULE", "place_id": "gaiabh1", "text": "  나중의 나야, 잘 지내?  "}
	t.code(game.dispatch({"type": "WRITE_CAPSULE", "place_id": "gaiabh1", "text": "   "}), "INVALID_TARGET", "빈 편지는 넣지 않는다")
	t.ok(game.dispatch(write)["ok"], "시간 우체통에 편지를 넣는다")
	t.eq(game.state()["capsule"]["text"], "나중의 나야, 잘 지내?", "앞뒤 빈칸을 다듬는다")
	t.code(game.dispatch(write), "LOCKED", "한 번에 한 통")
	t.code(game.dispatch({"type": "OPEN_CAPSULE"}), "LOCKED", "아직 오는 중")
	game.router.step_ticks(120)
	t.ok(game.dispatch({"type": "OPEN_CAPSULE"})["ok"], "120 tick 뒤에 도착한다")
	t.eq(game.state()["capsule"], null, "읽고 나면 비워진다")


static func _trips(t: RefCounted) -> void:
	t.suite("bond — 별자리 편지 길")
	var game: RefCounted = t.session(360, false)
	var fly := {"type": "TRIP", "trip_id": "orion", "stars": 2}
	t.fuel(game, 0)
	t.ok(game.dispatch(fly)["ok"], "오리온자리 편지 길을 별 2개로")
	t.eq(game.state()["ship"]["fuel"], 16, "새 별마다 연료 8")
	t.ok(game.letters.letter_for("trips:1") in game.state()["letters"]["received"], "처음 다녀오면 편지")
	t.fuel(game, 0)
	fly["stars"] = 3
	game.dispatch(fly)
	t.eq(game.state()["ship"]["fuel"], 12, "새 별 8 + 이미 딴 별 2×2")
	fly["stars"] = 1
	game.dispatch(fly)
	t.eq(game.state()["trips"]["orion"]["best"], 3, "가장 좋은 기록이 남는다")
	t.eq(Schema.validate_state(game.router.snapshot()), "", "여행 기록도 스키마를 통과한다")
	t.code(game.dispatch({"type": "TRIP", "trip_id": "nowhere", "stars": 1}), "INVALID_TARGET", "없는 별자리")
	t.code(game.dispatch({"type": "TRIP", "trip_id": "leo", "stars": 0}), "INVALID_TARGET", "별 0개는 없다")
	t.code(game.dispatch({"type": "TRIP", "trip_id": "leo", "stars": 4}), "INVALID_TARGET", "별 4개도 없다")
	for id: String in ["leo", "lyra", "cygnus", "gemini"]:
		game.dispatch({"type": "TRIP", "trip_id": id, "stars": 1})
	t.ok(game.letters.letter_for("trips:5") in game.state()["letters"]["received"], "다섯 곳을 다녀오면 또 편지")
	var old: Dictionary = game.router.snapshot()
	old.erase("trips")
	t.eq(Schema.validate_state(Schema.normalize(old)), "", "편지 길이 없던 때의 저장도 읽는다")


static func _heroes(t: RefCounted) -> void:
	t.suite("bond — 집배원 여섯의 특기")
	var game: RefCounted = t.session(360, false)
	t.code(game.dispatch({"type": "CHOOSE_HERO", "hero_id": "아무개"}), "INVALID_TARGET", "없는 집배원")
	t.teleport(game, MOON)
	t.code(game.dispatch({"type": "CHOOSE_HERO", "hero_id": "bori"}), "INVALID_MODE", "달에서는 바꿀 수 없다")
	game.dispatch({"type": "GREET", "place_id": MOON, "neighbour_id": 0})
	t.eq(Schema.bond_of(game.state(), MOON)["points"], 8, "하루는 인사를 더 잘한다 (+2)")
	t.teleport(game, EARTH)
	t.ok(game.dispatch({"type": "CHOOSE_HERO", "hero_id": "kkomul"})["ok"], "지구 우체국에서는 바꿀 수 있다")
	t.eq(game.balance.game_rest_ticks("kkomul"), 15, "꼬물은 쉬는 시간이 절반")
	t.eq(game.balance.perk("nabi", "jump_percent", 100), 150, "나비는 높이 뛴다")
	t.eq(game.balance.perk("bori", "notice_percent", 100), 200, "보리는 멀리서도 물건 냄새를 맡는다")
	# 모아는 놀이에서 별을 얻으면 3 을 더 받는다. 별이 없으면 받지 않는다
	var got := []
	for hero_id: String in ["haru", "moa"]:
		var trip: RefCounted = t.session(360, false)
		trip.dispatch({"type": "CHOOSE_HERO", "hero_id": hero_id})
		t.teleport(trip, MOON)
		trip.dispatch({"type": "GREET", "place_id": MOON, "neighbour_id": 1})
		var before: int = Schema.bond_of(trip.state(), MOON)["points"]
		trip.dispatch({"type": "PLAY", "place_id": MOON, "stars": 0})
		var none: int = Schema.bond_of(trip.state(), MOON)["points"]
		trip.dispatch({"type": "PLAY", "place_id": MOON, "stars": 2})
		got.append([none - before, Schema.bond_of(trip.state(), MOON)["points"] - none])
	t.eq(got, [[0, 20], [0, 23]], "모아는 놀이에서 별을 얻으면 친밀도를 3 더 받는다")
	for hero_id: String in game.worlds.hero_ids():
		var others: Array = game.worlds.neighbours(EARTH, hero_id)
		var names: Array = others.map(func(person: Dictionary) -> String: return str(person.get("hero", "")))
		t.ok(others.size() == 6 and hero_id not in names and others[0]["name"] == "국장님" and game.balance.folk_count(EARTH) == others.size(),
				"%s로 떠나면 지구에는 국장님과 나머지 다섯이 남는다" % hero_id)
	t.eq([game.balance.native_count(EARTH), game.balance.folk_count(MOON)], [5, 5], "지구의 집은 다섯 채 그대로다. 땅의 모양이 바뀌지 않는다")
	t.ok(game.dispatch({"type": "GREET", "place_id": EARTH, "neighbour_id": 5})["ok"], "우체국 옆의 여섯째와도 인사한다")
	t.code(game.dispatch({"type": "GREET", "place_id": EARTH, "neighbour_id": 6}), "INVALID_TARGET", "일곱째는 없다")


static func _korean(t: RefCounted) -> void:
	t.suite("bond — 조사")
	for row: Array in [["달", "으로", "달로"], ["화성", "으로", "화성으로"], ["지구", "으로", "지구로"], ["이오", "과", "이오와"],
			["타이탄", "을", "타이탄을"], ["M87*", "으로", "M87*로"], ["PSR c", "이", "PSR c가"], ["190", "으로", "190으로"],
			["127", "으로", "127로"], ["금속", "은", "금속은"]]:
		t.eq(Korean.josa(row[0], row[1]), row[2], "%s + %s" % [row[0], row[1]])
