extends Control
## 오늘 밤 그 도시에서 올려다본 하늘. 별과 행성은 진짜 자리와 밝기이고, 땅과 집은 크레파스로 그린 상상이다.
## 옆으로 끌면 둘러본다. 고른 이웃에게는 지평선에서부터 주먹 자국이 하나씩 쌓인다. 팔을 뻗은 주먹 하나가 10도쯤이다.

const Say := preload("res://src/core/say.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Crayon := preload("res://scenes/ui/crayon.gd")
const Ink := preload("res://scenes/ui/ink.gd")
const LightWay := preload("res://scenes/ui/light_way.gd")
const StarField := preload("res://scenes/common/star_field.gd")
const Cosmos := preload("res://src/catalog/cosmos.gd")
const Night := preload("res://src/catalog/night_sky.gd")
const Settings := preload("res://src/ui/settings.gd")

const FAINT := 4.7                      ## 여기까지 어두운 별을 그린다(등급). 도시 변두리의 밤쯤
const DAWN := Color("#6f86b8")
const GLOW := Color("#e3a878")
const DUSK := Color("#33457a")
const NIGHT := LightWay.SHEET
const LAND := Color("#1b2233")
const LAND_LINE := Color("#2f3f52")
const LAMP := Color("#f0c56a")
const FOLD := Color("#7d8fb3")
const GLOVE := [[-0.36, 0.03], [-0.5, 0.1], [-0.53, 0.2], [-0.48, 0.24], [-0.54, 0.33], [-0.5, 0.42], [-0.54, 0.52], [-0.48, 0.61], [-0.52, 0.7], [-0.46, 0.78], [-0.5, 0.87], [-0.4, 0.96], [-0.1, 0.97], [0.2, 0.9], [0.42, 0.72], [0.54, 0.66], [0.56, 0.2], [0.42, 0.12], [0.1, 0.03]]
const QUARTERS := ["북", "북동", "동", "남동", "남", "남서", "서", "북서"]
const HOUSES := [[18.0, 1.0], [47.0, 0.8], [96.0, 1.1], [124.0, 0.8], [171.0, 1.0], [204.0, 0.85], [246.0, 1.15], [283.0, 0.8], [322.0, 1.0]]      ## [방향, 크기]
const TINTS := {"sirius.isle": "#dfe9ff", "vega.isle": "#d3e2ff", "altair.isle": "#eef2ff", "betelgeuse.isle": "#ff9d66", "polaris.isle": "#fff3d6", "pleiades.isle": "#bcd2ff", "tauceti.isle": "#ffe3b0", "andromeda.library": "#d8d5cb"}
const BIG := {"sol.earth.moon": 17.0, "sol.venus": 9.0, "sol.jupiter": 9.0, "sol.saturn": 8.0, "sol.mars": 7.0, "sol.mercury": 6.0, "sirius.isle": 6.0, "vega.isle": 5.0}

static var _stars: Array = []          ## [방향들(은하 좌표), 등급들, 색들]. 지구에서 본 것

var chosen := ""
var facing := 180.0                    ## 바라보는 쪽(북쪽에서 동쪽으로, 도)
var at := 0.0                          ## 보는 시각(유닉스 초)
var _sky: RefCounted
var _city: Dictionary = {}
var _names: Dictionary = {}            ## 이웃 → 이름
var _held := false
var _span := 34.0                      ## 위아래로 보이는 각도의 반
var _rise := 26.0                      ## 바라보는 높이
var _turn: Tween
var _ahead := Vector3.FORWARD
var _right := Vector3.RIGHT
var _up := Vector3.UP
var _unit := 1.0
var _taken: Array = []                 ## 이미 이름을 적은 칸들
var _labels: Array = []                ## 별자리 [이름, 자리]


func setup(sky: RefCounted, names: Dictionary, room: Vector2) -> Control:
	_sky = sky
	_names = names
	custom_minimum_size = room
	size = room
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	return self


func show_sky(city: Dictionary, unix: float) -> void:
	_city = city
	at = unix
	_look(facing, _fit())


## 고른 이웃 쪽으로 고개를 돌린다
func look_at_one(id: String, unix: float) -> void:
	chosen = id
	at = unix
	var goal: float = Night.spot(_sky.face(id, Night.jd_of(at), _city))["az"]
	if _turn != null:
		_turn.kill()
	var view := _fit()
	if Settings.value("calm") or not is_inside_tree():
		_look(goal, view)
		return
	var from := facing
	var by := wrapf(goal - from, -180.0, 180.0)
	var before := Vector2(_span, _rise)
	_turn = create_tween()
	_turn.tween_method(func(part: float) -> void: _look(fposmod(from + by * part, 360.0), before.lerp(view, part)), 0.0, 1.0, clampf(absf(by) / 160.0, 0.35, 0.9)) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _look(az: float, view: Vector2) -> void:
	facing = az
	_span = view.x
	_rise = view.y
	queue_redraw()


## 고른 것과 지평선이 함께 보이는 (너비의 반, 고개의 높이)
func _fit() -> Vector2:
	var high := 40.0
	if not chosen.is_empty():
		high = clampf(Night.spot(_sky.face(chosen, Night.jd_of(at), _city))["alt"], 20.0, 84.0)
	var span := clampf((high + 11.0) * 0.5 / (1.0 - 60.0 / size.y), 27.0, 62.0)            # 위에 이름을 적을 자리 60칸을 남긴다
	return Vector2(span, span - 11.0)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_held = event.pressed
		if _held and _turn != null:
			_turn.kill()
		accept_event()
	elif event is InputEventMouseMotion and _held:
		facing = fposmod(facing - event.relative.x / _unit * 57.3, 360.0)
		queue_redraw()
		accept_event()


# ── 그리기 ──

static func stars() -> Array:
	if _stars.is_empty():
		var data := StarField.sky()
		var ways := PackedVector3Array()
		var lights := PackedFloat32Array()
		var tints := PackedColorArray()
		for index: int in range(int(data.size() / 5.0)):
			var place := Vector3(data[index * 5], data[index * 5 + 1], data[index * 5 + 2])
			var far := place.length()
			var light := data[index * 5 + 3]          # 지구에서 본 밝기
			if light < FAINT:
				ways.append(place / far)
				lights.append(light)
				tints.append(StarField.color_of(data[index * 5 + 4]))
		_stars = [ways, lights, tints]
	return _stars


## 하늘의 방향을 그림의 자리로(모양이 일그러지지 않는 평사 도법). 등 뒤면 INF
func _put(way: Vector3) -> Vector2:
	var deep := way.dot(_ahead)
	if deep < -0.35:
		return Vector2.INF
	var times := 2.0 / (1.0 + deep) * _unit
	return size * 0.5 + Vector2(way.dot(_right), -way.dot(_up)) * times


func _draw() -> void:
	if _city.is_empty():
		return
	var jd: float = Night.jd_of(at)
	_ahead = Night.toward(facing, _rise)
	_right = Night.toward(facing + 90.0, 0.0)
	_up = _right.cross(_ahead)
	_unit = size.y * 0.5 / (2.0 * tan(deg_to_rad(_span) * 0.5))
	_taken = []
	_labels = []
	var sun: Dictionary = Night.spot(_sky.face("sol", jd, _city))
	var dark := clampf((-float(sun["alt"]) - 3.0) / 11.0, 0.0, 1.0)            # 0 어스름, 1 한밤
	_paint_air(sun, dark)
	var dome: Basis = Night.dome(jd, _city)
	_paint_shapes(dome, dark)
	_paint_stars(dome, dark)
	_paint_land()
	if not chosen.is_empty():
		_paint_fists(jd)
	for id: String in _names:
		if id != chosen:
			_paint_one(id, jd, dark)
	if not chosen.is_empty():
		_paint_one(chosen, jd, dark)
	for label: Array in _labels:             # 별자리 이름은 빈자리에만 적는다
		_write(label[0], label[1], 15, Color(LightWay.CHALK, 0.55 * dark), false)
	draw_rect(Rect2(Vector2.ZERO, size), Color(Ui.INK, 0.5), false, 2.0)


func _paint_air(sun: Dictionary, dark: float) -> void:
	var top := DUSK.lerp(NIGHT, clampf(dark * 1.6, 0.0, 1.0))
	var low := DAWN.lerp(DUSK, clampf(dark * 2.4, 0.0, 1.0)).lerp(NIGHT.lightened(0.05), clampf(dark * 1.6 - 0.6, 0.0, 1.0))
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]), PackedColorArray([top, top, low, low]))
	var near := clampf(cos(deg_to_rad(float(sun["az"]) - facing)), 0.0, 1.0) * (1.0 - clampf(dark * 1.5, 0.0, 1.0))
	if near > 0.02:                      # 해가 진 쪽 하늘에 남은 빛
		var from := size.y * 0.45
		draw_polygon(PackedVector2Array([Vector2(0, from), Vector2(size.x, from), size, Vector2(0, size.y)]), PackedColorArray([Color(GLOW, 0.0), Color(GLOW, 0.0), Color(GLOW, 0.75 * near), Color(GLOW, 0.75 * near)]))


