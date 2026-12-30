extends "res://scenes/games/game_sheet.gd"
## 딱지치기(명왕성). 겨냥을 멈추고 힘을 멈추면 던진다. 딱지는 정말로 명왕성의 중력으로 떠올라 천천히 뒤집힌다.



const NEED := 3
const SIZE := 2.7
const SPOT := Vector3(0, 0.02, 1.6)        ## 바닥에 놓인 딱지 자리
const SWEEP := 4.4                          ## 겨냥이 오가는 폭(m)
const GOLD := 0.055                         ## 힘 바늘이 노란 칸에 들면 가장자리도 넘길 수 있다

var _mine: Node3D
var _theirs: Node3D
var _ring: MeshInstance3D
var _own := 0
var _other := 0
var _state := "aim"                         ## aim → power → fly → hop → wait → (이웃) turn → fly → hop → wait
var _clock := 0.0
var _aim := 0.0
var _power := 0.0
var _center := 0.62                         ## 힘 눈금에서 가장 좋은 곳
var _my_turn := true
var _flips := false
var _height := 0.9
var _from := Vector3.ZERO
var _to := Vector3.ZERO


func info() -> Dictionary:
	return {
		"style": "stage",
		"goal": Say.t("이웃의 딱지를 먼저 세 번 넘겨요."),
		"how": [[["Space"], Say.t("겨냥이 딱지 한가운데 왔을 때 눌러요.")], [["Space"], Say.t("힘 바늘이 노란 칸에 왔을 때 한 번 더 눌러요.")], Say.t("이웃도 내 딱지를 노려요. 번갈아 던져요.")],
		"keys": [[["Space"], Say.t("멈추기")]],
		"why_title": Say.t("딱지가 왜 이렇게 천천히 넘어갈까요?"),
		"why": Say.t("명왕성의 중력은 지구의 16분의 1쯤이에요. 지구에서 몸무게가 30킬로그램인 친구는 명왕성에서 2킬로그램쯤으로 느껴져요. 뛰어오르면 한참 동안 내려오지 않아요."),
		"duo": {
			"goal": Say.t("상대 딱지를 먼저 세 번 넘겨요."),
			"how": [Say.t("번갈아 던져요. 겨냥이 딱지 한가운데 왔을 때 한 번, 힘 바늘이 노란 칸에 왔을 때 또 한 번 눌러요.")],
			"moves": [[["act"], Say.t("멈추기")]],
			"judge": Vector2(0, -5.6),
		},
		"lines": {3: Say.t("철썩! 명왕성에서 소문난 딱지왕이에요."), 2: Say.t("마지막 한 장까지 손에 땀을 쥐었어요!"), 1: Say.t("이번에는 이웃이 이겼어요. 딱지는 돌려줬답니다.")},
	}


func prepare() -> void:
	if stage.crowd.is_empty():
		stage.gather(-11.0, 21.0)
	stage.put(stage.hero, -7.4, -1.6, 1.0, 7.0)
	stage.put(stage.guest, 7.6, -1.6, -1.0, 7.0)
	stage.view(Vector3(0, 15.5, 23.0), Vector3(0, 2.4, -0.6))
	_theirs = _card("blue")
	_mine = _card("red")
	_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.95
	torus.outer_radius = 1.3
	_ring.mesh = torus
	_ring.scale.y = 0.3
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Ui.POSTBOX
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.no_depth_test = true
	paint.render_priority = 5
	_ring.material_override = paint
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.props.add_child(_ring)
	_ring.visible = false
	_own = 0
	_other = 0
	_my_turn = not duo or first == 0
	_lay_out()


func _card(color: String) -> Node3D:
	var holder := Node3D.new()
	var card := Clay.part("ddakji", color)
	card.scale = Vector3.ONE * SIZE
	card.position.y = -0.09 * SIZE          # 두께 한가운데를 축으로 돌게
	holder.add_child(card)
	stage.props.add_child(holder)
	return holder


func begin() -> void:
	_own = 0
	_other = 0
	_my_turn = not duo or first == 0
	_start_turn()


## 딱지를 두 손으로 잡고 가슴 아래에서 한 변씩 내민다. 던질 사람이 오른쪽이면 같은 각도로 틀어 준다.
static func _held_card(mine: bool, clock: float) -> Transform3D:
	var turn := 0.76 if mine else -0.76
	var held := Vector3(-4.85 if mine else 5.05, 2.55 + sin(clock * 3.0) * 0.09, 1.1)
	return Transform3D(Basis.from_euler(Vector3(0.23, turn, 0)), held)


