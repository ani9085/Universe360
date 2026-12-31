extends Control
## 3D 자리 위에 뜨는 작은 이름표. 화면 밖이면 가장자리에 붙고, 그림 대신 걸어갈 쪽을 가리키는 화살표를 단다(위가 앞, 아래가 뒤).

const Ui := preload("res://src/ui/ui_kit.gd")
const Icons := preload("res://src/ui/icons.gd")
const Touch := preload("res://src/ui/touch.gd")
const PlanetMap := preload("res://scenes/surface/planet_projection.gd")
const EDGE := Vector2(120, 110)
const FLOOR := 190.0             ## 아래쪽 가장자리. "F 말 걸기" 쪽지를 가리지 않게 더 띄운다

const ARROW := 26.0              ## 걸어갈 쪽을 가리키는 화살표
const GAP := 10.0                ## 덮은 것에서 떨어지는 만큼

var ratio := Vector2.ONE        ## 따로 그린 그림 위에 띄울 때, 그 그림의 점과 화면의 점의 비(집 안)
var _tags: Dictionary = {}


func _init() -> void:
	Ui.full(self)


## pins: [{key, at(Vector3), words, icon, ink, edge(bool), up(Vector3 행성 위쪽; 뒤편이면 감춘다)}]
## 먼저 목적지를 적고, 일반 이름표는 종이나 다른 이름표에 가리지 않는 동안만 받는다.
func show_pins(pins: Array, camera: Camera3D, covers: Array = []) -> void:
	var alive := {}
	var area := size
	var busy := covers.duplicate()
	var guides: Array = []
	var others: Array = []
	for pin: Dictionary in pins:
		if pin.get("edge", false) or pin.get("filled", false):
			guides.append(pin)
		else:
			others.append(pin)
	for pin: Dictionary in guides + others:
		var at: Vector3 = pin["at"]
		var behind := camera.is_position_behind(at)
		var screen := camera.unproject_position(at) * ratio
		var hidden := false
		if pin.has("up") and not pin.get("edge", false):
			hidden = not PlanetMap.in_sight(camera.global_position, at)
		var outside := behind or not Rect2(Vector2.ZERO, area).grow(-30.0).has_point(screen)
		if hidden or (outside and not pin.get("edge", false)):
			continue
		var tag := _tag(pin)
		alive[pin["key"]] = true
		_point(tag, pin, camera, outside)
		var own := tag.get_combined_minimum_size()
		tag.size = own
		if outside:
			var middle := area * 0.5
			var way := (screen - middle).normalized()
			if behind:
				way = -way
			if way.length() < 0.5:
				way = Vector2.DOWN
			var limit := middle - EDGE
			if way.y > 0.0:
				limit.y = middle.y - FLOOR
			var stretch := minf(limit.x / maxf(absf(way.x), 0.001), limit.y / maxf(absf(way.y), 0.001))
			tag.position = middle + way * stretch - own * 0.5
		else:
			tag.position = screen - Vector2(own.x * 0.5, own.y)
		# 가장자리의 이름표가 잘리지 않게, 카메라 구멍이 있는 쪽은 그만큼 더 안으로 들인다
		var rim := 14.0 + Touch.side
		tag.position.x = clampf(tag.position.x, rim, maxf(area.x - own.x - rim, rim))
		tag.position.y = maxf(tag.position.y, 14.0)
		var box := Rect2(tag.position, own)
		if pin.get("edge", false) or pin.get("filled", false):
			tag.position = clear_of(box, busy, area.y, area.x, rim)
			tag.visible = true
		elif pin.get("slide", false):          # 문처럼 자리를 옮기지 않는 것의 이름표는, 앞을 지나는 이웃의 이름표를 조금 비켜서라도 보인다
			tag.position = clear_of(box, busy, area.y, area.x, rim)
			tag.visible = tag.position.distance_to(box.position) < own.y * 2.6
		else:
			tag.visible = not _covered(box, busy)
		if tag.visible:
			busy.append(Rect2(tag.position, own))
	for key: String in _tags.keys():
		if not alive.has(key):
			_tags[key].queue_free()
			_tags.erase(key)


## 보이지 않는 곳이면 화살표로 바꾼다. 땅 위의 것은 화면의 자리가 아니라 땅을 따라 걸어갈 쪽을 가리킨다.
## 행성 너머에 있는 것은 화면 안에 들어와도 땅에 가려 있으므로 화살표를 단다
func _point(tag: PanelContainer, pin: Dictionary, camera: Camera3D, outside: bool) -> void:
	var away: bool = pin.has("up") and pin.get("edge", false) and (outside or not PlanetMap.in_sight(camera.global_position, pin["at"]))
	var turn: Control = tag.get_meta("turn")
	turn.visible = away
	if tag.has_meta("picture"):
		(tag.get_meta("picture") as Control).visible = not away
	if away:
		(turn.get_child(0) as Control).rotation = heading(camera.global_transform, pin["at"])


