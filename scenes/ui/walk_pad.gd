extends Control
## 걷는 막대. 왼쪽 아래에 놓인 동그란 잉크판 위의 나무 도장을 밀면 그쪽으로 걷는다.
## 왼쪽 아래 어디를 눌러도 잉크판이 손가락 밑으로 온다. 밀지 않고 톡 누른 것은 땅을 누른 것으로 친다.

signal tapped(at: Vector2)

const Ui := preload("res://src/ui/ui_kit.gd")
const Icons := preload("res://src/ui/icons.gd")
const Touch := preload("res://src/ui/touch.gd")
const Fingers := preload("res://scenes/ui/fingers.gd")
const PAD := 23.0                  ## 잉크판의 지름(mm)
const KNOB := 12.5
const REACH := 8.2                 ## 도장을 끝까지 민 길이(mm)
const DEAD := 0.16
const TAP := 0.26                  ## 이보다 짧게 닿고 움직이지 않았으면 누르기(초)
const ACTIONS: Array = ["u360_left", "u360_right", "u360_forward", "u360_back"]

var sink := Callable()             ## func(push). 있으면 걷는 대신 민 만큼을 여기에 알린다(놀이)
var seat := Vector2.INF            ## 놀이에서 잉크판이 놓이는 자리
var ring := Color.TRANSPARENT      ## 둘이 할 때 자리의 색
var blocked := Callable()          ## func(at) -> bool. 그 자리에 다른 종이가 있는가
var _finger := -1
var _from := Vector2.ZERO
var _at := Vector2.ZERO
var _since := 0.0
var _moved := false
var _push := Vector2.ZERO
var _shown := 0.0


func _ready() -> void:
	Ui.full(self)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _enter_tree() -> void:
	Fingers.join(self)


func _exit_tree() -> void:
	Fingers.part(self)
	_stop()


## 손을 대지 않았을 때 잉크판이 놓인 자리
func home() -> Vector2:
	if seat != Vector2.INF:
		return seat
	return Vector2(Touch.side + Touch.mm(PAD * 0.5 + 4.0), size.y - Touch.mm(PAD * 0.5 + 3.5))


func finger_down(finger: int, at: Vector2) -> bool:
	if sink.is_valid():
		if _finger >= 0 or at.distance_to(seat) > Touch.mm(PAD * 0.72):
			return false
	elif _finger >= 0 or at.x > size.x * 0.34 or at.y < size.y * 0.42:
		return false
	var on_pad := at.distance_to(home()) < Touch.mm(PAD * 0.62)
	if not on_pad and blocked.is_valid() and blocked.call(at):
		return false
	_finger = finger
	_since = Time.get_ticks_msec() * 0.001
	_moved = false
	_at = at
	_from = home() if on_pad else at
	if on_pad:
		_steer()
	return true


func finger_move(finger: int, at: Vector2) -> void:
	if finger != _finger:
		return
	_at = at
	if not _moved and at.distance_to(_from) > Touch.mm(1.6):
		_moved = true
	# 끝까지 민 채 더 멀리 가면 잉크판이 손가락을 따라온다
	var away := _at - _from
	var most := Touch.mm(REACH * 1.5)
	if away.length() > most:
		_from = _at - away.normalized() * most
	_steer()


func finger_up(finger: int) -> void:
	if finger != _finger:
		return
	var tap := not _moved and Time.get_ticks_msec() * 0.001 - _since < TAP and _at.distance_to(home()) > Touch.mm(PAD * 0.62)
	_finger = -1
	_stop()
	if tap:
		tapped.emit(_at)


func _steer() -> void:
	var push := (_at - _from) / Touch.mm(REACH)
	var far := clampf((push.length() - DEAD) / (1.0 - DEAD), 0.0, 1.0)
	_push = push.normalized() * far
	if sink.is_valid():
		sink.call(_push)
		return
	var parts: Array = [maxf(-_push.x, 0.0), maxf(_push.x, 0.0), maxf(-_push.y, 0.0), maxf(_push.y, 0.0)]
	for index: int in range(ACTIONS.size()):
		if parts[index] > 0.0:
			Input.action_press(ACTIONS[index], parts[index])
		elif Input.is_action_pressed(ACTIONS[index]):
			Input.action_release(ACTIONS[index])


func _stop() -> void:
	if sink.is_valid():
		_push = Vector2.ZERO
		sink.call(_push)
	elif _push != Vector2.ZERO:
		for action: String in ACTIONS:
			Input.action_release(action)
	_push = Vector2.ZERO


func _process(delta: float) -> void:
	_shown = move_toward(_shown, 1.0 if _finger >= 0 else 0.0, delta * 6.0)
	queue_redraw()


func _draw() -> void:
	var middle := _from if _finger >= 0 and (_moved or _from == home()) else home()
	var wide := Touch.mm(PAD)
	var see := lerpf(0.78, 1.0, _shown)
	draw_circle(middle + Vector2(0, wide * 0.035), wide * 0.5, Color(Ui.NIGHT, 0.22 * see), true, -1.0, true)
	draw_texture_rect(Icons.thing("inkpad"), Rect2(middle - Vector2.ONE * wide * 0.5, Vector2.ONE * wide), false, Color(1, 1, 1, see * 0.9))
	if ring.a > 0.0:
		draw_arc(middle, wide * 0.5, 0.0, TAU, 72, ring, Touch.mm(0.7), true)
	var icon := Icons.texture("arrow", 48.0, Ui.INK)
	var mark := Touch.mm(3.1)
	for turn: int in range(4):
		var way := Vector2.UP.rotated(turn * PI * 0.5)
		var lean := clampf(_push.dot(way), 0.0, 1.0)
		draw_set_transform(middle + way * wide * 0.355, turn * PI * 0.5, Vector2.ONE)
		draw_texture_rect(icon, Rect2(-Vector2.ONE * mark * 0.5, Vector2.ONE * mark), false, Color(1, 1, 1, lerpf(0.42, 1.0, lean)))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var art := Icons.thing("knob_wood")
	var tall := Touch.mm(KNOB)
	var room := Vector2(tall * art.get_width() / art.get_height(), tall)
	var spot := middle + _push * Touch.mm(REACH) * 0.82
	draw_circle(spot + Vector2(0, tall * 0.10), tall * 0.47, Color(Ui.NIGHT, 0.25), true, -1.0, true)
	draw_texture_rect(art, Rect2(spot - room * 0.5 - Vector2(0, tall * 0.06), room), false)
