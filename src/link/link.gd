extends Node
## 같이 놀기의 연결. 한 사람(선장)이 방을 열고 나머지가 들어온다. 손님끼리의 말도 선장을 거쳐 간다.
## 길은 MultiplayerPeer 하나만 알면 된다. 같은 와이파이에서는 ENet, 인터넷에서는 에픽의 길, 스팀에서는 스팀의 길을 넣는다.

signal crew_changed                              ## 누가 들어오거나 나가거나 집배원이나 이름표를 바꿨다
signal opened                                    ## 방에 들어왔다(손님)
signal closed(message: String)                   ## 연결이 끝났다
signal started(kind: String, options: Dictionary)
signal stopped                                   ## 선장이 방으로 돌아갔다
signal shared_ready                              ## 선장의 여행을 받았다(손님)
signal posed(seat: int, place: String, pose: Dictionary)
signal carded(seat: int, number: int)
signal moved(seat: int, dance: int, face: int)   ## 춤 번호(-1 이면 그만), 표정 번호(-1 이면 평소 얼굴)
signal lifting                                   ## 선장이 이륙을 시작했다
signal called(seat: int, game: Dictionary)
signal replied(seat: int, yes: bool)
signal played(seat: int, round_: int, what: Dictionary)
signal told(words: String, kind: String)

const Say := preload("res://src/core/say.gd")
const Korean := preload("res://src/core/korean.gd")
const Wire := preload("res://src/link/wire.gd")
const Pal := preload("res://src/link/pal.gd")
const Nicknames := preload("res://src/content/nicknames.gd")
const Crew := preload("res://scenes/surface/crew.gd")
const Shared := preload("res://src/link/shared_trip.gd")
const Stand := preload("res://src/home/stand.gd")
const Hearing := preload("res://src/content/hearing.gd")
const Records := preload("res://src/ui/records.gd")
const PATIENCE := 12.0                           ## 들어오겠다는 인사나 대답을 기다리는 시간(초)
const FAR := 25.0                                ## 인터넷에서는 중계소를 찾는 동안 더 기다린다
const STALL := 30000                             ## 친구의 컴퓨터가 행성을 불러오느라 이만큼(밀리초) 멈춰도 떠난 것으로 보지 않는다. ENet 은 본디 6초쯤이면 끊는다
const FAREWELL := 60                             ## 방을 닫을 때 작별 인사가 먼저 닿도록 기다리는 시간(밀리초)
const TALK_LIMIT := 150                          ## 한 사람이 1초에 보낼 수 있는 말(걷는 모습 빼고)

var seat := -1                                   ## 내 자리. 선장은 0, 이어지지 않았으면 -1
var crew: Dictionary = {}                        ## 자리 → 집배원
var badges: Dictionary = {}                      ## 자리 → 이름표 번호. 이름표가 없는 사람은 들어 있지 않다
var badge := Nicknames.NONE                      ## 내 이름표
var port := Wire.PORT                            ## 방의 문. 검사가 방 여럿을 나란히 열 때만 바꾼다
var kind := "wifi"                               ## 이어진 길: wifi | net | steam
var mode := ""                                   ## 방에서 기다리는 중이면 빈 글자, 아니면 trip | race | game
var options: Dictionary = {}
var shared: RefCounted                           ## 함께하는 여행(mode 가 trip 일 때)
var heroes: Array = []                           ## 고를 수 있는 집배원
var alone := false                               ## 이 컴퓨터 안에서만 연 방(검증용). 바깥에 알리지 않는다
var where: Dictionary = {}                       ## 자리 → [있는 곳, 하는 일]

var _peer: MultiplayerPeer
var _session: RefCounted
var _seats: Dictionary = {}                      ## 이어진 번호 → 자리(선장만 안다)
var _strangers: Dictionary = {}                  ## 이어졌지만 아직 인사하지 않은 번호 → 기다린 시간
var _wish := ""
var _waited := 0.0
var _talked: Dictionary = {}
var _second := 0.0
var _hailed := false
var nudge: Callable                              ## 끊기 전에 마지막 말을 내보내는 일(에픽의 길은 따로 불러 줘야 나간다)
var losses := 0                                  ## 상태가 어긋나 다시 보낸 횟수(검증용)


