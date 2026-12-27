extends VBoxContainer
## 하나만 골라 할 놀이를 종류마다 한 줄씩 늘어놓은 것. 줄 앞에 종류의 이름이 있고, 단추는 줄마다 같은 자리에 선다.

const Say := preload("res://src/core/say.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Race := preload("res://src/content/race.gd")
const Games := preload("res://scenes/games/registry.gd")
const GAP := 12
const NAME_WIDE := 172.0          ## 종류 이름이 서는 폭
const SIDE := 12.0                ## 단추 안의 옆 여백
const LEAST := 18                 ## 이보다 작게 줄어들 이름이면 두 줄로 쓴다


## pick: (놀이 id) 고르면 부른다
func setup(width: float, pick: Callable) -> Control:
	add_theme_constant_override("separation", GAP)
	var most := 0
	for kind: Array in Race.KINDS:
		most = maxi(most, kind[1].size())
	var wide := floorf((width - NAME_WIDE - GAP * most) / most)
	var size_ := Ui.BODY                          # 가장 긴 이름에 맞춘 크기를 모두가 함께 쓴다
	for id: String in Race.SINGLES:
		size_ = mini(size_, Ui.fitted(Games.name_of(id), "bold", Ui.BODY, wide - SIDE * 2.0 - 4.0))
	var folded := size_ < LEAST
	size_ = maxi(size_, LEAST)
	for kind: Array in Race.KINDS:
		var line := Ui.row(GAP)
		var name_ := Ui.para(Say.t(kind[0]), NAME_WIDE)
		name_.add_theme_font_override("font", Ui.font("bold"))
		name_.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		name_.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(name_)
		for id: String in kind[1]:
			var made := Ui.button(Games.name_of(id), pick.bind(id), size_)
			for state: String in ["normal", "hover", "pressed"]:
				var style := made.get_theme_stylebox(state)
				style.content_margin_left = SIDE
				style.content_margin_right = SIDE
				if folded:
					style.content_margin_top -= 8.0
					style.content_margin_bottom -= 8.0
			if folded:
				made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				made.add_theme_constant_override("line_spacing", -6)
			made.custom_minimum_size = Vector2(wide, 50)
			made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			line.add_child(made)
		add_child(line)
	return self
