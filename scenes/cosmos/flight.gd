extends Node3D
## 날아가는 동안. 같은 식구 안에서는 천체 사이를 둥글게 넘어가고, 다른 별로 갈 때는 둥근 문으로 들어가 웜홀 우편로를 지난다.
## 길에는 편지가 세 통에서 다섯 통까지 떠다닌다. 다음 편지가 지나갈 자리에는 고리가 떠서, 배를 그 안에 넣으면 잡힌다.
## 잡으면 가는 곳의 이야기를 하나씩 읽어 준다. 놓쳐도 잃는 것은 없고, 게임 상태도 바꾸지 않는다.
## 모자란 연료로 떠났으면 길에서 불꽃이 꺼지고 배가 떠 있다. 방법을 고르면 돛을 펴거나, 이웃이 밧줄로 끌어 주거나, 스윙바이로 얻은 빠르기로 다시 간다.
## 어디까지 왔는지는 세션의 남은 틱에서 셈하므로, 저장했다 이어도 그 자리에서 다시 난다.

const Say := preload("res://src/core/say.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Settings := preload("res://src/ui/settings.gd")
const Korean := preload("res://src/core/korean.gd")
const RouteLine := preload("res://scenes/ui/route_line.gd")
const PortalShader := preload("res://scenes/cosmos/shaders/portal.gdshader")
const TunnelShader := preload("res://scenes/cosmos/shaders/wormhole.gdshader")
const BodyStyle := preload("res://scenes/space/body_style.gd")
const Flame := preload("res://scenes/common/flame.gd")
const Drift := preload("res://src/navigation/drift.gd")
const DriftSheet := preload("res://scenes/cosmos/drift_sheet.gd")
const Sail := preload("res://scenes/cosmos/sail.gd")
const Ribbon := preload("res://scenes/cosmos/ribbon.gd")
const Figure := preload("res://scenes/characters/figure.gd")
const Neighbours := preload("res://scenes/surface/neighbours.gd")

const FIRST_LETTER := 5.0         ## 첫 편지는 떠나고 이만큼(틱) 지나서 온다. 그동안 글을 읽고 배를 움직여 본다
const LETTER_GAP := 2.4           ## 편지와 편지 사이(틱)는 적어도 이만큼
const LAST_LETTER := 0.86
const CUE_TIME := 3.6             ## 고리는 편지가 닿기 이만큼(틱) 전부터 조여 온다
const TOLD_FOR := 6.0             ## 이야기 글은 이만큼(초) 있다가 접힌다
const GATE_TIME := 3.0            ## 둥근 문으로 들어가는 시간(틱)
const LIGHT_TIME := 1.8           ## 저쪽 빛 속으로 나가는 시간(틱)
const SHIP_AHEAD := 9.0
const TUBE := 7.4
const TUBE_LONG := 340.0
const ENVELOPE := '<svg xmlns="http://www.w3.org/2000/svg" width="320" height="216" viewBox="0 0 320 216"><rect x="4" y="4" width="312" height="208" rx="7" fill="#f7fbfd"/>%s<rect x="22" y="22" width="276" height="172" rx="2" fill="#f7fbfd"/><path d="M24 24 160 122 296 24" fill="none" stroke="#a3c3d7" stroke-width="6" stroke-linejoin="round"/><rect x="240" y="132" width="42" height="48" fill="#efb229"/><circle cx="261" cy="156" r="11" fill="#f7fbfd"/><path d="M44 150h96M44 170h70" stroke="#495c77" stroke-width="6" stroke-linecap="round"/></svg>'

var _view: Node3D
var _session: RefCounted
var _main: Node
var _from := ""
var _to := ""
var _tunnel := false
var _total := 1.0
var _facts: Array = []
var _letters: Array = []          ## [{node, at, side: Vector2, state: 0 떠다님 1 잡음 2 놓침}]
var _caught := 0
var _push := Vector2.ZERO
var _off := Vector2.ZERO          ## 길 한가운데에서 비켜난 정도
var _lean := 0.0
var _tube: MeshInstance3D
var _portal: MeshInstance3D
var _gate_from := Vector3.ZERO
var _gate_way := Vector3.RIGHT
var _gate_unit := 1.0
var _veil: ColorRect
var _paper: PanelContainer
var _gauge: Control
var _told: VBoxContainer
var _told_for := 0.0
var _fact_name: Label
var _fact: Label
var _cue: Control                 ## 다음 편지가 지나갈 자리를 알려 주는 고리
var _cue_now: Dictionary = {}     ## {at, wide, left, ok, ship}
var _count: HBoxContainer
var _fast: Button
var _choose: Button
var _title: Label
var _shake := 0.0
var _adrift := false
var _idle := 0.0                  ## 1 = 불꽃이 꺼져 있다
var _idle_for := 0.0
var _asked := false
var _way := ""
var _sail: Node3D
var _friend: Node3D
var _rope: MeshInstance3D


func setup(view: Node3D, session: RefCounted, main: Node, ui: Control, from: String, to: String) -> void:
	_view = view
	_session = session
	_main = main
	_from = from
	_to = to
	_tunnel = session.catalog.system_of(from) != session.catalog.system_of(to)
	_read(session.state())
	_facts = view.notes().journey(from, to, _tunnel).slice(0, letter_places(_total).size())
	if _tunnel:
		_build_gate()
		_build_tunnel()
	_build_letters()
	_build_paper(ui)
	_idle = 1.0 if _adrift or not _way.is_empty() else 0.0
	_dress(true)
	update(0.0)


# ───────────────────────── 무대 ─────────────────────────

func _build_gate() -> void:
	var system: Node3D = _view.system
	var spot: Vector3 = system.spot(_from)
	if system.kind == "blackhole":
		_gate_unit = 2.2
		_gate_from = Vector3(5.5, 2.2, 11.0)
		_gate_way = Vector3(0.93, 0.10, -0.22).normalized()
	else:
		_gate_unit = maxf(system.own_radius(_from), 0.4)
		var sun: Vector3 = system.sun_at() - spot
		_gate_way = sun.cross(Vector3.UP).normalized() if sun.cross(Vector3.UP).length() > 0.01 else Vector3.RIGHT
		_gate_from = spot + (Vector3.UP * 0.7 + _gate_way * 1.3 + sun.normalized() * 1.1) * _gate_unit
	var plate := QuadMesh.new()
	plate.size = Vector2.ONE * _gate_unit * 3.6
	_portal = MeshInstance3D.new()
	_portal.mesh = plate
	var paint := ShaderMaterial.new()
	paint.shader = PortalShader
	_portal.material_override = paint
	_portal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_portal)
	var end := _gate_end()
	_portal.look_at_from_position(end, end + _gate_way, Vector3.UP)


