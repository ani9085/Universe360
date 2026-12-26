extends RefCounted
## 지금 흐르는 음악의 박자. 음악(music.gd)이 맞추고, 춤추는 인형들이 읽어서 모두 같은 박에 발을 구른다.
## 음악이 없을 때(소리 없이 도는 검사, 첫 화면)는 시계로 센다.

const TEMPO := 88.0

static var _at := 0.0           ## 마지막으로 맞춘 박(4분음표)
static var _when := -1          ## 그때의 시각(ms). -1 이면 아직 맞춘 적이 없다
static var _tempo := TEMPO


static func set_now(at: float, tempo: float) -> void:
	_at = at
	_tempo = tempo
	_when = Time.get_ticks_msec()


## 지금이 몇 번째 박인지(소수까지)
static func now() -> float:
	var ticks := Time.get_ticks_msec()
	if _when < 0:
		return ticks * 0.001 * TEMPO / 60.0
	return _at + (ticks - _when) * 0.001 * _tempo / 60.0


static func tempo() -> float:
	return _tempo
