extends RefCounted
## 게임 세션. 카탈로그·규칙·모듈·라우터·저장소를 한데 묶는 조립 지점이다.
## 화면(UI)은 이 객체의 dispatch() 로만 명령을 보내고 state_changed 로 상태를 읽는다.

signal state_changed(state: Dictionary)
signal notice(message: String, kind: String)
signal command_done(type: String, ok: bool)

const Say := preload("res://src/core/say.gd")
const Schema := preload("res://src/contracts/schema.gd")
const Balance := preload("res://src/core/balance.gd")
const GameState := preload("res://src/core/game_state.gd")
const CommandRouter := preload("res://src/core/command_router.gd")
const SaveStore := preload("res://src/core/save_store.gd")
const Catalog := preload("res://src/catalog/catalog.gd")
const Ephemeris := preload("res://src/catalog/ephemeris.gd")
const Navigation := preload("res://src/navigation/navigation.gd")
const Colony := preload("res://src/colony/colony.gd")
const Advisor := preload("res://src/autonomy/advisor.gd")
const Governor := preload("res://src/autonomy/governor.gd")
const Missions := preload("res://src/autonomy/missions.gd")
const Worlds := preload("res://src/content/worlds.gd")
const Letters := preload("res://src/letters/letters.gd")
const Bond := preload("res://src/bond/outing.gd")

const AUTOSAVE_COMMANDS: Array = ["LAND", "TAKEOFF", "TRAVEL", "CHOOSE_WAY", "DELIVER", "PLAY", "SLINGSHOT", "TRIP", "WRITE_CAPSULE", "DIG", "SPIN", "STAMP"]

var catalog: RefCounted
var balance: RefCounted
var ephemeris: RefCounted
var worlds: RefCounted
var letters: RefCounted
var bond: RefCounted
var navigation: RefCounted
var colony: RefCounted
var advisor: RefCounted
var governor: RefCounted
var missions: RefCounted
var game: RefCounted
var router: RefCounted
var save_store: RefCounted
var autosave_enabled := true
var active := false


func _init(save_path: String = SaveStore.DEFAULT_PATH) -> void:
	catalog = Catalog.load_default()
	balance = Balance.load_default()
	ephemeris = Ephemeris.new(catalog)
	worlds = Worlds.load_default()
	letters = Letters.load_default()
	bond = Bond.new(balance, worlds, letters, catalog)
	navigation = Navigation.new(catalog, balance, letters, worlds)
	colony = Colony.new(balance, catalog, worlds)
	advisor = Advisor.new(balance, colony)
	governor = Governor.new(balance, colony, advisor)
	missions = Missions.new(balance, worlds, catalog, navigation)
	game = GameState.new(360, balance.start())
	router = CommandRouter.new(game, navigation, colony, governor, bond, letters)
	router.state_changed.connect(_on_state_changed)
	save_store = SaveStore.new(save_path)


func new_game(world_seed: int) -> void:
	active = true
	router.new_game(world_seed, balance.start())


## 화면에서 새 게임을 시작한다: 집배원을 고르고 지구 우체국 앞마당에 선다.
func begin(world_seed: int, hero_id: String) -> void:
	new_game(world_seed)
	router.dispatch({"type": "CHOOSE_HERO", "hero_id": hero_id})
	router.dispatch({"type": "LAND", "body_id": Schema.EARTH})


## 주인공의 이름과 글. 아직 고르지 않았으면 빈 사전.
func hero() -> Dictionary:
	return worlds.hero(str(router.peek()["hero"]))


func hero_id() -> String:
	return str(router.peek()["hero"])


## 읽기 전용 현재 상태(복사하지 않는다).
func state() -> Dictionary:
	return router.peek()


func dispatch(command: Dictionary) -> Dictionary:
	var result: Dictionary = router.dispatch(command)
	if result["ok"]:
		if command.get("type") in AUTOSAVE_COMMANDS and autosave_enabled:
			var saved: Dictionary = save_store.save(router.peek())
			if not saved["ok"]:
				notice.emit(Say.t("저절로 저장하지 못했어요. %s") % saved["message"], "error")
		if not str(result["message"]).is_empty():
			notice.emit(result["message"], "good")
	else:
		notice.emit(result["message"], "error")
	command_done.emit(str(command.get("type", "")), result["ok"])
	return result


func advance(delta: float) -> int:
	if not active:
		return 0
	return router.advance(delta)


func save_game() -> Dictionary:
	var saved: Dictionary = save_store.save(router.peek())
	notice.emit(saved["message"], "good" if saved["ok"] else "error")
	return saved


func load_game() -> Dictionary:
	return _restore(save_store.load_state())


func load_backup() -> Dictionary:
	return _restore(save_store.load_backup())


## 게임 속 현재 시각(율리우스일). 화면 보간을 위해 tick 사이 진행분을 포함한다.
func current_jd() -> float:
	var current: Dictionary = router.peek()
	return jd_at(float(current["tick"]) + router.tick_fraction())


func jd_at(tick: float) -> float:
	return balance.epoch_jd() + tick * balance.hours_per_tick() / 24.0


func date_text() -> String:
	return Ephemeris.format_date(jd_at(float(router.peek()["tick"])))


func unlocked() -> Array:
	return balance.unlocked(int(router.peek()["research"]))


func _restore(loaded: Dictionary) -> Dictionary:
	if loaded["ok"]:
		if loaded.get("migrated", false):
			letters.backfill(loaded["state"], balance)
		if router.restore(loaded["state"]):
			active = true
			notice.emit(Say.t("이어서 시작해요."), "good")
		else:
			loaded["ok"] = false
			loaded["code"] = "CORRUPT"
			loaded["message"] = Say.t("저장 파일의 내용이 올바르지 않아요.")
	return loaded


func _on_state_changed(current: Dictionary) -> void:
	state_changed.emit(current)
