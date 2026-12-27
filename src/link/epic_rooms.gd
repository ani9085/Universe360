extends Node
## 인터넷으로 만나는 길. 에픽 온라인 서비스에 방 번호를 걸어 두고, 번호를 적은 친구를 선장에게 이어 준다.
## 이어진 다음에는 와이파이와 똑같이 link.gd 가 이끈다. 놀이 기록은 두 기기 사이로만 오가고 어디에도 쌓이지 않는다.
##
## 놀이하는 사람은 에픽에 가입하지 않는다. 기기마다 받는 이름 없는 표(Device ID)로 들어간다. 기기 이름도 보내지 않는다.
## 방을 열거나 번호를 적기 전, 순위표를 펼치기 전에는 에픽에 아무것도 보내지 않는다.
## 플러그인(tools/epic/fetch.sh)과 열쇠(epic_keys.txt)가 있을 때만 깨어난다. 없으면 '인터넷으로' 자리가 화면에 나오지 않는다.

signal opened                                    ## 내 방이 열렸다
signal arrived                                   ## 방을 찾아서 선장에게 두드리기 시작했다
signal failed(message: String)
signal _signed(code: int)

const Say := preload("res://src/core/say.gd")
const Wire := preload("res://src/link/wire.gd")
const PEER := "EOSGMultiplayerPeer"
const KEYS := "res://epic_keys.txt"
const NAMES: Array = ["product_id", "sandbox_id", "deployment_id", "client_id", "client_secret"]
const DIGITS := 8                                ## 방 번호의 자릿수. 한글 자판에서도 칠 수 있고 전화로 불러 주기 쉽게 숫자만 쓴다
const ROOM := "DU"                               ## 에픽에 거는 방 이름의 머리
const SOCKET := "DearUniverse"
const CAPTAIN := "CAPTAIN"                       ## 방에 붙이는 이름표. 선장이 잠깐 자리를 비워 방 주인이 바뀌어도 선장을 찾는다
const WAIT := 25.0
const MEND := 4.0                                ## 방 번호를 잃었을 때 다시 걸어 보는 사이(초)
const TRIES := 5                                 ## 이미 쓰는 번호가 나왔을 때 다시 뽑는 횟수
const RELAY := 2                                 ## 늘 에픽의 중계소를 거친다. 친구끼리 인터넷 주소를 알 수 없다
const NO_OVERLAY := 6                            ## 에픽 겉창을 쓰지 않는다
const DEVICE := 10                               ## Device ID 로 들어가기
const INVITE_ONLY := 2                           ## 목록에 나오지 않는 방. 번호를 아는 사람만 들어온다
const AT_STRING := 3
const LOGGED_IN := 2
const ONLINE := 2
const ALL_KINDS := 0x7fffffff
const WARNINGS := 300
const SUSPENDED := 2
const FOREGROUND := 3

# 에픽의 대답
const GOOD := 0
const NO_CONNECTION := 1
const NO_USER := 3
const ALREADY := 15
const NOT_FOUND := 18
const DUPLICATE := 24
const TIMED_OUT := 27
const BAD_STATE := 38
const TAKEN := 9002
const FULL := 9004
const NOT_ALLOWED := 9005
const GONE := 9006

var signature := "Dear Universe"                 ## 에픽에 적어 두는 이름. 순위표에 기록을 올린 뒤에는 나라와 이름표 번호(epic_ranks.gd)
var number := ""                                 ## 지금 들어와 있는 방 번호(숫자만)
var last_code := GOOD                            ## 마지막으로 받은 나쁜 대답(점검용)
var _api: Object
var _keys: Dictionary = {}
var _link: Node
var _make: Callable                              ## () → 에픽 길. 검사에서는 다른 길로 바꿔 끼운다
var _me := ""                                    ## 에픽이 준 이름 없는 번호. 들어가 있지 않으면 빈 글자
var _signing := false
var _wish := ""                                  ## open | join | 빈 글자
var _waited := 0.0
var _turn := 0                                   ## 그만두거나 새로 시작할 때마다 오른다. 늦게 온 대답을 가려낸다
var _mine := false                               ## 내가 연 방인가
var _lost := false                               ## 방 번호가 에픽에서 사라졌다
var _mending := false
var _again := 0.0


## 이름으로 값을 꺼내 가는 부탁 쪽지. 플러그인의 옵션 클래스 대신 쓴다(플러그인이 없어도 게임이 열리도록).
class Ask:
	extends RefCounted
	var _given: Dictionary

	func _init(given: Dictionary) -> void:
		_given = given

	func _get(key: StringName) -> Variant:
		return _given.get(String(key))


