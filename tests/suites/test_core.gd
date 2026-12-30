extends RefCounted
## 공통 플랫폼: 스키마, 시계, 라우터, 저장소.

const Schema := preload("res://src/contracts/schema.gd")
const Clock := preload("res://src/core/clock.gd")
const SaveStore := preload("res://src/core/save_store.gd")
const Session := preload("res://src/core/session.gd")
const Args := preload("res://src/dev/args.gd")
const Demo := preload("res://src/core/demo.gd")


static func run(t: RefCounted) -> void:
	_schema(t)
	_clock(t)
	_router(t)
	_save(t)
	_own_save(t)
	_breaks(t)
	_locked(t)
	_again(t)
	_leftover(t)
	_guards(t)
	_both_copies(t)
	_begin_saved(t)
	_address(t)


static func _address(t: RefCounted) -> void:
	t.suite("core/save — 배의 주소가 없는 여행으로 정상 예비 저장을 덮지 않는다")
	const Exo := preload("res://src/catalog/exo_catalog.gd")
	var game: RefCounted = Session.new("user://test_tmp/address.json")
	var store: RefCounted = game.save_store
	store.delete_all()
	var valid := _trip(t, game, "bori", 4)
	var far := valid.duplicate(true)
	far["ship"].merge({"mode": Schema.ORBIT, "body_id": Exo.id_of("Kepler-186 f")}, true)
	t.ok(store.save(far)["ok"] and store.current() == far, "먼 행성도 이름표가 있으면 다시 연다")
	var trip := far.duplicate(true)
	trip["ship"].merge({"mode": Schema.FLIGHT, "origin_id": far["ship"]["body_id"], "destination_id": Schema.MOON, "target_id": Schema.MOON, "travel_ticks_total": 30, "travel_ticks_remaining": 16}, true)
	t.ok(store.save(trip)["ok"] and store.current() == trip, "먼 행성에서 달로 가는 도중에도 연다")
	for key: String in ["body_id", "destination_id", "origin_id", "target_id", "helper"]:
		var bad := trip.duplicate(true)
		bad["ship"][key] = "sol.moon" # 달은 sol.earth.moon
		var file := FileAccess.open(store.path, FileAccess.WRITE)
		file.store_string(JSON.stringify(bad))
		file.close()
		var loaded: Dictionary = store.load_state()
		t.ok(not loaded["ok"] and loaded["code"] == "CORRUPT" and loaded["backup_available"], "%s: 예비 저장으로 돌아갈 수 있다" % key)
		t.ok(store.current() == far, "%s: 첫 화면에는 온전한 예비 여행을 쓴다" % key)
		var kept: String = FileAccess.get_file_as_string(store.path)
		t.ok(not store.save(bad)["ok"] and not store.put_away({}, bad)["ok"], "%s: 저장도 새 출발도 막는다" % key)
		t.ok(FileAccess.get_file_as_string(store.path) == kept and store.load_backup()["state"] == far, "%s: 두 파일이 그대로다" % key)
		# 이전 동작에서 예비 파일까지 바뀌어도 다음 조건은 따로 검사한다.
		file = FileAccess.open(store.backup_path, FileAccess.WRITE)
		file.store_string(JSON.stringify(far))
		file.close()
	store.delete_all()
	var wrong := valid.duplicate(true)
	wrong["ship"]["body_id"] = "sol.moon"
	for file_path: String in [store.path, store.backup_path, store.shelf_path(0)]:
		var file := FileAccess.open(file_path, FileAccess.WRITE)
		file.store_string(JSON.stringify(wrong, "\t" if file_path == store.shelf_path(0) else ""))
		file.close()
	t.ok(not store.load_state()["backup_available"] and not store.load_backup()["ok"], "없는 주소의 예비 저장은 권하지 않는다")
	t.ok(not store.take_out(0)["ok"] and store.shelf().size() == 1 and store.shelf()[0]["state"].is_empty(), "주소가 틀린 보관함은 꺼내지 않고 원본을 남긴다")
	store.delete_all()
	var before := _trip(t, game, "haru", 1)
	var now := _trip(t, game, "bori", 4)
	var backup := FileAccess.open(store.backup_path, FileAccess.WRITE)
	backup.store_string(JSON.stringify(before))
	backup.close()
	t.eq(store.load_state(before)["code"], "CHANGED", "첫 화면의 이름표와 다르면 열지 않는다")
	t.ok(store.load_state(now)["ok"], "같은 여행은 바로 연다")
	t.eq(store.load_backup(before)["code"], "CHANGED", "정상 저장이 돌아오면 예비 저장부터 열지 않는다")
	var damaged := FileAccess.open(store.path, FileAccess.WRITE)
	damaged.store_string("broken")
	damaged.close()
	var offer: Dictionary = store.load_state(now)
	t.ok(offer.get("backup_state", {}) == before, "복구할 하루 한 통을 누르기 전에 보여 준다")
	t.ok(store.load_backup(before)["ok"], "보여 준 하루 한 통은 복구한다")
	var changed := FileAccess.open(store.backup_path, FileAccess.WRITE)
	changed.store_string(JSON.stringify(now))
	changed.close()
	t.eq(store.load_backup(before)["code"], "CHANGED", "보여 준 예비 여행이 달라지면 열지 않는다")
	t.ok(store.load_backup(now)["ok"], "다시 골라도 같은 여행이면 복구한다")
	store.delete_all()


## 시험이나 촬영으로 켠 게임은 사람이 하던 저장을 쓰지 않는다. 겹침 점검이 평소 저장 자리를 덮어쓴 적이 있다.
static func _own_save(t: RefCounted) -> void:
	t.suite("core/save — 시험은 사람의 저장을 건드리지 않는다")
	t.eq(Args.save_path([]), Args.SAVE, "사람이 켜면 평소 자리에 저장한다")
	t.eq(Args.smoke_seed(["--smoke=C:/x/a", "--seed=755524"], 111), 755524, "첫 지구부터 같은 마을을 다시 본다")
	t.eq(Args.smoke_seed(["--seed=400359", "--link=host+trip"], 111), 400359, "연결 검사 선장도 같은 지구로 간다")
	t.eq(Args.smoke_seed(["--seed=400359", "--link=wait"], 111), 111, "사람을 기다리는 방의 여행은 건드리지 않는다")
	t.eq(Args.smoke_seed(["--seed=948939", "--touch=pad", "--smoke=C:/x/b"], 111), 948939, "말 차례가 바뀌어도 같은 마을이다")
	for words: PackedStringArray in [PackedStringArray(), PackedStringArray(["--seed=1"]), PackedStringArray(["--demo", "--seed=2"]), PackedStringArray(["--hands=x", "--seed=3"]), PackedStringArray(["--smoke=y", "--seed=bad"]), PackedStringArray(["--smoke=z", "--seed=0"])]:
		t.eq(Args.smoke_seed(words, 111), 111, "창 검사에서 번호를 고를 때만 바꾼다 %s" % [words])
	t.eq(Args.save_path(["--tongue=en", "--size=1280x720", "--seed=3", "--demo", "--touch=pad"]), Args.SAVE, "말과 크기만 고른 것은 시험이 아니다")
	for start: String in Args.RUNS:
		var call := start.trim_suffix("=") + "=C:/a/b/new:things:sol.earth"
		t.ok(Args.save_path([call]) != Args.SAVE and Args.save_path(["--tongue=de", call]) != Args.SAVE, "%s 는 저장을 따로 둔다" % start)
		t.ok(ResourceLoader.exists(Args.run_of(call)), "%s 의 스크립트가 있다" % start)
	# 이 표를 거치지 않고 켜지는 시험이 없는지. 장면을 넘겨받는 스크립트(setup(main, …))는 모두 표에 있어야 한다
	for file: String in DirAccess.get_files_at("res://src/dev"):
		if file.ends_with(".gd") and "func setup(main: Node, argument: String)" in FileAccess.get_file_as_string("res://src/dev/" + file):
			t.ok("res://src/dev/" + file in Args.RUNS.values(), "%s 가 시험을 켜는 표에 있다" % file)
	t.ok(Args.save_path(["--smoke=C:/x/one"]) != Args.save_path(["--smoke=C:/x/two"]), "나란히 도는 검사는 저장을 나눠 쓴다")
	t.eq(Args.save_path(["--shots=C:/x/look:w=sol.earth/lost=l05+0+4+4"]), "user://dev_check/save_v3_look.json", "그림도 폴더마다 따로")


