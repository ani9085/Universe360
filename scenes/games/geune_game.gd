extends "res://scenes/games/yard_sheet.gd"
## 그네뛰기. 끝에서 웅크렸다가 맨 아래를 지날 때 일어서면 점점 높이 오른다. 앞쪽 장대에 매단 방울 셋을 차례로 울린다.
## 혼자서 기록을 세우는 놀이다. 방울을 다 울려도 남은 구르기로 더 높이 올라, 이 기기에 남은 내 기록(리본)을 넘어 본다.
## 한 번 갔다 오는 시간은 줄의 길이와 그 천체의 중력이 정한다.

const Records := preload("res://src/ui/records.gd")
const FRAME := 3.0
const TOP := 16.4                         ## 줄을 맨 높이
const LONG := Yard.Geune.ROPE * SHOW
const GRIP := 1.08                        ## 가운데에서 줄까지
const ASLANT := -0.80                     ## 기둥이 타는 사람을 가리지 않고 얼굴이 보이게 비스듬히 세운다

var ride: RefCounted
var _yard: Node3D                         ## 그네와 방울. 앞(+x)이 그네가 나아가는 쪽
var _seat: Node3D
var _ropes: Array = []
var _bells: Array = []
var _swing: Array = [0.0, 0.0, 0.0]
var _rung := 0
var _squat := 0.0
var _rise := 0.0
var _started := false
const LIGHT := 1.1                         ## 짧게 누른 자국이 남는 시간(초)
var _lights := 0                          ## 너무 짧게 누른 횟수
var _light := 0.0
var _light_part := 0.0                    ## 있어야 할 만큼에서 얼마나 눌렀는가 0~1
var _streak := 0                          ## 잇달아 딱 맞춘 횟수. 이을수록 소리가 한 음씩 오른다
var _best := 0.0
var _record := 0                          ## 지금까지의 내 기록(cm)
var _broke := false
var _ribbon: Node3D                       ## 그 높이에 매단 리본


func info() -> Dictionary:
	feel_gravity()
	var words := Say.t("그네가 한 번 갔다 오는 데 걸리는 시간은 줄의 길이와 중력이 정해요. 높이 올라도 거의 달라지지 않아요. 그래서 옛날에는 흔들리는 추로 시계를 만들었어요.")
	if known:
		words += " " + Say.t("이 그네는 지구에서 %s초, 여기서는 %s초에 한 번 갔다 와요.") % [Say.fit("%.1f" % Yard.Geune.period_of(Yard.EARTH)), Say.fit("%.1f" % Yard.Geune.period_of(g))]
	return {
		"style": "stage",
		"finish_faces": true,
		"goal": Say.t("방울 셋을 울리고, 내 기록의 리본보다 더 높이 올라요."),
		"how": [[["Space"], Say.t("끝까지 올라갔을 때 꾹 눌러 웅크려요.")], [["Space"], Say.t("맨 아래를 지나는 순간 떼어 일어서요. 고리가 겹칠 때예요.")], Say.t("앞으로 갈 때도, 뒤로 갈 때도 구를 수 있어요. 가장 높이 오른 자리에 리본이 남아요.")],
		"keys": [[["Space"], Say.t("꾹 눌러 웅크리고, 떼어 일어서기")]],
		"why_title": Say.t("그네는 왜 늘 같은 박자로 흔들릴까요?"),
		"why": words,
		"lines": {3: Say.t("딸랑딸랑딸랑! 단옷날 장원감이에요."), 2: Say.t("바람이 시원했죠? 맨 끝 방울까지 한 뼘이었어요."), 1: Say.t("맨 아래에서 벌떡! 그 순간을 맞추면 그네가 저절로 높아져요.")},
	}


