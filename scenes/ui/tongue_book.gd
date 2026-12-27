extends "res://scenes/ui/sheet.gd"
## 말 우표책. 열두 말이 저마다 제 말로 적힌 우표로 꽂혀 있다. 하나를 고르면 저장하고 게임을 그 말로 다시 연다.

const TongueStamp := preload("res://scenes/ui/tongue_stamp.gd")
const COLUMNS := 6


func setup_tongues(main: Node) -> void:
	setup(Say.t("어느 말로 읽을까요?"), 1060, {"cover": "album", "subtitle": Say.t("고르면 저장하고 그 말로 다시 열어요.")})
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", 22)
	grid.add_theme_constant_override("v_separation", 24)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for tongue: String in Say.TONGUES:
		var now: bool = tongue == Say.tongue
		var one: Button = TongueStamp.new().setup(tongue, 142.0, now, close if now else main.change_tongue.bind(tongue))
		grid.add_child(one)
		if now:
			Ui.focus(one)
	body.add_child(grid)
	body.add_child(Ui.gap(6))