static func _schema(t: RefCounted) -> void:
	t.suite("core/schema — T01 새 게임 초기 상태")
	var game: RefCounted = t.session(777, false)
	var state: Dictionary = game.router.snapshot()
	t.eq(Schema.validate_state(state), "", "새 게임 상태가 스키마를 통과한다")
	t.eq(state["schema_version"], 3, "schema_version = 3")
	t.eq(state["world_seed"], 777, "world_seed 보존")
	t.eq(state["ship"]["body_id"], "sol.earth", "지구에서 시작")
	t.eq(state["ship"]["mode"], "ORBIT", "궤도 상태로 시작")
	t.eq(state["ship"]["fuel"], 20, "연료 20 (화성까지 갈 만큼 — 나머지는 이웃과 친해져서 얻는다)")
	t.eq(game.balance.fuel_capacity_for(state), 40, "연료 탱크 40")
	t.eq(state["ship"]["cargo"]["metal"], 50, "금속 50")
	t.eq(state["ship"]["cargo"]["ice"], 20, "얼음 20")
	t.eq(state["ship"]["cargo"]["parts"], 20, "부품 20")
	t.eq(state["ship"]["cargo"]["ore"], 0, "광석 0")
	t.eq(state["research"], 0, "연구 0")
	t.eq(state["tick"], 0, "tick 0")
	t.eq(state["speed"], 1, "배속 1×")
	t.eq(state["paused"], false, "일시정지 아님")
	t.ok(state["colonies"].is_empty(), "기지 없음")
	t.ok(state["bonds"].is_empty() and state["relays"].is_empty() and state["mail"] == 0, "사이·중계소·배달 기록 없음")
	t.eq(game.router.peek()["hero"], "haru", "검사용 세션은 하루로 시작")
	t.eq(Schema.new_state(7)["first_letter"], false, "첫 편지는 아직 국장님이 가지고 있다")
	t.eq(state["slips"], [], "국장님의 쪽지는 아직 없다")

	t.suite("core/schema — 첫 편지 칸이 없던 저장")
	# [무엇, 전한 편지, 로켓이 있는 곳, 로켓의 상태, 가방에 들었는지]
	for old: Array in [["지구에 내려 있고 한 통도 전하지 않음", 0, Schema.EARTH, Schema.SURFACE, false], ["지구 둘레에 떠 있음", 0, Schema.EARTH, Schema.ORBIT, false],
			["지구를 막 떠나 날아가는 중", 0, Schema.EARTH, Schema.FLIGHT, true], ["달에 닿았지만 아직 전하지 않음", 0, Schema.MOON, Schema.SURFACE, true],
			["한 통 전하고 지구로 돌아옴", 1, Schema.EARTH, Schema.SURFACE, true]]:
		var before: Dictionary = Schema.new_state(7)
		before["mail"] = old[1]
		before["ship"].merge({"body_id": old[2], "mode": old[3]}, true)
		if old[3] == Schema.FLIGHT:
			before["ship"].merge({"destination_id": Schema.MOON, "origin_id": Schema.EARTH, "travel_ticks_total": 9, "travel_ticks_remaining": 4}, true)
		before.erase("first_letter")
		before.erase("slips")
		t.ok(not Schema.is_valid(before), "%s: 칸이 없는 상태는 그대로는 쓰지 않는다" % old[0])
		var fixed := Schema.normalize(before)
		t.ok(Schema.is_valid(fixed) and fixed["first_letter"] == old[4] and fixed["slips"] == [], "%s: 첫 편지는 %s" % [old[0], "가방에 있다" if old[4] else "국장님이 건넨다"])

	t.suite("core/schema — 잘못된 상태 거부")
	var broken: Dictionary = state.duplicate(true)
	broken["first_letter"] = 1
	t.ok(not Schema.is_valid(broken), "참거짓이 아닌 first_letter 거부")
	broken = state.duplicate(true)
	broken["slips"] = [3]
	t.ok(not Schema.is_valid(broken), "글이 아닌 slips 거부")
	broken = state.duplicate(true)
	broken["ship"]["fuel"] = -1
	t.ok(not Schema.is_valid(broken), "음수 연료 거부")
	broken = state.duplicate(true)
	broken["speed"] = 5
	t.ok(not Schema.is_valid(broken), "허용되지 않은 배속 거부")
	broken = state.duplicate(true)
	broken["ship"]["cargo"]["gold"] = 3
	t.ok(not Schema.is_valid(broken), "알 수 없는 자원 거부")
	broken = state.duplicate(true)
	broken["ship"]["mode"] = "FLIGHT"
	t.ok(not Schema.is_valid(broken), "목적지 없는 비행 상태 거부")
	broken = state.duplicate(true)
	broken["schema_version"] = 2
	t.ok(not Schema.is_valid(broken), "다른 스키마 버전 거부")
	broken = state.duplicate(true)
	broken["tick"] = 1.5
	t.ok(not Schema.is_valid(broken), "정수가 아닌 tick 거부")
	broken = state.duplicate(true)
	broken.erase("log")
	t.ok(not Schema.is_valid(broken), "필드 누락 거부")
	broken = state.duplicate(true)
	broken["bonds"][Schema.MOON] = Schema.new_bond()
	broken["bonds"][Schema.MOON]["greeted"] = [1, 1]
	t.ok(not Schema.is_valid(broken), "같은 이웃을 두 번 적은 기록 거부")
	broken = state.duplicate(true)
	broken["bonds"][Schema.MOON] = Schema.new_bond()
	broken["bonds"][Schema.MOON]["best"] = 4
	t.ok(not Schema.is_valid(broken), "별 4개 기록 거부")
	broken = state.duplicate(true)
	broken["capsule"] = {"text": "안녕"}
	t.ok(not Schema.is_valid(broken), "덜 적힌 시간 우체통 거부")
	t.ok(not Schema.is_valid("문자열"), "사전이 아닌 값 거부")


