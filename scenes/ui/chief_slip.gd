extends "res://scenes/ui/sheet.gd"
## 국장님이 보낸 작은 쪽지. 연료는 모자란데 같은 놀이만 되풀이하는 사람에게 여행 내내 한 번만 온다(postage.gd 의 stuck).
## 단추는 둘뿐이다: 새 이웃이 있는 쪽을 보여 주거나, 하던 대로 논다.

signal looks                   ## 아직 인사하지 않은 이웃을 찾아보겠다고 했다

const FirstLetterSheet := preload("res://scenes/ui/first_letter_sheet.gd")

const WIDE := 880.0
const FACE := 116.0
const SIDE := 220.0


func setup_slip(session: RefCounted) -> Control:
	setup("", WIDE, {"side": "bottom", "shade": false, "head": false})
	var line := Ui.row(28)
	body.add_child(line)
	line.add_child(FirstLetterSheet.chief(session, FACE))
	var told := Ui.letter("%s\n%s\n%s" % [Say.t("같은 놀이를 또 하지 않아도 돼요."), Say.t("아직 인사하지 않은 이웃을 한 명 만나 볼까요?"), Say.t("남은 우표값은 우체국이 낼게요.")], WIDE - 80.0 - FACE - SIDE - 56.0, 26)
	told.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(told)
	var acts := Ui.column(10)
	acts.custom_minimum_size.x = SIDE
	acts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var look := Ui.action(Say.t("이웃 찾아보기"), func() -> void: looks.emit())
	acts.add_child(look)
	acts.add_child(Ui.button(Say.t("그냥 놀래요"), close))
	line.add_child(acts)
	Ui.focus(look)
	return self
