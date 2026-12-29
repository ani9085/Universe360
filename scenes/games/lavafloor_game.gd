extends "res://scenes/games/lap_sheet.gd"
## 바닥은 용암(이오). 가라앉는 돌을 건너뛰며 각설탕을 먼저 여덟 개 모은다. 규칙은 src/content/lavafloor.gd
## 한 화면에서 둘이 힘을 모으면, 멀리 떨어진 쌍둥이 설탕 앞에 저마다 서서 같은 때에 함께 집는다.

const Lava := preload("res://src/content/lavafloor.gd")
const GAP := 5.5                          ## 돌과 돌 사이
const SIZE := 2.7
const HIGH := 2.7                         ## 폴짝 뛰는 높이
const SLIP := [0.16, 0.10, 0.05]
const HALF := Vector2(24.0, 16.5)         ## 용암 못의 반 너비

var lava: RefCounted
var _level := 1.0
var _stones: Array = []
var _lumps: Array = []
var _rings: Array = []
var _bubbles: Array = []
var _thinks: Array = [0.0, 0.0]
var _homes: Array = []                    ## 힘 모으기: 저마다 가야 할 돌을 두르는 고리
var _got: Array = []
var _over := -1.0
var _turns: Array = [0.0, 0.0]
var _spots: Array = [Vector3.ZERO, Vector3.ZERO]      ## 비키기 전의 자리
var _asides: Array = [Vector3.ZERO, Vector3.ZERO]     ## 서로 부딪히지 않게 비켜 선 만큼
var _told_wave := -9.0
var _remind := -9.0                        ## 힘 모으기: 빠졌다가 둘 다 돌아온 때. 저마다 갈 돌을 한 번 더 짚어 준다
var _swell: MeshInstance3D                ## 왼쪽에서 밀려와 돌을 삼키는 용암 물결


func info() -> Dictionary:
	return {
		"style": "stage",
		"goal": Say.t("돌을 건너뛰며 각설탕을 먼저 여덟 개 모아요."),
		"how": [[["←", "→", "↑", "↓"], Say.t("옆 돌로 폴짝 뛰어요. 밟은 돌은 곧 가라앉아요.")], Say.t("용암 물결이 오면 별이 새겨진 노란 돌 위로 피해요."), Say.t("빠져도 괜찮아요. 비눗방울이 건져 줘요.")],
		"keys": [[["←", "→", "↑", "↓"], Say.t("건너뛰기")]],
		"why_title": Say.t("이오에는 정말 용암 호수가 있을까요?"),
		"why": Say.t("네, 가장 큰 로키 파테라는 너비가 200킬로미터쯤이에요. 과학자들은 식어서 무거워진 껍질이 한쪽 끝부터 가라앉으며 뒤집힌다고 짐작해요. 놀이에 나온 물결이 바로 그 모습이에요. 진짜 용암 가까이는 절대 가면 안 돼요!"),
		"duo": {
			"goal": Say.t("각설탕 여덟 개를 먼저 모으는 쪽이 이겨요."),
			"how": [Say.t("밟은 돌은 곧 가라앉고, 물결이 오면 노란 돌만 남아요. 설탕은 먼저 밟은 쪽 거예요.")],
			"moves": [[["left", "right", "up", "down"], Say.t("건너뛰기")]],
			"team": {
				"goal": Say.t("저마다의 색 고리에 함께 서서 쌍둥이 설탕 여섯 쌍을 집어요."),
				"how": [Say.t("둘의 설탕은 멀리 떨어져 있고, 둘이 같은 때에 서 있어야 집혀요. 길이 짧은 쪽은 너무 일찍 가면 돌이 먼저 가라앉아요. \"하나, 둘, 셋!\" 하고 맞춰 봐요.")],
				"lines": {3: Say.t("말하지 않아도 통하는 사이네요! 쌍둥이 설탕을 하나도 놓치지 않았어요."), 2: Say.t("앗 뜨거, 하면서도 서로를 기다려 줬어요. 혼자서는 못 집는 설탕이에요.")},
			},
		},
		"lines": {3: Say.t("발이 구름보다 가벼워요! 각설탕은 달고나 만들 때 쓸게요."), 2: Say.t("앗 뜨거, 하면서도 끝까지 모았네요!"), 1: Say.t("용암이 장난이 심했어요. 흔들리는 돌을 먼저 살펴봐요.")},
	}


