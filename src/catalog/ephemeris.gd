extends RefCounted
## 단순 궤도 모델. 카탈로그의 궤도 요소로 주어진 시각의 위치를 계산한다(정밀 천체력 아님).
##  - 행성: JPL "Approximate Positions of the Planets" Table 1 의 케플러 요소와 세기당 변화율
##  - 달: JPL 위성 평균 요소 + 근점·교점 세차 주기
##  - 위성·왜행성·외계 행성: 한 시점의 타원 궤도(kepler_fixed)를 그대로 이어 쓴다
##  - 다른 별·블랙홀·은하: 적경·적위와 거리에서 구한 고정 위치
## 좌표는 J2000 평균 황도 기준, 그 계의 뿌리 천체(태양계면 태양) 중심 직교좌표(km)이며 64비트 float 배열로 다룬다.
## 화면 표시 전용이며 게임 시뮬레이션 상태에는 쓰지 않는다.

const Cosmos := preload("res://src/catalog/cosmos.gd")
const Own := preload("res://src/content/own_world.gd")
const J2000_JD := 2451545.0
const DAYS_PER_CENTURY := 36525.0
const DAYS_PER_YEAR := 365.25

var _catalog: RefCounted
var _au_km := 149597870.7
var _obliquity_rad := deg_to_rad(23.43929111)
var _elements: Dictionary = {}
var _own_turn := -1              ## 내 별을 다시 빚으면 궤도도 다시 읽는다


func _init(catalog: RefCounted) -> void:
	_catalog = catalog
	var constants: Dictionary = catalog.constants()
	_au_km = float(constants.get("au_km", _au_km))
	_obliquity_rad = deg_to_rad(float(constants.get("obliquity_deg", 23.43929111)))
	for id: String in catalog.ids():
		var body: Dictionary = catalog.get_body(id)
		if body.get("elements") is Dictionary:
			_elements[id] = {"parent_id": body.get("parent_id"), "elements": body["elements"]}


func au_km() -> float:
	return _au_km


## 궤도 요소가 있는지. 외계행성은 처음 물어볼 때 카탈로그에서 꺼내 온다.
func _known(body_id: String) -> bool:
	var own: bool = Own.is_own(body_id)
	if own and _own_turn != Own.turn:
		_own_turn = Own.turn
		for id: String in [Own.PLANET] + Own.MOONS:
			_elements.erase(id)
	if _elements.has(body_id):
		return true
	if not own and not body_id.begins_with("exo:"):
		return false
	var body: Dictionary = _catalog.get_body(body_id)
	if not body.get("elements") is Dictionary:
		return false
	_elements[body_id] = {"parent_id": body.get("parent_id"), "elements": body["elements"]}
	return true


## 궤도 모델로 위치를 낼 수 있는 태양계 천체인지.
func has_position(body_id: String) -> bool:
	return _known(body_id) or (_catalog.has_body(body_id) and _catalog.system_of(body_id) == body_id)


## 그 계의 중심에서 본 황도 좌표(km). 계산할 수 없으면 빈 배열.
func position_km(body_id: String, jd: float) -> PackedFloat64Array:
	if not _known(body_id):
		return PackedFloat64Array([0.0, 0.0, 0.0]) if has_position(body_id) else PackedFloat64Array()
	var relative := relative_position_km(body_id, jd)
	var parent_id: Variant = _elements[body_id]["parent_id"]
	if parent_id == null or not _elements.has(parent_id):
		return relative
	var parent := position_km(parent_id, jd)
	if parent.is_empty():
		return PackedFloat64Array()
	return PackedFloat64Array([parent[0] + relative[0], parent[1] + relative[1], parent[2] + relative[2]])


## 부모 천체 기준 위치(km).
func relative_position_km(body_id: String, jd: float) -> PackedFloat64Array:
	if not _known(body_id):
		return PackedFloat64Array()
	var elements: Dictionary = _elements[body_id]["elements"]
	var kepler := _kepler_at(elements, jd)
	return _orbital_to_ecliptic(kepler, kepler["mean_anomaly"])


## 같은 계에 있는 두 천체 사이의 거리(km). 계산할 수 없으면 -1.
func distance_km(from_id: String, to_id: String, jd: float) -> float:
	if _catalog.system_of(from_id) != _catalog.system_of(to_id):
		return -1.0
	var a := position_km(from_id, jd)
	var b := position_km(to_id, jd)
	if a.is_empty() or b.is_empty():
		return -1.0
	var dx := a[0] - b[0]
	var dy := a[1] - b[1]
	var dz := a[2] - b[2]
	return sqrt(dx * dx + dy * dy + dz * dz)