func _gate_end() -> Vector3:
	return _gate_from + (_gate_way * 9.0 + Vector3.UP * 0.9) * _gate_unit


func _build_tunnel() -> void:
	var around := 56
	var along := 200
	var spots := PackedVector3Array()
	var uvs := PackedVector2Array()
	var order := PackedInt32Array()
	for ring: int in range(along + 1):
		# 가까운 곳은 촘촘하게, 먼 곳은 성기게
		var ahead := lerpf(-12.0, TUBE_LONG, pow(ring / float(along), 1.5))
		for step: int in range(around + 1):
			var turn := TAU * step / around
			spots.append(Vector3(cos(turn) * TUBE, sin(turn) * TUBE, -ahead))
			uvs.append(Vector2(step / float(around), 0.0))
	for ring: int in range(along):
		for step: int in range(around):
			var a := ring * (around + 1) + step
			var b := a + around + 1
			order.append_array([a, b, a + 1, a + 1, b, b + 1])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = spots
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.custom_aabb = AABB(Vector3(-400, -400, -TUBE_LONG - 20.0), Vector3(800, 800, TUBE_LONG + 60.0))
	_tube = MeshInstance3D.new()
	_tube.mesh = mesh
	var paint := ShaderMaterial.new()
	paint.shader = TunnelShader
	_tube.material_override = paint
	_tube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tube.visible = false
	add_child(_tube)


static func envelope() -> Texture2D:
	var rim := ""
	for step: int in range(23):
		var color := ["#c73429", "#f7fbfd", "#285b9a", "#f7fbfd"][step % 4] as String
		if color != "#f7fbfd":
			for side: Array in [[4, 4, 1], [4, 198, 1]]:
				var x: float = 4.0 + step * 14.0
				rim += '<path d="M%.0f %d h14 l-6 14 h-14z" fill="%s"/>' % [x, side[1], color]
	for step: int in range(14):
		var color := ["#c73429", "#f7fbfd", "#285b9a", "#f7fbfd"][step % 4] as String
		if color != "#f7fbfd":
			for x: int in [4, 302]:
				rim += '<path d="M%d %.0f h14 v14 h-14z" fill="%s"/>' % [x, 8.0 + step * 14.0, color]
	var image := Image.new()
	if image.load_svg_from_string(ENVELOPE % rim, 1.4) != OK:
		return PlaceholderTexture2D.new()
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


