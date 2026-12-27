extends RefCounted
## 다른 컴퓨터의 친구 한 사람과 놀이를 맞추는 말길.
## 판마다 번호(key)를 붙인다. 앞선 판의 말은 버리고, 아직 시작하지 않은 판의 말은 그 판이 시작될 때까지 맡아 둔다.

signal word(who: int, what: Dictionary)          ## 지금 판에서 친구가 한 일
signal set_changed                               ## 친구가 준비를 마쳤다
signal gone                                      ## 친구가 떠났다

const LIMIT := 4000

var partner := 0
var side := 1                                    ## 친구가 앉은 쪽(0 왼쪽, 1 오른쪽). 친구는 제 쪽의 일만 할 수 있다
var key := 0
var ready_key := -1                              ## 친구가 준비를 마친 판

var _link: Node
var _kept: Array = []                            ## [[판, 자리, 한 일], …]
var _over := false


func setup(link: Node, seat: int, their_side: int) -> RefCounted:
	_link = link
	partner = seat
	side = their_side
	link.played.connect(_on_played)
	link.crew_changed.connect(_on_crew)
	link.closed.connect(_on_closed)
	return self


func name() -> String:
	return _link.hero_name(partner)          # 놀이 화면의 이름 칸은 좁다


## 놀이가 끝났다. 더 듣지 않는다.
func drop(tell: bool = false) -> void:
	if _over:
		return
	if tell:
		_link.play(partner, key, {"gone": true})
	_over = true
	_kept = []
	_link.played.disconnect(_on_played)
	_link.crew_changed.disconnect(_on_crew)
	_link.closed.disconnect(_on_closed)


## 다음 판으로 넘어간다. 맡아 둔 말을 차례로 꺼낸다.
func turn_to(next: int) -> void:
	key = next
	var due := _kept.filter(func(one: Array) -> bool: return one[0] == key)
	_kept = _kept.filter(func(one: Array) -> bool: return one[0] > key)
	for one: Array in due:
		word.emit(one[1], one[2])


func say(who: int, what: Dictionary) -> void:
	if not _over:
		_link.play(partner, key, {"who": who, "do": what})


func tell_ready(at: int) -> void:
	if not _over:
		_link.play(partner, at, {"set": true})


func _on_played(seat: int, at: int, what: Dictionary) -> void:
	if seat != partner:
		return
	if what.has("gone"):
		_leave()
	elif what.has("set"):
		ready_key = maxi(ready_key, at)
		set_changed.emit()
	elif what.get("who") is int and what.get("do") is Dictionary and what["who"] == side:
		if at == key:
			word.emit(what["who"], what["do"])
		elif at > key and _kept.size() < LIMIT:
			_kept.append([at, what["who"], what["do"]])


func _on_crew() -> void:
	if not _link.crew.has(partner):
		_leave()


func _on_closed(_message: String) -> void:
	_leave()


func _leave() -> void:
	if not _over:
		drop()
		gone.emit()
