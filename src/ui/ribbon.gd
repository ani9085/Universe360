extends RefCounted
## 엽서의 무늬 띠(src/home/weave.gd)를 항공우편의 네 색으로 그린다. 밝기가 고르게 벌어진 색이라 눌러 담은 그림에서도 갈린다.

const Ui := preload("res://src/ui/ui_kit.gd")
const Weave := preload("res://src/home/weave.gd")

const INKS: Array = [Ui.STAMP_PAPER, Ui.PAINT_BLUE, Ui.POSTBOX, Ui.INK]
const CELL := 9


## 띠 한 장. 둘레에 한 칸씩 흰 종이를 둔다
static func image(words: PackedByteArray, cell: int = CELL) -> Image:
	var made := Weave.make(words)
	var rows: int = made["rows"]
	var out := Image.create_empty((Weave.ACROSS + 2) * cell, (rows + 2) * cell, false, Image.FORMAT_RGB8)
	out.fill(INKS[0])
	var from := (1 + Weave.EYE + Weave.GAP) * cell
	for index: int in range(made["cells"].size()):
		var ink: int = made["cells"][index]
		if ink > 0:
			out.fill_rect(Rect2i(from + index % Weave.WIDE * cell, cell + index / Weave.WIDE * cell, cell, cell), INKS[ink])
	for right: bool in [false, true]:
		_eye(out, Vector2((1.0 + Weave.EYE * 0.5 + (Weave.SPAN if right else 0)) * cell, (1.0 + Weave.EYE * 0.5) * cell), cell)
	return out


## 동그란 소인. 고리와 속의 점
static func _eye(out: Image, middle: Vector2, cell: int) -> void:
	var reach := int(ceilf(Weave.EYE * 0.5 * cell))
	for y: int in range(-reach, reach + 1):
		for x: int in range(-reach, reach + 1):
			var at := Vector2i(int(middle.x) + x, int(middle.y) + y)
			var far := (Vector2(at) + Vector2(0.5, 0.5)).distance_to(middle) / cell
			var ink := maxf(clampf((3.5 - far) * cell + 0.5, 0.0, 1.0) * clampf((far - 2.5) * cell + 0.5, 0.0, 1.0), clampf((1.5 - far) * cell + 0.5, 0.0, 1.0))
			if ink > 0.0 and at.x >= 0 and at.y >= 0 and at.x < out.get_width() and at.y < out.get_height():
				out.set_pixelv(at, INKS[0].lerp(INKS[3], ink))
