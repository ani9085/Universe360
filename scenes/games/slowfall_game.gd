extends "res://scenes/games/lap_sheet.gd"
## 미란다 느린 낙하(천왕성의 이웃들과 가는 소풍). 20 km 절벽을 따라 떨어지며, 함께 떨어지는 편지를 모으고 베개를 펴서 내려앉는다.
## 규칙은 src/content/slowfall.gd. 무대는 천왕성 위 높은 곳에 따로 차린다(좌표: x 오른쪽, y 위, z 카메라 쪽).

const Fall := preload("res://src/content/slowfall.gd")
const ALOFT := 2600.0
const EYE := Vector3(6.5, 7.0, 49.0)
const TILE := 64.0                        ## 절벽 한 장의 높이
const ICE := [Color("#98a4b0"), Color("#76838f"), Color("#b7c2ca"), Color("#56626e")]
const FEET := 4.0                         ## 인형의 한가운데에서 발까지

var fall: RefCounted
var _set: Node3D
var _tiles: Array = []
var _top: Node3D
var _floor: Node3D
var _notes: Array = []
var _shelves: Array = []
var _pillows: Array = []
var _slide := 0.0
var _after := 0.0
var _puffs: Array = []
var _auto_way := Vector2.ZERO
var _tilt := 0.0


func info() -> Dictionary:
	return {
		"style": "stage",
		"goal": Say.t("미란다의 높은 절벽을 천천히 떨어지며, 가방에서 새어 나온 편지를 모아요."),
		"how": [[["←", "→", "↑", "↓"], Say.t("공기를 훅 뿜어 움직여요. 멈추려면 반대쪽으로 뿜어요.")], Say.t("아래에서 올라오는 얼음 선반은 비켜요."), [["Space"], Say.t("바닥이 가까워지면 노란 칸에서 베개를 펴요.")]],
		"keys": [[["←", "→", "↑", "↓"], Say.t("움직이기")], [["Space"], Say.t("베개 펴기")]],
		"why_title": Say.t("편지는 왜 옆에 둥둥 떠 있을까요?"),
		"why": Say.t("무엇이든 똑같이 빨라지며 떨어져서, 함께 떨어지면 서로 떠 있는 것처럼 보여요. 미란다의 절벽 베로나 루페스는 높이가 20킬로미터쯤인데, 중력이 아주 약해서 바닥까지 12분쯤 걸려요. 그래도 끝에는 시속 200킬로미터라 베개가 꼭 필요하고요. 지구에서는 절대 따라 하면 안 돼요!"),
		"lines": {3: Say.t("편지도 무사, 우리도 무사! 베개가 폭신하게 받아 줬어요."), 2: Say.t("12분 동안의 낙하산 없는 소풍, 어땠어요?"), 1: Say.t("몇 통은 미란다에 남았어요. 뿜은 만큼 미끄러지니 조금씩만 눌러 봐요.")},
	}


func prepare() -> void:
	fall = Fall.new().setup(tier, easy, _real_gravity(), 1)
	var world: Node3D = stage.world
	world.clear_sky = 1.0
	world.show_motes(false)
	world.show_clouds(false)
	_slide = 0.0
	_after = 0.0
	_build()
	for node: Node3D in stage.crowd:
		node.visible = false
	_draw_all(0.0)
	_camera(0.0)


func begin() -> void:
	fall.setup(tier, easy, _real_gravity(), deal.randi())
	_make_shelves()
	_slide = 0.0
	_after = 0.0
	Sfx.play("whoosh", 0.7)
	say(Say.t("하암… 가방이 열렸네. 편지 좀 잡아 줘."), 2.8)


func _exit_tree() -> void:
	super._exit_tree()
	if stage != null and is_instance_valid(stage) and is_instance_valid(stage.world):
		stage.world.clear_sky = 0.0
		stage.world.show_motes(true)
		stage.world.show_clouds(true)


func _real_gravity() -> float:
	var real: Variant = _main.session.catalog.get_body("sol.uranus.miranda").get("surface_gravity_ms2")
	return float(real) if real != null else 0.0773


# ───────────────────────── 차리기 ─────────────────────────

