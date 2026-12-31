extends Node
## 여러 컴퓨터가 이어진 여행과 시합을 스스로 해 보는 검사. 프로그램을 셋 띄워 서로 잇는다(이 컴퓨터 안에서만).
##   godot --path . -- --link=host   /  --link=guest1  /  --link=guest2      (tools/link_check.sh 가 한꺼번에 돌린다)
##   godot --headless --path . -- --link=waitnet   에픽으로 방을 열고 번호를 적어 준 다음, 그 번호로 들어오는 친구를 맞는다(열쇠가 있어야 한다).
##   godot --headless --path . -- --link=wait      컴퓨터가 방을 열고 2분 동안 사람 손으로 들어오는 친구를 맞는다. 가상 휴대폰에서는 주소 10.0.2.2 로 들어온다.

const Schema := preload("res://src/contracts/schema.gd")
const Wire := preload("res://src/link/wire.gd")
const Crew := preload("res://scenes/surface/crew.gd")
const SurfaceView := preload("res://scenes/surface/surface_view.gd")
const RoomView := preload("res://scenes/together/room_view.gd")
const RoomSheet := preload("res://scenes/together/room_sheet.gd")
const GuestSheet := preload("res://scenes/ui/guest_sheet.gd")
const TitleView := preload("res://scenes/title/title_view.gd")
const DuelSheet := preload("res://scenes/together/duel_sheet.gd")
const LatePeer := preload("res://src/dev/late_peer.gd")
const PlanetMap := preload("res://scenes/surface/planet_projection.gd")
const Own := preload("res://src/content/own_world.gd")
const Home := preload("res://src/home/home.gd")
const Stand := preload("res://src/home/stand.gd")
const Records := preload("res://src/ui/records.gd")
const Maker := preload("res://src/content/maker.gd")
const PlaySheet := preload("res://scenes/ui/play_sheet.gd")
const RADIUS := 160.0
const HOLE := "gaiabh1"
const FAR := "andromeda.library"        ## 소원으로 데려가는 가장 먼 마을
const TYPED := "수아별"          ## 선장이 직접 적은 행성 이름
const ROUNDS := 7                 ## 시합 한 번에 일곱 놀이를 모두 해 본다
const SINGLES := ["pairmail", "moonjump", "lavafloor"]       ## 시합에 나오지 않아 따로 한 판씩 해 보는 놀이

var _main: Node
var _role := ""
var _only := ""
var _good := 0
var _bad := 0
var _farewell := ""                                            ## 방이 닫힐 때 들은 말
var _late := int(OS.get_environment("LATE"))                    ## 인터넷처럼 늦게 닿게 할 때 한쪽으로 가는 시간(밀리초)
var _slow := maxf(1.0, float(OS.get_environment("SLOW")))      ## 일부러 바쁘게 한 컴퓨터에서 돌릴 때는 SLOW=4 처럼 더 기다린다


## GAME=pairmail 처럼 하나만 고를 수 있다
func _singles() -> Array:
	return SINGLES if not OS.has_environment("GAME") else [OS.get_environment("GAME")]


## 이름 뒤에 +trip, +mine, +hole, +games, +race, +duel 을 붙이면(host+race) 그것만 해 본다. 여섯을 나란히 돌릴 수 있게 저마다 다른 문을 쓴다.
func setup(main: Node, argument: String) -> void:
	_main = main
	var words := argument.trim_prefix("--link=").split("+")
	_role = words[0]
	_only = words[1] if words.size() > 1 else ""
	main.link.port = Wire.PORT + 10 * (1 + ["trip", "games", "race", "duel", "mine", "hole"].find(_only)) + (100 if OS.has_environment("LATE") else 0)      # 보통 길과 늦은 길을 함께 돌려도 방이 섞이지 않는다


func _ready() -> void:
	if OS.has_environment("SLOW"):
		_watch()
	_main.link.closed.connect(func(message: String) -> void:
		_farewell = message
		print("끊김  %s  %s" % [_role, message])
	)
	_main.link.told.connect(func(words: String, _kind: String) -> void: print("소식  %s  %s" % [_role, words]))
	_main.session.save_store.delete_all()          # 검사만 쓰는 저장 파일(user://dev_link/)
	await get_tree().create_timer(0.5).timeout
	if _role.begins_with("wait"):
		_main.link.port = Wire.PORT
		await _greet_a_person()
	elif _role == "host":
		await _host()
	else:
		await _guest(1 if _role == "guest1" else 2)
	print("끝  %s  통과 %d, 실패 %d" % [_role, _good, _bad])
	get_tree().quit(1 if _bad > 0 else 0)


## 화면이 1초 넘게 멈춘 때를 적는다.
func _watch() -> void:
	var last := Time.get_ticks_msec()
	while is_inside_tree():
		await get_tree().process_frame
		var now := Time.get_ticks_msec()
		if now - last > 1000:
			print("멈춤  %s  %.1f초  (%s까지)" % [_role, (now - last) / 1000.0, Time.get_time_string_from_system()])
		last = now


func _ok(good: bool, words: String) -> void:
	if good:
		_good += 1
	else:
		_bad += 1
	print("%s  %s  %s" % ["통과" if good else "실패", _role, words])


## 될 때까지 기다린다. 끝내 안 되면 실패로 적는다.
func _until(test: Callable, words: String, seconds: float = 25.0) -> bool:
	var left := seconds * _slow
	while left > 0.0:
		if test.call():
			_ok(true, words)
			return true
		await get_tree().process_frame
		left -= get_process_delta_time()
	_ok(false, words)
	return false


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _state() -> Dictionary:
	return _main.session.state()


func _on_ground(place: String) -> bool:
	return _main.view is SurfaceView and _state()["ship"]["mode"] == Schema.SURFACE and _state()["ship"]["body_id"] == place and not _main.view._landing


func _gap(seat: int, to: Vector3) -> float:
	var crew: Node3D = _main.view.get("crew")
	return PlanetMap.radius * (crew.people[seat]["way"] as Vector3).angle_to(to) if crew != null and crew.people.has(seat) else INF


## 사람이 들어오면 함께 지구로 떠나, 말카드와 춤을 보이고 친구가 하는 일을 적는다.
func _greet_a_person() -> void:
	var link: Node = _main.link
	if _role == "waitnet":
		_main.net.open("haru")
		if not await _until(func() -> bool: return link.leading(), "에픽에 방을 열었다", 30.0):
			return
		print("방 번호  %s" % _main.net.spaced(_main.net.number))
	else:
		_ok(link.host("haru", "127.0.0.1") == OK, "방을 연다")
		_main.open_room()
	if not await _until(func() -> bool: return link.crew.size() == 2, "친구가 들어왔다", 120.0):
		return
	await _wait(6.0)
	_main.travel_together()
	await _until(func() -> bool: return _on_ground(Schema.EARTH), "지구에 내렸다")
	await _until(func() -> bool: return _main.view.crew != null and _main.view.crew.people.size() == 1 and _main.view.crew.people.values()[0]["doing"] == Crew.WALK, "친구가 곁에 섰다", 60.0)
	var from: Vector3 = _main.view.crew.people.values()[0]["way"]
	_main.say_card(1)
	await _wait(4.0)
	_main.view.toggle_dance()
	_main.view.floor_.feel(1)
	await _until(func() -> bool: return not link.crew.has(1) or RADIUS * from.angle_to(_main.view.crew.people[1]["way"]) > 5.0, "친구가 걷는 것이 보인다", 60.0)
	await _until(func() -> bool: return not link.crew.has(1) or not Schema.bond_of(_state(), Schema.EARTH)["greeted"].is_empty(), "친구가 이웃에게 인사했다", 60.0)
	await _wait(10.0)
	print("어긋남 %d번" % link.losses)
	link.leave()


