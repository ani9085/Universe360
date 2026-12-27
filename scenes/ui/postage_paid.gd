extends Control
## 모자란 우표값을 우체국이 내기로 했다는 표시: 작은 소인과 "우표값 해결!". 연료가 얼마나 드는지 적힌 자리에 붙는다.
## 로켓 연료통의 깃발(fuel_rocket.gd)은 소인만 가져다 그린다.

const Say := preload("res://src/core/say.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Stamp := preload("res://scenes/ui/stamp.gd")

const RING := 15.0
const TAIL := 30.0              ## 소인 옆의 물결이 뻗는 길이

var _words := ""


static func words() -> String:
	return Say.t("우표값 해결!")


## 별이 든 둥근 소인과 물결 두 줄. at 은 동그라미의 가운데
static func draw_mark(on: CanvasItem, at: Vector2, ring: float, ink: Color, tail: float = TAIL) -> void:
	on.draw_set_transform(at, -0.16, Vector2.ONE)
	on.draw_arc(Vector2.ZERO, ring, 0, TAU, 40, ink, 2.2, true)
	on.draw_arc(Vector2.ZERO, ring * 0.72, 0, TAU, 40, ink, 1.2, true)
	on.draw_colored_polygon(Stamp.star_points(Vector2.ZERO, ring * 0.44), ink)
	for line: int in range(2 if tail > 0.0 else 0):
		var wave := PackedVector2Array()
		for index: int in range(13):
			var t := index / 12.0
			wave.append(Vector2(ring + 3.0 + tail * t, (line - 0.5) * ring * 0.7 + sin(t * TAU * 1.5) * 1.8))
		on.draw_polyline(wave, ink, 1.8, true)
	on.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _init() -> void:
	_words = words()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var wide := Ui.font("bold").get_string_size(_words, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.BODY).x
	custom_minimum_size = Vector2(RING * 2.0 + TAIL + 16.0 + wide, RING * 2.0 + 8.0)


func _draw() -> void:
	var middle := custom_minimum_size.y * 0.5
	draw_mark(self, Vector2(RING + 2.0, middle), RING, Ui.AIRBLUE)
	draw_string(Ui.font("bold"), Vector2(RING * 2.0 + TAIL + 14.0, middle + Ui.BODY * 0.36), _words, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.BODY, Ui.AIRBLUE)
