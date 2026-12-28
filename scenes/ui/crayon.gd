extends RefCounted
## 크레파스로 그린 그림. 같은 선을 조금씩 어긋나게 세 번 겹쳐 그어서 결을 낸다. shake 가 같으면 늘 같은 떨림이 나온다.
## 그림은 _draw 안에서 부르고, 첫 인자로 그릴 곳(CanvasItem)을 준다. 획이 많으면 Ink 를 주어 모아 두었다가 flush 로 한 번에 그린다.

const Ui := preload("res://src/ui/ui_kit.gd")
const Ink := preload("res://scenes/ui/ink.gd")

const MOON := Color("#f2c33c")
const HAIR := Color("#8d96a3")
const SKIN := Color("#eab58d")
const DRESS := Color("#8a5fb0")
const KID := Color("#d9534a")
const BLACK := Color("#3b3230")
const GRASS := Color("#5c9a55")
const SEA := Color("#3f7cb8")
const ORANGE := Color("#e08a3c")
const PINK := Color("#d9739b")
const STICKS := [KID, SEA, GRASS, ORANGE, DRESS, PINK]      ## 이웃들이 돌아가며 쥐는 크레파스


static func line(to: Object, points: Array, color: Color, wide: float, shake_: int) -> void:
	if points.size() < 2:
		return
	var ink: Ink = to if to is Ink else Ink.new()
	for pass_: int in range(3):
		var drawn := PackedVector2Array()
		for index: int in range(points.size()):
			var shake := float(shake_ * 7 + index * 13 + pass_ * 29)
			drawn.append((points[index] as Vector2) + Vector2(sin(shake * 1.7), cos(shake * 2.3)) * wide * 0.22)
		ink.line(drawn, Color(color, color.a * (0.62 if pass_ == 0 else 0.42)), wide * (1.0 if pass_ == 0 else 0.6))
	if ink != to:
		ink.flush(to)


static func _dot(to: Object, at: Vector2, radius: float, color: Color) -> void:
	if to is Ink:
		to.dot(at, radius, color)
	else:
		to.draw_circle(at, radius, color, true, -1.0, true)


static func ring(to: Object, at: Vector2, radius: float, color: Color, wide: float) -> void:
	var points: Array = []
	var steps := 14 if radius < 60.0 else 36
	for index: int in range(steps + 1):
		points.append(at + Vector2.from_angle(TAU * index / steps + 0.4) * radius * (1.0 + sin(index * 2.3) * (0.035 if steps == 14 else 0.008)))
	line(to, points, color, wide, int(radius))


## 빗금으로 채운 동그라미
static func disc(to: Object, at: Vector2, radius: float, color: Color, wide: float, gap: float, shake: int = 0) -> void:
	var steps := int(radius / gap)
	for step: int in range(-steps, steps + 1):
		var y := step * gap
		var half := sqrt(maxf(radius * radius - y * y, 0.0)) - wide * 0.45
		if half > 0.0:
			line(to, [at + Vector2(-half, y + gap * 0.5), at + Vector2(half, y - gap * 0.5)], color, wide, step + shake)


static func smile(to: Object, at: Vector2, wide: float, s: float = 1.0) -> void:
	line(to, [at + Vector2(-wide, 0), at + Vector2(-wide * 0.4, wide * 0.55), at + Vector2(wide * 0.4, wide * 0.55), at + Vector2(wide, 0)], KID.darkened(0.1), 2.4 * s, 16)


## 손그림(doodles.gd 의 획: y 가 위쪽)을 at 을 가운데로 fit 안에 맞춰 그린다. grown 은 얼마나 그렸는지(0~1)
static func doodle(to: Object, lines: Array, at: Vector2, fit: Vector2, color: Color, wide: float, shake: int = 0, grown: float = 1.0) -> void:
	var low := Vector2(INF, INF)
	var high := -low
	var long := 0.0
	for stroke: Array in lines:
		for index: int in range(stroke.size()):
			var spot := Vector2(stroke[index][0], stroke[index][1])
			low = low.min(spot)
			high = high.max(spot)
			if index > 0:
				long += spot.distance_to(Vector2(stroke[index - 1][0], stroke[index - 1][1]))
	var size_ := (high - low).max(Vector2(0.1, 0.1))
	var times := minf(fit.x / size_.x, fit.y / size_.y)
	var middle := (low + high) * 0.5
	var left := long * grown
	for number: int in range(lines.size()):
		var points: Array = []
		var before := Vector2.ZERO
		for index: int in range(lines[number].size()):
			var spot := Vector2(lines[number][index][0], lines[number][index][1])
			if index > 0:
				var step := before.distance_to(spot)
				if step > left:
					points.append(_put(before.lerp(spot, left / step), middle, times, at))
					left = 0.0
					break
				left -= step
			elif left <= 0.0:
				break
			points.append(_put(spot, middle, times, at))
			before = spot
		line(to, points, color, wide, shake + number)
		if left <= 0.0:
			return


