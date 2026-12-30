extends "res://scenes/games/lap_sheet.gd"
## 세 걸음 멀리뛰기(달). 달려와 구름선에서 뛰고, 내려앉을 때마다 다시 굴러 세 걸음에 가장 멀리 간다.
## 떠 있는 시간은 달의 진짜 중력(1.62 m/s²)에서 나온다. 규칙은 src/content/moonjump.gd

const Jump := preload("res://src/content/moonjump.gd")
const Records := preload("res://src/ui/records.gd")
const MOON := "sol.earth.moon"            ## 순위표에는 진짜 달에서 혼자, 느긋하게 하기 없이 뛴 것만 적는다
const FAR := 46                           ## 줄을 그어 두는 데까지(m, 진짜 크기)
const LANE := 6.5
const ECHO_AT := 0.9                      ## 내려앉고 이만큼 뒤에 지구의 첫걸음을 찍는다
const ECHO_STEP := 0.32                   ## 지구의 한 걸음에 걸리는 시간

var jump: RefCounted
var _line := 0.0                          ## 구름선의 자리(착륙장에서 길을 따라, m)
var _turn := 0
var _tries := 3
var _done: Array = [0, 0]
var _best: Array = [0.0, 0.0]
var _broke := false
var _goal := 16.0
var _clock := 0.0
var _ahead := 0.0                         ## 달려올 때는 카메라가 구름선 쪽을 더 내다본다
var _flags: Array = []
var _prints: Node3D
var _eye_s := 0.0
var _eye_high := 0.0
var _floor_from := 0.0
var _floor_to := 0.0
var _stride := 0.0
var _echo: Array = []                     ## 방금 뛴 길을 지구였을 때의 길과 나란히 보여 주는 그림 [달의 걸음들, 지구의 걸음들]
var _echo_age := 0.0
var _far_back := 0.0                      ## 두 길이 한눈에 들어오게 카메라가 물러선 만큼
var _raise := 0.0                         ## 솟은 땅 너머를 보려고 카메라를 더 든 높이. 물러선 자리에 언덕이 있는 달에서는 언덕 속에서 보고 있었다
var _globe: Node3D


func info() -> Dictionary:
	return {
		"style": "stage",
		"finish_faces": true,
		"goal": Say.t("세 걸음을 이어 뛰어 이웃의 깃발보다 멀리 가요."),
		"how": [[["Space"], Say.t("달려가다 빨간 구름선에 닿을 때 눌러요.")], [["Space"], Say.t("내려앉을 때마다, 노란 고리가 딱 겹치는 순간 또 눌러요.")], Say.t("다 뛰면, 지구에서 똑같이 뛰었을 때 내려앉았을 자리도 파랗게 보여 줘요.")],
		"keys": [[["Space"], Say.t("구르기")]],
		"why_title": Say.t("달에서는 왜 이렇게 오래 떠 있을까요?"),
		"why": Say.t("달의 중력은 지구의 6분의 1이에요. 똑같은 힘으로 굴러도 여섯 배 오래 떠 있어서 여섯 배쯤 멀리 가요. 달에 간 우주인들도 한 발씩 밀며 둥실 떠가는 걸음을 좋아했대요."),
		"duo": {
			"goal": Say.t("번갈아 두 번씩 뛰어서 더 멀리 가요."),
			"how": [Say.t("구름선에 닿을 때 한 번, 내려앉으며 고리가 겹칠 때 두 번 더 눌러요. 딱 맞출수록 높고 멀리 떠요.")],
			"moves": [[["act"], Say.t("구르기")]],
		},
		"lines": {3: Say.t("이웃의 깃발을 넘었어요!"), 2: Say.t("깃발이 바로 코앞이었어요. 둥실 떠가는 기분, 좋았죠?"), 1: Say.t("첫 발자국을 남겼어요. 내려앉는 순간에 맞춰 구르면 훨씬 멀리 가요.")},
	}


