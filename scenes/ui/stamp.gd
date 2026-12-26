extends Control
## 우표 한 장. letters.json 의 두 잉크와 도형 목록으로 그린다. 톱니 테두리, 겹쳐 찍힌 색, 소인까지 코드로 그린다.
## 아직 받지 않은 우표는 점선 자리만 보인다.

const Say := preload("res://src/core/say.gd")
const Ui := preload("res://src/ui/ui_kit.gd")

var _letter: Dictionary = {}
var _marked := false
var _owned := true
var _number := 0
var _art: Control


func setup(letter: Dictionary, wide: float, options: Dictionary = {}) -> Control:
	_letter = letter
	_marked = options.get("marked", false)
	_owned = options.get("owned", true)
	_number = options.get("number", 0)
	custom_minimum_size = Vector2(wide, round(wide * 1.16))
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _owned:
		_art = Control.new()
		_art.clip_contents = true
		_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_art.draw.connect(_draw_art)
		add_child(_art)
		var mark := Control.new()
		Ui.full(mark)
		mark.draw.connect(func() -> void: _draw_mark(mark))
		add_child(mark)
	resized.connect(_layout)
	_layout()
	return self


func _layout() -> void:
	if _art != null:
		var edge := size.x * 0.085
		_art.position = Vector2(edge, edge)
		_art.size = Vector2(size.x - edge * 2.0, size.x - edge * 2.0)
	queue_redraw()


func _draw() -> void:
	if not _owned:
		var blank := Rect2(Vector2(3, 3), size - Vector2(6, 6))
		for side: Array in [[blank.position, Vector2(blank.end.x, blank.position.y)], [Vector2(blank.end.x, blank.position.y), blank.end],
				[blank.end, Vector2(blank.position.x, blank.end.y)], [Vector2(blank.position.x, blank.end.y), blank.position]]:
			draw_dashed_line(side[0], side[1], Ui.PAPER_EDGE, 2.0, 7.0)
		if _number > 0:
			_centered(str(_number), Vector2(size.x * 0.5, size.y * 0.5), Ui.HEAD, Ui.INK_SOFT)
		return
	var points := _perforated(size)
	draw_colored_polygon(_shifted(points, Vector2(0, 2.5)), Color(Ui.NIGHT, 0.2))
	draw_colored_polygon(points, Ui.STAMP_PAPER)
	if _number > 0:
		var ink := Color(str(_letter["stamp"]["inks"][0]))
		var font: Font = Ui.font("title")
		var high := size.x * 0.125
		draw_string(font, Vector2(size.x * 0.09, size.y - size.x * 0.085), Say.t("우주 %d") % _number, HORIZONTAL_ALIGNMENT_LEFT, -1, int(high), ink)
	elif _letter.has("label"):
		# 긴 이름은 끝까지 읽히게 글자를 줄인다
		var words: String = _letter["label"]
		var high := int(size.x * 0.135)
		var wide := Ui.font("title").get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, high).x
		if wide > size.x * 0.84:
			high = maxi(int(high * size.x * 0.84 / wide), int(size.x * 0.09))
		draw_string(Ui.font("title"), Vector2(size.x * 0.09, size.y - size.x * 0.075), words, HORIZONTAL_ALIGNMENT_LEFT, size.x * 0.86, high,
				Color(str(_letter["stamp"]["inks"][0])))


static func _shifted(points: PackedVector2Array, by: Vector2) -> PackedVector2Array:
	var moved := PackedVector2Array()
	for point: Vector2 in points:
		moved.append(point + by)
	return moved


## 가장자리에 반원 구멍이 난 테두리.
static func _perforated(area: Vector2) -> PackedVector2Array:
	var points := PackedVector2Array()
	var corners := [Vector2.ZERO, Vector2(area.x, 0), area, Vector2(0, area.y)]
	for index: int in range(4):
		var from: Vector2 = corners[index]
		var to: Vector2 = corners[(index + 1) % 4]
		var along := (to - from).normalized()
		var inward := Vector2(-along.y, along.x)
		var length := from.distance_to(to)
		var holes := maxi(int(round(length / (area.x / 13.0))), 4)
		var step := length / holes
		var radius := step * 0.27
		points.append(from)
		for hole: int in range(holes):
			var center := from + along * (step * (hole + 0.5))
			for turn: int in range(7):
				var angle := PI * turn / 6.0
				points.append(center - along * cos(angle) * radius + inward * sin(angle) * radius)
	return points


# ── 그림 ──

func _ink(index: int) -> Color:
	return two_inks(index, _letter["stamp"]["inks"])


## 두 잉크로 찍은 인쇄물의 네 가지 빛깔: 0 종이, 1 첫 잉크, 2 둘째 잉크, 3 둘이 겹친 자리
static func two_inks(index: int, inks: Array) -> Color:
	var first := Color(str(inks[0]))
	var second := Color(str(inks[1]))
	match index:
		0:
			return Color("#f2f5f2")
		1:
			return first
		2:
			return second
	return Color(first.r * second.r, first.g * second.g, first.b * second.b).lerp(first, 0.18)


func _draw_art() -> void:
	if _letter.has("picture"):
		_art.draw_texture_rect(_letter["picture"], Rect2(Vector2.ZERO, _art.size), false)
		return
	paint(_art, _letter["stamp"]["art"], _ink, _art.size.x / 100.0)


