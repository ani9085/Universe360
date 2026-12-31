extends "res://scenes/ui/sheet.gd"
## 블랙홀 다섯 고개. 한 번에 한 문제씩 묻고, 고르면 맞든 틀리든 까닭을 들려준다.

signal done(stars: int)

const Maker := preload("res://src/content/maker.gd")
const Sfx := preload("res://src/ui/sfx.gd")

const WIDE := 760.0
const WHY_HIGH := 122.0              ## 풀이가 들어올 자리. 답을 골라도 종이가 들썩이지 않게 비워 둔다

var right := 0

var _main: Node
var _quiz: Array
var _at := 0
var _page: VBoxContainer
var _answers: Array = []
var _why: VBoxContainer
var _next: Button


func setup_quiz(main: Node, quiz: Array) -> void:
	_main = main
	_quiz = quiz
	setup(Maker.name_of("quiz"), WIDE + 80.0, {"subtitle": ""})
	_page = Ui.column(14)
	body.add_child(_page)
	_ask()


func _ask() -> void:
	Ui.clear(_page)
	_answers = []
	var one: Dictionary = _quiz[_at]
	subheading.text = Say.t("%d번째 고개, 모두 %d고개") % [_at + 1, _quiz.size()]
	subheading.visible = true
	var ask := Ui.para(one["ask"], WIDE, Ui.HEAD)
	ask.custom_minimum_size.y = 76.0
	ask.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_page.add_child(ask)
	for index: int in range(one["answers"].size()):
		var made := Ui.button(one["answers"][index], _choose.bind(index), Ui.HEAD - 4)
		made.custom_minimum_size = Vector2(WIDE, 64)
		made.alignment = HORIZONTAL_ALIGNMENT_LEFT
		made.set_meta("answer", index)
		_answers.append(made)
		_page.add_child(made)
	var foot := Ui.row(16)
	foot.custom_minimum_size.y = WHY_HIGH
	_page.add_child(foot)
	_why = Ui.column(2)
	_why.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_why.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(_why)
	_next = Ui.action(Say.t("다음 고개") if _at + 1 < _quiz.size() else Say.t("다 넘었어요"), _go)
	_next.size_flags_vertical = Control.SIZE_SHRINK_END
	_next.set_meta("act", "next")
	_next.visible = false
	foot.add_child(_next)
	Ui.focus(_answers[0])


func _choose(index: int) -> void:
	var one: Dictionary = _quiz[_at]
	var good: bool = index == one["right"]
	right += 1 if good else 0
	for at: int in range(_answers.size()):
		var made: Button = _answers[at]
		made.disabled = true
		made.focus_mode = Control.FOCUS_NONE
		if at == one["right"]:
			Ui.mark_chosen(made, true)
			made.add_theme_stylebox_override("disabled", made.get_theme_stylebox("normal"))
			made.add_theme_color_override("font_disabled_color", Ui.PAPER)
		if at == one["right"] or at == index:
			var mark := Ui.icon("check" if at == one["right"] else "close", 28.0, Ui.PAPER if at == one["right"] else Ui.INK_SOFT)
			mark.position = Vector2(WIDE - 52.0, 16.0)
			made.add_child(mark)
	Sfx.play("good" if good else "miss", 0.6)
	_why.add_child(Ui.text(Say.t("맞아요!") if good else Say.t("아깝네요!"), Ui.BODY, Ui.INK, true))
	_why.add_child(Ui.para(one["why"], WIDE - 220.0, Ui.BODY))
	_next.visible = true
	Ui.focus(_next)


func _go() -> void:
	_at += 1
	if _at < _quiz.size():
		_ask()
		return
	var got := Maker.right_stars(right)
	_main.close_sheet()
	if got == 0:
		_main.toast(Say.t("%d개를 맞혔어요. 셋부터 별을 받아요. 게시판에서 다시 해 봐요.") % right)
	done.emit(got)
