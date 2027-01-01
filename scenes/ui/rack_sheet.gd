extends "res://scenes/ui/sheet.gd"
## 별의 기억. 왼쪽에는 우체국의 엽서 회전대가 서 있고(card_rack.gd), 오른쪽에는 집어 든 엽서 한 장이 있다.
## 엽서의 앞면은 그곳의 모습과 이야기, 뒷면은 가는 길이다: 얼마나 모자라고 무엇을 하면 되는지, 목표로 꽂을지.
## 사람이 찾은 행성은 모두 꽂혀 있고, 마지막 장 다음에는 아직 아무도 못 본 별이 끝없이 이어진다.

const CardRack := preload("res://scenes/ui/card_rack.gd")
const RackCards := preload("res://scenes/ui/rack_cards.gd")
const WayCells := preload("res://scenes/ui/way_cells.gd")
const PlanetPicture := preload("res://scenes/ui/planet_picture.gd")
const HomePicture := preload("res://scenes/ui/home_picture.gd")
const HomeSheet := preload("res://scenes/ui/home_sheet.gd")
const PlanetCard := preload("res://src/content/planet_card.gd")
const Exo := preload("res://src/catalog/exo_catalog.gd")
const ExoWorlds := preload("res://src/content/exo_worlds.gd")
const Own := preload("res://src/content/own_world.gd")
const Far := preload("res://src/content/far_stars.gd")
const Way := preload("res://src/navigation/way.gd")
const Goal := preload("res://src/navigation/goal.gd")
const Demo := preload("res://src/core/demo.gd")
const Schema := preload("res://src/contracts/schema.gd")
const Korean := preload("res://src/core/korean.gd")
const Icons := preload("res://src/ui/icons.gd")
const Sfx := preload("res://src/ui/sfx.gd")

const WIDE := 640.0
const SIDE := WIDE - 80.0
const SIGN := 330.0                  ## 간판에 적는 글의 폭
const HIGH := 372.0                  ## 엽서 그림의 높이
const HIGH_PHONE := 250.0
const TALL := 760.0                  ## 앞면과 뒷면의 키. 뒤집어도 종이가 커지거나 줄지 않는다
const TALL_PHONE := 500.0
const TIER_NAMES := ["이야기가 있는 곳", "사람이 찾은 행성", "아직 아무도 못 본 별"]
const ORDERS := [["all", "가까운 별부터"], ["famous", "이름난 곳"], ["been", "다녀온 곳"], ["hot", "뜨거운 곳"], ["cold", "차가운 곳"], ["big", "커다란 곳"], ["small", "조그만 곳"]]
const FOUND_MOST := 6                ## 찾기에서 한 번에 보여 주는 곳

var picked := ""                     ## 집어 든 엽서
var face := "front"                  ## front 앞면, back 뒷면(가는 길), find 찾기

var wishing := false                 ## 만든이에게 데려다 달라고 할 곳을 고르는 중

var _main: Node
var _rack: CardRack
var _cards: RackCards
var _tags: Array = []
var _sign: Control                  ## 왼쪽 위에 걸린 간판
var _where: Label
var _title: Label
var _side_box: VBoxContainer
var _frame: Control
var _print: TextureRect
var _live: Control
var _search: LineEdit
var _hits: VBoxContainer
var _act: Button
var _turning := false
var _shown := ""                    ## 앞면을 다 차려 놓은 곳


## id: 처음에 보여 줄 곳. back: 가는 길 쪽을 펼친다
func setup_rack(main: Node, id: String = "", back: bool = false, wish: bool = false) -> void:
	wishing = wish
	_main = main
	_cards = RackCards.new(main.session)
	setup("", WIDE, {"side": "right", "shade": false, "head": false, "roll": true})
	_rack = CardRack.new()
	_rack.setup(_cards)
	Ui.full(_rack, false)
	add_child(_rack)
	move_child(_rack, 0)
	_rack.turned.connect(_pass)
	_rack.stopped.connect(func(_tier: int, _index: int) -> void: _settle_card())
	_rack.chosen.connect(_grab)
	_build_tags()
	var line := Ui.row(10)
	_where = Ui.text("", Ui.SMALL, Ui.INK_SOFT)
	_where.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_where.clip_text = true
	line.add_child(_where)
	line.add_child(Ui.icon_button("search", Say.t("골라 보기"), func() -> void: _flip("front" if face == "find" else "find")))
	line.add_child(Ui.icon_button("close", Say.t("닫기 (Esc)"), close))
	body.add_child(line)
	_side_box = Ui.column(10)
	_side_box.custom_minimum_size = Vector2(SIDE, TALL_PHONE if _small() else TALL)
	body.add_child(_side_box)
	var spot: Array = _cards.place_of(id if not id.is_empty() else _first())
	if spot.is_empty():
		spot = [RackCards.STORY, 0]
	face = "back" if back else "front"
	_rack.turn_to(spot[0], spot[1], false)
	picked = _cards.id_at(spot[0], spot[1])
	_fill()
	_show_live.call_deferred()