func prepare() -> void:
	lava = Lava.new().setup(tier, easy, 1)
	if team:
		lava.pair_up()
	if stage.crowd.is_empty():
		stage.gather(-27.0, 44.0)
	_over = -1.0
	_build()
	for who: int in range(2):
		seat_figure(who).scale = Vector3.ONE * SIZE
		_turns[who] = 0.0
		_spots[who] = _at(lava.runners[who]["cell"].x, lava.runners[who]["cell"].y, 0.0)
		_asides[who] = Vector3.ZERO
	_draw_all(0.0)
	stage.view(Vector3(0, 32, 31), Vector3(0, 0.0, -2.6), 0.0, 42.0)


func begin() -> void:
	lava.setup(tier, easy, deal.randi())
	_got = []
	if team:
		lava.pair_up()
		pips(Lava.PAIRS, _got)
	_thinks = [0.0, 0.9]
	_over = -1.0
	_told_wave = -9.0
	for who: int in range(2):
		seat_figure(who).scale = Vector3.ONE * SIZE
		seat_figure(who).mood_home()
	if not duo:
		say(Say.t("흔들리면 얼른 옆 돌로!"), 2.4)


# ───────────────────────── 차리기 ─────────────────────────

## 둥근 땅을 따라 조금 휘어진 못의 자리. col, row 는 돌 단위
func _at(col: float, row: float, high: float) -> Vector3:
	var x := (col - (Lava.COLS - 1) * 0.5) * GAP
	var z := (row - (Lava.ROWS - 1) * 0.5) * GAP
	return Vector3(x, _level + high - (x * x + z * z) / (PlanetMap.RADIUS * 2.0), z)


func _build() -> void:
	_level = 0.6
	for x: int in range(-5, 6):
		for z: int in range(-4, 5):
			var at := Vector2(x / 5.0 * HALF.x, z / 4.0 * HALF.y)
			_level = maxf(_level, stage.floor_at(at.x, at.y) + at.length_squared() / (PlanetMap.RADIUS * 2.0) + 0.5)
	stage.world.clear_band(stage.to_flat(-HALF.x, 0.0), stage.to_flat(HALF.x, 0.0), HALF.y + 6.0)
	stage.props.add_child(_pool())
	var stones := ["crackrock", "sulfur", "crackrock", "sugarstone", "crackrock"]
	for step: int in range(40):
		var way := Vector2.from_angle(TAU * step / 40.0)
		var out := 1.0 / pow(pow(absf(way.x), 4.0) + pow(absf(way.y), 4.0), 0.25)
		var at := Vector2(way.x * HALF.x, way.y * HALF.y) * out * 0.985
		var rock: Node3D = Clay.prop(stones[step % stones.size()])
		rock.scale = Vector3.ONE * (2.6 + 1.1 * fposmod(step * 0.618, 1.0)) * (0.62 if at.y > HALF.y * 0.6 else 1.0)
		rock.rotation.y = step * 2.4
		rock.position = Vector3(at.x, _level - at.length_squared() / (PlanetMap.RADIUS * 2.0) - 0.7, at.y)
		stage.props.add_child(rock)
	_swell = _make_swell()
	_swell.visible = false
	stage.props.add_child(_swell)
	_stones = []
	var mesh := _slab()
	var carved := _star_mark()
	for n: int in range(Lava.COLS * Lava.ROWS):
		var stone := MeshInstance3D.new()
		stone.mesh = mesh
		stone.material_override = Clay.material("clay")
		var star := MeshInstance3D.new()
		star.mesh = carved
		star.material_override = Clay.material("clay")
		star.position.y = 0.07
		star.rotation.y = -n * 1.571               # 돌은 저마다 돌려 놓았지만 별은 모두 바로 선다
		star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		star.visible = false
		stone.add_child(star)
		stage.props.add_child(stone)
		_stones.append(stone)
	# 뜨거운 노란빛 위에서도 각설탕이 도드라지게 어두운 테두리를 두른다
	var rim := StandardMaterial3D.new()
	rim.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rim.cull_mode = BaseMaterial3D.CULL_FRONT
	rim.albedo_color = Ui.INK
	rim.grow = true
	rim.grow_amount = 0.075
	_lumps = []
	for _n: int in range(Lava.SHOWN):
		var lump: Node3D = Clay.prop("cube")
		for piece: Node in lump.find_children("*", "MeshInstance3D", true, false):
			(piece as MeshInstance3D).set_instance_shader_parameter("warm_glow", 0.18)
			(piece as MeshInstance3D).material_overlay = rim
		lump.visible = false
		stage.props.add_child(lump)
		_lumps.append(lump)
	_rings = []
	_bubbles = []
	_homes = []
	for who: int in range(2):
		var home := _flat_ring(Seats.INKS[who], 0.17)
		home.visible = false
		stage.props.add_child(home)
		_homes.append(home)
		var mark := _flat_ring(Seats.INKS[who], 0.13)
		stage.props.add_child(mark)
		_rings.append(mark)
		var bubble := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 4.0
		ball.height = 8.0
		bubble.mesh = ball
		bubble.material_override = Clay.material("glass")
		bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bubble.visible = false
		stage.props.add_child(bubble)
		_bubbles.append(bubble)


