extends Node3D
## 첫 화면. 실제 놀이터인 꼬마 지구의 우체국 앞에 집배원 여섯이 서 있다.
## 새로 시작하면 카메라가 내려와 한 명을 고른다.

const Say := preload("res://src/core/say.gd")
const Schema := preload("res://src/contracts/schema.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Settings := preload("res://src/ui/settings.gd")
const Touch := preload("res://src/ui/touch.gd")
const WorldScene := preload("res://scenes/surface/world_scene.gd")
const PlanetMap := preload("res://scenes/surface/planet_projection.gd")
const Figure := preload("res://scenes/characters/figure.gd")
const TongueStamp := preload("res://scenes/ui/tongue_stamp.gd")
const Plank := preload("res://scenes/title/plank.gd")
const KeptSheet := preload("res://scenes/title/kept_sheet.gd")
const GROUND := 962.0              ## 이정표가 박힌 자리의 화면 높이
const Stripes := preload("res://scenes/ui/stripes.gd")
const Korean := preload("res://src/core/korean.gd")
const Demo := preload("res://src/core/demo.gd")

const WORLD_SEED := 73
const HERO_SIZE := 3.2
const GAP := 5.3
const TAG_WORDS := 238.0        ## 꼬물 앞까지 남은 폭에서 종이 두께와 끈 자리를 뺀 것

var _session: RefCounted
var _main: Node
var _ui: Control
var _world: Node3D
var _camera: Camera3D
var _heroes: Array = []       ## [{id, node, flat}]
var _picking := false
var _departure := 0            ## 춤추는 동안 취소하거나 집배원을 바꾸면 앞서 누른 출발은 끝난다
var _index := 2
var _menu: Control
var _return_to: BaseButton
var _tongues: Control
var _card: Control
var _card_name: Label
var _card_kind: Label
var _card_intro: Label
var _card_perk: Label
var _card_before: Label
var _go: Button
var _forward := Vector2.ZERO  ## 우체국에서 착륙장 쪽(평면)
var _side := Vector2.ZERO
var _spot := Vector2.ZERO     ## 여섯이 선 자리의 가운데
var _view_from := Vector3.ZERO
var _view_at := Vector3.ZERO
var _time := 0.0
var _greet_in := 1.4
var arriving := false         ## 오프닝에서 막 이어진 첫 화면. 차림표가 새로 떠오르지 않는다


func setup(session: RefCounted, ui_parent: Control, main: Node) -> void:
	_session = session
	_main = main
	_ui = ui_parent
	_world = WorldScene.new()
	add_child(_world)
	_world.build(Schema.EARTH, {"catalog": session.catalog, "ephemeris": session.ephemeris, "jd": session.balance.epoch_jd()},
			{"seed": WORLD_SEED, "deposits": []})
	_forward = -_world.landmark.normalized()
	_side = Vector2(-_forward.y, _forward.x)
	_spot = _world.landmark + _forward * 27.0
	# 우체국 앞에서 카메라 쪽까지는 나무가 가리지 않게 비운다.
	_world.clear_band(_spot - _side * 16.0, _spot + _side * 16.0, 13.0)
	_world.clear_band(_spot + _forward * 14.0 - _side * 4.0, _spot + _forward * 46.0 + _side * 4.0, 15.0)
	_line_up()
	_camera = Camera3D.new()
	_camera.fov = 40.0
	_camera.near = 0.3
	_camera.far = 12000.0
	add_child(_camera)
	_camera.make_current()
	_aim(true)
	get_viewport().gui_focus_changed.connect(_remember_button)
	_build_menu()
	add_to_group(Touch.FITS)


## 화면 크기가 바뀌면 차림표를 다시 놓는다
func refit() -> void:
	if _menu != null and not _picking:
		_build_menu()


## 종이를 부른 이정표나 꼬리표를 기억해 뒀다가 덮을 때 돌려준다.
func _remember_button(control: Control) -> void:
	if control is BaseButton and _ui.is_ancestor_of(control):
		_return_to = control


func on_sheet_closed() -> void:
	var button: BaseButton = _go if _picking else _return_to
	if is_instance_valid(button) and button.is_visible_in_tree() and not button.disabled:
		Ui.focus(button)


func on_state(_state: Dictionary) -> void:
	pass


func _line_up() -> void:
	var ids: Array = _session.worlds.hero_ids()
	for index: int in range(ids.size()):
		var spread := index - (ids.size() - 1) * 0.5
		var flat := _spot + _side * spread * GAP - _forward * absf(spread) * 1.1
		var figure := Figure.new()
		add_child(figure)
		figure.setup(ids[index], {"size": HERO_SIZE, "seed": index * 1.9})
		_heroes.append({"id": ids[index], "node": figure, "flat": flat})
		_stand(index, 0.0)


## step: 앞으로 나온 거리(m)
func _stand(index: int, step: float) -> void:
	var hero: Dictionary = _heroes[index]
	var flat: Vector2 = hero["flat"] + _forward * step
	var here: Transform3D = _world.stand(flat, 0.0, _forward)
	(hero["node"] as Node3D).transform = Transform3D(here.basis * Basis.from_scale(Vector3.ONE * HERO_SIZE), here.origin)


# ───────────────────────── 카메라 ─────────────────────────

func _wanted_view() -> Array:
	var up := PlanetMap.normal_at(_spot.x, _spot.y)
	# 태블릿처럼 폭이 좁은 화면에서는 그만큼 물러나 여섯이 다 보이게 한다
	var room := get_viewport().get_visible_rect().size
	var back := clampf(16.0 / 9.0 * room.y / maxf(room.x, 1.0), 1.0, 1.4)
	if _picking:
		var flat: Vector2 = _heroes[_index]["flat"].lerp(_spot, 0.80)
		var look: Vector3 = _world.point(flat.x, flat.y, 3.1) - up * 1.9
		var from := flat + _forward * 30.0 * back
		return [_world.point(from.x, from.y, 5.2), look, up]
	# 첫 화면: 우체국과 여섯은 오른쪽, 하늘과 제목은 왼쪽
	var target := _spot + _side * 9.0
	var from_far := _spot + _forward * 41.0 * back + _side * 3.0
	return [_world.point(from_far.x, from_far.y, 7.4), _world.point(target.x, target.y, 8.6), up]


func _aim(at_once: bool, delta: float = 0.0) -> void:
	var wanted := _wanted_view()
	var ease_ := 1.0 if at_once else 1.0 - exp(-delta * 3.4)
	_view_from = _view_from.lerp(wanted[0], ease_)
	_view_at = _view_at.lerp(wanted[1], ease_)
	var sway := Vector3.ZERO
	if not Settings.value("calm"):
		sway = _camera.basis.x * sin(_time * 0.23) * 0.5 + _camera.basis.y * sin(_time * 0.31) * 0.2
	_camera.look_at_from_position(_view_from + sway, _view_at, wanted[2])


func _process(delta: float) -> void:
	_time += delta
	_aim(false, delta)
	var up := PlanetMap.normal_at(_spot.x, _spot.y)
	_world.follow(_camera.global_transform, up, _world.point(_spot.x, _spot.y), delta)
	for index: int in range(_heroes.size()):
		var hero: Dictionary = _heroes[index]
		var wanted := 3.4 if _picking and index == _index else 0.0
		var step: float = hero.get("step", 0.0)
		var next := move_toward(step, wanted, delta * 9.0)
		hero["step"] = next
		(hero["node"] as Node3D).set("walk_speed", 0.9 if absf(next - step) > 0.001 else 0.0)
		_stand(index, next)
	_greet_in -= delta
	if _greet_in <= 0.0 and not _picking:
		# 첫 화면에서는 가끔 한 명씩 손을 흔든다.
		_greet_in = 3.2
		_heroes[int(_time * 1.7) % _heroes.size()]["node"].wave(1.5)


# ───────────────────────── 첫 차림표 ─────────────────────────

func _build_menu() -> void:
	Ui.clear(_ui)
	_card = null
	_menu = Ui.column(0)
	var tall := get_viewport().get_visible_rect().size.y
	var low := _is_low(tall)
	_menu.position = sign_spot(tall)
	_ui.add_child(_menu)
	var sign_ := name_sign(tall)
	_menu.add_child(sign_)
	if Demo.on:
		sign_.add_child(_demo_mark(low))
	_menu.add_child(Ui.gap(10))
	_menu.add_child(Ui.text(Say.t("별과 별 사이에 편지를 나르는 별빛 우체국"), Ui.HEAD, Ui.INK, true))
	_menu.add_child(Ui.gap(44 if low else 54))
	var list := Ui.column(14)
	list.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	list.custom_minimum_size.x = 360
	list.draw.connect(_draw_post.bind(list))
	_menu.add_child(list)
	var first: Button
	var trip: Dictionary = _session.save_store.current()
	var beyond: bool = not trip.is_empty() and Demo.beyond(trip)
	if _session.save_store.has_save() and not beyond:
		first = Ui.action(Say.t("이어서 배달하기"), func() -> void: _main.continue_game(false, trip), Ui.HEAD)
		list.add_child(first)
		list.add_child(Ui.button(Say.t("새로 시작하기"), _start_pick))
	else:
		first = Ui.action(Say.t("집배원 고르기"), _start_pick, Ui.HEAD)
		list.add_child(first)
	list.add_child(Ui.button(Say.t("같이 놀기"), func() -> void: _main.open_together()))
	list.add_child(Ui.button(Say.t("설정"), func() -> void: _main.open_pause()))
	if not Touch.on:                    # 휴대폰의 게임은 뒤로 가기로 닫는다
		list.add_child(Ui.button(Say.t("끝내기"), func() -> void: get_tree().quit()))
	for index: int in range(list.get_child_count()):
		Plank.dress(list.get_child(index), list.get_child(index) == first, index)
	var kept: Array = _session.save_store.shelf()
	if _session.save_store.worth(trip) or not kept.is_empty():
		first.add_child(_trip_tag(trip, beyond, kept))
	_tongues = _tongue_row()
	_ui.add_child(_tongues)
	_return_to = first
	Ui.focus(first)
	if arriving:
		arriving = false                  # 오프닝의 봉투에 적힌 제목이 그대로 남는다
	else:
		Ui.enter(_menu, 0.15)


## 이정표 옆에 걸린 꼬리표. 누가 어디까지 간 여행인지 적혀 있고, 보관해 둔 지난 여행도 여기서 꺼낸다.
func _trip_tag(trip: Dictionary, beyond: bool, kept: Array) -> Control:
	var tag := Ui.paper(18, 10)
	tag.mouse_filter = Control.MOUSE_FILTER_STOP
	tag.get_theme_stylebox("panel").content_margin_left += 22.0         # 끈을 꿴 구멍 자리
	tag.draw.connect(func() -> void:
		var hole := Vector2(21.0, 27.0)
		tag.draw_polyline(PackedVector2Array([Vector2(-26, 32), Vector2(-14, 37), Vector2(4, 34), hole]), Ui.WOOD_DEEP, 2.6, true)
		tag.draw_circle(hole, 6.0, Color("#8fb4cb"), true, -1.0, true)
		tag.draw_arc(hole, 7.0, 0.0, TAU, 24, Ui.POSTBOX, 2.4, true)
	)
	var column := Ui.column(4)
	tag.add_child(column)
	if _session.save_store.worth(trip):
		var row := Ui.row(10)
		column.add_child(row)
		var has_mark: bool = not trip["mark"].is_empty()
		var room := TAG_WORDS - (66.0 if has_mark else 0.0)
		row.add_child(_tag_name(_session.trip_name(trip), room))
		if has_mark:
			row.add_child(KeptSheet.drawing(trip["mark"], 56.0))
		var no := KeptSheet.number_for(trip, kept)
		if not no.is_empty():
			column.add_child(Ui.text(no, Ui.SMALL, Ui.INK_SOFT))
		if beyond:
			column.add_child(Ui.para(Say.t("정식 게임에서 이어져요"), TAG_WORDS, Ui.SMALL, Ui.INK_SOFT))
	if not kept.is_empty():
		var title := Say.t("지난 여행 꺼내기")
		column.add_child(Ui.link(title, func() -> void: _main.open_sheet(KeptSheet.new().setup_shelf(_main)), Ui.fitted(title, "text", Ui.BODY, TAG_WORDS)))
	tag.position = Vector2(384, -6)
	return tag


## 다 쓰기에 좁으면 편지 수를 한 줄에 모은다. 긴 외계행성 이름도 줄을 나누어 끝까지 보여 준다.
static func _tag_name(words: String, room: float) -> Label:
	var lines := words
	if Ui.fitted(words, "bold", Ui.BODY, room - 4.0) < Ui.BODY:
		var last := words.rfind(" · ")
		if last >= 0:
			lines = words.left(last + 2) + "\n" + words.substr(last + 3)
	# 줄 끝에 놓인 가운뎃점이 다음 줄에 혼자 남지 않게 한다.
	var name_ := Ui.text(Ui.keep(lines).replace(" ·", " " + String.chr(Ui.GLUE) + "·"), Ui.BODY, Ui.INK, true)
	name_.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if name_.get_minimum_size().x > room - 4.0 or "\n" in lines:
		name_.custom_minimum_size.x = room
		name_.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return name_


static func _is_low(tall: float) -> bool:
	return tall < 1000.0            # 휴대폰은 화면이 낮고 옆으로 길다


## 게임 이름을 적는 자리와 글씨. 오프닝의 봉투도 같은 자리에 같은 글씨로 적는다.
static func sign_spot(tall: float) -> Vector2:
	return Vector2(112 + Touch.side, 64 if _is_low(tall) else 150 + (tall - 1080.0) * 0.3)


static func name_sign(tall: float) -> Label:
	var name_ := Ui.title("Dear\nUniverse", 132 if _is_low(tall) else 148)
	name_.add_theme_font_override("font", Ui.font("logo"))
	name_.add_theme_constant_override("line_spacing", -34)
	return name_


## 체험판이라는 표시. 'Dear' 옆 빈자리에 고무도장으로 찍혀 있다.
func _demo_mark(low: bool) -> Control:
	var mark := Ui.text(Say.t("체험판"), Ui.TITLE, Ui.POSTBOX, true)
	mark.add_theme_font_override("font", Ui.font("title"))
	var frame := Ui.outline(Ui.POSTBOX, 18, 6, 4)
	frame.set_corner_radius_all(4)
	mark.add_theme_stylebox_override("normal", frame)
	mark.position = Vector2(372, 46) if low else Vector2(414, 56)
	mark.rotation_degrees = -7.0
	return mark


## 오른쪽 위에 지금 화면 말의 우표 한 장. 누르면 열두 말이 저마다 제 말로 적힌 우표책이 펼쳐진다.
## 지금 말을 못 읽는 사람도 찾을 수 있게, 우표 뒤로 다른 말의 우표 두 장이 비어져 나와 있다.
func _tongue_row() -> Control:
	var row := TongueStamp.pile(_main.open_tongues)
	row.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	row.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	row.offset_right = -52 - Touch.side
	row.offset_top = 36
	Ui.enlarge(row, Vector2(1, 0))
	return row


## 차림표는 우체국 앞 이정표다. 판자들을 꿰는 기둥이 풀밭에 박혀 있다.
func _draw_post(list: Control) -> void:
	var x := 58.0
	var foot := maxf(GROUND * get_viewport().get_visible_rect().size.y / 1080.0 - list.global_position.y, list.size.y + 60.0)
	list.draw_set_transform(Vector2(x, foot), 0.0, Vector2(1.0, 0.24))
	list.draw_circle(Vector2(10, 0), 44.0, Color(Ui.NIGHT, 0.20), true, -1.0, true)
	list.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	list.draw_colored_polygon(PackedVector2Array([Vector2(x - 15, -22), Vector2(x, -34), Vector2(x + 15, -22), Vector2(x + 16, foot), Vector2(x - 16, foot + 3)]), Ui.WOOD_DEEP)
	list.draw_colored_polygon(PackedVector2Array([Vector2(x - 15, -22), Vector2(x, -34), Vector2(x + 5, -28), Vector2(x + 6, foot), Vector2(x - 16, foot + 3)]), Color("#b67c45"))


## 저장을 읽지 못했을 때 복구할 여행과 그 주인을 보여 준다.
func offer_backup(message: String, backup: Dictionary) -> void:
	_main.open_sheet(KeptSheet.new().setup_recovery(_main, message, backup))


# ───────────────────────── 집배원 고르기 ─────────────────────────

## index: 처음에 보여 줄 집배원
func _start_pick(index: int = 0) -> void:
	_picking = true
	if _menu != null:
		Ui.leave(_menu)
		Ui.leave(_tongues)
		_menu = null
	_card = Ui.full(Control.new())
	_ui.add_child(_card)

	var heading := Ui.paper(28, 12)
	heading.position = Vector2(48, 40)
	heading.add_child(Ui.title(Say.t("누구와 떠날까요?"), 48))
	_card.add_child(heading)

	var sheet := Ui.paper(0, 0)
	sheet.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	sheet.grow_horizontal = Control.GROW_DIRECTION_BOTH
	sheet.grow_vertical = Control.GROW_DIRECTION_BEGIN
	sheet.offset_bottom = -44
	_card.add_child(sheet)
	var stack := Ui.column(0)
	sheet.add_child(stack)
	stack.add_child(Stripes.new())
	var margin := MarginContainer.new()
	for edge: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + edge, 28)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 26)
	stack.add_child(margin)
	var line := Ui.row(24)
	margin.add_child(line)
	line.add_child(Ui.icon_button("back", Say.t("앞 집배원"), func() -> void: _choose(_index - 1), 34))
	var who := Ui.column(2)
	who.custom_minimum_size.x = 170
	who.alignment = BoxContainer.ALIGNMENT_CENTER
	_card_name = Ui.title("", 52)
	_card_kind = Ui.text("", Ui.BODY, Ui.INK_SOFT)
	who.add_child(_card_name)
	who.add_child(_card_kind)
	line.add_child(who)
	var about := Ui.column(6)
	about.custom_minimum_size.x = 560
	about.alignment = BoxContainer.ALIGNMENT_CENTER
	_card_intro = Ui.para("", 560)
	_card_perk = Ui.text("", Ui.BODY, Ui.INK, true)
	_card_before = Ui.para("", 560, Ui.SMALL, Ui.INK_SOFT)
	_card_before.custom_minimum_size.y = 58
	about.add_child(_card_intro)
	about.add_child(_card_perk)
	about.add_child(Ui.gap(4))
	about.add_child(_card_before)
	line.add_child(about)
	var acts := Ui.column(14)
	acts.alignment = BoxContainer.ALIGNMENT_CENTER
	_go = Ui.action("", _depart, Ui.HEAD)
	_go.custom_minimum_size.x = 300
	acts.add_child(_go)
	var back := Ui.link(Say.t("처음으로"), _stop_pick)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	acts.add_child(back)
	line.add_child(acts)
	line.add_child(Ui.icon_button("forward", Say.t("다음 집배원"), func() -> void: _choose(_index + 1), 34))
	Ui.enter(_card, 0.2)
	_choose(index)
	Ui.focus(_go)