# ───────────────────────── 선장 ─────────────────────────

func _host() -> void:
	if _only in ["", "trip"]:
		await _host_trip()
	if _only == "mine":
		await _host_mine()
	elif _only == "hole":
		await _host_hole()
	elif _only != "trip":
		await _host_match()


func _host_trip() -> void:
	var link: Node = _main.link
	var opened := _open("haru")
	_ok(opened == OK, "방을 연다 (%s)" % error_string(opened))
	if opened != OK:
		return
	_main.open_room()
	if not await _until(func() -> bool: return link.crew.size() == 3, "친구 둘이 들어왔다"):
		return
	var heroes: Array = link.crew.values()
	_ok(heroes[0] != heroes[1] and heroes[1] != heroes[2] and heroes[0] != heroes[2], "모두 다른 집배원이다: %s" % [heroes])
	_main.travel_together()
	if not await _until(func() -> bool: return _on_ground(Schema.EARTH), "지구에 내렸다"):
		return
	print("함께 내린 지구의 세계 번호 %d" % _state()["world_seed"])
	await _until(func() -> bool: return _main.view.crew != null and _main.view.crew.people.size() == 2 and _main.view.crew.people.values().all(func(one: Dictionary) -> bool: return one["doing"] == Crew.WALK), "친구 둘이 곁에 섰다")
	await _until(func() -> bool: return Schema.bond_of(_state(), Schema.EARTH)["greeted"].size() == 2, "친구들이 이웃 둘에게 한 인사가 내 여행에 적혔다", 40.0)
	await _until(func() -> bool: return _gap(1, Vector3(0.5, 0.8, 0.33).normalized()) < 12.0, "첫째 친구가 걸어간 자리가 보인다", 40.0)
	_main.say_card(1)
	await _until(func() -> bool: return _main._slip != null, "첫째 친구의 놀이 쪽지가 왔다", 40.0)
	if _main._slip != null:
		_main._slip._answer(true)
	if not await _until(func() -> bool: return _main.view.get("stage") != null, "놀이 무대에 섰다"):
		return
	await _play_along()
	await _until(func() -> bool: return Schema.bond_of(_state(), Schema.EARTH)["best"] > 0, "함께 딴 별이 적혔다", 60.0)
	await _until(func() -> bool: return _main.view.stage == null, "마을로 돌아왔다")
	await _until(func() -> bool: return link.playing().is_empty(), "친구도 놀이를 마쳤다")
	var quote: Dictionary = _main.session.navigation.quote(_state(), Schema.MOON)
	_ok(quote["ok"], "달까지 갈 연료가 있다")
	_main.depart(Schema.MOON, false, true)
	await _wait(0.4)
	_ok(_main.sheet() != null and _main.sheet().has_method("setup_first"), "떠나기 앞에 국장님이 첫 편지를 건넨다")
	if _main.sheet() != null and _main.sheet().has_method("setup_first"):
		_main.sheet()._take()
	_ok(_state()["first_letter"], "첫 편지가 모두의 가방에 들었다")
	await _until(func() -> bool: return _main.view != null and _state()["ship"]["mode"] != Schema.SURFACE, "이륙했다", 40.0)
	await _until(func() -> bool: return _state()["ship"]["mode"] == Schema.ORBIT, "달에 닿았다", 90.0)
	_main.session.dispatch({"type": "LAND", "body_id": Schema.MOON})
	await _until(func() -> bool: return _on_ground(Schema.MOON), "달에 내렸다")
	await _until(func() -> bool: return _main.view.crew != null and _main.view.crew.people.size() == 2, "친구들도 달에 내렸다")
	await _until(func() -> bool: return not _main.view._landing, "로켓에서 내렸다")
	_main.view.toggle_dance()
	_main.view.floor_.feel(1)
	_ok(not _main.view.floor_.id.is_empty(), "친구들 앞에서 춤을 춘다: %s" % _main.view.floor_.id)
	await _until(func() -> bool: return _moving(1) == [_main.view.crew.people[1]["hero"], "wink"], "첫째 친구가 자기 춤을 추며 찡긋하는 것이 보인다", 60.0)
	await _wait(4.0)                   # 늦게 내린 둘째 친구도 볼 때까지 조금 더 춘다
	_main.close_sheet()
	_ok(_main.view.floor_.id.is_empty(), "춤을 그친다")
	await _until(func() -> bool: return not Schema.bond_of(_state(), Schema.MOON)["found"].is_empty(), "둘째 친구가 숨은 물건을 찾았다", 60.0)
	_ok(_main.session.dispatch({"type": "DELIVER", "place_id": Schema.MOON})["ok"], "선장이 첫 편지를 전했다")
	_main.open_envelope()
	var envelope: Control = _main.sheet()
	var before: String = envelope.subheading.text
	if await _until(func() -> bool: return _state()["mark"] == "hands", "첫째 친구가 봉투에 그린 그림이 왔다"):
		_ok(_main.sheet() == envelope and envelope.subheading.text != before and "1" in envelope.subheading.text and envelope._acts.get_child(0) is Button, "펼쳐 둔 봉투에 첫 그림이 생기고 고르기가 접혔다")
	_main.close_sheet()
	await _wait(3.0)
	_ok(link.losses == 0, "상태가 어긋나 다시 보낸 적이 없다(%d번)" % link.losses)
	print("지문  %d  %s" % [_state()["tick"], Wire.digest(_state())])
	_main.show_title()
	_ok(not link.on(), "여행을 마치고 방을 닫았다")


