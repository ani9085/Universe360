extends RefCounted
## JSON 저장소. 임시 파일에 쓰고 → 다시 읽어 검증하고 → 기존 정상 파일을 백업으로 베낀 뒤, 임시 파일의 이름을 바꿔 덮어쓴다.
## 저장 파일이 없는 순간을 두지 않는다. 휴대폰의 저장 장치는 '있던 파일을 덮어쓰는 이름 바꾸기'라야 내용부터 적어 두므로,
## 배터리가 갑자기 나가도 앞의 저장이나 새 저장이 온전히 남는다(빈 파일이 되지 않는다).
## 저장에 실패하면 기존 파일을 그대로 둔다. 미래 스키마 파일은 덮어쓰지 않고 오류로 알린다.
## 새 여행을 시작할 때 하던 여행은 지우지 않고 보관함(지난 여행)으로 옮긴다. 저절로 저장할 때 밀려나는 예비 저장과는 다른 파일이다.

const Say := preload("res://src/core/say.gd")
const Schema := preload("res://src/contracts/schema.gd")
const JsonUtil := preload("res://src/core/json_util.gd")
const Demo := preload("res://src/core/demo.gd")
const Catalog := preload("res://src/catalog/catalog.gd")
const DEFAULT_PATH := "user://save_v3.json"
# 예전 저장. 읽기만 하고 고치거나 지우지 않는다.
const LEGACY_PATH := "user://save_v2.json"
const SHELF := 3                   ## 보관함에 두는 지난 여행의 수. 이 게임에서 꺼낼 수 있는 것만 센다
const SEATS := 24                  ## 파일을 둘 수 있는 자리

var path: String
var backup_path: String
var temp_path: String
var _heroes: Array
var _catalog: RefCounted


func _init(save_path: String = DEFAULT_PATH, heroes: Array = [], catalog: RefCounted = null) -> void:
	_heroes = heroes
	_catalog = catalog
	path = save_path
	backup_path = save_path + ".bak"
	temp_path = save_path + ".tmp"
	_mend()


func has_save() -> bool:
	return FileAccess.file_exists(path) or FileAccess.file_exists(backup_path) or _has_legacy()


## 기본 저장 자리를 쓸 때만 예전 판(v2)의 저장을 찾아본다.
func _has_legacy() -> bool:
	return path == DEFAULT_PATH and FileAccess.file_exists(LEGACY_PATH)


func has_backup() -> bool:
	return FileAccess.file_exists(backup_path)


## 글자로는 멀쩡해도 지도에 없는 주소라면 화면이 열리지 않는다.
## 정상으로 보고 예비 저장을 밀어내기 전에 외계행성까지 실제로 찾아본다.
func _known_ship(ship: Dictionary) -> bool:
	if _catalog == null:
		_catalog = Catalog.load_default()
	for field: String in ["body_id", "origin_id", "destination_id", "target_id", "helper"]:
		if ship[field] != null and not _catalog.has_body(ship[field]):
			return false
	return true


