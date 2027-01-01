extends "res://scenes/games/game_sheet.gd"
## 날개 달고 날기(타이탄). 나무 날개를 달고 작은 행성을 한 바퀴 돌며 종이 고리를 지난다. 날개콩 친구가 앞에서 길을 보여 준다.
## 타이탄은 중력이 지구의 14%, 공기는 지구보다 짙다. 그래서 천천히 가라앉고 조금만 퍼덕여도 떠오른다.
## 날개 학교의 첫 수업이다. 처음 세 고리에서 떠오르기, 내려오기, 옆으로 가기를 하나씩 익힌다. 배운 솜씨로 치르는 시험이 뗏목 착륙(wingrun)이다.

const PlanetMap := preload("res://scenes/surface/planet_projection.gd")
const SeeThrough := preload("res://scenes/surface/see_through.gd")
const SPEED := 23.0                       ## 앞으로 나는 빠르기(m/s)
const RISE := 7.6
const SINK := -4.0
const SLIDE := 11.0
const LOW := 5.0                          ## 땅에서 이만큼은 떠 있다
const HIGH := 38.0

var _heading := Vector3.FORWARD           ## 착륙장에서 날아 나가는 쪽(전역)
var _right := Vector3.RIGHT
var _hoops: Array = []                    ## [{node, along, side, high, state}] state 0 앞, 1 지남, -1 놓침
var _radius := 6.0
var _along := 0.0                         ## 큰 원을 따라 난 각도(라디안)
var _side := 0.0
var _high := 4.0
var _climb := 0.0
var _slide := 0.0
var _eye_side := 0.0
var _eye_high := 10.0
var _wings: Array = []
var _beat := 0.0
var _lift := 0.0                          ## 0 서 있음 → 1 엎드려 날기
var _taught := 0                          ## 친구가 말해 준 가르침의 수
var _guide_high := 8.0                    ## 앞서 나는 이웃의 높이(산을 넘느라 고친 값)
var _passed := 0
var _state := "fly"                       ## fly → land
var _down := 0.0


func info() -> Dictionary:
	return {
		"style": "stage",
		"goal": Say.t("떠오르고, 내려오고, 옆으로 가는 법을 익히며 한 바퀴 돌아요."),
		"how": [[["Space"], Say.t("누르고 있으면 날개를 퍼덕여 떠올라요.")], Say.t("손을 떼면 바람을 타고 천천히 내려와요."), [["←", "→"], Say.t("왼쪽 오른쪽으로 움직여요.")], Say.t("앞에서 나는 친구를 따라가면 고리가 나와요.")],
		"keys": [[["Space"], Say.t("떠오르기")], [["←", "→"], Say.t("움직이기")]],
		"why_title": Say.t("정말 날개만 달고 날 수 있을까요?"),
		"why": Say.t("타이탄은 토성의 가장 큰 달이에요. 지구보다 짙은 공기가 받쳐 주는데 몸무게는 7분의 1밖에 안 돼요. 그래서 팔에 날개를 달면 사람도 날 수 있다고 과학자들이 계산했어요. 아직 해 본 사람은 없어요."),
		"lines": {3: Say.t("첫 수업을 완벽하게 마쳤어요! 이제 어려운 비행도 할 수 있어요."), 2: Say.t("바람이 친구가 됐어요. 타이탄이 한눈에 보였죠?"), 1: Say.t("무사히 돌아왔어요. 바람 타는 법은 천천히 익숙해져요.")},
	}


