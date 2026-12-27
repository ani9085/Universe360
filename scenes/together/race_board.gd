extends Control
## 멀리 가기 시합의 지도. 지구에서 가장 먼 은하까지 진짜 거리 순서로 놓인 천체를 점선 길로 잇는다.
## 위로 갈수록 멀어진다. 칸 사이가 실제로는 얼마나 다른지는 빛이 걸리는 시간으로 적는다.

const Ui := preload("res://src/ui/ui_kit.gd")
const Say := preload("res://src/core/say.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Settings := preload("res://src/ui/settings.gd")
const Seats := preload("res://scenes/games/seats.gd")
const Stamp := preload("res://scenes/ui/stamp.gd")
const PlaceSheet := preload("res://scenes/ui/place_sheet.gd")
const COLUMNS := 8
const YEAR := 365.25 * 86400.0
## [모양, 색, 크기]
const LOOKS := {
	"sol.earth": ["planet", "#4f9bd8", 25.0], "sol.earth.moon": ["planet", "#c9cdd3", 15.0], "sol.venus": ["planet", "#ecca86", 23.0], "sol.mars": ["planet", "#d2724a", 18.0],
	"sol": ["star", "#ffcf4d", 32.0], "sol.jupiter": ["bands", "#d9ab7c", 33.0], "sol.saturn": ["ring", "#e6cb92", 26.0], "sol.uranus": ["planet", "#9ad9dc", 24.0],
	"sol.mercury": ["planet", "#a99a8c", 14.0], "sol.ceres": ["planet", "#9c9a94", 10.0], "sol.haumea": ["egg", "#e6e2da", 13.0], "sol.makemake": ["planet", "#c98d6b", 12.0],
	"sol.eris": ["planet", "#dfe3e6", 13.0], "gaiabh1": ["hole", "#ffd98a", 13.0],
	"sol.neptune": ["planet", "#5b83e0", 24.0], "sol.pluto": ["planet", "#cdb29a", 14.0], "proxima": ["star", "#ff8a5c", 17.0], "sirius": ["star", "#dbe8ff", 27.0],
	"tauceti": ["star", "#ffe09a", 21.0], "altair": ["star", "#f3f6ff", 24.0], "vega": ["star", "#cfe0ff", 27.0], "trappist1": ["star", "#ff7d55", 15.0], "kepler16": ["pair", "#ffb765", 20.0],
	"pleiades": ["swarm", "#bcd6ff", 13.0], "polaris": ["star", "#fff2cc", 29.0], "betelgeuse": ["star", "#ff9360", 36.0], "psr1257": ["beam", "#bfe2ff", 12.0],
	"cygx1": ["hole", "#8fc4ff", 17.0], "sgra": ["hole", "#ffb268", 22.0], "andromeda": ["galaxy", "#e8dcff", 33.0], "m87": ["hole", "#ff9a4d", 27.0],
}

signal arrived

var spots: Array = []
var shown: Array = [0.0, 0.0]      ## 로켓이 지금 그려지는 칸(소수)
var _goal: Array = [0, 0]
var _time := 0.0
var _busy := false


func setup(places: Array, area: Vector2) -> Control:
	spots = places
	custom_minimum_size = area
	size = area
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	return self


func place(at: Array) -> void:
	shown = [float(at[0]), float(at[1])]
	_goal = at.duplicate()


## 로켓을 한 칸씩 보낸다. 다 가면 arrived 를 알린다.
func fly(at: Array) -> void:
	_goal = at.duplicate()
	_busy = true


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()
	if not _busy:
		return
	for who: int in range(2):
		var gap := float(_goal[who]) - float(shown[who])
		if absf(gap) < 0.001:
			continue
		var before := floorf(float(shown[who]) + 0.001)
		shown[who] = move_toward(shown[who], float(_goal[who]), delta * 2.6)
		if floorf(float(shown[who]) + 0.001) > before:
			Sfx.play("hop", 0.8, 1.0 + 0.04 * float(shown[who]))
		return              # 왼쪽이 다 간 다음에 오른쪽이 간다
	_busy = false
	arrived.emit()


func rows() -> int:
	return ceili(spots.size() / float(COLUMNS))


## 칸의 자리. 맨 아랫줄 왼쪽이 지구, 한 줄마다 방향을 바꾸며 올라간다.
func spot(index: int) -> Vector2:
	var row := index / COLUMNS
	var column := index % COLUMNS
	if row % 2 == 1:
		column = COLUMNS - 1 - column
	var step := Vector2((size.x - 150.0) / (COLUMNS - 1), (size.y - 178.0) / maxf(rows() - 1, 1.0))
	return Vector2(75.0 + column * step.x, size.y - 100.0 - row * step.y - sin(column * 1.1 + row) * 9.0)


func _between(where: float) -> Vector2:
	var low := clampi(floori(where), 0, spots.size() - 1)
	var part := where - low
	var here := spot(low)
	if part < 0.001:
		return here
	return here.lerp(spot(mini(low + 1, spots.size() - 1)), part) - Vector2(0, 46.0 * 4.0 * part * (1.0 - part) * 0.6)


static func far_words(ly: float) -> String:
	return Say.t("빛으로 %s") % PlaceSheet.span_text(ly * YEAR)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Ui.NIGHT)
	for star: int in range(90):
		# 배경 별은 늘 같은 자리에 찍는다
		var at := Vector2(fposmod(star * 397.13, size.x), fposmod(star * 211.77 + star * star * 3.1, size.y))
		draw_circle(at, 1.0 + (star % 3) * 0.5, Color(Ui.PAPER, 0.16 + 0.1 * (star % 4)))
	for index: int in range(spots.size() - 1):
		var passed: bool = index < maxf(shown[0], shown[1])
		draw_dashed_line(spot(index), spot(index + 1), Color(Ui.STAR if passed else Ui.PAPER, 0.75 if passed else 0.34), 3.0, 10.0, true, false)
	for index: int in range(spots.size()):
		_draw_place(index)
	_legend()
	var together := absf(float(shown[0]) - float(shown[1])) < 0.02
	for who: int in range(2):
		var side := (-1.0 if who == 0 else 1.0) * (17.0 if together else 0.0)
		var bob := 0.0 if Settings.value("calm") else sin(_time * 2.6 + who * 1.7) * 3.0
		_draw_rocket(_between(shown[who]) + Vector2(side, -34.0 + bob), who)