func _pool() -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var around := 72
	var rings := 12
	for ring: int in range(rings + 1):
		for step: int in range(around):
			var way := Vector2.from_angle(TAU * step / around)
			var out := 1.0 / pow(pow(absf(way.x), 4.0) + pow(absf(way.y), 4.0), 0.25) * ring / rings
			var at := Vector2(way.x * HALF.x, way.y * HALF.y) * out
			tool.set_color(Color(clampf((1.0 - float(ring) / rings) * 5.0, 0.0, 1.0), 0, 0))
			tool.set_uv(at)
			tool.set_normal(Vector3.UP)
			tool.add_vertex(Vector3(at.x, _level - at.length_squared() / (PlanetMap.RADIUS * 2.0), at.y))
	for ring: int in range(rings):
		for step: int in range(around):
			var a := ring * around + step
			var b := ring * around + (step + 1) % around
			for index: int in [a, a + around, b, b, a + around, b + around]:
				tool.add_index(index)
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://scenes/surface/shaders/stream.gdshader")
	paint.set_shader_parameter("kind", 2)
	paint.set_shader_parameter("deep", Color("#a82c06"))
	paint.set_shader_parameter("light", Color("#ffb23e"))
	paint.set_shader_parameter("still", 1.0)
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


## 물결 한 줄. 길이는 z 로 -1~1, 앞머리는 +x 쪽. 앞은 가파르고 밝게 달아올라 있고, 뒤는 검붉은 껍질이 길게 처진다.
static func _make_swell() -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: Array = [[-8.0, -0.6, "#a82c06"], [-6.2, 0.35, "#8e2407"], [-4.2, 1.15, "#b5360a"], [-2.4, 1.85, "#e2570f"], [-1.0, 2.35, "#ff8a1f"], [0.2, 2.45, "#ffc24a"], [1.1, 2.0, "#ffd977"], [1.55, 1.1, "#ffb23e"], [1.7, -0.6, "#ff8a1f"]]
	var long := 44
	var spot := func(row: int, step: int) -> Vector3:
		var z := lerpf(-1.0, 1.0, float(step) / long)
		var roll := 0.5 * sin(z * 9.0 + 0.6) + 0.35 * sin(z * 17.0 + 2.0)
		var ends := 1.0 - 0.55 * pow(absf(z), 6.0)
		return Vector3(float(rows[row][0]) + roll, float(rows[row][1]) * ends * (1.0 + 0.12 * sin(z * 13.0 + row * 0.5)), z)
	for row: int in range(rows.size() - 1):
		for step: int in range(long):
			for corner: Array in [[row, step], [row + 1, step], [row + 1, step + 1], [row, step], [row + 1, step + 1], [row, step + 1]]:
				tool.set_smooth_group(0)
				tool.set_color(Color(Color(str(rows[corner[0]][2])), 1.0))
				tool.add_vertex(spot.call(corner[0], corner[1]))
	tool.generate_normals()
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	node.material_override = Clay.material("clay")
	node.set_instance_shader_parameter("warm_glow", 0.75)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


