extends RefCounted
## 춤과 표정: 곳마다 이곳의 춤이 있는지, 배우면 무엇이 달라지는지, 어떤 인형이 춰도 몸이 어긋나지 않는지.

const Dances := preload("res://src/content/dances.gd")
const Moves := preload("res://scenes/characters/dance_moves.gd")
const Figure := preload("res://scenes/characters/figure.gd")
const Neighbours := preload("res://scenes/surface/neighbours.gd")
const Exo := preload("res://src/catalog/exo_catalog.gd")
const ExoWorlds := preload("res://src/content/exo_worlds.gd")
const Schema := preload("res://src/contracts/schema.gd")
const Calls := preload("res://src/content/calls.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Say := preload("res://src/core/say.gd")

const MOON := "sol.earth.moon"


static func run(t: RefCounted) -> void:
	_table(t)
	_learn(t)
	_same_species(t)
	_poses(t)
	_figures(t)


static func _table(t: RefCounted) -> void:
	t.suite("dances — 곳마다 이곳의 춤이 있다")
	var game: RefCounted = t.session()
	var ids: Array = Dances.LIST.map(func(row: Array) -> String: return row[0])
	t.eq(Dances.HEROES, game.worlds.hero_ids(), "집배원 여섯은 저마다 제 춤을 안다")
	t.ok(Dances.HEROES.all(func(id: String) -> bool: return id in ids), "그 춤이 모두 목록에 있다")
	t.eq(ids[37], "ray", "먼저 있던 춤의 번호는 그대로다. 다른 컴퓨터의 친구와 번호로 주고받는다")
	for id: String in game.worlds.world_ids():
		t.eq(Dances.of_place(id), id, "%s 의 춤" % id)
	t.eq(Dances.of_place("gaiabh1"), "", "이웃이 없는 중계소에는 배울 춤이 없다")
	t.eq(Dances.of_place("haru"), "", "집배원의 춤은 배우는 곳이 없다")
	var kinds := {}
	for id: String in Exo.ids():
		kinds[Dances.of_place(id)] = true
	t.eq(kinds.size(), ExoWorlds.SPECIES.size(), "외계행성의 여덟 종족마다 춤이 하나씩")
	t.ok(not kinds.has(""), "춤이 없는 외계행성은 없다")
	t.eq(Dances.to_learn(), 33, "배울 수 있는 춤")
	var bad := []
	var names := {}
	for row: Array in Dances.LIST:
		names[row[1]] = true
		if not (str(row[1]).ends_with("춤") and str(row[2]).ends_with("요.")):
			bad.append(row[0])
		var sounds := 0
		for half: int in range(str(row[3]).length()):
			var sound: Array = Dances.sound_at(row[0], half)
			if not sound.is_empty():
				sounds += 1
				if not Sfx.has(sound[0]):
					bad.append([row[0], sound[0]])
		if sounds == 0:
			bad.append([row[0], "소리 없음"])
	t.eq(bad, [], "이름은 춤으로, 까닭은 해요체로 끝나고 장단에는 있는 소리만 쓴다")
	t.eq(names.size(), Dances.LIST.size(), "이름이 모두 다르다")
	t.eq(Dances.FACES.size(), Dances.FACE_NAMES.size(), "표정마다 이름이 있다")
	for face: String in Dances.FACES + range(Calls.LIST.size()).map(func(number: int) -> String: return Calls.face(number)):
		t.ok(Figure.FACES.has(face), "%s 는 지을 수 있는 표정이다" % face)
	var moods := 0
	for id: String in game.worlds.world_ids():
		for person: Dictionary in game.worlds.neighbours(id, "haru"):
			if person.has("mood"):
				moods += 1
				t.ok(Figure.FACES.has(person["mood"]), "%s 의 인사말 표정 %s" % [person["name"], person["mood"]])
	for index: int in range(game.worlds.delivery_count()):
		var post: Dictionary = game.worlds.delivery(index)
		if post.has("mood"):
			moods += 1
			t.ok(Figure.FACES.has(post["mood"]), "'%s' 답장의 표정 %s" % [post["title"], post["mood"]])
	t.ok(moods > 40, "말의 내용에 맞는 표정을 짓는다 (%d곳)" % moods)
	t.eq(game.worlds.neighbour("sol.earth", 1, "haru").get("mood"), "teary", "라이카 이야기는 웃으며 하지 않는다")
	t.ok(not Dances.has(-1) and not Dances.has(Dances.LIST.size()) and Dances.has(0), "없는 번호는 걸러진다")


static func _learn(t: RefCounted) -> void:
	t.suite("dances — 함께 추면 배운다")
	var game: RefCounted = t.session(360, false)
	t.patch(game, func(state: Dictionary) -> void: state["hero"] = "nabi")
	var dance := {"type": "DANCE", "place_id": MOON}
	t.ok(not game.dispatch(dance)["ok"], "그곳에 내려야 춘다")
	t.teleport(game, MOON)
	t.patch(game, func(state: Dictionary) -> void: state["discovered"].append(MOON))
	t.fuel(game, 0)
	t.eq(Dances.learnt(game.state()), [], "처음에는 배운 춤이 없다")
	t.ok(not "dance" in game.bond.waiting(game.state(), MOON), "아직 춤 도장이 없다")
	var got: Dictionary = game.dispatch(dance)
	t.ok(got["ok"], "말을 몰라도, 인사하기 전에도 함께 출 수 있다")
	t.ok(str(got["message"]).contains("둥실 방아춤") and str(got["message"]).contains("배웠어요"), "무슨 춤을 배웠는지 알려 준다")
	t.eq(Schema.bond_of(game.state(), MOON)["points"], game.balance.bond_points("dance"), "친밀도가 오른다")
	t.ok(int(game.state()["ship"]["fuel"]) > 0, "연료도 찬다")
	t.eq(Dances.learnt(game.state()), [MOON], "배운 춤에 적힌다")
	t.ok("dance" in game.bond.waiting(game.state(), MOON), "탐험 수첩에 찍을 도장이 생긴다")
	var before: Dictionary = game.router.snapshot()
	t.ok(game.dispatch(dance)["ok"], "또 춰도 된다")
	t.eq(game.router.snapshot(), before, "두 번째부터는 점수를 주지 않는다")
	t.eq(Schema.validate_state(game.state()), "", "규칙에 맞는 상태다")
	var old: Dictionary = game.router.snapshot()
	old["bonds"][MOON].erase("danced")
	t.ok(game.router.restore(Schema.normalize(old)), "춤이 없던 때의 저장도 열린다")
	t.eq(Schema.bond_of(game.state(), MOON)["danced"], false, "아직 배우지 않은 것으로 본다")
	var broken: Dictionary = game.router.snapshot()
	broken["bonds"][MOON]["danced"] = "yes"
	t.ok(not game.router.restore(broken), "망가진 값은 거른다")


static func _same_species(t: RefCounted) -> void:
	t.suite("dances — 같은 종족은 같은 춤을 춘다")
	var game: RefCounted = t.session(360, false)
	var places: Array = Exo.ids().filter(func(id: String) -> bool: return Dances.of_place(id) == "ember").slice(0, 2)
	t.eq(places.size(), 2, "불씨가 사는 곳 둘")
	t.teleport(game, places[0])
	t.ok(str(game.dispatch({"type": "DANCE", "place_id": places[0]})["message"]).contains("배웠어요"), "처음 만난 마을에서 배운다")
	t.teleport(game, places[1])
	t.ok(str(game.dispatch({"type": "DANCE", "place_id": places[1]})["message"]).contains("함께 췄어요"), "다른 마을에서는 아는 춤을 함께 춘다")
	t.eq(Dances.learnt(game.state()), ["ember"], "배운 춤은 하나로 센다")


static func _poses(t: RefCounted) -> void:
	t.suite("dances — 몸짓")
	var still := []
	var wild := []
	var jumpy := []
	for row: Array in Dances.LIST:
		var pose := Moves.Pose.new()
		var before := Moves.Pose.new()
		var moved := 0.0
		for step: int in range(16 * 32):
			var b := step / 32.0
			Moves.strike(row[0], b, pose)
			moved = maxf(moved, absf(pose.lift) + absf(pose.side) + absf(pose.ahead) + absf(pose.roll) + absf(pose.pitch) + absf(pose.tall) + absf(pose.out_r) + absf(pose.head.x) + absf(pose.head.z) + absf(pose.head.y))
			for value: float in [pose.lift, pose.side, pose.ahead, pose.yaw, pose.roll, pose.pitch, pose.twist, pose.tall, pose.size, pose.out_r, pose.out_l, pose.fwd_r, pose.fwd_l, pose.leg_r, pose.leg_l]:
				if not is_finite(value) and row[0] not in wild:
					wild.append(row[0])
			if (pose.lift < -0.4 or pose.lift > 2.2 or absf(pose.side) > 1.3 or absf(pose.ahead) > 1.2 or pose.size <= 0.5 or pose.tall < -0.6) and row[0] not in wild:
				wild.append(row[0])
			if step > 0 and absf(pose.lift - before.lift) > 0.6 and row[0] not in jumpy:
				jumpy.append(row[0])
			before.lift = pose.lift
		if moved < 0.12:
			still.append(row[0])
	t.eq(still, [], "가만히 서 있기만 하는 춤은 없다")
	t.eq(wild, [], "제자리에서 멀리 벗어나거나 셈이 깨지지 않는다")
	t.eq(jumpy, [], "한 박의 32분의 1 사이에 순간이동하지 않는다")


static func _figures(t: RefCounted) -> void:
	t.suite("dances — 어떤 인형이든 춘다")
	var worlds: RefCounted = t.session().worlds
	var looks: Array = worlds.hero_ids().map(func(id: String) -> Array: return [id, {}])
	for id: String in worlds.world_ids():
		looks.append(Neighbours.figure_of(id, 0, worlds.neighbours(id, "haru")[0]))
	for kind: String in ExoWorlds.SPECIES:
		var place: String = Exo.ids().filter(func(id: String) -> bool: return ExoWorlds.kind_of(id) == kind)[0]
		looks.append(Neighbours.figure_of(place, 0, worlds.neighbours(place, "haru")[0]))
	var broken := []
	for look: Array in looks:
		var node := Figure.new()
		node.setup(look[0], look[1])
		for row: Array in Dances.LIST:
			node.dance(row[0], 1.0)
			node.feel(Dances.FACES[Dances.index_of(row[0]) % Dances.FACES.size()], 0.4)
			for step: int in range(3):
				node._process(0.11)
			if node.dancing() != row[0] or not node.transform.is_finite():
				broken.append([look[0], row[0]])
		node.stop_dance()
		node.relax()
		for step: int in range(40):
			node._process(0.05)
		if not node.dancing().is_empty() or not node.feeling().is_empty():
			broken.append([look[0], "멈추지 않음"])
		node.free()
	t.eq(broken, [], "인형 %d가지가 모든 춤을 추고 멈춘다" % looks.size())
