extends "res://scenes/ui/sheet.gd"
## 지난 여행이 든 보관함. 새 여행을 시작하기 바로 앞에 하던 여행을 넣어 둔다고 알리고(setup_leaving), 첫 화면에서 다시 꺼낸다(setup_shelf).
## 여행은 말없이 지워지지 않는다. 보관함이 가득 차서 하나가 나가야 하면 어느 여행인지 먼저 보여 주고, 단추에도 그렇게 적는다.

const Schema := preload("res://src/contracts/schema.gd")
const Demo := preload("res://src/core/demo.gd")
const FaceStamp := preload("res://scenes/ui/face_stamp.gd")
const Crayon := preload("res://scenes/ui/crayon.gd")
const Doodles := preload("res://src/content/doodles.gd")
const MarkPick := preload("res://scenes/ui/mark_pick.gd")
const Treasures := preload("res://src/content/treasures.gd")
const Sfx := preload("res://src/ui/sfx.gd")

const WIDE := 860.0
const FACE := 104.0
const TALL := 640.0                ## 여행이 이보다 길게 늘어서면 종이 안에서 굴린다

var _main: Node
var _others: Array = []


## 화면 맨 아래에 복구 글만 붙이면 누구의 여행인지 알기 어렵고, 휴대폰에서는 손이 잘 닿지 않는다.
func setup_recovery(main: Node, message: String, backup: Dictionary) -> Control:
	_main = main
	setup(Say.t("이어서 배달하기"), WIDE)
	body.add_child(Ui.para(message, WIDE - 80.0))
	if not backup.is_empty():
		_others = _main.session.save_store.shelf()
		body.add_child(_row(backup, _met(backup)))
		var take := Ui.action(Say.t("하나 전 저장에서 이어 하기"), func() -> void: _main.continue_game(true, backup))
		body.add_child(take)
		Ui.focus(take)
	else:
		var back := Ui.button(Say.t("돌아가기"), close)
		body.add_child(back)
		Ui.focus(back)
	return self


## leave: 보관해 두고 새로 떠나는 일
func setup_leaving(main: Node, trip: Dictionary, leave: Callable) -> Control:
	_main = main
	var store: RefCounted = main.session.save_store
	_others = store.shelf()
	_others.append({"state": trip})
	setup(Say.t("하던 여행은 보관해 둘까요?"), WIDE)
	body.add_child(_row(trip, Say.t("첫 화면의 '지난 여행 꺼내기'에서 언제든 다시 이어 할 수 있어요.")))
	var out: Dictionary = store.pushed_out()
	var acts := Ui.row(14)
	var first: Button
	if out.is_empty():
		first = Ui.action(Say.t("보관하고 떠나기"), leave.bind(out), 24)
		acts.add_child(first)
		if not Demo.beyond(trip):
			acts.add_child(Ui.button(Say.t("하던 여행 이어 하기"), func() -> void: _main.continue_game(false, trip), 24))
	else:
		# 하나가 지워지는 때에는 무심코 누르는 단추가 지우는 단추여서는 안 된다
		body.add_child(Ui.para(Say.t("보관함이 가득 찼어요. 새로 떠나면 아래 여행은 지워지고, 되돌릴 수 없어요."), WIDE - 80.0, Ui.BODY, Ui.INK))
		body.add_child(_row(out["state"], _met(out["state"])))
		first = Ui.action(Say.t("하던 여행 이어 하기"), func() -> void: _main.continue_game(false, trip), 24)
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
	var family: Array = store.shelf()
	_others = family + [{"state": trip}]
	for kept: Dictionary in family:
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
	var no := number_for(state, _others)
	if not no.is_empty():
		told.add_child(Ui.text(no, Ui.SMALL, Ui.INK_SOFT))
	told.add_child(Ui.para(words, 0.0, Ui.BODY, Ui.INK_SOFT))
	line.add_child(told)
	# 같은 집배원으로 같은 곳까지 온 가족이 각자 그린 봉투를 알아보게 한다. 그리지 않은 그림은 비워 둔다.
	var mark: String = state["mark"]
	if not mark.is_empty():
		line.add_child(drawing(mark, FACE))
	return line


static func drawing(mark: String, wide: float) -> Control:
	var picture := Control.new()
	picture.custom_minimum_size = Vector2(wide, wide * 0.72)
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	picture.tooltip_text = Say.t(MarkPick.NAMES[mark])
	picture.draw.connect(func() -> void:
		Crayon.doodle(picture, Doodles.mark(mark), picture.size * 0.5, picture.size, Ui.INK, 3.0, 3)
	)
	return picture


func _name(state: Dictionary) -> String:
	return _main.session.trip_name(state)


## 그림과 걸어온 길까지 같은 때만 작은 번호를 쓴다. 보관함 자리를 바꿔도 처음 떠난 세계의 번호는 같다.
static func number_for(state: Dictionary, trips: Array) -> String:
	if state.is_empty():
		return ""
	for item: Dictionary in trips:
		var other: Dictionary = item["state"]
		if other.is_empty() or state["world_seed"] == other["world_seed"]:
			continue
		if state["hero"] == other["hero"] and state["mark"] == other["mark"] and state["mail"] == other["mail"] and _where(state) == _where(other) and _met(state) == _met(other):
			return Say.fit(Say.t("여행 번호 %d") % int(state["world_seed"]))
	return ""


static func _where(state: Dictionary) -> String:
	var ship: Dictionary = state["ship"]
	return ship["destination_id"] if ship["destination_id"] != null else ship["body_id"]


static func _met(state: Dictionary) -> String:
	var met := 0
	for bond: Dictionary in state["bonds"].values():
		met += bond["greeted"].size()
	if int(state["mail"]) == 0 and met == 0 and state["discovered"].size() == 1:
		if not state["letters"]["read"].is_empty():
			return Say.fit(Say.t("읽은 우주 편지 %d통 · 소인 %d개") % [state["letters"]["read"].size(), state["letters"]["right"].size()])
		if state["first_letter"]:
			return Say.t("첫 편지가 가방에 있어요.")
	return Say.fit(Say.t("별 %d곳을 다니며 이웃 %d명을 만났어요.") % [state["discovered"].size(), met])


func _take(number: int, state: Dictionary, trip: Dictionary) -> void:
	var done: Dictionary = _main.session.save_store.take_out(number, {"kept": state, "trip": trip})
	if done["ok"]:
		Sfx.play("letter")
		_main.continue_game(false, state)
	else:
		if done["code"] == "CHANGED":
			_main.show_title()
		_main.trip_error(done["message"])
