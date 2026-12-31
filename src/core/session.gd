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
const Bond := preload("res://src/bond/light_post.gd")
const Home := preload("res://src/home/home.gd")
const MakerDesk := preload("res://src/bond/maker_desk.gd")
const Own := preload("res://src/content/own_world.gd")
const Postcard := preload("res://src/home/postcard.gd")

## 이것들 말고는 할 때마다 저절로 저장한다. 저장할 것을 하나씩 적어 두었더니 첫인사와 봉투의 그림이 빠져 있었다.
const CALLER_COMMANDS: Array = ["HOME_PLAY", "SET_POSE", "SET_SPEED", "SET_PAUSED"]
const PASSING_COMMANDS: Array = ["CHOOSE_HERO", "SET_SPEED", "SET_PAUSED", "SET_POSE", "SET_TARGET"]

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
var home: RefCounted
var maker: RefCounted             ## 숨은 행성의 규칙
var game: RefCounted
var router: RefCounted
var save_store: RefCounted
var autosave_enabled := true
var shared: RefCounted            ## 여럿이 함께 여행하는 동안의 약속(src/link/shared_trip.gd). 혼자면 null
var card: Dictionary = {}         ## 그림 엽서를 보고 놀러 온 친구의 행성(postcard.gd 가 편 것). 비어 있으면 내 여행이다
var own_hero := ""                ## 함께 여행할 때 이 컴퓨터의 집배원
var active := false
var just_for_fun := false         ## 대결처럼 저장하지 않는 여행. 하던 여행의 저장을 덮어쓰지 않는다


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
	home = Home.new(balance, bond)
	maker = MakerDesk.new(balance, catalog, navigation)
	game = GameState.new(360, balance.start())
	router = CommandRouter.new(game, navigation, colony, governor, bond, letters, home, maker)
	router.state_changed.connect(_on_state_changed)
	save_store = SaveStore.new(save_path, worlds.hero_ids(), catalog)


func new_game(world_seed: int) -> void:
	active = true
	router.new_game(world_seed, balance.start())


## 화면에서 새 게임을 시작한다: 집배원을 고르고 지구 우체국 앞마당에 선다.
func begin(world_seed: int, hero_id: String) -> void:
	new_game(world_seed)
	_arrive(router, hero_id)


static func _arrive(trip: RefCounted, hero_id: String) -> Dictionary:
	var picked: Dictionary = trip.dispatch({"type": "CHOOSE_HERO", "hero_id": hero_id})
	if not picked["ok"]:
		return picked
	return trip.dispatch({"type": "LAND", "body_id": Schema.EARTH})


## 출발을 확인했을 때만 부른다. 첫 저장과 교체가 끝나기 전에는 하던 여행과 화면에 손대지 않는다.
func begin_saved(world_seed: int, hero_id: String, shown: Dictionary = {}) -> Dictionary:
	var first := GameState.new(world_seed, balance.start())
	var fresh := CommandRouter.new(first, navigation, colony, governor, bond, letters, home, maker)
	var arrived := _arrive(fresh, hero_id)
	if not arrived["ok"]:
		return arrived
	var done: Dictionary = save_store.put_away(shown, first.peek())
	if done["ok"]:
		active = true
		router.restore(first.peek())
	return done


## 주인공의 이름과 글. 아직 고르지 않았으면 빈 사전.
func hero() -> Dictionary:
	return worlds.hero(hero_id())


## 저장된 여행을 한 줄로 부르는 말: 하루 · 달 · 편지 3통
func trip_name(saved: Dictionary) -> String:
	var ship: Dictionary = saved["ship"]
	var place: String = ship["destination_id"] if ship["destination_id"] != null else ship["body_id"]
	return " · ".join([worlds.hero(saved["hero"]).get("name", ""), Own.name_of(saved["home"]) if place == Own.PLANET else catalog.short_name(place), Say.t("편지 %d통") % int(saved["mail"])])


## 이 컴퓨터 앞에 앉은 사람의 집배원
func hero_id() -> String:
	return own_hero if not own_hero.is_empty() else captain_id()


## 이 여행을 시작한 집배원. 지구의 이웃이 누구인지는 이 집배원에 따라 달라진다.
func captain_id() -> String:
	return str(router.peek()["hero"])


## 남의 여행에 손님으로 와 있는가
func visiting() -> bool:
	return calling() or (shared != null and not shared.leading())


