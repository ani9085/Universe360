extends Node
## 춤판. 주인공이 춤추면 곁의 이웃과 길동무가 따라 춘다. 아직 모르는 춤이면 이웃이 먼저 보여 주고, 여덟 박을 함께 추면 배운다.
## 가만히 있는 동안의 딴청(둘러보기, 콧노래, 꾸벅꾸벅)도 여기서 본다.

const PlanetMap := preload("res://scenes/surface/planet_projection.gd")
const Dances := preload("res://src/content/dances.gd")
const Schema := preload("res://src/contracts/schema.gd")
const Settings := preload("res://src/ui/settings.gd")
const DanceSheet := preload("res://scenes/ui/dance_sheet.gd")
const Beat := preload("res://src/ui/beat.gd")
const Sfx := preload("res://src/ui/sfx.gd")

const NEAR := 32.0             ## 이 안의 이웃이 달려와 함께 춘다(m)
const PASS := 5.2             ## 이웃이 달려오며 주인공에게서 떨어져 지나갈 거리(m)
const SWING := 2.0            ## 춤추는 이웃의 팔과 꼬리가 닿지 않게 비워 둘 거리(m)
const ON_BEAT := 0.24          ## 박에서 이만큼 안에 치면 딱 맞은 것이다(박). 88 bpm 에서 0.16초쯤
const SHOW_AFTER := 1.2        ## 주인공이 추기 시작하고 이웃이 나설 때까지(초)
const FOLLOW_AFTER := 1.9      ## 이웃이 보여 주고 주인공이 따라 출 때까지
const LESSON := 8              ## 배우는 데 드는 박
const LOOK_BACK: Dictionary = {"happy": "happy", "love": "love", "wow": "surprise", "wink": "wink", "oops": "curious", "teary": "love"}      ## 주인공의 표정에 이웃이 짓는 표정
const TELL_EVERY := 4.0        ## 춤추는 동안 친구들에게 되풀이해 알리는 사이(초). 늦게 온 친구도 보게 한다

var id := ""                   ## 주인공이 추는 춤. 비었으면 안 춤
var lesson := ""               ## 배우는 중이면 watch → follow

var _view: Node3D
var _main: Node
var _place := ""
var _sheet: Control
var _time := 0.0
var _joined: Dictionary = {}   ## 이웃 번호 → 함께 추는 춤
var _from := 0.0               ## 따라 추기 시작한 박
var _half := 0
var _face := ""
var _answer_in := -1.0
var _hit_at := -1              ## 마지막으로 친 박. 한 박에 한 번만 센다
var _streak := 0               ## 잇달아 딱 맞춘 박
var _hits := 0                 ## 배우는 동안 맞춘 박
var _tell_in := 0.0
var _called := false           ## 이웃들을 불렀는지
var _still := 0.0              ## 주인공이 가만히 선 시간
var _idle := 0


func setup(view: Node3D, main: Node, place: String) -> void:
	_view = view
	_main = main
	_place = place


# ───────────────────────── 추기 시작하고 그만두기 ─────────────────────────

## G: 춤판을 열거나, 이미 추고 있으면 다음 춤으로 넘어간다. with: 함께 추자고 부른 이웃
func open(with: int = -1) -> void:
	if _covered():
		stop()
	if not id.is_empty():
		next(1)
		return
	wake()
	var walker: Node3D = _view.walker
	walker.stop()
	_time = SHOW_AFTER - 0.4 if with >= 0 else 0.0
	_called = false
	_streak = 0
	walker.begin_dance(_beside(), _view.crew.ways() if _view.crew != null else [])
	_joined = {}
	lesson = ""
	_face = ""
	_half = int(floorf(Beat.now() * 2.0))
	_sheet = DanceSheet.new()
	_sheet.setup_dance(_main, _view.hero_look())
	_sheet.wants_next.connect(next)
	_sheet.wants_face.connect(feel)
	_sheet.wants_beat.connect(strike)
	_main.open_sheet(_sheet, false)
	_strike(known()[0])


func next(step: int) -> void:
	if id.is_empty() or not lesson.is_empty() or _learning():
		return
	var all := known()
	_strike(all[posmod(all.find(id) + step, all.size())])


