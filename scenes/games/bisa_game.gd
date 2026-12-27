extends "res://scenes/games/yard_sheet.gd"
## 비석치기. 처음에는 돌을 던지고, 다음부터는 발등·무릎·배·어깨·머리에 차례로 얹고 가서 떨어뜨려 비석을 쓰러뜨린다.

const LINE := -8.8                        ## 금을 그은 자리
const LANE := 1.4
const TABLET := 2.3
const REACH := 3.0                       ## 알맞은 자리에 섰을 때 비석까지(무대 치수)
const TOSS := 0.12                        ## 떨어뜨릴 때 톡 튀어 오르는 높이(m)
const STONE := 2.7
const SWEEP := 2.5
const NAMES := ["던지기", "발등", "무릎", "배", "어깨", "머리"]
const WAYS := ["오가는 고리가 비석에 왔을 때 던져요.", "발등에 얹고 살금살금 가요. 도둑발이라고 해요.", "무릎 위에 얹고 깡충깡충 가요.",
		"배를 쑥 내밀고 그 위에 얹어요.", "어깨에 얹고 점잖게 가요. 훈장님 걸음이에요.", "머리에 이고 가요. 떡장수 걸음이에요."]
## 몸에 얹는 자리(인형의 치수로). 머리가 커서 어깨는 카메라 쪽 바깥에 얹어야 돌이 보인다. [오른쪽, 위, 앞, 몸을 뒤로 젖히기, 든 다리]
const REST := [[0, 0, 0, 0, 0], [0.24, 0.30, 0.44, 0.0, 0.34], [0.24, 0.62, 0.48, 0.0, 0.85], [0.0, 0.86, 0.60, 0.42, 0.0], [0.80, 1.13, 0.02, 0.0, 0.0], [0.0, 2.10, 0.0, 0.0, 0.0]]

var walk: RefCounted
var _tablet: Node3D
var _stone: Node3D
var _ring: MeshInstance3D
var _state := "tell"                      ## tell → go → fly → done
var _clock := 0.0
var _marks_: Array = []
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _air := 1.0
var _hit := false
var _toppled := 0.0
var _toss := 0.0                          ## 떨어뜨린 돌이 처음 튀어 오르는 빠르기(m/s)
var _pace := 1.0
var _retreat := 0.0                          ## 돌을 떨어뜨리고 물러서는 거리
var _mouse := NAN
var _auto := 0.0
var _gust_in := 0.0


func info() -> Dictionary:
	feel_gravity()
	return {
		"style": "stage",
		"goal": Say.t("여섯 번 가운데 다섯 번 비석을 쓰러뜨려요."),
		"how": [[["Space"], Say.t("던질 때와, 비석 앞에서 돌을 떨어뜨릴 때 눌러요.")], [["←", "→"], Say.t("몸에 얹은 돌이 기울면 반대쪽을 살짝 눌러 바로 세워요.")], Say.t("한 번 던진 다음에는 발등, 무릎, 배, 어깨, 머리 차례로 얹고 가요.")],
		"keys": [[["←", "→"], Say.t("바로 세우기")], [["Space"], Say.t("던지기, 떨어뜨리기")]],
		"why_title": Say.t("기우뚱하는 돌을 어떻게 세울까요?"),
		"why": Say.t("꼿꼿이 선 것은 조금만 기울어도 그쪽으로 점점 더 기울어요. 늦기 전에 살짝, 자주 바로잡아야 해요. 로켓도 대부분 불꽃을 내뿜는 방향을 틀어 몸을 바로잡아요.") + here_words(),
		"lines": {3: Say.t("와르르! 마을에서 제일가는 비석치기 선수예요."), 2: Say.t("돌이 몸에 착 붙어 다녔어요. 하나만 더 쓰러뜨리면 돼요!"), 1: Say.t("돌은 천천히 걸을 때 더 잘 붙어 있어요. 기울기 시작할 때 바로 눌러 봐요.")},
	}