## {ok, code, message}
func save(state: Dictionary) -> Dictionary:
	var problem: String = Schema.validate_state(state)
	if not problem.is_empty():
		return _result(false, "INVALID_STATE", Say.t("지금은 저장할 수 없어요: %s") % problem)
	if not _known_ship(state["ship"]):
		return _result(false, "INVALID_STATE", Say.t("저장 파일의 내용이 올바르지 않아요."))
	_tidy()                                      # 덮어쓴 다음에는 치우지 못한 사본인지 다른 여행인지 가릴 수 없다
	var existing := _read(path)
	if existing["code"] == "FUTURE_SCHEMA":
		return _result(false, "FUTURE_SCHEMA", Say.t("더 새로운 판의 저장 파일이 있어 덮어쓰지 않았어요."))
	if existing["code"] == "READ_FAILED":
		return _result(false, "READ_FAILED", existing["message"])
	# 예비 저장에서 이어 한 뒤의 첫 저장도, 정식판을 새로 켜고 한 첫 저장도 원본을 잃으면 안 된다.
	var rotate: bool = existing["ok"]
	if rotate and has_backup():
		var spare := _read(backup_path)
		# 같은 여행이 12통 → 0통 → 13통이 됐다면 앞선 12통을 예비 저장에 그대로 둔다.
		# 새 파일을 바꾸다가 실패해도 12통이 사라지지 않고, 성공해도 보관함이 늘지 않는다.
		if _covers(spare["state"], existing["state"]) and not _covers(existing["state"], spare["state"]) and _covers(state, spare["state"]):
			rotate = false
		elif not _keep_other(path, existing["state"], spare):
			return _result(false, "WRITE_FAILED", Say.t("예비 저장을 만들지 못했어요. 앞서 저장한 것은 그대로 있어요."))
	elif not existing["ok"] and existing["code"] != "NO_SAVE" and _lay_by(path).is_empty():
		return _result(false, "WRITE_FAILED", Say.t("예비 저장을 만들지 못했어요. 앞서 저장한 것은 그대로 있어요."))
	var written := _prepare(state)
	if not written["ok"]:
		return written
	if rotate:
		var copied := path + ".old"
		if _copy(path, copied) != OK or _rename(copied, backup_path) != OK:
			_remove(copied)
			_remove(temp_path)
			return _result(false, "WRITE_FAILED", Say.t("예비 저장을 만들지 못했어요. 앞서 저장한 것은 그대로 있어요."))
	if _rename(temp_path, path) != OK:
		if existing["ok"] and not FileAccess.file_exists(path):      # 윈도우는 덮어쓸 파일을 먼저 지운다
			_copy(backup_path, path)
		_remove(temp_path)
		return _result(false, "WRITE_FAILED", Say.t("저장 파일을 바꾸지 못했어요. 앞서 저장한 것은 그대로 있어요."))
	return _result(true, "OK", Say.t("저장했어요."))


## 새 여행도 자동 저장도 먼저 임시 파일을 다시 읽어 본다. 이 단계에서는 누구의 여행도 비우지 않는다.
func _prepare(state: Dictionary) -> Dictionary:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var file := FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		return _result(false, "WRITE_FAILED", Say.t("저장 파일을 쓸 수 없어요. 앞서 저장한 것은 그대로 있어요."))
	file.store_string(JSON.stringify(state, "\t"))
	file.close()
	var written := _read(temp_path)
	if not written["ok"]:
		_remove(temp_path)
		return _result(false, "WRITE_FAILED", Say.t("저장한 내용을 확인하지 못했어요. 앞서 저장한 것은 그대로 있어요."))
	return written


## {ok, code, message, state, backup_available, backup_state, migrated}
## 화면에 보여 준 여행과 지금 연 파일을 대조한다. 보여 준 적이 없는 검사는 그대로 읽는다.
func load_state(shown: Variant = null) -> Dictionary:
	var loaded := _read(path)
	if loaded["code"] == "NO_SAVE" and _has_legacy() and not has_backup():
		loaded = _read(LEGACY_PATH)
	if shown != null and loaded["ok"] and (loaded["state"] != shown or not opens(loaded["state"])):
		return _loaded(false, "CHANGED", _changed()["message"])
	loaded["backup_available"] = false
	if not loaded["ok"] and loaded["code"] != "FUTURE_SCHEMA":
		var backup := _read(backup_path)
		if backup["ok"] and opens(backup["state"]):
			loaded["backup_available"] = true
			loaded["backup_state"] = backup["state"]
		if loaded["code"] == "NO_SAVE" and loaded["backup_available"]:
			loaded["code"] = "CORRUPT"
			loaded["message"] = Say.t("저장 파일은 없지만 예비 저장이 남아 있어요.")
	return loaded


