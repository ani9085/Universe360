extends VBoxContainer
## 받은 그림 엽서를 모아 둔 쪽. 그림을 열어 새 엽서를 받고, 엽서를 눌러 그 행성에 놀러 간다.
## 같이 놀기 종이의 한 쪽으로도, 여행 중에 펴는 종이(cards_sheet.gd)로도 쓴다.

const Say := preload("res://src/core/say.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Icons := preload("res://src/ui/icons.gd")
const Touch := preload("res://src/ui/touch.gd")
const Cards := preload("res://src/home/cards.gd")
const Postcard := preload("res://src/home/postcard.gd")
const Own := preload("res://src/content/own_world.gd")
const Nicknames := preload("res://src/content/nicknames.gd")

const CARD := Vector2(278, 236)
const ACROSS := 4

var _main: Node
var _grid: GridContainer
var _first: Button


func setup(main: Node) -> Control:
	_main = main
	add_theme_constant_override("separation", 18)
	var top := Ui.row(24)
	add_child(top)
	var told := Ui.para(Say.t("친구가 메신저로 보낸 엽서 그림을 열면 그 행성에 놀러 갈 수 있어요. 인터넷에 이어져 있지 않아도 돼요."), 0.0)
	told.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	told.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(told)
	_first = Ui.action(Say.t("엽서 그림 열기"), func() -> void: _main.pick_card())
	_first.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_first.set_meta("act", "open")
	top.add_child(_first)
	if not Touch.on:
		var line := Ui.row(16)
		add_child(line)
		var tip := Ui.text(Say.t("그림 파일을 이 창에 끌어다 놓거나, 복사한 그림을 바로 읽어도 돼요."), Ui.SMALL, Ui.INK_SOFT)
		tip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(tip)
		var paste := Ui.link(Say.t("복사한 그림 읽기"), func() -> void: _main.paste_card(), Ui.SMALL)
		paste.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		paste.set_meta("act", "paste")
		line.add_child(paste)
	_grid = GridContainer.new()
	_grid.columns = ACROSS
	_grid.add_theme_constant_override("h_separation", 16)
	_grid.add_theme_constant_override("v_separation", 16)
	add_child(_grid)
	show_cards()
	return self


func show_cards() -> void:
	Ui.clear(_grid)
	for card: Dictionary in Cards.all():
		var made := Postcard.unpack(card["words"])
		if made.get("kind") == "planet":
			_grid.add_child(_tile(card, made))
	if _grid.get_child_count() == 0:
		var none := Ui.para(Say.t("아직 받은 엽서가 없어요. 내 행성에서 그림 엽서를 만들어 먼저 보내 보세요."), 900.0, Ui.BODY, Ui.INK_SOFT)
		_grid.columns = 1
		_grid.add_child(none)
	else:
		_grid.columns = ACROSS
	Ui.focus(_grid.get_child(0) if _grid.get_child(0) is Button else _first)


## 엽서 한 장: 작은 사진과 행성의 이름, 보낸 이
func _tile(card: Dictionary, made: Dictionary) -> Button:
	var tile := Ui.button("", func() -> void: _main.visit_card(card["id"]))
	tile.custom_minimum_size = CARD
	tile.set_meta("card", card["id"])
	var room := Rect2(10, 10, CARD.x - 20, (CARD.x - 20) * 9.0 / 16.0)
	var photo := Image.new()
	if card.get("photo") is PackedByteArray and not card["photo"].is_empty() and photo.load_jpg_from_buffer(card["photo"]) == OK:
		var art := TextureRect.new()
		art.texture = ImageTexture.create_from_image(photo)
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art.position = room.position
		art.size = room.size
		tile.add_child(art)
	else:
		var blank := ColorRect.new()          # 화면을 오려 보낸 그림에는 사진이 다 들어 있지 않기도 하다
		blank.color = Ui.PAINT_BLUE
		blank.mouse_filter = Control.MOUSE_FILTER_IGNORE
		blank.position = room.position
		blank.size = room.size
		tile.add_child(blank)
		var ball := TextureRect.new()
		ball.texture = Icons.thing("planet")
		ball.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ball.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ball.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ball.position = room.get_center() - Vector2(48, 48)
		ball.size = Vector2(96, 96)
		tile.add_child(ball)
	var name_ := Own.name_of(made["home"])
	var words := Ui.column(0)
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.position = Vector2(12, room.end.y + 4)
	words.size.x = CARD.x - 24.0
	tile.add_child(words)
	words.add_child(Ui.name_in(name_, CARD.x - 24.0))
	var who: String = Nicknames.read(made["plate"]) if Nicknames.known(made["plate"]) else str(_main.session.worlds.hero(made["hero"])["name"])
	var from := Say.t("보낸 사람: %s") % who
	words.add_child(Ui.text(from, Ui.fitted(from, "text", Ui.SMALL, CARD.x - 24.0), Ui.INK_SOFT))
	return tile