func _show_swell() -> void:
	var since: float = lava.clock - _told_wave
	var x: float = (lava.crest(since) - (Lava.COLS - 1) * 0.5) * GAP
	_swell.visible = since >= 0.0 and x < HALF.x - 0.5
	if not _swell.visible:
		return
	# 못의 둥근 가장자리를 따라 길이가 달라지고, 처음에는 솟아오르고 끝에서는 잦아든다
	var part := clampf(absf(x) / HALF.x, 0.0, 0.985)
	var half := HALF.y * pow(1.0 - pow(part, 4.0), 0.25)
	var tall := smoothstep(0.0, 0.7, since) * (1.0 - smoothstep(HALF.x - 7.0, HALF.x - 0.5, x))
	_swell.position = Vector3(x, _level - x * x / (PlanetMap.RADIUS * 2.0) - 0.35, 0.0)
	_swell.scale = Vector3(1.0, maxf(tall * 0.76, 0.05) * (1.0 + 0.06 * sin(lava.clock * 9.0)), half * 0.97)


## 단단한 돌에 새긴 별. 돌과 용암이 둘 다 노랗게 보여도 모양으로 알아본다.
static func _star_mark() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim: Array = []
	for step: int in range(10):
		var turn := -PI * 0.5 + TAU * step / 10.0
		rim.append(Vector3(cos(turn), 0.0, sin(turn)) * (1.42 if step % 2 == 0 else 0.68))
	for step: int in range(10):
		for corner: Vector3 in [Vector3.ZERO, rim[step], rim[(step + 1) % 10]]:
			tool.set_normal(Vector3.UP)
			tool.set_color(Ui.INK)
			tool.add_vertex(corner)
	return tool.commit()


## 모서리가 닳은 현무암 한 장. 윗면이 y = 0
static func _slab() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var around := 26
	var rows: Array = [[0.0, 0.0, "#d9cfae"], [0.80, 0.02, "#d9cfae"], [0.93, -0.12, "#b7a884"], [1.0, -0.42, "#6d5746"], [0.98, -1.2, "#4b3a33"], [0.86, -2.6, "#3a2620"]]
	var spot := func(row: int, step: int) -> Vector3:
		var turn := TAU * step / around
		var wide := 2.38 * float(rows[row][0]) * (1.0 + 0.05 * sin(turn * 3.0 + 0.7) + 0.035 * sin(turn * 5.0 + 2.1))
		# 모난 듯 둥근 돌
		var out := 1.0 / pow(pow(absf(cos(turn)), 3.0) + pow(absf(sin(turn)), 3.0), 1.0 / 3.0)
		return Vector3(cos(turn) * wide * out, rows[row][1], sin(turn) * wide * out)
	for row: int in range(rows.size() - 1):
		for step: int in range(around):
			var a: Vector3 = spot.call(row, step)
			var b: Vector3 = spot.call(row, step + 1)
			var c: Vector3 = spot.call(row + 1, step)
			var d: Vector3 = spot.call(row + 1, step + 1)
			for corner: Array in [[a, row], [d, row + 1], [b, row], [a, row], [c, row + 1], [d, row + 1]]:
				tool.set_smooth_group(0 if row > 1 else 1)
				tool.set_color(Color(Color(str(rows[corner[1]][2])), 1.0))
				tool.add_vertex(corner[0])
	tool.generate_normals()
	return tool.commit()


# ───────────────────────── 놀이 ─────────────────────────

func press(name_: String) -> void:
	_go(0, name_)


func press_by(who: int, name_: String) -> void:
	_go(who, name_)


func _go(who: int, name_: String) -> void:
	if Lava.WAYS.has(name_) and is_mine(who) and _over < 0.0:
		_hop(who, Lava.WAYS[name_])


func _hop(who: int, way: Vector2i) -> void:
	if lava.hop(who, way):
		var cell: Vector2i = lava.runners[who]["cell"]
		if duo:
			_send(who, {"hop": [cell.x, cell.y]})
		_hear_hop(who)