func setup(session: RefCounted) -> Node:
	_session = session
	heroes = session.worlds.hero_ids()
	return self


func _exit_tree() -> void:
	# 여럿이 여행하던 중 창을 닫아도 여행과 세션이 서로 붙잡지 않게 한다.
	_drop_shared()


func on() -> bool:
	return seat >= 0


## 들어가려고 두드리는 중
func knocking() -> bool:
	return _peer != null and seat < 0


func leading() -> bool:
	return seat == 0


## 같은 와이파이에 방을 알릴 때 뿌리는 것: 방을 연 집배원과 사람 수, 이름표 번호
func hello() -> Array:
	return [str(crew.get(0, "")), crew.size(), int(badges.get(0, Nicknames.NONE))]


## 친구를 부르는 이름: 이름표가 있으면 이름표, 없으면 집배원 이름
func seat_name(who: int) -> String:
	return Nicknames.read(badges[who]) if badges.has(who) else hero_name(who)


func hero_name(who: int) -> String:
	return str(_session.worlds.hero(str(crew.get(who, heroes[0])))["name"])


func others() -> Array:
	return crew.keys().filter(func(who: int) -> bool: return who != seat)


# ───────────────────────── 열고 들어가기 ─────────────────────────

## 같은 와이파이에 방을 연다. only: 이 컴퓨터 안에서만 열 때(검사) "127.0.0.1"
func host(hero: String, only: String = "") -> Error:
	var peer := ENetMultiplayerPeer.new()
	if not only.is_empty():
		peer.set_bind_ip(only)
	var error := peer.create_server(port, Wire.CROWD - 1)
	if error == OK:
		host_on(peer, hero)
		kind = "wifi"
		alone = not only.is_empty()
	return error


func join(address: String, hero: String) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_client(address, port)
	if error == OK:
		join_on(peer, hero)
		kind = "wifi"
	return error


func host_on(peer: MultiplayerPeer, hero: String) -> void:
	leave()
	_peer = peer
	seat = 0
	crew = {0: hero}
	badges = {}
	_pin(0, badge)
	_peer.peer_connected.connect(func(id: int) -> void:
		_strangers[id] = 0.0
		_be_patient(id)
	)
	_peer.peer_disconnected.connect(_gone)
	crew_changed.emit()


func join_on(peer: MultiplayerPeer, hero: String) -> void:
	leave()
	_peer = peer
	_wish = hero
	_waited = 0.0
	_hailed = false


## 스팀의 길은 따로 도는 일꾼이 지키므로 화면이 멈춰도 끊기지 않는다.
func _be_patient(id: int) -> void:
	if _peer is ENetMultiplayerPeer:
		(_peer as ENetMultiplayerPeer).get_peer(id).set_timeout(32, STALL, STALL * 2)


## 연결을 끊는다. 알릴 것이 없을 때는 아무 말도 하지 않는다.
func leave() -> void:
	if _peer != null:
		if _peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
			_post(0 if leading() else 1, "bye")
			_peer.poll()
			if not _seats.is_empty() or kind == "net":
				for _step: int in range(4):      # 인사와 끊는 신호가 한꺼번에 닿으면 친구 쪽에서 인사가 버려진다
					if kind == "net" and nudge.is_valid():
						nudge.call()
					OS.delay_msec(FAREWELL / 4)
		_peer.close()
	_peer = null
	seat = -1
	crew = {}
	badges = {}
	mode = ""
	options = {}
	_drop_shared()
	_seats = {}
	_strangers = {}
	where = {}


func _drop_shared() -> void:
	shared = null
	where = {}
	if _session != null:
		_session.shared = null
		_session.own_hero = ""


func _end(message: String) -> void:
	leave()
	closed.emit(message)


# ───────────────────────── 매 프레임 ─────────────────────────

