extends "res://scenes/games/game_sheet.gd"
## 굴렁쇠 굴리기(토성 고리). 채로 밀면 빨라지고, 느려지면 비틀거리다 쓰러진다. 얼음 알갱이를 모으며 얼음덩이 마을을 한 바퀴 돈다.
## 고리의 얼음 조각도 멈추지 않고 달리기 때문에 토성으로 떨어지지 않는다. 마을이 도는 빠르기 √(GM/r) 는 105,000 km 에서 1초에 19 km.

const PlanetMap := preload("res://scenes/surface/planet_projection.gd")
const WHEEL := 2.5                        ## 굴렁쇠의 반지름(m)
const AHEAD := 5.4                        ## 굴렁쇠가 달리는 사람보다 앞선 거리
const LEFT := 3.6                         ## 사람이 굴렁쇠보다 왼쪽으로 비켜 달리는 거리
const ROAD := 7.8                         ## 길 너비의 절반
const SLOW := 12.0                        ## 이보다 느리면 비틀거린다(m/s)
const RUSH := 26.0                        ## 이보다 빠를 때 밀면 휘청한다
const TOP_SPEED := 31.0
const GUIDE := 27.0                       ## 길잡이 이웃이 앞선 거리

var _heading := Vector3.FORWARD
var _right := Vector3.RIGHT
var _along := 0.0                         ## 한 바퀴 길에서 달린 각도(라디안)
var _side := 0.0
var _slide := 0.0
var _speed := 0.0
var _wobble := 0.0                        ## 0 멀쩡 → 1 쓰러짐
var _turned := 0.0
var _push := 0.0
var _rest := 0.0
var _state := "run"                       ## run → fall → run … → stop
var _clock := 0.0
var _lift := 0.0                          ## 0 서 있는 화면 → 1 뒤따라가는 화면
var _hero_side := 0.0
var _hero_high := 0.0
var _hero_up := Vector3.UP
var _guest_up := Vector3.UP
var _wheel_high := 0.0
var _eye_side := 0.0
var _eye_high := 0.0
var _eye_up := 0.0                        ## 솟은 길 너머를 보려고 카메라를 더 올린 높이
var _wave := Vector2.ZERO                 ## 알갱이 길이 굽이치는 모양
var _crystals: Array = []                 ## [{node, along, side, got}]
var _rocks: Array = []                    ## [{along, side, size, hit}]
var _got := 0
var _row := 0
var _falls := 0
var _said := 0
var _pointer := NAN                       ## 마우스로 이끌 때 화면의 가로 자리
var _hoop: Node3D
var _ring: Node3D
var _stick: Node3D
var _ground: Node3D


func info() -> Dictionary:
	return {
		"style": "stage",
		"goal": Say.t("얼음 알갱이를 모으며 한 바퀴를 굴러요."),
		"how": [[["Space"], Say.t("채로 밀면 빨라져요. 너무 느려지면 굴렁쇠가 비틀거려요.")], [["←", "→"], Say.t("왼쪽 오른쪽으로 몰아요. 마우스로 이끌어도 돼요.")], Say.t("커다란 얼음덩이는 피하고, 앞서 달리는 이웃을 따라가요.")],
		"keys": [[["Space"], Say.t("밀기")], [["←", "→"], Say.t("몰기")]],
		"why_title": Say.t("고리는 왜 토성으로 떨어지지 않을까요?"),
		"why": Say.t("굴렁쇠가 달려야 안 넘어지듯, 고리도 달려야 안 떨어져요. 이 얼음덩이 마을은 1초에 19킬로미터씩 토성 둘레를 달리고 있어요. 안쪽 조각은 더 빠르고 바깥 조각은 더 느려요."),
		"lines": {3: Say.t("쓰러질 틈도 없이 한 바퀴! 고리에서 가장 매끄러운 굴렁쇠였어요."), 2: Say.t("알갱이가 주머니에서 달그락거려요. 신나게 달렸어요!"), 1: Say.t("넘어져도 끝까지 굴렸어요. 달려야 안 넘어진다는 걸 몸으로 알았죠?")},
	}


