extends RefCounted
## 지구의 한 도시에서 올려다본 진짜 하늘. 시각(유닉스 초)과 도시의 자리를 받아 해·달·행성·별이 어느 쪽 얼마나 높이 있는지 셈한다.
##  - 행성: ephemeris.gd 의 궤도 요소(JPL 어림식)를 지구에서 본 방향으로 바꾼다
##  - 해와 달: 천문연감(Astronomical Almanac)의 어림식. 해 0.01도, 달 0.3도쯤
##  - 별: 카탈로그의 적경·적위(J2000)
## 그날의 세차를 더하고, 공기가 빛을 굽히는 것은 셈하지 않는다(지평선에서 0.6도, 10도 위에서는 0.1도).
## 시계를 보지 않는다. 시각은 화면이 wall_clock.gd 에서 읽어 넘긴다. 게임의 상태에는 쓰지 않는다.

const Cosmos := preload("res://src/catalog/cosmos.gd")
const EPOCH := 2440587.5                 ## 1970년 1월 1일의 율리우스일
const J2000 := 2451545.0
const PRECESSION := 1.396971             ## 세차(도, 100년에)

const MOON := "sol.earth.moon"
const DUSK := -3.0                       ## 해가 이만큼 지면 밤이 시작된 것으로 친다(도)
const LOW := 10.0                        ## 집과 나무에 가리지 않을 높이(도)
const STEP := 300                        ## 하룻밤을 훑는 걸음(초)

## 맨눈에 보이는 이웃들. dark: 해가 지평선 아래로 이만큼 내려가야 보인다(도)
const PLANETS := {"sol.earth.moon": 3.0, "sol.venus": 4.0, "sol.jupiter": 6.0, "sol.mars": 8.0, "sol.saturn": 8.0, "sol.mercury": 7.0}
const STARS := {"sirius.isle": 6.0, "vega.isle": 8.0, "betelgeuse.isle": 9.0, "altair.isle": 9.0, "polaris.isle": 10.0, "pleiades.isle": 12.0, "tauceti.isle": 14.0, "andromeda.library": 16.0}

var _catalog: RefCounted
var _ephemeris: RefCounted


func _init(catalog: RefCounted, ephemeris: RefCounted) -> void:
	_catalog = catalog
	_ephemeris = ephemeris


static func jd_of(unix: float) -> float:
	return EPOCH + unix / 86400.0


static func _centuries(jd: float) -> float:
	return (jd - J2000) / 36525.0


static func obliquity(jd: float) -> float:
	return 23.439291 - 0.0130042 * _centuries(jd)


## 그리니치의 항성시(도)
static func sidereal(jd: float) -> float:
	var t := _centuries(jd)
	return fposmod(280.46061837 + 360.98564736629 * (jd - J2000) + 0.000387933 * t * t, 360.0)


## 해의 황경(도, 그날의 춘분점에서)
static func sun_longitude(jd: float) -> float:
	var days := jd - J2000
	var anomaly := deg_to_rad(fposmod(357.528 + 0.9856003 * days, 360.0))
	return fposmod(280.460 + 0.9856474 * days + 1.915 * sin(anomaly) + 0.020 * sin(2.0 * anomaly), 360.0)


## 달 {lon, lat, parallax} (도, 그날의 춘분점에서). 지구 한가운데에서 본 것
static func moon(jd: float) -> Dictionary:
	var t := _centuries(jd)
	var wave := func(at: float, speed: float) -> float: return deg_to_rad(fposmod(at + speed * t, 360.0))
	var one: float = wave.call(135.0, 477198.87)
	var two: float = wave.call(259.3, -413335.36)
	var three: float = wave.call(235.7, 890534.22)
	var four: float = wave.call(269.9, 954397.74)
	return {
		"lon": fposmod(218.32 + 481267.881 * t + 6.29 * sin(one) - 1.27 * sin(two) + 0.66 * sin(three) + 0.21 * sin(four)
				- 0.19 * sin(wave.call(357.5, 35999.05)) - 0.11 * sin(wave.call(186.5, 966404.03)), 360.0),
		"lat": 5.13 * sin(wave.call(93.3, 483202.02)) + 0.28 * sin(wave.call(228.2, 960400.89)) - 0.28 * sin(wave.call(318.3, 6003.15)) - 0.17 * sin(wave.call(217.6, -407332.21)),
		"parallax": 0.9508 + 0.0518 * cos(one) + 0.0095 * cos(two) + 0.0078 * cos(three) + 0.0028 * cos(four),
	}