func prepare() -> void:
	stage.land()
	_heading = stage.pick_lap()
	_right = _heading.cross(Vector3.UP)
	_along = 0.0
	_side = 0.0
	_high = 4.0
	_climb = 0.0
	_slide = 0.0
	_lift = 0.0
	_guide_high = 8.0
	_passed = 0
	_taught = 0
	_state = "fly"
	_down = 0.0
	stage.hero.flying = 0.0
	stage.guest.flying = 0.0
	stage.put(stage.hero, 0.0, 0.0, -2.0, 12.0)
	stage.put(stage.guest, 6.0, -1.5, 2.0, 12.0)
	stage.view(Vector3(2.0, 8.0, 28.0), Vector3(1.5, 5.0, 0))
	if _wings.is_empty():
		for sign_: float in [1.0, -1.0]:
			var hinge := Node3D.new()
			var wing := Clay.part("wings", "wing")
			wing.scale = Vector3(sign_ * 1.05, 1.05, 1.05)
			hinge.add_child(wing)
			stage.hero.wear(hinge, Vector3(0.16 * sign_, 0.92, 0.40))
			_wings.append(hinge)
	_place_hoops()
	_flap(0.0)


func _place_hoops() -> void:
	_hoops = []
	_radius = [6.8, 5.8, 5.0][tier] * (1.25 if easy else 1.0)
	var count: int = [8, 11, 14][tier]
	var reach: float = [6.0, 9.0, 12.0][tier]
	var side := 0.0
	var high := 14.0
	for number: int in range(count):
		var step := rng.randf_range(0.45, 1.0) * reach * (1.0 if rng.randf() < 0.5 else -1.0)
		side = side + step if absf(side + step) < 17.0 else side - step
		var up := rng.randf_range(-6.0, 7.0)
		high = high + up if high + up > 11.5 and high + up < 25.0 else high - up
		if tier == 0 and number < 3:
			# 배우는 고리 셋: 높이 떠오르기, 가만히 내려오기, 옆으로 가기
			side = [0.0, 0.0, 9.0][number]
			high = [23.0, 12.0, 15.0][number]
		var hoop := _make_hoop()
		stage.props.add_child(hoop)
		SeeThrough.ready_twin(stage.props, hoop.mesh, hoop.material_override)
		var along := TAU * (number + 1.25) / (count + 1.75)
		high = minf(maxf(high, _ground(along, side) + _radius + 3.0), HIGH - 3.0)
		hoop.global_transform = Transform3D(_frame(along, side).scaled(Vector3.ONE * _radius), _spot(along, side, high))
		_hoops.append({"node": hoop, "along": along, "side": side, "high": high, "state": 0})


## 항공우편 줄무늬를 두른 종이 고리(반지름 1)
static func _make_hoop() -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var around := 72
	var ring := 8
	# 색이 갈리는 곳에서 꼭짓점을 나눠 갖지 않아야 줄무늬의 경계가 번지지 않는다
	for a: int in range(around):
		var stripe := a % 6
		var color := Ui.STAMP_PAPER if stripe in [2, 5] else (Ui.POSTBOX if stripe < 2 else Ui.AIRBLUE)
		for end: int in range(2):
			var turn := TAU * (a + end) / around
			var out := Vector3(cos(turn), sin(turn), 0)
			for b: int in range(ring + 1):
				var twist := TAU * b / ring
				var normal := out * cos(twist) + Vector3(0, 0, sin(twist))
				tool.set_color(Color(color, 1.0))
				tool.set_normal(normal)
				tool.add_vertex(out + normal * 0.075)
		for b: int in range(ring):
			var from := a * 2 * (ring + 1) + b
			for corner: int in [from, from + ring + 1, from + 1, from + 1, from + ring + 1, from + ring + 2]:
				tool.add_index(corner)
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	node.material_override = Clay.material("clay")
	node.set_instance_shader_parameter("warm_glow", 0.32)
	return node


func _out(along: float, side: float) -> Vector3:
	var up := Vector3.UP * cos(along) + _heading * sin(along)
	return up * cos(side / PlanetMap.radius) + _right * sin(side / PlanetMap.radius)


func _ground(along: float, side: float) -> float:
	var flat := PlanetMap.from_sphere(_out(along, side))
	return stage.world.height_at(flat.x, flat.y)