func _hear_hop(who: int) -> void:
	Sfx.play("hop", 0.7 if is_mine(who) and (duo or who == 0) else 0.3, 1.0 + 0.1 * who)


## 누른 돌 쪽으로 한 칸
func touch(at: Vector2, kind: String) -> void:
	if kind != "down" or (duo and both_here()):
		return
	var who := my_seat() if duo else 0
	var here: Vector2i = lava.runners[who]["cell"]
	var best := here
	var least := 90.0
	for n: int in range(Lava.COLS * Lava.ROWS):
		var cell: Vector2i = Lava.cell_of(n)
		var far: float = stage.on_screen(_at(cell.x, cell.y, 0.9)).distance_to(at)
		if far < least:
			least = far
			best = cell
	var way := best - here
	if way != Vector2i.ZERO:
		_hop(who, Vector2i(signi(way.x), 0) if absi(way.x) >= absi(way.y) else Vector2i(0, signi(way.y)))


## 이미 이 판에는 옮긴 일을 다른 컴퓨터에만 알린다.
func _send(who: int, what: Dictionary) -> void:
	if wire.is_valid():
		wire.call(who, what)


func can_take(_who: int, _what: Dictionary) -> bool:
	return true


static func _cell(value: Variant) -> Vector2i:
	if not value is Array or value.size() != 2:
		return Vector2i(-1, -1)
	return Vector2i(clampi(int(value[0]), 0, Lava.COLS - 1), clampi(int(value[1]), 0, Lava.ROWS - 1))


## 다른 컴퓨터에서 온 일이거나, 두 판에 함께 옮길 일
func do_deed(who: int, what: Dictionary) -> void:
	if what.has("hop"):
		lava.leap(who, _cell(what["hop"]))
		_hear_hop(who)
	elif what.has("fall"):
		_fall(who)
	elif what.has("lift"):
		lava.lift(who, _cell(what["lift"]))
		Sfx.play("pop", 0.6)
	elif what.has("take"):
		_take(who, int(what["take"]), float(what["at"]))
	elif what.has("won"):
		var won: Array = what["won"]
		if won.size() == 2 and phase == "play":
			finish_duo(-1 if won[0] == won[1] else (0 if won[0] > won[1] else 1), absi(int(won[0]) - int(won[1])) <= 1)


func _fall(who: int) -> void:
	lava.drop(who)
	var node: Node3D = seat_figure(who)
	node.set_mood("oh")
	Sfx.play("sputter", 0.8 if is_mine(who) else 0.4)
	if duo or who == 0:
		pop([Say.t("앗 뜨거!"), Say.t("퐁당!")][rng.randi() % 2], stage.on_screen(_at(lava.runners[who]["cell"].x, lava.runners[who]["cell"].y, 5.0)), Seats.INKS[who] if duo else Ui.PAPER, 44)
	else:
		say(Say.t("앗 뜨거, 앗 뜨거!"), 1.4)


func _take(who: int, n: int, at: float) -> void:
	var fresh: bool = lava.owner_of(n) < 0
	lava.claim(who, n, at)
	if not fresh:
		return
	var got: int = lava.score(who)
	var cell: Vector2i = Lava.cell_of(lava.sugar[n])
	if duo or who == 0:
		Sfx.note(392.0 * pow(1.0595, [0, 2, 4, 7, 9, 12, 14, 16][clampi(got - 1, 0, 7)]) * (1.0 if who == 0 else 1.335), 0.55, 0.5)
		pop("%d" % got, stage.on_screen(_at(cell.x, cell.y, 6.0)), Seats.INKS[who] if duo else Ui.STAR, 56)
	else:
		Sfx.play("pop", 0.5, 1.2)
	seat_figure(who).set_mood("open")
	if got >= Lava.NEED and _over < 0.0:
		_over = 0.0
		seat_figure(who).cheer(2.0)
		stage.cheer_crowd()


func play(delta: float) -> void:
	if _over < 0.0:
		_think(delta)
	for told: Array in lava.advance(delta, [is_mine(0) or not duo, is_mine(1) or not duo]):
		_hear(told)
	if _over >= 0.0:
		_over += delta
		if _over > 1.4:
			_settle()
			if phase != "play":
				return
	_draw_all(delta)