func _paint_stars(dome: Basis, dark: float) -> void:
	var made := stars()
	var ways: PackedVector3Array = made[0]
	var lights: PackedFloat32Array = made[1]
	var tints: PackedColorArray = made[2]
	var limit := lerpf(0.5, FAINT, dark)
	var near := cos(2.0 * atan(size.length() / size.y * tan(deg_to_rad(_span) * 0.5)))            # 그림의 귀퉁이까지
	var room := Rect2(Vector2.ZERO, size).grow(4.0)
	var ink := Ink.new()
	for index: int in range(ways.size()):
		if lights[index] > limit:
			continue
		var way := dome * ways[index]
		if way.y < 0.01 or way.dot(_ahead) < near:
			continue
		var spot := _put(way)
		if room.has_point(spot):
			var bright := clampf((FAINT + 0.6 - lights[index]) / 5.0, 0.1, 1.2)
			ink.dot(spot, 0.8 + bright * 2.3, Color(tints[index], clampf(0.35 + bright, 0.0, 1.0) * clampf(way.y * 9.0, 0.3, 1.0)))
	ink.flush(self)


func _paint_shapes(dome: Basis, dark: float) -> void:
	var line := Color(LightWay.CHALK, 0.24 * dark)
	if dark < 0.15:
		return
	for shape: Dictionary in Cosmos.constellations():
		var spots: Array = []
		var middle := Vector3.ZERO
		for star: Array in shape["stars"]:
			var way: Vector3 = dome * Vector3(star[0], star[1], star[2]).normalized()
			middle += way
			spots.append(_put(way) if way.y > -0.02 else Vector2.INF)
		for pair: Array in shape["lines"]:
			if spots[pair[0]] != Vector2.INF and spots[pair[1]] != Vector2.INF:
				draw_line(spots[pair[0]], spots[pair[1]], line, 1.6, true)
		middle = middle.normalized()
		var named := _put(middle)
		if middle.y > 0.17 and named != Vector2.INF and Rect2(Vector2(50, 20), size - Vector2(100, 60)).has_point(named):
			_labels.append([Cosmos.called(shape), named])


