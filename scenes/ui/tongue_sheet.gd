extends "res://scenes/ui/sheet.gd"
## 이곳의 말: 어떻게 말하는지, 여태 배운 낱말, 지구에 있는 비슷한 말. 말은 모두 이 게임에서 지어냈다.

const Schema := preload("res://src/contracts/schema.gd")
const Alien := preload("res://src/content/alien.gd")
const Utter := preload("res://scenes/ui/utter.gd")
const Line := preload("res://scenes/ui/alien_line.gd")
const Hearing := preload("res://src/content/hearing.gd")

const WIDE := 1040.0

var _how: Dictionary = {}
var _place_id := ""
var _utter: Node


func setup_tongue(main: Node, place: String) -> void:
	_place_id = place
	_how = Alien.tongue(place)
	var session: RefCounted = main.session
	var book := lexicon(session, place)
	var known := book.filter(func(entry: Dictionary) -> bool: return entry["known"])
	setup(_how["name"], WIDE + 80.0, {"subtitle": Say.t("%s의 %s 말") % [session.worlds.title(place), session.worlds.species(place)], "scroll": 800.0})
	_utter = Utter.new()
	add_child(_utter)
	body.add_child(Ui.para(_how["about"], WIDE, Ui.HEAD - 4))
	body.add_child(Ui.gap(10))
	body.add_child(Ui.text(Say.t("배운 낱말 %d개") % known.size(), Ui.BODY, Ui.INK, true))
	if known.is_empty():
		body.add_child(Ui.para(Say.t("이웃과 인사하면 첫 낱말을 배워요."), WIDE, Ui.BODY, Ui.INK_SOFT))
	else:
		var words := Line.new()
		words.setup(WIDE - 30.0)
		words.write({"words": known, "joined": false}, _how, 36.0)
		words.add_theme_constant_override("h_separation", 34)
		words.asked.connect(func(word: Dictionary) -> void: _utter.play(Alien.phrase(place, [word]), _how["voice"]))
		body.add_child(words)
		body.add_child(Ui.text(Say.t("낱말을 누르면 소리가 나요. 친해질수록 아는 낱말이 늘어요."), Ui.SMALL, Ui.INK_SOFT))
	body.add_child(Ui.gap(14))
	_heard(int(Schema.bond_of(session.state(), place)["heard"]), book)
	body.add_child(Ui.gap(14))
	body.add_child(Ui.text(Say.t("지구에도 이런 말이 있어요"), Ui.BODY, Ui.INK, true))
	body.add_child(Ui.para(_how["earth"], WIDE))
	body.add_child(Ui.gap(8))
	body.add_child(Ui.para(Say.t("이웃의 말과 글자는 이 게임에서 지어냈어요. 지구 이야기는 진짜예요."), WIDE, Ui.SMALL, Ui.INK_SOFT))


## 번역기 없이 알아들은 말. 글자를 누르면 다시 들린다.
func _heard(count: int, book: Array) -> void:
	body.add_child(Ui.text(Say.t("번역기 없이 알아들은 말 %d개") % count, Ui.BODY, Ui.INK, true))
	if count == 0:
		body.add_child(Ui.para(Say.t("아는 낱말이 늘면, 이웃이 그 낱말만으로 말을 걸어와요."), WIDE, Ui.BODY, Ui.INK_SOFT))
		return
	var pairs := GridContainer.new()
	pairs.columns = 2
	pairs.add_theme_constant_override("h_separation", 40)
	pairs.add_theme_constant_override("v_separation", 14)
	body.add_child(pairs)
	for line: Array in Hearing.lines(_place_id).slice(0, count):
		var wide := (WIDE - 70.0) / 2.0
		var one := Ui.column(4)
		one.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		var letters := Line.new()
		letters.setup(wide)
		letters.write(Hearing.told(_place_id, line[0], book), _how, 26.0, [], false)
		letters.asked.connect(func(word: Dictionary) -> void: _utter.play(Alien.phrase(_place_id, [word]), _how["voice"]))
		one.add_child(letters)
		one.add_child(Ui.letter(Say.t(line[1]), wide, 28))
		pairs.add_child(one)


static func lexicon(session: RefCounted, place: String) -> Array:
	var state: Dictionary = session.state()
	return Alien.lexicon(place, session.worlds.neighbours(place, session.captain_id()), Schema.bond_of(state, place)["greeted"], session.bond.level(state, place))
