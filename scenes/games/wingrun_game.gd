extends "res://scenes/games/lap_sheet.gd"
## 뗏목 착륙(타이탄). 나루를 달려 저절로 떠오른 다음, 메탄 호수에 떠 있는 우편 뗏목에 내려앉는다.
## 날개 학교의 졸업 시험이다. 얼마나 멀리가 아니라 한가운데에 얼마나 가까이 내렸는지를 재고, 가장 가까웠던 거리가 내 기록으로 남는다.
## 규칙은 src/content/wingrun.gd

const Run := preload("res://src/content/wingrun.gd")
const Records := preload("res://src/ui/records.gd")
const DECK := 2.4                         ## 호수 겉면에서 나루까지
const WIDE := 11.0
const WING_SIDE := 12.5                   ## 나란히 나는 날개콩은 나루 오른쪽(m)
const LIGHT_HIGH := 31.0
const LIGHT_SIZE := 2.1
const GRADE := 0.22                       ## 한 걸음(1 m)에 오르내리는 높이의 한도(m)

var run: RefCounted
var _end := 262.0                         ## 나루의 끝(착륙장에서 길을 따라, m)
var _boards := PackedFloat32Array()        ## 첫 널빤지부터 빨간 끝까지 1 m마다 잰 윗면
var _wings: Array = []
var _marks_got: Array = []
var _raft: Node3D
var _mast: Node3D
var _drop: MeshInstance3D                 ## 이대로 내려앉을 자리
var _trail: Array = []                    ## 그 자리까지 이어지는 점선
var _ripple: MeshInstance3D
var _buoy: Node3D                         ## 지난번에 퐁당한 자리에 꽂는 작은 깃발
var _fell := 0.0
var _closest := -1.0                      ## 이번 판에서 한가운데에 가장 가까이 내린 거리(m)
var _broke := false
var _sock: Node3D
var _beat := 0.0
var _spread := 0.0
var _rest := 0.0                          ## 내려앉고 나서, 또는 나루 끝에 멈추고 나서 흐른 시간
var _ripple_age := 9.0
var _eye_s := 0.0
var _eye_high := 0.0
var _raise := 0.0                         ## 나루 뒤 언덕에 가리지 않도록 더 들어 올린 높이
var _auto_foot := 0.0
var _auto_side := false


func info() -> Dictionary:
	return {
		"style": "stage",
		"finish_faces": true,
		"goal": Say.t("나루를 달려 날아오른 다음, 뗏목 한가운데에 되도록 가까이 내려앉아요."),
		"how": [[["←", "→"], Say.t("번갈아 눌러 달려요. 초속 6미터가 되면 저절로 떠요.")], [["Space"], Say.t("누르고 있으면 날갯짓을 해서 떠올라요. 놓으면 천천히 내려가요.")], Say.t("점선 끝의 고리가 이대로 내려앉을 자리예요. 빨간 한가운데에 닿으면 놓아요.")],
		"keys": [[["←", "→"], Say.t("달리기")], [["Space"], Say.t("날갯짓")]],
		"why_title": Say.t("정말 달리기만 해도 뜰까요?"),
		"why": Say.t("타이탄은 공기가 짙고 중력이 약해요. 영국 레스터 대학교 학생들이 셈해 보니, 커다란 날개옷을 입고 초속 6미터로 달리면 몸이 떴어요. 보통 날개옷이라면 초속 11미터는 되어야 해요. 영하 179도라 따뜻한 우주복은 꼭 필요하고요."),
		"lines": {3: Say.t("뗏목 한가운데에 사뿐! 날개 학교 졸업장을 드려요."), 2: Say.t("바람을 읽을 줄 아네요. 뗏목이 반가워했어요."), 1: Say.t("호수에 퐁당했지만 날아오르기는 성공이에요. 점선 끝이 뗏목에 닿을 때 손을 놓아 봐요.")},
	}