func _draw_place(index: int) -> void:
	var place_: Dictionary = spots[index]
	var look: Array = LOOKS.get(place_["id"], ["planet", "#c9cdd3", 20.0])
	var at := spot(index)
	var color := Color(str(look[1]))
	var big: float = look[2]
	draw_circle(at, maxf(big, 20.0) + 6.0, Ui.NIGHT, true, -1.0, true)
	match str(look[0]):
		"star":
			for ring: int in range(3):
				draw_circle(at, big * (1.35 - ring * 0.14), Color(color, 0.12), true, -1.0, true)
			draw_circle(at, big * 0.82, color, true, -1.0, true)
		"pair":
			draw_circle(at + Vector2(-9, 3), big * 0.8, color, true, -1.0, true)
			draw_circle(at + Vector2(15, -9), big * 0.42, Color("#ff8a5c"), true, -1.0, true)
		"swarm":
			for spark: Array in [[-17, -6, 0.6], [-6, 5, 0.75], [4, -9, 0.7], [10, 6, 1.0], [20, -4, 0.55], [-13, 12, 0.5], [21, 11, 0.5]]:
				draw_circle(at + Vector2(spark[0], spark[1]), big * 0.62 * float(spark[2]), color, true, -1.0, true)
		"beam":
			var way := Vector2.from_angle(_time * (0.0 if Settings.value("calm") else 1.4) + 0.6)
			draw_line(at - way * 34.0, at + way * 34.0, Color(color, 0.55), 7.0, true)
			draw_circle(at, big, color, true, -1.0, true)
		"egg":
			_draw_oval(at, Vector2(big * 1.5, big * 0.85), color, 0.4)
		"hole":
			_draw_ring(at, big * 1.7, color, -0.25, 6.0)
			draw_circle(at, big * 0.85, Color("#02040a"), true, -1.0, true)
			draw_arc(at, big * 0.95, 0, TAU, 48, color, 3.0, true)
		"galaxy":
			for ring: int in range(5):
				_draw_oval(at, Vector2(big * (1.25 - ring * 0.22), big * (0.5 - ring * 0.07)), Color(color, 0.18 + ring * 0.12), -0.42)
		_:
			draw_circle(at, big, color, true, -1.0, true)
			if look[0] == "bands":
				for band: float in [-0.42, 0.02, 0.44]:
					var half := sqrt(maxf(1.0 - band * band, 0.0)) * big
					draw_line(at + Vector2(-half, band * big), at + Vector2(half, band * big), color.darkened(0.22), big * 0.17, true)
			if place_["id"] == "sol.earth":
				for land: Array in [[-8, -7, 9], [7, 3, 8], [-4, 11, 6]]:
					draw_circle(at + Vector2(land[0], land[1]), land[2], Color("#7cc27a"), true, -1.0, true)
			# 그늘진 쪽: 둥근 달처럼 한쪽을 어둡게
			var dark := PackedVector2Array()
			for step: int in range(25):
				dark.append(at + Vector2.from_angle(-PI * 0.32 + PI * step / 24.0) * big)
			for step: int in range(25):
				var turn := -PI * 0.32 + PI * (24 - step) / 24.0
				dark.append(at + Vector2.from_angle(PI * 0.18) * -big * 0.28 + Vector2.from_angle(turn) * big * 0.96)
			draw_colored_polygon(dark, Color(Ui.NIGHT, 0.3))
			if look[0] == "ring":
				_draw_ring(at, big * 1.75, Color("#f4dfae"), -0.3, 5.0)
	var under := at + Vector2(0, maxf(big, 20.0) + 21.0)
	for line: String in _halves(str(place_["name"]) if index > 0 else Say.t("지구")):
		_words(line, under, Ui.BODY, Ui.PAPER, "bold")
		under.y += 25.0
	if index > 0:
		_words(PlaceSheet.span_text(float(place_["ly"]) * YEAR), under, Ui.SMALL, Ui.PAPER_EDGE, "text")