## 그만 춘다. 종이가 닫히거나, 걷거나, 이야기를 시작하면 불린다.
func stop() -> void:
	if id.is_empty():
		return
	id = ""
	lesson = ""
	_answer_in = -1.0
	var hero: Node3D = _view.walker.hero
	hero.stop_dance()
	hero.relax()
	_view.walker.end_dance()
	_view.folk.dismiss()
	for number: int in _joined:
		var node: Node3D = _view.folk.people[number]["node"]
		node.stop_dance()
		node.feel("happy", 2.4)
	_joined = {}
	for friend: Dictionary in _view.friends():
		friend["node"].stop_dance()
	_main.link.move(-1, -1)
	_sheet = null


## 춤 종이가 다른 종이에 밀려났는가(추다가 우표첩이나 기지 종이를 폈다). 밀려난 종이는 이미 없으므로 부르지 않고 그만 춘다
func _covered() -> bool:
	return not id.is_empty() and _main.sheet() != _sheet


## 아는 춤: 이곳의 춤(배웠으면), 내 춤, 그 밖에 배운 춤
func known() -> Array:
	var state: Dictionary = _main.session.state()
	var out: Array = Dances.learnt(state)
	var here := Dances.of_place(_place)
	var own: String = _main.session.hero_id()
	if here in out:
		out.erase(here)
		return [here, own] + out
	return [own] + out


## 이곳의 춤을 아직 배우지 않았고, 곁에 가르쳐 줄 이웃이 있는가
func _learning() -> bool:
	return lesson.is_empty() and _can_learn() and not _near().is_empty()


func _can_learn() -> bool:
	return not Dances.of_place(_place).is_empty() and not Schema.bond_of(_main.session.state(), _place)["danced"]


func _near() -> Array:
	return _view.folk.people.filter(func(person: Dictionary) -> bool: return _view.walker.distance_to(_view.folk.way_of(person["index"])) < NEAR)


## 함께 출 채비가 된 이웃들. 부르기 전에는 비어 있다.
func _here() -> Array:
	return _view.folk.people.filter(func(person: Dictionary) -> bool: return _view.folk.has_come(person["index"]))


## 이웃들이 주인공의 양옆과 뒤로 달려온다. 올 길이 없으면(다리 위, 물 건너) 그 자리에서 춘다.
func _summon() -> void:
	_called = true
	var walker: Node3D = _view.walker
	var front: Vector3 = walker.dance_front()
	var right: Vector3 = front.cross(walker.normal)
	# 누워서 추는 춤은 머리와 발이 옆으로 뻗으므로 더 떨어져 선다
	var lying: bool = Dances.LYING in [Dances.of_place(_place), id]
	var gap: float = walker.DANCE_GAP * (1.4 if lying else 1.0)
	var near := _near()
	near.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return walker.distance_to(_view.folk.way_of(a["index"])) < walker.distance_to(_view.folk.way_of(b["index"])))
	var spots: Array = []
	for place: Vector2 in [Vector2(gap, 0.0), Vector2(-gap, 0.0), Vector2(gap * 0.6, -6.5), Vector2(-gap * 0.6, -6.5), Vector2(gap * 1.8, -2.0), Vector2(-gap * 1.8, -2.0), Vector2(0.0, -9.0), Vector2(gap, -13.0), Vector2(-gap, -13.0)]:
		if not lying and place.y < -8.0:
			break
		var spot: Vector3 = (walker.normal + (right * place.x + front * place.y) / PlanetMap.radius).normalized()
		if walker.can_stand(spot) and (not lying or _can_lie(spot, right)):
			# 나무나 집에 바짝 붙은 자리는 돌면서 꼬리와 팔이 스치므로 뒤로 미룬다
			var roomy: bool = walker.walls.all(func(wall: Dictionary) -> bool: return (spot.angle_to(wall["normal"]) - float(wall["angle"])) * PlanetMap.radius > SWING)
			spots.append([spot, (0.0 if spots.size() < 2 else 14.0) + (0.0 if roomy else 12.0)])
	for person: Dictionary in near:
		var here: Vector3 = _view.folk.way_of(person["index"])
		spots.sort_custom(func(a: Array, b: Array) -> bool: return PlanetMap.radius * here.angle_to(a[0]) + a[1] < PlanetMap.radius * here.angle_to(b[0]) + b[1])
		var route := _route_to(here, spots, front, PASS * (1.4 if lying else 1.0))
		if route.is_empty() and lying and walker.distance_to(here) < gap:
			# 곁에 선 채로 누우면 춤추는 내내 겹친다. 다리 위처럼 설 자리가 없으면 제 쪽으로 물러난다
			var away: Vector3 = (here - walker.normal).slide(walker.normal).normalized()
			var back: Array = [0.0, 0.4, -0.4, 0.8, -0.8, 1.2, -1.2].map(func(turn: float) -> Array: return [(walker.normal + away.rotated(walker.normal, turn) * gap / PlanetMap.radius).normalized(), 0.0]) \
					.filter(func(spot: Array) -> bool: return walker.can_stand(spot[0]))
			route = _route_to(here, back, front, 0.0)
		if route.is_empty() and lying and not walker.troupe.is_empty() and not _can_lie(here, right):
			continue                       # 집에 바짝 붙어 누우면 집 속에 묻힌다. 이 이웃은 구경만 한다
		walker.troupe.append(route.back() if not route.is_empty() else here)
		_view.folk.summon(person["index"], route)
		person["node"].feel("surprise", 0.9)
	if not near.is_empty():
		Sfx.play("friend")