func _build() -> void:
	_set = Node3D.new()
	stage.props.add_child(_set)
	# 해가 카메라 왼쪽 어깨 너머에서 비추게 돌려 놓는다
	var sun: Vector3 = stage.world.sun_way
	var toward := Vector3(sun.x, 0, sun.z).normalized().rotated(Vector3.UP, deg_to_rad(42.0))
	_set.global_transform = Transform3D(Basis(Vector3.UP.cross(toward), Vector3.UP, toward), Vector3(0, ALOFT, 0))
	_tiles = []
	var mesh := _cliff()
	for _n: int in range(4):
		var tile := MeshInstance3D.new()
		tile.mesh = mesh
		tile.material_override = Clay.material("clay")
		_set.add_child(tile)
		_tiles.append(tile)
	_top = Node3D.new()
	_set.add_child(_top)
	_top.add_child(_brow())
	for number: int in range(7):
		var rock: Node3D = Clay.prop(["icechunk", "iceshard", "icespire"][number % 3])
		rock.scale = Vector3.ONE * (3.0 + number % 3)
		rock.position = Vector3(-38.0 + number * 8.0, -FEET - 0.4, -14.0 - (number * 7) % 11)
		_top.add_child(rock)
	_floor = _make_floor()
	_set.add_child(_floor)
	_set.add_child(_uranus())
	_notes = []
	for _n: int in range(Fall.LETTERS[-1]):
		var note := _envelope()
		note.visible = false
		_set.add_child(note)
		_notes.append(note)
	_pillows = []
	for who: int in range(2):
		var pillow := _pillow(Ui.STAMP_PAPER if who == 0 else Color("#8ed3cf"))
		_set.add_child(pillow)
		_pillows.append(pillow)
	_puffs = []
	for _n: int in range(10):
		var puff := _clay(SphereMesh.new(), Color("#eef6f8"), 0.5)
		puff.visible = false
		puff.set_meta("age", 9.0)
		_set.add_child(puff)
		_puffs.append(puff)
	_shelves = []
	_make_shelves()


func _make_shelves() -> void:
	for shelf: Node3D in _shelves:
		shelf.queue_free()
	_shelves = []
	for ledge: Dictionary in fall.ledges:
		var shelf := _shelf(ledge["wide"])
		shelf.visible = false
		_set.add_child(shelf)
		_shelves.append(shelf)


## 위아래로 이어 붙는 얼음 절벽 한 장. 오른쪽 끝에서 뒤로 물러나 하늘이 보인다.
func _cliff() -> ArrayMesh:
	var luck := FastNoiseLite.new()
	luck.seed = 7
	luck.frequency = 0.045
	luck.fractal_octaves = 3
	var cols := 40
	var rows := 20
	var spot := func(col: int, row: int) -> Vector3:
		var x := lerpf(-84.0, 27.0, float(col) / cols)
		var y := lerpf(-TILE * 0.5, TILE * 0.5, float(row) / rows)
		# 원통 위의 잡음이라 위와 아래가 매끄럽게 이어진다
		var turn := TAU * float(row % rows) / rows
		var rough := luck.get_noise_3d(x, cos(turn) * TILE / TAU, sin(turn) * TILE / TAU)
		var fold := absf(sin(x * 0.16 + rough * 2.2)) * 4.0
		var back := pow(maxf(x - 15.0, 0.0) / 12.0, 2.0) * 34.0
		var jag := 0.0 if col in [0, cols] else 0.9 * sin(col * 12.9 + (row % rows) * 78.2)
		return Vector3(x + jag, y, -11.0 + rough * 9.0 + fold - back)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for col: int in range(cols):
		for row: int in range(rows):
			var a: Vector3 = spot.call(col, row)
			var b: Vector3 = spot.call(col + 1, row)
			var c: Vector3 = spot.call(col + 1, row + 1)
			var d: Vector3 = spot.call(col, row + 1)
			if row == rows - 1:
				c = spot.call(col + 1, 0) + Vector3(0, TILE, 0)
				d = spot.call(col, 0) + Vector3(0, TILE, 0)
			for three: Array in [[a, d, b], [b, d, c]]:
				var middle: Vector3 = (three[0] + three[1] + three[2]) / 3.0
				var band := luck.get_noise_2d(middle.x * 0.35 + middle.y * 0.0, 400.0 + 20.0 * cos(TAU * middle.y / TILE))
				var ink: Color = ICE[1].lerp(ICE[0], smoothstep(-0.25, 0.1, band)).lerp(ICE[2], smoothstep(0.12, 0.4, band))
				ink = ink.lerp(ICE[3], smoothstep(-9.0, -17.0, middle.z) * 0.7)
				var normal: Vector3 = (three[2] - three[0]).cross(three[1] - three[0]).normalized()
				for corner: Vector3 in three:
					tool.set_color(Color(ink, 1.0))
					tool.set_normal(normal)
					tool.add_vertex(corner)
	return tool.commit()


