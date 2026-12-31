extends Control
## 공작대 위. 고르는 대로 바뀌는 물건을 눈앞에 두고, 빈 곳을 끌면 돌려 본다.
## 조각을 쌓을 때(pieces)는 조각 하나하나를 짚어 끌 수 있다. 끌면 밑에 있는 조각 위에 저절로 올라앉는다.

signal picked(index: int)            ## 조각을 짚었다. 빈 곳이면 -1
signal dragged(index: int, x: int, y: int, z: int)
signal grabbed                       ## 끌기 시작했다(되돌리기에 남길 때)

const Goods := preload("res://src/content/goods.gd")
const Maker := preload("res://scenes/inside/goods_maker.gd")
const Thumbs := preload("res://scenes/inside/thumbs.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Settings := preload("res://src/ui/settings.gd")
const STEP := Goods.STEP

const FOV := 26.0
const SLIP := 8.0                    ## 이만큼 움직여야 끌기로 본다

var design: Dictionary = {}
var chosen := -1                     ## 고른 조각

var _port: SubViewport
var _camera: Camera3D
var _shown: Node3D                   ## 가구 한 벌
var _bits: Array = []                ## 조각들의 모형
var _keys: Array = []
var _table: MeshInstance3D
var _wall: MeshInstance3D
var _plot: MeshInstance3D
var _glow := StandardMaterial3D.new()
var _yaw := -0.55
var _pitch := 0.36
var _eye := Vector3(0, 1, 0)
var _far := 8.0
var _aim := Vector3(0, 1, 0)
var _reach := 8.0
var _press := Vector2.INF
var _last := Vector2.ZERO
var _hold := -1                      ## 끌고 있는 조각
var _slid := false
var _shift := Vector2.ZERO           ## 짚은 자리와 조각 밑면 가운데 사이(화면 점)
var _stays := false                  ## 떠 있던 조각은 높이를 그대로 둔다
var _fresh := true


func setup(room: Vector2) -> Control:
	custom_minimum_size = room
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	var back := Panel.new()
	Ui.full(back)
	back.add_theme_stylebox_override("panel", Ui.box(Ui.PAPER_SHADE, 0, 0, 6))
	add_child(back)
	_port = SubViewport.new()
	_port.own_world_3d = true
	_port.transparent_bg = true
	_port.msaa_3d = Viewport.MSAA_4X
	_port.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_port.gui_disable_input = true
	add_child(_port)
	Thumbs.light(_port)
	_camera = Camera3D.new()
	_camera.fov = FOV
	_camera.near = 0.3
	_port.add_child(_camera)
	var picture := TextureRect.new()
	Ui.full(picture)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_SCALE
	picture.texture = _port.get_texture()
	add_child(picture)
	_table = _solid(_disc(2.6, 0.16), Ui.WOOD, Vector3(0, -0.085, 0))
	_wall = _solid(_slab(Vector3(6.4, 5.0, 0.12)), Color("#f3ead6"), Vector3(0, 0, -0.065))
	_plot = MeshInstance3D.new()
	_plot.mesh = _grid()
	_plot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_port.add_child(_plot)
	_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glow.albedo_color = Color(Ui.STAR, 0.35)
	resized.connect(_fit)
	_fit()
	return self


func _ready() -> void:
	_camera.make_current()
	_fit()


func _fit() -> void:
	var sharp := minf(get_tree().root.size.y / get_viewport_rect().size.y, 2.0) if is_inside_tree() else 1.0
	_port.size = Vector2i((custom_minimum_size.max(size) * maxf(sharp, 1.0)).max(Vector2(64, 64)))


func _solid(mesh: Mesh, color: Color, spot: Vector3) -> MeshInstance3D:
	var made := StandardMaterial3D.new()
	made.albedo_color = color
	made.roughness = 0.7
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = made
	node.position = spot
	_port.add_child(node)
	return node


static func _disc(r: float, high: float) -> CylinderMesh:
	var made := CylinderMesh.new()
	made.top_radius = r
	made.bottom_radius = r * 0.97
	made.height = high
	made.radial_segments = 56
	return made


static func _slab(size_: Vector3) -> BoxMesh:
	var made := BoxMesh.new()
	made.size = size_
	return made


## 조각을 놓는 모눈
static func _grid() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_LINES)
	var half := (Goods.PLOT + 0.5) * STEP
	for index: int in range(Goods.PLOT * 2 + 2):
		var at := (index - Goods.PLOT - 0.5) * STEP
		tool.set_color(Color(Ui.INK, 0.30 if index % 5 == 0 else 0.13))
		for pair: Array in [[Vector3(at, 0, -half), Vector3(at, 0, half)], [Vector3(-half, 0, at), Vector3(half, 0, at)]]:
			tool.add_vertex(pair[0])
			tool.add_vertex(pair[1])
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.vertex_color_use_as_albedo = true
	ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tool.set_material(ink)
	return tool.commit()


