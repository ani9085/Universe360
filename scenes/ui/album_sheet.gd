extends "res://scenes/ui/sheet.gd"
## 우표첩. 열한 장에 아홉 칸씩, 우주의 이론 아흔아홉 가지. 아직 오지 않은 칸은 어떻게 하면 오는지 알려 준다.

const LostMail := preload("res://src/content/lost_mail.gd")
const Stamp := preload("res://scenes/ui/stamp.gd")
const Korean := preload("res://src/core/korean.gd")
const Demo := preload("res://src/core/demo.gd")
const LightMail := preload("res://src/content/light_mail.gd")
const WallClock := preload("res://src/core/wall_clock.gd")

var _main: Node
var _sheet_id := ""
var _tabs: Dictionary = {}
var _grid: GridContainer
var _detail: VBoxContainer
var _picked := ""


func setup_album(main: Node, sheet_id: String = "") -> void:
	_main = main
	var state: Dictionary = main.session.state()
	var got: int = state["letters"]["received"].size()
	var all: int = main.session.letters.ids().size()
	setup(Say.t("우표첩"), 1160, {"cover": "album", "subtitle": Say.t("우주의 이론이 보낸 편지 %d통 가운데 %d통을 받았어요. 소인은 %d개 찍혔어요.") % [all, got, state["letters"]["right"].size()]})
	var tabs := HFlowContainer.new()
	tabs.add_theme_constant_override("h_separation", 10)
	tabs.add_theme_constant_override("v_separation", 10)
	for entry: Dictionary in main.session.letters.sheets():
		var id: String = entry["id"]
		var tab := Ui.choice(entry["name"], false, func() -> void: _open_page(id), Ui.SMALL)
		_tabs[id] = tab
		tabs.add_child(tab)
	if int(state["mail"]) > 0:
		add_to_head(Ui.button(Say.t("봉투에 그림 그리기") if str(state["mark"]).is_empty() else Say.t("서윤의 봉투 보기"), func() -> void: main.open_envelope(), Ui.SMALL))
	if LostMail.open(state, main.session.worlds.world_ids()):
		add_to_head(Ui.button(Say.t("지워진 편지 보기"), func() -> void: main.open_lost(), Ui.SMALL))
	if not Demo.on and not state["trips"].is_empty():          # 처음 펴는 단추는 지도에 있다
		add_to_head(Ui.button(Say.t("별자리 책 펼치기"), func() -> void: main.open_trips(), Ui.SMALL))
	if main.can_light():
		var here := not LightMail.waiting(state, WallClock.now()).is_empty()
		add_to_head(Ui.button(Say.t("빛 편지 답장 읽기") if here else Say.t("빛 편지 부치기"), func() -> void: main.open_light(), Ui.SMALL))
	if main.capsule_due():
		add_to_head(Ui.button(Say.t("그때의 내가 보낸 편지 열기"), func() -> void: main.open_capsule(str(state["capsule"]["place_id"])), Ui.SMALL))
	body.add_child(tabs)
	body.add_child(Ui.gap(4))
	var line := Ui.row(56)
	body.add_child(line)
	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.add_theme_constant_override("h_separation", 18)
	_grid.add_theme_constant_override("v_separation", 14)
	line.add_child(_grid)
	_detail = Ui.column(8)
	_detail.custom_minimum_size = Vector2(440, 0)
	line.add_child(_detail)
	var unread: Array = main.session.letters.unread(state)
	if sheet_id.is_empty():
		sheet_id = main.session.letters.letter(unread[0])["sheet"] if not unread.is_empty() else _fullest(state)
	# 처음에는 편지가 온 쪽만 꽂아 둔다. 나머지는 눌러서 펼친다
	var bare: Array = _tabs.keys().filter(func(id: String) -> bool: return id != sheet_id and not _any(state, id))
	if bare.size() > 1:
		for id: String in bare:
			_tabs[id].visible = false
		var more := Ui.link(Say.t("아직 빈 쪽 %d장 보기") % bare.size(), Callable(), Ui.SMALL)
		more.pressed.connect(func() -> void:
			for id: String in bare:
				_tabs[id].visible = true
			more.visible = false
			(_tabs[bare[0]] as Control).grab_focus()
		)
		more.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tabs.add_child(more)
	_open_page(sheet_id)


func _any(state: Dictionary, sheet_id: String) -> bool:
	return _main.session.letters.sheet_letters(sheet_id).any(func(id: String) -> bool: return id in state["letters"]["received"])


func _fullest(state: Dictionary) -> String:
	var best := "begin"
	var most := -1
	for entry: Dictionary in _main.session.letters.sheets():
		var count: int = _main.session.letters.sheet_letters(entry["id"]).filter(func(id: String) -> bool: return id in state["letters"]["received"]).size()
		if count > most:
			most = count
			best = entry["id"]
	return best