## api 를 주지 않으면 플러그인과 열쇠를 찾아 쓴다. 쓸 수 있게 되면 true.
func setup(link: Node, api: Object = null, make: Callable = Callable(), keys: Dictionary = {}) -> bool:
	_link = link
	_make = make if make.is_valid() else func() -> MultiplayerPeer: return ClassDB.instantiate(PEER)
	_keys = keys
	if api == null:
		_keys = keys_in(FileAccess.get_file_as_string(KEYS)) if FileAccess.file_exists(KEYS) else {}
		if _keys.is_empty() or not Engine.has_singleton("IEOS") or not ClassDB.class_exists(PEER):
			return false
		api = Engine.get_singleton("IEOS")
	_api = api
	_api.connect("connect_interface_auth_expiration", func(_data: Dictionary) -> void: _log_in())      # 표는 한 시간쯤 간다
	_api.connect("connect_interface_login_status_changed", _on_status)
	_api.connect("lobby_interface_lobby_member_status_received", _on_member)
	_link.nudge = _tick
	return true


func awake() -> bool:
	return _api != null


## 방을 열거나 찾는 중
func busy() -> bool:
	return not _wish.is_empty()


## 열쇠 파일에서 다섯 값을 읽는다. 하나라도 비었으면 빈 사전
static func keys_in(words: String) -> Dictionary:
	var out := {}
	for line: String in words.split("\n"):
		if line.strip_edges().begins_with("#") or not line.contains("="):
			continue
		var name_ := line.get_slice("=", 0).strip_edges().to_lower()
		var value := line.substr(line.find("=") + 1).strip_edges().trim_prefix("\"").trim_suffix("\"").strip_edges()
		if name_ in NAMES and not value.is_empty():
			out[name_] = value
	return out if out.size() == NAMES.size() else {}


## 적은 글에서 숫자만 남긴다. 일본어 자판의 넓은 숫자도 받는다.
static func tidy(typed: String) -> String:
	var out := ""
	for letter: String in typed:
		var code := letter.unicode_at(0)
		if code >= 0xFF10 and code <= 0xFF19:
			code -= 0xFF10 - 48
		if code >= 48 and code <= 57:
			out += String.chr(code)
	return out.left(DIGITS)


static func spaced(digits: String) -> String:
	return digits if digits.length() <= 4 else digits.left(4) + " " + digits.substr(4)


static func _draw_number() -> String:
	return str(Crypto.new().generate_random_bytes(8).decode_u32(0) % 90000000 + 10000000)


# ───────────────────────── 열고 들어가고 나가기 ─────────────────────────

func open(hero: String) -> void:
	if not awake() or busy():
		return
	leave()
	var turn := _begin("open")
	var code: int = await _sign_in()
	if turn != _turn:
		return
	if code != GOOD:
		_fail(code)
		return
	var room := ""
	for _try: int in range(TRIES):
		room = _draw_number()
		code = await _hang(room)
		if turn != _turn:
			if code == GOOD:
				_let_go(room, true)
			return
		if code != TAKEN:
			break
	if code != GOOD:
		_fail(code)
		return
	number = room
	_mine = true
	var peer: MultiplayerPeer = _make.call()
	if peer == null or peer.call("create_server", SOCKET) != OK:
		_fail(BAD_STATE)
		return
	_wish = ""
	_link.host_on(peer, hero)
	_link.kind = "net"
	opened.emit()


func join(room: String, hero: String) -> void:
	if not awake() or busy() or room.length() != DIGITS:
		return
	_link.leave()
	leave()
	var turn := _begin("join")
	var code: int = await _sign_in()
	if turn != _turn:
		return
	if code == GOOD:
		code = await _enter(room)
		if turn != _turn:
			if code == GOOD:
				_let_go(room, false)
			return
	if code != GOOD:
		_fail(code)
		return
	number = room
	var captain := _captain_of(room)
	if captain == _me:
		_fail(BAD_STATE, Say.t("이 기기에서 연 방이에요. 친구의 기기에서 이 번호를 적어 주세요."))
		return
	var peer: MultiplayerPeer = _make.call() if not captain.is_empty() else null
	if peer == null or peer.call("create_client", SOCKET, captain) != OK:
		_fail(BAD_STATE, Say.t("방을 연 친구가 잠깐 자리를 비웠어요. 친구가 게임 화면으로 돌아오면 다시 들어가 보세요."))
		return
	_wish = ""
	_link.join_on(peer, hero)
	_link.kind = "net"
	arrived.emit()


func leave() -> void:
	_turn += 1
	_wish = ""
	_lost = false
	if not number.is_empty():
		_let_go(number, _mine)
	number = ""
	_mine = false


func _begin(wish: String) -> int:
	_wish = wish
	_waited = 0.0
	return _turn


func _fail(code: int, message: String = "") -> void:
	last_code = code
	leave()
	failed.emit(message if not message.is_empty() else _why(code))


