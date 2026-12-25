extends "res://scenes/games/game_sheet.gd"
## 도구 만들기(화성). 재료 둘을 모루에 올리면 뚝딱이가 두드린다. 만들어진 것도 다시 재료가 된다.
## 목표까지 가는 길은 실제 원리를 따른다. 옆길로 새서 다른 것을 찾아내도 헛손질로 치지 않는다.

const Items := preload("res://scenes/games/workshop_items.gd")
const CELL := Vector2(112, 134)
const SHELF := Vector2(36, 128)
const COLUMNS := 5
const SLOTS := [Rect2(664, 176, 140, 156), Rect2(888, 176, 140, 156)]

const PLANS := [
	{"target": "scope", "shelf": ["sand", "heat", "rock", "soil", "ice"]},
	{"target": "fuel", "shelf": ["ice", "spark", "air", "heat", "rock", "soil"]},
	{"target": "rocket", "shelf": ["ice", "spark", "air", "soil", "sand", "heat", "rock"]},
]

var _shelf: Array = []
var _new: Dictionary = {}                ## 갓 만든 것 → 반짝임이 남은 시간
var _slots: Array = ["", ""]
var _target := "scope"
var _cursor := 0
var _wasted := 0
var _streak := 0
var _state := "pick"                      ## pick → strike → show
var _clock := 0.0
var _made: Array = []
var _drag := ""
var _drag_at := Vector2.ZERO
var _drag_from := Vector2.ZERO
var _words: Label
var _title: Label


func info() -> Dictionary:
	return {
		"style": "board",
		"goal": Say.t("재료를 둘씩 두드려 부탁받은 도구를 만들어요."),
		"how": [Say.t("선반의 재료 두 가지를 모루에 올리면 뚝딱이가 두드려요."), Say.t("새로 생긴 것도 다시 재료가 돼요. 같은 것 두 개를 올려도 돼요."), [["←", "↑", "→"], Say.t("고르기")], [["Space"], Say.t("모루에 올리기")]],
		"keys": [[["Space"], Say.t("올리기")], [["Z"], Say.t("내려놓기")]],
		"why_title": Say.t("화성에서는 왜 만들어 써야 할까요?"),
		"why": Say.t("화성까지 짐을 나르는 데는 반년이 넘게 걸려요. 그래서 화성의 얼음과 공기, 흙으로 산소와 연료를 만드는 방법을 연구하고 있어요. 탐사차 퍼서비어런스는 화성 공기에서 산소를 만드는 데 열여섯 번 성공했어요."),
		"lines": {3: Say.t("헛손질이 거의 없었어요! 뚝딱이들이 조수로 삼고 싶대요."), 2: Say.t("두드리고 또 두드려서 해냈어요."), 1: Say.t("재료를 듬뿍 썼지만 끝까지 만들어 냈어요.")},
	}


func prepare() -> void:
	sit_beside_board()
	if _words == null:
		_title = board_text(Rect2(160, 30, 560, 60), "", 34)
		_title.add_theme_font_override("font", Ui.font("title"))
		_words = board_text(Rect2(656, 552, 380, 130))


func begin() -> void:
	var plan: Dictionary = PLANS[tier]
	_target = plan["target"]
	_shelf = (plan["shelf"] as Array).duplicate()
	_new = {}
	_slots = ["", ""]
	_cursor = 0
	_wasted = 0
	_streak = 0
	_state = "pick"
	_drag = ""
	_title.text = Say.t("%s 만들어 줘!") % Korean.josa(Say.t(Items.NAMES[_target]), "을")
	write(_words, Say.t("재료를 모루에 올려 보세요."))


func _cell(slot: int) -> Rect2:
	return Rect2(SHELF + Vector2(slot % COLUMNS, slot / COLUMNS) * (CELL + Vector2(6, 6)), CELL)


func press(name_: String) -> void:
	if _state == "show":
		_state = "pick"
	match name_:
		"left": _cursor = wrapi(_cursor - 1, 0, _shelf.size())
		"right": _cursor = wrapi(_cursor + 1, 0, _shelf.size())
		"up": _cursor = _cursor - COLUMNS if _cursor >= COLUMNS else _cursor
		"down": _cursor = mini(_cursor + COLUMNS, _shelf.size() - 1)
		"act": _put(_shelf[_cursor])
		"undo": _take()


func _put(item: String) -> void:
	if _state == "show":
		_state = "pick"
	if _state != "pick":
		return
	var slot := 0 if _slots[0].is_empty() else 1
	_slots[slot] = item
	Sfx.play("pop")
	if not _slots[0].is_empty() and not _slots[1].is_empty():
		_state = "strike"
		_clock = 0.0