static func _clock(t: RefCounted) -> void:
	t.suite("core/clock — 고정 tick")
	var clock := Clock.new()
	clock.accumulate(0.4, 1)
	t.ok(not clock.take_tick(), "0.4초에는 tick 없음")
	clock.accumulate(0.6, 1)
	t.ok(clock.take_tick(), "1.0초에 tick 1회")
	t.ok(not clock.take_tick(), "남은 tick 없음")
	clock.accumulate(0.25, 10)
	var count := 0
	while clock.take_tick():
		count += 1
	t.eq(count, 2, "10× 0.25초 = 2 tick, 0.5초는 이월")
	t.near(clock.fraction(), 0.5, 1.0e-6, "이월분 0.5")
	clock.accumulate(-1.0, 1)
	clock.accumulate(NAN, 1)
	t.near(clock.fraction(), 0.5, 1.0e-6, "음수·NaN delta 는 무시")
	clock.reset()
	t.near(clock.fraction(), 0.0, 1.0e-9, "reset 후 0")


static func _router(t: RefCounted) -> void:
	t.suite("core/router — 명령과 tick")
	var game: RefCounted = t.session()
	var before: Dictionary = game.router.snapshot()
	var result: Dictionary = game.dispatch({"type": "SET_SPEED", "speed": 10})
	t.ok(result["ok"], "SET_SPEED 10 성공")
	t.eq(game.state()["speed"], 10, "배속 10 반영")
	result = game.dispatch({"type": "SET_SPEED", "speed": 7})
	t.code(result, "INVALID_SPEED", "잘못된 배속 거부")
	t.eq(game.state()["speed"], 10, "거부 후 배속 불변")
	result = game.dispatch({"type": "SET_PAUSED", "paused": "yes"})
	t.code(result, "INVALID_PAUSE", "잘못된 일시정지 값 거부")
	result = game.dispatch({"type": "WARP"})
	t.code(result, "UNKNOWN_COMMAND", "알 수 없는 명령 거부")
	result = game.dispatch({})
	t.code(result, "UNKNOWN_COMMAND", "type 없는 명령 거부")
	game.dispatch({"type": "SET_SPEED", "speed": 1})
	t.eq(game.router.snapshot(), before, "성공·실패 명령 뒤 원래 상태와 동일")

	var snapshot: Dictionary = game.router.snapshot()
	snapshot["ship"]["fuel"] = 1
	snapshot["ship"]["cargo"]["metal"] = 9999
	t.eq(game.state()["ship"]["fuel"], 100, "스냅샷을 고쳐도 실제 상태는 불변 (deep copy)")

	t.eq(game.advance(0.5), 0, "0.5초: tick 없음")
	t.eq(game.advance(0.5), 1, "누적 1초: tick 1")
	t.eq(game.state()["tick"], 1, "tick = 1")
	game.dispatch({"type": "SET_PAUSED", "paused": true})
	t.eq(game.advance(5.0), 0, "일시정지 중 tick 없음")
	t.eq(game.state()["tick"], 1, "일시정지 중 tick 불변")
	game.dispatch({"type": "SET_PAUSED", "paused": false})
	t.eq(game.advance(0.0), 0, "일시정지 중 시간은 누적되지 않는다")
	game.dispatch({"type": "SET_SPEED", "speed": 60})
	t.eq(game.advance(5.0), 120, "프레임당 최대 120 tick")
	t.eq(game.advance(0.0), 120, "남은 180 tick 중 120 처리")
	t.eq(game.advance(0.0), 60, "잔여 60 tick 처리")
	t.eq(game.state()["tick"], 301, "누적 tick 보존 (1 + 300)")

	var emitted: Array = []
	game.state_changed.connect(func(current: Dictionary) -> void: emitted.append(current["tick"]))
	game.dispatch({"type": "SET_SPEED", "speed": 1})
	game.advance(1.0)
	t.eq(emitted.size(), 2, "명령과 tick 마다 state_changed 발생")


static func _save(t: RefCounted) -> void:
	t.suite("core/save — T11 저장·복원")
	var game: RefCounted = t.landed(4242)
	t.build_free(game, "solar")
	t.build_miner(game, t.deposits_of(game, "ore")[0])
	game.router.step_ticks(7)
	game.dispatch({"type": "SET_SPEED", "speed": 10})
	var store: RefCounted = game.save_store
	store.delete_all()
	t.ok(not store.has_save(), "처음에는 저장 없음")
	t.code(store.load_state(), "NO_SAVE", "저장 없이 불러오면 NO_SAVE")
	var saved: Dictionary = game.save_game()
	t.ok(saved["ok"], "저장 성공")
	t.ok(store.has_save(), "저장 파일 존재")
	var original: Dictionary = game.router.snapshot()

	var other: RefCounted = t.session(1)
	var loaded: Dictionary = other.load_game()
	t.ok(loaded["ok"], "다른 세션에서 불러오기 성공")
	t.eq(other.router.snapshot(), original, "자원·시간·시설·위치·연료·seed 가 완전히 같다")
	t.eq(typeof(other.state()["tick"]), TYPE_INT, "tick 은 정수로 복원")
	t.eq(typeof(other.state()["ship"]["local_pose"]["position"][0]), TYPE_FLOAT, "local_pose 는 실수로 복원")
	other.router.step_ticks(25)
	game.router.step_ticks(25)
	t.eq(other.router.snapshot(), game.router.snapshot(), "복원 후 25 tick 진행 결과도 동일")

	t.suite("core/save — 하던 여행이 없으면 저장하지 않는다")
	var idle: RefCounted = Session.new(store.path)
	var kept: String = FileAccess.get_file_as_string(store.path)
	t.code(idle.save_game(), "NOT_PLAYING", "첫 화면에서는 저장을 거절한다")
	t.eq(FileAccess.get_file_as_string(store.path), kept, "빈 여행이 하던 여행을 덮어쓰지 않는다")

	t.suite("core/save — 백업과 손상 복구")
	game.save_game()
	t.ok(store.has_backup(), "두 번째 저장에서 이전 파일이 백업된다")
	var newest: Dictionary = game.router.snapshot()
	var file := FileAccess.open(store.path, FileAccess.WRITE)
	file.store_string("{ 이건 JSON 이 아님 ")
	file.close()
	loaded = store.load_state()
	t.code(loaded, "CORRUPT", "손상 파일은 CORRUPT")
	t.ok(loaded["backup_available"], "백업 복구 가능 표시")
	var restored: Dictionary = other.load_backup()
	t.ok(restored["ok"], "백업에서 복구 성공")
	t.eq(other.router.snapshot(), original, "백업은 직전 정상 저장과 같다")
	saved = game.save_game()
	t.ok(saved["ok"], "손상 파일 위에 다시 저장 성공")
	t.eq(store.load_state()["state"], newest, "다시 저장한 내용이 읽힌다")
	t.eq(store.load_backup()["state"], original, "손상 파일은 백업을 덮어쓰지 않는다")

	file = FileAccess.open(store.path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"schema_version": 3, "tick": 3}))
	file.close()
	t.code(store.load_state(), "CORRUPT", "필드가 빠진 저장은 CORRUPT")

	_shelf(t)

	t.suite("core/save — 예전 저장(v2)을 옮겨 온다")
	var old: Dictionary = original.duplicate(true)
	old["schema_version"] = 2
	for key: String in ["hero", "bonds", "relays", "mail", "capsule", "letters", "first_letter", "slips"]:
		old.erase(key)
	var old_colony: Dictionary = old["colonies"][Schema.MOON]
	old_colony["friends"] = [0, 2]
	old_colony["helped"] = true
	old_colony["found"] = [1, 3, 7]
	old_colony["stars"] = 3
	old_colony["last_exchange"] = 5
	var old_text := JSON.stringify(old)
	file = FileAccess.open(store.path, FileAccess.WRITE)
	file.store_string(old_text)
	file.close()
	loaded = other.load_game()
	t.ok(loaded["ok"], "v2 저장을 불러온다")
	var moved: Dictionary = other.router.snapshot()
	t.eq(moved["schema_version"], 3, "v3 으로 바뀐다")
	t.eq(moved["hero"], "haru", "주인공은 하루로 이어진다")
	t.eq(moved["first_letter"], moved["ship"]["body_id"] != Schema.EARTH, "지구를 떠나 있던 여행이면 첫 편지는 가방에 있다")
	t.eq(moved["bonds"][Schema.MOON]["greeted"], [0, 2], "인사한 이웃을 옮긴다")
	t.eq(moved["bonds"][Schema.MOON]["found"], [1, 3], "이제 없는 번호의 보물은 뺀다")
	t.eq(moved["bonds"][Schema.MOON]["points"], 2 * 6 + 20 + 30 + 2 * 3, "한 일을 친밀도로 바꾼다")
	t.ok(not moved["colonies"][Schema.MOON].has("friends"), "기지에서는 이웃 기록을 뺀다")
	t.eq(moved["colonies"][Schema.MOON]["buildings"], original["colonies"][Schema.MOON]["buildings"], "지은 시설은 그대로")
	t.ok("stars:sol.earth.moon" in _triggers(other, moved["letters"]["received"]), "별 3개를 딴 곳의 편지를 채워 준다")
	t.eq(FileAccess.get_file_as_string(store.path), old_text, "불러오기만 해서는 예전 파일을 고치지 않는다")

	t.suite("core/save — 미래 스키마 보호")
	var future: Dictionary = original.duplicate(true)
	future["schema_version"] = 99
	file = FileAccess.open(store.path, FileAccess.WRITE)
	file.store_string(JSON.stringify(future))
	file.close()
	loaded = store.load_state()
	t.code(loaded, "FUTURE_SCHEMA", "미래 스키마는 불러오지 않는다")
	saved = store.save(game.router.snapshot())
	t.code(saved, "FUTURE_SCHEMA", "미래 스키마 파일은 덮어쓰지 않는다")
	t.code(store.load_state(), "FUTURE_SCHEMA", "미래 스키마 파일이 그대로 남아 있다")
	var invalid: Dictionary = original.duplicate(true)
	invalid["ship"]["fuel"] = -5
	store.delete_all()
	t.code(store.save(invalid), "INVALID_STATE", "올바르지 않은 상태는 저장하지 않는다")
	t.ok(not store.has_save(), "실패한 저장은 파일을 남기지 않는다")
	store.delete_all()


