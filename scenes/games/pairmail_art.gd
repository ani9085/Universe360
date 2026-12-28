extends RefCounted
## 둘이서 한 통의 그림 우표. 얼굴과 물건은 두 잉크로 찍는 도형 목록(stamp.gd 의 paint), 고향은 탐사선이 찍은 진짜 사진이다.
## 잉크 번호: 0 종이, 1 진한 잉크, 2 밝은 잉크, 3 겹친 색

const Stamp := preload("res://scenes/ui/stamp.gd")

const INKS := {
	"teary": ["#24518c", "#9fcbe8"], "sleep": ["#3d4a75", "#c2cbe8"], "love": ["#a92f28", "#f6b9ac"], "surprise": ["#8a5510", "#f6d567"], "hum": ["#2c6148", "#abdcb8"],
	"umbrella": ["#24518c", "#e8695b"], "lamp": ["#8a5510", "#f3c64a"], "quilt": ["#8c3a5a", "#f2b7c4"], "fan": ["#2c6148", "#8fcfae"], "scope": ["#5a3b22", "#d9a35c"], "sprout": ["#2c6148", "#8fcf6e"],
}

const ART := {
	"teary": [["disc", 50, 50, 41, 2], ["disc", 35, 45, 5.5, 1], ["disc", 65, 45, 5.5, 1], ["line", 25, 36, 38, 29, 4.5, 1], ["line", 62, 29, 75, 36, 4.5, 1],
			["oval", 31, 63, 5.5, 9, 0, 0], ["oval", 69, 63, 5.5, 9, 0, 0], ["arc", 50, 79, 10, 205, 335, 4.5, 1]],
	"sleep": [["disc", 45, 55, 38, 2], ["arc", 31, 48, 8, 20, 160, 4.5, 1], ["arc", 59, 48, 8, 20, 160, 4.5, 1], ["oval", 45, 73, 6, 7.5, 0, 1],
			["line", 72, 8, 88, 8, 4.5, 1], ["line", 88, 8, 72, 26, 4.5, 1], ["line", 72, 26, 88, 26, 4.5, 1]],
	"love": [["disc", 50, 50, 41, 2], ["disc", 29.5, 42, 6, 1], ["disc", 38.5, 42, 6, 1], ["poly", [23.8, 44.5, 44.2, 44.5, 34, 57], 1], ["disc", 61.5, 42, 6, 1], ["disc", 70.5, 42, 6, 1],
			["poly", [55.8, 44.5, 76.2, 44.5, 66, 57], 1], ["arc", 50, 60, 14, 20, 160, 5, 1]],
	"surprise": [["disc", 50, 50, 41, 2], ["disc", 34, 45, 10, 0], ["disc", 66, 45, 10, 0], ["disc", 34, 45, 5, 1], ["disc", 66, 45, 5, 1], ["arc", 34, 34, 11, 225, 315, 4, 1], ["arc", 66, 34, 11, 225, 315, 4, 1],
			["oval", 50, 72, 7.5, 10, 0, 1]],
	"hum": [["disc", 45, 55, 38, 2], ["arc", 31, 54, 8, 200, 340, 4.5, 1], ["arc", 59, 54, 8, 200, 340, 4.5, 1], ["arc", 45, 64, 11, 25, 155, 4.5, 1],
			["line", 82, 6, 82, 28, 4, 1], ["line", 82, 7, 93, 12, 5, 1], ["oval", 77.5, 29, 6.5, 5, -18, 1]],
	"scope": [["line", 50, 56, 28, 94, 5, 3], ["line", 50, 56, 50, 94, 5, 3], ["line", 50, 56, 74, 94, 5, 3], ["poly", [16, 58, 66, 24, 77, 41, 27, 75], 1], ["poly", [6, 69, 18, 60, 26, 72, 14, 81], 3], ["poly", [63, 18, 74, 11, 90, 36, 79, 43], 2]],
	"lamp": [["arc", 50, 22, 13, 180, 360, 4.5, 1], ["poly", [34, 24, 66, 24, 74, 36, 26, 36], 1], ["poly", [28, 36, 72, 36, 68, 80, 32, 80], 2], ["oval", 50, 61, 9, 14, 0, 0], ["poly", [42, 57, 50, 38, 58, 57], 0],
			["line", 36, 38, 39, 78, 3.5, 1], ["line", 64, 38, 61, 78, 3.5, 1], ["poly", [27, 80, 73, 80, 77, 92, 23, 92], 1]],
	"sprout": [["line", 50, 62, 50, 34, 5, 1], ["oval", 33, 32, 9, 20, -58, 2], ["oval", 67, 26, 10, 22, 52, 2], ["line", 50, 38, 36, 30, 3, 1], ["line", 50, 36, 66, 25, 3, 1],
			["poly", [26, 60, 74, 60, 74, 70, 26, 70], 1], ["poly", [30, 70, 70, 70, 64, 94, 36, 94], 3]],
}

