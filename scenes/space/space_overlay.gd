extends Control
## 3D 우주 지도 위에 겹쳐 그리는 2D 표식: 선택 고리, 목적지 조준선, 우주선 표식, 항로 점선.

const Ui := preload("res://src/ui/ui_kit.gd")

var selection: Dictionary = {}     # {position, radius}
var destination: Dictionary = {}   # {position, radius}
var ship: Dictionary = {}          # {position, show_marker, label}
var route: PackedVector2Array = PackedVector2Array()
var _time := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	if route.size() >= 2:
		for index: int in range(route.size() - 1):
			if index % 2 == 0:
				draw_line(route[index], route[index + 1], Color(1.0, 0.81, 0.44, 0.8), 2.0, true)
	if not selection.is_empty():
		var radius: float = maxf(float(selection["radius"]) + 9.0, 20.0)
		var center: Vector2 = selection["position"]
		draw_arc(center, radius, 0.0, TAU, 72, Color(0.37, 0.83, 1.0, 0.9), 2.0, true)
		for corner: int in range(4):
			var angle := corner * PI * 0.5 + PI * 0.25 + _time * 0.35
			var direction := Vector2(cos(angle), sin(angle))
			draw_line(center + direction * (radius + 4.0), center + direction * (radius + 13.0), Color(0.37, 0.83, 1.0, 0.9), 2.5, true)
	if not destination.is_empty():
		var size: float = maxf(float(destination["radius"]) + 16.0, 28.0) + sin(_time * 3.0) * 2.0
		var at: Vector2 = destination["position"]
		draw_arc(at, size, 0.0, TAU, 72, Color(1.0, 0.81, 0.44, 0.95), 2.0, true)
		for corner: int in range(4):
			var direction := Vector2.RIGHT.rotated(corner * PI * 0.5)
			draw_line(at + direction * (size - 7.0), at + direction * (size + 9.0), Color(1.0, 0.81, 0.44, 0.95), 2.5, true)
	if not ship.is_empty() and ship.get("show_marker", false):
		var at: Vector2 = ship["position"]
		var points := PackedVector2Array([at + Vector2(0, -15), at + Vector2(9, 0), at + Vector2(0, 15), at + Vector2(-9, 0)])
		draw_colored_polygon(points, Color(0.2, 0.9, 0.6, 0.25))
		points.append(points[0])
		draw_polyline(points, Color(0.3, 1.0, 0.7, 0.95), 2.0, true)
		draw_string(Ui.font(), at + Vector2(14, 6), str(ship.get("label", "우주선")), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(0.5, 1.0, 0.8))
