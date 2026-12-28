extends Control
## 3D 자리 위에 뜨는 작은 이름표. 화면 밖이면 가장자리에 붙어 어느 쪽인지 알려 준다.

const Ui := preload("res://src/ui/ui_kit.gd")
const Icons := preload("res://src/ui/icons.gd")
const Touch := preload("res://src/ui/touch.gd")
const PlanetMap := preload("res://scenes/surface/planet_projection.gd")
const EDGE := Vector2(120, 110)
const FLOOR := 190.0             ## 아래쪽 가장자리. "F 말 걸기" 쪽지를 가리지 않게 더 띄운다

const GAP := 10.0                ## 덮은 것에서 떨어지는 만큼

var _tags: Dictionary = {}


func _init() -> void:
	Ui.full(self)


## pins: [{key, at(Vector3), words, icon, ink, edge(bool), up(Vector3 행성 위쪽; 뒤편이면 감춘다)}]
## covers: 화면을 덮은 종이와 단추의 자리. 갈 곳을 알려 주는 이름표(edge)는 그 밑에 들어가지 않는다
func show_pins(pins: Array, camera: Camera3D, covers: Array = []) -> void:
	var alive := {}
	var area := size
	for pin: Dictionary in pins:
		var at: Vector3 = pin["at"]
		var behind := camera.is_position_behind(at)
		var screen := camera.unproject_position(at)
		var hidden := false
		if pin.has("up") and not pin.get("edge", false):
			hidden = not PlanetMap.in_sight(camera.global_position, at)
		var outside := behind or not Rect2(Vector2.ZERO, area).grow(-30.0).has_point(screen)
		if hidden or (outside and not pin.get("edge", false)):
			continue
		var tag := _tag(pin)
		alive[pin["key"]] = true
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
		if pin.get("edge", false):
			tag.position = clear_of(Rect2(tag.position, own), covers, area.y)
	for key: String in _tags.keys():
		if not alive.has(key):
			_tags[key].queue_free()
			_tags.erase(key)


## 덮은 것들을 위나 아래로 비켜난 자리. 화면의 가운데 쪽으로만 민다
static func clear_of(tag: Rect2, covers: Array, tall: float) -> Vector2:
	var down := tag.get_center().y < tall * 0.5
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
		if (_tags[key] as Control).get_global_rect().grow(6.0).has_point(point):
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
		line.add_child(Ui.icon(pin["icon"], 22, Ui.PAPER if filled else ink))
	var label := Ui.text(pin["words"], Ui.SMALL, Ui.PAPER if filled else Ui.INK, true)
	line.add_child(label)
	tag.add_child(line)
	tag.set_meta("label", label)
	add_child(tag)
	_tags[key] = tag
	return tag