## 멀리 가기 시합과 행성 깃발 대결
## 내 별을 가진 선장이 친구 둘을 데려간다. 직접 적은 이름은 친구에게 가지 않고, 꾸미는 것은 선장만 한다.
func _host_mine() -> void:
	var link: Node = _main.link
	_main.session.begin(360, "haru")
	var kept: Dictionary = _main.session.state().duplicate(true)
	kept["mail"] = 3
	kept["first_letter"] = true
	kept["ship"]["fuel"] = 40
	kept["slips"] = ["neighbour", "lost", "light", "home"]
	kept["home"] = {"star": "orange", "reach": 2, "tilt": 1, "moons": 2, "words": 312, "name": TYPED, "since": 0, "fuel_at": 0, "next": 1}.merged(Schema.home_blank())
	kept["home"]["stock"] = {"iron": 20, "quartz": 20}
	kept["bonds"]["sol.mars"] = Schema.new_bond().merged({"points": 60, "greeted": [0, 1]}, true)
	_ok(_main.session.save_store.save(kept)["ok"], "내 별이 있는 여행을 저장해 두었다")
	if _open("haru") != OK:
		_ok(false, "방을 연다")
		return
	_main.open_room()
	if not await _until(func() -> bool: return link.crew.size() == 3, "친구 둘이 들어왔다"):
		return
	_main.travel_together()
	if not await _until(func() -> bool: return _on_ground(Schema.EARTH) and _main.view.crew != null and _main.view.crew.people.size() == 2, "하던 여행을 이어 친구들과 지구에 섰다", 40.0):
		return
	_ok(Own.name_of(_state()["home"]) == TYPED, "내 화면에는 직접 적은 이름이 보인다")
	await _wait(2.0)
	_main.depart(Own.PLANET, false, true)
	await _until(func() -> bool: return _main.view != null and _state()["ship"]["mode"] != Schema.SURFACE, "내 행성으로 떠났다", 40.0)
	_ok(int(_state()["ship"]["fuel"]) == 10, "연료 30을 썼다(남은 연료 %d)" % int(_state()["ship"]["fuel"]))
	await _until(func() -> bool: return _state()["ship"]["mode"] == Schema.ORBIT, "내 행성에 닿았다", 120.0)
	_main.session.dispatch({"type": "LAND", "body_id": Own.PLANET})
	if not await _until(func() -> bool: return _on_ground(Own.PLANET) and not _main.view._landing and _main.view.crew != null and _main.view.crew.people.size() == 2, "친구들과 내 행성에 내렸다", 60.0):
		return
	await _wait(3.0)
	for thing: String in ["bell", "tree", "house"]:
		_ok(_put(thing), "%s 놓기" % thing)
		await _wait(1.0)
	var first: Dictionary = _state()["home"]["things"][0]
	_ok(_main.session.dispatch({"type": "HOME_MOVE", "id": first["id"], "at": first["at"], "turn": 7})["ok"], "종을 돌려 놓는다")
	# 시내를 내고 그 위로 길을 긋는다. 울타리는 그었다가 지운다
	var out := _dry_way()
	for line: Array in [["brook", 60.0, -16.0, 60.0, 16.0], ["stones", 44.0, 0.0, 76.0, 0.0], ["fence", 70.0, -14.0, 70.0, 14.0]]:
		var points: Array = []
		for step: int in range(9):
			var share := step / 8.0
			points.append(Home.pack(Vector2.from_angle(out) * lerpf(line[1], line[3], share) + Vector2.from_angle(out + PI * 0.5) * lerpf(line[2], line[4], share)))
		_ok(_main.session.dispatch({"type": "HOME_DRAW", "kind": line[0], "points": points})["ok"], "선을 긋는다: %s" % line[0])
	_ok(_main.session.dispatch({"type": "HOME_ERASE", "id": _state()["home"]["lines"][-1]["id"]})["ok"], "울타리를 지운다")
	await _wait(0.5)
	_ok(_main.view.garden.laid.decks.size() == 1, "길이 시내를 건너는 자리에 다리가 선다")
	# 핵까지 파서 얻은 쇠 둘로 나침반을 만든다
	_ok(_main.view.garden.dig({"at": Home.pack(Vector2.from_angle(out) * 50.0), "turn": 0}).is_empty(), "땅을 판다")
	var pit: int = _state()["home"]["things"][-1]["id"]
	_ok(_main.view.garden.dig({"id": pit}).is_empty() and _main.view.garden.dig({"id": pit}).is_empty(), "핵까지 판다")
	_ok(_main.session.dispatch({"type": "HOME_FIRE", "one": "iron", "two": "iron"})["ok"] and _state()["home"]["made"] == ["compass"], "가마에서 나침반을 만든다")
	await _wait(0.5)
	print("선  %d" % _main.view.garden.laid.print_of())            # 연못이 앉은 자리의 징검돌까지 비킨 다음
	_ok(_main.session.dispatch({"type": "HOME_FUEL"})["ok"], "햇빛 연료를 담는다(%d)" % int(_state()["ship"]["fuel"]))
	# 셋을 놓았으니 지구의 이웃이 놀러 온다. 부탁을 들어주고 의자에 앉는다
	await _until(func() -> bool: return _main.view.guest.ready_to_talk(), "손님이 내려왔다", 30.0)
	await _wait(16.0)            # 친구가 그사이 손님에게 걸어가 이야기한다
	var house: Vector2 = _main.view.garden.things[_state()["home"]["things"][2]["id"]]["flat"]
	for step: int in range(120):
		var spot := house + Vector2.from_angle(step * 0.7) * (9.0 + step * 0.08)
		if _main.view.garden.why_not("postbox", spot).is_empty():
			_ok(_main.session.dispatch({"type": "HOME_PUT", "kind": "postbox", "at": Home.pack(spot), "turn": 0})["ok"], "빨간 집에서 %.1f m 떨어진 곳에 우체통을 놓는다" % spot.distance_to(house))
			break
	await _wait(0.5)
	_ok(_main.view.guest.met() and _main.session.dispatch({"type": "HOME_THANK"})["ok"], "부탁을 들어주고 선물을 받는다: %s" % [_state()["home"]["stock"]])
	_ok(_put("bench"), "긴 의자 놓기")
	await _wait(0.6)
	_main.view.rest_on(_state()["home"]["things"][-1]["id"])
	await _wait(6.0)
	_ok(_main.view.resting >= 0, "의자에 앉아 쉰다")
	_main.close_sheet()
	# 배달 길을 걸고 햇빛 연료를 상에 담는다. 첫째 친구는 이기고 둘째 친구는 진다
	_ok(_put("playstand"), "놀이 푯말 놓기")
	await _wait(0.5)
	var stand: int = _state()["home"]["things"][-1]["id"]
	_ok(_main.session.dispatch({"type": "HOME_HANG", "id": stand, "kind": "route", "of": "", "tier": 0, "ease": 0, "mark": 300, "spots": [_state()["home"]["things"][0]["id"], _state()["home"]["things"][1]["id"]]})["ok"], "배달 길을 건다")
	_ok(_main.session.dispatch({"type": "HOME_FILL", "id": stand})["ok"] and Stand.of(_state(), stand)["fuel"] > 0, "상자에 연료를 담는다(%d)" % int(Stand.of(_state(), stand)["fuel"]))
	await _until(func() -> bool: return Stand.of(_state(), stand)["tries"] == 2, "친구 둘이 놀이를 했다", 40.0)
	var play := Stand.of(_state(), stand)
	_ok(play["wins"] == 1 and play["fuel"] == 0 and play["top"] == {"mark": 250, "who": play["top"].get("who", "")}, "이긴 친구가 상을 받아 가고 가장 빠른 기록이 남았다: %s" % [play])
	await _wait(3.0)
	# 별문을 짓고 화성에 짝문을 부쳐, 친구들과 함께 건너갔다가 돌아온다
	_ok(_main.session.dispatch({"type": "HOME_GATE"})["ok"] and _put("stargate") and _main.session.dispatch({"type": "HOME_JOIN", "place": "sol.mars"})["ok"], "별문을 세우고 화성에 짝문을 부친다")
	await _wait(1.0)
	var fuel: int = _state()["ship"]["fuel"]
	_main.pass_gate("sol.mars")
	await _until(func() -> bool: return _on_ground("sol.mars") and _main.view._gate != null and not _main.view._landing and _main.view.crew != null and _main.view.crew.people.size() == 2, "친구들과 별문을 지나 화성에 섰다", 30.0)
	_ok(int(_state()["ship"]["fuel"]) == fuel, "연료를 쓰지 않았다")
	await _wait(6.0)
	_main.pass_gate(Own.PLANET)
	await _until(func() -> bool: return _on_ground(Own.PLANET) and not _main.view._landing and _main.view.crew != null and _main.view.crew.people.size() == 2, "함께 내 행성으로 돌아왔다", 30.0)
	await _wait(3.0)
	# 빨간 집에 들어가 앉는다. 친구 둘도 따라 들어와 서로의 모습이 보인다
	var red: int = _state()["home"]["things"].filter(func(one: Dictionary) -> bool: return one["kind"] == "house")[0]["id"]
	_main.view.doors.enter({"kind": "home", "id": red})
	if await _until(func() -> bool: return _main.view.doors.inside != null and not _main.view.doors.busy, "빨간 집에 들어갔다", 20.0):
		var room: Control = _main.view.doors.inside
		var chair: int = room.scene.room["items"].filter(func(one: Dictionary) -> bool: return room.Inside.design_of(room.scene.designs, one["design"])["kind"] == "chair")[0]["id"]
		_ok(_main.session.dispatch({"type": "HOME_PAPER", "room": red, "side": "wall", "skin": [5, 1]})["ok"], "벽지를 바꾼다")
		await _wait(1.0)
		room.sit_on(chair)
		await _until(func() -> bool: return room.seat == chair, "의자에 앉았다", 12.0)
		await _until(func() -> bool: return room.tags.size() == 2, "친구 둘이 같은 방에 들어와 있다", 40.0)
		await _until(func() -> bool: return room.tags.is_empty(), "친구들이 먼저 나갔다", 40.0)
		_main.view.doors.leave()
		await _until(func() -> bool: return _main.view.doors.inside == null and not _main.view.doors.busy, "문밖으로 나왔다", 12.0)
	_ok(link.losses == 0, "상태가 어긋나 다시 보낸 적이 없다(%d번)" % link.losses)
	print("꾸밈  %s" % [_state()["home"]["things"]])
	await _wait(6.0)
	_main.show_title()
	_ok(not link.on(), "여행을 마치고 방을 닫았다")


