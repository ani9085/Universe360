extends RefCounted
## 우주가 직접 쓴 이론 편지 99통. 어떤 일이 처음 일어나면(도착·별 3개·단짝·별 보기·별자리 길·외계행성·떨어진 연료·커진 탱크) 한 통씩 온다.
## 계약: grant(state, trigger) 는 받은 상태를 직접 고친다(호출자가 복사본을 넘긴다).
##       apply(state, command) -> {ok, code, message, state}   READ_LETTER

const Say := preload("res://src/core/say.gd")
const Schema := preload("res://src/contracts/schema.gd")
const JsonUtil := preload("res://src/core/json_util.gd")
const PATH := "res://data/letters/letters.json"

var errors: Array = []
var _letters: Dictionary = {}
var _order: Array = []
var _by_trigger: Dictionary = {}
var _sheets: Array = []
var _status_names: Dictionary = {}


static func load_default() -> RefCounted:
	var content: RefCounted = new()
	var loaded: Dictionary = JsonUtil.read(PATH)
	if not loaded["ok"]:
		content.errors.append(loaded["error"])
		push_error("letters: %s" % loaded["error"])
		return content
	content._sheets = loaded["data"].get("sheets", [])
	content._status_names = loaded["data"].get("status_names", {})
	for letter: Dictionary in loaded["data"].get("letters", []):
		content._letters[letter["id"]] = letter
		content._order.append(letter["id"])
		content._by_trigger[letter["on"]] = letter["id"]
	return content


func ids() -> Array:
	return _order.duplicate()


func has_letter(id: Variant) -> bool:
	return id is String and _letters.has(id)


func letter(id: String) -> Dictionary:
	return _letters.get(id, {})


## 우표첩 열한 장 [{id, name}]
func sheets() -> Array:
	return _sheets


func sheet_letters(sheet_id: String) -> Array:
	return _order.filter(func(id: String) -> bool: return _letters[id]["sheet"] == sheet_id)


func status_name(status: String) -> String:
	return str(_status_names.get(status, status))


func letter_for(trigger: String) -> String:
	return str(_by_trigger.get(trigger, ""))


## trigger 에 맞는 편지를 아직 받지 않았으면 우편함에 넣는다. 넣은 편지 id, 없으면 빈 문자열.
func grant(state: Dictionary, trigger: String) -> String:
	var id := letter_for(trigger)
	var received: Array = state["letters"]["received"]
	if id.is_empty() or id in received:
		return ""
	received.append(id)
	Schema.add_log(state, "LETTER", Say.t("'%s' 편지가 도착했어요.") % _letters[id]["title"])
	return id


## 연료 탱크가 커질 때마다 오는 편지
func grant_tank(state: Dictionary, capacity: int) -> void:
	for trigger: String in _by_trigger:
		if trigger.begins_with("tank:") and capacity >= int(trigger.trim_prefix("tank:")):
			grant(state, trigger)


## 이미 조건을 채운 편지를 한꺼번에 넣는다(예전 저장을 옮겨 올 때).
func backfill(state: Dictionary, balance: RefCounted) -> void:
	for body_id: String in state["discovered"]:
		grant(state, "arrive:%s" % body_id)
	for place_id: String in state["bonds"]:
		var bond: Dictionary = state["bonds"][place_id]
		if int(bond["best"]) >= 3:
			grant(state, "stars:%s" % place_id)
		if balance.bond_level(int(bond["points"])) >= balance.letter_level():
			grant(state, "level3:%s" % place_id)
		if bond["gazed"]:
			grant(state, "gaze")
	for count: int in range(1, balance.boxes(state).size() + 1):
		grant(state, "exo:%d" % count)
	grant_tank(state, balance.fuel_capacity_for(state))
	for count: int in range(1, state["trips"].size() + 1):
		grant(state, "trips:%d" % count)
	for place_id: String in state["relays"]:
		if int(state["relays"][place_id]["best"]) >= 3:
			grant(state, "stars:%s" % place_id)


func unread(state: Dictionary) -> Array:
	return state["letters"]["received"].filter(func(id: String) -> bool: return id not in state["letters"]["read"])


func apply(state: Dictionary, command: Dictionary) -> Dictionary:
	var id: Variant = command.get("letter_id")
	if not has_letter(id) or id not in state["letters"]["received"]:
		return Schema.result(false, "INVALID_TARGET", Say.t("아직 받지 않은 편지예요."), state.duplicate(true))
	var next := state.duplicate(true)
	var box: Dictionary = next["letters"]
	if id not in box["read"]:
		box["read"].append(id)
	# 고른 답은 처음 한 번만 소인으로 남는다. 틀려도 잃는 것은 없다.
	var choice: Variant = command.get("choice", -1)
	if typeof(choice) == TYPE_INT and choice == int(_letters[id]["right"]) and id not in box["right"]:
		box["right"].append(id)
	return Schema.result(true, "OK", "", next)