func prepare() -> void:
	run = Run.new().setup(tier, easy)
	_marks_got = []
	_find_shore()
	if stage.crowd.is_empty():
		stage.gather()
	for node: Node3D in [stage.hero, stage.guest]:
		if not node.has_meta("winged") and not node.rig.get("wings", false):
			node.set_meta("winged", true)
			for sign_: float in [1.0, -1.0]:
				var hinge := Node3D.new()
				var wing := Clay.part("wings", "wing")
				wing.scale = Vector3(sign_ * 1.25, 1.25, 1.25)
				hinge.add_child(wing)
				node.wear(hinge, Vector3(0.16 * sign_, 0.92, 0.40))
				_wings.append(hinge)
	_build()
	_rest = 0.0
	_spread = 0.0
	_eye_s = -Run.PIER * Run.SHOW
	_eye_high = 0.0
	_ripple_age = 9.0
	_pose(0.0)
	_flap(0.0)
	var s := _end - Run.PIER * Run.SHOW
	stage.hero.global_transform = Transform3D((_frame(s, 1.5) * Basis(Vector3.UP, PI - 0.5)).scaled(Vector3.ONE * 3.5), _spot(s, 1.5, _deck(s)))
	_follow(0.0, s, _deck(s))
	for number: int in range(stage.crowd.size()):
		_seat(stage.crowd[number], s + 22.0 + number * 15.0, 1.0 if number % 2 == 0 else -1.0)
	_look(_spot(s + 25.0, 5.0, _deck(s) + 9.0), _spot(s - 2.0, -1.5, _deck(s) + 4.5), _spot(s, 0.0, _deck(s)), 44.0)


func begin() -> void:
	run.setup(tier, easy)
	_marks_got = []
	_closest = -1.0
	_broke = false
	pips(Run.TRIES, [])
	_next(0)
	say(Say.t("왼발, 오른발! 빨라지면 저절로 떠."), 2.6)


# ───────────────────────── 차리기 ─────────────────────────

## 구경하는 이웃을 나루 곁에 세운다. 물이거나 집과 바위가 있는 자리면 건너편이나 조금 옆으로 옮기고, 마땅한 데가 없으면 부르지 않는다.
func _seat(node: Node3D, s: float, hand: float) -> void:
	node.visible = false
	for tried: Array in [[0.0, 1.0], [0.0, -1.0], [6.0, 1.0], [6.0, -1.0], [-6.0, 1.0], [-6.0, -1.0]]:
		var side: float = WING_SIDE + 9.0 if hand * tried[1] > 0.0 else -WIDE * 0.5 - 9.0
		if _ground(s + tried[0], side) > stage.world.level + 0.2 and _roomy(_out(s + tried[0], side), 3.0):
			_stand(node, s + tried[0], side, signf(side) * PI * 0.5)
			node.visible = true
			return


## 집과 바위에서 room m 넘게 떨어진 자리인가
func _roomy(way: Vector3, room: float) -> bool:
	return not stage.world.big_spots().any(func(spot: Dictionary) -> bool:
		var flat: Vector2 = spot["flat"]
		return way.angle_to(PlanetMap.normal_at(flat.x, flat.y)) * PlanetMap.RADIUS < float(spot["radius"]) + room)


func _water(s: float, side: float) -> bool:
	return _ground(s, side) < stage.world.level - 0.25


## 너른 호수를 바라보는 물가를 찾는다. 해가 드는 쪽, 산과 섬이 없는 쪽이 좋다.
func _find_shore() -> void:
	var best := INF
	var kept := Vector3.FORWARD
	var far: float = (float(Run.TARGETS[tier][-1]) + 14.0) * Run.SHOW
	for step: int in range(48):
		var flat := Vector2.UP.rotated(TAU * step / 48.0)
		_take_way(Vector3(flat.x, 0, flat.y))
		var shore := -1.0
		for number: int in range(60):
			var s := 170.0 + number * 5.0
			if _water(s, 0.0) and _water(s + 8.0, 0.0) and _water(s + 16.0, 0.0):
				shore = s
				break
		if shore < 0.0:
			continue
		var cost := 0.0
		for number: int in range(14):
			var out := _out(shore - 70.0 + number * (far + 70.0) / 13.0)
			var at := PlanetMap.from_sphere(out)
			for room: float in [10.0, 18.0, 28.0]:
				cost += 0.0 if stage.world.open_at(at, room) else 40.0 / room
			cost += 0.0 if _roomy(out, WIDE * 0.5 + 5.0) else 30.0      # 나루와 날아가는 길에 집이 걸리지 않게 한다
			cost += 20.0 * (1.0 - smoothstep(-0.3, 0.45, stage.world.sun_way.dot(out)))      # 어두운 쪽은 물도 뗏목도 잘 안 보인다
		# 산이 아니어도 물 위로 솟은 바위섬이 있으면 피한다. 카메라가 지나는 오른쪽까지 본다
		for number: int in range(int(far / 11.0)):
			var near_raft := 2.0 if number * 11.0 > (float(Run.TARGETS[tier][0]) - 6.0) * Run.SHOW else 1.0
			for side: float in [-15.0, -6.0, 3.0, 12.0, 20.0]:
				cost += 0.0 if _water(shore + 22.0 + number * 11.0, side) else (20.0 if side in [-6.0, 3.0, 12.0] else 7.0) * near_raft
			if cost >= best:
				break
		if cost < best:
			best = cost
			kept = _heading
			_end = shore + 14.0
	_take_way(kept)