## 블랙홀 곁의 선장이 친구 둘과 함께 떨어진다. 할 일은 나눠 하고, 소원은 선장이 빌어 모두를 먼 곳으로 데려간다
func _host_hole() -> void:
	var link: Node = _main.link
	_main.session.begin(360, "haru")
	var kept: Dictionary = _main.session.state().duplicate(true)
	kept["mail"] = 3
	kept["first_letter"] = true
	kept["ship"].merge({"fuel": 9, "body_id": HOLE, "mode": Schema.ORBIT}, true)
	kept["discovered"].append(HOLE)
	_ok(_main.session.save_store.save(kept)["ok"], "블랙홀 곁에 있는 여행을 저장해 두었다")
	if _open("haru") != OK:
		_ok(false, "방을 연다")
		return
	_main.open_room()
	if not await _until(func() -> bool: return link.crew.size() == 3, "친구 둘이 들어왔다"):
		return
	_main.travel_together()
	if not await _until(func() -> bool: return _by_hole(), "친구들과 블랙홀 곁에 떴다", 40.0):
		return
	await _wait(6.0)                   # 친구들이 먼저 떨어지려다 거절당하는 동안
	_ok(_state()["ship"]["body_id"] == HOLE, "친구가 다가가도 배는 그대로다")
	if not await _fall_step(3):
		return
	if not await _until(func() -> bool: return _on_ground(Maker.PLACE) and _main.view.crew != null and _main.view.crew.people.size() == 2, "친구들과 숨은 행성에 내렸다", 60.0):
		return
	_ok(int(_state()["ship"]["fuel"]) == 9, "떨어지는 데는 연료가 들지 않는다")
	await _until(func() -> bool: return int(_state()["maker"]["marks"].get("quiz", 0)) == 3, "첫째 친구가 푼 문제가 내 여행에 적혔다", 60.0)
	await _until(func() -> bool: return _state()["maker"]["letters"] == [0], "둘째 친구가 주운 편지가 내 여행에 적혔다", 60.0)
	for key: String in Maker.KEYS:
		if not Maker.NEED.has(key) and key != "quiz":
			_ok(_main.session.dispatch({"type": "MAKER_MARK", "key": key, "stars": 3})["ok"], "할 일을 마쳤다: %s" % key)
	_ok(Maker.score(_state()["maker"]) >= Maker.GOAL and _state()["maker"]["half"], "소원을 빌 점수가 모였다(%d점)" % Maker.score(_state()["maker"]))
	await _wait(4.0)
	print("선  %s" % [_state()["maker"]])
	_main.make_wish("place", FAR)
	await _until(func() -> bool: return _state()["ship"]["body_id"] == FAR, "소원대로 먼 곳에 닿았다: %s" % FAR, 60.0)
	if _state()["ship"]["mode"] != Schema.SURFACE:
		await _wait(1.0)
		_main.session.dispatch({"type": "LAND", "body_id": FAR})
	await _until(func() -> bool: return _on_ground(FAR) and _main.view.crew != null and _main.view.crew.people.size() == 2, "친구들과 함께 내렸다", 60.0)
	_ok(is_equal_approx(PlanetMap.radius, RADIUS), "여기서는 다시 보통 크기다")
	await _wait(3.0)
	_ok(link.losses == 0, "상태가 어긋나 다시 보낸 적이 없다(%d번)" % link.losses)
	_main.show_title()
	_ok(not link.on(), "여행을 마치고 방을 닫았다")


func _by_hole() -> bool:
	return _state()["ship"]["body_id"] == HOLE and _state()["ship"]["mode"] == Schema.ORBIT and _main.view != null and _main.view.get("fall") != null


## 까만 원으로 steps 걸음 다가간다
func _fall_step(steps: int) -> bool:
	var fall: Node = _main.view.fall
	for step: int in range(steps):
		await _wait(1.4)
		if not is_instance_valid(fall) or not fall.pull(10.0):
			_ok(false, "%d걸음째 다가가지 못했다" % (step + 1))
			return false
	return true


