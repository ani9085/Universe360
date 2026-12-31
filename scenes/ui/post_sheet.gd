extends "res://scenes/ui/sheet.gd"
## 그림 엽서를 만드는 종이. 왼쪽에 지금 만든 엽서가 그대로 보이고, 오른쪽에서 사진을 고르고 그림으로 넣는다.
##   planet  내 행성을 담은 엽서
##   reply   친구의 행성에 다녀온 답장. 두고 올 선물을 고른다. 돌아갈 때 편다

signal wants_home

const Icons := preload("res://src/ui/icons.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Settings := preload("res://src/ui/settings.gd")
const Gallery := preload("res://src/ui/gallery.gd")
const Postcard := preload("res://src/home/postcard.gd")
const Cards := preload("res://src/home/cards.gd")
const Stand := preload("res://src/home/stand.gd")
const Own := preload("res://src/content/own_world.gd")
const Ground := preload("res://src/content/home_ground.gd")
const Nicknames := preload("res://src/content/nicknames.gd")
const Face := preload("res://scenes/ui/card_face.gd")
const PlaySheet := preload("res://scenes/ui/play_sheet.gd")

const SIDE := 420.0
const STUFF := Vector2(96, 104)

var kind := "planet"
var kept := ""                       ## 그림을 넣은 자리. 아직이면 빈 글
var folder := ""                     ## 검사와 사진 찍기에서 사진 폴더 대신 쓰는 곳
var image: Image                     ## 지금 보이는 엽서

var _main: Node
var _view := "far"
var _turn := 0.05
var _gift := false
var _stuff := "clay"
var _id := 0
var _busy := false
var _again := false
var _preview: TextureRect
var _right: VBoxContainer
var _wide := 700.0


func setup_post(main: Node, kind_: String = "planet") -> void:
	_main = main
	kind = kind_
	_id = randi() & Postcard.ID
	_view = "far" if kind == "planet" else "near"
	_gift = _fuel() > 0
	if kind == "reply":
		_id = Cards.of(_main.session.card["id"]).get("reply", _id)
	_wide = 560.0 if Touch.on and Touch.grow > 1.1 else 700.0
	setup(Say.t("그림 엽서") if kind == "planet" else Say.t("답장 엽서"), _wide + SIDE + 120.0,
			{"subtitle": Say.t("내 행성을 엽서 한 장에 담아 친구에게 보내요.") if kind == "planet" else Say.t("친구에게 다녀왔다고 알려요. 답장이 닿으면 친구의 방명록에 내가 적혀요.")})
	var line := Ui.row(40)
	body.add_child(line)
	_preview = TextureRect.new()
	_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_preview.custom_minimum_size = Vector2(_wide, round(_wide * 0.84))
	line.add_child(_preview)
	_right = Ui.column(16)
	_right.custom_minimum_size.x = SIDE
	line.add_child(_right)
	_fill()
	_shoot.call_deferred()


## 상자들에 담아 둔 연료의 합
func _fuel() -> int:
	if kind != "planet":
		return 0
	var sum := 0
	for play: Dictionary in _main.session.state()["home"]["plays"]:
		if Stand.ready(play):
			sum += int(play["fuel"])
	return sum


# ── 고르기 ──

func _fill() -> void:
	Ui.clear(_right)
	let_go()
	if not kept.is_empty():
		_fill_kept()
		return
	var views := Ui.row(12)
	var names := [["far", Say.t("행성 전체")], ["near", Say.t("내 곁에서")]]
	var size_ := Ui.even(names.map(func(one: Array) -> String: return one[1]), Ui.BODY, SIDE)
	for one: Array in names:
		var pick := Ui.choice(one[1], one[0] == _view, func() -> void:
			_view = one[0]
			_fill()
			_shoot()
		, size_)
		pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pick.set_meta("view", one[0])
		views.add_child(pick)
	_right.add_child(views)
	var turn := Ui.button(Say.t("다른 쪽에서 찍기"), func() -> void:
		_turn = fposmod(_turn + 0.125, 1.0)
		_shoot()
	)
	turn.set_meta("act", "turn")
	_right.add_child(turn)
	if kind == "reply":
		_add_gifts()
	elif _fuel() > 0:
		var toggle := Ui.toggle(Say.t("상자의 연료 %d도 담기") % _fuel(), _gift, func(on: bool) -> void:
			_gift = on
			_shoot()
		)
		_right.add_child(toggle)
		_right.add_child(Ui.para(Say.t("담으면 내 상자는 비어요. 엽서를 받은 친구가 놀이를 이기면 가져가요."), SIDE, Ui.SMALL, Ui.INK_SOFT))
	if kind == "planet":
		_right.add_child(Ui.gap(2))
		_right.add_child(Ui.para(Say.t("엽서 아래의 무늬에 별과 행성, 놓은 물건과 길, 집 안, 걸어 둔 놀이가 담겨요. 직접 적은 이름은 담지 않아요."), SIDE, Ui.SMALL, Ui.INK_SOFT))
		var state: Dictionary = _main.session.state()
		var rooms: int = state["home"]["rooms"].filter(func(room: Dictionary) -> bool: return room["id"] != 0).size()
		var carried: int = Postcard.rooms_in(words())
		if carried < rooms:
			_right.add_child(Ui.para(Say.t("집 안은 %d채 가운데 %d채만 담겨요. 가구가 많은 집부터 담아요.") % [rooms, carried], SIDE, Ui.SMALL, Ui.INK_SOFT))
	_right.add_child(Ui.spring())
	var go := Ui.action(Say.t("사진 폴더에 넣기"), send)
	go.set_meta("act", "send")
	_right.add_child(go)
	if kind == "reply":
		var home := Ui.button(Say.t("답장 없이 돌아가기"), func() -> void: wants_home.emit())
		home.set_meta("act", "home")
		_right.add_child(home)
	Ui.focus(go)


## 두고 올 재료 하나를 고른다
func _add_gifts() -> void:
	_right.add_child(Ui.text(Say.t("두고 올 선물"), Ui.BODY, Ui.INK, true))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	for stuff: String in Ground.order():
		var card := Ui.choice("", stuff == _stuff, func() -> void:
			_stuff = stuff
			_fill()
			_shoot()
		)
		card.custom_minimum_size = STUFF
		card.set_meta("stuff", stuff)
		var art := TextureRect.new()
		art.texture = Icons.thing("stuff_" + stuff)
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art.position = Vector2(STUFF.x * 0.5 - 30.0, 8)
		art.size = Vector2(60, 60)
		card.add_child(art)
		var name_ := Ground.name_of(stuff)
		var words := Ui.text(name_, Ui.fitted(name_, "text", Ui.SMALL, STUFF.x - 8.0), Ui.PAPER if stuff == _stuff else Ui.INK)
		words.position = Vector2(4, 70)
		words.size = Vector2(STUFF.x - 8.0, 26)
		words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.add_child(words)
		grid.add_child(card)
	_right.add_child(grid)


## 그림을 넣은 다음: 어떻게 보내는지
func _fill_kept() -> void:
	_right.add_child(Ui.text(Say.t("사진 폴더에 넣었어요"), Ui.HEAD, Ui.INK, true))
	_right.add_child(Ui.para(Say.t("늘 쓰는 메신저로 이 그림을 친구에게 보내 주세요."), SIDE))
	_right.add_child(Ui.para(Say.t("친구가 Dear Universe에서 이 그림을 열면 내 행성에 놀러 와요.") if kind == "planet" else Say.t("친구가 Dear Universe에서 이 그림을 열면 내 기록과 선물이 닿아요."), SIDE))
	_right.add_child(Ui.para(Say.t("원본으로 보내면 가장 또렷하지만, 작게 줄여 보내도 읽혀요."), SIDE, Ui.SMALL, Ui.INK_SOFT))
	_right.add_child(Ui.spring())
	if not Touch.on:
		_right.add_child(Ui.button(Say.t("그림이 있는 폴더 열기"), func() -> void: OS.shell_show_in_file_manager(kept)))
	var fine := Ui.action(Say.t("집으로 돌아가기") if kind == "reply" else Say.t("알겠어요"), (func() -> void: wants_home.emit()) if kind == "reply" else close)
	fine.set_meta("act", "fine")
	_right.add_child(fine)
	Ui.focus(fine)


# ── 찍기 ──

func words() -> PackedByteArray:
	var session: RefCounted = _main.session
	var plate: int = Settings.value("badge")
	if kind == "reply":
		return Postcard.pack_reply(session.card["id"], _id, session.hero_id(), plate, _marks(), _stuff)
	return Postcard.pack(session.state(), _id, plate, Own.season(), _gift)


## 이 엽서의 행성에서 세운 기록 [[푯말, 기록]…]
func _marks() -> Array:
	var marks: Dictionary = Cards.of(_main.session.card["id"]).get("marks", {})
	return marks.keys().map(func(stand: int) -> Array: return [stand, marks[stand]])


func _shoot() -> void:
	if _busy:
		_again = true            # 찍는 동안 또 고르면, 다 찍고 마지막에 고른 것으로 한 번 더 찍는다
		return
	_busy = true
	_preview.modulate.a = 0.55 if _preview.texture != null else 1.0
	var photo: Image = await _main.view.take_photo(_view, _turn, Face.PHOTO.size)
	if not is_inside_tree():
		return
	image = await Face.new().setup(_made(photo)).develop(self)
	if not is_inside_tree():
		return
	var shown := image.duplicate() as Image
	shown.generate_mipmaps()
	_preview.texture = ImageTexture.create_from_image(shown)
	_preview.modulate.a = 1.0
	_busy = false
	if _again:
		_again = false
		_shoot()


func _made(photo: Image) -> Dictionary:
	var session: RefCounted = _main.session
	var home: Dictionary = session.state()["home"]
	var badge: int = Settings.value("badge")
	var who: String = Nicknames.read(badge) if Nicknames.known(badge) else str(session.worlds.hero(session.hero_id())["name"])
	var under: Array = []
	if kind == "planet":
		under = [Own.under_name(), Say.t("보낸 사람: %s") % who]
	else:
		var marks := _mark_words()
		under = [Say.t("다녀간 사람: %s") % who, (Say.t("두고 온 선물: %s") % ("%s %d" % [Ground.name_of(_stuff), int(session.balance.home().get("friend_gives", 2))])) + ("" if marks.is_empty() else " · " + Say.t("놀이 기록: %s") % marks)]
	return {"photo": photo, "title": Nicknames.read(home["words"]) if kind == "planet" else Say.t("다녀온 곳: %s") % Nicknames.read(home["words"]), "under": under, "hero": session.hero_id(),
			"date": Time.get_date_string_from_system().replace("-", "."), "words": words(),
			"foot": Say.t("이 그림을 Dear Universe에서 열면 이 행성에 놀러 갈 수 있어요.") if kind == "planet" else Say.t("이 그림을 Dear Universe에서 열면 방명록에 적혀요.")}


func _mark_words() -> String:
	var out: Array = []
	for mark: Array in _marks():
		var play := Stand.of(_main.session.state(), mark[0])
		if not play.is_empty():
			out.append(PlaySheet.mark_words(play, mark[1]))
	return Say.listed(out) if not out.is_empty() else ""


# ── 넣기 ──

func send() -> void:
	if _busy or image == null or not kept.is_empty():
		return
	var file := "DearUniverse-%s-%s.png" % ["postcard" if kind == "planet" else "reply", Time.get_datetime_string_from_system().replace(":", "").replace("T", "-")]
	var path := Gallery.keep(image, file, folder)
	if path.is_empty():
		_main.toast(Say.t("그림을 넣지 못했어요. 이 화면을 찍어서 보내 주세요."), "error")
		return
	kept = path
	if kind == "planet":
		Cards.mine(_id)
		_main.session.dispatch({"type": "HOME_POST", "id": _id, "gift": _gift})
	Sfx.play("stamp", 0.6)
	_fill()
