extends RefCounted
## JSON 저장소. 임시 파일에 쓰고 → 다시 읽어 검증하고 → 기존 정상 파일을 백업으로 베낀 뒤, 임시 파일의 이름을 바꿔 덮어쓴다.
## 저장 파일이 없는 순간을 두지 않는다. 휴대폰의 저장 장치는 '있던 파일을 덮어쓰는 이름 바꾸기'라야 내용부터 적어 두므로,
## 배터리가 갑자기 나가도 앞의 저장이나 새 저장이 온전히 남는다(빈 파일이 되지 않는다).
## 저장에 실패하면 기존 파일을 그대로 둔다. 미래 스키마 파일은 덮어쓰지 않고 오류로 알린다.
## 새 여행을 시작할 때 하던 여행은 지우지 않고 보관함(지난 여행)으로 옮긴다. 저절로 저장할 때 밀려나는 예비 저장과는 다른 파일이다.

const Say := preload("res://src/core/say.gd")
const Schema := preload("res://src/contracts/schema.gd")
const JsonUtil := preload("res://src/core/json_util.gd")
const DEFAULT_PATH := "user://save_v3.json"
# 예전 저장. 읽기만 하고 고치거나 지우지 않는다.
const LEGACY_PATH := "user://save_v2.json"
const SHELF := 3                   ## 보관함에 두는 지난 여행의 수

var path: String
var backup_path: String
var temp_path: String


func _init(save_path: String = DEFAULT_PATH) -> void:
	path = save_path
	backup_path = save_path + ".bak"
	temp_path = save_path + ".tmp"


func has_save() -> bool:
	return FileAccess.file_exists(path) or FileAccess.file_exists(backup_path) or _has_legacy()


## 기본 저장 자리를 쓸 때만 예전 판(v2)의 저장을 찾아본다.
func _has_legacy() -> bool:
	return path == DEFAULT_PATH and FileAccess.file_exists(LEGACY_PATH)


func has_backup() -> bool:
	return FileAccess.file_exists(backup_path)


## {ok, code, message}
func save(state: Dictionary) -> Dictionary:
	var problem: String = Schema.validate_state(state)
	if not problem.is_empty():
		return _result(false, "INVALID_STATE", Say.t("지금은 저장할 수 없어요: %s") % problem)
	var existing := _read(path)
	if existing["code"] == "FUTURE_SCHEMA":
		return _result(false, "FUTURE_SCHEMA", Say.t("더 새로운 판의 저장 파일이 있어 덮어쓰지 않았어요."))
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
	if existing["ok"]:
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


## {ok, code, message, state, backup_available, migrated}
func load_state() -> Dictionary:
	var loaded := _read(path)
	if loaded["code"] == "NO_SAVE" and _has_legacy() and not has_backup():
		loaded = _read(LEGACY_PATH)
	loaded["backup_available"] = false
	if not loaded["ok"] and loaded["code"] != "FUTURE_SCHEMA":
		loaded["backup_available"] = _read(backup_path)["ok"]
		if loaded["code"] == "NO_SAVE" and loaded["backup_available"]:
			loaded["code"] = "CORRUPT"
			loaded["message"] = Say.t("저장 파일은 없지만 예비 저장이 남아 있어요.")
	return loaded


func load_backup() -> Dictionary:
	var loaded := _read(backup_path)
	loaded["backup_available"] = false
	if not loaded["ok"] and loaded["code"] == "NO_SAVE":
		loaded["message"] = Say.t("예비 저장이 없어요.")
	return loaded


## 시험이 저만의 저장 자리를 비울 때만 쓴다.
func delete_all() -> void:
	for target: String in [path, backup_path, temp_path]:
		_remove(target)
	for number: int in range(SHELF):
		_remove(shelf_path(number))


# ───────────────────────── 지난 여행 ─────────────────────────

func shelf_path(number: int) -> String:
	return "%s.trip%d.json" % [path.get_basename(), number + 1]


## 보관할 만한 여행인가. 아직 아무도 만나지 않은 여행은 자리를 차지하지 않는다.
static func worth(state: Dictionary) -> bool:
	return not state.is_empty() and (int(state["mail"]) > 0 or state["discovered"].size() > 1
			or state["bonds"].values().any(func(bond: Dictionary) -> bool: return not bond["greeted"].is_empty()))


## 얼마나 멀리 온 여행인가. 견줄 때만 쓴다.
static func _far(state: Dictionary) -> int:
	return int(state["mail"]) * 1000 + state["discovered"].size() if not state.is_empty() else 1 << 40


## 지금 이어서 할 여행. 읽을 수 없으면 빈 사전.
func current() -> Dictionary:
	return _read(_best())["state"]


