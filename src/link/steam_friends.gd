extends Node
## 스팀 친구를 부르는 길. 방을 여는 일, 초대장, 친구를 따라 들어가는 일만 맡고, 이어진 다음에는 와이파이와 똑같이 link.gd 가 이끈다.
## 스팀이 주는 이름과 사진은 쓰지 않는다. 화면에는 집배원만 나온다.
##
## GodotSteam 플러그인(MIT)이 있을 때만 깨어난다. 없으면 아무 일도 하지 않고, 스팀 자리도 화면에 나오지 않는다.
## 이름을 문자열로 불러 쓰므로 플러그인 없이도 게임이 열린다.

signal arrived                                   ## 친구의 방에 들어가려고 두드리기 시작했다
signal opened                                    ## 내 방이 열렸다
signal asked(number: int)                        ## 따라 들어갈 방이 생겼다. 하던 여행을 저장하고 join 을 부른다
signal failed(message: String)

const Say := preload("res://src/core/say.gd")
const Wire := preload("res://src/link/wire.gd")
const APP := 0                                   ## 스팀에 게임을 올리면 받는 번호. 0 이면 아직 없다
const TRY := "DEAR_UNIVERSE_STEAM_APP"           ## 번호를 받기 전에 시험해 볼 때 쓰는 환경 변수
const FRIENDS_ONLY := 1                          ## LOBBY_TYPE_FRIENDS_ONLY
const GOOD := 1                                  ## 방 만들기(RESULT_OK)와 방 들어가기(CHAT_ROOM_ENTER_RESPONSE_SUCCESS)의 "됐어요"
const PEER := "SteamMultiplayerPeer"
const JOIN := "+connect_lobby"                   ## 친구를 따라 게임을 켜면 스팀이 붙여 주는 말
const WAIT := 20.0

var lobby := 0                                   ## 지금 들어와 있는 스팀 방
var _api: Object
var _link: Node
var _hero := "haru"
var _make: Callable                              ## () → 스팀 길. 검사에서는 다른 길로 바꿔 끼운다
var _wish := ""                                  ## open | join | 빈 글자
var _waited := 0.0


## api 를 주지 않으면 플러그인을 찾아 쓴다. 쓸 수 있게 되면 true.
func setup(link: Node, api: Object = null, make: Callable = Callable()) -> bool:
	_link = link
	_make = make if make.is_valid() else func() -> MultiplayerPeer: return ClassDB.instantiate(PEER)
	if api == null:
		api = _wake()
	if api == null:
		return false
	_api = api
	_api.connect("lobby_created", _on_created)
	_api.connect("lobby_joined", _on_joined)
	_api.connect("join_requested", _on_asked)
	return true


func awake() -> bool:
	return _api != null


static func app() -> int:
	return APP if APP > 0 else int(OS.get_environment(TRY))


## 스팀이 켜져 있고 게임 번호가 있을 때만 플러그인을 깨운다.
func _wake() -> Object:
	if app() <= 0 or not Engine.has_singleton("Steam") or not ClassDB.class_exists(PEER):
		return null
	var api := Engine.get_singleton("Steam")
	var got: Variant = api.call("steamInitEx", app(), true)
	if not got is Dictionary or int(got.get("status", -1)) != 0:
		return null
	api.call("initRelayNetworkAccess")
	return api


## 켤 때 받은 말에서 따라갈 방의 번호를 찾는다. 없으면 0
static func lobby_in(words: PackedStringArray) -> int:
	var at := words.find(JOIN)
	return int(words[at + 1]) if at >= 0 and at + 1 < words.size() and words[at + 1].is_valid_int() and int(words[at + 1]) > 0 else 0


# ───────────────────────── 열고 부르고 들어가기 ─────────────────────────

func open(hero: String) -> void:
	if not awake() or not _wish.is_empty():
		return
	leave()
	_hero = hero
	_begin("open")
	_api.call("createLobby", FRIENDS_ONLY, Wire.CROWD)


## 스팀 친구 목록을 띄워 초대장을 보낸다.
func invite() -> void:
	if awake() and lobby > 0:
		_api.call("activateGameOverlayInviteDialog", lobby)


func join(number: int, hero: String) -> void:
	if not awake() or number <= 0 or number == lobby:
		return
	_link.leave()
	leave()
	_hero = hero
	_begin("join")
	_api.call("joinLobby", number)


func leave() -> void:
	_wish = ""
	if lobby > 0:
		_api.call("leaveLobby", lobby)
	lobby = 0


func _begin(wish: String) -> void:
	_wish = wish
	_waited = 0.0


func _fail(message: String) -> void:
	leave()
	failed.emit(message)


# ───────────────────────── 스팀의 대답 ─────────────────────────

func _on_created(result: int, number: int) -> void:
	if _wish != "open":
		return
	var peer: MultiplayerPeer = _make.call() if result == GOOD and number > 0 else null
	if peer == null or peer.call("create_host", 0) != OK:
		_fail(Say.t("스팀에서 방을 열지 못했어요. 스팀이 켜져 있고 인터넷에 이어져 있는지 살펴보세요."))
		return
	_wish = ""
	_link.host_on(peer, _hero)
	_link.kind = "steam"
	lobby = number
	opened.emit()


func _on_joined(number: int, _permissions: int, _locked: bool, response: int) -> void:
	if _wish != "join":
		return                   # 내가 연 방에 내가 들어온 소식
	lobby = number if response == GOOD else 0
	var peer: MultiplayerPeer = _make.call() if response == GOOD else null
	if peer == null or peer.call("create_client", _api.call("getLobbyOwner", number), 0) != OK:
		_fail(Say.t("친구의 방에 들어가지 못했어요. 방이 닫혔거나 자리가 다 찼을 수 있어요."))
		return
	_wish = ""
	_link.join_on(peer, _hero)
	_link.kind = "steam"
	arrived.emit()


## 스팀 친구 목록에서 '게임 참가'를 누르거나 초대를 받아들였다.
func _on_asked(number: int, _friend: int) -> void:
	asked.emit(number)


func _process(delta: float) -> void:
	if not awake():
		return
	if not _wish.is_empty():
		_waited += delta
		if _waited > WAIT:
			_fail(Say.t("스팀에서 대답이 없어요. 조금 뒤에 다시 해 보세요."))
	elif lobby > 0 and not _link.on() and not _link.knocking():
		leave()                  # 방을 닫았으면 스팀 방에서도 나온다


func _exit_tree() -> void:
	if awake():
		leave()
