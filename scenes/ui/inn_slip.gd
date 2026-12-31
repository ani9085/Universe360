extends "res://scenes/ui/sheet.gd"
## 마을의 집 안에서 펴는 작은 종이. 주인의 말, 물건에 얽힌 이야기, 방금 잡은 포장지를 한 장씩 보여 준다. 방은 종이 위에 그대로 보인다.

const Speech := preload("res://scenes/ui/speech.gd")
const TongueSheet := preload("res://scenes/ui/tongue_sheet.gd")
const Thumbs := preload("res://scenes/inside/thumbs.gd")
const Skins := preload("res://scenes/inside/skins.gd")
const Goods := preload("res://src/content/goods.gd")
const Papers := preload("res://src/content/papers.gd")
const Alien := preload("res://src/content/alien.gd")
const Icons := preload("res://src/ui/icons.gd")

const WIDE := 1080.0
const ART := 150.0
const SIDE := 200.0

var speech: Label
var _room: Control


func _begin(room: Control, title: String, art: Control) -> VBoxContainer:
	_room = room
	setup("", WIDE, {"side": "bottom", "shade": false, "head": false})
	var line := Ui.row(28)
	body.add_child(line)
	if art != null:
		art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(art)
	var told := Ui.column(8)
	told.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	told.custom_minimum_size.x = _words_wide(art)
	told.add_child(Ui.title(title, Ui.HEAD))
	line.add_child(told)
	var done := Ui.action(Say.t("알겠어요"), close)
	done.custom_minimum_size.x = SIDE
	done.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(done)
	Ui.focus(done)
	resized.connect(_give_way)
	panel.resized.connect(_give_way)
	return told


func _exit_tree() -> void:
	if is_instance_valid(_room):
		_room.clear_area = Rect2(0, 0, 1, 1)


static func _words_wide(art: Control) -> float:
	return WIDE - 80.0 - SIDE - 28.0 - (ART + 28.0 if art != null else 0.0)


## 종이가 덮는 만큼 방을 위로 올려 보인다. 휴대폰에서는 종이가 커서, 방이 너무 작아지지 않게 바닥 앞쪽은 덮이게 둔다
func _give_way() -> void:
	if is_inside_tree() and is_instance_valid(_room) and panel.get_global_rect().size.y > 10.0:
		_room.clear_area = Rect2(0, 0.01, 1, clampf(panel.get_global_rect().position.y / get_viewport_rect().size.y - 0.02, 0.8, 1.0))


## 주인의 말. 이곳 말로 소리 내고 자막을 붙인다
func setup_host(session: RefCounted, room: Control, place: String, person: Dictionary, words: String) -> Control:
	var told := _begin(room, person["name"], null)
	speech = Speech.new()
	speech.setup(person["name"], _words_wide(null), 26)
	told.add_child(speech)
	var how := Alien.tongue(place)
	if how.is_empty():
		speech.say(words)
	else:
		speech.say_in(Alien.speak(place, Say.source(words), TongueSheet.lexicon(session, place)), how, words)
	return self


## 물건 하나와 그 이야기
func setup_thing(room: Control, title: String, words: String, design: Dictionary) -> Control:
	var art := Thumbs.rect(ART)
	var told := _begin(room, title, art)
	told.add_child(Ui.para(words, _words_wide(art), 24))
	var shots := Thumbs.new()
	add_child(shots)
	shots.show_in(art, design)
	return self


## 잡은 포장지. why 는 여기서 얼마나 높이 뛰는지
func setup_paper(room: Control, number: int, why: String) -> Control:
	var art := TextureRect.new()
	art.texture = Skins.picture(Papers.own_ink(number), number)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_SCALE
	art.custom_minimum_size = Vector2(ART, ART)
	var told := _begin(room, Papers.name_of(number), art)
	told.add_child(Ui.para(Say.t("새 포장지예요. 내 별의 집 벽과 바닥, 가구에 바를 수 있어요."), _words_wide(art), 24))
	if not why.is_empty():
		told.add_child(Ui.para(why, _words_wide(art), Ui.BODY, Ui.INK_SOFT))
	return self
