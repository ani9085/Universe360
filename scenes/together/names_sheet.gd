extends "res://scenes/ui/sheet.gd"
## 이름표 만들기. 고무 도장의 띠 두 개를 돌려 낱말을 고른다. 글을 적는 칸은 없다.
## 고른 이름은 같이 노는 친구의 화면과 순위표에 나온다(src/content/nicknames.gd).

const Settings := preload("res://src/ui/settings.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Nicknames := preload("res://src/content/nicknames.gd")
const Portrait := preload("res://scenes/ui/portrait.gd")
const NamePlate := preload("res://scenes/together/name_plate.gd")
const WordBand := preload("res://scenes/together/word_band.gd")

var _main: Node
var _back: Callable
var _mood := 0
var _thing := 0
var _bands: Dictionary = {}
var _plate: Control
var _portrait: Control


## back: 이 종이를 접으면 다시 펼칠 것
func setup_names(main: Node, hero: String, back: Callable) -> void:
	_main = main
	_back = back
	var badge: int = Settings.value("badge")
	if not Nicknames.known(badge):
		badge = Nicknames.any()
	_mood = badge / Nicknames.STEP
	_thing = badge % Nicknames.STEP
	setup(Say.t("이름표 만들기"), 1000, {"whole": true})
	body.add_child(Ui.para(Say.t("띠를 돌려 낱말 두 개를 맞춰요. 친구의 화면에는 친구가 쓰는 말로 보여요."), 900.0))
	var line := Ui.row(44)
	body.add_child(line)
	var left := Ui.column(6)
	left.custom_minimum_size.x = 330.0
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	_portrait = Portrait.new()
	_portrait.setup(hero, {"size": Vector2(220, 226), "look": {"helmet": false}, "yaw": 10.0})
	_portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	left.add_child(_portrait)
	_plate = NamePlate.new().setup("", 330.0, 30)
	_plate.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	left.add_child(_plate)
	line.add_child(left)
	var right := Ui.column(18)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(right)
	var belts := Ui.row(14)
	belts.alignment = BoxContainer.ALIGNMENT_CENTER
	var order := ["thing", "mood"] if Say.tongue in Nicknames.THING_FIRST else ["mood", "thing"]
	for part: String in order:
		var mood: bool = part == "mood"
		var band: Control = WordBand.new().setup(Nicknames.moods() if mood else Nicknames.things(), _mood if mood else _thing, 262.0,
				func(index: int) -> String: return Nicknames.mood(index, _thing) if mood else Nicknames.thing(index))
		band.turned.connect(func(index: int) -> void:
			if mood:
				_mood = index
			else:
				_thing = index
				_bands["mood"].queue_redraw()          # 이름이 바뀌면 꾸미는 말의 꼴도 바뀐다
			_show()
		)
		_bands[part] = band
		belts.add_child(band)
	right.add_child(belts)
	var acts := Ui.row(14)
	acts.alignment = BoxContainer.ALIGNMENT_CENTER
	var wear := Ui.action(Say.t("이 이름표 달기"), _wear, 24)
	acts.add_child(wear)
	acts.add_child(Ui.button(Say.t("아무거나 돌리기"), _shuffle, 24))
	right.add_child(acts)
	if Nicknames.known(int(Settings.value("badge"))):
		var off := Ui.link(Say.t("이름표 떼기"), _take_off, Ui.SMALL)
		off.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		right.add_child(off)
	_show()
	Ui.focus(wear)


func _show() -> void:
	_plate.write(Nicknames.read(Nicknames.make(_mood, _thing)))


func _shuffle() -> void:
	var badge := Nicknames.any()
	_mood = badge / Nicknames.STEP
	_thing = badge % Nicknames.STEP
	_bands["mood"].roll_to(_mood, 9)
	_bands["thing"].roll_to(_thing, -11)
	_show()
	Sfx.play("open", 0.6)
	_portrait.figure.hop(0.6)


func _wear() -> void:
	_keep(Nicknames.make(_mood, _thing))
	Sfx.play("stamp")
	close()


func _take_off() -> void:
	_keep(Nicknames.NONE)
	close()


func _keep(badge: int) -> void:
	Settings.set_value("badge", badge)
	_main.link.choose_badge(badge)


func close() -> void:
	_back.call()
