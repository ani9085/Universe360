extends RefCounted
## 내 별과 내 행성. 집배원이 고른 별의 빛깔, 별까지의 거리, 기울기, 달의 수로 천체 하나를 빚는다.
## 별의 온도·밝기·크기·무게는 진짜 별의 표에서 오고(docs/data-sources.md), 한 해의 길이와 온도는 물리 법칙으로 셈한다. 땅의 모습은 상상이다.
## 별이 있는 자리는 우리은하 건너편이다. 먼지에 가려 아직 아무도 목록에 적지 못한 곳이라, 진짜 별과 헷갈리지 않는다.
##
## 규칙(src/home/home.gd)은 상태의 home 을 넘겨 셈하고, 화면과 카탈로그는 show() 로 맞춰 둔 지금의 모습을 본다.

const Say := preload("res://src/core/say.gd")
const Nicknames := preload("res://src/content/nicknames.gd")

const STAR := "own"
const PLANET := "own.1"
const MOONS: Array = ["own.1.a", "own.1.b", "own.1.c"]
const PLACE: Array = [41000.0, 17500.0, 260.0]      ## 은하 직교 좌표(광년). 은하 중심(2만 7천 광년)보다 먼 쪽
const LONGEST := 14                                  ## 직접 적는 이름의 길이

## 별 넷: kelvin 온도, light 밝기, radius 크기, mass 무게(태양 = 1). 붉은 별 M3V, 주황 별 K4V, 노란 별은 태양, 푸른 흰 별 A5V.
const STARS := {
	"red": {"kelvin": 3430.0, "light": 0.0162, "radius": 0.361, "mass": 0.37},
	"orange": {"kelvin": 4600.0, "light": 0.204, "radius": 0.713, "mass": 0.73},
	"yellow": {"kelvin": 5772.0, "light": 1.0, "radius": 1.0, "mass": 1.0},
	"white": {"kelvin": 8100.0, "light": 12.3, "radius": 1.785, "mass": 1.88},
}
const STAR_ORDER: Array = ["red", "orange", "yellow", "white"]
## 별 모으기에서 먼지 구름의 얼마를 모으면 어느 별이 되는가. 진짜 별도 모인 무게가 색과 온도와 밝기를 정한다.
const GATHER := {"red": 0.28, "orange": 0.5, "yellow": 0.7, "white": 0.93}
## 별까지의 거리 다섯 걸음: 지구가 받는 햇빛의 몇 배를 받는가. 별이 어두우면 그만큼 가까이 다가간다.
const SHINE: Array = [400.0, 6.0, 1.0, 0.1, 0.01]
const CLIMATES: Array = ["lava", "desert", "meadow", "frost", "ice"]
const TILTS: Array = [0, 23, 50, 90]
const SEASONS: Array = ["spring", "summer", "autumn", "winter"]
const FIRST := {"star": "yellow", "reach": 2, "tilt": 1, "moons": 1, "words": -1, "name": "", "since": 0}

const EARTH_KM := 6371.0084
const EARTH_KG := 5.9722e24
const SUN_KM := 695700.0
const SUN_KG := 1.98847e30
const AU_KM := 149597870.7
const YEAR_DAYS := 365.25
const COOL := 278.5                ## 햇빛을 지구만큼 받는 검은 공의 온도(K)
const MOON_KM: Array = [1737.4, 980.0, 560.0]
const MOON_AWAY: Array = [384400.0, 236000.0, 148000.0]
const MOON_KG: Array = [7.346e22, 1.2e22, 2.2e21]

static var turn := 0               ## 모습이 바뀔 때마다 는다. 위치를 외워 두는 쪽에서 본다
static var _now: Dictionary = FIRST.duplicate()
static var _settled := false
static var _season := -1
static var _bodies: Dictionary = {}
static var _made: Dictionary = {}


## 이만큼(0에서 1) 모으고 켜면 되는 별. 아직 모자라면 빈 글
static func star_of(heap: float) -> String:
	var out := ""
	for star: String in STAR_ORDER:
		if heap >= float(GATHER[star]):
			out = star
	return out