## 새로 시작해도 하던 여행은 보관함에 남고, 꺼내면 그대로 이어진다.
static func _shelf(t: RefCounted) -> void:
	t.suite("core/save — 새로 시작해도 하던 여행은 보관함에 남는다")
	var game: RefCounted = Session.new("user://test_tmp/shelf.json")
	var store: RefCounted = game.save_store
	store.delete_all()
	game.begin(5, "haru")
	t.ok(not store.worth(game.state()), "아무도 만나지 않은 여행은 보관할 것이 없다")
	game.save_game()
	t.ok(store.put_away()["ok"] and store.shelf().is_empty(), "그런 여행은 묻지 않고 새로 시작한다")
	var first := _trip(t, game, "haru", 4)
	t.eq(store.pushed_out(), {}, "자리가 있으면 나가는 여행이 없다")
	t.ok(store.put_away()["ok"], "4통 여행을 보관한다")
	t.eq([store.shelf().size(), store.shelf()[0]["state"]], [1, first], "보관함의 여행은 하던 그대로다")
	t.ok(store.current().is_empty(), "하던 자리는 비었다")
	var second := _trip(t, game, "bori", 0)
	for time: int in range(4):
		game.save_game()                 # 예비 저장까지 새 여행으로 바뀐 다음에도
	t.eq(store.shelf()[0]["state"], first, "새 여행을 몇 번 저장해도 지난 여행은 남는다")
	t.ok(store.take_out(store.shelf()[0]["number"])["ok"], "지난 여행을 꺼낸다")
	t.ok(game.load_game()["ok"], "꺼낸 여행을 불러온다")
	t.eq([game.router.snapshot(), store.load_backup()["state"]], [first, first], "4통 여행이 그대로 이어지고 예비 저장도 그 여행이다")
	t.eq(store.shelf().map(func(kept: Dictionary) -> Dictionary: return kept["state"]), [second], "하던 여행은 그 자리에 대신 들어간다")
	store.put_away()
	var third := _trip(t, game, "nabi", 9)
	store.put_away()
	t.eq(store.shelf().size(), store.SHELF, "세 자리가 찬다")
	var fourth := _trip(t, game, "kkomul", 1)
	t.eq(store.pushed_out()["state"], second, "가득 차면 편지를 가장 적게 전한 여행이 나간다")
	var shown := {"trip": fourth, "out": store.pushed_out()}
	t.ok(not store.put_away()["ok"] and store.current() == fourth, "확인 없이는 네 번째 여행이 다른 여행을 밀어내지 않는다")
	t.ok(store.put_away(shown)["ok"], "보여 준 여행만 내보내고 네 번째 여행을 보관한다")
	var left: Array = store.shelf().map(func(kept: Dictionary) -> Dictionary: return kept["state"])
	t.ok(left.size() == 3 and first in left and third in left and fourth in left, "멀리 온 여행들은 남는다")
	var future: Dictionary = first.duplicate(true)
	future["schema_version"] = 99
	var file := FileAccess.open(store.path, FileAccess.WRITE)
	file.store_string(JSON.stringify(future))
	file.close()
	t.ok(store.put_away()["ok"] and store.shelf().any(func(kept: Dictionary) -> bool: return kept["code"] == "FUTURE_SCHEMA"), "새 판의 저장도 지우지 않고 보관한다")
	t.eq(store.shelf().filter(func(kept: Dictionary) -> bool: return not kept["state"].is_empty()).size(), 3, "그 때문에 다른 여행이 나가지 않는다")
	t.ok(not store.take_out(store.shelf().filter(func(kept: Dictionary) -> bool: return kept["state"].is_empty())[0]["number"])["ok"], "읽을 수 없는 것은 꺼내지 않는다")
	store.delete_all()
	t.ok(store.shelf().is_empty(), "시험이 끝나면 보관함도 비운다")

	t.suite("core/save — 스쳐 가는 것 말고는 할 때마다 저장한다")
	game.begin(5, "haru")
	game.autosave_enabled = true
	for command: Dictionary in [{"type": "GREET", "place_id": Schema.EARTH, "neighbour_id": 0}, {"type": "TAKE_LETTER"}]:
		store.delete_all()
		t.ok(game.dispatch(command)["ok"] and store.has_save(), "%s 은 바로 저장한다" % command["type"])
	t.patch(game, func(state: Dictionary) -> void: state["mail"] = 1)
	store.delete_all()
	game.dispatch({"type": "MARK", "mark": "rabbits"})
	t.eq(store.current().get("mark", ""), "rabbits", "고른 그림은 고른 때 저장한다")
	store.delete_all()
	game.dispatch({"type": "SET_SPEED", "speed": 10})
	t.ok(not store.has_save(), "빠르기를 바꾸는 것은 저장하지 않는다")