func prepare() -> void:
	var real: Variant = _main.session.catalog.get_body(ground).get("surface_gravity_ms2")
	jump = Jump.new().setup(tier, easy, float(real) if real != null else 1.624)
	var long := (Jump.RUN + FAR) * Jump.SHOW
	var found: Array = stage.pick_run(long, 15.0, 28.0, 28.0 + 30.0 * Jump.SHOW * 0.55)          # 물러서서 견줄 때의 카메라 자리까지(_aim)
	_take_way(found[0])
	_line = float(found[1]) + Jump.RUN * Jump.SHOW
	# 뛰는 길과, 옆에서 따라가는 카메라의 길을 비운다
	for lane: Array in [[0.0, 15.0], [28.0, 12.0]]:
		for number: int in range(6):
			stage.world.clear_band(PlanetMap.from_sphere(_out(found[1] + long * number / 6.0, lane[0])), PlanetMap.from_sphere(_out(found[1] + long * (number + 1) / 6.0, lane[0])), lane[1])
	if stage.crowd.is_empty():
		stage.gather()
	_turn = 0
	_done = [0, 0]
	_best = [0.0, 0.0]
	_goal = Jump.mark(tier, easy)
	_flags = []
	_echo = []
	_far_back = 0.0
	_raise = 0.0
	_build()
	_stand(stage.hero, _line - 9.0, 1.0, PI * 0.5 + 2.7)
	_stand(stage.guest, _line - 2.0, -4.0, PI * 0.5 + 2.4)
	for number: int in range(stage.crowd.size()):
		_stand(stage.crowd[number], _line + 44.0 + number * 24.0, -LANE - 8.0 - (number % 2) * 3.0, -PI * 0.5)
	var focus := _spot(_line - 4.0, 0.0, 0.0)
	_look(_spot(_line - 26.0, 19.0, _ground(_line, 0.0) + 10.0), _spot(_line + 6.0, -2.0, _ground(_line, 0.0) + 4.0), focus, 44.0)


func begin() -> void:
	_broke = false
	_tries = 2 if duo else 3
	_turn = first if duo else 0
	_goal = Jump.mark(tier, easy)
	_done = [0, 0]
	_best = [0.0, 0.0]
	jump.setup(tier, easy, jump.gravity)
	if not duo:
		_flag(1, _goal)
		say(Say.t("내 기록은 저 파란 깃발이야. 넘어 볼래?"), 3.0)
	_start_turn()
	_eye_s = jump.s * Jump.SHOW + _line


# ───────────────────────── 차리기 ─────────────────────────

func _build() -> void:
	# 구름선: 빨강과 하양 칸
	for number: int in range(7):
		var side := (number - 3) * 2.0
		var tile := _box(Vector3(2.0, 0.5, 1.5), Ui.POSTBOX if number % 2 == 0 else Ui.STAMP_PAPER, 0.3)
		stage.props.add_child(tile)
		tile.global_transform = Transform3D(_frame(_line + 0.75, side), _spot(_line + 0.75, side, _ground(_line + 0.75, side) + 0.02))
	# 5 m 마다 줄, 10 m 마다 말뚝
	for meters: int in range(5, FAR + 1, 5):
		var s := _line + meters * Jump.SHOW
		var bold := meters % 10 == 0
		for number: int in range(9):
			var side := (number - 4) * 1.5
			var dash := _box(Vector3(1.5 if bold else 0.8, 0.4, 0.55 if bold else 0.3), Ui.STAMP_PAPER if bold else Ui.PAPER_EDGE, 0.25)
			stage.props.add_child(dash)
			dash.global_transform = Transform3D(_frame(s, side), _spot(s, side, _ground(s, side) - 0.02))
		if bold:
			var post := _rod(0.22, 3.0, Ui.STAMP_PAPER, 0.2)
			stage.props.add_child(post)
			post.global_transform = Transform3D(_frame(s, -LANE - 1.4), _spot(s, -LANE - 1.4, _ground(s, -LANE - 1.4) + 1.3))
	_prints = Node3D.new()
	stage.props.add_child(_prints)
	_globe = _make_globe()
	_globe.visible = false
	stage.props.add_child(_globe)


