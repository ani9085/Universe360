extends "res://scenes/games/game_sheet.gd"
## 별길 달리기. 행성 위에 뜬 편지 봉투 길을 한 바퀴 달린다. 떨어지면 거품이 길로 데려다준다.
## 규칙은 src/content/starroad.gd 에 있다. 뛰는 거리가 그 행성의 진짜 중력에서 오므로 행성마다 달리는 맛이 다르다.
## 둘이 할 때는 저마다 제 집배원만 셈하고 자리를 알린다. 별문을 먼저 지난 쪽이 별을 가진다.

const PlanetMap := preload("res://scenes/surface/planet_projection.gd")
const Road := preload("res://src/content/starroad.gd")
const Footprint := preload("res://scenes/common/footprint.gd")
const Glide := preload("res://scenes/games/glide_game.gd")
const CLEAR := 7.0                         ## 땅과 언덕에서 이만큼 위로 길을 띄운다
const LOW := 10.0
const TOLD := 0.09                         ## 친구 컴퓨터에 자리를 알리는 틈(초)
const RIVAL: Array = [0.86, 0.92, 0.97]    ## 이웃이 달리는 빠르기
const SLIP: Array = [0.34, 0.24, 0.14]     ## 이웃이 때를 놓치는 비율
const BOTH := 2                            ## 별문을 나란히 지나면 둘 다 별을 가진다
const CREAM := Color("#fbf3df")

static var _slabs: Dictionary = {}

var road: RefCounted
var _heading := Vector3.FORWARD
var _right := Vector3.RIGHT
var _heights: PackedFloat32Array = []
var _sway: Array = []                      ## 길이 굽이치는 물결 [[몇 번, 폭, 처음], …]
var _figures: Array = []
var _bubbles: Array = []
var _movers: Array = []                    ## [{node, thing, s}] 배, 달, 밀대
var _doors: Array = []
var _claimed: Array = []                   ## 별문마다 [왼쪽이 지난 때, 오른쪽이 지난 때]. 아직이면 -1
var _eye_s := 0.0
var _eye_x := 0.0
var _eye_back := 0.0
var _eye_high := 0.0
var _lift := 0.0                           ## 무대 카메라에서 달리기 카메라로
var _since := 0.0
var _far: Dictionary = {}                  ## 다른 컴퓨터의 친구 {s, x, y, state, at}
var _over := -1.0                          ## 누군가 결승문을 지난 뒤 흐른 시간
var _slips: Dictionary = {}                ## 자동으로 달릴 때 이번 일을 놓치는가
var _stride: Array = [0.0, 0.0]
var _real := 0.0
var _reach := 5.0                          ## 두 사람의 몸통 반지름을 더한 값. 이보다 가까우면 옆으로 비킨다


func info() -> Dictionary:
	var gravity: Variant = _main.session.catalog.get_body(ground).get("surface_gravity_ms2") if _main != null else null
	_real = float(gravity) if gravity != null else 0.0
	return {
		"style": "stage",
		"goal": Say.t("별길에서 떨어지지 않고 행성을 한 바퀴 달려요."),
		"how": [[["←", "→"], Say.t("왼쪽 오른쪽으로 비켜요. 달리는 것은 저절로 돼요.")], [["Space"], Say.t("끊긴 길과 도는 밀대를 뛰어넘어요.")], Say.t("떨어져도 괜찮아요. 거품이 길로 데려다줘요.")],
		"keys": [[["←", "→"], Say.t("비키기")], [["Space"], Say.t("뛰기")]],
		"why_title": Say.t("왜 행성마다 다르게 뛰어질까요?"),
		"why": _why(),
		"duo": {
			"goal": Say.t("별문을 먼저 지나면 별을 하나 가져요. 결승문은 별이 둘이에요."),
			"how": [Say.t("달리는 것은 저절로 돼요. 끊긴 길과 도는 밀대를 뛰어넘어요."), Say.t("뒤처지거나 떨어지면 거품이 친구 가까이로 데려다줘요.")],
			"moves": [[["left", "right"], Say.t("비키기")], [["act"], Say.t("뛰기")]],
			"judge": Vector2.INF,
		},
		"lines": {3: Say.t("이웃보다 먼저 들어왔어요! 발밑에서 별이 튀는 것 같았어요."), 2: Say.t("거의 나란히 들어왔어요. 한 번만 덜 떨어지면 이겨요."), 1: Say.t("끝까지 달렸어요. 떨어져도 다시 뛰는 게 제일 멋져요.")},
	}


## 이곳의 중력으로 뛰면 어떻게 되는가. 재어 보지 못한 곳은 그렇다고 적는다.
func _why() -> String:
	if _real <= 0.0:
		return Say.t("같은 힘으로 뛰어도 중력이 약한 곳에서는 더 높이, 더 오래 떠요. 이곳의 중력은 아직 아무도 재어 보지 못해서, 지구에서처럼 뛰게 했어요.")
	var share := _real / Road.EARTH
	var words := ""
	if absf(share - 1.0) < 0.06:
		words = Say.t("이곳의 중력은 지구와 거의 같아요. 그래서 뛰는 느낌도 지구와 비슷해요.")
	elif share < 1.0:
		words = Say.t("이곳의 중력은 지구의 %d%%예요. 같은 힘으로 뛰면 지구에서보다 %s배 높이 올라요.") % [roundi(share * 100.0), _times(1.0 / share)]
	else:
		words = Say.t("이곳의 중력은 지구의 %s배예요. 같은 힘으로 뛰어도 지구에서만큼 높이 오르지 못해요.") % _times(share)
	if share < Road.SOFT or share > Road.HARD:
		words += " " + Say.t("놀이에서는 달리기 좋게 그 차이를 줄였어요.")
	return words


