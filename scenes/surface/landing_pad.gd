extends Node3D
## 착륙장: 커다란 소인(우체국 도장)이 찍힌 둥근 점토판. 도장에는 그 세계의 이름이 둘러 쓰인다.

const Say := preload("res://src/core/say.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const PadShader := preload("res://scenes/surface/shaders/pad.gdshader")
const RADIUS := 10.8
const PIXELS := 1024

var reads := ""                    ## 지금 도장에 둘러 쓰인 이름

var _paint: ShaderMaterial
var _marks: Dictionary = {}        ## 이름 → 굳힌 도장
var _wants := ""


func setup(place_name: String) -> void:
	var body := MeshInstance3D.new()
	body.mesh = _slab()
	_paint = ShaderMaterial.new()
	_paint.shader = PadShader
	_paint.set_shader_parameter("radius", RADIUS)
	body.material_override = _paint
	add_child(body)
	wear(place_name)


## 도장에 다른 이름을 둘러 쓴다. 한 번 굳힌 이름은 바로 바뀐다
func wear(place_name: String) -> void:
	_wants = place_name
	if not _marks.has(place_name):
		if DisplayServer.get_name() != "headless":
			await _print_mark(place_name)
		if _wants != place_name or not is_inside_tree():
			return                        # 굳히는 사이에 다른 이름을 달라고 했다
	if _marks.has(place_name):
		_paint.set_shader_parameter("mark", _marks[place_name])
	reads = place_name


## 가장자리가 둥근 판. 한가운데가 y=0.55
static func _slab() -> ArrayMesh:
	var outline: Array = [Vector2(0.0, 0.55), Vector2(RADIUS * 0.5, 0.55), Vector2(RADIUS - 0.75, 0.55)]
	for step: int in range(1, 9):
		var turn := PI * 0.5 * step / 8.0
		outline.append(Vector2(RADIUS - 0.75 + sin(turn) * 0.75, 0.55 - 0.75 + cos(turn) * 0.75))
	outline.append(Vector2(RADIUS, -1.6))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var around := 96
	for index: int in range(outline.size()):
		var here: Vector2 = outline[index]
		var before: Vector2 = outline[maxi(index - 1, 0)]
		var after: Vector2 = outline[mini(index + 1, outline.size() - 1)]
		var along := (after - before).normalized()
		var out := Vector2(-along.y, along.x)
		if out.y < 0.0 and out.x < 0.0:
			out = -out
		for sector: int in range(around + 1):
			var turn := TAU * sector / around
			tool.set_normal(Vector3(cos(turn) * out.x, out.y, sin(turn) * out.x).normalized())
			tool.add_vertex(Vector3(cos(turn) * here.x, here.y, sin(turn) * here.x))
	for ring: int in range(outline.size() - 1):
		for sector: int in range(around):
			var a := ring * (around + 1) + sector
			var b := a + around + 1
			for step: int in [a, b + 1, a + 1, a, b, b + 1]:
				tool.add_index(step)
	return tool.commit()


## 도장 무늬를 한 번만 그려 텍스처로 굳힌다(작은 글씨가 멀리서도 깔끔하게 밉맵을 만든다).
func _print_mark(place_name: String) -> void:
	var view := SubViewport.new()
	view.size = Vector2i(PIXELS, PIXELS)
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	var sheet := Control.new()
	sheet.size = Vector2(PIXELS, PIXELS)
	sheet.draw.connect(draw_mark.bind(sheet, place_name))
	view.add_child(sheet)
	add_child(view)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	if not is_instance_valid(view) or not is_inside_tree():
		return
	var image := view.get_texture().get_image()
	image.generate_mipmaps()
	_marks[place_name] = ImageTexture.create_from_image(image)
	view.queue_free()


static func draw_mark(sheet: Control, place_name: String) -> void:
	var middle := Vector2.ONE * PIXELS * 0.5
	var ink := Color.WHITE
	sheet.draw_arc(middle, 468.0, 0, TAU, 160, ink, 15.0, true)
	sheet.draw_arc(middle, 440.0, 0, TAU, 160, ink, 5.0, true)
	sheet.draw_arc(middle, 300.0, 0, TAU, 128, ink, 6.0, true)
	_circle_text(sheet, Say.t("별빛 우체국"), 344.0, -PI * 0.5, 84, false)
	_circle_text(sheet, place_name, 398.0, PI * 0.5, 76, true)
	for side: float in [-1.0, 1.0]:
		var star := PackedVector2Array()
		for index: int in range(10):
			var turn := -PI * 0.5 + PI * index / 5.0
			star.append(middle + Vector2(side * 370.0, 0) + Vector2(cos(turn), sin(turn)) * (30.0 if index % 2 == 0 else 13.0))
		sheet.draw_colored_polygon(star, ink)
	# 봉투
	var wide := 176.0
	var tall := 118.0
	var corners := PackedVector2Array([middle + Vector2(-wide, -tall), middle + Vector2(wide, -tall), middle + Vector2(wide, tall),
			middle + Vector2(-wide, tall), middle + Vector2(-wide, -tall)])
	sheet.draw_polyline(corners, ink, 17.0, true)
	for corner: Vector2 in corners:
		sheet.draw_circle(corner, 8.5, ink)
	sheet.draw_polyline(PackedVector2Array([corners[0], middle + Vector2(0, 26), corners[1]]), ink, 17.0, true)


## 원을 따라 글자를 돌려 쓴다. 아래쪽 글은 바깥에서 안으로 뒤집어 바로 읽히게 한다.
static func _circle_text(sheet: Control, words: String, radius: float, center: float, size: int, bottom: bool) -> void:
	var face: Font = Ui.font("title")
	var widths: Array = []
	var total := 0.0
	for letter: String in words:
		var wide := face.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 7.0
		widths.append(wide)
		total += wide
	var room := radius * 2.46      # 양옆의 별에 닿지 않는 데까지
	if total > room:
		_circle_text(sheet, words, radius, center, int(size * room / total), bottom)
		return
	var way := -1.0 if bottom else 1.0
	var turn := center - way * total / radius * 0.5
	for index: int in range(words.length()):
		var half: float = widths[index] * 0.5
		turn += way * half / radius
		var at := Vector2.ONE * PIXELS * 0.5 + Vector2(cos(turn), sin(turn)) * radius
		sheet.draw_set_transform(at, turn + (-PI * 0.5 if bottom else PI * 0.5))
		sheet.draw_string(face, Vector2(-half + 3.0, 0), words[index], HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color.WHITE)
		turn += way * half / radius
	sheet.draw_set_transform(Vector2.ZERO)
