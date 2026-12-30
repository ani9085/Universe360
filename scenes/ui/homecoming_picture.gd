extends Control
## 서윤이 검은 도화지에 그린 그림: 봉투를 든 할머니와 달을 가리키는 서윤, 불이 켜지는 우체국, 달에서 손을 흔드는 토끼.
## 밤하늘에는 이웃들의 그림이 별처럼 뜬다. 움직이는 것(토끼의 팔, 반짝이는 별)만 자주 다시 그린다.

const Say := preload("res://src/core/say.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Crayon := preload("res://scenes/ui/crayon.gd")
const Doodles := preload("res://src/content/doodles.gd")

const WIDE := Vector2(1240, 680)
const NIGHT_PAPER := Color("#202c50")        ## 짙은 남색 도화지
const CHALK := Color("#e9e4d4")
const FUR := Color("#8a6426")
const MOON_AT := Vector2(930, 200)
const MOON_FAR := 128.0
const RATE := 0.16

var _pictures: Array = []
var _lit := 0
var _mark := 0.0
var _raised: Dictionary = {}                 ## 몇 번째 그림 → 떠오른 때
var _waving := false
var _time := 0.0
var _next := 0.0
var _live := Control.new()


func setup(pictures: Array) -> Control:
	_pictures = pictures
	size = WIDE
	custom_minimum_size = WIDE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_live.size = WIDE
	_live.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_live.draw.connect(_draw_live)
	add_child(_live)
	return self


func light(count: int) -> void:
	_lit = count
	queue_redraw()


func show_mark() -> void:
	create_tween().tween_method(func(grown: float) -> void: _mark = grown, 0.0, 1.0, 2.2)


func raise(number: int) -> void:
	_raised[number] = _time


func wave() -> void:
	_waving = true


func _process(delta: float) -> void:
	_time += delta
	if modulate.a > 0.01 and _time > _next:
		_next = _time + RATE
		_live.queue_redraw()


## 하늘에서 그림이 뜨는 자리. 달을 비켜 세 줄로 늘어선다
static func star_seat(number: int) -> Vector2:
	var found := 0
	for index: int in range(33):
		var at := Vector2(76 + (index % 11) * 108, 62 + index / 11 * 92)
		at += Vector2(sin(index * 2.1) * 16.0, cos(index * 3.7) * 15.0)
		if at.distance_to(MOON_AT) < MOON_FAR + 44.0:
			continue
		found += 1
		if found == number:
			return at
	return Vector2(620, 340)


func _draw() -> void:
	draw_rect(Rect2(Vector2(5, 8), WIDE), Color(0, 0, 0, 0.35))
	draw_rect(Rect2(Vector2.ZERO, WIDE), Ui.STAMP_PAPER)
	draw_rect(Rect2(Vector2.ONE * 14.0, WIDE - Vector2.ONE * 28.0), NIGHT_PAPER)
	# 언덕
	for step: int in range(13):
		var y := 590.0 + step * 6.6
		Crayon.line(self, [Vector2(22, y), Vector2(330, y - 26), Vector2(640, y - 34), Vector2(940, y - 24), Vector2(1218, y + 4)].map(func(at: Vector2) -> Vector2: return Vector2(at.x, minf(at.y, 660.0))),
				Color(Crayon.GRASS.lerp(NIGHT_PAPER, 0.25), 0.8), 6.0, step)
	for index: int in range(16):
		var at := Vector2(420 + index * 48, 566 + absf(index - 5) * 1.6)
		Crayon.line(self, [at, at + Vector2(-4 + index % 3 * 4, -13)], Crayon.GRASS, 3.4, index)
	# 달
	Crayon.disc(self, MOON_AT, MOON_FAR, Color(Crayon.MOON, 0.86), 8.4, 9.0)
	Crayon.ring(self, MOON_AT, MOON_FAR + 2.0, Crayon.MOON.lightened(0.15), 5.0)
	_office()
	# 할머니와 서윤, 둘이 함께 든 봉투
	var gran := Vector2(556, 384)
	var kid := Vector2(752, 452)
	Crayon.gran(self, gran, 1.65, CHALK)
	Crayon.kid(self, kid, 1.7, CHALK)
	Crayon.line(self, [gran + Vector2(31, 62), gran + Vector2(66, 96)], Crayon.SKIN, 7.6, 14)
	Crayon.line(self, [kid + Vector2(-21, 42), kid + Vector2(-54, 38)], Crayon.SKIN, 7.6, 15)
	Crayon.line(self, [kid + Vector2(21, 38), kid + Vector2(64, -8)], Crayon.SKIN, 7.6, 16)
	draw_set_transform(Vector2(612, 456), -0.10)
	draw_rect(Rect2(0, 0, 88, 56), Ui.STAMP_PAPER)
	Crayon.airmail(self, Vector2(88, 56), 5.0, 13.0)
	for index: int in range(8):
		draw_circle(Vector2(12 + index * 9.0, 18 if index % 2 == 0 else 38), 2.6, Crayon.STICKS[index % Crayon.STICKS.size()])
	draw_set_transform(Vector2.ZERO)
	# 크레파스로 적은 이름
	draw_string(Ui.font("letter"), Vector2(1040, 640), Say.t("서윤"), HORIZONTAL_ALIGNMENT_LEFT, 170, 34, CHALK)


## 별빛 우체국. 창은 셋이고 차례로 불이 켜진다
func _office() -> void:
	var red := Ui.POSTBOX.lightened(0.08)
	for step: int in range(18):
		Crayon.line(self, [Vector2(96, 408 + step * 9.4), Vector2(324, 405 + step * 9.4)], Color(CHALK, 0.72), 8.2, step)
	Crayon.line(self, [Vector2(92, 402), Vector2(92, 572), Vector2(328, 570), Vector2(328, 402)], CHALK, 4.4, 3)
	for step: int in range(10):
		var part := step / 9.0
		Crayon.line(self, [Vector2(66, 402).lerp(Vector2(210, 296), part), Vector2(354, 402).lerp(Vector2(210, 296), part)], Color(red, 0.9), 11.0, step)
	Crayon.line(self, [Vector2(60, 406), Vector2(210, 290), Vector2(360, 406), Vector2(60, 406)], red, 5.0, 4)
	# 지붕의 편지 간판
	draw_rect(Rect2(186, 344, 50, 33), Ui.STAMP_PAPER)
	Crayon.line(self, [Vector2(188, 346), Vector2(211, 363), Vector2(234, 346)], Ui.AIRBLUE, 3.0, 5)
	# 문
	for step: int in range(9):
		Crayon.line(self, [Vector2(186 + step * 6.2, 480), Vector2(187 + step * 6.2, 568)], Crayon.SEA, 6.4, step)
	Crayon.ring(self, Vector2(232, 528), 3.0, Crayon.MOON, 3.0)
	for index: int in range(3):
		var at: Vector2 = [Vector2(112, 440), Vector2(258, 440), Vector2(190, 424)][index]
		var wide: Vector2 = [Vector2(52, 56), Vector2(52, 56), Vector2(42, 38)][index]
		var on := index < _lit
		if on:
			for halo: int in range(4):
				draw_circle(at + wide * 0.5, 40.0 + halo * 13.0, Color(Crayon.MOON, 0.055))
		draw_rect(Rect2(at, wide), Crayon.MOON if on else NIGHT_PAPER.lightened(0.10))
		for step: int in range(6):
			Crayon.line(self, [at + Vector2(3, 5 + step * wide.y / 6.0), at + Vector2(wide.x - 3, 3 + step * wide.y / 6.0)], Color(Crayon.MOON.lightened(0.35), 0.8) if on else Color(Crayon.SEA.darkened(0.3), 0.6), 5.0, step + index)
		Crayon.line(self, [at, at + Vector2(wide.x, 0), at + wide, at + Vector2(0, wide.y), at], Crayon.BLACK, 3.6, index)
		Crayon.line(self, [at + Vector2(wide.x * 0.5, 0), at + Vector2(wide.x * 0.5, wide.y)], Crayon.BLACK, 2.8, index)


func _draw_live() -> void:
	var tick := int(_time / RATE)
	# 이웃들의 그림이 별이 되어 뜬다. 다닌 차례대로 옅은 점선이 잇는다
	var before := Vector2.INF
	for number: int in range(1, _pictures.size()):
		if not _raised.has(number):
			continue
		var age := clampf((_time - float(_raised[number])) / 0.5, 0.0, 1.0)
		var seat := star_seat(number)
		if before != Vector2.INF:
			var far := before.distance_to(seat)
			if far < 260.0:
				_live.draw_dashed_line(before.move_toward(seat, 32.0), seat.move_toward(before, 32.0), Color(CHALK, 0.26 * age), 2.0, 7.0)
		before = seat
		var glow := 0.80 + 0.20 * sin(_time * 1.9 + number * 1.3)
		_live.draw_circle(seat, 30.0, Color(Crayon.MOON, 0.07 * age * glow))
		Crayon.doodle(_live, _pictures[number]["lines"], seat + Vector2(0, (1.0 - age) * 26.0), Vector2(54, 50), Color(Crayon.MOON.lightened(0.45), age * glow), 2.8, number + (tick / 3) % 2, 1.0)
	# 달 속의 그림과 손 흔드는 토끼
	if _mark > 0.0 and not _pictures.is_empty():
		Crayon.doodle(_live, _pictures[0]["lines"], MOON_AT + Vector2(-36, 6), Vector2(118, 104), FUR.darkened(0.25), 4.6, 3, _mark)
	var hop := absf(sin(_time * 5.0)) * 5.0 if _waving else 0.0
	var at := MOON_AT + Vector2(66, 34 - hop)
	Crayon.disc(_live, at + Vector2(0, 34), 19.0, Color(CHALK, 0.95), 7.0, 6.0)
	Crayon.disc(_live, at, 17.0, Color(CHALK, 0.95), 7.0, 6.0)
	Crayon.ring(_live, at + Vector2(0, 34), 20.0, FUR, 3.0)
	Crayon.ring(_live, at, 18.0, FUR, 3.0)
	for side: float in [-1.0, 1.0]:
		Crayon.line(_live, [at + Vector2(side * 6, -16), at + Vector2(side * 9, -44)], FUR, 11.0, 4)
		Crayon.line(_live, [at + Vector2(side * 6, -17), at + Vector2(side * 9, -42)], CHALK, 6.0, 4)
		_live.draw_circle(at + Vector2(side * 6.5, 0), 2.4, Crayon.BLACK)
	Crayon.smile(_live, at + Vector2(0, 6), 5.0)
	var lift := sin(_time * 7.0) * 9.0 if _waving else 14.0
	Crayon.line(_live, [at + Vector2(14, 26), at + Vector2(34, 6 + lift * 0.4), at + Vector2(38 + lift * 0.5, -12 + lift * 0.3)], FUR, 8.0, 6)
	Crayon.line(_live, [at + Vector2(-14, 28), at + Vector2(-27, 40)], FUR, 7.0, 7)
