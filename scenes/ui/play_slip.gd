extends "res://scenes/ui/sheet.gd"
## 놀이 푯말의 놀이를 만들거나 하는 동안 아래에 펴 두는 쪽지. 걸어 다니며 쓴다. 땅 위의 일은 scenes/surface/stand_play.gd 가 맡는다.

signal wants_act                   ## 고르거나 숨기기(F)
signal wants_finish                ## 다 골랐거나 다 숨겼다

const Stand := preload("res://src/home/stand.gd")

const WIDE := 1180.0                   ## 만드는 동안. 단추가 넷이다
const SLIM := 760.0                    ## 달리거나 찾는 동안

var stops_walk := false
var _play: Node3D
var _main: Node
var _told: Label
var _count: Label
var _acts: HBoxContainer
var _do: Button
var _undo: Button
var _done: Button
var _shown := ""
var _clock_wide := 0.0


func setup_slip(main: Node, play: Node3D) -> void:
	_main = main
	_play = play
	var wide := WIDE if _makes() else SLIM
	setup("", wide + 80.0, {"side": "bottom", "shade": false, "head": false})
	var line := Ui.row(18)
	line.custom_minimum_size = Vector2(wide, 66)
	body.add_child(line)
	_count = Ui.text("", Ui.HEAD, Ui.INK, true)
	_count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(_count)
	_told = Ui.para("", 0.0)
	_told.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_told.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(_told)
	_acts = Ui.row(12)
	_acts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(_acts)
	if _makes():
		_do = _add(Ui.action(Say.t("여기에 놓기") if play.mode == "lay" else Say.t("여기에 숨기기"), func() -> void: wants_act.emit()), "do")
		if not Touch.on:
			var key := Ui.key("F")
			key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			_acts.add_child(key)
		_undo = _add(Ui.button(Say.t("하나 지우기"), func() -> void: _play.undo()), "undo")
		_done = _add(Ui.button(Say.t("달려 보기") if play.mode == "lay" else Say.t("다 숨겼어요"), func() -> void: wants_finish.emit()), "done")
	_add(Ui.button(Say.t("그만하기"), close), "stop")
	play.told.connect(_tell)
	_tell()


func _add(button: Button, act: String) -> Button:
	button.focus_mode = Control.FOCUS_NONE
	button.set_meta("act", act)
	_acts.add_child(button)
	return button


func _makes() -> bool:
	return _play.mode in ["lay", "hide"]


func _tell() -> void:
	if _play.mode.is_empty():
		return
	var spots: int = _play.spots.size()
	var words := ""
	match _play.mode:
		"lay":
			words = Say.t("물건 곁이나 산꼭대기로 가서 차례로 골라요.")
			_count.text = "%d / %d" % [spots, Stand.STOPS[1]]
		"hide":
			words = Say.t("별을 숨길 곳으로 걸어가요. 집 뒤나 산 너머가 좋아요.")
			_count.text = "%d / %d" % [spots, Stand.STARS[1]]
		"run":
			words = Say.t("차례대로 편지를 놓아요. 첫걸음부터 시간을 재요.") if _play.at < spots else Say.t("다 놓았어요! 놀이 푯말로 돌아가요.")
		"seek":
			words = Say.t("숨은 별을 찾아요. 가까워지면 온도계가 올라가요.")
			_count.text = "%d / %d" % [_play.at, spots]
	_told.text = words
	if _makes():
		_do.disabled = _play.mode == "lay" and _play.near_ == _play.NOWHERE
		_undo.disabled = spots == 0
		_done.disabled = not _play.enough()


func _process(delta: float) -> void:
	super(delta)
	if not is_instance_valid(_play) or _play.mode != "run":
		return
	var words := Say.fit(Say.t("%.1f초") % _play.time)
	if words == _shown:
		return
	_shown = words
	_clock_wide = maxf(_clock_wide, ceilf(_count.get_minimum_size().x))      # 숫자가 바뀔 때마다 옆의 글이 밀리지 않게
	_count.custom_minimum_size.x = _clock_wide
	_count.text = words