func prepare() -> void:
	feel_gravity()
	if stage.crowd.is_empty():
		stage.gather(-11.0, 21.0)
	ride = Yard.Geune.new().setup(tier, easy, g)
	_yard = Node3D.new()
	_yard.rotation.y = ASLANT
	stage.props.add_child(_yard)
	var frame := Clay.part("geune", "frame")
	frame.scale = Vector3.ONE * FRAME
	frame.rotation.y = PI * 0.5
	_yard.add_child(frame)
	_seat = Clay.part("geune", "seat")
	_seat.scale = Vector3.ONE * FRAME
	_yard.add_child(_seat)
	_ropes = []
	for _side: int in range(2):
		var rope := rod(0.13, 1.0, Color(Ui.STAMP_PAPER), 0.2)
		_yard.add_child(rope)
		_ropes.append(rope)
	_bells = []
	_swing = [0.0, 0.0, 0.0]
	_rung = 0
	for number: int in range(3):
		var at := _bell_at(number)
		var foot := Vector3(at.x + 1.0, 0, -3.4)
		var ground: Vector3 = _yard.transform * foot
		foot.y = stage.floor_at(ground.x, ground.z)
		var pole := rod(0.13, 1.0, Color(Ui.WOOD), 0.15)
		_yard.add_child(pole)
		stretch(pole, foot, Vector3(at.x + 1.0, at.y + 1.5, -3.4))
		var arm := rod(0.08, 1.0, Color(Ui.WOOD_DEEP), 0.15)
		_yard.add_child(arm)
		stretch(arm, Vector3(at.x + 1.0, at.y + 1.4, -3.4), Vector3(at.x, at.y + 1.0, -1.7))
		var bell := Clay.part("geune", "bell")
		bell.scale = Vector3.ONE * 3.4
		bell.position = Vector3(at.x, at.y + 0.4, -1.7)
		_yard.add_child(bell)
		_bells.append(bell)
	_ribbon = _make_ribbon()
	_yard.add_child(_ribbon)
	_started = false
	_squat = 0.0
	_best = 0.0
	_hang_ribbon()
	stage.put(stage.guest, -7.6, -3.4, 2.0, 6.0)
	stage.view(Vector3(0.6, 11.0, 38.5), Vector3(0.6, 8.7, 0))
	_pose(0.0)


func _make_ribbon() -> Node3D:
	var root := Node3D.new()
	var stick := rod(0.09, 1.0, Color(Ui.WOOD_DEEP), 0.15)
	root.add_child(stick)
	stretch(stick, Vector3(0, 0, 0), Vector3(0, 0, -3.0))
	for side: float in [-1.0, 1.0]:
		var tail := MeshInstance3D.new()
		var cloth := PrismMesh.new()
		cloth.size = Vector3(1.0, 2.0, 0.16)
		tail.mesh = cloth
		tail.material_override = Clay.material("clay")
		tail.set_instance_shader_parameter("tint", Ui.AIRBLUE)
		tail.set_instance_shader_parameter("warm_glow", 0.4)
		tail.position = Vector3(side * 0.45, -1.0, 0)
		tail.rotation.z = side * 0.22
		root.add_child(tail)
	return root


## 내 기록의 높이에 리본을 매단다. 아직 기록이 없으면 보이지 않는다.
func _hang_ribbon() -> void:
	_record = Records.best("swing")
	_broke = false
	_ribbon.visible = _record > 0
	var angle := acos(clampf(1.0 - _record / 100.0 / Yard.Geune.ROPE, -1.0, 1.0)) + 0.10
	_ribbon.position = Vector3(sin(angle), -cos(angle), 0) * (LONG - 4.2) + Vector3(0, TOP + 1.0, -1.4)


## 그 각으로 올랐을 때 가슴께가 닿는 자리에 방울을 매단다
func _bell_at(number: int) -> Vector3:
	var angle: float = Yard.Geune.mark(number, tier, easy) + 0.10
	return Vector3(sin(angle), -cos(angle), 0) * (LONG - 4.2) + Vector3(0, TOP, 0)


func _shown_at(point: Vector3) -> Vector2:
	return stage.on_screen(_yard.transform * point)


func begin() -> void:
	ride = Yard.Geune.new().setup(tier, easy, g)
	_rung = 0
	_best = 0.0
	_streak = 0
	_lights = 0
	_light = 0.0
	_started = true
	say(Say.t("맨 아래에서 벌떡 일어서 봐!"), 2.6)


func hold_names() -> Array:
	return ["act"]