## 처음 펼치면 목표, 목표가 없으면 다음 편지가 갈 곳, 그것도 없으면 지금 있는 곳을 보여 준다.
func _first() -> String:
	var state: Dictionary = _main.session.state()
	var goal := Goal.of(state)
	if not goal.is_empty():
		return goal
	var post: Dictionary = _main.session.bond.delivery(state)
	return str(post["to"]) if not post.is_empty() else str(state["ship"]["body_id"])


func _ready() -> void:
	super()
	get_tree().root.disable_3d = true         # 뒤의 세계는 다 가려지므로 그리지 않는다
	panel.resized.connect(_stand)
	resized.connect(_stand)
	_stand.call_deferred()
	Ui.focus(_rack)


func _exit_tree() -> void:
	get_tree().root.disable_3d = false


func _small() -> bool:
	return Touch.on and Touch.grow > 1.1


func _stand() -> void:
	if panel == null or _rack == null or size.y < 2.0:
		return
	# 층 이름표가 설 자리를 왼쪽에 조금 남긴다. 좁으면 회전대가 먼저다
	var tag := 0.0
	for one: Button in _tags:
		tag = maxf(tag, one.size.x)
	var free := panel.position.x - size.y * CardRack.WIDE / CardRack.TALL
	var from := clampf(tag + _edge(), 0.0, maxf(free, 0.0)) * 0.8
	_rack.stand_in(Rect2(from, 0, panel.position.x - from, size.y))
	_lay_tags()


func _edge() -> float:
	return 24.0 + Touch.side / maxf(scale.x, 0.1)


# ── 층 이름표 ──

func _build_tags() -> void:
	for index: int in range(CardRack.TIERS):
		var tag := Ui.choice(Say.t(TIER_NAMES[index]), index == 0, func() -> void: _rack.pick_tier(index), Ui.SMALL)
		tag.focus_mode = Control.FOCUS_NONE               # 글쇠로는 회전대에서 위아래로 고른다
		add_child(tag)
		move_child(tag, 1 + index)
		tag.resized.connect(_lay_tags)
		_tags.append(tag)
	var any := Ui.button(Say.t("아무 데나 돌리기"), _any)
	add_child(any)
	move_child(any, 1 + CardRack.TIERS)
	any.resized.connect(_lay_tags)
	_tags.append(any)
	_sign = Ui.paper(20, 12)
	_sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lines := Ui.column(2)
	lines.add_child(Ui.title(Say.t("별의 기억"), Ui.fitted(Say.t("별의 기억"), "title", 34, SIGN)))
	if not _small():                                     # 휴대폰에서는 첫 이름표와 겹치므로 이름만 건다
		lines.add_child(Ui.para(Say.t("세상 모든 일이 적혀 있다는 상상의 책, 아카식 레코드에서 따온 이름이에요."), SIGN, Ui.SMALL, Ui.INK_SOFT))
	_sign.add_child(lines)
	add_child(_sign)
	move_child(_sign, 1)


## 이름표는 제 층의 왼쪽 위에, 단추는 회전대의 발치에 놓는다.
func _lay_tags() -> void:
	if not _rack.standing():
		return
	var edge := _edge()
	for index: int in range(CardRack.TIERS):
		var tag: Button = _tags[index]
		var at := _rack.edge_of(index)
		tag.position = Vector2(maxf(edge, at.x - tag.size.x - 4.0), at.y - tag.size.y * 1.7).round()
	var any: Button = _tags[-1]
	any.position = Vector2(edge, size.y - any.size.y - 28.0).round()
	_sign.position = Vector2(edge, 24.0).round()