func prepare() -> void:
	stage.land()
	_ground = stage.world
	_heading = stage.pick_lap(20.0, true)
	_right = _heading.cross(Vector3.UP)
	_ground.show_lap(_right, self)
	_along = 0.0
	_side = 0.0
	_slide = 0.0
	_speed = 0.0
	_wobble = 0.0
	_push = 0.0
	_rest = 0.0
	_state = "run"
	_clock = 0.0
	_lift = 0.0
	_got = 0
	_row = 0
	_falls = 0
	_said = 0
	_pointer = NAN
	_hero_side = -LEFT
	_eye_side = 0.0
	_hero_high = _floor(0.0, 0.0)
	_eye_up = 0.0
	_wheel_high = _hero_high
	_eye_high = _hero_high
	_wave = Vector2(rng.randf() * TAU, rng.randf() * TAU)
	stage.view(Vector3(3.0, 8.0, 27.0), Vector3(1.5, 4.4, 0))
	_hoop = Node3D.new()
	_ring = Clay.part("hoopset", "ring")
	_ring.scale = Vector3.ONE * WHEEL
	_ring.position.y = WHEEL * 1.07
	_hoop.add_child(_ring)
	stage.props.add_child(_hoop)
	_stick = Clay.part("hoopset", "stick")
	stage.props.add_child(_stick)
	_lay_road()
	_pose(0.0)


func _exit_tree() -> void:
	if is_instance_valid(_ground):
		_ground.hide_lap(self)


# ───────────────────────── 길 ─────────────────────────

func _out(along: float, side: float) -> Vector3:
	var up := Vector3.UP * cos(along) + _heading * sin(along)
	return up * cos(side / PlanetMap.radius) + _right * sin(side / PlanetMap.radius)


func _spot(along: float, side: float, high: float) -> Vector3:
	return _out(along, side) * (PlanetMap.radius + high)


## 앞(-Z)이 달리는 쪽, 위(Y)가 하늘
func _frame(along: float, side: float) -> Basis:
	return PlanetMap.basis_for(_out(along, side), _heading * cos(along) - Vector3.UP * sin(along))


func _floor(along: float, side: float) -> float:
	var flat := PlanetMap.from_sphere(_out(along, side))
	return lerpf(0.55, stage.world.foot_at(flat.x, flat.y), smoothstep(9.6, 12.0, flat.length()))


## 발밑 [위쪽, 높이]. 비탈에서는 몸을 눕히고 산 쪽 발만큼 든다
func _hold(along: float, side: float) -> Array:
	var out := _out(along, side)
	var flat := PlanetMap.from_sphere(out)
	if flat.length() < 12.0:
		return [out, _floor(along, side)]
	return stage.world.foothold(flat)


## 위쪽이 up 이 되게 눕힌 틀
static func _lean(frame: Basis, up: Vector3) -> Basis:
	return Basis(Quaternion(frame.y, up)) * frame


## 알갱이가 늘어선 굽잇길의 옆자리
func _lane(along: float) -> float:
	var reach: float = [4.0, 5.0, 5.8][tier]
	return reach * (0.6 * sin(along * 4.0 + _wave.x) + 0.4 * sin(along * 9.0 + _wave.y)) * smoothstep(0.0, 0.25, along) * smoothstep(TAU, TAU - 0.2, along)


func _lay_road() -> void:
	_crystals = []
	_rocks = []
	var rows := 13
	var each := 5
	var gem := _gem()
	for row: int in range(rows):
		var from := TAU * (row + 0.75) / (rows + 0.9)
		for slot: int in range(each):
			var along := from + slot * 3.7 / PlanetMap.radius
			var side := _lane(along)
			var node := MeshInstance3D.new()
			node.mesh = gem
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			stage.props.add_child(node)
			node.global_transform = Transform3D(_frame(along, side).scaled(Vector3.ONE * 0.95), _spot(along, side, _floor(along, side) + 1.9))
			_crystals.append({"node": node, "along": along, "side": side, "got": false, "row": row})
		if row >= rows - 1 or rng.randf() > [0.55, 0.8, 1.0][tier] * (0.7 if easy else 1.0):
			continue
		var there := from + TAU * 0.56 / rows
		var size := rng.randf_range(1.9, 2.8)
		var off := clampf(_lane(there) + rng.randf_range(-1.6, 1.6), -5.4, 5.4)
		var rock := Clay.prop("icechunk")
		stage.props.add_child(rock)
		rock.global_transform = Transform3D(_frame(there, off).rotated(_out(there, off), rng.randf() * TAU).scaled(Vector3.ONE * size), _spot(there, off, _floor(there, off) - 0.1))
		_rocks.append({"along": there, "side": off, "size": size, "hit": false})


