extends RefCounted
## 천체 카탈로그(data/catalog/bodies.json). 실제 관측·모델 수치와 그 출처를 제공한다.
## 계약: get_body(id) -> Dictionary, list_bodies(parent_id) -> Array

##
## 다른 별의 진짜 행성 6천여 곳은 따로 있는 자료(exo_catalog.gd)에서, 처음 찾을 때 그 별의 식구만 꺼내 온다.
## ids() 와 list_bodies() 는 손으로 정리한 천체만 돌려준다.

const Say := preload("res://src/core/say.gd")
const JsonUtil := preload("res://src/core/json_util.gd")
const Exo := preload("res://src/catalog/exo_catalog.gd")
const Own := preload("res://src/content/own_world.gd")
const Maker := preload("res://src/content/maker.gd")
const DEFAULT_PATH := "res://data/catalog/bodies.json"
const STATUSES: Array = ["observed", "modelled", "generated"]
const KINDS: Array = ["star", "planet", "moon", "dwarf", "pulsar", "blackhole", "galaxy", "imagined"]
const NUMERIC_FIELDS: Array = ["radius_km", "orbit_radius_km", "distance_ly", "mass_kg"]
const STATUS_KO := {"observed": "관측값", "modelled": "모델·파생값", "generated": "게임 설정"}

var errors: Array = []
var _bodies: Dictionary = {}
var _order: Array = []
var _sources: Dictionary = {}
var _constants: Dictionary = {}
var _guests: Dictionary = {}     ## 별의 id → 자료에서 꺼내 온 식구 id 들


static func load_default() -> RefCounted:
	return load_from(DEFAULT_PATH)


static func load_from(path: String) -> RefCounted:
	var catalog: RefCounted = new()
	var loaded: Dictionary = JsonUtil.read(path)
	if not loaded["ok"] or not loaded["data"] is Dictionary:
		catalog.errors.append(loaded["error"] if not loaded["ok"] else Say.t("카탈로그 형식이 올바르지 않습니다."))
		push_error("catalog: %s" % catalog.errors[0])
		return catalog
	catalog.load_data(loaded["data"])
	return catalog


func load_data(data: Dictionary) -> void:
	_bodies.clear()
	_order.clear()
	_guests.clear()
	_sources = data.get("sources", {})
	_constants = data.get("constants", {})
	for body: Variant in data.get("bodies", []):
		if body is Dictionary and body.get("id") is String and not _bodies.has(body["id"]):
			_bodies[body["id"]] = body
			_order.append(body["id"])
		else:
			errors.append(Say.t("ID 가 없거나 중복된 천체가 있습니다."))
	errors.append_array(validate())


func has_body(id: Variant) -> bool:
	return id is String and _find(id)


## 아직 꺼내지 않은 외계행성이나 별이면 그 식구를 꺼내 온다. 있으면 참.
func _find(id: String) -> bool:
	if _bodies.has(id):
		return true
	if id == Maker.PLACE:
		_bodies[id] = Maker.body()          # 목록(ids, list_bodies)에는 나오지 않는다
		return true
	if Own.is_own(id):
		return Own.has(id)
	if not id.begins_with(Exo.PLANET) and not id.begins_with(Exo.STAR):
		return false
	var at := Exo.host_index(id)
	if at < 0:
		return false
	_open_family(at)
	return _bodies.has(id)


func _open_family(at: int) -> void:
	var root: String = Exo.star_id(Exo.Cosmos.hosts()[at][Exo.HOST_NAME])
	if _guests.has(root):
		return
	_guests[root] = []
	for body: Dictionary in Exo.family_bodies(at):
		_bodies[body["id"]] = body
		_guests[root].append(body["id"])


## 천체 정보의 사본. 없는 ID 는 빈 사전.
func get_body(id: String) -> Dictionary:
	if not _find(id):
		return {}
	return _of(id).duplicate(true)


## 내 별의 식구는 언제든 다시 빚을 수 있어서 여기에 담아 두지 않는다.
func _of(id: String) -> Dictionary:
	return Own.body(id) if Own.is_own(id) else _bodies[id]


## parent_id 바로 아래 천체들. 최상위(태양·인근 항성)는 빈 문자열로 조회한다.
func list_bodies(parent_id: String = "") -> Array:
	var result: Array = []
	for id: String in _order:
		var parent: Variant = _bodies[id].get("parent_id")
		if (parent == null and parent_id.is_empty()) or (parent is String and parent == parent_id):
			result.append(_bodies[id].duplicate(true))
	return result


func ids() -> Array:
	return _order.duplicate()


## 이 천체가 속한 계의 뿌리(태양계면 "sol", 블랙홀·은하는 자기 자신).
func system_of(id: String) -> String:
	var current := id
	for _depth: int in range(8):
		if not _find(current):
			return ""
		var parent: Variant = _of(current).get("parent_id")
		if parent == null:
			return current
		current = parent
	return current