func load_backup(shown: Variant = null) -> Dictionary:
	if shown != null:
		# 복구 여부를 묻는 동안 다시 온 정상 저장과 더 새 판에서 온 저장도 지킨다.
		if _read(path)["code"] in ["OK", "FUTURE_SCHEMA"]:
			return _loaded(false, "CHANGED", _changed()["message"])
	var loaded := _read(backup_path)
	if shown != null and loaded["ok"] and (loaded["state"] != shown or not opens(loaded["state"])):
		return _loaded(false, "CHANGED", _changed()["message"])
	loaded["backup_available"] = false
	if not loaded["ok"] and loaded["code"] == "NO_SAVE":
		loaded["message"] = Say.t("예비 저장이 없어요.")
	return loaded


## 시험이 저만의 저장 자리를 비울 때만 쓴다.
func delete_all() -> void:
	for target: String in [path, backup_path, temp_path]:
		_remove(target)
	for number: int in range(SEATS):
		for rest: String in ["", ".new", ".old"]:
			_remove(shelf_path(number) + rest)


# ───────────────────────── 지난 여행 ─────────────────────────
# 보관함에 든 파일은 덮어쓰지 않는다. 넣을 때는 늘 빈 자리에 새로 적고, 다시 읽어 똑같은지 본 다음에야 있던 자리를 비운다.
# 백신이나 동기화 프로그램이 파일을 붙들고 있으면 이름 바꾸기도 지우기도 실패하는데, 덮어쓰다가 그러면 한쪽 여행이 사라진다.
# 그래서 어디에서 멈추어도 여행은 하나 더 남을 뿐이고, 남은 것은 다음에 켤 때 _mend 가 치운다.

func shelf_path(number: int) -> String:
	return "%s.trip%d.json" % [path.get_basename(), number + 1]


## 보관할 만한 여행인가. 아직 아무것도 하지 않은 여행은 자리를 차지하지 않는다. 우표 하나만 주웠어도 한 것이 있다.
static func worth(state: Dictionary) -> bool:
	return not state.is_empty() and (int(state["mail"]) > 0 or state["discovered"].size() > 1
			or state["first_letter"] or not state["mark"].is_empty() or state.get("capsule") != null
			or not state["letters"]["read"].is_empty() or not state["letters"]["right"].is_empty()
			or int(state["next_entity_id"]) > 1 or int(state["research"]) > 0
			or state["colonies"].values().any(func(colony: Dictionary) -> bool: return not colony["buildings"].is_empty() or not colony["upgrades"].is_empty() or colony["autopilot"])
			or state["bonds"].values().any(func(bond: Dictionary) -> bool: return bond != Schema.new_bond())
			or ["stamps", "slips", "cards", "relays", "trips"].any(func(kind: String) -> bool: return not state[kind].is_empty()))


## 얼마나 멀리 온 여행인가. 견줄 때만 쓴다.
static func _far(state: Dictionary) -> int:
	var met := 0
	for bond: Dictionary in state["bonds"].values():
		met += bond["greeted"].size() + bond["found"].size()
	return int(state["mail"]) * 100000 + state["discovered"].size() * 1000 + mini(met, 999)


## 지금 이어서 할 여행. 읽을 수 없으면 빈 사전. 앞서 되돌리지 못한 것이 있으면 먼저 제자리에 놓는다.
func current() -> Dictionary:
	_settle()
	return _read(_best())["state"]


## 읽을 수 있는 가장 새로운 저장의 자리. 새 판에서 만든 것은 열지는 못해도 지킨다.
func _best() -> String:
	for target: String in [path, backup_path]:
		if _read(target)["code"] in ["OK", "FUTURE_SCHEMA"]:
			return target
	return LEGACY_PATH if _has_legacy() and not FileAccess.file_exists(path) and not has_backup() else path