## 떠나온 자리. 절벽 끝에서 처마처럼 튀어나온 울퉁불퉁한 땅
func _brow() -> MeshInstance3D:
	var luck := FastNoiseLite.new()
	luck.seed = 11
	luck.frequency = 0.06
	# 옆에서 본 모양(z, y). 뒤에서 앞으로 나와 밑으로 말려 들어간다
	var side := [Vector2(-90, 1), Vector2(-52, 0.6), Vector2(-28, 0.2), Vector2(-12, 0), Vector2(-3, 0), Vector2(4, 0), Vector2(7.5, -0.7), Vector2(7.0, -4.0), Vector2(1.5, -8.5), Vector2(-6, -12.5), Vector2(-20, -17)]
	var cols := 34
	var spot := func(col: int, row: int) -> Vector3:
		var x := lerpf(-92.0, 25.0, float(col) / cols)
		var one: Vector2 = side[row]
		var rough := luck.get_noise_2d(x, row * 23.0)
		var stand := 1.0 - smoothstep(8.0, 22.0, absf(x))
		var back := pow(maxf(x - 13.0, 0.0) / 12.0, 2.0) * 26.0
		var bump := rough * (3.2 if row < 5 else 2.4) * (1.0 - stand if row in [3, 4, 5] else 1.0)
		return Vector3(x + 1.2 * sin(col * 7.1 + row * 3.0), one.y - FEET + bump, one.x - back + rough * (4.0 if row > 4 else 0.0))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for col: int in range(cols):
		for row: int in range(side.size() - 1):
			var a: Vector3 = spot.call(col, row)
			var b: Vector3 = spot.call(col + 1, row)
			var c: Vector3 = spot.call(col + 1, row + 1)
			var d: Vector3 = spot.call(col, row + 1)
			for three: Array in [[a, b, d], [b, c, d]]:
				var normal: Vector3 = (three[2] - three[0]).cross(three[1] - three[0]).normalized()
				var middle: Vector3 = (three[0] + three[1] + three[2]) / 3.0
				var ink: Color = ICE[1].lerp(ICE[0], smoothstep(-0.3, 0.3, luck.get_noise_2d(middle.x, middle.z)))
				for corner: Vector3 in three:
					tool.set_color(Color(ink, 1.0))
					tool.set_normal(normal)
					tool.add_vertex(corner)
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	node.material_override = Clay.material("clay")
	return node


## 절벽에서 튀어나온 얼음 선반. 위는 하얗고 아래로 고드름이 달린다.
func _shelf(wide: float) -> Node3D:
	var root := Node3D.new()
	var slab := _box(Vector3(wide, 1.5, 18.0), Color("#f4fafb"), 0.16)
	slab.position = Vector3(0, -0.75, -6.5)
	root.add_child(slab)
	var lip := _box(Vector3(wide + 0.8, 0.7, 18.6), Color("#7fc4d6"), 0.12)
	lip.position = Vector3(0, -1.75, -6.5)
	root.add_child(lip)
	var many := int(wide / 1.7)
	for number: int in range(many):
		var cone := CylinderMesh.new()
		cone.top_radius = 0.75
		cone.bottom_radius = 0.0
		cone.height = 2.2 + fposmod(number * 1.618, 1.0) * 3.0
		cone.radial_segments = 8
		var drop := _clay(cone, Color("#a9dbe6"), 0.18)
		drop.position = Vector3((number + 0.5) * wide / many - wide * 0.5, -2.0 - cone.height * 0.5, 1.6)
		root.add_child(drop)
	return root


