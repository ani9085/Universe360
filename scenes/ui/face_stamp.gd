extends Control
## 이웃의 얼굴이 든 살아 있는 우표. 친해질수록 표정이 밝아지고, 친밀도가 오르면 기뻐한다. 모서리에는 소인이 찍힌다.

const Ui := preload("res://src/ui/ui_kit.gd")
const Stamp := preload("res://scenes/ui/stamp.gd")
const Portrait := preload("res://scenes/ui/portrait.gd")

const EDGE := 9.0

var _ink := Ui.AIRBLUE
var _back := Ui.PAPER_SHADE
var _portrait: SubViewportContainer
var _key := ""


func setup(wide: float) -> Control:
	custom_minimum_size = Vector2(wide, round(wide * 1.14))
	size = custom_minimum_size
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait = Portrait.new()
	_portrait.setup("", {"size": Vector2.ZERO})
	_portrait.position = Vector2(EDGE, EDGE)
	_portrait.size = custom_minimum_size - Vector2(EDGE, EDGE) * 2.0
	add_child(_portrait)
	_portrait.stop_motion(15.0)
	var mark := Control.new()
	Ui.full(mark)
	mark.draw.connect(func() -> void: _draw_mark(mark))
	add_child(mark)
	return self


## made: [모형, 모습]. inks: 그 행성 우표의 두 잉크
func show_face(key: String, made: Array, inks: Array) -> void:
	if key == _key:
		return
	_key = key
	_ink = Color(str(inks[0]))
	_back = Color(str(inks[1])).lerp(Ui.STAMP_PAPER, 0.35)
	_portrait.show_figure(made[0], made[1], 12.0)
	_portrait.figure.scale = Vector3.ONE
	_portrait.frame_face(0.76, size.x / size.y)
	queue_redraw()
	get_child(1).queue_redraw()


## 친밀도 단계에 맞는 표정
func feel(level: int) -> void:
	if _portrait.figure == null:
		return
	if level >= 3:
		_portrait.figure.set_mood("open")
	else:
		_portrait.figure.mood_home()


func cheer() -> void:
	if _portrait.figure != null:
		_portrait.figure.cheer(1.8)


func _draw() -> void:
	var points := Stamp._perforated(size)
	draw_colored_polygon(Stamp._shifted(points, Vector2(1.0, 4.0)), Color(Ui.NIGHT, 0.24))
	draw_colored_polygon(points, Ui.STAMP_PAPER)
	draw_rect(Rect2(Vector2(EDGE, EDGE), size - Vector2(EDGE, EDGE) * 2.0), _back)


func _draw_mark(mark: Control) -> void:
	var ink := Color(_ink, 0.72)
	mark.draw_set_transform(Vector2(size.x * 0.86, size.y * 0.90), -0.22, Vector2.ONE)
	mark.draw_arc(Vector2.ZERO, 21.0, 0, TAU, 48, ink, 2.4, true)
	mark.draw_arc(Vector2.ZERO, 15.0, 0, TAU, 48, ink, 1.4, true)
	mark.draw_colored_polygon(Stamp.star_points(Vector2.ZERO, 8.0), ink)
	for line: int in range(3):
		var wave := PackedVector2Array()
		for index: int in range(17):
			var t := index / 16.0
			wave.append(Vector2(-24.0 - 34.0 * t, -8.0 + line * 7.0 + sin(t * TAU * 1.5) * 1.8))
		mark.draw_polyline(wave, ink, 1.8, true)
	mark.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