## 물가의 웅덩이도 다리로 건넌다. 가운데만 재면 비탈이 옆구리를 뚫는다.
## 양쪽에서 한 번씩 짚어 솟은 곳 앞뒤로 완만하게 잇는다. 발과 널빤지, 날아오른 높이도 이 길을 따른다.
func _lay_pier(start: float) -> void:
	_boards.resize(ceili(_end - start) + 1)
	for i: int in range(_boards.size()):
		var high: float = stage.world.level + DECK
		for side: int in range(-2, 3):
			high = maxf(high, _ground(start + i, side * WIDE * 0.25) + 0.55)
		_boards[i] = maxf(high, _boards[i - 1] - GRADE) if i > 0 else high
	for i: int in range(_boards.size() - 2, -1, -1):
		_boards[i] = maxf(_boards[i], _boards[i + 1] - GRADE)


func _deck(s: float) -> float:
	var last := _boards.size() - 1
	var here := clampf(last + s - _end, 0.0, last)
	var i := int(here)
	return lerpf(_boards[i], _boards[mini(i + 1, last)], here - i)


func _build() -> void:
	var world: Node3D = stage.world
	var start := _end - Run.PIER * Run.SHOW - 6.0
	world.clear_band(PlanetMap.from_sphere(_out(start - 8.0)), PlanetMap.from_sphere(_out(_end)), 13.0)
	world.clear_band(PlanetMap.from_sphere(_out(_end)), PlanetMap.from_sphere(_out(_end + 130.0)), 20.0)
	world.clear_band(PlanetMap.from_sphere(_out(_end + 130.0)), PlanetMap.from_sphere(_out(_end + 260.0)), 20.0)
	# 널빤지 나루
	_lay_pier(start)
	var s := start
	var number := 0
	while s < _end:
		var high := _deck(s)
		var slope := atan2(_deck(s + 1.0) - _deck(s - 1.0), 2.0)
		var plank := _box(Vector3(WIDE + 0.5 * sin(number * 2.4), 0.5, 1.85), Color("#c98f55").lerp(Color("#8d5a30"), fposmod(number * 0.618, 1.0) * 0.7), 0.14)
		stage.props.add_child(plank)
		var grain := _frame(s) * Basis(Vector3.RIGHT, slope) * Basis(Vector3.UP, 0.02 * sin(number * 1.7))
		plank.global_transform = Transform3D(grain, _spot(s, 0.0, high) - grain.y * 0.25)
		if number % 5 == 2:
			for side: float in [-1.0, 1.0]:
				var post := _rod(0.42, 6.0, Color("#6d4526"), 0.1)
				stage.props.add_child(post)
				post.global_transform = Transform3D(_frame(s, side * WIDE * 0.5), _spot(s, side * WIDE * 0.5, high - 1.9))
				var cap_ := _ball(0.62, Ui.STAMP_PAPER if side < 0.0 else Ui.POSTBOX)
				stage.props.add_child(cap_)
				cap_.global_position = _spot(s, side * WIDE * 0.5, high + 1.3)
		s += 2.0
		number += 1
	# 빨간 끝
	for step: int in range(6):
		var tile := _box(Vector3(WIDE / 6.0, 0.6, 1.2), Ui.POSTBOX if step % 2 == 0 else Ui.STAMP_PAPER, 0.3)
		stage.props.add_child(tile)
		var side := (step - 2.5) * WIDE / 6.0
		tile.global_transform = Transform3D(_frame(_end, side), _spot(_end, side, _deck(_end) - 0.22))
	_raft = _make_raft()
	stage.props.add_child(_raft)
	_sock = _make_sock()
	stage.props.add_child(_sock)
	_drop = _flat_ring(Color(Ui.PAPER, 1.0), 0.10)
	_drop.visible = false
	stage.props.add_child(_drop)
	_trail = []
	for _n: int in range(16):
		var dot := _ball(0.42, Ui.PAPER)
		(dot.mesh as SphereMesh).radial_segments = 10
		dot.set_instance_shader_parameter("warm_glow", 0.9)
		dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dot.visible = false
		stage.props.add_child(dot)
		_trail.append(dot)
	_ripple = _flat_ring(Color("#d9b98a"), 0.06)
	_ripple.visible = false
	stage.props.add_child(_ripple)
	_buoy = _make_buoy()
	_buoy.visible = false
	stage.props.add_child(_buoy)
	_place_raft()


