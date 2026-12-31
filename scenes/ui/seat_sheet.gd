extends "res://scenes/ui/sheet.gd"
## 내 행성의 의자나 돗자리에 앉아 쉬는 동안의 종이. 아래에 한 줄만 둔다. 땅을 끌면 둘러본다.

signal wants_move

const Korean := preload("res://src/core/korean.gd")

const WIDE := 900.0

var _told: Label
var _beside := "?"
var stops_walk := true
var quiet_toasts := false


## 곁에 누가 앉았는지 적는다. beside: 곁에 앉은 손님의 이름. 혼자면 빈 글
func tell(beside: String) -> void:
	if beside == _beside:
		return
	_beside = beside
	_told.text = Say.tight((Say.t("앉아서 쉬어요.") if beside.is_empty() else Say.t("%s 나란히 앉았어요.") % Korean.josa(beside, "과"))
			+ "\n" + Say.t("화면을 끌면 둘러봐요."))


func setup_seat(what: String, mine: bool) -> void:
	setup("", WIDE, {"side": "bottom", "shade": false, "head": false})
	var line := Ui.row(20)
	body.add_child(line)
	_told = Ui.para("", 0.0)
	_told.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_told.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(_told)
	if mine:
		var move := Ui.button(Say.t("%s 옮기기") % what, func() -> void: wants_move.emit())
		move.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(move)
	var stop := Ui.action(Say.t("일어나기"), close)
	stop.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(stop)
	Ui.focus(stop)
