extends Control
## 손가락으로 노는 기기에서 놀이 위에 놓이는 엄지 단추들. 왼손에는 방향, 오른손에는 놋쇠 종(누르기)을 둔다.
## 한 기기에 둘이 앉으면 왼쪽 단추들은 왼쪽 사람이, 오른쪽 단추들은 오른쪽 사람이 맡고 저마다 자리의 색을 두른다.
## 한 사람이 게임패드를 쓰면 그 사람의 단추는 놓지 않고, 남은 사람이 화면을 다 쓴다.
## 여기 적히지 않은 놀이는 화면 아무 데나 누르거나 그림을 바로 만진다.

const Say := preload("res://src/core/say.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Touch := preload("res://src/ui/touch.gd")
const Words := preload("res://src/content/finger_words.gd")
const Seats := preload("res://scenes/games/seats.gd")
const Fingers := preload("res://scenes/ui/fingers.gd")
const ThumbButton := preload("res://scenes/ui/thumb_button.gd")
const WalkPad := preload("res://scenes/ui/walk_pad.gd")

## turn: 왼쪽 오른쪽 화살표, stick: 네 방향 막대, act: 종, down·undo: 작은 단추
const PLAN := {
	"bisa": ["turn", "act"], "glide": ["turn", "act"], "hoop": ["turn", "act"], "starroad": ["turn", "act"], "wingrun": ["turn", "act"],
	"tops": ["stick", "act"], "slowfall": ["stick", "act"], "balloon": ["act", "down"], "shadows": ["undo"], "melody": ["act"], "radio": ["act"], "pulse": ["act"],
}
## 한 기기에 둘이 앉았을 때. 종만 있는 놀이는 화면의 제 쪽 절반 아무 데나 눌러도 된다
const PLAN_DUO := {
	"balloon": ["act", "down"], "ddakji": ["act"], "jegi": ["turn", "act"], "lavafloor": ["stick"], "moonjump": ["act"], "neol": ["act"],
	"pairmail": [], "rps": ["hands"], "starroad": ["turn", "act"], "tops": ["stick", "act"], "tug": ["act"], "tuho": ["act"], "yut": [],
}
const BELL := 15.0                 ## 지름(mm)
const TURN := 12.5
const SMALL := 11.0
const EDGE := 4.0                  ## 화면 끝에서 띄우는 만큼
const FOOT := 5.0                  ## 아래 끝에서. 단추 이름이 그 사이에 적힌다
const NAMES := {"Space": "act", "Enter": "act", "A": "left", "D": "right", "W": "up", "S": "down", "←": "left", "→": "right", "↑": "up", "↓": "down", "Z": "undo"}
const SIGNS := {"left": "←", "right": "→", "up": "↑", "down": "↓"}
const POINTED := ["radio", "swingby", "parasol", "lavafloor", "magpie", "jegi", "constellation", "dalgona", "slingshot"]      ## 화살표로 하던 일을 손가락으로 바로 하는 놀이
const DRAGGED := ["radio", "swingby", "constellation", "dalgona", "slingshot"]

var faces: Array = []              ## 가위바위보 단추에 붙이는 손 그림 셋

signal named(who: int, name_: String, down: bool)

var steers := false                ## 방향 단추가 있어서 화면을 만지는 것은 받지 않는가
var _id := ""
var _parts: Array = []
var _labels: Array = []            ## [[가운데 아래 자리, 글, 글자 크기, 자리], …]
var _letters: Array = []
var _halves: Control


## 이 놀이가 쓰는 단추들
static func plan(id: String, both: bool, duo: bool) -> Array:
	if both:
		return PLAN_DUO.get(id, [])
	if duo and id == "lavafloor":
		return []
	if duo and id == "rps":
		return ["hands"]
	return PLAN.get(id, [])


## moves: [[글쇠 이름들, 할 일], …]  글쇠 이름은 act, left …   hands: 화면의 단추로 하는 자리들
func set_out(id: String, both: bool, duo: bool, moves: Array, hands: Array = [0, 1]) -> void:
	_id = id
	Ui.full(self)
	for made: Control in _parts:
		made.queue_free()
	_parts = []
	_labels = []
	var kinds := plan(id, both, duo)
	var bare := both and kinds == ["act"] and not hands.is_empty()
	if is_instance_valid(_halves) and not bare:
		_halves.queue_free()
		_halves = null
	steers = both or "turn" in kinds or "stick" in kinds
	if id in ["yut", "pairmail"]:
		steers = false
	Touch.bells = "act" in kinds
	if bare:
		if not is_instance_valid(_halves):          # 이미 있으면 그대로 써서 누르고 있던 손가락이 풀리지 않게 한다
			_halves = Halves.new()
			_halves.named = _tell
			add_child(_halves)
		_halves.whole = hands[0] if hands.size() == 1 else -1
		_halves.show()
	for who: int in (hands if both else [0]):
		var before := _parts.size()
		_seat(who, kinds, moves, both, both and hands.size() > 1)
		for made: Control in _parts.slice(before):
			made.set_meta("who", who)
	_lay_names()
	queue_redraw()


## who 가 게임패드를 잡았다. 놀이하는 가운데라 옆 사람의 단추는 옮기지 않고, 이 자리의 것만 치운다.
func give(who: int) -> void:
	for made: Control in _parts:
		if made.get_meta("who", -1) == who:
			made.hide()
	_labels = _labels.filter(func(label: Array) -> bool: return label[3] != who)
	_letters = _letters.filter(func(note: Dictionary) -> bool: return note["who"] != who)
	if is_instance_valid(_halves):
		_halves.whole = 1 - who
		_halves.visible = not Seats.by_pad(1 - who)
	queue_redraw()


func _tell(who: int, name_: String, down: bool) -> void:
	named.emit(who, name_, down)


func _word(moves: Array, name_: String) -> String:
	for move: Array in moves:
		if name_ in move[0]:
			return str(move[1])
	return ""


## who 의 단추들을 놓는다. 화면을 나눠 쓰면(shared) 오른쪽 사람의 것은 거울처럼 뒤집어 놓는다.
func _seat(who: int, kinds: Array, moves: Array, both: bool, shared: bool) -> void:
	var left := who == 0 or not shared
	var ring: Color = Seats.INKS[who] if both else Color.TRANSPARENT
	var near := Touch.side + Touch.mm(EDGE)
	var floor_ := size.y - Touch.mm(FOOT)
	var out := func(x: float, across: float) -> float:          # 자기 쪽 끝에서 x 만큼 떨어진 자리
		return near + x if left else size.x - near - x - across
	var far := func(x: float, across: float) -> float:          # 화면을 혼자 쓸 때 종은 반대쪽 끝에 놓는다
		return out.call(x, across) if shared else size.x - near - x - across
	var turn := Touch.mm(TURN)
	var bell := Touch.mm(BELL)
	var small := Touch.mm(SMALL)
	var gap := Touch.mm(2.0)
	var reach := 0.0                   # 방향 단추가 차지한 폭
	if "turn" in kinds:
		var first: float = out.call(0.0, turn * 2.0 + gap)
		_button(who, "puck", "left", "", turn, Vector2(first, floor_ - turn), ring)
		_button(who, "puck", "right", "", turn, Vector2(first + turn + gap, floor_ - turn), ring)
		_labels.append([Vector2(first + turn + gap * 0.5, floor_), _word(moves, "left"), turn * 0.155, who])
		reach = turn * 2.0 + gap
	elif "stick" in kinds:
		var wide := Touch.mm(WalkPad.PAD)
		var stick := WalkPad.new()
		var tilted := {}
		stick.seat = Vector2(out.call(0.0, wide) + wide * 0.5, floor_ - wide * 0.5 + Touch.mm(1.0))
		stick.ring = ring
		stick.sink = func(push: Vector2) -> void:
			for change: Array in Seats.of_stick(JOY_AXIS_LEFT_X, push.x, tilted) + Seats.of_stick(JOY_AXIS_LEFT_Y, push.y, tilted):
				_tell(who, change[0], change[1])
		add_child(stick)
		_parts.append(stick)
		_labels.append([stick.seat + Vector2(0, wide * 0.5), _word(moves, "left"), turn * 0.155, who])
		reach = wide
	elif "hands" in kinds:
		for slot: int in range(3):
			var name_: String = ["left", "down", "right"][slot]
			var step := turn + gap
			_button(who, "puck", name_, _word(moves, name_), turn, Vector2(out.call((slot if left else 2 - slot) * step, turn), floor_ - turn), ring).face = faces[slot] if slot < faces.size() else null
	if "act" in kinds:
		# 혼자면 오른쪽 아래. 둘이면 방향 단추 위(화살표)나 옆(막대)
		var spot := Vector2(far.call(0.0, bell), floor_ - bell)
		if shared and "turn" in kinds:
			spot = Vector2(out.call((reach - bell) * 0.5, bell), floor_ - turn - gap * 1.8 - bell)
		elif shared and "stick" in kinds:
			spot = Vector2(out.call(reach + gap, bell), floor_ - bell)
		_button(who, "bell", "", _word(moves, "act"), bell, spot, ring)
		if "down" in kinds:
			_button(who, "puck", "down", _word(moves, "down"), small, Vector2(far.call((bell - small) * 0.5, small), spot.y - gap * 2.4 - small), ring)
	elif "undo" in kinds:
		_button(who, "puck", "undo", _word(moves, "undo"), turn, Vector2(far.call(0.0, turn), floor_ - turn), ring)


func _button(who: int, thing: String, name_: String, words: String, across: float, at: Vector2, ring: Color) -> Control:
	var made: Control = ThumbButton.new().setup(thing, name_, "", across, ring)
	if not words.is_empty():
		_labels.append([at + Vector2(0.5, 1.0) * across, Say.tight(words), across * 0.155, who, made])
	made.position = at
	var said := "act" if thing == "bell" else name_
	made.pushed.connect(func() -> void: _tell(who, said, true))
	made.freed.connect(func() -> void: _tell(who, said, false))
	add_child(made)
	_parts.append(made)
	return made


## 같은 줄의 이름을 한꺼번에 잰다. 긴 이름은 화면 안으로 옮겨 쓰고 옆 단추에 걸릴 때만 줄인다.
func _lay_names() -> void:
	_letters = []
	for label: Array in _labels:
		if str(label[1]).is_empty():
			continue
		var margin := Touch.side + Touch.mm(0.8)
		var limits := Vector2(margin, size.x - margin)
		var here: Vector2 = label[0]
		for other: Array in _labels:
			var there: Vector2 = other[0]
			if absf(here.y - there.y) > Touch.mm(3.5) or there.x == here.x:
				continue
			var halfway := (here.x + there.x) * 0.5
			if here.x < there.x:
				limits.y = minf(limits.y, halfway - Touch.mm(0.2))
			else:
				limits.x = maxf(limits.x, halfway + Touch.mm(0.2))
		var note := ThumbButton.name_plate(label[1], here, int(label[2]), limits)
		note["who"] = label[3]
		var button: Control = label[4] if label.size() > 4 else null
		note["button"] = button
		if button != null:
			button.name_area = Rect2(note["area"].position - button.position, note["area"].size)
		_letters.append(note)


## 왼쪽 아래에 쪽지를 놓을 때 비켜야 하는 폭
func left_room() -> float:
	var most := 0.0
	for made: Control in _parts:
		if not made.visible:
			continue
		var end: float = made.seat.x + Touch.mm(WalkPad.PAD) * 0.5 if made is WalkPad else made.position.x + made.size.x
		if end < size.x * 0.5:
			most = maxf(most, end)
	for note: Dictionary in _letters:
		var area: Rect2 = note["area"]
		if area.get_center().x < size.x * 0.5:
			most = maxf(most, area.end.x)
	return most


func _draw() -> void:
	for note: Dictionary in _letters:
		ThumbButton.paint_name(self, note)


# ───────────────────────── 설명에 놓는 표시 ─────────────────────────

## 방법을 적은 줄의 글쇠들을 손가락 표시로. 화면에 놓일 단추가 있으면 그 단추를, 없으면 누르기나 끌기를 보인다.
static func marks(id: String, keys: Array, kinds: Array) -> Array:
	if keys.is_empty():
		return []
	var name_: String = NAMES.get(keys[0], "")
	if name_ in ["left", "right", "up", "down"]:
		if "stick" in kinds:
			return ["stick"]
		if "hands" in kinds:
			return []
		if "turn" in kinds or ("down" in kinds and name_ == "down"):
			return keys
		return ["drag" if id in DRAGGED else "tap"]
	if name_ == "act":
		return ["Space"] if "act" in kinds else ["tap"]
	if name_ == "undo":
		return ["undo"]
	return ["drag" if keys[0] == Say.t("마우스") else "tap"]


## 손가락으로 노는 기기에서 보여 줄 방법. 글쇠로 고르던 줄은 빼고, 남은 줄의 글쇠는 표시로 바꾼다.
static func told(id: String, how: Array, kinds: Array) -> Array:
	var out: Array = []
	for entry: Variant in how:
		if entry is not Array:
			out.append(entry)
			continue
		var keys: Array = entry[0]
		var arrows: bool = NAMES.get(keys[0], "") in ["left", "right", "up", "down"]
		if str(entry[1]).is_empty() or (str(keys[0]).is_valid_int() and keys.size() == 1):
			continue
		if arrows and id not in POINTED and "turn" not in kinds and "stick" not in kinds and "down" not in kinds:
			continue
		if arrows and id in ["constellation", "slingshot"]:
			continue
		out.append([marks(id, keys, kinds), entry[1]])
	return out


## 놀이하는 동안 아래에 붙는 한 줄. 단추마다 이름이 적혀 있으면 비운다.
static func guide(id: String, keys: Array, kinds: Array) -> Array:
	if Words.GUIDE.has(id):
		return [[[Words.GUIDE[id][0]], Say.t(Words.GUIDE[id][1])]]
	if not kinds.is_empty():
		return []
	for entry: Array in keys:
		if entry[0] == ["Space"]:
			return [[["tap"], entry[1]]]
	return []


## 화면의 제 쪽 절반 아무 데나 누르면 그 자리의 종을 친 것으로 친다.
class Halves extends Control:
	var named := Callable()
	var whole := -1                     ## 이 자리의 사람이 화면을 다 쓴다. 나눠 쓰면 -1
	var _touching: Dictionary = {}      ## 손가락 → 자리

	func _enter_tree() -> void:
		Ui.full(self)
		Fingers.join(self)

	func _exit_tree() -> void:
		Fingers.part(self)
		for finger: int in _touching.keys():
			finger_up(finger)

	func finger_down(finger: int, at: Vector2) -> bool:
		if at.y < Touch.mm(13.0):              # 위쪽에는 닫기 단추가 있다
			return false
		var who := whole if whole >= 0 else (0 if at.x < size.x * 0.5 else 1)
		if _touching.values().has(who):
			return true
		_touching[finger] = who
		named.call(who, "act", true)
		return true

	func finger_move(_finger: int, _at: Vector2) -> void:
		pass

	func finger_up(finger: int) -> void:
		if _touching.has(finger):
			var who: int = _touching[finger]
			_touching.erase(finger)
			named.call(who, "act", false)
