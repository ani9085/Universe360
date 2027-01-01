extends "res://scenes/ui/sheet.gd"
## 국장님에게 첫 편지를 받지 않고 떠나려 할 때 펴는 종이. 국장님이 뛰어와 봉투를 건넨다(main.gd 의 depart).
## 우체국 안에서 국장님에게 말을 걸어도 이 종이로 받는다(doors.gd 의 _hear_chief).
## 읽어 보라고 붙잡지 않는다. 누가 누구에게 보내는지는 봉투의 그림이 말해 주고, 단추 하나로 가방에 넣고 떠난다. 덮으면 떠나지 않고 지도로 돌아간다.

const Schema := preload("res://src/contracts/schema.gd")
const FirstEnvelope := preload("res://scenes/ui/first_envelope.gd")
const FaceStamp := preload("res://scenes/ui/face_stamp.gd")
const Neighbours := preload("res://scenes/surface/neighbours.gd")
const Treasures := preload("res://src/content/treasures.gd")
const Sfx := preload("res://src/ui/sfx.gd")

const WIDE := 900.0
const FACE := 128.0

var _main: Node
var _leave := Callable()


## 국장님의 얼굴 우표. 국장님이 보내는 쪽지(chief_slip.gd)에도 붙는다.
static func chief(session: RefCounted, wide: float) -> Control:
	var person: Dictionary = session.worlds.neighbour(Schema.EARTH, 0, session.captain_id())
	var face: Control = FaceStamp.new().setup(wide)
	face.show_face("chief", Neighbours.figure_of(Schema.EARTH, 0, person), Treasures.of(session, Schema.EARTH)["inks"])
	return face


## leave: 봉투를 가방에 넣은 다음 하던 떠나기를 이어서 하는 일. asked: 집배원이 먼저 말을 걸었다
func setup_first(main: Node, leave: Callable, asked: bool = false) -> Control:
	_main = main
	_leave = leave
	var session: RefCounted = main.session
	setup(str(session.worlds.neighbour(Schema.EARTH, 0, session.captain_id())["name"]) if asked else Say.t("국장님이 뛰어왔어요"), WIDE)
	var line := Ui.row(28)
	line.add_child(chief(session, FACE))
	var told := Ui.para(Say.t("이 편지부터 부탁해요. 일곱 살 서윤이가 할머니 일로 달토끼에게 묻고 싶은 게 있대요.") if asked else Say.t("잠깐만요, 이 편지를 가방에 넣고 가요. 일곱 살 서윤이가 할머니 일로 달토끼에게 묻고 싶은 게 있대요."), WIDE - 80.0 - FACE - 28.0, Ui.HEAD - 2)
	told.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(told)
	body.add_child(line)
	var post: Dictionary = session.worlds.delivery(0)
	body.add_child(FirstEnvelope.beside(post, session.catalog.short_name(post["to"]), WIDE - 80.0, _take))
	body.add_child(Ui.gap(2))
	var go := Ui.action(Say.t("가방에 넣기") if asked else Say.t("가방에 넣고 떠나기"), _take, 24)
	var last := Ui.row(14)
	last.add_child(go)
	if not Touch.on:
		var key := Ui.key("F")
		key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		last.add_child(key)
	body.add_child(last)
	keep_in_reach(last)
	Ui.focus(go)
	Sfx.play("letter")
	return self


## 지도에서 F 로 여기까지 왔으니, 빨간 단추도 F 로 누를 수 있어야 한다.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("u360_use"):
		get_viewport().set_input_as_handled()
		_take()


func _take() -> void:
	if not is_inside_tree() or _main.sheet() != self:
		return
	if _main.session.dispatch({"type": "TAKE_LETTER"})["ok"]:
		_leave.call()
