extends RefCounted
## 전체 플레이 검증: 화면의 할 일 안내만 따라가서 처음부터 끝까지 갈 수 있는지.
## 실제 새 게임(연료 20)에서 시작하고, 플레이어가 누를 수 있는 명령만 쓴다. 상태를 직접 고치지 않는다.

const Schema := preload("res://src/contracts/schema.gd")

const EARTH := "sol.earth"
const MOON := "sol.earth.moon"
const BUILD_MISSIONS := {"solar": "solar", "miner": "miner", "refiner": "refiner", "storage": "storage", "lab": "lab",
		"assembler": "assembler", "fuel": "fuel_plant"}


static func run(t: RefCounted) -> void:
	_post_road(t, "보통 실력 (늘 별 2개, 이웃과 다 인사하고 부탁도 들어줌)", 2, true, 0)
	_post_road(t, "잘하는 사람 (늘 별 3개, 이웃과 다 인사하고 부탁도 들어줌)", 3, true, 0)
	_post_road(t, "서툰 사람 (늘 별 1개, 이웃과 다 인사하고 부탁도 들어줌)", 1, true, 0)
	# 편지 받는 이만 만나는 급한 사람. 연료가 모자라면 할 일 안내대로 그 마을에서 다른 일을 하나 한다. 별을 몇 개 따든 같은 놀이를 되풀이하지 않는다
	for stars: int in [1, 2, 3]:
		_post_road(t, "급한 사람 (늘 별 %d개, 편지 받는 이만 만남)" % stars, stars, false, 0)
	_relay_road(t, false)
	_relay_road(t, true)
	_base_road(t)


## 배달 길을 처음부터 끝까지. max_extra 는 연료를 더 모으려고 다시 논 횟수의 한도.
static func _post_road(t: RefCounted, who: String, stars: int, friendly: bool, max_extra: int) -> void:
	t.suite("playthrough — 배달 길 완주: %s" % who)
	var game: RefCounted = t.Session.new(t.TEST_SAVE)
	game.autosave_enabled = false
	game.begin(2027, "haru")
	var log := {"extra": 0, "where": [], "helped": 0}
	var stuck := ""
	var guard := 0
	while guard < 2000 and stuck.is_empty():
		guard += 1
		var mission: Dictionary = game.missions.current(game.state())
		if mission.is_empty():
			break
		if not _post_step(game, mission, stars, friendly, log):
			stuck = "%s (%s)" % [mission["id"], mission["title"]]
	var state: Dictionary = game.state()
	var done: Dictionary = game.missions.progress(state)
	t.eq(stuck, "", "막히는 할 일 없음")
	t.eq(done["done"], done["total"], "할 일 %d개를 모두 마침" % int(done["total"]))
	t.eq(state["mail"], 25, "편지 스물다섯 통 배달")
	t.eq(Schema.validate_state(game.router.snapshot()), "", "끝난 뒤에도 상태가 올바르다")
	t.ok(int(log["extra"]) <= max_extra, "연료를 모으려고 다시 논 횟수 %d번 (%d번까지 허용)" % [log["extra"], max_extra])
	t.ok(int(state["tick"]) < 20000, "날아가고 기다린 시간 %d초 (1배속)" % int(state["tick"]))
	print("  다시 논 곳: %s · 우체국이 우표값을 낸 길 %d번 · 받은 편지 %d통 · 연료 탱크 %d" % [str(log["where"]), log["helped"], state["letters"]["received"].size(),
			game.balance.fuel_capacity_for(state)])


static func _post_step(game: RefCounted, mission: Dictionary, stars: int, friendly: bool, log: Dictionary) -> bool:
	var id: String = mission["id"]
	var here: String = game.state()["ship"]["body_id"]
	if id == "greet_chief":
		# 여유 있는 사람만 떠나기 전에 우체국 식구와 다 인사하고 한 판 논다
		var met: bool = _visit(game, stars, true) if friendly else game.dispatch({"type": "GREET", "place_id": EARTH, "neighbour_id": 0})["ok"]
		return met and game.dispatch({"type": "TAKE_LETTER"})["ok"]
	if id.begins_with("play:"):
		return _play(game, here, stars)
	if id.begins_with("go:"):
		var target: String = mission["place_id"]
		var quote: Dictionary = game.navigation.quote(game.state(), target)
		if quote["code"] == "INSUFFICIENT_FUEL" and not str(quote["tip"]).is_empty() and mission["hint"] == quote["tip"]:
			# 안내가 시키는 대로 이곳에서 다른 일을 하나 한다. 여기서는 다른 이웃과 인사한다
			return _play(game, here, stars) if not game.navigation.postage.played(game.state()) else _meet_another(game, here)
		if quote["code"] == "INSUFFICIENT_FUEL":
			# 여기 이웃과 다시 놀아 연료를 채운다(안내 문구가 시키는 대로).
			if not game.worlds.has_world(here):
				return false
			var before: int = game.state()["ship"]["fuel"]
			if not _play(game, here, stars):
				return false
			log["extra"] += 1
			log["where"].append(here)
			return int(game.state()["ship"]["fuel"]) > before
		log["helped"] += int(quote["help"] > 0)
		if not game.dispatch({"type": "TRAVEL", "body_id": target})["ok"]:
			return false
		game.router.step_ticks(int(game.state()["ship"]["travel_ticks_remaining"]))
		return game.state()["ship"]["body_id"] == target
	if id.begins_with("deliver:"):
		if game.state()["ship"]["mode"] != Schema.SURFACE:
			if not game.dispatch({"type": "LAND", "body_id": here})["ok"]:
				return false
		return _visit(game, stars, friendly, not mission["id"].ends_with("d01")) and game.dispatch({"type": "DELIVER", "place_id": here})["ok"]
	return false