# ── 돌리기 ──

## 지나가는 엽서의 이름만 바꿔 적는다.
func _pass(tier: int, index: int) -> void:
	if _title == null:
		return                                   # 아직 종이를 차리는 중이다
	picked = _cards.id_at(tier, index)
	if face != "front":
		face = "front"
		_fill()
	_tell_place()
	_title.text = _name(picked)
	_title.add_theme_font_size_override("font_size", Ui.fitted(_title.text, "title", 36, SIDE))
	for part: Node in _side_box.get_children():
		if part != _frame and part != _title:
			_put_away(part)
	if is_instance_valid(_kept):                 # 휴대폰에서는 단추가 굴리는 칸 밑에 따로 붙어 있다
		_put_away(_kept)
	if _live != null:
		_live.queue_free()
		_live = null
	_print.texture = _rack.front_picture()


## 지나간 엽서의 글과 단추를 치운다. 안 보여도 눌리면 앞의 엽서가 고른 곳으로 가 버린다. 멈추면 새로 차린다
static func _put_away(part: Control) -> void:
	part.modulate.a = 0.0
	for button: Node in [part] + part.find_children("*", "BaseButton", true, false):
		if button is BaseButton:
			(button as BaseButton).disabled = true


## 이 엽서 앞에 멈춰 서 있는가. 도는 동안에는 어느 엽서를 고른 것인지 알 수 없다
func _stands_at(id: String) -> bool:
	return picked == id and _shown == id and not _rack.moving()


func _settle_card() -> void:
	if face != "front" or (_shown == picked and _live != null):
		return                                   # 벌써 펼친 엽서를 다시 차리면 누르던 단추가 사라진다
	_fill()
	_show_live()


## 엽서를 집었다: 가는 길을 보거나, 내 별의 자리이면 별을 만들러 간다.
func _grab() -> void:
	if _act != null and is_instance_valid(_act) and not _act.disabled and not _rack.moving():
		Ui.focus(_act)
		_act.pressed.emit()


func _any() -> void:
	var tier: int = _rack.tier
	match tier:
		RackCards.STORY:
			_rack.turn_to(tier, randi() % _cards.size_of(tier))
		RackCards.FOUND:
			_rack.turn_to(tier, randi() % _cards.real_size(tier))
		_:
			_rack.turn_to(tier, 1 + (randi() << 20 | randi() >> 12) % Far.MOST)
	Ui.focus(_rack)


func _name(id: String) -> String:
	var home: Dictionary = _main.session.state()["home"]
	if id == RackCards.MINE:
		return Say.t("내 별의 자리") if home.is_empty() else Own.name_of(home)
	return Far.name_of(Far.number_of(id)) if Far.is_far(id) else str(_main.session.catalog.short_name(id))


func _tell_place() -> void:
	var tier: int = _rack.tier
	for at: int in range(CardRack.TIERS):
		Ui.mark_chosen(_tags[at], at == tier)
	var words: String = Say.t(TIER_NAMES[tier])
	if Far.is_far(picked):
		words = Say.t("상상 %s번") % Ui.thousands(Far.number_of(picked))
	elif tier == RackCards.FOUND and _cards.order != "all":
		for one: Array in ORDERS:
			if one[0] == _cards.order:
				words = Say.t(one[1])
	if not Far.is_far(picked) and picked != RackCards.MINE:
		words += " · %s / %s" % [Ui.thousands(_rack.index_of() + 1), Ui.thousands(_cards.real_size(tier))]
	_where.text = words


# ── 엽서 ──

func _fill() -> void:
	_shown = picked if face == "front" else ""
	Ui.clear(_side_box)
	let_go()
	_act = null
	_live = null
	_search = null
	_tell_place()
	match face:
		"front": _front()
		"back": _back()
		"find": _find()


## 엽서를 뒤집는다
func _flip(next: String) -> void:
	if _turning or face == next:
		return
	Sfx.play("open", 0.4)
	if Ui.Settings.value("calm"):
		_turn_face(next)
		return
	_turning = true
	panel.pivot_offset = panel.size * 0.5
	var tween := create_tween()
	tween.tween_property(panel, "scale:x", 0.02, 0.14).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(_turn_face.bind(next))
	tween.tween_property(panel, "scale:x", 1.0, 0.18).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(func() -> void: _turning = false)