func prepare() -> void:
	feel_gravity()
	if stage.crowd.is_empty():
		stage.gather(-11.0, 21.0)
	walk = Yard.Bisa.new().setup(tier, easy, g)
	_tablet = Node3D.new()
	var shape := Clay.part("bisa", "stand")
	shape.scale = Vector3.ONE * TABLET
	shape.rotation.y = PI * 0.5 + 0.5      # 별이 새겨진 쪽이 던지는 이와 카메라 사이를 본다
	_tablet.add_child(shape)
	stage.props.add_child(_tablet)
	_stone = Node3D.new()
	var mine := Clay.part("bisa", "mine")
	mine.scale = Vector3.ONE * STONE
	_stone.add_child(mine)
	stage.props.add_child(_stone)
	for x: float in [LINE + 1.2, _goal_x() + 1.6]:
		# 땅에 그은 금
		var dash := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.24, 0.05, 6.4)
		dash.mesh = mesh
		dash.material_override = Clay.material("clay")
		dash.set_instance_shader_parameter("tint", Ui.AIRBLUE)
		dash.set_instance_shader_parameter("warm_glow", 0.2)
		dash.position = Vector3(x, 0.02, LANE)
		stage.props.add_child(dash)
	_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 1.05
	torus.outer_radius = 1.4
	_ring.mesh = torus
	_ring.scale.y = 0.3
	var paint_ := StandardMaterial3D.new()
	paint_.albedo_color = Ui.POSTBOX
	paint_.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring.material_override = paint_
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.props.add_child(_ring)
	stage.put(stage.guest, 4.6, -5.2, 0.0, 5.0)
	stage.view(Vector3(-0.4, 8.4, 25.5), Vector3(-0.4, 3.7, 0))
	_start(0)
	_pose(0.0)


func _goal_x() -> float:
	return LINE + REACH + Yard.Bisa.FAR * SHOW


func begin() -> void:
	walk.setup(tier, easy, g)
	_marks_ = []
	_start(0)


func _start(number: int) -> void:
	walk.start(number, 0.0 if number == 0 else rng.randf_range(0.10, 0.2) * (-1.0 if rng.randf() < 0.5 else 1.0))
	_state = "tell"
	_clock = 0.0
	_toppled = 0.0
	_retreat = 0.0
	_hit = false
	_auto = 0.0
	_mouse = NAN
	_gust_in = 0.8


func press(name_: String) -> void:
	if name_ in ["left", "right"]:
		_mouse = NAN
	if name_ == "act" and _state == "go":
		_let_go()


func touch(at: Vector2, kind: String) -> void:
	if kind == "move":
		_mouse = at.x
	elif kind == "down" and _state == "go":
		_mouse = at.x
		_let_go()


func _push() -> float:
	if auto or demo:
		return _auto
	var way := (1.0 if held.has("right") else 0.0) - (1.0 if held.has("left") else 0.0)
	if way == 0.0 and not is_nan(_mouse):
		var gap: float = _mouse - stage.on_screen(_stone.position).x
		way = clampf(gap / 160.0, -1.0, 1.0) if absf(gap) > 26.0 else 0.0
	return way


## 던지거나 떨어뜨린다.
func _let_go() -> void:
	_hit = walk.let_go()
	var throw_: bool = walk.at == 0
	_from = _stone.position
	_to = Vector3(_goal_x() - 0.9, 0.0, LANE)
	if throw_:
		if not _hit:
			_to.x = _goal_x() + clampf(walk.swing(), -1.0, 1.0) * SWEEP
	else:
		var clear := 3.7 if _glass() else 2.9      # 유리 투구는 머리보다 크다
		if not _hit:
			_to.x = _hero_x() + clear if walk.to_go() > 0.0 else _to.x - 0.6
		# 돌이 앞으로 튀어 나가는 동안 살짝 물러서야 몸에 걸리지 않는다
		_retreat = maxf(_hero_x() - (_to.x - clear), 0.0)
	stage.hero.hop(0.1)
	_fly(throw_)


func _fly(throw_: bool) -> void:
	_state = "fly"
	_clock = 0.0
	# 던진 돌은 알맞은 시간 동안 떠 있도록 힘을 조절하고, 떨어뜨린 돌은 톡 튀었다가 그 높이에서 진짜 중력으로 떨어진다
	_pace = 1.0
	if throw_:
		_air = clampf(Yard.air_time(1.1, g), 0.7, 1.3)
	else:
		_toss = sqrt(2.0 * g * TOSS)
		var long := (_toss + sqrt(_toss * _toss + 2.0 * g * maxf(_from.y / SHOW, 0.0))) / g
		_pace = Yard.pace(long, 0.4, 1.3)
		_air = long / _pace
	Sfx.play("whoosh" if throw_ else "tock", 0.6)


