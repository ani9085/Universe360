extends RefCounted
## 고정 1초 게임 tick 시계. 렌더링 프레임 delta 를 배속만큼 누적해 정수 tick 을 낸다.

const MAX_TICKS_PER_FRAME := 120
const SECONDS_PER_TICK := 1.0
const TICK_EPSILON := 1.0e-9

var _pending_seconds := 0.0


func accumulate(delta: float, speed: int) -> void:
	if is_finite(delta) and delta >= 0.0:
		_pending_seconds += delta * speed


func take_tick() -> bool:
	if _pending_seconds + TICK_EPSILON < SECONDS_PER_TICK:
		return false
	_pending_seconds = maxf(0.0, _pending_seconds - SECONDS_PER_TICK)
	return true


## 다음 tick 까지 진행된 비율(0~1). 화면 보간에만 사용한다.
func fraction() -> float:
	return clampf(_pending_seconds / SECONDS_PER_TICK, 0.0, 1.0)


func reset() -> void:
	_pending_seconds = 0.0
