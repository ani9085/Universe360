extends "res://scenes/ui/sheet.gd"
## 놀이 보따리. 지구의 마당 놀이 여덟 가지를 우표처럼 늘어놓고, 고른 놀이가 어떤 놀이인지 알려 준다.
## 어느 행성에서나 펼칠 수 있고, 떨어지고 튀는 것은 그곳의 진짜 중력을 따른다. 딴 별은 곳마다 따로 남는다.

signal wants_game(id: String)

const Yard := preload("res://src/content/yard.gd")
const Plays := preload("res://src/content/plays.gd")
const Games := preload("res://scenes/games/registry.gd")
const Icons := preload("res://src/ui/icons.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Stamp := preload("res://scenes/ui/stamp.gd")
const WIDE := 134.0
const TALL := 142.0
const NAME := 60.0
const WORDS := 640.0

static var _last := ""              ## 마지막에 고른 놀이. 다시 펼치면 거기서 시작한다

var _main: Node
var _where := ""
var _ids: Array = []
var _chosen := 0
var _cards: Array[Button] = []
var _over: Array[float] = []
var _kind: Label
var _name: Label
var _about: Label
var _stars: HBoxContainer
var _go: Button


func setup_bundle(main: Node, place: String) -> void:
	_main = main
	_where = place
	var session: RefCounted = main.session
	# 이웃이 늘 하는 놀이가 이 가운데 있으면 뺀다. 그건 이웃에게 말을 걸어 한다
	_ids = Yard.BUNDLE.filter(func(id: String) -> bool: return Games.has(id) and id != session.worlds.game(place))
	setup(Say.t("놀이 보따리"), 8.0 * WIDE + 7.0 * 14.0 + 80.0, {"subtitle": Say.t("집배원들이 지구 마당에서 하던 놀이예요. 별마다 중력이 달라서 할 때마다 새로워요.")})
	var line := Ui.row(14)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(line)
	for index: int in range(_ids.size()):
		var card := _card(index)
		_cards.append(card)
		_over.append(0.0)
		line.add_child(card)
	var under := Ui.row(40)
	body.add_child(under)
	var words := Ui.column(4)
	words.custom_minimum_size = Vector2(WORDS, 150)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	under.add_child(words)
	_kind = Ui.text("", Ui.SMALL, Ui.AIRBLUE, true)
	words.add_child(_kind)
	_name = Ui.title("", 34)
	words.add_child(_name)
	_about = Ui.para("", WORDS, Ui.BODY)
	words.add_child(_about)
	var side := Ui.column(12)
	side.alignment = BoxContainer.ALIGNMENT_END
	under.add_child(side)
	side.add_child(Ui.text(Say.t("이곳에서 딴 별"), Ui.SMALL, Ui.INK_SOFT))
	_stars = Ui.row(4)
	side.add_child(_stars)
	_go = Ui.action(Say.t("시작하기"), func() -> void: wants_game.emit(_ids[_chosen]), 26)
	side.add_child(_go)
	pick(maxi(_ids.find(_last), 0), false)
	Ui.focus(_go)


func _card(index: int) -> Button:
	var id: String = _ids[index]
	var card := Button.new()
	card.custom_minimum_size = Vector2(WIDE, TALL + NAME)
	card.focus_mode = Control.FOCUS_NONE
	card.tooltip_text = Games.name_of(id)
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		card.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	card.pressed.connect(func() -> void: pick(index))
	card.draw.connect(_draw_card.bind(card, index))
	for changed: Signal in [card.button_down, card.button_up, card.mouse_entered, card.mouse_exited]:
		changed.connect(card.queue_redraw)
	return card


func _input(event: InputEvent) -> void:
	var step := 0
	if event is InputEventKey:
		if event.pressed and not event.echo:
			step = int(event.physical_keycode in [KEY_RIGHT, KEY_D]) - int(event.physical_keycode in [KEY_LEFT, KEY_A])
	else:
		step = int(Ui.nudged(event, "ui_right")) - int(Ui.nudged(event, "ui_left"))
	if step != 0:
		pick(posmod(_chosen + step, _ids.size()))
		get_viewport().set_input_as_handled()


func pick(index: int, heard: bool = true) -> void:
	_chosen = index
	var id: String = _ids[index]
	_last = id
	if heard:
		Sfx.play("pop", 0.5)
	_kind.text = Plays.kind(id)
	_name.text = Games.name_of(id)
	_about.text = Ui.keep(Plays.about(id))
	Ui.clear(_stars)
	_stars.add_child(Ui.stars(_got(id), 3, 40.0))
	for card: Button in _cards:
		card.queue_redraw()


func _got(id: String) -> int:
	return _main.session.bond.yard_stars(_main.session.state(), _where, id)


func _process(delta: float) -> void:
	for index: int in range(_cards.size()):
		var goal := 1.0 if index == _chosen or _cards[index].is_hovered() else 0.0
		if absf(goal - _over[index]) > 0.004:
			_over[index] = lerpf(_over[index], goal, 1.0 - exp(-delta * 18.0))
			_cards[index].queue_redraw()


## 놀이 우표 한 장. 고른 우표는 떠오르고 하늘색 바탕이 진해진다.
func _draw_card(card: Button, index: int) -> void:
	const EDGE := 8.0
	var id: String = _ids[index]
	var chosen := index == _chosen
	var rise: float = 0.0 if Ui.Settings.value("calm") else _over[index] * 7.0 - (4.0 if card.is_pressed() else 0.0)
	var at := Vector2(0, 8.0 - rise)
	var points := Stamp._perforated(Vector2(WIDE, TALL))
	card.draw_colored_polygon(Stamp._shifted(points, Vector2(1.0, 12.0)), Color(Ui.NIGHT, 0.24))
	card.draw_colored_polygon(Stamp._shifted(points, at), Ui.STAMP_PAPER)
	card.draw_rect(Rect2(at + Vector2(EDGE, EDGE), Vector2(WIDE, TALL) - Vector2(EDGE, EDGE) * 2.0), Ui.AIRBLUE.lerp(Ui.PAPER, 0.55) if chosen else Ui.PAPER_SHADE)
	var art := WIDE - EDGE * 2.0 - 6.0
	card.draw_texture_rect(Icons.thing(id), Rect2(at + Vector2((WIDE - art) * 0.5, EDGE), Vector2(art, art)), false)
	# 아래쪽에 이곳에서 딴 별 셋
	for slot: int in range(3):
		card.draw_texture_rect(Icons.thing("star", slot >= _got(id)), Rect2(at + Vector2(WIDE * 0.5 - 33.0 + slot * 22.0, TALL - 30.0), Vector2(22, 22)), false)
	var words := Games.name_of(id)
	var font := Ui.font("bold")
	var lines := _wrapped(words, font)
	for row: int in range(lines.size()):
		var wide := font.get_string_size(lines[row], HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL).x
		card.draw_string(font, Vector2((WIDE - wide) * 0.5, TALL + 32.0 + row * 22.0), lines[row], HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL, Ui.AIRBLUE if chosen else Ui.INK)


## 긴 이름은 띄어 쓴 곳에서 두 줄로 나눈다.
static func _wrapped(words: String, font: Font) -> Array:
	var wide := func(line: String) -> float: return font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL).x
	if wide.call(words) <= WIDE + 8.0:
		return [words]
	var lines: Array = [""]
	for word: String in words.split(" "):
		var longer := (str(lines[-1]) + " " + word).strip_edges()
		if wide.call(longer) <= WIDE + 8.0 or str(lines[-1]).is_empty():
			lines[-1] = longer
		else:
			lines.append(word)
	return lines