## 황도 좌표(도) → 적도 좌표의 단위 벡터. 황도는 그날의 것
static func _equator(lon: float, lat: float, jd: float) -> PackedFloat64Array:
	var l := deg_to_rad(lon)
	var b := deg_to_rad(lat)
	return _tilt(cos(b) * cos(l), cos(b) * sin(l), sin(b), deg_to_rad(obliquity(jd)))


static func _tilt(x: float, y: float, z: float, by: float) -> PackedFloat64Array:
	return PackedFloat64Array([x, y * cos(by) - z * sin(by), y * sin(by) + z * cos(by)])


## 어떤 천체의 방향(그날의 적도 좌표, 단위 벡터). 해는 "sol". 모르는 것이면 빈 배열
func way(id: String, jd: float) -> PackedFloat64Array:
	if id == "sol":
		return _equator(sun_longitude(jd), 0.0, jd)
	if id == MOON:
		var found := moon(jd)
		return _equator(found["lon"], found["lat"], jd)
	if id.begins_with("sol."):
		var there: PackedFloat64Array = _ephemeris.position_km(id, jd)
		var here: PackedFloat64Array = _ephemeris.position_km("sol.earth", jd)
		if there.is_empty() or here.is_empty():
			return PackedFloat64Array()
		return _of_date(there[0] - here[0], there[1] - here[1], there[2] - here[2], jd)
	var root: String = _catalog.system_of(id) if _catalog.has_body(id) else id
	var star: PackedFloat64Array = _ephemeris.star_direction(root)
	return PackedFloat64Array() if star.is_empty() else _of_date(star[0], star[1], star[2], jd)


## J2000 황도 직교 좌표 → 그날의 적도 좌표 단위 벡터
static func _of_date(x: float, y: float, z: float, jd: float) -> PackedFloat64Array:
	var far := sqrt(x * x + y * y + z * z)
	var turn := deg_to_rad(PRECESSION * _centuries(jd))
	return _tilt((x * cos(turn) - y * sin(turn)) / far, (x * sin(turn) + y * cos(turn)) / far, z / far, deg_to_rad(obliquity(jd)))


## 은하 좌표의 별 → 그 도시의 하늘(x 동쪽, y 머리 위, z 남쪽)로 돌리는 틀
static func dome(jd: float, city: Dictionary) -> Basis:
	var rows: Array = Cosmos.facts()["ecliptic_to_galactic"]
	var out := Basis()
	for axis: int in range(3):
		# 은하 좌표의 축 하나를 황도 좌표로(돌리는 표를 뒤집어) 바꾼 다음 하늘로 옮긴다
		var turned := _of_date(float(rows[axis][0]), float(rows[axis][1]), float(rows[axis][2]), jd)
		out[axis] = _face(turned, jd, city)
	return out


static func _face(ray: PackedFloat64Array, jd: float, city: Dictionary) -> Vector3:
	var hour := deg_to_rad(sidereal(jd) + float(city["lon"]))
	var lat := deg_to_rad(float(city["lat"]))
	var ahead := ray[0] * cos(hour) + ray[1] * sin(hour)           # 자오선 쪽
	var west := ray[0] * sin(hour) - ray[1] * cos(hour)
	return Vector3(-west, ahead * cos(lat) + ray[2] * sin(lat), ahead * sin(lat) - ray[2] * cos(lat))


## 그 도시의 하늘에서 본 방향(x 동쪽, y 머리 위, z 남쪽). 달은 가까워서 서 있는 자리에 따라 낮아 보이는 만큼 내린다
func face(id: String, jd: float, city: Dictionary) -> Vector3:
	var ray := way(id, jd)
	if ray.is_empty():
		return Vector3.ZERO
	var out := _face(ray, jd, city)
	if id == MOON:
		out = (out - Vector3.UP * sin(deg_to_rad(moon(jd)["parallax"]))).normalized()
	return out


## 방향 → {az: 북쪽에서 동쪽으로 잰 각도, alt: 높이} (도)
static func spot(toward: Vector3) -> Dictionary:
	return {"az": fposmod(rad_to_deg(atan2(toward.x, -toward.z)), 360.0), "alt": rad_to_deg(asin(clampf(toward.y, -1.0, 1.0)))}


