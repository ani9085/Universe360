extends "res://scenes/games/game_sheet.gd"
## 팽이치기(목성). 구름띠를 닮은 판에서 팽이를 몰아 작은 소용돌이를 삼킨다. 띠마다 바람이 반대로 분다.
## 대적점이 작은 소용돌이를 삼키며 버텨 온 것과 같다. 느려지면 채로 쳐 주되, 너무 자주 치면 비틀거린다.

const ARENA := 8.6                        ## 판의 반지름(m)
const BANDS := 5
const WIND := 3.4                         ## 띠를 따라 부는 바람(m/s)
const SECONDS := 45.0
const BASE := 1.55                        ## 팽이의 처음 크기
const FLOOR := 0.42                       ## 판 윗면의 높이
const HUNGRY := 0.62                      ## 이보다 느려지면 채로 칠 때다

class Top:
	var node := Node3D.new()              ## 기울기를 맡는 마디
	var body: Node3D                      ## 제자리에서 도는 팽이
	var at := Vector2.ZERO
	var speed := Vector2.ZERO
	var spin := 1.0
	var wobble := 0.0
	var down := 0.0                       ## 쓰러져 있는 시간
	var eaten := 0
	var rest := 0.0
	var turn := 0.0
	var size := BASE
	var steer := Vector2.ZERO
	var goal := -1

var _mine: Top
var _theirs: Top
var _whip: Node3D
var _whip_left := 0.0
var _storms: Array = []                   ## [{node, at, pace, big, age}]
var _next_storm := 0.0
var _pointer := Vector2.INF
var _think := 0.0
var _warned := false


func info() -> Dictionary:
	return {
		"style": "stage",
		"goal": Say.t("작은 소용돌이를 이웃보다 많이 삼켜요."),
		"how": [[["←", "→", "↑", "↓"], Say.t("팽이를 몰아요. 마우스로 이끌어도 돼요.")], [["Space"], Say.t("팽이가 느려지면 채로 톡 쳐요. 너무 자주 치면 비틀거려요.")], Say.t("줄무늬마다 바람이 반대로 불어요. 바람을 타면 더 빨라요.")],
		"keys": [[["←", "→", "↑", "↓"], Say.t("몰기")], [["Space"], Say.t("채로 치기")]],
		"why_title": Say.t("목성의 붉은 점도 팽이일까요?"),
		"why": Say.t("대적점은 지구보다 큰 소용돌이예요. 사람들이 지켜본 지 삼백 년이 넘었는데 아직도 돌고 있어요. 지나가는 작은 폭풍을 삼키며 힘을 얻는다고 해요. 그런데도 요즘은 조금씩 작아지고 있어요."),
		"lines": {3: Say.t("대적점도 부러워할 팽이예요. 놀이동산이 들썩였어요!"), 2: Say.t("끝까지 막상막하였어요. 구경하던 빙글이들이 손뼉을 쳐요."), 1: Say.t("이번에는 이웃의 팽이가 더 컸어요. 바람 타는 법은 이제 알겠죠?")},
	}


func prepare() -> void:
	if stage.crowd.is_empty():
		stage.gather(-14.5, 24.0)
	stage.put(stage.hero, -7.6, -8.8, -1.0, 6.0)
	stage.put(stage.guest, 7.6, -8.8, 1.0, 6.0)
	stage.view(Vector3(0, 21.5, 20.5), Vector3(0, 0.4, -1.5))
	var disc := MeshInstance3D.new()
	var drum := CylinderMesh.new()
	drum.top_radius = ARENA + 0.35
	drum.bottom_radius = ARENA + 0.6
	drum.height = 0.4
	drum.radial_segments = 96
	disc.mesh = drum
	disc.position.y = FLOOR - 0.2
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://scenes/games/shaders/cloudboard.gdshader")
	paint.set_shader_parameter("reach", ARENA)
	paint.set_shader_parameter("bands", float(BANDS))
	paint.set_shader_parameter("wind", WIND)
	disc.material_override = paint
	stage.props.add_child(disc)
	var rim := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = ARENA + 0.05
	torus.outer_radius = ARENA + 0.75
	torus.rings = 96
	rim.mesh = torus
	rim.position.y = FLOOR
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("#a9764a")
	wood.roughness = 0.8
	rim.material_override = wood
	stage.props.add_child(rim)
	_mine = _make_top("mine", Vector2(-3.4, 2.2))
	_theirs = _make_top("theirs", Vector2(3.4, -2.2))
	_whip = Clay.part("tops", "whip")
	_whip.scale = Vector3.ONE * 2.3
	_whip.visible = false
	stage.props.add_child(_whip)
	_storms = []