## 지구였다면 내려앉았을 자리에 꽂는 작은 지구본
func _make_globe() -> Node3D:
	var root := Node3D.new()
	var pole := _rod(0.13, 3.2, Ui.STAMP_PAPER, 0.2)
	pole.position.y = 1.5
	root.add_child(pole)
	var sea := SphereMesh.new()
	sea.radius = 1.25
	sea.height = 2.5
	var ball := _clay(sea, Color("#4b8fd0"), 0.35)
	ball.position.y = 4.1
	root.add_child(ball)
	for land: Array in [[Vector3(0.5, 0.45, 0.95), 0.62], [Vector3(-0.75, -0.15, 0.8), 0.52], [Vector3(0.35, -0.7, 0.8), 0.40], [Vector3(-0.9, 0.55, -0.4), 0.6], [Vector3(0.9, 0.0, -0.75), 0.55]]:
		var patch := SphereMesh.new()
		patch.radius = 0.72 * float(land[1]) / 0.62
		patch.height = patch.radius * 2.0
		var made := _clay(patch, Color("#6fb36a"), 0.3)
		made.position = Vector3(0, 4.1, 0) + (land[0] as Vector3).normalized() * 0.82
		root.add_child(made)
	root.add_child(_flat_ring(Color("#4b8fd0"), 0.16))
	return root


## 기록을 알리는 깃발. 있으면 옮긴다.
func _flag(who: int, meters: float) -> void:
	while _flags.size() < 2:
		_flags.append(null)
	if _flags[who] == null:
		var root := Node3D.new()
		var pole := _rod(0.16, 9.0, Ui.STAMP_PAPER, 0.2)
		pole.position.y = 4.4
		root.add_child(pole)
		var cloth := _clay(PrismMesh.new(), Seats.INKS[who], 0.35)
		(cloth.mesh as PrismMesh).size = Vector3(2.8, 4.4, 0.25)
		cloth.rotation.z = -PI * 0.5
		cloth.position = Vector3(2.3, 7.4, 0)
		root.add_child(cloth)
		stage.props.add_child(root)
		_flags[who] = root
	var s := _line + meters * Jump.SHOW
	var side := -LANE + 0.6 - who * 0.9
	(_flags[who] as Node3D).global_transform = Transform3D(_frame(s, side) * Basis(Vector3.UP, PI * 0.5), _spot(s, side, _ground(s, side)))


## 바람이 없는 달에서는 발자국이 지워지지 않는다. 판이 끝날 때까지 모두 남긴다.
func _print_foot(meters: float) -> void:
	for sign_: float in [-1.0, 1.0]:
		var s := _line + meters * Jump.SHOW + sign_ * 0.5
		var side := sign_ * 0.75
		var ball := SphereMesh.new()
		ball.radius = 0.62
		ball.height = 1.24
		ball.radial_segments = 14
		ball.rings = 6
		var step_ := _clay(ball, Color(str(stage.world.look["ground"][3])).darkened(0.18), 0.0)
		step_.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_prints.add_child(step_)
		step_.global_transform = Transform3D(_frame(s, side) * Basis.from_scale(Vector3(0.75, 0.10, 1.35)), _spot(s, side, _ground(s, side) + 0.03))


## 튀어 오른 먼지. 공기가 없어 뿌옇게 퍼지지 않고 알갱이마다 포물선을 그린다.
func _dust(meters: float, many: int) -> void:
	if Settings.value("calm"):
		return
	var puff := CPUParticles3D.new()
	var grain := SphereMesh.new()
	grain.radius = 0.2
	grain.height = 0.4
	grain.radial_segments = 6
	grain.rings = 3
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(str(stage.world.look["ground"][2]))
	grain.material = paint
	puff.mesh = grain
	puff.amount = many
	puff.lifetime = 2.6
	puff.one_shot = true
	puff.explosiveness = 1.0
	puff.spread = 62.0
	puff.direction = Vector3(0, 1, -0.35)
	puff.initial_velocity_min = 3.0
	puff.initial_velocity_max = 7.5
	puff.scale_amount_min = 0.5
	puff.scale_amount_max = 1.5
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var s := _line + meters * Jump.SHOW
	stage.props.add_child(puff)
	puff.global_transform = Transform3D(_frame(s), _spot(s, 0.0, _ground(s, 0.0) + 0.2))
	puff.gravity = -_out(s) * jump.gravity * Jump.SHOW
	puff.emitting = true
	puff.finished.connect(puff.queue_free)