## 보는 쪽에서 at 까지 땅을 따라 돌아야 할 각도. 0 이 앞, 오른쪽이 +
static func heading(eye: Transform3D, at: Vector3) -> float:
	var up := eye.origin.normalized()
	var ahead := (-eye.basis.z).slide(up)
	if ahead.length() < 0.01:
		ahead = eye.basis.y.slide(up)
	var way := at.slide(up)
	if way.length() < 0.01:
		return 0.0
	return -ahead.normalized().signed_angle_to(way.normalized(), up)


static func _covered(box: Rect2, covers: Array) -> bool:
	for cover: Rect2 in covers:
		if box.grow(GAP).intersects(cover):
			return true
	return false


## 양쪽으로 비켜 볼 수 있으면 가리킬 곳에서 덜 멀어지는 쪽으로 붙인다.
static func clear_of(tag: Rect2, covers: Array, tall: float, wide: float = 0.0, rim: float = 14.0) -> Vector2:
	var spot := _vertical(tag, covers, tall)
	if wide <= 0.0 or _inside(spot, tag.size, tall):
		return spot
	# 로켓이나 여러 장의 종이가 같은 줄을 다 덮으면 가까운 빈 줄도 살핀다.
	var best := INF
	for cover: Rect2 in covers:
		for x: float in [cover.position.x - tag.size.x - GAP, cover.end.x + GAP]:
			if x < rim or x + tag.size.x > wide - rim:
				continue
			var side := _vertical(Rect2(Vector2(x, tag.position.y), tag.size), covers, tall)
			var away := side.distance_squared_to(tag.position)
			if _inside(side, tag.size, tall) and away < best:
				best = away
				spot = side
	spot.y = clampf(spot.y, 14.0, maxf(14.0, tall - tag.size.y - 14.0))
	return spot


static func _inside(at: Vector2, own: Vector2, tall: float) -> bool:
	return at.y >= 14.0 and at.y + own.y <= tall - 14.0


static func _vertical(tag: Rect2, covers: Array, tall: float) -> Vector2:
	var down := tag.get_center().y < tall * 0.5
	var first := _slide(tag, covers, down)
	if first == tag.position:
		return first
	var other := _slide(tag, covers, not down)
	var edge := tall - tag.size.y - 14.0
	var nearer := absf(other.y - tag.position.y) < absf(first.y - tag.position.y)
	if other.y >= 14.0 and other.y <= edge and (nearer or first.y < 14.0 or first.y > edge):
		return other
	return first


static func _slide(tag: Rect2, covers: Array, down: bool) -> Vector2:
	for turn: int in range(covers.size()):
		var moved := false
		for cover: Rect2 in covers:
			if cover.grow(GAP - 1.0).intersects(tag):
				tag.position.y = cover.end.y + GAP if down else cover.position.y - tag.size.y - GAP
				moved = true
		if not moved:
			break
	return tag.position


## 이 점에 놓인 이름표. 없으면 빈 글
func key_at(point: Vector2) -> String:
	for key: String in _tags:
		var tag: Control = _tags[key]
		if tag.visible and tag.get_global_rect().grow(6.0).has_point(point):
			return key
	return ""


func _tag(pin: Dictionary) -> PanelContainer:
	var key: String = pin["key"]
	if _tags.has(key):
		var old: PanelContainer = _tags[key]
		var label: Label = old.get_meta("label")
		if label.text != pin["words"]:
			label.text = pin["words"]
		return old
	var tag := PanelContainer.new()
	var ink: Color = pin.get("ink", Ui.INK)
	var filled: bool = pin.get("filled", false)
	tag.add_theme_stylebox_override("panel", Ui.box(ink if filled else Color(Ui.PAPER, 0.94), 10, 3))
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var line := Ui.row(7)
	if pin.has("icon"):
		var picture := Ui.icon(pin["icon"], 22, Ui.PAPER if filled else ink)
		line.add_child(picture)
		tag.set_meta("picture", picture)
	var turn := Control.new()
	turn.custom_minimum_size = Vector2(ARROW, ARROW)
	turn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	turn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	turn.visible = false
	var arrow := Ui.icon("pointer", ARROW, Ui.PAPER if filled else Ui.INK)
	arrow.size = Vector2(ARROW, ARROW)
	arrow.pivot_offset = arrow.size * 0.5
	turn.add_child(arrow)
	line.add_child(turn)
	tag.set_meta("turn", turn)
	var label := Ui.text(pin["words"], Ui.SMALL, Ui.PAPER if filled else Ui.INK, true)
	line.add_child(label)
	tag.add_child(line)
	tag.set_meta("label", label)
	add_child(tag)
	_tags[key] = tag
	return tag