## 남은 자리 가운데 가까운 곳까지 가는 길. 고른 자리는 목록에서 뺀다. room: 춤추는 이에게서 이만큼 떨어져 지나간다(0 이면 따지지 않는다)
func _route_to(here: Vector3, spots: Array, front: Vector3, room: float) -> Array:
	var walker: Node3D = _view.walker
	for spot: Array in spots:
		var route := round_dancer(here, walker.find_way(here, spot[0]), walker.normal, front, walker.can_stand, room)
		if not route.is_empty():
			spots.erase(spot)
			return route
	return []


## 부름을 받고 오는 길이 춤추는 이를 꿰뚫으면, 그 등 뒤로 둘레를 따라 돌아온다. 반대편 옆자리로 오던 이웃이 주인공의 몸속을 지나갔다(2026-12-31).
## 돌아올 길이 없으면 빈 길을 돌려준다
static func round_dancer(from: Vector3, route: Array, dancer: Vector3, front: Vector3, can_stand: Callable, room: float = PASS) -> Array:
	var out: Array = []
	var here := from
	for next: Vector3 in route:
		var best := INF
		for part: int in range(1, 12):
			best = minf(best, here.slerp(next, part / 12.0).angle_to(dancer))
		if best * PlanetMap.radius < room and next.angle_to(dancer) * PlanetMap.radius > room:
			var arc := _arc(here, next, dancer, front, can_stand, room * 1.35)
			if arc.is_empty():
				arc = _arc(here, next, dancer, front, can_stand, room * 1.1)
			if arc.is_empty():
				return []                   # 집과 나무에 막혀 돌아갈 수 없다. 다른 자리를 고른다
			out.append_array(arc)
		out.append(next)
		here = next
	return out


## 춤추는 이의 둘레를 45도 안쪽의 걸음으로 도는 길목들. 앞(카메라 쪽)을 지나지 않는 쪽이 먼저이고, 설 수 없는 곳이 있으면 반대로 돈다
static func _arc(from: Vector3, to: Vector3, dancer: Vector3, front: Vector3, can_stand: Callable, far: float) -> Array:
	var start := (from - dancer).slide(dancer).normalized()
	var turn := start.signed_angle_to((to - dancer).slide(dancer).normalized(), dancer)
	var ahead := start.signed_angle_to(front.slide(dancer).normalized(), dancer)
	var other := turn - signf(turn) * TAU
	var ways: Array = [turn, other] if absf(turn) < 0.9 or not (signf(ahead) == signf(turn) and absf(ahead) < absf(turn)) else [other, turn]
	for way: float in ways:
		var count := ceili(absf(way) / (PI / 4.0))
		var spots: Array = []
		for step: int in range(1, count):
			spots.append((dancer + start.rotated(dancer, way * step / count) * far / PlanetMap.radius).normalized())
		if spots.all(can_stand):
			return spots
	return []


## 옆으로 누워 구를 자리가 있는가. 머리와 발이 뻗는 양옆 7 m 를 본다.
func _can_lie(spot: Vector3, right: Vector3) -> bool:
	return [-7.0, -3.5, 3.5, 7.0].all(func(far: float) -> bool: return _view.walker.can_stand((spot + right * far / PlanetMap.radius).normalized()))


## 가장 가까이 선 이웃의 자리
func _beside() -> Vector3:
	var best := Vector3.INF
	for person: Dictionary in _near():
		var way: Vector3 = _view.folk.way_of(person["index"])
		if best == Vector3.INF or _view.walker.distance_to(way) < _view.walker.distance_to(best):
			best = way
	return best


