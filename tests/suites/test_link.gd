extends RefCounted
## 같이 놀기의 연결: 오가는 말을 가려 받는지, 여러 컴퓨터의 여행이 늘 같은 상태로 모이는지.
## 진짜 길 대신 늦게 도착하는 우편함으로 이어서, 말이 엇갈리는 때를 많이 만들어 본다.

const Wire := preload("res://src/link/wire.gd")
const Shared := preload("res://src/link/shared_trip.gd")
const Link := preload("res://src/link/link.gd")
const Nearby := preload("res://src/link/nearby.gd")
const SteamFriends := preload("res://src/link/steam_friends.gd")
const Schema := preload("res://src/contracts/schema.gd")


static func run(t: RefCounted) -> void:
	t.suite("link")
	_words(t)
	_pose(t)
	_state(t)
	_rooms(t)
	_together(t)
	_denied(t)
	_apart(t)
	_lost(t)
	_captain(t)
	_steam(t)


## 진짜 스팀 대신 끼워 넣는 것. 부른 일을 적어 두고, 방 하나를 여럿이 나눠 쓴다.
class FakeSteam:
	signal lobby_created(result: int, lobby: int)
	signal lobby_joined(lobby: int, permissions: int, locked: bool, response: int)
	signal join_requested(lobby: int, friend: int)
	var did: Array = []
	var good := 1

	func createLobby(kind: int, crowd: int) -> void:
		did.append(["create", kind, crowd])
		lobby_created.emit(good, 77 if good == 1 else 0)
		if good == 1:
			lobby_joined.emit(77, 0, false, 1)

	func joinLobby(lobby: int) -> void:
		did.append(["join", lobby])
		lobby_joined.emit(lobby, 0, false, good)

	func leaveLobby(lobby: int) -> void:
		did.append(["leave", lobby])

	func getLobbyOwner(_lobby: int) -> int:
		return 7656

	func activateGameOverlayInviteDialog(lobby: int) -> void:
		did.append(["invite", lobby])


## 스팀 길과 같은 이름으로 부르지만 이 컴퓨터 안에서만 이어지는 길
class FakePeer:
	extends ENetMultiplayerPeer
	const DOOR := 47391

	func create_host(_port: int = 0) -> Error:
		set_bind_ip("127.0.0.1")
		return create_server(DOOR, 3)

	@warning_ignore("native_method_override")
	func create_client(_owner: Variant, _port: int = 0, _a: int = 0, _b: int = 0, _c: int = 0, _d: int = 0) -> Error:
		return super.create_client("127.0.0.1", DOOR)


