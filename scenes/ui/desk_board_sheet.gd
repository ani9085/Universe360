extends "res://scenes/ui/sheet.gd"
## 만든이의 할 일 게시판. 맨 위의 나무 자가 모은 점수를 가리키고, 그 아래에 할 일 열 가지가 세 묶음으로 붙어 있다.
## 정거장의 놀이를 누르면 그 정거장으로 날아가고, 게시판에서 시작하는 것은 바로 시작한다.

const Icons := preload("res://src/ui/icons.gd")
const Maker := preload("res://src/content/maker.gd")
const Games := preload("res://scenes/games/registry.gd")

const WIDE := 960.0
const RULER := Vector2(WIDE, 116)
const EDGE := 26.0                    ## 자의 양 끝에서 눈금까지
const TOP := 44.0                     ## 자의 윗변. 그 위에 바늘과 선물이 선다
const HALF_WIDE := 468.0

var _main: Node
var _yard: Node3D
var _page: VBoxContainer
var _ruler: Control
var _peek: Button                      ## '모으기 2가지'. 아래에 더 있을 때만 보인다
var _shown := 0.0                      ## 자의 바늘이 가리키는 점수


func setup_board(main: Node, yard: Node3D) -> void:
	_main = main
	_yard = yard
	setup(Say.t("The Prime Architect의 할 일 게시판"), WIDE + 80.0, {"subtitle": Say.t("별 하나는 40점, 둘은 70점, 셋은 100점이에요. 다시 하면 더 나은 쪽만 남아요.")})
	_page = Ui.column(20)
	body.add_child(_page)
	_shown = Maker.score(_maker())
	if is_instance_valid(_scroll):
		_scroll.get_v_scroll_bar().value_changed.connect(_look_below.unbind(1))
		_scroll.get_v_scroll_bar().changed.connect(_look_below)
	refresh()


func _maker() -> Dictionary:
	return _main.session.state()["maker"]