## 지평선과 집들. 방향마다 늘 같은 모양이다
func _paint_land() -> void:
	var edge := PackedVector2Array()
	for step: int in range(-50, 51):
		var az := facing + step * 2.0
		edge.append(_put(Night.toward(az, _hill(az))))
	var ground := edge.duplicate()
	ground.append(Vector2(size.x + 400.0, size.y + 60.0))
	ground.append(Vector2(-400.0, size.y + 60.0))
	var ink := Ink.new()
	for house: Array in HOUSES:
		if absf(wrapf(float(house[0]) - facing, -180.0, 180.0)) < 95.0:
			_house(house[0], house[1])
	draw_colored_polygon(ground, LAND)
	for row: int in range(4):
		for step: int in range(0, 98, 7):
			var az := edge[step].lerp(edge[mini(step + 6, 100)], 0.0)
			var next := edge[mini(step + 5, 100)]
			Crayon.line(ink, [az + Vector2(0, 7 + row * 15), next + Vector2(0, 9 + row * 15)], Color(LAND_LINE, 0.55), 4.0, step + row)
	ink.flush(self)
	for index: int in range(8):
		var way := Night.toward(index * 45.0, -5.0)
		var spot := _put(way)
		if spot != Vector2.INF:
			_write(Say.t(QUARTERS[index]), spot, 24 if index % 2 == 0 else 17, LightWay.CHALK if index % 2 == 0 else Color(LightWay.CHALK, 0.7), false)


