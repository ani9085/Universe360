extends "res://scenes/games/game_sheet.gd"
## 그림자 맞추기(두그림자). 해가 둘이라 그림자도 둘이다. 블록을 쌓아 두 벽의 그림자를 점선 모양에 맞춘다.
## 가장 적은 블록 수는 높이마다 max(앞에서 본 줄 수, 옆에서 본 줄 수)를 더한 값이다.

const SIDE := 2.35                        ## 블록 한 변(m)
const WALL := -4.7                        ## 두 벽까지의 거리
const ROUNDS := 3

var _grid: Array = []                     ## [z][x] 높이 0~3
var _front: Array = []                    ## x마다 맞출 높이
var _side: Array = []                     ## z마다 맞출 높이
var _least := 0
var _cursor := Vector2i(1, 1)
var _number := 0
var _state := "build"                     ## build → ask → show
var _clock := 0.0
var _marks_now: Array = []
var _cubes: Array = []
var _shades: Array = []                   ## 벽에 비친 그림자 [뒷벽 3, 옆벽 3]
var _pointer: Node3D
var _walls: Node3D
var _dashes: Array = []                   ## 맞출 모양을 따라 붙인 점선 조각


func info() -> Dictionary:
	return {
		"style": "stage",
		"goal": Say.t("블록을 쌓아 두 그림자를 점선 모양에 맞춰요."),
		"how": [[["←", "↑", "→", "↓"], Say.t("쌓을 칸을 골라요.")], [["Space"], Say.t("블록을 하나 올려요. 세 개까지 쌓여요.")], [["Z"], Say.t("블록을 하나 내려요.")], Say.t("마우스 왼쪽으로 올리고 오른쪽으로 내려도 돼요. 블록을 적게 쓸수록 좋아요.")],
		"keys": [[["Space"], Say.t("올리기")], [["Z"], Say.t("내리기")]],
		"why_title": Say.t("왜 그림자가 둘일까요?"),
		"why": Say.t("이 달이 도는 케플러-16b는 해가 둘인 행성이에요. 두 별이 41일마다 서로를 한 바퀴 돌아요. 2011년에, 별 둘을 함께 도는 행성으로는 처음 확인됐어요. 달과 마을은 우리가 상상한 곳이에요."),
		"lines": {3: Say.t("블록을 하나도 낭비하지 않았어요! 극장이 박수로 가득해요."), 2: Say.t("두 그림자가 꼭 맞았어요. 멋진 무대였어요."), 1: Say.t("그림자를 맞춰 냈어요.")},
	}


func prepare() -> void:
	stage.put(stage.hero, 10.2, -6.4, 3.0, 6.0)
	stage.put(stage.guest, -11.0, 4.4, 0.0, 6.0)
	stage.view(Vector3(13.6, 15.6, 18.2), Vector3(-0.3, 3.0, -0.8))
	_walls = Node3D.new()
	stage.props.add_child(_walls)
	_cubes = []
	_dashes = []
	_shades = []
	_build_walls()
	_pointer = _flat(Color(Ui.POSTBOX, 0.9), Vector3(SIDE * 0.98, 0.06, SIDE * 0.98))
	stage.props.add_child(_pointer)
	_make_round()


func begin() -> void:
	_number = 0
	_marks_now = []
	pips(ROUNDS, _marks_now)
	_make_round()


func _flat(color: Color, size_: Vector3, see_through: bool = false) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size_
	node.mesh = box
	var paint_ := StandardMaterial3D.new()
	paint_.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint_.albedo_color = color
	if see_through or color.a < 1.0:
		paint_.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	node.material_override = paint_
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


## 칸 (x, z)의 가운데. 바닥 위 y
func _spot(x: int, z: int, high: float = 0.0) -> Vector3:
	return Vector3((x - 1) * SIDE, high, (z - 1) * SIDE)


func _build_walls() -> void:
	# 종이 벽 두 장: 뒤(붉은 작은 별의 그림자)와 왼쪽(주황 큰 별의 그림자)
	var tall := SIDE * 3.0 + 1.0
	var wide := SIDE * 3.0 + 1.0
	var back := _flat(Color("#f3e3d2"), Vector3(wide, tall, 0.12))
	back.position = Vector3(0, tall * 0.5, WALL)
	_walls.add_child(back)
	var left := _flat(Color("#ead7c8"), Vector3(0.12, tall, wide))
	left.position = Vector3(WALL, tall * 0.5, 0)
	_walls.add_child(left)
	var floor_ := _flat(Color("#e2cdb9"), Vector3(SIDE * 3.0 + 0.5, 0.05, SIDE * 3.0 + 0.5))
	floor_.position.y = 0.02
	_walls.add_child(floor_)
	for line: int in range(4):
		for turn: int in range(2):
			var mark := _flat(Color(ink_a, 0.5), Vector3(0.07, 0.05, SIDE * 3.0) if turn == 0 else Vector3(SIDE * 3.0, 0.05, 0.07))
			mark.position = Vector3((line - 1.5) * SIDE, 0.05, 0) if turn == 0 else Vector3(0, 0.05, (line - 1.5) * SIDE)
			_walls.add_child(mark)
	for slot: int in range(6):
		var shade := _flat(Color("#3a2430") if slot < 3 else Color("#5b3226"), Vector3.ONE)
		shade.visible = false
		_walls.add_child(shade)
		_shades.append(shade)


