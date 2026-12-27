extends "res://scenes/ui/sheet.gd"
## 순위표에 적을 나라나 지역을 고른다. 대륙을 고르면 그 대륙의 나라만 보인다. 고르고 싶지 않은 사람은 맨 앞의 지구를 고른다.

const Countries := preload("res://src/content/countries.gd")
const Flags := preload("res://src/ui/flags.gd")
const WIDE := 252.0
const COLUMNS := 4
const GAP := 14

var _back: Callable
var _pick: Callable
var _now := ""
var _tabs: Array = []
var _grid: GridContainer


## pick: (글자) 고른 나라를 적어 둘 곳, back: 접으면 다시 펼칠 것
func setup_lands(now: String, pick: Callable, back: Callable) -> void:
	_back = back
	_pick = pick
	_now = now
	var full := WIDE * COLUMNS + GAP * (COLUMNS - 1)
	setup(Say.t("나라·지역 고르기"), full + 80.0, {"subtitle": Say.t("순위표에서 내 이름 옆에 붙을 깃발이에요. 나라를 알리고 싶지 않으면 지구를 골라요.")})
	var tabs := HFlowContainer.new()
	tabs.add_theme_constant_override("h_separation", 12)
	tabs.add_theme_constant_override("v_separation", 10)
	body.add_child(tabs)
	var names := Countries.CONTINENTS.map(func(one: Array) -> String: return Say.t(one[0]))
	var size_ := Ui.even(names, 24, full)
	for index: int in range(names.size()):
		var made := Ui.choice(names[index], false, show_continent.bind(index), size_)
		_tabs.append(made)
		tabs.add_child(made)
	_grid = GridContainer.new()
	_grid.columns = COLUMNS
	_grid.add_theme_constant_override("h_separation", GAP)
	_grid.add_theme_constant_override("v_separation", 10)
	var most := 0
	for index: int in range(Countries.CONTINENTS.size()):
		most = maxi(most, Countries.listed(index).size() + 1)
	_grid.custom_minimum_size.y = ceilf(most / float(COLUMNS)) * 63.0 - 10.0          # 대륙을 바꿔도 종이의 키가 그대로이게
	body.add_child(_grid)
	var first := Countries.continent_of(now)
	if first < 0:
		first = maxi(Countries.continent_of(Countries.guess()), 0)
	show_continent(first)
	Ui.focus(_tabs[first])


func show_continent(index: int) -> void:
	for slot: int in range(_tabs.size()):
		Ui.mark_chosen(_tabs[slot], slot == index)
	Ui.clear(_grid)
	for code: String in [Countries.EARTH] + Countries.listed(index):
		_grid.add_child(_land(code))


func _land(code: String) -> Button:
	var words := Countries.name_of(code)
	var made := Ui.choice(words, code == _now, func() -> void:
		_pick.call(code)
		close()
	, Ui.fitted(words, "bold", Ui.BODY, WIDE - 104.0))
	made.icon = Flags.texture(code, 24.0)
	made.add_theme_constant_override("icon_max_width", 36)
	made.add_theme_constant_override("h_separation", 12)
	for state: String in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
		made.add_theme_color_override(state, Color.WHITE)
	made.alignment = HORIZONTAL_ALIGNMENT_LEFT
	made.custom_minimum_size.x = WIDE
	made.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	made.clip_text = false
	return made


func close() -> void:
	_back.call()
