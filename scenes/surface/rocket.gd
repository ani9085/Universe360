extends Node3D
## 우편 로켓이 내려앉고 떠오르는 장면. 불꽃, 점토 연기, 불티, 불빛, 흔들림과 소리를 한 시계로 맞춘다.
## 행성의 북극(+Y)에 서 있고, 원점은 행성 한가운데다.

const Clay := preload("res://scenes/common/clay.gd")
const Flame := preload("res://scenes/common/flame.gd")
const Puffs := preload("res://scenes/common/puffs.gd")
const Settings := preload("res://src/ui/settings.gd")
const Sfx := preload("res://src/ui/sfx.gd")

const SIZE := 2.7
const NOZZLE := 0.36               ## 노즐 높이(배 모형 안에서)
const LAND_TIME := 2.7
const LAND_FROM := 175.0
const COUNT := 0.44                ## 셋, 둘, 하나 사이
const LIFT_AT := COUNT * 3.0
const LIFT_TIME := 1.9
const LIFT_TO := 210.0

var body := Node3D.new()           ## 배. 비쳐 보이기와 세우기는 이 노드로 한다
var height := 0.0                  ## 착륙장에서 떠 있는 높이(m)
var shake := 0.0                   ## 카메라가 함께 흔들릴 크기(m)

var _base := 0.0
var _hull: Node3D
var _outer: MeshInstance3D
var _glow: OmniLight3D
var _smoke: Node3D
var _sparks: Node3D
var _dust := Color.WHITE
var _state := ""                   ## "" 서 있음, land 내려오는 중, settle 내려앉은 뒤, lift 떠나는 중
var _time := 0.0
var _done := Callable()
var _count := Callable()
var _counted := 0
var _owed := 0.0                   ## 아직 내뿜지 않은 연기(소수로 모은다)
var _hidden_done := false


func setup(planet_radius: float, stand: float, dust: Color) -> void:
	_base = planet_radius + stand
	_dust = dust.lerp(Color("#f1ebe2"), 0.72)
	body.position = Vector3(0, _base, 0)
	add_child(body)
	_hull = Clay.prop("ship")
	_hull.scale = Vector3.ONE * SIZE
	body.add_child(_hull)
	_outer = Flame.make(1.5 * SIZE * 0.62, 7.2 * SIZE * 0.62)
	_outer.position.y = NOZZLE * SIZE
	_outer.visible = false
	add_child(_outer)
	_glow = OmniLight3D.new()
	_glow.light_color = Color("#ff9a45")
	_glow.omni_range = 46.0
	_glow.light_energy = 0.0
	_glow.visible = false
	add_child(_glow)
	_smoke = Puffs.new().setup(190)
	_smoke.floor_radius = planet_radius + stand * 0.4
	add_child(_smoke)
	_sparks = Puffs.new().setup(70, true)
	_sparks.floor_radius = planet_radius
	add_child(_sparks)


## 하늘에서 내려와 앉는다. done 은 주인공이 내릴 때 부른다.
func land(done: Callable) -> void:
	_done = done
	_hidden_done = false
	_state = "land"
	_time = 0.0
	height = LAND_FROM
	Sfx.play("retro", 0.9)


## 셋, 둘, 하나를 세고 떠오른다. count 는 셀 때마다 0, 1, 2, 3(출발) 으로 부른다.
func lift(count: Callable, done: Callable) -> void:
	_done = done
	_count = count
	_hidden_done = false
	_state = "lift"
	_time = 0.0
	_counted = 0


func busy() -> bool:
	return _state in ["land", "lift"]


## 기다리지 않고 끝낸다(아무 단추나 누르면).
func skip() -> void:
	if _state == "land":
		_time = maxf(_time, LAND_TIME - 0.12)
	elif _state == "lift":
		_time = LIFT_AT + LIFT_TIME


func _process(delta: float) -> void:
	shake = move_toward(shake, 0.0, delta * maxf(shake * 4.0, 0.3))
	if _state.is_empty():
		return
	_time += delta
	match _state:
		"land": _land_step(delta)
		"settle": _settle_step()
		"lift": _lift_step(delta)


func _land_step(delta: float) -> void:
	var left := 1.0 - clampf(_time / LAND_TIME, 0.0, 1.0)
	height = LAND_FROM * pow(left, 2.5)
	var sway := left * 0.10
	_pose(1.0 + 0.05 * left, Vector3(sin(_time * 2.6) * sway, 0, cos(_time * 2.1) * sway * 0.7))
	var power := lerpf(0.62, 1.0, smoothstep(1.0, 0.35, left))
	_burn(power)
	_trail(delta, 26.0, 0.5)
	var near := 1.0 - smoothstep(6.0, 34.0, height)
	if near > 0.0:
		_billow(delta, 74.0 * near, 17.0 * near)
		shake = maxf(shake, 0.32 * near)
	if left <= 0.0:
		_touch_down()


func _touch_down() -> void:
	_state = "settle"
	_time = 0.0
	height = 0.0
	_burn(0.0)
	shake = 1.5
	Sfx.play("boom")
	for index: int in range(34):
		var turn := TAU * index / 34.0 + randf() * 0.15
		var way := Vector3(cos(turn), 0, sin(turn))
		_smoke.puff(_on_ground(way * randf_range(4.0, 6.5)), way * randf_range(17.0, 27.0) + Vector3.UP * randf_range(1.0, 5.0),
				randf_range(1.3, 2.7), randf_range(0.9, 1.7), _dust.lerp(Color("#f4efe6"), randf() * 0.4), 2.1, 1.5)