## 몇 번째 걸음에서 파일 일이 실패하는 저장소. 백신이나 동기화 프로그램이 파일을 붙들었거나 그때 컴퓨터가 꺼진 것을 흉내 낸다.
class Shaky extends "res://src/core/save_store.gd":
	var steps := 0                     ## 지금까지 한 파일 일
	var bad := -1                      ## 이 번호의 일이 실패한다
	var after := false                 ## 그 뒤로도 모두 실패하는가
	var eats := false                  ## 실패한 이름 바꾸기가 있던 파일을 먼저 지우는가(윈도우)

	func _fails() -> bool:
		steps += 1
		return bad >= 0 and (steps == bad or (after and steps > bad))

	func _rename(from: String, to: String) -> Error:
		if _fails():
			if eats:
				super._remove(to)
			return FAILED
		return super._rename(from, to)

	func _copy(from: String, to: String) -> Error:
		return FAILED if _fails() else super._copy(from, to)

	func _remove(target: String) -> bool:
		if FileAccess.file_exists(target) and _fails():
			return false
		return super._remove(target)


## 하던 여행 둘과 보관함을 만들어 두고, 옮기는 걸음마다 하나씩 고장을 낸다. 어디에서 고장 나도 여행은 모두 남아야 한다.
static func _breaks(t: RefCounted) -> void:
	t.suite("core/save — 옮기다가 어디에서 멈추어도 여행을 잃지 않는다")
	var place := "user://test_tmp/breaks.json"
	var game: RefCounted = Session.new(place)
	var trips := {"haru": 3, "bori": 12, "nabi": 7, "kkomul": 1}
	for job: String in ["take_out", "put_away", "put_away_full", "begin_full"]:
		var full := job.ends_with("_full")
		var starting := job == "begin_full"
		var files := {}
		game.save_store.delete_all()
		var wanted: Array = ["haru", "bori"] if not full else ["kkomul", "haru", "nabi", "bori"]
		for hero: String in wanted:
			_trip(t, game, hero, trips[hero])
			if hero != wanted[-1]:
				game.save_store.put_away()
		for file: String in DirAccess.get_files_at("user://test_tmp"):
			if file.begins_with("breaks."):
				files[file] = FileAccess.get_file_as_bytes("user://test_tmp/" + file)
		var lost: Array = []
		var lied: Array = []
		var doubled: Array = []
		var refused := 0
		var done := 0
		for after: bool in [false, true]:
			for eats: bool in [false, true]:
				for bad: int in range(1, 40):
					game.save_store.delete_all()
					for file: String in files:
						var out := FileAccess.open("user://test_tmp/" + file, FileAccess.WRITE)
						out.store_buffer(files[file])
						out.close()
					var shaky := Shaky.new(place)
					shaky.steps = 0
					shaky.bad = bad
					shaky.after = after
					shaky.eats = eats
					var first := Schema.new_state(428).merged({"hero": "dalgrak"}, true) if starting else {}
					var ok: bool = (shaky.take_out(0) if job == "take_out" else shaky.put_away({"out": shaky.pushed_out()}, first))["ok"]
					var whole: bool = shaky.steps < bad          # 고장이 날 차례까지 가지 않았다
					if not ok:
						# 붙든 것이 풀린 뒤, 게임을 끄지 않고 그 자리에서 다시 본다
						shaky.bad = -1
						var on: String = shaky.current().get("hero", "dalgrak")
						var seen: Array = shaky.shelf().map(func(one: Dictionary) -> String: return one["state"].get("hero", "?"))
						if on != "dalgrak":                                      # 새 여행은 하던 것이 아니다
							seen.append(on)
						seen.sort()
						var each: Array = wanted.duplicate()
						each.sort()
						if seen != each or (on == "bori" and shaky.pushed_out().is_empty() == full):
							doubled.append("%s %d%s%s: %s" % [job, bad, " 그 뒤로도" if after else "", " 지우고" if eats else "", seen])
					var store: RefCounted = SaveStore.new(place)       # 껐다 켠다
					var here: String = store.current().get("hero", "")
					var kept: Array = store.shelf().map(func(one: Dictionary) -> String: return one["state"].get("hero", "?"))
					var all: Array = kept + [here]
					var must: Array = wanted.filter(func(hero: String) -> bool: return hero != "kkomul") if full and ok else wanted
					var note := "%s %d%s%s: %s | %s" % [job, bad, " 그 뒤로도" if after else "", " 지우고" if eats else "", here, kept]
					if must.any(func(hero: String) -> bool: return hero not in all) or "?" in all:
						lost.append(note)
					var expected := "haru" if job == "take_out" else ("dalgrak" if starting else "")
					if ok and (here != expected or "bori" not in kept):
						lied.append(note)
					if ok and starting and (store.current() != first or store.has_backup() or "kkomul" in kept):
						lied.append(note + " 첫 저장")
					if ok and job == "take_out" and store.load_backup()["state"].get("hero", "") != "haru":
						lied.append(note + " 예비 저장")
					if whole:
						t.ok(ok, "%s: 고장이 없으면 끝까지 한다(%d걸음)" % [job, shaky.steps])
						break
					refused += 0 if ok else 1
					done += 1
		t.ok(done >= 16 and refused >= 16, "%s: 걸음마다 고장을 냈다(%d번 가운데 %d번은 못 했다고 알린다)" % [job, done, refused])
		t.eq(lost, [], "%s: 껐다 켜면 여행이 모두 남아 있다" % job)
		t.eq(lied, [], "%s: 됐다고 한 때에는 정말 되어 있다" % job)
		t.eq(doubled, [], "%s: 못 했을 때는 끄지 않고 다시 보아도 같은 여행이 둘로 보이지 않는다" % job)
	game.save_store.delete_all()


## 진짜로 파일을 붙들어 본다. 다른 프로그램이 읽는 파일은 윈도우에서 지우지도 이름을 바꾸지도 못한다.
static func _locked(t: RefCounted) -> void:
	t.suite("core/save — 다른 프로그램이 파일을 붙들고 있을 때")
	var game: RefCounted = Session.new("user://test_tmp/locked.json")
	var store: RefCounted = game.save_store
	for target: String in ["seat", "path", "backup"]:
		store.delete_all()
		_trip(t, game, "haru", 3)
		store.put_away()
		_trip(t, game, "bori", 12)
		game.save_game()
		var held := FileAccess.open({"seat": store.shelf_path(0), "path": store.path, "backup": store.backup_path}[target], FileAccess.READ)
		var told: Dictionary = store.take_out(0)
		var all := func(from: RefCounted) -> Array:
			var out: Array = from.shelf().map(func(one: Dictionary) -> int: return int(one["state"]["mail"]))
			out.append(int(from.current().get("mail", -1)))
			return out
		var during: Array = all.call(store)
		t.ok(3 in during and 12 in during, "%s 를 붙들고 있어도 두 여행이 모두 있다 %s" % [target, during])
		held.close()
		var again: RefCounted = SaveStore.new(store.path)
		var later: Array = all.call(again)
		t.ok(3 in later and 12 in later and later.size() == 2, "%s 를 놓고 다시 켜도 두 여행이 하나씩 있다 %s" % [target, later])
		if not told["ok"]:
			t.eq(int(again.current()["mail"]), 12, "못 했다고 했으면 하던 여행이 그대로다")
			t.ok(again.take_out(again.shelf()[0]["number"])["ok"] and int(again.current()["mail"]) == 3, "놓아준 다음에는 꺼내진다")
	store.delete_all()