static var _drawn: Dictionary = {}


static func art(id: String) -> Array:
	if _drawn.is_empty():
		_drawn = ART.duplicate()
		_drawn["umbrella"] = _umbrella()
		_drawn["fan"] = _fan()
		_drawn["quilt"] = _quilt()
	return _drawn[id]


## 활짝 편 우산: 세 칸으로 나뉜 지붕과 굽은 손잡이
static func _umbrella() -> Array:
	var roof: Array = []
	for step: int in range(25):
		var angle := PI + PI * step / 24.0
		roof += [50.0 + cos(angle) * 43.0, 54.0 + sin(angle) * 42.0]
	for step: int in range(19):                     # 아랫변은 물결처럼 세 번 파인다
		var x := 93.0 - 86.0 * step / 18.0
		roof += [x, 54.0 - absf(sin(PI * step / 6.0)) * 8.0]
	return [["line", 50, 6, 50, 14, 4.5, 1], ["poly", roof, 2], ["line", 50, 13, 21, 53, 3, 0], ["line", 50, 13, 79, 53, 3, 0], ["line", 50, 50, 50, 84, 5, 1], ["arc", 42, 84, 8, 0, 175, 5, 1]]


## 쥘부채: 부챗살이 펴진 부채꼴
static func _fan() -> Array:
	var leaf: Array = []
	for step: int in range(21):
		var way := Vector2.from_angle(deg_to_rad(202.0 + 136.0 * step / 20.0))
		leaf += [50.0 + way.x * 50.0, 78.0 + way.y * 58.0]
	for step: int in range(21):
		var way := Vector2.from_angle(deg_to_rad(338.0 - 136.0 * step / 20.0))
		leaf += [50.0 + way.x * 20.0, 78.0 + way.y * 23.0]
	var out: Array = [["poly", leaf, 2]]
	for number: int in range(6):
		var way := Vector2.from_angle(deg_to_rad(202.0 + 136.0 * number / 5.0))
		out.append(["line", 50, 78, 50.0 + way.x * 47.0, 78.0 + way.y * 55.0, 3, 1])
	return out + [["disc", 50, 78, 5.5, 1], ["disc", 50, 42, 7, 0]]


## 개켜 놓은 이불 세 겹과 베개
static func _quilt() -> Array:
	var out: Array = [["oval", 50, 25, 27, 12, 0, 0], ["arc", 50, 25, 20, 200, 340, 2.5, 2]]
	for layer: int in range(3):
		var y := 38.0 + layer * 19.0
		var ink := [2, 1, 2][layer] as int
		out += [["poly", [12, y, 80, y, 80, y + 17, 12, y + 17], ink], ["disc", 80, y + 8.5, 8.5, ink], ["disc", 80, y + 8.5, 3.5, 0]]
		for dot: int in range(4):
			out.append(["disc", 22.0 + dot * 15.0, y + 8.5, 2.8, 0])
	return out


static func photo(home: String) -> Texture2D:
	return load("res://assets/photos/%s.jpg" % home.get_slice(".", home.get_slice_count(".") - 1))


static func ink(id: String, number: int) -> Color:
	return Stamp.two_inks(number, INKS[id])


## 우표 그림을 at 을 왼쪽 위로 하는 네모에 그린다. key: face | thing | home. grey 면 연필로 베낀 듯 한 색으로
static func paint(c: Control, key: String, id: String, at: Vector2, side: float, grey: bool = false) -> void:
	if key == "home":
		var picture := photo(id)
		var least := minf(picture.get_width(), picture.get_height())
		var from := Rect2((picture.get_size() - Vector2(least, least)) * 0.5, Vector2(least, least))
		c.draw_texture_rect_region(picture, Rect2(at, Vector2(side, side)), from, Color(1, 1, 1, 0.72) if grey else Color.WHITE)
		return
	var pen := func(number: int) -> Color:
		return ink(id, number).lerp(Color("#8d99ab"), 0.62) if grey else ink(id, number)
	Stamp.paint(c, art(id), pen, side / 100.0, at)
