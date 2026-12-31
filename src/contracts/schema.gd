extends RefCounted
## 게임 상태 스키마 v3 — 기본값, 정규화, 검증, 이전 저장 옮기기, 명령 결과 형식.
## 상태는 순수 Dictionary/Array/int/bool/String 으로만 구성한다(local_pose 만 float).

const Say := preload("res://src/core/say.gd")
const Stand := preload("res://src/home/stand.gd")
const Goods := preload("res://src/content/goods.gd")
const Papers := preload("res://src/content/papers.gd")
const Inside := preload("res://src/home/rooms.gd")


const VERSION := 3
const SPEEDS: Array = [1, 10, 60]
const CARGO_RESOURCES: Array = ["ore", "metal", "ice", "silicon", "parts"]
const RESOURCES: Array = ["ore", "metal", "ice", "silicon", "parts", "fuel"]
const DEPOSIT_RESOURCES: Array = ["ore", "ice", "silicon"]
const RESOURCE_KO := {
	"ore": "광석", "metal": "금속", "ice": "얼음", "silicon": "실리콘", "parts": "부품", "fuel": "연료",
}
const ORBIT := "ORBIT"
const FLIGHT := "FLIGHT"
const SURFACE := "SURFACE"
const MODES: Array = [ORBIT, FLIGHT, SURFACE]
const EARTH := "sol.earth"
const MOON := "sol.earth.moon"
const MARS := "sol.mars"
const GRID_SIZE := 32
const CELL_M := 16.0
const LOG_LIMIT := 40
const HELLOS: Array = ["wave", "echo", "draw", "dance"]      ## 말이 통하지 않을 때의 첫인사 몸짓
const CAPSULE_LENGTH := 60
const GATES := 16                  ## 저장 파일이 담을 수 있는 짝문의 수(놀이의 한도는 balance.json 의 gates_most)
const SLIPS: Array = ["neighbour", "lost", "light", "home"]      ## 국장님이 여행 중에 한 번만 보내는 쪽지
const MARKS: Array = ["steps", "rabbits", "hands"]      ## 서윤의 봉투 한가운데에 그릴 수 있는 그림: 두 발자국, 토끼 두 마리, 손잡은 두 사람

const NAVIGATION_COMMANDS: Array = ["TRAVEL", "CHOOSE_WAY", "LAND", "TAKEOFF", "GATE", "RESUPPLY", "SET_TARGET", "SET_POSE", "GOAL", "GOAL_TOLD"]
const SURFACE_COLONY_COMMANDS: Array = ["BUILD", "TRANSFER"]
const REMOTE_COLONY_COMMANDS: Array = ["SET_AUTOPILOT"]
# 이웃·편지 명령. 앞의 것은 그곳 표면에 내려 있어야 하고, 뒤의 것은 어디서나 할 수 있다(규칙 모듈이 따로 살핀다).
const SURFACE_BOND_COMMANDS: Array = ["GREET", "GIFT", "COLLECT", "PLAY", "DELIVER", "GAZE", "DANCE", "DIG", "SPIN", "YARD", "LOST_SHOW", "HEAR"]
const BOND_COMMANDS: Array = ["CHOOSE_HERO", "SLINGSHOT", "TRIP", "WRITE_CAPSULE", "OPEN_CAPSULE", "READ_CARD", "STAMP", "TAKE_LETTER", "READ_SLIP", "MARK", "LOST_TAKE", "LOST_SHELVE", "LIGHT_SEND", "LIGHT_READ"]
## 이 컴퓨터에만 남는 일. 함께 여행하는 친구에게 알리지 않는다
const OWN_COMMANDS: Array = ["LIGHT_SEND", "LIGHT_READ", "HOME_SIGN", "HOME_PARCEL"]
const CARDS := 64                      ## 부친 엽서의 번호와 다녀간 친구를 기억하는 수
## 내 별과 내 행성(src/home/home.gd)
const HOME_COMMANDS: Array = ["HOME_MAKE", "HOME_SIGN", "HOME_PUT", "HOME_MOVE", "HOME_TAKE", "HOME_DRAW", "HOME_ERASE", "HOME_FUEL", "HOME_DIG", "HOME_FIRE", "HOME_HOST", "HOME_THANK", "HOME_BYE", "HOME_HANG", "HOME_FILL", "HOME_PLAY", "HOME_TRY", "HOME_PARCEL", "HOME_GATE", "HOME_JOIN", "HOME_PART", "HOME_POST", "HOME_REPLY", "HOME_OPEN", "HOME_DESIGN", "HOME_UNMAKE", "HOME_SET", "HOME_SHIFT", "HOME_CLEAR", "HOME_PAPER", "PAPER_GET"]
const DESIGNS := 64                 ## 저장에 담는 도안과 방의 가장 많은 수. 놓을 수 있는 수는 balance.json 의 home 이 정한다
const ROOMS := 16
const ITEMS := 48
const HOME_NAME := 14
const LETTER_COMMANDS: Array = ["READ_LETTER"]
## 숨은 행성(src/bond/maker_desk.gd)
const MAKER_COMMANDS: Array = ["HOLE", "MAKER_MARK", "MAKER_PICK", "MAKER_WISH"]


