extends "res://scenes/ui/sheet.gd"
## 별에 색칠하기. 물감을 집고 별을 누르면 칠해진다. 별은 차가울수록 붉고 뜨거울수록 푸르다.
## 다 칠하면 온도계 위에 별들이 제 온도대로 늘어서고, 맞는 색이 칸으로 드러난다.

signal done(stars: int)

const Icons := preload("res://src/ui/icons.gd")
const Maker := preload("res://src/content/maker.gd")
const Sfx := preload("res://src/ui/sfx.gd")

const WIDE := 940.0
const STAR := Vector2(176, 236)
const ROUND := 58.0                  ## 별 그림의 반지름
const SCALE_HIGH := 116.0
const COOLEST := 2300.0              ## 온도계의 두 끝(K). 눈금은 몇 배인지로 벌린다
const HOTTEST := 28000.0

var picked := "red"
var painted: Dictionary = {}          ## {별: 물감}

var _main: Node
var _stars: Array
var _kelvins: Dictionary
var _tubes: Dictionary = {}
var _cards: Dictionary = {}           ## {별: [단추, 물감 이름표]}
var _scale: Control
var _act: Button
var _told: Label
var _over := false
var _line: HBoxContainer


func setup_paint(main: Node, stars: Array, kelvins: Dictionary) -> void:
	_main = main
	_stars = stars
	_kelvins = kelvins
	setup(Maker.name_of("paint"), WIDE + 80.0, {"subtitle": Say.t("물감을 집고 별을 눌러요. 차가운 별은 붉고, 뜨거울수록 푸르스름해요.")})
	var line := Ui.row(15)
	line.alignment = BoxContainer.ALIGNMENT_CENTER      # 단추의 글이 긴 말에서는 종이가 넓어진다
	body.add_child(line)
	for id: String in stars:
		line.add_child(_star(id))
	_scale = Control.new()
	_scale.custom_minimum_size = Vector2(WIDE, SCALE_HIGH)
	_scale.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_scale.draw.connect(_draw_scale)
	body.add_child(_scale)
	_line = Ui.row(12)
	body.add_child(_line)
	for paint: String in Maker.PAINTS:
		var tube := Ui.choice(Maker.paint_name(paint), paint == picked, pick.bind(paint))
		tube.custom_minimum_size = Vector2(142, 62)
		tube.icon = _blob(Ui.PAINTS[paint])
		tube.set_meta("paint", paint)
		_tubes[paint] = tube
		_line.add_child(tube)
	_line.add_child(Ui.spring())
	_told = Ui.text("", Ui.BODY, Ui.INK, true)
	_told.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_told.visible = false
	_line.add_child(_told)
	_act = Ui.action(Say.t("다 칠했어요"), _check)
	_act.set_meta("act", "check")
	_act.disabled = true
	_line.add_child(_act)
	keep_in_reach(_line)
	Ui.focus(_cards[stars[0]][0])


## 물감 한 방울
static func _blob(color: Color) -> Texture2D:
	var image := Image.create(30, 30, false, Image.FORMAT_RGBA8)
	for y: int in range(30):
		for x: int in range(30):
			var far := Vector2(x - 14.5, y - 14.5).length()
			image.set_pixel(x, y, Color(color.darkened(0.25) if far > 11.0 else color, clampf(14.0 - far, 0.0, 1.0)))
	return ImageTexture.create_from_image(image)


func _name(id: String) -> String:
	return _main.session.catalog.short_name(id)


func _star(id: String) -> Button:
	var made := Ui.button("", func() -> void: paint(id))
	made.custom_minimum_size = STAR
	made.set_meta("star", id)
	var art := Control.new()
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.position = Vector2(STAR.x * 0.5, 16.0 + ROUND)
	art.draw.connect(_draw_star.bind(art, id))
	made.add_child(art)
	var words := Ui.name_in(_name(id), STAR.x - 16.0, Ui.BODY, true)
	words.position = Vector2(8, ROUND * 2.0 + 26.0)
	words.size = Vector2(STAR.x - 16.0, 52)
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	made.add_child(words)
	var warm := Say.t("%s도") % Ui.thousands(_degrees(id))
	var heat := Ui.text(warm, Ui.BODY, Ui.INK_SOFT)
	heat.position = Vector2(0, STAR.y - 44.0)
	heat.size = Vector2(STAR.x, 30)
	heat.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	made.add_child(heat)
	_cards[id] = [made, art]
	return made


func _degrees(id: String) -> float:
	return snappedf(float(_kelvins[id]) - 273.15, 100.0)


func pick(paint_: String) -> void:
	picked = paint_
	for one: String in _tubes:
		Ui.mark_chosen(_tubes[one], one == paint_)
	Sfx.play("pop", 0.4)


func paint(id: String) -> void:
	if _over:
		return
	painted[id] = picked
	_cards[id][1].queue_redraw()
	Sfx.play("wade", 0.5)
	_act.disabled = painted.size() < _stars.size()