func _hear(told: Array) -> void:
	match told[0]:
		"wave":
			if _over >= 0.0:
				return
			_told_wave = lava.clock
			Sfx.play("slam", 0.7, 0.6)
			stage.shake(0.45)
		"down":
			Sfx.play("wade", 0.25, 0.8)
		"land":
			var who: int = told[1]
			Sfx.play("land", 0.5 if duo or who == 0 else 0.2)
			seat_figure(who).mood_home()
			if _over >= 0.0 or team or (duo and not is_mine(who)):
				return
			var here := Lava.number(lava.runners[who]["cell"])
			for n: int in lava.shown():
				if lava.sugar[n] == here:
					deed(who, {"take": n, "at": snappedf(lava.clock, 0.001)})
		"join":
			_join()
		"next":
			_hop(told[1], lava.runners[told[1]]["want"])
		"fall":
			deed(told[1], {"fall": 1})
		"lift":
			var cell: Vector2i = lava.haven(told[1])
			deed(told[1], {"lift": [cell.x, cell.y]})
		"back":
			seat_figure(told[1]).mood_home()
			Sfx.play("pop", 0.6, 1.3)
			if team and _over < 0.0:
				_remind = lava.clock


## 쌍둥이 설탕을 함께 집었다.
func _join() -> void:
	_got.append(2)
	pips(Lava.PAIRS, _got)
	var step: int = [0, 2, 4, 7, 9, 12][mini(_got.size() - 1, 5)]
	for voice: int in range(2):
		Sfx.note(392.0 * pow(1.0595, step + voice * 4), 0.6, 0.45)
		seat_figure(voice).set_mood("open")
		seat_figure(voice).pop_mark("heart", 1.2)
	pop(Say.t("함께 집었어요!"), stage.on_screen(_at((Lava.COLS - 1) * 0.5, 0.6, 5.0)), Ui.STAR, 52)
	if lava.joined >= Lava.PAIRS and _over < 0.0:
		_over = 0.0
		for who: int in range(2):
			seat_figure(who).cheer(2.0)
		stage.cheer_crowd()


## 이웃(그리고 스스로 해 보는 검사)이 다음 돌을 고른다.
func _think(delta: float) -> void:
	for who: int in range(2):
		var made: bool = who == 1 and not duo
		if not made and not (auto and is_mine(who)):
			continue
		_thinks[who] -= delta
		if _thinks[who] > 0.0 or lava.runners[who]["state"] != "stand":
			continue
		var way: Vector2i = lava.think(who)
		var slip: float = SLIP[tier] if made else (0.05 if duo else 0.0)
		if way != Vector2i.ZERO and rng.randf() < slip:
			way = Lava.WAYS.values()[rng.randi() % 4]
		if way != Vector2i.ZERO:
			if not made:
				show_key(Lava.WAYS.find_key(way), who)
			_hop(who, way)
			_thinks[who] = (float(Lava.PAUSE[tier]) * (1.3 if easy else 1.0) if made else (0.5 + 0.1 * who if duo else 0.3)) * rng.randf_range(0.8, 1.2)
		else:
			_thinks[who] = 0.12


func _settle() -> void:
	var own: int = lava.score(0)
	var other: int = lava.score(1)
	if team:
		finish_team(Lava.stars_together(int(lava.runners[0]["falls"]) + int(lava.runners[1]["falls"])))
	elif duo:
		if is_mine(0):
			deed(0, {"won": [own, other]})
	else:
		if own < Lava.NEED:
			say(Say.t("헤헤, 이번엔 내가 먼저!"), 2.0)
		finish_play(Lava.stars(own, other, lava.runners[0]["falls"]))


# ───────────────────────── 그리기 ─────────────────────────