func _take() -> void:
	if _state != "pick":
		return
	if not _slots[1].is_empty():
		_slots[1] = ""
	else:
		_slots[0] = ""
	Sfx.play("tick")


func touch(at: Vector2, kind: String) -> void:
	match kind:
		"down":
			for slot: int in range(2):
				if SLOTS[slot].has_point(at) and not _slots[slot].is_empty() and _state == "pick":
					_slots[slot] = ""
					Sfx.play("tick")
					return
			for slot: int in range(_shelf.size()):
				if _cell(slot).has_point(at):
					_cursor = slot
					_drag = _shelf[slot]
					_drag_at = at
					_drag_from = at
		"move":
			_drag_at = at
		"up":
			if not _drag.is_empty():
				# 제자리에서 놓으면 누른 것으로, 모루 근처에 놓으면 옮긴 것으로 본다
				if at.distance_to(_drag_from) < 24.0 or at.x > 600.0:
					_put(_drag)
				_drag = ""


func play(delta: float) -> void:
	_clock += delta
	for item: String in _new.keys():
		_new[item] -= delta
		if _new[item] <= 0.0:
			_new.erase(item)
	if _state == "strike":
		var before := _clock - delta
		for beat: float in [0.28, 0.62]:
			if before < beat and _clock >= beat:
				Sfx.play("thud")
				stage.guest.hop(0.25)
		if _clock > 0.85:
			_forge()
	elif _state == "show" and _clock > 1.5 and _target in _made:
		finish_play(3 if _wasted <= 1 else (2 if _wasted <= 4 else 1))


func _forge() -> void:
	_state = "show"
	_clock = 0.0
	_made = []
	var recipe := Items.mix(_slots[0], _slots[1])
	if recipe.is_empty():
		_wasted += 1
		_streak += 1
		var both: String = ("%s %s" if Say.tongue == "ko" else "%s and %s") % [Korean.josa(Say.t(Items.NAMES[_slots[0]]), "와"), Say.t(Items.NAMES[_slots[1]])] if _slots[0] != _slots[1] else Say.t("%s 두 개") % Say.t(Items.NAMES[_slots[0]])
		write(_words, Say.t("%s만으로는 아무 일도 일어나지 않아요.") % both)
		Sfx.play("miss")
		if _streak >= 2:
			_hint()
	else:
		_streak = 0
		_made = (recipe[2] as Array).duplicate()
		var fresh := false
		for item: String in _made:
			if item not in _shelf:
				_shelf.append(item)
				fresh = true
			_new[item] = 2.4
		write(_words, Say.t(recipe[3]))
		if _target in _made:
			Sfx.play("mission")
			stage.guest.cheer(1.6)
			stage.hero.cheer(1.4)
		else:
			Sfx.play("found" if fresh else "good")
	_slots = ["", ""]


## 다음에 올릴 두 가지를 귀띔한다. 목표에서 거꾸로 따라가 지금 만들 수 있는 첫 단계를 찾는다.
func _hint() -> void:
	var step := _next_step(_target, {})
	if not step.is_empty():
		var both: String = Say.t("%s 두 개") % Say.t(Items.NAMES[step[0]]) if step[0] == step[1] else ("%s %s" if Say.tongue == "ko" else "%s and %s") % [Korean.josa(Say.t(Items.NAMES[step[0]]), "와"), Say.t(Items.NAMES[step[1]])]
		say(Say.t("%s, 같이 두드려 볼까?") % both, 4.0)


func _next_step(want: String, seen: Dictionary) -> Array:
	if seen.has(want):
		return []
	seen[want] = true
	for recipe: Array in Items.RECIPES:
		if want not in recipe[2]:
			continue
		var ready := true
		for part: String in [recipe[0], recipe[1]]:
			if part not in _shelf:
				ready = false
				var deeper := _next_step(part, seen)
				if not deeper.is_empty():
					return deeper
		if ready:
			return recipe
	return []