func _process(delta: float) -> void:
	if _peer == null:
		return
	_peer.poll()
	_second += delta
	if _second > 1.0:
		_second = 0.0
		_talked = {}
	if _peer.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED:
		var unmet := Say.t("친구의 방에 이어지지 못했어요. 친구가 방을 닫지 않았는지 살펴보세요.") if kind != "wifi" else Say.t("방에 이어지지 못했어요. 방을 연 기기가 켜져 있는지, 같은 와이파이인지 살펴보세요.")
		_end(unmet if seat < 0 else Say.t("친구와 이어진 길이 끊겼어요."))
		return
	if seat < 0:
		_waited += delta
		if not _hailed and _peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
			_hailed = true
			_waited = 0.0
			_be_patient(1)
			_post(1, "hello", [Wire.NUMBER, version(), _wish, badge])
		elif _waited > (FAR if kind == "net" else PATIENCE):
			_end({
				"net": Say.t("친구의 방에서 대답이 없어요. 친구가 게임 화면을 켜 두었는지 물어보고 다시 들어가 보세요."),
				"steam": Say.t("친구의 방에서 대답이 없어요. 초대를 다시 받아 보세요."),
			}.get(kind, Say.t("방에서 대답이 없어요. 주소가 맞는지 다시 살펴보세요.")))
			return
	for id: int in _strangers.keys():
		_strangers[id] += delta
		if _strangers[id] > PATIENCE:
			_strangers.erase(id)
			_peer.disconnect_peer(id)
	while _peer != null and _peer.get_available_packet_count() > 0:
		var from := _peer.get_packet_peer()
		var bytes := _peer.get_packet()
		if leading():
			_hear_guest(from, Wire.read(bytes, false))
		elif from == 1:
			_hear_host(Wire.read(bytes, true))


static func version() -> String:
	return str(ProjectSettings.get_setting("application/config/version"))


## to: 이어진 번호. 0 이면 들어온 모두에게
func _post(to: int, kind: String, items: Array = []) -> void:
	if _peer == null or _peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	var bytes := Wire.pack(kind, items)
	_peer.transfer_mode = MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED if kind in Wire.QUICK else MultiplayerPeer.TRANSFER_MODE_RELIABLE
	for id: int in ([to] if to != 0 else _seats.keys()):
		_peer.set_target_peer(id)
		_peer.put_packet(bytes)


## 선장이 한 사람 빼고 모두에게
func _pass_on(except: int, kind: String, items: Array) -> void:
	for id: int in _seats:
		if _seats[id] != except:
			_post(id, kind, items)


func _peer_at(who: int) -> int:
	var found: Variant = _seats.find_key(who)
	return int(found) if found != null else -1


# ───────────────────────── 선장이 듣는 말 ─────────────────────────

func _hear_guest(from: int, got: Array) -> void:
	if got.is_empty():
		return
	if not _seats.has(from):
		if got[0] == "hello":
			_welcome(from, got[1], got[2], got[3], got[4])
		return
	var who: int = _seats[from]
	if got[0] != "pose":
		_talked[from] = int(_talked.get(from, 0)) + 1
		if _talked[from] > TALK_LIMIT:
			return
	# 누가 보냈는지는 말에 적힌 것이 아니라 이어진 길로 안다
	match got[0]:
		"hero":
			if mode.is_empty():
				crew[who] = _free_hero(got[1], who)
				_tell_crew()
		"badge":
			_pin(who, got[1])
			_tell_crew()
		"ask":
			if shared != null:
				var done: Array = shared.asked(who, got[1], got[2])
				if not done[0]:
					_post(from, "deny", [got[1], done[1]])
				else:
					_session.keep(got[2])
		"lost":
			if shared != null:
				losses += 1
				_send_trip(from)
		"pose":
			var pose := Wire.read_pose(got[3])
			if not pose.is_empty():
				_pass_on(who, "pose", [who, got[2], got[3]])
				_seen(who, got[2], pose)
		"card":
			_pass_on(who, "card", [who, got[2]])
			carded.emit(who, got[2])
		"move":
			_pass_on(who, "move", [who, got[2], got[3]])
			moved.emit(who, got[2], got[3])
		"call":
			if got[2] == 0:
				called.emit(who, got[3])
			elif _peer_at(got[2]) > 0:
				_post(_peer_at(got[2]), "call", [who, got[2], got[3]])
		"reply":
			if got[2] == 0:
				replied.emit(who, got[3])
			elif _peer_at(got[2]) > 0:
				_post(_peer_at(got[2]), "reply", [who, got[2], got[3]])
		"play":
			if got[2] <= 0:
				played.emit(who, got[3], got[4])
			if got[2] < 0:
				_pass_on(who, "play", [who, -1, got[3], got[4]])
			elif got[2] > 0 and _peer_at(got[2]) > 0:
				_post(_peer_at(got[2]), "play", [who, got[2], got[3], got[4]])
		"bye":
			_gone(from)