## 여섯모 얼음 알갱이. 면마다 빛이 다르게 튄다.
static func _gem() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: int in range(6):
		var a := Vector3(cos(TAU * side / 6.0) * 0.55, 0, sin(TAU * side / 6.0) * 0.55)
		var b := Vector3(cos(TAU * (side + 1) / 6.0) * 0.55, 0, sin(TAU * (side + 1) / 6.0) * 0.55)
		for tip: Vector3 in [Vector3(0, 0.95, 0), Vector3(0, -0.75, 0)]:
			var corners := [tip, b, a] if tip.y > 0.0 else [tip, a, b]
			var normal: Vector3 = (corners[2] - corners[0]).cross(corners[1] - corners[0]).normalized()
			for corner: Vector3 in corners:
				tool.set_normal(normal)
				tool.add_vertex(corner)
	var mesh := tool.commit()
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("#bfe6f7")
	paint.emission_enabled = true
	paint.emission = Color("#5fb4dd")
	paint.emission_energy_multiplier = 0.45
	paint.roughness = 0.18
	mesh.surface_set_material(0, paint)
	return mesh


# ───────────────────────── 달리기 ─────────────────────────

func begin() -> void:
	_speed = 15.0
	say(Say.t("길잡이는 나한테 맡겨. 따라와!"), 2.0)


func press(name_: String) -> void:
	if name_ != "act" or _state != "run" or _rest > 0.0:
		return
	_rest = 0.32
	_push = 1.0
	Sfx.play("tock")
	if _speed > RUSH and not easy:
		_wobble = minf(_wobble + 0.24, 0.9)
		pop(Say.t("살살!"), _wheel_on_screen(), Ui.PAPER, 40)
	_speed = minf(_speed + 4.8, TOP_SPEED)


func touch(at: Vector2, kind: String) -> void:
	_pointer = at.x
	if kind == "down":
		press("act")


func play(delta: float) -> void:
	_clock += delta
	_rest = maxf(_rest - delta, 0.0)
	_push = move_toward(_push, 0.0, delta * 3.4)
	_lift = move_toward(_lift, 1.0, delta / 1.0)
	match _state:
		"run":
			_run(delta)
		"fall":
			_speed = move_toward(_speed, 0.0, delta * 26.0)
			_along += _speed * delta / PlanetMap.radius
			if _clock > 1.35:
				_state = "run"
				_clock = 0.0
				_wobble = 0.0
				_speed = 16.0
				Sfx.play("hop")
		"stop":
			_come_home(delta)
			if phase != "play":
				return
	_pose(delta)
	_aim(delta)
	_tell()
	if _state == "run" and _along >= TAU - 0.13:
		_state = "stop"
		_clock = 0.0


func _run(delta: float) -> void:
	var pull := (1.0 if held.has("right") else 0.0) - (1.0 if held.has("left") else 0.0)
	if pull != 0.0:
		_pointer = NAN
	elif not is_nan(_pointer):
		pull = clampf((_pointer - _wheel_on_screen().x) / 150.0, -1.0, 1.0)
	_slide = lerpf(_slide, pull * (9.5 + _speed * 0.12), 1.0 - exp(-delta * (5.2 - 2.4 * _wobble)))
	_slide += sin(time * 6.0) * _wobble * 26.0 * delta
	_side += _slide * delta
	var drag := (1.1 + 0.05 * _speed) * (0.7 if easy else 1.0)
	if absf(_side) > ROAD - 0.6:
		drag += 9.0                                   # 길섶의 보드라운 얼음 가루
		_side = clampf(_side, -ROAD - 1.4, ROAD + 1.4)
	_speed = maxf(_speed - drag * delta, 5.0)
	_along += _speed * delta / PlanetMap.radius
	var shaky := smoothstep(SLOW, 5.5, _speed)
	_wobble = move_toward(_wobble, shaky, delta * (0.62 if shaky > _wobble else 0.8))
	if _wobble > 0.97:
		_fall()
	_gather()
	_dodge()


func _fall() -> void:
	_state = "fall"
	_clock = 0.0
	_falls += 1
	_slide = 0.0
	Sfx.play("miss")
	pop(Say.t("쨍그랑…"), _wheel_on_screen(), Ui.PAPER)