static func _steam(t: RefCounted) -> void:
	t.eq(SteamFriends.lobby_in(PackedStringArray(["--path", ".", "+connect_lobby", "109775"])), 109775, "초대를 받아 켜졌을 때 방 번호를 찾는다")
	t.eq(SteamFriends.lobby_in(PackedStringArray(["+connect_lobby"])), 0, "번호가 빠졌으면 따라가지 않는다")
	t.eq(SteamFriends.lobby_in(PackedStringArray(["+connect_lobby", "abc"])), 0, "번호가 아니면 따라가지 않는다")
	var asleep := SteamFriends.new()
	t.ok(not asleep.setup(null) and not asleep.awake(), "플러그인이나 게임 번호가 없으면 깨어나지 않는다")
	asleep.free()
	var session: RefCounted = t.session(3)
	var links: Array = []
	var apis: Array = []
	var friends: Array = []
	for who: int in range(2):
		links.append(Link.new().setup(session))
		apis.append(FakeSteam.new())
		friends.append(SteamFriends.new())
		t.ok(friends[who].setup(links[who], apis[who], func() -> MultiplayerPeer: return FakePeer.new()), "스팀이 있으면 깨어난다")
	friends[0].open("nabi")
	t.eq(apis[0].did, [["create", 1, Wire.CROWD]], "친구만 볼 수 있는 방을 연다")
	t.ok(links[0].leading() and links[0].kind == "steam" and friends[0].lobby == 77, "방을 연 사람이 선장이 된다")
	friends[0].invite()
	t.eq(apis[0].did[-1], ["invite", 77], "초대장은 스팀 친구 목록으로 보낸다")
	friends[1].join(77, "nabi")
	t.eq(apis[1].did, [["join", 77]], "초대받은 방에 들어간다")
	var tries := 0
	while tries < 400 and not links[1].on():
		tries += 1
		for one: Node in links + friends:
			one._process(0.01)
		OS.delay_msec(2)
	t.ok(links[1].on() and links[0].crew.size() == 2, "두 사람이 한 방에 모였다")
	t.ok(links[1].crew == links[0].crew and links[1].crew[0] != links[1].crew[1], "같은 집배원을 골랐으면 한 사람이 바뀐다")
	links[1].leave()
	friends[1]._process(0.01)
	t.eq(apis[1].did[-1], ["leave", 77], "방에서 나오면 스팀 방에서도 나온다")
	links[0].leave()
	friends[0]._process(0.01)
	t.ok(friends[0].lobby == 0, "방을 닫으면 스팀 방도 비운다")
	var told: Array = []
	friends[0].failed.connect(func(message: String) -> void: told.append(message))
	apis[0].good = 2
	friends[0].open("haru")
	t.ok(told.size() == 1 and not links[0].on(), "방을 열지 못하면 까닭을 알려 준다")
	friends[1]._begin("join")
	friends[1]._process(SteamFriends.WAIT + 1.0)
	t.ok(friends[1]._wish.is_empty(), "대답이 없으면 기다리기를 그만둔다")
	for one: Node in links + friends:
		one.free()


static func _words(t: RefCounted) -> void:
	t.eq(Wire.read(Wire.pack("hello", [1, "0.2.0", "haru"]), false), ["hello", 1, "0.2.0", "haru"], "인사를 묶고 푼다")
	t.eq(Wire.read(Wire.pack("hello", [1, "0.2.0", "haru"]), true), [], "손님만 하는 말을 선장이 한 것처럼 보내면 버린다")
	t.eq(Wire.read(Wire.pack("state", [3, PackedByteArray([1, 2, 3])]), false), [], "손님이 상태를 덮어쓰려 하면 버린다")
	t.eq(Wire.read(PackedByteArray(), true), [], "빈 말은 버린다")
	t.eq(Wire.read(PackedByteArray([9, 9, 9, 9, 200, 1, 0, 0]), true), [], "깨진 말은 버린다")
	t.eq(Wire.read(var_to_bytes("hello"), false), [], "모양이 다른 말은 버린다")
	t.eq(Wire.read(var_to_bytes(["hello", "1", "0.2.0", "haru"]), false), [], "종류가 다른 값은 버린다")
	t.eq(Wire.read(var_to_bytes(["모르는 말"]), false), [], "모르는 말은 버린다")
	t.eq(Wire.read(Wire.pack("move", [1, 6, 2]), false), ["move", 1, 6, 2], "춤과 표정은 번호로만 오간다")
	t.eq(Wire.read(Wire.pack("move", [1, "둥실 방아춤", 2]), false), [], "번호가 아닌 춤은 버린다")
	t.ok(Wire.may_ask({"type": "DANCE", "place_id": "sol.mars"}), "손님도 춤을 배운다")
	t.eq(Wire.read(Wire.pack("hero", ["가".repeat(200)]), false), [], "너무 긴 글은 버린다")
	t.eq(Wire.read(Wire.pack("ask", [1, {"type": "BUILD", "x": NAN}]), false), [], "수가 아닌 값은 버린다")
	t.eq(Wire.read(Wire.pack("ask", [1, {"a": {"b": {"c": 1}}}]), false), [], "여러 겹으로 싼 값은 버린다")
	var fat := PackedByteArray()
	fat.resize(Wire.SMALL + 1)
	t.eq(Wire.read(fat, false), [], "너무 큰 말은 풀어 보지도 않는다")
	for kind: String in Wire.SHAPES:
		t.ok(kind in Wire.FROM_GUEST or kind in Wire.FROM_HOST, "%s 는 누군가 하는 말이다" % kind)
	for type: String in Wire.GUEST_COMMANDS:
		t.ok(type in Schema.SURFACE_COLONY_COMMANDS + Schema.REMOTE_COLONY_COMMANDS + Schema.SURFACE_BOND_COMMANDS + Schema.BOND_COMMANDS + Schema.LETTER_COMMANDS, "%s 는 있는 명령이다" % type)
	for type: String in Schema.NAVIGATION_COMMANDS + ["CHOOSE_HERO", "SET_SPEED", "SET_PAUSED", "WRITE_CAPSULE", "OPEN_CAPSULE"]:
		t.ok(not Wire.may_ask({"type": type}), "%s 는 선장만 한다" % type)
	t.ok(not Wire.may_ask({}) and not Wire.may_ask({"type": 3}), "명령이 아닌 것은 부탁할 수 없다")