# ── 보이기 ──

func pieces() -> bool:
	return design.get("kind") == Goods.OWN


func on_wall() -> bool:
	return Goods.place_of(design) == "wall"


## 도안이 바뀌었다
func show_design(next: Dictionary, index: int = -1) -> void:
	var before: String = str(design.get("kind", ""))
	design = next
	chosen = index
	if pieces():
		_lay_bits()
	else:
		_clear_bits()
		if _shown != null:
			_shown.queue_free()
			_port.remove_child(_shown)
		_shown = Maker.node(design)
		if design["kind"] == "window":
			var sky := StandardMaterial3D.new()
			sky.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			sky.albedo_color = Color("#bfe0f2")
			(_shown.get_node("pane") as MeshInstance3D).material_override = sky
		_port.add_child(_shown)
	var place := Goods.place_of(design)
	_table.visible = place in ["floor", "rug"] and not pieces()
	_wall.visible = place == "wall"
	_plot.visible = pieces()
	_plot.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 1.75, 0.01)) if place == "wall" else Transform3D(Basis.IDENTITY, Vector3(0, 0.01, 0))
	_wall.position.y = 1.75 if pieces() else 0.0
	if place == "hang":
		_shown.position.y = 0.0
	var middle := Vector3.ZERO
	if pieces():
		var frame := Goods.bounds(design["bits"])
		middle = Vector3(0, 1.75, 0) if place == "wall" else Vector3(0, clampf(frame.end.y * 0.5, 0.45, 1.7), 0)
		_reach = 10.4 if place == "wall" else clampf(frame.end.y * 2.3 + 3.0, 7.0, 12.0)
	else:
		var room := Goods.room_of(design)
		match place:
			"floor", "rug": middle = Vector3(0, room.z * 0.5, 0)
			"hang": middle = Vector3(0, -room.z * 0.5, 0)
		var wide := Vector2(maxf(room.x, room.y), room.y).length() if place != "wall" else room.x
		_reach = clampf(maxf(wide * size_ratio(), room.z) * 0.5 / tan(deg_to_rad(FOV * 0.5)) * 1.32 + room.y * 0.5, 3.0 if Goods.is_small(design) else 4.6, 16.0)
		_table.scale = Vector3.ONE * clampf(wide * 0.5 / 2.1, 0.55, 1.5)
		_table.scale.y = 1.0
	_aim = middle
	if before != str(design["kind"]):
		_yaw = -0.35 if place == "wall" else -0.55
		_pitch = 0.08 if place == "wall" else (-0.12 if place == "hang" else (0.75 if place == "rug" else 0.36))
		_fresh = true


## 폭이 좁은 무대에서는 넓은 물건을 더 멀리서 본다
func size_ratio() -> float:
	return custom_minimum_size.y / maxf(custom_minimum_size.x, 1.0)


func _clear_bits() -> void:
	for node: MeshInstance3D in _bits:
		node.queue_free()
		_port.remove_child(node)
	_bits.clear()
	_keys.clear()


func _lay_bits() -> void:
	if _shown != null:
		_shown.queue_free()
		_port.remove_child(_shown)
		_shown = null
	var bits: Array = design["bits"]
	while _bits.size() > bits.size():
		_bits[-1].queue_free()
		_port.remove_child(_bits.pop_back())
		_keys.pop_back()
	for index: int in range(bits.size()):
		var bit: Array = bits[index]
		var bare: Array = [bit[0], 0, 0, 0, bit[4], bit[5], bit[6], bit[7], bit[8]]
		var key := str(bare)
		if index >= _bits.size():
			var node := MeshInstance3D.new()
			_port.add_child(node)
			_bits.append(node)
			_keys.append("")
		if _keys[index] != key:
			_bits[index].mesh = Maker.mesh({"kind": Goods.OWN, "size": 1, "parts": [1], "skins": [], "bits": [bare]})
			_keys[index] = key
		_bits[index].position = Vector3(bit[1], bit[2], bit[3]) * STEP
		_bits[index].material_overlay = _glow if index == chosen else null


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var ease := 1.0 if _fresh or Settings.value("calm") else 1.0 - exp(-9.0 * delta)
	_fresh = false
	_eye = _eye.lerp(_aim, ease)
	_far = lerpf(_far, _reach, ease)
	var way := Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, -_pitch)
	_camera.transform = Transform3D(way, _eye + way.z * _far)


