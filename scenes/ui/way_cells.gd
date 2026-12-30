extends Control
## 목표까지 모은 만큼을 채워 가는 우표 칸. 엽서의 뒷면과 땅 위의 목표 쪽지가 함께 쓴다.
## 찬 칸은 별이 찍힌 파란 우표, 빈 칸은 점선 자리다. 모양이 달라 색을 가려 보지 못해도 읽힌다.

const Ui := preload("res://src/ui/ui_kit.gd")
const Stamp := preload("res://scenes/ui/stamp.gd")

var _full := 0
var _all := 10
var _cell := Vector2(48, 56)
var _gap := 6.0


func setup(all: int, cell: Vector2, gap: float = 6.0) -> Control:
	_all = all
	_cell = cell
	_gap = gap
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(cell.x * all + gap * (all - 1), cell.y)
	return self


func fill(count: int) -> void:
	if _full != count:
		_full = count
		queue_redraw()


func _draw() -> void:
	for index: int in range(_all):
		cell(self, Rect2(Vector2(index * (_cell.x + _gap), 0), _cell), index < _full)


static func cell(on: Control, area: Rect2, full: bool) -> void:
	if not full:
		var corners := [area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y)]
		for side: int in range(4):
			on.draw_dashed_line(corners[side], corners[(side + 1) % 4], Ui.INK_SOFT, 2.0, area.size.x * 0.13)
		return
	var edge := Stamp._shifted(Stamp._perforated(area.size), area.position)
	on.draw_colored_polygon(edge, Ui.STAMP_PAPER)
	edge.append(edge[0])
	on.draw_polyline(edge, Ui.AIRBLUE, 1.5, true)
	on.draw_rect(area.grow(-area.size.x * 0.13), Ui.AIRBLUE)
	on.draw_colored_polygon(Stamp.star_points(area.get_center(), area.size.x * 0.26), Ui.STAR)
