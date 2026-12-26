extends "res://scenes/games/game_sheet.gd"
## 별자리 잇기(맨뒷장). 별자리의 선을 외웠다가 다시 잇는다. 다 이으면 옆에서 돌아보며, 나란해 보이던 별들이 얼마나 멀리 떨어져 있는지 본다.
## 별의 자리와 거리는 히파르코스 목록의 실제 값이다.

const Cosmos := preload("res://src/catalog/cosmos.gd")
const StarField := preload("res://scenes/common/star_field.gd")
const MIDDLE := Vector2(540, 372)
const SETS := [["dipper", "cassiopeia", "orion", "lyra"], ["orion", "cygnus", "dipper", "andromeda"], ["scorpius", "orion", "andromeda", "cygnus"]]

var _order: Array = []
var _number := 0
var _info_now: Dictionary = {}
var _stars: Array = []                    ## [{way: Vector3(카메라 좌표, 광년), at: Vector2, size, own(별자리의 별인가), number}]
var _lines: Array = []                    ## 맞춰야 할 선 [[a, b]…] (별 번호)
var _drawn: Array = []
var _state := "look"                      ## look → draw → turn
var _clock := 0.0
var _hold := -1                           ## 잡고 있는 별
var _cursor := 0
var _mouse := Vector2.ZERO
var _slips := 0
var _all_slips := 0
var _streak := 0
var _hint := 0.0
var _flick: Array = []                    ## 틀린 선 [a, b, 남은 시간]
var _marks_now: Array = []
var _far := 300.0
var _scale := 1.0
var _head: Label
var _foot: Label


func info() -> Dictionary:
	return {
		"style": "board",
		"goal": Say.t("별자리의 선을 외웠다가 다시 이어요."),
		"how": [Say.t("선을 잠깐 보여 줘요. 그동안 모양을 외워요."), [[Say.t("마우스")], Say.t("별에서 별로 끌어 이어요.")], [["←", "→"], Say.t("별을 옮겨 고르고")], [["Space"], Say.t("눌러서 이어요.")], Say.t("다 이으면 별자리를 옆에서 돌아봐요. 깜짝 놀랄 거예요!")],
		"keys": [[[Say.t("마우스")], Say.t("별에서 별로 끌기")], [["←", "→"], Say.t("고르기")], [["Space"], Say.t("잇기")]],
		"why_title": Say.t("별자리는 정말 하늘에 있는 그림일까요?"),
		"why": Say.t("별자리의 별들은 대부분 서로 멀리 떨어져 있어요. 지구에서 볼 때만 나란해 보이는 거예요. 다른 별에 사는 친구는 같은 별들로 전혀 다른 그림을 그릴 거예요."),
		"lines": {3: Say.t("책지기가 이 그림을 책에 끼워 두겠대요!"), 2: Say.t("하늘 지도를 거의 다 외웠네요."), 1: Say.t("조금 헷갈렸지만 별자리를 끝까지 이었어요.")},
	}


func prepare() -> void:
	sit_beside_board()
	if _head == null:
		_head = board_text(Rect2(50, 34, 980, 50), "", 34, Ui.PAPER)
		_head.add_theme_font_override("font", Ui.font("title"))
		_foot = board_text(Rect2(50, 616, 980, 70), "", Ui.BODY, Ui.PAPER)


func begin() -> void:
	_order = (SETS[tier] as Array).duplicate()
	_order.shuffle()
	_order = _order.slice(0, 3 if tier == 2 else 2)
	_number = 0
	_all_slips = 0
	_marks_now = []
	pips(_order.size(), _marks_now)
	_open()