## 주어진 시각의 접촉 궤도를 count 개의 점으로 샘플링한다(부모 기준 km). 궤도선 그리기용.
func orbit_points_km(body_id: String, jd: float, count: int) -> Array:
	var points: Array = []
	if not _known(body_id):
		return points
	var kepler := _kepler_at(_elements[body_id]["elements"], jd)
	for index: int in range(count):
		points.append(_orbital_to_ecliptic(kepler, TAU * index / count))
	return points


## 다른 별·블랙홀·은하의 황도 좌표 단위 방향 벡터. 위치 정보가 없으면 빈 배열.
func star_direction(body_id: String) -> PackedFloat64Array:
	var body: Dictionary = _catalog.get_body(body_id)
	if body.has("galactic_ly"):
		return _from_galactic(body["galactic_ly"])
	if body.is_empty() or body.get("ra_deg") == null or body.get("dec_deg") == null:
		return PackedFloat64Array()
	var ra := deg_to_rad(float(body["ra_deg"]))
	var dec := deg_to_rad(float(body["dec_deg"]))
	var x := cos(dec) * cos(ra)
	var y := cos(dec) * sin(ra)
	var z := sin(dec)
	var cos_e := cos(_obliquity_rad)
	var sin_e := sin(_obliquity_rad)
	return PackedFloat64Array([x, y * cos_e + z * sin_e, -y * sin_e + z * cos_e])


## 은하 좌표로 적힌 자리(별 지도 자료) → 황도 좌표 단위 방향 벡터
static func _from_galactic(place: Array) -> PackedFloat64Array:
	var rows: Array = Cosmos.facts()["ecliptic_to_galactic"]
	var out := PackedFloat64Array([0.0, 0.0, 0.0])
	var far := 0.0
	for column: int in range(3):
		for row: int in range(3):
			out[column] += float(rows[row][column]) * float(place[row])
		far += out[column] * out[column]
	far = sqrt(far)
	for column: int in range(3):
		out[column] /= far
	return out


## 다른 계의 태양 기준 위치(광년).
func star_position_ly(body_id: String) -> PackedFloat64Array:
	var direction := star_direction(body_id)
	var body: Dictionary = _catalog.get_body(body_id)
	if direction.is_empty() or body.get("distance_ly") == null:
		return PackedFloat64Array()
	var distance := float(body["distance_ly"])
	return PackedFloat64Array([direction[0] * distance, direction[1] * distance, direction[2] * distance])


## 두 천체 사이의 거리(광년). 같은 계 안이면 km 에서 환산한다. 모르면 -1.
func distance_ly(from_id: String, to_id: String, jd: float) -> float:
	var from_root: String = _catalog.system_of(from_id)
	var to_root: String = _catalog.system_of(to_id)
	if from_root == to_root:
		var km := distance_km(from_id, to_id, jd)
		return -1.0 if km < 0.0 else km / float(_catalog.constants().get("light_year_km", 9.4607304725808e12))
	var a := PackedFloat64Array([0.0, 0.0, 0.0]) if from_root == "sol" else star_position_ly(from_root)
	var b := PackedFloat64Array([0.0, 0.0, 0.0]) if to_root == "sol" else star_position_ly(to_root)
	if a.is_empty() or b.is_empty():
		return -1.0
	return sqrt(pow(a[0] - b[0], 2.0) + pow(a[1] - b[1], 2.0) + pow(a[2] - b[2], 2.0))


static func jd_to_calendar(jd: float) -> Dictionary:
	var shifted := jd + 0.5
	var z := int(floor(shifted))
	var fraction := shifted - z
	var a := z
	if z >= 2299161:
		var alpha := int(floor((z - 1867216.25) / 36524.25))
		a = z + 1 + alpha - int(floor(alpha / 4.0))
	var b := a + 1524
	var c := int(floor((b - 122.1) / 365.25))
	var d := int(floor(365.25 * c))
	var e := int(floor((b - d) / 30.6001))
	var day := b - d - int(floor(30.6001 * e))
	var month := e - 1 if e < 14 else e - 13
	var year := c - 4716 if month > 2 else c - 4715
	var minutes := int(round(fraction * 1440.0))
	if minutes >= 1440:
		return jd_to_calendar(floor(shifted) + 0.5 + 1.0e-6)
	return {"year": year, "month": month, "day": day, "hour": int(minutes / 60.0), "minute": minutes % 60}


static func format_date(jd: float) -> String:
	var date := jd_to_calendar(jd)
	return "%04d-%02d-%02d %02d:%02d" % [date["year"], date["month"], date["day"], date["hour"], date["minute"]]


func _kepler_at(elements: Dictionary, jd: float) -> Dictionary:
	match elements.get("model"):
		"jpl_sat_mean_elements":
			return _satellite_kepler(elements, jd)
		"kepler_fixed":
			return _fixed_kepler(elements, jd)
	return _planet_kepler(elements, jd)