## 편지가 떠 있는 자리(0 떠남 ~ 1 닿음). 가까운 길에는 세 통, 먼 길에는 다섯 통
static func letter_places(total: float) -> Array:
	var first := clampf(FIRST_LETTER / total, 0.17, 0.6)
	var count := clampi(1 + int((LAST_LETTER - first) * total / LETTER_GAP), 1, 5)
	return range(count).map(func(index: int) -> float: return lerpf(first, LAST_LETTER, index / maxf(count - 1.0, 1.0)))


func _build_letters() -> void:
	var picture := envelope()
	var places := letter_places(_total)
	var random := RandomNumberGenerator.new()
	random.seed = hash(_from + _to) + int(_session.state()["tick"])
	var p := progress()
	var side := 1.0 if random.randf() < 0.5 else -1.0
	for index: int in range(_facts.size()):
		var plate := QuadMesh.new()
		plate.size = Vector2(1.0, 0.675)
		var paint := StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		paint.albedo_texture = picture
		paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		var node := Node3D.new()
		var face := MeshInstance3D.new()
		face.mesh = plate
		face.material_override = paint
		face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(face)
		var halo := BodyStyle.glow_quad(2.6, Color("#ffe2a8"), 0.30, 2.0)
		node.add_child(halo)
		add_child(node)
		side = -side
		var at: float = places[index]
		_letters.append({"node": node, "face": face, "at": at, "state": 2 if at < p else 0, "gone": 0.0,
				"side": Vector2(side * random.randf_range(0.40, 0.66), random.randf_range(0.02, 0.50))})


func _build_paper(ui: Control) -> void:
	_veil = ColorRect.new()
	_veil.color = Color(Color("#ffeec9"), 0.0)
	Ui.full(_veil)
	ui.add_child(_veil)
	_cue = Control.new()
	_cue.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Ui.full(_cue)
	_cue.draw.connect(_draw_cue)
	ui.add_child(_cue)
	_paper = Ui.paper(28, 18)
	_paper.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_paper.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_paper.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_paper.offset_bottom = -44
	ui.add_child(_paper)
	var column := Ui.column(10)
	column.custom_minimum_size.x = 760
	_paper.add_child(column)
	var top := Ui.row(14)
	column.add_child(top)
	_title = Ui.title("", 30)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_title)
	_count = Ui.row(4)
	_count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_count)
	top.add_child(Ui.gap(0))
	_fast = Ui.button(Say.t("빨리 가기"), toggle_fast, Ui.SMALL)
	_fast.focus_mode = Control.FOCUS_NONE
	top.add_child(_fast)
	_choose = Ui.action(Say.t("갈 방법 고르기"), ask, Ui.SMALL)
	_choose.focus_mode = Control.FOCUS_NONE
	_choose.visible = false
	top.add_child(_choose)
	_gauge = RouteLine.new()
	column.add_child(_gauge)
	_told = Ui.column(6)
	column.add_child(_told)
	_fact_name = Ui.text(Say.t("떠다니는 편지"), Ui.SMALL, Ui.INK_SOFT)
	_told.add_child(_fact_name)
	_fact = Ui.para(Say.t("화살표 글쇠나 W A S D로 배를 고리 안에 넣으면 편지를 잡아요. 마우스를 누르고 있으면 그쪽으로 따라가요."), 760)
	_told.add_child(_fact)
	_told_for = TOLD_FOR
	_show_count()
	_paper.modulate.a = 0.0
	_paper.create_tween().tween_property(_paper, "modulate:a", 1.0, 0.3).set_delay(0.3)


func _show_count() -> void:
	Ui.clear(_count)
	for letter_: Dictionary in _letters:
		_count.add_child(Ui.icon("letter", 24, Ui.AIRBLUE if letter_["state"] == 1 else Ui.PAPER_EDGE))
	_count.tooltip_text = Say.t("잡은 편지 %d통") % _caught


# ───────────────────────── 매 프레임 ─────────────────────────

## 0 떠남 → 1 닿음. 개발용으로 고정할 수 있다.
var hold := -1.0


func progress() -> float:
	if hold >= 0.0:
		return hold
	var ship: Dictionary = _session.state()["ship"]
	var gone := float(ship["travel_ticks_total"]) - float(ship["travel_ticks_remaining"])
	if not _adrift:
		gone += _session.router.tick_fraction()
	if ship["slow"] != null:
		# 돛으로 천천히 가는 구간은 시간이 늘어난 만큼 되감아, 길 위의 자리로 바꾼다
		var slow: Dictionary = ship["slow"]
		var into := maxf(gone - float(slow["from"]), 0.0)
		var spent := minf(into, float(slow["ticks"]))
		gone = minf(gone, float(slow["from"])) + spent * float(slow["base"]) / float(slow["ticks"]) + into - spent
	return clampf(gone / _total, 0.0, 1.0)


