extends "res://scenes/ui/sheet.gd"
## 순위표에 적을 나라나 지역을 고른다. 고르고 싶지 않은 사람은 맨 앞의 지구를 고른다.

const Countries := preload("res://src/content/countries.gd")
const Flags := preload("res://src/ui/flags.gd")
const WIDE := 252.0

var _back: Callable


## pick: (글자) 고른 나라를 적어 둘 곳, back: 접으면 다시 펼칠 것
func setup_lands(now: String, pick: Callable, back: Callable) -> void:
	_back = back
	setup(Say.t("나라·지역 고르기"), 1160, {"scroll": 660.0, "subtitle": Say.t("순위표에서 내 이름 옆에 붙을 깃발이에요. 나라를 알리고 싶지 않으면 지구를 골라요.")})
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 10)
	body.add_child(grid)
	for code: String in Countries.listed():
		var words := Countries.name_of(code)
		var made := Ui.choice(words, code == now, func() -> void:
			pick.call(code)
			close()
		, Ui.fitted(words, "bold", Ui.BODY, WIDE - 104.0))
		made.icon = Flags.texture(code, 24.0)
		made.add_theme_constant_override("icon_max_width", 36)
		made.add_theme_constant_override("h_separation", 12)
		for state: String in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
			made.add_theme_color_override(state, Color.WHITE)
		made.alignment = HORIZONTAL_ALIGNMENT_LEFT
		made.custom_minimum_size.x = WIDE
		made.clip_text = false
		grid.add_child(made)
		if code == now:
			Ui.focus(made)


func close() -> void:
	_back.call()