## 지도에는 시간만 적고, 그것이 무엇인지는 길이 닿지 않는 왼쪽 위 빈칸에 한 번만 적는다.
func _legend() -> void:
	var words := Say.t("별 아래 시간은 그 빛이 지구에 오는 데 걸리는 시간이에요.")
	Say.drawn(words)
	draw_multiline_string(Ui.font("text"), Vector2(24.0, 24.0 + Ui.font("text").get_ascent(Ui.SMALL)), words, HORIZONTAL_ALIGNMENT_LEFT, _cell() - 6.0, Ui.SMALL, 6, Ui.PAPER_EDGE,
		TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE)


func _cell() -> float:
	return (size.x - 150.0) / (COLUMNS - 1) - 8.0


## 한 칸보다 긴 이름은 가운데에 가까운 빈칸에서 두 줄로 나눈다.
func _halves(words: String) -> Array:
	words = words.replace(" (M31)", "")
	if not words.contains(" ") or Ui.font("bold").get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.BODY).x <= _cell():
		return [words]
	var best := words.find(" ")
	var next := best
	while next >= 0:
		if absi(next * 2 - words.length()) < absi(best * 2 - words.length()):
			best = next
		next = words.find(" ", next + 1)
	return [words.left(best), words.substr(best + 1)]


func _words(words: String, at: Vector2, high: int, color: Color, kind: String) -> void:
	Say.drawn(words)
	var font := Ui.font(kind)
	high = Ui.fitted(words, kind, high, _cell())
	var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, high).x
	var base := at + Vector2(-wide * 0.5, (font.get_ascent(high) - font.get_descent(high)) * 0.5)
	draw_string_outline(font, base, words, HORIZONTAL_ALIGNMENT_LEFT, -1, high, 8, Ui.NIGHT)
	draw_string(font, base, words, HORIZONTAL_ALIGNMENT_LEFT, -1, high, color)


func _draw_oval(at: Vector2, half: Vector2, color: Color, turn: float) -> void:
	var points := PackedVector2Array()
	for step: int in range(36):
		points.append(at + (Vector2.from_angle(TAU * step / 36.0) * half).rotated(turn))
	draw_colored_polygon(points, color)


func _draw_ring(at: Vector2, reach: float, color: Color, turn: float, thick: float) -> void:
	var points := PackedVector2Array()
	for step: int in range(49):
		var angle := TAU * step / 48.0
		points.append(at + (Vector2(cos(angle), sin(angle) * 0.3) * reach).rotated(turn))
	draw_polyline(points, color, thick, true)


## 자리 색을 칠한 작은 로켓. 왼쪽은 별, 오른쪽은 마름모 창을 달아 색을 가리지 못해도 알아본다.
func _draw_rocket(at: Vector2, who: int) -> void:
	var ink: Color = Seats.INKS[who]
	var flying := absf(float(shown[who]) - float(_goal[who])) > 0.01
	if flying or fmod(_time, 1.6) < 0.8:
		var long := 15.0 + (9.0 * absf(sin(_time * 22.0)) if flying else 0.0)
		draw_colored_polygon(PackedVector2Array([at + Vector2(-6, 18), at + Vector2(6, 18), at + Vector2(0, 18.0 + long)]), Ui.STAR)
	draw_colored_polygon(PackedVector2Array([at + Vector2(-17, 21), at + Vector2(-10, 0), at + Vector2(10, 0), at + Vector2(17, 21)]), ink.darkened(0.25))
	var hull := PackedVector2Array()
	for step: int in range(21):
		var part := step / 20.0
		hull.append(at + Vector2(-13.0 * sin(PI * pow(part, 0.75) * 0.72 + 0.02), -30.0 + 48.0 * part))
	for step: int in range(21):
		var part := 1.0 - step / 20.0
		hull.append(at + Vector2(13.0 * sin(PI * pow(part, 0.75) * 0.72 + 0.02), -30.0 + 48.0 * part))
	draw_colored_polygon(hull, Ui.PAPER)
	hull.append(hull[0])
	draw_polyline(hull, ink, 4.0, true)
	draw_circle(at + Vector2(0, -3), 8.0, ink, true, -1.0, true)
	if who == 0:
		draw_colored_polygon(Stamp.star_points(at + Vector2(0, -3), 6.0), Ui.PAPER)
	else:
		var middle := at + Vector2(0, -3)
		draw_colored_polygon(PackedVector2Array([middle + Vector2(0, -6), middle + Vector2(4, 0), middle + Vector2(0, 6), middle + Vector2(-4, 0)]), Ui.PAPER)
