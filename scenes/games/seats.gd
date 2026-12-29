extends RefCounted
## 한 기기에서 둘이 할 때의 두 자리. 왼쪽 자리(0)는 글쇠판 왼쪽, 오른쪽 자리(1)는 화살표 쪽을 쓴다.
## 손가락으로 노는 기기에서는 화면의 왼쪽 단추와 오른쪽 단추를 나눠 쓰고, 게임패드를 만진 사람의 단추만 화면에서 치운다.
## 게임패드가 둘이면 하나씩, 하나면 오른쪽 자리가 쓴다. 글쇠와 게임패드는 언제나 함께 된다.
## 스팀의 '함께 플레이하기'로 멀리서 들어온 친구는 게임패드가 하나 더 꽂힌 것으로 보인다.

const Say := preload("res://src/core/say.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Touch := preload("res://src/ui/touch.gd")

const KEYS := {
	KEY_A: [0, "left"], KEY_D: [0, "right"], KEY_W: [0, "up"], KEY_S: [0, "down"], KEY_SPACE: [0, "act"], KEY_F: [0, "act"],
	KEY_LEFT: [1, "left"], KEY_RIGHT: [1, "right"], KEY_UP: [1, "up"], KEY_DOWN: [1, "down"], KEY_ENTER: [1, "act"], KEY_KP_ENTER: [1, "act"],
	KEY_KP_4: [1, "left"], KEY_KP_6: [1, "right"], KEY_KP_8: [1, "up"], KEY_KP_5: [1, "down"], KEY_KP_2: [1, "down"],
}
const CAPS: Array = [
	{"left": "A", "right": "D", "up": "W", "down": "S", "act": "Space"},
	{"left": "←", "right": "→", "up": "↑", "down": "↓", "act": "Enter"},
]
const INKS: Array = [Ui.POSTBOX, Ui.AIRBLUE]      ## 왼쪽은 빨강, 오른쪽은 파랑. 윷말과 딱지의 색과 같다
const STICK_ON := 0.55
const STICK_OFF := 0.35
const PADS := "game_pads"        ## 게임패드가 끊긴 것을 알아야 하는 것들의 무리. 저마다 pad_left(게임패드, 맡던 자리) 가 있다

static var _pads: Dictionary = {}      ## 게임패드 → 맡은 자리. 둘이 할 때 만져 본 것만 들어 있다


## 글쇠 → [자리, 이름]. 둘이 할 때 쓰지 않는 글쇠면 빈 배열
static func of_key(code: int) -> Array:
	return KEYS.get(code, [])


## 게임패드 → 자리. pads: 꽂힌 게임패드들
static func of_pad(device: int, pads: Array) -> int:
	if pads.size() <= 1:
		return 1
	return maxi(pads.find(device), 0) % 2


## 사람이 게임패드를 만졌는가. 손을 놓은 막대도 조금씩 흔들리므로 기울인 것만 친다
static func wakes(event: InputEvent) -> bool:
	if event is InputEventJoypadMotion:
		return event.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y] and absf(event.axis_value) > STICK_ON
	return event is InputEventJoypadButton and event.pressed


## 게임패드를 빈자리에 앉힌다. 한 번 앉으면 다른 게임패드가 꽂혀도 옮기지 않는다.
## 휴대폰은 지문 단추 같은 것도 게임패드로 세는 일이 있어, 꽂힌 수가 아니라 만진 차례를 본다. 먼저 만진 것이 오른쪽이다.
static func take(device: int) -> int:
	if _pads.has(device):
		return _pads[device]
	var who := 1 if Touch.on else of_pad(device, Input.get_connected_joypads())
	if by_pad(who) and not by_pad(1 - who):
		who = 1 - who
	_pads[device] = who
	return who


static func sits(device: int) -> bool:
	return _pads.has(device)


static func seat_of(device: int) -> int:
	return _pads.get(device, 1)


## 이 자리의 사람이 게임패드로 하는가
static func by_pad(who: int) -> bool:
	return who in _pads.values()


## 게임패드가 끊겼다. 맡던 자리를 돌려준다(없었으면 -1)
static func leave(device: int) -> int:
	var who: int = _pads.get(device, -1)
	_pads.erase(device)
	return who


static func clear() -> void:
	_pads = {}


## 게임패드의 단추 이름. 회사마다 글자가 달라서 자리로 보여 준다: pad_act 는 단추 넷 가운데 아래쪽
static func pad_cap(name_: String) -> String:
	return "pad_act" if name_ == "act" else str(CAPS[1][name_])


static func cap(who: int, name_: String) -> String:
	return CAPS[who][name_]


## 막대를 기울인 것을 글쇠처럼 읽는다. held: 그 게임패드가 지금 누르고 있는 이름들. 돌려주는 값: [[이름, 눌렀나], …]
static func of_stick(axis: int, value: float, held: Dictionary) -> Array:
	var pair: Array = {JOY_AXIS_LEFT_X: ["left", "right"], JOY_AXIS_LEFT_Y: ["up", "down"]}.get(axis, [])
	var out: Array = []
	for side: int in range(pair.size()):
		var push := value * (-1.0 if side == 0 else 1.0)
		var name_: String = pair[side]
		if push > STICK_ON and not held.has(name_):
			held[name_] = true
			out.append([name_, true])
		elif push < STICK_OFF and held.has(name_):
			held.erase(name_)
			out.append([name_, false])
	return out


## 처음에 권하는 친구. 주인공과 겹치지 않는다
static func friend_for(hero_id: String, wanted: String, ids: Array) -> String:
	if wanted != hero_id and wanted in ids:
		return wanted
	return "bori" if hero_id != "bori" else "haru"


## 다음 친구. 주인공은 건너뛴다
static func next_friend(now: String, hero_id: String, ids: Array, step: int) -> String:
	var at := ids.find(now)
	for _try: int in range(ids.size()):
		at = posmod(at + step, ids.size())
		if ids[at] != hero_id:
			break
	return ids[at]