static func _hill(az: float) -> float:
	var a := deg_to_rad(az)
	return 1.6 + 0.9 * sin(a * 3.0 + 0.6) + 0.6 * sin(a * 7.0) + 0.25 * sin(a * 17.0 + 2.0)


func _house(az: float, big: float) -> void:
	var foot := _put(Night.toward(az, _hill(az) - 0.8))
	var s := _unit * 0.026 * big
	draw_colored_polygon(PackedVector2Array([foot + Vector2(-2.0, 0.6) * s, foot + Vector2(-2.0, -2.0) * s, foot + Vector2(-2.5, -2.0) * s, foot + Vector2(0, -4.1) * s, foot + Vector2(2.5, -2.0) * s, foot + Vector2(2.0, -2.0) * s, foot + Vector2(2.0, 0.6) * s]), LAND.lightened(0.04))
	draw_rect(Rect2(foot + Vector2(1.0, -4.2) * s, Vector2(0.6, 1.5) * s), LAND.lightened(0.04))
	draw_rect(Rect2(foot + Vector2(-1.3, -1.6) * s, Vector2(1.0, 1.0) * s), LAMP)
	if big > 0.9:
		draw_rect(Rect2(foot + Vector2(0.4, -1.6) * s, Vector2(1.0, 1.0) * s), LAMP)


## 지평선에서 고른 것까지, 팔을 뻗은 주먹(10도)으로 재어 올라간 자국
func _paint_fists(jd: float) -> void:
	var goal: Dictionary = Night.spot(_sky.face(chosen, jd, _city))
	var count := roundi(float(goal["alt"]) / 10.0)
	if goal["alt"] < 7.0 or goal["alt"] > 84.0:
		return
	var ink := Ink.new()
	for index: int in range(count):
		var low := _put(Night.toward(goal["az"], index * 10.0 + 0.8))
		var high := _put(Night.toward(goal["az"], minf(index * 10.0 + 9.2, float(goal["alt"]))))
		if low == Vector2.INF or high == Vector2.INF:
			continue
		var up := (high - low)
		_taken.append(Rect2(low, Vector2.ZERO).expand(high).grow(up.length() * 0.35))
		var across := up.orthogonal().normalized() * up.length() * 0.62
		var corner := func(x: float, y: float) -> Vector2: return low + across * x + up * y
		# 엄지를 위로 하고 뻗은 장갑 낀 주먹. 왼쪽이 접은 네 손가락, 위가 엄지
		var glove := PackedVector2Array()
		for spot: Array in GLOVE:
			glove.append(corner.call(spot[0], spot[1]))
		ink.blob(corner.call(0.0, 0.45), glove, Color(LightWay.CHALK, 0.86))
		for knuckle: int in range(3):
			var y := 0.235 + 0.185 * knuckle
			Crayon.line(ink, [corner.call(-0.5, y), corner.call(-0.24, y + 0.015), corner.call(-0.04, y)], FOLD, 2.0, index + knuckle)
		Crayon.line(ink, [corner.call(-0.44, 0.76), corner.call(-0.1, 0.73), corner.call(0.2, 0.66), corner.call(0.26, 0.5)], FOLD, 2.0, index + 5)
	ink.flush(self)