func refresh() -> void:
	Ui.clear(_page)
	let_go()
	var maker := _maker()
	var score := Maker.score(maker)
	_ruler = Control.new()
	_ruler.custom_minimum_size = RULER
	_ruler.draw.connect(_draw_ruler)
	_page.add_child(_ruler)
	if _shown != score:
		var tween := _ruler.create_tween()
		tween.tween_method(func(at: float) -> void:
			_shown = at
			_ruler.queue_redraw()
		, _shown, float(score), 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	var line := Ui.row(24)
	_page.add_child(line)
	var left := _group(line, Say.t("정거장에서 겨루기"))
	var first: Control = null
	for index: int in range(4):
		var made := _row("game%d" % index, Games.name_of(Maker.games(int(maker["round"]))[index]))
		left.add_child(made)
		if first == null:
			first = made
	var right := _group(line, Say.t("게시판에서 시작하기"))
	for key: String in ["run", "seek", "paint", "quiz"]:
		right.add_child(_row(key, Maker.name_of(key)))
	var walk := _group(_page, Say.t("돌아다니며 모으기"))
	var pair := Ui.row(24)
	walk.add_child(pair)
	pair.add_child(_tally("post", "letters", Maker.LETTERS))
	pair.add_child(_tally("heap", "heaps", Maker.HEAPS))
	var foot := Ui.row(16)
	_page.add_child(foot)
	var ready_: bool = score >= Maker.GOAL and not maker["wished"]
	var phone: bool = Touch.on and Touch.grow > 1.1
	var words := Say.t("The Prime Architect가 소원을 하나 들어준대요!") if ready_ else (Say.t("이번 소원은 이루어졌어요. 블랙홀로 다시 떨어지면 새 할 일이 열려요.") if maker["wished"] else Say.t("소원까지 %d점 남았어요.") % (Maker.GOAL - score))
	if preload("res://src/bond/maker_desk.gd").keeps(maker) and not ready_:
		words += " " + Say.t("맡아 둔 연료 선물은 탱크에 자리가 나면 드려요.")
	var told := Ui.para(words, 0.0, Ui.BODY, Ui.INK, )
	told.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	told.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(told)
	if phone and ready_:                   # 소원 단추를 아래에 붙이면 모으기 두 줄이 가려진다. 더 있다는 것을 곁에 적어 둔다
		foot = Ui.row(16)
		foot.custom_minimum_size.x = WIDE + 16.0      # 굴리는 칸은 막대만큼 더 넓다
		foot.add_child(_more())
		foot.add_child(Ui.spring())
		_page.add_child(foot)
	if ready_:
		var wish := Ui.action(Say.t("소원 빌기"), func() -> void: _yard.open_wish(), Ui.HEAD)
		wish.set_meta("act", "wish")
		foot.add_child(wish)
		first = wish
	if phone and ready_:
		keep_in_reach(foot)
	if first != null:
		Ui.focus(first)


## 아래에 모으기 두 가지가 더 있다. 누르면 거기까지 굴리고, 다 굴렸으면 사라진다
func _more() -> Button:
	var made := Ui.button(Say.t("모으기 2가지"), func() -> void: create_tween().tween_property(_scroll, "scroll_vertical", int(_scroll.get_v_scroll_bar().max_value), 0.01 if Ui.Settings.value("calm") else 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC))
	made.icon = Icons.texture("down", 30, Ui.INK)
	made.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	made.add_theme_constant_override("h_separation", 10)
	made.add_theme_constant_override("icon_max_width", 26)
	made.set_meta("act", "more")
	_peek = made
	return made


func _look_below() -> void:
	if not is_instance_valid(_peek):
		return
	var bar := _scroll.get_v_scroll_bar()
	var more: bool = bar.value + bar.page < bar.max_value - 40.0
	_peek.modulate.a = 1.0 if more else 0.0
	_peek.disabled = not more


func _group(to: Control, words: String) -> VBoxContainer:
	var made := Ui.column(8)
	made.add_child(Ui.text(words, Ui.BODY, Ui.INK_SOFT, true))
	to.add_child(made)
	return made


## 누르면 시작하는 할 일 한 줄. 왼쪽에 이름, 오른쪽에 받은 별
func _row(key: String, name_: String) -> Button:
	var made := Ui.button("", func() -> void: _yard.start(key))
	made.custom_minimum_size = Vector2(HALF_WIDE, 62)
	made.set_meta("act", key)
	made.tooltip_text = Maker.about(key)
	var words := Ui.text(name_, Ui.fitted(name_, "bold", Ui.BODY + 2, HALF_WIDE - 170.0), Ui.INK, true)
	words.position = Vector2(22, 0)
	words.size = Vector2(HALF_WIDE - 170.0, 58)
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	made.add_child(words)
	var got := Ui.stars(Maker.stars(_maker(), key), 3, 28.0)
	got.mouse_filter = Control.MOUSE_FILTER_IGNORE
	got.position = Vector2(HALF_WIDE - 118.0, 15)
	made.add_child(got)
	return made


## 돌아다니며 모으는 것 하나. 단추가 아니라서 테두리가 없다
func _tally(key: String, what: String, most: int) -> Control:
	var made := Ui.column(2)
	made.custom_minimum_size.x = HALF_WIDE
	var line := Ui.row(14)
	line.add_child(Ui.icon("letter" if key == "post" else "box", 28.0, Ui.STAR_DEEP))
	var done: int = _maker()[what].size()
	var enough: int = Maker.NEED[key][-1]
	var count := "%d / %d" % [done, enough if done < enough else most]      # 별 셋에 드는 만큼을 먼저 적고, 다 받은 다음에는 덤까지 적는다
	var name_ := Maker.name_of(key)
	var words := Ui.text(name_, Ui.fitted(name_, "bold", Ui.BODY + 2, HALF_WIDE - 246.0), Ui.INK, true)
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(words)
	line.add_child(Ui.spring())
	var many := Ui.text(count, Ui.BODY, Ui.INK_SOFT)
	many.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(many)
	var got := Ui.stars(Maker.stars(_maker(), key), 3, 28.0)
	got.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(got)
	made.add_child(line)
	made.add_child(Ui.para(Maker.about(key), HALF_WIDE, Ui.SMALL, Ui.INK_SOFT))
	return made


func _at(score: float) -> float:
	return EDGE + (RULER.x - EDGE * 2.0) * score / 1000.0


## 나무 자. 100점마다 긴 눈금과 숫자가 있고, 선물이 있는 두 자리에는 그림이 선다
func _draw_ruler() -> void:
	var wood := Rect2(0, TOP, RULER.x, 58)
	_ruler.draw_rect(Rect2(wood.position + Vector2(0, 5), wood.size), Ui.WOOD_DEEP)
	_ruler.draw_rect(wood, Ui.WOOD)
	_ruler.draw_rect(Rect2(EDGE, TOP, _at(_shown) - EDGE, 14), Ui.STAR)
	for step: int in range(41):
		var x := _at(step * 25.0)
		_ruler.draw_line(Vector2(x, TOP), Vector2(x, TOP + (24.0 if step % 4 == 0 else (17.0 if step % 2 == 0 else 11.0))), Ui.INK, 2.0)
	var face := Ui.font("bold")
	for step: int in range(11):
		var words := str(step * 100)
		var wide := face.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL).x
		_ruler.draw_string(face, Vector2(clampf(_at(step * 100.0) - wide * 0.5, 4.0, RULER.x - wide - 4.0), TOP + 46), words, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL, Ui.INK)
	var maker := _maker()
	_gift(Maker.HALF, "fuel", maker["half"])
	_gift(Maker.GOAL, "gift", maker["wished"])
	# 바늘
	var at := _at(_shown)
	_ruler.draw_colored_polygon(PackedVector2Array([Vector2(at - 11, TOP + 74), Vector2(at + 11, TOP + 74), Vector2(at, TOP + 56)]), Ui.POSTBOX)
	_ruler.draw_line(Vector2(at, TOP), Vector2(at, TOP + 58), Ui.POSTBOX, 3.0)


func _gift(score: int, icon_name: String, got: bool) -> void:
	var side := 42.0
	var spot := Rect2(_at(score) - side * 0.5, 0.0, side, side)
	_ruler.draw_texture_rect(Icons.thing(icon_name), spot, false, Color(1, 1, 1, 0.45 if got else 1.0))
	if got:
		_ruler.draw_texture_rect(Icons.texture("check", 26, Ui.INK), Rect2(spot.end - Vector2(18, 18), Vector2(20, 20)), false)