func _wheel_on_screen() -> Vector2:
	return stage.camera.unproject_position(_spot(_along + AHEAD / PlanetMap.radius, _side, _wheel_high + WHEEL * 2.6))


func _gather() -> void:
	var here := _along + AHEAD / PlanetMap.radius
	var reach := 2.7 if easy else 2.1
	for crystal: Dictionary in _crystals:
		if crystal["got"] or absf(float(crystal["along"]) - here) * PlanetMap.radius > 1.7 or absf(float(crystal["side"]) - _side) > reach:
			continue
		crystal["got"] = true
		_got += 1
		_row = _row + 1 if int(crystal["row"]) == int(get_meta("row", -1)) else 1
		set_meta("row", int(crystal["row"]))
		Sfx.note(523.25 * pow(1.0595, [0, 2, 4, 7, 9][mini(_row - 1, 4)]), 0.4, 0.42)
		if _row == 5:
			pop(Say.t("한 줄 싹쓸이!"), _wheel_on_screen(), Ui.STAR, 44)
		var node: MeshInstance3D = crystal["node"]
		if Settings.value("calm"):
			node.visible = false
		else:
			var tween := node.create_tween()
			tween.tween_property(node, "global_position", node.global_position + node.global_basis.y.normalized() * 3.0, 0.22)
			tween.parallel().tween_property(node, "scale", node.scale * 0.05, 0.22).set_ease(Tween.EASE_IN)
			tween.tween_callback(node.hide)


func _dodge() -> void:
	var here := _along + AHEAD / PlanetMap.radius
	for rock: Dictionary in _rocks:
		var gap: float = _side - float(rock["side"])
		var wide := 0.62 * float(rock["size"]) + 0.7
		if rock["hit"] or absf(float(rock["along"]) - here) * PlanetMap.radius > wide or absf(gap) > wide:
			continue
		rock["hit"] = true
		_speed *= 0.55
		_wobble = minf(_wobble + 0.35, 0.95)
		_slide = (12.0 if gap >= 0.0 else -12.0)
		Sfx.play("thud")
		pop(Say.t("쿵!"), _wheel_on_screen(), Ui.PAPER, 48)


## 고리 판을 지날 때 길잡이가 알려 준다.
func _tell() -> void:
	if _said == 0 and _along > PI * 0.5 - 0.10:
		_said = 1
		say(Say.t("지금 고리 속이야. 두께가 10미터쯤밖에 안 돼!"), 3.0)
	elif _said == 1 and _along > PI:
		_said = 2
		say(Say.t("반 바퀴 왔어. 고리 아래쪽 하늘이야."), 2.6)


# ───────────────────────── 자세와 카메라 ─────────────────────────

func _pose(delta: float) -> void:
	var soft := 1.0 - exp(-delta * 9.0) if delta > 0.0 else 1.0
	var there := _along + AHEAD / PlanetMap.radius
	_wheel_high = maxf(lerpf(_wheel_high, _floor(there, _side), soft), _floor(there, _side))
	_hero_side = lerpf(_hero_side, _side - LEFT, 1.0 - exp(-delta * 7.0) if delta > 0.0 else 1.0)
	# 가파른 오르막에서 높이가 늦게 따라와 발이 묻히지 않게, 부드럽게 잇되 발밑보다 낮아지지는 않는다
	var hold := _hold(_along, _hero_side)
	_hero_high = maxf(lerpf(_hero_high, hold[1], soft), hold[1])
	_hero_up = _hero_up.slerp(hold[0], soft).normalized()
	# 굴렁쇠: 도는 쪽으로 기울고, 느리면 비틀거리고, 쓰러지면 눕는다
	_turned += _speed * delta / WHEEL
	var lean := clampf(_slide * 0.022, -0.32, 0.32) + sin(time * 7.0) * _wobble * 0.42
	if _state == "fall":
		lean = 1.42 * smoothstep(0.0, 0.35, _clock) * smoothstep(1.35, 1.1, _clock)
	var frame := _frame(there, _side)
	_hoop.global_transform = Transform3D(frame * Basis(Vector3.BACK, -lean), _spot(there, _side, _wheel_high))
	_ring.rotation.x = -_turned
	# 주인공
	var hero: Node3D = stage.hero
	hero.walk_speed = clampf(_speed / 13.0, 0.0, 1.6)
	var hero_frame := _lean(_frame(_along, _hero_side), _hero_up)
	var tilt := hero_frame * Basis(Vector3.RIGHT, -0.10 * _lift) * Basis(Vector3.BACK, -clampf(_slide * 0.012, -0.15, 0.15))
	hero.global_transform = Transform3D(tilt.scaled(Vector3.ONE * 3.5), _spot(_along, _hero_side, _hero_high))
	# 채: 오른손에서 굴렁쇠 뒤까지
	var hand := _spot(_along, _hero_side, _hero_high) + hero_frame * Vector3(1.75, 3.0, -1.2)
	var fork := _hoop.global_position + _hoop.global_basis * Vector3(0.0, WHEEL * 0.95 + _push * 0.5, WHEEL * 0.98 - _push * 0.5)
	var rod := hand - fork
	var back := rod.normalized()
	var side := hero_frame.y.cross(back).normalized()
	_stick.global_transform = Transform3D(Basis(side, back.cross(side), back).scaled(Vector3(2.4, 2.4, rod.length() / 1.52)), fork)
	_lead(delta)
	for crystal: Dictionary in _crystals:
		if not crystal["got"]:
			(crystal["node"] as Node3D).rotate_object_local(Vector3.UP, delta * 2.2)