## 배의 상태에서 길의 길이와 고른 방법을 읽는다.
func _read(state: Dictionary) -> void:
	var ship: Dictionary = state["ship"]
	_total = float(ship["travel_ticks_total"])
	if ship["slow"] != null:
		_total -= float(ship["slow"]["ticks"]) - float(ship["slow"]["base"])
	_total = maxf(_total, 1.0)
	_adrift = Drift.is_adrift(state)
	_way = ship["way"]


## 상태가 바뀔 때마다 지도가 부른다. 목적지가 바뀌었으면(이웃이 다른 곳으로 데려가면) false 를 돌려주어 새로 짓게 한다.
func refresh(state: Dictionary) -> bool:
	if str(state["ship"]["destination_id"]) != _to:
		return false
	var before := _adrift
	var chosen := _way
	_read(state)
	if _adrift and not before:
		Sfx.play("sputter")
		_shake = 1.0
		_slow_down.call_deferred()
	if _adrift != before or _way != chosen:
		_dress(false)
	return true


## 배가 멈추면 보통 빠르기로 되돌린다. 돛과 구조는 천천히 봐야 재미있다.
func _slow_down() -> void:
	if int(_session.state()["speed"]) != 1:
		_session.dispatch({"type": "SET_SPEED", "speed": 1})
	_fast.text = Say.t("빨리 가기")


## 지금 형편에 맞게 종이의 글과 배에 딸린 것을 바꾼다.
func _dress(at_once: bool) -> void:
	var to: String = _session.catalog.short_name(_to)
	_title.text = Say.tight(Say.t("%s에서 %s") % [Say.named(_session.catalog.short_name(_from)), Korean.josa(to, "으로")])
	_choose.visible = _adrift
	_fast.visible = not _adrift
	if _adrift:
		_idle_for = 0.0
		_asked = false
		_say(Say.t("연료가 떨어졌어요"), Say.t("불꽃이 꺼지고 배가 조용히 떠다녀요. 이대로는 가려던 곳에 닿을 수 없어요. 갈 방법을 골라요."))
	elif _way == "sail":
		if _sail == null:
			_sail = Sail.new()
			_view.ship.add_child(_sail)
			_sail.unfold(at_once or Settings.value("calm"))
			if not at_once:
				Sfx.play("unfurl")
		_say(Say.t("태양 돛"), Say.t("별빛이 돛에 부딪치며 배를 밀어요. 힘은 아주 작지만 쉬지 않고 밀어서 조금씩 빨라져요."))
	elif _way == "swingby":
		_say(Say.t("스윙바이"), Say.t("행성에게 얻은 빠르기로 날아가요. 우주에는 공기가 없어서, 한번 빨라지면 엔진을 꺼도 느려지지 않아요."))
	elif _way == "friend":
		var home: String = _session.state()["ship"]["helper"]
		var who: String = _session.navigation.drift.helper_name(home)
		_title.text = Say.tight(Say.t("%s 함께 %s") % [Korean.josa(who, "과"), Korean.josa(to, "으로")])
		_call_friend(home)
		_say(Say.t("이웃의 구조"), Say.t("%s 밧줄로 배를 끌어 줘요. 꼭 붙잡고 가요.") % Korean.josa(who, "이"))


func _say(head: String, words: String) -> void:
	_fact_name.text = head
	_fact.text = Ui.keep(words)
	_fact.modulate.a = 0.0
	_fact.create_tween().tween_property(_fact, "modulate:a", 1.0, 0.2)
	_told_for = TOLD_FOR
	_told.visible = true


## 이야기를 다 읽을 만하면 종이를 접어 창밖을 넓힌다. 배가 멈췄거나 남은 편지가 없으면 그대로 둔다.
func _fold(delta: float) -> void:
	_told_for -= delta
	var more := _letters.any(func(letter_: Dictionary) -> bool: return letter_["state"] == 0)
	if _told_for <= 0.0 and _told.visible and more and not _adrift:
		_told.visible = false
		_paper.set_deferred("offset_top", _paper.offset_bottom)


## 방법을 고르는 종이를 편다.
func ask() -> void:
	_asked = true
	if _adrift:
		_main.open_sheet(DriftSheet.new().setup_drift(_main))


func _call_friend(home: String) -> void:
	if _friend != null:
		return
	var made: Array = Neighbours.figure_of(home, 0, _session.worlds.neighbour(home, 0))
	_friend = Figure.new()
	add_child(_friend)
	var look: Dictionary = made[1]
	look["helmet"] = true
	_friend.setup(made[0], look)
	_friend.flying = 1.0
	_rope = Ribbon.new().setup(Color("#f3dfae"), 3.5)
	add_child(_rope)