# ───────────────────────── 놀이 ─────────────────────────

func _start_turn() -> void:
	jump.ready()
	_echo = []
	_globe.visible = false
	_clock = 0.0
	if duo:
		var other: Node3D = seat_figure(1 - _turn)
		other.walk_speed = 0.0
		_stand(other, _line - 5.0, -LANE - 5.0, -PI * 0.6)
		if _done[0] + _done[1] == 0:
			_stand(seat_figure(_turn), _line - Jump.RUN * Jump.SHOW, 0.0, 0.0)
	else:
		_stand(stage.guest, _line + 14.0, -LANE - 6.5, -PI * 0.6)
	_pose()


func press(name_: String) -> void:
	if name_ == "act":
		_kick(0)


func press_by(who: int, name_: String) -> void:
	if name_ == "act":
		_kick(who)


func touch(_at: Vector2, kind: String) -> void:
	if kind == "down" and (not duo or is_mine(_turn)):
		_kick(_turn)


func _kick(who: int) -> void:
	if who != _turn or not is_mine(who):
		return
	if jump.state == "done":
		if not duo and _echo_age > 1.6:
			jump.left = 99.0                # 견주어 보는 그림을 다 봤으면 눌러서 넘긴다
		return
	var gap: float = jump.due_in()
	var before: bool = jump.pressed_early()
	var state: String = jump.state
	var q: float = jump.press()
	if q >= 0.0 or (jump.pressed_early() and not before):
		_praise(gap, q if q >= 0.0 else Jump.quality(gap, tier, easy))
	if q >= 0.0 and state in ["run", "crouch"]:
		deed(who, {"hop": q, "at": minf(jump.s, 0.0) if state == "run" else jump.s})


func _praise(gap: float, q: float) -> void:
	var at: Vector2 = stage.head_of(seat_figure(_turn)) - Vector2(0, 60)
	if q >= 0.98:
		pop(Say.t("딱 맞았어요!"), at)
		Sfx.note(523.3 * pow(1.0595, [0, 4, 7][mini(jump.hop, 2)]), 0.6, 0.5)
	elif q >= 0.45:
		pop(Say.t("좋아요!"), at, Ui.PAPER, 44)
	else:
		pop(Say.t("조금 일렀어요") if gap > 0.0 else Say.t("조금 늦었어요"), at, Ui.PAPER, 40)


func can_take(who: int, what: Dictionary) -> bool:
	return who == _turn and (jump.state == "crouch" or (jump.state == "run" and jump.s >= float(what["at"]) - 0.4))


func do_deed(_who: int, what: Dictionary) -> void:
	jump.launch(clampf(float(what["hop"]), 0.0, 1.0), float(what["at"]))
	var one: Dictionary = jump.hops[-1]
	_floor_from = _ground(_line + float(one["from"]) * Jump.SHOW, 0.0)
	_floor_to = _ground(_line + float(one["to"]) * Jump.SHOW, 0.0)
	_print_foot(one["from"])
	_dust(one["from"], 14)
	Sfx.play("hop", 0.9, [1.0, 1.12, 1.26][jump.hop - 1])


func play(delta: float) -> void:
	_clock += delta
	if jump.state == "set" and _clock > (0.9 if _done[0] + _done[1] == 0 else 0.5):
		jump.run()
	for told: Array in jump.step(delta, is_mine(_turn)):
		match told[0]:
			"due":
				deed(_turn, {"hop": told[1], "at": minf(jump.s, 0.0) if jump.state == "run" else jump.s})
			"land":
				_print_foot(jump.s)
				_dust(jump.s, 26 if jump.state == "slide" else 12)
				Sfx.play("land", 0.9)
				if jump.state == "slide":
					stage.shake(0.3)
					_measure()
	_echo_age += delta
	if jump.state == "done" and jump.left > (3.2 if duo else 4.8):
		_next()
		if phase != "play":
			return
	_pose()
	_aim(delta)