## 골이 지고 얼음덩이가 널린 바닥
func _make_floor() -> Node3D:
	var root := Node3D.new()
	var luck := FastNoiseLite.new()
	luck.seed = 3
	luck.frequency = 0.03
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var spot := func(col: int, row: int) -> Vector3:
		var x := -150.0 + col * 8.0
		var z := 96.0 - row * 8.0
		# 카메라가 서는 앞쪽은 낮고 고르게 둔다
		var calm := smoothstep(12.0, 40.0, Vector2(x, z).length()) * (1.0 - 0.85 * smoothstep(-8.0, 16.0, z))
		return Vector3(x, (luck.get_noise_2d(x, z) * 9.0 + 2.2 * sin((x + z) * 0.22)) * calm, z)
	for col: int in range(44):
		for row: int in range(41):
			var a: Vector3 = spot.call(col, row)
			var b: Vector3 = spot.call(col + 1, row)
			var c: Vector3 = spot.call(col + 1, row + 1)
			var d: Vector3 = spot.call(col, row + 1)
			for three: Array in [[a, d, b], [b, d, c]]:
				var normal: Vector3 = (three[2] - three[0]).cross(three[1] - three[0]).normalized()
				var middle: Vector3 = (three[0] + three[1] + three[2]) / 3.0
				var ink: Color = ICE[0].lerp(ICE[1], smoothstep(-0.3, 0.9, sin((middle.x + middle.z) * 0.22)))
				for corner: Vector3 in three:
					tool.set_color(Color(ink, 1.0))
					tool.set_normal(normal)
					tool.add_vertex(corner)
	var ground := MeshInstance3D.new()
	ground.mesh = tool.commit()
	ground.material_override = Clay.material("clay")
	root.add_child(ground)
	for number: int in range(16):
		var rock: Node3D = Clay.prop(["iceshard", "icespire", "iceshard"][number % 3])
		var way := Vector2.from_angle(number * 2.4) * (24.0 + number * 3.4)
		rock.scale = Vector3.ONE * (2.4 + number % 4)
		rock.position = Vector3(way.x, 0.2, -absf(way.y) - 12.0)
		rock.rotation.y = number
		root.add_child(rock)
	return root


## 미란다의 하늘에서 천왕성은 너비가 22도쯤이다(지구에서 보는 달의 마흔 배 남짓). 미란다는 거의 고리 면 위를 돌아서 고리가 실금처럼 보인다.
func _uranus() -> Node3D:
	var root := Node3D.new()
	var away := 1500.0
	var way := Vector3(0.53, 0.035, -1.0).normalized()
	root.position = EYE + way * away
	var body: Dictionary = _main.session.catalog.get_body("sol.uranus")
	var orbit: Variant = _main.session.catalog.get_body("sol.uranus.miranda").get("orbital_distance_km")
	var part := float(body.get("radius_km", 25362.0)) / (float(orbit) if orbit != null else 129872.6)
	var mesh := SphereMesh.new()
	mesh.radius = away * tan(asin(clampf(part, 0.05, 0.5)))
	mesh.height = mesh.radius * 2.0
	mesh.radial_segments = 64
	mesh.rings = 32
	var ball := MeshInstance3D.new()
	ball.mesh = mesh
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("#8fd6d8")
	paint.roughness = 1.0
	paint.emission_enabled = true
	paint.emission = Color("#1f5b66")
	paint.emission_energy_multiplier = 0.35
	paint.disable_fog = true
	ball.material_override = paint
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ball)
	# 고리 면에 거의 눈이 놓이게 눕힌다
	var lean := Vector3.RIGHT.rotated(Vector3.BACK, deg_to_rad(14.0))
	var up := (lean - way * (lean.dot(way) - sin(deg_to_rad(4.2)))).normalized()
	var turn := Basis(up.cross(way).normalized(), up, up.cross(way).normalized().cross(up))
	for wide: float in [1.64, 1.75, 2.0]:
		var ring := _flat_ring(Color("#5d7f8c"), 0.006 if wide < 2.0 else 0.014)
		((ring.material_override) as StandardMaterial3D).disable_fog = true
		ring.basis = turn.scaled_local(Vector3(1.0, 0.02, 1.0) * mesh.radius * wide)
		root.add_child(ring)
	return root


