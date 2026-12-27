extends Control
## 방 번호를 적는 칸. 편지 봉투의 빨간 우편번호 칸처럼 네 칸씩 두 묶음이다.
## write 를 켜면 칸을 누르고 숫자를 적는다. 붙여 넣은 글에서는 숫자만 골라 담는다.

signal sent                                      ## 엔터를 눌렀다

const Ui := preload("res://src/ui/ui_kit.gd")
const Say := preload("res://src/core/say.gd")
const EpicRooms := preload("res://src/link/epic_rooms.gd")
const GROUPS := 4

var digits := ""
var _cell := 48.0
var _typed: LineEdit


func setup(cell: float, shown: String = "", write: bool = false) -> Control:
	_cell = cell
	digits = shown
	custom_minimum_size = Vector2(_left_of(EpicRooms.DIGITS - 1) + _wide() + 4.0, _cell * 1.24 + 4.0)
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if write:
		_typed = LineEdit.new()
		_typed.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
		_typed.context_menu_enabled = false
		_typed.tooltip_text = Say.t("방 번호")
		_typed.caret_blink = false
		for look: String in ["normal", "focus", "read_only"]:
			_typed.add_theme_stylebox_override(look, StyleBoxEmpty.new())
		for ink: String in ["font_color", "font_selected_color", "caret_color", "selection_color"]:
			_typed.add_theme_color_override(ink, Ui.CLEAR)
		_typed.text_changed.connect(func(words: String) -> void: write_down(words))
		_typed.text_submitted.connect(func(_words: String) -> void: sent.emit())
		_typed.focus_entered.connect(queue_redraw)
		_typed.focus_exited.connect(queue_redraw)
		_typed.gui_input.connect(func(_event: InputEvent) -> void: _to_end.call_deferred())
		add_child(Ui.full(_typed, false))
	return self


## 적은 글에서 숫자만 담는다.
func write_down(words: String) -> void:
	digits = EpicRooms.tidy(words)
	if _typed != null and _typed.text != digits:
		_typed.text = digits
	_to_end()
	queue_redraw()


func field() -> LineEdit:
	return _typed


func _to_end() -> void:
	if _typed != null and is_instance_valid(_typed):
		_typed.deselect()
		_typed.caret_column = _typed.text.length()


func _wide() -> float:
	return _cell * 0.94


func _left_of(slot: int) -> float:
	return 2.0 + slot * (_wide() + _cell * 0.14) + (_cell * 0.42 if slot >= GROUPS else 0.0)


func _draw() -> void:
	var font := Ui.font("title")
	var big := int(_cell * 0.86)
	var high := _cell * 1.24
	var here := digits.length() if _typed != null and _typed.has_focus() else -1
	for slot: int in range(EpicRooms.DIGITS):
		var box := Rect2(_left_of(slot), 2.0, _wide(), high)
		draw_rect(box, Ui.STAMP_PAPER)
		var next := slot == mini(here, EpicRooms.DIGITS - 1) and here >= 0
		draw_rect(box, Ui.AIRBLUE if next else Ui.POSTBOX, false, 4.0 if next else 2.5)
		if slot < digits.length():
			var wide := font.get_string_size(digits[slot], HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
			var line := box.position.y + (high + font.get_ascent(big) - font.get_descent(big)) * 0.5
			draw_string(font, Vector2(box.get_center().x - wide * 0.5, line), digits[slot], HORIZONTAL_ALIGNMENT_LEFT, -1, big, Ui.INK)
	var dash := _left_of(GROUPS) - _cell * 0.28
	draw_line(Vector2(dash - _cell * 0.1, 2.0 + high * 0.5), Vector2(dash + _cell * 0.1, 2.0 + high * 0.5), Ui.POSTBOX, 2.5)