func _turn_face(next: String) -> void:
	face = next
	_fill()
	if face == "front":
		_show_live()
	if face == "find":
		if not Touch.on:
			Ui.focus(_search)
	elif _act != null:
		Ui.focus(_act)
	else:
		Ui.focus(_rack)


func _front() -> void:
	var session: RefCounted = _main.session
	_frame = Control.new()
	_frame.custom_minimum_size = Vector2(SIDE, HIGH_PHONE if _small() else HIGH)
	_frame.clip_contents = true
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_side_box.add_child(_frame)
	var under := ColorRect.new()
	under.color = Ui.NIGHT
	Ui.full(under)
	_frame.add_child(under)
	_print = TextureRect.new()
	_print.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_print.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	Ui.full(_print)
	_frame.add_child(_print)
	var name_ := _name(picked)
	_title = Ui.title(name_, Ui.fitted(name_, "title", 36, SIDE))
	_side_box.add_child(_title)
	if picked == RackCards.MINE:
		_mine_front()
	elif Far.is_far(picked):
		_far_front()
	else:
		var card: Dictionary = _cards.card(_rack.tier, _rack.index_of())
		_print.texture = card["picture"]
		_side_box.add_child(_para("%s · %s" % [card["small"], session.worlds.title(picked)] if not card["small"].is_empty() else session.worlds.title(picked), Ui.INK_SOFT))
		for words: String in story_of(session, picked):
			_side_box.add_child(_para(words))
		if Exo.is_real(picked) and Exo.traits(picked).get("doubted", false):
			_side_box.add_child(_para(Say.t("정말 있는지 과학자들이 아직 다투고 있는 행성이에요."), Ui.INK_SOFT))
		var numbers := Ui.link(Say.t("진짜 숫자가 적힌 카드 보기"), func() -> void: _main.open_card(picked), Ui.BODY)
		numbers.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		_side_box.add_child(numbers)
		_way_foot(picked)


## 엽서에 적는 이야기 한두 줄. 자료에서 온 행성은 남다른 사실 하나와 찾은 해를 적는다
static func story_of(session: RefCounted, id: String) -> Array:
	var told: Array = PlanetCard.words(session, id)
	if not Exo.is_real(id):
		return told.slice(0, 1)
	for fact: Dictionary in ExoWorlds.facts_of(Exo.traits(id)):
		if fact["key"] != "found":
			return [fact["line"]] + told.slice(0, 1)
	return told


func _para(words: String, color: Color = Ui.INK) -> Label:
	return Ui.para(words, SIDE, Ui.BODY, color)


## 앞면의 맨 아래: 갈 수 있는지 한 줄과 가는 길 단추
func _way_foot(id: String) -> void:
	if wishing:
		_wish_foot(id)
		return
	var way := Way.of(_main.session, id)
	_side_box.add_child(Ui.spring())
	var go: Button = null
	if way["step"] not in ["here", "flying", "demo", "hidden"]:
		go = Ui.action(Say.t("가는 길 보기"), func() -> void: _flip("back"), 24)
	if go != null and _small():
		# 휴대폰에서는 한 줄에 놓아 굴리지 않아도 보이게 한다
		var foot := _state_line(way, SIDE - go.get_combined_minimum_size().x - 16.0)
		foot.add_child(go)
		go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_act = go
		_side_box.add_child(foot)
		go.focus_neighbor_left = go.get_path_to(_rack)
		keep_in_reach(foot)
		return
	_side_box.add_child(_state_line(way, SIDE))
	if go != null:
		_offer(go)


## 소원으로 갈 곳을 고르는 중이면 갈 길 대신 데려다 달라는 단추를 둔다
func _wish_foot(id: String) -> void:
	_side_box.add_child(Ui.spring())
	if not _main.session.maker.can_go(_main.session.state(), id):
		_side_box.add_child(_para(Say.t("발을 디딜 땅이 없어요. 내릴 수 있는 곳을 골라 봐요."), Ui.INK_SOFT))
		return
	_side_box.add_child(_para(Say.t("The Prime Architect가 이곳 하늘에 하얀 구멍을 열어 준대요.")))
	var words := Say.t("%s 보내 주세요") % Korean.josa(_name(id), "으로")      # 어디로 가는지를 누르는 자리에 적는다
	var card := picked                                                       # 내 별의 엽서는 가는 곳과 이름이 다르다
	var go := Ui.action(words, func() -> void:
		if _stands_at(card):
			_main.make_wish("place", id)
	, Ui.fitted(words, "bold", 24, SIDE - 56.0))
	go.set_meta("act", "wish")
	_offer(go)