## 세 번째로 내려앉았다. 기록을 잰다.
func _measure() -> void:
	var far: float = jump.length()
	var who := _turn
	_done[who] += 1
	var better: bool = far > _best[who]
	if better:
		_best[who] = far
		_flag(who, far)
	pop(Records.metres(roundi(far * 100.0)), stage.head_of(seat_figure(who)) - Vector2(0, 90), Ui.STAR if better else Ui.PAPER, 76)
	_echo = [jump.hops.duplicate(true), jump.earth_hops()]
	_echo_age = 0.0
	Sfx.play("star" if better else "good")
	seat_figure(who).cheer(1.5)
	if duo:
		seat_figure(1 - who).cheer(1.0)
	else:
		# 이웃의 말풍선은 "지구였다면" 글자가 나올 자리에 뜬다. 그 글자가 나오기 전에 들어간다
		var talk: float = ECHO_AT + ECHO_STEP * (_echo[1] as Array).size() - 0.05
		if far >= _goal:
			say([Say.t("와, 내 깃발을 넘었어!"), Say.t("이렇게 멀리 뛴 건 처음 봐!")][rng.randi() % 2], talk)
			stage.guest.cheer(1.6)
		elif _done[0] < _tries:
			say([Say.t("고리가 겹칠 때 굴러 봐."), Say.t("조금만 더! 둥실, 둥실, 둥실!")][rng.randi() % 2], talk)
	stage.cheer_crowd()


static func meters_of(far: float) -> String:
	return Say.metres("%.1f" % far)


func _next() -> void:
	if _done[0] >= _tries and (not duo or _done[1] >= _tries):
		if duo:
			var gap: float = _best[0] - _best[1]
			finish_duo(-1 if absf(gap) < 0.05 else (0 if gap > 0.0 else 1), absf(gap) <= maxf(_best[0], _best[1]) * 0.12)
		else:
			_broke = _counts() and Records.keep("jump", roundi(_best[0] * 100.0))
			finish_play(Jump.stars(_best[0], _goal))
		return
	if duo:
		_turn = 1 - _turn
	_start_turn()


func _counts() -> bool:
	return ground == MOON and not duo and not easy and not auto


## 둘이 뛰면 승부만으로는 얼마나 아까웠는지 알기 어렵다. 별 옆에 두 사람의 가장 먼 거리를 남긴다.
func _duo_result(body: VBoxContainer) -> void:
	super._duo_result(body)
	var left := seat_name(0) + "  " + Records.metres(roundi(_best[0] * 100.0))
	var right := seat_name(1) + "  " + Records.metres(roundi(_best[1] * 100.0))
	body.add_child(Ui.para(left + "   ·   " + right, 600.0, Ui.BODY))


func result_tip() -> String:
	var centimetres := roundi(_best[0] * 100.0)
	var words := Say.t("이번 판에 가장 멀리 뛴 거리는 구름선부터 %s예요.") % Records.metres(centimetres)
	if _broke:
		return words + " " + Say.t("새 기록이에요!")
	if _counts() and Records.best("jump") > centimetres:
		return words + " " + (Say.t("내 기록은 %s예요.") % Records.metres(Records.best("jump")))
	return words


# ───────────────────────── 그리기 ─────────────────────────