static func is_own(id: Variant) -> bool:
	return id is String and (id == STAR or id.begins_with(STAR + "."))


## 지금 있는 천체인지. 달은 고른 수만큼만 있다.
static func has(id: String) -> bool:
	return id == STAR or id == PLANET or MOONS.find(id) in range(int(_now["moons"]))


## 상태에 적힌 별을 지금의 모습으로 삼는다. 내려 있는 동안에는 철이 바뀌지 않는다(땅의 빛깔이 갑자기 달라지지 않게).
static func show(state: Dictionary, hours: float) -> void:
	var home: Dictionary = state.get("home", {})
	var ship: Dictionary = state.get("ship", {})
	var next := FIRST.duplicate() if home.is_empty() else home
	var fresh := _settled == home.is_empty() or ["star", "reach", "tilt", "moons", "words", "name", "since"].any(func(key: String) -> bool: return next[key] != _now.get(key))
	var season := season_of(next, int(state.get("tick", 0)), hours)
	if ship.get("mode") == "SURFACE" and ship.get("body_id") == PLANET and not fresh:
		season = _season
	if not fresh and season == _season:
		return
	_now = {"star": next["star"], "reach": next["reach"], "tilt": next["tilt"], "moons": next["moons"], "words": next["words"], "name": next["name"], "since": next["since"]}
	_settled = not home.is_empty()
	_season = season
	_bodies.clear()
	_made.clear()
	turn += 1


static func settled() -> bool:
	return _settled


static func now() -> Dictionary:
	return _now


static func season() -> int:
	return _season


## 땅과 언덕을 외워 두는 열쇠. 내 행성은 날씨가 바뀌면 땅도 달라진다.
static func key(id: String) -> String:
	return "%s#%s" % [id, CLIMATES[int(_now["reach"])]] if id == PLANET else id


## 땅의 생김새를 가르는 열쇠. 이것이 바뀌면 땅을 새로 짓는다.
static func shape() -> String:
	return "%s|%d|%d|%d" % [_now["star"], _now["reach"], _now["tilt"], _now["moons"]]


# ───────────────────────── 셈 ─────────────────────────

## 별까지의 거리(천문단위). 받는 빛은 거리의 제곱만큼 줄어든다.
static func away(home: Dictionary) -> float:
	return sqrt(float(STARS[home["star"]]["light"]) / float(SHINE[int(home["reach"])]))


## 한 해의 길이(지구의 날). 케플러의 셋째 법칙.
static func year_days(home: Dictionary) -> float:
	return YEAR_DAYS * sqrt(pow(away(home), 3.0) / float(STARS[home["star"]]["mass"]))


static func kelvin(home: Dictionary) -> float:
	return COOL * pow(float(SHINE[int(home["reach"])]), 0.25)


## 별에 바짝 붙어서 달처럼 늘 한쪽만 별을 보는가(외계행성과 같은 어림). 그런 곳에는 철도 달도 없다.
static func facing(home: Dictionary) -> bool:
	return away(home) < 0.12 * pow(float(STARS[home["star"]]["mass"]), 0.34)


static func climate(home: Dictionary) -> String:
	return CLIMATES[int(home["reach"])]


static func tilt_degrees(home: Dictionary) -> int:
	return 0 if facing(home) else int(TILTS[int(home["tilt"])])


## 처음 빚은 날부터 봄이 시작된다. 곧게 선 행성과 한쪽만 별을 보는 행성은 늘 같은 철이라 -1.
static func season_of(home: Dictionary, tick: int, hours: float) -> int:
	if tilt_degrees(home) == 0:
		return -1
	var days := float(maxi(tick - int(home["since"]), 0)) * hours / 24.0
	return int(fposmod(days / year_days(home), 1.0) * 4.0) % 4


## 달의 궤도(km). 별이 가까우면 행성이 붙잡을 수 있는 자리가 좁아져서 달도 가까이 돈다(힐 반지름의 0.4 배까지).
static func moon_away(home: Dictionary, index: int) -> float:
	var hold := away(home) * AU_KM * pow(EARTH_KG / (3.0 * float(STARS[home["star"]]["mass"]) * SUN_KG), 1.0 / 3.0)
	return float(MOON_AWAY[index]) * minf(hold * 0.4 / float(MOON_AWAY[0]), 1.0)


