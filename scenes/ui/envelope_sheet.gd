extends "res://scenes/ui/sheet.gd"
## 서윤의 봉투를 꺼내 보는 종이. 우표첩에서 연다. 앞면은 서윤의 그림, 뒷면은 이웃들이 보탠 그림이다.

const FirstEnvelope := preload("res://scenes/ui/first_envelope.gd")
const MemoryEnvelope := preload("res://scenes/ui/memory_envelope.gd")
const MarkPick := preload("res://scenes/ui/mark_pick.gd")
const Sfx := preload("res://src/ui/sfx.gd")

const TIMES := 2.1

var _main: Node
var _holder: Control
var _face: Control
var _words: Label
var _acts: HBoxContainer
var _back := true
var _then := Callable()


## then: 비어 있던 한가운데를 고른 다음에 이어서 할 일
func setup_envelope(main: Node, then: Callable = Callable()) -> void:
	_main = main
	_then = then
	var state: Dictionary = main.session.state()
	var drawn := MemoryEnvelope.drawn(main.session)
	setup(Say.t("서윤의 봉투"), 860, {"subtitle": Say.t("편지를 받은 이웃들이 뒷면에 그림을 하나씩 보태요. 지금까지 %d장이에요.") % drawn if drawn > 0 else Say.t("편지를 받은 이웃들이 뒷면에 그림을 하나씩 보태요.")})
	_holder = CenterContainer.new()
	_holder.custom_minimum_size = MemoryEnvelope.WIDE * TIMES
	body.add_child(_holder)
	_words = Ui.para("", 780, Ui.BODY, Ui.INK)
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(_words)
	_acts = Ui.row(14)
	_acts.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(_acts)
	if str(state["mark"]).is_empty():
		_ask()
	else:
		_show(true)


func _ask() -> void:
	_put(MemoryEnvelope.new().setup(_main.session, TIMES))
	_words.text = Ui.keep(Say.t("한가운데가 비어 있어요. 할머니의 소원을 떠올리게 할 그림을 골라 주세요."))
	var pick := MarkPick.new().setup()
	pick.picked.connect(func(mark: String) -> void:
		if _main.session.dispatch({"type": "MARK", "mark": mark})["ok"]:
			Sfx.play("stamp")
		if _then.is_valid():
			_then.call()
		else:
			_show(true)
	)
	_acts.add_child(pick)


func _show(back: bool) -> void:
	_back = back
	if back:
		_put(MemoryEnvelope.new().setup(_main.session, TIMES))
	else:
		var front := FirstEnvelope.new()
		var frame := Control.new()
		frame.custom_minimum_size = FirstEnvelope.WIDE * TIMES
		front.scale = Vector2.ONE * TIMES
		frame.add_child(front)
		_put(frame)
	_words.text = Ui.keep(Say.t("뒷면이에요. 한가운데는 할머니를 떠올리며 고른 그림이에요.") if back else Say.t("앞면이에요. 서윤이 할머니와 저를 그렸어요."))
	Ui.clear(_acts)
	var turn := Ui.button(Say.t("앞면 보기") if back else Say.t("뒷면 보기"), func() -> void:
		Sfx.play("letter")
		_show(not _back)
	)
	_acts.add_child(turn)
	if int(_main.session.state()["mail"]) >= _main.session.worlds.letter_count():
		_acts.add_child(Ui.button(Say.t("봉투가 돌아간 날 다시 보기"), func() -> void: _main.open_homecoming()))
	_acts.add_child(Ui.button(Say.t("우표첩으로 돌아가기"), func() -> void: _main.open_album()))
	Ui.focus(turn)


func _put(face: Control) -> void:
	Ui.clear(_holder)
	_face = face
	_holder.add_child(face)