func _pose() -> void:
	var node: Node3D = seat_figure(_turn)
	var s: float = _line + jump.s * Jump.SHOW
	var base := _ground(s, 0.0)
	node.walk_speed = 0.0
	node.flying = 0.0
	node.leaping = 0.0
	node.stride_foot = jump.hop % 2
	var turn := _frame(s)
	var squash := 1.0
	match jump.state:
		"run":
			node.walk_speed = lerpf(0.5, 1.6, jump.v / Jump.TOP)
			turn = turn * Basis(Vector3.RIGHT, -0.16 * jump.v / Jump.TOP)
			_stride += get_process_delta_time() * 3.0 * jump.v / Jump.TOP
			if _stride >= 1.0:
				_stride = 0.0
				Sfx.pace(hero_id if _turn == 0 else friend_id, "sand", 0.5)
		"air":
			var t: float = clampf(jump.left / jump.air, 0.0, 1.0)
			base = lerpf(_floor_from, _floor_to, t)
			node.leaping = sin(t * PI)
			turn = turn * Basis(Vector3.RIGHT, lerpf(-0.30, 0.26, t))
			squash = 1.0 + 0.10 * sin(t * PI) - 0.16 * smoothstep(0.93, 1.0, t)
		"crouch":
			squash = 0.82
		"slide":
			squash = lerpf(0.78, 1.0, clampf(jump.left / 0.6, 0.0, 1.0))
		"done":
			turn = turn * Basis(Vector3.UP, -1.2)          # 카메라 쪽을 돌아본다
	var size_ := 3.5
	node.global_transform = Transform3D(turn * Basis.from_scale(Vector3(size_ / sqrt(squash), size_ * squash, size_ / sqrt(squash))), _spot(s, 0.0, base + jump.y * Jump.SHOW))


## 다음에 구를 자리에 고리 둘. 바깥 고리가 줄어들어 노란 고리와 겹치는 순간이 구를 때다.
## 비탈에 눕히면 찌그러져 읽을 수 없어서, 화면 위에 동그랗게 그린다.
func _draw_rings(c: Control) -> void:
	var due: float = jump.due_in()
	if jump.state not in ["run", "air", "crouch"] or due > 1.3 or due < -Jump.HOLD:
		return
	var at: float = 0.0 if jump.state == "run" else float(jump.hops[-1]["to"])
	var s := _line + at * Jump.SHOW
	var spot := _spot(s, 0.0, _ground(s, 0.0) + 1.2)
	if stage.camera.is_position_behind(spot):
		return
	var middle: Vector2 = stage.camera.unproject_position(spot)
	var hot: bool = Jump.quality(due, tier, easy) >= 0.98
	var wide := 58.0
	c.draw_circle(middle, wide, Color(Ui.STAR, 0.55 if hot else 0.16), true, -1.0, true)
	for ring: Array in [[wide, Ui.STAR, 9.0], [wide * (1.0 + maxf(due, 0.0) * 2.4), Ui.STAR if hot else Ui.PAPER, 7.0]]:
		c.draw_arc(middle, ring[0], 0, TAU, 72, Ui.INK, float(ring[2]) + 6.0, true)
		c.draw_arc(middle, ring[0], 0, TAU, 72, ring[1], ring[2], true)
	if is_mine(_turn) and due < 0.7:
		key_at(c, cap(_turn, "act") if duo else "Space", middle + Vector2(0, wide + 46.0), hot)


func _aim(delta: float) -> void:
	var s: float = _line + jump.s * Jump.SHOW
	var pull := 1.0 - exp(-delta * (6.0 if jump.state != "set" else 2.6))
	_eye_s = lerpf(_eye_s, s, pull)
	_eye_high = lerpf(_eye_high, jump.y * Jump.SHOW, 1.0 - exp(-delta * 4.0))
	_ahead = move_toward(_ahead, 1.0 if jump.state in ["set", "run"] else 0.0, delta * 1.6)
	var floor_ := _ground(_eye_s, 0.0)
	var eye := _spot(_eye_s - 15.0 + 6.0 * _ahead, 31.0, maxf(floor_ + 11.0 + 3.0 * _ahead + _eye_high * 0.35, _ground(_eye_s - 15.0 + 6.0 * _ahead, 31.0) + 6.0))
	var aim := _spot(_eye_s + 8.0 + 6.0 * _ahead, 0.0, floor_ + 4.6 - 1.6 * _ahead + _eye_high * 0.55)
	# 다 뛰고 나면 구름선부터 내려앉은 자리까지 한눈에 들어오게 물러선다
	_far_back = move_toward(_far_back, 1.0 if jump.state == "done" and not _echo.is_empty() else 0.0, delta * (0.9 if jump.state == "done" else 1.8))
	var part := smoothstep(0.0, 1.0, _far_back)
	var focus := _spot(_eye_s, 0.0, floor_)
	var marks: Array = [_spot(s, 0.0, _ground(s, 0.0) + 3.0 + jump.y * Jump.SHOW)]
	if part > 0.0:
		for at: float in [_line, lerpf(_line, s, 0.35), lerpf(_line, s, 0.7)]:
			marks.append(_spot(at, 0.0, _ground(at, 0.0) + 2.0).lerp(marks[0], 1.0 - part))
		var span: float = maxf(float(_best[_turn]) if _echo.is_empty() else jump.length(), 14.0) * Jump.SHOW
		var middle := _line + span * 0.5
		# 둘이 할 때는 출발선 뒤에서 기다리는 친구가 둥근 땅에 가리지 않게 더 높은 데서 본다
		eye = eye.lerp(_spot(middle, 28.0 + span * 0.55, _ground(middle, 0.0) + (24.0 if duo else 14.0) + span * (0.30 if duo else 0.17)), part)
		aim = aim.lerp(_spot(middle, -4.0, _ground(middle, 0.0) - span * 0.03), part)
		focus = focus.lerp(_spot(middle, 0.0, _ground(middle, 0.0)), part)
	var need := _over_hills(eye, marks)
	_raise = need if need > _raise else lerpf(_raise, need, 1.0 - exp(-delta * 1.6))
	_look(eye + eye.normalized() * _raise, aim, focus, 46.0)