static func _why(code: int) -> String:
	match code:
		NO_CONNECTION, TIMED_OUT:
			return Say.t("인터넷에 이어지지 못했어요. 이 기기가 인터넷에 이어져 있는지 살펴보세요.")
		NOT_FOUND, NOT_ALLOWED, GONE:
			return Say.t("그 번호로 열린 방이 없어요. 번호를 다시 보고, 친구가 게임을 켜 두었는지 물어보세요.")
		FULL:
			return Say.t("방이 꽉 찼어요. 한 방에는 네 사람까지 모일 수 있어요.")
	return Say.t("인터넷 방에 이어지지 못했어요. 조금 뒤에 다시 해 보세요.")


# ───────────────────────── 에픽에 하는 부탁 ─────────────────────────

## 순위표도 같은 표로 들어간다. called 를 주면 에픽에 적힌 이름을 그것으로 바꾼다.
func come_in(called: String = "") -> int:
	if called.is_empty() or called == signature:
		return await _sign_in()
	signature = called
	return await _sign_in() if _me.is_empty() else await _log_in()


func me() -> String:
	return _me


func ask(what: String, given: Dictionary) -> Dictionary:
	return await _ask(what, given)


## 기다리지 않아도 바로 대답하는 부탁
func tell(what: String, given: Dictionary) -> Variant:
	return _api.call(what, Ask.new(given))


func code_of(got: Dictionary) -> int:
	return _code(got)


func _ask(what: String, given: Dictionary) -> Dictionary:
	var request: Object = _api.call(what, Ask.new(given))
	return await Signal(request, "completed")


func _code(got: Dictionary) -> int:
	return int(got.get("result_code", BAD_STATE))


## 에픽을 깨운다. 방을 열거나 찾을 때 처음 한 번만 한다.
func _start() -> bool:
	if _api.call("platform_interface_is_created"):
		return true
	var ready_: int = _api.call("platform_interface_initialize", Ask.new({
		"product_name": "Dear Universe", "product_version": str(ProjectSettings.get_setting("application/config/version")),
		"android_internal_directory": "", "android_external_directory": "",
	}))
	if ready_ not in [GOOD, ALREADY]:
		return false
	if OS.is_debug_build() and _api.has_signal("logging_interface_log_message"):         # 시험용 앱에서만 에픽의 기록을 함께 적는다
		_api.call("logging_interface_set_log_level", ALL_KINDS, WARNINGS)
		_api.connect("logging_interface_log_message", func(note: Dictionary) -> void: print("에픽: ", note.get("category", ""), " ", note.get("message", "")))
	var given := _keys.duplicate()
	given.merge({
		"encryption_key": "", "cache_directory": ProjectSettings.globalize_path("user://epic"), "flags": NO_OVERLAY, "is_server": false,
		"override_country_code": "", "override_locale_code": "", "tick_budget_in_milliseconds": 0, "task_network_timeout_seconds": null, "rtc_options": null,
	})
	if not _api.call("platform_interface_create", Ask.new(given)):
		return false
	_api.call("platform_interface_set_network_status", ONLINE)      # 플러그인 안내서: 컴퓨터는 "이어짐"으로 시작한다. 휴대폰도 같게 맞춘다
	_api.call("p2p_interface_set_relay_control", Ask.new({"relay_control": RELAY}))
	return true


## 이름 없는 표로 들어간다. 여러 곳에서 불러도 한 번만 들어간다.
func _sign_in() -> int:
	if not _me.is_empty():
		return GOOD
	if _signing:
		return await _signed
	_signing = true
	var code := BAD_STATE
	if _start():
		code = _code(await _ask("connect_interface_create_device_id", {"device_model": "Dear Universe"}))
		if code in [GOOD, DUPLICATE]:
			code = await _log_in()
	_signing = false
	_signed.emit(code)
	return code


func _log_in() -> int:
	var got := await _ask("connect_interface_login", {
		"credentials": Ask.new({"token": null, "type": DEVICE}),
		"user_login_info": Ask.new({"display_name": signature, "nsa_id_token": ""}),
	})
	if _code(got) == NO_USER and got.get("continuance_token") != null:         # 처음 온 기기
		got = await _ask("connect_interface_create_user", {"continuance_token": got["continuance_token"]})
	if _code(got) == GOOD:
		_me = str(got.get("local_user_id", ""))
	return _code(got)


## 방 번호를 건다.
func _hang(room: String) -> int:
	var code := _code(await _ask("lobby_interface_create_lobby", {
		"local_user_id": _me, "lobby_id": ROOM + room, "max_lobby_members": Wire.CROWD, "permission_level": INVITE_ONLY, "enable_join_by_id": true,
		"bucket_id": SOCKET, "allow_invites": false, "presence_enabled": false, "disable_host_migration": false, "rejoin_after_kick_requires_invite": false,
		"enable_rtc_room": false, "local_rtc_options": {}, "rtc_room_join_action_type": 0, "crossplay_opt_out": false, "allowed_platform_ids": PackedInt64Array(),
	}))
	if code == GOOD:
		await _label(room)
	return code