static func _ball(radius: float, color: Color) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 16
	mesh.rings = 8
	return _clay(mesh, color, 0.18)


## 소인처럼 동그란 우편 뗏목. 멀리서도 보이게 높은 깃대에 등을 단다.
func _make_raft() -> Node3D:
	var root := Node3D.new()
	var big := Run.RAFT * Run.SHOW
	for ring: Array in [[big, 0.0, Color("#b57a43")], [big * 0.93, 0.10, Ui.STAMP_PAPER], [big * 0.72, 0.16, Ui.AIRBLUE], [big * 0.66, 0.22, Ui.STAMP_PAPER], [Run.INNER * Run.SHOW * (1.3 if easy else 1.0), 0.28, Ui.POSTBOX]]:
		var disc := _rod(ring[0], 1.6, ring[2], 0.16)
		(disc.mesh as CylinderMesh).radial_segments = 56
		disc.position.y = float(ring[1]) - 0.1
		root.add_child(disc)
	for step: int in range(14):
		var way := Vector2.from_angle(TAU * step / 14.0) * (big + 0.5)
		var float_ := _ball(1.7, Ui.STAMP_PAPER if step % 2 == 0 else Ui.POSTBOX)
		float_.position = Vector3(way.x, 0.2, way.y)
		root.add_child(float_)
	_mast = Node3D.new()
	root.add_child(_mast)
	for side: float in [-1.0, 1.0]:
		var pole := _rod(0.4, 30.0, Ui.STAMP_PAPER, 0.25)
		pole.position = Vector3(side * (big - 1.5), 15.0, 0)
		_mast.add_child(pole)
		var lamp := _ball(LIGHT_SIZE, Ui.STAR)
		lamp.set_instance_shader_parameter("warm_glow", 0.8)
		lamp.position = Vector3(side * (big - 1.5), LIGHT_HIGH, 0)
		_mast.add_child(lamp)
	# 두 깃대 사이의 가랜드
	for step: int in range(1, 12):
		var t := step / 12.0
		var flag := _clay(PrismMesh.new(), [Ui.POSTBOX, Ui.STAMP_PAPER, Ui.AIRBLUE][step % 3], 0.3)
		(flag.mesh as PrismMesh).size = Vector3(1.7, 2.2, 0.15)
		flag.rotation.z = PI
		flag.position = Vector3(lerpf(-big + 1.5, big - 1.5, t), 28.5 - 5.0 * 4.0 * t * (1.0 - t), 0)
		_mast.add_child(flag)
	return root


## 깃대는 멀리서 뗏목을 찾게 해 주는 것이다. 가까이 오면 물속으로 내려가 앞을 가리지 않는다.
func _sink_mast() -> void:
	var gap: float = run.target - run.s
	# 뗏목을 띄운 높이와 가장자리에서 수면이 휘어 내려간 만큼 더 내린다.
	var depth := LIGHT_HIGH + LIGHT_SIZE + 2.0
	_mast.position.y = -depth * (1.0 - smoothstep(7.0, 22.0, gap))


## 바람 주머니
func _make_sock() -> Node3D:
	var root := Node3D.new()
	var pole := _rod(0.22, 10.0, Ui.STAMP_PAPER, 0.2)
	pole.position.y = 5.0
	root.add_child(pole)
	var arm := Node3D.new()
	arm.name = "arm"
	arm.position.y = 9.6
	root.add_child(arm)
	for step: int in range(5):
		var cone := CylinderMesh.new()
		cone.top_radius = 1.0 - step * 0.13
		cone.bottom_radius = 1.0 - (step + 1) * 0.13
		cone.height = 1.15
		cone.radial_segments = 14
		var piece := _clay(cone, Ui.POSTBOX if step % 2 == 0 else Ui.STAMP_PAPER, 0.25)
		piece.rotation.x = PI * 0.5
		piece.position.z = -(0.9 + step * 1.12)
		piece.rotation.x = -PI * 0.5 + PI
		arm.add_child(piece)
	return root