## 도형 목록을 node 의 draw 안에서 그린다. 미니게임 결과표 등에서도 쓴다.
static func paint(node: Control, art: Array, ink: Callable, unit: float, at: Vector2 = Vector2.ZERO) -> void:
	node.draw_set_transform(at, 0.0, Vector2.ONE)
	for shape: Array in art:
		var n: Array = shape
		match shape[0]:
			"bg":
				node.draw_rect(Rect2(Vector2.ZERO, node.size), ink.call(int(n[1])))
			"disc":
				node.draw_circle(Vector2(n[1], n[2]) * unit, float(n[3]) * unit, ink.call(int(n[4])), true, -1.0, true)
			"ring":
				node.draw_arc(Vector2(n[1], n[2]) * unit, float(n[3]) * unit, 0.0, TAU, 96, ink.call(int(n[5])), float(n[4]) * unit, true)
			"line":
				var a := Vector2(n[1], n[2]) * unit
				var b := Vector2(n[3], n[4]) * unit
				var color: Color = ink.call(int(n[6]))
				node.draw_line(a, b, color, float(n[5]) * unit, true)
				node.draw_circle(a, float(n[5]) * unit * 0.5, color, true, -1.0, true)
				node.draw_circle(b, float(n[5]) * unit * 0.5, color, true, -1.0, true)
			"poly":
				var flat: Array = n[1]
				var points := PackedVector2Array()
				for index: int in range(0, flat.size() - 1, 2):
					points.append(Vector2(flat[index], flat[index + 1]) * unit)
				var fill: Color = ink.call(int(n[2]))
				node.draw_colored_polygon(points, fill)
				points.append(points[0])
				node.draw_polyline(points, fill, 1.0, true)
			"arc":
				node.draw_arc(Vector2(n[1], n[2]) * unit, float(n[3]) * unit, deg_to_rad(float(n[4])), deg_to_rad(float(n[5])), 64, ink.call(int(n[7])), float(n[6]) * unit, true)
			"dots":
				var random := RandomNumberGenerator.new()
				random.seed = int(n[7]) if n.size() > 7 else 1
				for _index: int in range(int(n[4])):
					var spot := Vector2(random.randf_range(-1, 1), random.randf_range(-1, 1)) * float(n[3])
					node.draw_circle((Vector2(n[1], n[2]) + spot) * unit, float(n[5]) * unit * random.randf_range(0.6, 1.25), ink.call(int(n[6])), true, -1.0, true)
			"wave":
				var line := PackedVector2Array()
				for index: int in range(73):
					var t := index / 72.0
					line.append(Vector2(lerpf(float(n[1]), float(n[2]), t), float(n[3]) + sin(t * TAU * float(n[5])) * float(n[4])) * unit)
				node.draw_polyline(line, ink.call(int(n[7])), float(n[6]) * unit, true)
			"oval":
				node.draw_set_transform(at + Vector2(n[1], n[2]) * unit, deg_to_rad(float(n[5])), Vector2(float(n[3]), float(n[4])) * unit)
				node.draw_circle(Vector2.ZERO, 1.0, ink.call(int(n[6])), true, -1.0, false)
				node.draw_set_transform(at, 0.0, Vector2.ONE)
			"star":
				node.draw_colored_polygon(star_points(Vector2(n[1], n[2]) * unit, float(n[3]) * unit), ink.call(int(n[4])))
			"spiral":
				for arm: int in range(2):
					var curl := PackedVector2Array()
					for index: int in range(90):
						var t := index / 89.0
						curl.append((Vector2(n[1], n[2]) + Vector2.from_angle(t * TAU * float(n[4]) + PI * arm) * float(n[3]) * (0.12 + 0.88 * t)) * unit)
					node.draw_polyline(curl, ink.call(int(n[6])), float(n[5]) * unit, true)
			"rays":
				for index: int in range(int(n[5])):
					var way := Vector2.from_angle(TAU * index / float(n[5]))
					node.draw_line((Vector2(n[1], n[2]) + way * float(n[3])) * unit, (Vector2(n[1], n[2]) + way * float(n[4])) * unit, ink.call(int(n[7])), float(n[6]) * unit, true)
	node.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func star_points(center: Vector2, radius: float, inner: float = 0.46) -> PackedVector2Array:
	var points := PackedVector2Array()
	for index: int in range(10):
		var reach := radius if index % 2 == 0 else radius * inner
		points.append(center + Vector2.from_angle(-PI / 2 + TAU * index / 10.0) * reach)
	return points


# ── 소인 ──

func _draw_mark(mark: Control) -> void:
	if not _marked:
		return
	var unit := size.x / 100.0
	var red := Color(Ui.POSTBOX, 0.88)
	var center := Vector2(72, 30 if _letter.has("label") else 88) * unit      # 이름이 적힌 우표는 이름을 가리지 않게 위에 찍는다
	mark.draw_set_transform(center, -0.24, Vector2.ONE)
	mark.draw_arc(Vector2.ZERO, 21.0 * unit, 0, TAU, 72, red, 2.0 * unit, true)
	mark.draw_arc(Vector2.ZERO, 14.0 * unit, 0, TAU, 72, red, 1.0 * unit, true)
	mark.draw_colored_polygon(star_points(Vector2.ZERO, 8.0 * unit), red)
	for line: int in range(4):
		var wave := PackedVector2Array()
		for index: int in range(25):
			var t := index / 24.0
			wave.append(Vector2(-22.0 - 44.0 * t, -9.0 + line * 6.0 + sin(t * TAU * 1.5) * 1.8) * unit)
		mark.draw_polyline(wave, red, 1.5 * unit, true)
	mark.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _centered(words: String, at: Vector2, high: int, ink: Color) -> void:
	var font: Font = Ui.font("title")
	var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, high).x
	draw_string(font, at + Vector2(-wide * 0.5, high * 0.35), words, HORIZONTAL_ALIGNMENT_LEFT, -1, high, ink)
