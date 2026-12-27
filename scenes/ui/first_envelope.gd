extends Control
## 첫 편지의 봉투. 일곱 살 서윤이 크레파스로 할머니와 저, 그리고 보름달을 그려 놓았다.
## 크레파스 느낌은 같은 선을 조금씩 어긋나게 겹쳐 그어서 낸다. 늘 같은 자리에 같은 떨림이 나온다.

const Say := preload("res://src/core/say.gd")
const Ui := preload("res://src/ui/ui_kit.gd")

const WIDE := Vector2(348, 216)
const RIM := 8.0
const STEP := 26.0

const MOON := Color("#f2c33c")
const HAIR := Color("#8d96a3")
const SKIN := Color("#eab58d")
const DRESS := Color("#8a5fb0")
const KID := Color("#d9534a")
const BLACK := Color("#3b3230")
const GRASS := Color("#5c9a55")


## 봉투와 그 옆의 글: 제목, 보낸 이, 받는 이. post 는 첫 편지, wide 는 이 줄 전체의 폭
static func beside(post: Dictionary, place_name: String, wide: float) -> Control:
	var line := Ui.row(28)
	line.add_child(new())
	var words := Ui.column(6)
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var room := wide - WIDE.x - 42.0
	var title := Ui.para(post["title"], room, Ui.HEAD)
	title.add_theme_font_override("font", Ui.font("bold"))
	words.add_child(title)
	words.add_child(Ui.para(Say.t("%s 보냄") % post["from"], room, Ui.SMALL, Ui.INK_SOFT))
	words.add_child(Ui.para(Say.t("받는 이는 %s에 사는 %s예요.") % [Say.named(place_name), post["to_name"]], room, Ui.SMALL, Ui.INK_SOFT))
	line.add_child(words)
	return line


func _init() -> void:
	custom_minimum_size = WIDE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _draw() -> void:
	draw_set_transform(Vector2(6, 10), -0.028, Vector2.ONE)
	var card := WIDE - Vector2(12, 16)
	draw_rect(Rect2(Vector2(2, 4), card), Color(Ui.NIGHT, 0.20))
	draw_rect(Rect2(Vector2.ZERO, card), Ui.STAMP_PAPER)
	var turn := 0
	var x := 0.0
	while x < card.x:
		var tint: Color = [Ui.POSTBOX, Ui.AIRBLUE][turn % 2]
		for high: float in [0.0, card.y - RIM]:
			draw_colored_polygon(PackedVector2Array([Vector2(x + 5.0, high), Vector2(minf(x + 17.0, card.x), high), Vector2(minf(x + 12.0, card.x), high + RIM), Vector2(x, high + RIM)]), tint)
		x += STEP
		turn += 1

	# 보름달: 동그랗게 빗금을 채우고 테두리를 두 번 두른다. 안에는 방아 찧는 토끼
	var moon := Vector2(238, 74)
	for step: int in range(-7, 8):
		var y := step * 5.6
		var half := sqrt(maxf(42.0 * 42.0 - y * y, 0.0)) - 2.0
		_crayon([moon + Vector2(-half, y + 3.0), moon + Vector2(half, y - 3.0)], Color(MOON, 0.75), 4.4, step)
	_ring(moon, 43.0, MOON.darkened(0.12), 3.4)
	var fur := Color(MOON.darkened(0.42), 0.9)
	_ring(moon + Vector2(-8, 3), 7.0, fur, 2.6)
	_ring(moon + Vector2(-9, 17), 10.0, fur, 2.6)
	_crayon([moon + Vector2(-12, -3), moon + Vector2(-16, -19)], fur, 3.4, 3)
	_crayon([moon + Vector2(-6, -4), moon + Vector2(-5, -20)], fur, 3.4, 4)
	_crayon([moon + Vector2(0, 12), moon + Vector2(16, 2)], fur, 3.0, 5)
	_crayon([moon + Vector2(9, 16), moon + Vector2(11, 26), moon + Vector2(22, 26), moon + Vector2(24, 16)], fur, 3.0, 6)

	# 풀밭
	_crayon([Vector2(18, 178), Vector2(70, 174), Vector2(130, 177), Vector2(196, 175)], GRASS, 4.0, 7)
	for index: int in range(9):
		var at := Vector2(26 + index * 19, 177)
		_crayon([at, at + Vector2(-3 + index % 3 * 3, -9)], GRASS, 2.8, index)

	# 할머니: 쪽 찐 머리, 동그란 안경, 보라색 옷
	var gran := Vector2(76, 74)
	for step: int in range(6):
		_crayon([gran + Vector2(-13 - step * 2.6, 36 + step * 10.0), gran + Vector2(13 + step * 2.6, 33 + step * 10.0)], Color(DRESS, 0.8), 6.0, step)
	_crayon([gran + Vector2(-12, 24), gran + Vector2(-30, 94), gran + Vector2(30, 94), gran + Vector2(12, 24)], DRESS, 3.4, 8)
	draw_circle(gran, 21.0, SKIN)
	_ring(gran, 22.0, BLACK, 2.4)
	for step: int in range(7):
		var from := Vector2.from_angle(PI + step * PI / 6.0)
		_crayon([gran + from * 20.0, gran + from * 27.0 + Vector2(2, 0)], HAIR, 6.0, step)
	_ring(gran + Vector2(3, -33), 8.0, HAIR, 5.0)
	for side: float in [-1.0, 1.0]:
		_ring(gran + Vector2(side * 8.5, -1), 6.4, BLACK, 2.0)
		draw_circle(gran + Vector2(side * 8.5, 0), 1.9, BLACK)
	_smile(gran + Vector2(0, 7), 7.0)
	for side: float in [-1.0, 1.0]:
		_crayon([gran + Vector2(side * 9, 94), gran + Vector2(side * 10, 103)], BLACK, 3.0, 9)

	# 서윤: 양 갈래 머리, 빨간 치마. 할머니 손을 잡고 달을 가리킨다
	var kid := Vector2(140, 116)
	for step: int in range(4):
		_crayon([kid + Vector2(-9 - step * 2.4, 22 + step * 8.0), kid + Vector2(9 + step * 2.4, 20 + step * 8.0)], Color(KID, 0.8), 5.4, step)
	_crayon([kid + Vector2(-8, 15), kid + Vector2(-20, 50), kid + Vector2(20, 50), kid + Vector2(8, 15)], KID, 3.2, 10)
	draw_circle(kid, 15.0, SKIN)
	_ring(kid, 16.0, BLACK, 2.2)
	_crayon([kid + Vector2(-15, -6), kid + Vector2(-8, -15), kid + Vector2(2, -17), kid + Vector2(11, -13), kid + Vector2(15, -5)], BLACK, 6.0, 11)
	for side: float in [-1.0, 1.0]:
		_crayon([kid + Vector2(side * 15, -5), kid + Vector2(side * 25, 1), kid + Vector2(side * 23, 10)], BLACK, 5.0, 12)
		draw_circle(kid + Vector2(side * 5.5, 0), 2.0, BLACK)
		_crayon([kid + Vector2(side * 7, 50), kid + Vector2(side * 7, 60)], BLACK, 2.8, 13)
	_smile(kid + Vector2(0, 5), 5.0)
	_crayon([gran + Vector2(22, 54), Vector2(110, 136), kid + Vector2(-12, 26)], SKIN.darkened(0.25), 4.0, 14)
	_crayon([kid + Vector2(12, 24), kid + Vector2(34, 6)], SKIN.darkened(0.25), 4.0, 15)

	# 받는 이. 봉투에 적힌 글씨
	_address(Say.t("달토끼에게"), Rect2(200, 126, 126, 52))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 받는 이를 칸 안에 적는다. 긴 말에서는 두 줄로 나누고, 그래도 넘치면 글자를 줄인다