## 방에 선장의 번호를 적은 이름표를 붙인다. 붙이지 못해도 방 주인을 보고 찾을 수 있다.
func _label(room: String) -> void:
	var got: Dictionary = _api.call("lobby_interface_update_lobby_modification", Ask.new({"local_user_id": _me, "lobby_id": ROOM + room}))
	var note: Variant = got.get("lobby_modification")
	if _code(got) != GOOD or note == null:
		return
	note.call("add_attribute", Ask.new({"key": CAPTAIN, "value": _me, "value_type": AT_STRING, "visibility": 0}))
	last_code = _code(await _ask("lobby_interface_update_lobby", {"lobby_modification": note}))


func _enter(room: String) -> int:
	return _code(await _ask("lobby_interface_join_lobby_by_id", {
		"local_user_id": _me, "lobby_id": ROOM + room, "presence_enabled": false, "local_rtc_options": {}, "crossplay_opt_out": false, "rtc_room_join_action_type": 0,
	}))


## 방을 연 사람의 번호. 이름표가 없고 방 주인도 자리를 비웠으면 빈 글자
func _captain_of(room: String) -> String:
	var got: Dictionary = _api.call("lobby_interface_copy_lobby_details_handle", Ask.new({"local_user_id": _me, "lobby_id": ROOM + room}))
	var about: Variant = got.get("lobby_details")
	if _code(got) != GOOD or about == null:
		return ""
	var label: Dictionary = about.call("copy_attribute_by_key", Ask.new({"attr_key": CAPTAIN}))
	if _code(label) == GOOD and label.get("attribute") is Dictionary:
		return str(label["attribute"]["data"]["value"])
	var owner_ := str(about.call("get_lobby_owner"))
	return "" if owner_ == _me else owner_


## 방에서 나온다. 내가 연 방은 번호까지 거두고, 그사이 주인이 바뀌었으면 조용히 나오기만 한다.
func _let_go(room: String, mine: bool) -> void:
	var which := {"local_user_id": _me, "lobby_id": ROOM + room}
	if mine and _code(await _ask("lobby_interface_destroy_lobby", which)) == GOOD:
		return
	_ask("lobby_interface_leave_lobby", which)


# ───────────────────────── 에픽이 알리는 소식 ─────────────────────────

func _on_status(data: Dictionary) -> void:
	if int(data.get("current_status", 0)) != LOGGED_IN and str(data.get("local_user_id", "")) == _me:
		_me = ""


## 휴대폰에서 다른 앱에 다녀오면 에픽이 방을 거둘 수 있다. 선장이 아직 기다리고 있으면 같은 번호로 다시 건다.
func _on_member(data: Dictionary) -> void:
	if not _mine or str(data.get("lobby_id", "")) != ROOM + number:
		return
	var status := int(data.get("current_status", 0))
	if status == 5 or (status in [1, 2, 3] and str(data.get("target_user_id", "")) == _me):
		_lost = true
		_again = 0.0


func _mend() -> void:
	_mending = true
	var turn := _turn
	var room := number
	var code: int = await _sign_in()
	if code == GOOD and turn == _turn:
		code = await _hang(room)
		if code == TAKEN:                        # 먼저 온 친구가 방을 지키고 있다
			code = await _enter(room)
		if turn != _turn and code == GOOD:
			_let_go(room, true)
	_mending = false
	_again = MEND
	if turn == _turn:
		_lost = code != GOOD


# ───────────────────────── 매 프레임 ─────────────────────────

func _tick() -> void:
	if awake() and _api.call("platform_interface_is_created"):
		_api.call("tick")


func _process(delta: float) -> void:
	if not awake():
		return
	_tick()
	if busy():
		_waited += delta
		if _waited > WAIT:
			_fail(TIMED_OUT, Say.t("인터넷 방에서 대답이 없어요. 조금 뒤에 다시 해 보세요."))
	elif not number.is_empty() and not _link.on() and not _link.knocking():
		leave()                  # 방을 닫았으면 번호도 거둔다
	elif _lost and not _mending:
		_again -= delta
		if _again <= 0.0:
			_mend()


## 휴대폰에서 다른 앱으로 갈 때와 돌아올 때 에픽에 알린다.
func _notification(what: int) -> void:
	if what not in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_RESUMED] or not awake() or not _api.call("platform_interface_is_created"):
		return
	_api.call("platform_interface_set_application_status", SUSPENDED if what == NOTIFICATION_APPLICATION_PAUSED else FOREGROUND)


func _exit_tree() -> void:
	if awake():
		leave()
		_tick()