func update(delta: float) -> void:
	var p := progress()
	_gauge.show_value(p)
	_paper.visible = _main.sheet() == null      # 종이는 한 번에 한 장만
	if _paper.visible:
		var room: Vector2 = _main.hud.flight_room()
		var middle := (_paper.get_parent_area_size().x - _paper.size.x) * 0.5
		_paper.position.x = roundf(clampf(middle, room.x, maxf(room.x, room.y - _paper.size.x)))
	var idle := 1.0 if _adrift or not _way.is_empty() else 0.0
	_idle = move_toward(_idle, idle, delta * 1.4)
	_fold(delta)
	if _adrift:
		_idle_for += delta
		if _idle_for > 2.2 and not _asked and hold < 0.0 and _main.sheet() == null:
			ask()
	if not _main.time_held():
		_steer(delta)
	if _tunnel:
		_update_tunnel(p, delta)
	else:
		_update_arc(p, delta)
	_shake = maxf(_shake - delta * 2.2, 0.0)
	_cue.queue_redraw()


func _steer(delta: float) -> void:
	var want: Vector2 = _view.steering()
	want.x += float(Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_LEFT))
	want.y += float(Input.is_physical_key_pressed(KEY_UP)) - float(Input.is_physical_key_pressed(KEY_DOWN))
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and get_viewport().gui_get_hovered_control() == null and _view.ship.visible:
		var seen: Vector2 = _view.camera.unproject_position(_view.ship.global_position)
		var way := get_viewport().get_mouse_position() - seen
		want += Vector2(way.x, -way.y).limit_length(160.0) / 160.0
	_push = _push.lerp(want.limit_length(1.0), 1.0 - exp(-delta * 7.0))
	_off += _push * delta * Vector2(1.35, 1.15)
	_off = Vector2(clampf(_off.x, -1.1, 1.1), clampf(_off.y, -0.32, 0.85))
	_lean = lerpf(_lean, -_push.x * 0.55, 1.0 - exp(-delta * 6.0))


## 배를 길 위에 놓는다. f 앞, r 오른쪽, h 위.
func _place_ship(at: Vector3, f: Vector3, r: Vector3, h: Vector3, unit: float) -> void:
	var nose := (f + r * _push.x * 0.28 + h * _push.y * 0.24).normalized()
	var side := nose.cross(h).normalized()
	var lift := side.cross(nose).rotated(nose, _lean)
	var ship: Node3D = _view.ship
	ship.visible = true
	var lost := _idle if _adrift else 0.0
	if lost > 0.0 and not Settings.value("calm"):
		# 힘을 잃은 배는 천천히 기우뚱거린다
		var now := Time.get_ticks_msec() * 0.001
		nose = nose.rotated(h, 0.5 * lost * sin(now * 0.37)).rotated(r, 0.32 * lost * sin(now * 0.29 + 1.0)).normalized()
		side = nose.cross(h).normalized()
		lift = side.cross(nose).rotated(nose, _lean + lost * now * 0.25)
	ship.basis = Basis(nose.cross(lift), nose, lift).orthonormalized().scaled(Vector3.ONE * unit)
	ship.position = at
	_view.tail.scale = Vector3.ONE * maxf((1.25 + 0.12 * sin(Time.get_ticks_msec() * 0.03)) * (1.0 - _idle), 0.001)
	Flame.burn(_view.flame, (0.8 + 0.2 * _push.length()) * (1.0 - _idle))
	if _friend != null:
		_pull(at, nose, lift, unit)


## 밧줄을 잡고 앞서 나는 이웃. 배의 키가 5.3 일 때 이웃은 7 만큼 앞에 있다.
func _pull(at: Vector3, nose: Vector3, lift: Vector3, unit: float) -> void:
	var now := Time.get_ticks_msec() * 0.001
	var side := nose.cross(lift).normalized()
	var spot := at + (nose * 12.5 + lift * (0.7 + 0.35 * sin(now * 1.7)) + side * (1.6 + 0.5 * sin(now * 1.1))) * unit
	_friend.basis = Basis.looking_at(nose, lift).scaled(Vector3.ONE * unit * 2.0)
	_friend.position = spot
	var hand := spot + (lift * 1.7 - nose * 0.6) * unit
	var hook := at + nose * 5.0 * unit
	var points := PackedVector3Array()
	for step: int in range(13):
		var t := step / 12.0
		points.append(hook.lerp(hand, t) - lift * unit * (0.5 + 0.2 * sin(now * 3.0)) * sin(PI * t))
	_rope.draw_line(points)