func _address(words: String, box: Rect2) -> void:
	var font := Ui.font("letter")
	var high := 25
	var size_ := Vector2.ZERO
	while high > 14:
		size_ = font.get_multiline_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, box.size.x, high)
		var longest := 0.0
		for word: String in words.split(" "):
			longest = maxf(longest, font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, high).x)
		if size_.y <= box.size.y and longest <= box.size.x:
			break
		high -= 1
	var top := box.position.y + (box.size.y - size_.y) * 0.5 + font.get_ascent(high)
	draw_multiline_string(font, Vector2(box.position.x, top), words, HORIZONTAL_ALIGNMENT_LEFT, box.size.x, high, -1, BLACK)


func _smile(at: Vector2, wide: float) -> void:
	_crayon([at + Vector2(-wide, 0), at + Vector2(-wide * 0.4, wide * 0.55), at + Vector2(wide * 0.4, wide * 0.55), at + Vector2(wide, 0)], KID.darkened(0.1), 2.4, 16)


func _ring(at: Vector2, radius: float, color: Color, wide: float) -> void:
	var points: Array = []
	for index: int in range(15):
		points.append(at + Vector2.from_angle(TAU * index / 14.0 + 0.4) * radius * (1.0 + sin(index * 2.3) * 0.035))
	_crayon(points, color, wide, int(radius))


## 살짝 어긋난 선을 겹쳐 그어 크레파스처럼 보이게 한다
func _crayon(points: Array, color: Color, wide: float, seed_: int) -> void:
	for pass_: int in range(3):
		var line := PackedVector2Array()
		for index: int in range(points.size()):
			var shake := float(seed_ * 7 + index * 13 + pass_ * 29)
			line.append((points[index] as Vector2) + Vector2(sin(shake * 1.7), cos(shake * 2.3)) * wide * 0.22)
		draw_polyline(line, Color(color, color.a * (0.62 if pass_ == 0 else 0.42)), wide * (1.0 if pass_ == 0 else 0.6), true)