static func moon_days(home: Dictionary, index: int) -> float:
	return TAU * sqrt(pow(moon_away(home, index), 3.0) / (398600.4418)) / 86400.0


# ───────────────────────── 이름 ─────────────────────────

static func name_of(home: Dictionary) -> String:
	var typed := str(home.get("name", ""))
	return typed if not typed.is_empty() else public_name(home)


## 남에게 보이는 이름. 직접 적은 이름은 빼고 고른 낱말로만 읽는다
static func public_name(home: Dictionary) -> String:
	var read := Nicknames.read(int(home.get("words", -1)))
	return read if not read.is_empty() else Say.t("아직 이름 없는 행성")


static func star_name_of(home: Dictionary) -> String:
	return Say.t("%s의 별") % Say.named(name_of(home)) if int(home.get("words", -1)) >= 0 else Say.t("아직 이름 없는 별")


static func star_kind(home: Dictionary) -> String:
	return {"red": Say.t("붉은 별"), "orange": Say.t("주황 별"), "yellow": Say.t("노란 별"), "white": Say.t("푸른 흰 별")}[home["star"]]


## 지금 철의 이름. 철이 없는 행성이면 빈 글
static func season_name(index: int) -> String:
	return "" if index < 0 else [Say.t("봄"), Say.t("여름"), Say.t("가을"), Say.t("겨울")][index]


## 이름 밑에 붙는 한 줄(지도, 이름표, 도착 장면)
static func under_name() -> String:
	if not _settled:
		return Say.t("아직 아무도 살지 않는 곳")
	return Say.t("%s 곁의 행성") % star_kind(_now) if _season < 0 else Say.t("%s 곁의 %s") % [star_kind(_now), season_name(_season)]


static func arrive_text() -> String:
	if not _settled:
		return Say.t("우리은하 건너편, 먼지에 가려 아직 아무도 보지 못한 곳이에요. 별과 행성을 골라 내 별로 만들 수 있어요.")
	return Say.t("우리은하 건너편에 있다고 상상한 별이에요. 별도 행성도 직접 골라 빚었어요.")


## 적은 이름을 저장해도 되는 꼴로 다듬는다. 줄바꿈과 눈에 보이지 않는 글자는 뺀다.
static func tidy(words: String) -> String:
	var out := ""
	for letter: String in words.strip_edges():
		var code := letter.unicode_at(0)
		if code >= 32 and code != 127 and not (code >= 0x200B and code <= 0x200F) and not (code >= 0x202A and code <= 0x202E) and code != 0xFEFF:
			out += letter
	return out.strip_edges().left(LONGEST)


# ───────────────────────── 모습 ─────────────────────────

## 행성의 성질. 외계행성(exo_catalog.gd 의 traits)과 같은 꼴이라 땅과 하늘을 그리는 쪽이 함께 쓴다.
static func traits() -> Dictionary:
	if _made.is_empty():
		_made = traits_of(_now, _season)
	return _made


static func traits_of(home: Dictionary, season_: int = -1) -> Dictionary:
	var star: Dictionary = STARS[home["star"]]
	var place := Vector3(PLACE[0], PLACE[1], PLACE[2])
	return {
		"id": PLANET, "official": PLANET, "host": STAR, "star_name": star_name_of(home), "name": name_of(home), "own": true,
		"radius": 1.0, "sized": true, "mass": 1.0, "weighed": true, "at_least": false, "pull": 1.0, "period": year_days(home), "away": away(home),
		"warmth": kelvin(home), "warmth_reckoned": true, "round": 0.0, "year": 0, "method": 0, "facility": "", "doubted": false, "around_two": false,
		"facing": facing(home), "place": place, "ly": place.length(), "kelvin": star["kelvin"], "stars": 1, "family": 1, "order": 1,
		"star_radius": star["radius"], "star_mass": star["mass"], "star_light": star["light"], "seen": 0, "pulsar": false, "density": 5.514, "young": false,
		"seed": 20270101 + STAR_ORDER.find(home["star"]) * 37, "climate": climate(home), "season": season_, "tilt": tilt_degrees(home), "moons": 0 if facing(home) else int(home["moons"]),
	}