static func new_state(world_seed: int, start: Dictionary = {}) -> Dictionary:
	var cargo := {}
	for resource: String in CARGO_RESOURCES:
		cargo[resource] = 0
	var start_cargo: Dictionary = start.get("cargo", {"metal": 50, "ice": 20, "parts": 20})
	for resource: String in start_cargo:
		cargo[resource] = int(start_cargo[resource])
	var body_id: String = start.get("body_id", EARTH)
	return {
		"schema_version": VERSION, "world_seed": world_seed, "tick": 0, "speed": 1, "paused": false,
		"ship": {
			"body_id": body_id, "mode": ORBIT, "destination_id": null, "origin_id": null,
			"travel_ticks_remaining": 0, "travel_ticks_total": 0, "target_id": null,
			"drift_at": 0, "way": "", "helper": null, "slow": null,
			"fuel": int(start.get("fuel", 100)), "cargo": cargo,
			"local_pose": {"position": [0.0, 0.0, 0.0], "rotation": [0.0, 0.0, 0.0]},
		},
		"hero": "", "bonds": {}, "relays": {}, "trips": {}, "mail": 0, "capsule": null, "light": {}, "home": {}, "goal": {}, "reached": {}, "papers": [], "maker": {},
		"first_letter": body_id != EARTH, "slips": [], "mark": "",
		"cards": [], "stamps": {},
		"voyage": new_voyage(), "lost": new_lost(),
		"letters": {"received": [], "read": [], "right": []},
		"colonies": {}, "research": 0, "next_entity_id": 1,
		"discovered": [body_id], "log": [], "log_seq": 0,
	}


## 첫 편지의 봉투를 이미 들고 있어야 하는 여행인가. first_letter 가 생기기 전의 저장을 이어서 할 때 이것으로 정한다:
## 한 통이라도 전했거나 지구를 떠나 있으면 가방에 든 것으로 본다. 지구에 있으면 국장님이 새로 건넨다.
static func left_with_letter(state: Dictionary) -> bool:
	var ship: Variant = state.get("ship")
	return (typeof(state.get("mail")) == TYPE_INT and state["mail"] > 0) or (ship is Dictionary and (ship.get("body_id") != EARTH or ship.get("mode") == FLIGHT))


## 주소가 지워진 편지(글과 단서는 lost_mail.gd). held 들고 있는 편지, asked 편지마다 보여 준 곳들, spent 그 편지를 들고 마지막으로 날아온 연료,
## done 주인을 찾은 편지, shelf 분류대에 꽂은 수.
static func new_lost() -> Dictionary:
	return {"held": "", "asked": {}, "spent": 0, "done": [], "shelf": 0}


## 연료가 떨어졌던 횟수와 그때 고른 방법들. helpers 는 구하러 와 준 이웃이 사는 곳(처음에는 연료를 더 많이 나눠 준다).
static func new_voyage() -> Dictionary:
	return {"drifts": 0, "swingby": 0, "sail": 0, "friend": 0, "helpers": []}


static func new_colony(body_id: String, seed: int, generator_version: int, capacity: int) -> Dictionary:
	return {
		"id": body_id, "body_id": body_id, "seed": seed, "generator_version": generator_version,
		"inventory": {}, "capacity": capacity, "buildings": [], "deposits": [],
		"research": 0, "upgrades": [], "autopilot": false,
	}


## 한 곳의 이웃과 쌓은 사이. greeted·found 는 번호 목록, best 는 놀이 최고 별.
## danced 는 그곳의 춤을 배웠는지, dug 는 보물을 팠는지, spins 는 돌림판을 돌린 횟수, last_spin 은 다음에 쉬어야 할 때를 셀 마지막 돌린 때(-1 이면 바로 돌릴 수 있다).
## yard 는 놀이 보따리의 놀이마다 그곳에서 딴 별 {놀이: 1~3}. hello 는 첫인사 때의 몸짓과 그때 만난 이웃 {kind, who}.
static func new_bond() -> Dictionary:
	return {"points": 0, "greeted": [], "gift": false, "found": [], "best": 0, "last_game": -1, "plays": 0, "gazed": false, "danced": false,
			"dug": false, "spins": 0, "last_spin": -1, "yard": {}, "hello": {}, "heard": 0}