static func toward(az: float, alt: float) -> Vector3:
	var a := deg_to_rad(az)
	var h := deg_to_rad(alt)
	return Vector3(sin(a) * cos(h), sin(h), -cos(a) * cos(h))


## 달이 얼마나 찼는가 {lit: 0~1, waxing}
func phase(jd: float) -> Dictionary:
	var apart := fposmod(float(moon(jd)["lon"]) - sun_longitude(jd), 360.0)
	return {"lit": (1.0 - cos(deg_to_rad(apart))) * 0.5, "waxing": apart < 180.0, "apart": apart}


## 지금(또는 다가오는) 밤. 그 도시의 한낮에서 다음 한낮까지를 훑어 {from, to(하늘이 어두운 동안, 유닉스 초), noon, suns}
## 밤새 어두워지지 않으면 from 과 to 가 같다. 새벽이 밝은 뒤에는 오늘 밤을 돌려준다
func night(city: Dictionary, unix: float) -> Dictionary:
	var solar := jd_of(unix) + float(city["lon"]) / 360.0
	var noon := (floorf(solar) - float(city["lon"]) / 360.0 - EPOCH) * 86400.0
	var made := _one_night(city, noon)
	if unix > noon + 43200.0 and (made["to"] <= made["from"] or unix > made["to"]):
		made = _one_night(city, noon + 86400.0)
	return made


func _one_night(city: Dictionary, noon: float) -> Dictionary:
	var suns := PackedFloat32Array()
	var from := 0.0
	var to := 0.0
	for step: int in range(86400 / STEP + 1):
		var at := noon + step * STEP
		var high: float = spot(face("sol", jd_of(at), city))["alt"]
		suns.append(high)
		if step > 0 and (high < DUSK) != (suns[step - 1] < DUSK):          # 두 때 사이에서 어두워지거나 밝아졌다
			var edge := at - STEP * (high - DUSK) / (high - suns[step - 1])
			if high < DUSK:
				from = edge
			else:
				to = edge
	return {"noon": noon, "from": from, "to": to, "suns": suns}


## 그 밤에 id 가 보이는 동안들. [{from, to, best(가장 높은 때), az, alt(그때의 자리)}]. 보이지 않으면 빈 배열
func shows(id: String, made: Dictionary, city: Dictionary) -> Array:
	var out: Array = []
	var dark: float = PLANETS.get(id, STARS.get(id, 10.0))
	var suns: PackedFloat32Array = made["suns"]
	var open: Dictionary = {}
	var before := -90.0
	var ray := PackedFloat64Array()
	for step: int in range(suns.size()):
		var at: float = made["noon"] + step * STEP
		if suns[step] > -dark + 2.0:
			before = -90.0
			if not open.is_empty():
				out.append(open)
				open = {}
			continue
		# 행성은 한 시간에 0.1도도 움직이지 않으므로 방향을 한 시간마다만 새로 셈한다. 별은 하룻밤에 한 번이면 된다
		if ray.is_empty() or (step % 12 == 0 and not STARS.has(id)):
			ray = way(id, jd_of(at))
		var place := spot(face(id, jd_of(at), city) if id == MOON else _face(ray, jd_of(at), city))
		var room := minf(float(place["alt"]) - LOW, -dark - suns[step])           # 0 보다 크면 보인다
		if room >= 0.0:
			if open.is_empty():
				var cut := 0.0 if before <= -90.0 else before / (before - room)
				open = {"from": at - STEP * (1.0 - cut) if before > -90.0 else at, "to": at, "best": at, "az": place["az"], "alt": place["alt"]}
			open["to"] = at
			if place["alt"] > open["alt"]:
				open.merge({"best": at, "az": place["az"], "alt": place["alt"]}, true)
		elif not open.is_empty():
			open["to"] = at - STEP * (1.0 - before / (before - room))
			out.append(open)
			open = {}
		before = room
	if not open.is_empty():
		out.append(open)
	for one: Dictionary in out:
		one["from"] = maxf(one["from"], made["from"])
		one["to"] = minf(one["to"], made["to"])
		one["best"] = clampf(one["best"], one["from"], one["to"])
	return out.filter(func(one: Dictionary) -> bool: return one["to"] - one["from"] >= 900.0)


## 북 0, 북동 1 … 북서 7
static func quarter(az: float) -> int:
	return posmod(roundi(az / 45.0), 8)