## 붙든 것이 풀리면 게임을 끄지 않고 바로 다시 누를 수 있어야 한다. 되돌리다 남은 사본을 여행 하나로 세면,
## 빈자리가 있는데도 가득 찼다고 하고 남의 여행을 지우자고 묻는다(2026-12-30 여섯 번째 심사).
static func _again(t: RefCounted) -> void:
	t.suite("core/save — 붙들려서 못 한 일을 같은 창에서 바로 다시 한다")
	var game: RefCounted = Session.new("user://test_tmp/again.json")
	var store: RefCounted = game.save_store
	for target: String in ["path", "backup"]:
		for job: String in ["begin", "take_out"]:
			var note := "%s 를 붙들고 %s" % [target, job]
			store.delete_all()
			for trip: Array in [["haru", 12], ["nabi", 1]]:
				_trip(t, game, trip[0], trip[1])
				store.put_away()
			var here := _trip(t, game, "bori", 3)
			game.save_game()
			var before := FileAccess.get_file_as_bytes(store.path)
			var act := func() -> Dictionary:
				if job == "take_out":
					return store.take_out(store.shelf().filter(func(one: Dictionary) -> bool: return one["state"]["hero"] == "nabi")[0]["number"])
				return game.begin_saved(23, "kkomul", {"trip": store.current(), "out": store.pushed_out()})
			var held := FileAccess.open(store.path if target == "path" else store.backup_path, FileAccess.READ)
			for time: int in range(3):
				var told: Dictionary = act.call()
				t.ok(not told["ok"] and "넣어 두었" not in told["message"], "%s: %d번째도 못 했다고 알리고, 하던 여행이 옮겨졌다고 하지 않는다" % [note, time + 1])
				t.eq([store.current() == here, store.shelf().size()], [true, 2], "%s: %d번째 뒤에도 하던 여행과 지난 여행 둘이다" % [note, time + 1])
				t.ok(store.pushed_out().is_empty(), "%s: %d번째 뒤에도 지울 여행을 묻지 않는다" % [note, time + 1])
			held.close()
			t.ok(FileAccess.get_file_as_bytes(store.path) == before, "%s: 하던 여행의 파일이 그대로다" % note)
			t.ok(act.call()["ok"], "%s: 놓아주면 끄지 않고도 된다" % note)
			var heroes: Array = store.shelf().map(func(one: Dictionary) -> String: return one["state"]["hero"])
			heroes.append(store.current()["hero"])
			heroes.sort()
			t.eq(heroes, ["bori", "haru", "kkomul", "nabi"] if job == "begin" else ["bori", "haru", "nabi"], "%s: 여행이 하나씩 모두 있다" % note)
	# 예비 저장에 다른 사람의 여행이 들어 있던 때. 그 여행을 먼저 보관함에 넣어 두고 멈추므로 사본이 하나 남는다
	store.delete_all()
	for trip: Array in [["haru", 12], ["nabi", 1]]:
		_trip(t, game, trip[0], trip[1])
		store.put_away()
	_trip(t, game, "dalgrak", 2)
	DirAccess.copy_absolute(ProjectSettings.globalize_path(store.path), ProjectSettings.globalize_path(store.path + ".else"))
	_trip(t, game, "bori", 3)
	DirAccess.rename_absolute(ProjectSettings.globalize_path(store.path + ".else"), ProjectSettings.globalize_path(store.backup_path))
	for number: int in range(store.SEATS):                    # 저장하면서 저절로 보관한 것은 치우고 시작한다
		if store._read(store.shelf_path(number))["state"].get("hero", "") == "dalgrak":
			DirAccess.remove_absolute(ProjectSettings.globalize_path(store.shelf_path(number)))
	var held_ := FileAccess.open(store.path, FileAccess.READ)
	t.ok(not game.begin_saved(23, "kkomul", {"trip": store.current(), "out": store.pushed_out()})["ok"], "예비 저장이 다른 여행이어도 못 하면 못 했다고 한다")
	held_.close()
	t.ok(store.pushed_out().is_empty(), "예비 저장의 여행을 넣어 둔 사본 때문에 지울 여행을 묻지 않는다")
	t.ok(game.begin_saved(23, "kkomul", {"trip": store.current(), "out": store.pushed_out()})["ok"], "놓아주면 끄지 않고도 떠난다")
	var family: Array = store.shelf().map(func(one: Dictionary) -> String: return one["state"]["hero"])
	family.sort()
	t.eq(family, ["bori", "dalgrak", "haru", "nabi"], "네 사람의 여행이 하나씩 모두 있다")
	store.delete_all()


## 새로 쓰기가 막힌 동안은 삭제를 눌러도 누구의 여행도 내보내지 않는다.
static func _begin_saved(t: RefCounted) -> void:
	t.suite("core/save — 새 여행의 첫 저장이 끝나기 전에 보관함을 비우지 않는다")
	var game: RefCounted = Session.new("user://test_tmp/launch.json")
	var store: RefCounted = game.save_store
	store.delete_all()
	for who: Array in [["bori", 3], ["nabi", 2], ["haru", 1]]:
		_trip(t, game, who[0], who[1])
		store.put_away()
	var here := _trip(t, game, "dalgrak", 12)
	game.save_game()
	var kept: Array = store.shelf()
	var shown := {"trip": here, "out": store.pushed_out()}
	var told_states: Array = []
	game.state_changed.connect(func(state: Dictionary) -> void: told_states.append(state["hero"]))
	t.ok(not game.begin_saved(23, "missing", shown)["ok"] and store.current() == here and store.shelf() == kept, "집배원을 고르지 못하면 첫 저장 전에 멈춘다")
	var temp: String = ProjectSettings.globalize_path(store.temp_path)
	var blocked := DirAccess.make_dir_absolute(temp)
	t.eq(blocked, OK, "임시 저장 자리에 시험 폴더로 쓰기를 막는다")
	if blocked != OK:
		return
	var told: Dictionary = game.begin_saved(23, "kkomul", shown)
	t.ok(not told["ok"] and not told["message"].is_empty(), "첫 저장이 막히면 알린다")
	t.eq([store.current(), store.shelf(), store.load_backup()["state"], game.state()], [here, kept, here, here], "하던 여행과 예비 저장과 지난 여행 셋과 화면에 줄 상태가 모두 같다")
	t.eq(told_states, [], "실패한 여행은 화면에 알리지 않는다")
	t.eq(DirAccess.remove_absolute(temp), OK, "시험 폴더를 치웠다")
	t.ok(game.begin_saved(23, "kkomul", shown)["ok"], "같은 자리에서 다시 누르면 떠난다")
	t.eq(told_states, ["kkomul"], "저장된 여행만 한 번 보여 준다")
	var again: RefCounted = Session.new(store.path)
	t.ok(again.load_game()["ok"] and again.hero_id() == "kkomul" and again.state() == game.state(), "끄고 다시 켰을 때 첫 저장이 읽힌다")
	t.ok(not store.has_backup() and store.shelf().size() == 3 and store.shelf().all(func(one: Dictionary) -> bool: return one["state"]["hero"] != "haru"), "확인한 하루의 여행만 내보냈다")
	store.delete_all()


