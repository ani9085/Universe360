extends RefCounted
## 색과 무늬를 고르는 작은 네모들. 고른 것은 테두리와 표시(점)로 함께 알린다.

const Goods := preload("res://src/content/goods.gd")
const Papers := preload("res://src/content/papers.gd")
const Skins := preload("res://scenes/inside/skins.gd")
const Icons := preload("res://src/ui/icons.gd")
const Ui := preload("res://src/ui/ui_kit.gd")


static func _tile(side: Vector2, chosen: bool, callback: Callable) -> Button:
	var made := Ui.button("", callback)
	made.custom_minimum_size = side
	for state: String in ["normal", "hover", "pressed"]:
		var skin := Ui.outline(Ui.AIRBLUE if chosen else (Ui.INK_SOFT if state == "hover" else Ui.PAPER_EDGE), 0, 0, 5 if chosen else 2, Ui.STAMP_PAPER)
		skin.set_corner_radius_all(6)
		made.add_theme_stylebox_override(state, skin)
	return made


static func _inset(made: Button, chosen: bool) -> Rect2:
	var rim := 9.0 if chosen else 4.0
	return Rect2(Vector2.ONE * rim, made.custom_minimum_size - Vector2.ONE * rim * 2.0)


static func _mark(made: Button, ink: Color) -> void:
	var tick := Ui.icon("check", minf(made.custom_minimum_size.x * 0.46, 30.0), Ui.INK if ink.get_luminance() > 0.35 else Ui.PAPER)
	tick.position = (made.custom_minimum_size - tick.custom_minimum_size) * 0.5
	tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.add_child(tick)


## 칠 하나
static func paint(number: int, chosen: bool, callback: Callable, side: float) -> Button:
	var made := _tile(Vector2(side, side), chosen, callback)
	var spot := Panel.new()
	spot.add_theme_stylebox_override("panel", Ui.box(Goods.ink(number), 0, 0, 3))
	var room := _inset(made, chosen)
	spot.position = room.position
	spot.size = room.size
	spot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.add_child(spot)
	if chosen:
		_mark(made, Goods.ink(number))
	made.set_meta("paint", number)
	return made


## 땅에서 판 재료로 하는 칠. 가진 수를 함께 적는다
static func stuff(number: int, have: int, chosen: bool, callback: Callable, side: float) -> Button:
	var made := _tile(Vector2(side, side + 22.0), chosen, callback)
	var room := _inset(made, chosen)
	var spot := Panel.new()
	spot.add_theme_stylebox_override("panel", Ui.box(Goods.ink(number), 0, 0, 3))
	spot.position = room.position
	spot.size = Vector2(room.size.x, room.size.y - 26.0)
	spot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.add_child(spot)
	var art := TextureRect.new()
	art.texture = Icons.thing("stuff_" + Goods.stuff_of(number))
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.position = spot.position + Vector2(6, 2)
	art.size = spot.size - Vector2(12, 4)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.add_child(art)
	var many := Ui.text(str(have), Ui.SMALL, Ui.INK if have > 0 or chosen else Ui.INK_SOFT, chosen)
	many.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	many.position = Vector2(0, made.custom_minimum_size.y - 34.0 - (4.0 if chosen else 0.0))
	many.size = Vector2(made.custom_minimum_size.x, 26)
	made.add_child(many)
	made.set_meta("paint", number)
	return made


## 포장지 하나. 지금 칠한 색 위에 찍힌 모습 그대로 보인다
static func paper(ink: int, number: int, chosen: bool, callback: Callable, side: float) -> Button:
	var made := _tile(Vector2(side, side), chosen, callback)
	var room := _inset(made, chosen)
	var art := TextureRect.new()
	art.texture = Skins.swatch(ink, number)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_SCALE
	art.position = room.position
	art.size = room.size
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.add_child(art)
	if chosen:
		_mark(made, Goods.ink(ink))
	made.tooltip_text = Papers.name_of(number)
	made.set_meta("paper", number)
	return made
