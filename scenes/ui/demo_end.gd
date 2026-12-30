extends "res://scenes/ui/homecoming.gd"
## 체험판의 끝 장면. 봉투에 모인 그림 세 장과 아직 빈 자리들을 보여 주고, 다음에 만날 이웃들의 우표를 늘어놓는다.

signal left                              ## 첫 화면으로 돌아가기

const FaceStamp := preload("res://scenes/ui/face_stamp.gd")
const Neighbours := preload("res://scenes/surface/neighbours.gd")
const Treasures := preload("res://src/content/treasures.gd")
const Demo := preload("res://src/core/demo.gd")

const NEXT := 5                          ## 보여 줄 다음 이웃의 수
const SMALLER := 0.60
const SEAT := Vector2(31, 30)

var _seats: Control                      ## 아직 비어 있는 자리
var _open := 0.0


func _plan() -> void:
	_seats = Control.new()
	_seats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_seats.visible = false
	_seats.draw.connect(_draw_seats)
	_turner.add_child(_seats)
	_beats = [
		[2.6, func() -> void:
			_tell(Say.t("기억나요? 서윤이 맡긴 첫 편지의 봉투예요."))
			Sfx.play("letter")],
		[1.0, func() -> void: _flip()],
	]
	for number: int in range(_back.pictures.size()):
		_beats.append([1.9 if number == 0 else 1.3, _draw_one.bind(number, 1.4 if number == 0 else 0.8)])
	_beats.append([0.9, func() -> void:
		_seats.visible = true
		_tell(Say.t("아직 %d곳의 이웃이 그림을 남길 자리가 비어 있어요.") % _empty())])
	for number: int in range(_empty()):
		_beats.append([0.12, func() -> void:
			_open = number + 1.0
			_seats.queue_redraw()
			_ring(number)])
	_beats.append([1.9, Callable(self, "queue_redraw")])
	_beats.append([0.0, _finish])


func _empty() -> int:
	return _session.worlds.picture_count() - _back.pictures.size()


## 빈 자리는 연필로 그린 점선 동그라미다
func _draw_seats() -> void:
	for number: int in range(int(_open)):
		var at: Vector2 = _back.spot(_back.pictures.size() + number)
		for dash: int in range(10):
			var from := TAU * dash / 10.0
			_seats.draw_arc(at, SEAT.y * 0.5 * TIMES, from, from + TAU / 18.0, 4, Color(Ui.INK_SOFT, 0.55), 2.4, true)


func _finish() -> void:
	_over = true
	Demo.over = true
	_tell("")
	var small := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	var time := 0.0 if Ui.Settings.value("calm") else 0.6
	small.tween_property(_turner, "scale", Vector2.ONE * SMALLER, time)
	small.tween_property(_turner, "position:y", 40.0 - _turner.size.y * (1.0 - SMALLER) * 0.5, time)
	var page := Ui.column(20 if _grown(100) < 110 else 12)
	page.alignment = BoxContainer.ALIGNMENT_CENTER
	page.position = Vector2(260, 446)
	page.size = Vector2(STAGE.x - 520, 594)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(page)
	page.add_child(_stamps())
	var post: Dictionary = _session.worlds.letter(Demo.LETTERS)
	page.add_child(_said(Say.t("다음 편지는 %s에 사는 %s에게 가요. '%s'") % [Say.named(_names.call(post["to"])), post["to_name"], post["title"]], Ui.HEAD, "letter"))
	page.add_child(Ui.gap(2))
	page.add_child(_said(Say.t("체험판은 여기까지예요. 함께 배달해 줘서 고마워요."), Ui.TITLE, "title"))
	page.add_child(_said(Say.t("지금까지 한 배달은 정식 게임에서 그대로 이어져요."), Ui.BODY, "text"))
	var acts := Ui.row(16)
	acts.alignment = BoxContainer.ALIGNMENT_CENTER
	var stay := Ui.action(Say.t("마을을 더 둘러보기"), close, _grown(24))
	acts.add_child(stay)
	acts.add_child(Ui.button(Say.t("첫 화면으로"), func() -> void: left.emit(), _grown(24)))
	page.add_child(acts)
	Ui.enter(page, time * 0.6)
	Ui.focus(stay)


func _said(words: String, size_: int, kind: String) -> Label:
	var label := Ui.text(words, _grown(size_), Ui.PAPER)
	label.add_theme_font_override("font", Ui.font(kind))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


## 다음에 만날 이웃들. 편지를 받을 차례대로 우표 한 장씩
func _stamps() -> Control:
	var line := Ui.row(34)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	for number: int in range(Demo.LETTERS, Demo.LETTERS + NEXT):
		var post: Dictionary = _session.worlds.letter(number)
		var place: String = post["to"]
		var people: Array = _session.worlds.neighbours(place)
		var who := 0
		for index: int in range(people.size()):
			if people[index]["name"] == post["to_name"]:
				who = index
		var one := Ui.column(8)
		var stamp := FaceStamp.new().setup(132.0)
		stamp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		one.add_child(stamp)
		stamp.show_face(place, Neighbours.figure_of(place, who, people[who]), Treasures.of(_session, place)["inks"])
		var name_ := Ui.text("%s · %s" % [_names.call(place), post["to_name"]], _grown(Ui.SMALL), Ui.PAPER)
		name_.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		one.add_child(name_)
		line.add_child(one)
	return line