## 바로 앞 12 m 까지에서 가장 높은 땅. 산이 있으면 부딪히기 전에 미리 떠오른다.
func _over(along: float, side: float) -> float:
	var most := -INF
	for ahead: float in [0.0, 6.0, 12.0]:
		most = maxf(most, _ground(minf(along + ahead / PlanetMap.radius, TAU), side))
	return most


func _ahead_at(along: float) -> Vector3:
	return _heading * cos(along) - Vector3.UP * sin(along)


func _spot(along: float, side: float, high: float) -> Vector3:
	return _out(along, side) * (PlanetMap.radius + high)


## 앞(-Z)이 날아가는 쪽, 위(Y)가 하늘
func _frame(along: float, side: float) -> Basis:
	return PlanetMap.basis_for(_out(along, side), _ahead_at(along))


func play(delta: float) -> void:
	if _state == "land":
		_come_down(delta)
		return
	_lift = move_toward(_lift, 1.0, delta / 1.1)
	var slow := 0.82 if easy else 1.0
	var pull := (1.0 if held.has("right") else 0.0) - (1.0 if held.has("left") else 0.0)
	var up: bool = held.has("act") or held.has("up") or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if time < 1.7:
		up = true                       # 처음에는 저절로 떠오른다
	_climb = lerpf(_climb, RISE if up else (SINK * (1.6 if held.has("down") else 1.0)), 1.0 - exp(-delta * 2.6))
	_slide = lerpf(_slide, pull * SLIDE, 1.0 - exp(-delta * 4.0))
	var before := _along
	_along += SPEED * slow * delta / PlanetMap.radius * lerpf(0.35, 1.0, _lift)
	_side = clampf(_side + _slide * delta, -24.0, 24.0)
	_high += _climb * delta
	var ground := _ground(_along, _side)
	if _high < ground + LOW:
		_high = ground + LOW
		_climb = 5.0
		Sfx.play("hop")
	if _high > HIGH:
		_high = HIGH
		_climb = minf(_climb, 0.0)
	_beat += delta * (13.0 if up else 3.2)
	_fly_guide()
	_teach()
	_check_hoops(before)
	_pose()
	_aim(delta)
	if _along > TAU - 0.13:
		_state = "land"
		_down = 0.0


## 첫 비행에서는 앞서 나는 친구가 고리마다 한 가지씩 일러 준다.
func _teach() -> void:
	if tier > 0 or _taught >= 3 or time < 1.0:
		return
	if _taught > 0 and _hoops[_taught - 1]["state"] == 0:
		return
	say([Say.t("첫 고리는 높아. 꾹 눌러서 날개를 퍼덕여!"), Say.t("이번에는 손을 놓아 봐. 바람이 받쳐 줄 거야."), Say.t("옆으로도 가 보자. 나를 따라와!")][_taught], 3.4)
	if _taught == 0:
		show_key("act")
	_taught += 1


## 친구는 다음 고리를 향해 30 m 앞을 난다.
func _fly_guide() -> void:
	var along := minf(_along + 34.0 / PlanetMap.radius, TAU - 0.02)
	var last := {"along": 0.0, "side": 0.0, "high": 8.0}
	var next := {"along": TAU, "side": 0.0, "high": 8.0}
	for hoop: Dictionary in _hoops:
		if hoop["along"] <= along:
			last = hoop
		else:
			next = hoop
			break
	var t := smoothstep(0.0, 1.0, clampf((along - last["along"]) / maxf(next["along"] - last["along"], 0.001), 0.0, 1.0))
	var side := lerpf(last["side"], next["side"], t)
	var high := lerpf(last["high"], next["high"], t) + sin(time * 2.4) * 0.5
	_guide_high = maxf(lerpf(_guide_high, maxf(high, _over(along, side) + 7.0), 0.12), _ground(along, side) + LOW)
	high = _guide_high
	stage.guest.flying = _lift
	var tilt := Basis.from_euler(Vector3(-1.15 * _lift, 0, 0))
	stage.guest.global_transform = Transform3D((_frame(along, side) * tilt).scaled(Vector3.ONE * 3.5), _spot(along, side, high) - _frame(along, side) * tilt * Vector3(0, 3.5, 0))