## 그곳의 사이. 아직 없으면 빈 값(상태에 넣지는 않는다).
static func bond_of(state: Dictionary, place_id: String) -> Dictionary:
	return state.get("bonds", {}).get(place_id, new_bond())


static func result(ok: bool, code: String, message: String, state: Dictionary = {}) -> Dictionary:
	return {"ok": ok, "code": code, "message": message, "state": state}


static func amount(inventory: Dictionary, resource: String) -> int:
	return int(inventory.get(resource, 0))


static func total(inventory: Dictionary) -> int:
	var sum := 0
	for resource: Variant in inventory:
		sum += int(inventory[resource])
	return sum


static func resource_name(resource: String) -> String:
	return Say.t(RESOURCE_KO.get(resource, resource))


## 상태 기록에 한 줄을 추가한다. 화면은 seq 로 새 항목을 구분한다.
static func add_log(state: Dictionary, kind: String, text: String, body_id: String = "") -> void:
	var seq: int = int(state.get("log_seq", 0)) + 1
	state["log_seq"] = seq
	var entries: Array = state.get("log", [])
	entries.append({"seq": seq, "tick": int(state.get("tick", 0)), "kind": kind, "text": text, "body_id": body_id})
	while entries.size() > LOG_LIMIT:
		entries.pop_front()
	state["log"] = entries


## 갓 빚은 내 행성에 비어 있는 것들. 새 일이 생기면 여기에 더한다. 그전에 빚은 행성도 이것으로 채워 읽는다
static func home_blank() -> Dictionary:
	return {"things": [], "lines": [], "dug": 0, "stock": {}, "made": [], "tried": [], "guest": {}, "guest_at": 0, "guest_last": "", "book": {}, "plays": [], "gate": false, "gates": [], "sent": [], "friends": [], "designs": [], "rooms": []}


## JSON 에서 읽은 상태를 메모리 형식으로 맞춘다(local_pose 숫자는 float).
static func normalize(state: Dictionary) -> Dictionary:
	var ship: Variant = state.get("ship")
	if ship is Dictionary and ship.get("local_pose") is Dictionary:
		var pose: Dictionary = ship["local_pose"]
		for key: Variant in pose:
			if pose[key] is Array:
				var numbers: Array = []
				for number: Variant in pose[key]:
					numbers.append(float(number) if typeof(number) in [TYPE_INT, TYPE_FLOAT] else number)
				pose[key] = numbers
	# 별자리 편지 길이 생기기 전의 v3 저장
	if state.get("schema_version") == VERSION and not state.has("trips"):
		state["trips"] = {}
	# 연료가 떨어져도 떠날 수 있게 되기 전의 v3 저장
	if not state.has("voyage"):
		state["voyage"] = new_voyage()
	# 행성 카드·보물·돌림판·탐험 수첩이 생기기 전의 v3 저장
	if state.get("schema_version") == VERSION:
		# first_letter 는 첫 편지의 봉투를 국장님과의 인사와 따로 적기 전, slips 는 국장님의 쪽지가 생기기 전, mark 는 서윤의 봉투에 그림을 남기기 전
		state.merge({"cards": [], "stamps": {}, "first_letter": left_with_letter(state), "slips": [], "mark": "", "lost": new_lost(), "light": {}, "home": {}, "goal": {}, "reached": {}, "papers": [], "maker": {}})
		if state["home"] is Dictionary and not state["home"].is_empty():
			state["home"].merge(home_blank())          # 땅에 선을 긋고 땅속을 파기 전에 빚은 내 행성
		if state.get("bonds") is Dictionary:
			for bond: Variant in state["bonds"].values():
				if bond is Dictionary:
					bond.merge({"dug": false, "spins": 0, "last_spin": -1, "danced": false, "yard": {}, "hello": {}, "heard": 0})
	if ship is Dictionary:
		ship.merge({"drift_at": 0, "way": "", "helper": null, "slow": null})
	return state


static func is_valid(state: Variant) -> bool:
	return validate_state(state).is_empty()