# ───────────────────────── 같은 식구 안에서 ─────────────────────────

func _path(t: float) -> Vector3:
	var system: Node3D = _view.system
	var a: Vector3 = system.spot(_from)
	var b: Vector3 = system.spot(_to)
	var ra: float = system.own_radius(_from)
	var rb: float = system.own_radius(_to)
	if _from == _to:
		a = _far_out(b, rb)          # 구조되어 떠나온 곳으로 되돌아가는 길
	var flat := b - a
	var level := Vector3(flat.x, 0, flat.z).normalized()
	var arch := Vector3.UP * (flat.length() * 0.24 + maxf(ra, rb) * 0.5)
	var start := a + level.cross(Vector3.UP) * ra * 1.75 + level * ra * 0.7 + Vector3.UP * ra * 0.35
	var end := b - level * rb * 2.9 + Vector3.UP * rb * 0.75
	return start.bezier_interpolate(start + flat * 0.22 + arch, end - flat * 0.22 + arch, end, t)


func _unit_at(t: float) -> float:
	var system: Node3D = _view.system
	var ra: float = system.own_radius(_from)
	var rb: float = system.own_radius(_to)
	var far: float = system.spot(_from).distance_to(system.spot(_to)) if _from != _to else rb * 16.0
	var stretch := clampf(far / (ra + rb) / 5.0 - 0.6, 0.0, 9.0)
	var swell := sin(PI * t)
	return lerpf(ra, rb, t) * 0.42 * (1.0 + stretch * swell * swell)


func _far_out(home: Vector3, radius: float) -> Vector3:
	var out: Vector3 = (_view.system.sun_at() - home).cross(Vector3.UP)
	return home + (out.normalized() if out.length() > 0.01 else Vector3.RIGHT) * radius * 16.0


static func _ease(p: float) -> float:
	return p * p * (3.0 - 2.0 * p)


func _frame_at(t: float) -> Array:
	var here := _path(t)
	var f := (_path(minf(t + 0.004, 1.0)) - _path(maxf(t - 0.004, 0.0))).normalized()
	var goal: Vector3 = (_view.system.spot(_to) - here).normalized()
	f = f.lerp(goal, 0.72).normalized()
	var r := f.cross(Vector3.UP).normalized()
	return [here, f, r, r.cross(f)]


func _update_arc(p: float, delta: float) -> void:
	var system: Node3D = _view.system
	system.set_time(_session.current_jd())
	var t := _ease(p)
	var unit := _unit_at(t)
	var frame := _frame_at(t)
	var here: Vector3 = frame[0]
	var f: Vector3 = frame[1]
	var r: Vector3 = frame[2]
	var h: Vector3 = frame[3]
	var spot := here + (r * _off.x + h * _off.y) * unit
	_place_ship(spot, f, r, h, unit * 0.055)
	var camera: Camera3D = _view.camera
	var rest := here + (r * _off.x + h * _off.y) * unit * 0.35
	camera.position = rest - f * unit * 2.6 + h * unit * 0.40
	camera.look_at(rest + f * unit * 2.0 + h * unit * 0.12, h.lerp(Vector3.UP, 0.4).normalized())
	system.swell(camera, _view.size_y())
	system.follow(camera)
	_view.aim_light(system.sun_at(), spot)
	for letter_: Dictionary in _letters:
		var at := _ease(letter_["at"])
		var there := _frame_at(at)
		var side: Vector2 = letter_["side"]
		var wide := _unit_at(at)
		var spot_: Vector3 = there[0] + (there[2] * side.x + there[3] * side.y) * wide
		_move_letter(letter_, spot_, wide * 0.42, p, _off.distance_to(side), delta, camera)
	_aim_cue(p, camera, func(side: Vector2) -> Vector3: return here + (r * side.x + h * side.y) * unit, spot)


# ───────────────────────── 웜홀 우편로 ─────────────────────────

func _pace() -> float:
	return 13.0 if Settings.value("calm") else 34.0


static func _curve(s: float) -> Vector2:
	return Vector2(sin(s * 0.021) * 7.0 + sin(s * 0.009 + 1.3) * 10.0, cos(s * 0.016) * 5.0 + sin(s * 0.012) * 6.0)


static func _curve_way(s: float) -> Vector2:
	return Vector2(cos(s * 0.021) * 0.147 + cos(s * 0.009 + 1.3) * 0.09, -sin(s * 0.016) * 0.08 + cos(s * 0.012) * 0.072)


func _tube_spot(travel: float, ahead: float) -> Vector3:
	var bend := _curve(travel + ahead) - _curve(travel) - ahead * _curve_way(travel)
	return Vector3(bend.x, bend.y, -ahead)