## 이름표를 적어 둔다. 모르는 번호는 이름표가 없는 것으로 본다.
func _pin(who: int, number: int) -> void:
	if Nicknames.known(number):
		badges[who] = number
	else:
		badges.erase(who)


func _welcome(from: int, number: int, theirs: String, hero: String, theirs_badge: int) -> void:
	_strangers.erase(from)
	var reason := ""
	if number != Wire.NUMBER or theirs != version():
		reason = "version"
	elif crew.size() >= Wire.CROWD:
		reason = "full"
	elif mode in ["race", "game", "duel"]:
		reason = "busy"
	if not reason.is_empty():
		_post(from, "no", [reason])
		_peer.poll()
		return
	var place := 1
	while crew.has(place):
		place += 1
	_seats[from] = place
	crew[place] = _free_hero(hero, place)
	_pin(place, theirs_badge)
	_tell_crew()
	told.emit(Say.t("%s 왔어요!") % _subject(place), "good")
	if mode == "trip":
		_post(from, "start", ["trip", {}])
		_send_trip(from)


## 고른 집배원을 남이 쓰고 있으면 비어 있는 다른 집배원
func _free_hero(wanted: String, who: int) -> String:
	var taken: Array = []
	for other: int in crew:
		if other != who:
			taken.append(crew[other])
	if wanted in heroes and wanted not in taken:
		return wanted
	var turn := maxi(heroes.find(wanted), 0)
	for step: int in range(heroes.size()):
		var next: String = heroes[(turn + step) % heroes.size()]
		if next not in taken:
			return next
	return heroes[0]


func _gone(from: int) -> void:
	_strangers.erase(from)
	if not _seats.has(from):
		return
	var who: int = _seats[from]
	var words := Say.t("%s 돌아갔어요.") % _subject(who)
	_seats.erase(from)
	crew.erase(who)
	badges.erase(who)
	where.erase(who)
	_tell_crew()
	told.emit(words, "info")


func _subject(who: int) -> String:
	return Korean.josa(seat_name(who), "이")


func _tell_crew() -> void:
	var list: Array = []
	for who: int in crew:
		list.append([who, crew[who], int(badges.get(who, Nicknames.NONE))])
	for id: int in _seats:
		_post(id, "crew", [_seats[id], list])
	crew_changed.emit()


# ───────────────────────── 손님이 듣는 말 ─────────────────────────

func _hear_host(got: Array) -> void:
	if got.is_empty():
		return
	match got[0]:
		"no":
			_end({
				"version": Say.t("두 기기에 깔린 Dear Universe의 판이 달라요. 같은 판으로 맞춘 다음 다시 들어와 주세요."),
				"full": Say.t("방이 꽉 찼어요. 한 방에는 네 사람까지 모일 수 있어요."),
				"busy": Say.t("지금 시합을 하고 있어요. 끝나면 다시 들어와 주세요."),
			}.get(got[1], Say.t("방에 들어갈 수 없어요.")))
		"crew":
			_take_crew(got[1], got[2])
		"start":
			mode = got[1]
			options = got[2]
			if mode == "trip":
				_share()
			else:
				_drop_shared()
				started.emit(mode, options)
		"stop":
			mode = ""
			_drop_shared()
			stopped.emit()
		"state":
			if shared != null:
				var state := Wire.open_state(got[1], got[2])
				if state.is_empty() or not shared.take_state(state):
					_end(Say.t("친구의 여행을 받지 못했어요. 다시 들어와 주세요."))
				else:
					shared_ready.emit()
		"did":
			if shared != null and not shared.did(got[1], got[2], got[3]):
				_post(1, "lost")
		"deny":
			if shared != null:
				shared.denied(got[1], got[2])
		"tick":
			if shared != null and not shared.tick_to(got[1]):
				_post(1, "lost")
		"check":
			if shared != null and not shared.check(got[1], got[2]):
				_post(1, "lost")
		"pose":
			var pose := Wire.read_pose(got[3])
			if not pose.is_empty():
				_seen(got[1], got[2], pose)
		"card": carded.emit(got[1], got[2])
		"move": moved.emit(got[1], got[2], got[3])
		"lift": lifting.emit()
		"call": called.emit(got[1], got[3])
		"reply": replied.emit(got[1], got[3])
		"play": played.emit(got[1], got[3], got[4])
		"bye": _end(Say.t("선장이 방을 닫았어요."))


