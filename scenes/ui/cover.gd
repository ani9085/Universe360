extends Control
## 펼친 종이를 담고 있는 물건. 우표첩은 붉은 가죽 책, 별자리 책은 남색 책, 탐험 수첩은 고무줄 달린 노란 수첩,
## 메뉴는 집배원 가방, 기지는 나무 집게판이다. 아래 단추에 놓인 물건 그림과 같은 색을 쓴다.

const Ui := preload("res://src/ui/ui_kit.gd")
const Icons := preload("res://src/ui/icons.gd")

## 이름: [겉, 두께, 실밥, 모서리 쇠장식, 안쪽 종이 뭉치, 붙는 물건]
const KINDS := {
	"album": [Color("#96322b"), Color("#5f1b17"), Color("#e9b9a0"), true, true, "album"],
	"starbook": [Color("#24467c"), Color("#132a50"), Color("#9dbbe0"), true, true, "constellation"],
	"note": [Color("#dba336"), Color("#8f6215"), Color("#fff0c2"), false, true, "book"],
	"atlas": [Color("#2c6a67"), Color("#17403f"), Color("#a9d3c6"), true, true, "planet"],
	"bag": [Color("#ad6338"), Color("#6b3719"), Color("#f3dcb8"), false, false, "menu"],
	"board": [Color("#cf9a5c"), Color("#8a5729"), Color("#a8713a"), false, false, "base"],
}
const RIM := 24.0
const FOOT := 28.0                ## 아래쪽은 두께만큼 더 나온다
const ART := 92.0

var _kind: Array
var _name := ""
var _art: Control


func setup(kind: String) -> Control:
	_name = kind
	_kind = KINDS[kind]
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)
	return self


## 종이 위 왼쪽 모서리에 얹는 물건 그림. 종이보다 앞에 놓여야 해서 따로 만든다.
func badge() -> Control:
	_art = Control.new()
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.draw.connect(func() -> void:
		_art.draw_set_transform(Vector2(-6, -4), -0.13, Vector2.ONE)
		_art.draw_texture_rect(Icons.thing(_kind[5]), Rect2(Vector2(-ART, -ART) * 0.5, Vector2(ART, ART)), false)
		_art.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	)
	return _art


## paper: 종이의 자리. 물건은 그 둘레로 조금 더 나온다.
func wrap(paper: Rect2) -> void:
	position = paper.position - Vector2(RIM, RIM)
	size = paper.size + Vector2(RIM * 2.0, RIM + FOOT)
	_art.position = paper.position
	if _name == "board":
		_art.position.y += 6.0


func _draw() -> void:
	var fill: Color = _kind[0]
	var deep: Color = _kind[1]
	var thread: Color = _kind[2]
	var style := Ui.raised(fill, deep, 0, 0)
	style.set_corner_radius_all(16 if _name != "board" else 10)
	style.border_width_bottom = 9
	style.shadow_color = Color(Ui.NIGHT, 0.42)
	style.shadow_size = 22
	style.shadow_offset = Vector2(0, 9)
	draw_style_box(style, Rect2(Vector2.ZERO, size))
	var face := Rect2(0, 0, size.x, size.y - 9.0)
	draw_line(Vector2(18, 1.5), Vector2(size.x - 18.0, 1.5), Color(1, 1, 1, 0.30), 3.0, true)
	if _name == "board":
		_draw_board(face, deep)
		return
	# 실밥
	_stitch(face.grow(-9.0), thread)
	if _kind[4]:
		# 겹겹이 쌓인 속지
		for leaf: int in range(3, 0, -1):
			var off := leaf * 2.6
			draw_rect(Rect2(Vector2(RIM + 3.0, RIM + 3.0), size - Vector2(RIM * 2.0 + 3.0 - off, RIM + FOOT + 3.0 - off)), Ui.STAMP_PAPER if leaf % 2 == 0 else Color("#c2d3df"))
	if _kind[3]:
		_draw_corners(face)
	match _name:
		"album", "starbook", "atlas":
			_draw_ribbon(Ui.STAR if _name != "atlas" else Color("#e79a5b"))
		"note":
			# 고무줄
			var x := size.x - RIM - 26.0
			draw_rect(Rect2(x, 0, 13, RIM + 2.0), Color("#3b5f45"))
			draw_rect(Rect2(x, size.y - FOOT - 2.0, 13, FOOT - 5.0), Color("#3b5f45"))
		"bag":
			_draw_buckle()