func _update_tunnel(p: float, delta: float) -> void:
	var ticks := p * _total
	var inside := ticks >= GATE_TIME
	if inside != _tube.visible:
		_tube.visible = inside
		_portal.visible = not inside
		_view.system.visible = not inside
		if inside:
			_view.blink(Color("#ffeec9"))
	if not inside:
		_update_gate(ticks / GATE_TIME)
		for letter_: Dictionary in _letters:
			(letter_["node"] as Node3D).visible = false
		_cue_now = {}
		return
	var travel := (ticks - GATE_TIME) * _pace()
	var paint: ShaderMaterial = _tube.material_override
	paint.set_shader_parameter("travel", travel)
	var ending := clampf((ticks - _total + LIGHT_TIME) / LIGHT_TIME, 0.0, 1.0)
	paint.set_shader_parameter("far_light", 1.0 + ending * ending * 14.0)
	_veil.color.a = smoothstep(0.55, 1.0, ending)
	var camera: Camera3D = _view.camera
	camera.position = Vector3(_off.x, _off.y, 0.0) * 1.5
	camera.look_at(_tube_spot(travel, 26.0).lerp(Vector3(0, 0, -26.0), 0.45) + Vector3(_off.x, _off.y, 0) * 0.6)
	var spot := _tube_spot(travel, SHIP_AHEAD) + Vector3(_off.x * 3.6, _off.y * 3.2 - 0.6, 0)
	var way := (_tube_spot(travel, SHIP_AHEAD + 2.0) - _tube_spot(travel, SHIP_AHEAD)).normalized()
	_place_ship(spot, way, way.cross(Vector3.UP).normalized(), Vector3.UP, 0.30)
	_view.aim_light(Vector3(3.0, 6.0, 4.0), spot)
	for letter_: Dictionary in _letters:
		var ahead := (float(letter_["at"]) * _total - GATE_TIME) * _pace() + SHIP_AHEAD - travel
		var side: Vector2 = letter_["side"]
		var spot_ := _tube_spot(travel, ahead) + Vector3(side.x * 3.6, side.y * 3.2 - 0.6, 0)
		_move_letter(letter_, spot_, 2.1, p, _off.distance_to(side), delta, camera)
		if ahead > 170.0:
			(letter_["node"] as Node3D).visible = false
	_aim_cue(p, camera, func(side: Vector2) -> Vector3: return _tube_spot(travel, SHIP_AHEAD) + Vector3(side.x * 3.6, side.y * 3.2 - 0.6, 0), spot)


func _update_gate(t: float) -> void:
	var system: Node3D = _view.system
	var end := _gate_end()
	var way := (end - _gate_from).normalized()
	var spot := _gate_from.lerp(end, t * t * (1.6 - 0.6 * t))
	var side := way.cross(Vector3.UP).normalized()
	var lift := side.cross(way)
	spot += (side * _off.x + lift * _off.y) * _gate_unit * 0.5 * (1.0 - t)
	_place_ship(spot, way, side, lift, _gate_unit * 0.075)
	(_portal.material_override as ShaderMaterial).set_shader_parameter("open", 1.0)
	var opened := clampf(t / 0.30, 0.0, 1.0)
	_portal.scale = Vector3.ONE * maxf(1.0 - pow(1.0 - opened, 3.0), 0.001)
	var camera: Camera3D = _view.camera
	var back := _gate_from.lerp(end, t * t * 0.9)
	camera.position = back - way * _gate_unit * 3.4 + lift * _gate_unit * 1.0 + side * _gate_unit * 0.7 * (1.0 - t)
	camera.look_at(back.lerp(end, 0.6))
	system.swell(camera, _view.size_y())
	system.follow(camera)
	_view.aim_light(system.sun_at(), spot)


# ───────────────────────── 떠다니는 편지 ─────────────────────────

func _move_letter(letter_: Dictionary, spot: Vector3, wide: float, p: float, away: float, delta: float, camera: Camera3D) -> void:
	var node: Node3D = letter_["node"]
	var now := Time.get_ticks_msec() * 0.001 + float(letter_["at"]) * 40.0
	var shown := 1.0
	if letter_["state"] == 0 and p >= float(letter_["at"]):
		if away < _reach():
			letter_["state"] = 1
			_catch()
		else:
			letter_["state"] = 2
			_show_count()
	elif letter_["state"] == 1:
		letter_["gone"] = minf(float(letter_["gone"]) + delta * 3.2, 1.0)
		shown = 1.0 - float(letter_["gone"])
		spot = spot.lerp(_view.ship.position, 0.85)
		wide *= 1.0 + 0.5 * float(letter_["gone"])
	node.visible = shown > 0.01 and (letter_["state"] != 2 or p < float(letter_["at"]) + 0.08)
	if not node.visible:
		return
	node.position = spot
	node.scale = Vector3.ONE * wide * shown
	var face: Node3D = letter_["face"]
	face.global_basis = (camera.global_basis * Basis.from_euler(Vector3(0.12 * sin(now * 1.3), 0.35 * sin(now * 0.9), 0.16 * sin(now * 1.1)))).scaled(Vector3.ONE * wide * shown)


