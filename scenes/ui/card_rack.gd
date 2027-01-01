extends SubViewportContainer
## 우체국에 서 있는 엽서 회전대. 세 층이 따로 돌고, 층마다 주머니 열둘에 엽서가 꽂힌다.
## 엽서는 몇 장이든 상관없다. 앞에 보이는 것만 그때그때 새로 꽂으므로 끝이 없는 층도 있다.
## 끌거나 튕기거나 휠을 굴리거나, 옆 엽서를 누르거나, 초점이 있을 때 화살표로 돌린다.
##
## 무엇을 꽂을지는 dealer 가 정한다: dealer.size_of(층) 장수, dealer.loops(층) 끝과 처음이 이어지는지,
## dealer.card(층, 번호) -> {name, small, picture, blank, marks}. 번호는 0부터 센다.

signal turned(tier: int, index: int)          ## 앞에 오는 엽서가 바뀌었다
signal stopped(tier: int, index: int)         ## 그 엽서 앞에 멈춰 섰다
signal chosen                                 ## 앞의 엽서를 집었다(눌렀거나 결정 단추)

const Say := preload("res://src/core/say.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Touch := preload("res://src/ui/touch.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Settings := preload("res://src/ui/settings.gd")
const Stamp := preload("res://scenes/ui/stamp.gd")

const TIERS := 3
const POCKETS := 12
const STEP := TAU / POCKETS
const DRESSING := 5000                ## 한 장면에서 엽서를 꽂는 데 쓰는 시간(백만분의 1초)
const SEEN := 4                      ## 앞의 엽서 양옆으로 꽂아 두는 장수
const CARD := Vector2(1.0, 1.25)
const RADIUS := 2.2
const RISE := 1.6                    ## 층과 층 사이
const CELL := Vector2(256, 320)      ## 엽서 한 장을 그리는 점의 수
const CELL_SMALL := Vector2(192, 240)
const FOV := 21.0
const TALL := 6.5                    ## 발판부터 꼭대기까지와 숨 쉴 틈
const WIDE := (RADIUS + CARD.x * 0.5) * 2.0 + 0.3
const STILL := 0.14                  ## 이만큼 가만히 있으면 멈춘 것으로 본다(초)
const FLING := 26.0                  ## 가장 빠를 때 1초에 지나가는 장수
const WALL := Color("#6f97b4")
const COUNTER := Color("#b98046")

var tier := 0

var _dealer: Object
var _at: Array = [0.0, 0.0, 0.0]          ## 층마다 앞에 와 있는 번호. 돌아가는 동안에는 소수다
var _aim: Array = [0.0, 0.0, 0.0]
var _speed: Array = [0.0, 0.0, 0.0]
var _free: Array = [false, false, false]  ## 튕겨서 저 혼자 도는 중
var _lift: Array = [1.0, 0.0, 0.0]        ## 고른 층의 앞 엽서가 앞으로 나온 정도
var _dressed: Array = []                  ## [층][주머니] 꽂힌 번호. 비었으면 -1
var _faces: Array = []                    ## [층][주머니] 엽서에 그릴 것
var _rings: Array = []
var _cards: Array = []                    ## [층][주머니] Node3D
var _camera: Camera3D
var _sheet: SubViewport
var _print: Control
var _cell := CELL
var _held := false
var _hold_tier := 0
var _hold_from := Vector2.ZERO
var _hold_last := Vector2.ZERO
var _hold_moved := false
var _hold_caught := false            ## 돌던 회전대를 눌러서 세웠다
var _quiet := 0.0
var _told := false
var _room := Rect2()
var _ticked := 0.0
var _calm := false


func setup(dealer: Object) -> SubViewportContainer:
	_dealer = dealer
	_calm = Settings.value("calm")
	stretch = true
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_cell = CELL_SMALL if Touch.on else CELL
	for _tier: int in range(TIERS):
		_dressed.append(range(POCKETS).map(func(_slot: int) -> int: return -1))
		_faces.append(range(POCKETS).map(func(_slot: int) -> Dictionary: return {}))
	_build_print()
	_build_stage()
	return self


func _ready() -> void:
	_camera.make_current()
	resized.connect(_aim_camera)
	_aim_camera()


## 엽서를 그려 두는 큰 종이 한 장. 층과 주머니마다 제 칸이 있다.
func _build_print() -> void:
	_sheet = SubViewport.new()
	_sheet.size = Vector2i(int(_cell.x) * POCKETS, int(_cell.y) * TIERS)
	_sheet.disable_3d = true
	_sheet.transparent_bg = false
	_sheet.render_target_update_mode = SubViewport.UPDATE_ONCE
	_print = Control.new()
	_print.size = Vector2(_sheet.size)
	_print.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_print.draw.connect(_draw_print)
	_sheet.add_child(_print)


func _build_stage() -> void:
	var port := SubViewport.new()
	port.own_world_3d = true
	port.msaa_3d = Viewport.MSAA_2X if Touch.on else Viewport.MSAA_4X
	port.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(port)
	var stage := Node3D.new()
	port.add_child(stage)
	stage.add_child(_sheet)                  # 이 상자의 자식으로 두면 상자가 크기를 화면에 맞춰 버린다
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = WALL.darkened(0.25)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#dfe9f5")
	environment.ambient_light_energy = 0.62
	environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var world := WorldEnvironment.new()
	world.environment = environment
	stage.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("#fff0d8")
	sun.light_energy = 0.95
	sun.shadow_enabled = not Touch.on and not Settings.value("light")
	sun.shadow_blur = 2.2
	sun.directional_shadow_max_distance = 40.0
	sun.rotation = Vector3(deg_to_rad(-34.0), deg_to_rad(-24.0), 0.0)
	stage.add_child(sun)
	_room_of(stage)
	var stand := Node3D.new()
	stage.add_child(stand)
	_pole_of(stand)
	for index: int in range(TIERS):
		_rings.append(_ring_of(stand, index))
	_camera = Camera3D.new()
	_camera.fov = FOV
	_camera.near = 1.0
	_camera.far = 80.0
	stage.add_child(_camera)


## 우체국의 벽과 나무 판매대
func _room_of(stage: Node3D) -> void:
	var wall := QuadMesh.new()
	wall.size = Vector2(60, 34)
	var far := _paint(WALL, 0.95)
	far.disable_receive_shadows = true       # 멀리 드리운 그림자는 톱니처럼 거칠다
	_part(stage, wall, far, Vector3(0, 4, -7.5))
	var rail := BoxMesh.new()
	rail.size = Vector3(60, 0.34, 0.3)
	var band := _paint(WALL.lightened(0.28), 0.9)
	band.disable_receive_shadows = true
	_part(stage, rail, band, Vector3(0, -1.35, -7.3))
	var counter := BoxMesh.new()
	counter.size = Vector3(60, 1.0, 14.0)
	_part(stage, counter, _paint(COUNTER, 0.7), Vector3(0, -3.45, 0.6))
	var lip := BoxMesh.new()
	lip.size = Vector3(60, 0.16, 0.12)
	_part(stage, lip, _paint(COUNTER.lightened(0.16), 0.6), Vector3(0, -2.98, 7.6))


func _pole_of(stand: Node3D) -> void:
	var wire := _paint(Color("#f2ead8"), 0.45)
	var blue := _paint(Ui.AIRBLUE_DEEP, 0.5)
	var foot := CylinderMesh.new()
	foot.top_radius = 1.25
	foot.bottom_radius = 1.42
	foot.height = 0.18
	_part(stand, foot, blue, Vector3(0, -2.86, 0))
	var pole := CylinderMesh.new()
	pole.top_radius = 0.09
	pole.bottom_radius = 0.09
	pole.height = 5.75
	_part(stand, pole, wire, Vector3(0, 0.0, 0))
	# 꼭대기에는 고리를 두른 작은 행성
	var ball := SphereMesh.new()
	ball.radius = 0.24
	ball.height = 0.48
	_part(stand, ball, _paint(Ui.STAR, 0.5), Vector3(0, 3.02, 0))
	var hoop := TorusMesh.new()
	hoop.inner_radius = 0.33
	hoop.outer_radius = 0.4
	hoop.rings = 40
	var ring := _part(stand, hoop, wire, Vector3(0, 3.02, 0))
	ring.scale.y = 0.4
	ring.rotation = Vector3(0.35, 0, 0.3)


func _ring_of(stand: Node3D, index: int) -> Node3D:
	var ring := Node3D.new()
	ring.position.y = RISE * (1 - index)
	stand.add_child(ring)
	var wire := _paint(Color("#f2ead8"), 0.45)
	var low := -CARD.y * 0.5 - 0.04
	var tray := CylinderMesh.new()
	tray.top_radius = RADIUS + 0.1
	tray.bottom_radius = RADIUS + 0.1
	tray.height = 0.05
	tray.radial_segments = 72
	_part(ring, tray, _paint(Ui.AIRBLUE, 0.55), Vector3(0, low, 0))
	for hoop_at: Array in [[RADIUS + 0.17, low + 0.07, 0.022], [RADIUS - 0.12, 0.34, 0.018]]:
		var hoop := TorusMesh.new()
		hoop.inner_radius = float(hoop_at[0]) - float(hoop_at[2])
		hoop.outer_radius = float(hoop_at[0]) + float(hoop_at[2])
		hoop.rings = 72
		hoop.ring_segments = 8
		_part(ring, hoop, wire, Vector3(0, hoop_at[1], 0))
	var post := CylinderMesh.new()
	post.top_radius = 0.02
	post.bottom_radius = 0.02
	post.height = 0.08
	post.radial_segments = 8
	var spoke := BoxMesh.new()
	spoke.size = Vector3(0.03, 0.03, RADIUS - 0.12)
	var cards: Array = []
	var paint := StandardMaterial3D.new()
	paint.albedo_texture = _sheet.get_texture()
	paint.roughness = 0.62
	paint.metallic_specular = 0.25
	var back := _paint(Color("#d9e6ee"), 0.9)
	for slot: int in range(POCKETS):
		var arm := Node3D.new()
		arm.rotation.y = STEP * slot
		ring.add_child(arm)
		var side := Node3D.new()
		side.rotation.y = STEP * 0.5
		arm.add_child(side)
		_part(side, post, wire, Vector3(0, low + 0.04, RADIUS + 0.17))
		if slot % 3 == 0:
			_part(side, spoke, wire, Vector3(0, 0.34, (RADIUS - 0.12) * 0.5))
		var card := Node3D.new()
		card.position = Vector3(0, 0, RADIUS)
		card.rotation.x = -0.05
		arm.add_child(card)
		var front := MeshInstance3D.new()
		front.mesh = _leaf(slot, index)
		front.material_override = paint
		card.add_child(front)
		var plain := QuadMesh.new()
		plain.size = CARD
		var behind := _part(card, plain, back, Vector3(0, 0, -0.012))
		behind.rotation.y = PI
		cards.append(card)
	_cards.append(cards)
	return ring


## 제 칸의 그림을 입는 엽서 앞면
func _leaf(slot: int, index: int) -> ArrayMesh:
	var half := CARD * 0.5
	var from := Vector2(float(slot) / POCKETS, float(index) / TIERS)
	var to := Vector2(float(slot + 1) / POCKETS, float(index + 1) / TIERS)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-half.x, half.y, 0), Vector3(half.x, half.y, 0), Vector3(half.x, -half.y, 0), Vector3(-half.x, -half.y, 0)])
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([from, Vector2(to.x, from.y), to, Vector2(from.x, to.y)])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _paint(color: Color, rough: float) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.roughness = rough
	paint.metallic_specular = 0.3
	return paint