func _stop_pick() -> void:
	_departure += 1
	_picking = false
	Ui.leave(_card)
	_build_menu()


func _choose(index: int) -> void:
	_departure += 1
	if _go.disabled:
		_go.disabled = false
		Ui.focus(_go)
	_index = posmod(index, _heroes.size())
	var hero: Dictionary = _session.worlds.hero(_heroes[_index]["id"])
	_card_name.text = hero["name"]
	_card_kind.text = hero["kind"]
	_card_intro.text = Ui.keep(hero["intro"])
	_card_perk.text = hero["perk"]
	_card_before.text = Ui.keep(hero["before"])
	_go.text = Say.t("%s 함께 떠나기") % Korean.josa(hero["name"], "와")
	var figure: Node3D = _heroes[_index]["node"]
	for other: Dictionary in _heroes:
		other["node"].stop_dance()
		other["node"].relax()
	figure.hop(0.6)
	figure.dance(_heroes[_index]["id"], 4.5)
	figure.feel("happy", 4.5)
	Sfx.play("hop")


func _depart() -> void:
	if not _picking or _go.disabled or _main.sheet() != null:
		return
	var trip: Dictionary = _session.save_store.current()
	if _session.save_store.worth(trip):
		_main.open_sheet(KeptSheet.new().setup_leaving(_main, trip, func(out: Dictionary) -> void:
			_main.close_sheet()
			_leave(trip, out)
		))
	else:
		_leave(trip, {})