static func _pose(t: RefCounted) -> void:
	var way := Vector3(0.3, 0.8, -0.5).normalized()
	var heading := Vector3(0.7, -0.1, 0.4).normalized()
	var bytes := Wire.pack_pose(way, heading, 1.15, 3.4, 2)
	t.eq(bytes.size(), 16, "걷는 모습은 16바이트")
	var pose := Wire.read_pose(bytes)
	t.ok(way.angle_to(pose["way"]) * 160.0 < 0.02, "서 있는 자리가 2cm 안으로 맞는다")
	t.ok(heading.angle_to(pose["heading"]) < 0.001, "바라보는 쪽이 맞는다")
	t.near(pose["speed"], 1.15, 0.01, "걸음 빠르기")
	t.near(pose["up"], 3.4, 0.06, "뛴 높이")
	t.eq(pose["doing"], 2, "하는 일")
	t.eq(Wire.read_pose(PackedByteArray([1, 2])), {}, "짧은 몸짓은 버린다")
	var empty := PackedByteArray()
	empty.resize(16)
	t.eq(Wire.read_pose(empty), {}, "방향이 없는 몸짓은 버린다")


static func _state(t: RefCounted) -> void:
	var host: RefCounted = t.session(11)
	t.teleport(host, "sol.mars")
	t.patch(host, func(state: Dictionary) -> void: state["capsule"] = {"place": "gaiabh1", "text": "혼자만 볼 편지", "written": 1, "due": 5000})
	var packed: Array = Wire.pack_state(host.state())
	var opened := Wire.open_state(packed[0], packed[1])
	t.eq(Wire.digest(opened), Wire.digest(host.state()), "상태를 묶었다 풀어도 그대로다")
	t.ok(not var_to_str(opened).contains("혼자만 볼 편지"), "시간 우체통에 쓴 글은 남에게 보내지 않는다")
	t.eq(Schema.validate_state(opened), "", "받은 상태가 규칙에 맞는다")
	t.eq(Wire.open_state(12, PackedByteArray([1, 2, 3])), {}, "깨진 상태는 받지 않는다")
	t.eq(Wire.open_state(Wire.UNPACKED + 1, packed[1]), {}, "너무 크게 펼쳐지는 상태는 받지 않는다")