## 쿵 하고 눌렸다가 통통 튀어 제 모양으로 돌아온다.
func _settle_step() -> void:
	var press := exp(-5.0 * _time) * cos(_time * 17.0)
	_pose(1.0 - 0.17 * press, Vector3.ZERO)
	if _time > 0.34 and not _hidden_done:
		_hidden_done = true
		Sfx.play("hatch")
		_done.call()
	if _time > 1.1:
		_pose(1.0, Vector3.ZERO)
		_state = ""


func _lift_step(delta: float) -> void:
	while _counted <= 3 and _time >= COUNT * _counted:
		if _count.is_valid():
			_count.call(_counted)
		Sfx.play("count" if _counted < 3 else "go", 1.0, 1.0)
		if _counted == 1:
			Sfx.play("ignite")
		if _counted == 3:
			Sfx.play("liftoff")
			shake = 1.4
		_counted += 1
	if _time < LIFT_AT:
		# 힘을 모은다: 몸을 낮추고 떨면서 연기를 뿜는다.
		var ready_ := _time / LIFT_AT
		var tremble := 0.012 + 0.03 * ready_
		height = 0.0
		_pose(1.0 - 0.13 * smoothstep(0.1, 1.0, ready_), Vector3(randf_range(-tremble, tremble), 0, randf_range(-tremble, tremble)))
		var fire := smoothstep(0.34, 0.95, ready_)
		_burn(fire * 0.42)
		_billow(delta, 20.0 + 70.0 * fire, 9.0 + 9.0 * fire)
		shake = maxf(shake, 0.4 * fire)
		return
	var t := (_time - LIFT_AT) / LIFT_TIME
	height = LIFT_TO * pow(clampf(t, 0.0, 1.0), 2.3)
	_pose(1.0 + 0.16 * (1.0 - smoothstep(0.2, 1.0, t)), Vector3(sin(_time * 9.0) * 0.012, 0, 0))
	_burn(1.0)
	_trail(delta, 85.0, 1.0)
	if t < 0.45:
		_billow(delta, 90.0 * (1.0 - t / 0.45), 24.0)
	if t >= 1.0 and not _hidden_done:
		_hidden_done = true
		_state = ""
		_burn(0.0)
		_done.call()


## stretch: 1 보다 크면 길쭉, 작으면 납작. 부피는 비슷하게 지킨다.
func _pose(stretch: float, lean: Vector3) -> void:
	var wide := 1.0 / sqrt(maxf(stretch, 0.2))
	body.position = Vector3(0, _base + height, 0)
	_hull.transform = Transform3D(Basis.from_euler(lean) * Basis.from_scale(Vector3(wide, stretch, wide) * SIZE), Vector3.ZERO)
	_outer.position = body.position + _hull.basis * Vector3(0, NOZZLE, 0)
	_outer.basis = Basis.from_euler(lean) * Basis.from_scale(Vector3(1.5, 7.2, 1.5) * SIZE * 0.62)


func _burn(power: float) -> void:
	# 땅에 가까우면 불꽃이 눌려 짧아진다.
	var room := clampf((height + 1.6) / 13.0, 0.10, 1.0)
	Flame.burn(_outer, minf(power, room) * (0.94 + 0.08 * sin(_time * 47.0)))
	_glow.visible = power > 0.02
	_glow.position = body.position - Vector3(0, minf(height, 3.0) - 1.2, 0)
	_glow.light_energy = power * 2.2 * (0.85 + 0.3 * randf())


func _on_ground(flat: Vector3) -> Vector3:
	return Vector3(flat.x, _base, flat.z).normalized() * (_base + 0.3)


## 착륙장 바닥을 타고 둥글게 퍼지는 연기.
func _billow(delta: float, rate: float, speed: float) -> void:
	_owed += rate * delta
	while _owed >= 1.0:
		_owed -= 1.0
		var turn := randf() * TAU
		var way := Vector3(cos(turn), 0, sin(turn))
		var warm := Color("#f6d3a4") if randf() < 0.14 else _dust.lerp(Color("#f4efe6"), randf() * 0.6)
		_smoke.puff(_on_ground(way * randf_range(2.0, 4.6)), way * speed * randf_range(0.6, 1.25) + Vector3.UP * randf_range(0.5, 4.0),
				randf_range(1.1, 2.6), randf_range(0.9, 1.9), warm, 1.5, 1.6)
		if randf() < 0.3:
			_sparks.puff(_on_ground(way * 2.6) + Vector3.UP, way * speed * randf_range(0.8, 1.6) + Vector3.UP * randf_range(4.0, 13.0),
					randf_range(0.14, 0.34), randf_range(0.35, 0.8), Color("#ffcb5a") if randf() < 0.6 else Color("#ff8a3c"), 0.9, -16.0)


## 지나온 길에 남는 연기와 불티.
func _trail(delta: float, rate: float, size: float) -> void:
	var from := body.position + Vector3(0, NOZZLE * SIZE - 9.0 * minf(1.0, height / 12.0), 0)
	var shots := rate * delta
	while shots > 0.0:
		if randf() < shots:
			var side := Vector3(randf_range(-1.0, 1.0), 0, randf_range(-1.0, 1.0))
			_smoke.puff(from + side, side * 2.4 + Vector3.DOWN * randf_range(4.0, 12.0), randf_range(1.0, 2.2) * (0.6 + 0.5 * size), randf_range(0.7, 1.5),
					Color("#f5c795") if randf() < 0.3 else Color("#ece7df").darkened(randf() * 0.1), 1.4, 0.0)
			if randf() < 0.4:
				_sparks.puff(from + side, side * 7.0 + Vector3.DOWN * randf_range(10.0, 26.0), randf_range(0.16, 0.34), randf_range(0.3, 0.7), Color("#ffb648"), 0.6, -6.0)
		shots -= 1.0
