extends RefCounted
## 떠나기 전에 읽는 행성 카드에 적을 것. 진짜 숫자와 진짜 자리만 담고, 모르는 것은 모른다고 적는다.
## 크기·무게·한 해·거리는 catalog 와 ephemeris 에서 셈하고, 하루·온도·달·공기와 설명 글은 data/worlds/cards.json 에서 읽는다.
## 자료에서 온 외계행성(exo:…)은 NASA 외계행성 자료실 값만으로 적는다.

const Say := preload("res://src/core/say.gd")
const Korean := preload("res://src/core/korean.gd")
const JsonUtil := preload("res://src/core/json_util.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Cosmos := preload("res://src/catalog/cosmos.gd")
const Exo := preload("res://src/catalog/exo_catalog.gd")
const ExoWorlds := preload("res://src/content/exo_worlds.gd")

const PATH := "res://data/worlds/cards.json"
const EARTH := "sol.earth"
const MOON := "sol.earth.moon"
const EARTH_KM := 6371.0084
const EARTH_KG := 5.97217e24
const SUN_KM := 695700.0
const SUN_K := 5772.0
const CHILD := 30.0            ## 몸무게를 견주는 아이(kg)
const EYE := 6.0               ## 어두운 곳에서 맨눈에 보이는 등급
const NEAR := 7.0              ## 이보다 가까우면 그 별자리의 별들 곁이라고 말한다(도)
const HIGH := 70.0             ## 이보다 극에 가까운 별은 철을 가리지 않고 보인다(적위, 도)

static var _cards: Dictionary = {}


static func cards() -> Dictionary:
	if _cards.is_empty():
		var loaded: Dictionary = JsonUtil.read(PATH)
		if loaded["ok"]:
			_cards = loaded["data"].get("cards", {})
		else:
			push_error("행성 카드를 읽지 못했습니다: %s" % loaded["error"])
	return _cards


static func told(id: String) -> Dictionary:
	return cards().get(id, {})


## 카드를 만들 수 있는 곳인지: 내릴 수 있는 곳과 중계소
static func has(id: String) -> bool:
	return Exo.has(id) or cards().has(id)


## 카드가 이야기하는 진짜 천체. 상상 정거장이면 곁의 별, 상상의 달이면 어미 행성이다.
static func subject(session: RefCounted, id: String) -> String:
	if told(id).has("body"):
		return told(id)["body"]
	return session.catalog.system_of(id) if session.catalog.is_imagined(id) else id


## 카드의 이름. 정거장이 도는 별과 블랙홀은 행성이 아니다.
static func label(session: RefCounted, id: String) -> String:
	if Exo.has(id):
		return Say.t("행성 카드")
	match str(session.catalog.get_body(subject(session, id))["kind"]):
		"star":
			return Say.t("별 카드")
		"blackhole":
			return Say.t("블랙홀 카드")
		"galaxy":
			return Say.t("은하 카드")
		"moon":
			return Say.t("달 카드")
		"dwarf":
			return Say.t("왜행성 카드")
	return Say.t("행성 카드")


# ───────────────────────── 숫자 ─────────────────────────

## [[이름, 값, 덧붙임]…]
static func rows(session: RefCounted, id: String) -> Array:
	if Exo.has(id):
		return _exo_rows(id)
	var card := told(id)
	var about := subject(session, id)
	var body: Dictionary = session.catalog.get_body(about)
	var out: Array = []
	match str(body["kind"]):
		"star":
			_star_rows(out, body)
		"blackhole":
			out.append([Say.t("무게"), Say.fit(Say.t("태양의 %s배") % _times(float(body["solar_masses"]))), ""])
			out.append([Say.t("크기"), Say.fit(Say.t("지름 %s km") % Ui.korean_number(float(body["radius_km"]) * 2.0)), Say.t("이 안에서는 빛도 나오지 못해요")])
		"galaxy":
			pass
		_:
			_ball_rows(out, session, id, body, card)
	for row: Array in card.get("more", []):
		out.append([row[0], row[1], row[2]])
	return out


static func _ball_rows(out: Array, session: RefCounted, id: String, body: Dictionary, card: Dictionary) -> void:
	var home: bool = str(body["id"]).begins_with("sol.")
	var wide := float(body["radius_km"])
	if card.has("size"):
		out.append([Say.t("크기"), card["size"][0], card["size"][1]])
	elif id == EARTH:
		out.append([Say.t("크기"), Say.t("지름 %s km") % Ui.thousands(wide * 2.0), ""])
	else:
		out.append([Say.t("크기"), Say.fit(Say.t("지구의 %s배") % _times(wide / EARTH_KM)), Say.t("지름 %s km") % Ui.thousands(wide * 2.0)])
	if not home:
		out.append([Say.t("무게"), card["mass"][0], card["mass"][1]] if card.has("mass") else [Say.t("무게"), Say.fit(Say.t("지구의 %s배") % _times(float(body["mass_kg"]) / EARTH_KG)), ""])
	elif not session.worlds.afloat(id).is_empty():
		out.append([Say.t("몸무게"), Say.t("둥둥 떠요"), Say.t("마을이 고리와 함께 토성을 돌고 있어요")])
	elif id != EARTH:
		var weight := CHILD * float(body["surface_gravity_ms2"]) / 9.80665
		out.append([Say.t("몸무게"), Say.fit("%s kg" % ("%.1f" % weight if weight < 10.0 else str(int(round(weight))))), Say.t("지구에서 30 kg인 아이가 서면")])
	if card.has("day"):
		out.append([Say.t("하루"), card["day"][0], card["day"][1]])
	if card.has("year"):
		out.append([Say.t("한 해"), card["year"][0], card["year"][1]])
	elif body.get("orbital_period_days") != null:
		var days := float(body["orbital_period_days"])
		if body["kind"] == "moon":
			var parent: String = session.catalog.short_name(body["parent_id"])
			out.append([Say.t("한 바퀴"), span(days), Say.t("%s 한 바퀴 도는 시간") % Korean.josa(parent, "을")])
		else:
			out.append([Say.t("한 해"), span(days), Say.t("태양을 한 바퀴 도는 시간") if home else Say.t("별을 한 바퀴 도는 시간")])
	if card.has("warm"):
		out.append([Say.t("온도"), card["warm"][0], card["warm"][1]])
	elif body.get("equilibrium_temperature_k") != null:
		out.append([Say.t("온도"), warmth(float(body["equilibrium_temperature_k"])), Say.t("받는 별빛으로 셈한 값")])
	if card.has("moons"):
		out.append([Say.t("거느린 달"), card["moons"][0], card["moons"][1]])
	if card.has("air"):
		out.append([Say.t("공기"), card["air"][0], card["air"][1]])


static func _star_rows(out: Array, star: Dictionary) -> void:
	out.append([Say.t("크기"), Say.fit(Say.t("태양의 %s배") % _times(float(star["solar_radii"]))), Say.t("지름 %s km") % Ui.korean_number(float(star["radius_km"]) * 2.0)])
	out.append([Say.t("무게"), Say.fit(Say.t("태양의 %s배") % _times(float(star["solar_masses"]))), ""])
	out.append([Say.t("밝기"), Say.fit(Say.t("태양의 %s배") % _times(float(star["solar_luminosities"]))), ""])
	out.append([Say.t("겉 온도"), Say.t("%s도") % Ui.thousands(snappedf(float(star["temperature_k"]) - 273.15, 100.0)), beside_sun(float(star["temperature_k"]))])


static func _exo_rows(id: String) -> Array:
	var made := Exo.traits(id)
	var out: Array = []
	var wide := float(made["radius"])
	out.append([Say.t("크기"), Say.fit(Say.t("지구의 %s배") % _times(wide)), Say.t("지름 %s km") % Ui.thousands(snappedf(wide * EARTH_KM * 2.0, 100.0))] if made["sized"]
			else [Say.t("크기"), Say.t("아직 몰라요"), Say.t("재는 데 성공한 망원경이 아직 없어요")])
	if made["weighed"]:
		out.append([Say.t("무게"), Say.fit((Say.t("적어도 지구의 %s배") if made["at_least"] else Say.t("지구의 %s배")) % _times(float(made["mass"]))), ""])
	else:
		out.append([Say.t("무게"), Say.t("아직 몰라요"), ""])
	if made["period"] != null:
		out.append([Say.t("한 해"), span(float(made["period"])), Say.t("별을 한 바퀴 도는 시간")])
	if made["warmth"] != null:
		out.append([Say.t("온도"), warmth(float(made["warmth"])), Say.t("받는 별빛으로 셈한 값")])
	if made["pulsar"]:
		out.append([Say.t("해"), Say.t("펄서"), Say.t("큰 별이 폭발하고 남은 죽은 별")])
	elif made["around_two"]:
		out.append([Say.t("해"), Say.t("2개"), Say.t("두 별을 함께 돌아요")])
	elif made["kelvin"] != null:
		out.append([Say.t("해"), Say.t("%s도") % Ui.thousands(snappedf(float(made["kelvin"]) - 273.15, 100.0)), beside_sun(float(made["kelvin"]))])
	if int(made["family"]) > 1:
		out.append([Say.t("형제 행성"), Say.t("%d개") % (int(made["family"]) - 1), Say.t("같은 별을 도는, 지금까지 찾은 수")])
	return out


static func beside_sun(kelvin: float) -> String:
	var said := Say.t("태양과 비슷해요.") if absf(kelvin - SUN_K) < 300.0 else (Say.t("태양보다 뜨거워요.") if kelvin > SUN_K else Say.t("태양보다 차가워요."))
	return said.trim_suffix(".").trim_suffix("。")


static func warmth(kelvin: float) -> String:
	var warm := int(round(kelvin - 273.15))
	return Say.t("%s %s도쯤") % [Say.t("영하") if warm < 0 else Say.t("영상"), Ui.thousands(absi(warm))]


## 날수를 읽기 쉬운 단위로: 12시간, 88일, 11.9년
static func span(days: float) -> String:
	if days < 1.0:
		return Say.fit(Say.t("%s시간") % ("%.1f" % (days * 24.0)))
	if days < 1000.0:
		return Say.fit(Say.t("%s일") % ("%.1f" % days if days < 20.0 else str(int(round(days)))))
	var years := days / 365.25
	return Say.fit(Say.t("%s년") % ("%.1f" % years if years < 40.0 else Ui.korean_number(round(years))))


static func _times(value: float) -> String:
	if value < 0.1:
		return "%.3f" % value
	if value < 1.0:
		return "%.2f" % value
	if value < 10.0:
		return "%.1f" % value
	return Ui.korean_number(snappedf(value, 1.0 if value < 1000.0 else pow(10.0, floorf(log(value) / log(10.0)) - 1.0)))


## 지구(별이면 태양)의 몇 배 넓이인지. 그림으로 견줄 때 쓴다. 모르면 0.
static func size_beside(session: RefCounted, id: String) -> Dictionary:
	if Exo.has(id):
		var made := Exo.traits(id)
		return {"times": float(made["radius"]) if made["sized"] else 0.0, "star": false}
	var body: Dictionary = session.catalog.get_body(subject(session, id))
	if body["kind"] == "star":
		return {"times": float(body["solar_radii"]), "star": true}
	if told(id).has("size") or id == EARTH or body["kind"] in ["blackhole", "galaxy"]:
		return {"times": 0.0, "star": false}
	return {"times": float(body["radius_km"]) / EARTH_KM, "star": false}


# ───────────────────────── 설명 ─────────────────────────

static func words(_session: RefCounted, id: String) -> Array:
	if not Exo.has(id):
		return told(id).get("words", [])
	return ExoWorlds.told_found(id)


static func source(id: String) -> String:
	return Say.t("NASA 외계행성 자료실, 2026년 12월 17일") if Exo.has(id) else str(told(id).get("from", ""))


## 진짜 사진이 아직 없는 곳인지
static func unseen(id: String) -> bool:
	return Exo.has(id) or told(id).get("unseen", false)


# ───────────────────────── 자리 ─────────────────────────

## 지금 그곳이 어디에 있는지. {mode: "moon"|"sun"|"sky", far(짧은 거리), words, km, way(은하 좌표 방향), ra, dec, near(별자리 id)}
static func where(session: RefCounted, id: String) -> Dictionary:
	var about := subject(session, id)
	var root: String = session.catalog.system_of(about)
	var jd: float = session.current_jd()
	if root == "sol":
		if about == EARTH:
			var from_sun: float = session.ephemeris.distance_km("sol", EARTH, jd)
			return {"mode": "sun", "km": from_sun, "far": _km(from_sun), "words": Say.t("태양에서 떠난 빛이 %s 뒤에 닿는 곳이에요. 태양에 아주 가깝지도 멀지도 않아서 물이 얼거나 끓어 없어지지 않아요.") % light_span(from_sun)}
		var km: float = session.ephemeris.distance_km(EARTH, about, jd)
		if about == MOON:
			return {"mode": "moon", "km": km, "far": _km(km), "words": Say.t("지구와 달의 크기도, 사이의 거리도 같은 자로 그렸어요. 지구 %d개가 한 줄로 들어가는 거리예요.") % int(floor((km - EARTH_KM - 1737.4) / (EARTH_KM * 2.0)))}
		return {"mode": "sun", "km": km, "far": _km(km), "words": Say.t("지금 지구에서 보낸 빛이 %s 뒤에 닿아요. 행성마다 도는 빠르기가 달라서 이 거리는 날마다 바뀌어요.") % light_span(km)}
	var way: Vector3 = Cosmos.from_ecliptic(session.ephemeris.star_direction(root))
	var sky := equator(way)
	var card := told(id)
	var ly: float = session.catalog.distance_ly(root)
	var shape := near_shape(way)
	var spot := {"mode": "sky", "ly": ly, "way": way, "ra": sky.x, "dec": sky.y, "near": shape.get("id", ""),
			"far": Say.fit(Say.t("%s광년") % ("%.1f" % ly if ly < 100.0 else Ui.korean_number(_round(ly))))}
	var said := PackedStringArray()
	if card.has("in"):
		said.append(Say.t("지구에서 보면 %s에 있어요.") % _shape_name(card["in"]))
	elif not shape.is_empty():
		said.append(Say.t("지구에서 보면 %s 별들 곁에 있어요.") % Cosmos.called(shape))
	else:
		said.append(Say.t("지구에서 보면 하늘의 이 자리에 있어요."))
	if absf(sky.y) < HIGH:
		said.append(Say.t("저녁에 가장 높이 뜨는 때는 %d월이에요.") % month_high(sky.x))
	else:
		said.append(Say.t("지구의 북쪽에서는 한 해 내내 보이는 자리예요.") if sky.y > 0.0 else Say.t("지구의 남쪽에서는 한 해 내내 보이는 자리예요."))
	var seen: Variant = card.get("eye")
	if Exo.has(id) and Exo.traits(id)["seen"] != null:
		seen = float(Exo.traits(id)["seen"]) <= EYE
	if seen != null:
		said.append((Say.t("맨눈으로 볼 수 있어요.") if card.has("in") else Say.t("이 행성의 별은 맨눈으로 볼 수 있어요.")) if seen else Say.t("맨눈으로는 보이지 않아요."))
	spot["words"] = " ".join(said)
	return spot


static func _shape_name(key: String) -> String:
	for made: Dictionary in Cosmos.constellations():
		if made["id"] == key:
			return Cosmos.called(made)
	return key


static func _km(km: float) -> String:
	return Say.fit(Say.t("%s km") % (Ui.thousands(snappedf(km, 100.0)) if km < 1.0e6 else Ui.korean_number(km)))


static func _round(value: float) -> float:
	return snappedf(value, 1.0 if value < 1000.0 else pow(10.0, floorf(log(value) / log(10.0)) - 2.0))


static func light_span(km: float) -> String:
	var seconds := km / 299792.458
	if seconds < 90.0:
		return Say.fit(Say.t("%.1f초") % seconds)
	return Say.t("%d분") % int(round(seconds / 60.0)) if seconds < 5400.0 else Say.fit(Say.t("%.1f시간") % (seconds / 3600.0))


## 은하 좌표 방향 → 적경·적위(도)
static func equator(way: Vector3) -> Vector2:
	var rows_: Array = Cosmos.facts()["icrs_to_galactic"]
	var out := Vector3.ZERO
	for row: int in range(3):
		out += Cosmos.vector(rows_[row]) * way[row]
	out = out.normalized()
	return Vector2(fposmod(rad_to_deg(atan2(out.y, out.x)), 360.0), rad_to_deg(asin(clampf(out.z, -1.0, 1.0))))


## 저녁 9시쯤 가장 높이 뜨는 달(月). 9월 22일 무렵 밤 9시에는 적경 21시인 별이 남쪽(북쪽) 하늘 한가운데에 온다.
static func month_high(ra: float) -> int:
	var day := fposmod(265.0 + (ra / 15.0 - 21.0) * 365.2422 / 24.0, 365.2422)
	var ends: Array = [31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334, 366]
	for month: int in range(12):
		if day < ends[month]:
			return month + 1
	return 12


## 그 방향에 가장 가까운 별자리(우리가 아는 스물다섯 가운데). 가깝지 않으면 빈 것.
static func near_shape(way: Vector3) -> Dictionary:
	var best := {}
	var least := NEAR
	for made: Dictionary in Cosmos.constellations():
		for star: Array in made["stars"]:
			var apart := rad_to_deg(way.angle_to(Cosmos.vector(star)))
			if apart < least:
				least = apart
				best = made
	return best