func press(name_: String) -> void:
	if name_ == "act":
		ride.crouch()


func release(name_: String) -> void:
	if name_ == "act":
		_stand_up()


func touch(_at: Vector2, kind: String) -> void:
	if kind == "down":
		ride.crouch()
	elif kind == "up":
		_stand_up()


func _stand_up() -> void:
	var gap: float = ride.due_in()
	var long: float = ride.held
	var q: float = ride.stand()
	if q < 0.0:
		if long >= 0.0 and long < Yard.Geune.CROUCH:
			_too_light(long)
		return
	_light = 0.0
	_rise = 1.0
	var at: Vector2 = stage.head_of(stage.hero) + Vector2(0, -40)
	Sfx.play("whoosh", 0.35 + 0.5 * q, 0.9 + 0.3 * q)
	_streak = _streak + 1 if q >= 0.98 else 0
	if q >= 0.98:
		Sfx.note(TUNE[mini(_streak - 1, TUNE.size() - 1)], 0.5, 0.4)
		pop(Say.t("딱 맞았어요!"), at, Ui.STAR, 46)
	elif q >= 0.4:
		pop(Say.t("좋아요!"), at, Ui.PAPER, 40)
	else:
		pop(Say.t("조금 일렀어요") if gap > 0.0 else Say.t("조금 늦었어요"), at, Ui.PAPER, 36)


## 톡 누르고 말았다. 얼마나 더 눌러야 하는지 발판에 남기고, 처음 두 번은 말로도 일러 준다
func _too_light(long: float) -> void:
	_light = LIGHT
	_light_part = clampf(long / Yard.Geune.CROUCH, 0.12, 0.9)
	_lights += 1
	Sfx.play("tick", 0.6)
	if _lights <= 2:
		pop(Say.t("조금 더 꾹!"), stage.head_of(stage.hero) + Vector2(0, -40), Ui.PAPER, 42)


func play(delta: float) -> void:
	_light = maxf(_light - delta, 0.0)
	match ride.step(delta):
		"front":
			_best = maxf(_best, Yard.Geune.high_at(ride.wide))
			if not easy and not auto and _record > 0 and not _broke and roundi(_best * 100.0) > _record:
				_broke = true
				Sfx.play("star", 0.9)
				pop(Say.t("새 기록이에요!"), stage.head_of(stage.hero) + Vector2(0, -90), Ui.STAR, 60)
				stage.cheer_crowd()
	while _rung < 3 and ride.angle() >= Yard.Geune.mark(_rung, tier, easy) - 0.01:
		_swing[_rung] = 1.0
		Sfx.note([659.3, 784.0, 1046.5][_rung], 0.9, 0.5)
		Sfx.play("star", 0.6)
		pop(Say.t("딸랑! 방울 %d개") % (_rung + 1), _shown_at(_bells[_rung].position + Vector3(0, 1.5, 0)), Ui.STAR, 52)
		stage.guest.cheer(1.4)
		_rung += 1
		if _rung == 3:
			stage.cheer_crowd()
			stage.hero.feel("wow", 3.0)
			say(Say.t("방울은 다 울렸어! 이제 얼마나 높이 가나 볼까?"), 2.6)
	_pose(delta)
	if ride.swings >= Yard.Geune.SWINGS:
		if not easy and not auto:
			_broke = Records.keep("swing", roundi(_best * 100.0))
		stage.hero.arm_pose = []
		stage.hero.crouching = 0.0
		stage.put(stage.hero, -3.4, 5.4, -3.0, 20.0)
		finish_play(maxi(_rung, 1))


func result_tip() -> String:
	var best := roundi(_best * 100.0)
	var words := Say.t("오늘 가장 높이 오른 자리는 %s예요.") % Records.metres(best)
	if easy or auto:
		return words
	if _broke:
		return words + " " + Say.t("새 기록이에요!")
	return words + (" " + Say.t("내 기록은 %s예요.") % Records.metres(_record) if _record > best else "")


