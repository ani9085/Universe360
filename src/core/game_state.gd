extends RefCounted
## 게임 상태 보관소. 외부에는 항상 deep copy 스냅샷만 내주고, 검증을 통과한 상태만 받아들인다.

const Schema := preload("res://src/contracts/schema.gd")

var _state: Dictionary
var last_error := ""


func _init(world_seed: int = 360, start: Dictionary = {}) -> void:
	_state = Schema.new_state(world_seed, start)


func snapshot() -> Dictionary:
	return _state.duplicate(true)


## 내부 상태를 복사 없이 읽는다. 호출자는 절대 수정하지 않는다(매 프레임 읽기용).
func peek() -> Dictionary:
	return _state


func reset(world_seed: int, start: Dictionary = {}) -> void:
	_state = Schema.new_state(world_seed, start)


func replace(candidate: Dictionary) -> bool:
	last_error = Schema.validate_state(candidate)
	if not last_error.is_empty():
		return false
	_state = candidate.duplicate(true)
	return true
