extends "res://scenes/ui/sheet.gd"
## 방명록. 내 행성에 다녀간 마을마다 우표가 한 장씩 붙고, 아직 오지 않은 마을의 자리는 비어 있다.

signal wants_move

const Guests := preload("res://src/content/home_guests.gd")
const Treasures := preload("res://src/content/treasures.gd")
const Stamp := preload("res://scenes/ui/stamp.gd")

const Portrait := preload("res://scenes/ui/portrait.gd")
const Nicknames := preload("res://src/content/nicknames.gd")
const Ephemeris := preload("res://src/catalog/ephemeris.gd")

const STAMP := 108.0
const ACROSS := 9
const GAP := 14
const SEEN := 6                     ## 한눈에 보이는 친구 수. 나머지는 수로 적는다
const FACE := Vector2(168, 178)

var _main: Node
var _page: VBoxContainer
var _tabs := {}


func setup_visitors(main: Node, tab: String = "folk") -> void:
	_main = main
	var session: RefCounted = main.session
	setup(Say.t("방명록"), STAMP * ACROSS + GAP * (ACROSS - 1) + 80.0, {"cover": "note", "subtitle": Say.t("놀러 온 이웃의 마을 우표가 붙어요.")})
	if not session.visiting():
		var tabs := Ui.row(12)
		for one: Array in [["folk", Say.t("이웃")], ["friends", Say.t("엽서를 받은 친구")]]:
			_tabs[one[0]] = Ui.choice(one[1], one[0] == tab, show_tab.bind(one[0]))
			_tabs[one[0]].set_meta("tab", one[0])
			tabs.add_child(_tabs[one[0]])
		add_to_head(tabs)
	_page = Ui.column(20)
	body.add_child(_page)
	show_tab(tab)


func show_tab(tab: String) -> void:
	for id: String in _tabs:
		Ui.mark_chosen(_tabs[id], id == tab)
	Ui.clear(_page)
	subheading.text = Say.tight(Say.t("놀러 온 이웃의 마을 우표가 붙어요.") if tab == "folk" else Say.t("그림 엽서를 보고 다녀간 친구가 적혀요."))
	if tab == "folk":
		_show_folk()
	else:
		_show_friends()


func _show_folk() -> void:
	var session: RefCounted = _main.session
	var book: Dictionary = session.state()["home"]["book"]
	var grid := GridContainer.new()
	grid.columns = ACROSS
	grid.add_theme_constant_override("h_separation", GAP)
	grid.add_theme_constant_override("v_separation", 10)
	_page.add_child(grid)
	for place: String in Guests.GUESTS:
		var times := int(book.get(place, 0))
		var cell := Ui.column(2)
		grid.add_child(cell)
		var name_: String = session.catalog.short_name(place)
		var stamp: Control = Stamp.new().setup({"stamp": Treasures.of(session, place), "label": name_}, STAMP, {"owned": times > 0, "marked": times > 0})
		stamp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		cell.add_child(stamp)
		var words := Ui.para(Say.t("%d번") % times if times > 0 else name_, STAMP + GAP - 4.0, Ui.SMALL, Ui.INK if times > 0 else Ui.INK_SOFT)
		words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.add_child(words)
	var foot := Ui.row(16)
	_page.add_child(foot)
	var told := Ui.text(Say.t("다녀간 마을 %d / %d") % [book.size(), Guests.GUESTS.size()], Ui.BODY, Ui.INK_SOFT)
	told.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	told.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(told)
	if not session.visiting():
		foot.add_child(Ui.button(Say.t("방명록 옮기기"), func() -> void: wants_move.emit()))
	var fine := Ui.action(Say.t("덮기"), close)
	foot.add_child(fine)
	Ui.focus(fine)


## 엽서를 보고 다녀간 친구. 새로 온 사람부터
func _show_friends() -> void:
	var session: RefCounted = _main.session
	var friends: Array = session.state()["home"]["friends"].duplicate()
	friends.reverse()
	if friends.is_empty():
		_page.add_child(Ui.para(Say.t("아직 다녀간 친구가 없어요. 내 행성을 그림 엽서로 만들어 친구에게 보내 보세요."), 900.0))
	else:
		var line := Ui.row(18)
		_page.add_child(line)
		for friend: Dictionary in friends.slice(0, SEEN):
			var cell := Ui.column(4)
			line.add_child(cell)
			var face := Portrait.new()
			face.setup(friend["who"], {"size": FACE, "look": {"helmet": false}, "yaw": 12.0})
			face.still()
			cell.add_child(face)
			var name_: String = Nicknames.read(friend["plate"]) if Nicknames.known(friend["plate"]) else str(session.worlds.hero(friend["who"])["name"])
			cell.add_child(Ui.name_in(name_, FACE.x, Ui.BODY, true))
			var day := Ui.text(Ephemeris.format_date(session.jd_at(float(friend["tick"]))).get_slice(" ", 0), Ui.SMALL, Ui.INK_SOFT)
			day.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			day.custom_minimum_size.x = FACE.x
			cell.add_child(day)
	var foot := Ui.row(16)
	_page.add_child(foot)
	var told := Ui.text(Say.t("다녀간 친구: %d") % friends.size(), Ui.BODY, Ui.INK_SOFT)
	told.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	told.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(told)
	foot.add_child(Ui.button(Say.t("받은 엽서 보기"), func() -> void: _main.open_cards()))
	var post := Ui.action(Say.t("그림 엽서 만들기"), func() -> void: _main.open_post())
	foot.add_child(post)
	Ui.focus(post)