## 올바르면 빈 문자열, 아니면 첫 번째 문제를 설명하는 문자열을 돌려준다.
static func validate_state(value: Variant) -> String:
	if not value is Dictionary:
		return Say.t("상태가 사전 형식이 아닙니다.")
	var state: Dictionary = value
	if typeof(state.get("schema_version")) != TYPE_INT or state["schema_version"] != VERSION:
		return Say.t("schema_version 이 %d 가 아닙니다.") % VERSION
	if typeof(state.get("world_seed")) != TYPE_INT:
		return Say.t("world_seed 가 정수가 아닙니다.")
	if typeof(state.get("paused")) != TYPE_BOOL:
		return Say.t("paused 가 불리언이 아닙니다.")
	if typeof(state.get("speed")) != TYPE_INT or state["speed"] not in SPEEDS:
		return Say.t("speed 가 허용된 배속이 아닙니다.")
	if not _ints(state, ["tick", "research", "log_seq"]) or not _ints(state, ["next_entity_id"], 1):
		return Say.t("tick/research/log_seq/next_entity_id 가 올바르지 않습니다.")
	if not state.get("hero") is String or not _ints(state, ["mail"]):
		return Say.t("hero/mail 이 올바르지 않습니다.")
	if typeof(state.get("first_letter")) != TYPE_BOOL or not _strings(state.get("slips")):
		return Say.t("first_letter/slips 가 올바르지 않습니다.")
	if not state.get("mark") is String or (not state["mark"].is_empty() and state["mark"] not in MARKS):
		return Say.t("mark 가 올바르지 않습니다.")
	var voyage: Variant = state.get("voyage")
	if not voyage is Dictionary or not _ints(voyage, ["drifts", "swingby", "sail", "friend"]) or not _strings(voyage.get("helpers")):
		return Say.t("voyage 가 올바르지 않습니다.")
	var lost: Variant = state.get("lost")
	if not lost is Dictionary or not lost.get("held") is String or not _ints(lost, ["spent", "shelf"]) or not _strings(lost.get("done")) \
			or not lost.get("asked") is Dictionary or lost["asked"].keys().any(func(id: Variant) -> bool: return not id is String or not _strings(lost["asked"][id])):
		return Say.t("lost 가 올바르지 않습니다.")
	var bond_problem := _validate_bonds(state)
	if not bond_problem.is_empty():
		return bond_problem
	var ship_problem := _validate_ship(state.get("ship"))
	if not ship_problem.is_empty():
		return ship_problem
	if not state.get("colonies") is Dictionary:
		return Say.t("colonies 가 사전 형식이 아닙니다.")
	var bodies := {}
	for colony_id: Variant in state["colonies"]:
		var colony: Variant = state["colonies"][colony_id]
		var problem := validate_colony(colony)
		if not problem.is_empty():
			return Say.t("기지 %s: %s") % [colony_id, problem]
		if colony_id != colony["id"] or bodies.has(colony["body_id"]):
			return Say.t("기지 %s 의 ID 또는 천체가 중복됩니다.") % colony_id
		bodies[colony["body_id"]] = true
	if not _strings(state.get("discovered")):
		return Say.t("discovered 가 문자열 배열이 아닙니다.")
	if not state.get("log") is Array:
		return Say.t("log 가 배열이 아닙니다.")
	for entry: Variant in state["log"]:
		if not entry is Dictionary or not _ints(entry, ["seq", "tick"]) \
				or not entry.get("kind") is String or not entry.get("text") is String:
			return Say.t("log 항목이 올바르지 않습니다.")
	return ""


static func validate_colony(value: Variant) -> String:
	if not value is Dictionary:
		return Say.t("기지가 사전 형식이 아닙니다.")
	var colony: Dictionary = value
	if not _ids(colony, ["id", "body_id"]) or typeof(colony.get("seed")) != TYPE_INT:
		return Say.t("id/body_id/seed 가 올바르지 않습니다.")
	if not _ints(colony, ["capacity", "research"]) or not _ints(colony, ["generator_version"], 1):
		return Say.t("capacity/research/generator_version 이 올바르지 않습니다.")
	if typeof(colony.get("autopilot")) != TYPE_BOOL or not _strings(colony.get("upgrades")):
		return Say.t("autopilot/upgrades 가 올바르지 않습니다.")
	if not _valid_inventory(colony.get("inventory"), RESOURCES):
		return Say.t("재고가 올바르지 않습니다.")
	if total(colony["inventory"]) > colony["capacity"]:
		return Say.t("재고가 저장 용량을 넘습니다.")
	if not colony.get("deposits") is Array or not colony.get("buildings") is Array:
		return Say.t("deposits/buildings 가 배열이 아닙니다.")
	var deposit_ids := {}
	for deposit: Variant in colony["deposits"]:
		if not deposit is Dictionary or not _ids(deposit, ["id"]) or deposit_ids.has(deposit["id"]):
			return Say.t("자원 노드 ID 가 올바르지 않습니다.")
		if deposit.get("resource") not in DEPOSIT_RESOURCES or not _ints(deposit, ["remaining"]) \
				or not _in_grid(deposit):
			return Say.t("자원 노드 %s 가 올바르지 않습니다.") % deposit["id"]
		deposit_ids[deposit["id"]] = true
	var building_ids := {}
	var cells := {}
	for building: Variant in colony["buildings"]:
		if not building is Dictionary or not _ids(building, ["id", "type"]) or building_ids.has(building["id"]):
			return Say.t("시설 ID 가 올바르지 않습니다.")
		if not _in_grid(building) or not building.has("deposit_id"):
			return Say.t("시설 %s 의 위치가 올바르지 않습니다.") % building["id"]
		var deposit_id: Variant = building["deposit_id"]
		if deposit_id != null and (not deposit_id is String or not deposit_ids.has(deposit_id)):
			return Say.t("시설 %s 의 자원 노드가 올바르지 않습니다.") % building["id"]
		var cell: int = building["grid_y"] * GRID_SIZE + building["grid_x"]
		if cells.has(cell):
			return Say.t("시설 %s 이(가) 다른 시설과 겹칩니다.") % building["id"]
		cells[cell] = true
		building_ids[building["id"]] = true
	return ""


