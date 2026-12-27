extends HFlowContainer
## 이웃이 한 말을 그들의 글자로 적은 줄. 아는 낱말은 진하게 나오고 뜻이 아래에 붙는다. 낱말을 누르면 다시 들려준다.

signal asked(word: Dictionary)

const Say := preload("res://src/core/say.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Script_ := preload("res://scenes/ui/alien_script.gd")

const Touch := preload("res://src/ui/touch.gd")
const TALL := 30.0

var _marks: Array = []
var _sounds: Array = []
var _lit := -1


func setup(width: float) -> Control:
	custom_minimum_size.x = width
	add_theme_constant_override("h_separation", 18)
	add_theme_constant_override("v_separation", 8)
	return self


## 낱말마다 글자·소리·뜻을 세로로 적는다.
func write(spoken: Dictionary, how: Dictionary, tall: float = TALL) -> void:
	Ui.clear(self)
	_marks = []
	_sounds = []
	_lit = -1
	var small := Touch.on and Touch.grow > 1.1          # 휴대폰에서는 촘촘히 적어 종이를 낮춘다
	add_theme_constant_override("h_separation", 2 if spoken["joined"] else (13 if small else 18))
	var bare: bool = small and spoken["words"].all(func(word: Dictionary) -> bool: return not word["known"])
	for word: Dictionary in spoken["words"]:
		add_child(piece(word, how, tall * 0.82 if small else tall, not bare))


func piece(word: Dictionary, how: Dictionary, tall: float, told: bool = true) -> Control:
	var known: bool = word["known"]
	var ink := Ui.AIRBLUE if known else Ui.INK_SOFT
	var one := Ui.column(1)
	var letters := Script_.new()
	letters.setup(word["raw"], how, tall, ink)
	letters.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	one.add_child(letters)
	one.add_child(Ui.text(word["text"], Ui.SMALL, ink, known))
	if told:
		one.add_child(Ui.text(word["gloss"] if known else " ", Ui.SMALL, Ui.INK, false))
	_marks.append(letters)
	_sounds.append(known)
	if known:
		one.mouse_filter = Control.MOUSE_FILTER_STOP
		one.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		one.tooltip_text = Say.t("'%s' 다시 듣기") % word["text"]
		one.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				asked.emit(word)
		)
		for child: Node in one.get_children():
			(child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	return one


## 지금 소리 내는 낱말을 진하게
func light(index: int) -> void:
	if index == _lit:
		return
	if _lit >= 0 and _lit < _marks.size():
		(_marks[_lit] as Script_).set_ink(Ui.AIRBLUE if _sounds[_lit] else Ui.INK_SOFT)
	_lit = index
	if index >= 0 and index < _marks.size():
		(_marks[index] as Script_).set_ink(Ui.INK)