func _make_round() -> void:
	var most: int = [2, 3, 3][tier]
	for _try: int in range(40):
		_front = [0, 0, 0]
		_side = [0, 0, 0]
		for slot: int in range(3):
			_front[slot] = rng.randi_range(0 if tier > 0 else 1, most)
			_side[slot] = rng.randi_range(0 if tier > 0 else 1, most)
		if _front.max() == _side.max() and _front.max() >= mini(most, 1 + _number) and _count(_front, 0) < 2 and _count(_side, 0) < 2:
			break
		_side[rng.randi() % 3] = _front.max()
		if _front.max() == _side.max() and _front.max() > 1:
			break
	_least = 0
	for high: int in range(1, 4):
		_least += high * maxi(_count(_front, high), _count(_side, high))
	_grid = [[0, 0, 0], [0, 0, 0], [0, 0, 0]]
	_draw_goals()
	_state = "build"
	_clock = 0.0
	_cursor = Vector2i(1, 1)
	clear_choices()
	_guide.visible = phase in ["play", "ready"]
	_show_blocks()


static func _count(list: Array, value: int) -> int:
	return list.count(value)


func _used() -> int:
	var all := 0
	for row: Array in _grid:
		for high: int in row:
			all += high
	return all


func _front_now(x: int) -> int:
	return maxi(maxi(_grid[0][x], _grid[1][x]), _grid[2][x])


func _side_now(z: int) -> int:
	return (_grid[z] as Array).max()


func _matches() -> bool:
	for slot: int in range(3):
		if _front_now(slot) != _front[slot] or _side_now(slot) != _side[slot]:
			return false
	return true


## 맞출 모양을 벽에 점선으로 붙인다.
func _draw_goals() -> void:
	for dash: Node3D in _dashes:
		dash.queue_free()
	_dashes = []
	for wall: int in range(2):
		var goal_: Array = _front if wall == 0 else _side
		var corners: Array = [Vector2(-1.5 * SIDE, 0)]
		for slot: int in range(3):
			var from := (slot - 1.5) * SIDE
			corners.append(Vector2(from, goal_[slot] * SIDE))
			corners.append(Vector2(from + SIDE, goal_[slot] * SIDE))
		corners.append(Vector2(1.5 * SIDE, 0))
		for number: int in range(corners.size() - 1):
			var a: Vector2 = corners[number]
			var b: Vector2 = corners[number + 1]
			var long := a.distance_to(b)
			var parts := int(round(long / 0.62))
			for part: int in range(parts):
				var at := a.lerp(b, (part + 0.5) / parts) + Vector2(0, 0.06)
				var level := absf(a.y - b.y) < 0.01
				var piece := Vector3(0.38 if level else 0.13, 0.13 if level else 0.38, 0.05)
				var dash := _flat(Ui.POSTBOX, piece if wall == 0 else Vector3(piece.z, piece.y, piece.x))
				dash.position = Vector3(at.x, at.y, WALL + 0.17) if wall == 0 else Vector3(WALL + 0.17, at.y, at.x)
				_walls.add_child(dash)
				_dashes.append(dash)


func _show_blocks() -> void:
	for cube: Node3D in _cubes:
		if is_instance_valid(cube):
			cube.queue_free()
	_cubes = []
	for z: int in range(3):
		for x: int in range(3):
			for level: int in range(_grid[z][x]):
				var cube := Clay.part("cube", "main")
				cube.scale = Vector3.ONE * SIDE * 0.97
				cube.position = _spot(x, z, level * SIDE)
				cube.set_instance_shader_parameter("tint", [Color(1, 1, 1), Color(1.0, 0.95, 0.88), Color(1.0, 0.9, 0.8)][level])
				stage.props.add_child(cube)
				_cubes.append(cube)
	for slot: int in range(3):
		_set_shade(_shades[slot], _front_now(slot), Vector3((slot - 1) * SIDE, 0, WALL + 0.1), Vector3(SIDE, 1, 0.04))
		_set_shade(_shades[slot + 3], _side_now(slot), Vector3(WALL + 0.1, 0, (slot - 1) * SIDE), Vector3(0.04, 1, SIDE))
	_pointer.position = _spot(_cursor.x, _cursor.y, _grid[_cursor.y][_cursor.x] * SIDE + 0.12)


func _set_shade(shade: MeshInstance3D, high: int, at: Vector3, size_: Vector3) -> void:
	shade.visible = high > 0
	shade.position = at + Vector3(0, high * SIDE * 0.5, 0)
	shade.scale = Vector3(size_.x, maxf(high * SIDE, 0.01), size_.z)