func _make_top(part_name: String, at: Vector2) -> Top:
	var top := Top.new()
	top.body = Clay.part("tops", part_name)
	top.node.add_child(top.body)
	top.at = at
	stage.props.add_child(top.node)
	_pose(top, 0.0)
	return top


func begin() -> void:
	_next_storm = 0.0
	_think = 0.0
	_warned = false
	_pointer = Vector2.INF
	for band: int in [0, 1, 3]:
		_blow(band, 0.45)
	say(Say.t("작은 소용돌이가 간식이야. 먼저 삼키는 팽이가 커져!"), 2.8)


# ───────────────────────── 바람과 소용돌이 ─────────────────────────

static func _band(z: float) -> int:
	return clampi(int(floor((z + ARENA) / (2.0 * ARENA) * BANDS)), 0, BANDS - 1)


static func _wind(z: float) -> float:
	return WIND if _band(z) % 2 == 0 else -WIND


## 띠 하나에 소용돌이를 띄운다. ahead 는 이미 흘러온 만큼(0~1).
func _blow(band: int, ahead: float = 0.0) -> void:
	var z := (band + rng.randf_range(0.35, 0.65)) / BANDS * 2.0 * ARENA - ARENA
	var half := sqrt(maxf(ARENA * ARENA - z * z, 1.0))
	var way := signf(_wind(z))
	var big := _storms.size() > 1 and rng.randf() < 0.18
	var node := Clay.part("tops", "storm")
	node.scale = Vector3.ONE * 0.01
	stage.props.add_child(node)
	_storms.append({"node": node, "at": Vector2(-way * half * (1.0 - 2.0 * ahead), z), "pace": rng.randf_range(0.55, 0.95), "big": big, "age": 0.0})


func _move_storms(delta: float) -> void:
	_next_storm -= delta
	if _next_storm <= 0.0 and _storms.size() < 7:
		_next_storm = rng.randf_range(0.55, 1.1)
		_blow(rng.randi_range(0, BANDS - 1))
	for index: int in range(_storms.size() - 1, -1, -1):
		var storm: Dictionary = _storms[index]
		storm["age"] += delta
		var at: Vector2 = storm["at"]
		at.x += _wind(at.y) * float(storm["pace"]) * delta
		storm["at"] = at
		var node: Node3D = storm["node"]
		var full := 1.55 if storm["big"] else 1.05
		var grown := smoothstep(0.0, 0.5, float(storm["age"])) * smoothstep(ARENA + 0.3, ARENA - 0.9, at.length() if signf(at.x) == signf(_wind(at.y)) else 0.0)
		node.position = Vector3(at.x, FLOOR + 0.05, at.y)
		node.rotation.y += delta * 5.0
		node.scale = Vector3.ONE * maxf(full * grown, 0.01)
		if at.length() > ARENA + 0.4 and signf(at.x) == signf(_wind(at.y)):
			node.queue_free()
			_storms.remove_at(index)
			continue
		for top: Top in [_mine, _theirs]:
			if top.down <= 0.0 and top.at.distance_to(at) < 0.62 * top.size + 0.55 * full:
				_swallow(top, storm)
				_storms.remove_at(index)
				break


