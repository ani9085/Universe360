extends RefCounted
## 가짜 에픽(검사용). 진짜 에픽에 아무것도 보내지 않고, 방을 열고 들어가는 순서와 나쁜 대답을 흉내 낸다. 길은 이 컴퓨터 안에서만 이어진다.
## tests/suites/test_link.gd, 창 검사(smoke), 화면 찍기(shots)가 함께 쓴다.


## 에픽의 서버를 흉내 낸 것. 방의 목록을 여럿이 나눠 쓴다.
class World:
	var rooms: Dictionary = {}                 ## 방 이름 → {owner, crowd, notes, given}


class Answer:
	signal completed(result: Dictionary)
	func hold(result: Dictionary) -> void:
		completed.emit(result)


class Note:
	var given: Array = []

	func add_attribute(note: RefCounted) -> int:
		given.append([note.get("key"), note.get("value")])
		return 0


class Room:
	var room: Dictionary

	func copy_attribute_by_key(ask: RefCounted) -> Dictionary:
		for note: Array in room["notes"]:
			if note[0] == ask.get("attr_key"):
				return {"result_code": 0, "attribute": {"data": {"key": note[0], "value": note[1]}, "visibility": 0}}
		return {"result_code": 18, "attribute": null}

	func get_lobby_owner() -> String:
		return room["owner"]


## 진짜 에픽 대신 끼워 넣는 것. 부탁의 대답은 다음 tick 에 준다.
class Epic:
	signal connect_interface_auth_expiration(data: Dictionary)
	signal connect_interface_login_status_changed(data: Dictionary)
	signal lobby_interface_lobby_member_status_received(data: Dictionary)
	var world: World
	var me := ""
	var known := true                          ## 전에 온 적이 있는 기기인가
	var did: Array = []
	var made := false
	var online := false                      ## 게임이 "이어짐"이라고 알려 주기 전에는 대답하지 않는다
	var bad: Dictionary = {}                   ## 부탁 이름 → 돌려줄 나쁜 대답의 번호들
	var mute := false                          ## 대답을 하지 않는다
	var labels := true
	var _late: Array = []

	func setup(world_: World, me_: String) -> Epic:
		world = world_
		me = me_
		return self

	func names() -> Array:
		return did.map(func(one: Array) -> String: return one[0])

	func _answer(what: String, given: RefCounted, act: Callable) -> Answer:
		did.append([what, given])
		var answer := Answer.new()
		_late.append([answer, func() -> Dictionary:
			if not online:                       # 알려 주지 않으면 이어지지 않는 기기 흉내
				return {"result_code": 1}
			var worse: Array = bad.get(what, [])
			return {"result_code": worse.pop_front()} if not worse.is_empty() else act.call()
		])
		return answer

	func tick() -> void:
		if mute:
			return
		var now := _late
		_late = []
		for one: Array in now:
			one[0].hold(one[1].call())

	func platform_interface_is_created() -> bool:
		return made

	func platform_interface_initialize(given: RefCounted) -> int:
		did.append(["initialize", given])
		return 0

	func platform_interface_create(given: RefCounted) -> bool:
		did.append(["create", given])
		made = true
		return true

	func platform_interface_set_network_status(status: int) -> int:
		online = status == 2
		return 0

	func p2p_interface_set_relay_control(given: RefCounted) -> int:
		did.append(["relay", given])
		return 0

	func connect_interface_create_device_id(given: RefCounted) -> Answer:
		return _answer("device", given, func() -> Dictionary: return {"result_code": 24 if known else 0})

	func connect_interface_login(given: RefCounted) -> Answer:
		return _answer("login", given, func() -> Dictionary:
			return {"result_code": 0, "local_user_id": me} if known else {"result_code": 3, "local_user_id": "", "continuance_token": RefCounted.new()}
		)

	func connect_interface_create_user(given: RefCounted) -> Answer:
		return _answer("user", given, func() -> Dictionary:
			known = true
			return {"result_code": 0, "local_user_id": me}
		)

	func lobby_interface_create_lobby(given: RefCounted) -> Answer:
		return _answer("hang", given, func() -> Dictionary:
			var name_: String = given.get("lobby_id")
			if world.rooms.has(name_):
				return {"result_code": 9002}
			world.rooms[name_] = {"owner": given.get("local_user_id"), "crowd": [given.get("local_user_id")], "notes": []}
			return {"result_code": 0, "lobby_id": name_}
		)

	func lobby_interface_update_lobby_modification(given: RefCounted) -> Dictionary:
		var note := Note.new()
		note.set_meta("room", given.get("lobby_id"))
		return {"result_code": 0, "lobby_modification": note} if labels else {"result_code": 5, "lobby_modification": null}

	func lobby_interface_update_lobby(given: RefCounted) -> Answer:
		return _answer("label", given, func() -> Dictionary:
			var note: Note = given.get("lobby_modification")
			world.rooms[note.get_meta("room")]["notes"] = note.given
			return {"result_code": 0}
		)

	func lobby_interface_join_lobby_by_id(given: RefCounted) -> Answer:
		return _answer("enter", given, func() -> Dictionary:
			if not world.rooms.has(given.get("lobby_id")):
				return {"result_code": 18}
			var room: Dictionary = world.rooms[given.get("lobby_id")]
			if room["crowd"].size() >= 4:
				return {"result_code": 9004}
			room["crowd"].append(me)
			if room["owner"] == "":
				room["owner"] = me
			return {"result_code": 0}
		)

	func lobby_interface_copy_lobby_details_handle(given: RefCounted) -> Dictionary:
		if not world.rooms.has(given.get("lobby_id")):
			return {"result_code": 18, "lobby_details": null}
		var about := Room.new()
		about.room = world.rooms[given.get("lobby_id")]
		return {"result_code": 0, "lobby_details": about}

	func lobby_interface_destroy_lobby(given: RefCounted) -> Answer:
		return _answer("destroy", given, func() -> Dictionary:
			var name_: String = given.get("lobby_id")
			if not world.rooms.has(name_) or world.rooms[name_]["owner"] != me:
				return {"result_code": 9000}
			world.rooms.erase(name_)
			return {"result_code": 0}
		)

	func lobby_interface_leave_lobby(given: RefCounted) -> Answer:
		return _answer("leave", given, func() -> Dictionary:
			if world.rooms.has(given.get("lobby_id")):
				world.rooms[given.get("lobby_id")]["crowd"].erase(me)
			return {"result_code": 0}
		)


## 에픽 길과 같은 이름으로 부르지만 이 컴퓨터 안에서만 이어지는 길
class Road:
	extends ENetMultiplayerPeer
	static var DOOR := 47500 + OS.get_process_id() % 2000      ## 검사를 나란히 돌려도 서로 다른 문을 쓴다
	static var asked := ""

	@warning_ignore("native_method_override")
	func create_server(_socket: Variant, _a: int = 0, _b: int = 0, _c: int = 0, _d: int = 0) -> Error:
		set_bind_ip("127.0.0.1")
		return super.create_server(DOOR, 3)

	@warning_ignore("native_method_override")
	func create_client(_socket: Variant, captain: Variant, _a: int = 0, _b: int = 0, _c: int = 0, _d: int = 0) -> Error:
		asked = str(captain)
		return super.create_client("127.0.0.1", DOOR)