func _stitch(area: Rect2, thread: Color) -> void:
	var ink := Color(thread, 0.85)
	for side: Array in [[area.position + Vector2(10, 0), Vector2(area.end.x - 10.0, area.position.y)], [Vector2(area.end.x, area.position.y + 10.0), area.end - Vector2(0, 10)],
			[area.end - Vector2(10, 0), Vector2(area.position.x + 10.0, area.end.y)], [Vector2(area.position.x, area.end.y - 10.0), area.position + Vector2(0, 10)]]:
		draw_dashed_line(side[0], side[1], ink, 2.5, 9.0)


func _draw_corners(face: Rect2) -> void:
	for corner: int in range(4):
		var at := Vector2(face.position.x if corner % 3 == 0 else face.end.x, face.position.y if corner < 2 else face.end.y)
		var x := Vector2(1.0 if corner % 3 == 0 else -1.0, 0)
		var y := Vector2(0, 1.0 if corner < 2 else -1.0)
		var metal := PackedVector2Array()
		for step: int in range(6):
			var angle := PI * 0.5 * step / 5.0
			metal.append(at + (x + y) * 14.0 - x * cos(angle) * 14.0 - y * sin(angle) * 14.0)
		metal.append(at + x * 42.0)
		metal.append(at + y * 42.0)
		draw_colored_polygon(metal, Color("#e3b04a"))
		draw_line(at + x * 41.0 + y * 1.0, at + y * 41.0 + x * 1.0, Color("#9c6f1e"), 2.5, true)
		draw_circle(at + (x + y) * 13.0, 3.4, Color("#9c6f1e"), true, -1.0, true)


func _draw_ribbon(ink: Color) -> void:
	var x := size.x * 0.80
	var top := size.y - FOOT
	var low := size.y + 26.0
	draw_colored_polygon(PackedVector2Array([Vector2(x, top), Vector2(x + 26.0, top), Vector2(x + 26.0, low), Vector2(x + 13.0, low - 11.0), Vector2(x, low)]), ink)
	draw_rect(Rect2(x, top, 26, 7), Color(Ui.NIGHT, 0.18))


func _draw_buckle() -> void:
	var middle := size.x * 0.5
	draw_colored_polygon(PackedVector2Array([Vector2(middle - 40.0, 0), Vector2(middle + 40.0, 0), Vector2(middle + 34.0, RIM + 2.0), Vector2(middle - 34.0, RIM + 2.0)]), Color("#6b3719"))
	for ring: Array in [[Vector2(46, 20), Color("#9c6f1e")], [Vector2(42, 16), Color("#e3b04a")], [Vector2(28, 7), Color("#6b3719")]]:
		var wide: Vector2 = ring[0]
		draw_style_box(Ui.box(ring[1], 0, 0, 6), Rect2(Vector2(middle, 12.0) - wide * 0.5, wide))


func _draw_board(face: Rect2, deep: Color) -> void:
	for line: int in range(int(face.size.x / 34.0)):
		var x := 20.0 + line * 34.0
		var grain := PackedVector2Array()
		for step: int in range(25):
			var t := step / 24.0
			grain.append(Vector2(x + sin(t * 7.0 + line * 1.7) * 4.0, 8.0 + (face.size.y - 16.0) * t))
		draw_polyline(grain, Color(deep, 0.20), 2.0, true)
	# 집게
	var middle := size.x * 0.5
	draw_style_box(Ui.raised(Color("#aebbc7"), Color("#66747f"), 0, 0), Rect2(middle - 74.0, 3.0, 148.0, 24.0))
	draw_style_box(Ui.box(Color("#d6dee5"), 0, 0, 4), Rect2(middle - 66.0, 6.0, 132.0, 6.0))
	draw_circle(Vector2(middle, 17.0), 5.0, deep, true, -1.0, true)