func _swallow(top: Top, storm: Dictionary) -> void:
	var worth := 2 if storm["big"] else 1
	top.eaten += worth
	top.spin = minf(top.spin + 0.10 * worth, 1.0)
	top.size = BASE * (1.0 + 0.035 * minf(top.eaten, 16))
	var node: Node3D = storm["node"]
	var tween := node.create_tween()
	tween.tween_property(node, "scale", Vector3.ONE * 0.02, 0.16)
	tween.tween_callback(node.queue_free)
	if top == _mine:
		Sfx.note(392.0 * pow(1.0595, [0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24][mini(top.eaten - 1, 10)]), 0.5, 0.45)
		pop("+%d" % worth, stage.on_screen(Vector3(top.at.x, 3.4, top.at.y)), Ui.STAR, 48)
	else:
		Sfx.play("pop")
		pop("+%d" % worth, stage.on_screen(Vector3(top.at.x, 3.4, top.at.y)), Ui.PAPER, 38)


# ───────────────────────── 팽이 ─────────────────────────

func play(delta: float) -> void:
	_move_storms(delta)
	_steer_mine()
	_steer_theirs(delta)
	for top: Top in [_mine, _theirs]:
		_roll(top, delta)
	_bump()
	for top: Top in [_mine, _theirs]:
		_pose(top, delta)
	_swing_whip(delta)
	if _mine.spin < 0.34 and not _warned:
		_warned = true
		say(Say.t("쓰러지겠어. 톡 쳐 줘!"), 1.8)
	if time >= SECONDS:
		_finish()


func _steer_mine() -> void:
	var way := Vector2((1.0 if held.has("right") else 0.0) - (1.0 if held.has("left") else 0.0), (1.0 if held.has("down") else 0.0) - (1.0 if held.has("up") else 0.0))
	if way != Vector2.ZERO:
		_pointer = Vector2.INF
		_mine.steer = way.normalized()
	elif _pointer != Vector2.INF:
		var gap := _pointer - _mine.at
		_mine.steer = gap.normalized() * smoothstep(0.2, 1.6, gap.length())
	else:
		_mine.steer = Vector2.ZERO


## 이웃은 가장 가까운 소용돌이를 쫓는다. 어려움이 오를수록 생각이 빨라진다.
func _steer_theirs(delta: float) -> void:
	_think -= delta
	var skill: float = [0.55, 0.68, 0.80][tier] * (0.75 if easy else 1.0)
	if _think <= 0.0:
		_think = [0.75, 0.5, 0.32][tier]
		var least := INF
		_theirs.goal = -1
		for index: int in range(_storms.size()):
			var at: Vector2 = _storms[index]["at"]
			var cost := _theirs.at.distance_to(at + Vector2(_wind(at.y) * 0.6, 0)) - (1.5 if _storms[index]["big"] else 0.0)
			if at.length() < ARENA - 0.6 and cost < least:
				least = cost
				_theirs.goal = index
	var target := Vector2.ZERO
	if _theirs.goal >= 0 and _theirs.goal < _storms.size():
		var storm: Vector2 = _storms[_theirs.goal]["at"]
		target = storm + Vector2(_wind(storm.y) * 0.35, 0)
	var gap := target - _theirs.at
	_theirs.steer = gap.normalized() * minf(gap.length() * 0.6, 1.0) * skill
	if _theirs.spin < [0.34, 0.42, 0.5][tier] and _theirs.rest <= 0.0 and _theirs.down <= 0.0:
		_theirs.spin = minf(_theirs.spin + 0.45, 1.0)
		_theirs.rest = 0.9
		stage.guest.hop(0.12)