func _leave(trip: Dictionary, out: Dictionary) -> void:
	_departure += 1
	var ticket := _departure
	_go.disabled = true
	_heroes[_index]["node"].cheer(1.4)
	_heroes[_index]["node"].dance(_heroes[_index]["id"], 6.0)
	var chosen: String = _heroes[_index]["id"]
	await get_tree().create_timer(0.75).timeout
	if not is_inside_tree() or not _picking or ticket != _departure or _main.view != self:
		return
	if _main.sheet() != null or not _main.start_new(chosen, {"trip": trip, "out": out}):
		_go.disabled = false
		_heroes[_index]["node"].stop_dance()
		_heroes[_index]["node"].relax()
		if _main.sheet() == null:
			Ui.focus(_go)
		return
	Sfx.play("mission")


## 좌우 화살표는 단추들이 초점을 옮기는 데 쓰기 전에 먼저 받아 집배원을 넘긴다.
func _input(event: InputEvent) -> void:
	if not _picking or _main.sheet() != null:
		return
	var step := int(Ui.nudged(event, "ui_right")) - int(Ui.nudged(event, "ui_left"))
	if step != 0:
		_choose(_index + step)
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if _main.sheet() != null:
		return
	if not _picking:
		# 첫 화면에 서 있는 집배원을 누르면 그 집배원부터 보여 준다(2027-01-01, 아홉 번째 심사: 눌러도 아무 일이 없었다)
		if _menu != null and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			var touched := _hero_at(event.position)
			if touched >= 0:
				_start_pick(touched)
				get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel"):
		_stop_pick()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var hit := _hero_at(event.position)
		if hit < 0:
			return
		_choose(hit)
	else:
		return
	get_viewport().set_input_as_handled()


## 화면에서 누른 집배원 번호. 없으면 -1.
func _hero_at(at: Vector2) -> int:
	for index: int in range(_heroes.size()):
		var node: Node3D = _heroes[index]["node"]
		var middle := _camera.unproject_position(node.global_position + node.global_basis.y.normalized() * HERO_SIZE)
		var foot := _camera.unproject_position(node.global_position)
		if absf(at.x - middle.x) < absf(middle.y - foot.y) * 0.75 and absf(at.y - middle.y) < absf(middle.y - foot.y) * 1.25:
			return index
	return -1