static func _times(value: float) -> String:
	return Say.fit(("%.1f" % value).trim_suffix(".0"))


# ───────────────────────── 길 차리기 ─────────────────────────

func prepare() -> void:
	stage.land()
	_heading = stage.pick_lap()
	_right = _heading.cross(Vector3.UP)
	road = Road.new().setup(deal.randi() & 0x7FFFFFFF, tier, _real, easy)
	_sway = [[2.0, 7.0, deal.randf() * TAU], [5.0, 3.0, deal.randf() * TAU]]
	_measure()
	_claimed = []
	for number: int in range(Road.GATES):
		_claimed.append([-1.0, -1.0])
	_far = {}
	_over = -1.0
	_lift = 0.0
	_since = 0.0
	_slips = {}
	_stride = [0.0, 0.0]
	_eye_s = Road.START - 8.0
	_eye_x = 0.0
	_eye_back = 0.0
	_eye_high = 0.0
	stage.put(stage.hero, -2.6, 0.0, -1.0, 12.0)
	stage.put(stage.guest, 3.6, 0.0, 1.0, 12.0)
	stage.view(Vector3(0.5, 8.0, 28.0), Vector3(0.5, 5.0, 0))
	stage.camera.fov = 40.0
	_build()


func begin() -> void:
	_figures = [stage.hero, stage.guest]
	_reach = 0.0
	for node: Node3D in _figures:
		_reach += Footprint.girth(node.model) * 3.5
	_reach = clampf(_reach, 3.0, 6.4)
	for one: Dictionary in road.runners:
		one["x"] = signf(one["home"]) * maxf(Road.LANE, _reach * 0.5 + 0.1)      # 몸집이 큰 이웃과도 어깨가 닿지 않게 선다


## 땅과 언덕을 비켜 가게 길의 높이를 잰다. 8 m 마다 둘레에서 가장 높은 곳을 찾고 부드럽게 잇는다.
func _measure() -> void:
	var count := int(Road.LAP / 8.0) + 2
	var raw := PackedFloat32Array()
	for number: int in range(count):
		var top := 0.0
		for side: float in [-9.0, 0.0, 9.0]:
			var flat := PlanetMap.from_sphere(_out(number * 8.0, _sway_at(number * 8.0) + side))
			top = maxf(top, stage.world.height_at(flat.x, flat.y))
		raw.append(maxf(top + CLEAR, LOW))
	_heights = raw
	for turn: int in range(3):
		var next := PackedFloat32Array()
		for number: int in range(count):
			var most := 0.0
			var sum := 0.0
			for step: int in range(-2, 3):
				var value := _heights[clampi(number + step, 0, count - 1)]
				most = maxf(most, value)
				sum += value
			next.append(most if turn == 0 else sum / 5.0)
		_heights = next


func _sway_at(s: float) -> float:
	var ends := smoothstep(0.0, 90.0, s) * smoothstep(0.0, 90.0, Road.LAP - s)
	var sum := 0.0
	for wave: Array in _sway:
		sum += sin(s / Road.LAP * TAU * float(wave[0]) + float(wave[2])) * float(wave[1])
	return sum * ends


func _height_at(s: float) -> float:
	var spot := clampf(s / 8.0, 0.0, _heights.size() - 1.001)
	var high := lerpf(_heights[int(spot)], _heights[int(spot) + 1], spot - floorf(spot))
	# 착륙장에서 비탈을 올라 떠나고, 한 바퀴 뒤에 비탈을 내려온다
	var ends := smoothstep(4.0, 78.0, s) * smoothstep(4.0, 78.0, Road.LAP - s)
	return lerpf(0.55, high, ends)


func _out(s: float, side: float) -> Vector3:
	var along := s / PlanetMap.radius
	var up := Vector3.UP * cos(along) + _heading * sin(along)
	return up * cos(side / PlanetMap.radius) + _right * sin(side / PlanetMap.radius)


func _spot(s: float, x: float, y: float) -> Vector3:
	return _out(s, _sway_at(s) + x) * (PlanetMap.radius + _height_at(s) + y)


## 앞(-Z)이 달리는 쪽, 위(Y)가 하늘. 비탈과 굽이를 따라 기운다.
func _frame(s: float, x: float = 0.0) -> Basis:
	return PlanetMap.basis_for(_out(s, _sway_at(s) + x), _spot(s + 1.0, x, 0.0) - _spot(s - 1.0, x, 0.0))


