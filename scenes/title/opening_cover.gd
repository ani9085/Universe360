extends Control
## 오프닝의 마지막 장면: 화면 가득하던 우주가 뒤로 물러나 봉투에 붙은 우표 한 장이 된다.
## 봉투에 적힌 이름은 첫 화면의 제목과 같은 자리, 같은 크기라서 그대로 첫 화면으로 이어진다.

const Say := preload("res://src/core/say.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Touch := preload("res://src/ui/touch.gd")
const LandingPad := preload("res://scenes/surface/landing_pad.gd")
const STRIPE := 26.0             ## 봉투 가장자리 줄무늬의 폭
const SHAPE := 1.30              ## 우표의 가로:세로
const MARK_WIDE := 330.0         ## 소인의 지름(화면 점)

var _outer := Rect2()            ## 우표(톱니까지)
var _hole := Rect2()             ## 우표의 그림 자리
var _zoom := 1.0
var _most := 1.0
var _name: Label
var _to: Label
var _mark: Control
var _shown := 0.0


func setup() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name = preload("res://scenes/title/title_view.gd").name_sign(_room().y)
	add_child(_name)
	_to = Ui.letter(Say.t("온 우주의 이웃에게"), 0.0, 44, Ui.INK)
	_to.autowrap_mode = TextServer.AUTOWRAP_OFF
	add_child(_to)
	_mark = Control.new()
	_mark.size = Vector2.ONE * LandingPad.PIXELS
	_mark.pivot_offset_ratio = Vector2.ONE * 0.5
	_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mark.modulate = Color(Ui.INK, 0.0)
	_mark.draw.connect(func() -> void:
		LandingPad.draw_mark(_mark, "Dear Universe")
		for line: int in range(5):             # 소인 옆의 물결
			var wave := PackedVector2Array()
			for step: int in range(41):
				wave.append(Vector2(1024.0 + step * 17.0, 330.0 + line * 92.0 + sin(step * 0.62) * 22.0))
			_mark.draw_polyline(wave, Color.WHITE, 15.0, true)
	)
	add_child(_mark)
	fit()


func _room() -> Vector2:
	return get_viewport().get_visible_rect().size


## 화면 크기에 맞춰 우표와 이름의 자리를 정한다.
func fit() -> void:
	var room := _room()
	size = room
	var right := room.x - 104.0 - Touch.side
	var wide := minf(right - room.x * 0.505, room.y * 0.70 * SHAPE)
	_outer = Rect2(Vector2(right - wide, room.y * 0.45 - wide / SHAPE * 0.5), Vector2(wide, wide / SHAPE))
	_hole = _outer.grow(-wide * 0.042)
	_most = maxf(room.x / _hole.size.x, room.y / _hole.size.y) * 1.04
	_name.position = preload("res://scenes/title/title_view.gd").sign_spot(room.y)
	_to.position = Vector2(_name.position.x + 6.0, _name.position.y + _name.get_combined_minimum_size().y + 46.0)
	var low := room.y - STRIPE - 22.0 - MARK_WIDE * 0.5
	_mark.position = Vector2(_outer.position.x - 84.0, minf(_outer.end.y + 34.0, low)) - _mark.size * 0.5
	queue_redraw()
	show_at(_shown, 1.0 if _mark.modulate.a > 0.0 else 0.0, false)


## share: 0 우주가 화면 가득, 1 우표 한 장. mark: 소인을 찍는 정도
func show_at(share: float, mark: float, still: bool) -> void:
	if still:
		share = 1.0 if share > 0.0 else 0.0
	_shown = share
	visible = share > 0.0
	_zoom = pow(_most, 1.0 - share)
	var room := _room()
	var middle := _hole.get_center()
	var goal := (room * 0.5).lerp(middle, (1.0 / _zoom - 1.0 / _most) / (1.0 - 1.0 / _most))
	scale = Vector2.ONE * _zoom
	position = goal - middle * _zoom
	_mark.modulate.a = 0.86 * mark
	_mark.scale = Vector2.ONE * MARK_WIDE / LandingPad.PIXELS * (1.0 if still else lerpf(1.5, 1.0, mark * mark))
	_mark.rotation = deg_to_rad(-11.0)


## 지금 화면에서 우주가 보이는 네모
func hole() -> Rect2:
	return Rect2(position + _hole.position * _zoom, _hole.size * _zoom) if visible else Rect2(Vector2.ZERO, _room())


func _draw() -> void:
	var room := Rect2(Vector2.ZERO, size)
	_frame(room.grow(40.0), _outer, Ui.PAPER)
	_stripes(room)
	# 우표가 봉투 위에 붙은 티: 아래와 오른쪽의 옅은 그늘
	draw_rect(Rect2(_outer.position + Vector2(4, _outer.size.y), Vector2(_outer.size.x, 4)), Color(Ui.NIGHT, 0.16))
	draw_rect(Rect2(_outer.position + Vector2(_outer.size.x, 4), Vector2(4, _outer.size.y - 4)), Color(Ui.NIGHT, 0.16))
	_frame(_outer, _hole, Ui.STAMP_PAPER)
	_teeth()
	# 주소를 적는 줄
	var left := _to.position.x - 6.0
	var wide := maxf(560.0, _to.get_combined_minimum_size().x + 40.0)
	for line: int in range(2):
		var y := _to.position.y + 62.0 + line * 74.0
		draw_line(Vector2(left, y), Vector2(left + wide, y), Ui.PAPER_EDGE, 2.0, true)


## 큰 네모에서 작은 네모를 뺀 나머지
func _frame(big: Rect2, small: Rect2, ink: Color) -> void:
	draw_rect(Rect2(big.position, Vector2(big.size.x, small.position.y - big.position.y)), ink)
	draw_rect(Rect2(Vector2(big.position.x, small.end.y), Vector2(big.size.x, big.end.y - small.end.y)), ink)
	draw_rect(Rect2(Vector2(big.position.x, small.position.y), Vector2(small.position.x - big.position.x, small.size.y)), ink)
	draw_rect(Rect2(Vector2(small.end.x, small.position.y), Vector2(big.end.x - small.end.x, small.size.y)), ink)


## 우표 가장자리의 톱니: 봉투 빛깔의 반달이 하얀 테를 베어 문다.
func _teeth() -> void:
	const GAP := 27.0
	for side: Array in [[_outer.position, Vector2(_outer.end.x, _outer.position.y)], [Vector2(_outer.end.x, _outer.position.y), _outer.end],
			[_outer.end, Vector2(_outer.position.x, _outer.end.y)], [Vector2(_outer.position.x, _outer.end.y), _outer.position]]:
		var from: Vector2 = side[0]
		var to: Vector2 = side[1]
		var many := maxi(int(round(from.distance_to(to) / GAP)), 4)
		for number: int in range(many):
			draw_circle(from.lerp(to, (number + 0.5) / many), GAP * 0.27, Ui.PAPER, true, -1.0, true)


## 항공 봉투의 줄무늬 테두리
func _stripes(room: Rect2) -> void:
	const STEP := 78.0
	for low: bool in [false, true]:
		var y := room.end.y - STRIPE if low else room.position.y
		draw_rect(Rect2(room.position.x, y, room.size.x, STRIPE), Ui.STAMP_PAPER)
		var number := 0
		var x := room.position.x - STRIPE
		while x < room.end.x:
			var points := PackedVector2Array([Vector2(x + STRIPE, y), Vector2(x + STRIPE + STEP * 0.5, y), Vector2(x + STEP * 0.5, y + STRIPE), Vector2(x, y + STRIPE)])
			draw_colored_polygon(points, Ui.POSTBOX if number % 2 == 0 else Ui.AIRBLUE)
			x += STEP
			number += 1