## 읽을 수 있는 가장 새로운 저장의 자리. 새 판에서 만든 것은 열지는 못해도 지킨다.
func _best() -> String:
	for target: String in [path, backup_path]:
		if _read(target)["code"] in ["OK", "FUTURE_SCHEMA"]:
			return target
	return LEGACY_PATH if _has_legacy() and not FileAccess.file_exists(path) and not has_backup() else path


## 보관한 여행들 [{number, state, at}]. 나중에 넣은 것이 앞이다. 읽을 수 없는 것은 state 가 비어 있다.
func shelf() -> Array:
	var out: Array = []
	for number: int in range(SHELF):
		if FileAccess.file_exists(shelf_path(number)):
			out.append({"number": number, "state": _read(shelf_path(number))["state"], "at": FileAccess.get_modified_time(shelf_path(number))})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["at"] > b["at"] or (a["at"] == b["at"] and a["number"] > b["number"]))
	return out


## 지금 여행을 넣으면 자리를 내줄 여행 {number, state, at}. 빈자리가 있으면 빈 사전. 편지를 가장 적게 전한 것이 나간다.
func pushed_out() -> Dictionary:
	var kept := shelf()
	if kept.size() < SHELF:
		return {}
	var out: Dictionary = kept[0]
	for one: Dictionary in kept:
		if _far(one["state"]) <= _far(out["state"]):
			out = one
	return out


## 이 자리의 저장을 새 여행이나 꺼낸 여행으로 덮어도 되는가. 아니면 보관함에 넣는다.
func _precious(target: String) -> bool:
	var found := _read(target)
	return found["code"] == "FUTURE_SCHEMA" or worth(found["state"])


## 하던 여행을 보관함으로 옮긴다. 옮긴 것을 다시 읽어 본 다음에야 있던 자리를 비운다. {ok, code, message}
func put_away() -> Dictionary:
	var from := _best()
	if _precious(from):
		var out := pushed_out()
		var number: int = out["number"] if not out.is_empty() else range(SHELF).filter(func(free: int) -> bool: return not FileAccess.file_exists(shelf_path(free)))[0]
		if not _move_in(from, shelf_path(number)):
			return _result(false, "WRITE_FAILED", Say.t("하던 여행을 보관하지 못했어요. 새로 시작하지 않고 그대로 두었어요."))
	_remove(path)
	_remove(backup_path)
	return _result(true, "OK", "")


## 보관한 여행을 꺼내고, 하던 여행은 그 자리에 넣는다. {ok, code, message}
func take_out(number: int) -> Dictionary:
	var seat := shelf_path(number)
	var from := _best()
	var swaps := _precious(from)
	var aside := seat + ".old"
	var failed := _result(false, "WRITE_FAILED", Say.t("여행을 꺼내지 못했어요. 하던 여행은 그대로 있어요."))
	if not _read(seat)["ok"] or (swaps and not _move_in(from, aside)) or not _move_in(seat, path):
		_remove(aside)
		return failed
	_copy(path, backup_path)
	if swaps:
		_rename(aside, seat)
	else:
		_remove(seat)
	return _result(true, "OK", "")


## 베껴서 다시 읽어 보고, 같을 때만 제자리에 놓는다.
func _move_in(from: String, to: String) -> bool:
	var fresh := to + ".new"
	if _copy(from, fresh) == OK and FileAccess.get_file_as_bytes(fresh) == FileAccess.get_file_as_bytes(from) and _rename(fresh, to) == OK:
		return true
	_remove(fresh)
	return false


func _read(target: String) -> Dictionary:
	if not FileAccess.file_exists(target):
		return _loaded(false, "NO_SAVE", Say.t("저장 파일이 없어요."))
	var parsed: Dictionary = JsonUtil.read(target)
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
	if not Schema.is_valid(state):
		return _loaded(false, "CORRUPT", Say.t("저장 파일의 내용이 올바르지 않아요."))
	var result := _loaded(true, "OK", Say.t("불러왔어요."), state)
	result["migrated"] = migrated
	return result


func _rename(from: String, to: String) -> Error:
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(from), ProjectSettings.globalize_path(to))


func _copy(from: String, to: String) -> Error:
	return DirAccess.copy_absolute(ProjectSettings.globalize_path(from), ProjectSettings.globalize_path(to))


func _remove(target: String) -> void:
	if FileAccess.file_exists(target):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(target))


func _result(ok: bool, code: String, message: String) -> Dictionary:
	return {"ok": ok, "code": code, "message": message}


func _loaded(ok: bool, code: String, message: String, state: Dictionary = {}) -> Dictionary:
	return {"ok": ok, "code": code, "message": message, "state": state, "backup_available": false}