## 손에서 조금 들어 올렸다가 내리친다. 누를 때의 딱지 높이에서 시작해 정해진 자리에 그대로 내려놓는다.
static func _smack(at: Vector3, to: Vector3, t: float, mine: bool) -> Transform3D:
	var arc := 4.0 * t * (1.0 - t)
	var point := at.lerp(to, t * t) + Vector3.UP * 1.05 * arc
	var tilt := 0.23 * (1.0 - t) + 0.49 * arc
	var turn := lerpf(0.76 if mine else -0.76, 0.12, smoothstep(0.0, 1.0, t))
	return Transform3D(Basis.from_euler(Vector3(tilt, turn, 0)), point)


## 노리는 딱지는 가운데에, 던질 딱지는 던지는 사람 앞에.
func _lay_out() -> void:
	var target := _theirs if _my_turn else _mine
	var thrown := _mine if _my_turn else _theirs
	target.transform = Transform3D(Basis.IDENTITY, SPOT + Vector3(0, 0.1 * SIZE, 0))
	thrown.transform = _held_card(_my_turn, 0.0)
	var giver: Node3D = seat_figure(_thrower())
	giver.arm_pose = giver.HOLDING
	seat_figure(1 - _thrower()).arm_pose = []


func _start_turn() -> void:
	_lay_out()
	_clock = 0.0
	_aim = 0.0
	_power = 0.0
	_ring.position = SPOT + Vector3(0, 0.75, 0)
	if _my_turn or duo:
		_state = "aim"
		_ring.visible = true
		_center = rng.randf_range(0.45, 0.8)
	else:
		_state = "turn"
		_ring.visible = false
		say([Say.t("내 차례야. 간다!"), Say.t("잘 봐, 이렇게 던지는 거야."), Say.t("이번엔 꼭 넘긴다!")][rng.randi() % 3], 1.6)


func _sweep_speed() -> float:
	return [1.9, 2.5, 3.2][tier] * (0.65 if easy else 1.0)


func press(name_: String) -> void:
	if name_ == "act" and (_my_turn or duo):
		_halt()


func press_by(who: int, name_: String) -> void:
	if name_ == "act" and who == _thrower():
		_halt()


## 지금 던지는 자리
func _thrower() -> int:
	return 0 if _my_turn else 1


func can_take(who: int, _what: Dictionary) -> bool:
	return who == _thrower() and _state in ["aim", "power"]


func do_deed(_who: int, what: Dictionary) -> void:
	_aim = what["aim"]
	_throw(_aim, what["flips"], what["height"])


## 겨냥을 고정한 뒤에는 실제로 넘어가는 범위만 파랗게 칠한다.
func _power_band() -> float:
	if absf(_aim) < 1.5:
		return 0.13 * (1.4 if easy else 1.0)
	return GOLD if absf(_aim) < 2.4 else 0.0


func _miss_tip() -> String:
	if not is_mine(_thrower()):
		return Say.t("휴, 버텼다!")
	if _power_band() == 0.0:
		return Say.t("가운데를 겨눠요!")
	return Say.t("조금 더 세게 쳐요!") if _power < _center else Say.t("조금 살살 쳐요!")


func _halt() -> void:
	if _state == "aim":
		_state = "power"
		_clock = 0.0
		Sfx.play("tock")
	elif _state == "power":
		Sfx.play("tock")
		var miss := absf(_aim)
		var gap := absf(_power - _center)
		var flips := gap < _power_band()
		deed(_thrower(), {"aim": _aim, "flips": flips, "height": 0.95 if flips else clampf(0.75 - gap - miss * 0.12, 0.12, 0.6)})


func touch(_at: Vector2, kind: String) -> void:
	if kind == "down" and (not duo or is_mine(_thrower())):
		press("act")


func _throw(aim: float, flips: bool, height: float) -> void:
	_state = "fly"
	_clock = 0.0
	_flips = flips
	_height = height
	_ring.visible = false
	var thrown := _mine if _my_turn else _theirs
	_from = thrown.position
	_to = SPOT + Vector3(aim * 0.8 + (0.9 if _my_turn else -0.9), 0.25 * SIZE, 1.70)
	var giver: Node3D = seat_figure(_thrower())
	giver.arm_pose = []
	giver.hop(0.12)