static func _validate_bonds(state: Dictionary) -> String:
	if not state.get("bonds") is Dictionary or not state.get("relays") is Dictionary:
		return Say.t("bonds/relays 가 사전 형식이 아닙니다.")
	for place_id: Variant in state["bonds"]:
		var bond: Variant = state["bonds"][place_id]
		if not place_id is String or not bond is Dictionary:
			return Say.t("사이 기록이 올바르지 않습니다.")
		if not _ints(bond, ["points", "best", "plays", "spins", "heard"]) or not _ints(bond, ["last_game", "last_spin"], -1) or bond["best"] > 3 or bond["heard"] > 4 \
				or typeof(bond.get("gift")) != TYPE_BOOL or typeof(bond.get("gazed")) != TYPE_BOOL or typeof(bond.get("dug")) != TYPE_BOOL \
				or typeof(bond.get("danced")) != TYPE_BOOL:
			return Say.t("%s 의 친밀도가 올바르지 않습니다.") % place_id
		if not bond.get("yard") is Dictionary or not bond["yard"].keys().all(func(game: Variant) -> bool: return game is String) or not _ints(bond["yard"], bond["yard"].keys(), 1) \
				or bond["yard"].values().any(func(stars: int) -> bool: return stars > 3):
			return Say.t("%s 의 놀이 보따리가 올바르지 않습니다.") % place_id
		var hello: Variant = bond.get("hello")
		if not hello is Dictionary or (not hello.is_empty() and (not hello.get("kind") in HELLOS or not _ints(hello, ["who"]) or hello.size() != 2)):
			return Say.t("%s 의 첫인사가 올바르지 않습니다.") % place_id
		for list_key: String in ["greeted", "found"]:
			if not _unique_indices(bond.get(list_key)):
				return Say.t("%s 의 %s 가 올바르지 않습니다.") % [place_id, list_key]
	for place_id: Variant in state["relays"]:
		var relay: Variant = state["relays"][place_id]
		if not place_id is String or not relay is Dictionary or not _ints(relay, ["best"]) \
				or not _ints(relay, ["last_game"], -1) or relay["best"] > 3:
			return Say.t("중계소 기록이 올바르지 않습니다.")
	if not state.get("trips") is Dictionary:
		return Say.t("trips 가 사전 형식이 아닙니다.")
	for trip_id: Variant in state["trips"]:
		var trip: Variant = state["trips"][trip_id]
		if not trip_id is String or not trip is Dictionary or not _ints(trip, ["best"], 1) or trip["best"] > 3:
			return Say.t("별자리 편지 길 기록이 올바르지 않습니다.")
	if not _strings(state.get("cards")) or not state.get("stamps") is Dictionary:
		return Say.t("cards/stamps 가 올바르지 않습니다.")
	for place_id: Variant in state["stamps"]:
		if not place_id is String or not _strings(state["stamps"][place_id]):
			return Say.t("탐험 수첩의 도장이 올바르지 않습니다.")
	var letters: Variant = state.get("letters")
	if not letters is Dictionary:
		return Say.t("letters 가 사전 형식이 아닙니다.")
	for list_key: String in ["received", "read", "right"]:
		if not _strings(letters.get(list_key)):
			return Say.t("letters.%s 가 올바르지 않습니다.") % list_key
	var capsule: Variant = state.get("capsule")
	if capsule != null and (not capsule is Dictionary or not capsule.get("text") is String \
			or not _ints(capsule, ["written", "due"]) or not _ids(capsule, ["place_id"])):
		return Say.t("시간 우체통이 올바르지 않습니다.")
	if not state.get("light") is Dictionary:
		return Say.t("light 가 사전 형식이 아닙니다.")
	for place_id: Variant in state["light"]:
		var letter: Variant = state["light"][place_id]
		if not place_id is String or not letter is Dictionary or not _strings(letter.get("stamps")) or letter["stamps"].size() != 3 \
				or not _ints(letter, ["who", "sent", "back", "trips"]) or typeof(letter.get("read")) != TYPE_BOOL:
			return Say.t("빛 편지가 올바르지 않습니다.")
	var goal: Variant = state.get("goal")
	if not goal is Dictionary or (not goal.is_empty() and (goal.size() != 2 or not _ids(goal, ["place"]) or typeof(goal.get("told")) != TYPE_BOOL)):
		return Say.t("목표가 올바르지 않습니다.")
	if not state.get("reached") is Dictionary:
		return Say.t("reached 가 사전 형식이 아닙니다.")
	for place_id: Variant in state["reached"]:
		if not place_id is String or typeof(state["reached"][place_id]) != TYPE_INT or state["reached"][place_id] < 0:
			return Say.t("닿은 목표의 기록이 올바르지 않습니다.")
	if not state.get("papers") is Array or state["papers"].size() > 64 or not state["papers"].all(func(place: Variant) -> bool: return place is String and place.length() <= 40):
		return Say.t("papers 가 올바르지 않습니다.")
	if not _valid_maker(state.get("maker")):
		return Say.t("숨은 행성의 기록이 올바르지 않습니다.")
	return _validate_home(state.get("home"))


