extends RefCounted
## 이 기기에서 세운 가장 좋은 기록. 여행의 저장과 따로 두어, 새로 시작해도 남는다.
## 순위표에 올릴 때만 쓰고, 올리기 전에는 이 기기 밖으로 나가지 않는다.

const BOARDS: Array = ["jump", "boxes"]          ## jump 달에서 세 걸음 멀리뛰기(cm), boxes 우체통을 세운 곳의 수

## 순위표에는 없고 이 기기에서 스스로 겨뤄 보는 기록: swing 그네의 높이(cm), raft 뗏목 한가운데에 가까이 내린 정도(1000 - cm)
const OWN: Array = ["swing", "raft"]
const PARCELS := 99                              ## 싣지 않고 쌓아 둘 수 있는 연료

static var path := "user://records.cfg"          ## 검사할 때는 다른 파일로 바꾼다
static var _best: Dictionary = {}
static var _sent: Dictionary = {}
static var _parcel := 0                         ## 친구의 행성에서 놀이를 이겨 받고 아직 내 배에 싣지 않은 연료
static var _loaded := false


## 기록은 1 cm 차이로도 바뀐다. 순위표와 판이 끝난 뒤의 기록 종이에서 같은 수를 보여 준다.
static func metres(cm: int) -> String:
	return preload("res://src/core/say.gd").metres("%.2f" % (cm / 100.0)).replace(" ", "\u00a0")


static func best(board: String) -> int:
	_ensure()
	return int(_best.get(board, 0))


## 순위표에 올린 기록
static func sent(board: String) -> int:
	_ensure()
	return int(_sent.get(board, 0))


## 기록을 견준다. 더 좋으면 적어 두고 true
static func keep(board: String, value: int) -> bool:
	if value <= best(board) or board not in BOARDS + OWN:
		return false
	_best[board] = value
	_save()
	return true


static func mark_sent(board: String, value: int) -> void:
	_ensure()
	_sent[board] = maxi(value, sent(board))
	_save()


## 같이 놀기에서 받은 연료. 친구의 여행에 있는 동안에는 내 저장을 열지 않으므로 여기 두었다가 돌아가서 싣는다
static func parcels() -> int:
	_ensure()
	return _parcel


static func add_parcel(fuel: int) -> void:
	_ensure()
	_parcel = clampi(_parcel + fuel, 0, PARCELS)
	_save()


static func use(other: String) -> void:
	path = other
	_loaded = false


static func _ensure() -> void:
	if _loaded:
		return
	_loaded = true
	_best = {}
	_sent = {}
	_parcel = 0
	var file := ConfigFile.new()
	if file.load(path) == OK:
		_parcel = clampi(int(file.get_value("parcel", "fuel", 0)), 0, PARCELS)
		for board: String in BOARDS:
			_best[board] = maxi(int(file.get_value("best", board, 0)), 0)
			_sent[board] = maxi(int(file.get_value("sent", board, 0)), 0)
		for board: String in OWN:
			_best[board] = maxi(int(file.get_value("best", board, 0)), 0)


static func _save() -> void:
	var file := ConfigFile.new()
	for board: String in _best:
		file.set_value("best", board, _best[board])
	for board: String in _sent:
		file.set_value("sent", board, _sent[board])
	file.set_value("parcel", "fuel", _parcel)
	file.save(path)