## 한 계에 속한 모든 천체 id (뿌리 포함, 카탈로그 순서).
func system_bodies(root_id: String) -> Array:
	if root_id == Own.STAR:
		return Own.family()
	var own := _order.filter(func(id: String) -> bool: return system_of(id) == root_id)
	if root_id.begins_with(Exo.STAR):
		_find(root_id)
	elif root_id in Exo.ROOTS.values():
		_open_family(Exo.host_index(root_id))
	return own + _guests.get(root_id, [])


## 태양에서 이 천체가 속한 계까지의 거리(광년). 태양계 안은 0.
func distance_ly(id: String) -> float:
	var root := system_of(id)
	if root.is_empty():
		return 0.0
	var value: Variant = _of(root).get("distance_ly")
	return 0.0 if value == null else float(value)


func is_imagined(id: String) -> bool:
	return _find(id) and _bodies.has(id) and _bodies[id].get("kind") == "imagined"


func display_name(id: String) -> String:
	if not _find(id):
		return id
	return str(_of(id).get("name", id))


func short_name(id: String) -> String:
	if not _find(id):
		return id
	return str(_of(id).get("name_ko", _of(id).get("name", id)))


func constants() -> Dictionary:
	return _constants.duplicate(true)


func source(key: String) -> Dictionary:
	return _sources.get(key, {}).duplicate(true)


## 천체의 특정 필드가 어디서 왔는지. 기록이 없으면 빈 사전.
func provenance(id: String, field: String) -> Dictionary:
	if not _find(id):
		return {}
	var key: Variant = _of(id).get("provenance", {}).get(field)
	if not key is String or not _sources.has(key):
		return {}
	var record: Dictionary = _sources[key].duplicate(true)
	record["key"] = key
	return record


static func status_label(status: String) -> String:
	return Say.t(STATUS_KO.get(status, status))


## 데이터 무결성 검사. 문제 설명 목록을 돌려준다(비어 있으면 정상).
func validate() -> Array:
	var problems: Array = []
	for key: Variant in _sources:
		var record: Variant = _sources[key]
		if not record is Dictionary:
			problems.append(Say.t("출처 %s 형식 오류") % key)
			continue
		if record.get("data_status") not in STATUSES:
			problems.append(Say.t("출처 %s: data_status 가 올바르지 않습니다.") % key)
		for field: String in ["source_url", "retrieved_at", "epoch", "license_note"]:
			if not record.has(field):
				problems.append(Say.t("출처 %s: %s 필드가 없습니다.") % [key, field])
		if not record.get("license_note") is String or str(record.get("license_note")).is_empty():
			problems.append(Say.t("출처 %s: license_note 가 비어 있습니다.") % key)
		if record.get("data_status") != "generated" and not record.get("source_url") is String:
			problems.append(Say.t("출처 %s: 관측·모델 자료에 source_url 이 없습니다.") % key)
	for id: String in _order:
		problems.append_array(problems_of(id))
	return problems


## 천체 하나의 문제들
func problems_of(id: String) -> Array:
	var problems: Array = []
	if not _find(id):
		return [Say.t("%s: 천체가 없습니다.") % id]
	for body: Dictionary in [_of(id)]:
		var parent: Variant = body.get("parent_id")
		if parent != null and not _find(parent):
			problems.append(Say.t("%s: 부모 %s 가 없습니다.") % [id, parent])
		if not body.get("name") is String or str(body.get("name")).is_empty():
			problems.append(Say.t("%s: name 이 없습니다.") % id)
		if body.get("kind") not in KINDS:
			problems.append(Say.t("%s: kind 가 올바르지 않습니다.") % id)
		if typeof(body.get("landable")) != TYPE_BOOL:
			problems.append(Say.t("%s: landable 이 불리언이 아닙니다.") % id)
		var provenance_map: Variant = body.get("provenance")
		if not provenance_map is Dictionary:
			problems.append(Say.t("%s: provenance 가 없습니다.") % id)
			continue
		for field: Variant in provenance_map:
			if not _sources.has(provenance_map[field]):
				problems.append(Say.t("%s: %s 의 출처 %s 가 없습니다.") % [id, field, provenance_map[field]])
		if not provenance_map.has("landable"):
			problems.append(Say.t("%s: landable 의 출처가 없습니다.") % id)
		for field: String in NUMERIC_FIELDS:
			if not body.has(field) and field != "mass_kg":
				problems.append(Say.t("%s: %s 필드가 없습니다.") % [id, field])
				continue
			var number: Variant = body.get(field)
			if number == null:
				continue
			if typeof(number) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(number)) or float(number) <= 0.0:
				problems.append(Say.t("%s: %s 가 양수가 아닙니다.") % [id, field])
			elif not provenance_map.has(field):
				problems.append(Say.t("%s: %s 의 출처가 없습니다.") % [id, field])
	return problems