## 숨은 행성. 아직 가 본 적이 없으면 빈 사전이다. 할 일의 이름은 규칙 모듈이 살핀다.
static func _valid_maker(maker: Variant) -> bool:
	if not maker is Dictionary:
		return false
	if maker.is_empty():
		return true
	if not _ids(maker, ["from"]) or not _ints(maker, ["visits", "round"], 1) or typeof(maker.get("half")) != TYPE_BOOL or typeof(maker.get("wished")) != TYPE_BOOL:
		return false
	if not _unique_indices(maker.get("letters")) or not _unique_indices(maker.get("heaps")) or maker["letters"].size() > 64 or maker["heaps"].size() > 64 or not maker.get("marks") is Dictionary:
		return false
	return maker["marks"].keys().all(func(key: Variant) -> bool: return key is String and key.length() <= 16 and typeof(maker["marks"][key]) == TYPE_INT and maker["marks"][key] >= 0 and maker["marks"][key] <= 3)


## 내 별. 아직 고르지 않았으면 빈 사전이다. 별의 종류와 물건의 이름은 규칙 모듈이 살핀다.
static func _validate_home(home: Variant) -> String:
	if not home is Dictionary:
		return Say.t("home 이 사전 형식이 아닙니다.")
	if home.is_empty():
		return ""
	if not _ids(home, ["star"]) or not _ints(home, ["reach", "tilt", "moons", "words", "since", "fuel_at"]) or not _ints(home, ["next"], 1) or home["reach"] > 4 or home["tilt"] > 3 \
			or home["moons"] > 3 or not home.get("name") is String or home["name"].length() > HOME_NAME or not home.get("things") is Array or not home.get("lines") is Array \
			or not _ints(home, ["dug", "guest_at"]) or not home.get("guest_last") is String or not home.get("guest") is Dictionary or not home.get("book") is Dictionary or not home.get("stock") is Dictionary or not home.get("made") is Array or not home.get("tried") is Array:
		return Say.t("내 별이 올바르지 않습니다.")
	for stuff: Variant in home["stock"]:
		if not stuff is String or typeof(home["stock"][stuff]) != TYPE_INT or home["stock"][stuff] < 0:
			return Say.t("내 행성의 재료가 올바르지 않습니다.")
	if not (home["made"] + home["tried"]).all(func(word: Variant) -> bool: return word is String and word.length() <= 32) or home["made"].size() > 64 or home["tried"].size() > 64:
		return Say.t("내 행성의 재료가 올바르지 않습니다.")
	if not home["book"].values().all(func(times: Variant) -> bool: return typeof(times) == TYPE_INT and times > 0) or not home["book"].keys().all(func(place: Variant) -> bool: return place is String):
		return Say.t("내 행성의 방명록이 올바르지 않습니다.")
	var guest: Dictionary = home["guest"]
	if not guest.is_empty() and (not _ids(guest, ["from"]) or not _ints(guest, ["who"]) or typeof(guest.get("again")) != TYPE_BOOL or typeof(guest.get("done")) != TYPE_BOOL \
			or not guest.get("need") is Dictionary or not _ids(guest["need"], ["type", "of"]) or not guest["need"].get("by", "") is String or not guest["need"].get("pen", "") is String or not _ints({"many": guest["need"].get("many", 1)}, ["many"], 1)):
		return Say.t("내 행성의 손님이 올바르지 않습니다.")
	var seen := {}
	for thing: Variant in home["things"]:
		if not thing is Dictionary or not _ids(thing, ["kind"]) or not _ints(thing, ["id"], 1) or not _ints(thing, ["turn"]) or thing["turn"] > 23 or seen.has(thing["id"]) \
				or not thing.get("at") is Array or thing["at"].size() != 2 or typeof(thing["at"][0]) != TYPE_INT or typeof(thing["at"][1]) != TYPE_INT:
			return Say.t("내 행성의 물건이 올바르지 않습니다.")
		seen[thing["id"]] = true
	for line: Variant in home["lines"]:
		if not line is Dictionary or not _ids(line, ["kind"]) or not _ints(line, ["id"], 1) or seen.has(line["id"]) or not line.get("pts") is Array or line["pts"].size() < 2 or line["pts"].size() > 64 \
				or not line["pts"].all(func(at: Variant) -> bool: return at is Array and at.size() == 2 and typeof(at[0]) == TYPE_INT and typeof(at[1]) == TYPE_INT):
			return Say.t("내 행성에 그은 선이 올바르지 않습니다.")
		seen[line["id"]] = true
	if not home.get("plays") is Array or home["plays"].size() > 16 or not home["plays"].all(Stand.sound):
		return Say.t("내 행성의 놀이가 올바르지 않습니다.")
	if typeof(home.get("gate")) != TYPE_BOOL or not home.get("gates") is Array or home["gates"].size() > GATES or not home["gates"].all(func(place: Variant) -> bool: return place is String and home["gates"].count(place) == 1):
		return Say.t("내 행성의 별문이 올바르지 않습니다.")
	if not home.get("sent") is Array or home["sent"].size() > CARDS or not home["sent"].all(func(id: Variant) -> bool: return typeof(id) == TYPE_INT and id >= 0) or not home.get("friends") is Array or home["friends"].size() > CARDS \
			or not home["friends"].all(func(friend: Variant) -> bool: return friend is Dictionary and _ints(friend, ["id", "tick"]) and _ids(friend, ["who"]) and typeof(friend.get("plate")) == TYPE_INT and friend["plate"] >= -1):
		return Say.t("내 행성의 엽서 기록이 올바르지 않습니다.")
	return _validate_rooms(home)