func _planet_kepler(elements: Dictionary, jd: float) -> Dictionary:
	var centuries := (jd - float(elements.get("epoch_jd", J2000_JD))) / DAYS_PER_CENTURY
	var a := _rate(elements["a_au"], centuries) * _au_km
	var e := _rate(elements["e"], centuries)
	var inclination := deg_to_rad(_rate(elements["i_deg"], centuries))
	var mean_longitude := _rate(elements["mean_longitude_deg"], centuries)
	var long_peri := _rate(elements["long_peri_deg"], centuries)
	var long_node := _rate(elements["long_node_deg"], centuries)
	return {
		"a": a, "e": e, "i": inclination,
		"arg_peri": deg_to_rad(long_peri - long_node), "node": deg_to_rad(long_node),
		"mean_anomaly": deg_to_rad(fposmod(mean_longitude - long_peri + 180.0, 360.0) - 180.0),
	}


func _fixed_kepler(elements: Dictionary, jd: float) -> Dictionary:
	var days := jd - float(elements["epoch_jd"])
	var mean_anomaly := float(elements["mean_anomaly_deg"]) + 360.0 * days / float(elements["period_days"])
	return {
		"a": float(elements["a_km"]), "e": float(elements["e"]), "i": deg_to_rad(float(elements["i_deg"])),
		"arg_peri": deg_to_rad(float(elements["arg_peri_deg"])), "node": deg_to_rad(float(elements["node_deg"])),
		"mean_anomaly": deg_to_rad(fposmod(mean_anomaly + 180.0, 360.0) - 180.0),
	}


func _satellite_kepler(elements: Dictionary, jd: float) -> Dictionary:
	var days := jd - float(elements.get("epoch_jd", J2000_JD))
	var years := days / DAYS_PER_YEAR
	var period := float(elements["period_days"])
	var apsis_period := float(elements.get("apsis_period_yr", 0.0))
	var node_period := float(elements.get("node_period_yr", 0.0))
	var arg_peri := float(elements["arg_peri_deg"])
	var node := float(elements["node_deg"])
	# 근점 인수는 순행, 승교점은 역행한다(달의 평균 운동).
	var apsis_shift := 360.0 * years / apsis_period if apsis_period > 0.0 else 0.0
	var node_shift := -360.0 * years / node_period if node_period > 0.0 else 0.0
	arg_peri += apsis_shift
	node += node_shift
	# 공전 주기 P 는 항성 주기(평균 황경 기준)이므로, 평균 근점 이각은 근점 이동분을 빼고 진행시킨다.
	var mean_anomaly := float(elements["mean_anomaly_deg"]) + 360.0 * days / period - apsis_shift - node_shift
	return {
		"a": float(elements["a_km"]), "e": float(elements["e"]), "i": deg_to_rad(float(elements["i_deg"])),
		"arg_peri": deg_to_rad(arg_peri), "node": deg_to_rad(node),
		"mean_anomaly": deg_to_rad(fposmod(mean_anomaly + 180.0, 360.0) - 180.0),
	}


func _orbital_to_ecliptic(kepler: Dictionary, mean_anomaly: float) -> PackedFloat64Array:
	var a: float = kepler["a"]
	var e: float = kepler["e"]
	var eccentric := _solve_kepler(mean_anomaly, e)
	var px := a * (cos(eccentric) - e)
	var py := a * sqrt(1.0 - e * e) * sin(eccentric)
	var cos_w := cos(kepler["arg_peri"])
	var sin_w := sin(kepler["arg_peri"])
	var cos_n := cos(kepler["node"])
	var sin_n := sin(kepler["node"])
	var cos_i := cos(kepler["i"])
	var sin_i := sin(kepler["i"])
	return PackedFloat64Array([
		(cos_w * cos_n - sin_w * sin_n * cos_i) * px + (-sin_w * cos_n - cos_w * sin_n * cos_i) * py,
		(cos_w * sin_n + sin_w * cos_n * cos_i) * px + (-sin_w * sin_n + cos_w * cos_n * cos_i) * py,
		(sin_w * sin_i) * px + (cos_w * sin_i) * py,
	])


static func _solve_kepler(mean_anomaly: float, e: float) -> float:
	var eccentric := mean_anomaly + e * sin(mean_anomaly)
	for _iteration: int in range(12):
		var delta := (eccentric - e * sin(eccentric) - mean_anomaly) / (1.0 - e * cos(eccentric))
		eccentric -= delta
		if absf(delta) < 1.0e-12:
			break
	return eccentric


static func _rate(pair: Variant, centuries: float) -> float:
	if pair is Array and pair.size() >= 2:
		return float(pair[0]) + float(pair[1]) * centuries
	return float(pair)