## 보관한 여행들 [{number, state, code, at}]. 나중에 넣은 것이 앞이다. 읽을 수 없는 것은 state 가 비어 있고, 까닭은 code 에 있다.
## 하던 여행과 똑같은 것은 되돌리고도 아직 치우지 못한 사본이라, 지난 여행으로 치지 않는다.
func shelf() -> Array:
	var out: Array = []
	var here := _best()
	for number: int in range(SEATS):
		if FileAccess.file_exists(shelf_path(number)) and not _same(shelf_path(number), here):
			var found := _read(shelf_path(number))
			out.append({"number": number, "state": found["state"], "code": found["code"], "at": FileAccess.get_modified_time(shelf_path(number))})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["at"] > b["at"] or (a["at"] == b["at"] and a["number"] > b["number"]))
	return out


## 이 게임에서 꺼낼 수 있는 여행인가. 체험판이 열지 못하는 정식 게임의 여행과 읽을 수 없는 파일은
## 자리로 세지 않고, 내보내지도 않는다. 열어 보지도 못하는 곳에서 지워지면 되찾을 길이 없다.
static func opens(state: Dictionary) -> bool:
	return not state.is_empty() and not Demo.beyond(state)


## 지금 여행을 넣으면 자리를 내줄 여행 {number, state, at}. 빈자리가 있으면 빈 사전. 가장 조금 온 것이 나간다.
## 예비 저장에도 똑같이 있는 것은 못 하고 멈춘 일이 남긴 사본이다. 그것까지 세면 다시 누를 때 남의 여행을 지우자고 묻는다.
func pushed_out() -> Dictionary:
	var kept := shelf().filter(func(one: Dictionary) -> bool: return opens(one["state"]) and not _same(shelf_path(one["number"]), backup_path))
	if kept.size() < SHELF or not opens(current()) or not _precious(_best()):
		return {}
	var out: Dictionary = kept[0]
	for one: Dictionary in kept:
		if _far(one["state"]) <= _far(out["state"]):
			out = one
	return out


## 이 자리의 저장을 새 여행이나 꺼낸 여행으로 덮어도 되는가. 아니면 보관함에 넣는다. 망가진 파일도 되살릴 길이 있을지 모르니 넣어 둔다.
func _precious(target: String) -> bool:
	var found := _read(target)
	match found["code"]:
		"OK":
			return worth(found["state"])
		"NO_SAVE":
			return false
	# 잠겨서 읽지 못한 경우에도 빈 파일로 여기지 않는다.
	return true


## 예비 저장이 같은 여행의 한 걸음 전이면 따로 두지 않는다. 서로 다른 여행이거나,
## 어느 한쪽이 깨졌거나 더 새로운 판의 파일일 때는 두 쪽을 다 지켜야 한다.
func _keep_other(from: String, here: Dictionary, known: Dictionary = {}) -> bool:
	if from != path and from != backup_path:
		return true
	var other := backup_path if from == path else path
	var found := _read(other) if known.is_empty() else known
	if found["code"] == "NO_SAVE":
		return true
	if found["code"] == "READ_FAILED":
		return false
	if found["ok"]:
		var before: Dictionary = found["state"]
		if not worth(before) or _covers(here, before):
			return true
	return _same(from, other) or not _lay_by(other).is_empty()


static func _covers(here: Dictionary, before: Dictionary) -> bool:
	return not here.is_empty() and not before.is_empty() and here["hero"] == before["hero"] and here["world_seed"] == before["world_seed"] \
			and int(here["mail"]) >= int(before["mail"]) and worth(here) and not (Demo.beyond(before) and not Demo.beyond(here))


## 보관함에 넣고 그 자리를 돌려준다. 같은 사본이 확인됐다면 다시 넣지 않는다. 자리가 모자라거나 읽을 수 없으면 건너뛰지 않고 빈 글을 준다.
func _lay_by(source: String) -> String:
	for number: int in range(SEATS):
		if _same(source, shelf_path(number)):
			return shelf_path(number)
	var seat := _free_seat()
	return seat if _move_in(source, seat) else ""


