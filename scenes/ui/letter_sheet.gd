extends "res://scenes/ui/sheet.gd"
## 우주가 보낸 편지 한 통. 왼쪽에 편지와 물음, 오른쪽에 우표와 '얼마나 확실한 이야기인지'.
## 바르게 고르면 우표에 소인이 찍힌다. 틀려도 잃는 것은 없고 다시 고를 수 있다.

const Stamp := preload("res://scenes/ui/stamp.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Settings := preload("res://src/ui/settings.gd")
const STATUS_NOTES := {
	"fact": "직접 재거나 보아서 확인했어요.", "theory": "많은 증거가 뒷받침해요. 더 나은 설명이 나오면 고쳐져요.",
	"open": "과학자들이 지금도 증거를 찾고 있어요.", "idea": "재미있는 생각이지만 아직 확인할 방법이 없어요.",
}

var _main: Node
var _letter: Dictionary = {}
var _to_album := false
var _stamp_place: CenterContainer
var _reply: VBoxContainer
var _choices: Array = []
var _acts: HBoxContainer


func setup_letter(main: Node, letter_id: String, back_to_album: bool) -> void:
	_main = main
	_to_album = back_to_album
	_letter = main.session.letters.letter(letter_id)
	setup(_letter["title"], 1080, {"subtitle": Say.t("%s 보낸 편지") % _from(_letter["from"])})
	main.session.dispatch({"type": "READ_LETTER", "letter_id": letter_id, "choice": -1})
	var solved: bool = letter_id in main.session.state()["letters"]["right"]
	var line := Ui.row(60)
	body.add_child(line)

	var left := Ui.column(0)
	left.custom_minimum_size.x = 660
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(left)
	left.add_child(Ui.letter(_letter["body"], 660, 32))
	left.add_child(Ui.gap(34))
	left.add_child(Ui.text(_letter["question"], Ui.BODY, Ui.INK, true))
	left.add_child(Ui.gap(14))
	var picks := HFlowContainer.new()
	picks.add_theme_constant_override("h_separation", 12)
	picks.add_theme_constant_override("v_separation", 12)
	for index: int in range(_letter["choices"].size()):
		var button := Ui.button(_letter["choices"][index], func() -> void: _pick(index))
		_choices.append(button)
		picks.add_child(button)
	left.add_child(picks)
	left.add_child(Ui.gap(16))
	_reply = Ui.column(8)
	_reply.custom_minimum_size.y = 96
	left.add_child(_reply)

	var right := Ui.column(6)
	right.custom_minimum_size.x = 250
	line.add_child(right)
	_stamp_place = CenterContainer.new()
	right.add_child(_stamp_place)
	_set_stamp(solved)
	right.add_child(Ui.gap(14))
	var status: String = main.session.letters.status_name(_letter["status"])
	right.add_child(Ui.text(status, Ui.fitted(status, "bold", Ui.BODY, 244), Ui.INK, true))
	right.add_child(Ui.para(Say.t(STATUS_NOTES.get(_letter["status"], "")), 250, Ui.SMALL, Ui.INK_SOFT))

	_acts = Ui.row(24)
	_acts.alignment = BoxContainer.ALIGNMENT_END
	body.add_child(_acts)
	if solved:
		_show_answer()
	else:
		Ui.focus(_choices[0] as Button)


static func _from(who: String) -> String:
	return preload("res://src/core/korean.gd").josa(who, "이")


func _set_stamp(marked: bool) -> void:
	Ui.clear(_stamp_place)
	var stamp := Stamp.new()
	stamp.setup(_letter, 236, {"marked": marked, "number": _main.session.letters.ids().find(_letter["id"]) + 1})
	_stamp_place.add_child(stamp)


func _pick(index: int) -> void:
	if index != int(_letter["right"]):
		(_choices[index] as Button).disabled = true
		Sfx.play("miss")
		Ui.clear(_reply)
		_reply.add_child(Ui.text(Say.t("조금 더 생각해 볼까요? 다른 답을 골라 봐요.")))
		for button: Button in _choices:
			if not button.disabled:
				button.grab_focus()
				break
		return
	_main.session.dispatch({"type": "READ_LETTER", "letter_id": _letter["id"], "choice": index})
	_show_answer()
	_set_stamp(true)
	Sfx.play("stamp")
	if not Settings.value("calm"):
		var stamp: Control = _stamp_place.get_child(0)
		stamp.pivot_offset = stamp.size * Vector2(0.72, 0.8)
		stamp.scale = Vector2.ONE * 1.16
		stamp.create_tween().tween_property(stamp, "scale", Vector2.ONE, 0.18).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)


func _show_answer() -> void:
	for index: int in range(_choices.size()):
		var button: Button = _choices[index]
		if index == int(_letter["right"]):
			Ui.mark_chosen(button, true)
			button.mouse_filter = Control.MOUSE_FILTER_IGNORE
			button.focus_mode = Control.FOCUS_NONE
		else:
			button.disabled = true
	Ui.clear(_reply)
	_reply.add_child(Ui.para(_letter["after"], 640))
	# 어린이도 하는 놀이라 게임이 인터넷 창을 직접 열지는 않는다. 주소만 복사해 준다.
	var source := Ui.row(14)
	source.add_child(Ui.text(Say.t("더 읽을거리: %s") % _letter["source"]["title"], Ui.SMALL, Ui.INK_SOFT))
	source.add_child(Ui.link(Say.t("주소 복사하기"), func() -> void:
		DisplayServer.clipboard_set(_letter["source"]["url"])
		_main.toast(Say.t("주소를 복사했어요. 인터넷 창에 붙여 넣으면 볼 수 있어요."), "good")
	, Ui.SMALL))
	_reply.add_child(source)
	Ui.clear(_acts)
	var unread: Array = _main.session.letters.unread(_main.session.state())
	var next: Button
	if not unread.is_empty():
		_acts.add_child(Ui.link(Say.t("우표첩에 붙이기"), func() -> void: _main.open_album(_letter["sheet"])))
		next = Ui.action(Say.t("다음 편지 읽기"), func() -> void: _main.open_letter(unread[0], _to_album))
	elif _to_album:
		next = Ui.action(Say.t("우표첩에 붙이기"), func() -> void: _main.open_album(_letter["sheet"]))
	else:
		next = Ui.action(Say.t("편지 접기"), close)
	_acts.add_child(next)
	Ui.focus(next)