## 늘 지구를 거쳐 가는 사람. 지구에서 국장님과 다른 이웃 하나와 인사하고 한 판 놀았다. 다른 마을에서는 받는 이와 인사하고 편지만 전한다.
## 예전 규칙에서는 지구에서 한 그 한 판으로 열일곱 번 도움을 받았다. kind: 편지를 맡은 마을마다 놀이 한 판과 다른 이웃과의 인사도 하는 사람
static func _relay_road(t: RefCounted, kind: bool) -> void:
	t.suite("playthrough — 늘 지구를 거쳐 가기: %s" % ("마을마다 놀고 인사하는 사람" if kind else "편지만 전하는 사람"))
	var game: RefCounted = t.Session.new(t.TEST_SAVE)
	game.autosave_enabled = false
	game.begin(2027, "haru")
	for index: int in [0, 1]:
		game.dispatch({"type": "GREET", "place_id": EARTH, "neighbour_id": index})
	_play(game, EARTH, 1)
	game.dispatch({"type": "TAKE_LETTER"})
	var helped := 0
	var refused := 0
	var paid := 0
	var named := true
	while int(game.state()["mail"]) < 24:
		var post: Dictionary = game.bond.delivery(game.state())
		var target: String = post["to"]
		var quote: Dictionary = game.navigation.quote(game.state(), target)
		if quote["ok"] and quote["help"] > 0:
			helped += 1
			paid += int(quote["help"])
		elif not quote["ok"]:
			refused += 1
			named = named and str(quote["tip"]).contains(game.catalog.short_name(game.navigation.postage.giver(game.state())))
			t.fuel(game, int(quote["fuel"]))            # 다음 편지에서도 견주어 보려고 채워 준다
		if not t.ok(_go(game, target), "%s에 닿는다" % target):
			return
		game.dispatch({"type": "GREET", "place_id": target, "neighbour_id": 0})
		t.ok(game.dispatch({"type": "DELIVER", "place_id": target})["ok"], "%s에게 전한다" % post["to_name"])
		if kind:
			_play(game, target, 1)
			_meet_another(game, target)
		if not t.ok(_go(game, EARTH), "지구로 돌아온다"):
			return
	if kind:
		t.eq(refused, 0, "마을마다 놀고 인사했으면 지구에 들렀다 가도 늘 떠날 수 있다")
		t.ok(helped > 0, "모자란 우표값은 우체국이 낸다(%d번)" % helped)
	else:
		t.eq(helped, 0, "지구에서 한 번 해 둔 일로는 한 번도 도움을 받지 못한다")
		t.ok(refused > 0 and named, "그때마다 편지를 맡긴 마을의 이름을 댄다")
	print("  우체국이 우표값을 낸 길 %d번(연료 %d) · 연료가 모자라 막힌 길 %d번" % [helped, paid, refused])


static func _meet_another(game: RefCounted, here: String) -> bool:
	if game.state()["ship"]["mode"] == Schema.ORBIT and not game.dispatch({"type": "LAND", "body_id": here})["ok"]:
		return false
	for index: int in range(game.balance.native_count(here)):
		if index not in Schema.bond_of(game.state(), here)["greeted"]:
			return game.dispatch({"type": "GREET", "place_id": here, "neighbour_id": index})["ok"]
	return false


## 한 곳에 들러 하는 일: 인사 → 부탁 → 놀이 한 판 → 물건 둘 줍기.
static func _visit(game: RefCounted, stars: int, friendly: bool, plays: bool = true) -> bool:
	var here: String = game.state()["ship"]["body_id"]
	var bond: Dictionary = Schema.bond_of(game.state(), here)
	for index: int in range(5 if friendly else 1):
		if index not in bond["greeted"] and not game.dispatch({"type": "GREET", "place_id": here, "neighbour_id": index})["ok"]:
			return false
	if friendly:
		if not game.worlds.wish(here).is_empty() and not bond["gift"]:
			if not game.dispatch({"type": "GIFT", "place_id": here})["ok"]:
				return false
		for item: int in range(2):
			if item not in bond["found"] and not game.dispatch({"type": "COLLECT", "place_id": here, "item_id": item})["ok"]:
				return false
	return not plays or bond["plays"] > 0 or _play(game, here, stars)