func _guest_hole(number: int) -> void:
	var link: Node = _main.link
	await _wait(1.0 + number * 0.4)
	if not await _knock("haru"):
		return
	if not await _until(func() -> bool: return _by_hole(), "선장의 여행을 받아 블랙홀 곁에 떴다", 60.0):
		return
	if number == 1:
		await _fall_step(3)
		await _wait(0.4)
		_ok(_by_hole() and not _main.view.fall.diving, "친구 혼자서는 떨어지지 않는다")
	if not await _until(func() -> bool: return _on_ground(Maker.PLACE) and _main.view.crew != null and _main.view.crew.people.has(0), "선장을 따라 숨은 행성에 내렸다", 90.0):
		return
	_ok(is_equal_approx(PlanetMap.radius, Maker.RADIUS), "내 게임에서도 두 배 크다")
	var gap := _gap(0, _main.view.walker.normal)
	_ok(gap > 1.6 and gap < 40.0, "선장 곁에, 겹치지 않게 섰다(%.1fm)" % gap)
	for command: Dictionary in [{"type": "HOLE"}, {"type": "TAKEOFF"}, {"type": "MAKER_WISH", "wish": "fuel", "body_id": ""}]:
		_ok(not _main.session.dispatch(command)["ok"], "손님은 할 수 없다: %s" % command["type"])
	await _wait(1.0)
	if number == 1:
		_ok(_main.session.dispatch({"type": "MAKER_MARK", "key": "quiz", "stars": 3})["ok"], "친구도 할 일을 한다")
	else:
		_ok(_main.session.dispatch({"type": "MAKER_PICK", "what": "letters", "index": 0})["ok"], "친구도 편지를 줍는다")
	await _until(func() -> bool: return Maker.score(_state()["maker"]) >= Maker.GOAL, "선장이 모은 점수가 내 화면에도 있다", 60.0)
	await _wait(1.0)
	print("선  %s" % [_state()["maker"]])
	_main.make_wish("place", FAR)
	await _wait(0.5)
	_ok(not _state()["maker"]["wished"] or _state()["ship"]["body_id"] == FAR, "소원은 친구가 빌지 못한다")
	await _until(func() -> bool: return _on_ground(FAR), "선장의 소원을 따라 먼 곳에 내렸다", 90.0)
	await _until(func() -> bool: return not link.on() and _main.view is TitleView, "선장이 방을 닫자 첫 화면으로 돌아왔다", 60.0)
	_ok(not _main.session.save_store.has_save(), "내 저장 파일에는 아무것도 적지 않았다")


## 선장이 꾸민 집에 따라 들어가, 앉아 있는 선장과 다른 친구를 만나고 나온다
func _visit_captain() -> void:
	if not await _until(func() -> bool: return _state()["home"]["rooms"].size() == 1 and _state()["home"]["rooms"][0]["wall"] == [5, 1], "선장이 꾸민 방이 내 게임에도 있다", 60.0):
		return
	var view: Node3D = _main.view
	await _until(func() -> bool: return _main.view.crew.people[0]["doing"] in [Crew.ROOM, Crew.ROOM_SIT] and not _main.view.crew.people[0]["node"].visible, "집에 들어간 선장은 밖에서 보이지 않는다", 5.0)
	view.doors.enter({"kind": "home", "id": _state()["home"]["rooms"][0]["id"]})
	if not await _until(func() -> bool: return view.doors.inside != null and not view.doors.busy, "선장의 집에 들어갔다", 20.0):
		return
	var room: Control = view.doors.inside
	_ok(not view.doors.mine() and not _main.hud._base_tool.visible, "남의 집은 꾸미지 못한다")
	await _until(func() -> bool: return room.tags.size() == 2, "선장과 다른 친구가 같은 방에 있다", 40.0)
	await _until(func() -> bool: return room.people.any(func(one: Dictionary) -> bool: return one.get("friend", -1) == 0 and one["node"].seated > 0.9), "선장이 의자에 앉아 있는 모습이 보인다", 20.0)
	room.walk_to(Vector2(-3.0 if _main.link.seat == 1 else 3.0, 2.0))
	await _wait(4.0)
	view.doors.leave()
	await _until(func() -> bool: return view.doors.inside == null and not view.doors.busy, "문밖으로 나왔다", 12.0)


## 시내와 길을 그어 볼 만한 마른 들이 있는 쪽
func _dry_way() -> float:
	for step: int in range(48):
		var way := step * TAU / 48.0
		var dry := true
		for ahead: int in range(40, 81, 5):
			for side: int in range(-20, 21, 5):
				if _main.view.world.is_wet(Vector2.from_angle(way) * ahead + Vector2.from_angle(way + PI * 0.5) * side):
					dry = false
		if dry:
			return way
	return 0.0


## 행성을 빙 돌며 처음으로 놓을 수 있는 자리에 놓는다.
func _put(thing: String) -> bool:
	for step: int in range(200):
		var spot := Vector2.from_angle(step * 2.4) * (34.0 + step * 0.5)
		if _main.view.garden.why_not(thing, spot).is_empty():
			return _main.session.dispatch({"type": "HOME_PUT", "kind": thing, "at": Home.pack(spot), "turn": 0})["ok"]
	return false


func _host_match() -> void:
	var link: Node = _main.link
	await _wait(1.0)
	var opened := _open("nabi")
	_ok(opened == OK, "방을 다시 연다 (%s)" % error_string(opened))
	if opened != OK:
		return
	_main.open_room()
	if not await _until(func() -> bool: return link.crew.size() == 3, "친구 둘이 다시 들어왔다"):
		return
	if _only in ["", "games"]:
		for id: String in _singles():
			link.begin("game", {"game": id, "seats": [0, 1], "seed": 41})
			await _single(id)
			link.back_to_room()
			await _until(func() -> bool: return _main.sheet() is RoomSheet and link.mode.is_empty(), "%s 뒤에 방으로 돌아왔다" % id)
			await _wait(2.0)
	if _only not in ["duel", "games"]:
		link.begin("race", {"rounds": ROUNDS, "seats": [0, 1], "seed": int(OS.get_environment("SEED")) if OS.has_environment("SEED") else 20261225})
		await _race()
		link.back_to_room()
		await _until(func() -> bool: return _main.sheet() is RoomSheet, "방으로 돌아왔다")
	if _only not in ["race", "games"]:
		await _wait(2.0)
		link.begin("duel", {"planets": 2, "seats": [0, 1, 2], "seed": 77, "wheel": true})
		await _duel()
		link.back_to_room()
		await _until(func() -> bool: return _main.sheet() is RoomSheet, "대결을 마치고 방으로 돌아왔다")
	await _wait(3.0)
	link.leave()


# ───────────────────────── 손님 ─────────────────────────

func _guest(number: int) -> void:
	if _only in ["", "trip"]:
		await _guest_trip(number)
	if _only == "mine":
		await _guest_mine(number)
	elif _only == "hole":
		await _guest_hole(number)
	elif _only != "trip":
		await _guest_match(number)


## 방을 연다. LATE=75 를 주면 인터넷처럼 한쪽으로 가는 데 그만큼(밀리초) 걸리는 길로 잇는다.
func _open(hero: String) -> Error:
	var link: Node = _main.link
	if _late <= 0:
		return link.host(hero, "127.0.0.1")
	var peer := ENetMultiplayerPeer.new()
	peer.set_bind_ip("127.0.0.1")
	var error := peer.create_server(link.port, Wire.CROWD - 1)
	if error == OK:
		link.host_on(LatePeer.new().wrap(peer, _late), hero)
		link.kind = "net"
	return error


func _enter(hero: String) -> void:
	var link: Node = _main.link
	if _late <= 0:
		link.join("127.0.0.1", hero)
		return
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client("127.0.0.1", link.port) == OK:
		link.join_on(LatePeer.new().wrap(peer, _late), hero)
		link.kind = "net"