func play(delta: float) -> void:
	_clock += delta
	var thrown := _mine if _my_turn else _theirs
	var target := _theirs if _my_turn else _mine
	match _state:
		"aim":
			_aim = sin(_clock * _sweep_speed()) * SWEEP
			_ring.position = SPOT + Vector3(_aim, 0.75, 0)
			thrown.transform = _held_card(_my_turn, _clock)
		"power":
			_power = 0.5 - 0.5 * cos(_clock * _sweep_speed() * 1.25)
		"turn":
			if _clock > 1.5:
				var chance: float = [0.3, 0.45, 0.58][tier] * (0.6 if easy else 1.0)
				var hit := rng.randf() < chance
				_throw(rng.randf_range(-0.8, 0.8) if hit else rng.randf_range(1.6, 2.6), hit, 0.95 if hit else 0.4)
		"fly":
			var t := clampf(_clock / 0.26, 0.0, 1.0)
			thrown.transform = _smack(_from, _to, t, _my_turn)
			if t >= 1.0:
				_state = "hop"
				_clock = 0.0
				stage.shake(0.35)
				Sfx.play("slam")
				for node: Node3D in stage.crowd:
					node.hop(0.2)
		"hop":
			# 명왕성의 실제 중력으로 떠올랐다 내려온다
			var g := 0.62
			var long := 2.0 * sqrt(2.0 * _height / g)
			var t := clampf(_clock / long, 0.0, 1.0)
			# 두 장이 부딪힌 자리에서 앞뒤로 튕겨 나간다. 잘 뒤집은 딱지의 별을 덮지 않는다.
			var knock := minf(_clock / 0.22, 1.0)
			var apart := knock * (2.0 - knock)
			thrown.position = _to + Vector3(0, 0.65 * 4.0 * knock * (1.0 - knock), 1.45 * apart)
			thrown.position.y -= 0.15 * SIZE * smoothstep(0.58, 1.0, knock)
			target.position.z = SPOT.z - 1.65 * apart
			var spin := clampf((_clock - 0.16) / (long - 0.16), 0.0, 1.0)
			target.rotation.x = PI * smoothstep(0.0, 1.0, spin) if _flips else sin(spin * PI) * (0.5 + _height)
			# 세로로 섰을 때까지도 모서리가 바닥 밑으로 가라앉지 않게 한다.
			var edge := SIZE * (0.78 * absf(target.basis.z.y) + 0.10 * absf(target.basis.y.y))
			target.position.y = SPOT.y + maxf(edge, 0.1 * SIZE + _height * 4.0 * t * (1.0 - t) * 1.9)
			if t >= 1.0:
				_settle()
		"wait":
			if _clock > 1.1:
				if duo and maxi(_own, _other) >= NEED:
					finish_duo(0 if _own >= NEED else 1, absi(_own - _other) <= 1)
				elif _own >= NEED:
					finish_play(3 if _other <= 1 else 2)
				elif _other >= NEED:
					finish_play(1)
				else:
					_my_turn = not _my_turn
					_start_turn()


func _settle() -> void:
	_state = "wait"
	_clock = 0.0
	var at: Vector2 = stage.on_screen(Vector3(0, 6.4, 1.6))
	if _flips:
		Sfx.play("thud")
		if duo:
			_own += 1 if _my_turn else 0
			_other += 0 if _my_turn else 1
			pop(Say.t("넘어갔다!"), at)
			Sfx.play("friend")
			seat_figure(_thrower()).cheer(1.2)
			stage.cheer_crowd()
		elif _my_turn:
			_own += 1
			pop(Say.t("넘어갔다!"), at)
			Sfx.play("friend")
			stage.hero.cheer(1.2)
			stage.cheer_crowd()
		else:
			_other += 1
			pop(Say.t("내 딱지가!"), at, Ui.PAPER)
			stage.guest.cheer(1.2)
	else:
		Sfx.play("miss")
		pop(_miss_tip(), at, Ui.PAPER)


func paint(c: Control) -> void:
	if phase in ["play", "ready", "result"] and _result == null:
		versus(c, _own, _other, NEED)
	if duo and phase == "play" and _state in ["aim", "power"]:
		turn_tag(c, _thrower())
		if is_mine(_thrower()):
			key_at(c, cap(_thrower(), "act"), Vector2(size.x * 0.5, size.y - 86.0))
	if phase == "play" and _state == "power" and (not duo or is_mine(_thrower())):
		var good := _power_band()
		ruler(c, Rect2((size.x - 560.0) * 0.5, size.y - 170.0, 560, 42), _power, Vector2(_center - good, minf(_center + good, 1.0)), Vector2(_center - GOLD, _center + GOLD))


func auto_play(_delta: float) -> void:
	if duo and not is_mine(_thrower()):
		return
	if _state == "aim" and _clock > 0.4 and absf(_aim) < 0.35:
		tap("act")
	elif _state == "power" and _clock > 0.2 and absf(_power - _center) < 0.03:
		tap("act")