func _build() -> void:
	_movers = []
	_doors = []
	_bubbles = []
	var whole: Array = []
	var halves: Array = []
	var count := int((Road.FINISH + 10.0 - Road.START) / Road.PLANK)
	for number: int in range(count):
		var from := Road.START + number * Road.PLANK
		whole.append_array(_planks(from))
	halves = whole.filter(func(plank: Array) -> bool: return plank[2])
	whole = whole.filter(func(plank: Array) -> bool: return not plank[2])
	_lay(whole, Road.HALF * 2.0)
	_lay(halves, Road.HALF)
	for thing: Dictionary in road.things:
		match thing["kind"]:
			"half":
				_lay([[float(thing["turn"]), 0.0, false, Road.PLANK]], Road.HALF * 2.0)
			"ferry":
				for number: int in range(5):
					var boat := _slab_node(Road.FERRY * 2.0, Road.PLANK - 0.5, Ui.AIRBLUE)
					stage.props.add_child(boat)
					_movers.append({"node": boat, "thing": thing, "s": float(thing["from"]) + Road.PLANK * (number + 0.5)})
			"bar":
				var pin := _pin()
				stage.props.add_child(pin)
				_movers.append({"node": pin, "thing": thing, "s": float(thing["at"])})
			"moon":
				var ball := _moon()
				stage.props.add_child(ball)
				_movers.append({"node": ball, "thing": thing, "s": float(thing["at"])})
			"boost":
				var arrows := _arrows()
				stage.props.add_child(arrows)
				var middle: float = (float(thing["from"]) + float(thing["to"])) * 0.5
				arrows.global_transform = Transform3D(_frame(middle, thing["x"]), _spot(middle, thing["x"], 0.12))
	for number: int in range(Road.GATES):
		var last := number == Road.GATES - 1
		var ring := Glide._make_hoop()
		stage.props.add_child(ring)
		var wide := 10.5 if last else 9.4
		ring.global_transform = Transform3D(_frame(road.gates[number]).scaled(Vector3.ONE * wide), _spot(road.gates[number], 0.0, 2.6))
		_doors.append(ring)
	for who: int in range(2):
		var bubble := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 5.0
		ball.height = 10.0
		bubble.mesh = ball
		bubble.material_override = Clay.material("glass")
		bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bubble.visible = false
		stage.props.add_child(bubble)
		_bubbles.append(bubble)
	_move_things()


## s 에서 시작하는 봉투 한 장이 놓일 자리 [[한가운데, x, 반쪽인가, 길이], …]. 길이 끊긴 곳에서는 남은 만큼만 자른다.
func _planks(from: float) -> Array:
	var to := from + Road.PLANK
	var out: Array = [[from, to, 0.0, false]]
	for thing: Dictionary in road.things:
		if thing["to"] <= from or thing["from"] >= to:
			continue
		if thing["kind"] in ["gap", "ferry", "half"]:
			out = []
			if from < thing["from"]:
				out.append([from, float(thing["from"]), 0.0, false])
			if to > thing["to"]:
				out.append([float(thing["to"]), to, 0.0, false])
			if thing["kind"] == "half":
				var low := maxf(from, thing["from"])
				var high := minf(to, thing["to"])
				var turn: float = thing["turn"]
				if low < turn - Road.PLANK * 0.5:
					out.append([low, minf(high, turn - Road.PLANK * 0.5), float(thing["side"]) * Road.HALF * 0.5, true])
				if high > turn + Road.PLANK * 0.5:
					out.append([maxf(low, turn + Road.PLANK * 0.5), high, -float(thing["side"]) * Road.HALF * 0.5, true])
	return out.filter(func(piece: Array) -> bool: return piece[1] - piece[0] > 0.6).map(func(piece: Array) -> Array:
		return [(piece[0] + piece[1]) * 0.5, piece[2], piece[3], piece[1] - piece[0]])


func _lay(planks: Array, wide: float) -> void:
	if planks.is_empty():
		return
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = _slab(wide, Road.PLANK - 0.35, CREAM)
	many.instance_count = planks.size()
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = Clay.material("clay")
	node.set_instance_shader_parameter("warm_glow", 0.16)          # 밤인 쪽에서도 발 디딜 곳이 보이게
	stage.props.add_child(node)
	node.global_transform = Transform3D.IDENTITY
	for number: int in range(planks.size()):
		var plank: Array = planks[number]
		var turn := _frame(plank[0], plank[1]) * Basis.from_scale(Vector3(1, 1, (float(plank[3]) - 0.35) / (Road.PLANK - 0.35)))
		many.set_instance_transform(number, Transform3D(turn, _spot(plank[0], plank[1], 0.0)))