func _strike(dance: String) -> void:
	id = dance
	var hero: Node3D = _view.walker.hero
	hero.dance(dance)
	if _face.is_empty():
		hero.feel("hum", 1.0e9)
	for number: int in _joined:
		_joined[number] = ""               # 이웃들도 한 박 뒤에 따라 바꾼다
	if lesson.is_empty():
		_time = minf(_time, SHOW_AFTER - 0.8)
	_sheet.show_dance(dance, "hint" if _can_learn() and _near().is_empty() else "")
	_tell()


# ───────────────────────── 매 프레임 ─────────────────────────

func update(delta: float) -> void:
	if _covered():
		stop()
	if id.is_empty():
		_idle_about(delta)
		return
	var walker: Node3D = _view.walker
	if walker.hero.walk_speed > 0.05:
		_main.close_sheet()                # 걸으면 그만 춘다
		return
	_time += delta
	_play_beat()
	if Input.is_action_just_pressed("u360_jump"):
		strike()
	if not _called and _time > SHOW_AFTER:
		_summon()
	var near := _here()
	_face_camera(near, delta)
	if lesson == "watch":
		if _time > FOLLOW_AFTER:
			lesson = "follow"
			_from = ceilf(Beat.now())
			_hits = 0
			id = Dances.of_place(_place)
			walker.hero.dance(id)
			walker.hero.feel("hum", 1.0e9)
			_tell()
	elif lesson == "follow":
		for person: Dictionary in near:
			if not _joined.has(person["index"]):
				_joined[person["index"]] = id
				person["node"].dance(id)
		var beats := Beat.now() - _from
		_sheet.show_steps(clampi(int(floorf(beats)) + 1, 0, LESSON))
		if beats >= LESSON:
			_learn(near)
	elif _time > SHOW_AFTER:
		if _can_learn():
			if not near.is_empty():
				_show_ours(near)
		else:
			_join(near)
	if _answer_in > 0.0:
		_answer_in -= delta
		if _answer_in <= 0.0 and lesson.is_empty() and not _face.is_empty():
			for person: Dictionary in near:
				person["node"].feel(LOOK_BACK[_face], 2.6)
	for friend: Dictionary in _view.friends():
		if friend["node"].dancing() != id and friend["node"].walk_speed < 0.05:
			friend["node"].dance(id)
			friend["node"].feel("hum", 1.0e9 if lesson.is_empty() else 3.0)
	if lesson != "watch" and walker.hero.feeling().is_empty():
		walker.hero.feel("hum", 1.0e9)
	for number: int in _joined:
		var node: Node3D = _view.folk.people[number]["node"]
		if node.feeling().is_empty() and lesson.is_empty():
			node.feel("happy", 1.0e9)
	_tell_in -= delta
	if _tell_in <= 0.0:
		_tell()


## 이웃이 깜짝 놀랐다가 이곳의 춤을 보여 준다. 주인공은 멈춰서 구경한다.
func _show_ours(near: Array) -> void:
	lesson = "watch"
	_time = 0.0
	var dance := Dances.of_place(_place)
	for person: Dictionary in near:
		person["node"].dance(dance)
		_joined[person["index"]] = dance
	_view.walker.hero.stop_dance()
	_view.walker.hero.feel("curious", FOLLOW_AFTER)
	_sheet.show_dance(dance, "watch")


func _learn(near: Array) -> void:
	var dance := id
	lesson = ""
	_time = 0.0
	_face = ""
	_main.session.dispatch({"type": "DANCE", "place_id": _place})
	_view.walker.hero.feel("wow", 2.6)
	for person: Dictionary in near:
		person["node"].feel("love", 3.0)
	_sheet.show_dance(dance, "learnt", _hits)
	_sheet.mark_face(-1)


func _join(near: Array) -> void:
	var number := 0
	for person: Dictionary in near:
		if _joined.get(person["index"], "") != id and _time > SHOW_AFTER + number * 0.3:
			var ours := id == Dances.of_place(_place)
			person["node"].dance(id)
			if _joined.get(person["index"], "") == "":
				person["node"].feel("happy" if ours else "wow", 2.2)
			_joined[person["index"]] = id
		number += 1


## 모두 카메라 쪽을 보고 나란히 춘다. 이웃이 춤을 보여 주는 동안에만 주인공이 그쪽을 본다.
func _face_camera(near: Array, delta: float) -> void:
	var walker: Node3D = _view.walker
	var front: Vector3 = walker.dance_front()
	_view.folk.audience = (walker.camera.global_position as Vector3).normalized()
	if not near.is_empty():
		var toward: Vector3 = walker.tangent(_view.folk.way_of(near[0]["index"]) - walker.normal, walker.normal)
		if front.angle_to(toward) < 3.0:
			front = front.slerp(toward, 0.62 if lesson == "watch" else 0.14)
	var now: Vector3 = walker.heading
	walker.heading = walker.tangent(now.slerp(front, 1.0 - exp(-7.0 * delta)) if now.angle_to(front) < 3.0 else now.rotated(walker.normal, delta * 4.0), walker.normal)


