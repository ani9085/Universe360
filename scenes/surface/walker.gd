extends Node3D
## 주인공의 걸음과 카메라. 작은 공 위에서는 '위'가 서 있는 자리마다 다르므로 방향을 모두 접평면에서 셈한다.

const DANCE_GAP := 8.0            ## 나란히 춤출 때 옆 사람과의 거리(m)
const SHADE := 3.6                ## 하늘에 뜬 봉투 계단 한 칸이 가리는 반지름(m)
const Lines := preload("res://src/content/home_lines.gd")
const PlanetMap := preload("res://scenes/surface/planet_projection.gd")
const Route := preload("res://scenes/surface/route.gd")
const Figure := preload("res://scenes/characters/figure.gd")
const Settings := preload("res://src/ui/settings.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Puffs := preload("res://scenes/common/puffs.gd")
const Footprint := preload("res://scenes/common/footprint.gd")

const BOUNCE := 1.8                ## 방방에서 튀어 오르는 높이(인형 키의 절반이 1). 그냥 뛰면 0.62 이다
const SIZE := 3.6                 ## 인형 키는 2 × SIZE m
const SPEED := 30.0
const ARRIVE := 1.4               ## 목적지까지 이만큼 남으면 다 왔다고 본다(m)
const PRINTS := 420
const NEAREST := 24.0
const FARTHEST := 760.0
const TALK_STOP := 8.0            ## 이웃 이름표를 눌러 다가갈 때 남길 거리(m)
const RING_NEAR := 14.0           ## 이보다 가까이 있을 때만 이웃 둘레를 따라 비켜선다(m)
const TALK_GAP := 11.5            ## 이야기할 때 둘 사이(m). 이보다 가까우면 한 걸음 물러선다
const WALK_ON: Array = ["ice", "frozen", "dry"]
const TALK_NEAR := 25.5          ## 이야기할 때 카메라가 둘에게서 떨어지는 거리(m)
const TALK_FAR := 44.0           ## 종이가 길어 빈 곳이 좁을 때 물러나는 한도(m)
const TALK_EYE := SIZE * 1.9     ## 그때 카메라의 높이(m)
const TALK_LOOK := SIZE * 0.05   ## 종이가 짧을 때 바라보는 높이(m)
const TALK_SKY := 0.03           ## 정수리 위에 남기는 빈 곳(화면 높이에 대한 비율)
const TALK_LONG := 0.4           ## 종이의 윗변이 이보다 높으면 긴 글을 읽는 중이다
const TALK_BACK := 1.35          ## 뛰는 높이를 담으려고 물러나는 한도(배)
const TALK_HEM := 0.02           ## 턱과 종이 사이에 남기는 빈 곳
const GLANCE_FAR := 2.5           ## 이웃이 가리킨 산을 볼 때 카메라의 거리(산 반지름의 몇 배)
const ELBOW := 5.2                ## 이웃을 뚫고 지나가지 않게 두는 틈
const SLIM := 0.6                 ## 사방이 막혔을 때만 이웃 곁의 틈을 이만큼으로 줄여 비집고 나온다
const CRUMB := 4.0                ## 걸어온 자리를 이만큼(m)마다 하나씩 기억한다
const CRUMBS := 18
const POCKET := 500               ## 이보다 적은 칸을 살피고 길이 없다면 좁은 곳에 들어와 있는 것이다
const JAM := 6.0                  ## 이만큼(m) 걸으려 했는데 그 절반도 못 벗어났으면 끼인 것으로 본다

var hero: Node3D
var camera: Camera3D
var normal := Vector3.UP          ## 주인공이 서 있는 곳의 위쪽
var heading := Vector3.FORWARD    ## 주인공이 바라보는 쪽
var ahead := Vector3.FORWARD      ## 카메라가 바라보는 쪽
var reach := 50.0                 ## 카메라 거리(원하는 값)
var tilt := 0.27                  ## 내려다보는 각도(라디안)
var goal := Vector3.INF           ## 눌러서 걷기: 가려는 곳(단위 벡터)
var goal_done := Callable()
var frozen := false
var raise := 0.0                  ## 바라보는 곳을 이만큼(m) 위로 든다. 로켓을 올려다볼 때
var shake := 0.0                  ## 카메라 흔들림(m)
var walked := 0.0
var walls: Array = []             ## [{normal, radius}] 밀려나는 둥근 자리
var shades: Array = []            ## 밑으로 걸어 다닐 수는 있지만 카메라를 가리는, 하늘에 뜬 것의 자리
var facing_point := Vector3.INF   ## 이야기하는 상대 자리. 있으면 둘을 함께 비춘다
var paper := 1.0                  ## 이야기 종이의 윗변이 화면 어디쯤인가(0 맨 위, 1 맨 아래). 둘의 얼굴을 그 위에 담는다
var keep_prints := false          ## 발자국이 지워지지 않는 곳
var company: Array = []           ## 이웃들이 서 있는 자리(단위 벡터)
var elbows: Array = []            ## 저마다 비켜 갈 거리(m). 비었으면 모두 ELBOW

var _world: Node3D
var _distance := 50.0
var _eye := Vector3.ZERO
var _at := Vector3.ZERO
var _up := Vector3.UP
var _snap := true
var _prints: MultiMesh
var _print_count := 0
var _stride := 0.0
var _left_foot := false
var _jump := 0.7
var _hop_again := false
var _pad_lift := 0.55
var _lamp: OmniLight3D            ## 밤이 되면 켜지는 등불
var _guest: Node3D                ## 이야기하는 상대의 인형
var _glance: Dictionary = {}      ## 이야기하다가 잠깐 바라보는 산 {way, radius, high}
var _glance_left := 0.0
var perch_middle := Vector3.ZERO  ## 앉아 있는 동안 카메라가 바라보는 가운데
var perch: Variant = null         ## 앉은 자리(Transform3D). 서 있으면 null
var held: Dictionary = {}         ## 다른 이가 카메라를 잡고 있는 동안의 자리 {eye, at, up}(arrival.gd)
var close_up := false             ## 편지를 읽는 동안: 카메라가 읽는 이 쪽으로 천천히 다가간다
var _close := 0.0
var _talk_turn := -PI * 0.5      ## 상대 쪽에서 카메라 쪽까지 돌린 각도
var dancing := false              ## 춤추는 동안: 카메라가 앞으로 돌아와 얼굴을 비추고, 뛰기 글쇠는 탬버린이 된다
var troupe: Array = []            ## 함께 추는 이웃들의 자리(단위 벡터). 카메라가 모두 담는다
var _front := Vector3.FORWARD
var _raised := 0.0
var _peek := Vector3.INF          ## 방금 지은 시설처럼, 카메라만 잠깐 가서 보고 올 자리
var _peek_left := 0.0
var _dust: Node3D                 ## 발끝에서 폴싹 이는 먼지
var _dust_color := Color.WHITE
var _leap: Dictionary = {}        ## 용암이나 메탄을 뛰어넘는 중 {from, to, t, seconds, high}
var _stream := ""                 ## 발밑의 강
var _splash_wait := 0.0
var _route: Array = []           ## 물을 돌아가는 길목(단위 벡터). 비었으면 곧장 간다
var _ring: Array = []            ## 이웃 둘레를 따라 마른 자리로 비켜설 길목. talk_spot 이 적고 walk_to 가 쓴다
var _on_ring := false            ## 그 길목을 하나씩 밟는 중이다. 질러가지 않는다
var _finder: RefCounted
var _look_wait := 0.0
var _planned := false            ## 걸려서 길을 새로 찾아 본 적이 있는가
var _crumbs: Array = []          ## 걸어온 자리(단위 벡터). 뒤가 가까운 자리다
var _closed := 0                 ## 이번 걸음에서 못 지나가는 칸을 적고 길을 다시 찾은 횟수
var _stuck := 0.0                ## 걸린 채로 걸으려 한 길이(m)
var _stuck_at := INF
var _side := 0                   ## 막힌 것을 어느 쪽으로 돌아가는 중인가. 1 왼쪽, -1 오른쪽, 0 막힌 것이 없음
var _back := 0                   ## 막다른 틈에서 되돌아 나올 때 고집할 쪽. 0 이면 가까운 쪽을 고른다
var _back_left := 0.0            ## 그 고집을 이만큼(m) 더 걸을 때까지 지킨다
var _mark := Vector3.INF         ## 나아가고 있는지 견주어 볼 자리
var _tried := 0.0                ## 그 자리를 지난 뒤 걸으려 한 길이(m)
var _exit := Vector3.ZERO        ## 사방이 빽빽할 때 더듬어 찾은 빠져나갈 쪽
var _exit_left := 0.0
var _slim := false               ## 어깨를 움츠리고 이웃 사이를 비집고 나오는 중
var _look_after := 0.0           ## 이만큼(m) 더 걸으려 한 뒤에야 사방이 막혔는지 다시 살핀다
var _floor := 0.0
signal bounced(mat: Dictionary)

var mats: Array = []               ## 밟고 올라서면 튀어 오르는 것 [{flat, radius, high}]
var _lag := 0.0                   ## 턱을 넘을 때 아직 따라잡지 못한 높이


func setup(world: Node3D, hero_id: String, options: Dictionary) -> void:
	_world = world
	hero = Figure.new()
	add_child(hero)
	hero.setup(hero_id, {"size": SIZE, "seed": 1.0, "helmet": options.get("helmet", false)})
	hero.gravity_scale = options.get("gravity", 1.0)
	_jump = 0.62 * options.get("jump", 1.0)
	var ground: String = options.get("ground", "grass")
	_dust = Puffs.new().setup(40)
	_dust.floor_radius = PlanetMap.radius - 6.0
	add_child(_dust)
	_dust_color = Color(options.get("print_color", Color.GRAY)).lightened(0.55)
	hero.stepped.connect(func(left: bool) -> void:
		Sfx.pace(hero_id, ground if flat().length() > 10.9 else "stone")
		_kick(1, 1.1 if left else -1.1, 0.32)
	)
	hero.landed.connect(func() -> void:
		Sfx.play("land", 0.7)
		_kick(9, 0.0, 0.5)
		if _hop_again:
			_hop_again = false
			jump()
	)
	keep_prints = options.get("keep_prints", false)
	camera = Camera3D.new()
	camera.fov = 44.0
	camera.near = 0.4
	camera.far = 12000.0
	add_child(camera)
	camera.make_current()
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color("#ffd8a0")
	_lamp.omni_range = 46.0
	_lamp.omni_attenuation = 1.35
	_lamp.light_energy = 0.0
	add_child(_lamp)
	_build_prints(options.get("print_color", Color.BLACK))


func put(flat: Vector2, toward: Vector2) -> void:
	_hop_again = false
	normal = PlanetMap.normal_at(flat.x, flat.y)
	heading = tangent(PlanetMap.to_sphere(flat.x + toward.x, flat.y + toward.y) - PlanetMap.to_sphere(flat.x, flat.y), normal)
	ahead = heading
	_snap = true


## 지도를 펼 때의 발과 시선. 용암과 메탄을 넘던 중이면 발을 디뎠던 쪽에 선다.
func mark_map() -> Dictionary:
	return {"normal": _leap.get("from", normal), "heading": heading, "ahead": ahead,
			"reach": reach, "tilt": tilt, "walked": walked, "stride": _stride, "left": _left_foot,
			"count": _print_count, "tracks": _prints.buffer if _print_count > 0 else PackedFloat32Array()}


## 돌아와도 예전 걸음의 목적지나 단추 동작은 이어서 실행하지 않는다.
func fold_map(step: Dictionary) -> bool:
	var where := _push_out(step["normal"])
	var spot := PlanetMap.from_sphere(where)
	if _world != null and (_world.is_deep(spot) or _world.stream_at(spot) in LEAP):
		return false
	stop()
	normal = where
	heading = tangent(step["heading"], normal)
	ahead = tangent(step["ahead"], normal)
	reach = step["reach"]
	_distance = reach
	tilt = step["tilt"]
	walked = step["walked"]
	_stride = step["stride"]
	_left_foot = step["left"]
	if step["count"] > 0:
		_print_count = step["count"]
		_prints.buffer = step["tracks"]
		_prints.visible_instance_count = mini(_print_count, _prints.instance_count)
	_snap = true
	return true


func flat() -> Vector2:
	return PlanetMap.from_sphere(normal)


func head() -> Vector3:
	return hero.global_position + normal * SIZE * 1.6


## 주인공과 그 자리 사이의 거리(m, 땅을 따라)
func distance_to(way: Vector3) -> float:
	return PlanetMap.radius * normal.angle_to(way)


## 그쪽을 보려면 돌아야 하는 만큼(라디안)
func turn_to(way: Vector3) -> float:
	return heading.angle_to(tangent(way - normal, normal))


static func tangent(vector: Vector3, up: Vector3) -> Vector3:
	var lying := vector - up * vector.dot(up)
	if lying.length() < 0.0001:
		lying = Vector3.RIGHT - up * Vector3.RIGHT.dot(up)
	return lying.normalized()


## 이야기하러 다가갈 자리. 이미 가까이 있으면 그 자리인데, 냇물이나 다리 위라면 마른 자리로 비켜선다.
func talk_spot(way: Vector3) -> Vector3:
	var gap := distance_to(way)
	if gap <= TALK_STOP and (dry_here() or gap < 0.5):
		return normal
	var front := way.slerp(normal, TALK_STOP / gap).normalized()
	if _dry_for_talk(front):
		return front
	# 강에 서거나 난간 뒤에 가려지면 거리는 그대로 두고 가까운 쪽으로 비켜선다. 벽 너머는 고르지 않는다.
	# 국장님이 물가로 산책해 있을 때 우체국 뒤편을 골라, 몇 걸음 거리를 4.7초나 빙 돌았다(2026-12-31).
	for far: float in [TALK_STOP, 10.0, 6.4, 12.0]:
		var spot := _dry_beside(way, way.slerp(normal, far / gap).normalized())
		if spot != Vector3.INF:
			return spot
	for turn: int in range(1, 13):
		for side: float in [1.0, -1.0]:
			var spot := front.rotated(way, side * turn * PI / 12.0).normalized()
			if _dry_for_talk(spot) and _push_out(spot).is_equal_approx(spot):
				return spot
	return front


## 이웃 둘레를 양쪽으로 조금씩 돌아 처음 만나는 마른 자리. 벽에 닿으면 그쪽은 그만둔다. 없으면 INF
## 곁에서 비켜설 때 밟을 길목도 _ring 에 적어 둔다. 스스로 길을 고르게 두면 이웃과 뒤의 집을 한 덩어리로 보고 집을 한 바퀴 돈다.
func _dry_beside(way: Vector3, front: Vector3) -> Vector3:
	_ring = []
	var open: Array = [1.0, -1.0]
	for turn: int in range(0, 25):
		for side: float in open.duplicate():
			var spot := front.rotated(way, side * turn * PI / 24.0).normalized()
			if turn > 0 and not beside_walls(spot).is_equal_approx(spot):
				open.erase(side)
			elif _dry_for_talk(spot) and _push_out(spot).is_equal_approx(spot):
				if distance_to(way) < RING_NEAR:
					for step: int in range(0, turn + 1):
						_ring.append(front.rotated(way, side * step * PI / 24.0).normalized())
				return spot
	return Vector3.INF


## 지금 선 자리에서 이야기해도 발이 젖거나 난간에 가리지 않는가
func dry_here() -> bool:
	return _dry_for_talk(normal, Footprint.FEET)


func _dry_for_talk(way: Vector3, room: float = Footprint.FEET + ARRIVE) -> bool:
	var at := PlanetMap.from_sphere(way)
	if _world.scenery.off_bridge(at) < ELBOW or _world.is_deep(at):
		return false
	# 발 너비와 도착할 때 남기는 한 걸음까지 비운다. 얼음처럼 걸을 수 있는 곳은 그대로 둔다.
	var stream: Dictionary = _world.scenery.nearest(way)
	return stream.is_empty() or stream["kind"] in WALK_ON or float(stream["off"]) >= float(stream["half"]) + room


func walk_to(way: Vector3, done: Callable = Callable()) -> void:
	goal = way
	goal_done = done
	_side = 0
	_back = 0
	_exit_left = 0.0
	_mark = Vector3.INF
	_planned = false
	_closed = 0
	_stuck = 0.0
	_stuck_at = INF
	_on_ring = not _ring.is_empty() and _ring.back().is_equal_approx(way)
	if _on_ring:
		_route = _ring
	else:
		_plan(false)
	_ring = []


func stop() -> void:
	goal = Vector3.INF
	goal_done = Callable()


func turn_toward(way: Vector3) -> void:
	heading = tangent(way - normal, normal)


## 용암이나 메탄 위를 훌쩍 넘는 중인가
func is_leaping() -> bool:
	return not _leap.is_empty()


func jump() -> void:
	if frozen or dancing or not _leap.is_empty():
		return
	if hero.is_hopping():
		# 땅에 닿기 직전 눌렀다면 착지할 때 한 번만 이어 뛴다.
		_hop_again = hero.landing_in() <= 0.10
		return
	hero.hop(_jump)
	Sfx.play("hop")


# ───────────────────────── 걸음 ─────────────────────────

func update(delta: float) -> void:
	var walking := false
	if frozen or dancing or not _leap.is_empty():
		_hop_again = false
	if not _leap.is_empty():
		_fly_over(delta)
		_follow(delta)
		_light_lamp(delta)
		return
	if not frozen:
		var steer := Vector2(Input.get_axis("u360_left", "u360_right"), Input.get_axis("u360_back", "u360_forward"))
		var turn := Input.get_axis("u360_turn_left", "u360_turn_right")
		if absf(turn) > 0.05:
			ahead = ahead.rotated(normal, -turn * 1.7 * delta)
		if steer.length() > 0.1:
			stop()
			steer = steer.limit_length(1.0)
			var forward := tangent(ahead, normal)
			var right := forward.cross(normal).normalized()
			var pace := SPEED * steer.length() * delta
			_step((forward * steer.y + right * steer.x).normalized(), pace)
			if _is_jammed(pace):
				_feel_around()
			# 옆으로 걸으면 카메라가 천천히 따라 돈다.
			ahead = ahead.rotated(normal, -steer.x * 0.75 * delta)
			walking = true
		elif goal != Vector3.INF:
			var left := distance_to(goal)
			if left < ARRIVE:
				var done := goal_done
				stop()
				if done.is_valid():
					done.call()
			else:
				var before := normal
				var length := minf(SPEED * delta, left)
				_step(_way_around(_next_stop(delta)), length)
				var jammed := _is_jammed(length)
				walking = true
				var turn_to := ahead.signed_angle_to(heading, normal)
				ahead = ahead.rotated(normal, clampf(turn_to, -1.0, 1.0) * delta * 0.9)
				if jammed and _turn_back():
					pass
				elif _leap.is_empty() and PlanetMap.radius * before.angle_to(normal) < SPEED * delta * 0.12:
					# 걸렸다. 한 번은 길을 새로 찾아 보고, 그래도 안 되면 그 자리에서 멈춘다.
					if not _planned:
						_planned = true
						_plan(true)
					if _route.is_empty():
						var blocked_done := goal_done
						stop()
						if blocked_done.is_valid():
							blocked_done.call()
					elif distance_to(goal) < _stuck_at - 2.0:
						_stuck_at = distance_to(goal)
						_stuck = 0.0
					else:
						_stuck += length
						if _stuck > JAM * 2.0 and not _reroute():
							var given_up := goal_done
							stop()
							if given_up.is_valid():
								given_up.call()
		if Input.is_action_just_pressed("u360_jump") and not dancing:
			jump()
	elif facing_point != Vector3.INF and distance_to(facing_point) < TALK_GAP:
		walking = _step_back(minf(SPEED * 0.6 * delta, TALK_GAP - distance_to(facing_point)))
	ahead = tangent(ahead, normal)
	if facing_point != Vector3.INF and not walking:
		# 연극 무대처럼 몸을 카메라 쪽으로 조금 돌려야 얼굴이 보인다
		var line := tangent(facing_point - normal, normal)
		var goal := line.rotated(normal, stage_turn(line.signed_angle_to(tangent(talk_lens() - normal, normal), normal)))
		heading = heading.slerp(goal, 1.0 - exp(-7.0 * delta)) if heading.angle_to(goal) < 3.0 else heading.rotated(normal, delta * 4.0)
	heading = tangent(heading, normal)
	if walking:
		_peek_left = 0.0
	hero.walk_speed = 1.15 if walking else 0.0
	_stand(delta)
	_wade(delta, walking)
	_follow(delta)
	_light_lamp(delta)


## 눌러서 걸을 때 나아갈 방향. 둥근 것(집, 바위, 시설, 서 있는 이웃)이 길을 막으면 그 곁을 스치는 쪽으로 튼다.
## 둘 사이가 좁아 지나갈 수 없으면 한 덩어리로 보고 통째로 돌아간다. 한번 고른 쪽은 길이 트일 때까지 바꾸지 않는다.
func _way_around(target: Vector3) -> Vector3:
	if _exit_left > 0.0:
		return tangent(_exit, normal)
	var straight := tangent(target - normal, normal)
	var far := normal.angle_to(target)
	var things: Array = []           ## [가운데, 벌어진 각, 떨어진 각, 곧은 길에서 벗어난 각, 가려진 반쪽 각]
	var sight := cos(minf(far, PI))
	for wall: Dictionary in walls:
		if normal.dot(wall["normal"]) >= sight:
			_add_thing(things, wall["normal"], float(wall["angle"]), 0.8, straight, target, far)
	for index: int in range(company.size()):
		_add_thing(things, company[index], _elbow(index), 0.8, straight, target, far)
	var group: Array = []
	var way := straight
	for _again: int in range(6):
		var blocker := _first_in_way(things, group, straight.signed_angle_to(way, normal))
		if blocker.is_empty():
			break
		_gather(group, things, blocker)
		# 덩어리가 가리는 왼쪽 끝과 오른쪽 끝
		var low := 0.0
		var high := 0.0
		for _pass: int in range(group.size()):
			for thing: Array in group:
				if thing[3] - thing[4] <= high and thing[3] + thing[4] >= low:
					low = minf(low, thing[3] - thing[4])
					high = maxf(high, thing[3] + thing[4])
		if high - low >= TAU:
			break
		if _side == 0:
			_side = _back if _back != 0 else (1 if high < -low else -1)
		way = straight.rotated(normal, high if _side > 0 else low)
	if group.is_empty():
		_side = 0
	return way


## 걷는데도 나아가지 못하고 있는가. 집과 이웃 사이의 막다른 틈에 들어가면 멈춰 서거나 앞뒤로 떤다.
func _is_jammed(length: float) -> bool:
	_tried += length
	_look_after -= length
	_exit_left -= length
	if _slim and not _beside_folk():
		_slim = false
	if _back != 0:
		_back_left -= length
		if _back_left <= 0.0:
			_back = 0
	if _mark == Vector3.INF or PlanetMap.radius * _mark.angle_to(normal) > JAM * 0.5:
		_mark = normal
		_tried = 0.0
	return _tried > JAM


## 끼었을 때 빠져나올 궁리를 한다. 이웃 탓이 아니면 지도를 펴서 돌아갈 길을 찾고, 다음에는 여태 돌던 쪽을 버리고 반대쪽으로 돌아 나오고,
## 그래도 끼면 둘레를 더듬는다. 더 해 볼 것이 없으면 false.
func _turn_back() -> bool:
	if distance_to(goal) < 14.0 and _push_out(goal).angle_to(goal) * PlanetMap.radius > 0.1:
		return false                  # 이웃 곁이나 집 안을 눌러 다 온 것이다. 더 다가갈 수 없는 것이지 끼인 것이 아니다
	if not _planned and not _beside_folk():
		_planned = true               # 나무가 빽빽하면 한 걸음 물러설 때마다 길이 트인 듯 보여 두 걸음 사이를 끝없이 오간다
		_plan(true)
		if not _route.is_empty():
			_side = 0
			_back = 0
			_mark = Vector3.INF
			return true
	if _side == 0 or _back != 0:
		return _feel_around()
	_side = -_side
	_back = _side                 # 한동안은 그쪽을 고집해야 같은 틈으로 다시 들어가지 않는다
	_back_left = 60.0
	_mark = Vector3.INF
	return true


## 열두 쪽으로 몇 걸음씩 가 본 셈을 해서, 멀리 나갈 수 있는 쪽 가운데 갈 곳에 가까운 쪽을 고른다.
## 모두 막혔으면 어깨를 움츠려 이웃 곁을 비집고 나온다. 춤추러 모인 이웃들은 주인공이 멀어져야 흩어지므로, 이것이 없으면 갇힌다.
func _feel_around() -> bool:
	if _look_after > 0.0 or not _beside_folk():
		return false
	_look_after = 24.0
	_mark = Vector3.INF
	var all := walls
	walls = all.filter(func(wall: Dictionary) -> bool: return PlanetMap.radius * (normal.angle_to(wall["normal"]) - float(wall["angle"])) < 18.0)
	var best := INF
	for turn: int in range(12):
		var way := tangent(ahead, normal).rotated(normal, TAU * turn / 12.0)
		var spot := normal
		for _pace: int in range(28):
			spot = _push_out((spot + tangent(way, spot) * 0.5 / PlanetMap.radius).normalized())
		if PlanetMap.radius * spot.angle_to(normal) < 8.0:
			continue
		var left := spot.angle_to(goal) if goal != Vector3.INF else 0.0
		if left < best:
			best = left
			_exit = way
			_exit_left = 12.0
	walls = all
	if best == INF:
		if _slim:
			return false
		_slim = true
		_look_after = JAM * 0.5          # 움츠린 채로 나갈 쪽을 곧 다시 더듬는다
	return true


## 이웃과 어깨가 닿아 있는가
func _beside_folk() -> bool:
	for index: int in range(company.size()):
		if normal.angle_to(company[index]) < (float(elbows[index]) if index < elbows.size() else ELBOW) / PlanetMap.radius + 0.4 / PlanetMap.radius:
			return true
	return false


## 지금 바라보고 걸을 곳. 물을 돌아가는 길이 있으면 다음 길목이고, 앞의 길목이 곧장 보이면 하나씩 건너뛴다.
func _next_stop(delta: float) -> Vector3:
	while _route.size() > 1 and distance_to(_route[0]) < 1.6:
		_route.pop_front()
	_look_wait -= delta
	if _route.size() > 1 and _look_wait <= 0.0 and not _on_ring:
		_look_wait = 0.1
		for index: int in range(mini(_route.size() - 1, 8), 0, -1):
			if _finder.is_open(normal, _route[index], walls, _planned):
				_route = _route.slice(index)
				break
	return goal if _route.is_empty() else _route[0]


## 곧은 길을 물이 가로막으면 돌아가는 길을 찾아 둔다. 물 한가운데를 눌렀으면 물가까지만 간다.
func _plan(must: bool) -> void:
	_route = []
	_on_ring = false
	if _world == null or _world.is_deep(PlanetMap.from_sphere(goal)):
		return
	if _finder == null:
		_finder = Route.new().setup(_world)
	if must:
		_route = _finder.find(normal, goal, walls, true)
	if _route.is_empty() and (must or not _finder.is_open(normal, goal)):
		_route = _finder.find(normal, goal, walls)
		if _route.is_empty() and _finder.looked < POCKET:
			_route = _walk_back()


## 나무와 물 사이 좁은 띠에서는 칸으로 나눈 길 찾기가 길을 못 본다. 걸어온 자리를 되밟아 나가다가 길이 보이는 곳부터 잇는다.
func _walk_back() -> Array:
	var back: Array = []
	for index: int in range(_crumbs.size() - 1, -1, -1):
		back.append(_crumbs[index])
		if back.size() % 3 != 0 and index != 0:
			continue
		var found: Array = _finder.find(_crumbs[index], goal, walls)
		if not found.is_empty():
			return back + found
		if _finder.looked >= POCKET:
			break                     # 트인 곳에서도 길이 없다. 정말 못 가는 곳이다
	return []


## 길목을 따라가다 걸렸다. 가는 물줄기가 칸 사이로 지나는 곳이면 그 칸을 막고 길을 다시 찾는다. 세 번까지만 해 본다.
func _reroute() -> bool:
	if _closed >= 3 or _route.is_empty() or _beside_folk():
		return false
	_closed += 1
	_finder.close((normal + tangent((_route[0] as Vector3) - normal, normal) * 3.0 / PlanetMap.radius).normalized())
	_plan(true)
	_look_wait = 1.5                  # 지름길은 듬성듬성 살피므로 가는 물줄기를 놓친다. 벗어날 때까지 길목을 하나씩 밟는다
	_stuck = 0.0
	_stuck_at = INF
	return not _route.is_empty()


## solid: 들어갈 수 없는 속(각), spare: 넉넉히 비켜 갈 틈(m). 갈 곳이 그 틈 안에 있으면 틈을 줄인다.
func _add_thing(things: Array, center: Vector3, solid: float, spare: float, straight: Vector3, target: Vector3, far: float) -> void:
	var gap := normal.angle_to(center)
	var inside := target.angle_to(center)
	if gap > far or inside < solid:
		return
	var wide := minf(solid + spare / PlanetMap.radius, maxf(inside - 0.2 / PlanetMap.radius, solid))
	things.append([center, wide, gap, straight.signed_angle_to(tangent(center - normal, normal), normal),
			asin(clampf(sin(wide) / maxf(sin(gap), 0.0001), 0.0, 1.0))])


## 그쪽으로 갈 때 가장 먼저 걸리는 것. 이미 피하기로 한 것은 뺀다.
static func _first_in_way(things: Array, group: Array, turned: float) -> Array:
	var found: Array = []
	for thing: Array in things:
		if absf(angle_difference(turned, thing[3])) < thing[4] - 0.0001 and (found.is_empty() or thing[2] < found[2]) and thing not in group:
			found = thing
	return found


## 사이로 지나갈 수 없을 만큼 붙어 있는 것을 모두 한 덩어리로 묶는다.
static func _gather(group: Array, things: Array, first: Array) -> void:
	var fresh: Array = [first]
	while not fresh.is_empty():
		var one: Array = fresh.pop_back()
		group.append(one)
		for thing: Array in things:
			if thing not in group and thing not in fresh and (one[0] as Vector3).angle_to(thing[0]) < one[1] + thing[1]:
				fresh.append(thing)


## 상대를 바라본 채로 물러선다. 막혀서 못 물러나면 false.
func _step_back(length: float) -> bool:
	var tried := _push_out((normal - tangent(facing_point - normal, normal) * length / PlanetMap.radius).normalized())
	var moved := PlanetMap.radius * normal.angle_to(tried)
	if moved < length * 0.2 or not _dry_for_talk(tried, Footprint.FEET):
		return false
	normal = tried
	heading = tangent(facing_point - normal, normal)
	return true


## 해가 지평선 아래로 내려간 쪽에서는 등불이 둘레를 비춘다. 춤출 때는 앞에서 얼굴을 비추는데, 해를 등질수록 밝다.
func _light_lamp(delta: float) -> void:
	var dark := smoothstep(0.08, -0.14, normal.dot(_world.sun_way))
	var glow := 5.2 * dark
	var behind := -tangent(ahead, normal)
	if dancing:
		behind = dance_front()
		glow = lerpf(1.5, 4.6, maxf(smoothstep(0.5, -0.5, behind.dot(_world.sun_way)), dark))
	_lamp.light_energy = lerpf(_lamp.light_energy, glow, 1.0 - exp(-3.0 * delta))
	_lamp.visible = _lamp.light_energy > 0.02 and hero.visible
	_lamp.global_position = hero.global_position + normal * SIZE * (2.2 if dancing else 3.0) + behind * SIZE * (3.4 if dancing else 1.6)


func _drop_crumb() -> void:
	var gap := INF if _crumbs.is_empty() else PlanetMap.radius * (_crumbs.back() as Vector3).angle_to(normal)
	if gap < CRUMB:
		return
	if gap > CRUMB * 4.0:
		_crumbs.clear()               # 걸어서 온 것이 아니다(놀이터, 별문, 뛰어넘기)
	_crumbs.append(normal)
	if _crumbs.size() > CRUMBS:
		_crumbs.pop_front()


func _step(way: Vector3, length: float) -> void:
	var before := normal
	heading = way
	for swing: float in [0.0, 0.9, -0.9]:
		var tried := (before + way.rotated(before, swing) * length / PlanetMap.radius).normalized()
		tried = _push_out(tried)
		var spot := PlanetMap.from_sphere(tried)
		if _world.stream_at(spot) in LEAP:
			if swing == 0.0 and _leap_over(way):
				return
			continue
		if _world.laid != null and _bars_way(before, tried):
			if swing == 0.0 and _hop_fence(way):
				return
			continue
		if not _world.is_deep(spot):
			normal = tried
			break
	var moved := PlanetMap.radius * before.angle_to(normal)
	walked += moved
	_stride += moved
	_drop_crumb()
	if _stride > 5.2 and not hero.is_hopping():
		_stride = 0.0
		_leave_print()


const FENCE := 1.5                ## 울타리에 이만큼 다가서면 뛰어넘는다(m)


## 한 걸음 더 가면 울타리에 닿는가. 울타리에서 멀어지는 걸음은 막지 않는다
func _bars_way(before: Vector3, tried: Vector3) -> bool:
	return _world.laid.blocked(tried, FENCE) and (not _world.laid.blocked(before, FENCE) or not _world.laid.blocked((before * 2.0 - tried).normalized(), FENCE - 0.02))


## 울타리는 훌쩍 뛰어넘는다. 가두지 않으려고 벽으로 만들지 않았다.
func _hop_fence(way: Vector3) -> bool:
	for reach_: int in range(3, 11):
		var there := (normal + tangent(way, normal) * reach_ / PlanetMap.radius).normalized()
		if _world.laid.blocked(there, FENCE + 0.2):
			continue
		var flat_ := PlanetMap.from_sphere(there)
		if _world.is_deep(flat_) or _world.stream_at(flat_) in LEAP or _push_out(there).angle_to(there) * PlanetMap.radius > 0.1:
			continue
		if not _crosses(normal, there):
			return false                    # 울타리를 스치며 걷는 중이다
		_leap = {"from": normal, "to": there, "t": 0.0, "seconds": 0.36 + reach_ * 0.022, "high": 3.4}
		hero.hop(0.35)
		Sfx.play("hop")
		return true
	return false


func _crosses(from: Vector3, to: Vector3) -> bool:
	return _world.laid.bars.any(func(bar: Array) -> bool: return not Lines.cross(from, to, bar[0], bar[1]).is_empty())


const LEAP: Array = ["lava", "methane"]


## 용암과 메탄은 밟지 않는다. 건너편에 디딜 땅이 있으면 훌쩍 뛰어넘는다.
func _leap_over(way: Vector3) -> bool:
	for reach_: int in range(5, 34):
		var there := (normal + tangent(way, normal) * reach_ / PlanetMap.radius).normalized()
		var flat_ := PlanetMap.from_sphere(there)
		if not _world.stream_at(flat_).is_empty() or _world.is_deep(flat_):
			continue
		var beyond := PlanetMap.from_sphere((normal + tangent(way, normal) * (reach_ + 2.5) / PlanetMap.radius).normalized())
		if _push_out(there).angle_to(there) * PlanetMap.radius > 0.1 or not _world.stream_at(beyond).is_empty():
			continue
		_leap = {"from": normal, "to": there, "t": 0.0, "seconds": 0.42 + reach_ * 0.022, "high": 3.5 + reach_ * 0.24}
		hero.hop(0.35)
		Sfx.play("hop")
		return true
	return false


func _fly_over(delta: float) -> void:
	_leap["t"] = minf(float(_leap["t"]) + delta / float(_leap["seconds"]), 1.0)
	var t: float = _leap["t"]
	normal = (_leap["from"] as Vector3).slerp(_leap["to"], t).normalized()
	ahead = tangent(ahead, normal)
	heading = tangent((_leap["to"] as Vector3) - (_leap["from"] as Vector3), normal)
	hero.walk_speed = 0.0
	_stand()
	var from_flat := PlanetMap.from_sphere(_leap["from"])
	var to_flat := PlanetMap.from_sphere(_leap["to"])
	var line := lerpf(_world.foot_at(from_flat.x, from_flat.y), _world.foot_at(to_flat.x, to_flat.y), t)
	hero.global_position = normal * (PlanetMap.radius + line + 4.0 * float(_leap["high"]) * t * (1.0 - t))
	if t >= 1.0:
		_leap = {}
		Sfx.play("land", 0.7)
		_kick(9, 0.0, 0.5)


## 얕은 강을 첨벙첨벙 건넌다
func _wade(delta: float, walking: bool) -> void:
	var now: String = _world.stream_at(flat())
	if now in WALK_ON:
		now = ""
	if now != _stream:
		_stream = now
		_splash_wait = 0.0
	if now.is_empty() or not walking or hero.is_hopping():
		return
	_splash_wait -= delta
	if _splash_wait > 0.0:
		return
	_splash_wait = 0.21
	Sfx.play("wade", 0.55)
	if Settings.value("calm"):
		return
	var right := heading.cross(normal).normalized()
	var tint: Color = _world.scenery.tint_of(now)
	for index: int in range(6):
		var out := heading.rotated(normal, TAU * index / 6.0 + randf() * 0.6) * 4.6
		_dust.puff(hero.global_position + normal * 1.35 + right * randf_range(-0.8, 0.8), out + normal * randf_range(4.5, 8.0), randf_range(0.22, 0.42), 0.5, tint, 1.2, -26.0)


## 선 자리에 등불 기둥이나 물건이 새로 섰으면 한 발 비켜선다
func step_aside() -> void:
	if _leap.is_empty():
		normal = beside_walls(normal)


## 집·바위·건물의 둥근 자리에서 밀려난다. 부드럽게 미끄러져 돌아간다.
func _push_out(way: Vector3) -> Vector3:
	way = beside_walls(way)
	var nudged := false
	for index: int in range(company.size()):
		var other: Vector3 = company[index]
		var room := _elbow(index)
		if way.dot(other) > cos(room):
			var beside := tangent(way - other, other)
			way = (other * cos(room) + beside * sin(room)).normalized()
			nudged = true
	# 이웃에게 밀려 벽 속으로 들어가지는 않는다. 이웃 곁에는 여유가 있지만 벽에는 없다.
	return beside_walls(way) if nudged else way


## 이웃 하나를 비켜 가는 각. 몸집이 큰 이웃은 더 멀리 돈다.
func _elbow(index: int) -> float:
	return (float(elbows[index]) if index < elbows.size() else ELBOW) * (SLIM if _slim else 1.0) / PlanetMap.radius


## 집, 나무, 바위 밖으로 밀어낸 자리. 붙어 있는 원 둘 사이에 끼지 않게 두 번 본다.
func beside_walls(way: Vector3) -> Vector3:
	for _pass: int in range(2):
		var moved := false
		for wall: Dictionary in walls:
			var center: Vector3 = wall["normal"]
			if way.dot(center) > float(wall["near"]):
				var angle: float = wall["angle"]
				var away := tangent(way - center, center)
				way = (center * cos(angle) + away * sin(angle)).normalized()
				moved = true
		if not moved:
			break
	return way


## 못 들어가는 자리를 등록한다. spots: [{flat, radius}]
func set_walls(spots: Array) -> void:
	walls = []
	for spot: Dictionary in spots:
		var at: Vector2 = spot["flat"]
		var angle := (float(spot["radius"]) + Footprint.FEET) / PlanetMap.radius
		walls.append({"normal": PlanetMap.normal_at(at.x, at.y), "angle": angle, "near": cos(angle)})


## 의자나 돗자리에 앉는다. middle 은 둘이 앉을 자리의 가운데. 카메라는 거의 앞에서 얼굴을 본다
func sit(seat: Transform3D, middle: Vector3, far: float) -> void:
	stop()
	perch = seat
	perch_middle = middle
	normal = seat.origin.normalized()
	heading = tangent(-seat.basis.z, normal)
	var most := -INF
	var best := far
	for near: float in [1.0, 0.8, 0.64]:
		reach = far * near
		for aside: float in [0.3, -0.3, 0.0, 0.6, -0.6, 0.9, -0.9, 1.25, -1.25]:
			var way := (-heading).rotated(normal, aside)
			var room := minf(_room_behind(way), 1.0) - absf(aside) * 0.9 - (1.0 - near) * 1.2
			if room > most:
				most = room
				ahead = way
				best = reach
				tilt = 0.14 + maxf(absf(aside) - 0.5, 0.0) * 0.4         # 옆에서 볼 때는 조금 위에서 보아야 둘 다 보인다
	reach = best
	hero.walk_speed = 0.0
	hero.seated = 1.0


## 카메라가 새 자리로 뛰지 않고 있던 자리에서 미끄러져 가게 한다
func glide() -> void:
	_snap = false


## 일어나서 그 자리에 선다
func rise(flat_: Vector2) -> void:
	if perch == null:
		return
	perch = null
	hero.seated = 0.0
	put(flat_, PlanetMap.from_sphere(normal + heading * 0.02) - flat_)
	_snap = false


## 지금 밟고 있는 방방. 없으면 빈 것
func on_mat() -> Dictionary:
	for mat: Dictionary in mats:
		if PlanetMap.radius * normal.angle_to(mat["way"]) < float(mat["radius"]):
			return mat
	return {}


func _stand(delta: float = 0.0) -> void:
	if perch != null:
		hero.global_transform = (perch as Transform3D).scaled_local(Vector3.ONE * SIZE)
		return
	var here := flat()
	var ground: Array = _world.foothold(here)
	var floor_: float = ground[1]
	# 다리 옆이나 바위턱처럼 높이가 뚝 끊긴 곳은 훌쩍 올라선 듯 부드럽게 잇는다
	if _snap or delta <= 0.0:
		_lag = 0.0
	elif absf(floor_ - _floor) > 1.3:
		_lag += _floor - floor_
	_lag = maxf(_lag, -1.0) * exp(-13.0 * delta)        # 한꺼번에 높이 올라서도 발이 1 m 넘게 묻히지는 않는다
	_floor = floor_
	var mat := on_mat()
	var lift := _pad_lift if here.length() < 10.9 else float(mat.get("high", 0.0))
	if not mat.is_empty() and hero != null and not hero.is_hopping() and not dancing and not frozen and delta > 0.0:
		hero.hop(BOUNCE, 1.05)
		bounced.emit(mat)
	var basis := Basis(Quaternion(normal, ground[0])) * PlanetMap.basis_for(normal, heading)
	var turned := hero.global_basis.orthonormalized().slerp(basis, 0.25).orthonormalized() if not _snap else basis
	hero.global_transform = Transform3D(turned * Basis.from_scale(Vector3.ONE * SIZE), normal * (PlanetMap.radius + floor_ + _lag + lift))


# ───────────────────────── 카메라 ─────────────────────────

func zoom(times: float) -> void:
	reach = clampf(reach * times, NEAREST, FARTHEST)


## 카메라만 잠깐 그 자리로 가서 보여 주고 돌아온다. 걷거나 둘러보면 곧바로 돌아온다.
func peek(way: Vector3, seconds: float = 2.1) -> void:
	if _distance > 120.0:
		return                    # 멀리 빼서 온 행성을 보고 있으면 그대로 둔다
	_peek = way
	_peek_left = seconds


func drag(by: Vector2) -> void:
	_peek_left = 0.0
	ahead = ahead.rotated(normal, -by.x * 0.005)
	tilt = clampf(tilt + by.y * 0.004, -0.02, 1.45)


func begin_talk(way: Vector3, guest: Node3D = null) -> void:
	facing_point = way
	_guest = guest
	_glance_left = 0.0
	paper = 1.0
	turn_toward(way)
	# 지금 보던 쪽에서 가까운 옆자리로 카메라를 옮긴다. 그쪽이 집이나 바위에 막혔으면 조금 비켜서거나 반대쪽으로 간다.
	var here := tangent(way - normal, normal).cross(normal).dot(ahead) <= 0.0
	var most := -INF
	for side: float in ([-1.0, 1.0] if here else [1.0, -1.0]):
		for aside: float in [0.0, 0.35, -0.35, 0.7, -0.7]:
			var turn := side * PI * 0.5 + aside
			var worth := minf(_room_beside(way, turn), 3.0) - absf(aside) * 2.4 - (0.0 if (side < 0.0) == here else 1.0)
			if worth > most:
				most = worth
				_talk_turn = turn


## 이야기 종이의 윗변이 옮겨 갔다. 움직임을 줄였으면 카메라가 미끄러지지 않고 곧바로 새 자리에서 본다.
func show_above(edge: float) -> void:
	if absf(edge - paper) < 0.01:
		return
	paper = edge
	if facing_point != Vector3.INF and Settings.value("calm"):
		_snap = true


## 이야기하다가 이웃이 가리킨 산을 잠깐 보여 준다. 산은 둥근 땅 너머에 있어서 카메라가 날아가면 어지럽다.
## 그래서 움직이지 않고 장면만 바꿨다가 돌아온다.
func glance(hill: Dictionary, seconds: float) -> void:
	if facing_point == Vector3.INF:
		return
	_glance = hill
	_glance_left = seconds
	_snap = true


## 둘 사이의 땅에서 잰 높이가 화면 어디쯤에 보이는가(0 맨 위, 1 맨 아래). far: 카메라까지의 거리, look: 바라보는 높이
static func talk_row(high: float, far: float, look: float, fov: float) -> float:
	var lean := atan((high - TALK_EYE) / far) - atan((look - TALK_EYE) / far)
	return 0.5 - 0.5 * tan(lean) / tan(deg_to_rad(fov * 0.5))


## eye 높이에 있는 카메라가 어디를 바라보아야 low 높이가 화면의 row 자리에 놓이는가
static func look_for(eye: float, low: float, far: float, row: float, fov: float) -> float:
	return eye + far * tan(atan((low - eye) / far) - atan((1.0 - 2.0 * row) * tan(deg_to_rad(fov * 0.5))))


## 종이의 윗변(edge) 위에 턱(low)부터 정수리(high)까지 담기는 자리 [카메라까지의 거리, 바라보는 높이].
## 종이가 짧으면 늘 보던 자리 그대로다. 얼굴이 덮이면 고개를 숙여 둘을 올리고, 그래도 좁으면 담길 때까지만 물러난다.
static func talk_view(edge: float, low: float, high: float, fov: float, near: float = TALK_NEAR, most: float = TALK_FAR) -> Vector2:
	var hem := edge - TALK_HEM
	if talk_row(low, near, TALK_LOOK, fov) <= hem:
		if talk_row(high, near, TALK_LOOK, fov) >= TALK_SKY:
			return Vector2(near, TALK_LOOK)
		# 비탈에서는 한쪽이 높이 서서 정수리가 잘린다. 얼굴이 종이에 닿지 않으면 고개만 든다
		var up_look := look_for(TALK_EYE, high, near, TALK_SKY, fov)
		if talk_row(low, near, up_look, fov) <= hem:
			return Vector2(near, up_look)
	var far := near
	while far < most and talk_row(high, far, look_for(TALK_EYE, low, far, hem, fov), fov) < TALK_SKY:
		far += 0.5
	return Vector2(far, look_for(TALK_EYE, low, far, hem, fov))


## 폴짝 뛴 정수리(peak)까지 담기는 자리. 몸이 가벼운 별에서는 높이 떠서 얼굴이 통째로 잘린다. 뛸 때마다 따라 움직이면 어지러우니 이야기하는 내내 비워 둔다.
## 그러느라 얼굴이 작아지지는 않게 조금만 물러나고, 종이가 긴 편지를 읽을 때는 비워 두지 않는다.
static func talk_room(edge: float, low: float, high: float, peak: float, fov: float, near: float = TALK_NEAR) -> Vector2:
	var seen := talk_view(edge, low, high, fov, near)
	return seen if edge < TALK_LONG else talk_view(edge, low, peak, fov, near, maxf(seen.x, near * TALK_BACK))


## 이야기하는 둘 가운데 낮은 쪽의 턱, 높은 쪽의 정수리, 뛰었을 때 가장 높은 정수리(middle 에서 잰 높이, m)
func _faces(middle: Vector3, up: Vector3) -> Vector3:
	var low := INF
	var high := -INF
	var peak := -INF
	for one: Node3D in [hero, _guest]:
		if is_instance_valid(one):
			var foot := (one.global_position - middle).dot(up)
			var size := one.global_basis.x.length()
			low = minf(low, foot + size * one.chin())
			high = maxf(high, foot + size * one.crown())
			peak = maxf(peak, foot + size * (one.crown() + one.spring()))
	return Vector3(low, high, peak)


## 이야기할 때는 카메라를 더 움직이지 않고 두 사람이 각자 뛸 수 있는 높이를 잰다.
## 비탈에서 몸이 기울거나 한쪽이 더 가까워도, 인형의 발에서 위로 뻗은 선이 화면 윗변에 닿는 곳까지다.
func cheer_in_view(doll: Node3D, seconds: float) -> void:
	var here := camera.global_transform.affine_inverse() * doll.global_transform
	var slope := tan(deg_to_rad(camera.fov * 0.5)) * (1.0 - 2.0 * TALK_SKY)
	var room := -here.origin.z * slope - here.origin.y
	var step := here.basis.y.y + here.basis.y.z * slope
	doll.cheer(seconds, room / step if step > 0.0 else INF)


## 상대를 보던 몸을 카메라 쪽으로 얼마나 돌릴지. to_eye 는 상대 쪽에서 카메라 쪽까지의 각도.
## 카메라가 등 뒤쪽에 있으면 더 돌려서 적어도 옆얼굴은 보이게 한다.
static func stage_turn(to_eye: float) -> float:
	return signf(to_eye) * maxf(absf(to_eye) * 0.45, absf(to_eye) - 0.95)


## 이야기할 때 카메라가 있는 쪽의 자리. 이웃도 이쪽으로 몸을 조금 돌린다
func talk_lens() -> Vector3:
	var middle := (normal + facing_point).normalized()
	return (middle + tangent(facing_point - normal, middle).rotated(middle, _talk_turn) * 25.0 / PlanetMap.radius).normalized()


## 이야기하는 둘과 카메라 사이가 가장 가까운 벽에서 얼마나 떨어졌는가
func _room_beside(way: Vector3, turn: float) -> float:
	var middle := (normal + way).normalized()
	var eye := (middle + tangent(way - normal, middle).rotated(middle, turn) * 25.0 / PlanetMap.radius).normalized()
	var room := 99.0
	for from: Vector3 in [normal, middle, way]:
		for part: float in [0.16, 0.3, 0.5, 0.7, 0.85, 1.0]:
			var spot := from.slerp(eye, part)
			# 낮은 난간도 발 앞에 바짝 붙으면 둘을 가린다. 카메라에 가까워진 난간은 내려다보인다.
			if part <= 0.5 and not _world.scenery.bridges.is_empty():
				var gap: float = _world.scenery.off_bridge(PlanetMap.from_sphere(spot))
				if gap < Footprint.FEET:
					room = minf(room, -SIZE)
			for wall: Dictionary in walls:
				room = minf(room, PlanetMap.radius * (spot.angle_to(wall["normal"]) - float(wall["angle"])))
			for shade: Vector3 in shades:
				room = minf(room, PlanetMap.radius * spot.angle_to(shade) - SHADE)
	for hill: Dictionary in _world.scenery.hills:
		room = minf(room, PlanetMap.radius * eye.angle_to(hill["way"]) - float(hill["radius"]) * 0.8)
	return room


## 춤출 때 카메라를 둘 쪽을 고른다. 나무와 집에 가리지 않는 쪽 가운데, 지금 보던 쪽에서 가깝고
## 가장 가까운 이웃(way)이 옆에 서게 되는 쪽이다.
func begin_dance(way: Vector3 = Vector3.INF, crowd: Array = []) -> void:
	dancing = true
	troupe = []
	var beside := tangent(way - normal, normal) if way != Vector3.INF else Vector3.ZERO
	var most := -INF
	for step: int in range(16):
		var turn := step * TAU / 16.0
		var out := (-tangent(ahead, normal)).rotated(normal, turn)
		var worth := minf(_sight(out, crowd), 4.0) - 1.6 * absf(out.dot(beside)) - 0.9 * absf(wrapf(turn, -PI, PI)) / PI - (1.8 if _rail_before(out) else 0.0)
		if worth > most:
			most = worth
			_front = out


## out 쪽에 둔 카메라와 춤추는 자리 사이가 가장 가까운 벽에서 얼마나 떨어졌는가
func _sight(out: Vector3, crowd: Array = []) -> float:
	var right := out.cross(normal)
	var eye := (normal + out * 27.0 / PlanetMap.radius).normalized()
	var room := 99.0
	for beside: float in [0.0, DANCE_GAP, -DANCE_GAP]:
		var there := (normal + right * beside / PlanetMap.radius).normalized()
		for step: int in range(6):
			var spot := there.slerp(eye, step / 5.0)
			if beside == 0.0:
				for friend: Vector3 in crowd:
					# 카메라 앞에 선 친구는 가까울수록 크게 가린다
					room = minf(room, PlanetMap.radius * spot.angle_to(friend) - 2.0 - 5.0 * step / 5.0)
			for wall: Dictionary in walls:
				room = minf(room, PlanetMap.radius * (spot.angle_to(wall["normal"]) - float(wall["angle"])) + (0.0 if beside == 0.0 else 1.5))
			for shade: Vector3 in shades:
				room = minf(room, PlanetMap.radius * spot.angle_to(shade) - SHADE)
			for hill: Dictionary in _world.scenery.hills:
				room = minf(room, PlanetMap.radius * spot.angle_to(hill["way"]) - float(hill["radius"]) * 0.9)
	return room


## out 쪽 카메라 앞에 다리가 놓였는가. 난간은 낮아도 구르는 발을 가린다. 다리 위에서 추면 어느 쪽이든 같다.
func _rail_before(out: Vector3) -> bool:
	if _world.scenery.on_bridge(PlanetMap.from_sphere(normal)) > -999.0:
		return false
	var right := out.cross(normal)
	var eye := (normal + out * 27.0 / PlanetMap.radius).normalized()
	for beside: float in [0.0, DANCE_GAP, -DANCE_GAP]:
		var there := (normal + right * beside / PlanetMap.radius).normalized()
		for step: int in range(1, 9):
			if _world.scenery.on_bridge(PlanetMap.from_sphere(there.slerp(eye, step / 9.0))) > -999.0:
				return true
	return false


func end_dance() -> void:
	dancing = false
	troupe = []


## 춤추는 이들이 볼 쪽(카메라가 있는 쪽)
func dance_front() -> Vector3:
	return tangent(_front, normal)


## 걸어갈 수 있는 자리인가. 물, 집, 바위를 피한다.
func can_stand(way: Vector3) -> bool:
	return not _world.is_wet(PlanetMap.from_sphere(way)) and walls.all(func(wall: Dictionary) -> bool: return way.angle_to(wall["normal"]) > float(wall["angle"]))


## 두 자리 사이의 길목들. 길이 없으면 빈 배열
func find_way(from: Vector3, to: Vector3) -> Array:
	if _finder == null:
		_finder = Route.new().setup(_world)
	return [to] if _finder.is_open(from, to, walls, true) else _finder.find(from, to, walls, true)


func end_talk() -> void:
	if facing_point == Vector3.INF:
		return
	facing_point = Vector3.INF
	_guest = null
	close_up = false
	_close = 0.0
	_snap = _snap or _glance_left > 0.0
	_glance_left = 0.0
	ahead = _open_side(tangent(heading, normal))


## 놀이나 별 보기처럼 다른 카메라를 쓰다 돌아왔을 때, 곧바로 제자리에서 다시 본다.
func look_again() -> void:
	ahead = _open_side(tangent(heading, normal))
	_snap = true


## 지금 보는 쪽에서, 주인공과 뒤에 선 카메라 사이가 가장 가까운 벽에서 얼마나 떨어졌는가(m)
func room_behind() -> float:
	return _room_behind(ahead)


## 바라던 쪽에서 가장 조금 돌려서, 뒤에 선 카메라가 집이나 산에 가리지 않는 쪽
func _open_side(want: Vector3) -> Vector3:
	var best := want
	var most := -INF
	for step: int in [0, 1, -1, 2, -2, 3, -3, 4, -4, 5, -5, 6]:
		var way := want.rotated(normal, step * PI / 6.0)
		var room := _room_behind(way)
		if room >= 1.5:
			return way
		if room > most:
			most = room
			best = way
	return best


## 카메라가 way 쪽을 볼 때, 주인공과 카메라 사이가 가장 가까운 벽에서 얼마나 떨어졌는가
func _room_behind(way: Vector3) -> float:
	var room := 99.0
	var far := minf(reach, 90.0) * cos(tilt)
	for share: float in [0.3, 0.5, 0.75, 1.0]:
		var spot := (normal - way * far * share / PlanetMap.radius).normalized()
		for wall: Dictionary in walls:
			room = minf(room, PlanetMap.radius * (spot.angle_to(wall["normal"]) - float(wall["angle"])))
		for hill: Dictionary in _world.scenery.hills:
			room = minf(room, PlanetMap.radius * spot.angle_to(hill["way"]) - float(hill["radius"]) * 0.6)
	return room


func _follow(delta: float) -> void:
	if not held.is_empty():
		camera.look_at_from_position(held["eye"], held["at"], held["up"])
		_snap = true
		return
	_distance = lerpf(_distance, reach, 1.0 - exp(-8.0 * delta))
	var up := normal
	var eye: Vector3
	var at: Vector3
	var quick := 11.0
	if facing_point != Vector3.INF:
		var facing_flat := PlanetMap.from_sphere(facing_point)
		var other_high: float = _world.height_at(facing_flat.x, facing_flat.y)
		var other: Vector3 = facing_point * (PlanetMap.radius + other_high)
		_close = lerpf(_close, 1.0 if close_up and not Settings.value("calm") else 0.0, 1.0 - exp(-0.9 * delta))
		var middle: Vector3 = hero.global_position.lerp(other, 0.5 + 0.13 * _close)
		var line := tangent(other - hero.global_position, up)
		var side := line.rotated(up, _talk_turn).normalized()
		# 아래쪽에 종이가 펼쳐지므로 두 인형이 화면 위쪽에 오도록 낮은 곳을 바라본다.
		var faces := _faces(middle, up)
		var seen := talk_room(paper, faces.x, faces.y, faces.z, camera.fov, TALK_NEAR * (1.0 - 0.2 * _close))
		eye = middle + side * seen.x + up * TALK_EYE
		at = middle + up * seen.y
		quick = 4.5
		var away := _glance_left > 0.0
		_glance_left -= delta
		if away and _glance_left <= 0.0:
			_snap = true               # 다 보았으면 곧바로 둘에게 돌아온다
		elif away:
			# 둘이 있는 쪽에서 본 산. 꼭대기만 한 높이에서 보아야 하늘을 등지고 산의 모양이 드러난다
			up = _glance["way"]
			var there := PlanetMap.from_sphere(up)
			var far := float(_glance["radius"]) * GLANCE_FAR
			var foot: Vector3 = up * (PlanetMap.radius + _world.height_at(there.x, there.y) - float(_glance["high"]))
			eye = foot + tangent(normal - up, up).normalized() * far + up * (float(_glance["high"]) + 2.0)
			at = foot + up * look_for(float(_glance["high"]) + 2.0, float(_glance["high"]) * 0.5, far, minf(paper, 0.9) * 0.62, camera.fov)
	elif dancing:
		var front := dance_front()
		var right := front.cross(up)
		var low := 0.0
		var high := 0.0
		for other: Vector3 in troupe:
			var off := (other - normal).dot(right) * PlanetMap.radius
			low = minf(low, off)
			high = maxf(high, off)
		at = hero.global_position + right * (low + high) * 0.5
		# 아래쪽에 춤판 종이가 있으므로 발이 화면 가운데쯤 오게 한다
		# 몸이 가벼운 곳에서는 높이 떠오르므로, 머리가 위쪽 알림에 닿지 않게 조금 올려다보고 물러난다
		var floaty := clampf(1.0 - hero.gravity_scale, 0.0, 1.0)
		eye = at + front * (22.0 + (high - low) * 0.62 + 3.0 * floaty) + up * SIZE * (1.6 + 0.3 * floaty)
		at += up * SIZE * (0.72 + 0.42 * floaty)
		quick = 4.0
	elif _peek_left > 0.0:
		_peek_left -= delta
		up = _peek
		var there := PlanetMap.from_sphere(_peek)
		var back := tangent(normal - _peek, _peek)
		at = _peek * (PlanetMap.radius + _world.height_at(there.x, there.y) + 5.0)
		eye = at + back * 38.0 + _peek * 15.0
		at += (-back).cross(_peek).normalized() * 9.0          # 오른쪽에는 기지 종이가 펼쳐져 있다
		quick = 5.5
	else:
		var forward := tangent(ahead, up)
		at = hero.global_position + up * SIZE * 1.55 if perch == null else perch_middle + up * SIZE * 0.95
		eye = at + (-forward * cos(tilt) + up * sin(tilt)) * _distance
		# 멀리 빼면 행성 한가운데를 바라봐서 행성 전체가 보인다.
		at = at.lerp(Vector3.ZERO, smoothstep(240.0, 620.0, _distance))
	var spot := PlanetMap.from_sphere(eye)
	var floor_: float = PlanetMap.radius + _world.height_at(spot.x, spot.y) + 2.4
	if eye.length() < floor_:
		eye = eye.normalized() * floor_
	if facing_point == Vector3.INF and _distance < 200.0 and _peek_left <= 0.0:
		eye += up * _over_hills(eye)
	if _snap:
		_eye = eye
		_at = at
		_up = up
		_snap = false
	else:
		var ease_ := 1.0 - exp(-quick * delta)
		_eye = _eye.lerp(eye, ease_)
		_at = _at.lerp(at, ease_)
		_up = _up.lerp(up, ease_).normalized()
		# 먼 자리로 곧장 가다가 둥근 땅속을 지나지 않게 한다
		var under := PlanetMap.from_sphere(_eye)
		_eye = _eye.normalized() * maxf(_eye.length(), PlanetMap.radius + _world.height_at(under.x, under.y) + 2.4)
	_raised = lerpf(_raised, raise, 1.0 - exp(-7.0 * delta))
	var jolt := Vector3.ZERO
	if shake > 0.01:
		var beat := Time.get_ticks_msec() * 0.001
		jolt = Vector3(sin(beat * 71.0), sin(beat * 59.0 + 1.3), sin(beat * 83.0 + 2.1)) * shake
	camera.look_at_from_position(_eye + jolt, _at + _up * _raised + jolt * 0.4, _up)


## 주인공과 카메라 사이로 산이 끼어들면 그만큼 카메라를 들어 올린다
func _over_hills(eye: Vector3) -> float:
	var head_ := hero.global_position + normal * SIZE * 1.4
	var need := 0.0
	for step: int in range(1, 7):
		var share := step / 7.0
		var middle := head_.lerp(eye, share)
		var here := PlanetMap.from_sphere(middle)
		var over: float = PlanetMap.radius + _world.height_at(here.x, here.y) + 1.6 - middle.length()
		if over > 0.0:
			need = maxf(need, over / share)
	return minf(need, 60.0)


# ───────────────────────── 발자국 ─────────────────────────

func _build_prints(color: Color) -> void:
	var points := PackedVector3Array()
	var shades := PackedColorArray()
	for index: int in range(12):
		var a := TAU * index / 12.0
		var b := TAU * (index + 1) / 12.0
		points.append_array([Vector3.ZERO, Vector3(cos(a) * 0.62, 0, sin(a)), Vector3(cos(b) * 0.62, 0, sin(b))])
		shades.append_array([Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.55)])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_COLOR] = shades
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_prints = MultiMesh.new()
	_prints.transform_format = MultiMesh.TRANSFORM_3D
	_prints.mesh = mesh
	_prints.instance_count = PRINTS if keep_prints else 46
	_prints.visible_instance_count = 0
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.vertex_color_use_as_albedo = true
	paint.albedo_color = Color(color, 0.42)
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	var node := MultiMeshInstance3D.new()
	node.multimesh = _prints
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3.ONE * -200.0, Vector3.ONE * 400.0)
	add_child(node)