## 선장이 아직 방을 열지 않았으면 열릴 때까지 다시 두드린다.
func _knock(hero: String) -> bool:
	var link: Node = _main.link
	return await _until(func() -> bool:
		if not link.on() and not link.knocking():
			_enter(hero)
		return link.on()
	, "방을 두드려 들어간다", 60.0)


func _guest_trip(number: int) -> void:
	var link: Node = _main.link
	await _wait(1.0 + number * 0.4)
	# 앞 단계에서 실패를 기록하면 첫 화면에 없는 마을 사람들을 계속 찾지 않는다.
	if not await _knock("haru"):
		return
	if not await _until(func() -> bool: return link.on() and _main.sheet() is RoomSheet, "방에 들어왔다"):
		return
	if not await _until(func() -> bool: return _on_ground(Schema.EARTH), "선장의 여행을 받아 지구에 내렸다", 40.0):
		return
	if not await _until(func() -> bool: return _on_ground(Schema.EARTH) and _main.view.crew != null and _main.view.crew.people.has(0), "선장이 보인다"):
		return
	var feet: Vector3 = _main.view.walker.normal
	var gap := _gap(0, feet)
	_ok(is_finite(gap) and gap > 3.4, "선장과 겹치지 않게 내렸다(%.1fm)" % gap)
	var across: Vector3 = _main.view.walker.heading.cross(feet).normalized()
	var side := absf(across.dot(_main.view.crew.people[0]["way"] - feet)) * RADIUS
	_ok(side >= 2.9, "내 앞에 선장과 나란히 보일 틈이 있다(옆으로 %.1fm)" % side)
	_ok(_main.session.visiting() and _main.session.hero_id() == link.crew[link.seat], "나는 %s 로 걷는다" % _main.session.hero_id())
	await _wait(1.0)
	var mine: int = link.seat
	_main.session.dispatch({"type": "GREET", "place_id": Schema.EARTH, "neighbour_id": mine})
	_ok(Schema.bond_of(_state(), Schema.EARTH)["greeted"].has(mine), "내가 한 인사가 곧바로 적혔다")
	_ok(not _main.session.dispatch({"type": "TAKEOFF"})["ok"], "손님은 로켓을 띄우지 못한다")
	if mine == 1:
		var there := Vector3(0.5, 0.8, 0.33).normalized()
		_main.view.walker.walk_to(there)
		await _until(func() -> bool: return _main.view.walker.distance_to(there) < 12.0, "걸어갔다", 30.0)
		await _until(func() -> bool: return _main.view._calls != null and not _main.view._calls._bubbles.is_empty(), "선장의 외계어 카드가 보인다")
		_main.view.play_game(0)
		await _wait(0.5)
		var game: Control = _main.sheet()
		_ok(link.friends_at(Schema.EARTH).has(0), "선장을 부를 수 있다")
		game._ask_friend(0)
		await _play_along()
		await _until(func() -> bool: return _main.view.stage == null, "마을로 돌아왔다")
		_ok(Schema.bond_of(_state(), Schema.EARTH)["best"] > 0, "함께 딴 별이 적혔다")
	if not await _until(func() -> bool: return _on_ground(Schema.MOON), "선장을 따라 달에 내렸다", 200.0):
		return
	await _until(func() -> bool: return _moving(0)[1] == "love", "선장이 하트 눈을 한 것이 보인다", 60.0)
	var shown := _moving(0)
	_ok(not shown[0].is_empty() and shown[1] == "love", "선장의 춤과 하트 눈이 함께 보인다: %s" % [shown])
	if mine == 1:
		await _until(func() -> bool: return not _main.view._landing, "로켓에서 내렸다")
		_main.view.toggle_dance()
		_main.view.floor_.feel(3)
	await _until(func() -> bool: return _moving(0) == ["", ""], "선장이 춤을 그친 것도 보인다", 60.0)
	if mine == 1:
		await _wait(1.0)
		_main.close_sheet()
	if mine == 2:
		var thing: Dictionary = _main.view._hidden[0]
		_main.view.walker.walk_to(thing["way"])
		await _until(func() -> bool: return not Schema.bond_of(_state(), Schema.MOON)["found"].is_empty(), "숨은 물건을 찾았다", 60.0)
	else:
		var before: int = _main.view._hidden.size()
		await _until(func() -> bool: return _main.view._hidden.size() < before, "친구가 찾은 물건이 내 화면에서도 사라졌다", 60.0)
	if await _until(func() -> bool: return _state()["mail"] == 1, "선장이 절구에게 첫 편지를 전했다"):
		if mine == 1:
			_main.open_envelope()
			var pick: Node = _main.sheet()._acts.get_child(0)
			if pick.has_signal("picked"):
				pick.picked.emit("hands")
			_ok(_state()["mark"] == "hands" and "1" in _main.sheet().subheading.text, "손잡은 두 사람을 고른 즉시 한 장이 보인다")
			_main.close_sheet()
		else:
			await _until(func() -> bool: return _state()["mark"] == "hands", "내가 고르지 않아도 첫째 친구와 같은 그림이다")
	await _until(func() -> bool: return not link.on() and _main.view is TitleView, "선장이 방을 닫자 첫 화면으로 돌아왔다", 40.0)
	_ok(not _main.session.save_store.has_save(), "내 저장 파일에는 아무것도 적지 않았다")