## 별자리 하나를 하늘에서 보이는 대로 펼친다. 북쪽이 위, 서쪽이 오른쪽.
func _open() -> void:
	for made: Dictionary in Cosmos.constellations():
		if made["id"] == _order[_number]:
			_info_now = made
	var rows: Array = Cosmos.facts()["icrs_to_galactic"]
	var north := Vector3(rows[0][2], rows[1][2], rows[2][2])
	var ahead := Vector3.ZERO
	for star: Array in _info_now["stars"]:
		ahead += Vector3(star[0], star[1], star[2]).normalized()
	ahead = ahead.normalized()
	var right := ahead.cross(north).normalized()
	var up := right.cross(ahead).normalized()
	_stars = []
	var spread := Vector2(0.01, 0.01)
	var distances: Array = []
	for number: int in range(_info_now["stars"].size()):
		var star: Array = _info_now["stars"][number]
		var spot := Vector3(star[0], star[1], star[2])
		var way := Vector3(spot.dot(right), spot.dot(up), spot.dot(ahead))
		_stars.append({"way": way, "at": Vector2.ZERO, "size": clampf(17.0 - 2.6 * float(star[3]), 7.0, 18.0), "own": true, "number": number})
		distances.append(spot.length())
		spread = spread.max(Vector2(absf(way.x / way.z), absf(way.y / way.z)))
	distances.sort()
	_far = distances[distances.size() / 2]
	_scale = minf(430.0 / spread.x, 226.0 / spread.y)
	_lines = (_info_now["lines"] as Array).map(func(line: Array) -> Array: return [int(line[0]), int(line[1])])
	_drawn = []
	if tier > 0:
		_add_others(right, up, ahead, 4.1 if tier == 1 else 4.7)
	_state = "look"
	_clock = 0.0
	_hold = -1
	_cursor = 0
	_slips = 0
	_streak = 0
	_hint = 0.0
	_flick = []
	_place_stars(0.0)
	_head.text = _info_now["name"]
	write(_foot, Say.t("선을 눈에 담아 두세요."))


## 같은 하늘에 함께 보이는 다른 진짜 별들
func _add_others(right: Vector3, up: Vector3, ahead: Vector3, faint: float) -> void:
	var sky := StarField.sky()
	var taken: Array = _stars.map(func(star: Dictionary) -> Vector2: return Vector2(star["way"].x, star["way"].y) / star["way"].z * _scale)
	for index_: int in range(int(sky.size() / 5.0)):
		if sky[index_ * 5 + 3] > faint:
			continue
		var spot := Vector3(sky[index_ * 5], sky[index_ * 5 + 1], sky[index_ * 5 + 2])
		var way := Vector3(spot.dot(right), spot.dot(up), spot.dot(ahead))
		if way.z < spot.length() * 0.5:
			continue
		var at := Vector2(way.x, way.y) / way.z * _scale
		if absf(at.x) > 490.0 or absf(at.y) > 236.0:
			continue
		var free := true
		for other: Vector2 in taken:
			if other.distance_to(at) < 46.0:
				free = false
				break
		if free:
			taken.append(at)
			_stars.append({"way": way, "at": at, "size": clampf(17.0 - 2.6 * sky[index_ * 5 + 3], 5.0, 14.0), "own": false, "number": _stars.size()})


## turn: 0 지구에서 본 모습. 커질수록 별자리의 옆으로 돌아간다. 돌아보는 중심은 가운데쯤 되는 별의 거리.
func _place_stars(turn: float) -> void:
	for star: Dictionary in _stars:
		var way: Vector3 = star["way"]
		var from := Vector3(way.x, way.y, way.z - _far)
		var spun := from.rotated(Vector3.UP, -turn)
		var deep := maxf(spun.z + _far, _far * 0.06)
		star["at"] = MIDDLE + Vector2(spun.x, -spun.y) / deep * _scale
		star["deep"] = deep


func _key(a: int, b: int) -> int:
	return mini(a, b) * 100 + maxi(a, b)


func _is_line(a: int, b: int) -> bool:
	for line: Array in _lines:
		if _key(line[0], line[1]) == _key(a, b):
			return true
	return false


func _is_drawn(a: int, b: int) -> bool:
	for line: Array in _drawn:
		if _key(line[0], line[1]) == _key(a, b):
			return true
	return false