static func _rooms(t: RefCounted) -> void:
	for address: String in ["192.168.0.12", "10.0.0.3", "172.16.4.5", "172.31.255.1"]:
		t.ok(Nearby.is_home(address), "%s 는 집 안 주소" % address)
	for address: String in ["8.8.8.8", "172.32.0.1", "192.169.0.1", "300.1.1.1", "10.0.0", "fe80::1", "집"]:
		t.ok(not Nearby.is_home(address), "%s 는 집 안 주소가 아니다" % address)
	t.eq(Nearby.tidy(" 192.168.0. 12 "), "192.168.0.12", "빈칸은 지운다")
	t.eq(Nearby.tidy("example.com"), "", "바깥 주소로는 가지 않는다")
	t.eq(Nearby.read(var_to_bytes(["DearUniverse", Wire.NUMBER, "haru", 2])), {"hero": "haru", "count": 2, "same": true}, "방 소식을 읽는다")
	t.eq(Nearby.read(var_to_bytes(["DearUniverse", Wire.NUMBER, "haru"])), {}, "모자란 소식은 버린다")
	t.eq(Nearby.read(var_to_bytes([1, 2, 3, 4])), {}, "남의 소식은 버린다")
	var faces: Array = [
		{"friendly": "vEthernet (Default Switch)", "name": "{1}", "addresses": ["192.168.160.1"]},
		{"friendly": "Wi-Fi 2", "name": "{2}", "addresses": ["fe80::1", "10.0.0.7"]},
		{"friendly": "이더넷", "name": "{3}", "addresses": ["192.168.50.64"]},
		{"friendly": "모바일 핫스팟", "name": "{4}", "addresses": ["192.168.137.1"]},
	]
	t.eq(Nearby.order(faces), ["192.168.50.64", "10.0.0.7", "192.168.137.1", "192.168.160.1"], "가상 랜의 주소는 맨 뒤로 보낸다")
	for shape: Array in [[{"who": 0, "do": {"sticks": [true, false, true, true], "falls": range(16).map(func(one: int) -> float: return one * 0.5), "out": false}}, true],
			[{"who": 0, "do": {"falls": [{"at": Vector2.ONE}]}}, false]]:
		t.eq(Wire.plain(shape[0]), shape[1], "윷 던지기는 납작하게 펴야 받아들여진다")


## 선장 하나와 손님 둘. 말은 저마다 다른 시간만큼 늦게 닿고, 보낸 차례대로 닿는다.
class Post:
	var t: RefCounted
	var sessions: Array = []
	var links: Array = []
	var boxes: Dictionary = {}            ## [보낸 이, 받는 이] → [[닿는 때, 말], …]
	var now := 0
	var denied := 0
	var lost := 0
	var rng := RandomNumberGenerator.new()

	func _init(harness: RefCounted, guests: int, seed: int, place: String) -> void:
		t = harness
		rng.seed = seed
		var host: RefCounted = t.session(seed)
		host.autosave_enabled = false
		t.teleport(host, place)
		sessions = [host]
		for _guest: int in range(guests):
			var session: RefCounted = t.session(1)
			session.autosave_enabled = false
			sessions.append(session)
		for who: int in range(sessions.size()):
			var shared: RefCounted = Shared.new().setup(sessions[who], who)
			sessions[who].shared = shared
			links.append(shared)
			shared.send.connect(_carry.bind(who))
			if who > 0:
				var packed: Array = Wire.pack_state(host.state())
				t.ok(shared.take_state(Wire.open_state(packed[0], packed[1])), "손님 %d 이 여행을 받았다" % who)

	func _carry(kind: String, items: Array, from: int) -> void:
		for to: int in (range(1, sessions.size()) if from == 0 else [0]):
			_put(from, to, kind, items)

	func _put(from: int, to: int, kind: String, items: Array) -> void:
		var key := [from, to]
		if not boxes.has(key):
			boxes[key] = []
		var due := now + rng.randi_range(1, 9)
		if not boxes[key].is_empty():
			due = maxi(due, boxes[key][-1][0])
		boxes[key].append([due, Wire.pack(kind, items)])

	## 세션과 약속이 서로를 붙잡고 있으므로 다 쓰면 놓아준다.
	func close() -> void:
		for session: RefCounted in sessions:
			session.shared = null
		for shared: RefCounted in links:
			shared.send.disconnect(_carry)

	func step() -> void:
		now += 1
		for key: Array in boxes:
			while not boxes[key].is_empty() and boxes[key][0][0] <= now:
				_open(key[0], key[1], Wire.read(boxes[key].pop_front()[1], key[0] == 0))

	func settle() -> void:
		for _turn: int in range(60):
			step()

	func _open(from: int, to: int, got: Array) -> void:
		var shared: RefCounted = links[to]
		match got[0]:
			"ask":
				var done: Array = shared.asked(from, got[1], got[2])
				if not done[0]:
					denied += 1
					_put(0, from, "deny", [got[1], done[1]])
			"lost":
				lost += 1
				_put(0, from, "state", Wire.pack_state(sessions[0].state()))
			"state": shared.take_state(Wire.open_state(got[1], got[2]))
			"did":
				if not shared.did(got[1], got[2], got[3]):
					_put(to, 0, "lost", [])
			"deny": shared.denied(got[1], got[2])
			"tick":
				if not shared.tick_to(got[1]):
					_put(to, 0, "lost", [])
			"check":
				if not shared.check(got[1], got[2]):
					_put(to, 0, "lost", [])