func _pose(delta: float) -> void:
	var angle: float = ride.angle() if _started else 0.0
	var way := Vector3(sin(angle), -cos(angle), 0)
	var pivot := Vector3(0, TOP, 0)
	var seat := pivot + way * LONG
	var up := -way
	var ahead_ := Vector3(cos(angle), sin(angle), 0)
	_seat.transform = Transform3D(Basis(Vector3(0, 0, 1), up, -ahead_) * Basis.from_scale(Vector3.ONE * FRAME), seat)
	for side: int in range(2):
		var z := -GRIP if side == 0 else GRIP
		stretch(_ropes[side], seat + Vector3(0, 0, z), pivot + Vector3(0, 0, z))
	_squat = move_toward(_squat, 1.0 if ride.held >= 0.0 else 0.0, delta * 7.0)
	_rise = move_toward(_rise, 0.0, delta * 2.4)
	var hero: Node3D = stage.hero
	var lean := 0.10 * cos(ride.phase) if _started else 0.0
	hero.transform = _yard.transform * Transform3D(Basis(ahead_.cross(up), up, -ahead_) * Basis(Vector3.RIGHT, lean) * Basis.from_scale(Vector3.ONE * SHOW), seat + up * 0.14)
	hero.crouching = _squat
	hero.arm_pose = [Vector3(-0.25, 0, 1.9 + 0.3 * _squat), Vector3(-0.25, 0, -1.9 - 0.3 * _squat)]
	for number: int in range(_bells.size()):
		_swing[number] = move_toward(_swing[number], 0.0, delta * 0.45)
		_bells[number].rotation.z = sin(time * 13.0) * 0.5 * _swing[number]


func paint(c: Control) -> void:
	if phase not in ["play", "ready", "result"] or _result != null:
		return
	var left := maxi(Yard.Geune.SWINGS - int(ride.swings), 0)
	var best := roundi(_best * 100.0)
	var mine := best if _broke else _record
	cells_at(c, 26.0, [[Say.t("울린 방울"), "%d / 3" % _rung, false], [Say.t("가장 높이"), Records.metres(best) if best > 0 else "–", _broke], [Say.t("내 기록"), Records.metres(mine) if mine > 0 else "–", false], [Say.t("남은 구르기"), str(left), false]], 176.0)
	if phase != "play":
		return
	var due: float = ride.due_in()
	var ease_ := 1.35 if easy else 1.0
	var bottom: Vector2 = _shown_at(Vector3(0, TOP - LONG, 0.8))
	if ride.held >= 0.0:
		timing_ring(c, bottom, due, absf(due) <= Yard.Geune.BEST[tier] * ease_, "", 46.0, 1.1)
		words_at(c, Say.t("떼요!") if due < 0.22 else Say.t("꾹…"), stage.head_of(stage.hero) + Vector2(0, -30), 40, Ui.STAR if due < 0.22 else Ui.PAPER, "title", Ui.INK, 12)
	elif _light > 0.0:
		var fade := minf(_light / 0.3, 1.0)
		c.draw_circle(bottom, 46.0, Color(Ui.INK, 0.35 * fade), true, -1.0, true)
		c.draw_arc(bottom, 46.0, 0, TAU, 48, Color(Ui.PAPER, 0.6 * fade), 4.0, true)
		c.draw_arc(bottom, 46.0, -PI * 0.5, -PI * 0.5 + TAU * _light_part, 48, Color(Ui.STAR, fade), 11.0, true)
	elif ride.pumped != ride.swings and due > 0.35:
		key_at(c, "Space", stage.head_of(stage.hero) + Vector2(0, -34), fmod(time, 0.6) < 0.3)
	var words: Array = []
	if known:
		words.append(Say.t("한 번 갔다 오는 데 %s초") % Say.fit("%.1f" % Yard.Geune.period_of(g)))
	words.append(pace_words(Yard.Geune.period_of(g) / ride.shown()))
	slip(c, words)


func auto_play(_delta: float) -> void:
	var due: float = ride.due_in()
	if ride.held < 0.0 and ride.pumped != ride.swings and due > 0.3 and due < 0.75:
		show_key("act")
		ride.crouch()
	elif ride.held >= 0.0:
		show_key("act")
		if due <= 0.02:
			_stand_up()
