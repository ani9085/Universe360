extends Control
## 첫 편지의 봉투. 일곱 살 서윤이 크레파스로 할머니와 저, 그리고 보름달을 그려 놓았다.
## 크레파스 느낌은 같은 선을 조금씩 어긋나게 겹쳐 그어서 낸다. 늘 같은 자리에 같은 떨림이 나온다.

const Say := preload("res://src/core/say.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Crayon := preload("res://scenes/ui/crayon.gd")

const WIDE := Vector2(348, 216)
const RIM := 8.0
const STEP := 26.0
const BLACK := Crayon.BLACK
const SKIN := Crayon.SKIN


## 봉투와 그 옆의 글: 제목, 보낸 이, 받는 이. post 는 첫 편지, wide 는 이 줄 전체의 폭
## take 를 주면 봉투 그림을 눌러도 그 일을 한다. 단추에 적힌 '가방에 넣기'와 같다
static func beside(post: Dictionary, place_name: String, wide: float, take := Callable()) -> Control:
	var line := Ui.row(28)
	var envelope: Control = new()
	if take.is_valid():
		envelope.press_for(take)
	line.add_child(envelope)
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


## 손가락으로 종이를 굴리다 뗀 것은 누른 것으로 치지 않는다
func press_for(take: Callable) -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var from := [Vector2.INF]
	gui_input.connect(func(event: InputEvent) -> void:
		if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
			return
		if event.pressed:
			from[0] = event.global_position
		elif from[0] != Vector2.INF and from[0].distance_to(event.global_position) < 14.0:
			from[0] = Vector2.INF
			take.call()
	)


func _draw() -> void:
	draw_set_transform(Vector2(6, 10), -0.028, Vector2.ONE)
	var card := WIDE - Vector2(12, 16)
	draw_rect(Rect2(Vector2(2, 4), card), Color(Ui.NIGHT, 0.20))
	draw_rect(Rect2(Vector2.ZERO, card), Ui.STAMP_PAPER)
	Crayon.airmail(self, card, RIM, STEP)

	# 보름달: 동그랗게 빗금을 채우고 테두리를 두 번 두른다. 안에는 방아 찧는 토끼
	var moon := Vector2(238, 74)
	Crayon.disc(self, moon, 42.0, Color(Crayon.MOON, 0.75), 4.4, 5.6)
	Crayon.ring(self, moon, 43.0, Crayon.MOON.darkened(0.12), 3.4)
	var fur := Color(Crayon.MOON.darkened(0.42), 0.9)
	Crayon.ring(self, moon + Vector2(-8, 3), 7.0, fur, 2.6)
	Crayon.ring(self, moon + Vector2(-9, 17), 10.0, fur, 2.6)
	Crayon.line(self, [moon + Vector2(-12, -3), moon + Vector2(-16, -19)], fur, 3.4, 3)
	Crayon.line(self, [moon + Vector2(-6, -4), moon + Vector2(-5, -20)], fur, 3.4, 4)
	Crayon.line(self, [moon + Vector2(0, 12), moon + Vector2(16, 2)], fur, 3.0, 5)
	Crayon.line(self, [moon + Vector2(9, 16), moon + Vector2(11, 26), moon + Vector2(22, 26), moon + Vector2(24, 16)], fur, 3.0, 6)

	# 풀밭
	Crayon.line(self, [Vector2(18, 178), Vector2(70, 174), Vector2(130, 177), Vector2(196, 175)], Crayon.GRASS, 4.0, 7)
	for index: int in range(9):
		var at := Vector2(26 + index * 19, 177)
		Crayon.line(self, [at, at + Vector2(-3 + index % 3 * 3, -9)], Crayon.GRASS, 2.8, index)

	# 할머니와 서윤. 서윤은 할머니 손을 잡고 달을 가리킨다
	var gran := Vector2(76, 74)
	var kid := Vector2(140, 116)
	Crayon.gran(self, gran)
	Crayon.kid(self, kid)
	Crayon.line(self, [gran + Vector2(22, 54), Vector2(110, 136), kid + Vector2(-12, 26)], SKIN.darkened(0.25), 4.0, 14)
	Crayon.line(self, [kid + Vector2(12, 24), kid + Vector2(34, 6)], SKIN.darkened(0.25), 4.0, 15)

	# 받는 이. 봉투에 적힌 글씨
	_address(Say.t("달토끼에게"), Rect2(200, 126, 126, 52))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 받는 이를 칸 안에 적는다. 긴 말에서는 두 줄로 나누고, 그래도 넘치면 글자를 줄인다
func _address(words: String, box: Rect2) -> void:
	var font := Ui.font("letter")
	var high := Ui.penned(words, box.size, 25, 14)
	var size_ := font.get_multiline_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, box.size.x, high)
	var top := box.position.y + (box.size.y - size_.y) * 0.5 + font.get_ascent(high)
	draw_multiline_string(font, Vector2(box.position.x, top), words, HORIZONTAL_ALIGNMENT_LEFT, box.size.x, high, -1, BLACK)