## 예전 판이 맞바꾸다가 남긴 파일(.old)에 하던 여행이 들어 있을 수 있다.
static func _leftover(t: RefCounted) -> void:
	t.suite("core/save — 예전 판이 남긴 파일에서 여행을 되찾는다")
	var game: RefCounted = Session.new("user://test_tmp/leftover.json")
	var store: RefCounted = game.save_store
	store.delete_all()
	_trip(t, game, "bori", 12)
	DirAccess.copy_absolute(ProjectSettings.globalize_path(store.path), ProjectSettings.globalize_path(store.shelf_path(0) + ".old"))
	var older: Dictionary = _trip(t, game, "haru", 3)
	DirAccess.copy_absolute(ProjectSettings.globalize_path(store.path), ProjectSettings.globalize_path(store.shelf_path(0)))
	var again: RefCounted = SaveStore.new(store.path)
	t.eq(again.current(), older, "하던 여행은 그대로다")
	t.eq(again.shelf().map(func(one: Dictionary) -> int: return int(one["state"]["mail"])), [12], "남은 파일의 열두 통 여행이 보관함에 돌아온다")
	t.ok(not FileAccess.file_exists(store.shelf_path(0) + ".old"), "돌려놓은 다음에는 남은 파일을 치운다")
	# 이미 있는 여행의 옛 사본은 되살리지 않는다
	DirAccess.copy_absolute(ProjectSettings.globalize_path(store.path), ProjectSettings.globalize_path(store.shelf_path(1) + ".old"))
	t.patch(game, func(state: Dictionary) -> void: state["mail"] = 5)
	game.save_game()
	again = SaveStore.new(store.path)
	t.eq([again.shelf().size(), int(again.current()["mail"])], [1, 5], "하던 여행을 더 이어 갔으면 옛 사본은 늘어놓지 않는다")
	store.delete_all()


## 무엇이 지워질 수 있고 무엇은 지워지지 않는가
static func _guards(t: RefCounted) -> void:
	t.suite("core/save — 열어 볼 수 없는 여행은 내보내지 않는다")
	var game: RefCounted = Session.new("user://test_tmp/guards.json")
	var store: RefCounted = game.save_store
	store.delete_all()
	for trip: Array in [["haru", 12], ["bori", 9], ["nabi", 20]]:
		_trip(t, game, trip[0], trip[1])
		store.put_away()
	var mails := func() -> Array:
		var out: Array = store.shelf().map(func(one: Dictionary) -> int: return int(one["state"].get("mail", -1)))
		out.sort()
		return out
	Demo.on = true
	for time: int in range(4):
		_trip(t, game, "kkomul" if time < 3 else "bori", time % 3 + 1)
		var out: Dictionary = store.pushed_out()
		t.ok(out.is_empty() == (time < 3), "체험판 여행 %d째: %s" % [time + 1, "아무것도 지우지 않는다" if time < 3 else "체험판의 여행이 나간다"])
		t.ok(out.is_empty() or int(out["state"]["mail"]) <= 3, "정식 게임의 여행은 고르지 않는다")
		t.ok(store.put_away({"out": out})["ok"], "보관한다")
	t.eq(mails.call(), [1, 2, 3, 9, 12, 20], "정식 게임의 세 여행이 모두 남는다")
	t.ok(not store.take_out(0)["ok"], "체험판에서는 정식판 여행을 직접 지정해도 꺼내지 않는다")
	t.eq(mails.call(), [1, 2, 3, 9, 12, 20], "잘못 꺼낸 뒤에도 체험판과 정식판 여행이 모두 그대로다")
	_trip(t, game, "dalgrak", 11)
	t.eq(store.pushed_out(), {}, "체험판에서 이어 할 수 없는 여행을 넣을 때도 아무것도 나가지 않는다")
	Demo.on = false
	store.delete_all()
	# 망가진 파일
	for number: int in range(2):
		var broken := FileAccess.open(store.shelf_path(number), FileAccess.WRITE)
		broken.store_string("{\"schema_version\": 3, \"mail\": 1")
		broken.close()
	for mail: int in [4, 5, 6]:
		_trip(t, game, "haru", mail)
		t.eq(store.pushed_out(), {}, "망가진 파일은 자리로 세지 않는다")
		store.put_away()
	t.eq(mails.call(), [-1, -1, 4, 5, 6], "망가진 파일도 지우지 않는다")
	t.eq(store.shelf().filter(func(one: Dictionary) -> bool: return one["code"] == "CORRUPT").size(), 2, "새 판의 것이 아니라 망가진 것이라고 알린다")
	store.delete_all()
	var mess := FileAccess.open(store.path, FileAccess.WRITE)
	mess.store_string("망가진 저장")
	mess.close()
	t.ok(store.put_away()["ok"] and store.shelf().size() == 1 and FileAccess.get_file_as_string(store.shelf_path(0)) == "망가진 저장", "하던 여행이 망가져 있어도 지우지 않고 넣어 둔다")
	store.delete_all()

	_changed_seat(t)
	t.suite("core/save — 한 것이 하나라도 있으면 보관한다")
	game.begin(5, "haru")
	t.ok(not store.worth(game.state()), "막 떠난 여행은 보관하지 않는다")
	t.ok(game.dispatch({"type": "READ_LETTER", "letter_id": "light_letter"})["ok"] and store.worth(game.state()), "국장님을 만나기 전에 우주 편지를 읽기만 해도 보관한다")
	var answer: int = game.letters.letter("light_letter")["right"]
	game.dispatch({"type": "READ_LETTER", "letter_id": "light_letter", "choice": answer})
	t.ok(game.save_game()["ok"] and store.put_away()["ok"] and store.shelf().size() == 1, "국장님을 만나기 전에 답을 맞힌 여행이 남는다")
	if not store.shelf().is_empty():
		var kept: Dictionary = store.shelf()[0]
		t.ok(store.take_out(kept["number"])["ok"] and "light_letter" in store.current()["letters"]["right"], "다시 꺼내도 첫 우주 편지에 소인이 있다")
	store.delete_all()
	game.begin(6, "nabi")
	t.ok(game.dispatch({"type": "TAKE_LETTER"})["ok"] and store.worth(game.state()), "아직 인사 전이라도 첫 편지를 들고 있으면 보관한다")
	for change: Array in [
			["첫 건물을 세웠다", func(state: Dictionary) -> void: state["next_entity_id"] = 2],
			["자동 운영을 켰다", func(state: Dictionary) -> void: state["colonies"][Schema.EARTH]["autopilot"] = true],
			["그림을 하나 남겼다", func(state: Dictionary) -> void: state["mark"] = "rabbits"],
			["숨은 물건을 하나 찾았다", func(state: Dictionary) -> void: state["bonds"][Schema.EARTH] = Schema.new_bond().merged({"found": [0]}, true)],
			["우표를 하나 붙였다", func(state: Dictionary) -> void: state["stamps"][Schema.EARTH] = ["find"]],
			["놀이를 한 판 했다", func(state: Dictionary) -> void: state["bonds"][Schema.EARTH] = Schema.new_bond().merged({"plays": 1}, true)]]:
		game.begin(5, "haru")
		var state: Dictionary = game.router.snapshot()
		change[1].call(state)
		t.ok(store.worth(state), "%s" % change[0])


