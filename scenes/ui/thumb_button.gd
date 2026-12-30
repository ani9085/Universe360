extends Control
## 엄지로 누르는 물건 단추. 접수대의 놋쇠 종이나 화살표가 새겨진 동그란 나무 도장이고, 밑에 이름이 붙는다.
## 여러 손가락이 동시에 눌러도 되고, 누른 채 미끄러져 나가면 뗀 것으로 친다(손가락 가르개 scenes/ui/fingers.gd 가 맡긴다).

signal pushed
signal freed

const Ui := preload("res://src/ui/ui_kit.gd")
const Icons := preload("res://src/ui/icons.gd")
const Say := preload("res://src/core/say.gd")
const Fingers := preload("res://scenes/ui/fingers.gd")
const Touch := preload("res://src/ui/touch.gd")
const TURNS := {"up": 0.0, "right": PI * 0.5, "down": PI, "left": -PI * 0.5}

var words := "":
	set(value):
		words = Say.tight(value)
		name_area = Rect2()
		queue_redraw()
var lit := false:                  ## 지금 눌러야 하는 단추. 둘레가 빨갛게 빛난다
	set(value):
		if lit != value:
			lit = value
			queue_redraw()

var _art: Texture2D
var face: Texture2D                ## 화살표 대신 붙이는 그림(가위, 바위, 보)
var _sign := ""
var _ring := Color.TRANSPARENT
var _across := 160.0
var _touching: Dictionary = {}
var _down := 0.0
var name_area := Rect2()      ## 실제로 그린 이름표. 둥근 단추 밖이라도 누를 수 있다.


## thing: bell | puck | dance …, sign_: up | down | left | right | undo | "" , ring: 자리마다 다른 색
func setup(thing: String, sign_: String, name_: String, across: float, ring: Color = Color.TRANSPARENT) -> Control:
	_art = Icons.thing(thing)
	_sign = sign_
	_ring = ring
	_across = across
	words = name_
	custom_minimum_size = Vector2(across, across)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return self


func resize(across: float) -> void:
	_across = across
	custom_minimum_size = Vector2(across, across)
	size = custom_minimum_size
	queue_redraw()


func swap(thing: String, sign_: String, name_: String) -> void:
	_art = Icons.thing(thing)
	_sign = sign_
	words = name_


func _enter_tree() -> void:
	Fingers.join(self)


func _exit_tree() -> void:
	Fingers.part(self)
	_let_go()


func has(finger: int) -> bool:
	return _touching.has(finger)


func held() -> bool:
	return not _touching.is_empty()


## 손끝은 뭉툭하므로 그림보다 조금 넓게 받는다
func _covers(at: Vector2, more: float) -> bool:
	var local := get_global_transform().affine_inverse() * at
	return name_area.has_point(local) or local.distance_to(Vector2(_across, _across) * 0.5) < _across * more


func finger_down(finger: int, at: Vector2) -> bool:
	if modulate.a < 0.3 or not _covers(at, 0.62):
		return false
	_touching[finger] = true
	if _touching.size() == 1:
		pushed.emit()
		queue_redraw()
	return true


func finger_move(finger: int, at: Vector2) -> void:
	if _touching.has(finger) and not _covers(at, 0.95):
		finger_up(finger)


func finger_up(finger: int) -> void:
	if _touching.erase(finger) and _touching.is_empty():
		freed.emit()
		queue_redraw()


func _let_go() -> void:
	if not _touching.is_empty():
		_touching = {}
		freed.emit()


func _process(delta: float) -> void:
	var goal := 1.0 if held() else 0.0
	if absf(goal - _down) > 0.01:
		_down = move_toward(_down, goal, delta * 14.0)
		queue_redraw()
	elif lit:
		queue_redraw()


## 자리의 좌우 한계 안에 글자와 테두리를 함께 넣는다. 놀이판과 마을의 단추가 같이 쓴다.
static func name_plate(text_: String, anchor: Vector2, large: int, limits: Vector2) -> Dictionary:
	var font := Ui.font("bold")
	var high := maxi(1, Ui.fitted(text_, "bold", large, limits.y - limits.x - large * 0.5 - 2.0))
	var stroke := high * 0.25
	var wide := font.get_string_size(text_, HORIZONTAL_ALIGNMENT_LEFT, -1, high).x
	var at := anchor + Vector2(0, high * 0.92)
	at.x = clampf(at.x - wide * 0.5, limits.x + stroke, limits.y - stroke - wide)
	var area := Rect2(at - Vector2(0, font.get_ascent(high)), Vector2(wide, font.get_height(high))).grow(stroke)
	return {"words": text_, "high": high, "area": area, "at": at}


static func paint_name(canvas: Control, note: Dictionary) -> void:
	var font := Ui.font("bold")
	var high: int = note["high"]
	canvas.draw_string_outline(font, note["at"], note["words"], HORIZONTAL_ALIGNMENT_LEFT, -1, high, int(high * 0.5), Ui.INK)
	canvas.draw_string(font, note["at"], note["words"], HORIZONTAL_ALIGNMENT_LEFT, -1, high, Ui.PAPER)


func _draw() -> void:
	var middle := Vector2(_across, _across) * 0.5
	draw_set_transform(middle + Vector2(0, _across * 0.40), 0.0, Vector2(1.0, 0.24))
	draw_circle(Vector2.ZERO, _across * 0.42, Color(Ui.NIGHT, 0.28), true, -1.0, true)
	if _ring.a > 0.0 or lit:
		draw_set_transform(middle, 0.0, Vector2.ONE)
		var beat := 0.0 if Ui.Settings.value("calm") else 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008)
		draw_arc(Vector2.ZERO, _across * (0.52 + (0.03 * beat if lit else 0.0)), 0.0, TAU, 64, Ui.POSTBOX if lit else _ring, _across * 0.045, true)
	var small := 1.0 - 0.07 * _down
	draw_set_transform(middle + Vector2(0, _across * 0.035 * _down), 0.0, Vector2.ONE * small)
	draw_texture_rect(_art, Rect2(-middle, middle * 2.0), false, Color.WHITE.darkened(0.12 * _down))
	if face != null:
		var wide_ := _across * 0.66
		draw_set_transform(middle + Vector2(0, _across * (0.035 * _down - 0.05)), 0.0, Vector2.ONE * small)
		draw_texture_rect(face, Rect2(-Vector2.ONE * wide_ * 0.5, Vector2.ONE * wide_), false)
	elif not _sign.is_empty():
		var big := _across * 0.40
		draw_set_transform(middle + Vector2(0, _across * (0.035 * _down - 0.035)), TURNS.get(_sign, 0.0), Vector2.ONE * small)
		draw_texture_rect(Icons.texture("arrow" if TURNS.has(_sign) else _sign, 48.0, Ui.AIRBLUE), Rect2(-Vector2.ONE * big * 0.5, Vector2.ONE * big), false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if not words.is_empty():
		var margin := Touch.side + Touch.mm(0.8)
		var limits := Vector2(margin, get_viewport_rect().size.x - margin) - Vector2.ONE * global_position.x
		var note := name_plate(words, Vector2(middle.x, _across), int(_across * 0.155), limits)
		name_area = note["area"]
		paint_name(self, note)
