extends "res://scenes/ui/talk_sheet.gd"
## 내 행성에 놀러 온 손님과 이야기하는 종이. 부탁을 그림으로 보여 주고, 들어주었으면 선물을 받는다.
## 안 들어줘도 괜찮다. 다음에 들어주기로 하면 손님은 손을 흔들고 돌아간다.

signal wants_decorate

const Guests := preload("res://src/content/home_guests.gd")
const Ground := preload("res://src/content/home_ground.gd")
const Icons := preload("res://src/ui/icons.gd")


var _picture_wide := 60.0 if Touch.on and Touch.grow > 1.15 else 92.0      ## 휴대폰에서는 둘의 얼굴이 보이게 종이를 낮춘다
var _guest: Dictionary = {}
var _brook := ""


## brook: 이 행성에 흐르는 강의 종류. 시내 그림을 그것으로 보인다
func setup_guest(main: Node, brook: String) -> void:
	_brook = brook
	_guest = main.session.state()["home"]["guest"]
	_build(main, _guest["from"], _guest["who"])
	_page = "guest"
	if _guest["done"]:
		_say(_person["talk"])
		_show_play()
	elif main.session.home.granted(main.session.state()) >= 0:
		_show_met()
	else:
		_show_need()


func _pick(casual: String, polite: String) -> String:
	return Say.t(polite) if _polite() else Say.t(casual)


func _show_need() -> void:
	var need: Dictionary = _guest["need"]
	_say(_pick("또 놀러 왔어! 이번에는 이런 게 보고 싶어.", "또 놀러 왔어요. 이번에는 이런 게 보고 싶어요.") if _guest["again"] else Guests.want(_where))
	Ui.clear(_extra)
	_extra.add_child(_task_row(need, false))
	Ui.clear(_acts)
	if _main.session.visiting():
		var fine := Ui.action(Say.t("알겠어요"), close)
		_acts.add_child(fine)
		Ui.focus(fine)
		return
	var go := Ui.action(Say.t("꾸미러 가기"), func() -> void: wants_decorate.emit())
	_acts.add_child(go)
	_acts.add_child(Ui.button(Say.t("다음에 들어줄게요"), func() -> void:
		_main.session.dispatch({"type": "HOME_BYE"})
		close()
	))
	Ui.focus(go)


## 필요한 물건의 그림과 할 일 한 줄
func _task_row(need: Dictionary, done: bool) -> Control:
	var row := Ui.row(14)
	for picture: String in Guests.pictures(need, _brook):
		row.add_child(_picture(picture, _picture_wide))
	var words := Ui.para(Guests.task(need), LEFT - (_picture_wide + 14.0) * row.get_child_count() - (40.0 if done else 0.0), Ui.BODY, Ui.INK)
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(words)
	if done:
		row.add_child(Ui.icon("check", 28, Ui.AIRBLUE))
	return row


func _picture(picture: String, wide: float) -> TextureRect:
	var art := TextureRect.new()
	art.texture = Icons.thing(picture)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.custom_minimum_size = Vector2(wide, wide)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return art


func _show_met() -> void:
	_say(_pick("우아, 정말 해 줬네! 이거 받아. 우리 마을에서 가져왔어.", "세상에, 정말 해 주었네요. 이건 우리 마을에서 가져온 거예요."))
	cheered.emit.call_deferred("wow")
	Ui.clear(_extra)
	_extra.add_child(_task_row(_guest["need"], true))
	Ui.clear(_acts)
	if _main.session.visiting():
		_acts.add_child(Ui.action(Say.t("알겠어요"), close))
		return
	var take := Ui.action(Say.t("선물 받기"), _take)
	_acts.add_child(take)
	Ui.focus(take)


func _take() -> void:
	var home: RefCounted = _main.session.home
	if not _main.session.dispatch({"type": "HOME_THANK"})["ok"]:
		close()
		return
	Sfx.play("found")
	cheered.emit("love")
	_say(_pick("고마워! 집에 가서 다들한테 자랑할래.", "고마워요. 돌아가서 모두에게 자랑할게요.") if _guest["again"] else Guests.thanks(_where))
	Ui.clear(_extra)
	var row := Ui.row(22)
	var gifts: Dictionary = home.gifts(_where)
	for stuff: String in gifts:
		var one := Ui.row(8)
		one.add_child(_picture("stuff_" + stuff, 64.0))
		var words := Ui.text("%s × %d" % [Ground.name_of(stuff), gifts[stuff]], Ui.BODY, Ui.INK, true)
		words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		one.add_child(words)
		row.add_child(one)
	_extra.add_child(row)
	_show_play()


## 부탁을 들어준 다음. 손님은 다음 손님이 올 때까지 남아서 논다
func _show_play() -> void:
	Ui.clear(_acts)
	var fine := Ui.action(Say.t("재미있게 놀다 가요"), close)
	_acts.add_child(fine)
	_acts.add_child(Ui.button(Say.t("같이 춤추기"), func() -> void: wants_dance.emit()))
	Ui.focus(fine)