func _guest_mine(number: int) -> void:
	var link: Node = _main.link
	await _wait(1.0 + number * 0.4)
	if not await _knock("haru"):
		return
	if not await _until(func() -> bool: return _on_ground(Schema.EARTH), "선장의 여행을 받아 지구에 내렸다", 60.0):
		return
	var called := Own.name_of(_state()["home"])
	_ok(str(_state()["home"]["name"]).is_empty() and TYPED not in called and not called.is_empty(), "직접 적은 이름 대신 낱말로 지은 이름이 보인다: %s" % called)
	if not await _until(func() -> bool: return _on_ground(Own.PLANET) and not _main.view._landing, "선장을 따라 선장의 행성에 내렸다", 200.0):
		return
	_ok(not _main.hud._base_tool.visible and not _main.view.garden.mine(), "손님에게는 꾸미기 단추가 없다")
	for command: Dictionary in [{"type": "HOME_PUT", "kind": "bell", "at": [400, 0], "turn": 0}, {"type": "HOME_FUEL"}, {"type": "HOME_SIGN", "name": "내 것"},
			{"type": "HOME_DRAW", "kind": "stones", "points": [[400, 0], [600, 0]]}, {"type": "HOME_ERASE", "id": 1},
			{"type": "HOME_DIG", "at": [400, 0], "turn": 0}, {"type": "HOME_FIRE", "one": "iron", "two": "iron"},
			{"type": "HOME_HOST"}, {"type": "HOME_THANK"}, {"type": "HOME_BYE"}, {"type": "HOME_GATE"}, {"type": "HOME_JOIN", "place": "sol.mars"}, {"type": "GATE", "body_id": "sol.mars"},
			{"type": "HOME_MAKE", "star": "red", "reach": 0, "tilt": 0, "moons": 0, "words": 3}]:
		var result: Dictionary = _main.session.dispatch(command)
		_ok(not result["ok"] and "선장" in str(result["message"]), "손님은 할 수 없다: %s" % command["type"])
	await _until(func() -> bool: return _main.view.garden.things.size() == 3, "선장이 놓는 물건이 내 화면에도 선다", 60.0)
	await _until(func() -> bool: return _state()["home"]["things"].size() == 3 and _state()["home"]["things"][0]["turn"] == 7, "돌려 놓은 것도 보인다", 40.0)
	await _until(func() -> bool: return _state()["home"]["lines"].size() == 2 and _main.view.garden.laid.decks.size() == 1, "선장이 낸 시내와 길과 다리가 내 화면에도 있다", 40.0)
	await _until(func() -> bool: return _state()["home"]["things"].size() == 4 and _state()["home"]["things"][3]["kind"] == "pond" and _state()["home"]["made"] == ["compass"], "선장이 판 연못과 만든 물건이 내 게임에도 있다", 40.0)
	await _wait(0.4)
	_ok(_main.view.garden.things.values().any(func(one: Dictionary) -> bool: return one["kind"] == "pond"), "연못이 내 화면에도 보인다")
	var deck: Dictionary = _main.view.garden.laid.decks[0] if not _main.view.garden.laid.decks.is_empty() else {}
	if not deck.is_empty() and number == 2:
		_main.view.walker.put(PlanetMap.from_sphere(deck["way"]), Vector2.RIGHT)
		await _wait(0.4)
		_ok(_main.view.walker.hero.global_position.length() > 160.0 + _main.view.garden.laid._ground(deck["way"]) + 1.0, "손님도 다리 위에 선다")
	print("선  %d" % _main.view.garden.laid.print_of())
	if number == 1:
		_main.view.ride()
		await _wait(2.0)
		_ok(_main.view.get("riding") != null, "손님도 오르골을 듣는다")
		_main.close_sheet()
	await _until(func() -> bool: return _main.view.guest.ready_to_talk(), "선장의 행성에 온 손님이 내 화면에도 내려왔다", 60.0)
	if number == 2:
		_main.view.see_guest()
		await _until(func() -> bool: return _main.sheet() is GuestSheet, "친구도 손님과 이야기한다", 40.0)
		await _wait(0.5)
		_main.close_sheet()
	await _until(func() -> bool: return not _state()["home"]["guest"].is_empty() and _state()["home"]["guest"]["done"], "선장이 부탁을 들어주었다", 60.0)
	await _until(func() -> bool: return _main.view.crew != null and _main.view.crew.people[0]["node"].seated > 0.9, "선장이 의자에 앉은 모습이 보인다", 60.0)
	# 친구가 건 놀이를 하고, 이기면 받은 연료가 내 게임의 꾸러미에 남는다
	await _until(func() -> bool: return _state()["home"]["plays"].size() == 1 and _state()["home"]["plays"][0]["fuel"] > 0, "선장이 건 놀이와 상이 내 화면에도 있다", 60.0)
	if not _state()["home"]["plays"].is_empty():
		var stand: int = _state()["home"]["plays"][0]["id"]
		var prize: int = _state()["home"]["plays"][0]["fuel"]
		var had := Records.parcels()
		if number == 2:
			await _until(func() -> bool: return Stand.of(_state(), stand)["tries"] == 1, "첫째 친구가 먼저 했다", 30.0)
		else:
			_main.view.open_stand(stand)
			await _wait(1.0)
			_ok(_main.sheet() is PlaySheet, "푯말의 종이를 편다")
		_main.view._report(stand, 250 if number == 1 else 900)
		await _until(func() -> bool: return Stand.of(_state(), stand)["tries"] == 2, "둘 다 놀이를 했다", 30.0)
		await _wait(0.5)
		_ok(Records.parcels() - had == (prize if number == 1 else 0), "이긴 친구만 상을 꾸러미로 받는다(%d)" % (Records.parcels() - had))
		_main.close_sheet()
	if await _until(func() -> bool: return _on_ground("sol.mars") and _main.view.passing and not _main.view._landing and _main.view.walker.perch == null, "선장을 따라 별문에서 걸어 나왔다", 60.0):
		_ok(_main.view._gate != null and _main.view.walker.flat().distance_to(_main.view.world.gate) < 14.0, "짝문 곁에 섰다")
		await _wait(1.5)
		var least := INF
		for one: Dictionary in _main.view.crew.people.values():
			least = minf(least, one["node"].global_position.distance_to(_main.view.walker.hero.global_position))
		_ok(least > 1.6, "서로 겹쳐 서지 않는다(%.1f m)" % least)
		_main.pass_gate(Own.PLANET)
		await _wait(0.5)
		_ok(_on_ground("sol.mars"), "손님은 혼자 문으로 떠나지 못한다")
	await _until(func() -> bool: return _on_ground(Own.PLANET) and not _main.view._landing, "선장을 따라 돌아왔다", 40.0)
	await _visit_captain()
	print("꾸밈  %s" % [_state()["home"]["things"]])
	await _until(func() -> bool: return not link.on() and _main.view is TitleView, "선장이 방을 닫자 첫 화면으로 돌아왔다", 60.0)
	_ok(not _main.session.save_store.has_save(), "내 저장 파일에는 아무것도 적지 않았다")


func _guest_match(number: int) -> void:
	var link: Node = _main.link
	await _wait(2.0 + (number - 1) * 0.5)
	if not await _knock("bori"):
		return
	if not await _until(func() -> bool: return link.on(), "방에 다시 들어왔다"):
		return
	if _only in ["", "games"]:
		for id: String in _singles():
			await _until(func() -> bool: return link.mode == "game", "선장이 %s 놀이를 골랐다" % id)
			if link.seat == 1:
				await _single(id)
			await _until(func() -> bool: return _main.sheet() is RoomSheet and link.mode.is_empty(), "%s 뒤에 방으로 돌아왔다" % id, 200.0)
	if _only not in ["duel", "games"]:
		await _until(func() -> bool: return link.mode == "race", "선장이 시합을 시작했다")
		if link.seat == 1:
			await _race()
		await _until(func() -> bool: return _main.sheet() is RoomSheet and link.mode.is_empty(), "방으로 돌아왔다", 2400.0)
	if _only not in ["race", "games"]:
		await _duel()
	await _until(func() -> bool: return not link.on(), "방이 닫혔다", 60.0)
	if not OS.has_environment("SLOW"):
		_ok(_farewell == "선장이 방을 닫았어요.", "선장이 방을 닫았다고 들었다: %s" % _farewell)


# ───────────────────────── 함께 하는 일 ─────────────────────────

## 내 화면에서 그 자리의 친구가 추는 춤과 짓는 표정
func _moving(seat: int) -> Array:
	if _main.view.get("crew") == null or not _main.view.crew.people.has(seat):
		return ["", ""]
	var node: Node3D = _main.view.crew.people[seat]["node"]
	return [node.dancing(), node.feeling()]



## 지금 펼친 놀이를 스스로 끝까지 한다.
func _play_along() -> void:
	var game: Control = _main.sheet()
	game.auto = true
	game.begin_now()
	if not await _until(func() -> bool: return not is_instance_valid(game) or game.phase == "result", "놀이를 끝까지 했다(%s)" % game._id(), 150.0):
		return
	print("승부  %s  %d" % [game._id(), game.winner()])
	await _wait(1.5)
	game.leave()