func _roll(top: Top, delta: float) -> void:
	top.rest = maxf(top.rest - delta, 0.0)
	top.wobble = maxf(top.wobble - delta, 0.0)
	if top.down > 0.0:
		top.down -= delta
		top.speed = top.speed.move_toward(Vector2(_wind(top.at.y) * 0.4, 0), delta * 16.0)
		if top.down <= 0.0:
			top.spin = 0.8
			Sfx.play("hop")
	else:
		var grip := clampf(top.spin * 1.5, 0.3, 1.0) * (0.25 if top.wobble > 0.0 else 1.0)
		top.speed += (top.steer * 26.0 * grip + (Vector2(_wind(top.at.y), 0) - top.speed) * 1.9) * delta
		top.spin -= delta * (0.075 if easy else [0.095, 0.11, 0.125][tier])
		if top.spin <= 0.0:
			top.spin = 0.0
			top.down = 1.5
			if top == _mine:
				Sfx.play("miss")
				pop(Say.t("데굴…"), stage.on_screen(Vector3(top.at.x, 3.4, top.at.y)), Ui.PAPER)
				_warned = false
	top.at += top.speed * delta
	var room := ARENA - 0.62 * top.size
	if top.at.length() > room:
		var out := top.at.normalized()
		top.at = out * room
		var hit := top.speed.dot(out)
		if hit > 0.0:
			top.speed -= out * hit * 1.7
			if hit > 3.0:
				Sfx.play("tock")


func _bump() -> void:
	var gap := _theirs.at - _mine.at
	var near := 0.62 * (_mine.size + _theirs.size)
	if gap.length() >= near or gap.length() < 0.001:
		return
	var way := gap.normalized()
	var closing := (_mine.speed - _theirs.speed).dot(way)
	var push := near - gap.length()
	_mine.at -= way * push * 0.5
	_theirs.at += way * push * 0.5
	if closing <= 0.0:
		return
	# 크고 빨리 도는 팽이가 덜 밀린다
	var weight_a := pow(_mine.size, 2.0) * (0.4 + _mine.spin)
	var weight_b := pow(_theirs.size, 2.0) * (0.4 + _theirs.spin)
	var kick := closing * 1.8 + 6.0
	_mine.speed -= way * kick * weight_b / (weight_a + weight_b)
	_theirs.speed += way * kick * weight_a / (weight_a + weight_b)
	_mine.spin = maxf(_mine.spin - 0.05, 0.02)
	_theirs.spin = maxf(_theirs.spin - 0.05, 0.02)
	stage.shake(0.12)
	Sfx.play("slam")


func _pose(top: Top, delta: float) -> void:
	top.turn += delta * lerpf(4.0, 26.0, top.spin)
	var lean := lerpf(0.55, 0.05, smoothstep(0.0, 0.7, top.spin)) + (0.42 if top.wobble > 0.0 else 0.0)
	var way := top.turn * 0.22
	if top.down > 0.0:
		lean = lerpf(1.32, 0.3, smoothstep(0.5, 0.0, top.down))
		way = 0.8
	top.node.position = Vector3(top.at.x, FLOOR + 0.02 + sin(minf(lean, 1.4)) * 0.18 * top.size, top.at.y)
	top.node.scale = Vector3.ONE * top.size
	top.node.basis = Basis(Vector3(cos(way), 0, sin(way)), lean).scaled(Vector3.ONE * top.size)
	top.body.rotation.y = -top.turn


# ───────────────────────── 채 ─────────────────────────

func press(name_: String) -> void:
	if name_ != "act" or _mine.down > 0.0 or _mine.rest > 0.0:
		return
	_mine.rest = 0.35
	_whip_left = 0.3
	_warned = false
	var at: Vector2 = stage.on_screen(Vector3(_mine.at.x, 3.6, _mine.at.y))
	if _mine.spin < HUNGRY:
		_mine.spin = minf(_mine.spin + 0.5, 1.0)
		Sfx.play("tock")
		pop(Say.t("착!"), at, Ui.STAR, 44)
	elif _mine.spin < 0.84 or easy:
		_mine.spin = minf(_mine.spin + 0.14, 1.0)
		Sfx.play("tock")
	else:
		_mine.wobble = 0.9
		_mine.spin -= 0.06
		Sfx.play("miss")
		pop(Say.t("비틀!"), at, Ui.PAPER, 44)


func _swing_whip(delta: float) -> void:
	_whip_left = maxf(_whip_left - delta, 0.0)
	_whip.visible = _whip_left > 0.0
	if _whip.visible:
		var t := 1.0 - _whip_left / 0.3
		_whip.position = Vector3(_mine.at.x - 2.7, FLOOR + 1.3, _mine.at.y + 1.7)
		_whip.rotation = Vector3(lerpf(0.9, -0.75, smoothstep(0.0, 0.6, t)), -0.95, 0)