static func _envelope() -> Node3D:
	var root := Node3D.new()
	var paper := _box(Vector3(2.9, 1.9, 0.16), Ui.STAMP_PAPER, 0.35)
	root.add_child(paper)
	for side: float in [-1.0, 1.0]:
		for step: int in range(6):
			var dash := _box(Vector3(0.34, 0.16, 0.20), [Ui.POSTBOX, Ui.AIRBLUE][step % 2], 0.35)
			dash.position = Vector3(-1.2 + step * 0.48, side * 0.84, 0)
			root.add_child(dash)
	var seal := _rod(0.28, 0.24, Ui.POSTBOX, 0.35)
	seal.rotation.x = PI * 0.5
	root.add_child(seal)
	return root


## 접으면 등짐만 하고 펴면 침대만 한 베개
static func _pillow(color: Color) -> Node3D:
	var root := Node3D.new()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 28
	var spot := func(u: int, w: int) -> Vector3:
		var a := TAU * u / steps
		var b := PI * (float(w) / steps - 0.5)
		var round_ := func(value: float, power: float) -> float: return signf(value) * pow(absf(value), power)
		var out: float = round_.call(cos(b), 0.75)
		return Vector3(round_.call(cos(a), 0.55) * out, round_.call(sin(b), 1.0) * 0.46 * (1.0 - 0.10 * pow(absf(cos(a) * sin(a)) * 2.0, 2.0)), round_.call(sin(a), 0.55) * out)
	for u: int in range(steps):
		for w: int in range(steps):
			var ink := color if u % 7 != 0 else color.lerp(Color("#e08a7d"), 0.8)
			for corner: Array in [[u, w], [u + 1, w], [u + 1, w + 1], [u, w], [u + 1, w + 1], [u, w + 1]]:
				tool.set_color(Color(ink, 1.0))
				tool.set_smooth_group(0)
				tool.add_vertex(spot.call(corner[0], corner[1]))
	tool.generate_normals()
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	node.material_override = Clay.material("clay")
	node.set_instance_shader_parameter("warm_glow", 0.14)
	root.add_child(node)
	return root


# ───────────────────────── 놀이 ─────────────────────────

func press(name_: String) -> void:
	if name_ == "act":
		_puff_up()


func touch(at_: Vector2, kind: String) -> void:
	if kind == "down":
		if fall.ground_in() < Fall.LAST:
			_puff_up()
		held["mouse"] = at_
	elif kind == "move" and held.has("mouse"):
		held["mouse"] = at_
	elif kind == "up":
		held.erase("mouse")


func _puff_up() -> void:
	var how: int = fall.puff()
	if how < 0:
		return
	Sfx.play("unfurl", 1.0)
	Sfx.play("puffing", 0.8)
	var at_: Vector2 = stage.camera.unproject_position(_set.to_global(Vector3(fall.at.x, fall.at.y + 7.0, 0)))
	pop([Say.t("조금 어긋났어요"), Say.t("좋아요!"), Say.t("딱 맞았어요!")][how], at_, Ui.STAR if how == 2 else Ui.PAPER, 52)


func _way() -> Vector2:
	if auto:
		return _auto_way
	if held.has("mouse"):
		var here: Vector2 = stage.camera.unproject_position(_set.to_global(Vector3(fall.at.x, fall.at.y, 0)))
		var gap: Vector2 = held["mouse"] - here
		return Vector2(gap.x, -gap.y).limit_length(160.0) / 160.0 if gap.length() > 30.0 else Vector2.ZERO
	return Vector2((1.0 if held.has("right") else 0.0) - (1.0 if held.has("left") else 0.0), (1.0 if held.has("up") else 0.0) - (1.0 if held.has("down") else 0.0))


func play(delta: float) -> void:
	var way := _way()
	for told: Array in fall.advance(delta, way):
		_hear(told)
	if not fall.landed:
		_slide += fall.scroll() * delta
		_blow(way, delta)
	else:
		_after += delta
		if _after > 3.2:
			finish_play(fall.stars())
			return
	_draw_all(delta)
	_camera(delta)