func paint(c: Control) -> void:
	if phase not in ["play", "ready", "result"] or _result != null:
		return
	if _far_back < 0.3:                 # 두 길을 견주는 동안에는 말뚝의 거리 글을 치운다
		_draw_marks(c)
	_draw_board(c)
	if phase != "play":
		return
	_draw_echo(c)
	if duo and jump.state in ["set", "run"]:
		turn_tag(c, _turn)
	_draw_rings(c)


## 방금 뛴 길(노랑)과 지구였다면의 길(파랑)을 나란히 그린다. 지구의 걸음은 하나씩 콩, 콩, 콩 찍힌다.
func _draw_echo(c: Control) -> void:
	if _echo.is_empty():
		return
	for one: Dictionary in _echo[0]:
		_draw_arc_of(c, one["from"], one["to"], jump.high_of(one), Ui.STAR, 0.0, 1.0)
	var steps: Array = _echo[1]
	var on := (_echo_age - ECHO_AT) / ECHO_STEP
	for number: int in range(steps.size()):
		var grown := clampf(on - number, 0.0, 1.0)
		if grown > 0.0:
			_draw_arc_of(c, steps[number]["from"], steps[number]["to"], steps[number]["high"], Color("#7cc4ff"), 0.9, grown)
	var landed: float = steps[-1]["to"]
	if on >= steps.size():
		if not _globe.visible:
			_globe.visible = true
			Sfx.play("pop", 0.8)
			var s := _line + landed * Jump.SHOW          # 일찍 굴렀으면 구름선 앞일 수도 있다. 파란 점선이 끝나는 곳에 세운다
			_globe.global_transform = Transform3D(_frame(s, 2.4).scaled(Vector3.ONE * 1.7), _spot(s, 2.4, _ground(s, 2.4) + 0.05))
		_draw_end(c, landed, 2.4, 13.0, Say.t("지구였다면 %s 날았어요") % meters_of(jump.on_earth()), Color("#7cc4ff"))
	if _far_back > 0.5:
		_draw_end(c, jump.hops[-1]["to"], 0.0, 9.6, Say.t("여기서는 %s 날았어요") % meters_of(jump.flown()), Ui.STAR)


func _draw_end(c: Control, meters: float, side: float, high: float, words: String, color: Color) -> void:
	var s := _line + meters * Jump.SHOW
	var spot := _spot(s, side, _ground(s, side) + high)
	if stage.camera.is_position_behind(spot):
		return
	var at: Vector2 = stage.camera.unproject_position(spot)
	words_at(c, words, at.clamp(Vector2(170, 210), size - Vector2(170, 90)), 34, color, "title", Ui.INK, 14)