func press(name_: String) -> void:
	if _state == "ask":
		if name_ in ["1", "act"]:
			_accept()
		elif name_ == "2":
			_state = "build"
			clear_choices()
			_guide.visible = true
		return
	if _state != "build":
		return
	match name_:
		"left": _move(Vector2i(-1, 0))
		"right": _move(Vector2i(1, 0))
		"up": _move(Vector2i(0, -1))
		"down": _move(Vector2i(0, 1))
		"act": _put(1)
		"undo": _put(-1)


func _move(step: Vector2i) -> void:
	_cursor = (_cursor + step).clamp(Vector2i.ZERO, Vector2i(2, 2))
	Sfx.play("tick")
	_show_blocks()


func _put(change: int) -> void:
	var high: int = _grid[_cursor.y][_cursor.x] + change
	if high < 0 or high > 3:
		Sfx.play("miss")
		return
	_grid[_cursor.y][_cursor.x] = high
	Sfx.play("tock" if change > 0 else "pop")
	_show_blocks()
	if _matches():
		if _used() <= _least:
			_accept()
		else:
			_state = "ask"
			_guide.visible = false
			Sfx.play("good")
			choices([{"words": Say.t("이대로 보여 주기")}, {"words": Say.t("블록 줄여 보기")}], 300.0)


func _accept() -> void:
	_state = "show"
	_clock = 0.0
	clear_choices()
	_marks_now.append(2 if _used() <= _least else 1)
	pips(ROUNDS, _marks_now)
	pop(Say.t("딱 맞았어요!") if _used() <= _least else Say.t("그림자가 맞았어요!"), Vector2(size.x * 0.5, 262))
	Sfx.play("friend")
	stage.hero.cheer(1.0)
	stage.guest.cheer(1.2)
	_pointer.visible = false


func play(delta: float) -> void:
	_clock += delta
	if _state == "show" and _clock > 1.6:
		_number += 1
		if _number >= ROUNDS:
			var good := 0
			for mark: int in _marks_now:
				good += mark
			finish_play(3 if good >= ROUNDS * 2 - 1 else 2)
		else:
			_pointer.visible = true
			_make_round()


func touch(at: Vector2, kind: String) -> void:
	if _state != "build":
		return
	var cell := _cell_under(at)
	if cell.x < 0:
		return
	if kind == "move" and cell != _cursor:
		_cursor = cell
		_show_blocks()
	elif kind == "down":
		_cursor = cell
		_put(1)
	elif kind == "right":
		_cursor = cell
		_put(-1)


## 화면의 한 점 아래에 있는 칸. 쌓인 블록의 윗면부터 바닥까지 차례로 살핀다.
func _cell_under(at: Vector2) -> Vector2i:
	var best := Vector2i(-1, -1)
	var nearest := 96.0
	for z: int in range(3):
		for x: int in range(3):
			for level: int in range(_grid[z][x] + 1):
				var gap := at.distance_to(stage.on_screen(_spot(x, z, level * SIDE)))
				if gap < nearest:
					nearest = gap
					best = Vector2i(x, z)
	return best


func paint(c: Control) -> void:
	if phase == "play":
		var words := Say.t("블록 %d개") % _used()
		if _state == "ask":
			words = Say.t("그림자가 맞았어요! 블록 %d개를 썼어요. %d개로도 만들 수 있어요.") % [_used(), _least]
		var font := Ui.font("bold")
		var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x + 48.0
		var area := Rect2((size.x - wide) * 0.5, 104, wide, 56)
		c.draw_style_box(_pip_paper(), area)
		words_at(c, words, area.get_center(), 26)


func auto_play(_delta: float) -> void:
	if _state != "build" or _clock < 0.22:
		return
	_clock = 0.0
	# 높은 것부터 앞·옆 줄을 하나씩 짝지어 쌓으면 가장 적은 블록이 된다
	var want := _best_grid()
	for z: int in range(3):
		for x: int in range(3):
			if _grid[z][x] < want[z][x]:
				_cursor = Vector2i(x, z)
				show_key("act")
				_put(1)
				return


func _best_grid() -> Array:
	var want: Array = [[0, 0, 0], [0, 0, 0], [0, 0, 0]]
	for high: int in range(3, 0, -1):
		var columns: Array = range(3).filter(func(x: int) -> bool: return _front[x] == high)
		var rows: Array = range(3).filter(func(z: int) -> bool: return _side[z] == high)
		var tall_row := 0
		var tall_column := 0
		for slot: int in range(3):
			if _side[slot] > _side[tall_row]:
				tall_row = slot
			if _front[slot] > _front[tall_column]:
				tall_column = slot
		for slot: int in range(maxi(columns.size(), rows.size())):
			var x: int = columns[slot] if slot < columns.size() else tall_column
			var z: int = rows[slot] if slot < rows.size() else tall_row
			want[z][x] = maxi(want[z][x], high)
	return want
