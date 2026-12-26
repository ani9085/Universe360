extends Control
## 행성 카드의 '오늘의 자리'. 종이에 잉크로 그린 작은 지도 세 가지:
##   sun   태양계를 비스듬히 내려다본 그림. 방향은 오늘의 진짜 방향이고, 거리는 제곱근으로 줄였다.
##   moon  지구와 달. 크기와 거리를 같은 자로 그렸다.
##   sky   지구에서 본 밤하늘. 별은 모두 진짜(히파르코스 목록)이고 위가 북쪽이다.

const Say := preload("res://src/core/say.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Card := preload("res://src/content/planet_card.gd")
const Cosmos := preload("res://src/catalog/cosmos.gd")
const StarField := preload("res://scenes/common/star_field.gd")
const Stamp := preload("res://scenes/ui/stamp.gd")

const LEAN := 0.46             ## 태양계를 눕혀 본 정도(세로 ÷ 가로)
const PLANETS: Array = ["sol.mercury", "sol.venus", "sol.earth", "sol.mars", "sol.jupiter", "sol.saturn", "sol.uranus", "sol.neptune", "sol.pluto"]
const VIEW := 58.0             ## 별 지도의 가로가 담는 하늘(도)
const FAINT := 5.2             ## 별 지도에 찍는 가장 어두운 별(등급)

var spot: Dictionary = {}      ## planet_card.where() 의 결과
var _session: RefCounted
var _target := ""
var _stars: Array = []         ## [[자리, 반지름]…]
var _lines: Array = []         ## [[자리, 자리]…]
var _names: Array = []         ## [[자리, 글]…]
var _taken: Array = []         ## 글자가 이미 앉은 자리


func setup(session: RefCounted, id: String, big: Vector2) -> Control:
	_session = session
	_target = Card.subject(session, id)
	spot = Card.where(session, id)
	custom_minimum_size = big
	size = big
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if spot["mode"] == "sky":
		_plot()
	return self


func _draw() -> void:
	_taken = []
	draw_rect(Rect2(Vector2.ZERO, size), Ui.PAPER_SHADE)
	match spot["mode"]:
		"moon":
			_draw_moon()
		"sky":
			_draw_sky()
		_:
			_draw_family()


# ───────────────────────── 태양계 ─────────────────────────

func _draw_family() -> void:
	var jd: float = _session.current_jd()
	var here: String = _session.state()["ship"]["body_id"]
	var shown: Array = [Card.EARTH, _planet_of(_target)]
	if _session.catalog.system_of(here) == "sol" and _planet_of(here) not in shown:
		shown.append(_planet_of(here))
	var far := 0.0
	for id: String in shown:
		far = maxf(far, float(_session.catalog.get_body(id)["orbit_radius_km"]) * (1.27 if id == "sol.pluto" else 1.06))
	var middle := Vector2(size.x * 0.5, size.y * 0.5)
	var wide := minf(size.x * 0.5 - 22.0, (size.y * 0.5 - 20.0) / LEAN)
	var put := func(km: PackedFloat64Array) -> Vector2:
		var flat := Vector2(km[0], -km[1])
		var out := flat.normalized() * sqrt(flat.length() / far) * wide
		return middle + Vector2(out.x, out.y * LEAN)
	for id: String in PLANETS:
		if float(_session.catalog.get_body(id)["orbit_radius_km"]) > far:
			continue
		var turn := PackedVector2Array()
		for point: PackedFloat64Array in _session.ephemeris.orbit_points_km(id, jd, 120):
			turn.append(put.call(point))
		turn.append(turn[0])
		var mine: bool = id in shown
		draw_polyline(turn, Ui.INK_SOFT if mine else Ui.PAPER_EDGE, 1.6 if mine else 1.2, true)
	draw_circle(middle, 9.0, Ui.STAR, true, -1.0, true)
	draw_arc(middle, 9.0, 0, TAU, 32, Ui.INK, 1.5, true)
	_taken.append(Rect2(middle - Vector2(12, 12), Vector2(24, 24)))
	var spots := {}
	for id: String in shown:
		spots[id] = put.call(_session.ephemeris.position_km(id, jd))
	var goal: String = _planet_of(_target)
	if goal != Card.EARTH:
		draw_dashed_line(spots[Card.EARTH], spots[goal], Ui.INK, 2.0, 7.0, true, true)
		var long: float = spots[Card.EARTH].distance_to(spots[goal])
		for step: int in range(1, int(long / 10.0)):
			_taken.append(Rect2(spots[Card.EARTH].move_toward(spots[goal], step * 10.0) - Vector2(3, 3), Vector2(6, 6)))
	for id: String in shown:
		var at: Vector2 = spots[id]
		draw_circle(at, 8.0 if id == goal else 6.0, Ui.AIRBLUE if id == Card.EARTH else Ui.INK, true, -1.0, true)
		_taken.append(Rect2(at - Vector2(9, 9), Vector2(18, 18)))
	_name(middle, Say.t("태양"), Ui.INK_SOFT)
	for id: String in shown:
		var words: String = _session.catalog.short_name(id)
		if id == goal and goal != _target:
			words = Say.t("%s(%s 곁)") % [_session.catalog.short_name(_target), words]
		_name(spots[id], words, Ui.INK, id == goal)


## 달이면 그 달이 도는 행성
func _planet_of(id: String) -> String:
	var body: Dictionary = _session.catalog.get_body(id)
	return str(body["parent_id"]) if body["kind"] == "moon" else id


# ───────────────────────── 지구와 달 ─────────────────────────

func _draw_moon() -> void:
	var left := 46.0
	var right := size.x - 46.0
	var unit: float = (right - left) / float(spot["km"])
	var high := size.y * 0.5 + 8.0
	# 그 사이를 지구로 채우면 몇 개인지 빈 동그라미로 보여 준다
	var ball := Card.EARTH_KM * unit
	var at := left + ball * 2.0
	while at + ball < right - 1737.4 * unit:
		draw_arc(Vector2(at, high), ball, 0, TAU, 24, Ui.PAPER_EDGE, 1.2, true)
		at += ball * 2.0
	draw_circle(Vector2(left, high), ball, Ui.AIRBLUE, true, -1.0, true)
	draw_circle(Vector2(right, high), 1737.4 * unit, Ui.INK, true, -1.0, true)
	var font := Ui.font("bold")
	for side: Array in [[left, _session.catalog.short_name(Card.EARTH)], [right, _session.catalog.short_name(Card.MOON)]]:
		var wide := font.get_string_size(side[1], HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL).x
		draw_string(font, Vector2(clampf(side[0] - wide * 0.5, 14.0, size.x - wide - 14.0), high - 26.0), side[1], HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL, Ui.INK)


# ───────────────────────── 밤하늘 ─────────────────────────

## 그 방향을 가운데에 두고 북쪽을 위로 편 하늘. 지구에서 올려다보므로 동쪽이 왼쪽이다.
func _plot() -> void:
	var way: Vector3 = spot["way"]
	var rows: Array = Cosmos.facts()["icrs_to_galactic"]
	var north := Vector3(float(rows[0][2]), float(rows[1][2]), float(rows[2][2]))
	if absf(way.dot(north)) > 0.985:
		north = Vector3(float(rows[0][0]), float(rows[1][0]), float(rows[2][0]))      # 극에서는 봄의 별 쪽을 위로 둔다
	var up := (north - way * way.dot(north)).normalized()
	var side := way.cross(up).normalized()
	var unit := size.x / deg_to_rad(VIEW)
	var middle := size * 0.5
	var edge := Rect2(Vector2.ZERO, size).grow(30.0)
	var put := func(place: Vector3) -> Vector2:
		var ahead := place.normalized()
		if ahead.dot(way) < 0.5:
			return Vector2.INF
		return middle + Vector2(ahead.dot(side), -ahead.dot(up)) / ahead.dot(way) * unit
	var data := StarField.sky()
	for index: int in range(int(data.size() / 5)):
		var light := data[index * 5 + 3]
		if light > FAINT:
			continue
		var at: Vector2 = put.call(Vector3(data[index * 5], data[index * 5 + 1], data[index * 5 + 2]))
		if at != Vector2.INF and edge.has_point(at):
			_stars.append([at, lerpf(5.6, 1.1, clampf((light + 0.5) / (FAINT + 0.5), 0.0, 1.0))])
	for made: Dictionary in Cosmos.constellations():
		var spots: Array = (made["stars"] as Array).map(func(star: Array) -> Vector2: return put.call(Cosmos.vector(star)))
		var inside := PackedVector2Array()
		for line: Array in made["lines"]:
			var from: Vector2 = spots[int(line[0])]
			var to: Vector2 = spots[int(line[1])]
			if from != Vector2.INF and to != Vector2.INF and (edge.has_point(from) or edge.has_point(to)):
				_lines.append([from, to])
		for at: Vector2 in spots:
			if at != Vector2.INF and Rect2(Vector2.ZERO, size).has_point(at):
				inside.append(at)
		if inside.size() >= mini(3, spots.size()):
			var total := Vector2.ZERO
			for at: Vector2 in inside:
				total += at
			_names.append([total / inside.size(), Cosmos.called(made)])


func _draw_sky() -> void:
	for line: Array in _lines:
		draw_line(line[0], line[1], Ui.PAPER_EDGE, 2.0, true)
	for star: Array in _stars:
		draw_circle(star[0], star[1], Ui.INK, true, -1.0, true)
	var middle := size * 0.5
	draw_circle(middle, 19.0, Ui.PAPER_SHADE, true, -1.0, true)
	draw_arc(middle, 19.0, 0, TAU, 48, Ui.INK, 2.0, true)
	draw_colored_polygon(Stamp.star_points(middle, 13.0), Ui.STAR)
	draw_polyline(_closed(Stamp.star_points(middle, 13.0)), Ui.INK, 1.5, true)
	_taken.append(Rect2(middle - Vector2(21, 21), Vector2(42, 42)))
	_name(middle, _star_name(), Ui.INK, true, 25.0)
	for name_: Array in _names:
		_name(name_[0], name_[1], Ui.INK_SOFT, false, 4.0)


## 지도에 적는 이름: 행성이 아니라 그 행성의 별
func _star_name() -> String:
	var root: String = _session.catalog.system_of(_target)
	return _session.catalog.short_name(root)


static func _closed(points: PackedVector2Array) -> PackedVector2Array:
	var out := points.duplicate()
	out.append(points[0])
	return out


# ───────────────────────── 글자 ─────────────────────────

## 점 둘레의 빈 자리를 찾아 이름을 적는다. 자리가 없으면 적지 않는다(꼭 적을 것은 마지막 자리에라도 적는다).
func _name(at: Vector2, words: String, ink: Color, bold: bool = false, off: float = 13.0) -> void:
	var font := Ui.font("bold" if bold else "text")
	var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL).x
	var high := 20.0
	var tries: Array = [Vector2(off, -high * 0.5), Vector2(-off - wide, -high * 0.5), Vector2(-wide * 0.5, -off - high), Vector2(-wide * 0.5, off),
			Vector2(off, off), Vector2(-off - wide, off), Vector2(off, -off - high), Vector2(-off - wide, -off - high)]
	var paper := Rect2(Vector2(8, 6), size - Vector2(16, 12))
	var place := Rect2()
	for by: Vector2 in tries:
		var area := Rect2(at + by, Vector2(wide, high))
		var free := paper.encloses(area)
		for other: Rect2 in _taken:
			free = free and not other.intersects(area)
		if free:
			place = area
			break
	if place.size == Vector2.ZERO:
		if not bold:
			return
		place = Rect2((at + tries[0]).clamp(paper.position, paper.end - Vector2(wide, high)), Vector2(wide, high))
	_taken.append(place)
	var base := place.position + Vector2(0, 16)
	draw_string_outline(font, base, words, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL, 6, Ui.PAPER_SHADE)
	draw_string(font, base, words, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.SMALL, ink)