## 물에 뜬 작은 깃발
func _make_buoy() -> Node3D:
	var root := Node3D.new()
	root.add_child(_ball(1.1, Ui.STAMP_PAPER))
	var pole := _rod(0.2, 6.4, Ui.STAMP_PAPER, 0.25)
	pole.position.y = 3.6
	root.add_child(pole)
	var flag := _clay(PrismMesh.new(), Ui.POSTBOX, 0.4)
	(flag.mesh as PrismMesh).size = Vector3(2.4, 3.2, 0.2)
	flag.rotation.z = -PI * 0.5
	flag.position = Vector3(1.7, 5.6, 0)
	root.add_child(flag)
	return root


func _place_raft() -> void:
	var s: float = _end + run.target * Run.SHOW
	_raft.global_transform = Transform3D(_frame(s), _spot(s, 0.0, stage.world.level + 0.5))
	_sink_mast()
	var at := _end - 3.0
	_sock.global_transform = Transform3D(_frame(at, -WIDE * 0.5 - 0.6), _spot(at, -WIDE * 0.5 - 0.6, _deck(at) - 0.5))


# ───────────────────────── 놀이 ─────────────────────────

func _next(turn: int) -> void:
	var before: float = run.target
	run.ready(turn, Run.reach_after(_marks_got, tier))
	_rest = 0.0
	_spread = 0.0
	_drop.visible = false
	_hide_trail()
	_place_raft()
	_buoy.visible = turn > 0 and not _marks_got.is_empty() and _marks_got[-1] < 0
	if _buoy.visible:
		var there := _end + _fell * Run.SHOW
		_buoy.global_transform = Transform3D(_frame(there), _spot(there, 0.0, stage.world.level + 0.5))
	stage.hero.mood_home()
	_eye_s = run.s * Run.SHOW
	_eye_high = 0.0
	_raise = 0.0
	_follow(0.0, _end + _eye_s, _deck(_end + _eye_s))
	if turn > 0:
		if run.wind > 0.1:
			say(Say.t("뒤에서 바람이 밀어. 더 멀리 날아가!"), 2.6)
		elif run.wind < -0.1:
			say(Say.t("앞바람이야. 날갯짓을 조금 더 해!"), 2.6)
		elif run.target > before:
			say(Say.t("이번에는 뗏목이 더 멀리 있어."), 2.2)
		elif not _marks_got.is_empty() and _marks_got[-1] < 0:
			say(Say.t("깃발이 아까 내린 자리야. 뗏목은 그대로 있으니 한 번 더!"), 2.6)


func press(name_: String) -> void:
	if name_ in ["left", "right"]:
		_foot(name_)


## 마우스로는 땅에서 콕콕 눌러 달리고, 하늘에서는 누르고 있으면 날갯짓을 한다.
func touch(_at_: Vector2, kind: String) -> void:
	if kind == "down":
		if run.state == "run":
			_auto_side = not _auto_side
			_foot("left" if _auto_side else "right")
		held["act"] = true
	elif kind == "up":
		held.erase("act")


func _foot(name_: String) -> void:
	if run.step(name_):
		Sfx.pace(hero_id, "wood", 0.8)


func play(delta: float) -> void:
	var flap: bool = held.has("act") or held.has("up")
	for told: String in run.advance(delta, flap):
		match told:
			"up":
				Sfx.play("unfurl", 0.9)
				Sfx.play("whoosh", 0.6)
				pop(Say.t("떴다!"), stage.head_of(stage.hero) - Vector2(0, 70))
				stage.hero.set_mood("open")
				stage.guest.cheer(1.4)
				stage.cheer_crowd()
			"short":
				_rest = 0.0
				Sfx.play("thud", 0.5)
				stage.hero.set_mood("oh")
				say(Say.t("어이쿠, 나루 끝! 두 발을 더 빨리 번갈아 봐."), 2.2)
			"down":
				_come_down()
	if run.state in ["down", "short"]:
		_rest += delta
		if run.state == "short" and _rest > 1.5:
			_next(run.turn)
		elif run.state == "down" and _rest > 2.2:
			if _marks_got.size() >= Run.TRIES:
				_drop.visible = false
				stage.hero.flying = 0.0
				finish_play(Run.stars(_marks_got))
				return
			_next(run.turn + 1)
	_sink_mast()
	_pose(delta, flap)
	_aim(delta)