func play(delta: float) -> void:
	_clock += delta
	match _state:
		"tell":
			if _clock > (1.9 if walk.at < 2 else 1.5):
				_state = "go"
				_clock = 0.0
				Sfx.play("go", 0.6)
		"go":
			_gust_in -= delta
			if _gust_in <= 0.0:
				_gust_in = rng.randf_range(0.5, 1.1)
				walk.gust = rng.randf_range(-1.0, 1.0) * [0.5, 0.9, 1.3][tier] * (0.5 if easy else 1.0)
			match walk.step(delta, _push()):
				"fall":
					# 돌이 몸에서 미끄러졌다
					_hit = false
					_from = _stone.position
					_to = Vector3(_from.x + (1.8 if walk.lean > 0.0 else (0.5 if walk.at < 4 else -1.8)), 0.0, LANE + 3.9)
					_fly(false)
					pop(Say.t("앗, 미끄러졌어요!"), _over(), Ui.PAPER, 40)
				"past":
					_hit = false
					_from = _stone.position
					_to = Vector3(_from.x + 0.3, 0.0, LANE + 3.9)
					_fly(false)
					pop(Say.t("지나쳤어요!"), _over(), Ui.PAPER, 40)
		"fly":
			if _clock >= _air:
				_land()
		"done":
			if _hit:
				_toppled = move_toward(_toppled, 1.0, delta / clampf(0.42 * sqrt(Yard.EARTH / g), 0.3, 1.1))
			if _clock > (1.5 if _hit else 1.2) and (_toppled >= 1.0 or not _hit):
				if walk.at + 1 >= Yard.Bisa.PARTS.size():
					stage.hero.kicking = 0.0
					finish_play(Yard.Bisa.stars(_down()))
					return
				_start(walk.at + 1)
	_pose(delta)


func _down() -> int:
	return _marks_.count(2)


func _over() -> Vector2:
	return stage.head_of(stage.hero) + Vector2(0, -50)


func _land() -> void:
	_state = "done"
	_clock = 0.0
	_marks_.append(2 if _hit else -1)
	if _hit:
		Sfx.play("slam", 0.8)
		Sfx.play("good", 0.6)
		stage.shake(0.2)
		pop(Say.t("쓰러졌다!"), stage.on_screen(_tablet.position + Vector3(0, 5.0, 0)))
		stage.hero.cheer(1.2)
		if _down() == 3:
			stage.cheer_crowd()
	else:
		Sfx.play("thud", 0.7)
		Sfx.play("miss", 0.6)
		stage.hero.feel("oops", 1.6)
		if rng.randf() < 0.6:
			say([Say.t("괜찮아, 다음 돌이 있어!"), Say.t("아깝다, 거의 다 왔는데!")][rng.randi() % 2], 1.8)


## 유리 투구를 썼는가
func _glass() -> bool:
	return bool(stage.world.look.get("helmet", true)) and hero_id not in ["dalgrak", "kkomul"]


## 주인공이 선 자리. 비석을 밟고 지나가지 않는다
func _hero_x() -> float:
	return minf(LINE + walk.gone * SHOW, _goal_x() - 1.6)


