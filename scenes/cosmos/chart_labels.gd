extends Control
## 지도 위의 이름표. 중요한 것부터 놓고, 먼저 놓인 것과 겹치면 숨긴다. 이름표와 그 천체를 눌러 고를 수 있다.
## 꼴: aim(지금 갈 곳, 빨강) · here(지금 있는 곳, 파랑) · stop(우체국 길이 있는 곳, 종이) · name(이름만) · scale(거리 눈금)

signal chosen(key: String)

const Ui := preload("res://src/ui/ui_kit.gd")
const Icons := preload("res://src/ui/icons.gd")
const HIT_MARGIN := 4.0         ## 이름표를 조금 비켜 눌러도 되는 폭. 자리를 잡을 때도 비워 둔다.

var left_edge := 330.0          ## 왼쪽 자와 오른쪽 종이가 덮는 폭. 그 밑에는 이름표를 놓지 않는다.
var right_edge := 500.0
var selected := ""
var _marks: Array = []
var _shown: Array = []          ## [{key, box(Rect2), at(Vector2), radius}]
var _hover := ""
var _plate := Ui.box(Color(Ui.NIGHT, 0.72))


func _init() -> void:
	Ui.full(self)


## marks: [{key, at(Vector3), words, kind, rank(작을수록 먼저), radius(장면 단위), note(작은 글), icon, edge(화면 밖이면 가장자리에), dot(점 찍기)}]
## papers: 화면을 덮은 종이들(Rect2). 그 밑에는 이름표를 놓지 않고, 그 밑의 천체도 고르지 않는다.
func show_marks(marks: Array, camera: Camera3D, papers: Array = []) -> void:
	_marks = marks.duplicate()
	_marks.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["rank"] < b["rank"])
	_shown = []
	var area := size
	var screen := Rect2(Vector2.ZERO, area).grow(-6.0)
	var free := Rect2(left_edge, 24, area.x - left_edge - right_edge, area.y - 150)
	var per_unit := area.y * 0.5 / tan(deg_to_rad(camera.fov) * 0.5)
	var taken: Array = papers.duplicate()
	var discs: Array = []          # 이름표가 아직 없는 천체도 몸통을 눌러 고를 수 있게 한다.
	var ready: Array = []
	for mark: Dictionary in _marks:
		var spot: Vector3 = mark["at"]
		var behind := camera.is_position_behind(spot)
		var at := camera.unproject_position(spot) * area / Vector2(get_viewport_rect().size)
		var depth := maxf(camera.global_position.distance_to(spot), 0.001)
		var radius: float = clampf(float(mark.get("radius", 0.0)) * per_unit / depth, 0.0, 2000.0)
		var hidden := behind or not screen.has_point(at)
		for paper: Rect2 in papers:
			hidden = hidden or paper.has_point(at)
		if hidden and not mark.get("edge", false):
			continue
		ready.append([mark, at, radius, hidden, behind])
		if not hidden and (radius > 0.0 or mark["kind"] in ["aim", "here"]):
			# 가까이 당긴 큰 천체는 가운데만 비워 옆에 있는 달의 이름을 놓을 수 있게 한다.
			var keep := clampf(radius, 3.0, 200.0 if mark["kind"] in ["aim", "here"] else 48.0)
			discs.append([mark["key"], Rect2(at - Vector2.ONE * keep, Vector2.ONE * keep * 2.0)])
	for entry: Array in ready:
		var mark: Dictionary = entry[0]
		var at: Vector2 = entry[1]
		var radius: float = entry[2]
		var outside: bool = entry[3]
		var own := _measure(mark)
		var box := Rect2()
		if outside:
			var way := (at - free.get_center()).normalized() * (-1.0 if entry[4] else 1.0)
			if way.length() < 0.5:
				way = Vector2.UP
			var limit := free.size * 0.5 - own * 0.5 - Vector2(8, 8)
			box = Rect2(free.get_center() + way * minf(limit.x / maxf(absf(way.x), 0.001), limit.y / maxf(absf(way.y), 0.001)) - own * 0.5, own)
			radius = 0.0
		else:
			box = _find_room(mark, at, radius, own, taken, discs, screen)
		if box.size == Vector2.ZERO:
			# 이름은 숨겨도 눌러 고를 수는 있게 자리는 남긴다.
			_shown.append({"key": mark["key"], "box": box, "at": at, "radius": radius, "mark": mark, "hidden": true})
			continue
		box.position = box.position.round()
		taken.append(box)
		_shown.append({"key": mark["key"], "box": box, "at": at, "radius": radius, "mark": mark, "hidden": false, "outside": outside})
	queue_redraw()


## 위, 아래, 오른쪽, 왼쪽이 다 차면 꼭 필요한 이름표만 한 줄씩 더 물러나 본다.
func _find_room(mark: Dictionary, at: Vector2, radius: float, own: Vector2, taken: Array, discs: Array, screen: Rect2) -> Rect2:
	var gap := minf(radius, 260.0) + (12.0 if mark["key"] != selected else 24.0)
	var needed: bool = mark["kind"] in ["aim", "here"] or mark["key"] == selected
	var spots: Array = []
	if mark["kind"] == "scale":
		spots = [Vector2(-own.x * 0.5, 4)]
	else:
		var rows := 5 if needed else (2 if mark["kind"] == "stop" else 1)
		for step: int in range(rows):
			var space := gap + step * (own.y + HIT_MARGIN)
			spots.append_array([Vector2(-own.x * 0.5, -own.y - space), Vector2(-own.x * 0.5, space),
					Vector2(space, -own.y * 0.5), Vector2(-own.x - space, -own.y * 0.5)])
	for spot: Vector2 in spots:
		var box := Rect2((at + spot).round(), own)
		if not screen.encloses(box):
			continue
		var hit := box.grow(HIT_MARGIN)
		var blocked := false
		for other: Rect2 in taken:
			if other.intersects(hit):
				blocked = true
				break
		if blocked:
			continue
		for disc: Array in discs:
			if disc[0] != mark["key"] and (disc[1] as Rect2).intersects(hit):
				blocked = true
				break
		if not blocked:
			return box
	if needed:
		return Rect2(at + spots[0], own)
	return Rect2()