func _changed() -> Dictionary:
	return _result(false, "CHANGED", Say.t("저장된 여행이 바뀌었어요. 다시 골라 주세요."))


## 하던 여행을 보관함으로 옮긴다. 옮긴 것을 다시 읽어 본 다음에야 있던 자리를 비운다. {ok, code, message}
func put_away(shown: Dictionary = {}, starting: Dictionary = {}) -> Dictionary:
	if starting.is_empty():
		return _replace_trip(shown, {})
	var problem := Schema.validate_state(starting)
	if not problem.is_empty():
		return _result(false, "INVALID_STATE", Say.t("지금은 저장할 수 없어요: %s") % problem)
	if not _known_ship(starting["ship"]):
		return _result(false, "INVALID_STATE", Say.t("저장 파일의 내용이 올바르지 않아요."))
	var ready := _prepare(starting)
	if not ready["ok"]:
		return _result(false, "WRITE_FAILED", Say.t("새 여행을 저장하지 못했어요. 잠시 뒤에 다시 눌러 주세요."))
	var done := _replace_trip(shown, ready["state"])
	if not done["ok"]:
		_remove(temp_path)
	return done


func _replace_trip(shown: Dictionary, starting: Dictionary) -> Dictionary:
	_settle()
	var from := _best()
	var out := pushed_out()
	var aside := ""
	var failed := _result(false, "WRITE_FAILED", Say.t("하던 여행을 보관하지 못했어요. 새로 시작하지 않고 그대로 두었어요."))
	# 확인창을 연 뒤 저장이 바뀌었다면, 그 사이에 들어온 다른 사람의 여행을 대신 지우지 않는다.
	if out != shown.get("out", {}) or (shown.has("trip") and current() != shown["trip"]):
		return _changed()
	var original := _read(from)
	if original["code"] == "READ_FAILED":
		return _result(false, "READ_FAILED", original["message"])
	if not _keep_other(from, original["state"]):
		return failed
	var was := FileAccess.get_file_as_bytes(from)
	if _precious(from):
		aside = _lay_by(from)
		if aside.is_empty():
			return failed
	var done: bool = _remove(path) if starting.is_empty() else (_rename(temp_path, path) == OK and _read(path)["state"] == starting)
	done = done and _remove(backup_path)
	if done and not out.is_empty():       # 다 옮긴 다음에야 하나를 내보낸다
		var drop := shelf_path(out["number"])
		done = _read(drop)["state"] == out["state"] and _remove(drop)
	if done:
		return _result(true, "OK", "")
	if not _give_back(aside, from, was):
		failed["message"] = Say.t("새로 떠나지 못했어요. 하던 여행은 보관함에 넣어 두었어요.")
	return failed


## 보관한 여행을 꺼내고, 하던 여행은 보관함에 넣는다. 둘 다 제자리에 있는 것을 본 다음에만 됐다고 한다. {ok, code, message}
func take_out(number: int, shown: Dictionary = {}) -> Dictionary:
	_settle()
	var seat := shelf_path(number)
	var from := _best()
	var aside := ""
	var failed := _result(false, "WRITE_FAILED", Say.t("여행을 꺼내지 못했어요. 하던 여행은 그대로 있어요."))
	var selected: Dictionary = _read(seat)["state"]
	var original := _read(from)
	if original["code"] == "READ_FAILED":
		return _result(false, "READ_FAILED", original["message"])
	if selected != shown.get("kept", selected) or (shown.has("trip") and current() != shown["trip"]):
		return _changed()
	if not opens(selected) or not _keep_other(from, original["state"]):
		return failed
	var was := FileAccess.get_file_as_bytes(from)
	if _precious(from):
		aside = _lay_by(from)
		if aside.is_empty():
			return failed
	if _move_in(seat, path) and _read(path)["state"] == selected and _move_in(path, backup_path) and _same(seat, path) and _remove(seat):
		return _result(true, "OK", "")
	if not _give_back(aside, from, was):
		failed["message"] = Say.t("여행을 꺼내지 못했어요. 하던 여행은 보관함에 넣어 두었어요.")
	return failed


