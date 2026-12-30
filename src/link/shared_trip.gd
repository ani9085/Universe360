extends RefCounted
## 여럿이 함께 쓰는 여행 상태. 선장(방을 연 사람)의 세션이 정하고, 손님의 세션은 같은 순서로 같은 명령을 따라 한다.
## 손님이 한 일은 곧바로 제 화면에 옮기고 선장에게도 알린다. 선장이 정한 차례와 다르면 되돌려서 다시 맞춘다.

signal send(kind: String, items: Array)          ## 다른 사람들에게 보낼 말
signal refused(message: String)                  ## 내가 한 일이 받아들여지지 않았다
signal friend_did(seat: int, command: Dictionary)
signal settled(command: Dictionary, before: Dictionary)      ## 내가 부탁한 일을 선장이 받아들였다. before 는 그 일 바로 앞의 정해진 상태

const Say := preload("res://src/core/say.gd")
const Wire := preload("res://src/link/wire.gd")
const CHECK_EVERY := 30                          ## 이만큼(tick)마다 지문을 견준다

var seat := 0
var _session: RefCounted
var _waiting: Array = []                         ## 아직 선장의 답을 듣지 못한 내 명령 [[번호, 명령], …]
var _sure: Dictionary = {}                       ## 선장이 정한 데까지의 상태. 기다리는 명령이 있을 때만 따로 둔다
var _number := 0
var _sent_tick := -1
var _checks: Dictionary = {}                     ## 시각 → 지문


func setup(session: RefCounted, my_seat: int) -> RefCounted:
	_session = session
	seat = my_seat
	return self


func leading() -> bool:
	return seat == 0


# ───────────────────────── 선장 ─────────────────────────

## 정하고 → 알리고 → 화면을 바꾼다. 새 행성을 불러오는 동안에는 화면이 멈추므로, 그 전에 알려야 친구들도 같은 때에 불러온다.
func lead(command: Dictionary, from: int = 0, number: int = 0) -> Dictionary:
	_session.router.hold(true)
	var result: Dictionary = _session.router.dispatch(command)
	if result["ok"]:
		send.emit("did", [from, number, command])
	_session.router.hold(false)
	return result


## 손님의 부탁을 듣는다. 되면 모두에게, 안 되면 그 손님에게 알린다. [성공했는가, 까닭]
func asked(from: int, number: int, command: Dictionary) -> Array:
	if not Wire.may_ask(command):
		return [false, "CAPTAIN_ONLY"]
	var result := lead(command, from, number)
	if not result["ok"]:
		return [false, str(result["code"])]
	friend_did.emit(from, command)
	return [true, ""]


## 시간이 흐른 만큼 알리고, 가끔 지문도 보낸다.
func ticked() -> void:
	var tick := int(_session.state()["tick"])
	if tick == _sent_tick:
		return
	send.emit("tick", [tick])
	if _sent_tick < 0 or tick / CHECK_EVERY != _sent_tick / CHECK_EVERY:
		send.emit("check", [tick, Wire.digest(_session.state())])
	_sent_tick = tick


# ───────────────────────── 손님 ─────────────────────────

func take_state(state: Dictionary) -> bool:
	_waiting = []
	_sure = {}
	return _session.router.restore(state)


## 내가 한 일: 먼저 내 화면에 옮기고 선장에게 부탁한다.
func ask(command: Dictionary) -> Dictionary:
	if not Wire.may_ask(command):
		return {"ok": false, "code": "CAPTAIN_ONLY", "message": refusal("CAPTAIN_ONLY", str(command.get("type", ""))), "state": _session.router.snapshot()}
	var before: Dictionary = _session.router.snapshot() if _waiting.is_empty() else {}
	var result: Dictionary = _session.router.dispatch(command)
	if result["ok"]:
		if _waiting.is_empty():
			_sure = before
		_number += 1
		_waiting.append([_number, command.duplicate(true)])
		send.emit("ask", [_number, command])
	return result


## 선장이 알려 온 일. 상태가 어긋나 다시 받아야 하면 false.
func did(from: int, number: int, command: Dictionary) -> bool:
	if from != seat:
		friend_did.emit(from, command)
	elif not _waiting.is_empty():
		settled.emit(command, _sure)
	if from == seat and not _waiting.is_empty() and _waiting[0][0] == number and _waiting.size() == 1:
		# 지금 상태가 곧 '정해진 데까지 + 이 일'이다: 내가 미리 해 둔 것이 그대로 맞다
		_waiting = []
		_sure = {}
		return true
	return _replay(func() -> bool:
		if from == seat:
			_forget(number)
		return _session.router.dispatch(command)["ok"]
	)


func denied(number: int, code: String) -> void:
	_replay(func() -> bool:
		_forget(number)
		return true
	)
	refused.emit(refusal(code))


## 선장의 시각까지 흐른다.
func tick_to(tick: int) -> bool:
	var sure_tick := int((_sure if not _waiting.is_empty() else _session.state())["tick"])
	var count := tick - sure_tick
	if count <= 0:
		return count == 0
	if count > 600:
		return false
	return _replay(func() -> bool: return _session.router.step_ticks(count) == count)


## 선장의 지문과 내 상태를 견준다.
func check(tick: int, mark: String) -> bool:
	var mine: Dictionary = _sure if not _waiting.is_empty() else _session.state()
	return int(mine["tick"]) != tick or Wire.digest(mine) == mark


static func refusal(code: String, type: String = "") -> String:
	if type.ends_with("_CAPSULE"):
		return Say.t("시간 우체통은 이 여행을 시작한 선장만 쓸 수 있어요.")
	if type.begins_with("LIGHT_"):
		return Say.t("빛 편지는 내 여행으로 돌아가면 부칠 수 있어요.")
	if type.begins_with("HOME_"):
		return Say.t("이 행성은 먼저 자리 잡은 선장이 꾸며요. 마음껏 구경해요.")
	if code == "CAPTAIN_ONLY":
		return Say.t("떠날 곳은 방을 연 선장이 정해요. 가고 싶은 곳이 있으면 말해 주세요.")
	return Say.t("친구가 먼저 했거나 그사이에 달라졌어요. 다시 해 보세요.")


func _forget(number: int) -> void:
	_waiting = _waiting.filter(func(one: Array) -> bool: return one[0] != number)


## 선장이 정한 데까지 되돌려 새 일을 넣고, 기다리는 내 명령을 그 뒤에 다시 얹는다. 화면에는 다 된 다음 한 번만 알린다.
func _replay(change: Callable) -> bool:
	var router: RefCounted = _session.router
	router.hold(true)
	if not _waiting.is_empty():
		router.restore_quietly(_sure)
	var good: bool = change.call()
	if not _waiting.is_empty():
		_sure = router.snapshot()
		for mine: Array in _waiting:
			router.dispatch(mine[1])
	else:
		_sure = {}
	router.hold(false)
	return good
