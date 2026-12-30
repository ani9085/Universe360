extends VBoxContainer
## 이웃에게 주소가 지워진 봉투를 보여 주는 장면. talk_sheet.gd 의 가운데 칸에 놓인다.
## 받는 이가 아니면 이웃이 자기 마을의 그림과 글자를 옆에 그려 보이며 무엇이 다른지 알려 주고, 봉투의 얼룩을 조금 닦아 준다.
## 받는 이면 얼룩이 걷히고 이름 위에 도장이 찍힌다.

const Say := preload("res://src/core/say.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Alien := preload("res://src/content/alien.gd")
const AlienScript := preload("res://scenes/ui/alien_script.gd")
const LostMail := preload("res://src/content/lost_mail.gd")
const Envelope := preload("res://scenes/ui/lost_envelope.gd")
const LostSheet := preload("res://scenes/ui/lost_sheet.gd")

## 받는 이가 아닐 때 하는 말. 그림이 보이는 봉투, 글자만 보이는 봉투, 아무것도 안 보이는 봉투
const NOT_MINE: Array = ["음, 이건 우리 그림이 아니야. 우리는 이렇게 그려.", "어디 보자. 이 글자는 우리 글자가 아닌걸. 우리는 이렇게 써.", "우리 마을에는 이런 이야기가 없어. 여기에 살면 알 수 있거든."]
const NOT_MINE_POLITE: Array = ["음, 이건 우리 그림이 아니에요. 우리는 이렇게 그려요.", "어디 봐요. 이 글자는 우리 글자가 아니에요. 우리는 이렇게 써요.", "우리 마을에는 이런 이야기가 없어요. 여기에 살면 알 수 있거든요."]


## 여기 이웃이 하는 말. wrong 은 여태 다른 곳에 보여 준 횟수. 받는 이와 닮은 마을이면 무엇이 다른지를 말해 준다
static func answer(letter: Dictionary, wrong: int, polite: bool, place: String = "") -> String:
	var alike := LostMail.alike(letter, place)
	if not alike.is_empty():
		return alike
	var seen := LostMail.clues(letter, wrong)
	var kind := 0 if seen["doodle"] > 0.0 else (1 if seen["word"] else 2)
	return Say.t((NOT_MINE_POLITE if polite else NOT_MINE)[kind])


## 얼룩을 닦아 무엇이 새로 보이게 됐는지
static func cleaned(letter: Dictionary, wrong: int) -> String:
	var before := LostMail.clues(letter, wrong)
	var after := LostMail.clues(letter, wrong + 1)
	if after["word"] and not before["word"]:
		return Say.t("얼룩을 조금 닦아 줬어요. 봉투에 글자가 보여요!")
	if after["doodle"] > before["doodle"]:
		return Say.t("얼룩을 조금 닦아 줬어요. 봉투에 그림이 더 보여요!")
	return ""


## 받는 이가 아닌 이웃에게 보여 줬다. 봉투와 이 마을의 그림과 글자를 나란히 놓는다
func show_other(session: RefCounted, letter: Dictionary, place: String, wrong: int, wide: float, small: bool) -> Control:
	add_theme_constant_override("separation", 8)
	var line := Ui.row(24)
	add_child(line)
	var times := 0.5 if small else 0.62
	line.add_child(Envelope.new().setup(session, letter, wrong + 1, times))
	var own := Ui.column(6)
	own.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(own)
	var pair := Ui.row(18)
	own.add_child(pair)
	pair.add_child(LostSheet.Picture.new().setup(place, Vector2.ONE * (110.0 if small else 138.0)))
	var first: Dictionary = session.worlds.neighbour(place, 0)
	var script_ := AlienScript.new().setup(str(first.get("song", first["word"])), Alien.tongue(place), 38.0)
	script_.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pair.add_child(script_)
	own.add_child(Ui.text(Say.t("이곳의 그림과 글자"), Ui.SMALL, Ui.INK_SOFT))
	var news := cleaned(letter, wrong)
	if not news.is_empty():
		add_child(Ui.para(news, wide, Ui.BODY, Ui.INK))
	return self


## 받는 이를 찾았다. 얼룩이 걷히고 도장이 찍힌다. stamped 는 도장이 닿는 순간 불린다
func show_found(session: RefCounted, letter: Dictionary, wrong: int, small: bool, stamped: Callable) -> Control:
	add_theme_constant_override("separation", 8)
	var envelope := Envelope.new().setup(session, letter, wrong, 0.62 if small else 0.86)
	envelope.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	add_child(envelope)
	envelope.ready.connect(func() -> void: envelope.restore().finished.connect(stamped), CONNECT_ONE_SHOT)
	return self