func _open_page(sheet_id: String) -> void:
	_sheet_id = sheet_id
	for id: String in _tabs:
		Ui.mark_chosen(_tabs[id], id == sheet_id)
	Ui.clear(_grid)
	var state: Dictionary = _main.session.state()
	var ids: Array = _main.session.letters.sheet_letters(sheet_id)
	var first := ""
	for id: String in ids:
		var owned: bool = id in state["letters"]["received"]
		var read: bool = id in state["letters"]["read"]
		if owned and (first.is_empty() or (not read and first in state["letters"]["read"])):
			first = id
		_grid.add_child(_slot(id, owned, read, id in state["letters"]["right"]))
	_show_detail(first if not first.is_empty() else ids[0])


func _slot(id: String, owned: bool, read: bool, marked: bool) -> Button:
	var slot := Button.new()
	slot.custom_minimum_size = Vector2(172, 188)
	for state: String in ["normal", "hover", "pressed"]:
		slot.add_theme_stylebox_override(state, Ui.box(Ui.CLEAR if state == "normal" else Ui.PAPER_SHADE))
	slot.add_theme_stylebox_override("focus", Ui.outline(Ui.AIRBLUE, 0, 0, 3))
	slot.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var stamp := Stamp.new()
	stamp.setup(_main.session.letters.letter(id), 146, {"owned": owned, "marked": marked, "number": _main.session.letters.ids().find(id) + 1})
	stamp.position = Vector2(13, 9)
	slot.add_child(stamp)
	if owned and not read:
		var tag := Ui.text(Say.t("새 편지"), Ui.SMALL, Ui.PAPER, true)
		tag.add_theme_stylebox_override("normal", Ui.box(Ui.AIRBLUE, 9, 2))
		tag.position = Vector2(86, 2)
		slot.add_child(tag)
	slot.pressed.connect(func() -> void:
		if _picked == id and owned:
			_main.open_letter(id, true)
		else:
			_show_detail(id)
	)
	slot.focus_entered.connect(func() -> void: _show_detail(id))
	return slot


func _show_detail(id: String) -> void:
	_picked = id
	Ui.clear(_detail)
	var state: Dictionary = _main.session.state()
	var letter: Dictionary = _main.session.letters.letter(id)
	if id not in state["letters"]["received"]:
		_detail.add_child(Ui.title(Say.t("아직 오지 않은 편지"), 34))
		_detail.add_child(Ui.para(_how(letter["on"]), 440))
		return
	_detail.add_child(Ui.title(letter["title"], 34))
	_detail.add_child(Ui.text(Say.t("%s 보낸 편지") % Korean.josa(letter["from"], "이"), Ui.SMALL, Ui.INK_SOFT))
	_detail.add_child(Ui.gap(8))
	var lines: PackedStringArray = str(letter["body"]).split("\n")
	_detail.add_child(Ui.letter("\n".join(lines.slice(0, 2)) + " …", 440, 28))
	_detail.add_child(Ui.gap(8))
	_detail.add_child(Ui.text(_main.session.letters.status_name(letter["status"]), Ui.BODY, Ui.INK, true))
	_detail.add_child(Ui.gap(10))
	var fresh: bool = id not in state["letters"]["read"]
	var open := func() -> void: _main.open_letter(id, true)
	var act: Button = Ui.action(Say.t("새 편지 읽기"), open) if fresh else Ui.button(Say.t("다시 읽기"), open)
	act.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_detail.add_child(act)
	if Touch.on and Touch.grow > 1.1:
		_detail.move_child(act, 2)          # 낮은 화면에서는 글이 길어도 단추가 가려지지 않게 위에 둔다


## 편지가 오는 조건을 문장으로.
func _how(trigger: String) -> String:
	if trigger == "gaze":
		return Say.t("이웃과 나란히 앉아 처음으로 별을 보면 와요.")
	var place := trigger.get_slice(":", 1)
	match trigger.get_slice(":", 0):
		"trips":
			return Say.t("별자리 편지 길을 처음 다녀오면 와요.") if place == "1" else Say.t("별자리 편지 길을 %s곳 다녀오면 와요.") % place
		"exo":
			return Say.t("먼 별의 진짜 행성에 처음 우체통을 세우면 와요.") if place == "1" else Say.t("먼 별의 진짜 행성 %s곳에 우체통을 세우면 와요.") % place
		"tank":
			return Say.t("연료 탱크가 %s까지 커지면 와요.") % place
		"drift":
			return Say.t("가는 길에 연료가 떨어져 보면 와요.") if place == "1" else Say.t("가는 길에 연료가 %s번 떨어져 보면 와요.") % place
		"way":
			return {"swingby": Say.t("연료가 떨어졌을 때 행성을 스쳐 지나가 보면 와요."), "sail": Say.t("연료가 떨어졌을 때 태양 돛을 펴 보면 와요."),
					"friend": Say.t("연료가 떨어졌을 때 이웃에게 도움을 청해 보면 와요.")}[place]
	var name: String = _main.session.catalog.short_name(place)
	match trigger.get_slice(":", 0):
		"arrive":
			return Say.t("%s 처음 도착하면 와요.") % (name + Say.t("에"))
		"stars":
			if _main.session.worlds.is_relay(place):
				return Say.t("%s 중계소에서 편지 새총을 별 세 개로 쏘면 와요.") % name
			return Say.t("%s 놀이에서 별 세 개를 받으면 와요.") % name
	return Say.t("%s 이웃과 단짝이 되면 와요.") % name