func _measure(mark: Dictionary) -> Vector2:
	var plain: bool = mark["kind"] in ["name", "scale"]
	var font := Ui.font("bold" if not plain else "text")
	var wide := font.get_string_size(mark["words"], HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL).x
	if not str(mark.get("note", "")).is_empty():
		wide += 14.0 + Ui.font("text").get_string_size(mark["note"], HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL).x
	if mark.has("icon"):
		wide += 28.0
	return Vector2(wide + (10.0 if plain else 24.0), 28.0 if plain else 34.0)


func _draw() -> void:
	# 점과 소인을 먼저 찍고 그 위에 이름표를 얹는다. 남의 점이 이름을 덮지 않게.
	for entry: Dictionary in _shown:
		if entry["key"] == selected and not entry.get("outside", false):
			_draw_postmark(entry["at"], maxf(float(entry["radius"]) + 13.0, 20.0))
		if not entry["hidden"] and not entry.get("outside", false):
			# 멀찍이 비킨 이름표에는 어느 천체의 것인지 보이게 짧은 점선을 잇는다.
			var box: Rect2 = entry["box"]
			var at: Vector2 = entry["at"]
			var end := at.clamp(box.position, box.end)
			var radius: float = entry["radius"]
			if at.distance_to(end) > radius + 26.0:
				draw_dashed_line(at.move_toward(end, radius + 3.0), end, Color(Ui.PAPER, 0.85), 2.0, 5.0)
		if entry["mark"].get("dot", false) and float(entry["radius"]) < 3.0:
			draw_circle(entry["at"], 3.0, Color(Ui.PAPER, 0.85), true, -1.0, true)
	for entry: Dictionary in _shown:
		if entry["hidden"]:
			continue
		var mark: Dictionary = entry["mark"]
		var key: String = entry["key"]
		var box: Rect2 = entry["box"]
		var words: String = mark["words"]
		var line := box.position.y + box.size.y * 0.5 + Ui.SMALL * 0.36
		match mark["kind"]:
			"name", "scale":
				var ink := Color(Ui.PAPER, 1.0 if key == _hover else (0.88 if mark["kind"] == "name" else 0.70))
				draw_style_box(_plate, box)
				draw_string(Ui.font("text"), Vector2(box.position.x + 5, line), words, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL, ink)
			_:
				var fill: Color = {"aim": Ui.POSTBOX, "here": Ui.AIRBLUE}.get(mark["kind"], Ui.PAPER)
				var ink: Color = Ui.INK if fill == Ui.PAPER else Ui.PAPER
				if key == _hover and fill == Ui.PAPER:
					fill = Ui.PAPER_SHADE
				draw_rect(Rect2(box.position + Vector2(0, 3), box.size), Color(Ui.NIGHT, 0.35))
				draw_style_box(Ui.box(fill), box)
				var x := box.position.x + 12.0
				if mark.has("icon"):
					if Icons.has_thing(mark["icon"]):
						draw_texture_rect(Icons.thing(mark["icon"]), Rect2(x - 4.0, box.position.y + 3, 28, 28), false)
					else:
						draw_texture_rect(Icons.texture(mark["icon"], 20.0, ink), Rect2(x, box.position.y + 7, 20, 20), false)
					x += 28.0
				draw_string(Ui.font("bold"), Vector2(x, line), words, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL, ink)
				if not str(mark.get("note", "")).is_empty():
					x += Ui.font("bold").get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL).x + 14.0
					draw_string(Ui.font("text"), Vector2(x, line), mark["note"], HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL, ink if fill != Ui.PAPER else Ui.INK_SOFT)


## 고른 곳에 찍는 소인: 끊긴 동그라미 둘
func _draw_postmark(at: Vector2, radius: float) -> void:
	if radius > 900.0:
		return
	for piece: int in range(4):
		var from := TAU * piece / 4.0 + 0.2
		draw_arc(at, radius, from, from + TAU / 4.0 - 0.4, 24, Color(Ui.PAPER, 0.95), 2.5, true)


## 그 자리의 천체. 없으면 빈 글.
func pick(at: Vector2) -> String:
	var nearby := ""
	for entry: Dictionary in _shown:
		if entry["hidden"] or entry["mark"]["kind"] == "scale":
			continue
		var box: Rect2 = entry["box"]
		if box.has_point(at):
			return entry["key"]
		if nearby.is_empty() and box.grow(HIT_MARGIN).has_point(at):
			nearby = entry["key"]
	var best := ""
	var nearest := 1.0e9
	for entry: Dictionary in _shown:
		if entry["mark"]["kind"] == "scale" or entry.get("outside", false):
			continue
		var away := at.distance_to(entry["at"]) - float(entry["radius"])
		if away < 16.0 and away < nearest:
			nearest = away
			best = entry["key"]
	# 꼭 보여야 해서 겹친 이름표도, 여백만 닿았을 때는 보이는 천체를 먼저 고른다.
	return best if nearest <= 0.0 or nearby.is_empty() else nearby


func hover(at: Vector2) -> String:
	var now := pick(at)
	if now != _hover:
		_hover = now
		queue_redraw()
	return now


func screen_of(key: String) -> Vector2:
	for entry: Dictionary in _shown:
		if entry["key"] == key:
			return entry["at"]
	return Vector2.INF