## 발밑에서 먼지 덩이를 폴싹 일으킨다.
func _kick(count: int, side: float, size: float) -> void:
	if not hero.visible or Settings.value("calm"):
		return
	var right := heading.cross(normal).normalized()
	for index: int in range(count):
		var way := right * side - heading * 1.6 if count == 1 else heading.rotated(normal, TAU * index / count) * 5.0
		_dust.puff(hero.global_position + right * side * 0.7 + normal * 0.25, way + normal * 1.6, size * randf_range(0.8, 1.3), 0.42, _dust_color, 2.4, 0.0)


## 제자리에서 땅을 쿵 굴러 둘레로 먼지를 일으킨다.
func stamp_ground() -> void:
	_kick(9, 0.0, 1.25)


func _leave_print() -> void:
	var here := flat()
	if here.length() < 12.0 or not _stream.is_empty() or _world.scenery.on_bridge(here) > -500.0:
		return
	_left_foot = not _left_foot
	var side := heading.cross(normal).normalized() * (0.85 if _left_foot else -0.85)
	var way := (normal + side / PlanetMap.radius).normalized()
	var spot := PlanetMap.from_sphere(way)
	# 땅 기울기에 맞춰 눕힌다.
	var high: float = _world.foot_at(spot.x, spot.y)
	var fore := (way + heading * 1.4 / PlanetMap.radius).normalized()
	var fore_spot := PlanetMap.from_sphere(fore)
	var side_way := (way + side.normalized() * 1.4 / PlanetMap.radius).normalized()
	var side_spot := PlanetMap.from_sphere(side_way)
	var origin := way * (PlanetMap.radius + high)
	var forward: Vector3 = (fore * (PlanetMap.radius + _world.foot_at(fore_spot.x, fore_spot.y)) - origin).normalized()
	var across: Vector3 = (side_way * (PlanetMap.radius + _world.foot_at(side_spot.x, side_spot.y)) - origin).normalized()
	var up: Vector3 = forward.cross(across).normalized()
	if up.dot(way) < 0.0:
		up = -up
	_prints.set_instance_transform(_print_count % _prints.instance_count, Transform3D(Basis(forward.cross(up).normalized(), up, -forward), origin + up * 0.14))
	_print_count += 1
	_prints.visible_instance_count = mini(_print_count, _prints.instance_count)