## 방에서 놀이 하나만 골라 끝까지 겨룬다.
func _single(id: String) -> void:
	if not await _until(func() -> bool: return _main.view is RoomView and _main.view._sheet != null, "%s 무대에 섰다" % id):
		return
	var game: Control = _main.view._sheet
	game.auto = true
	game.begin_now()
	if not await _until(func() -> bool: return not is_instance_valid(game) or game.phase == "result", "%s 끝까지 했다" % id, 200.0 if not OS.has_environment("GAME") else 75.0):
		print("멈춤  %s  %s" % [id, ["phase", "_step", "_inbox", "_goals", "_at", "_asked", "here", "first"].map(func(key: String) -> String: return "%s=%s" % [key, game.get(key)])])
		if game.get("mail") != null:
			print("멈춤  %s" % [["round", "pasted", "met", "halves", "misses", "slips"].map(func(key: String) -> String: return "%s=%s" % [key, game.mail.get(key)])])
		return
	# 둘이서 한 통은 이긴 쪽이 없으므로 봉투가 두 컴퓨터에서 똑같이 채워졌는지 견준다
	print("한판  %s  %d%s" % [id, game.winner(), "  %d통, 어긋남 %d번, 별 %d, 받는 이 %s" % [game.mail.round, game.mail.slips, game._earned, game._met_list] if id == "pairmail" else ""])
	await _wait(2.0)
	if id == "pairmail":
		await _again(game)


## 먼저 누른 쪽은 친구를 기다린다. 두 번째에도 엇갈린 말이 섞이지 않고 세 통이 같아야 한다.
func _again(game: Control) -> void:
	var before: RefCounted = game.mail
	if _role != "host":
		await _wait(0.9)
	game.restart()
	if not await _until(func() -> bool: return is_instance_valid(game) and game.phase in ["ready", "play"], "둘이서 한 통을 다시 시작했다"):
		return
	_ok(game.mail.first == 1 - before.first, "분류 담당이 바뀌었다")
	_ok(game.mail.letters != before.letters, "새 편지를 받았다")
	if not await _until(func() -> bool: return is_instance_valid(game) and game.phase == "result", "두 번째 판도 끝냈다", 100.0):
		return
	_ok(game.mail.round == 3, "다시 세 통을 보냈다")
	print("한판  pairmail 다시  분류 %d, 편지 %d, 어긋남 %d번, 별 %d, 받는 이 %s" % [game.mail.first, hash([game.mail.cast, game.mail.letters]), game.mail.slips, game._earned, game._met_list])
	await _wait(2.0)


func _race() -> void:
	if not await _until(func() -> bool: return _main.view is RoomView, "시합이 시작됐다"):
		return
	Engine.time_scale = 3.0
	var view: Node3D = _main.view
	view.auto = true
	if view._sheet != null and "auto" in view._sheet:
		view._sheet.auto = true
	var race: RefCounted = view.race
	var left := 1500.0
	var seen := ""
	while left > 0.0 and is_instance_valid(view) and not (view._sheet is RoomView.RaceSheet and view._sheet.phase == "over"):
		if _in_play(view) and view._sheet.phase == "result" and view._sheet._result != null:
			await _wait(0.8)
			if _in_play(view):
				view._sheet.leave()
				await _wait(1.0)
		if _in_play(view) and seen != "%d %s" % [race.played, view._sheet._id()]:
			seen = "%d %s" % [race.played, view._sheet._id()]
			print("놀이  %s" % seen)
		await get_tree().process_frame
		left -= get_process_delta_time()
	Engine.time_scale = 1.0
	if not race.over():
		var stuck: Control = view._sheet
		print("멈춤  %s  %s" % [stuck.get_script().resource_path, ["phase", "time", "_state", "_turn", "_bonus", "_inbox", "_pal_set", "_over", "_claimed"].map(func(key: String) -> String: return "%s=%s" % [key, stuck.get(key)])])
	_ok(race.over(), "시합을 끝까지 했다")
	print("시합  %s  %s" % [race.played, race.at])


## 행성 깃발 대결. 첫 행성은 첫째 손님이, 둘째 행성은 선장이 먼저 점수를 모은다.
func _duel() -> void:
	var seat: int = _main.link.seat
	await _until(func() -> bool: return _main.duel != null and _main.sheet() is DuelSheet, "대결이 시작됐다", 60.0)
	var run: Node = _main.duel
	for number: int in range(2):
		await _wait(0.3 + seat * 0.3)
		_main.sheet()._arrive()
		_main.sheet()._wheel.spin()
		await _until(func() -> bool: return _main.sheet() is DuelSheet and _main.sheet()._wheel.done, "돌림판이 멈췄다", 20.0)
		# 첫 행성에서는 도전장을 한 사람만 받고, 둘째 행성에서는 보내지 않는다
		if run.rules.asker == seat:
			if number == 0:
				run.choose("dare", 2)
			else:
				run.choose("skip", 0)
		if number == 0:
			await _until(func() -> bool: return run.rules.extra == 2, "도전장이 모두에게 왔다")
			if run.rules.asker != seat:
				run.choose("answer", 1 if seat == 1 else 0)
		await _until(func() -> bool: return run.rules.settled(), "도전장의 답이 정해졌다")
		print("깃발판  %d %d %d %s" % [number, run.rules.worth, run.rules.extra, run.rules.answers.keys().size()])
		run.set_out()
		var place: String = run.rules.places[number]
		await _until(func() -> bool: return _on_ground(place), "%s에 내렸다" % place, 40.0)
		await _until(func() -> bool: return _main.view.crew != null and _main.view.crew.people.size() == 2, "친구 둘도 같은 행성에 있다", 40.0)
		_ok(Schema.bond_of(_state(), place)["points"] == 0 and _main.session.hero_id() == _main.link.crew[seat], "0점에서 %s 시작한다" % _main.session.hero_id())
		_main.session.dispatch({"type": "GREET", "place_id": place, "neighbour_id": seat})
		await _until(func() -> bool: return not is_instance_valid(run) or run.rules.at > number or run.rules.points.values().min() >= 6, "모두의 점수가 보인다")
		if seat == (1 if number == 0 else 0):
			for index: int in range(5):
				_main.session.dispatch({"type": "GREET", "place_id": place, "neighbour_id": index})
			_main.session.dispatch({"type": "PLAY", "place_id": place, "stars": 3})
		await _until(func() -> bool: return is_instance_valid(run) and run.phase == "card" and run.rules.at == number + 1, "깃발이 꽂혔다", 60.0)
		if not is_instance_valid(run):
			return
	print("깃발  %s %s" % [run.rules.flags, run.rules.score])
	_ok(run.rules.over() and 0 in run.rules.winners(), "뒤지던 선장이 마지막 행성에서 따라잡았다")
	await _wait(2.0)


func _in_play(view: Node3D) -> bool:
	return is_instance_valid(view) and is_instance_valid(view._sheet) and view._sheet.has_method("begin_now")
