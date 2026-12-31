extends Node
## 손가락 가르기. 걷는 막대나 단추판 위에 놓인 손가락은 그쪽에 맡기고, 나머지 손가락 하나가 마우스 노릇을 한다.
## 엔진이 해 주는 흉내는 첫 손가락만 마우스로 바꿔서, 왼손으로 걷는 동안 오른손으로 아무 단추도 누를 수 없다.
##
## 맡을 것(taker)은 finger_down(번호, 자리) -> bool, finger_move(번호, 자리), finger_up(번호) 를 갖춘 Control 이다.

const Touch := preload("res://src/ui/touch.gd")

signal panned(by: Vector2)         ## 두 손가락을 나란히 끌었다. 둘러보기
signal pinched(times: float)       ## 두 손가락을 벌리거나 오므렸다. 1보다 작으면 벌린 것(다가가기)

const AWAY := Vector2(-9999, -9999) ## 손가락이 하나도 닿지 않았을 때 마우스가 가 있는 자리
const TWICE := 0.35                ## 이 안에 같은 자리를 또 누르면 두 번 누르기(초)

static var _takers: Array = []

var roots := Callable()            ## func() -> Array. 지금 누를 수 있는 단추가 들어 있는 화면들
var _held: Dictionary = {}         ## 손가락 → 맡은 것
var _spots: Dictionary = {}        ## 맡긴 손가락 → [마지막 자리, 맡은 것이 놀이의 어느 자리 것인지(-1 이면 자리가 없다)]
var _free: Dictionary = {}         ## 맡긴 데 없는 손가락 → 자리
var _pointer := -1                 ## 마우스 노릇을 하는 손가락
var _shift := Vector2.ZERO         ## 비켜 누른 손가락을 단추 쪽으로 옮긴 만큼
var _pinching := false
var _last_at := Vector2.INF
var _last_time := -1.0


static func join(taker: Control) -> void:
	_takers.erase(taker)
	_takers.append(taker)


static func part(taker: Control) -> void:
	_takers.erase(taker)


func _ready() -> void:
	Input.emulate_mouse_from_touch = false
	process_mode = Node.PROCESS_MODE_ALWAYS


func _exit_tree() -> void:
	Input.emulate_mouse_from_touch = true


## 전화가 오거나 다른 앱으로 가면 떼는 소식이 오지 않으므로 모두 뗀 것으로 친다.
func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		drop_all()


func drop_all() -> void:
	for finger: int in _held.keys():
		_lift(finger)
	if _pointer >= 0:
		_press(false, _free.get(_pointer, Vector2.ZERO))
	_pointer = -1
	_free = {}
	_pinching = false


func _process(_delta: float) -> void:
	# 놀이가 끝나거나 종이가 펼쳐져 치워진 단추는 누르던 손가락을 놓아 준다
	for finger: int in _held.keys():
		var taker: Variant = _held[finger]
		if not is_instance_valid(taker) or not (taker as Control).is_visible_in_tree():
			var last: Array = _spots[finger]
			_lift(finger)
			_seek(finger, last[0], last[1])


## 놀이의 단추를 새로 놓는 사이에도 손가락은 화면에 닿아 있다. 같은 사람의 단추가 그 자리에 다시 놓였으면 이어서 누른 것으로 친다.
func _seek(finger: int, at: Vector2, who: int) -> void:
	for taker: Variant in _takers if who >= 0 else []:
		if is_instance_valid(taker) and taker.get_meta("who", -1) == who and taker.is_visible_in_tree() and taker.finger_down(finger, at):
			_keep(finger, taker, at)
			return


func _keep(finger: int, taker: Control, at: Vector2) -> void:
	_held[finger] = taker
	_spots[finger] = [at, taker.get_meta("who", -1)]


func _lift(finger: int) -> void:
	var taker: Variant = _held[finger]
	_held.erase(finger)
	_spots.erase(finger)
	if is_instance_valid(taker):
		taker.finger_up(finger)


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5):
		Touch.pad = true
	elif event is InputEventScreenTouch:
		Touch.pad = false
		if event.pressed:
			_down(event.index, event.position)
		else:
			_up(event.index, event.position)
	elif event is InputEventScreenDrag:
		_move(event.index, event.position, event.relative)
	# 엔진의 단추는 손가락도 스스로 알아듣는다. 그대로 흘려보내면 짧게 톡 누른 것이 손가락으로 한 번, 마우스로 또 한 번 눌린다
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		get_viewport().set_input_as_handled()


func _down(finger: int, at: Vector2) -> void:
	for number: int in range(_takers.size() - 1, -1, -1):
		var taker: Variant = _takers[number]
		if is_instance_valid(taker) and taker.is_visible_in_tree() and taker.finger_down(finger, at):
			_keep(finger, taker, at)
			return
	_free[finger] = at
	if _pointer < 0:
		_pointer = finger
		_loosen()
		_shift = _aim(at) - at
		at += _shift
		_slide(at, Vector2.ZERO)
		_press(true, at)
	elif _free.size() == 2:
		_pinching = true