## 옮기다 만 것을 되돌린다. 하던 여행이 보관함에만 남았으면 false.
## aside: 하던 여행을 넣은 자리(넣을 것이 없었으면 빈 글), from 과 was: 하던 자리와 거기 있던 내용.
## 하던 자리가 처음부터 붙들려 있었으면 바뀐 것이 없다. 그때는 넣어 둔 사본만 치운다. 두면 같은 여행이 둘이 되어 자리를 차지한다.
func _give_back(aside: String, from: String, was: PackedByteArray) -> bool:
	if _best() == from and not was.is_empty() and FileAccess.get_file_as_bytes(from) == was:
		if not aside.is_empty():
			_remove(aside)
		return true
	if aside.is_empty():
		_remove(path)
		_remove(backup_path)
		return true
	if _move_in(aside, path):
		_move_in(aside, backup_path)
	elif not _same(aside, _best()):
		return false
	_remove(aside)
	return true


## 비어 있는 자리. 없으면 빈 글.
func _free_seat() -> String:
	for number: int in range(SEATS):
		if ["", ".new", ".old"].all(func(rest: String) -> bool: return not FileAccess.file_exists(shelf_path(number) + rest)):
			return shelf_path(number)
	return ""


## 켤 때 한 번, 옮기다가 꺼졌거나 붙들려서 남은 것을 정리한다. 다른 곳에 똑같은 것이 있을 때만 치운다.
## .old 는 예전 판이 여행을 맞바꾸다가 남긴 하던 여행이다. 보관함에 없던 것이면 빈자리에 돌려놓는다.
func _mend() -> void:
	_settle()
	for number: int in range(SEATS):
		var seat := shelf_path(number)
		_remove(seat + ".new")
		var left := seat + ".old"
		if not _precious(left) or _has_later(left) or _move_in(left, seat if not FileAccess.file_exists(seat) else _spare_seat()):
			_remove(left)
	_remove(path + ".new")
	_remove(backup_path + ".new")


## 하던 자리를 비운 뒤로 모두 막혀서 하던 여행이 보관함에만 남았으면, 풀린 다음에 제자리에 놓는다. 예비 저장에는 한 걸음 전의 것만 있다.
func _settle() -> void:
	if not FileAccess.file_exists(path) and has_backup():
		var before: Dictionary = _read(backup_path)["state"]
		for number: int in range(SEATS):
			if _later(_read(shelf_path(number))["state"], before) and _move_in(shelf_path(number), path):
				break
	_tidy()


## 하던 여행과 똑같은 사본을 보관함에서 치운다. 백신이 새 사본을 살피는 동안에는 지워지지 않으므로 저장할 때마다 다시 본다.
func _tidy() -> void:
	for number: int in range(SEATS):
		if _same(shelf_path(number), path):
			_remove(shelf_path(number))


## 남은 것들까지 치지 않은 빈자리
func _spare_seat() -> String:
	for number: int in range(SEATS):
		if not FileAccess.file_exists(shelf_path(number)):
			return shelf_path(number)
	return ""


## 똑같은 파일이나, 같은 여행을 더 이어 간 것이 다른 곳에 있는가
func _has_later(target: String) -> bool:
	var mine: Dictionary = _read(target)["state"]
	for other: String in [path] + range(SEATS).map(shelf_path):
		if _same(target, other):
			return true
		if _later(_read(other)["state"], mine):
			return true
	return false