## 이웃은 앞에서 알갱이 길을 따라 달린다.
func _lead(delta: float) -> void:
	var along := minf(_along + lerpf(3.0, GUIDE, smoothstep(0.0, 1.0, _lift)) / PlanetMap.radius, TAU + 0.02)
	var side := lerpf(-6.0, _lane(along), smoothstep(0.02, 0.24, along))
	var hold := _hold(along, side)
	_guest_up = _guest_up.slerp(hold[0], 1.0 - exp(-delta * 9.0) if delta > 0.0 else 1.0).normalized()
	var turn := clampf((_lane(along + 0.02) - _lane(along)) / 3.2, -0.6, 0.6) * smoothstep(0.02, 0.24, along)
	var guest: Node3D = stage.guest
	guest.walk_speed = clampf(_speed / 13.0, 0.0, 1.5)
	guest.global_transform = Transform3D((_lean(_frame(along, side), _guest_up) * Basis(Vector3.UP, -turn)).scaled(Vector3.ONE * 3.5), _spot(along, side, hold[1]))
	if delta <= 0.0:
		return


## 카메라에서 사람의 허리와 굴렁쇠의 가운데까지 땅에 가리지 않으려면 얼마나 더 올라가야 하는가(m).
## ahead: 이만큼(라디안) 더 달린 자리에서 본다.
func _hill_between(ahead: float, eye_high: float) -> float:
	var along := _along + ahead
	var eye := _spot(along - 0.115, _eye_side + 6.4, eye_high + 12.4)
	const SPARE := 1.2        # 땅 위로 남기는 틈(m)
	var need := 0.0
	for mark: Array in [[0.0, _hero_side, 3.4], [AHEAD / PlanetMap.radius, _side, WHEEL]]:
		var there: float = along + float(mark[0])
		var high: float = _floor(there, mark[1])
		var spot := _spot(there, mark[1], high + float(mark[2]))
		for step: int in range(1, 12):
			var part := step / 12.0
			var at := eye.lerp(spot, part)
			var flat := PlanetMap.from_sphere(at.normalized())
			var deep: float = PlanetMap.radius + stage.world.foot_at(flat.x, flat.y) + SPARE - at.length()
			if deep > 0.0:
				need = maxf(need, deep / (1.0 - part))
	return need


## 솟은 길이 다가오면 미리 올라가고, 그래도 가리면 곧바로 올라간다. 내려올 때는 천천히 온다.
func _rise(delta: float) -> void:
	var now := _hill_between(0.0, _eye_high)
	var soon := _along + 0.07
	var goal := maxf(now, _hill_between(0.07, minf(_eye_high, _floor(soon, _side))))
	_eye_up = lerpf(_eye_up, goal, 1.0 - exp(-delta * (5.0 if goal > _eye_up else 1.6)))
	_eye_up = minf(maxf(_eye_up, now), 60.0)