## 갈 수 있는지를 우표 모양과 말로 적은 줄
func _state_line(way: Dictionary, wide: float) -> HBoxContainer:
	var line := Ui.row(16)
	line.add_child(_step_mark(way["step"]))
	var said := Ui.para(state_words(way), wide - 72.0, Ui.BODY)
	said.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(said)
	return line


## 지금 할 일 하나. 휴대폰에서는 굴리는 칸 밑에 붙박아 둔다
func _offer(button: Button) -> void:
	_act = button
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_side_box.add_child(button)
	button.focus_neighbor_left = button.get_path_to(_rack)
	keep_in_reach(button)


## 세 걸음을 모양으로 알려 주는 우표: 다 찬 것, 반쯤 찬 것, 빈 자리
func _step_mark(step: String) -> Control:
	var mark := Control.new()
	mark.custom_minimum_size = Vector2(56, 64)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.draw.connect(func() -> void: draw_step(mark, step))
	return mark


static func draw_step(on: Control, step: String) -> void:
	var area := Rect2(Vector2.ZERO, on.size)
	var full: bool = step in ["ready", "here", "flying"]
	WayCells.cell(on, area, full)
	if full:
		return
	var inside := area.grow(-7.0)
	if step == "gather":
		on.draw_rect(Rect2(inside.position + Vector2(0, inside.size.y * 0.5), inside.size * Vector2(1.0, 0.5)), Ui.AIRBLUE)
		on.draw_colored_polygon(preload("res://scenes/ui/stamp.gd").star_points(inside.get_center(), 12.0), Ui.STAR)
	else:
		on.draw_circle(inside.get_center(), 4.0, Ui.INK_SOFT, true, -1.0, true)


static func state_words(way: Dictionary) -> String:
	match way["step"]:
		"here": return Say.t("지금 여기 있어요.")
		"flying": return Say.t("지금 이곳으로 가고 있어요.")
		"demo": return Demo.refusal()
		"hidden": return Say.t("지금은 블랙홀 너머예요. 하얀 구멍으로 나가면 길이 다시 이어져요.")
		"unmade": return Say.t("아직 이름 없는 별이에요.")
		"gather": return Say.t("모으면 갈 수 있어요. 연료가 %d만큼 더 있으면 돼요.") % way["short"]
		"far": return Say.t("아직 먼 곳이에요. 탱크를 %d까지 키워야 해요.") % way["need"]
	if way["free"]:
		return Say.t("지금 갈 수 있어요. 천천히 떠서 돌아가요.")
	return Say.t("지금 갈 수 있어요. 연료가 %d 들어요.") % (way["need"] - way["help"])


# ── 뒷면: 가는 길 ──