## 카탈로그의 꼴. 없으면 빈 사전.
static func body(id: String) -> Dictionary:
	if not has(id):
		return {}
	if not _bodies.has(id):
		_bodies[id] = _star_body() if id == STAR else (_planet_body() if id == PLANET else _moon_body(MOONS.find(id)))
	return _bodies[id]


## 이 별의 식구 [별, 행성, 달들]
static func family() -> Array:
	return [STAR, PLANET] + MOONS.slice(0, int(_now["moons"]))


static func _known(fields: Array) -> Dictionary:
	var out := {}
	for field: String in fields:
		out[field] = "game_rule"
	return out


static func _star_body() -> Dictionary:
	var star: Dictionary = STARS[_now["star"]]
	var name_ := star_name_of(_now)
	return {
		"id": STAR, "parent_id": null, "name": name_, "name_ko": name_, "name_en": name_, "kind": "star", "subtype": "own",
		"radius_km": float(star["radius"]) * SUN_KM, "orbit_radius_km": null, "distance_ly": Vector3(PLACE[0], PLACE[1], PLACE[2]).length(), "galactic_ly": PLACE.duplicate(),
		"landable": false, "mass_kg": float(star["mass"]) * SUN_KG, "solar_masses": star["mass"], "temperature_k": star["kelvin"], "solar_radii": star["radius"],
		"solar_luminosities": star["light"], "notes": [Say.t("우리은하 건너편에 있다고 상상한 별이에요. 천문학 목록에는 없어요.")],
		"provenance": _known(["landable", "radius_km", "distance_ly", "mass_kg", "position", "temperature_k"]),
	}


static func _planet_body() -> Dictionary:
	var name_ := name_of(_now)
	var far := away(_now)
	var days := year_days(_now)
	return {
		"id": PLANET, "parent_id": STAR, "name": name_, "name_ko": name_, "name_en": name_, "kind": "planet", "subtype": "rocky",
		"radius_km": EARTH_KM, "orbit_radius_km": far * AU_KM, "orbit_radius_au": far, "distance_ly": null, "landable": true, "mass_kg": EARTH_KG,
		"orbital_period_days": days, "surface_gravity_ms2": 9.80665, "equilibrium_temperature_k": kelvin(_now), "axial_tilt_deg": float(tilt_degrees(_now)), "notes": [],
		"elements": _road(far * AU_KM, days, 40.0),
		"provenance": _known(["landable", "radius_km", "orbit_radius_km", "mass_kg", "elements", "position", "orbital_period_days", "surface_gravity_ms2"]),
	}


static func _moon_body(index: int) -> Dictionary:
	var name_: String = [Say.t("%s의 첫째 달"), Say.t("%s의 둘째 달"), Say.t("%s의 셋째 달")][index] % Say.named(name_of(_now))
	var far := moon_away(_now, index)
	return {
		"id": MOONS[index], "parent_id": PLANET, "name": name_, "name_ko": name_, "name_en": name_, "kind": "moon", "subtype": "rocky",
		"radius_km": MOON_KM[index], "orbit_radius_km": far, "distance_ly": null, "landable": false, "mass_kg": MOON_KG[index],
		"orbital_period_days": moon_days(_now, index), "notes": [], "elements": _road(far, moon_days(_now, index), 70.0 + index * 130.0),
		"provenance": _known(["landable", "radius_km", "orbit_radius_km", "mass_kg", "elements", "position"]),
	}


static func _road(far: float, days: float, from: float) -> Dictionary:
	return {"model": "kepler_fixed", "epoch_jd": 2451545.0, "a_km": far, "e": 0.0, "i_deg": 0.0, "node_deg": 0.0, "arg_peri_deg": 0.0, "mean_anomaly_deg": from, "period_days": days}
