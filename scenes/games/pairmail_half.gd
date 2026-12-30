extends Control
## 반으로 찢어진 봉투의 한쪽. 왼쪽 것은 왼쪽 자리, 오른쪽 것은 오른쪽 자리가 쥔다.
## 분류 담당의 쪽에는 단서와 우표 서랍이, 배달 담당의 쪽에는 우표를 붙일 세 칸이 있다. 역할은 통마다 바뀐다.
## 그림은 바뀔 때만 다시 그린다. 누르는 자리는 pick_at() 으로 놀이가 묻는다.

const Say := preload("res://src/core/say.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Stamp := preload("res://scenes/ui/stamp.gd")
const Art := preload("res://scenes/games/pairmail_art.gd")
const Mail := preload("res://src/content/pairmail.gd")
const Seats := preload("res://scenes/games/seats.gd")

const KEYS := ["face", "home", "thing"]
const PAD := 20.0
const HEAD := 42.0
const RIM := 9.0                       ## 줄무늬 테두리의 폭
const SEAL := 74.0                     ## 반쪽 소인의 반지름

var who := 0
var mail: RefCounted
var names: Dictionary = {}             ## 고향의 이름 {id: 이름}
var title := ""                        ## 이 쪽을 쥔 사람과 맡은 일
var closed := false                    ## 다른 기기의 친구가 쥔 단서. 내용은 보이지 않는다
var easy := false
var words := 18                        ## 우표 이름의 글자 크기
var told := ""                         ## 지금 할 일 한 줄. 두 쪽이 붙은 다음에는 편지의 글
var address := ""                      ## 받는 이. 두 쪽이 붙으면 보인다
var cursor := Vector2i(-1, -1)         ## 글쇠로 고르는 자리(칸, 줄)
var shaking: Dictionary = {}           ## 어긋난 칸 {key: 남은 초}
var flying: Dictionary = {}            ## 아직 날아가는 중이라 칸에 그리지 않는 우표 {key: true}
var stamped := false                   ## 도장 반쪽이 찍혔는가
var other_stamped := false
var asks_seal := false                 ## 도장 자리를 보일 때인가
var joined := false                    ## 두 쪽이 붙었는가
var turned := 0.0                      ## 역할이 바뀌어 이번에는 이쪽이 고른다고 테두리를 밝히는 남은 시간(초)


func setup(seat: int) -> Control:
	who = seat
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	return self


func sorting() -> bool:
	return mail.sorter() == who


func _process(delta: float) -> void:
	if shaking.is_empty() and turned <= 0.0:
		return
	turned = maxf(turned - delta, 0.0)
	for key: String in shaking.keys():
		shaking[key] -= delta
		if shaking[key] <= 0.0:
			shaking.erase(key)
	queue_redraw()


# ───────────────────────── 자리 ─────────────────────────

## 봉투가 찢어진 쪽의 x
func _tear() -> float:
	return size.x if who == 0 else 0.0


## 분류 담당 서랍의 줄들 [{key, y, high, side, clue: Rect2, x}]
func lines() -> Array:
	var out: Array = []
	var rows: Array = KEYS.filter(func(key: String) -> bool: return key in mail.rows())
	var top := PAD + HEAD
	var each := (size.y - top - PAD * 0.6) / 2.0
	for number: int in range(rows.size()):
		var many: int = mail.drawer(rows[number]).size()
		var side := minf(each - words - 14.0, (size.x * 0.66 - PAD) / 6.0 - 8.0)
		var y: float = top + each * (float(number) if rows.size() > 1 else 0.5)
		var wide := (side + 8.0) * 6.0
		out.append({"key": rows[number], "y": y, "high": each, "side": side, "x": size.x - PAD - 6.0 - wide, "many": many,
				"clue": Rect2(PAD + 6.0, y, size.x - PAD * 2.0 - 24.0 - wide, each - 10.0)})
	return out


func pick_rect(line: Dictionary, slot: int) -> Rect2:
	return Rect2(line["x"] + slot * (line["side"] + 8.0), line["y"] + 2.0, line["side"], line["side"])


## 이 쪽의 좌표로 누른 자리에 있는 우표 [칸, 고른 것]. 없으면 빈 배열
func pick_at(at: Vector2) -> Array:
	if closed or not sorting() or asks_seal or joined:
		return []
	for line: Dictionary in lines():
		for slot: int in range(line["many"]):
			var area := pick_rect(line, slot)
			area.size.y += words + 10.0
			if area.grow(4.0).has_point(at):
				return [line["key"], mail.drawer(line["key"])[slot]]
	return []


## 배달 담당의 우표 칸
func slot_rect(key: String) -> Rect2:
	var side := minf(size.y - PAD * 2.0 - HEAD - words - 22.0, (size.x * 0.6 - PAD) / 3.0 - 16.0)
	var x := PAD + 14.0 if who == 0 else size.x - PAD - 14.0 - (side + 16.0) * 3.0 + 16.0
	return Rect2(x + KEYS.find(key) * (side + 16.0), PAD + HEAD + 6.0, side, side)


func seal_at() -> Vector2:
	return Vector2(_tear(), size.y * 0.54)


## 분류 담당과 배달 담당이 지금 할 일을 읽는 자리.
func words_room(sorter: bool) -> Rect2:
	# 먼저 찍은 반쪽에는 소인의 물결 네 줄(반지름에서 98만큼)까지 자리를 내어 준다.
	var margin := SEAL + 112.0 if stamped else SEAL + 26.0
	if sorter:
		var side := PAD + 14.0
		return Rect2(side if who == 0 else margin, PAD + HEAD, size.x - side - margin, size.y - PAD * 2.0 - HEAD)
	var first := slot_rect("face")
	var last := slot_rect("thing")
	var left := last.end.x + 22.0 if who == 0 else (margin if asks_seal else PAD + 10.0)
	var right := size.x - (margin if asks_seal else PAD) if who == 0 else first.position.x - 22.0
	return Rect2(left, first.position.y - 4.0, right - left, first.size.y + words + 8.0)


# ───────────────────────── 그리기 ─────────────────────────

func _draw() -> void:
	if mail == null:
		return
	_draw_paper()
	if not joined:
		draw_string(Ui.font("bold"), Vector2(PAD + 6.0, PAD + 24.0), title, HORIZONTAL_ALIGNMENT_LEFT, size.x - PAD * 2.0, Ui.BODY, Seats.INKS[who])
	if joined and who == 1:
		_draw_note()
	elif joined or mail.over():
		_draw_slots()
	elif sorting():
		if closed:
			_draw_back()
		elif asks_seal:
			_draw_told(words_room(true))
		else:
			_draw_drawer()
	else:
		_draw_slots()
	_draw_seal()
	if turned > 0.0:
		var glow := minf(turned / 0.5, 1.0) * (0.55 + 0.45 * absf(sin(turned * 4.0)))
		draw_rect(Rect2(Vector2.ZERO, size).grow(5.0), Color(Seats.INKS[who], glow), false, 9.0)


## 두 쪽을 맞대면 들어맞는 찢어진 금. 왼쪽 것과 오른쪽 것이 같은 셈을 쓴다
func _torn(step: int) -> float:
	return sin(step * 2.3) * 7.0 + sin(step * 5.1 + 1.0) * 5.0


func _draw_paper() -> void:
	var points := PackedVector2Array()
	var steps := 18
	if who == 0:
		points.append_array([Vector2(0, 0)])
		for step: int in range(steps + 1):
			points.append(Vector2(size.x + _torn(step), size.y * step / steps))
		points.append(Vector2(0, size.y))
	else:
		points.append_array([Vector2(size.x, 0), Vector2(size.x, size.y)])
		for step: int in range(steps, -1, -1):
			points.append(Vector2(_torn(step), size.y * step / steps))
	var shade := PackedVector2Array()
	for point: Vector2 in points:                 # 두 쪽이 붙은 금에는 그림자가 비치지 않는다
		shade.append(point + Vector2((14.0 if who == 1 else -14.0) if joined and absf(point.x - _tear()) < 20.0 else 0.0, 6))
	draw_colored_polygon(shade, Color(Ui.NIGHT, 0.28))
	draw_colored_polygon(points, Ui.STAMP_PAPER)
	# 항공 봉투의 줄무늬는 찢어지지 않은 세 변에만 있다
	var short := 0.0 if joined else 10.0
	var ends := [0.0, size.x - short] if who == 0 else [short, size.x]
	_stripes(Vector2(ends[0], 0), Vector2(ends[1], 0), Vector2(0, RIM))
	_stripes(Vector2(ends[0], size.y - RIM), Vector2(ends[1], size.y - RIM), Vector2(0, RIM))
	var edge := 0.0 if who == 0 else size.x - RIM
	_stripes(Vector2(edge, RIM), Vector2(edge, size.y - RIM), Vector2(RIM, 0))


func _stripes(from: Vector2, to: Vector2, thick: Vector2) -> void:
	var along := (to - from).normalized()
	var long := from.distance_to(to)
	var at := 4.0
	var turn := 0
	while at + 24.0 < long:
		var a := from + along * at
		draw_colored_polygon(PackedVector2Array([a + along * 7.0, a + along * 23.0, a + along * 16.0 + thick, a + thick]), Ui.POSTBOX if turn % 2 == 0 else Ui.AIRBLUE)
		at += 27.0
		turn += 1


func _draw_drawer() -> void:
	var number := 0
	for line: Dictionary in lines():
		var key: String = line["key"]
		_draw_clue(key, line["clue"])
		var list: Array = mail.drawer(key)
		var room := pick_rect(line, 0).size.x - 2.0
		var high := _even(list.slice(0, line["many"]).map(func(id: String) -> String: return _word(key, id)), room)
		for slot: int in range(line["many"]):
			var area := pick_rect(line, slot)
			var id: String = list[slot]
			var used: bool = mail.pasted.get(key, "") == id
			if cursor == Vector2i(slot, number):
				draw_style_box(Ui.outline(Seats.INKS[who], 0, 0, 5, Color(Seats.INKS[who], 0.10)), Rect2(area.position - Vector2(8, 8), area.size + Vector2(16, words + 23.0)))
			if used:
				for edge: Array in [[area.position, Vector2(area.end.x, area.position.y)], [Vector2(area.end.x, area.position.y), area.end], [area.end, Vector2(area.position.x, area.end.y)], [Vector2(area.position.x, area.end.y), area.position]]:
					draw_dashed_line(edge[0], edge[1], Ui.PAPER_EDGE, 2.5, 7.0)
			else:
				_stamp(area, key, id)
			_name(_word(key, id), Vector2(area.get_center().x, area.end.y + words * 0.5 + 6.0), room, Ui.INK_SOFT if used else Ui.INK, high)
		number += 1


## 단서 한 줄. 그림으로 보이거나, 읽고 생각할 글로 적혀 있다
func _draw_clue(key: String, area: Rect2) -> void:
	var picture: bool = mail.drawn(key, easy)
	var id: String = mail.answer(key)
	var room := area
	if picture:
		var side := minf(area.size.y - 14.0, 84.0)
		_smear(Rect2(area.position.x - 2.0, area.position.y + 2.0, side + 8.0, side + 8.0), 0.14)
		Art.paint(self, key, id, area.position + Vector2(2, 6), side, key != "home")
		room = Rect2(area.position.x + side + 16.0, area.position.y, area.size.x - side - 16.0, area.size.y)
	_letter(_clue(key, id), room)


func _clue(key: String, id: String) -> String:
	var told_: Dictionary = {"face": Mail.FACE_WORDS, "thing": Mail.THING_WORDS, "home": Mail.HOME_WORDS}[key]
	return Say.t(told_[id])


## 손글씨로 적힌 글을 칸 안에 맞춘다
func _letter(told_: String, room: Rect2, most: int = 27, ink: Color = Ui.INK) -> void:
	Say.drawn(told_)
	var kept := Ui.keep(told_)
	var font := Ui.font("letter")
	var high := Ui.penned(kept, room.size, most)
	var tall := font.get_multiline_string_size(kept, HORIZONTAL_ALIGNMENT_LEFT, room.size.x, high).y
	draw_multiline_string(font, Vector2(room.position.x, room.position.y + (room.size.y - tall) * 0.5 + font.get_ascent(high)), kept, HORIZONTAL_ALIGNMENT_LEFT, room.size.x, high, -1, ink)


## 다른 기기의 친구가 쥔 쪽은 접힌 뒷면만 보인다
func _draw_back() -> void:
	var flap := PackedVector2Array([Vector2(size.x * 0.12, PAD + HEAD), Vector2(size.x * 0.88, PAD + HEAD), Vector2(size.x * 0.5, size.y * 0.72)])
	draw_polyline(flap + PackedVector2Array([flap[0]]), Ui.PAPER_EDGE, 3.0, true)
	_draw_told(Rect2(PAD * 2.0, size.y * 0.72, size.x - PAD * 4.0, size.y * 0.2))


func _draw_told(area: Rect2) -> void:
	_letter(told, area, 30)


func _draw_slots() -> void:
	for key: String in Mail.ROUNDS[0]["known"] + ["home"]:
		var area := slot_rect(key)
		var off := Vector2(sin(shaking.get(key, 0.0) * 42.0) * 9.0 * minf(shaking.get(key, 0.0) * 2.0, 1.0), 0)
		var id: String = mail.pasted.get(key, "")
		if id.is_empty() or flying.has(key):
			var smudged: bool = key == mail.plan()["gap"] and not joined
			if smudged:
				_smear(area.grow(-6.0), 0.5)
			for edge: Array in [[area.position, Vector2(area.end.x, area.position.y)], [Vector2(area.end.x, area.position.y), area.end], [area.end, Vector2(area.position.x, area.end.y)], [Vector2(area.position.x, area.end.y), area.position]]:
				draw_dashed_line(edge[0], edge[1], Ui.INK_SOFT if not smudged else Ui.PAPER_EDGE, 2.5, 8.0)
			if not smudged:
				_faint(key, area)
		else:
			_stamp(Rect2(area.position + off, area.size), key, id)
		_name({"face": Say.t("얼굴"), "home": Say.t("고향"), "thing": Say.t("물건")}[key] if id.is_empty() or flying.has(key) else _word(key, id),
				Vector2(area.get_center().x + off.x, area.end.y + words * 0.5 + 8.0), area.size.x + 12.0, Ui.INK_SOFT if id.is_empty() else Ui.INK)
	if joined:
		return
	_draw_told(words_room(false))


## 두 쪽이 붙은 다음 오른쪽에 드러나는 편지 한 줄
func _draw_note() -> void:
	var room := Rect2(SEAL + 122.0, PAD + 14.0, size.x - SEAL - 122.0 - PAD * 2.0, size.y - PAD * 2.0 - 28.0)
	_letter(address, Rect2(room.position, Vector2(room.size.x, 48.0)), 32, Ui.AIRBLUE)
	_letter(told, Rect2(room.position + Vector2(0, 58.0), room.size - Vector2(0, 58.0)), 42)


## 빈 칸에 무엇이 붙을 자리인지 옅게 비친다
func _faint(key: String, area: Rect2) -> void:
	var center := area.get_center()
	var far := area.size.x * 0.26
	var ink := Color(Ui.INK_SOFT, 0.34)
	match key:
		"face":
			draw_arc(center, far, 0, TAU, 48, ink, 3.0, true)
			for side: float in [-1.0, 1.0]:
				draw_circle(center + Vector2(side * far * 0.36, -far * 0.16), 3.0, ink, true, -1.0, true)
			draw_arc(center, far * 0.5, 0.5, PI - 0.5, 16, ink, 3.0, true)
		"home":
			draw_arc(center, far * 0.8, 0, TAU, 48, ink, 3.0, true)
			draw_set_transform(center, -0.3, Vector2(1.0, 0.3))
			draw_arc(Vector2.ZERO, far * 1.35, 0, TAU, 48, ink, 4.0, true)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		"thing":
			draw_rect(Rect2(center - Vector2(far, far * 0.6), Vector2(far * 2.0, far * 1.5)), ink, false, 3.0)
			draw_line(center + Vector2(0, -far * 0.6), center + Vector2(0, far * 0.9), ink, 3.0)
			draw_line(center + Vector2(-far, 0), center + Vector2(far, 0), ink, 3.0)


## 번진 잉크 자국
func _smear(area: Rect2, dark: float) -> void:
	for blot: Array in [[0.36, 0.42, 0.34], [0.62, 0.36, 0.27], [0.56, 0.64, 0.33], [0.32, 0.68, 0.2], [0.76, 0.62, 0.17], [0.2, 0.26, 0.1], [0.86, 0.22, 0.07], [0.12, 0.82, 0.06]]:
		draw_circle(area.position + area.size * Vector2(blot[0], blot[1]), area.size.x * blot[2] * 0.72, Color(Ui.AIRBLUE, dark * 0.5), true, -1.0, true)


func _word(key: String, id: String) -> String:
	if key == "home":
		return str(names.get(id, id))
	return Say.t((Mail.FACE_NAMES if key == "face" else Mail.THING_NAMES)[id])


## 한 줄에 나란히 놓인 이름들의 글자 크기. 나눌 수 없는 가장 긴 이름에 맞춰서, 옆 이름과 크기가 같고 서로 붙지 않게 한다
func _even(all: Array, most: float) -> int:
	var high := words
	for told_: String in all:
		if halves(told_).size() == 1:
			high = mini(high, Ui.fitted(told_, "bold", words, most))
	return maxi(high, 13)


## 우표 밑의 이름. 한 줄에 맞추면 옆 이름보다 눈에 띄게 작아지는 긴 이름은 두 줄로 적는다
func _name(told_: String, at: Vector2, most: float, ink: Color, high: int = words) -> void:
	Say.drawn(told_)
	var one := Ui.fitted(told_, "bold", high, most)
	var pair := halves(told_)
	if one < high - 2 and pair.size() == 2:
		var two := mini(mini(high, words - 3), mini(Ui.fitted(pair[0], "bold", high, most), Ui.fitted(pair[1], "bold", high, most)))
		if two > one:
			_write(pair[0], at + Vector2(0, -two * 0.3), two, ink)
			_write(pair[1], at + Vector2(0, two * 0.62), two, ink)
			return
	_write(told_, at, maxi(one, 12), ink)


## 가운데에 가장 가까운 빈칸이나 붙임표에서 나눈 두 줄. 나눌 데가 없으면 그대로 한 줄
static func halves(told_: String) -> Array:
	var cut := -1
	for index: int in range(1, told_.length() - 1):
		if told_[index] in [" ", "-"] and (cut < 0 or absf(index - told_.length() * 0.5) < absf(cut - told_.length() * 0.5)):
			cut = index
	return [told_] if cut < 0 else [told_.left(cut + 1).strip_edges(), told_.substr(cut + 1)]


func _write(told_: String, at: Vector2, high: int, ink: Color) -> void:
	var font := Ui.font("bold")
	var wide := font.get_string_size(told_, HORIZONTAL_ALIGNMENT_LEFT, -1, high).x
	draw_string(font, at + Vector2(-wide * 0.5, high * 0.36), told_, HORIZONTAL_ALIGNMENT_LEFT, -1, high, ink)


func _stamp(area: Rect2, key: String, id: String) -> void:
	draw_stamp(self, area, key, id)


## 톱니 난 우표 한 장
static func draw_stamp(c: Control, area: Rect2, key: String, id: String) -> void:
	var edge := Stamp._perforated(area.size)
	var under := PackedVector2Array()
	var over := PackedVector2Array()
	for point: Vector2 in edge:
		under.append(point + area.position + Vector2(0, 2.5))
		over.append(point + area.position)
	c.draw_colored_polygon(under, Color(Ui.NIGHT, 0.22))
	c.draw_colored_polygon(over, Color("#ffffff"))
	var rim := area.size.x * 0.085
	if key != "home":
		c.draw_rect(area.grow(-rim), Color("#eef3f0"))
	Art.paint(c, key, id, area.position + Vector2(rim, rim), area.size.x - rim * 2.0)


## 찢어진 금에 걸쳐 찍는 소인의 반쪽. 두 쪽이 붙으면 하나의 소인이 된다
func _draw_seal() -> void:
	if not asks_seal and not joined:
		return
	var at := seal_at()
	var from := PI * 0.5 if who == 0 else -PI * 0.5
	if not stamped:
		for dash: int in range(9):
			draw_arc(at, SEAL, from + PI * dash / 9.0, from + PI * (dash + 0.55) / 9.0, 8, Seats.INKS[who], 3.5, true)
		return
	var ink := Color(Ui.POSTBOX, 0.9)
	draw_arc(at, SEAL, from, from + PI, 48, ink, 6.0, true)
	draw_arc(at, SEAL * 0.68, from, from + PI, 48, ink, 3.0, true)
	var whole := Stamp.star_points(at, SEAL * 0.42)
	var star := PackedVector2Array()          # 별은 가운데 금에서 정확히 반으로 갈린다
	for step: int in range(6):
		star.append(whole[(step + (5 if who == 0 else 0)) % 10])
	draw_colored_polygon(star, ink)
	for line: int in range(4):                # 물결 줄은 바깥쪽으로 흘러 나간다
		var wave := PackedVector2Array()
		var side := -1.0 if who == 0 else 1.0
		for index: int in range(21):
			var t := index / 20.0
			wave.append(at + Vector2(side * (SEAL + 6.0 + 92.0 * t), -26.0 + line * 17.0 + sin(t * TAU * 1.5) * 4.0))
		draw_polyline(wave, Color(ink, 0.75), 3.5, true)

