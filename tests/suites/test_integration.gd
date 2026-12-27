extends RefCounted
## 통합: 완결된 MVP 루프, 원격 생산(T09), 배속·일시정지(T10), 저장 재시작(T11), 오프라인(T12).

const Schema := preload("res://src/contracts/schema.gd")

const EARTH := "sol.earth"
const MOON := "sol.earth.moon"
const MARS := "sol.mars"


static func run(t: RefCounted) -> void:
	_full_loop(t)
	_remote_production(t)
	_speed_and_pause(t)
	_offline(t)


## 달에 발전기·채굴기·정제기·창고를 지은 세션.
static func _moon_base(t: RefCounted, world_seed: int = 360) -> RefCounted:
	var game: RefCounted = t.landed(world_seed)
	t.build_free(game, "solar")
	t.build_miner(game, t.deposits_of(game, "ore")[0])
	t.build_free(game, "refiner")
	t.build_free(game, "storage")
	return game


static func _full_loop(t: RefCounted) -> void:
	t.suite("integration — G2 완결 루프: 지구 → 달 → 채굴 → 화성 → 달 생산 확인 → 저장 → 재실행")
	var game: RefCounted = t.session(360)
	game.autosave_enabled = true
	game.save_store.delete_all()
	t.eq(game.state()["ship"]["body_id"], EARTH, "① 지구 궤도에서 출발")
	t.ok(game.dispatch({"type": "TRAVEL", "body_id": MOON})["ok"], "② 달로 자동 항법")
	game.dispatch({"type": "SET_SPEED", "speed": 10})
	var frames := 0
	while game.state()["ship"]["mode"] == "FLIGHT" and frames < 10000:
		game.advance(1.0 / 60.0)
		frames += 1
	t.eq(game.state()["tick"], 12, "달 도착까지 12 tick (10× 에서 1초 남짓)")
	t.ok(game.dispatch({"type": "LAND", "body_id": MOON})["ok"], "③ 달 착륙")
	t.ok(game.save_store.has_save(), "착륙 후 자동 저장")
	for resource: String in ["metal", "parts"]:
		game.dispatch({"type": "TRANSFER", "colony_id": MOON, "resource": resource,
				"amount": game.state()["ship"]["cargo"][resource], "direction": "ship_to_colony"})
	t.ok(t.build_free(game, "solar")["ok"], "④ 태양광 발전기")
	t.ok(t.build_miner(game, t.deposits_of(game, "ore")[0])["ok"], "④ 채굴기")
	t.ok(t.build_free(game, "refiner")["ok"], "④ 정제기")
	game.router.step_ticks(30)
	var metal_at_takeoff: int = t.inventory(game, "metal")
	t.eq(metal_at_takeoff, 45, "30 tick 동안 금속 +30")
	t.ok(game.dispatch({"type": "TRANSFER", "colony_id": MOON, "resource": "metal", "amount": 20,
			"direction": "colony_to_ship"})["ok"], "⑤ 기지 금속을 우주선에 싣는다")
	t.ok(game.dispatch({"type": "TAKEOFF"})["ok"], "⑥ 달 이륙")
	t.ok(game.dispatch({"type": "TRAVEL", "body_id": MARS})["ok"], "⑦ 화성으로 출발")
	game.router.step_ticks(60)
	t.eq(game.state()["ship"]["body_id"], MARS, "화성 궤도 도착 (24 tick 뒤)")
	t.ok(game.dispatch({"type": "LAND", "body_id": MARS})["ok"], "⑧ 화성 착륙")
	t.ok(game.dispatch({"type": "TRANSFER", "colony_id": MARS, "resource": "metal", "amount": 20,
			"direction": "ship_to_colony"})["ok"], "달에서 실어 온 금속을 화성 기지에 내린다")
	t.eq(t.inventory(game, "metal", MARS), 20, "화성 기지 금속 20")
	t.eq(t.inventory(game, "metal", MOON), metal_at_takeoff - 20 + 60, "⑨ 떠나 있는 60 tick 동안 달 기지가 금속 60 생산")
	var saved: Dictionary = game.save_game()
	t.ok(saved["ok"], "⑩ 저장")
	var final_state: Dictionary = game.router.snapshot()

	var reopened: RefCounted = t.session(1)
	t.ok(reopened.load_game()["ok"], "⑪ 재실행 후 이어하기")
	t.eq(reopened.router.snapshot(), final_state, "T11 자원·시간·시설·위치·연료·seed 가 저장 전과 같다")
	t.eq(reopened.state()["ship"]["mode"], "SURFACE", "화성 표면에서 이어진다")
	t.eq(reopened.state()["ship"]["fuel"], 80, "연료 80 (달 5 + 화성 15 사용)")
	t.eq(reopened.state()["world_seed"], 360, "seed 복원")
	t.eq(reopened.state()["colonies"].size(), 2, "기지 2곳 복원")
	game.save_store.delete_all()


