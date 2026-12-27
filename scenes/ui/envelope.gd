extends PanelContainer
## 지금 전할 편지. 항공 봉투 한 장이라 둘레에 줄무늬가 있고, 오른쪽 위에 우표가 붙는다.

const Ui := preload("res://src/ui/ui_kit.gd")
const Stamp := preload("res://scenes/ui/stamp.gd")
const RIM := 9.0
const STEP := 30.0
const STAMP := Vector2(62, 70)

var _planet: Texture2D = load("res://assets/things/planet.png")


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var room := StyleBoxEmpty.new()
	room.content_margin_left = 28
	room.content_margin_right = 28
	room.content_margin_top = 22
	room.content_margin_bottom = 24
	add_theme_stylebox_override("panel", room)
	resized.connect(queue_redraw)


func _draw() -> void:
	draw_style_box(Ui.paper_style("stamp_paper"), Rect2(Vector2.ZERO, size))
	# 봉투 뚜껑의 접힌 자국
	var tip := Vector2(size.x * 0.5, minf(size.y * 0.52, 84.0))
	for side: float in [RIM, size.x - RIM]:
		draw_line(Vector2(side, RIM), tip, Color(Ui.PAPER_EDGE, 0.42), 2.0, true)
	# 둘레를 도는 빨강·파랑 빗금
	_stripes(Rect2(0, 0, size.x, RIM), true)
	_stripes(Rect2(0, size.y - RIM, size.x, RIM), true)
	_stripes(Rect2(0, 0, RIM, size.y), false)
	_stripes(Rect2(size.x - RIM, 0, RIM, size.y), false)
	# 우표
	var at := Vector2(size.x - 26.0 - STAMP.x, 22.0)
	var points := Stamp._perforated(STAMP)
	draw_set_transform(at, 0.05, Vector2.ONE)
	draw_colored_polygon(Stamp._shifted(points, Vector2(0, 2.5)), Color(Ui.NIGHT, 0.22))
	draw_colored_polygon(points, Ui.STAMP_PAPER)
	draw_rect(Rect2(Vector2(6, 6), STAMP - Vector2(12, 12)), Color("#33568c"))
	draw_texture_rect(_planet, Rect2(Vector2(5, 9), Vector2(52, 52)), false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _stripes(area: Rect2, flat: bool) -> void:
	var long := area.size.x if flat else area.size.y
	var x := -RIM
	var turn := 0
	while x < long:
		var a := clampf(x + RIM, 0.0, long)
		var b := clampf(x + RIM + STEP * 0.5, 0.0, long)
		var c := clampf(x + STEP * 0.5, 0.0, long)
		var d := clampf(x, 0.0, long)
		if b - a > 0.5 or c - d > 0.5:
			var points := PackedVector2Array([Vector2(a, 0), Vector2(b, 0), Vector2(c, RIM), Vector2(d, RIM)])
			if not flat:
				for index: int in range(4):
					points[index] = Vector2(points[index].y, points[index].x)
			for index: int in range(4):
				points[index] += area.position
			draw_primitive(points, PackedColorArray([Ui.POSTBOX if turn % 2 == 0 else Ui.AIRBLUE]), PackedVector2Array())
		x += STEP
		turn += 1