static func _slab_node(wide: float, long: float, ink: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = _slab(wide, long, ink.lerp(CREAM, 0.55))
	node.material_override = Clay.material("clay")
	node.set_instance_shader_parameter("warm_glow", 0.16)
	return node


## 모서리를 둥글린 봉투 한 장. 양옆에 항공우편 줄무늬를 두른다. 윗면이 y = 0.
static func _slab(wide: float, long: float, paper: Color) -> ArrayMesh:
	var key := "%.2f %.2f %s" % [wide, long, paper.to_html()]
	if _slabs.has(key):
		return _slabs[key]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var deep := 0.9
	var bevel := 0.28
	var band := 0.95
	var steps := 6
	for step: int in range(steps):
		var z0 := lerpf(-long * 0.5 + bevel, long * 0.5 - bevel, float(step) / steps)
		var z1 := lerpf(-long * 0.5 + bevel, long * 0.5 - bevel, float(step + 1) / steps)
		var stripe: Color = [Ui.POSTBOX, CREAM, Ui.AIRBLUE][step % 3]
		var left := -wide * 0.5 + bevel
		var right := wide * 0.5 - bevel
		_face(tool, [Vector3(left, 0, z0), Vector3(left + band, 0, z0), Vector3(left + band, 0, z1), Vector3(left, 0, z1)], stripe)
		_face(tool, [Vector3(left + band, 0, z0), Vector3(right - band, 0, z0), Vector3(right - band, 0, z1), Vector3(left + band, 0, z1)], paper)
		_face(tool, [Vector3(right - band, 0, z0), Vector3(right, 0, z0), Vector3(right, 0, z1), Vector3(right - band, 0, z1)], stripe)
	_flap(tool, wide, long, band + bevel, paper)
	var edge := paper.darkened(0.12)
	var top: Array = []
	var middle: Array = []
	var low: Array = []
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		top.append(Vector3(corner.x * (wide * 0.5 - bevel), 0, corner.y * (long * 0.5 - bevel)))
		middle.append(Vector3(corner.x * wide * 0.5, -bevel, corner.y * long * 0.5))
		low.append(Vector3(corner.x * (wide * 0.5 - bevel), -deep, corner.y * (long * 0.5 - bevel)))
	for side: int in range(4):
		var next := (side + 1) % 4
		_face(tool, [middle[side], middle[next], top[next], top[side]], edge)
		_face(tool, [low[side], low[next], middle[next], middle[side]], edge.darkened(0.08))
	_face(tool, [low[3], low[2], low[1], low[0]], edge.darkened(0.2))
	_slabs[key] = tool.commit()
	return _slabs[key]


## 봉투 덮개의 V 자 금과 가운데를 봉한 별 하나
static func _flap(tool: SurfaceTool, wide: float, long: float, inset: float, paper: Color) -> void:
	var line := paper.darkened(0.17)
	var thick := 0.17
	var tip := Vector3(0, 0.015, -long * 0.08)
	for side: float in [-1.0, 1.0]:
		var corner := Vector3(side * (wide * 0.5 - inset), 0.015, long * 0.5 - 0.42)
		var off := Vector3(0, 0, thick)
		if side < 0.0:
			_face(tool, [corner - off, tip - off, tip + off, corner + off], line)
		else:
			_face(tool, [tip - off, corner - off, corner + off, tip + off], line)
	var points := Stamp.star_points(Vector2(tip.x, tip.z), 0.62)
	for number: int in range(points.size()):
		var one := points[number]
		var two := points[(number + 1) % points.size()]
		tool.set_color(Color(Ui.POSTBOX, 1.0))
		tool.set_normal(Vector3.UP)
		for spot: Vector3 in [tip + Vector3(0, 0.02, 0), Vector3(one.x, tip.y + 0.02, one.y), Vector3(two.x, tip.y + 0.02, two.y)]:
			tool.add_vertex(spot)


## 네 꼭짓점을 바깥에서 보아 시계 방향으로 놓는다(Godot 의 앞면).
static func _face(tool: SurfaceTool, at: Array, color: Color) -> void:
	var normal: Vector3 = (at[2] - at[0]).cross(at[1] - at[0]).normalized()
	for corner: int in [0, 1, 2, 0, 2, 3]:
		tool.set_color(Color(color, 1.0))
		tool.set_normal(normal)
		tool.add_vertex(at[corner])


## 빙글빙글 도는 줄무늬 밀대
static func _pin() -> Node3D:
	var root := Node3D.new()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var around := 14
	var parts := 16
	for part: int in range(parts):
		var x0 := lerpf(-6.4, 6.4, float(part) / parts)
		var x1 := lerpf(-6.4, 6.4, float(part + 1) / parts)
		var color: Color = [Ui.POSTBOX, CREAM][part % 2]
		for a: int in range(around):
			var one := Vector2.from_angle(TAU * a / around) * 0.75
			var two := Vector2.from_angle(TAU * (a + 1) / around) * 0.75
			for corner: Array in [[x0, one], [x0, two], [x1, two], [x0, one], [x1, two], [x1, one]]:
				var spot: Vector2 = corner[1]
				tool.set_color(Color(color, 1.0))
				tool.set_normal(Vector3(0, spot.x, spot.y).normalized())
				tool.add_vertex(Vector3(corner[0], spot.x, spot.y))
	var pin := MeshInstance3D.new()
	pin.mesh = tool.commit()
	pin.material_override = Clay.material("clay")
	pin.set_instance_shader_parameter("warm_glow", 0.22)
	pin.position.y = 1.15
	root.add_child(pin)
	for side: float in [-1.0, 1.0]:
		root.add_child(_ball(0.95, Ui.STAR, Vector3(side * 6.5, 1.15, 0)))
	root.add_child(_ball(1.5, Ui.STAR, Vector3(0, 1.0, 0)))
	return root


static func _ball(radius: float, color: Color, at: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 32
	mesh.rings = 16
	node.mesh = mesh
	node.material_override = Clay.material("clay")
	node.set_instance_shader_parameter("tint", color)
	node.set_instance_shader_parameter("warm_glow", 0.22)
	node.position = at
	return node


## 길을 가로질러 오가는 작은 달. 얕은 구덩이가 몇 개 있다.
static func _moon() -> Node3D:
	var root := Node3D.new()
	root.add_child(_ball(3.0, Color("#e8dfc8"), Vector3.ZERO))
	for spot: Array in [[Vector3(0.5, 0.6, 0.75), 0.9], [Vector3(-0.7, 0.2, 0.7), 0.6], [Vector3(-0.1, -0.5, 0.86), 0.75], [Vector3(0.2, 0.9, -0.4), 0.8], [Vector3(0.8, -0.2, -0.5), 0.7]]:
		var dent := _ball(float(spot[1]), Color("#c9bea6"), (spot[0] as Vector3).normalized() * 2.72)
		dent.look_at_from_position(dent.position, dent.position * 2.0, Vector3(0.1, 1, 0.2))
		dent.scale = Vector3(1, 1, 0.5)
		root.add_child(dent)
	return root


## 행성 위에 서 있는 별길 문. 앞(-Z)으로 봉투 계단이 하늘로 오른다.
static func door() -> Node3D:
	var root := Node3D.new()
	root.name = "roaddoor"
	var ring := Glide._make_hoop()
	ring.transform = Transform3D(Basis.from_scale(Vector3.ONE * 5.4), Vector3(0, 3.7, 0))
	root.add_child(ring)
	for step: Array in [[Vector3(0, 0.55, 1.2), 0.0], [Vector3(0.4, 1.9, -3.6), 0.05], [Vector3(-0.3, 4.0, -7.9), -0.06], [Vector3(0.5, 6.8, -12.0), 0.09]]:
		var slab := _slab_node(6.0, 3.6, CREAM)
		slab.transform = Transform3D(Basis.from_euler(Vector3(0.10, step[1], step[1])), step[0])
		root.add_child(slab)
	root.add_child(_ball(0.85, Ui.STAR, Vector3(0, 9.6, 0)))
	return root


## 밟으면 빨라지는 노란 화살표 셋
static func _arrows() -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for number: int in range(3):
		var z := 2.6 - number * 2.7
		_face(tool, [Vector3(-2.8, 0, z), Vector3(0, 0, z - 2.2), Vector3(0, 0, z - 0.6), Vector3(-2.8, 0, z + 1.6)], Ui.STAR)
		_face(tool, [Vector3(0, 0, z - 2.2), Vector3(2.8, 0, z), Vector3(2.8, 0, z + 1.6), Vector3(0, 0, z - 0.6)], Ui.STAR)
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	node.material_override = Clay.material("clay")
	node.set_instance_shader_parameter("warm_glow", 0.35)
	return node


# ───────────────────────── 달리기 ─────────────────────────

func press(name_: String) -> void:
	if name_ in ["act", "up"]:
		road.want_jump(0)


func press_by(who: int, name_: String) -> void:
	if name_ in ["act", "up"]:
		road.want_jump(who)


func touch(at: Vector2, kind: String) -> void:
	# 마우스로는 눌러서 뛰고, 커서가 있는 쪽으로 비킨다
	if duo and both_here():
		return
	if kind == "down":
		road.want_jump(my_seat() if duo else 0)


func do_deed(who: int, what: Dictionary) -> void:
	if what.has("spot"):
		var spot: Array = what["spot"]
		if spot.size() == 4 and not is_mine(who):
			_far = {"s": clampf(float(spot[0]), 0.0, Road.LAP + 4.0), "x": clampf(float(spot[1]), -12.0, 12.0), "y": float(spot[2]), "state": str(spot[3]), "at": time}
	elif what.has("gate"):
		var number := int(what["gate"])
		if number >= 0 and number < Road.GATES and _claimed[number][who] < 0.0:
			_claim(number, who, float(what["at"]))
	elif what.has("won"):
		var won: Array = what["won"]
		if won.size() == 2 and phase == "play":
			var gap := absi(int(won[0]) - int(won[1]))
			finish_duo(-1 if gap == 0 else (0 if won[0] > won[1] else 1), gap <= 2)


func can_take(_who: int, _what: Dictionary) -> bool:
	return true


func _claim(number: int, who: int, at: float) -> void:
	var before := _owner_of(number)
	_claimed[number][who] = at
	var owner := _owner_of(number)
	if owner != before and duo:
		var ring: MeshInstance3D = _doors[number]
		ring.set_instance_shader_parameter("tint", _ink_of(owner).lerp(Color.WHITE, 0.35))
	if number == Road.GATES - 1 and _over < 0.0:
		_over = 0.0


static func _ink_of(owner: int) -> Color:
	return Ui.STAR if owner == BOTH else Color(Seats.INKS[owner])


## 그 별문을 먼저 지난 자리. 아직이면 -1, 나란히 지났으면 BOTH
func _owner_of(number: int) -> int:
	var pair: Array = _claimed[number]
	if pair[0] < 0.0 and pair[1] < 0.0:
		return -1
	if pair[0] < 0.0 or pair[1] < 0.0:
		return 0 if pair[1] < 0.0 else 1
	if absf(pair[0] - pair[1]) < 0.035:
		return BOTH
	return 0 if pair[0] < pair[1] else 1


func _stars_of(who: int) -> int:
	var sum := 0
	for number: int in range(Road.GATES):
		if _owner_of(number) in [who, BOTH]:
			sum += 2 if number == Road.GATES - 1 else 1
	return sum


func play(delta: float) -> void:
	_lift = move_toward(_lift, 1.0, delta / 0.9)
	road.advance(delta)
	for who: int in range(2):
		if duo and not is_mine(who):
			_follow_far(who, delta)
			continue
		_steer(who)
		_hear(who, road.run(who, delta * _pace_of(who)))
		if duo and _over < 0.0:
			_hear(who, road.keep_up(who, _place_of(1 - who)))
	if duo and road.runners[0]["state"] == "run" and road.runners[1]["state"] == "run":
		_shove()
	_part(delta)
	if duo and not both_here():
		_tell(delta)
	_move_things()
	for who: int in range(2):
		_pose(who, delta)
	_aim(delta)
	if _over >= 0.0:
		_over += delta
		_settle()


## 이웃은 저마다의 빠르기로 달린다. 많이 앞서면 조금 늦추고 많이 뒤지면 조금 서두른다.
func _pace_of(who: int) -> float:
	if duo or who == 0:
		return 1.0
	var gap: float = road.runners[1]["s"] - road.runners[0]["s"]
	return float(RIVAL[tier]) * (0.94 if easy else 1.0) * clampf(1.0 - gap / 700.0, 0.88, 1.10)


func _steer(who: int) -> void:
	var one: Dictionary = road.runners[who]
	if (not duo and who == 1) or auto:
		var next: Dictionary = road.next_thing(one["s"])
		var jump: bool = road.think(who)
		if (duo or who == 1) and not next.is_empty():
			# 이웃도 가끔 때를 놓친다. 그래야 이길 수 있고, 이웃이 떨어지는 것도 볼 수 있다
			# 떨어졌다가 다시 오면 새로 뛴다(같은 자리에서 끝없이 떨어지지 않게)
			var key := "%d %.0f %d" % [who, next["from"], one["falls"]]
			if not _slips.has(key):
				_slips[key] = rng.randf() < (0.22 if duo else float(SLIP[tier])) and next["kind"] in ["gap", "bar"]
			if _slips[key]:
				jump = false
		if jump:
			road.want_jump(who)
		if duo or who == 0:
			if jump:
				show_key("act", who)
			show_way(Vector2(float(one["steer"]), 0), who)
		return
	var keys: Dictionary = held_by[who] if duo else held
	one["steer"] = (1.0 if keys.has("right") else 0.0) - (1.0 if keys.has("left") else 0.0)


func _place_of(who: int) -> float:
	return float(_far.get("s", 0.0)) if duo and not is_mine(who) else float(road.runners[who]["s"])


## 다른 컴퓨터의 친구를 알려 온 자리로 부드럽게 옮긴다.
func _follow_far(who: int, delta: float) -> void:
	if _far.is_empty():
		return
	var one: Dictionary = road.runners[who]
	var late := clampf(time - float(_far["at"]), 0.0, 0.4)
	var goal: float = _far["s"] + (road.speed * late if _far["state"] == "run" else 0.0)
	var pull := 1.0 - exp(-delta * 12.0)
	one["s"] = lerpf(one["s"], goal, pull)
	one["vx"] = (float(_far["x"]) - one["x"]) * 4.0
	one["x"] = lerpf(one["x"], _far["x"], pull)
	one["y"] = lerpf(one["y"], _far["y"], pull)
	one["state"] = _far["state"]


func _tell(delta: float) -> void:
	_since += delta
	if _since < TOLD or not wire.is_valid():
		return
	_since = 0.0
	var who := my_seat()
	var one: Dictionary = road.runners[who]
	wire.call(who, {"spot": [snappedf(one["s"], 0.01), snappedf(one["x"], 0.01), snappedf(one["y"], 0.01), one["state"]]})


## 몸이 서로 통과하지 않게 비켜 달린다. 혼자 할 때는 이웃이 비켜 주고, 둘이 할 때는 저마다 비킨다.
func _part(delta: float) -> void:
	for who: int in ([0, 1] if duo else [1]):
		if duo and not is_mine(who):
			continue
		var other: Dictionary = road.runners[1 - who]
		if other["state"] in ["run", "done"]:
			road.part(who, other["x"], other["s"], other["y"], _reach, delta)


func _shove() -> void:
	var a: Dictionary = road.runners[0]
	var b: Dictionary = road.runners[1]
	var hit := false
	if is_mine(0):
		hit = road.bump(0, b["x"], b["s"], b["y"]) or hit
	if is_mine(1):
		hit = road.bump(1, a["x"], a["s"], a["y"]) or hit
	if hit and _since >= 0.0 and rng.randf() < 0.08:
		Sfx.play("pop", 0.35)


## 달리는 동안 일어난 일을 소리와 몸짓과 글로 옮긴다.
func _hear(who: int, told: Array) -> void:
	var mine: bool = is_mine(who)
	var loud := 1.0 if mine else 0.35
	for what: String in told:
		match what:
			"jump":
				Sfx.play("hop", 0.8 * loud, [1.0, 1.12][who])
			"land":
				Sfx.play("land", 0.7 * loud)
				_figures[who].hop(0.12)
			"hit":
				Sfx.play("thud", 0.8 * loud)
				if mine:
					stage.shake(0.4)
			"boost":
				Sfx.play("whoosh", 0.7 * loud)
				if mine:
					_shout(who, Say.t("쌩!"), Ui.STAR)
			"fall":
				Sfx.play("miss", 0.9 * loud)
				_figures[who].set_mood("oh")
				if not mine and not duo:
					say(Say.t("어어, 떨어진다!"), 1.4)
			"lift":
				Sfx.play("pop", 0.9 * loud)
				_bubbles[who].visible = true
			"back":
				Sfx.play("pop", 0.7 * loud, 1.3)
				_bubbles[who].visible = false
				_figures[who].mood_home()
			"gate":
				_pass_gate(who)
			"finish":
				Sfx.play("arrive", loud)
				_figures[who].cheer(1.6)


func _pass_gate(who: int) -> void:
	var number: int = int(road.runners[who]["gate"]) - 1
	var at := snappedf(road.time, 0.001)
	if duo:
		var free := _owner_of(number) < 0
		deed(who, {"gate": number, "at": at})
		if _owner_of(number) == who and free:
			Sfx.play("star", 0.8)
			_shout(who, Say.t("별 하나!") if number < Road.GATES - 1 else Say.t("별 둘!"), Seats.INKS[who])
	else:
		_claim(number, who, at)
		if who == 0:
			Sfx.note(392.0 * pow(1.0595, [0, 2, 4, 7, 9, 12, 16][number]), 0.6, 0.5)


func _shout(who: int, words: String, ink: Color) -> void:
	pop(words, stage.camera.unproject_position(_spot(road.runners[who]["s"], road.runners[who]["x"], road.runners[who]["y"] + 9.0)), ink, 46)


## 결승문을 누가 지났다. 다른 쪽이 거의 다 왔으면 조금 기다렸다가 별을 센다.
func _settle() -> void:
	if duo:
		var both: bool = _claimed[-1][0] >= 0.0 and _claimed[-1][1] >= 0.0
		if _over > (0.9 if both else 1.6) and is_mine(0) and phase == "play":
			deed(0, {"won": [_stars_of(0), _stars_of(1)]})
		return
	var own: float = _claimed[-1][0]
	if own < 0.0:
		return                          # 이웃이 먼저 들어와도 나는 끝까지 달린다
	if road.time - own < 0.9:
		return
	var other: float = _claimed[-1][1]
	var falls: int = road.runners[0]["falls"]
	if other < 0.0 or own <= other:
		finish_play(3)
	else:
		finish_play(2 if own - other < 7.0 or falls <= 2 else 1)


# ───────────────────────── 그리기 ─────────────────────────

func _move_things() -> void:
	for mover: Dictionary in _movers:
		var node: Node3D = mover["node"]
		var thing: Dictionary = mover["thing"]
		var s: float = mover["s"]
		match thing["kind"]:
			"ferry":
				var x := Road.ferry_x(thing, s, road.time)
				node.global_transform = Transform3D(_frame(s, x), _spot(s, x, 0.0))
			"bar":
				# 길 좌표의 오른쪽(+x)과 앞(+s = -Z)을 따르므로 도는 쪽이 셈과 같다
				node.global_transform = Transform3D(_frame(s) * Basis(Vector3.UP, Road.bar_angle(thing, road.time)), _spot(s, 0.0, 0.0))
			"moon":
				var x := Road.moon_x(thing, road.time)
				node.global_transform = Transform3D(_frame(s) * Basis(Vector3.FORWARD, x / 3.0), _spot(s, x, 3.0))


func _pose(who: int, delta: float) -> void:
	var one: Dictionary = road.runners[who]
	var node: Node3D = _figures[who]
	var state: String = one["state"]
	var running: bool = state in ["run", "done"] and one["y"] <= 0.0
	node.walk_speed = (0.6 if one["dizzy"] > 0.0 else (2.1 if one["boost"] > 0.0 else 1.6)) if running and one["s"] < Road.LAP else 0.0
	var lean: float = clampf(-one["vx"] / Road.STEER, -1.0, 1.0)
	var turn := _frame(one["s"], one["x"]) * Basis.from_euler(Vector3(0, lean * 0.35, lean * 0.16))
	if state == "fall":
		turn = turn * Basis(Vector3.RIGHT, (Road.DROP - one["left"]) * 4.2)
	elif one["dizzy"] > 0.0:
		turn = turn * Basis(Vector3.FORWARD, sin(road.time * 26.0) * 0.22 * float(one["dizzy"]))
	var at := _spot(one["s"], one["x"], one["y"])
	node.seated = 0.0
	if state in ["fall", "lift"]:
		# 길 아래 땅에 닿으면 땅속으로 꺼지지 않고 주저앉아 거품을 기다린다. 닿기 전에 몸을 바로 세운다.
		var flat := PlanetMap.from_sphere(at)
		var above: float = at.length() - PlanetMap.radius - maxf(stage.world.height_at(flat.x, flat.y), stage.world.level - 1.5)
		if above < 7.0:
			turn = turn.orthonormalized().slerp(_frame(one["s"], one["x"]), 1.0 - smoothstep(0.5, 7.0, above))
		if above < 0.0:
			at -= at.normalized() * above
			node.seated = 1.0
	node.global_transform = Transform3D(turn.scaled(Vector3.ONE * 3.5), at)
	if running and is_mine(who):
		_stride[who] += delta * (4.4 if one["boost"] > 0.0 else 3.4)
		if _stride[who] >= 1.0:
			_stride[who] = 0.0
			Sfx.pace(hero_id if who == 0 else friend_id, "hard", 0.45)
	_bubbles[who].visible = state == "lift"
	if state == "lift":
		_bubbles[who].global_position = at + at.normalized() * 3.4


## 혼자면 내 뒤를, 한 컴퓨터에서 둘이면 둘이 함께 보이는 자리를 따라간다.
func _aim(delta: float) -> void:
	var focus: float
	var side: float
	var back := 0.0
	var high := 0.0
	if duo and both_here():
		var a: Dictionary = road.runners[0]
		var b: Dictionary = road.runners[1]
		var lead := maxf(a["s"], b["s"])
		var gap := minf(absf(float(a["s"]) - float(b["s"])), Road.FAR + 4.0)
		focus = lead - gap * 0.62
		side = (float(a["x"]) + float(b["x"])) * 0.5
		back = gap * 0.55
		high = maxf(maxf(a["y"], b["y"]), 0.0) * 0.6
	else:
		var one: Dictionary = road.runners[my_seat() if duo else 0]
		focus = one["s"]
		side = one["x"]
		high = maxf(one["y"], 0.0) * 0.6
	var pull := 1.0 - exp(-delta * 7.0)
	_eye_s = lerpf(_eye_s, focus, pull) if absf(focus - _eye_s) < 60.0 else focus
	_eye_x = lerpf(_eye_x, side * 0.55, 1.0 - exp(-delta * 4.0))
	_eye_back = lerpf(_eye_back, back, 1.0 - exp(-delta * 3.0))
	_eye_high = lerpf(_eye_high, high, 1.0 - exp(-delta * 6.0))
	var eye := _spot(_eye_s - 21.0 - _eye_back, _eye_x, 13.5 + _eye_back * 0.42 + _eye_high)
	var aim := _spot(_eye_s + 17.0, _eye_x * 0.8, 1.5 + _eye_high * 1.15)
	var up := _out(_eye_s, 0.0)
	var where := Transform3D(Basis.looking_at((aim - eye).normalized(), up), eye)
	if _lift < 1.0:
		var home: Transform3D = stage.global_transform * Transform3D(Basis.looking_at((Vector3(0.5, 5.0, 0) - Vector3(0.5, 8.0, 28.0)).normalized(), Vector3.UP), Vector3(0.5, 8.0, 28.0))
		where = home.interpolate_with(where, smoothstep(0.0, 1.0, _lift))
	stage.camera.fov = lerpf(40.0, 56.0, _lift)
	stage.fly(where, up, _spot(_eye_s, 0.0, 2.0))


## 위 가운데: 한 바퀴의 줄과 별문, 두 사람이 달리는 자리
func paint(c: Control) -> void:
	if phase != "play" and phase != "ready":
		return
	var wide := 520.0
	var area := Rect2((c.size.x - wide) * 0.5 - 34.0, 28, wide + 68.0, 112 if duo else 78)
	c.draw_style_box(_pip_paper(), area)
	seat_edges(c, area)
	var y := area.end.y - 28.0
	var x := area.position.x + 34.0
	c.draw_line(Vector2(x, y), Vector2(x + wide, y), Ui.INK_SOFT, 3.0, true)
	for number: int in range(Road.GATES):
		var last := number == Road.GATES - 1
		var at := Vector2(x + wide * (float(road.gates[number]) - Road.START) / (Road.FINISH - Road.START), y)
		var owner := _owner_of(number)
		var ink: Color = Ui.PAPER_EDGE
		if duo and owner >= 0:
			ink = _ink_of(owner)
		elif not duo and _claimed[number][0] >= 0.0:
			ink = Ui.STAR
		c.draw_colored_polygon(Stamp.star_points(at, 17.0 if last else 12.0), ink)
	for who: int in [1, 0]:
		var share := clampf((float(road.runners[who]["s"]) - Road.START) / (Road.FINISH - Road.START), 0.0, 1.0)
		var at := Vector2(x + wide * share, y - 14.0)
		c.draw_colored_polygon(PackedVector2Array([at + Vector2(-10, -18), at + Vector2(10, -18), at]), Seats.INKS[who])
	if duo:
		var font := Ui.font("bold")
		for who: int in range(2):
			var words := seat_name(who)
			var long := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.BODY).x
			var count := str(_stars_of(who))
			var way := 1.0 if who == 0 else -1.0
			var from: float = area.position.x + 28.0 if who == 0 else area.end.x - 28.0
			words_at(c, words, Vector2(from + way * long * 0.5, area.position.y + 30.0), Ui.BODY)
			c.draw_colored_polygon(Stamp.star_points(Vector2(from + way * (long + 24.0), area.position.y + 29.0), 12.0), Seats.INKS[who])
			words_at(c, count, Vector2(from + way * (long + 50.0), area.position.y + 30.0), 28)


func auto_play(_delta: float) -> void:
	pass                                   # 자동 달리기는 _steer 가 맡는다