static func _remote_production(t: RefCounted) -> void:
	t.suite("integration — T09 방문하지 않는 기지의 생산")
	var local: RefCounted = _moon_base(t)
	var remote: RefCounted = _moon_base(t)
	t.eq(local.router.snapshot(), remote.router.snapshot(), "두 세션의 출발 상태가 같다")
	# 원격: 달을 떠나 화성으로 간다(60 tick) → 화성 궤도에서 60 tick 을 더 보낸다.
	remote.dispatch({"type": "TAKEOFF"})
	remote.dispatch({"type": "TRAVEL", "body_id": MARS})
	remote.router.step_ticks(60)
	remote.dispatch({"type": "LAND", "body_id": MARS})
	var remote_before: Dictionary = remote.state()["colonies"][MOON].duplicate(true)
	remote.router.step_ticks(60)
	# 로컬: 달 표면에 머문 채 같은 tick 수를 보낸다.
	local.router.step_ticks(60)
	var local_before: Dictionary = local.state()["colonies"][MOON].duplicate(true)
	local.router.step_ticks(60)
	t.eq(remote_before, local_before, "이동 중 60 tick: 달 기지 상태가 로컬과 같다")
	t.eq(remote.state()["colonies"][MOON], local.state()["colonies"][MOON], "화성 체류 60 tick: 달 기지 상태가 로컬과 완전히 같다")
	var produced: int = Schema.amount(remote.state()["colonies"][MOON]["inventory"], "metal") \
			- Schema.amount(remote_before["inventory"], "metal")
	t.eq(produced, 60, "화성에 있는 60 tick 동안 달에서 금속 60 생산")
	t.eq(remote.state()["ship"]["body_id"], MARS, "플레이어는 화성에 있다")


static func _speed_and_pause(t: RefCounted) -> void:
	t.suite("integration — T10 배속과 일시정지")
	var reference: RefCounted = _moon_base(t)
	reference.router.step_ticks(600)
	var expected: Dictionary = reference.router.snapshot()
	for speed: int in [1, 10, 60]:
		var game: RefCounted = _moon_base(t)
		game.dispatch({"type": "SET_SPEED", "speed": speed})
		var start_tick: int = game.state()["tick"]
		var guard := 0
		while game.state()["tick"] - start_tick < 600 and guard < 100000:
			game.advance(minf(1.0 / 60.0, float(600 - (game.state()["tick"] - start_tick)) / speed))
			guard += 1
		var actual: Dictionary = game.router.snapshot()
		t.eq(actual["tick"] - start_tick, 600, "%d×: 정확히 600 tick" % speed)
		actual["speed"] = 1
		t.eq(actual, expected, "%d×: 600 tick 결과가 기준과 완전히 같다" % speed)

	var paused: RefCounted = _moon_base(t)
	paused.dispatch({"type": "SET_PAUSED", "paused": true})
	var before: Dictionary = paused.router.snapshot()
	for _frame: int in range(600):
		paused.advance(1.0 / 60.0)
	t.eq(paused.router.snapshot(), before, "일시정지 10초 동안 재고·tick 불변")
	t.ok(t.build_free(paused, "storage")["ok"], "일시정지 중에도 건설 명령은 받는다")
	paused.dispatch({"type": "SET_PAUSED", "paused": false})
	paused.advance(1.0)
	t.eq(paused.state()["tick"], before["tick"] + 1, "재개하면 tick 이 다시 흐른다 (정지 중 시간은 쌓이지 않음)")


static func _offline(t: RefCounted) -> void:
	t.suite("integration — T12 오프라인 실행")
	var hits: Array = []
	_scan("res://src", hits)
	_scan("res://scenes", hits)
	# 같이 놀기의 연결만 예외다. 집 안의 와이파이와 (플러그인이 있을 때) 스팀 친구에게만 이어지고, 웹 주소로 가는 길은 어디에도 없다.
	hits = hits.filter(func(hit: String) -> bool: return not hit.begins_with("res://src/link/"))
	t.eq(hits, [], "같이 놀기의 연결 말고는 네트워크를 쓰지 않는다")
	var web: Array = []
	_scan("res://src/link", web)
	t.eq(web, ["res://src/link/nearby.gd: PacketPeerUDP"], "같이 놀기도 웹 주소로는 가지 않는다")
	var idle: Node = load("res://src/link/nearby.gd").new()
	t.ok(idle._out == null and idle._in == null, "방을 열거나 찾기 전에는 아무것도 내보내지 않는다")
	idle.free()


static func _scan(directory: String, hits: Array) -> void:
	var dir := DirAccess.open(directory)
	if dir == null:
		return
	for name: String in dir.get_directories():
		_scan("%s/%s" % [directory, name], hits)
	for name: String in dir.get_files():
		if not name.ends_with(".gd"):
			continue
		var text := FileAccess.get_file_as_string("%s/%s" % [directory, name])
		for needle: String in ["HTTPRequest", "HTTPClient", "StreamPeerTCP", "WebSocketPeer", "ENetConnection",
				"PacketPeerUDP", "OS.shell_open", "TCPServer"]:
			if text.contains(needle):
				hits.append("%s/%s: %s" % [directory, name, needle])