## Space: 탬버린을 친다. 박에 딱 맞으면 반짝이고, 여덟 번 잇달아 맞추면 모두가 신이 난다.
func strike() -> void:
	var now := Beat.now()
	var beat := roundi(now)
	var good := absf(now - beat) <= ON_BEAT and beat != _hit_at
	_hit_at = beat
	Sfx.play("jingle", 1.0 if good else 0.55, 1.0 if good else 0.9)
	_sheet.show_hit(good, beat - roundi(_from) if lesson == "follow" else -1)
	if not good:
		_streak = 0
		return
	_streak += 1
	if lesson == "follow":
		_hits += 1
	_view.walker.hero.pop_mark("spark", 0.5)
	if _streak % 8 == 0:
		Sfx.play("star")
		for number: int in _joined:
			_view.folk.people[number]["node"].feel("wow", 2.4)
		if _face.is_empty() and lesson.is_empty():
			_view.walker.hero.feel("wow", 2.4)


## 음악 위에 얹는 춤마다의 장단
func _play_beat() -> void:
	var half := int(floorf(Beat.now() * 2.0))
	if half == _half:
		return
	_half = half
	var sound: Array = Dances.sound_at(Dances.of_place(_place) if lesson == "watch" else id, half)
	if not sound.is_empty():
		Sfx.play(sound[0], sound[1], sound[2])


# ───────────────────────── 표정 ─────────────────────────

## 숫자 키로 고른 표정. 같은 것을 다시 고르면 콧노래로 돌아온다.
func feel(number: int) -> void:
	var face: String = Dances.FACES[number]
	_face = "" if face == _face else face
	var hero: Node3D = _view.walker.hero
	hero.feel("hum" if _face.is_empty() else _face, 1.0e9)
	if not _face.is_empty():
		_answer_in = 0.8
		Sfx.play("pop", 0.5, [1.0, 1.2, 1.4, 1.1, 0.8, 0.7][number])
	_sheet.mark_face(-1 if _face.is_empty() else number)
	_tell()


func _tell() -> void:
	_tell_in = TELL_EVERY
	_main.link.move(Dances.index_of(id) if _view.walker.hero.dancing() != "" else -1, Dances.FACES.find(_face))


# ───────────────────────── 딴청 ─────────────────────────

## 가만히 서 있으면 둘러보고, 콧노래를 부르고, 그래도 가만히 있으면 앉아서 존다.
func _idle_about(delta: float) -> void:
	var walker: Node3D = _view.walker
	var hero: Node3D = walker.hero
	if walker.frozen or hero.walk_speed > 0.05 or hero.is_hopping() or not hero.visible or Settings.value("calm"):
		wake()
		return
	_still += delta
	if _still > 12.6:
		# 뒤에서 보는 사람 쪽으로 돌아서야 콧노래 부르는 얼굴과 조는 얼굴이 보인다
		var front: Vector3 = (-walker.tangent(walker.ahead, walker.normal)).rotated(walker.normal, 0.42)
		var now: Vector3 = walker.heading
		walker.heading = walker.tangent(now.slerp(front, 1.0 - exp(-4.0 * delta)) if now.angle_to(front) < 3.0 else now.rotated(walker.normal, delta * 4.0), walker.normal)
	match _idle:
		0:
			if _still > 7.0:
				_idle = 1
				hero.look(0.8, 0.0)
		1:
			if _still > 8.4:
				_idle = 2
				hero.look(-0.8, 0.12)
		2:
			if _still > 9.8:
				_idle = 3
				hero.look(0.0, 0.0)
		3:
			if _still > 14.0:
				_idle = 4
				hero.feel("hum", 4.5)
		4:
			if _still > 30.0:
				_idle = 5
				hero.feel("sleep", 1.0e9)
		5:
			hero.seated = move_toward(hero.seated, 1.0, delta * 1.6)


func wake() -> void:
	if _still <= 0.0:
		return
	var hero: Node3D = _view.walker.hero
	hero.look(0.0, 0.0)
	if _idle == 5:
		hero.seated = 0.0
		hero.feel("surprise", 0.8)
	elif _idle == 4 and hero.feeling() == "hum":
		hero.relax()
	_still = 0.0
	_idle = 0
