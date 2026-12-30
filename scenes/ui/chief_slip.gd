extends "res://scenes/ui/sheet.gd"
## 국장님이 보낸 작은 쪽지. 종류마다 여행 내내 한 번만 온다. 단추는 둘뿐이다: 국장님 말대로 해 보거나, 하던 대로 논다.
## neighbour 는 연료가 모자란데 같은 놀이만 되풀이하는 사람에게(postage.gd 의 stuck), light 는 빛 우체통을 알려 줄 때(light_mail.gd 의 first), lost 는 지워진 편지를 처음 맡길 때(lost_mail.gd 의 first) 온다.

signal looks                   ## 국장님 말대로 해 보겠다고 했다

const FirstLetterSheet := preload("res://scenes/ui/first_letter_sheet.gd")

const WIDE := 880.0
const FACE := 116.0
const SIDE := 220.0


func setup_slip(session: RefCounted, kind: String = "neighbour") -> Control:
	var words: Array = [Say.t("같은 놀이를 또 하지 않아도 돼요."), Say.t("아직 인사하지 않은 이웃을 한 명 만나 볼까요?"), Say.t("남은 우표값은 우체국이 낼게요.")]
	var acts_: Array = [Say.t("이웃 찾아보기"), Say.t("그냥 놀래요")]
	if kind == "lost":
		words = [Say.t("주소가 지워진 편지가 한 통 왔어요."), Say.t("만난 이웃 가운데 누구에게 갈 편지일까요?"), Say.t("잘못 찾아가도 연료는 그 이웃이 채워 줄 거예요.")]
		acts_ = [Say.t("편지 살펴보기"), Say.t("나중에 볼게요")]
	elif kind == "light":
		words = [Say.t("이제 빛 편지를 부칠 수 있어요."), Say.t("진짜 빛의 빠르기로 다녀와요. 달에서는 3초면 답장이 온답니다."), Say.t("우표첩에서 언제든 부칠 수 있어요.")]
		acts_ = [Say.t("달에 부쳐 보기"), Say.t("나중에 볼게요")]
	elif kind == "home":
		words = [Say.t("우리은하 건너편에 아직 이름 없는 별이 있어요."), Say.t("그 별을 골라 집배원님의 행성을 빚어 볼까요?"), Say.t("지도에서 언제든 다시 할 수 있어요.")]
		acts_ = [Say.t("내 별 만들기"), Say.t("나중에 볼게요")]
	setup("", WIDE, {"side": "bottom", "shade": false, "head": false})
	var line := Ui.row(28)
	body.add_child(line)
	line.add_child(FirstLetterSheet.chief(session, FACE))
	var told := Ui.letter("\n".join(words), WIDE - 80.0 - FACE - SIDE - 56.0, 26)
	told.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(told)
	var acts := Ui.column(10)
	acts.custom_minimum_size.x = SIDE
	acts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var look := Ui.action(acts_[0], func() -> void: looks.emit())
	acts.add_child(look)
	acts.add_child(Ui.button(acts_[1], close))
	line.add_child(acts)
	Ui.focus(look)
	return self
