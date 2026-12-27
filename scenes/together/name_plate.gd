extends Control
## 가슴에 다는 이름표. 집배원 옷핀이 달린 흰 표에 이름을 적는다. 긴 이름은 글자를 줄여 한 줄에 담는다.

const Ui := preload("res://src/ui/ui_kit.gd")
const Say := preload("res://src/core/say.gd")
const PIN := 9.0                        ## 표 위로 올라온 옷핀의 높이

var _words := ""
var _ink := Ui.AIRBLUE
var _size := 26
var _most := 300.0


## most: 이보다 넓어지지 않는다
func setup(words: String, most: float, size_: int = 26, ink: Color = Ui.AIRBLUE) -> Control:
	_most = most
	_size = size_
	_ink = ink
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	write(words)
	return self


func write(words: String) -> void:
	_words = Say.tight(words)
	var side := _size * 0.75
	var high := Ui.fitted(_words, "title", _size, _most - side * 2.0)
	var wide := Ui.font("title").get_string_size(_words, HORIZONTAL_ALIGNMENT_LEFT, -1, high).x
	custom_minimum_size = Vector2(minf(wide + side * 2.0, _most), _size * 1.62 + PIN)
	queue_redraw()


func _draw() -> void:
	var plate := Rect2(0, PIN, size.x, size.y - PIN)
	var middle := size.x * 0.5
	draw_arc(Vector2(middle, PIN + 1.0), 7.0, PI, TAU, 12, Ui.INK, 2.5, true)
	draw_style_box(Ui.box(Color(Ui.NIGHT, 0.16), 0, 0, 7), Rect2(plate.position + Vector2(0, 3), plate.size))
	var face := Ui.box(Ui.STAMP_PAPER, 0, 0, 7)
	face.set_border_width_all(2)
	face.border_width_top = 6
	face.border_color = _ink
	draw_style_box(face, plate)
	var font := Ui.font("title")
	var high := Ui.fitted(_words, "title", _size, size.x - _size * 1.5)
	var wide := font.get_string_size(_words, HORIZONTAL_ALIGNMENT_LEFT, -1, high).x
	draw_string(font, Vector2((size.x - wide) * 0.5, plate.position.y + 2.0 + plate.size.y * 0.5 + (font.get_ascent(high) - font.get_descent(high)) * 0.5), _words, HORIZONTAL_ALIGNMENT_LEFT, -1, high, Ui.INK)