func _back() -> void:
	var session: RefCounted = _main.session
	var state: Dictionary = session.state()
	var id := Own.PLANET if picked == RackCards.MINE else picked
	var way := Way.of(session, id)
	var words := Say.t("%s 가는 길") % Korean.josa(_name(picked), "으로")
	_side_box.add_child(Ui.title(words, Ui.fitted(words, "title", 34, SIDE)))
	_side_box.add_child(_state_line(way, SIDE))
	_side_box.add_child(Ui.gap(6))
	if way["need"] > 0 and not way["free"]:
		_side_box.add_child(_pair(Say.t("모은 연료"), "%d / %d" % [mini(way["have"], way["need"]), way["need"]]))
		var cells := WayCells.new().setup(Way.CELLS, Vector2(48, 56), (SIDE - 48.0 * Way.CELLS) / (Way.CELLS - 1))
		cells.fill(Way.cells(way))
		_side_box.add_child(cells)
		if way["help"] > 0:
			_side_box.add_child(_para(Say.t("모자란 연료 %d만큼은 우체국이 내요.") % way["help"], Ui.INK_SOFT))
	if way["step"] == "far":
		_side_box.add_child(Ui.gap(4))
		_side_box.add_child(_pair(Say.t("연료 탱크"), "%d / %d" % [way["tank"], way["need"]]))
		_side_box.add_child(_para(Say.t("이웃과 한 단계 친해질 때마다 탱크가 %d씩 커져요. %d단계를 더 올리면 이곳까지 갈 연료가 다 담겨요.") % [session.balance.fuel_capacity_step(), way["levels"]]))
	if not way["tip"].is_empty():
		_side_box.add_child(Ui.gap(4))
		_side_box.add_child(Ui.text(Say.t("가장 가까운 방법"), Ui.SMALL, Ui.INK_SOFT, true))
		_side_box.add_child(_para(way["tip"]["words"]))
	if state["reached"].has(id):
		_side_box.add_child(Ui.gap(4))
		_side_box.add_child(_reached(int(state["reached"][id])))
	_side_box.add_child(Ui.spring())
	var goal := Goal.of(state) == id
	var captain: bool = not session.visiting()
	if goal:
		_side_box.add_child(_para(Say.t("목표로 꽂아 두었어요. 다 모이면 국장님이 알려 줘요.") if way["step"] != "ready" else Say.t("목표로 꽂아 둔 곳이에요. 이제 떠날 수 있어요.")))
	elif not captain and way["step"] != "ready":
		_side_box.add_child(_para(Say.t("목표는 이 여행의 선장이 정해요."), Ui.INK_SOFT))
	var acts := Ui.row(14)
	if way["step"] == "ready":
		_act = Ui.action(Say.t("지도에서 보기"), func() -> void: _main.show_on_map(id), 24)
	elif captain and not goal:
		# 첫 세 통을 전하기 전에는 지금 할 일이 따로 있다. 꽂을 수는 있지만 빨갛게 권하지 않는다
		var aim := func() -> void: _aim_at(id)
		_act = Ui.action(Say.t("여기를 목표로 꽂기"), aim, 24) if int(session.state()["mail"]) >= 3 else Ui.button(Say.t("여기를 목표로 꽂기"), aim)
	if _act != null:
		acts.add_child(_act)
		_act.focus_neighbor_left = NodePath("")
	acts.add_child(Ui.button(Say.t("앞면 보기"), func() -> void: _flip("front")))
	if goal and captain:
		acts.add_child(Ui.button(Say.t("목표에서 빼기"), func() -> void: _aim_at("")))
	_side_box.add_child(acts)
	keep_in_reach(acts)


func _pair(left: String, right: String) -> Control:
	var line := Ui.row(12)
	line.add_child(Ui.text(left, Ui.BODY, Ui.INK_SOFT))
	line.add_child(Ui.spring())
	line.add_child(Ui.text(right, Ui.BODY, Ui.INK, true))
	return line


## 목표를 이룬 날의 소인
func _reached(tick: int) -> Control:
	var line := Ui.row(16)
	var mark := Control.new()
	mark.custom_minimum_size = Vector2(112, 64)
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.draw.connect(func() -> void: CardRack.postmark(mark, Vector2(80, 32), 28.0))
	line.add_child(mark)
	var day := 1 + int(tick * _main.session.balance.hours_per_tick() / 24.0)
	var said := Ui.para(Say.t("여행 %d일째에 목표를 이루었어요.") % day, SIDE - 128.0)
	said.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(said)
	return line


## 목표로 꽂거나(빈 글이면) 뺀다. 벌써 떠날 수 있는 곳이면 국장님이 다시 알리지 않는다
func _aim_at(id: String) -> void:
	var done: Dictionary = _main.session.dispatch({"type": "GOAL", "place_id": id})
	if not done["ok"]:
		_main.toast(done["message"], "error")
		return
	Sfx.play("stamp" if not id.is_empty() else "tock", 0.7)
	_rack.deal_again()
	_fill()
	Ui.focus(_act if _act != null else _rack)


# ── 내 별과 상상의 별 ──