func _hear(told: Array) -> void:
	match told[0]:
		"letter":
			var got: int = fall.got()
			Sfx.note(392.0 * pow(1.0595, [0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24, 26, 28, 31, 33, 36, 38, 40][mini(got - 1, 17)] * 0.75), 0.5, 0.5)
			pop("%d" % got, _screen(fall.letters[told[1]]["at"]), Ui.STAR, 44)
		"leak":
			Sfx.play("hop", 0.3)
			if told[1] == 4:
				say(Say.t("편지도 나도 너도 똑같이 떨어지는 중이야."), 2.6)
			elif told[1] == 9:
				say(Say.t("아직 한참 남았어. 한숨 자도 되겠다… 쿨."), 2.6)
		"bump":
			Sfx.play("thud", 0.9)
			stage.shake(0.6)
			stage.hero.set_mood("oh")
			pop(Say.t("콩!"), _screen(fall.at + Vector2(0, 5)), Ui.PAPER, 52)
			get_tree().create_timer(0.9).timeout.connect(stage.hero.mood_home)
		"down":
			Sfx.play("land", 1.0)
			Sfx.play("arrive", 0.7)
			stage.shake(0.8 if fall.pillow < 1.0 else 0.35)
			stage.hero.cheer(2.4)
			stage.guest.cheer(2.4)


func _screen(at_: Vector2) -> Vector2:
	return stage.camera.unproject_position(_set.to_global(Vector3(at_.x, at_.y, 0)))


# ───────────────────────── 그리기 ─────────────────────────

## 뿜은 숨이 반대쪽으로 흩어진다.
func _blow(way: Vector2, delta: float) -> void:
	for puff: MeshInstance3D in _puffs:
		var age: float = float(puff.get_meta("age")) + delta
		puff.set_meta("age", age)
		puff.visible = age < 0.5
		if puff.visible:
			puff.position += puff.get_meta("way") * delta * 16.0
			puff.scale = Vector3.ONE * lerpf(1.0, 2.0, age * 2.0) * (1.0 - age * 1.6)
	if way.length() < 0.2 or fall.dizzy > 0.0 or fmod(time, 0.07) > delta:
		return
	for puff: MeshInstance3D in _puffs:
		if float(puff.get_meta("age")) >= 0.5:
			puff.set_meta("age", 0.0)
			puff.set_meta("way", Vector3(-way.x + rng.randf_range(-0.25, 0.25), -way.y + rng.randf_range(-0.25, 0.25), rng.randf_range(-0.2, 0.3)))
			puff.position = Vector3(fall.at.x - way.x * 2.4, fall.at.y - way.y * 3.0, 0.5)
			break
	if fmod(time, 0.35) < delta:
		Sfx.play("puffing", 0.22, 1.5)


func _draw_all(delta: float) -> void:
	# 절벽 여러 장이 돌아가며 위로 흘러간다
	for number: int in range(_tiles.size()):
		var y := fposmod(_slide + number * TILE, TILE * _tiles.size()) - TILE * 1.5 - FEET
		(_tiles[number] as Node3D).position = Vector3(0, y, 0)
		(_tiles[number] as Node3D).visible = y - TILE * 0.5 < _slide - FEET - 1.0
	_top.position.y = _slide
	_top.visible = _slide < 120.0
	var gap := 0.0
	if not fall.landed:
		# 바닥까지 남은 거리: 남은 시간 동안 흘러갈 만큼
		gap = fall.ground_in() * Fall.SCROLL.y * 0.96
	_floor.position = Vector3(0, -gap - FEET - 0.4 + (fall.at.y if fall.landed else fall.at.y * (1.0 - smoothstep(0.0, 60.0, gap))), 0)
	_floor.visible = gap < 420.0
	for number: int in range(_notes.size()):
		var note: Node3D = _notes[number]
		note.visible = number < fall.letters.size() and fall.letters[number]["state"] == "float" and not fall.landed
		if note.visible:
			var one: Dictionary = fall.letters[number]
			note.position = Vector3(one["at"].x, one["at"].y, 0.6 + _leap_out().y)
			note.rotation = Vector3(0.35 * sin(fall.t * 0.9 + number), 0.5 * sin(fall.t * 0.7 + number * 2.0), fall.t * 0.35 * (1 if number % 2 == 0 else -1) + number)
	for number: int in range(_shelves.size()):
		var ledge: Dictionary = fall.ledges[number]
		var shelf: Node3D = _shelves[number]
		shelf.visible = ledge["y"] > -200.0 and not ledge["done"]
		if shelf.visible:
			shelf.position = Vector3(ledge["x"], ledge["y"], 0)
	_pose(stage.hero, 0, fall.at, delta)
	_pose(stage.guest, 1, fall.bag, delta)


