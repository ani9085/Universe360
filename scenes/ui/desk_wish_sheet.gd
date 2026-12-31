extends "res://scenes/ui/sheet.gd"
## 만든이가 들어주는 소원 셋 가운데 하나. 가고 싶은 곳을 고르면 별의 기억에서 엽서를 뽑아 그리로 간다.
## 지금 빌어도 받을 것이 없는 소원(가득 찬 탱크, 가득 찬 가방)은 까닭을 적어 두고 고르지 못하게 한다.

const Icons := preload("res://src/ui/icons.gd")
const Sfx := preload("res://src/ui/sfx.gd")

const CARD := Vector2(300, 330)
const ART := 150.0

var picked := ""

var _main: Node
var _cards: Dictionary = {}
var _act: Button


func setup_wish(main: Node) -> void:
	_main = main
	setup(Say.t("소원 하나를 골라요"), CARD.x * 3.0 + 48.0 + 80.0, {"subtitle": Say.t("이만큼 해낸 집배원은 처음이라며, The Prime Architect가 연필을 귀에 꽂고 기다려요.")})
	var line := Ui.row(24)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(line)
	var full := {"fuel": Say.t("탱크가 이미 가득 찼어요. 연료를 쓴 다음에 빌 수 있어요."), "armful": Say.t("가방에 빈자리가 없어요. 비운 다음에 빌 수 있어요.")}
	for one: Array in [["place", "rocket", Say.t("가고 싶은 곳으로"), Say.t("아무리 먼 곳이라도 하얀 구멍을 그 하늘에 열어 줘요. 연료는 들지 않아요.")],
			["fuel", "fuel", Say.t("연료 가득"), Say.t("탱크를 끝까지 채워 줘요. 지금 %d / %d예요.") % [int(main.session.state()["ship"]["fuel"]), int(main.session.balance.fuel_capacity_for(main.session.state()))]],
			["armful", "box", Say.t("재료 한 아름"), Say.t("금속과 얼음과 부품을 30씩, 내 행성의 재료도 6개씩 챙겨 줘요.") if not main.session.state()["home"].is_empty() else Say.t("금속과 얼음과 실리콘과 부품을 30씩 챙겨 줘요.")]]:
		var gives: bool = main.session.maker.gives(main.session.state(), one[0])
		line.add_child(_card(one[0], one[1], one[2], one[3] if gives else full[one[0]]))
		if not gives:
			_shut(one[0])
	var foot := Ui.row(16)
	body.add_child(foot)
	_act = Ui.action(Say.t("이걸로 할래요"), func() -> void: _wish(), Ui.HEAD)
	# 단추의 글이 "갈 곳 고르기"로 바뀌어도 글줄이 흔들리지 않게 넓은 쪽에 맞춘다
	_act.custom_minimum_size.x = maxf(Ui.action(Say.t("갈 곳 고르기"), Callable(), Ui.HEAD).get_combined_minimum_size().x, _act.get_combined_minimum_size().x)
	var told := Ui.para(Say.t("소원을 빌면 이번 할 일은 끝나요. 블랙홀로 다시 떨어지면 새 할 일과 새 소원이 기다려요."), CARD.x * 3.0 + 48.0 - 16.0 - _act.custom_minimum_size.x, Ui.SMALL, Ui.INK_SOFT)
	told.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(told)
	_act.set_meta("act", "wish")
	_act.disabled = true
	foot.add_child(_act)
	keep_in_reach(foot)
	Ui.focus(_cards["place"][0])


func _card(wish: String, art: String, name_: String, about: String) -> Button:
	var made := Ui.choice("", false, pick.bind(wish))
	made.custom_minimum_size = CARD
	made.set_meta("wish", wish)
	var picture := TextureRect.new()
	picture.texture = Icons.thing(art)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.position = Vector2((CARD.x - ART) * 0.5, 16)
	picture.size = Vector2.ONE * ART
	made.add_child(picture)
	var title_ := Ui.text(name_, Ui.fitted(name_, "bold", Ui.HEAD, CARD.x - 32.0), Ui.INK, true)
	title_.position = Vector2(16, ART + 24.0)
	title_.size = Vector2(CARD.x - 32.0, 40)
	title_.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	made.add_child(title_)
	var words := Ui.para(about, CARD.x - 36.0, Ui.SMALL)
	words.position = Vector2(18, ART + 70.0)
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.add_child(words)
	_cards[wish] = [made, title_, words]
	return made


## 고를 수 없는 카드. 그림과 이름은 옅게, 까닭은 또렷하게 둔다
func _shut(wish: String) -> void:
	var made: Button = _cards[wish][0]
	made.disabled = true
	made.focus_mode = Control.FOCUS_NONE
	(made.get_child(0) as Control).modulate.a = 0.45
	(_cards[wish][1] as Label).add_theme_color_override("font_color", Ui.INK_SOFT)


func pick(wish: String) -> void:
	picked = wish
	for one: String in _cards:
		if _cards[one][0].disabled:
			continue
		Ui.mark_chosen(_cards[one][0], one == wish)
		for words: Label in _cards[one].slice(1):
			words.add_theme_color_override("font_color", Ui.PAPER if one == wish else Ui.INK)
	_act.disabled = false
	_act.text = Say.tight(Say.t("갈 곳 고르기") if wish == "place" else Say.t("이걸로 할래요"))
	Sfx.play("pop", 0.4)


func _wish() -> void:
	if picked == "place":
		_main.open_planets("", false, true)
	else:
		_main.make_wish(picked)