static func _put(spot: Vector2, middle: Vector2, times: float, at: Vector2) -> Vector2:
	return at + Vector2(spot.x - middle.x, middle.y - spot.y) * times


## 할머니: 쪽 찐 머리, 동그란 안경, 보라색 옷. at 은 얼굴 한가운데
static func gran(to: Object, at: Vector2, s: float = 1.0, edge: Color = BLACK) -> void:
	for step: int in range(6):
		line(to, [at + Vector2(-13 - step * 2.6, 36 + step * 10.0) * s, at + Vector2(13 + step * 2.6, 33 + step * 10.0) * s], Color(DRESS, 0.8), 6.0 * s, step)
	line(to, [at + Vector2(-12, 24) * s, at + Vector2(-30, 94) * s, at + Vector2(30, 94) * s, at + Vector2(12, 24) * s], DRESS, 3.4 * s, 8)
	_dot(to, at, 21.0 * s, SKIN)
	ring(to, at, 22.0 * s, edge, 2.4 * s)
	for step: int in range(7):
		var from := Vector2.from_angle(PI + step * PI / 6.0)
		line(to, [at + from * 20.0 * s, at + (from * 27.0 + Vector2(2, 0)) * s], HAIR, 6.0 * s, step)
	ring(to, at + Vector2(3, -33) * s, 8.0 * s, HAIR, 5.0 * s)
	for side: float in [-1.0, 1.0]:
		ring(to, at + Vector2(side * 8.5, -1) * s, 6.4 * s, BLACK, 2.0 * s)
		_dot(to, at + Vector2(side * 8.5, 0) * s, 1.9 * s, BLACK)
	smile(to, at + Vector2(0, 7) * s, 7.0 * s, s)
	for side: float in [-1.0, 1.0]:
		line(to, [at + Vector2(side * 9, 94) * s, at + Vector2(side * 10, 103) * s], edge, 3.0 * s, 9)


## 서윤: 양 갈래 머리, 빨간 치마. at 은 얼굴 한가운데
static func kid(to: Object, at: Vector2, s: float = 1.0, edge: Color = BLACK) -> void:
	for step: int in range(4):
		line(to, [at + Vector2(-9 - step * 2.4, 22 + step * 8.0) * s, at + Vector2(9 + step * 2.4, 20 + step * 8.0) * s], Color(KID, 0.8), 5.4 * s, step)
	line(to, [at + Vector2(-8, 15) * s, at + Vector2(-20, 50) * s, at + Vector2(20, 50) * s, at + Vector2(8, 15) * s], KID, 3.2 * s, 10)
	_dot(to, at, 15.0 * s, SKIN)
	ring(to, at, 16.0 * s, edge, 2.2 * s)
	line(to, [at + Vector2(-15, -6) * s, at + Vector2(-8, -15) * s, at + Vector2(2, -17) * s, at + Vector2(11, -13) * s, at + Vector2(15, -5) * s], BLACK, 6.0 * s, 11)
	for side: float in [-1.0, 1.0]:
		line(to, [at + Vector2(side * 15, -5) * s, at + Vector2(side * 25, 1) * s, at + Vector2(side * 23, 10) * s], BLACK, 5.0 * s, 12)
		_dot(to, at + Vector2(side * 5.5, 0) * s, 2.0 * s, BLACK)
		line(to, [at + Vector2(side * 7, 50) * s, at + Vector2(side * 7, 60) * s], edge, 2.8 * s, 13)
	smile(to, at + Vector2(0, 5) * s, 5.0 * s, s)


## 항공 봉투의 빗금 테두리(위아래 두 줄)
static func airmail(to: Object, card: Vector2, rim: float, step: float) -> void:
	var ink: Ink = to if to is Ink else Ink.new()
	var turn := 0
	var x := 0.0
	while x < card.x:
		var tint: Color = [Ui.POSTBOX, Ui.AIRBLUE][turn % 2]
		for high: float in [0.0, card.y - rim]:
			ink.quad(PackedVector2Array([Vector2(x + step * 0.19, high), Vector2(minf(x + step * 0.65, card.x), high), Vector2(minf(x + step * 0.46, card.x), high + rim), Vector2(x, high + rim)]), tint)
		x += step
		turn += 1
	if ink != to:
		ink.flush(to)