func _mine_front() -> void:
	var session: RefCounted = _main.session
	var home: Dictionary = session.state()["home"]
	if not home.is_empty():
		_print.texture = _cards.card(RackCards.UNSEEN, 0)["picture"]
		_side_box.add_child(_para(Say.t("집배원님이 빚은 별이에요."), Ui.INK_SOFT))
		for words: String in home_words(home):
			_side_box.add_child(_para(words))
		_way_foot(Own.PLANET)
		return
	_frame.draw.connect(func() -> void: _draw_empty(_frame))
	(_frame.get_child(0) as ColorRect).color = Ui.PAPER
	(_frame.get_child(0) as Control).show_behind_parent = true
	_side_box.add_child(_para(Say.t("아직 비어 있는 엽서예요. 먼지를 모아 별을 켜고 행성을 빚으면 여기에 꽂혀요.")))
	_side_box.add_child(Ui.spring())
	if wishing:
		return
	if session.visiting() or not session.home.open(session.state()):
		_side_box.add_child(_para(Say.t("편지를 조금 더 전하면 내 별을 가질 수 있어요."), Ui.INK_SOFT))
	else:
		_offer(Ui.action(Say.t("내 별 만들기"), func() -> void: _main.open_home(), 24))


## 아직 아무것도 인쇄하지 않은 그림 자리. 별이 켜질 곳과 행성이 돌 길만 점선으로 그어 둔다
static func _draw_empty(on: Control) -> void:
	var area := Rect2(Vector2.ZERO, on.size).grow(-3.0)
	var corners := [area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y)]
	for side: int in range(4):
		on.draw_dashed_line(corners[side], corners[(side + 1) % 4], Ui.INK_SOFT, 2.0, 12.0)
	var middle := area.get_center()
	var wide := Vector2(area.size.x * 0.34, area.size.y * 0.24)
	for step: int in range(0, 48, 2):
		var ends := [step, step + 1].map(func(at: int) -> Vector2: return middle + Vector2.from_angle(TAU * at / 48.0) * wide)
		on.draw_line(ends[0], ends[1], Ui.INK_SOFT, 2.0, true)
	var points: PackedVector2Array = preload("res://scenes/ui/stamp.gd").star_points(middle, area.size.y * 0.11)
	on.draw_colored_polygon(points, Ui.PAPER_SHADE)
	points.append(points[0])
	on.draw_polyline(points, Ui.INK_SOFT, 2.0, true)
	on.draw_circle(middle + Vector2.from_angle(0.6) * wide, area.size.y * 0.045, Ui.PAPER, true, -1.0, true)
	on.draw_arc(middle + Vector2.from_angle(0.6) * wide, area.size.y * 0.045, 0.0, TAU, 24, Ui.INK_SOFT, 2.0, true)


func _far_front() -> void:
	var session: RefCounted = _main.session
	var id := picked
	var number := Far.number_of(id)
	var home := Far.home_of(number)
	_print.texture = _cards.card(RackCards.UNSEEN, number)["picture"]
	_side_box.add_child(_para(Say.t("상상한 별이에요. 진짜로 있을 자리는 아직 아무도 몰라요."), Ui.INK_SOFT))
	for words: String in home_words(home):
		_side_box.add_child(_para(words))
	if home["star"] == "red":
		_side_box.add_child(_para(Say.t("우리은하의 별은 넷에 셋이 이런 붉은 별이에요."), Ui.INK_SOFT))
	_side_box.add_child(Ui.spring())
	if session.visiting() or not session.home.open(session.state()):
		return
	if wishing:
		return
	var fresh: bool = session.state()["home"].is_empty()
	var words := Say.t("내 별로 삼기") if fresh else Say.t("내 별을 이렇게 다시 빚기")
	var take := func() -> void:
		if _stands_at(id):
			_main.shape_home("star", "", home)
	if fresh:
		_offer(Ui.action(words, take, 24))
		return
	var again := Ui.button(words, take)
	again.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_side_box.add_child(again)
	_act = null


## 별과 거리가 만드는 모습 한두 줄
static func home_words(home: Dictionary) -> Array:
	var star: String = {"red": Say.t("붉은 별을 돌아요."), "orange": Say.t("주황 별을 돌아요."), "yellow": Say.t("노란 별을 돌아요."), "white": Say.t("푸른 흰 별을 돌아요.")}[home["star"]]
	var ground: String = {"lava": Say.t("별에 아주 가까워서 돌이 녹아 흘러요."), "desert": Say.t("별빛이 뜨거워 모래로 덮였어요."), "meadow": Say.t("물이 흐를 만한 거리라 풀이 자라요."),
			"frost": Say.t("별빛이 약해서 눈이 덮였어요."), "ice": Say.t("별에서 멀어 꽁꽁 얼었어요.")}[Own.climate(home)]
	return [star + " " + ground, Say.t("한 해가 %s이에요.") % HomeSheet.year_text(Own.year_days(home))]


