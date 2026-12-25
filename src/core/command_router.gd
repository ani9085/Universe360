extends RefCounted
## 명령 라우터. 모든 상태 변경은 dispatch(command) 와 고정 tick(advance) 으로만 일어난다.
## 매 tick: Navigation.step → Colony.step(모든 기지) → Governor.step(자율 운영) → tick 증가.

signal state_changed(state: Dictionary)

const Say := preload("res://src/core/say.gd")
const Schema := preload("res://src/contracts/schema.gd")
const Clock := preload("res://src/core/clock.gd")

var _game: RefCounted
var _clock := Clock.new()
var _navigation: RefCounted
var _colony: RefCounted
var _governor: RefCounted
var _bond: RefCounted
var _letters: RefCounted


func _init(game: RefCounted, navigation: RefCounted, colony: RefCounted, governor: RefCounted = null,
		bond: RefCounted = null, letters: RefCounted = null) -> void:
	_game = game
	_navigation = navigation
	_colony = colony
	_governor = governor
	_bond = bond
	_letters = letters


func snapshot() -> Dictionary:
	return _game.snapshot()


## 복사 없이 읽는 현재 상태. 읽기 전용으로만 쓴다.
func peek() -> Dictionary:
	return _game.peek()


func tick_fraction() -> float:
	return 0.0 if _game.peek()["paused"] else _clock.fraction()


func new_game(world_seed: int, start: Dictionary = {}) -> void:
	_game.reset(world_seed, start)
	_clock.reset()
	state_changed.emit(snapshot())


func restore(state: Dictionary) -> bool:
	if not _game.replace(state):
		return false
	_clock.reset()
	state_changed.emit(snapshot())
	return true


func dispatch(command: Dictionary) -> Dictionary:
	var type: Variant = command.get("type")
	var current := snapshot()
	var response: Dictionary
	if type == "SET_SPEED":
		var speed: Variant = command.get("speed")
		if typeof(speed) != TYPE_INT or speed not in Schema.SPEEDS:
			return _failure("INVALID_SPEED", Say.t("빠르기는 1배, 10배, 60배 가운데서 골라요."))
		current["speed"] = speed
		response = Schema.result(true, "OK", "", current)
	elif type == "SET_PAUSED":
		if typeof(command.get("paused")) != TYPE_BOOL:
			return _failure("INVALID_PAUSE", Say.t("일시정지 값이 올바르지 않아요."))
		current["paused"] = command["paused"]
		response = Schema.result(true, "OK", "", current)
	elif type in Schema.NAVIGATION_COMMANDS:
		response = _navigation.apply(current, command.duplicate(true))
	elif type in Schema.SURFACE_COLONY_COMMANDS:
		if not _at_colony(current, command.get("colony_id")):
			return _failure("INVALID_MODE", Say.t("그 기지가 있는 곳에 내려 있을 때만 할 수 있어요."))
		response = _colony.apply(current, command.duplicate(true))
	elif type in Schema.SURFACE_BOND_COMMANDS:
		if not _at_colony(current, command.get("place_id")):
			return _failure("INVALID_MODE", Say.t("그곳에 내려 있을 때만 할 수 있어요."))
		response = _bond.apply(current, command.duplicate(true))
	elif type in Schema.BOND_COMMANDS:
		response = _bond.apply(current, command.duplicate(true))
	elif type in Schema.LETTER_COMMANDS:
		response = _letters.apply(current, command.duplicate(true))
	elif type in Schema.REMOTE_COLONY_COMMANDS:
		response = _colony.apply(current, command.duplicate(true))
	else:
		return _failure("UNKNOWN_COMMAND", Say.t("알 수 없는 명령이에요."))
	if not response.get("ok", false):
		return _failure(response["code"], response["message"])
	var candidate: Dictionary = response["state"]
	var message: String = response["message"]
	if type == "LAND":
		var founded := _create_colony_if_missing(candidate)
		if founded < 0:
			return _failure("INVALID_STATE", Say.t("착륙 지점을 준비하지 못했어요. 다시 내려 보세요."))
		if founded > 0 and _letters != null:
			_letters.grant(candidate, "arrive:%s" % candidate["ship"]["body_id"])
	if not _game.replace(candidate):
		push_error("router: 모듈이 올바르지 않은 상태를 돌려줬습니다 — %s" % _game.last_error)
		return _failure("INVALID_STATE", Say.t("처리하다 문제가 생겨서 되돌렸어요. 다시 해 보세요."))
	var updated := snapshot()
	state_changed.emit(updated)
	return Schema.result(true, "OK", message, updated)


## 프레임 delta 를 누적해 필요한 만큼 tick 을 진행한다. 처리한 tick 수를 돌려준다.
func advance(delta: float) -> int:
	var state: Dictionary = _game.peek()
	if state["paused"]:
		return 0
	_clock.accumulate(delta, state["speed"])
	var processed := 0
	while processed < Clock.MAX_TICKS_PER_FRAME and _clock.take_tick():
		if not _tick():
			break
		processed += 1
	if processed > 0:
		state_changed.emit(snapshot())
	return processed


## 시계와 일시정지를 무시하고 정확히 count tick 을 진행한다(테스트·검증용).
func step_ticks(count: int) -> int:
	var processed := 0
	for _index: int in range(count):
		if not _tick():
			break
		processed += 1
	if processed > 0:
		state_changed.emit(snapshot())
	return processed


func _tick() -> bool:
	var state: Dictionary = _game.peek()
	var tick: int = int(state["tick"]) + 1
	var next: Dictionary = _navigation.step(state)
	next = _colony.step(next)
	if _governor != null:
		next = _governor.step(next)
	next["tick"] = tick
	if not _game.replace(next):
		push_error("router: tick 처리 중 올바르지 않은 상태 — %s" % _game.last_error)
		return false
	return true


## 착륙한 천체에 기지가 없으면 만든다. 반환: 1 새로 만듦, 0 이미 있음, -1 실패.
func _create_colony_if_missing(state: Dictionary) -> int:
	var body_id: String = state["ship"]["body_id"]
	var colonies: Dictionary = state["colonies"]
	for existing: Dictionary in colonies.values():
		if existing["body_id"] == body_id:
			return 0
	var colony: Dictionary = _colony.create(body_id, int(state["world_seed"]))
	if not Schema.validate_colony(colony).is_empty() or colony["body_id"] != body_id or colonies.has(colony["id"]):
		return -1
	colonies[colony["id"]] = colony
	return 1


func _at_colony(state: Dictionary, colony_id: Variant) -> bool:
	var ship: Dictionary = state["ship"]
	var colonies: Dictionary = state["colonies"]
	return ship["mode"] == Schema.SURFACE and colony_id is String and colonies.has(colony_id) \
			and colonies[colony_id]["body_id"] == ship["body_id"]


func _failure(code: String, message: String) -> Dictionary:
	return Schema.result(false, code, message, snapshot())
