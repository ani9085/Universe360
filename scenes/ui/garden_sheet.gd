extends "res://scenes/ui/sheet.gd"
## 꾸미기 종이. 아래에 낮게 펴 두고 걸어 다니며 쓴다. 하는 일은 셋이다: 물건 놓기, 길 그리기, 땅 파기.
## 물건은 한 번에 여덟 가지만 보이고, 하나를 들면 놓기와 돌리기만 남는다.

signal wants_put

const Icons := preload("res://src/ui/icons.gd")
const Things := preload("res://src/content/home_things.gd")
const Lines := preload("res://src/content/home_lines.gd")
const Ground := preload("res://src/content/home_ground.gd")
const Home := preload("res://src/home/home.gd")
const Gates := preload("res://src/home/gates.gd")
const GateSheet := preload("res://scenes/ui/gate_sheet.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Guests := preload("res://src/content/home_guests.gd")
const Stamp := preload("res://scenes/ui/stamp.gd")

const MODES: Array = [["put", "물건 놓기"], ["draw", "길 그리기"], ["dig", "땅 파기"]]
const EACH := 8
const WIDE := 1240.0
const CARD := Vector2(136, 138)
const ART := 84.0
const CORE := Vector2(188, 138)      ## 흙심 한 칸
const TALL := 196.0

var stops_walk := false

var _main: Node
var _garden: Node3D
var _page := 0
var _mode := "put"
var _box: VBoxContainer
var _tell: Label
var _put: Button
var _told := ""
var _pen := "stones"               ## 마지막에 쓴 붓
var _left: Label
var _pace: Button
var _layers: Array = []            ## 흙심의 세 칸 [{box, art, words}]
var _shown := ""                   ## 흙심에 적어 둔 것
var _digs := false                 ## 팔 자리를 고르는 중
var _known: Array = []             ## 지금 할 수 있는 일들. 늘어나면 한 번 알려 준다
var _need: Dictionary = {}         ## 아직 들어주지 않은 손님의 부탁
var _stray := -1                   ## 부탁한 물건이 다 있는데 자리가 맞지 않으면, 옮길 물건의 번호
var _streams: Array = []           ## 처음부터 있던 강들. 물가에 놓는 부탁을 셈할 때 쓴다
var _spot := Vector2.INF           ## 아래의 말을 셈한 자리
var _advice := ""                  ## 이 자리에 놓으면 손님의 부탁이 어떻게 되는지
static var _opened: Dictionary = {}          ## 이번에 게임을 켠 뒤로 펴 본 일들
var _strayed := ""                 ## 자리가 맞지 않게 놓았을 때 띄운 거리 안내
var _met := false                  ## 부탁이 이루어져 손님에게 보여 주려는 참


func setup_garden(main: Node, garden: Node3D) -> void:
	_main = main
	_garden = garden
	setup("", WIDE + 80.0, {"side": "bottom", "shade": false, "head": false})
	_box = Ui.column(14)
	_box.custom_minimum_size = Vector2(WIDE, TALL)
	body.add_child(_box)
	_garden.drawn.connect(_measure)
	_garden.drawn.connect(func() -> void: _came_true.call_deferred())
	_known = modes(main.session.state())
	_need = _wish()
	_streams = main.session.home.streams(main.session.state())
	_open_page()
	show_shelf()


## 손님이 부탁한 물건이 있는 쪽부터 편다
func _open_page() -> void:
	var asked := _asked()
	for number: int in range(Things.pages().size()):
		if not asked.is_empty() and asked[0] in Things.pages()[number][1]:
			_page = number


func _wish() -> Dictionary:
	var state: Dictionary = _main.session.state()
	var guest: Dictionary = state["home"].get("guest", {})
	return {} if guest.is_empty() or guest["done"] or _main.session.home.granted(state) >= 0 else guest["need"]


## 부탁을 들어주려면 더 놓을 물건들
func _still() -> Array:
	return [] if _need.is_empty() else Guests.still(_main.session.state()["home"], _need)


## 우표를 붙일 카드들: 더 놓을 물건, 다 놓았는데 자리가 안 맞으면 옮길 물건. 부탁이 이루어질 때까지 사라지지 않는다
func _asked() -> Array:
	var home: Dictionary = _main.session.state()["home"]
	_stray = -1 if _need.is_empty() else Guests.stray(home, _need)
	return _still() if _stray < 0 else [_need["of"]]


## 방금 한 일로 손님의 부탁이 이루어졌으면 손님에게 보여 주러 갈지 묻는다
func _came_true() -> bool:
	if _need.is_empty() or not is_instance_valid(_garden) or _main.sheet() != self:
		return false
	var had := _need
	_need = _wish()
	if not _need.is_empty() or _main.session.state()["home"].get("guest", {}).is_empty():
		return false
	_show_met(had)
	return true


func _show_met(need: Dictionary) -> void:
	_mode = "put"
	_layers = []
	_digs = false
	_pace = null
	_tell = null
	_left = null
	_garden.drop()
	Ui.clear(_box)
	_box.custom_minimum_size.y = TALL
	_met = true
	var line := Ui.row(24)
	line.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_box.add_child(line)
	line.add_child(_art("home_" + str(need["of"]), 120.0))
	var words := Ui.column(6)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(words)
	words.add_child(Ui.title(Say.t("손님이 부탁한 대로 됐어요!"), 34))
	words.add_child(Ui.para(Guests.task(need), 460.0))
	var acts := Ui.row(12)
	acts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(acts)
	_act(acts, Say.t("손님에게 보여 주기"), "F", _show_guest, true)
	_act(acts, Say.t("더 꾸미기"), "", show_shelf)


func _show_guest() -> void:
	_met = false
	_main.view.see_guest()


## 손님이 부탁한 물건의 카드에 붙이는 작은 우표. 손님 머리 위의 빨간 말풍선과 같은 그림이다
func _add_mark(card: Button) -> void:
	var mark := Control.new()
	mark.size = Vector2(40, 44)
	mark.position = Vector2(5, 5)
	mark.pivot_offset = mark.size * 0.5
	mark.rotation = -0.14
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.draw.connect(func() -> void:
		var edge := Stamp._perforated(mark.size)
		mark.draw_colored_polygon(Transform2D(0.0, Vector2(0, 2)) * edge, Color(Ui.NIGHT, 0.2))
		mark.draw_colored_polygon(edge, Ui.STAMP_PAPER))
	var sign_ := Ui.icon("talk", 27, Ui.POSTBOX)
	sign_.position = Vector2(6.5, 8.5)
	mark.add_child(sign_)
	card.add_child(mark)
	card.set_meta("asked", true)
	if not Touch.on:
		card.tooltip_text = Say.t("손님이 부탁한 물건이에요.")


## 이 자리에 놓으면 손님의 부탁이 어떻게 되는지 한 줄. 곁으로 가야 할 물건에는 땅 위에 이름표를 띄운다
func _advise(one: Dictionary) -> String:
	if _need.is_empty():
		return ""
	var told := Guests.advice(_main.session.state()["home"], _need, _streams, one)
	_garden.mate = told.get("mate", -1)
	return Guests.advice_words(told, _garden.name_of(_garden.things[_garden.mate]["kind"]) if _garden.things.has(_garden.mate) else "")


## 할 수 있는 일은 하나씩 나온다: 물건을 둘 놓으면 길, 넷 놓으면 땅 파기.
## 손님이 길을 부탁하면 그때 바로 나오고, 이미 그렸거나 판 적이 있으면 늘 있다
static func modes(state: Dictionary) -> Array:
	var home: Dictionary = state["home"]
	var things: int = home.get("things", []).size()
	var asks: String = home.get("guest", {}).get("need", {}).get("type", "")
	var dug: bool = int(home.get("dug", 0)) > 0 or things >= 4
	var out: Array = ["put"]
	if dug or things >= 2 or asks in ["path", "line"] or not home.get("lines", []).is_empty():
		out.append("draw")
	if dug:
		out.append("dig")
	return out


## 물건을 고르는 쪽
func show_shelf() -> void:
	_met = false
	_tell = null
	_left = null
	_pace = null
	_layers = []
	_digs = false
	_garden.drop()
	Ui.clear(_box)
	_box.custom_minimum_size.y = CARD.y if _slim() else TALL
	if _slim():
		_fill_mode()
		return
	var state: Dictionary = _main.session.state()
	var top := Ui.row(10)
	if _known.size() < 2:
		top.add_child(Ui.text(Say.t(MODES[0][1]), Ui.BODY, Ui.INK, true))
	for one: Array in MODES:
		if one[0] not in _known or _known.size() < 2:
			continue
		var tab := Ui.choice(Say.t(one[1]), one[0] == _mode, func() -> void: show_mode(one[0]), Ui.SMALL)
		tab.focus_mode = Control.FOCUS_NONE
		tab.set_meta("tab", one[0])
		if _is_new(one[0], state["home"]):
			var star := Ui.icon("star", 18, Ui.STAR)
			star.anchor_left = 1.0                   # 글 오른쪽의 빈 귀퉁이에 둔다. 밖으로 걸치면 옆 단추에 가린다(2027-01-01, 아홉 번째 심사)
			star.anchor_right = 1.0
			star.offset_left = -21.0
			star.offset_right = 3.0
			star.offset_top = -3.0
			star.offset_bottom = 21.0
			star.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tab.add_child(star)
			tab.set_meta("new", true)
		top.add_child(tab)
	top.add_child(Ui.spring())
	match _mode:
		"put":
			_add_pager(top)
			top.add_child(Ui.gap(1))
			top.add_child(Ui.text(Say.t("놓은 물건 %d / %d") % [_main.session.home.placed(state), _main.session.home.most()], Ui.SMALL, Ui.INK_SOFT))
		"draw":
			_left = Ui.text("", Ui.SMALL, Ui.INK_SOFT)
			top.add_child(_left)
		"dig":
			top.add_child(Ui.text(Say.t("판 자리 %d / %d") % [_main.session.home.pits(state), _main.session.home.pits_most()], Ui.SMALL, Ui.INK_SOFT))
	var post := Ui.link(Say.t("그림 엽서"), func() -> void: _main.open_post(), Ui.SMALL)
	post.focus_mode = Control.FOCUS_NONE
	post.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	post.set_meta("act", "post")
	top.add_child(Ui.gap(1))
	top.add_child(post)
	var shut := Ui.icon_button("close", Say.t("닫기 (Esc)"), close)
	shut.focus_mode = Control.FOCUS_NONE
	top.add_child(shut)
	_box.add_child(top)
	if _mode != "put":
		_fill_mode()
		return
	var line := Ui.row(int((WIDE - CARD.x * EACH) / (EACH - 1)))
	var asked := _asked()
	for kind: String in Things.pages()[_page][1]:
		line.add_child(_card(kind, state, kind in asked))
	_box.add_child(line)


## 새로 열렸는데 아직 펴 보지 않은 일. 길과 땅 파기가 잇달아 열리면 앞의 것을 놓치기 쉽다
static func _is_new(mode: String, home: Dictionary) -> bool:
	return not _opened.has(mode) and ((mode == "draw" and home["lines"].is_empty()) or (mode == "dig" and int(home["dug"]) == 0))


## 하는 일을 바꾼다: put 놓기, draw 긋기, dig 파기
func show_mode(mode: String) -> void:
	_mode = mode
	_opened[mode] = true
	show_shelf()


func take_pen(pen: String) -> void:
	_pen = pen
	show_mode("draw")


func _fill_mode() -> void:
	if _mode == "draw":
		_show_pens()
	else:
		_show_dig()


## 물건 묶음을 앞뒤로 넘긴다
func _add_pager(top: HBoxContainer) -> void:
	for step: int in [-1, 1]:
		var turn_ := Ui.icon_button("back" if step < 0 else "forward", Say.t("앞의 물건들") if step < 0 else Say.t("다음 물건들"), func() -> void:
			_page = posmod(_page + step, Things.pages().size())
			show_shelf()
		)
		turn_.focus_mode = Control.FOCUS_NONE
		turn_.set_meta("act", "page%d" % step)
		if step > 0:
			var words := Say.t(Things.pages()[_page][0])
			var tag := Ui.text(words, Ui.fitted(words, "bold", Ui.BODY, 270.0), Ui.INK, true)
			tag.custom_minimum_size.x = 270.0
			tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			top.add_child(tag)
		top.add_child(turn_)


## 휴대폰에서 땅을 짚을 때는 종이를 한 줄로 줄인다. 두 줄이면 화면의 절반을 가려 짚을 땅이 남지 않는다
func _slim() -> bool:
	return _mode != "put" and Touch.on and Touch.grow > 1.15


## 한 줄로 줄인 종이의 앞머리: 물건 고르기로 돌아가는 화살표. 그 폭을 돌려준다
func _add_back(line: HBoxContainer) -> float:
	var back := Ui.icon_button("back", Say.t("물건 고르기"), show_mode.bind("put"))
	back.focus_mode = Control.FOCUS_NONE
	back.set_meta("act", "back")
	line.add_child(back)
	return back.get_combined_minimum_size().x * 2.0 + 24.0


func _add_shut(line: HBoxContainer) -> void:
	var shut := Ui.icon_button("close", Say.t("닫기 (Esc)"), close)
	shut.focus_mode = Control.FOCUS_NONE
	line.add_child(shut)


# ── 파기 ──

## 팔 자리를 고른다. 짚은 땅의 속이 흙심 세 칸에 미리 보인다(뽑기가 아니다)
func _show_dig() -> void:
	_garden.take(Ground.STAGES[0])
	_digs = true
	var line := Ui.row(18)
	var spare := _add_back(line) if _slim() else 0.0
	_add_core(line, -1)
	var side := _add_side(line, WIDE - CORE.x * 3.0 - 18.0 * 2.0 - spare)
	var acts := Ui.row(10)
	_put = Ui.action(Say.t("파기"), func() -> void: wants_put.emit())
	_put.focus_mode = Control.FOCUS_NONE
	_put.set_meta("act", "dig")
	acts.add_child(_put)
	_add_key(acts, "F")
	if Things.owned(_main.session.state(), "kiln", _main.session.balance):
		var kiln := Ui.button(Say.t("가마 열기"), func() -> void: _main.view.stoke())
		kiln.focus_mode = Control.FOCUS_NONE
		kiln.set_meta("act", "kiln")
		acts.add_child(kiln)
	side.add_child(acts)
	if _slim():
		_add_shut(line)
	_box.add_child(line)


## 파던 자리를 들여다본다. 판 층은 또렷하고, 아직 파지 않은 층은 흐리다
func show_hole(id: int) -> void:
	_garden.drop()
	_garden.hole = id
	_mode = "dig"
	_digs = false
	_shown = ""
	Ui.clear(_box)
	_box.custom_minimum_size.y = CORE.y if _slim() else TALL
	var one: Dictionary = _garden.things[id]
	var home: Dictionary = _main.session.state()["home"]
	var deep: int = Ground.STAGES.find(one["kind"])
	var layers: Array = Ground.under(home, one["at"])
	var line := Ui.row(18)
	line.size_flags_vertical = Control.SIZE_EXPAND_FILL
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	_add_core(line, deep)
	_show_core(layers)
	var side := _add_side(line, WIDE - CORE.x * 3.0 - 18.0 * 2.0 - 46.0)
	var words: String = Ground.tale(deep, home, layers[deep])
	_tell.text = Ui.keep(words)
	_told = words
	var acts := Ui.row(10)
	if not Ground.next_stage(one["kind"]).is_empty():
		var more := Ui.action(Say.t("더 깊이 파기"), deeper)
		more.focus_mode = Control.FOCUS_NONE
		more.set_meta("act", "deeper")
		acts.add_child(more)
		_add_key(acts, "F")
	var other := Ui.button(Say.t("다른 곳 파기"), show_mode.bind("dig"))
	other.focus_mode = Control.FOCUS_NONE
	other.set_meta("act", "other")
	acts.add_child(other)
	var fill := Ui.button(Say.t("메우기"), func() -> void:
		_garden.put_away(id)
		show_mode("dig")
	)
	fill.focus_mode = Control.FOCUS_NONE
	fill.set_meta("act", "fill")
	acts.add_child(fill)
	side.add_child(acts)
	_add_shut(line)
	line.get_child(-1).size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_box.add_child(line)


## 들여다보던 자리를 한 층 더 판다
func deeper() -> void:
	var id: int = _garden.hole
	if id < 0 or Ground.next_stage(_garden.things[id]["kind"]).is_empty():
		return
	var trouble: String = _garden.dig({"id": id})
	if trouble.is_empty():
		show_hole(id)
		_pop_layer()
	else:
		_main.toast(trouble)


## 막 파낸 층의 재료가 톡 튀어나온다
func _pop_layer() -> void:
	var deep: int = Ground.STAGES.find(_garden.things[_garden.hole]["kind"])
	var art: HBoxContainer = _layers[deep]["art"]
	if Ui.Settings.value("calm"):
		return
	art.pivot_offset = art.size * 0.5
	art.scale = Vector2.ONE * 0.2
	art.create_tween().tween_property(art, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.25)


func _add_key(acts: HBoxContainer, name_: String) -> void:
	if Touch.on:
		return
	var key := Ui.key(name_)
	key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	acts.add_child(key)


func _add_side(line: HBoxContainer, room: float) -> VBoxContainer:
	var side := Ui.column(10)
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	_told = "?"
	_tell = Ui.para("", room)
	_tell.custom_minimum_size.y = 62.0
	side.add_child(_tell)
	line.add_child(side)
	return side


## 땅에서 뽑아낸 흙심: 겉껍질, 맨틀, 핵이 나란히 붙어 있다. deep 까지 판 것은 또렷하게(-1 이면 아직 고르는 중이라 모두 또렷하게)
func _add_core(line: HBoxContainer, deep: int) -> void:
	var core := Ui.row(0)
	core.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_layers = []
	_shown = ""
	for index: int in range(Ground.LAYERS.size()):
		var box := Panel.new()
		var skin := Ui.box([Ui.SOIL, Ui.ROCK, Ui.METAL][index], 0, 0, 0)
		if index == 0:
			skin.corner_radius_top_left = 34
			skin.corner_radius_bottom_left = 34
		elif index == Ground.LAYERS.size() - 1:
			skin.corner_radius_top_right = 34
			skin.corner_radius_bottom_right = 34
		box.add_theme_stylebox_override("panel", skin)
		box.custom_minimum_size = CORE
		var name_ := Say.t(Ground.LAYERS[index])
		var head := Ui.text(name_, Ui.fitted(name_, "bold", Ui.SMALL, CORE.x - 24.0), Ui.INK, true)
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		head.position = Vector2(6, 7)
		head.size = Vector2(CORE.x - 12.0, 26)
		box.add_child(head)
		var art := Ui.row(2)
		art.alignment = BoxContainer.ALIGNMENT_CENTER
		art.position = Vector2(0, 32)
		art.size = Vector2(CORE.x, 72)
		box.add_child(art)
		var words := Ui.text("", Ui.SMALL, Ui.INK)
		words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		words.position = Vector2(6, 104)
		words.size = Vector2(CORE.x - 12.0, 26)
		box.add_child(words)
		if deep >= 0 and index > deep:
			art.modulate.a = 0.4
			head.modulate.a = 0.75
		core.add_child(box)
		_layers.append({"art": art, "words": words})
	line.add_child(core)


func _show_core(layers: Array) -> void:
	if str(layers) == _shown:
		return
	_shown = str(layers)
	for index: int in range(_layers.size()):
		var art: HBoxContainer = _layers[index]["art"]
		Ui.clear(art)
		var parts: Array = []
		for stuff: String in layers[index]:
			art.add_child(picture("stuff_" + stuff, 70.0 if layers[index][stuff] > 1 else 48.0))
			parts.append("%s %d" % [Ground.name_of(stuff), layers[index][stuff]])
		var words: String = "  ".join(parts)
		var tag: Label = _layers[index]["words"]
		tag.add_theme_font_size_override("font_size", Ui.fitted(words, "text", Ui.SMALL, CORE.x - 14.0))
		tag.text = words


static func picture(name_: String, side: float) -> TextureRect:
	var art := TextureRect.new()
	art.texture = Icons.thing(name_)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.custom_minimum_size = Vector2(side, side)
	art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return art


# ── 긋기 ──


## 붓 네 자루와 지우개. 고르면 곧바로 땅에 그을 수 있다
func _show_pens() -> void:
	var line := Ui.row(12)
	var spare := 0.0
	if _slim():
		spare = _add_back(line)
	for kind: String in Lines.order() + [_garden.RUB]:
		line.add_child(_pen_card(kind))
	var side := Ui.column(10)
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	_told = "?"
	var room := WIDE - CARD.x * 5 - 12.0 * 6 - spare
	_tell = Ui.para("", room)
	_tell.custom_minimum_size.y = 62.0
	side.add_child(_tell)
	var acts := Ui.row(10)
	_pace = Ui.button(Say.t("걸으며 긋기"), func() -> void: _garden.pace(_main.view.walker))
	_pace.focus_mode = Control.FOCUS_NONE
	_pace.set_meta("act", "pace")
	acts.add_child(_pace)
	if not Touch.on:
		var key := Ui.key("F")
		key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		acts.add_child(key)
	side.add_child(acts)
	line.add_child(side)
	if _slim():
		_left = Ui.text("", Ui.SMALL, Ui.INK_SOFT)
		_left.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		acts.add_child(_left)
		_add_shut(line)
	_box.add_child(line)
	_garden.hold_pen(_pen)
	_measure()


func _pen_card(kind: String) -> Button:
	var made := Ui.choice("", kind == _pen, func() -> void:
		_pen = kind
		show_shelf()
	)
	made.focus_mode = Control.FOCUS_NONE
	made.custom_minimum_size = CARD
	made.set_meta("pen", kind)
	var asked: bool = not _need.is_empty() and Guests.pen(_need) == kind and _still().is_empty()
	_dress(made, "line_" + (kind if kind != "brook" else _garden.laid.brook_kind()), Say.t("지우개") if kind == _garden.RUB else (Lines.name_of(kind) if kind != "brook" else Lines.brook_name(_garden.laid.brook_kind())), Ui.PAPER if kind == _pen else Ui.INK)
	if asked:
		_add_mark(made)
	return made


## 카드에 그림과 이름을 얹는다
func _dress(made: Button, picture: String, words: String, ink: Color = Ui.INK) -> TextureRect:
	var art := TextureRect.new()
	art.texture = Icons.thing(picture)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.size = Vector2(ART, ART)
	art.position = Vector2((CARD.x - ART) * 0.5, 10)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.add_child(art)
	var tag := Ui.name_in(words, CARD.x - 14.0, Ui.SMALL, true, 15)
	tag.add_theme_color_override("font_color", ink)
	tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tag.position = Vector2(7, 94)
	tag.size = Vector2(CARD.x - 14.0, 38)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.add_child(tag)
	return art


func _measure() -> void:
	if _left != null:
		_left.text = Say.t("더 그을 수 있는 길이 %d m") % int(_main.session.home.line_left(_main.session.state()))


## 붓을 든 동안의 한 줄 도움말
func _pen_words() -> String:
	if _garden.pacing:
		return Say.t("땅을 눌러 걸으면 걸은 자리를 따라 놓여요.") if Touch.on else Say.t("걸은 자리를 따라 놓여요.")
	if _pen == _garden.RUB:
		return Say.t("지울 선을 눌러요. 선 하나가 통째로 지워져요.")
	var how := Say.t("손가락으로 땅을 문지르면 그어져요.") if Touch.on else Say.t("땅을 누른 채 끌면 그어져요.")
	if _pen == "brook":
		match _garden.laid.brook_kind():
			"dry":
				return Say.t("별에 가까워서 물이 말라 있어요.") + "\n" + how
			"frozen":
				return Say.t("별에서 멀어서 물이 얼어 있어요.") + "\n" + how
			"lava":
				return Say.t("별에 바짝 붙어서 바위가 녹아 흘러요.") + "\n" + how
	return how + "\n" + (Say.t("두 손가락으로 끌면 둘러봐요.") if Touch.on else Say.t("오른쪽 단추로 끌면 둘러봐요."))


func _card(kind: String, state: Dictionary, asked: bool) -> Button:
	var balance: RefCounted = _main.session.balance
	var moves: bool = asked and _stray >= 0                 # 다 놓았는데 자리가 안 맞는다. 놓아 둔 것을 다시 든다
	var made := Ui.choice("", false, fetch.bind(_stray) if moves else hold.bind(kind))
	made.focus_mode = Control.FOCUS_NONE
	made.custom_minimum_size = CARD
	made.set_meta("kind", kind)
	var mine: bool = Things.owned(state, kind, balance)
	var used: bool = mine and not moves and Things.of(kind).get("one", false) and state["home"]["things"].any(func(thing: Dictionary) -> bool: return thing["kind"] == kind)
	made.disabled = not mine or used
	# 아직 받지 못한 것에는 누가 주는지, 만들지 못한 것에는 재료 하나를 적는다
	var words: String = Things.name_of(kind)
	var why := ""
	if not mine and Things.of(kind).has("from"):
		words = _main.session.catalog.short_name(Things.of(kind)["from"])
		why = Say.t("%s의 이웃과 아는 사이가 되면 받아요.") % Say.named(words)
	elif not mine and Things.of(kind).has("made"):
		words = "%s + ?" % Ground.name_of(Things.of(kind)["made"][0])
		why = Say.t("가마에 재료 둘을 넣어서 만들어요.")
	elif not mine and kind == Gates.KIND:
		words = Say.t("별문 짓기")
		made.disabled = false          # 재료를 모으는 물건이라, 얼마나 모았는지 언제든 볼 수 있다
		made.pressed.disconnect(hold.bind(kind))
		made.pressed.connect(show_plan)
	elif not mine:
		why = Say.t("땅을 처음 파면 생겨요.")
	var art := _dress(made, "home_" + kind, words, Ui.INK if mine else Ui.INK_SOFT)
	art.modulate = Color.WHITE if mine else Color(0.62, 0.72, 0.80, 0.55)
	made.tooltip_text = "" if Touch.on else why
	if used:
		art.modulate.a = 0.45
	if mine and not used and asked:
		_add_mark(made)
	return made


## 별문 짓기. 쇠와 수정을 모으면 짓고, 지으면 바로 들고 놓을 자리를 고른다
func show_plan() -> void:
	_mode = "put"
	_garden.drop()
	Ui.clear(_box)
	var home: Dictionary = _main.session.state()["home"]
	var cost: Dictionary = _main.session.home.gate_cost()
	var line := Ui.row(24)
	line.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_box.add_child(line)
	line.add_child(_art("home_" + Gates.KIND, 150.0))
	var words := Ui.column(6)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(words)
	words.add_child(Ui.title(Say.t("별문 짓기"), 34))
	words.add_child(Ui.para(Say.t("이웃 마을과 곧장 이어지는 문이에요. 우주선 창문에는 수정과 같은 성분으로 만든 유리를 많이 써요."), 560.0))
	var need := GateSheet.cost_row(cost, home["stock"].merged({"": 0}))
	words.add_child(need)
	var acts := Ui.row(12)
	acts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(acts)
	var make := _act(acts, Say.t("짓기"), "", build_gate, true)
	make.disabled = not Gates.affords(home["stock"], cost)
	if make.disabled:
		_act(acts, Say.t("땅 파러 가기"), "", show_mode.bind("dig"))
	_act(acts, Say.t("그만두기"), "", show_shelf)


func build_gate() -> void:
	var done: Dictionary = _main.session.dispatch({"type": "HOME_GATE"})
	if not done["ok"]:
		_main.toast(done["message"], "error")
		Sfx.play("error")
		return
	Sfx.play("jingle")
	hold(Gates.KIND)


func _art(name_: String, side: float) -> TextureRect:
	var art := TextureRect.new()
	art.texture = Icons.thing(name_)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.custom_minimum_size = Vector2(side, side)
	return art


## 물건을 들었다. id 를 주면 놓여 있던 것을 옮긴다. 판 자리는 옮기는 대신 들여다본다
func hold(kind: String, id: int = -1, fetched: bool = false) -> void:
	if Things.is_dug(kind):
		show_hole(id)
		return
	_forget_stray()
	_met = false
	_mode = "put"
	_layers = []
	_digs = false
	_pace = null
	_garden.take(kind, id, fetched)
	_spot = Vector2.INF
	_advice = ""
	Ui.clear(_box)
	var line := Ui.row(24)
	line.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_box.add_child(line)
	line.add_child(_art("home_" + kind, 120.0))
	var words := Ui.column(6)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(words)
	words.add_child(Ui.title(Things.name_of(kind), 34))
	_told = "?"
	_tell = Ui.para("", 460.0)
	_tell.custom_minimum_size.y = 62.0
	words.add_child(_tell)
	var acts := Ui.row(12)
	acts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(acts)
	_put = _act(acts, Say.t("놓기"), "F", func() -> void: wants_put.emit(), true)
	_act(acts, Say.t("방향 돌리기"), "G", _garden.rotate_ghost)
	if fetched and not Things.of(kind).get("one", false) and _main.session.home.placed(_main.session.state()) < _main.session.home.most():
		_act(acts, Say.t("새로 하나 더 놓기"), "", hold.bind(kind))
	elif id >= 0:
		_act(acts, Say.t("가방에 넣기"), "", func() -> void:
			_garden.put_away(id)
			show_shelf()
		)
	_act(acts, Say.t("그만두기"), "", show_shelf)


## 앞서 놓았을 때의 거리 안내를 거둔다. 다시 들어 옮기면 지난 일이다(아홉 번째 심사: 성공한 자리 곁에 앞의 거리가 남았다)
func _forget_stray() -> void:
	if not _strayed.is_empty():
		_main.say_now("", [_strayed])
		_strayed = ""


## 놓아 둔 것을 걷는 이의 앞으로 불러와 다시 든다. 그만두면 제자리에 남는다
func fetch(id: int) -> void:
	if _garden.things.has(id):
		hold(_garden.things[id]["kind"], id, true)


func _act(line: Control, words: String, key: String, callback: Callable, first: bool = false) -> Button:
	var spot := Ui.column(6)
	var made: Button = Ui.action(words, callback) if first else Ui.button(words, callback)
	made.focus_mode = Control.FOCUS_NONE
	made.set_meta("act", words)
	spot.add_child(made)
	var under: Control = Ui.key(key) if not key.is_empty() and not Touch.on else Ui.gap(30)
	under.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	spot.add_child(under)
	line.add_child(spot)
	return made


## 놓고 나면 같은 것을 또 놓을 수 있게 들고 있고, 하나뿐인 것과 옮긴 것은 고르는 쪽으로 돌아간다
func placed() -> void:
	if _garden.hole >= 0:
		show_hole(_garden.hole)
		_pop_layer()
		return
	_forget_stray()
	if _came_true():
		return
	var state: Dictionary = _main.session.state()
	var kind: String = _garden.kind
	if not _need.is_empty() and Guests.uses(_need, kind) and Guests.stray(state["home"], _need) >= 0:
		# 다 놓았는데 자리가 맞지 않는다. 무엇이 모자란지 알리고, 우표가 붙은 카드로 다시 들 수 있게 한다
		var moved: int = _garden.moving
		var words := _advise(state["home"]["things"].filter(func(one: Dictionary) -> bool: return moved < 0 or one["id"] == moved)[-1])
		_open_page()
		show_shelf()
		_strayed = words
		_main.toast(words)
		return
	var now := modes(state)
	if now.size() > _known.size():
		_main.toast({"draw": Say.t("이제 길도 그릴 수 있어요. 울타리, 등불 줄, 시내도 그어 봐요."), "dig": Say.t("이제 땅도 팔 수 있어요. 재료를 모으면 가마에서 물건을 구워요.")}[now[-1]], "home_potted")
		_known = now
	if _garden.moving >= 0 or Things.of(_garden.kind).get("one", false) or _main.session.home.placed(state) >= _main.session.home.most():
		show_shelf()
	else:
		_garden.rest()


func _process(_delta: float) -> void:
	if _pace != null and _tell != null and is_instance_valid(_garden):
		var help := _pen_words()
		if help != _told:
			_told = help
			_tell.text = Ui.keep(help)
			_pace.text = Say.t("그만 긋기") if _garden.pacing else Say.t("걸으며 긋기")
			_pace.disabled = _pen == _garden.RUB
		return
	if _tell == null or not is_instance_valid(_garden) or _garden.kind.is_empty():
		return
	var now: String = _garden.problem
	if _digs and _garden.flat != Vector2.INF:
		_show_core(Ground.under(_main.session.state()["home"], Home.pack(_garden.flat)))
	if now.is_empty() and _digs:
		now = Say.t("땅을 누르면 그 밑에 무엇이 있는지 보여요. 한 번 더 누르면 파요.") if Touch.on else Say.t("걸으면 그 밑에 무엇이 있는지 보여요. 자리마다 겉껍질이 달라요.")
	elif now.is_empty():
		if _garden.flat != _spot and _garden.flat != Vector2.INF:
			_spot = _garden.flat
			_advice = _advise({"id": _garden.moving if _garden.moving >= 0 else int(_main.session.state()["home"]["next"]), "kind": _garden.kind, "at": Home.pack(_spot), "turn": _garden.turn})
		now = _advice
	if now.is_empty():
		now = Say.t("땅을 누르면 자리가 보이고, 한 번 더 누르면 놓여요.") if Touch.on else Say.t("걸으면 함께 움직여요. 땅을 눌러도 놓을 수 있어요.")
	if now == _told:
		return
	_told = now
	_tell.text = Ui.keep(now)
	_tell.add_theme_color_override("font_color", Ui.INK if _garden.problem.is_empty() else Ui.POSTBOX)
	_put.disabled = not _garden.problem.is_empty()


func _unhandled_input(event: InputEvent) -> void:
	if _met and event.is_action_pressed("u360_use"):
		get_viewport().set_input_as_handled()
		_show_guest()
		return
	if is_instance_valid(_garden) and not _garden.kind.is_empty() and event.is_action_pressed("u360_dance"):
		_garden.rotate_ghost()
		get_viewport().set_input_as_handled()