func _aim(delta: float) -> void:
	var follow_ := 1.0 - exp(-delta * 4.0)
	_eye_side = lerpf(_eye_side, _side * 0.8, follow_)
	_eye_high = lerpf(_eye_high, _hero_high, 1.0 - exp(-delta * 2.6))
	_rise(delta)
	var eye := _spot(_along - 0.115, _eye_side + 6.4, _eye_high + _eye_up + 12.4)
	var aim := _spot(_along + 0.115, lerpf(_eye_side, _side, 0.35) - 0.8, _eye_high + 0.8)
	var up := _out(_along - 0.02, _eye_side)
	var where := Transform3D(Basis.looking_at((aim - eye).normalized(), up), eye)
	if _lift < 1.0:
		var home: Transform3D = stage.global_transform * Transform3D(Basis.looking_at((Vector3(1.5, 4.4, 0) - Vector3(3.0, 8.0, 27.0)).normalized(), Vector3.UP), Vector3(3.0, 8.0, 27.0))
		where = home.interpolate_with(where, smoothstep(0.0, 1.0, _lift))
	stage.camera.fov = lerpf(40.0, 52.0, _lift)
	stage.fly(where, up, _spot(_along, _side, _hero_high))


## 한 바퀴를 돌아 착륙장에 선다.
func _come_home(delta: float) -> void:
	var left := TAU - _along
	_speed = maxf(minf(_speed, left * PlanetMap.radius * 1.7), 2.4)
	_along = minf(_along + _speed * delta / PlanetMap.radius, TAU)
	_side = lerpf(_side, 0.0, 1.0 - exp(-delta * 2.5))
	_slide = 0.0
	_wobble = move_toward(_wobble, 0.0, delta)
	if left * PlanetMap.radius > 0.4:
		return
	stage.land()
	stage.camera.fov = 40.0
	stage.hero.walk_speed = 0.0
	stage.guest.walk_speed = 0.0
	stage.put(stage.hero, -2.6, 0.0, 1.0, 12.0)
	stage.put(stage.guest, 6.4, -1.0, 1.0, 12.0)
	_hoop.global_transform = stage.global_transform * Transform3D(Basis(Vector3.UP, 0.5), Vector3(1.6, 0.0, 1.6))
	_stick.visible = false
	stage.view(Vector3(3.0, 8.0, 27.0), Vector3(1.5, 4.4, 0))
	Sfx.play("arrive")
	var share := float(_got) / _crystals.size()
	finish_play(3 if share >= 0.72 and _falls <= 1 else (2 if share >= 0.42 else 1))


# ───────────────────────── 화면 위 그림 ─────────────────────────

func paint(c: Control) -> void:
	if phase != "play":
		return
	var words := Say.t("얼음 알갱이 %d / %d") % [_got, _crystals.size()]
	var wide := Ui.font("bold").get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x + 48.0
	var area := Rect2((size.x - wide) * 0.5, 34, wide, 56)
	c.draw_style_box(_pip_paper(), area)
	words_at(c, words, area.get_center(), 26)
	if _state != "run":
		return
	# 빠르기 자: 노란 칸 안에서 달리면 굴렁쇠가 꼿꼿하다
	var line := Rect2((size.x - 460.0) * 0.5, size.y - 142.0, 460, 34)
	ruler(c, line, _speed / 34.0, Vector2(SLOW / 34.0, 29.0 / 34.0), Vector2(16.0 / 34.0, RUSH / 34.0))
	if _speed < SLOW + 1.5:
		key_at(c, "Space", _wheel_on_screen(), fmod(time, 0.4) < 0.2)


func auto_play(_delta: float) -> void:
	held.clear()
	if _state != "run":
		return
	if _speed < 20.0:
		tap("act")
	var here := _along + AHEAD / PlanetMap.radius
	var target := _lane(here + 7.0 / PlanetMap.radius)
	for rock: Dictionary in _rocks:
		var gap: float = (float(rock["along"]) - here) * PlanetMap.radius
		if gap > -1.0 and gap < 20.0:
			var clear: float = 0.62 * float(rock["size"]) + 1.8
			if absf(target - float(rock["side"])) < clear:
				target = float(rock["side"]) + (clear if _side >= float(rock["side"]) else -clear)
	var off := target - _side - _slide * 0.16
	if absf(off) > 0.35:
		held["right" if off > 0.0 else "left"] = true