func _come_down() -> void:
	var mark: int = run.judge()
	_marks_got.append(mark)
	pips(Run.TRIES, _marks_got)
	_rest = 0.0
	_drop.visible = false
	_hide_trail()
	var at: Vector2 = stage.head_of(stage.hero) - Vector2(0, 80)
	if mark > 0:
		_measure()
		Sfx.play("land", 0.9)
		Sfx.play("star" if mark == 2 else "good")
		stage.hero.cheer(1.6)
		stage.guest.cheer(1.6)
		pop(Say.t("한가운데!") if mark == 2 else Say.t("한가운데에서 %s") % _apart(absf(run.s - run.target)), at)
	else:
		Sfx.play("splash", 1.0)
		stage.hero.set_mood("oh")
		pop(Say.t("퐁당!"), at, Ui.PAPER)
		_ripple_age = 0.0
		_fell = run.s
		var gap: float = run.s - run.target
		say(Say.t("조금 짧았어. 날갯짓을 조금만 더!") if gap < 0.0 else Say.t("조금 멀리 갔어. 일찍 놓아 봐."), 2.0)


static func _apart(gap: float) -> String:
	return Records.metres(roundi(gap * 100.0))


## 뗏목 한가운데에서 얼마나 떨어졌는지 재어 둔다. 기록은 가까울수록 큰 수로 적는다(1000 - cm).
func _measure() -> void:
	var gap: float = absf(run.s - run.target)
	if _closest < 0.0 or gap < _closest:
		_closest = gap
	if not easy and not auto:
		_broke = Records.keep("raft", 1000 - roundi(gap * 100.0)) or _broke


func result_tip() -> String:
	if _closest < 0.0:
		return ""
	var cm := roundi(_closest * 100.0)
	var words := Say.t("가장 가까웠던 착륙은 한가운데에서 %s였어요.") % Records.metres(cm)
	if easy or auto:
		return words
	if _broke:
		return words + " " + Say.t("새 기록이에요!")
	var best := Records.best("raft")
	return words + (" " + Say.t("내 기록은 %s예요.") % Records.metres(1000 - best) if best > 0 and 1000 - best < cm else "")


# ───────────────────────── 그리기 ─────────────────────────

func _hide_trail() -> void:
	for dot: Node3D in _trail:
		dot.visible = false


## 규칙의 자리(s, y)가 화면에서 놓이는 높이. 뜬 높이는 나루에서 시작해 호수 겉면까지 이어진다
func _high(s: float, y: float) -> float:
	return lerpf(_deck(minf(_end + s * Run.SHOW, _end)), stage.world.level + 1.4, smoothstep(0.0, 14.0, s)) + y * Run.SHOW


## 지금 손을 놓으면 어디로 내려앉는지 점선으로 보여 준다.
func _show_path() -> void:
	var way: PackedVector2Array = run.path()
	var there: float = _end + way[-1].x * Run.SHOW
	var gap := absf(way[-1].x - float(run.target))
	var ink := Ui.STAR if gap < Run.INNER * (1.3 if easy else 1.0) else (Color("#8fe0a4") if gap < Run.RAFT else Ui.PAPER)
	_drop.visible = run.s > -4.0
	_drop.global_transform = Transform3D(_frame(there).scaled(Vector3(4.2, 1.0, 4.2)), _spot(there, 0.0, stage.world.level + (2.3 if gap < Run.RAFT else 0.6)))
	(_drop.material_override as StandardMaterial3D).albedo_color = ink
	for number: int in range(_trail.size()):
		var dot: MeshInstance3D = _trail[number]
		var part := (number + 1.0) / (_trail.size() + 0.5) * (way.size() - 1)
		dot.visible = _drop.visible and way.size() > 4
		if not dot.visible:
			continue
		var one: Vector2 = way[int(part)].lerp(way[mini(int(part) + 1, way.size() - 1)], fposmod(part, 1.0))
		dot.global_position = _spot(_end + one.x * Run.SHOW, 0.0, _high(one.x, one.y))
		dot.set_instance_shader_parameter("tint", ink)


