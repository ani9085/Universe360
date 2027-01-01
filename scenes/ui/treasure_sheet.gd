extends "res://scenes/ui/sheet.gd"
## 보물 상자를 열어 본 종이. 태양계에서는 사람이 정말로 남긴 물건을, 먼 별에서는 이제 막 닿은 지구의 옛 빛을 이야기한다.

const Stamp := preload("res://scenes/ui/stamp.gd")
const Treasures := preload("res://src/content/treasures.gd")

const PICTURE := 400.0
const TEXT := 580.0


## fresh: 방금 파냈는지. 그러면 수첩에 도장 찍으러 가는 단추를 앞에 둔다.
func setup_treasure(main: Node, place: String, fresh: bool = false) -> void:
	var session: RefCounted = main.session
	var found := Treasures.of(session, place)
	setup(found["name"], PICTURE + TEXT + 48.0 + 80.0, {"subtitle": Say.t("%s에서 찾은 보물") % session.worlds.title(place)})
	var line := Ui.row(48)
	body.add_child(line)
	line.add_child(_picture(found))
	var side := Ui.column(16)
	side.custom_minimum_size.x = TEXT
	line.add_child(side)
	for words: String in found["words"]:
		side.add_child(Ui.para(words, TEXT, Ui.BODY + 2))
	var where := Ui.para(found["where"], TEXT)
	where.add_theme_font_override("font", Ui.font("bold"))
	side.add_child(where)
	side.add_child(Ui.para(Say.t("이야기는 진짜예요. 상자에 든 것은 이웃이 본떠 만든 모형이고, 보물 지도는 상상이에요.") if Treasures.is_thing(place)
			else Say.t("이야기는 진짜예요. 상자에 든 것은 이웃이 그린 그림이고, 보물 지도는 상상이에요."), TEXT, Ui.SMALL, Ui.INK_SOFT))
	side.add_child(Ui.spring())
	var open := func() -> void: main.open_stamps(place, "treasure" if fresh else "")
	var act: Button = Ui.action(Say.t("탐험 수첩에 도장 찍기"), open) if fresh else Ui.button(Say.t("탐험 수첩 보기"), open)
	act.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	side.add_child(act)
	Ui.focus(act)


## 두 가지 잉크로 찍은 그림 한 장. 조금 비뚤게 놓는다.
func _picture(found: Dictionary) -> Control:
	var seat := Control.new()
	seat.custom_minimum_size = Vector2(PICTURE, PICTURE + 8.0)
	seat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var card := Control.new()
	card.size = Vector2(PICTURE - 16.0, PICTURE - 16.0)
	card.position = Vector2(8, 12)
	card.pivot_offset = card.size * 0.5
	card.rotation = deg_to_rad(-1.6)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.draw.connect(func() -> void:
		card.draw_rect(Rect2(Vector2(0, 4), card.size), Color(Ui.NIGHT, 0.2))
		card.draw_rect(Rect2(Vector2.ZERO, card.size), Ui.STAMP_PAPER)
	)
	seat.add_child(card)
	var art := Control.new()
	art.position = Vector2(15, 15)
	art.size = card.size - Vector2(30, 30)
	art.clip_contents = true
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.draw.connect(func() -> void: Stamp.paint(art, found["art"], Stamp.two_inks.bind(found["inks"]), art.size.x / 100.0))
	card.add_child(art)
	return seat
