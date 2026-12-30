extends "res://scenes/ui/sheet.gd"
## 가마. 파낸 재료 둘을 넣고 구우면 내 행성에 놓을 물건이 나온다. 무엇이 나올지는 정해져 있고(뽑기가 아니다),
## 아무것도 되지 않는 짝이면 재료는 그대로 돌아온다. 오른쪽 공책에는 찾은 짝이 남고, 못 찾은 칸에는 재료 하나가 귀띔으로 적혀 있다.

signal wants_thing(kind: String)       ## 만든 것(또는 가마)을 땅에 놓으러 간다

const Icons := preload("res://src/ui/icons.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Things := preload("res://src/content/home_things.gd")
const Ground := preload("res://src/content/home_ground.gd")
const Korean := preload("res://src/core/korean.gd")

const LEFT := 430.0
const CELL := 104.0
const ACROSS := 5
const RIGHT := CELL * ACROSS + 10.0 * (ACROSS - 1)
const SLOT := 112.0
const STUFF := Vector2(136, 132)

var _main: Node
var _slots: Array = ["", ""]           ## 넣어 둔 재료 둘
var _trays: Array = []
var _cards := {}
var _cells := {}
var _fire: Button
var _oven: TextureRect
var _tell: Label
var _name: Label
var _place_it: Button
var _count: Label
var _picked := ""                      ## 공책에서 보고 있는 것
var _burning := false


func setup_kiln(main: Node) -> void:
	_main = main
	setup(Say.t("가마"), LEFT + RIGHT + 48.0 + 80.0, {"subtitle": Say.t("재료 둘을 넣고 구워요. 맞는 짝이 아니면 재료는 그대로 돌아와요.")})
	var line := Ui.row(48)
	body.add_child(line)
	_build_oven(line)
	_build_notes(line)
	var row := Ui.row(int((LEFT + RIGHT + 48.0 - STUFF.x * Ground.STUFF.size()) / (Ground.STUFF.size() - 1)))
	for stuff: String in Ground.order():
		row.add_child(_stuff_card(stuff))
	body.add_child(row)
	_refresh()
	_show_words()


# ── 왼쪽: 가마와 넣는 칸 둘 ──

func _build_oven(line: HBoxContainer) -> void:
	var side := Ui.column(12)
	side.custom_minimum_size.x = LEFT
	line.add_child(side)
	_oven = _picture("home_kiln", 190.0)
	_oven.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	side.add_child(_oven)
	var trays := Ui.row(18)
	trays.alignment = BoxContainer.ALIGNMENT_CENTER
	for index: int in range(2):
		if index == 1:
			var plus := Ui.text("+", Ui.TITLE, Ui.INK_SOFT)
			plus.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			trays.add_child(plus)
		var tray := Ui.button("", _empty.bind(index))
		tray.custom_minimum_size = Vector2(SLOT, SLOT)
		tray.set_meta("tray", index)
		var art := _picture("", SLOT - 24.0)
		art.position = Vector2(12, 12)
		art.size = Vector2.ONE * (SLOT - 24.0)
		tray.add_child(art)
		trays.add_child(tray)
		_trays.append({"button": tray, "art": art})
	side.add_child(trays)
	_fire = Ui.action(Say.t("굽기"), burn, 26)
	_fire.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_fire.set_meta("act", "burn")
	side.add_child(_fire)


# ── 오른쪽: 찾은 짝을 적는 공책 ──

func _build_notes(line: HBoxContainer) -> void:
	var side := Ui.column(12)
	side.custom_minimum_size.x = RIGHT
	line.add_child(side)
	_count = Ui.text("", Ui.BODY, Ui.INK, true)
	side.add_child(_count)
	var grid := GridContainer.new()
	grid.columns = ACROSS
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	for kind: String in Things.crafts():
		var cell := Ui.choice("", false, _look.bind(kind))
		cell.custom_minimum_size = Vector2(CELL, 84)
		cell.set_meta("found", kind)
		var art := _picture("", 72.0)
		art.custom_minimum_size = Vector2.ZERO            # 찾은 것은 크게, 귀띔은 작게 바꿔 놓는다(_refresh)
		cell.add_child(art)
		var mark := Ui.text("+ ?", Ui.SMALL, Ui.INK_SOFT, true)
		mark.position = Vector2(CELL * 0.5 + 6.0, 28)
		cell.add_child(mark)
		grid.add_child(cell)
		_cells[kind] = {"button": cell, "art": art, "mark": mark}
	side.add_child(grid)
	var foot := Ui.row(16)
	foot.custom_minimum_size.y = 104.0
	var told := Ui.column(4)
	told.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name = Ui.text("", Ui.BODY, Ui.INK, true)
	told.add_child(_name)
	_place_it = Ui.button(Say.t("놓으러 가기"), func() -> void: wants_thing.emit("kiln" if _picked.is_empty() else _picked), Ui.SMALL)
	_place_it.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_place_it.set_meta("act", "place")
	var wide := 0.0
	for words: String in [Say.t("가마 놓기"), Say.t("놓으러 가기")]:          # 두 글 가운데 긴 것에 맞춰 이야기의 폭을 정한다
		_place_it.text = Say.tight(words)
		wide = maxf(wide, _place_it.get_combined_minimum_size().x)
	_tell = Ui.para("", RIGHT - wide - 16.0, Ui.SMALL)
	told.add_child(_tell)
	foot.add_child(told)
	foot.add_child(_place_it)
	side.add_child(foot)


## 가지고 있는 재료 한 장. 누르면 빈 칸에 들어간다
func _stuff_card(stuff: String) -> Button:
	var card := Ui.choice("", false, add_stuff.bind(stuff))
	card.custom_minimum_size = STUFF
	card.set_meta("stuff", stuff)
	var art := _picture("stuff_" + stuff, 78.0)
	art.position = Vector2((STUFF.x - 78.0) * 0.5, 8)
	art.size = Vector2.ONE * 78.0
	card.add_child(art)
	var words := Ui.text("", Ui.SMALL, Ui.INK)
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.position = Vector2(6, STUFF.y - 38.0)
	words.size = Vector2(STUFF.x - 12.0, 26)
	card.add_child(words)
	_cards[stuff] = {"button": card, "art": art, "words": words}
	return card


func _picture(name_: String, side: float) -> TextureRect:
	var art := TextureRect.new()
	if not name_.is_empty():
		art.texture = Icons.thing(name_)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.custom_minimum_size = Vector2(side, side)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return art


func _home() -> Dictionary:
	return _main.session.state()["home"]


## 칸에 넣어 둔 것을 빼고 남은 수
func _spare(stuff: String) -> int:
	return int(_home()["stock"].get(stuff, 0)) - _slots.count(stuff)


# ── 하는 일 ──

func add_stuff(stuff: String) -> void:
	if _burning or _spare(stuff) <= 0:
		return
	var at := _slots.find("")
	if at < 0:
		_slots = [_slots[1], ""]             # 두 칸이 다 찼으면 먼저 넣은 것을 뺀다
		at = 1
	_slots[at] = stuff
	_picked = ""
	Sfx.play("pop", 0.7, 0.9 + 0.2 * at)
	_refresh()
	_show_words()


func _empty(index: int) -> void:
	if _burning or _slots[index].is_empty():
		return
	_slots[index] = ""
	_refresh()
	_show_words()


## 공책의 한 칸을 본다. 찾은 것은 이야기를, 못 찾은 것은 귀띔을 보여 준다
func _look(kind: String) -> void:
	if _burning:
		return
	_picked = kind
	_refresh()
	_show_words()


func burn() -> void:
	if _burning or _fire.disabled:
		return
	_burning = true
	_refresh()
	var one: String = _slots[0]
	var two: String = _slots[1]
	Sfx.play("whoosh", 0.6)
	if not Ui.Settings.value("calm"):
		_oven.pivot_offset = _oven.size * Vector2(0.5, 0.95)
		var puff := create_tween()
		for beat: int in range(3):
			puff.tween_property(_oven, "scale", Vector2(1.05, 0.94), 0.12).set_trans(Tween.TRANS_SINE)
			puff.tween_property(_oven, "scale", Vector2(0.97, 1.05), 0.12).set_trans(Tween.TRANS_SINE)
		puff.tween_property(_oven, "scale", Vector2.ONE, 0.10)
		await puff.finished
	else:
		await get_tree().create_timer(0.3).timeout
	if not is_inside_tree():
		return
	_burning = false
	var done: Dictionary = _main.session.dispatch({"type": "HOME_FIRE", "one": one, "two": two})
	_slots = ["", ""]
	var made := Things.craft(one, two)
	if not done["ok"]:
		_main.toast(done["message"])
		made = ""
	_picked = made
	Sfx.play("found" if not made.is_empty() else "miss")
	_refresh()
	_show_words()
	if made.is_empty():
		_name.text = Say.t("아무것도 되지 않았어요.")
		_tell.text = Ui.keep(Say.t("재료는 그대로 돌아왔어요. 다른 짝을 넣어 봐요."))
	elif not Ui.Settings.value("calm"):
		var art: TextureRect = _cells[made]["art"]
		art.pivot_offset = art.size * 0.5
		art.scale = Vector2.ONE * 0.3
		create_tween().tween_property(art, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# ── 보이기 ──

func _refresh() -> void:
	var home := _home()
	for stuff: String in _cards:
		var left := _spare(stuff)
		var card: Dictionary = _cards[stuff]
		card["button"].disabled = left <= 0 or _burning
		card["art"].modulate = Color.WHITE if left > 0 else Color(0.62, 0.72, 0.80, 0.5)
		var words := "%s %d" % [Ground.name_of(stuff), left]
		card["words"].add_theme_font_size_override("font_size", Ui.fitted(words, "text", Ui.SMALL, STUFF.x - 14.0))
		card["words"].add_theme_color_override("font_color", Ui.INK if left > 0 else Ui.INK_SOFT)
		card["words"].text = words
	for index: int in range(2):
		_trays[index]["art"].texture = Icons.thing("stuff_" + _slots[index]) if not _slots[index].is_empty() else null
	for kind: String in _cells:
		var found: bool = kind in home["made"]
		var cell: Dictionary = _cells[kind]
		cell["art"].texture = Icons.thing("home_" + kind if found else "stuff_" + Things.of(kind)["made"][0])
		cell["art"].size = Vector2.ONE * (72.0 if found else 44.0)
		cell["art"].position = Vector2((CELL - 72.0) * 0.5, 6) if found else Vector2(8, 20)
		cell["art"].modulate = Color.WHITE if found else Color(1, 1, 1, 0.55)
		cell["mark"].visible = not found
		Ui.mark_chosen(cell["button"], kind == _picked)
		cell["mark"].add_theme_color_override("font_color", Ui.PAPER if kind == _picked else Ui.INK_SOFT)
	_count.text = Say.t("찾은 짝 %d / %d") % [home["made"].size(), _cells.size()]
	_fire.disabled = _burning or not _trouble().is_empty() or "" in _slots


## 넣어 둔 짝을 구울 수 없는 까닭
func _trouble() -> String:
	if "" in _slots:
		return ""
	var kind := Things.craft(_slots[0], _slots[1])
	if kind in _home()["made"]:
		return Say.t("이 짝으로는 %s 만들어요. 이미 찾았어요.") % Korean.josa(Things.name_of(kind), "을")
	if Ground.pair(_slots[0], _slots[1]) in _home()["tried"]:
		return Say.t("이 짝은 넣어 봤어요. 아무것도 되지 않아요.")
	return ""


func _show_words() -> void:
	var home := _home()
	var found: bool = _picked in home["made"]
	_place_it.visible = found or (_picked.is_empty() and home["made"].is_empty() and "" in _slots and not home["things"].any(func(thing: Dictionary) -> bool: return thing["kind"] == "kiln"))
	_place_it.text = Say.tight(Say.t("놓으러 가기") if found else Say.t("가마 놓기"))
	if found:
		_name.text = Things.name_of(_picked)
		_tell.text = Ui.keep(Things.tale_of(_picked))
	elif not _picked.is_empty():
		_name.text = Say.t("아직 못 찾은 짝")
		_tell.text = Ui.keep(Say.t("%s에 무엇을 더 넣으면 될까요?") % Ground.name_of(Things.of(_picked)["made"][0]))
	else:
		var why := _trouble()
		_name.text = ""
		_tell.text = Ui.keep(why if not why.is_empty() else Say.t("아래의 재료를 눌러 두 칸을 채워요. 재료는 땅을 파면 나와요."))
	_name.visible = not _name.text.is_empty()