func _pose(delta: float, flap: bool = false) -> void:
	var s: float = _end + run.s * Run.SHOW
	var hero: Node3D = stage.hero
	var flying: bool = run.state == "air"
	_spread = move_toward(_spread, 1.0 if flying else (clampf(run.v / Run.LIFT, 0.0, 1.0) * 0.55 if run.state == "run" else 0.25), delta * 2.6)
	_beat += delta * (13.0 if flap and run.power > 0.0 and flying else 2.4)
	var floor_ := _deck(minf(s, _end))
	hero.walk_speed = 0.0
	hero.flying = 0.0
	var turn := _frame(s)
	var high := floor_
	match run.state:
		"run":
			hero.walk_speed = clampf(run.v / 4.0, 0.0, 1.6)
			turn = turn * Basis(Vector3.RIGHT, -0.22 * run.v / Run.LIFT)
		"air":
			high = _high(run.s, run.y)
			hero.flying = 1.0
			turn = turn * Basis(Vector3.RIGHT, lerpf(-0.3, -1.12 + clampf(run.vy * 0.16, -0.2, 0.3), smoothstep(0.0, 1.0, _spread)))
		"down":
			var wet: bool = _marks_got[-1] < 0
			high = stage.world.level + (-1.6 - 0.5 * sin(_rest * 3.0) if wet else 1.4)
			turn = turn * Basis(Vector3.UP, lerp_angle(0.0, PI - 0.6, smoothstep(0.1, 0.8, _rest)))
			if wet:
				turn = turn * Basis(Vector3.FORWARD, sin(_rest * 5.0) * 0.12)
	var size_ := 3.5
	hero.global_transform = Transform3D(turn.scaled(Vector3.ONE * size_), _spot(s, 0.0, high) - (turn * Vector3(0, 3.2, 0) - _out(s) * 3.2 if flying else Vector3.ZERO))
	_flap(_spread)
	if run.state in ["run", "air", "down"] and phase == "play":
		_follow(delta, s, high)
	if flying:
		_show_path()
	_ripple_age += delta
	_ripple.visible = _ripple_age < 1.8
	if _ripple.visible:
		var wide := 3.0 + _ripple_age * 7.0
		_ripple.global_transform = Transform3D(_frame(s).scaled(Vector3(wide, 1.0, wide)), _spot(s, 0.0, stage.world.level + 0.35))
		(_ripple.material_override as StandardMaterial3D).albedo_color = Color("#d9b98a").lerp(Color("#5a3d22"), _ripple_age / 1.8)
	var arm: Node3D = _sock.get_node("arm")
	arm.rotation = Vector3(-1.25 + absf(run.wind) * 1.25 + 0.06 * sin(time * 3.0), 0.0 if run.wind >= 0.0 else PI, 0)


## 나루에서 달릴 때도 함께 간다. 두 번째 출발에 지난 뗏목에서 쫓아오거나 구경꾼을 가로지르지 않는다.
func _follow(delta: float, s: float, high: float) -> void:
	var guest: Node3D = stage.guest
	var running: bool = run.state == "run"
	var speed := smoothstep(0.0, Run.LIFT, run.v) if running else 1.0
	var along := s + lerpf(-1.0, 5.0, speed)
	var floor_ := maxf(stage.world.level, _ground(along, WING_SIDE))
	var roof := maxf(high, floor_ + 1.0)
	var goal := _spot(along, WING_SIDE, roof + lerpf(0.3, 2.4, speed) + 0.5 * sin(time * 2.0))
	var pull := 1.0 if delta == 0.0 else 1.0 - exp(-delta * 5.0)
	var turn := _frame(along, WING_SIDE) * Basis(Vector3.UP, (1.0 - speed) * PI * 0.5) * Basis(Vector3.RIGHT, -0.7 * speed)
	guest.flying = 1.0
	guest.global_transform = Transform3D(turn.scaled(Vector3.ONE * 3.5), guest.global_position.lerp(goal, pull))


func _flap(spread: float) -> void:
	for number: int in range(_wings.size()):
		var sign_ := 1.0 if number % 2 == 0 else -1.0
		var fold := lerpf(0.95, 0.08 + sin(_beat) * 0.40, spread)
		(_wings[number] as Node3D).rotation = Vector3(0, -sign_ * fold, 0)


