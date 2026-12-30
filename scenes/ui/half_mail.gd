extends Control
## 반으로 나뉜 봉투 한 통. '둘이서 한 통'을 고르는 자리에 놓인다. 두 쪽이 천천히 가까워졌다 멀어진다.

const Ui := preload("res://src/ui/ui_kit.gd")
const Settings := preload("res://src/ui/settings.gd")
const Half := preload("res://scenes/games/pairmail_half.gd")
const Touch := preload("res://src/ui/touch.gd")

const WIDE := Vector2(400, 148)
const STAMPS := [["face", "teary"], ["home", "sol.earth.moon"], ["thing", "umbrella"]]

var _time := 0.0
var _halves: Array = []


## 휴대폰에서는 굴리지 않아도 다 보이게 조금 작게 놓는다
static func wide() -> Vector2:
	return WIDE * (0.8 if Touch.on and Touch.grow > 1.1 else 1.0)


func _init() -> void:
	custom_minimum_size = wide()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for who: int in range(2):
		var made := Piece.new()
		made.who = who
		made.size = wide() * Vector2(0.5, 1.0) - Vector2(10.0, 10.0)
		made.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(made)
		_halves.append(made)
	_place(8.0)


func _place(gap: float) -> void:
	_halves[0].position = Vector2(10.0 - gap, 2.0)
	_halves[1].position = Vector2(wide().x * 0.5 + gap, 2.0)


func _process(delta: float) -> void:
	if Settings.value("calm"):
		return
	_time += delta
	_place(6.0 + cos(_time * 1.5) * 4.0)


## 봉투 한쪽. 왼쪽에는 얼굴과 고향, 오른쪽에는 물건
class Piece extends Half:
	func _process(_delta: float) -> void:
		pass

	func _draw() -> void:
		_draw_paper()
		var side := size.y * 0.52
		var top := size.y * 0.25
		if who == 0:
			Half.draw_stamp(self, Rect2(side * 0.28, top, side, side), STAMPS[0][0], STAMPS[0][1])
			Half.draw_stamp(self, Rect2(side * 1.4, top, side, side), STAMPS[1][0], STAMPS[1][1])
		else:
			Half.draw_stamp(self, Rect2(size.x - side * 1.28, top, side, side), STAMPS[2][0], STAMPS[2][1])
			for line: int in range(3):
				var y := top + side * (0.25 + line * 0.28)
				draw_line(Vector2(side * 0.34, y), Vector2(size.x - side * (1.52 if line < 2 else 1.78), y), Ui.PAPER_EDGE, 3.0, true)