static func _together(t: RefCounted) -> void:
	for seed: int in range(6):
		var place: String = ["sol.mars", "sol.pluto", "sol.saturn.titan"][seed % 3]
		var post := Post.new(t, 2, 40 + seed, place)
		var done := 0
		for turn: int in range(160):
			post.step()
			if turn % 5 == 0:
				post.sessions[0].advance(1.0)
				for who: int in [1, 2]:
					post.sessions[who].advance(1.0)
			if post.rng.randf() < 0.5:
				var who: int = post.rng.randi_range(0, 2)
				if post.sessions[who].dispatch(_something(post.rng, place))["ok"]:
					done += 1
		post.settle()
		var marks: Array = post.sessions.map(func(session: RefCounted) -> String: return Wire.digest(session.state()))
		t.eq(marks, [marks[0], marks[0], marks[0]], "%s: 세 사람이 %d가지 일을 섞어 한 뒤에도 여행이 똑같다(되돌린 일 %d)" % [place, done, post.denied])
		t.eq(post.lost, 0, "%s: 다시 받아야 할 만큼 어긋난 적이 없다" % place)
		t.ok(int(post.sessions[0].state()["tick"]) >= 30, "%s: 시간도 함께 흘렀다" % place)
		post.close()


static func _something(rng: RandomNumberGenerator, place: String) -> Dictionary:
	match rng.randi_range(0, 6):
		0, 1: return {"type": "GREET", "place_id": place, "neighbour_id": rng.randi_range(0, 4)}
		2, 3: return {"type": "COLLECT", "place_id": place, "item_id": rng.randi_range(0, 4)}
		4: return {"type": "PLAY", "place_id": place, "stars": rng.randi_range(1, 3)}
		5: return {"type": "SPIN", "place_id": place}
	return {"type": "GAZE", "place_id": place}


## 둘이 같은 물건을 거의 함께 주웠다: 먼저 닿은 쪽만 되고, 늦은 쪽은 되돌아간다.
static func _denied(t: RefCounted) -> void:
	var post := Post.new(t, 2, 7, "sol.mars")
	var told: Array = []
	post.links[2].refused.connect(func(message: String) -> void: told.append(message))
	var command := {"type": "COLLECT", "place_id": "sol.mars", "item_id": 1}
	t.ok(post.sessions[0].dispatch(command)["ok"], "선장이 주웠다")
	t.ok(post.sessions[2].dispatch(command)["ok"], "손님 화면에서도 일단 줍는다")
	post.settle()
	t.eq(post.denied, 1, "늦은 쪽의 부탁은 받아들여지지 않는다")
	t.eq(told.size(), 1, "늦은 사람에게 까닭을 알린다")
	t.eq(Wire.digest(post.sessions[2].state()), Wire.digest(post.sessions[0].state()), "되돌린 다음에는 같은 여행이다")
	t.eq(Schema.bond_of(post.sessions[2].state(), "sol.mars")["found"], [1], "하나만 주웠다")
	post.close()