func _check_hoops(before: float) -> void:
	for hoop: Dictionary in _hoops:
		if hoop["state"] != 0 or not (before < hoop["along"] and _along >= hoop["along"]):
			continue
		var gap := Vector2(_side - hoop["side"], _high - hoop["high"]).length()
		var node: MeshInstance3D = hoop["node"]
		if gap < _radius - 0.4:
			hoop["state"] = 1
			_passed += 1
			Sfx.note(392.0 * pow(1.0595, [0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24, 26, 28, 31][mini(_passed - 1, 13)]), 0.6, 0.5)
			pop(Say.t("좋아요!") if _passed % 3 != 0 else Say.t("바람을 탔어요!"), stage.camera.unproject_position(_spot(_along, _side, _high)) + Vector2(0, -150), Ui.STAR, 48)
			if not Settings.value("calm"):
				var tween := node.create_tween()
				tween.tween_property(node, "scale", node.scale * 1.35, 0.35).set_ease(Tween.EASE_OUT)
				tween.parallel().tween_method(func(amount: float) -> void: SeeThrough.paint(node, amount), 0.0, 1.0, 0.35)
		else:
			hoop["state"] = -1
			pop(_missed_by(_side - float(hoop["side"]), _high - float(hoop["high"])), stage.camera.unproject_position(_spot(_along, _side, _high)) + Vector2(0, -150), Ui.PAPER, 42)
			node.set_instance_shader_parameter("warm_glow", 0.0)
			node.set_instance_shader_parameter("tint", Color(0.62, 0.6, 0.58))


## 고리의 가운데에서 비켜난 만큼 [오른쪽 +, 위 +] 을 보고, 더 많이 비켜난 쪽 하나만 일러 준다. 다음 고리에서 바로 고칠 수 있게 짧게 적는다
static func _missed_by(aside: float, above: float) -> String:
	if absf(above) >= absf(aside):
		return Say.t("조금 더 위로!") if above < 0.0 else Say.t("조금 더 아래로!")
	return Say.t("조금 더 오른쪽으로!") if aside < 0.0 else Say.t("조금 더 왼쪽으로!")


## 엎드린 자세와 날갯짓
func _pose() -> void:
	var bank := -_slide / SLIDE * 0.42
	var pitch := lerpf(0.0, -1.18 + clampf(_climb * 0.035, -0.14, 0.26), smoothstep(0.0, 1.0, _lift))
	var turn := _frame(_along, _side) * Basis.from_euler(Vector3(0, bank * -0.25, bank)) * Basis.from_euler(Vector3(pitch, 0, 0))
	stage.hero.flying = _lift
	stage.hero.global_transform = Transform3D(turn.scaled(Vector3.ONE * 3.5), _spot(_along, _side, _high) - turn * Vector3(0, 3.6, 0))
	_flap(_lift)


func _flap(spread: float) -> void:
	for number: int in range(_wings.size()):
		var sign_ := 1.0 if number == 0 else -1.0
		# 인형의 등(+Z) 쪽이 날 때는 위가 된다. 머리-발 축(Y)을 중심으로 접었다 편다.
		var fold := lerpf(0.95, 0.10 + sin(_beat) * 0.42, spread)
		(_wings[number] as Node3D).rotation = Vector3(0, -sign_ * fold, 0)