func _paint_one(id: String, jd: float, dark: float) -> void:
	var way: Vector3 = _sky.face(id, jd, _city)
	if way.y < 0.03:
		return
	var need: float = Night.PLANETS.get(id, Night.STARS.get(id, 10.0))
	if dark * 11.0 + 3.0 < need - 2.0:
		return
	var spot := _put(way)
	if spot == Vector2.INF or not Rect2(Vector2.ZERO, size).grow(-3.0).has_point(spot):
		return
	var big: float = BIG.get(id, 4.0)
	if id == Night.MOON:
		_paint_moon(spot, jd, big)
	else:
		var tint := Color(LightWay.COLORS.get(id, TINTS.get(id, "#ffffff")))
		draw_circle(spot, big * 2.1, Color(tint, 0.16), true, -1.0, true)
		draw_circle(spot, big, tint.lightened(0.25), true, -1.0, true)
	var here := id == chosen
	_taken.append(Rect2(spot, Vector2.ZERO).grow(big + 4.0))
	if here:
		draw_arc(spot, big + 9.0, 0.0, TAU, 40, Ui.STAR, 3.0, true)
	var name_at := spot + Vector2(0, -big - (24.0 if here else 13.0))
	if here and name_at.y < 26.0:           # 위에 자리가 없으면 오른쪽에 적는다
		name_at = spot + Vector2(big + 20.0 + Ui.font("title").get_string_size(_names[id], HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x * 0.5, 8.0)
	_write(_names[id], name_at, 24 if here else 18, Ui.STAR if here else LightWay.CHALK, true)


## 해 쪽이 밝은 달
func _paint_moon(spot: Vector2, jd: float, big: float) -> void:
	var lit: float = _sky.phase(jd)["lit"]
	var toward_sun := _put_slope(_sky.face(Night.MOON, jd, _city), _sky.face("sol", jd, _city))
	var tint := Color(LightWay.COLORS[Night.MOON])
	draw_circle(spot, big * 1.7, Color(tint, 0.1), true, -1.0, true)
	draw_circle(spot, big, NIGHT.lightened(0.16), true, -1.0, true)
	var edge := PackedVector2Array()
	for step: int in range(25):              # 밝은 가장자리: 해를 향한 반원
		var turn := -PI * 0.5 + PI * step / 24.0
		edge.append(spot + Vector2(cos(turn), sin(turn)).rotated(toward_sun) * big)
	for step: int in range(25):              # 어둠과 만나는 선: 납작한 반원
		var turn := PI * 0.5 - PI * step / 24.0
		edge.append(spot + Vector2(cos(turn) * (1.0 - 2.0 * lit), sin(turn)).rotated(toward_sun) * big)
	if lit > 0.02:
		draw_colored_polygon(edge, tint.lightened(0.35))


## 그림에서 a 가 b 를 바라보는 각도
func _put_slope(a: Vector3, b: Vector3) -> float:
	var near := a.slerp(b, 0.02) if a.angle_to(b) < 3.1 else a
	return (_put(near) - _put(a)).angle()


func _write(words: String, spot: Vector2, high: int, color: Color, must: bool) -> void:
	var font: Font = Ui.font("title" if high > 16 else "text")
	var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, high).x
	var room := Rect2(spot + Vector2(-wide * 0.5, -high * 0.8), Vector2(wide, high * 1.1))
	if must:                                 # 그림 밖으로 나가지 않고, 먼저 적은 이름과 겹치지 않게
		room.position.x = clampf(room.position.x, 6.0, size.x - wide - 6.0)
		room.position.y = maxf(room.position.y, 5.0)
		for turn: int in range(6):
			var over := _taken.filter(func(other: Rect2) -> bool: return other.intersects(room))
			if over.is_empty():
				break
			room.position.y = over[0].position.y - room.size.y - 2.0 if room.position.y > high * 1.6 and turn < 4 else over[0].end.y + 2.0
	elif _taken.any(func(other: Rect2) -> bool: return other.intersects(room)):
		return
	_taken.append(room)
	var foot := room.position + Vector2(0, high * 0.85)
	if must:
		draw_string_outline(font, foot, words, HORIZONTAL_ALIGNMENT_LEFT, -1, high, 6, Color(NIGHT, 0.85))
	draw_string(font, foot, words, HORIZONTAL_ALIGNMENT_LEFT, -1, high, color)