## 같은 별에서 저마다 따로 놀았다: 늦게 끝낸 친구도 연료를 받는다.
static func _apart(t: RefCounted) -> void:
	var post := Post.new(t, 2, 11, "sol.mars")
	post.sessions[0].dispatch({"type": "GREET", "place_id": "sol.mars", "neighbour_id": 0})
	post.settle()
	var began := int(post.sessions[1].state()["tick"])
	for who: int in [1, 2]:
		for _second: int in range(6):
			post.sessions[0].advance(1.0)
			post.settle()
		t.ok(post.sessions[who].dispatch({"type": "PLAY", "place_id": "sol.mars", "stars": 2, "began": began})["ok"], "손님 %d 이 놀이를 마쳤다" % who)
		post.settle()
	t.eq(post.denied, 0, "늦게 끝낸 친구의 놀이도 받아들여진다")
	t.eq(Schema.bond_of(post.sessions[0].state(), "sol.mars")["plays"], 2, "두 판 모두 적힌다")
	t.eq(Wire.digest(post.sessions[2].state()), Wire.digest(post.sessions[0].state()), "따로 놀고 나서도 같은 여행이다")
	post.close()


## 상태가 어긋나면 지문으로 알아차리고 다시 받는다.
static func _lost(t: RefCounted) -> void:
	var post := Post.new(t, 1, 9, "sol.mars")
	t.patch(post.sessions[1], func(state: Dictionary) -> void: state["ship"]["fuel"] = 1)
	for _turn: int in range(200):
		post.step()
		if _turn % 4 == 0:
			post.sessions[0].advance(1.0)
	post.settle()
	t.ok(post.lost >= 1, "어긋난 것을 알아차렸다")
	t.eq(Wire.digest(post.sessions[1].state()), Wire.digest(post.sessions[0].state()), "다시 받아서 똑같아졌다")
	post.close()


static func _captain(t: RefCounted) -> void:
	var post := Post.new(t, 1, 12, "sol.mars")
	var guest: RefCounted = post.sessions[1]
	var result: Dictionary = guest.dispatch({"type": "TAKEOFF"})
	t.ok(not result["ok"] and result["code"] == "CAPTAIN_ONLY", "손님은 로켓을 띄우지 않는다")
	t.ok(not str(result["message"]).is_empty(), "왜 안 되는지 알려 준다")
	t.ok(not guest.save_game()["ok"], "손님의 저장 파일에 남의 여행을 덮어쓰지 않는다")
	t.ok(guest.visiting() and not post.sessions[0].visiting(), "누가 손님인지 안다")
	guest.own_hero = "kkomul"
	t.eq(guest.hero_id(), "kkomul", "손님은 제 집배원으로 걷는다")
	t.eq(guest.captain_id(), post.sessions[0].hero_id(), "이웃은 선장의 여행 그대로다")
	var told: Array = []
	var watch := func(_state: Dictionary) -> void: told.append(not post.boxes.get([0, 1], []).is_empty())
	post.settle()
	post.sessions[0].state_changed.connect(watch)
	t.ok(post.sessions[0].dispatch({"type": "TAKEOFF"})["ok"], "선장은 로켓을 띄운다")
	t.eq(told, [true], "선장의 화면이 바뀌기 전에 친구들에게 먼저 알린다")
	post.sessions[0].state_changed.disconnect(watch)
	post.settle()
	t.eq(guest.state()["ship"]["mode"], post.sessions[0].state()["ship"]["mode"], "손님도 함께 떠오른다")
	post.close()
	t.eq(Shared.refusal("x") == Shared.refusal("CAPTAIN_ONLY"), false, "까닭마다 말이 다르다")