## 절벽 끝에서 앞으로 폴짝 뛰어나갔다가, 벼랑 턱이 머리 위로 지나가면 제자리로 돌아온다. (높이, 앞쪽)
func _leap_out() -> Vector2:
	if fall.t <= 0.0 or fall.t > 4.4:
		return Vector2.ZERO
	var rise := clampf(fall.t / 1.1, 0.0, 1.0)
	return Vector2(22.0 * rise * (1.0 - rise), 13.0 * smoothstep(0.0, 0.42, fall.t) * (1.0 - smoothstep(2.7, 4.4, fall.t)))


func _pose(node: Node3D, who: int, at_: Vector2, delta: float) -> void:
	var open: float = 0.0
	if fall.pillow >= 0.0:
		open = clampf((_after + 0.5) if fall.landed else fall.t - (Fall.GAME - Fall.LAST) - 0.0, 0.0, 1.0)
	var hop := 0.0
	var started: bool = fall.t > 0.0
	if fall.landed:
		# 중력이 약해서 폭신하게 몇 번이나 튀어 오른다
		var left := _after
		for tall: Array in [[1.5, 9.0], [1.0, 4.0], [0.6, 1.4]]:
			if left < tall[0]:
				var t_: float = left / tall[0]
				hop = tall[1] * 4.0 * t_ * (1.0 - t_)
				break
			left -= tall[0]
	node.flying = 0.0 if fall.landed or not started else 1.0
	node.walk_speed = 0.0
	var turn := Basis.IDENTITY
	if started and not fall.landed:
		if who == 0:
			_tilt = lerpf(_tilt, clampf(-fall.vel.x * 0.05, -0.6, 0.6), 1.0 - exp(-delta * 5.0))
			turn = Basis.from_euler(Vector3(0.25 + 0.12 * sin(fall.t * 1.1), PI - 0.35 + 0.25 * sin(fall.t * 0.5), _tilt + (sin(fall.t * 30.0) * 0.4 if fall.dizzy > 0.0 else 0.0)))
		else:
			turn = Basis.from_euler(Vector3(0.1, PI + 0.4, 0.5 + 0.5 * sin(fall.t * 0.4)))
	else:
		turn = Basis(Vector3.UP, PI + (-0.45 if who == 0 else 0.45))
	var out := _leap_out()
	var back := 0.0
	if who == 1 and started and not fall.landed:
		# 바짝 따라붙으면 이웃이 옆과 뒤로 조금 더 물러난다. 그러지 않으면 두 몸이 겹쳐 보인다.
		var gap: Vector2 = at_ - fall.at
		var near := 1.0 - smoothstep(3.0, 8.0, gap.length())
		back = 3.5 + 1.5 * near
		at_ += (gap.normalized() if gap.length() > 0.1 else Vector2.RIGHT) * 2.0 * near
	elif who == 1:
		back = 3.5
	var middle := Vector3(at_.x, at_.y + hop + out.x, out.y - back)
	if fall.landed:
		middle.y = fall.at.y + hop + 2.4
	node.global_transform = _set.global_transform * Transform3D(turn.scaled(Vector3.ONE * 3.5), middle - turn * Vector3(0, FEET - 0.2, 0))
	# 베개: 접었을 때는 등에, 펴면 발밑에
	var pillow: Node3D = _pillows[who]
	var spread := (1.0 - pow(1.0 - clampf(open * 2.4, 0.0, 1.0), 3.0)) if fall.pillow >= 0.0 else 0.0
	var squash := 0.0
	if fall.landed:
		squash = 0.45 * exp(-_after * 3.0) * cos(_after * 16.0)
	pillow.transform = Transform3D(turn.slerp(Basis.IDENTITY, spread).scaled(Vector3(1, 1 - squash, 1) * lerpf(1.45, 5.6, spread)), middle + (turn * Vector3(0, 0.6, 1.9)).lerp(Vector3(0, -FEET - 1.0, 0), spread))


func _camera(delta: float) -> void:
	var base: Transform3D = _set.global_transform
	var aim := Vector3(6.5, -0.5, 0)
	var eye := EYE
	if fall.landed:
		var t_ := smoothstep(0.0, 1.6, _after)
		eye = eye.lerp(Vector3(fall.at.x * 0.7 + 7.0, fall.at.y + 9.0, 42.0), t_)
		aim = aim.lerp(Vector3(fall.at.x * 0.7 + 7.0, fall.at.y + 4.5, 0), t_)
	elif fall.t > 0.0:
		aim.x += fall.at.x * 0.06
		aim.y += fall.at.y * 0.10
	_look(base * eye, base * aim, base * Vector3(0, 0, 6.0), 44.0)
	# 이곳의 위는 행성에서 멀어지는 쪽 그대로다
	stage._up = Vector3.UP