func _take_crew(mine: int, list: Array) -> void:
	var next := {}
	var pinned := {}
	for one: Variant in list:
		if one is Array and one.size() == 3 and one[0] is int and one[2] is int and one[1] in heroes and one[0] >= 0 and one[0] < Wire.CROWD:
			next[one[0]] = one[1]
			if Nicknames.known(one[2]):
				pinned[one[0]] = one[2]
	if not next.has(mine):
		return
	var fresh := seat < 0
	if not fresh:
		for who: int in next:
			if not crew.has(who):
				crew = next
				badges = pinned
				told.emit(Say.t("%s 왔어요!") % _subject(who), "good")
		for who: int in crew:
			if not next.has(who):
				told.emit(Say.t("%s 돌아갔어요.") % _subject(who), "info")
	crew = next
	badges = pinned
	seat = mine
	for who: int in where.keys():
		if not crew.has(who):
			where.erase(who)
	if shared != null:
		shared.seat = mine
		_session.own_hero = crew[seat]
	if fresh:
		opened.emit()
	crew_changed.emit()


# ───────────────────────── 하는 일 ─────────────────────────

func choose_hero(hero: String) -> void:
	if leading():
		crew[0] = _free_hero(hero, 0)
		_tell_crew()
	elif on():
		_post(1, "hero", [hero])


## 이름표를 바꿔 단다. 방에 있으면 모두에게 알린다.
func choose_badge(number: int) -> void:
	badge = number
	if leading():
		_pin(0, number)
		_tell_crew()
	elif on():
		_post(1, "badge", [number])


## 선장이 시작한다. what: trip | race | game | duel
func begin(what: String, chosen: Dictionary = {}) -> void:
	if not leading():
		return
	mode = what
	options = chosen
	_post(0, "start", [what, chosen])
	if what == "trip":
		var hero: String = _session.captain_id()
		crew[0] = hero                              # 함께하는 여행은 선장의 여행이라, 그 여행의 집배원 그대로 간다
		for who: int in crew.keys():
			if who != 0:
				crew[who] = _free_hero(crew[who], who)
		_tell_crew()
		_share()
		_send_trip(0)
	else:
		_drop_shared()
		started.emit(what, chosen)


## 모두 방으로 돌아온다.
func back_to_room() -> void:
	if leading():
		mode = ""
		_drop_shared()
		_post(0, "stop")
		stopped.emit()


func _share() -> void:
	shared = Shared.new().setup(_session, seat)
	_session.shared = shared
	_session.own_hero = str(crew.get(seat, ""))
	shared.send.connect(func(kind: String, items: Array) -> void: _post(0 if leading() else 1, kind, items))
	shared.refused.connect(func(message: String) -> void: told.emit(message, "error"))
	shared.settled.connect(_take_prize)
	shared.friend_did.connect(func(who: int, command: Dictionary) -> void:
		var words := news(who, command)
		if not words.is_empty():
			told.emit(words, "info")
	)


## 친구의 행성에서 놀이를 이겨 받은 연료는 내 게임에 꾸러미로 남겨 두었다가, 내 여행으로 돌아가면 싣는다
func _take_prize(command: Dictionary, before: Dictionary) -> void:
	if command.get("type") != "HOME_PLAY":
		return
	var play := Stand.of(before, int(command["id"]))
	if Stand.ready(play) and Stand.beats(play, int(command["mark"])) and int(play["fuel"]) > 0:
		Records.add_parcel(int(play["fuel"]))
		told.emit(Say.t("상자에 있던 연료 %d 받았어요. 내 여행으로 돌아가면 배에 실려요.") % int(play["fuel"]), "gift")


