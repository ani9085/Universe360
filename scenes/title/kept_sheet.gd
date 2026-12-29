extends "res://scenes/ui/sheet.gd"
## 지난 여행이 든 보관함. 새 여행을 시작하기 바로 앞에 하던 여행을 넣어 둔다고 알리고(setup_leaving), 첫 화면에서 다시 꺼낸다(setup_shelf).
## 여행은 말없이 지워지지 않는다. 보관함이 가득 차서 하나가 나가야 하면 어느 여행인지 먼저 보여 주고, 단추에도 그렇게 적는다.

const Schema := preload("res://src/contracts/schema.gd")
const Demo := preload("res://src/core/demo.gd")
const FaceStamp := preload("res://scenes/ui/face_stamp.gd")
const Treasures := preload("res://src/content/treasures.gd")
const Sfx := preload("res://src/ui/sfx.gd")

const WIDE := 860.0
const FACE := 104.0
const TALL := 640.0                ## 여행이 이보다 길게 늘어서면 종이 안에서 굴린다

var _main: Node


## leave: 보관해 두고 새로 떠나는 일
func setup_leaving(main: Node, trip: Dictionary, leave: Callable) -> Control:
	_main = main
	var store: RefCounted = main.session.save_store
	setup(Say.t("하던 여행은 보관해 둘까요?"), WIDE)
	body.add_child(_row(trip, Say.t("첫 화면의 '지난 여행 꺼내기'에서 언제든 다시 이어 할 수 있어요.")))
	var out: Dictionary = store.pushed_out()
	var acts := Ui.row(14)
	var first: Button
	if out.is_empty():
		first = Ui.action(Say.t("보관하고 떠나기"), leave.bind(out), 24)
		acts.add_child(first)
		if not Demo.beyond(trip):
			acts.add_child(Ui.button(Say.t("하던 여행 이어 하기"), func() -> void: _main.continue_game(), 24))
	else:
		# 하나가 지워지는 때에는 무심코 누르는 단추가 지우는 단추여서는 안 된다
		body.add_child(Ui.para(Say.t("보관함이 가득 찼어요. 새로 떠나면 아래 여행은 지워지고, 되돌릴 수 없어요."), WIDE - 80.0, Ui.BODY, Ui.INK))
		body.add_child(_row(out["state"], _met(out["state"])))
		first = Ui.action(Say.t("하던 여행 이어 하기"), func() -> void: _main.continue_game(), 24)
		acts.add_child(first)
		var hero: String = _main.session.worlds.hero(out["state"]["hero"]).get("name", "")
		acts.add_child(Ui.button(Say.t("%s의 여행을 지우고 떠나기") % Say.named(hero), leave.bind(out), 24))
	body.add_child(acts)
	keep_in_reach(acts)
	Ui.focus(first)
	return self


func setup_shelf(main: Node) -> Control:
	_main = main
	var store: RefCounted = main.session.save_store
	var trip: Dictionary = store.current()
	var swaps: bool = store.worth(trip)
	setup(Say.t("지난 여행"), WIDE, {"scroll": TALL, "subtitle": Say.t("하나를 꺼내면, 하던 여행은 여기에 넣어 둬요.") if swaps else Say.t("하나를 꺼내면 거기서부터 이어서 배달해요.")})
	var first: Button
	for kept: Dictionary in store.shelf():
		var state: Dictionary = kept["state"]
		if kept["code"] == "READ_FAILED":
			body.add_child(Ui.para(Say.t("지금은 이 여행을 열 수 없어요. 잠시 뒤에 다시 해 봐요."), WIDE - 80.0, Ui.BODY, Ui.INK_SOFT))
			continue
		if state.is_empty():
			body.add_child(Ui.para(Say.t("더 새로운 판에서 하던 여행이에요. 게임을 새 판으로 바꾸면 꺼낼 수 있어요.") if kept["code"] == "FUTURE_SCHEMA" else Say.t("망가져서 읽을 수 없는 여행이에요. 파일은 지우지 않고 그대로 두었어요."), WIDE - 80.0, Ui.BODY, Ui.INK_SOFT))
			continue
		var line := _row(state, _met(state))
		if Demo.beyond(state):
			var note := Ui.text(Say.t("정식 게임에서 이어져요"), Ui.SMALL, Ui.INK_SOFT)
			note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			line.add_child(note)
		else:
			var take := Ui.button(Say.t("꺼내기"), _take.bind(int(kept["number"]), state, trip), 24)
			take.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			line.add_child(take)
			if first == null:
				first = take
		body.add_child(line)
	var foot := Control.new()                    # 맨 아래 우표의 소인은 우표 밖으로 나가 찍힌다
	foot.custom_minimum_size.y = 6.0
	body.add_child(foot)
	if first != null:
		Ui.focus(first)
	return self


## 집배원의 얼굴, 여행의 이름, 한마디
func _row(state: Dictionary, words: String) -> HBoxContainer:
	var line := Ui.row(24)
	var face: Control = FaceStamp.new().setup(FACE)
	face.show_face(state["hero"], [state["hero"], {}], Treasures.of(_main.session, Schema.EARTH)["inks"])
	line.add_child(face)
	var told := Ui.column(6)
	told.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	told.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	told.add_child(Ui.text(_name(state), Ui.HEAD, Ui.INK, true))
	told.add_child(Ui.para(words, 0.0, Ui.BODY, Ui.INK_SOFT))
	line.add_child(told)
	return line


func _name(state: Dictionary) -> String:
	return _main.session.trip_name(state)


func _met(state: Dictionary) -> String:
	var met := 0
	for bond: Dictionary in state["bonds"].values():
		met += bond["greeted"].size()
	return Say.t("별 %d곳을 다니며 이웃 %d명을 만났어요.") % [state["discovered"].size(), met]


func _take(number: int, state: Dictionary, trip: Dictionary) -> void:
	var done: Dictionary = _main.session.save_store.take_out(number, {"kept": state, "trip": trip})
	if done["ok"]:
		Sfx.play("letter")
		_main.continue_game()
	else:
		if done["code"] == "CHANGED":
			_main.show_title()
		_main.toast(done["message"], "error")