## 같은 여행을 거기까지, 또는 더 이어 간 것인가
static func _later(state: Dictionary, mine: Dictionary) -> bool:
	return not mine.is_empty() and not state.is_empty() and state["world_seed"] == mine["world_seed"] and state["hero"] == mine["hero"] \
			and int(state["tick"]) >= int(mine["tick"]) and _far(state) >= _far(mine)


static func _same(one: String, two: String) -> bool:
	if not FileAccess.file_exists(one) or not FileAccess.file_exists(two):
		return false
	# get_file_as_bytes 는 열지 못한 두 파일을 모두 빈 줄로 돌려준다. 그것은 같은 파일이라는 뜻이 아니다.
	var first := FileAccess.open(one, FileAccess.READ)
	var second := FileAccess.open(two, FileAccess.READ)
	if first == null or second == null or first.get_length() != second.get_length():
		return false
	var length := first.get_length()
	if length == 0:
		return true
	var bytes := first.get_buffer(length)
	return bytes.size() == length and bytes == second.get_buffer(length)


## 베껴서 다시 읽어 보고, 같을 때만 제자리에 놓는다. 놓은 것도 다시 읽어 본다.
func _move_in(from: String, to: String) -> bool:
	if to.is_empty():
		return false
	var fresh := to + ".new"
	if _copy(from, fresh) == OK and _same(from, fresh) and _rename(fresh, to) == OK and _same(from, to):
		return true
	_remove(fresh)
	return false


func _read(target: String) -> Dictionary:
	if not FileAccess.file_exists(target):
		return _loaded(false, "NO_SAVE", Say.t("저장 파일이 없어요."))
	var parsed: Dictionary = JsonUtil.read(target)
	if parsed.get("code") == "READ_FAILED":
		return _loaded(false, "READ_FAILED", Say.t("지금은 이 여행을 열 수 없어요. 잠시 뒤에 다시 해 봐요."))
	if not parsed["ok"] or not parsed["data"] is Dictionary:
		return _loaded(false, "CORRUPT", Say.t("저장 파일이 망가져서 읽을 수 없어요."))
	var data: Dictionary = parsed["data"]
	var version: Variant = data.get("schema_version")
	if typeof(version) == TYPE_INT and version > Schema.VERSION:
		return _loaded(false, "FUTURE_SCHEMA",
				Say.t("더 새로운 판(스키마 %d)에서 만든 저장 파일이라 열 수 없어요. 파일은 그대로 두었어요.") % version)
	var migrated := false
	if typeof(version) == TYPE_INT and version == 2:
		data = Schema.migrate_v2(data)
		migrated = true
		version = data["schema_version"]
	if typeof(version) == TYPE_INT and version < Schema.VERSION:
		return _loaded(false, "OLD_SCHEMA", Say.t("너무 오래된 판(스키마 %d)의 저장 파일이라 열 수 없어요.") % version)
	var state: Dictionary = Schema.normalize(data)
	if not Schema.is_valid(state) or (not _heroes.is_empty() and state["hero"] not in _heroes) or not _known_ship(state["ship"]):
		return _loaded(false, "CORRUPT", Say.t("저장 파일의 내용이 올바르지 않아요."))
	var result := _loaded(true, "OK", Say.t("불러왔어요."), state)
	result["migrated"] = migrated
	return result


func _rename(from: String, to: String) -> Error:
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(from), ProjectSettings.globalize_path(to))


func _copy(from: String, to: String) -> Error:
	return DirAccess.copy_absolute(ProjectSettings.globalize_path(from), ProjectSettings.globalize_path(to))


## 지우고, 정말 없어졌는지 돌려준다
func _remove(target: String) -> bool:
	if FileAccess.file_exists(target):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(target))
	return not FileAccess.file_exists(target)


func _result(ok: bool, code: String, message: String) -> Dictionary:
	return {"ok": ok, "code": code, "message": message}


func _loaded(ok: bool, code: String, message: String, state: Dictionary = {}) -> Dictionary:
	return {"ok": ok, "code": code, "message": message, "state": state, "backup_available": false}