func _send_trip(to: int) -> void:
	_post(to, "state", Wire.pack_state(_session.state()))


## 친구가 한 일 가운데 알릴 만한 것
func news(who: int, command: Dictionary) -> String:
	var name_ := _subject(who)
	match str(command.get("type", "")):
		"COLLECT": return Say.t("%s 숨은 물건을 찾았어요!") % name_
		"DIG": return Say.t("%s 보물을 파냈어요!") % name_
		"DELIVER": return Say.t("%s 편지를 전했어요!") % name_
		"PLAY": return Say.t("%s 놀이를 하고 연료를 모았어요.") % name_ if int(command.get("stars", 0)) > 0 else ""
		"SPIN": return Say.t("%s 행성 돌림판을 돌렸어요.") % name_
		"YARD": return Say.t("%s 마당 놀이에서 별을 땄어요.") % name_ if int(command.get("stars", 0)) > 0 else ""
		"HOME_PLAY":
			var play := Stand.of(_session.state(), int(command.get("id", -1)))
			if play.is_empty():
				return ""
			return (Say.t("%s 놀이 푯말에서 이겼어요!") if Stand.beats(play, int(command["mark"])) else Say.t("%s 놀이 푯말의 놀이를 해 봤어요.")) % name_
		"GIFT": return Say.t("%s 이웃의 부탁을 들어줬어요.") % name_
		"HEAR": return Say.t("%s 이웃의 말을 번역기 없이 알아들었어요!") % name_ if int(command.get("step", 0)) == Hearing.COUNT - 1 else ""
		"BUILD": return Say.t("%s 기지에 시설을 지었어요.") % name_
	return ""


func _seen(who: int, place: String, pose_: Dictionary) -> void:
	where[who] = [place, int(pose_["doing"]) & 15]
	posed.emit(who, place, pose_)


## 같은 행성을 함께 걷는 중인가(함께 여행하기, 깃발 대결)
func walking() -> bool:
	return mode in ["trip", "duel"]


## 이 별에서 지금 함께 놀 수 있는 친구들의 자리
func friends_at(place: String) -> Array:
	if mode != "trip":
		return []
	return others().filter(func(who: int) -> bool: return where.has(who) and where[who][0] == place and where[who][1] not in [Crew.PLAY, Crew.GAZE, Crew.AWAY, Crew.MAP, Crew.ROOM, Crew.ROOM_SIT])


## 지금 놀이하고 있는 친구들
func playing() -> Array:
	return others().filter(func(who: int) -> bool: return where.has(who) and where[who][1] == Crew.PLAY)


func pal_with(who: int, their_side: int) -> RefCounted:
	return Pal.new().setup(self, who, their_side)


func pose(place: String, packed: PackedByteArray) -> void:
	if others().size() > 0:
		_post(0 if leading() else 1, "pose", [seat, place, packed])


func card(number: int) -> void:
	_post(0 if leading() else 1, "card", [seat, number])
	carded.emit(seat, number)


## 내가 추는 춤과 짓는 표정을 알린다. 번호만 오간다.
func move(dance: int, face: int) -> void:
	if others().size() > 0:
		_post(0 if leading() else 1, "move", [seat, dance, face])


func lift() -> void:
	if leading():
		_post(0, "lift")


func call_friend(who: int, game: Dictionary) -> void:
	_to(who, "call", [seat, who, game])


func reply(who: int, yes: bool) -> void:
	_to(who, "reply", [seat, who, yes])


## 놀이에서 한 일을 알린다. who: 함께 노는 자리(-1 이면 모두)
func play(who: int, round_: int, what: Dictionary) -> void:
	_to(who, "play", [seat, who, round_, what])


func _to(who: int, kind: String, items: Array) -> void:
	if not leading():
		_post(1, kind, items)
	elif who < 0:
		_post(0, kind, items)
	elif _peer_at(who) > 0:
		_post(_peer_at(who), kind, items)