## 한 걸음의 포물선. 점선으로 grown 만큼만 그린다.
func _draw_arc_of(c: Control, from: float, to: float, high: float, color: Color, side: float, grown: float) -> void:
	var low := _ground(_line + from * Jump.SHOW, side)
	var end := _ground(_line + to * Jump.SHOW, side)
	var parts := clampi(roundi((to - from) * 1.6), 5, 22) * 2 - 1
	var last := Vector2.INF
	for number: int in range(parts + 1):
		var t := float(number) / parts
		if t > grown:
			return
		var spot := _spot(_line + lerpf(from, to, t) * Jump.SHOW, side, lerpf(low, end, t) + high * 4.0 * t * (1.0 - t) * Jump.SHOW + 0.5)
		if stage.camera.is_position_behind(spot):
			last = Vector2.INF
			continue
		var at: Vector2 = stage.camera.unproject_position(spot)
		if number % 2 == 1 and last != Vector2.INF:
			c.draw_line(last, at, Ui.INK, 13.0, true)
			c.draw_line(last, at, color, 7.0, true)
		last = at


## 말뚝에 적힌 거리
func _draw_marks(c: Control) -> void:
	for meters: int in range(10, FAR + 1, 10):
		var s := _line + meters * Jump.SHOW
		var spot := _spot(s, -LANE - 1.4, _ground(s, -LANE - 1.4) + 4.0)
		if stage.camera.is_position_behind(spot):
			continue
		var at: Vector2 = stage.camera.unproject_position(spot)
		if at.x > 40.0 and at.x < size.x - 40.0 and at.y > 180.0 and at.y < size.y - 60.0:
			words_at(c, Say.metres("%d" % meters), at, 26, Ui.PAPER, "bold", Ui.INK, 10)


## 위 가운데: 두 사람의 가장 먼 기록과 남은 차례
func _draw_board(c: Control) -> void:
	var half := 236.0
	var area := Rect2(c.size.x * 0.5 - half, 26, half * 2.0, 84)
	c.draw_style_box(_pip_paper(), area)
	seat_edges(c, area)
	c.draw_line(Vector2(c.size.x * 0.5, area.position.y + 14), Vector2(c.size.x * 0.5, area.end.y - 14), Ui.PAPER_EDGE, 2.0)
	for who: int in range(2):
		var middle := c.size.x * 0.5 + (who - 0.5) * half
		words_at(c, seat_name(who), Vector2(middle - 58.0, area.position.y + 30.0), Ui.BODY, Ui.INK, "bold", Ui.CLEAR, 0, 104.0)
		var far: float = _best[who] if duo or who == 0 else _goal
		var mark := Records.metres(roundi(far * 100.0)) if far > 0.0 else Say.metres("–")
		words_at(c, mark, Vector2(middle + 52.0, area.position.y + 32.0), 32, Ui.INK, "bold", Ui.CLEAR, 0, 120.0)
		# 날아간 길이와 다르다. 기록은 구름선에서 재고, 일찍 구른 만큼은 치지 않는다
		words_at(c, Say.t("구름선부터"), Vector2(middle + 52.0, area.position.y + 63.0), Ui.SMALL, Ui.INK_SOFT, "body", Ui.CLEAR, 0, 124.0)
		if duo or who == 0:
			for slot: int in range(_tries):
				var at := Vector2(middle - 58.0 + (slot - (_tries - 1) * 0.5) * 24.0, area.position.y + 60.0)
				if slot < _done[who]:
					c.draw_circle(at, 7.0, Seats.INKS[who], true, -1.0, true)
				else:
					c.draw_arc(at, 7.0, 0, TAU, 28, Ui.INK_SOFT, 2.0, true)
		else:
			var at := Vector2(middle - 58.0, area.position.y + 60.0)
			c.draw_colored_polygon(PackedVector2Array([at + Vector2(-10, -8), at + Vector2(12, 0), at + Vector2(-10, 8)]), Seats.INKS[1])


func auto_play(_delta: float) -> void:
	if not is_mine(_turn):
		return
	if jump.state in ["run", "air", "crouch"] and jump.due_in() < 0.035 and not jump.pressed_early():
		show_key("act", _turn)
		_kick(_turn)