func _aim(delta: float) -> void:
	var s: float = _end + run.s * Run.SHOW
	var floor_ := lerpf(_deck(s), stage.world.level, smoothstep(0.0, 10.0, run.s))
	_eye_s = lerpf(_eye_s, run.s * Run.SHOW, 1.0 - exp(-delta * 6.0))
	_eye_high = lerpf(_eye_high, run.y * Run.SHOW, 1.0 - exp(-delta * 3.5))
	var at := _end + _eye_s
	var air := smoothstep(0.0, 10.0, run.s)
	var eye := _spot(at - 23.0 - 2.0 * air, 6.5 + 2.0 * air, floor_ + 13.5 + 11.0 * air + _eye_high * 0.95)
	var aim := _spot(at + 24.0, 0.5, floor_ + 1.0 - 3.0 * air + _eye_high * 0.42)
	# 언덕 바로 앞에서 출발하기도 한다. 달의 멀리뛰기처럼 가린 만큼만 올리고 천천히 내린다.
	var need := _over_hills(eye, [stage.hero.to_global(Vector3.UP * 0.65)])
	_raise = maxf(need, lerpf(_raise, need, 1.0 - exp(-delta * 2.4)))
	_look(eye + eye.normalized() * _raise, aim, _spot(s, 0.0, floor_ + 2.0), 54.0)


func paint(c: Control) -> void:
	if phase != "play":
		return
	var area := Rect2(c.size.x * 0.5 - 190.0, 118, 380, 26)
	if run.state == "run":
		# 빠르기 자. 초속 6 m 부터 노란 칸
		ruler(c, area, clampf(run.v / 8.0, 0.0, 1.0), Vector2(Run.LIFT / 8.0, 1.0), Vector2(Run.LIFT / 8.0, 1.0))
		words_at(c, Say.fit(Say.t("초속 %.1f m") % run.v), Vector2(area.get_center().x, area.end.y + 34.0), 26, Ui.PAPER, "bold", Ui.INK, 10)
	elif run.state == "air":
		tube(c, area.grow(4), run.power)
		words_at(c, Say.t("날갯짓 힘"), Vector2(area.get_center().x, area.end.y + 34.0), 26, Ui.PAPER, "bold", Ui.INK, 10)
	if absf(run.wind) > 0.1:
		var words := Say.fit((Say.t("뒷바람 초속 %.1f m") if run.wind > 0.0 else Say.t("앞바람 초속 %.1f m")) % absf(run.wind))
		words_at(c, words, Vector2(c.size.x * 0.5, area.end.y + 70.0), 24, Ui.PAPER, "bold", Ui.INK, 10)
	# 뗏목이 아직 멀면 등불 위에 거리를 적는다
	var gap: float = run.target - maxf(run.s, 0.0)
	var spot := _spot(_end + run.target * Run.SHOW, 0.0, stage.world.level + 36.0)
	var eye: Vector3 = stage.camera.global_position
	var hit: Vector3 = PlanetMap.ray_hit(eye, (spot - eye).normalized(), PlanetMap.RADIUS + stage.world.level)
	var seen: bool = not stage.camera.is_position_behind(spot) and (hit == Vector3.INF or hit.distance_to(eye) > spot.distance_to(eye))
	if gap > 6.0 and seen:
		var at: Vector2 = stage.camera.unproject_position(spot)
		words_at(c, Say.metres("%d" % roundi(gap)), Vector2(at.x, maxf(at.y, 238.0)), 28, Ui.PAPER, "bold", Ui.INK, 10)
	elif gap > 6.0:
		# 아직 둥근 땅 너머에 숨어 있다
		var words := Say.t("뗏목까지 %d m") % roundi(gap)
		words_at(c, words, Vector2(c.size.x * 0.5, area.end.y + (106.0 if absf(run.wind) > 0.1 else 70.0)), 24, Ui.PAPER, "bold", Ui.INK, 10)


func auto_play(delta: float) -> void:
	if run.state == "run":
		_auto_foot -= delta
		if _auto_foot <= 0.0:
			_auto_foot = 0.17
			_auto_side = not _auto_side
			show_key("left" if _auto_side else "right")
			_foot("left" if _auto_side else "right")
	elif run.state == "air" and run.landing() < run.target - 0.15:
		held["act"] = true
	else:
		held.erase("act")
