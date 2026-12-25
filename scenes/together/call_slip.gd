extends PanelContainer
## 친구가 놀이를 하자고 보낸 쪽지. 하던 일을 막지 않게 화면 위 가운데에 뜨고, 답하지 않으면 스스로 접힌다.

signal answered(yes: bool)

const Say := preload("res://src/core/say.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Korean := preload("res://src/core/korean.gd")
const Games := preload("res://scenes/games/registry.gd")
const Stripes := preload("res://scenes/ui/stripes.gd")
const WAIT := 30.0

var seat := -1
var _left := WAIT
var _done := false


func setup(from: int, name_: String, game: String) -> PanelContainer:
	seat = from
	var style := Ui.box(Ui.PAPER)
	style.shadow_color = Color(Ui.NIGHT, 0.3)
	style.shadow_size = 16
	style.shadow_offset = Vector2(0, 6)
	add_theme_stylebox_override("panel", style)
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	offset_left = 0
	offset_right = 0
	offset_top = 32
	offset_bottom = 32
	var stack := Ui.column(0)
	add_child(stack)
	stack.add_child(Stripes.new())
	var margin := MarginContainer.new()
	for edge: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + edge, 28)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 20)
	stack.add_child(margin)
	var line := Ui.row(24)
	margin.add_child(line)
	line.add_child(Ui.text(Say.t("%s 놀이를 하재요: %s") % [Korean.josa(name_, "이"), Games.name_of(game)], Ui.HEAD, Ui.INK, true))
	line.add_child(Ui.action(Say.t("같이 하기"), _answer.bind(true)))
	line.add_child(Ui.button(Say.t("나중에"), _answer.bind(false)))
	return self


func _answer(yes: bool) -> void:
	if not _done:
		_done = true
		answered.emit(yes)


func _process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0:
		_answer(false)