## 연필로 그린 동그라미와 빛살. 칠하면 결이 있는 붓 자국이 찬다
func _draw_star(art: Control, id: String) -> void:
	if painted.has(id):
		var color: Color = Ui.PAINTS[painted[id]]
		art.draw_circle(Vector2.ZERO, ROUND * 0.80, color, true, -1.0, true)
		for step: int in range(7):
			var y := -ROUND * 0.62 + step * ROUND * 0.205
			var half := sqrt(maxf(ROUND * ROUND * 0.60 - y * y, 0.0))
			art.draw_line(Vector2(-half, y + 3.0), Vector2(half, y - 3.0), color.lightened(0.16 if step % 2 == 0 else 0.0), 7.0, true)
	art.draw_arc(Vector2.ZERO, ROUND * 0.80, 0.0, TAU, 48, Ui.INK, 2.5, true)
	for step: int in range(12):
		var way := Vector2.from_angle(step * TAU / 12.0)
		art.draw_line(way * ROUND * 0.90, way * ROUND * (1.10 if step % 2 == 0 else 1.0), Ui.INK, 2.5, true)
	if _over:
		var good: bool = painted[id] == Maker.paint_for(float(_kelvins[id]))
		var spot := Vector2(ROUND * 0.70, -ROUND * 0.90)
		art.draw_circle(spot, 17.0, Ui.AIRBLUE if good else Ui.PAPER, true, -1.0, true)
		art.draw_arc(spot, 17.0, 0.0, TAU, 32, Ui.INK, 2.0, true)
		art.draw_texture_rect(Icons.texture("check" if good else "close", 24, Ui.PAPER if good else Ui.INK), Rect2(spot - Vector2(12, 12), Vector2(24, 24)), false)


func _along(kelvin: float) -> float:
	return 70.0 + (WIDE - 140.0) * log(kelvin / COOLEST) / log(HOTTEST / COOLEST)


## 온도계. 칠하는 동안에는 태양만 적혀 있고, 다 칠하면 색의 칸과 별들의 자리가 드러난다
func _draw_scale() -> void:
	var bar := Rect2(70, 44, WIDE - 140.0, 26)
	var face := Ui.font("text")
	var bold := Ui.font("bold")
	_scale.draw_rect(bar, Ui.STAMP_PAPER)
	if _over:
		var edges: Array = [COOLEST] + Maker.HOTTER + [HOTTEST]
		for index: int in range(4):
			_scale.draw_rect(Rect2(_along(edges[index]), 44, _along(edges[index + 1]) - _along(edges[index]), 26), Ui.PAINTS[Maker.PAINTS[index]])
	_scale.draw_rect(bar, Ui.INK, false, 2.5)
	for words: Array in [[Say.t("차가워요"), 0.0, HORIZONTAL_ALIGNMENT_LEFT], [Say.t("뜨거워요"), WIDE * 0.5, HORIZONTAL_ALIGNMENT_RIGHT]]:
		_scale.draw_string(face, Vector2(words[1], 98), words[0], words[2], WIDE * 0.5, Ui.SMALL, Ui.INK_SOFT)
	var marks: Array = [[Maker.SUN_K, _name("sol"), Maker.paint_name("yellow")]]
	var x := _along(Maker.SUN_K)
	_scale.draw_line(Vector2(x, 36), Vector2(x, 76), Ui.INK, 3.0)
	var sun := "%s  %s" % [marks[0][1], marks[0][2]]
	_scale.draw_string(bold, Vector2(x - 150.0, 28), sun, HORIZONTAL_ALIGNMENT_CENTER, 300.0, Ui.SMALL, Ui.INK)
	if _over:
		for id: String in _stars:
			var at := _along(float(_kelvins[id]))
			_scale.draw_circle(Vector2(at, 57), 9.0, Ui.PAPER, true, -1.0, true)
			_scale.draw_arc(Vector2(at, 57), 9.0, 0.0, TAU, 24, Ui.INK, 2.5, true)


func _check() -> void:
	_over = true
	var right := _stars.filter(func(id: String) -> bool: return painted[id] == Maker.paint_for(float(_kelvins[id]))).size()
	for id: String in _stars:
		_cards[id][1].queue_redraw()
		_cards[id][0].disabled = true
		_cards[id][0].focus_mode = Control.FOCUS_NONE
	_scale.queue_redraw()
	for paint_: String in _tubes:
		_tubes[paint_].visible = false
	subheading.text = Say.t("진짜 별빛은 이 물감보다 훨씬 옅어요. 태양도 우주에서 보면 하얘요.")
	_told.text = Say.t("다섯 개 가운데 %d개를 맞혔어요!") % right
	_told.visible = true
	_line.move_child(_told, 0)
	Sfx.play("good" if right >= 3 else "miss", 0.6)
	_line.remove_child(_act)
	_act.queue_free()
	_act = Ui.action(Say.t("붓 내려놓기"), func() -> void:
		_main.close_sheet()
		if Maker.right_stars(right) == 0:
			_main.toast(Say.t("셋부터 별을 받아요. 게시판에서 다시 칠해 봐요."))
		done.emit(Maker.right_stars(right)))
	_act.set_meta("act", "done")
	_line.add_child(_act)
	Ui.focus(_act)