## 돌 윗면의 높이. 가라앉으면 용암 밑으로 내려간다.
func _top(n: int) -> float:
	# 물결이 올 때 단단한 돌은 물결보다 높이 솟는다
	var high := 1.15 + 1.0 * smoothstep(0.0, 0.5, lava.clock - _told_wave) * smoothstep(0.0, 0.6, lava.steady[n] - lava.clock)
	var sink: float = lava.sink[n]
	if sink >= Lava.NEVER:
		return high
	if lava.clock < sink:
		return high - 0.35 * lava.shiver(n)
	return lerpf(high - 0.35, -2.4, smoothstep(0.0, 0.55, lava.clock - sink)) if lava.back[n] - lava.clock > 0.5 else lerpf(high, -2.4, smoothstep(0.0, 0.5, lava.back[n] - lava.clock))


func _draw_all(delta: float) -> void:
	var clock: float = lava.clock
	_show_swell()
	for n: int in range(_stones.size()):
		var cell: Vector2i = Lava.cell_of(n)
		var stone: MeshInstance3D = _stones[n]
		var shiver: float = lava.shiver(n)
		var shake := Vector3(sin(clock * 47.0 + n), 0, cos(clock * 41.0 + n * 2.0)) * 0.11 * shiver
		stone.position = _at(cell.x, cell.y, _top(n)) + shake
		stone.rotation = Vector3(sin(clock * 23.0 + n) * 0.045 * shiver, n * 1.571, cos(clock * 21.0 + n) * 0.045 * shiver)
		var steady: bool = lava.is_steady(n)
		stone.get_child(0).visible = steady
		stone.set_instance_shader_parameter("tint", Ui.STAR if steady else Color.WHITE.lerp(Color("#ff9d5c"), shiver * 0.75))
		stone.set_instance_shader_parameter("warm_glow", (0.35 + 0.15 * sin(clock * 7.0)) if steady else 0.10 + 0.30 * shiver)
	var spots: Array = lava.shown().map(func(n: int) -> int: return lava.sugar[n])
	if team:
		spots = lava.twins[lava.joined] if lava.joined < lava.twins.size() else []
	for slot: int in range(_lumps.size()):
		var lump: Node3D = _lumps[slot]
		lump.visible = slot < spots.size() and _over < 0.0
		_homes[slot].visible = team and lump.visible
		if not lump.visible:
			continue
		var n: int = spots[slot]
		var cell: Vector2i = Lava.cell_of(n)
		lump.position = _at(cell.x, cell.y, maxf(_top(n), 0.4) + 0.75 + 0.3 * sin(clock * 2.6 + slot * 2.0))
		lump.rotation = Vector3(0.25, clock * 1.1 + slot, 0.2)
		lump.scale = Vector3.ONE * 2.1
		if team:
			# 제 색의 고리. 한 사람이 먼저 서서 기다리면 두 고리가 함께 뛴다
			var beat := 0.12 * absf(sin(clock * 6.0)) if lava.on_twin(0) or lava.on_twin(1) else 0.0
			_homes[slot].position = _at(cell.x, cell.y, maxf(_top(n), 0.4) + 0.16)
			var again := clampf(1.0 - (clock - _remind) / 2.2, 0.0, 1.0)
			beat += 0.42 * again * absf(sin((clock - _remind) * 5.0))
			_homes[slot].scale = Vector3(2.15 + beat * 2.0, 1.4 + 2.4 * again, 2.15 + beat * 2.0)
			lump.scale *= 1.0 + 0.35 * again * absf(sin((clock - _remind) * 5.0))
			if lava.on_twin(slot):
				lump.position.y += 4.6
	for who: int in range(2):
		_pose(who, delta)