func paint(c: Control) -> void:
	# 부탁받은 것
	c.draw_rect(Rect2(0, 0, board_size.x, 108), Color(ink_b, 0.16))
	_item(c, _target, Rect2(48, 8, 92, 92), 1.0)
	words_at(c, Say.t("헛손질 %d번") % _wasted, Vector2(board_size.x - 90, 54), Ui.BODY, Ui.INK, "bold")
	# 선반
	for slot: int in range(_shelf.size()):
		_card(c, _shelf[slot], _cell(slot), slot == _cursor, _new.has(_shelf[slot]))
	# 모루와 망치
	_anvil(c)
	for slot: int in range(2):
		var area: Rect2 = SLOTS[slot]
		if _slots[slot].is_empty():
			for side: Array in [[area.position, Vector2(area.end.x, area.position.y)], [Vector2(area.end.x, area.position.y), area.end], [area.end, Vector2(area.position.x, area.end.y)], [Vector2(area.position.x, area.end.y), area.position]]:
				c.draw_dashed_line(side[0], side[1], Color(ink_a, 0.6), 3.0, 9.0)
		else:
			var shift := Vector2.ZERO
			if _state == "strike":
				shift = Vector2(lerpf(0.0, 100.0 if slot == 0 else -100.0, smoothstep(0.0, 0.25, _clock)), 0)
			_card(c, _slots[slot], Rect2(area.position + shift, area.size), false, false)
	if _state != "strike" and not (_state == "show" and not _made.is_empty()):
		words_at(c, "+", Vector2(846, 254), 60, ink_a, "title")
	if _state == "strike":
		_hammer(c, Vector2(846, 246), -1.1 + 1.15 * absf(sin(_clock * PI / 0.34 - 0.6)))
	elif _state == "show":
		for number: int in range(_made.size()):
			var grow := 1.0 if Settings.value("calm") else minf(_clock / 0.18, 1.0)
			var spot := Vector2(846.0 + (number - (_made.size() - 1) * 0.5) * 180.0, 244.0)
			var high := Vector2(168, 190) * lerpf(0.6, 1.0, grow)
			c.draw_circle(spot, 116.0 * grow, Color(Ui.STAR, 0.35), true, -1.0, true)
			_card(c, _made[number], Rect2(spot - high * 0.5, high), false, true)
	if not _drag.is_empty() and _drag_at.distance_to(_drag_from) > 10.0:
		_card(c, _drag, Rect2(_drag_at - CELL * 0.5, CELL), true, false)


func _card(c: Control, item: String, area: Rect2, chosen: bool, shining: bool) -> void:
	c.draw_rect(Rect2(area.position + Vector2(0, 4), area.size), Color(Ui.NIGHT, 0.18))
	paper_box(c, area, Ui.STAMP_PAPER, Ui.AIRBLUE if chosen else ink_a, 5 if chosen else 2)
	var side := minf(area.size.x - 22.0, area.size.y - 44.0)
	_item(c, item, Rect2(area.position + Vector2((area.size.x - side) * 0.5, 9), Vector2(side, side)), 1.0)
	words_at(c, Say.t(Items.NAMES[item]), Vector2(area.get_center().x, area.end.y - 18), 20 if Say.t(Items.NAMES[item]).length() < 5 else 18)
	if shining:
		c.draw_colored_polygon(Stamp.star_points(area.position + Vector2(area.size.x - 4, 4), 15.0), Ui.STAR)


func _item(c: Control, item: String, area: Rect2, _strength: float) -> void:
	Stamp.paint(c, Items.ART[item], ink, area.size.x / 100.0, area.position)


func _anvil(c: Control) -> void:
	var base := Vector2(846, 344)
	var dark := ink(3)
	# 통나무 받침 위의 모루: 뿔, 얼굴, 허리, 발
	c.draw_rect(Rect2(base + Vector2(-104, 128), Vector2(208, 62)), Color(ink_a, 0.55))
	for ring: float in [-70.0, -28.0, 14.0, 56.0]:
		c.draw_line(base + Vector2(ring, 134), base + Vector2(ring + 6.0, 184), Color(ink_a, 0.9), 3.0, true)
	c.draw_colored_polygon(PackedVector2Array([base + Vector2(-150, 0), base + Vector2(132, 0), base + Vector2(204, 12), base + Vector2(126, 46), base + Vector2(66, 52), base + Vector2(52, 92),
			base + Vector2(104, 112), base + Vector2(104, 130), base + Vector2(-104, 130), base + Vector2(-104, 112), base + Vector2(-52, 92), base + Vector2(-66, 52), base + Vector2(-150, 46)]), dark)
	c.draw_line(base + Vector2(-144, 7), base + Vector2(130, 7), Color(Ui.STAMP_PAPER, 0.5), 4.0, true)


func _hammer(c: Control, at: Vector2, angle: float) -> void:
	c.draw_set_transform(at + Vector2(120, -90), angle, Vector2.ONE)
	c.draw_line(Vector2(0, 0), Vector2(-120, 0), ink_b, 15.0, true)
	c.draw_rect(Rect2(-168, -52, 56, 104), ink_a)
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func auto_play(_delta: float) -> void:
	if _state == "strike" or _clock < 0.4 or (_state == "show" and _target in _made):
		return
	var step := _next_step(_target, {})
	if step.is_empty():
		return
	_put(step[0] if _slots[0].is_empty() else step[1])
	_clock = 0.0