func play(delta: float) -> void:
	_clock += delta
	_hint = maxf(_hint - delta, 0.0)
	if not _flick.is_empty():
		_flick[2] -= delta
		if _flick[2] <= 0.0:
			_flick = []
	match _state:
		"look":
			if _clock > [4.6, 3.6, 3.0][tier] * (1.6 if easy else 1.0):
				_state = "draw"
				_clock = 0.0
				write(_foot, Say.t("이제 이어 보세요. 남은 선 %d개") % _lines.size())
		"turn":
			var t := clampf((_clock - 0.7) / 3.2, 0.0, 1.0)
			_place_stars(smoothstep(0.0, 1.0, t) * 1.25)
			if _clock > 6.2 or (auto and _clock > 1.0):
				_number += 1
				if _number >= _order.size():
					finish_play(3 if _all_slips <= 2 else (2 if _all_slips <= 7 else 1))
				else:
					_open()


func press(name_: String) -> void:
	if _state == "turn" and name_ == "act" and _clock > 1.4:
		_clock = maxf(_clock, 6.2)
		return
	if _state != "draw":
		return
	match name_:
		"left", "right", "up", "down":
			_move_cursor({"left": Vector2.LEFT, "right": Vector2.RIGHT, "up": Vector2.UP, "down": Vector2.DOWN}[name_])
		"act":
			if _hold < 0:
				_hold = _cursor
				Sfx.play("tick")
			else:
				_join(_hold, _cursor)
		"undo":
			_hold = -1


func _move_cursor(way: Vector2) -> void:
	var best := -1
	var best_cost := INF
	for number: int in range(_stars.size()):
		var gap: Vector2 = _stars[number]["at"] - _stars[_cursor]["at"]
		var along := gap.dot(way)
		if along < 8.0:
			continue
		var cost := along + absf(gap.dot(way.orthogonal())) * 2.2
		if cost < best_cost:
			best_cost = cost
			best = number
	if best >= 0:
		_cursor = best
		_mouse = _stars[best]["at"]
		Sfx.play("tick")


func touch(at: Vector2, kind: String) -> void:
	_mouse = at
	if _state == "turn" and kind == "down":
		press("act")
	if _state != "draw":
		return
	var near := _star_near(at)
	match kind:
		"down":
			if near >= 0:
				if _hold >= 0 and _hold != near:
					_join(_hold, near)
				else:
					_hold = near
					_cursor = near
					Sfx.play("tick")
			else:
				_hold = -1
		"up":
			if _hold >= 0 and near >= 0 and near != _hold:
				_join(_hold, near)


func _star_near(at: Vector2) -> int:
	var best := -1
	for number: int in range(_stars.size()):
		var gap: float = at.distance_to(_stars[number]["at"])
		if gap < 34.0 and (best < 0 or gap < at.distance_to(_stars[best]["at"])):
			best = number
	return best


func _join(a: int, b: int) -> void:
	if a == b:
		_hold = -1
		return
	if _is_drawn(a, b):
		_hold = b
		_cursor = b
		return
	if _is_line(a, b):
		_drawn.append([a, b])
		_hold = b                     # 이어서 다음 선을 긋는다
		_cursor = b
		_streak = 0
		Sfx.note(392.0 * pow(1.0595, [0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24, 26][mini(_drawn.size() - 1, 11)]), 0.5, 0.4)
		var left := _lines.size() - _drawn.size()
		write(_foot, Say.t("남은 선 %d개") % left)
		if left == 0:
			_complete()
	else:
		_slips += 1
		_all_slips += 1
		_streak += 1
		_flick = [a, b, 0.6]
		_hold = -1
		Sfx.play("miss")
		if _streak >= 2:
			_hint = 1.1
			_streak = 0
			write(_foot, Say.t("잠깐 다시 보여 줄게요."))


func _complete() -> void:
	_state = "turn"
	_clock = 0.0
	_marks_now.append(2 if _slips <= 1 else (1 if _slips <= 4 else -1))
	pips(_order.size(), _marks_now)
	Sfx.play("mission")
	stage.guest.cheer(1.2)
	stage.hero.cheer(1.0)
	var near := INF
	var far := 0.0
	for star: Dictionary in _stars:
		if star["own"]:
			near = minf(near, star["way"].length())
			far = maxf(far, star["way"].length())
	write(_foot, Say.t("옆에서 보면 이렇게 흩어져 있어요. 가장 가까운 별은 %s광년, 가장 먼 별은 %s광년 떨어져 있어요. %s") % [Ui.thousands(int(round(near))), Ui.thousands(int(round(far))), _info_now["note"]])