func _pose(who: int, delta: float) -> void:
	var one: Dictionary = lava.runners[who]
	var node: Node3D = seat_figure(who)
	var here: Vector2i = one["cell"]
	var from: Vector2i = one["from"]
	var at := _at(here.x, here.y, maxf(_top(Lava.number(here)), 0.2))
	var tilt := 0.0
	node.flying = 0.0
	_bubbles[who].visible = false
	match one["state"]:
		"hop":
			var t: float = 1.0 - float(one["left"]) / Lava.HOP
			var start := _at(from.x, from.y, _top(Lava.number(from)))
			at = start.lerp(at, t) + Vector3(0, HIGH * 4.0 * t * (1.0 - t), 0)
			node.flying = sin(t * PI)
			var way := Vector2(here - from)
			if way != Vector2.ZERO:
				_turns[who] = lerp_angle(_turns[who], atan2(-way.x, -way.y), 1.0 - exp(-delta * 22.0))
		"sink":
			var t: float = 1.0 - float(one["left"]) / Lava.SINKING
			at = _at(here.x, here.y, lerpf(0.4, -1.6, t))
			tilt = sin(t * 18.0) * 0.18
		"lift":
			var t: float = 1.0 - float(one["left"]) / Lava.LIFTING
			var start := _at(from.x, from.y, -1.0)
			at = start.lerp(_at(here.x, here.y, 1.2), smoothstep(0.15, 1.0, t)) + Vector3(0, 6.0 * sin(t * PI), 0)
			_bubbles[who].visible = true
			_bubbles[who].position = at + Vector3(0, 2.6, 0)
		"stand":
			# 서 있을 때는 카메라 쪽으로 조금 돌아본다
			_turns[who] = lerp_angle(_turns[who], PI + (0.5 if who == 0 else -0.5), 1.0 - exp(-delta * 2.0))
	_spots[who] = at
	_asides[who] = (_asides[who] as Vector3).lerp(_apart(who), 1.0 - exp(-delta * 26.0))
	var aside: Vector3 = _asides[who]
	node.position = at + aside
	node.basis = Basis.from_euler(Vector3(0, _turns[who], tilt)).scaled(Vector3.ONE * SIZE)
	var mark: Node3D = _rings[who]
	mark.visible = one["state"] in ["stand", "hop"] and (duo or who == 0)
	if mark.visible:
		mark.position = _at(lerpf(here.x, from.x, float(one["left"]) / Lava.HOP if one["state"] == "hop" else 0.0), lerpf(here.y, from.y, float(one["left"]) / Lava.HOP if one["state"] == "hop" else 0.0), _top(Lava.number(here)) + 0.12) + aside
		mark.scale = Vector3(1.55, 1.0, 1.55)


## 힘 모으기: 먼저 도착한 쪽의 돌이 얼마나 버틸지 보여 주어, 친구가 서두를지 돌아 나올지 정하게 한다.
func _draw_wait(c: Control) -> void:
	for who: int in range(2):
		if not lava.on_twin(who) or _over >= 0.0:
			continue
		var n: int = lava.twins[lava.joined][who]
		var left := clampf((float(lava.sink[n]) - lava.clock) / lava.hold(), 0.0, 1.0)
		var at: Vector2 = stage.head_of(seat_figure(who)) - Vector2(0, 70)
		c.draw_circle(at, 30.0, Ui.STAMP_PAPER, true, -1.0, true)
		c.draw_arc(at, 30.0, 0, TAU, 48, Ui.INK, 3.0, true)
		c.draw_arc(at, 20.0, -PI * 0.5, -PI * 0.5 + TAU * left, 40, Seats.INKS[who], 14.0, true)


## 같은 돌에 섰거나 스치듯 건너뛸 때 저마다 반씩 비키는 만큼. 돌 밖으로 나가지 않게 조금만 비킨다.
func _apart(who: int) -> Vector3:
	const ROOM := 3.6
	const MOST := 1.4
	var off: Vector3 = _spots[who] - _spots[1 - who]
	var high := absf(off.y)
	off.y = 0.0
	var far := off.length()
	if far >= ROOM or high > 5.0:
		return Vector3.ZERO
	var way := off / far if far > 0.2 else Vector3(who * 2.0 - 1.0, 0, 0)
	return way * minf((ROOM - far) * 0.5 + 0.1, MOST)


func paint(c: Control) -> void:
	if phase != "play":
		return
	if team:
		_draw_wait(c)
	else:
		versus(c, lava.score(0), lava.score(1), Lava.NEED)
	if lava.clock - _told_wave < 2.2 and _over < 0.0:
		var words := Say.t("용암 물결이 와요! 노란 돌로!")
		var wide := Ui.font("bold").get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.BODY).x + 44.0
		var area := Rect2((c.size.x - wide) * 0.5, 104, wide, 46)
		c.draw_style_box(Ui.box(Ui.STAR), area)
		words_at(c, words, area.get_center(), Ui.BODY)