func touch(at: Vector2, kind: String) -> void:
	if kind == "down":
		press("act")
	var from: Vector3 = stage.to_local(stage.camera.project_ray_origin(at))
	var way: Vector3 = stage.global_basis.inverse() * stage.camera.project_ray_normal(at)
	if way.y < -0.01:
		var hit := from + way * ((FLOOR - from.y) / way.y)
		_pointer = Vector2(hit.x, hit.z).limit_length(ARENA)


func _finish() -> void:
	var lead := _mine.eaten - _theirs.eaten
	finish_play(3 if lead >= 3 else (2 if lead >= 0 else 1))


# ───────────────────────── 화면 위 그림 ─────────────────────────

func paint(c: Control) -> void:
	if phase not in ["play", "ready", "result"] or _result != null or _mine == null:
		return
	_score_line(c)
	if phase != "play" or _mine.down > 0.0:
		return
	# 팽이 둘레의 기운 고리: 짧아지면 칠 때가 된 것이다
	var at: Vector2 = stage.on_screen(Vector3(_mine.at.x, FLOOR + 0.5 * _mine.size, _mine.at.y))
	var hungry := _mine.spin < HUNGRY
	var reach := 62.0 + 9.0 * _mine.size
	c.draw_arc(at, reach, 0, TAU, 72, Color(Ui.PAPER, 0.9), 13.0, true)
	c.draw_arc(at, reach, -PI * 0.5, -PI * 0.5 + TAU * _mine.spin, 72, Ui.STAR if hungry else Ui.AIRBLUE, 7.0, true)
	if hungry:
		key_at(c, "Space", at + Vector2(0, reach + 28.0), fmod(time, 0.5) < 0.25)


func _score_line(c: Control) -> void:
	var font := Ui.font("bold")
	var name_b := str(person.get("name", Say.t("이웃")))
	var wide_a := font.get_string_size(Say.t("나"), HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.BODY).x
	var wide_b := font.get_string_size(name_b, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.BODY).x
	var wide := wide_a + wide_b + 270.0
	var area := Rect2((c.size.x - wide) * 0.5, 30, wide, 64)
	c.draw_style_box(_pip_paper(), area)
	var y := area.get_center().y
	c.draw_string(font, Vector2(area.position.x + 24.0, y + 8.0), Say.t("나"), HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.BODY, Ui.INK)
	words_at(c, str(_mine.eaten), Vector2(area.position.x + wide_a + 66.0, y), 36)
	words_at(c, str(_theirs.eaten), Vector2(area.end.x - wide_b - 66.0, y), 36)
	c.draw_string(font, Vector2(area.end.x - wide_b - 24.0, y + 8.0), name_b, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.BODY, Ui.INK)
	# 가운데 시계: 남은 시간만큼 채워진 원
	var middle := Vector2(area.position.x + wide_a + 24.0 + (wide - wide_a - wide_b - 48.0) * 0.5, y)
	var left := clampf(1.0 - time / SECONDS, 0.0, 1.0)
	c.draw_circle(middle, 20.0, Ui.PAPER_SHADE, true, -1.0, true)
	if left > 0.001:
		var slice := PackedVector2Array([middle])
		var steps := maxi(int(48 * left), 2)
		for step: int in range(steps + 1):
			slice.append(middle + Vector2.from_angle(-PI * 0.5 - TAU * left * step / steps) * 20.0)
		c.draw_colored_polygon(slice, Ui.INK)
	c.draw_arc(middle, 20.0, 0, TAU, 48, Ui.INK, 2.0, true)


func auto_play(_delta: float) -> void:
	if _mine.spin < 0.5:
		press("act")
	var least := INF
	_pointer = Vector2.ZERO
	for storm: Dictionary in _storms:
		var at: Vector2 = storm["at"]
		if at.length() < ARENA - 0.4 and _mine.at.distance_to(at) < least:
			least = _mine.at.distance_to(at)
			_pointer = at + Vector2(_wind(at.y) * 0.3, 0)
