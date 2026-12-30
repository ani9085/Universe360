extends Control
## 그림 엽서의 앞면. 위에 사진, 아래에 행성의 이름과 보낸 이의 우표, 그 밑에 행성을 짜 넣은 무늬 띠가 있다.
## 화면에 놓는 종이가 아니라 그림으로 찍어 내는 것이라, 크기를 점으로 정해 둔다. 메신저가 그림을 줄여도 띠가 읽히는 크기다.

const Ui := preload("res://src/ui/ui_kit.gd")
const Say := preload("res://src/core/say.gd")
const Ribbon := preload("res://src/ui/ribbon.gd")
const Weave := preload("res://src/home/weave.gd")
const Stamp := preload("res://scenes/ui/stamp.gd")
const Stripes := preload("res://scenes/ui/stripes.gd")
const Portrait := preload("res://scenes/ui/portrait.gd")

const WIDE := 1440
const PHOTO := Rect2i(30, 44, 1380, 776)
const RIBBON_TOP := 1012
const RIBBON_LEFT := (WIDE - (Weave.ACROSS + 2) * Ribbon.CELL) / 2
const STAMP := 184.0
const THUMB := Vector2i(368, 207)

var high := 0


## made: photo(Image), title, under(줄 목록), hero, date, words(짜 넣을 바이트), foot
func setup(made: Dictionary) -> Control:
	theme = Ui.theme()
	var ribbon := Ribbon.image(made["words"])
	high = RIBBON_TOP + ribbon.get_height() + 58
	size = Vector2(WIDE, high)
	custom_minimum_size = size
	var stripes := Stripes.new()
	stripes.size = Vector2(WIDE, 16)
	add_child(stripes)
	_put_picture(made["photo"], Rect2(PHOTO))
	_put_picture(ribbon, Rect2(Vector2(RIBBON_LEFT, RIBBON_TOP), ribbon.get_size()))
	var left := 46.0
	var room := WIDE - left - STAMP - 280.0
	var title := Ui.title(made["title"], Ui.fitted(made["title"], "title", 62, room))
	title.position = Vector2(left, PHOTO.end.y + 14)
	title.size = Vector2(room, 82)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(title)
	var down := PHOTO.end.y + 98.0
	for line: String in made["under"]:
		var words := Ui.text(line, Ui.fitted(line, "text", 28, room), Ui.INK_SOFT)
		words.position = Vector2(left, down)
		add_child(words)
		down += 41.0
	_put_stamp(made["hero"])
	_put_mark(made["date"])
	var foot := Ui.text(made["foot"], Ui.fitted(made["foot"], "text", 25, WIDE - left * 2.0), Ui.INK_SOFT)
	foot.position = Vector2(left, RIBBON_TOP + ribbon.get_height() + 8)
	foot.size = Vector2(WIDE - left * 2.0, 36)
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(foot)
	return self


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Ui.STAMP_PAPER)


func _put_picture(image: Image, room: Rect2) -> void:
	var art := TextureRect.new()
	art.texture = ImageTexture.create_from_image(image)
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if room.size == Vector2(image.get_size()) else CanvasItem.TEXTURE_FILTER_LINEAR
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.position = room.position
	art.size = room.size
	add_child(art)


## 보낸 집배원의 얼굴 우표. 사진 귀퉁이에 걸쳐 붙는다
func _put_stamp(hero: String) -> void:
	var paper := Control.new()
	paper.size = Vector2(STAMP, round(STAMP * 1.16))
	paper.position = Vector2(WIDE - 62.0 - STAMP, PHOTO.end.y - 66.0)
	paper.pivot_offset = paper.size * 0.5
	paper.rotation_degrees = 2.5
	var edge := STAMP * 0.085
	paper.draw.connect(func() -> void:
		var points: PackedVector2Array = Stamp._perforated(paper.size)
		paper.draw_colored_polygon(Stamp._shifted(points, Vector2(0, 4)), Color(Ui.NIGHT, 0.24))
		paper.draw_colored_polygon(points, Ui.STAMP_PAPER)
		paper.draw_rect(Rect2(edge, edge, paper.size.x - edge * 2.0, paper.size.y - edge * 2.0), Ui.PAINT_BLUE)
	)
	add_child(paper)
	var face := Portrait.new()
	face.setup(hero, {"size": paper.size - Vector2.ONE * edge * 2.0, "look": {"helmet": false}, "yaw": 14.0})
	face.position = Vector2.ONE * edge
	face.size = paper.size - Vector2.ONE * edge * 2.0
	paper.add_child(face)


## 부친 날이 적힌 소인
func _put_mark(date: String) -> void:
	var mark := Control.new()
	mark.size = Vector2(300, 170)
	mark.position = Vector2(WIDE - 62.0 - STAMP - 196.0, PHOTO.end.y + 12.0)
	mark.rotation_degrees = -7.0
	mark.draw.connect(func() -> void:
		var middle := Vector2(80, 80)
		var ink := Color(Ui.AIRBLUE, 0.9)
		mark.draw_arc(middle, 74.0, 0.0, TAU, 64, ink, 4.0, true)
		mark.draw_arc(middle, 58.0, 0.0, TAU, 64, ink, 2.0, true)
		var font := Ui.font("title")
		var wide := font.get_string_size(date, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		mark.draw_string(font, middle + Vector2(-wide * 0.5, 7), date, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, ink)
		for index: int in range(4):
			var line := PackedVector2Array()
			for step: int in range(25):
				line.append(Vector2(152.0 + step * 5.6, 44.0 + index * 24.0 + sin(step * 0.62) * 5.0))
			mark.draw_polyline(line, ink, 3.4, true)
	)
	add_child(mark)


## 그림으로 찍는다. host 는 잠깐 달아 둘 마디
func develop(host: Node) -> Image:
	var room := SubViewport.new()
	room.size = Vector2i(WIDE, high)
	room.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	room.add_child(self)
	host.add_child(room)
	for _frame: int in range(4):
		await RenderingServer.frame_post_draw
	var image := room.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	room.queue_free()
	return image


## 받은 그림에서 사진 자리만 작게 오려 낸다. look 은 weave.gd 의 look(). 자리가 그림을 벗어나면 null
static func crop(image: Image, look: Dictionary) -> Image:
	var part: float = look["step"] / Ribbon.CELL
	var corner: Vector2 = look["eye"] - Vector2(RIBBON_LEFT + (1.0 + Weave.EYE * 0.5) * Ribbon.CELL, RIBBON_TOP + (1.0 + Weave.EYE * 0.5) * Ribbon.CELL) * part
	var clean := Vector2(PHOTO.size.y - 72, PHOTO.size.y - 72) * Vector2(16.0 / 9.0, 1.0)          # 우표가 걸친 아래쪽은 뺀다
	var room := Rect2i(Vector2i(corner + (Vector2(PHOTO.position) + Vector2((PHOTO.size.x - clean.x) * 0.5, 0.0)) * part), Vector2i(clean * part))
	if room.size.x < 40 or not Rect2i(Vector2i.ZERO, image.get_size()).encloses(room):
		return null
	var out := image.get_region(room)
	out.convert(Image.FORMAT_RGB8)
	out.resize(THUMB.x, THUMB.y, Image.INTERPOLATE_TRILINEAR if room.size.x > THUMB.x * 2 else Image.INTERPOLATE_BILINEAR)
	return out