## 그림 엽서를 보고 친구의 행성에 와 있는가. 친구의 컴퓨터와는 이어져 있지 않다
func calling() -> bool:
	return not card.is_empty()


## 엽서의 행성에 내린다. 구경하는 동안의 일은 저장하지 않는다. hero 놀러 가는 집배원
func call_on(made: Dictionary, hero: String) -> void:
	card = made
	just_for_fun = true
	own_hero = hero
	active = true
	router.restore(Postcard.visit(made, balance))


func end_call() -> void:
	if calling():
		card = {}
		just_for_fun = false
		own_hero = ""


## 엽서의 행성에서는 푯말의 놀이만 한다. 꾸미기나 떠나기는 하지 않는다
func _as_caller(command: Dictionary) -> Dictionary:
	if command.get("type") in CALLER_COMMANDS:
		return router.dispatch(command)
	return Schema.result(false, "CAPTAIN_ONLY", Say.t("친구가 꾸민 행성이에요. 마음껏 구경해요."), router.peek())


## 읽기 전용 현재 상태(복사하지 않는다).
func state() -> Dictionary:
	return router.peek()


## 놀이를 이렇게 마치면 받을 것 {points, fuel, box, message}. 여행은 그대로 둔다. 받지 못하는 때면 빈 것
func foresee(command: Dictionary) -> Dictionary:
	var before: Dictionary = router.peek()
	var result: Dictionary = bond.apply(router.snapshot(), command.duplicate(true))
	if not result["ok"]:
		return {}
	var after: Dictionary = result["state"]
	var place: String = command["place_id"]
	return {"points": int(Schema.bond_of(after, place)["points"]) - int(Schema.bond_of(before, place)["points"]),
			"fuel": int(after["ship"]["fuel"]) - int(before["ship"]["fuel"]),
			"box": balance.boxes(after).size() > balance.boxes(before).size(), "message": result["message"]}


func dispatch(command: Dictionary) -> Dictionary:
	var result: Dictionary
	if calling():
		result = _as_caller(command)
	elif shared == null or (command.get("type") in Schema.OWN_COMMANDS and not visiting()):
		result = router.dispatch(command)
	else:
		result = shared.ask(command) if visiting() else shared.lead(command)
	if result["ok"]:
		if command.get("type") not in PASSING_COMMANDS and autosave_enabled and not visiting() and not just_for_fun:
			var saved: Dictionary = save_store.save(router.peek())
			if not saved["ok"]:
				notice.emit(Say.t("저절로 저장하지 못했어요. %s") % saved["message"], "error")
		if not str(result["message"]).is_empty():
			notice.emit(result["message"], "good")
	else:
		notice.emit(result["message"], "error")
	command_done.emit(str(command.get("type", "")), result["ok"])
	return result


## 손님이 한 일도 선장의 컴퓨터에 저절로 저장한다.
func keep(command: Dictionary) -> void:
	if command.get("type") not in PASSING_COMMANDS and autosave_enabled:
		save_store.save(router.peek())


## 친구의 여행을 받아 손님으로 들어간다.
func visit() -> void:
	active = true


func advance(delta: float) -> int:
	if not active:
		return 0
	if visiting():
		router.drift(delta)
		return 0
	var passed: int = router.advance(delta)
	if shared != null:
		shared.ticked()
	return passed


func save_game() -> Dictionary:
	if not active:
		# 첫 화면이나 둘이 하는 놀이에서는 하던 여행이 손안에 없다. 빈 여행으로 저장을 덮어쓰지 않는다
		return {"ok": false, "code": "NOT_PLAYING", "message": Say.t("지금은 저장할 여행이 없어요.")}
	if visiting():
		return {"ok": false, "code": "VISITING", "message": Say.t("함께하는 여행은 방을 연 선장의 기기에 저장돼요.")}
	if just_for_fun:
		return {"ok": false, "code": "JUST_FOR_FUN", "message": Say.t("대결은 저장하지 않아요. 하던 여행은 그대로 있어요.")}
	var saved: Dictionary = save_store.save(router.peek())
	notice.emit(saved["message"], "good" if saved["ok"] else "error")
	return saved


func load_game(shown: Variant = null) -> Dictionary:
	return _restore(save_store.load_state(shown))


func load_backup(shown: Variant = null) -> Dictionary:
	return _restore(save_store.load_backup(shown))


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
	Own.show(current, balance.hours_per_tick())
	state_changed.emit(current)
