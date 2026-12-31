extends "res://scenes/ui/sheet.gd"
## 행성 오르골을 듣는 동안의 종이. 아래에 한 줄만 둔다.

signal wants_post

const WIDE := 1080.0

## 걷지는 않지만 시간은 그대로 흐른다
var stops_walk := true


func setup_ride(count: int, mine: bool) -> void:
	setup("", WIDE, {"side": "bottom", "shade": false, "head": false})
	var line := Ui.row(24)
	body.add_child(line)
	var words := Say.t("행성이 한 바퀴 돌 때마다 놓아 둔 물건이 차례로 울려요. 착륙장에서 가까울수록 높은 소리예요.") if count > 0 \
			else Say.t("아직 놓아 둔 물건이 없어요. 꾸미기로 물건을 놓으면 저마다 소리를 내요.")
	var told := Ui.para(words, 0.0)
	told.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	told.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(told)
	if mine:
		var post := Ui.button(Say.t("그림 엽서 만들기"), func() -> void: wants_post.emit())
		post.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(post)
	var stop := Ui.action(Say.t("그만 듣기"), close)
	stop.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(stop)
	Ui.focus(stop)