## 만든 가구의 도안과 집 안. 도안이 제대로 생겼는지, 방에 놓인 것이 모두 있는 도안인지 본다
static func _validate_rooms(home: Dictionary) -> String:
	if not home.get("designs") is Array or home["designs"].size() > DESIGNS or not home.get("rooms") is Array or home["rooms"].size() > ROOMS:
		return Say.t("내 행성의 집 안이 올바르지 않습니다.")
	var known: Array = []
	for design: Variant in home["designs"]:
		if not Goods.sound(design, Papers.size()) or not _ints(design, ["id"], 1) or design["id"] in known:
			return Say.t("내가 만든 가구가 올바르지 않습니다.")
		known.append(design["id"])
	var ids: Array = []
	for room: Variant in home["rooms"]:
		if not Inside.sound(room, known, Papers.size(), ITEMS) or (room["id"] != 0 and room["id"] in ids):
			return Say.t("내 행성의 집 안이 올바르지 않습니다.")
		ids.append(room["id"])
	return ""


## v2 저장을 v3 으로 옮긴다. 기지에 적혀 있던 친구·소원·별을 이웃과의 사이(bonds)로 나눈다.
static func migrate_v2(old: Dictionary) -> Dictionary:
	var state := old.duplicate(true)
	state["schema_version"] = VERSION
	state["hero"] = "haru"
	state["mail"] = 0
	state["relays"] = {}
	state["trips"] = {}
	state["capsule"] = null
	state["light"] = {}
	state["home"] = {}
	state["goal"] = {}
	state["reached"] = {}
	state["papers"] = []
	state["maker"] = {}
	state["cards"] = []
	state["stamps"] = {}
	state["letters"] = {"received": [], "read": [], "right": []}
	state["first_letter"] = left_with_letter(state)
	state["slips"] = []
	var bonds := {}
	var colonies: Variant = state.get("colonies")
	if colonies is Dictionary:
		for colony_id: Variant in colonies:
			var colony: Variant = colonies[colony_id]
			if not colony is Dictionary or not colony.get("body_id") is String:
				continue
			var bond := new_bond()
			var friends: Array = colony.get("friends", [])
			bond["greeted"] = friends.filter(func(index: Variant) -> bool: return typeof(index) == TYPE_INT and index < 5)
			bond["gift"] = bool(colony.get("helped", false))
			bond["found"] = colony.get("found", []).filter(func(index: Variant) -> bool: return typeof(index) == TYPE_INT and index < 5)
			bond["best"] = clampi(int(colony.get("stars", 0)), 0, 3)
			bond["last_game"] = int(colony.get("last_exchange", -1))
			bond["plays"] = 1 if bond["best"] > 0 else 0
			bond["points"] = bond["greeted"].size() * 6 + (20 if bond["gift"] else 0) + bond["best"] * 10 + bond["found"].size() * 3
			bonds[colony["body_id"]] = bond
			for key: String in ["friends", "helped", "found", "stars", "last_exchange"]:
				colony.erase(key)
	state["bonds"] = bonds
	return state