# ── 손 ──

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_press = event.position
			_last = event.position
			_slid = false
			_hold = _hit(event.position) if pieces() else -1
			if _hold >= 0:
				var bit: Array = design["bits"][_hold]
				_shift = _camera.unproject_position(Vector3(bit[1], bit[2], bit[3]) * STEP) / _times() - event.position
				_stays = not on_wall() and bit[2] != rest(design["bits"], _hold, bit[1], bit[3])
		else:
			if _press != Vector2.INF and not _slid:
				picked.emit(_hold)
			_press = Vector2.INF
			_hold = -1
		accept_event()
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		accept_event()
	elif event is InputEventMouseMotion and _press != Vector2.INF:
		if not _slid and event.position.distance_to(_press) < SLIP:
			return
		if not _slid:
			_slid = true
			if _hold >= 0:
				grabbed.emit()
				picked.emit(_hold)
		if _hold >= 0:
			_carry(event.position + _shift)
		else:
			var by: Vector2 = event.position - _last
			_yaw = wrapf(_yaw - by.x * 0.010, -PI, PI) if not on_wall() else clampf(_yaw - by.x * 0.008, -1.1, 1.1)
			_pitch = clampf(_pitch + by.y * 0.008, -0.5 if Goods.place_of(design) == "hang" else -0.05, 1.35)
		_last = event.position
		accept_event()


## 화면 점을 그림의 점으로 바꾸는 곱
func _times() -> Vector2:
	return Vector2(_port.size) / size


func _ray(at: Vector2) -> Array:
	var dot := at * _times()
	return [_camera.project_ray_origin(dot), _camera.project_ray_normal(dot)]


func _hit(at: Vector2) -> int:
	var line := _ray(at)
	var best := -1
	var near := INF
	for index: int in range(_bits.size()):
		var box := Goods.bit_box(design["bits"][index]).grow(0.04)
		var spot: Variant = box.intersects_segment(line[0], line[0] + line[1] * 60.0)
		if spot != null and (spot as Vector3).distance_to(line[0]) < near:
			near = (spot as Vector3).distance_to(line[0])
			best = index
	return best


func _carry(at: Vector2) -> void:
	var bit: Array = design["bits"][_hold]
	var line := _ray(at)
	var flat := Plane(Vector3.BACK, bit[3] * STEP) if on_wall() else Plane(Vector3.UP, bit[2] * STEP)
	var spot: Variant = flat.intersects_ray(line[0], line[1])
	if spot == null:
		return
	var x := clampi(roundi(spot.x / STEP), -Goods.PLOT, Goods.PLOT)
	if on_wall():
		var y := clampi(roundi(spot.y / STEP), 0, Goods.PLOT_HIGH)
		if [x, y] != [bit[1], bit[2]]:
			dragged.emit(_hold, x, y, bit[3])
		return
	var z := clampi(roundi(spot.z / STEP), -Goods.PLOT, Goods.PLOT)
	if [x, z] != [bit[1], bit[3]]:
		dragged.emit(_hold, x, bit[2] if _stays else rest(design["bits"], _hold, x, z), z)


## 그 자리에 두면 밑에 있는 조각 위에 올라앉는 높이(칸)
static func rest(bits: Array, index: int, x: int, z: int) -> int:
	var trial: Array = bits[index].duplicate()
	trial[1] = x
	trial[3] = z
	var mine := Goods.bit_box(trial)
	var top := 0.0
	for other: int in range(bits.size()):
		if other == index:
			continue
		var box := Goods.bit_box(bits[other])
		if minf(mine.end.x, box.end.x) - maxf(mine.position.x, box.position.x) > 0.05 and minf(mine.end.z, box.end.z) - maxf(mine.position.z, box.position.z) > 0.05:
			top = maxf(top, box.end.y)
	return mini(ceili(top / STEP - 0.01), Goods.PLOT_HIGH)


## 지금 보는 쪽(각)
func look_turn() -> float:
	return _yaw
