extends Node
## 내 집에 들어온 손님. 부탁을 들어준 이웃은 주인을 따라 문으로 들어와, 빈 의자에 앉거나 곁에 서서 방을 둘러본다.
## 바깥에 있는 손님의 몸(guest.gd)은 그대로 두고, 방 안에는 같은 모습을 하나 더 세운다. 규칙이나 저장에 남는 것은 없다.

const Say := preload("res://src/core/say.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Alien := preload("res://src/content/alien.gd")
const Goods := preload("res://src/content/goods.gd")
const Papers := preload("res://src/content/papers.gd")
const Rooms := preload("res://src/content/rooms.gd")
const Inside := preload("res://src/home/rooms.gd")
const Figure := preload("res://scenes/characters/figure.gd")
const Neighbours := preload("res://scenes/surface/neighbours.gd")
const GuestBody := preload("res://scenes/surface/guest.gd")
const Inn := preload("res://scenes/inside/inn.gd")
const InnSlip := preload("res://scenes/ui/inn_slip.gd")

const KNOCK := 1.6                 ## 내가 들어서고 이만큼 지나야 따라 들어온다(초)
const PACE := 2.3
const KEY := "guest"

## 방을 보고 하는 말 [예사말, 해요체]. 방에 있는 것에 따라 고른다
const SEES := {
	"paper": ["어, 우리 동네 무늬다! 집에 온 것 같아.", "어, 우리 동네 무늬네요! 집에 온 것 같아요."],
	"own": ["이건 직접 만든 거지? 우주에 하나뿐이네!", "이건 직접 만든 거죠? 우주에 하나뿐이네요!"],
	"bed": ["침대가 푹신해 보여. 낮잠 자고 가도 돼?", "침대가 푹신해 보여요. 낮잠 자고 가도 돼요?"],
	"wide": ["방이 넓다! 여기서 춤춰도 되겠어.", "방이 넓네요! 여기서 춤춰도 되겠어요."],
	"cosy": ["집이 참 아늑해. 불러 줘서 고마워.", "집이 참 아늑해요. 불러 줘서 고마워요."],
	"window": ["창밖이 잘 보인다. 우리 별은 어느 쪽일까?", "창밖이 잘 보여요. 우리 별은 어느 쪽일까요?"],
}

var one: Dictionary = {}           ## inside.people 에 들어 있는 이 손님
var _main: Node
var _session: RefCounted
var _room: Control
var _place := ""
var _person: Dictionary = {}
var _wait := KNOCK
var _route: Array = []
var _goal := 0                     ## 앉으러 가는 가구. 0이면 서 있을 자리
var _said := 0
var _stuck := 0.0


func setup(main: Node, session: RefCounted, room: Control, guest: Dictionary) -> Node:
	_main = main
	_session = session
	_room = room
	_place = guest["from"]
	_person = session.worlds.neighbour(_place, guest["who"], session.captain_id())
	var look: Array = Neighbours.figure_of(_place, guest["who"], _person)
	var node: Node3D = Figure.new()
	node.setup(look[0], look[1].merged({"size": Inn.TALL * (float(look[1]["size"]) / Neighbours.SIZE)}, true))
	node.visible = false
	one = {"node": node, "flat": room.scene.doormat(), "moving": true, "heading": PI}
	if _place in GuestBody.LONG:
		one["wide"] = 1.15
	return self


func arrived() -> bool:
	return not one["moving"]


func _process(delta: float) -> void:
	if _wait > 0.0:
		if _main.overlay_open() or _room.still:
			return
		_wait -= delta
		if _wait <= 0.0:
			one["call"] = KEY
			_room.add_person(one["node"], one["flat"], 0.0, one)
			one["node"].visible = true
			one["node"].hop(0.4)
			one["node"].wave(1.4)
			Sfx.play("hatch", 0.4)
			_choose()
		return
	if one["moving"]:
		_walk(delta)


## 앉을 데를 고른다. 침대는 주인 것이라 다른 자리가 없을 때도 눕지 않는다
func _choose() -> void:
	var here: Vector2 = one["flat"]
	_goal = 0
	var best := INF
	for item: Dictionary in _room.scene.room["items"] if not _place in GuestBody.LONG else []:
		var design := _design(item)
		if Goods.seat_of(design) <= 0.0 or Goods.is_bed(design) or _room.seat == item["id"] and not Goods.for_two(design):
			continue
		var far: float = here.distance_to(_front(item["id"], design)) - (3.0 if Goods.for_two(design) else 0.0)          # 나란히 앉을 수 있는 자리를 먼저
		if far < best:
			best = far
			_goal = item["id"]
	var goal := _front(_goal, _design(Inside.item_of(_room.scene.room, _goal))) if _goal != 0 else _spare()
	_route = _room.path(here, goal)
	one["moving"] = true
	_room.refresh_walls()


func _design(item: Dictionary) -> Dictionary:
	return Inside.design_of(_room.scene.designs, item["design"])


func _front(id: int, design: Dictionary) -> Vector2:
	var spot: Vector3 = _room.scene.nodes[id].transform * Vector3(0, 0, Goods.room_of(design).y * 0.5 + 0.55)
	return Vector2(spot.x, spot.z)


## 서 있을 자리. 방 한가운데를 막지 않게 뒤쪽 옆에 선다
func _spare() -> Vector2:
	var shell: Dictionary = _room.scene.shell
	var best := Vector2.ZERO
	var score := -INF
	for column: int in range(-8, 9):
		for row: int in range(-6, 3):
			var at := Vector2(column * float(shell["x"]) / 9.0, row * float(shell["z"]) / 7.0)
			if not _room._roomy(at, -0.25) or one.has("wide") and not (_room._roomy(at + Vector2(1.0, 0)) and _room._roomy(at - Vector2(1.0, 0))):
				continue
			var mark: float = -absf(absf(at.x) - 1.9) - absf(at.y + 0.9) * 0.7
			if mark > score:
				score = mark
				best = at
	return best


func _walk(delta: float) -> void:
	var node: Node3D = one["node"]
	var here: Vector2 = one["flat"]
	if _route.is_empty():
		_settle()
		return
	var way: Vector2 = _route[0] - here
	var length := PACE * delta
	if here.distance_to(_room.flat) < 0.95 and way.normalized().dot(_room.flat - here) > 0.0 and _room.seat == 0 and _stuck < 1.2:
		_stuck += delta                # 주인이 앞에 서 있으면 잠깐 기다린다
		node.walk_speed = 0.0
		return
	if way.length() <= length:
		one["flat"] = _route.pop_front()
	else:
		one["flat"] = here + way.normalized() * length
		one["heading"] = lerp_angle(one["heading"], atan2(-way.x, -way.y), minf(delta * 9.0, 1.0))
	node.walk_speed = 0.8
	node.position = Vector3(one["flat"].x, 0, one["flat"].y)
	node.rotation = Vector3(0, one["heading"], 0)


func _settle() -> void:
	var node: Node3D = one["node"]
	node.walk_speed = 0.0
	_stuck = 0.0
	if _goal != 0 and (Inside.item_of(_room.scene.room, _goal).is_empty() or _room.seat == _goal and not Goods.for_two(_design(Inside.item_of(_room.scene.room, _goal)))):
		_choose()                      # 오는 사이에 치워졌거나 주인이 앉았다
		return
	one["moving"] = false
	if _goal != 0:
		one["seat"] = _goal
		_sit()
		node.feel("hum", 5.0)
		Sfx.play("wood", 0.4)
	else:
		one["heading"] = PI
		node.rotation = Vector3(0, PI, 0)
		node.feel("happy", 3.0)
	_room.refresh_walls()
	_room.spots = spots()


func _sit() -> void:
	one["side"] = _room.free_side(one["seat"], one)
	_room.seat_figure(one["node"], one["seat"], one["side"])
	var at: Vector3 = _room.scene.nodes[one["seat"]].position
	one["flat"] = Vector2(at.x, at.z)


## 가구가 바뀌었다. 앉은 의자를 옮기면 함께 옮겨지고, 치우면 일어나 다른 자리를 찾는다
func sync() -> void:
	if _wait > 0.0:
		return
	if one.has("seat"):
		if not Inside.item_of(_room.scene.room, one["seat"]).is_empty():
			_sit()
			_room.spots = spots()
			return
		one.erase("seat")
		one["node"].seated = 0.0
		one["flat"] = _room._nearest_free(one["flat"])
		_choose()
	elif one["moving"]:
		_choose()
	else:
		one["moving"] = true               # 자기 자리를 빼고 본다
		_room.refresh_walls()
		if not _room._roomy(one["flat"], 0.1):
			one["flat"] = _room._nearest_free(one["flat"])
			_choose()
		else:
			one["moving"] = false
			_room.refresh_walls()
	_room.spots = spots()


func spots() -> Array:
	if not arrived():
		return []
	var seated: bool = one.has("seat")
	var node: Node3D = one["node"]
	var at: Vector2 = one["flat"]
	if seated:
		at = _front(one["seat"], _design(Inside.item_of(_room.scene.room, one["seat"])))
	return [{"key": KEY, "at": at, "pin": Vector2(node.position.x, node.position.z), "reach": 2.0, "high": node.position.y + Inn.TALL * (1.55 if seated else 2.0) + 0.35, "words": Say.t("%s에게 말 걸기") % _person["name"], "tag": _person["name"], "icon": "talk"}]


## 방에서 눈에 띄는 것들. 앞에 있을수록 먼저 말한다
func _notices() -> Array:
	var out: Array = []
	var room: Dictionary = _room.scene.room
	var used: Array = room["items"].map(_design)
	var home_paper := Papers.of_place(_place)
	var skins: Array = [room["wall"], room["floor"]]
	for design: Dictionary in used:
		skins.append_array(design["skins"])
		for bit: Array in design.get("bits", []):
			skins.append([bit[7], bit[8]])
	if home_paper != 0 and skins.any(func(skin: Array) -> bool: return int(skin[1]) == home_paper):
		out.append("paper")
	if used.any(func(design: Dictionary) -> bool: return design["kind"] == Goods.OWN):
		out.append("own")
	if used.any(Goods.is_bed):
		out.append("bed")
	out.append("wide" if used.size() < 5 else "cosy")
	if used.any(func(design: Dictionary) -> bool: return design["kind"] == "window"):
		out.append("window")
	return out


func talk() -> void:
	var node: Node3D = one["node"]
	_room.face(one)
	var seen := _notices()
	var line: Array = SEES[seen[_said % seen.size()]]
	_said += 1
	var polite := Alien.formal(Say.source(str(_person["hello"])))
	var slip: Control = InnSlip.new()
	slip.setup_host(_session, _room, _place, _person, Say.t(line[1] if polite else line[0]))
	slip.speech.spoke.connect(func(seconds: float) -> void: node.talk(seconds))
	node.talk(2.6)
	node.feel("happy", 3.0)
	_main.open_sheet(slip)