func _move(finger: int, at: Vector2, by: Vector2) -> void:
	if _held.has(finger):
		if is_instance_valid(_held[finger]):
			_spots[finger][0] = at
			_held[finger].finger_move(finger, at)
			_pass_on(finger, at)
		return
	if not _free.has(finger):
		return
	var before := _gap()
	_free[finger] = at
	if _pinching:
		if before > 20.0 and _gap() > 20.0:
			pinched.emit(clampf(before / _gap(), 0.7, 1.4))
		panned.emit(by / _free.size())
	elif finger == _pointer:
		_slide(at + _shift, by)


## 왼쪽 화살표를 누른 엄지가 그대로 미끄러져 오른쪽 화살표로 가면 그 단추를 누른 것으로 친다.
func _pass_on(finger: int, at: Vector2) -> void:
	if not _held[finger].has_method("has") or _held[finger].has(finger):
		return
	for taker: Variant in _takers:
		if is_instance_valid(taker) and taker.has_method("has") and taker.is_visible_in_tree() and taker.finger_down(finger, at):
			_keep(finger, taker, at)
			return


func _up(finger: int, at: Vector2) -> void:
	if _held.has(finger):
		_lift(finger)
		return
	_free.erase(finger)
	if finger == _pointer:
		_press(false, at + _shift)
		_pointer = -1
	if _free.is_empty():
		_pinching = false


## 손끝은 뭉툭하다. 작은 단추를 살짝 비켜 눌렀으면 그 단추를 누른 것으로 친다.
func _aim(at: Vector2) -> Vector2:
	var best := Touch.mm(2.6)
	var out := at
	for root: Control in (roots.call() if roots.is_valid() else []):
		if not is_instance_valid(root) or not root.is_visible_in_tree():
			continue
		for button: BaseButton in root.find_children("*", "BaseButton", true, false):
			if button.disabled or button.mouse_filter == Control.MOUSE_FILTER_IGNORE or not button.is_visible_in_tree():
				continue
			var here := button.get_global_transform().affine_inverse() * at
			var near := here.clamp(Vector2.ONE * 2.0, (button.size - Vector2.ONE * 2.0).max(Vector2.ONE * 2.0))
			if Rect2(Vector2.ZERO, button.size).has_point(here):
				return at
			var there := button.get_global_transform() * near
			if there.distance_to(at) < best and _in_sight(button, there):
				best = there.distance_to(at)
				out = there
	return out


## 굴리는 칸 밖으로 밀려나 보이지 않는 단추는 세지 않는다
func _in_sight(button: Control, at: Vector2) -> bool:
	var above := button.get_parent()
	while above is Control:
		if above is ScrollContainer and not (above as Control).get_global_rect().has_point(at):
			return false
		above = above.get_parent()
	return true


## 굴리는 칸 안의 단추에서 시작해 끌어도 칸이 굴러가게, 누른 소식을 칸까지 올려 보내게 한다.
func _loosen() -> void:
	for root: Control in (roots.call() if roots.is_valid() else []):
		if not is_instance_valid(root):
			continue
		for scroll: ScrollContainer in root.find_children("*", "ScrollContainer", true, false):
			for thing: Control in scroll.find_children("*", "Control", true, false):
				if thing.mouse_filter == Control.MOUSE_FILTER_STOP and not (thing is Range or thing is LineEdit):
					thing.mouse_filter = Control.MOUSE_FILTER_PASS


func _gap() -> float:
	var spots: Array = _free.values()
	return (spots[0] as Vector2).distance_to(spots[1]) if spots.size() >= 2 else 0.0


# ───────────────────────── 마우스 노릇 ─────────────────────────

func _press(down: bool, at: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0 as MouseButtonMask
	if down:
		var now := Time.get_ticks_msec() * 0.001
		event.double_click = now - _last_time < TWICE and at.distance_to(_last_at) < 40.0
		_last_time = now
		_last_at = at
	_send(event, at)
	if not down:
		_leave.call_deferred()


func _slide(at: Vector2, by: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.relative = get_viewport().get_final_transform().basis_xform(by)
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if _pointer >= 0 and by != Vector2.ZERO else 0 as MouseButtonMask
	_send(event, at)


func _send(event: InputEventMouse, at: Vector2) -> void:
	event.device = InputEvent.DEVICE_ID_EMULATION
	event.position = get_viewport().get_final_transform() * at
	event.global_position = event.position
	Input.parse_input_event(event)


## 손가락을 뗀 자리에는 아무것도 없다. 그대로 두면 마지막에 누른 단추가 마우스를 올린 모양으로 남는다.
## 창에서 나갔다는 알림(VP_MOUSE_EXIT)으로는 걷히지 않는다(Godot 4.7.2 에서 봄). 화면 밖으로 옮겼다고 알린다.
func _leave() -> void:
	if _pointer < 0 and is_inside_tree():
		_slide(AWAY, Vector2.ZERO)
