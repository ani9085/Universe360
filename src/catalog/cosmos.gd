extends RefCounted
## 태양계 바깥의 실측 지도 자료(data/cosmos/). 읽기 전용이고 한 번만 읽어 함께 쓴다.
## 좌표는 태양을 원점으로 한 은하 직교 좌표: x 은하 중심 쪽, y 은하가 도는 쪽, z 은하 북극 쪽. 단위는 광년(은하 지도는 백만 광년).

const Say := preload("res://src/core/say.gd")


const FOLDER := "res://data/cosmos/"

static var _facts: Dictionary = {}
static var _hosts: Array = []
static var _facilities: Array = []
static var _clusters: Dictionary = {}
static var _galaxies: PackedFloat32Array = PackedFloat32Array()


static func facts() -> Dictionary:
	if _facts.is_empty():
		_facts = _read("cosmos.json")
	return _facts


static func count(key: String) -> int:
	return int(facts().get("counts", {}).get(key, 0))


## 황도 직교 좌표(ephemeris 의 별 위치) → 은하 직교 좌표
static func from_ecliptic(value: PackedFloat64Array) -> Vector3:
	var rows: Array = facts().get("ecliptic_to_galactic", [])
	if value.size() < 3 or rows.size() < 3:
		return Vector3.ZERO
	var out: Array = [0.0, 0.0, 0.0]
	for row: int in range(3):
		for column: int in range(3):
			out[row] += float(rows[row][column]) * value[column]
	return Vector3(out[0], out[1], out[2])


static func vector(xyz: Array) -> Vector3:
	return Vector3(float(xyz[0]), float(xyz[1]), float(xyz[2]))


static func landmarks(level: String) -> Array:
	return (facts().get("landmarks", []) as Array).filter(func(mark: Dictionary) -> bool: return mark["level"] == level)


static func constellations() -> Array:
	return facts().get("constellations", [])


## 별자리를 부르는 이름. 북두칠성은 큰곰자리의 일부라서 '자리'를 붙이지 않는다.
static func called(made: Dictionary) -> String:
	return made["name"] if Say.tongue != "ko" or str(made["name"]).ends_with("성") else "%s자리" % made["name"]


## 행성을 거느린 별. 칸의 뜻은 src/catalog/exo_catalog.gd 의 enum 에 있다. 가까운 별부터.
static func hosts() -> Array:
	if _hosts.is_empty():
		var made := _read("hosts.json")
		_hosts = made.get("stars", [])
		_facilities = made.get("facilities", [])
	return _hosts


## 행성을 찾은 망원경과 천문대의 이름들
static func facilities() -> Array:
	hosts()
	return _facilities


## 우체국 길이 이미 닿아 있는 별. 지도에서 고르면 그곳의 종이를 편다. 이름(hosts) → 갈 곳(catalog)
const POSTED := {"Proxima Cen": "proxima.b", "tau Cet": "tauceti.isle", "TRAPPIST-1": "trappist1.e", "Kepler-16": "kepler16.moon", "PSR B1257+12": "psr1257.c"}


## {"globular": [...], "open": [...]}  항목은 [이름, [x, y, z], 나이의 로그]
static func clusters() -> Dictionary:
	if _clusters.is_empty():
		_clusters = _read("clusters.json")
	return _clusters


## 은하마다 네 수: x, y, z(백만 광년), 밝기(K 등급)
static func galaxies() -> PackedFloat32Array:
	if _galaxies.is_empty():
		var file := FileAccess.open(FOLDER + "galaxies.bin", FileAccess.READ)
		if file != null:
			_galaxies = file.get_buffer(file.get_length()).to_float32_array()
		else:
			push_error("은하 자료를 읽지 못했습니다.")
	return _galaxies


const TOLD: Array = ["cosmos.json"]          ## 화면에 나오는 우리말 글이 든 자료


static func _read(name: String) -> Dictionary:
	var file := FileAccess.open(FOLDER + name, FileAccess.READ)
	if file == null:
		push_error("우주 지도 자료를 읽지 못했습니다: %s" % name)
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		return Say.over(parsed) if name in TOLD else parsed
	return {}