# ── 그림 ──

func paint(c: Control) -> void:
	c.draw_rect(Rect2(Vector2.ZERO, board_size), Ui.NIGHT)
	var dust := RandomNumberGenerator.new()
	dust.seed = 21
	for _count: int in range(120):
		c.draw_circle(Vector2(dust.randf() * board_size.x, dust.randf() * board_size.y), dust.randf_range(0.6, 1.3), Color(Ui.PAPER, 0.3))
	if _stars.is_empty():
		return
	var glow := 0.0
	match _state:
		"look":
			glow = 1.0 if phase != "play" else clampf(_clock / 0.5, 0.0, 1.0)
		"draw":
			glow = clampf(1.0 - _clock / 0.5, 0.0, 1.0)
	for line: Array in _lines:
		var a: Vector2 = _stars[line[0]]["at"]
		var b: Vector2 = _stars[line[1]]["at"]
		if _is_drawn(line[0], line[1]):
			c.draw_line(a, b, Ui.STAR, 5.0, true)
		else:
			var shown := maxf(glow, clampf(_hint * 2.0, 0.0, 0.8))
			if shown > 0.01:
				c.draw_line(a, b, Color(Ui.PAPER, 0.8 * shown), 4.0, true)
	if not _flick.is_empty():
		c.draw_dashed_line(_stars[_flick[0]]["at"], _stars[_flick[1]]["at"], Color(Ui.PAPER, _flick[2] / 0.6), 3.0, 10.0)
	if _hold >= 0 and _state == "draw":
		c.draw_line(_stars[_hold]["at"], _mouse, Color(Ui.STAR, 0.8), 3.0, true)
	for number: int in range(_stars.size()):
		var star: Dictionary = _stars[number]
		var at: Vector2 = star["at"]
		var big: float = star["size"] * (clampf(_far / star["deep"], 0.35, 2.2) if _state == "turn" else 1.0)
		var twinkle := 1.0 if Settings.value("calm") else 0.9 + 0.1 * sin(time * 3.0 + number * 1.9)
		if _state == "turn" and not star["own"]:
			continue
		c.draw_circle(at, big * 1.9, Color(Ui.PAPER, 0.13), true, -1.0, true)
		c.draw_colored_polygon(Stamp.star_points(at, big * 1.25 * twinkle, 0.52), Ui.STAMP_PAPER)
		if _state == "draw" and (number == _cursor or number == _hold):
			c.draw_arc(at, big * 1.25 + 9.0, 0, TAU, 40, Ui.STAR, 3.0, true)
	if _state == "turn" and _clock > 2.0:
		_draw_distances(c)


## 가까운 별과 먼 별에 거리를 적는다.
func _draw_distances(c: Control) -> void:
	var own: Array = _stars.filter(func(star: Dictionary) -> bool: return star["own"])
	own.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["way"].length() < b["way"].length())
	var shown := clampf((_clock - 2.0) / 0.5, 0.0, 1.0)
	for star: Dictionary in [own[0], own[-1]]:
		var at: Vector2 = star["at"]
		at = at.clamp(Vector2(80, 120), Vector2(1000, 590))
		var words := Say.t("%s광년") % Ui.thousands(int(round(star["way"].length())))
		words_at(c, words, at + Vector2(0, -34), 24, Color(Ui.STAR, shown), "bold", Color(Ui.NIGHT, shown), 8)


func auto_play(_delta: float) -> void:
	if _state != "draw" or _clock < 0.12:
		return
	_clock = 0.05 + 0.5
	for line: Array in _lines:
		if not _is_drawn(line[0], line[1]):
			_hold = line[0]
			show_key("act")
			_join(line[0], line[1])
			_clock = 0.0
			return