## 원본과 예비 저장이 같은 여행의 앞뒤가 아니어도 두 파일을 모두 잃지 않는다.
static func _both_copies(t: RefCounted) -> void:
	t.suite("core/save — 두 저장 중 한쪽만 열리거나 서로 다른 여행일 때")
	var game: RefCounted = Session.new("user://test_tmp/other.json")
	var store: RefCounted = game.save_store
	store.delete_all()
	var visit := _trip(t, game, "haru", 12)
	var ahead := visit.merged({"schema_version": Schema.VERSION + 1}, true)
	var normal := JSON.stringify(visit)
	var bad := "{\"schema_version\":3, \"hero\":"
	var saved := func(what: String) -> bool:
		return store.shelf().any(func(one: Dictionary) -> bool:
			return FileAccess.get_file_as_string(store.shelf_path(one["number"])) == what)
	var fill := func(where: String, text: String) -> void:
		var file := FileAccess.open(where, FileAccess.WRITE)
		file.store_string(text)
		file.close()
	for extra: String in [bad, JSON.stringify(ahead), JSON.stringify(visit.merged({"hero": "bori", "world_seed": 17}, true))]:
		for original: bool in [true, false]:
			for job: String in ["put", "take", "save"]:
				store.delete_all()
				fill.call(store.path, extra if original else normal)
				fill.call(store.backup_path, normal if original else extra)
				var note := "%s, %s, %s" % [job, "원본" if original else "예비", extra.left(25)]
				if job == "save":
					var done: Dictionary = store.save(visit)
					if original and extra == JSON.stringify(ahead):
						t.ok(not done["ok"] and FileAccess.get_file_as_string(store.path) == extra, "새 판의 저장은 덮지 않는다")
					else:
						t.ok(done["ok"] and store.current() == visit, "저장하고 다시 읽었다 %s" % note)
						t.ok(saved.call(extra) or FileAccess.get_file_as_string(store.backup_path) == extra, "앞의 파일도 남았다 %s" % note)
				else:
					if job == "take":
						fill.call(store.shelf_path(0), JSON.stringify(visit.merged({"hero": "nabi", "mail": 3}, true)))
						t.ok(store.take_out(0)["ok"] and store.current()["hero"] == "nabi", "세 통을 꺼냈다 %s" % note)
					else:
						t.ok(store.put_away()["ok"], "여행을 보관했다 %s" % note)
					t.ok(saved.call(normal) and saved.call(extra), "원본과 예비 저장이 모두 남았다 %s" % note)
					t.eq(store.shelf().size(), 2, "서로 다른 두 파일만 남긴다")
	store.delete_all()
	fill.call(store.path, normal)
	fill.call(store.backup_path, JSON.stringify(visit.merged({"mail": 11}, true)))
	t.ok(store.put_away()["ok"] and store.shelf().size() == 1, "같은 여행의 앞선 저장은 한 칸을 더 차지하지 않는다")
	store.delete_all()
	fill.call(store.path, normal)
	fill.call(store.backup_path, bad)
	for index: int in range(store.SEATS):
		fill.call(store.shelf_path(index), "못 읽는 파일 %d" % index)
	t.ok(not store.put_away()["ok"] and not store.save(visit)["ok"], "별도 파일을 지킬 자리가 없으면 시작도 덮어쓰기도 거절한다")
	t.ok(FileAccess.get_file_as_string(store.path) == normal and FileAccess.get_file_as_string(store.backup_path) == bad, "거절한 다음에는 양쪽이 그대로다")
	store.delete_all()


## 보관함 종이를 보던 중 다른 저장이 들어왔다. 이름과 통수가 같아도 다른 세계일 수 있다.
static func _changed_seat(t: RefCounted) -> void:
	t.suite("core/save — 보여 준 여행과 같은지 다시 본다")
	var game: RefCounted = Session.new("user://test_tmp/changed.json")
	var store: RefCounted = game.save_store
	store.delete_all()
	for who: Array in [["nabi", 1], ["bori", 2], ["haru", 3]]:
		_trip(t, game, who[0], who[1])
		t.ok(store.put_away()["ok"], "%s 보관" % who[0])
	var here := _trip(t, game, "kkomul", 12)
	var shown := {"trip": here, "out": store.pushed_out()}
	var seat: int = shown["out"]["number"]
	var selected: Dictionary = shown["out"]["state"]
	for change: Dictionary in [{"mail": 4}, {"world_seed": 1809}, {"hero": "bori"}]:
		var other := selected.merged(change, true)
		var file := FileAccess.open(store.shelf_path(seat), FileAccess.WRITE)
		file.store_string(JSON.stringify(other))
		file.close()
		var kept: Array = store.shelf()
		t.ok(not store.put_away(shown)["ok"], "지울 여행이 달라지면 멈춘다 %s" % change)
		t.ok(not store.take_out(seat, {"trip": here, "kept": selected})["ok"], "꺼낼 여행이 달라지면 멈춘다 %s" % change)
		t.eq([store.current(), store.shelf()], [here, kept], "여행 넷을 그대로 둔다")
	var now: Dictionary = store.pushed_out()
	var changed := _trip(t, game, "kkomul", 13)
	t.eq([store.shelf().size(), int(store.load_backup()["state"]["mail"])], [3, 12], "같은 집배원의 13통을 저장하면 앞선 12통은 보관함에 늘어놓지 않고 예비 저장에 둔다")
	t.ok(not store.put_away({"trip": here, "out": now})["ok"], "하던 여행이 달라져도 멈춘다")
	t.ok(not store.take_out(seat, {"trip": here, "kept": now["state"]})["ok"], "바뀐 여행을 말없이 교환하지 않는다")
	t.eq(store.current(), changed, "새로 들어온 열세 통이 남는다")
	for id: String in ["", "not_a_hero"]:
		var file := FileAccess.open(store.shelf_path(seat), FileAccess.WRITE)
		file.store_string(JSON.stringify(selected.merged({"hero": id}, true)))
		file.close()
		t.ok(store.pushed_out().is_empty() and not store.take_out(seat)["ok"], "집배원을 모르는 여행은 내보내지도 꺼내지도 않는다")
		t.ok(FileAccess.file_exists(store.shelf_path(seat)), "모르는 여행의 파일을 지우지 않는다")
	store.delete_all()


static func _trip(t: RefCounted, game: RefCounted, hero: String, mail: int) -> Dictionary:
	game.begin(5, hero)
	game.dispatch({"type": "GREET", "place_id": Schema.EARTH, "neighbour_id": 0})
	t.patch(game, func(state: Dictionary) -> void: state["mail"] = mail)
	game.save_game()
	return game.router.snapshot()


static func _triggers(game: RefCounted, ids: Array) -> Array:
	return ids.map(func(id: String) -> String: return game.letters.letter(id)["on"])
