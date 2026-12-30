extends Control
## 주소가 지워진 봉투. 이웃이 크레파스로 그린 그림과 그곳 글자가 얼룩 사이로 조금 남아 있다.
## clean 이 0 이면 얼룩투성이, 1 이면 얼룩이 걷히고 받는 이의 이름과 도장이 보인다. 얼룩은 봉투가 지나온 곳에 따라 모양이 다르다.
## 얼룩의 자리는 편지마다 정해져 있어서 늘 같은 봉투로 보인다.

const Say := preload("res://src/core/say.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Crayon := preload("res://scenes/ui/crayon.gd")
const Ink := preload("res://scenes/ui/ink.gd")
const Doodles := preload("res://src/content/doodles.gd")
const Alien := preload("res://src/content/alien.gd")
const AlienScript := preload("res://scenes/ui/alien_script.gd")
const LostMail := preload("res://src/content/lost_mail.gd")

const WIDE := Vector2(520, 300)
const CARD := Vector2(506, 284)
const RIM := 9.0
const STEP := 30.0
const PICTURE := Rect2(34, 74, 184, 164)       ## 그림이 있는 자리
const ADDRESS := Rect2(250, 122, 232, 124)     ## 받는 이가 적혀 있던 자리
const SEAL := Vector2(424, 78)                 ## 도장이 찍히는 자리
const PEN := Color("#3a4a78")                  ## 펜으로 쓴 글씨
const SOOT := Color("#4b3527")

var clean := 0.0:              ## 얼룩이 얼마나 걷혔는가
	set(value):
		clean = value
		if _word != null:
			_word.modulate.a = _word_alpha()
		queue_redraw()
var pressed_seal := 1.0:       ## 도장이 내려온 만큼(0 은 아직 위에 있다)
	set(value):
		pressed_seal = value
		queue_redraw()
var _letter: Dictionary = {}
var _times := 1.0
var _word: Control
var _shown: Dictionary = {}
var _to := ""
var _place := ""
var _seed := 0
var _ink := Ink.new()          ## 그림과 얼룩을 모아 한 번에 그린다. 얼룩 하나가 획 수백 개라 따로 그리면 휴대폰이 힘들다


## wrong: 여태 엉뚱한 곳에 보여 준 횟수. 그만큼 단서가 늘어 있다
func setup(session: RefCounted, letter: Dictionary, wrong: int = 0, times: float = 1.0) -> Control:
	_letter = letter
	_times = times
	_seed = str(letter["id"]).hash() & 0xFFFF
	_shown = LostMail.clues(letter, wrong)
	var place: String = letter["to"]
	_to = session.worlds.neighbour(place, int(letter["index"]))["name"]
	_place = session.catalog.short_name(place)
	custom_minimum_size = WIDE * times
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var first: Dictionary = session.worlds.neighbour(place, 0)
	_word = AlienScript.new().setup(str(first.get("song", first["word"])), Alien.tongue(place), 42.0 * times, PEN)
	_word.position = (ADDRESS.position + Vector2(10, 0)) * times
	add_child(_word)
	clean = clean
	return self


## 얼룩을 걷고 받는 이의 도장을 찍는다
func restore(seconds: float = 1.1) -> Tween:
	pressed_seal = 0.0
	var tween := create_tween()
	tween.tween_property(self, "clean", 1.0, seconds).set_trans(Tween.TRANS_SINE)
	tween.tween_property(self, "pressed_seal", 1.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	return tween


func _word_alpha() -> float:
	return 1.0 if _shown.get("word", false) else clean


func _draw() -> void:
	draw_set_transform(Vector2(5, 6) * _times, 0.0, Vector2.ONE * _times)
	draw_rect(Rect2(Vector2(3, 5), CARD), Color(Ui.NIGHT, 0.20))
	draw_rect(Rect2(Vector2.ZERO, CARD), Ui.STAMP_PAPER)
	Crayon.airmail(_ink, CARD, RIM, STEP)
	var font := Ui.font("letter")
	var sender: String = Say.t("%s 보냄") % _letter["from"]          # 보낸 이도 단서라서, 말이 길면 줄여서라도 끝까지 적는다
	draw_string(font, Vector2(34, 52), sender, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.fitted(sender, "letter", 25, SEAL.x - 78.0), Color(PEN, 0.85))
	_draw_picture()
	_ink.flush(self)
	_draw_address(font)
	if clean < 1.0:
		_stain(1.0 - clean)
		_ink.within = Rect2(Vector2.ZERO, CARD)
		_ink.flush(self)
		_ink.within = Rect2()
	if clean >= 1.0:
		_draw_seal(font)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _line(from: Vector2, to: Vector2, color: Color, wide: float) -> void:
	_ink.line(PackedVector2Array([from, to]), color, wide)


func _draw_picture() -> void:
	var lines: Array = Doodles.of(_letter["to"]).get("lines", [])
	var ink: Color = Crayon.STICKS[_seed % Crayon.STICKS.size()]
	var seen: float = _shown["doodle"]
	var at := PICTURE.get_center()
	var fit := PICTURE.size - Vector2(24, 22)
	if seen < 1.0 and clean > 0.0:
		Crayon.doodle(_ink, lines, at, fit, Color(ink, clean), 6.0, 3)
	if seen > 0.0:
		Crayon.doodle(_ink, lines, at, fit, ink, 6.0, 3, seen)


func _draw_address(font: Font) -> void:
	for row: int in range(2):
		var y := ADDRESS.position.y + 84.0 + row * 36.0
		_line(Vector2(ADDRESS.position.x + 6.0, y), Vector2(ADDRESS.end.x - 8.0, y), Color(Ui.PAPER_EDGE, 0.8), 1.6)
	_ink.flush(self)
	if clean > 0.0:
		for row: int in range(2):
			var words: String = [_place, Say.t("%s에게") % _to][row]
			var high := 28
			while high > 16 and font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, high).x > ADDRESS.size.x - 20.0:
				high -= 1
			draw_string(font, Vector2(ADDRESS.position.x + 10.0, ADDRESS.position.y + 78.0 + row * 36.0), words, HORIZONTAL_ALIGNMENT_LEFT, -1, high, Color(PEN, clean))


## 받는 이의 도장: 동그란 테 둘과 별, 물결 소인
func _draw_seal(_font: Font) -> void:
	var grow := lerpf(1.9, 1.0, pressed_seal)
	var red := Color(Ui.POSTBOX, 0.86 * clampf(pressed_seal * 1.4, 0.0, 1.0))
	draw_arc(SEAL, 40.0 * grow, 0.0, TAU, 48, red, 4.0, true)
	draw_arc(SEAL, 32.0 * grow, 0.0, TAU, 48, red, 1.8, true)
	var star := PackedVector2Array()
	for index: int in range(10):
		star.append(SEAL + Vector2.from_angle(-PI * 0.5 + index * PI / 5.0) * (17.0 if index % 2 == 0 else 7.4) * grow)
	draw_colored_polygon(star, red)
	for row: int in range(4):
		var wave := PackedVector2Array()
		for index: int in range(19):
			wave.append(Vector2(SEAL.x - 48.0 * grow - index * 5.2, SEAL.y - 18.0 + row * 12.0 + sin(index * 0.9) * 3.0))
		draw_polyline(wave, Color(red, red.a * 0.8), 2.4, true)


# ───────────────────────── 얼룩 ─────────────────────────

func _stain(left: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed
	var spots: Array = [ADDRESS]              # 얼룩이 앉는 자리
	if _shown["doodle"] < 1.0:
		spots.append(PICTURE if _shown["doodle"] == 0.0 else Rect2(PICTURE.get_center().x, PICTURE.position.y, PICTURE.size.x * 0.5, PICTURE.size.y))
	for number: int in range(spots.size()):
		var area: Rect2 = spots[number]
		# 글자가 보이면 그 줄은 비켜서 앉는다
		if number == 0 and _shown["word"]:
			area = Rect2(area.position + Vector2(0, 54), area.size - Vector2(0, 54))
		call("_" + str(_letter["stain"]), area, left, rng)


## 읽을 수 없게 뭉개진 글씨의 자국
func _smudge(area: Rect2, left: float, rng: RandomNumberGenerator, ink: Color) -> void:
	for index: int in range(int(area.get_area() / 1500.0)):
		var at := area.position + Vector2(rng.randf() * area.size.x, rng.randf() * area.size.y)
		var wide := rng.randf_range(12.0, 30.0)
		for ring: int in range(3):
			_blob(at, wide * (1.0 - ring * 0.24), Color(ink, ink.a * left * 0.34), rng.randi() % 97)


## 물방울처럼 울퉁불퉁한 얼룩
func _blob(at: Vector2, radius: float, color: Color, shake: int, flat: float = 0.72) -> void:
	var points := PackedVector2Array()
	for index: int in range(22):
		var angle := TAU * index / 22.0
		var far := radius * (1.0 + sin(angle * 3.0 + shake) * 0.13 + sin(angle * 5.0 + shake * 1.7) * 0.09)
		points.append(at + Vector2(cos(angle), sin(angle) * flat) * far)
	_ink.blob(at, points, color)


## 까끌까끌한 달 먼지에 문질러졌다
func _dust(area: Rect2, left: float, rng: RandomNumberGenerator) -> void:
	_smudge(area, left, rng, Color("#8a8f9a"))
	for index: int in range(9):
		var from := area.position + Vector2(rng.randf_range(0.0, 0.5) * area.size.x, (index + 0.5) / 9.0 * area.size.y)
		var to := from + Vector2(rng.randf_range(0.35, 0.6) * area.size.x, rng.randf_range(-10.0, 10.0))
		_line(from, to, Color(PEN, 0.22 * left), rng.randf_range(4.0, 11.0))
	for index: int in range(int(area.get_area() / 90.0)):
		var at := area.position - Vector2(14, 12) + Vector2(rng.randf(), rng.randf()) * (area.size + Vector2(28, 24))
		_ink.dot(at, rng.randf_range(0.8, 2.6), Color(Color("#6d7380"), rng.randf_range(0.3, 0.85) * left))


## 황산 구름에 색이 빠졌다. 가장자리에 누런 테가 남는다
func _acid(area: Rect2, left: float, rng: RandomNumberGenerator) -> void:
	_smudge(area, left, rng, Color("#cdbb74"))
	for index: int in range(int(area.get_area() / 2600.0) + 3):
		var at := area.position + Vector2(rng.randf(), rng.randf()) * area.size
		var wide := rng.randf_range(16.0, 38.0)
		_blob(at, wide, Color(Color("#a98a3a"), 0.5 * left), index * 7)
		_blob(at, wide - 3.0, Color(Color("#f4efd2"), 0.96 * left), index * 7)


## 바람에 이쪽저쪽으로 쓸렸다
func _smear(area: Rect2, left: float, rng: RandomNumberGenerator) -> void:
	_smudge(area, left, rng, Color(PEN, 0.7))
	for index: int in range(16):
		var y := area.position.y + (index + rng.randf()) / 16.0 * area.size.y
		var line := PackedVector2Array()
		var from := area.position.x - rng.randf_range(0.0, 16.0)
		var long := area.size.x * rng.randf_range(0.55, 1.05)
		for step: int in range(16):
			var part := step / 15.0
			line.append(Vector2(from + part * long, y + sin(part * 5.0 + index) * 6.0))
		if index % 2 == 0:
			line.reverse()
		_ink.line(line, Color(PEN, rng.randf_range(0.16, 0.42) * left), rng.randf_range(3.0, 9.0))


## 메탄 비에 젖어 흘러내렸다
func _rain(area: Rect2, left: float, rng: RandomNumberGenerator) -> void:
	_smudge(area, left, rng, Color(PEN, 0.75))
	for index: int in range(18):
		var x := area.position.x + (index + rng.randf()) / 18.0 * area.size.x
		var top := area.position.y + rng.randf_range(0.05, 0.55) * area.size.y
		var end := minf(top + rng.randf_range(26.0, 92.0), CARD.y - 18.0)
		var color := Color(PEN, rng.randf_range(0.2, 0.46) * left)
		var wide := rng.randf_range(2.4, 6.0)
		_line(Vector2(x, top), Vector2(x + rng.randf_range(-2.0, 2.0), end), color, wide)
		_ink.dot(Vector2(x, end), wide * 0.85, color)
	for index: int in range(7):
		var at := area.position + Vector2(rng.randf(), rng.randf()) * area.size
		var ring := PackedVector2Array()
		var far := rng.randf_range(8.0, 20.0)
		for step: int in range(29):
			ring.append(at + Vector2.from_angle(TAU * step / 28.0) * far)
		_ink.line(ring, Color(Ui.AIRBLUE, 0.22 * left), 2.0)


## 뜨거운 낮에 그을렸다. 가운데는 까맣게 눌었다
func _burn(area: Rect2, left: float, rng: RandomNumberGenerator) -> void:
	for ring: int in range(5):
		for index: int in range(5):
			var at := area.position + Vector2((index + 0.5) / 5.0, 0.5 + sin(index * 2.1 + _seed) * 0.2) * area.size
			_blob(at, (area.size.y * 0.62 - ring * 9.0), Color(Color("#c08a4e").lerp(SOOT, ring / 4.0), 0.3 * left), index * 5, 0.86)
	for index: int in range(26):
		var at := area.position + Vector2(rng.randf(), rng.randf()) * area.size
		_blob(at, rng.randf_range(3.0, 11.0), Color(SOOT.darkened(0.45), rng.randf_range(0.4, 0.8) * left), index)


## 성에가 앉았다. 여섯 갈래 얼음꽃이 글자를 덮는다
func _frost(area: Rect2, left: float, rng: RandomNumberGenerator) -> void:
	_smudge(area, left, rng, Color("#a9c6e4"))
	for index: int in range(int(area.get_area() / 1700.0) + 5):
		var at := area.position + Vector2(rng.randf(), rng.randf()) * area.size
		var far := rng.randf_range(12.0, 27.0)
		_blob(at, far, Color(1, 1, 1, 0.5 * left), index, 1.0)
		var turn := rng.randf() * PI
		for arm: int in range(6):
			var way := Vector2.from_angle(turn + arm * PI / 3.0)
			_line(at, at + way * far, Color(Color("#5f8fc4"), 0.8 * left), 2.0)
			for side: float in [-1.0, 1.0]:
				var root := at + way * far * 0.55
				_line(root, root + way.rotated(side * PI / 3.0) * far * 0.34, Color(Color("#5f8fc4"), 0.8 * left), 1.6)


## 센 빛에 바랬다. 글씨가 있던 자리만 희미하게 남는다
func _bleach(area: Rect2, left: float, rng: RandomNumberGenerator) -> void:
	for ring: int in range(6):
		var patch := area.grow(16.0 - ring * 5.0)
		_ink.quad(PackedVector2Array([patch.position, Vector2(patch.end.x, patch.position.y), patch.end, Vector2(patch.position.x, patch.end.y)]), Color(Color("#f3e3b0"), 0.24 * left))
	for row: int in range(maxi(int(area.size.y / 34.0), 1)):
		var x := area.position.x + 8.0
		var y := area.position.y + 24.0 + row * 34.0
		while x < area.end.x - 26.0:
			var wide := rng.randf_range(12.0, 24.0)
			var scrawl := PackedVector2Array()
			for step: int in range(7):
				scrawl.append(Vector2(x + wide * step / 6.0, y + sin(step * 2.2 + x) * 7.0))
			_ink.line(scrawl, Color(Color("#b9a878"), 0.5 * left), 2.4)
			x += wide + rng.randf_range(6.0, 12.0)