func _reach() -> float:
	return 0.95 if Settings.value("easy") else 0.55


## 다음 편지가 배 곁을 지나갈 자리를 화면에서 찾는다. place 는 길에서 비켜난 만큼을 3D 자리로 바꾸는 함수
func _aim_cue(p: float, camera: Camera3D, place: Callable, ship_at: Vector3) -> void:
	_cue_now = {}
	if _adrift or int(_session.state()["speed"]) != 1:
		return
	for letter_: Dictionary in _letters:
		if letter_["state"] != 0:
			continue
		var left := (float(letter_["at"]) - p) * _total
		var side: Vector2 = letter_["side"]
		var spot: Vector3 = place.call(side)
		if left > CUE_TIME or camera.is_position_behind(spot):
			return
		var at := camera.unproject_position(spot)
		# 고리는 실제로 잡히는 넓이보다 작게 그리고, 배가 고리에 닿으면 노랗게 바꾼다. 조금 벗어나도 잡혀서 억울하지 않다
		_cue_now = {
			"at": at, "wide": maxf(at.distance_to(camera.unproject_position(place.call(side + Vector2(_reach() * 0.56, 0)))), 30.0),
			"left": left / CUE_TIME, "ok": _off.distance_to(side) < _reach() * 0.7, "ship": camera.unproject_position(ship_at),
		}
		return


## 소인처럼 두 겹인 고리. 바깥 고리가 안쪽 고리에 닿는 때가 편지가 지나가는 때다. 배가 안에 들면 노랗게 바뀐다.
func _draw_cue() -> void:
	if _cue_now.is_empty() or not _paper.visible:
		return
	var at: Vector2 = _cue_now["at"]
	var wide: float = _cue_now["wide"]
	var ok: bool = _cue_now["ok"]
	var left: float = _cue_now["left"]
	var shown := 1.0 - smoothstep(0.86, 1.0, left)
	var ink := Color(Ui.STAR if ok else Ui.PAPER, shown)
	var back := Color(Ui.NIGHT, 0.55 * shown)
	if ok:
		_cue.draw_circle(at, wide, Color(Ui.STAR, 0.16 * shown))
	else:
		# 배에서 고리까지 점선
		var ship: Vector2 = _cue_now["ship"]
		var gap := at - ship
		var steps := int((gap.length() - wide - 34.0) / 24.0)
		for step: int in range(steps):
			var dot := ship + gap.normalized() * (40.0 + step * 24.0)
			_cue.draw_circle(dot, 6.5, back, true, -1.0, true)
			_cue.draw_circle(dot, 4.5, ink, true, -1.0, true)
	for ring: Array in [[wide, 7.0], [wide * (1.0 + 1.2 * left), 4.0]]:
		_cue.draw_arc(at, ring[0], 0.0, TAU, 72, back, float(ring[1]) + 5.0, true)
		_cue.draw_arc(at, ring[0], 0.0, TAU, 72, ink, ring[1], true)


func _catch() -> void:
	var fact: Array = _facts[mini(_caught, _facts.size() - 1)]
	_caught += 1
	_say(fact[0], fact[1])
	Sfx.play("letter" if _caught < _facts.size() else "good")
	_show_count()


## 열 배로 빨리 가기 ↔ 천천히 가기
func toggle_fast() -> void:
	if _adrift:
		ask()
		return
	var fast := int(_session.state()["speed"]) == 1
	_session.dispatch({"type": "SET_SPEED", "speed": 10 if fast else 1})
	_fast.text = Say.t("천천히 가기") if fast else Say.t("빨리 가기")


## 닿았을 때. 종이는 접고, 빛은 다음 화면 위에서 걷힌다.
func finish() -> void:
	_view.system.visible = true
	if _sail != null:
		_sail.queue_free()
	Ui.leave(_paper)
	_cue.queue_free()
	if _veil.color.a > 0.02:
		var veil := _veil
		var tween := veil.create_tween()
		tween.tween_property(veil, "color:a", 0.0, 0.7).set_ease(Tween.EASE_OUT)
		tween.tween_callback(veil.queue_free)
	else:
		_veil.queue_free()