static func _part(parent: Node3D, mesh: Mesh, paint: Material, at: Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = paint
	part.position = at
	parent.add_child(part)
	return part


# ── 자리 ──

## 회전대가 설 자리(이 화면의 점). 종이에 가리지 않는 곳을 알려 준다.
func stand_in(room: Rect2) -> void:
	room.size.x = maxf(room.size.x, 1.0)
	_room = room
	_aim_camera()


func _aim_camera() -> void:
	if _camera == null or size.y < 1.0:
		return
	var room := _room if _room.has_area() else Rect2(Vector2.ZERO, size)
	var unit := maxf(TALL / size.y, WIDE / maxf(room.size.x, 1.0))      # 화면 한 점의 길이
	var away := unit * size.y * 0.5 / tan(deg_to_rad(FOV) * 0.5)
	_camera.position = Vector3((size.x * 0.5 - room.get_center().x) * unit, 0.12 + away * 0.05, away)
	_camera.rotation = Vector3(-0.05, 0, 0)


## 카메라가 자리를 잡았는지. 그 전에는 화면의 자리를 잴 수 없다
func standing() -> bool:
	return _camera != null and _camera.is_inside_tree() and _camera.position.z > 1.0


## 층의 앞 엽서가 화면 어디에 있는지
func spot_of(index: int, slot_off: float = 0.0) -> Vector2:
	if not standing():
		return Vector2.ZERO
	var angle := slot_off * STEP
	return _camera.unproject_position(Vector3(sin(angle) * RADIUS, RISE * (1 - index), cos(angle) * RADIUS))


## 층의 왼쪽 끝이 화면 어디에 있는지
func edge_of(index: int) -> Vector2:
	if not standing():
		return Vector2.ZERO
	return _camera.unproject_position(Vector3(-RADIUS - 0.2, RISE * (1 - index), 0))


# ── 돌리기 ──

func index_of(which: int = -1) -> int:
	return _whole(tier if which < 0 else which, roundi(_at[tier if which < 0 else which]))


## 실제 번호. 이어지는 층에서는 한 바퀴를 넘은 것을 처음부터 다시 센다
func _whole(which: int, index: int) -> int:
	return posmod(index, maxi(_dealer.size_of(which), 1)) if _dealer.loops(which) else index


## 그 엽서까지 돌린다. 멀면 조금 앞에서부터 돌아 나온다.
func turn_to(which: int, index: int, spin: bool = true) -> void:
	var goal := float(clampi(index, 0, maxi(_dealer.size_of(which) - 1, 0)))
	if _dealer.loops(which):
		var count := float(maxi(_dealer.size_of(which), 1))
		goal = _at[which] + fposmod(goal - fposmod(_at[which], count) + count * 0.5, count) - count * 0.5
		goal = roundf(goal)
	if _calm or not spin or not is_inside_tree():
		_at[which] = goal
	elif absf(goal - _at[which]) > 16.0:
		_at[which] = goal - signf(goal - _at[which]) * 16.0
	_aim[which] = goal
	_free[which] = false
	_speed[which] = 0.0
	_pick(which)
	_stir()


func step(by: int) -> void:
	_free[tier] = false
	_aim[tier] = _bound(tier, roundf(_aim[tier]) + by)
	if _calm:
		_at[tier] = _aim[tier]
	_stir()


func _pick(which: int) -> void:
	if tier != which:
		tier = which
		turned.emit(tier, index_of())


func pick_tier(which: int) -> void:
	if which < 0 or which >= TIERS or which == tier:
		return
	Sfx.play("tock", 0.5)
	_pick(which)
	_stir()


func _bound(which: int, at: float) -> float:
	return at if _dealer.loops(which) else clampf(at, 0.0, float(maxi(_dealer.size_of(which) - 1, 0)))


func _stir() -> void:
	_quiet = 0.0
	_told = false


## 꽂힌 것을 모두 새로 그린다(차례가 바뀌었거나 소인이 찍혔을 때)
func deal_again(which: int = -1) -> void:
	for index: int in range(TIERS):
		if which < 0 or which == index:
			for slot: int in range(POCKETS):
				_dressed[index][slot] = -1


## 앞에 온 엽서의 그림(아직 꽂기 전이면 null)
func front_picture() -> Texture2D:
	var slot := posmod(roundi(_at[tier]), POCKETS)
	return _faces[tier][slot].get("picture") if _dressed[tier][slot] == index_of() else null


func moving() -> bool:
	return _held or range(TIERS).any(func(index: int) -> bool: return _free[index] or absf(_aim[index] - _at[index]) > 0.004)


func _process(delta: float) -> void:
	var fresh := false
	var until := Time.get_ticks_usec() + DRESSING
	for index: int in range(TIERS):
		var before := roundi(_at[index])
		if _held and _hold_tier == index:
			_speed[index] *= exp(-9.0 * delta)              # 붙들고 가만히 있다 놓으면 튕기지 않는다
		elif _free[index]:
			_at[index] += _speed[index] * delta
			_speed[index] *= exp(-1.7 * delta)
			var inside := _bound(index, _at[index])
			if absf(_speed[index]) < 1.4 or inside != _at[index]:
				_free[index] = false
				_aim[index] = _bound(index, roundf(_at[index] + _speed[index] * 0.3))
		else:
			_at[index] = lerpf(_at[index], _aim[index], 1.0 - exp(-8.0 * delta))
			if absf(_at[index] - _aim[index]) < 0.004:
				_at[index] = _aim[index]
		_lift[index] = move_toward(_lift[index], 1.0 if index == tier else 0.0, delta * 5.0) if not _calm else (1.0 if index == tier else 0.0)
		var now := roundi(_at[index])
		if now != before and index == tier:
			if _ticked <= 0.0:
				Sfx.play("tick", 0.32, 0.92 + 0.16 * absf(sin(float(now) * 1.7)))
				_ticked = 0.055
			turned.emit(tier, _whole(index, now))
		_pose(index)
		fresh = _dress(index, until) or fresh
	_ticked -= delta
	if fresh:
		_print.queue_redraw()
		_sheet.render_target_update_mode = SubViewport.UPDATE_ONCE
	_quiet = 0.0 if moving() else _quiet + delta
	if not _told and _quiet >= (0.0 if _calm else STILL):
		_told = true
		stopped.emit(tier, index_of())


func _pose(index: int) -> void:
	var at: float = _at[index]
	(_rings[index] as Node3D).rotation.y = -fposmod(at, POCKETS) * STEP
	for slot: int in range(POCKETS):
		var off := _off(at, slot)
		var card: Node3D = _cards[index][slot]
		card.visible = _dressed[index][slot] != -2
		var near := clampf(1.0 - absf(off), 0.0, 1.0)
		near = near * near * (3.0 - 2.0 * near) * float(_lift[index])
		card.position.z = RADIUS + near * 0.5
		card.position.y = near * 0.05
		card.scale = Vector3.ONE * (1.0 + near * 0.1)


## 주머니가 앞에서 몇 칸 떨어져 있는지(-6 에서 6)
static func _off(at: float, slot: int) -> float:
	return fposmod(float(slot) - fposmod(at, POCKETS) + POCKETS * 0.5, POCKETS) - POCKETS * 0.5


## 앞에 보이는 주머니에 제 엽서를 꽂는다. 한 번에 몇 장씩, 앞에 가까운 것부터. 새로 꽂은 것이 있으면 참
## until: 이때가 지나면 맨 앞의 한 장만 꽂고 나머지는 다음 장면으로 미룬다
func _dress(index: int, until: int) -> bool:
	var middle := roundi(_at[index])
	var left := 3 if Touch.on else 6
	var fresh := false
	var count: int = _dealer.size_of(index)
	for ring: int in range(SEEN + 1):
		for sign_: int in ([0] if ring == 0 else [-1, 1]):
			var number := middle + ring * sign_
			var slot := posmod(number, POCKETS)
			var missing: bool = count == 0 or (not _dealer.loops(index) and (number < 0 or number >= count))
			var wanted := -2 if missing else _whole(index, number)
			if _dressed[index][slot] == wanted:
				continue
			if left <= 0 or (ring > 0 and Time.get_ticks_usec() > until):
				return fresh
			left -= 1
			_dressed[index][slot] = wanted
			_faces[index][slot] = {} if missing else _dealer.card(index, wanted)
			fresh = true
	return fresh


# ── 엽서 그리기 ──

func _draw_print() -> void:
	_print.draw_rect(Rect2(Vector2.ZERO, _print.size), Ui.STAMP_PAPER)
	for index: int in range(TIERS):
		for slot: int in range(POCKETS):
			var face: Dictionary = _faces[index][slot]
			if not face.is_empty():
				draw_card(_print, Rect2(Vector2(slot, index) * _cell, _cell), face)


## 엽서 앞면: 흰 테두리 안의 네모난 그림과 이름 한두 줄
static func draw_card(on: Control, area: Rect2, face: Dictionary) -> void:
	var unit := area.size.x / 100.0
	var blank: bool = face.get("blank", false)
	on.draw_rect(area, Ui.PAPER_SHADE if blank else Ui.STAMP_PAPER)
	var art := Rect2(area.position + Vector2(6, 6) * unit, Vector2(88, 88) * unit)
	var picture: Texture2D = face.get("picture")
	if picture != null:
		var real := picture.get_size()
		var short := minf(real.x, real.y)
		on.draw_texture_rect_region(picture, art, Rect2((real - Vector2.ONE * short) * 0.5, Vector2.ONE * short), Color(1, 1, 1, 0.8) if blank else Color.WHITE)
	else:
		on.draw_rect(art, Ui.PAPER)
	if blank:
		# 아직 인쇄하지 않은 엽서라 그림의 테두리가 점선이다
		for side: int in range(4):
			var from: Vector2 = [art.position, Vector2(art.end.x, art.position.y), art.end, Vector2(art.position.x, art.end.y)][side]
			var to: Vector2 = [Vector2(art.end.x, art.position.y), art.end, Vector2(art.position.x, art.end.y), art.position][side]
			on.draw_dashed_line(from, to, Ui.INK_SOFT, 1.4 * unit, 4.0 * unit)
	var name_: String = face.get("name", "")
	var small: String = face.get("small", "")
	var font := Ui.font("title")
	var wide := 88.0 * unit
	var high := Ui.fitted(name_, "title", int(13.0 * unit), wide)
	if high < 9.0 * unit:
		high = maxi(high, int(9.0 * unit))
	var foot := art.end.y + (10.5 if small.is_empty() else 1.5) * unit + font.get_ascent(high)
	on.draw_string(font, Vector2(art.position.x, foot), name_, HORIZONTAL_ALIGNMENT_LEFT, wide, high, Ui.INK)
	if not small.is_empty():
		var plain := Ui.font("text")
		var low := Ui.fitted(small, "text", int(9.0 * unit), wide)
		on.draw_string(plain, Vector2(art.position.x, area.end.y - 5.0 * unit), small, HORIZONTAL_ALIGNMENT_LEFT, wide, low, Ui.INK_SOFT)
	if "been" in face.get("marks", []):
		postmark(on, art.position + Vector2(68, 20) * unit, 15.0 * unit)
	if "goal" in face.get("marks", []):
		pin(on, area.position + Vector2(50, 7) * unit, unit)


## 다녀온 곳에 찍힌 소인
static func postmark(on: Control, at: Vector2, radius: float, ink: Color = Color(Ui.POSTBOX, 0.92)) -> void:
	on.draw_arc(at, radius, 0, TAU, 48, ink, radius * 0.1, true)
	on.draw_arc(at, radius * 0.66, 0, TAU, 40, ink, radius * 0.05, true)
	on.draw_colored_polygon(Stamp.star_points(at, radius * 0.4), ink)
	for line: int in range(3):
		var wave := PackedVector2Array()
		for index: int in range(17):
			var t := index / 16.0
			wave.append(at + Vector2(-radius * (1.05 + 1.5 * t), (line - 1) * radius * 0.42 + sin(t * TAU * 1.4) * radius * 0.1))
		on.draw_polyline(wave, ink, radius * 0.08, true)


## 목표로 꽂은 엽서의 압정
static func pin(on: Control, at: Vector2, unit: float) -> void:
	on.draw_circle(at + Vector2(1.2, 2.0) * unit, 6.0 * unit, Color(Ui.INK, 0.3), true, -1.0, true)
	on.draw_circle(at, 6.0 * unit, Ui.STAR_DEEP, true, -1.0, true)
	on.draw_circle(at + Vector2(-0.6, -0.8) * unit, 4.8 * unit, Ui.STAR, true, -1.0, true)


# ── 손 ──

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		_press(event)
	elif event is InputEventMouseMotion and _held:
		_drag(event)
	elif Ui.nudged(event, "ui_left"):
		step(-1)
	elif Ui.nudged(event, "ui_right"):
		step(1)
	elif Ui.nudged(event, "ui_up"):
		if tier == 0:
			return
		pick_tier(tier - 1)
	elif Ui.nudged(event, "ui_down"):
		if tier == TIERS - 1:
			return
		pick_tier(tier + 1)
	elif event.is_action_pressed("ui_accept"):
		chosen.emit()
	else:
		return
	accept_event()


func _press(event: InputEventMouseButton) -> void:
	if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and event.pressed:
		_pick(_tier_at(event.position))
		step(-1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
	elif event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		grab_focus(true)
		_held = true
		_hold_moved = false
		_hold_tier = _tier_at(event.position)
		_hold_from = event.position
		_hold_last = event.position
		_speed[_hold_tier] = 0.0
		_hold_caught = _free[_hold_tier]
		_free[_hold_tier] = false
		if _hold_caught:                                        # 돌던 것을 붙잡았다. 앞에 온 엽서에서 멈춘다
			_aim[_hold_tier] = _bound(_hold_tier, roundf(_at[_hold_tier]))
	elif event.button_index == MOUSE_BUTTON_LEFT and _held:
		_held = false
		_stir()
		if not _hold_moved:
			if not _hold_caught:
				_tap(event.position)
			return
		_speed[_hold_tier] = clampf(_speed[_hold_tier], -FLING, FLING)
		_free[_hold_tier] = not _calm
		if _calm:
			_aim[_hold_tier] = _bound(_hold_tier, roundf(_at[_hold_tier]))


func _drag(event: InputEventMouseMotion) -> void:
	if not _hold_moved and event.position.distance_to(_hold_from) < (Touch.mm(2.0) if Touch.on else 6.0):
		return
	if not _hold_moved:
		_hold_moved = true
		_pick(_hold_tier)
	var pitch := absf(spot_of(_hold_tier, 1.0).x - spot_of(_hold_tier).x)
	var by := -(event.position.x - _hold_last.x) / maxf(pitch, 1.0)
	_hold_last = event.position
	var wanted: float = _at[_hold_tier] + by
	if _bound(_hold_tier, wanted) != wanted:
		wanted = _at[_hold_tier] + by * 0.25                    # 첫 장 앞이나 마지막 장 뒤로는 뻑뻑하다
	_at[_hold_tier] = wanted
	_aim[_hold_tier] = wanted
	var passed := maxf(get_process_delta_time(), 0.004)
	_speed[_hold_tier] = lerpf(_speed[_hold_tier], by / passed, 0.35)
	_stir()


## 옆 엽서를 누르면 그 엽서로, 앞 엽서를 누르면 집는다.
func _tap(dot: Vector2) -> void:
	var which := _hold_tier
	var best := 0
	var least := INF
	for off: int in range(-2, 3):
		var gap := absf(spot_of(which, off).x - dot.x)
		if gap < least:
			least = gap
			best = off
	if least > absf(spot_of(which, 1.0).x - spot_of(which).x) * 0.75:
		pick_tier(which)
		return
	var before := tier
	_pick(which)
	if best == 0 and before == which:
		chosen.emit()
	elif best == 0:
		_stir()
	else:
		step(best)


func _tier_at(dot: Vector2) -> int:
	var best := 0
	for index: int in range(TIERS):
		if absf(spot_of(index).y - dot.y) < absf(spot_of(best).y - dot.y):
			best = index
	return best