func _pose(_delta: float) -> void:
	var hero: Node3D = stage.hero
	var rest: Array = REST[walk.at]
	var carrying: bool = walk.at > 0 and _state in ["tell", "go"]
	var x := _hero_x() - _retreat * (1.0 if _state == "done" else (smoothstep(0.0, 0.3, _clock / _air) if _state == "fly" else 0.0))
	stage.put(hero, x, LANE, x + 10.0, LANE + 2.6)
	hero.walk_speed = 0.62 if walk.at > 0 and _state == "go" else 0.0
	hero.stride_foot = 0                    # 카메라에 가까운 쪽 발에 얹어야 가려지지 않는다
	hero.kicking = float(rest[4]) * 0.9 if carrying else 0.0
	if carrying:
		hero.rotate_object_local(Vector3.RIGHT, float(rest[3]))
		hero.arm_pose = [Vector3(0, 0, 1.15 + walk.lean * 0.4), Vector3(0, 0, -1.15 + walk.lean * 0.4)]
	else:
		hero.arm_pose = []
	_ring.visible = _state == "go"
	if walk.at == 0:
		_ring.position = Vector3(_goal_x() + walk.swing() * SWEEP, 0.12, LANE)
	else:
		_ring.position = Vector3(_goal_x() - 0.3, 0.12, LANE)
		(_ring.material_override as StandardMaterial3D).albedo_color = Ui.STAR if absf(walk.to_go()) <= walk.near() else Ui.POSTBOX
	if _state in ["tell", "go"]:
		if walk.at == 0:
			_stone.transform = Transform3D(Basis.IDENTITY, stage.to_local(hero.global_transform * Vector3(0.62, 1.02, -0.42)))
		else:
			var lift := 0.13 if walk.at == 5 and _glass() else 0.0
			var spot: Vector3 = stage.to_local(hero.global_transform * Vector3(float(rest[0]), float(rest[1]) + lift, -float(rest[2])))
			_stone.transform = Transform3D(Basis(Vector3.BACK, -walk.lean * 0.62), spot + Vector3(walk.lean * 0.55, -absf(walk.lean) * 0.12, 0))
	elif _state == "fly":
		var t := clampf(_clock / _air, 0.0, 1.0)
		var spot := _from.lerp(_to, t)
		if walk.at == 0:
			spot.y = lerpf(_from.y, 0.0, t) + 0.5 * g * SHOW * (t * _air) * (_air - t * _air)
			_stone.rotation = Vector3(0, 0, -t * 5.0)
		else:
			var real := t * _air * _pace
			spot = _from.lerp(_to, 1.0 - (1.0 - t) * (1.0 - t))      # 처음에 힘차게 나가 몸에서 떨어진다
			spot.y = maxf(_from.y + (_toss * real - 0.5 * g * real * real) * SHOW, 0.0)
		_stone.position = spot
	elif _state == "done":
		_stone.position = Vector3(_to.x, 0.0, _to.z)
		_stone.rotation = Vector3.ZERO
	var fell := _toppled * _toppled
	_tablet.position = Vector3(_goal_x(), 0, LANE)
	_tablet.rotation.z = -PI * 0.5 * fell
	_tablet.position.y = 0.25 * fell


func paint(c: Control) -> void:
	if phase not in ["play", "ready", "result"] or _result != null:
		return
	var cells: Array = []
	for number: int in range(NAMES.size()):
		cells.append([Say.t(NAMES[number]), "", number == walk.at])
	var area := cells_at(c, 26.0, cells, 104.0)
	for number: int in range(NAMES.size()):
		var at := Vector2(area.position.x + 104.0 * (number + 0.5), area.position.y + 48.0)
		if number < _marks_.size():
			if _marks_[number] == 2:
				thing_at(c, "star", at, 34.0)
			else:
				c.draw_line(at + Vector2(-7, -7), at + Vector2(7, 7), Ui.INK_SOFT, 4.5, true)
				c.draw_line(at + Vector2(7, -7), at + Vector2(-7, 7), Ui.INK_SOFT, 4.5, true)
		else:
			thing_at(c, "star", at, 30.0, true)
	if phase != "play":
		return
	if _state == "tell":
		var middle := Vector2(size.x * 0.5, 190.0)
		words_at(c, Say.t(NAMES[walk.at]), middle, 76, Ui.PAPER, "title", Ui.INK, 20)
		words_at(c, Say.t(WAYS[walk.at]), middle + Vector2(0, 66), 30, Ui.PAPER, "bold", Ui.INK, 12)
	elif _state == "fly":
		slip(c, [pace_words(_pace)])
	elif _state == "go":
		var hot: bool = walk.let_go()
		if walk.at == 0:
			key_at(c, "Space", stage.on_screen(Vector3(_goal_x(), 0, LANE)) + Vector2(0, 66), hot)
		else:
			ruler(c, Rect2((size.x - 520.0) * 0.5, size.y - 176.0, 520, 40), walk.lean * 0.5 + 0.5, Vector2(0.22, 0.78), Vector2(0.4, 0.6))
			if absf(walk.lean) > 0.28:
				key_at(c, "←" if walk.lean > 0.0 else "→", Vector2(size.x * 0.5 + (-310.0 if walk.lean > 0.0 else 310.0), size.y - 156.0), true)
			if walk.to_go() < 1.3:
				key_at(c, "Space", stage.on_screen(Vector3(_goal_x(), 0, LANE)) + Vector2(0, 66), hot)


func auto_play(_delta: float) -> void:
	if _state != "go":
		return
	if walk.at == 0:
		if absf(walk.swing()) < 0.12 and _clock > 0.5:
			tap("act")
		return
	var want: float = walk.lean + walk.turn * 0.30
	_auto = -signf(want) if absf(want) > 0.07 else 0.0
	if _auto != 0.0:
		show_way(Vector2(_auto, 0))
	if absf(walk.to_go()) < 0.08:
		tap("act")
