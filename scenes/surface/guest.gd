extends Node3D
## 내 행성에 놀러 온 손님. 날아다니는 편지를 타고 내려와 부탁을 하고, 들어주면 그 물건을 보러 간다.
## 부탁과 선물의 규칙은 src/home/home.gd 에 있다. 여기서는 오고 가는 모습과 앉는 자리만 맡는다.
## 몸은 마을 이웃과 같은 것(neighbours.gd)이라, 말 걸기와 함께 춤추기가 그대로 된다.

const Say := preload("res://src/core/say.gd")
const PlanetMap := preload("res://scenes/surface/planet_projection.gd")
const Things := preload("res://src/content/home_things.gd")
const Stand := preload("res://src/home/stand.gd")
const Clay := preload("res://scenes/common/clay.gd")
const Settings := preload("res://src/ui/settings.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Ui := preload("res://src/ui/ui_kit.gd")

const FIRST := 5.0                 ## 내가 내리고 이만큼 지나야 손님이 온다(초)
const NEXT := 2.5
const COMES := 3.6                 ## 편지를 타고 내려오는 시간(초)
const LEAVES := 2.8
const HIGH := 58.0                 ## 편지가 나타나는 높이(m)
const OUT := 25.0                  ## 와 있던 손님은 착륙장에서 이만큼 떨어져 기다린다(m)
const NEAR := 17.0                 ## 새 손님은 주인이 보는 쪽 이만큼 앞에 내린다(m)
const BESIDE := 3.0                ## 보러 간 물건의 둘레에서 이만큼 떨어져 선다(m)
const TALL := 2.0                  ## 반지름이 이만하면(m) 뒤에 선 손님을 가린다. 의자나 꽃은 가리지 않는다
const LETTER := 2.7
const FIRST_TRY := 9.0             ## 부탁을 들어준 다음 이만큼 지나면 놀이 푯말로 간다(초)
const TRIES := 4.5                 ## 놀이 하나를 해 보는 시간

signal tried(id: int, won: bool)
## 앉을 수 있는 물건의 자리(모형 좌표 [손님, 나]). 앞은 -z 이다
const SEATS := {
	"bench": [Vector3(-0.72, 0.555, -0.10), Vector3(0.72, 0.555, -0.10)],
	"mat": [Vector3(-0.78, 0.085, -0.34), Vector3(0.70, 0.085, -0.34)],
}

const LONG: Array = ["sol.uranus", "sol.saturn"]      ## 썰매에 누워 다니거나 넓은 고리를 둘러서, 의자에 앉으면 곁의 사람과 겹친다. 앉지 않고 곁에서 논다

var heard := false                 ## 이번에 와서 부탁을 들었는가. 듣기 전에는 이름표가 빨갛다
var _view: Node3D
var _session: RefCounted
var _garden: Node3D
var _folk: Node3D
var _walker: Node3D
var _held: Callable                ## 지금은 손님이 오가지 않는 때인가(이야기하거나 나란히 앉아 있을 때)
var _key := ""                     ## 지금 서 있는 손님
var _done := false
var _act := ""                     ## come 내려오는 중 · here · leave 올라가는 중 · 빈 글 아무도 없음
var _time := 0.0
var _wait := FIRST
var _letter: Node3D
var _goes := ""                    ## 보러 간 물건 [번호, 자리]
var _sits := 0.0
var _base := Vector2.ZERO          ## 내린 자리
var _id := -1                      ## 부탁이 이루어진 물건의 번호
var _seen := ""
var _trying := -1                  ## 해 보러 간 놀이 푯말의 번호. 없으면 -1
var _play_wait := FIRST_TRY
var _play_time := -1.0


func setup(view: Node3D, session: RefCounted, garden: Node3D, folk: Node3D, walker: Node3D, held: Callable) -> Node3D:
	_view = view
	_session = session
	_garden = garden
	_folk = folk
	_walker = walker
	_held = held
	sync(session.state())
	var guest := of(session.state())
	if not guest.is_empty():
		_bring(guest, true)
		_act = "here"                      # 지난번에 온 손님은 벌써 와 있다
		heard = guest["done"]
		if _id >= 0:
			_goes = "%d|%s" % [_id, garden.things[_id]["flat"]]
			_base = person()["home"]
			_put(_beside(_id))
			if _done and SEATS.has(garden.things[_id]["kind"]) and not guest["from"] in LONG:
				_sits = 1.0
				person()["seat"] = place_at(garden.things[_id], 0)
				person()["from"] = person()["seat"]
				person()["node"].seated = 1.0
	return self


static func of(state: Dictionary) -> Dictionary:
	return state["home"].get("guest", {})


static func _name_key(guest: Dictionary) -> String:
	return "" if guest.is_empty() else "%s|%d" % [guest["from"], guest["who"]]


func person() -> Dictionary:
	return _folk.people[0] if not _folk.people.is_empty() else {}


## 상태가 바뀔 때마다 부탁이 이루어졌는지 본다. 물건과 부탁이 그대로면 다시 재지 않는다
func sync(state: Dictionary) -> void:
	var now: String = _garden.shape + str(of(state).get("need", {}))
	if now != _seen:
		_seen = now
		_id = _session.home.granted(state)


## 부탁이 이루어졌는가
func met() -> bool:
	return _id >= 0


## 말을 걸 수 있는가
func ready_to_talk() -> bool:
	return _act == "here"


## 앉아 있는 물건의 번호. 서 있으면 -1
func seat() -> int:
	return int(_goes.get_slice("|", 0)) if _act == "here" and person().has("seat") else -1


func update(delta: float) -> void:
	var state: Dictionary = _session.state()
	var guest := of(state)
	_time += delta
	match _act:
		"":
			if not guest.is_empty():
				_bring(guest)
				_start("come")
			else:
				_invite(state, delta)
		"come":
			_ride(1.0 - pow(1.0 - minf(_time / COMES, 1.0), 2.2), delta)
			if _time >= COMES or Settings.value("calm"):
				_land()
		"here":
			if _name_key(guest) != _key or (_done and not guest["done"]):
				_start("leave")
				var node: Node3D = person()["node"]
				_stand_up()
				node.wave(LEAVES)
				node.feel("happy", LEAVES)
			else:
				_done = guest["done"]
				_tend(delta)
				if _done:
					_invite(state, delta)
		"leave":
			_ride(1.0 - pow(minf(_time / LEAVES, 1.0), 2.2), delta)
			if _time >= LEAVES or Settings.value("calm"):
				_folk.part()
				_drop_letter()
				_act = ""


## 다음 손님을 부른다. 함께 온 친구는 부르지 않고, 이야기하거나 앉아 있는 동안에는 기다린다.
func _invite(state: Dictionary, delta: float) -> void:
	if not _garden.mine() or _held.call() or _session.home.next_guest(state).is_empty():
		return
	_wait -= delta
	if _wait <= 0.0:
		_wait = NEXT
		_session.dispatch({"type": "HOME_HOST"})


func _bring(guest: Dictionary, waiting: bool = false) -> void:
	_key = _name_key(guest)
	_done = guest["done"]
	_goes = ""
	_trying = -1
	_play_wait = FIRST_TRY
	heard = false
	var spot := _waiting(guest) if waiting else _before_owner(guest)
	_folk.host(guest["from"], guest["who"], _session.worlds.neighbour(guest["from"], guest["who"], _session.captain_id()), spot, -spot.normalized())
	_folk.mind(_walker.walls)
	_base = person()["home"]


## 와 있던 손님이 기다리는 자리. 물건을 많이 놓은 쪽이라 어느 컴퓨터에서나 같다
func _waiting(guest: Dictionary) -> Vector2:
	var toward := Vector2.ZERO
	for id: int in _garden.things:
		toward += _garden.things[id]["flat"]
	toward = toward.normalized() if toward.length() > 1.0 else Vector2(0, -1)
	var first := (posmod(hash(guest["from"]), 5) - 2) * 0.24
	return _in_sight([0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, PI].map(func(turn: float) -> Vector2: return toward.rotated(first + turn) * OUT), PlanetMap.normal_at(0.0, 0.0))


## 새 손님은 행성 주인의 눈앞에 내린다. 함께 온 친구에게도 선장 앞에 내리는 것으로 보인다
func _before_owner(guest: Dictionary) -> Vector2:
	var here: Vector3 = _walker.normal
	var way: Vector3 = _walker.ahead
	if not _garden.mine():
		var captain: Dictionary = _view.crew.people.get(0, {}) if _view.crew != null else {}
		if captain.is_empty():
			return _waiting(guest)
		here = captain["way"]
		way = captain["heading"]
	way = (way - here * way.dot(here)).normalized()
	return _in_sight([0.35, -0.35, 0.0, 0.7, -0.7, 1.2, -1.2].map(func(turn: float) -> Vector2: return PlanetMap.from_sphere((here + way.rotated(here, turn) * NEAR / PlanetMap.radius).normalized())), here)


## 여럿 가운데 eye 에서 보아 집이나 큰 나무에 가리지 않는 첫 자리. 모두 가리면 첫 자리.
## 부탁한 집 뒤에 서 있으면 아이가 손님을 찾지 못한다(2027-01-01, 일곱 번째 심사).
func _in_sight(spots: Array, eye: Vector3) -> Vector2:
	for spot: Vector2 in spots:
		if _open_to(eye, PlanetMap.normal_at(spot.x, spot.y)):
			return spot
	return spots[0]


func _open_to(eye: Vector3, spot: Vector3) -> bool:
	var whole := eye.angle_to(spot)
	if whole < 0.001:
		return true
	var side := eye.cross(spot).normalized()
	var ahead := side.cross(eye)
	return not _walker.walls.any(func(wall: Dictionary) -> bool:
		var normal: Vector3 = wall["normal"]
		var along := atan2(normal.dot(ahead), normal.dot(eye))
		return float(wall["angle"]) * PlanetMap.radius >= TALL and along > 0.0 and along < whole and absf(asin(clampf(normal.dot(side), -1.0, 1.0))) < float(wall["angle"]))


## 행성 주인이 선 자리. 함께 온 친구에게는 선장이 보이는 자리
func _owner_eye() -> Vector3:
	if _garden.mine() or _view.crew == null or not _view.crew.people.has(0):
		return _walker.normal
	return _view.crew.people[0]["way"]


func _put(spot: Vector2) -> void:
	var one := person()
	one["flat"] = spot
	one["home"] = spot
	one["goal"] = spot
	one["route"] = []


func _start(act: String) -> void:
	_act = act
	_time = 0.0
	Sfx.play("whoosh", 0.5)
	if Settings.value("calm"):
		return
	person()["lift"] = HIGH if act == "come" else 0.0
	_letter = Clay.prop("skyletter")
	add_child(_letter)


## 편지에 올라탄 채 part(0 하늘, 1 땅) 만큼 내려온 모습
func _ride(part: float, _delta: float) -> void:
	if _letter == null:
		return
	var one := person()
	var up := PlanetMap.normal_at(one["flat"].x, one["flat"].y)
	one["lift"] = HIGH * (1.0 - part) + 1.1 * smoothstep(0.0, 0.12, 1.0 - part)
	var near := 1.0 - part
	one["way"] = (one["way"] as Vector2).rotated(sin(_time * 2.1) * 0.012 * near * 10.0)
	var node: Node3D = one["node"]
	var sway := Basis(node.basis.orthonormalized().z, sin(_time * 2.6) * 0.16 * minf(near * 3.0, 1.0))
	_letter.transform = Transform3D((sway * node.basis.orthonormalized() * Basis(Vector3.RIGHT, -PI * 0.5)).scaled(Vector3.ONE * LETTER * smoothstep(0.0, 0.05, near)), node.position - up * 0.5)


func _land() -> void:
	_act = "here"
	var one := person()
	one.erase("lift")
	_drop_letter()
	one["seen"] = true
	one["node"].wave(2.0)
	one["node"].feel("happy", 3.0)
	one["node"].hop(0.5)
	Sfx.play("friend")


func _drop_letter() -> void:
	if _letter != null:
		_letter.queue_free()
		_letter = null


# ── 부탁한 물건 ──

## 부탁이 이루어지면 그 물건을 보러 가고, 선물을 건넨 다음에는 의자에 앉거나 그 둘레에서 논다.
func _tend(delta: float) -> void:
	var one := person()
	if _try_play(delta):
		return
	var id := _id
	if id >= 0 and (not _garden.things.has(id) or _garden.moving == id):
		id = -1                            # 옮기려고 들고 있다
	var goes := "" if id < 0 else "%d|%s" % [id, _garden.things[id]["flat"]]
	if goes != _goes:
		var glad := id >= 0 and _goes.is_empty() and not _done
		_goes = goes
		_stand_up()
		_go(_beside(id) if id >= 0 else _base)
		if glad:
			one["node"].feel("wow", 3.0)
			one["node"].cheer(1.6)
			Sfx.play("friend")
	if id < 0 or not _done or not SEATS.has(_garden.things[id]["kind"]) or _key.get_slice("|", 0) in LONG:
		return
	if one["called"]:
		_stand_up()                        # 춤추러 불려 나갔다
	elif one.has("seat"):
		_sits = minf(_sits + delta / 0.5, 1.0)
		var seat := place_at(_garden.things[id], 0)
		var from := Transform3D(one["from"])
		one["seat"] = from.interpolate_with(seat, smoothstep(0.0, 1.0, _sits)) if _sits < 1.0 and not Settings.value("calm") else seat
		one["node"].seated = _sits
	elif not _view.talking() and (one["route"] as Array).is_empty() and (one["flat"] as Vector2).distance_to(one["home"]) < 9.0 and _time > 1.0:
		var node: Node3D = one["node"]
		one["from"] = Transform3D(node.basis.orthonormalized(), node.position)
		one["seat"] = one["from"]
		_sits = 0.0
		node.hop(0.6)
		node.feel("hum", 6.0)


## 부탁이 이루어진 다음에는 놀이 푯말로 가서 걸린 놀이를 한 번 해 본다. 그동안에는 참
func _try_play(delta: float) -> bool:
	var one := person()
	if _trying < 0:
		if not _done or one["called"] or _held.call():
			return false
		var id: int = _session.home.stand_to_try(_session.state())
		if id < 0 or not _garden.things.has(id) or _garden.moving == id:
			return false
		_play_wait -= delta
		if _play_wait > 0.0:
			return false
		_trying = id
		_play_time = -1.0
		_stand_up()
		_go(_beside(id))
		return true
	if not _garden.things.has(_trying) or _garden.moving == _trying or one["called"]:
		_go_back()
		return false
	if _view.talking() or not (one["route"] as Array).is_empty():
		return true
	var node: Node3D = one["node"]
	if _play_time < 0.0:
		if (one["flat"] as Vector2).distance_to(one["home"]) > 9.0:
			return true
		_play_time = 0.0
		node.feel("hum", TRIES)
	var step := floori(_play_time)
	_play_time += delta
	if floori(_play_time) != step and not Settings.value("calm"):
		node.hop(0.5)
	if _play_time < TRIES:
		return true
	var id := _trying
	if _garden.mine():
		var before: int = Stand.of(_session.state(), id)["wins"] if Stand.ready(Stand.of(_session.state(), id)) else 0
		var done: Dictionary = _session.dispatch({"type": "HOME_TRY", "id": id})
		if done["ok"]:
			var won: bool = Stand.of(_session.state(), id)["wins"] > before
			node.feel("wow" if won else "oops", 2.6)
			if won:
				node.cheer(1.8)
				Sfx.play("found", 0.6)
			tried.emit(id, won)
	_go_back()
	return true


## 놀이를 마치고 부탁했던 물건 곁으로 돌아간다
func _go_back() -> void:
	_trying = -1
	_play_wait = FIRST_TRY
	_goes = " "                        # 비어 있지 않은 다른 값이면, 다음 때에 그 물건 곁으로 걸어간다


## 앉는 자리. who: 0 손님, 1 나
static func place_at(thing: Dictionary, who: int) -> Transform3D:
	var stood: Transform3D = thing["stood"]
	return Transform3D(stood.basis.orthonormalized(), stood * (SEATS[thing["kind"]][who] as Vector3))


func _stand_up() -> void:
	var one := person()
	if one.is_empty() or not one.has("seat"):
		return
	one.erase("seat")
	one.erase("from")
	one["node"].seated = 0.0
	_time = 0.0


## 집 안에 들어갔던 손님이 문 앞에 나와 선다. 곧 부탁했던 물건 곁으로 돌아간다
func step_out(house: Transform3D) -> void:
	if _act != "here":
		return
	_stand_up()
	var door := house.origin - house.basis.z.normalized() * 11.0 + house.basis.x.normalized() * 3.4
	_put(PlanetMap.from_sphere(door))
	_go_back()


## 그리로 걸어간다. 길이 막혔으면 한 번에 옮겨 선다
func _go(spot: Vector2) -> void:
	var one := person()
	one["home"] = spot
	one["goal"] = spot
	var here := PlanetMap.normal_at(one["flat"].x, one["flat"].y)
	var there := PlanetMap.normal_at(spot.x, spot.y)
	var route: Array = _walker.find_way(here, there)
	if route.is_empty() and PlanetMap.radius * here.angle_to(there) > 4.0:
		one["flat"] = spot
	one["route"] = route


## 물건 곁의 빈자리. 의자는 앞쪽부터 본다
func _beside(id: int) -> Vector2:
	var thing: Dictionary = _garden.things[id]
	var far := float(Things.of(thing["kind"])["room"]) * 0.1 + BESIDE
	var stood: Transform3D = thing["stood"]
	var front := (PlanetMap.from_sphere(stood * Vector3(0, 0, -2.0)) - (thing["flat"] as Vector2)).normalized()
	var free: Array = []
	for ring: float in [0.0, 1.5, 3.5]:
		for turn: int in [0, 1, -1, 2, -2, 3, -3, 4]:
			var spot: Vector2 = thing["flat"] + front.rotated(turn * PI / 4.0) * (far + ring)
			if _folk._is_free(person(), spot):
				free.append(spot)
	return thing["flat"] + front * far if free.is_empty() else _in_sight(free, _owner_eye())


# ── 이름표 ──

func pins(walker: Node3D) -> Array:
	if _act != "here":
		return []
	var one := person()
	if one.has("seat"):
		return []
	var way: Vector3 = _folk.way_of(0)
	var gap: float = walker.distance_to(way)
	var node: Node3D = one["node"]
	var pin := {"key": "guest", "at": node.global_position + way * float(node.scale.x) * 2.75, "up": way,
			"words": one["name"] if gap < 20.0 else "%s %s" % [one["name"], Say.metres(str(int(gap)))]}
	if not _done and not _goes.is_empty() and _garden.mine():
		pin.merge({"key": "guest_gift", "icon": "gift", "ink": Ui.POSTBOX, "filled": true, "edge": gap > 20.0}, true)
	elif not heard:
		pin.merge({"key": "guest_new", "icon": "talk", "ink": Ui.POSTBOX, "filled": true, "edge": gap > 20.0}, true)
	elif gap > 60.0:
		return []
	return [pin]