# ── 살아 있는 그림 ──

## 멈춘 엽서의 그림이 창이 되고, 그 행성 곁으로 다가간다.
func _show_live() -> void:
	if face != "front" or _live != null or not is_inside_tree():
		return
	var big := _frame.custom_minimum_size
	if picked == RackCards.MINE or Far.is_far(picked):
		var home: Dictionary = _main.session.state()["home"] if picked == RackCards.MINE else Far.home_of(Far.number_of(picked))
		if home.is_empty():
			return
		_live = HomePicture.new().setup(big)
		_live.show_home(home, {} if picked == RackCards.MINE else Far.traits(Far.number_of(picked)))
	else:
		_live = PlanetPicture.new()
		_live.setup(_main.session, picked, PlanetCard.subject(_main.session, picked), big)
	Ui.full(_live)
	_frame.add_child(_live)
	_live.dive()
	if not Ui.Settings.value("calm"):
		_live.modulate.a = 0.0
		_live.create_tween().tween_property(_live, "modulate:a", 1.0, 0.35)


# ── 골라 보기 ──

func _find() -> void:
	_side_box.add_child(Ui.title(Say.t("어디를 찾아볼까요?"), 34))
	_search = LineEdit.new()
	_search.placeholder_text = Say.t("케플러-186 f")
	_search.tooltip_text = Say.t("이름으로 찾기")
	_search.custom_minimum_size = Vector2(SIDE, 52)
	_search.right_icon = Icons.texture("search", 22, Ui.INK_SOFT)
	_search.text_changed.connect(_look_up)
	_side_box.add_child(_search)
	_hits = Ui.column(8)
	_side_box.add_child(_hits)
	_look_up("")


func _look_up(words: String) -> void:
	Ui.clear(_hits)
	words = words.strip_edges()
	if words.is_empty():
		_hits.add_child(Ui.gap(4))
		_hits.add_child(Ui.text(Say.t("찾은 행성을 이 차례로 꽂아요"), Ui.SMALL, Ui.INK_SOFT, true))
		var flow := HFlowContainer.new()
		flow.custom_minimum_size.x = SIDE
		flow.add_theme_constant_override("h_separation", 10)
		flow.add_theme_constant_override("v_separation", 10)
		for one: Array in ORDERS:
			flow.add_child(Ui.choice(Say.t(one[1]), _cards.order == one[0], func() -> void: _sort(one[0])))
		_hits.add_child(flow)
		return
	var hits := hits_of(words)
	if hits.is_empty():
		_hits.add_child(_para(Say.t("그런 이름의 행성을 찾지 못했어요. 별 이름의 일부만 적어도 찾아 줘요."), Ui.INK_SOFT))
	for id: String in hits:
		var name_: String = _main.session.catalog.short_name(id)
		var hit := Ui.button(name_, func() -> void: _go_to(id), Ui.fitted(name_, "text", Ui.BODY, SIDE - 60.0))
		hit.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		_hits.add_child(hit)


## 이야기가 있는 곳의 이름을 먼저 찾고, 그다음 자료에서 찾는다.
func hits_of(words: String) -> Array:
	var plain := words.to_lower().replace(" ", "")
	var out: Array = _main.session.balance.route_bodies().filter(func(id: String) -> bool: return str(_main.session.catalog.short_name(id)).to_lower().replace(" ", "").contains(plain))
	for id: String in Exo.search(words):
		if id not in out:
			out.append(id)
	return out.slice(0, FOUND_MOST)


func _go_to(id: String) -> void:
	var spot: Array = _cards.place_of(id)
	if spot.is_empty():
		return
	_rack.deal_again(RackCards.FOUND)
	face = "front"
	picked = id
	_rack.turn_to(spot[0], spot[1])
	_fill()
	Ui.focus(_rack)


func _sort(key: String) -> void:
	if not _cards.sort_by(key):
		_main.toast(Say.t("아직 다녀온 외계행성이 없어요."))
		return
	_rack.deal_again(RackCards.FOUND)
	face = "front"
	_rack.turn_to(RackCards.FOUND, 0)
	picked = _cards.id_at(RackCards.FOUND, 0)
	_fill()
	Ui.focus(_rack)