static func _play(game: RefCounted, body_id: String, stars: int) -> bool:
	if game.state()["ship"]["mode"] == Schema.ORBIT and not game.dispatch({"type": "LAND", "body_id": body_id})["ok"]:
		return false
	game.router.step_ticks(game.bond.game_wait(game.state(), body_id))
	return game.dispatch({"type": "PLAY", "place_id": body_id, "stars": stars})["ok"]


## 기지 갈래: 도우미 추천만 따라 달에서 자율 운영과 연료 합성기까지.
static func _base_road(t: RefCounted) -> void:
	t.suite("playthrough — 기지 짓기 완주: 도우미 추천만 따르기")
	var game: RefCounted = t.Session.new(t.TEST_SAVE)
	game.autosave_enabled = false
	game.begin(2027, "dalgrak")
	game.dispatch({"type": "TAKE_LETTER"})
	var stuck := ""
	var guard := 0
	while guard < 900 and stuck.is_empty():
		guard += 1
		var mission: Dictionary = game.missions.current(game.state(), "base")
		if mission.is_empty():
			break
		if not _base_step(game, mission["id"]):
			stuck = "%s (%s)" % [mission["id"], mission["title"]]
	var done: Dictionary = game.missions.progress(game.state(), "base")
	t.eq(stuck, "", "막히는 할 일 없음")
	t.eq(done["done"], done["total"], "기지 할 일 %d개를 모두 마침" % int(done["total"]))
	t.eq(Schema.validate_state(game.router.snapshot()), "", "끝난 뒤에도 상태가 올바르다")
	print("  기지 완성까지 %d초 (1배속)" % int(game.state()["tick"]))


static func _base_step(game: RefCounted, id: String) -> bool:
	if id.begins_with("research_"):
		game.router.step_ticks(20)
		return true
	if not _go(game, MOON):
		return false
	if id == "unload":
		return _unload(game)
	if id == "fuel" and "fuel_synthesis" not in game.unlocked():
		game.router.step_ticks(20) # 도움말대로 연구가 쌓이기를 기다린다
		return true
	if id == "autopilot":
		return game.dispatch({"type": "SET_AUTOPILOT", "colony_id": MOON, "enabled": true})["ok"]
	return BUILD_MISSIONS.has(id) and _build_toward(game, BUILD_MISSIONS[id])


static func _go(game: RefCounted, body_id: String) -> bool:
	var ship: Dictionary = game.state()["ship"]
	if ship["body_id"] != body_id:
		if not game.dispatch({"type": "TRAVEL", "body_id": body_id})["ok"]:
			return false
		game.router.step_ticks(int(game.state()["ship"]["travel_ticks_remaining"]))
	if game.state()["ship"]["mode"] == Schema.ORBIT:
		return game.dispatch({"type": "LAND", "body_id": body_id})["ok"]
	return true


## 달 기지에 type 시설이 생기도록 한 걸음: 추천을 따르고, 재료가 모자라면 기다리거나 지구에서 채워 온다.
static func _build_toward(game: RefCounted, type: String) -> bool:
	var colony: Dictionary = game.state()["colonies"][MOON]
	var command := {}
	var shortage := {}
	var advice: Array = game.advisor.recommend(game.state(), MOON)
	if not advice.is_empty() and type != "storage":
		command = advice[0]["command"]
		shortage = advice[0]["shortage"]
	else:
		var cell: Vector2i = game.advisor.free_cell(colony)
		command = {"type": "BUILD", "colony_id": MOON, "building_type": type, "grid_x": cell.x, "grid_y": cell.y}
		shortage = game.colony.cost_shortage(colony, type)
	if shortage.is_empty():
		return game.dispatch(command)["ok"]
	var cargo: Dictionary = game.state()["ship"]["cargo"]
	if (Schema.amount(cargo, "parts") > 0 or Schema.amount(cargo, "metal") > 0) and _unload(game):
		return true
	if shortage.has("parts") and not _has(colony, "assembler"):
		return _go(game, EARTH) # 지구에 내리면 짐이 저절로 찬다
	game.router.step_ticks(10)
	return true


static func _has(colony: Dictionary, type: String) -> bool:
	for building: Dictionary in colony["buildings"]:
		if building["type"] == type:
			return true
	return false


## 우주선의 금속·부품을 기지로 옮긴다(저장 공간이 허락하는 만큼).
static func _unload(game: RefCounted) -> bool:
	var moved := false
	for resource: String in ["parts", "metal"]:
		var colony: Dictionary = game.state()["colonies"][MOON]
		var amount: int = mini(Schema.amount(game.state()["ship"]["cargo"], resource),
				int(colony["capacity"]) - Schema.total(colony["inventory"]))
		if amount > 0:
			moved = game.dispatch({"type": "TRANSFER", "colony_id": MOON, "resource": resource, "amount": amount,
					"direction": "ship_to_colony"})["ok"] or moved
	return moved