func paint(c: Control) -> void:
	if phase != "play":
		return
	_draw_facts(c)
	# 올라오는 선반을 미리 알린다
	for ledge: Dictionary in fall.ledges:
		if ledge["done"] or ledge["y"] == -INF or ledge["y"] > -21.0:
			continue
		var x: float = _screen(Vector2(ledge["x"], -14.0)).x
		var half: float = absf(_screen(Vector2(ledge["x"] + ledge["wide"] * 0.5, -14.0)).x - x)
		var y := c.size.y - 118.0
		var on: bool = fmod(time, 0.3) < 0.2 or bool(Settings.value("calm"))
		var ink := Ui.POSTBOX if on else Ui.STAMP_PAPER
		c.draw_rect(Rect2(x - half, y, half * 2.0, 12), Ui.INK)
		c.draw_rect(Rect2(x - half + 3, y + 3, half * 2.0 - 6, 6), ink)
		c.draw_colored_polygon(PackedVector2Array([Vector2(x - 24, y - 8), Vector2(x, y - 42), Vector2(x + 24, y - 8)]), Ui.INK)
		c.draw_colored_polygon(PackedVector2Array([Vector2(x - 17, y - 12), Vector2(x, y - 35), Vector2(x + 17, y - 12)]), ink)
	if fall.ground_in() < Fall.LAST and not fall.landed and fall.pillow < 0.0:
		var area := Rect2(c.size.x * 0.5 - 260.0, 214, 520, 34)
		var wide := (1.3 if easy else 1.0) / Fall.LAST
		var best := 1.0 - Fall.BEST / Fall.LAST
		ruler(c, area, 1.0 - fall.ground_in() / Fall.LAST, Vector2(best - Fall.GOOD[tier] * wide, minf(best + Fall.GOOD[tier] * wide, 1.0)), Vector2(best - Fall.FINE[tier] * wide, best + Fall.FINE[tier] * wide))
		words_at(c, Say.t("노란 칸에서 베개를 펴요!"), Vector2(area.get_center().x, area.position.y - 34.0), 30, Ui.PAPER, "bold", Ui.INK, 12)
		key_at(c, "Space", Vector2(area.get_center().x, area.end.y + 40.0), true)


## 진짜 숫자: 남은 높이, 빠르기, 흐른 시간. 그 옆에 모은 편지
func _draw_facts(c: Control) -> void:
	var real: float = fall.real_time() * fall.share()
	var cells: Array = [
		[Say.t("높이"), Say.kilometres("%.1f" % (fall.height() / 1000.0))],
		[Say.t("빠르기"), Say.fit(Say.t("시속 %d km") % roundi(fall.speed()))],
		[Say.t("진짜 시간"), Say.t("%d분 %02d초") % [int(real) / 60, int(real) % 60]],
		[Say.t("편지"), "%d / %d" % [fall.got(), fall.letters.size()]],
	]
	var one := 178.0
	var area := Rect2(c.size.x - 122.0 - one * cells.size(), 26, one * cells.size(), 84)
	c.draw_style_box(_pip_paper(), area)
	for number: int in range(cells.size()):
		var x := area.position.x + one * (number + 0.5)
		words_at(c, cells[number][0], Vector2(x, area.position.y + 24.0), Ui.SMALL, Ui.INK_SOFT, "text", Ui.CLEAR, 0, one - 20.0)
		words_at(c, cells[number][1], Vector2(x, area.position.y + 55.0), 30, Ui.INK, "bold", Ui.CLEAR, 0, one - 20.0)
		if number > 0:
			c.draw_line(Vector2(x - one * 0.5, area.position.y + 14), Vector2(x - one * 0.5, area.end.y - 14), Ui.PAPER_EDGE, 2.0)


func auto_play(_delta: float) -> void:
	_auto_way = fall.think()
	show_way(Vector2(_auto_way.x, -_auto_way.y))
	if fall.ground_in() < Fall.BEST:
		show_key("act")
		_puff_up()