## 카메라는 조금 뒤, 조금 위에서 부드럽게 따라간다.
func _aim(delta: float) -> void:
	var follow_ := 1.0 - exp(-delta * 3.4)
	_eye_side = lerpf(_eye_side, _side * 0.86, follow_)
	_eye_high = lerpf(_eye_high, _high, follow_)
	var eye := _spot(_along - 0.128, _eye_side, _eye_high + 6.4)
	var aim := _spot(_along + 0.13, lerpf(_eye_side, _side, 0.4), _eye_high + 0.4)
	var up := _out(_along - 0.05, _eye_side)
	var where := Transform3D(Basis.looking_at((aim - eye).normalized(), up), eye)
	if _lift < 1.0:
		var home: Transform3D = stage.global_transform * Transform3D(Basis.looking_at((Vector3(1.5, 5.0, 0) - Vector3(2.0, 8.0, 28.0)).normalized(), Vector3.UP), Vector3(2.0, 8.0, 28.0))
		where = home.interpolate_with(where, smoothstep(0.0, 1.0, _lift))
	stage.camera.fov = lerpf(40.0, 58.0, _lift)
	stage.fly(where, up, _spot(_along, _side, _high))


## 한 바퀴를 돌아 착륙장에 내려앉는다.
func _come_down(delta: float) -> void:
	_down += delta
	_along = minf(_along + SPEED * delta / PlanetMap.radius * 0.8, TAU)
	var pull := 1.0 - exp(-delta * 3.0)
	_side = lerpf(_side, 0.0, pull)
	_slide = lerpf(_slide, 0.0, pull)
	_high = maxf(lerpf(_high, maxf(4.0, _over(_along, _side) + LOW * _lift), pull), _ground(_along, _side) + maxf(LOW * _lift, 3.6))
	_climb = 0.0
	_lift = move_toward(_lift, 0.0, delta / 1.5)
	_beat += delta * 11.0
	_pose()
	_aim(delta)
	if _along >= TAU - 0.001 and _lift <= 0.0:
		stage.land()
		stage.hero.flying = 0.0
		stage.guest.flying = 0.0
		stage.camera.fov = 40.0
		stage.put(stage.hero, 0.0, 0.0, -2.0, 12.0)
		stage.put(stage.guest, 6.0, -1.5, 2.0, 12.0)
		stage.view(Vector3(2.0, 8.0, 28.0), Vector3(1.5, 5.0, 0))
		_flap(0.0)
		Sfx.play("arrive")
		var share := float(_passed) / _hoops.size()
		finish_play(3 if share >= 0.8 else (2 if share >= 0.5 else 1))


func paint(c: Control) -> void:
	if phase != "play":
		return
	# 지난 고리 수
	var words := Say.t("고리 %d / %d") % [_passed, _hoops.size()]
	var font := Ui.font("bold")
	var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x + 48.0
	var area := Rect2((size.x - wide) * 0.5, 34, wide, 56)
	c.draw_style_box(_pip_paper(), area)
	words_at(c, words, area.get_center(), 26)
	# 다음 고리가 화면 밖에 있으면 가장자리에서 가리킨다
	for hoop: Dictionary in _hoops:
		if hoop["state"] != 0:
			continue
		var spot := _spot(hoop["along"], hoop["side"], hoop["high"])
		var at: Vector2 = stage.camera.unproject_position(spot)
		if stage.camera.is_position_behind(spot):
			break
		var frame := Rect2(Vector2(90, 130), size - Vector2(180, 260))
		if not frame.has_point(at):
			var edge := at.clamp(frame.position, frame.end)
			var way := (at - edge).normalized()
			c.draw_colored_polygon(PackedVector2Array([edge + way * 26.0, edge + way.orthogonal() * 20.0 - way * 14.0, edge - way.orthogonal() * 20.0 - way * 14.0]), Ui.STAR)
		break


func auto_play(_delta: float) -> void:
	held.clear()
	if _state != "fly":
		return
	for hoop: Dictionary in _hoops:
		if hoop["state"] != 0:
			continue
		if _high + _climb * 0.35 < hoop["high"]:
			held["act"] = true
		var gap: float = hoop["side"] - _side - _slide * 0.25
		if absf(gap) > 0.8:
			held["right" if gap > 0.0 else "left"] = true
		return
