extends Control
## 지구와 그곳 사이를 다녀오는 빛. 지나간 시간의 비율 그대로 움직이므로, 달까지는 눈앞에서 가고 프록시마까지는 몇 해가 걸린다.
## 크레파스로 밤 도화지에 그린 그림이다. 두 곳 사이의 길은 늘 같은 길이로 그리고, 진짜 거리는 곁의 글이 알려 준다.

const Say := preload("res://src/core/say.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Settings := preload("res://src/ui/settings.gd")
const Crayon := preload("res://scenes/ui/crayon.gd")
const Doodles := preload("res://src/content/doodles.gd")

const SHEET := Color("#202c50")        ## 봉투가 돌아간 날의 그림과 같은 남색 도화지
const CHALK := Color("#e9e4d4")
const RATE := 0.16                     ## 크레파스 선이 새로 떨리는 틈(초)
const COLORS := {"sol.earth.moon": "#d8d5cb", "sol.venus": "#e6c27a", "sol.mars": "#cf6a43", "sol.mercury": "#a79a8c", "sol.jupiter": "#d9a27a", "sol.jupiter.io": "#e3c64e",
	"sol.jupiter.europa": "#c9dce6", "sol.saturn": "#e0c488", "sol.saturn.titan": "#dd9a45", "sol.uranus": "#9fd6da", "sol.neptune": "#4d7fd0", "sol.pluto": "#d9bfa6", "proxima.b": "#a8574f"}

var part := 0.0:                       ## 다녀오는 길 가운데 지나간 만큼(0~1). 반이면 막 닿은 때
	set(value):
		if absf(value - part) * size.x > 0.4:
			queue_redraw()
		part = value
var _place := ""
var _names: Array = []
var _time := 0.0


func setup(session: RefCounted, place: String, wide: Vector2) -> Control:
	_place = place
	_names = [session.catalog.short_name("sol.earth"), session.catalog.short_name(place)]
	custom_minimum_size = wide
	size = wide
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	return self


func _process(delta: float) -> void:
	if Settings.value("calm"):
		return
	var beat := int(_time / RATE)
	_time += delta
	if int(_time / RATE) != beat:
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), SHEET)
	var shake := int(_time / RATE) % 3
	for index: int in range(int(size.x / 26.0)):
		var spot := Vector2(fposmod(index * 97.3 + 31.0, size.x), fposmod(index * 61.7 + 17.0, size.y))
		draw_circle(spot, 1.2 + (index % 3) * 0.6, Color(CHALK, 0.3 + 0.12 * ((index + shake) % 3)), true, -1.0, true)
	var unit := size.y / 230.0
	var middle := size.y * 0.44
	var from := Vector2(110.0 * unit, middle)
	var to := Vector2(size.x - 110.0 * unit, middle)
	var start := from + Vector2(66.0 * unit, 0.0)
	var stop := to - Vector2(66.0 * unit, 0.0)
	var steps := int(start.distance_to(stop) / (26.0 * unit))
	for index: int in range(steps):
		var a := start.lerp(stop, (index + 0.15) / steps)
		Crayon.line(self, [a, start.lerp(stop, (index + 0.6) / steps)], Color(CHALK, 0.34), 2.4 * unit, index)
	var going := part < 0.5
	var at := start.lerp(stop, part * 2.0 if going else 2.0 - part * 2.0)
	if part > 0.0:                    # 빛이 지나온 자국. 돌아오는 길에는 그곳에서부터 다시 그린다
		Crayon.line(self, [start if going else stop, at], Ui.STAR, 5.0 * unit, shake)
	_ball(from, 48.0 * unit, Crayon.SEA, shake)
	for land: Array in [[-14, -14, 15], [16, 6, 13], [-6, 24, 9]]:
		Crayon.disc(self, from + Vector2(land[0], land[1]) * unit, land[2] * unit, Crayon.GRASS, 5.0 * unit, 4.0 * unit, 5)
	if _place == "proxima.b":
		Crayon.disc(self, to + Vector2(76.0, -58.0) * unit, 20.0 * unit, Color("#e2603f"), 5.0 * unit, 4.0 * unit, shake)
	if _place == "sol.saturn":
		draw_set_transform(to, -0.3, Vector2(1.0, 0.3))
		draw_arc(Vector2.ZERO, 74.0 * unit, 0, TAU, 64, Color("#cbb894"), 9.0 * unit, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_ball(to, 48.0 * unit, Color(COLORS[_place]), shake)
	Crayon.doodle(self, Doodles.of(_place).get("lines", []), to, Vector2(50, 50) * unit, Color(Ui.NIGHT, 0.75), 3.6 * unit, 3)
	for side: int in range(2):
		var font: Font = Ui.font("title")
		var high := int(26.0 * unit)
		var wide := font.get_string_size(_names[side], HORIZONTAL_ALIGNMENT_LEFT, -1, high).x
		var x := clampf([from.x, to.x][side] - wide * 0.5, 12.0, size.x - wide - 12.0)
		draw_string(font, Vector2(x, size.y - 24.0 * unit), _names[side], HORIZONTAL_ALIGNMENT_LEFT, -1, high, CHALK)
	if part > 0.0 and part < 1.0:
		_letter(at, unit, going, shake)


func _ball(at: Vector2, radius: float, color: Color, shake: int) -> void:
	draw_circle(at, radius, color.darkened(0.12), true, -1.0, true)
	Crayon.disc(self, at, radius * 0.9, color, radius * 0.13, radius * 0.1, shake)


## 빛나는 봉투. 돌아올 때는 답장이라 하트로 봉한다
func _letter(at: Vector2, unit: float, going: bool, shake: int) -> void:
	for ray: int in range(8):
		var way := Vector2.from_angle(TAU * ray / 8.0 + 0.2 * shake)
		Crayon.line(self, [at + way * 38.0 * unit, at + way * (50.0 + 5.0 * ((ray + shake) % 2)) * unit], Ui.STAR, 3.0 * unit, ray + shake)
	draw_set_transform(at, -0.1 if going else 0.1, Vector2.ONE * unit)
	draw_rect(Rect2(-28, -19, 56, 38), Ui.STAMP_PAPER)
	draw_rect(Rect2(-28, -19, 56, 38), Ui.INK, false, 2.0, true)
	draw_polyline(PackedVector2Array([Vector2(-28, -19), Vector2(0, 5), Vector2(28, -19)]), Ui.INK, 2.0, true)
	if going:
		draw_circle(Vector2(0, 4), 5.5, Ui.POSTBOX, true, -1.0, true)
	else:
		draw_circle(Vector2(-3, 2), 3.6, Ui.POSTBOX, true, -1.0, true)
		draw_circle(Vector2(3, 2), 3.6, Ui.POSTBOX, true, -1.0, true)
		draw_colored_polygon(PackedVector2Array([Vector2(-6.4, 3.4), Vector2(6.4, 3.4), Vector2(0, 11)]), Ui.POSTBOX)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