static func _validate_ship(value: Variant) -> String:
	if not value is Dictionary:
		return Say.t("ship 이 사전 형식이 아닙니다.")
	var ship: Dictionary = value
	if not _ids(ship, ["body_id"]) or ship.get("mode") not in MODES:
		return Say.t("ship.body_id/mode 가 올바르지 않습니다.")
	if not _ints(ship, ["travel_ticks_remaining", "travel_ticks_total", "fuel"]):
		return Say.t("ship 의 숫자 필드가 올바르지 않습니다.")
	if not _valid_inventory(ship.get("cargo"), CARGO_RESOURCES):
		return Say.t("ship.cargo 가 올바르지 않습니다.")
	for key: String in ["destination_id", "origin_id", "target_id", "helper"]:
		if not ship.has(key) or (ship[key] != null and (not ship[key] is String or ship[key].is_empty())):
			return Say.t("ship.%s 가 올바르지 않습니다.") % key
	if not _ints(ship, ["drift_at"]) or not ship.get("way") is String or not ship.has("slow"):
		return Say.t("ship.drift_at/way/slow 가 올바르지 않습니다.")
	if ship["slow"] != null and (not ship["slow"] is Dictionary or not _ints(ship["slow"], ["from"]) or not _ints(ship["slow"], ["base", "ticks"], 1)):
		return Say.t("ship.slow 가 올바르지 않습니다.")
	var pose: Variant = ship.get("local_pose")
	if not pose is Dictionary:
		return Say.t("ship.local_pose 가 올바르지 않습니다.")
	for key: Variant in pose:
		if not key is String or not pose[key] is Array:
			return Say.t("ship.local_pose 가 올바르지 않습니다.")
		for number: Variant in pose[key]:
			if typeof(number) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(number)):
				return Say.t("ship.local_pose 에 숫자가 아닌 값이 있습니다.")
	if ship["mode"] == FLIGHT:
		if ship["destination_id"] == null or ship["travel_ticks_remaining"] <= 0 \
				or ship["travel_ticks_total"] < ship["travel_ticks_remaining"]:
			return Say.t("비행 상태가 올바르지 않습니다.")
	elif ship["destination_id"] != null or ship["travel_ticks_remaining"] != 0 or ship["drift_at"] != 0 or ship["slow"] != null:
		return Say.t("정지 상태에 비행 정보가 남아 있습니다.")
	return ""


static func _valid_inventory(value: Variant, allowed: Array) -> bool:
	if not value is Dictionary:
		return false
	for resource: Variant in value:
		if resource not in allowed or typeof(value[resource]) != TYPE_INT or value[resource] < 0:
			return false
	return true


static func _in_grid(entity: Dictionary) -> bool:
	for key: String in ["grid_x", "grid_y"]:
		var coordinate: Variant = entity.get(key)
		if typeof(coordinate) != TYPE_INT or coordinate < 0 or coordinate >= GRID_SIZE:
			return false
	return true


static func _ids(data: Dictionary, keys: Array) -> bool:
	for key: String in keys:
		var value: Variant = data.get(key)
		if not value is String or value.is_empty():
			return false
	return true


static func _ints(data: Dictionary, keys: Array, minimum: int = 0) -> bool:
	for key: String in keys:
		var value: Variant = data.get(key)
		if typeof(value) != TYPE_INT or value < minimum:
			return false
	return true


static func _unique_indices(value: Variant) -> bool:
	if not value is Array:
		return false
	var seen := {}
	for entry: Variant in value:
		if typeof(entry) != TYPE_INT or entry < 0 or seen.has(entry):
			return false
		seen[entry] = true
	return true


static func _strings(value: Variant) -> bool:
	if not value is Array:
		return false
	for item: Variant in value:
		if not item is String:
			return false
	return true
