extends RefCounted
## 아주 작은 테스트 도우미. 실패는 모아 두었다가 마지막에 요약한다.

const Session := preload("res://src/core/session.gd")
const Schema := preload("res://src/contracts/schema.gd")
const Terrain := preload("res://src/colony/terrain_generator.gd")

## 묶음을 여러 개 나란히 돌려도 서로의 저장을 건드리지 않게 실행마다 폴더를 따로 쓴다
static var TEST_FOLDER := "user://test_tmp_%d" % OS.get_process_id()
static var TEST_SAVE := TEST_FOLDER + "/save_test.json"

var passed := 0
var failed := 0
var failures: Array = []
var _suite := ""


func suite(name: String) -> void:
	_suite = name
	print("\n== %s ==" % name)


func ok(condition: bool, label: String) -> bool:
	if condition:
		passed += 1
	else:
		failed += 1
		failures.append("[%s] %s" % [_suite, label])
		print("  FAIL  %s" % label)
	return condition


func eq(actual: Variant, expected: Variant, label: String) -> bool:
	var same: bool = typeof(actual) == typeof(expected) and actual == expected
	if not same and typeof(actual) in [TYPE_INT, TYPE_FLOAT] and typeof(expected) in [TYPE_INT, TYPE_FLOAT]:
		same = float(actual) == float(expected)
	if not same:
		label = "%s — 기대 %s, 실제 %s" % [label, str(expected), str(actual)]
	return ok(same, label)


func near(actual: float, expected: float, tolerance: float, label: String) -> bool:
	var close := absf(actual - expected) <= tolerance
	if not close:
		label = "%s — 기대 %s ±%s, 실제 %s" % [label, str(expected), str(tolerance), str(actual)]
	return ok(close, label)


func code(result: Dictionary, expected: String, label: String) -> bool:
	return eq(result.get("code"), expected, "%s (code)" % label)


func summary() -> int:
	print("\n────────────────────────────────")
	print("통과 %d · 실패 %d" % [passed, failed])
	for failure: String in failures:
		print("  ✗ %s" % failure)
	return 0 if failed == 0 else 1


# ── 공통 준비 ──

## 임시 저장 경로를 쓰는 새 세션(자동 저장 끔). 첫 편지는 가방에 넣어 둔다.
## full_tank 이면 연료를 100 으로 채워 준다(연료 규칙과 무관한 검사용). 실제 새 게임의 연료는 20 이다.
func session(world_seed: int = 360, full_tank: bool = true) -> RefCounted:
	var created: RefCounted = Session.new(TEST_SAVE)
	created.autosave_enabled = false
	created.new_game(world_seed)
	created.dispatch({"type": "CHOOSE_HERO", "hero_id": "haru"})
	created.dispatch({"type": "TAKE_LETTER"})
	if full_tank:
		fuel(created, 100)
	return created


func fuel(game: RefCounted, amount: int) -> void:
	patch(game, func(state: Dictionary) -> void:
		state["ship"]["fuel"] = amount
	)


## 어디든 연료 걱정 없이 데려다 놓는다(우표값과 상관없는 검사용).
func teleport(game: RefCounted, body_id: String, surface: bool = true) -> void:
	patch(game, func(state: Dictionary) -> void:
		state["ship"]["mode"] = Schema.ORBIT
		state["ship"]["body_id"] = body_id
	)
	if surface:
		game.dispatch({"type": "LAND", "body_id": body_id})


## 지구에서 body_id 로 이동해 궤도에 도착한 세션.
func arrive(game: RefCounted, body_id: String) -> void:
	var result: Dictionary = game.dispatch({"type": "TRAVEL", "body_id": body_id})
	if not result["ok"]:
		push_error("arrive: %s" % result["message"])
		return
	game.router.step_ticks(int(game.state()["ship"]["travel_ticks_remaining"]))


## body_id 에 내려 화물을 모두 기지로 옮긴 세션(기본은 달).
func landed(world_seed: int = 360, body_id: String = Schema.MOON, unload: bool = true) -> RefCounted:
	var game := session(world_seed)
	arrive(game, body_id)
	game.dispatch({"type": "LAND", "body_id": body_id})
	if unload:
		for resource: String in ["metal", "ice", "parts"]:
			var amount: int = int(game.state()["ship"]["cargo"][resource])
			if amount > 0:
				game.dispatch({"type": "TRANSFER", "colony_id": body_id, "resource": resource,
						"amount": amount, "direction": "ship_to_colony"})
	return game


func colony_of(game: RefCounted, colony_id: String = Schema.MOON) -> Dictionary:
	return game.state()["colonies"][colony_id]


func deposits_of(game: RefCounted, resource: String, colony_id: String = Schema.MOON) -> Array:
	var found: Array = []
	for deposit: Dictionary in colony_of(game, colony_id)["deposits"]:
		if deposit["resource"] == resource:
			found.append(deposit)
	return found


func build(game: RefCounted, type: String, cell: Vector2i, colony_id: String = Schema.MOON) -> Dictionary:
	return game.dispatch({"type": "BUILD", "colony_id": colony_id, "building_type": type,
			"grid_x": cell.x, "grid_y": cell.y})


func build_free(game: RefCounted, type: String, colony_id: String = Schema.MOON) -> Dictionary:
	return build(game, type, game.advisor.free_cell(colony_of(game, colony_id)), colony_id)


func build_miner(game: RefCounted, deposit: Dictionary, colony_id: String = Schema.MOON) -> Dictionary:
	return game.dispatch({"type": "BUILD", "colony_id": colony_id, "building_type": "miner",
			"grid_x": deposit["grid_x"], "grid_y": deposit["grid_y"], "deposit_id": deposit["id"]})


func inventory(game: RefCounted, resource: String, colony_id: String = Schema.MOON) -> int:
	return Schema.amount(colony_of(game, colony_id)["inventory"], resource)


## 테스트용으로 상태를 직접 고쳐 넣는다(게임 코드는 이렇게 하지 않는다).
func patch(game: RefCounted, mutate: Callable) -> bool:
	var state: Dictionary = game.router.snapshot()
	mutate.call(state)
	return game.router.restore(state)
