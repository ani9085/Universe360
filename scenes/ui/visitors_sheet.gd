extends "res://scenes/ui/sheet.gd"
## 방명록. 내 행성에 다녀간 마을마다 우표가 한 장씩 붙고, 아직 오지 않은 마을의 자리는 비어 있다.

signal wants_move

const Guests := preload("res://src/content/home_guests.gd")
const Treasures := preload("res://src/content/treasures.gd")
const Stamp := preload("res://scenes/ui/stamp.gd")

const STAMP := 108.0
const ACROSS := 9
const GAP := 14


func setup_visitors(main: Node) -> void:
	var session: RefCounted = main.session
	var book: Dictionary = session.state()["home"]["book"]
	setup(Say.t("방명록"), STAMP * ACROSS + GAP * (ACROSS - 1) + 80.0, {"cover": "note", "subtitle": Say.t("놀러 온 이웃의 마을 우표가 붙어요.")})
	var grid := GridContainer.new()
	grid.columns = ACROSS
	grid.add_theme_constant_override("h_separation", GAP)
	grid.add_theme_constant_override("v_separation", 10)
	body.add_child(grid)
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
	body.add_child(foot)
	var told := Ui.text(Say.t("다녀간 마을 %d / %d") % [book.size(), Guests.GUESTS.size()], Ui.BODY, Ui.INK_SOFT)
	told.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	told.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(told)
	if not session.visiting():
		foot.add_child(Ui.button(Say.t("방명록 옮기기"), func() -> void: wants_move.emit()))
	var fine := Ui.action(Say.t("덮기"), close)
	foot.add_child(fine)
	Ui.focus(fine)
