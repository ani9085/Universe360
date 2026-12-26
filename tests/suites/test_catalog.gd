extends RefCounted
## 천체 카탈로그와 단순 궤도 모델. 궤도 모델은 JPL Horizons 기준값과 비교한다.

const Exo := preload("res://src/catalog/exo_catalog.gd")
const Catalog := preload("res://src/catalog/catalog.gd")
const Ephemeris := preload("res://src/catalog/ephemeris.gd")
const JsonUtil := preload("res://src/core/json_util.gd")

const PLANETS: Array = ["sol.mercury", "sol.venus", "sol.earth", "sol.mars", "sol.jupiter", "sol.saturn",
		"sol.uranus", "sol.neptune"]
const DWARFS: Array = ["sol.ceres", "sol.pluto", "sol.haumea", "sol.makemake", "sol.eris"]
const ROOTS: Array = ["altair", "andromeda", "betelgeuse", "cygx1", "gaiabh1", "kepler16", "m87", "pleiades", "polaris", "proxima", "psr1257",
		"sgra", "sirius", "sol", "tauceti", "trappist1", "vega"]
const BLACK_HOLES: Array = ["gaiabh1", "cygx1", "sgra", "m87"]
const LANDABLE: Array = ["altair.isle", "andromeda.library", "betelgeuse.isle", "kepler16.moon", "pleiades.isle", "polaris.isle", "proxima.b", "psr1257.c", "sirius.isle", "sol.earth", "sol.earth.moon",
		"sol.jupiter", "sol.jupiter.europa", "sol.jupiter.io", "sol.mars", "sol.mercury", "sol.neptune", "sol.pluto", "sol.saturn",
		"sol.saturn.titan", "sol.uranus", "sol.venus", "tauceti.isle", "trappist1.e", "vega.isle"]
# JPL 이 밝힌 근사식 오차(1800–2050)는 경도 기준 최대 600각초(토성) 수준이다. 여유를 두고 0.25° 로 검사한다.
const PLANET_ANGLE_TOLERANCE_DEG := 0.25
const PLANET_DISTANCE_TOLERANCE := 0.005
# 달은 평균 요소만 쓰는 모델이라 출차·변동 등 섭동항(최대 수 도)이 빠져 있다.
const MOON_ANGLE_TOLERANCE_DEG := 6.0
const MOON_DISTANCE_TOLERANCE := 0.06
# 다른 위성은 2027-01-01 의 타원 궤도를 그대로 이어 쓴다. 미마스는 테티스와의 공명 때문에 몇 해 만에 10° 넘게 밀린다.
const FAR_MOON_TOLERANCE_DEG := {"sol.saturn.mimas": 15.0, "sol.saturn.enceladus": 5.0}
const FAR_MOON_DEFAULT_DEG := 2.5
const DWARF_TOLERANCE_DEG := 0.5


static func run(t: RefCounted) -> void:
	var catalog: RefCounted = Catalog.load_default()
	_contents(t, catalog)
	_provenance(t, catalog)
	_validation(t)
	_ephemeris(t, catalog)
	_moons_and_dwarfs(t, catalog)
	_other_systems(t, catalog)


static func _contents(t: RefCounted, catalog: RefCounted) -> void:
	t.suite("catalog — T02 태양계와 다른 계")
	t.eq(catalog.errors, [], "카탈로그 무결성 오류 없음")
	t.ok(catalog.has_body("sol"), "태양이 있다")
	for id: String in PLANETS:
		var body: Dictionary = catalog.get_body(id)
		t.ok(not body.is_empty() and body["kind"] == "planet" and body["parent_id"] == "sol", "%s 는 태양의 행성" % id)
	for id: String in DWARFS:
		t.eq(catalog.get_body(id).get("kind"), "dwarf", "%s 는 왜행성" % id)
	t.eq(catalog.list_bodies("sol").size(), 13, "태양 아래 행성 8개와 왜행성 5개")
	var moon: Dictionary = catalog.get_body("sol.earth.moon")
	t.eq(moon.get("parent_id"), "sol.earth", "달의 부모는 지구")
	t.eq(moon.get("kind"), "moon", "달의 종류는 moon")
	t.eq(catalog.list_bodies("sol.jupiter").size(), 4, "목성의 갈릴레이 위성 4개")
	t.eq(catalog.list_bodies("sol.saturn").size(), 7, "토성의 큰 위성 7개")
	t.eq(catalog.list_bodies("trappist1").size(), 7, "TRAPPIST-1 의 행성 7개")
	var roots: Array = catalog.list_bodies("").map(func(body: Dictionary) -> String: return body["id"])
	roots.sort()
	t.eq(roots, ROOTS, "최상위 천체는 태양과 다른 별·블랙홀·은하")
	for id: String in ROOTS:
		if id != "sol":
			t.ok(float(catalog.get_body(id)["distance_ly"]) > 4.0, "%s 의 거리(광년)가 기록됨" % id)
	for id: String in BLACK_HOLES:
		t.ok(catalog.get_body(id)["kind"] == "blackhole" and float(catalog.get_body(id)["solar_masses"]) > 5.0, "%s 는 블랙홀이고 질량이 있다" % id)
	t.eq(catalog.get_body("sol.planet9"), {}, "없는 ID 는 빈 사전")
	t.eq(catalog.system_of("sol.jupiter.io"), "sol", "이오는 태양계에 속한다")
	t.eq(catalog.system_of("kepler16.moon"), "kepler16", "두그림자는 케플러-16계에 속한다")
	t.eq(catalog.system_bodies("psr1257").size(), 4, "펄서계는 펄서와 행성 3개")
	t.ok(catalog.is_imagined("kepler16.moon") and catalog.is_imagined("andromeda.library"), "상상으로 만든 두 곳은 imagined")
	t.ok(not catalog.is_imagined("sol.pluto"), "명왕성은 실제 천체")

	t.suite("catalog — 계약 필드와 착륙 규칙")
	var landable: Array = []
	for id: String in catalog.ids():
		var body: Dictionary = catalog.get_body(id)
		for key: String in ["id", "parent_id", "name", "kind", "radius_km", "orbit_radius_km", "distance_ly",
				"landable", "provenance"]:
			if not body.has(key):
				t.ok(false, "%s 에 계약 필드 %s 가 없다" % [id, key])
		if body["landable"] and not Exo.has(id):
			landable.append(id)
	landable.sort()
	t.eq(landable, LANDABLE, "손으로 지은 마을 25군데")
	var copy: Dictionary = catalog.get_body("sol.earth")
	copy["radius_km"] = 1.0
	t.ok(float(catalog.get_body("sol.earth")["radius_km"]) > 6000.0, "get_body 는 사본을 돌려준다")
	t.near(float(catalog.get_body("sol.earth")["radius_km"]), 6371.0084, 0.001, "지구 평균 반지름 (JPL)")
	t.near(float(catalog.get_body("sol.earth.moon")["orbit_radius_km"]), 384400.0, 0.5, "달 궤도 긴반지름 (JPL)")
	t.near(float(catalog.get_body("sol.mars")["orbit_radius_km"]) / 149597870.7, 1.52371034, 1.0e-6, "화성 궤도 긴반지름 au (JPL)")
	t.near(float(catalog.get_body("proxima")["distance_ly"]), 4.244, 0.005, "프록시마까지 약 4.24광년 (NASA Exoplanet Archive)")
	t.near(float(catalog.get_body("sgra")["radius_km"]), 2.95325 * 4.3e6, 5.0e4, "궁수자리 A* 사건의 지평선 = 2GM/c²")
	t.eq(catalog.get_body("sol.haumea")["radius_km"], null, "확인하지 않은 값은 null")
	t.eq(catalog.get_body("kepler16.moon")["radius_km"], null, "상상의 달에는 관측값을 적지 않는다")


static func _provenance(t: RefCounted, catalog: RefCounted) -> void:
	t.suite("catalog — 출처(provenance)")
	var missing: Array = []
	for id: String in catalog.ids():
		var body: Dictionary = catalog.get_body(id)
		for field: String in ["radius_km", "orbit_radius_km", "distance_ly", "mass_kg"]:
			if body.get(field) == null:
				continue
			var record: Dictionary = catalog.provenance(id, field)
			if catalog.is_imagined(id):
				if record.get("data_status") != "generated":
					missing.append("%s.%s (상상인데 관측값처럼 적힘)" % [id, field])
			elif record.is_empty() or record.get("data_status") not in ["observed", "modelled"] \
					or not record.get("source_url") is String or not record.get("retrieved_at") is String:
				missing.append("%s.%s" % [id, field])
		if catalog.provenance(id, "landable").get("data_status") != "generated":
			missing.append("%s.landable" % id)
	t.eq(missing, [], "모든 수치에 출처·조회 시각·자료 상태가 있고 착륙 규칙은 게임 설정으로 표시")
	t.eq(catalog.provenance("sol.mars", "position").get("data_status"), "modelled", "행성 위치는 모델값으로 표시")
	t.eq(catalog.provenance("sol.mars", "radius_km").get("data_status"), "observed", "행성 반지름은 관측값으로 표시")
	t.ok(str(catalog.provenance("trappist1", "distance_ly").get("license_note")).length() > 10, "이용 조건 메모가 있다")
	t.eq(catalog.provenance("sol.mars", "없는필드"), {}, "기록이 없는 필드는 빈 사전")


static func _validation(t: RefCounted) -> void:
	t.suite("catalog — 무결성 검사")
	var broken: RefCounted = Catalog.new()
	broken.load_data({
		"sources": {"s": {"source_url": "https://example.invalid", "retrieved_at": "2026-01-01", "data_status": "guess",
				"epoch": null, "license_note": "x"}},
		"bodies": [
			{"id": "a", "parent_id": "nowhere", "name": "A", "kind": "planet", "radius_km": -3, "orbit_radius_km": null,
					"distance_ly": null, "landable": false, "provenance": {"radius_km": "zzz"}},
		],
	})
	t.ok(broken.errors.size() >= 4, "잘못된 상태값·부모·수치·출처를 모두 잡아낸다 (%d건)" % broken.errors.size())


static func _ephemeris(t: RefCounted, catalog: RefCounted) -> void:
	t.suite("ephemeris — JPL Horizons 기준값과 비교")
	var ephemeris: RefCounted = Ephemeris.new(catalog)
	var fixture: Dictionary = JsonUtil.read("res://tests/fixtures/horizons_vectors.json")
	if not t.ok(fixture["ok"], "Horizons 기준값 파일을 읽었다"):
		return
	var worst_angle := 0.0
	var worst_distance := 0.0
	for id: String in PLANETS:
		for row: Dictionary in fixture["data"]["heliocentric"][id]:
			var model: PackedFloat64Array = ephemeris.position_km(id, float(row["jd"]))
			var angle := _angle_deg(model, row)
			var distance := _distance_error(model, row)
			worst_angle = maxf(worst_angle, angle)
			worst_distance = maxf(worst_distance, distance)
			if angle > PLANET_ANGLE_TOLERANCE_DEG or distance > PLANET_DISTANCE_TOLERANCE:
				t.ok(false, "%s @ %s: 각도 오차 %.4f°, 거리 오차 %.4f%%" % [id, row["date"], angle, distance * 100.0])
	t.ok(worst_angle <= PLANET_ANGLE_TOLERANCE_DEG, "행성 8개 × 4시각의 방향 오차 ≤ %.2f° (최대 %.4f°)" % [PLANET_ANGLE_TOLERANCE_DEG, worst_angle])
	t.ok(worst_distance <= PLANET_DISTANCE_TOLERANCE, "행성 거리 오차 ≤ %.1f%% (최대 %.4f%%)" % [PLANET_DISTANCE_TOLERANCE * 100.0, worst_distance * 100.0])

	var moon_angle := 0.0
	var moon_distance := 0.0
	for row: Dictionary in fixture["data"]["geocentric"]["sol.earth.moon"]:
		var relative: PackedFloat64Array = ephemeris.relative_position_km("sol.earth.moon", float(row["jd"]))
		moon_angle = maxf(moon_angle, _angle_deg(relative, row))
		moon_distance = maxf(moon_distance, _distance_error(relative, row))
	t.ok(moon_angle <= MOON_ANGLE_TOLERANCE_DEG, "달의 지구 기준 방향 오차 ≤ %.0f° (최대 %.3f°)" % [MOON_ANGLE_TOLERANCE_DEG, moon_angle])
	t.ok(moon_distance <= MOON_DISTANCE_TOLERANCE, "달 거리 오차 ≤ %.0f%% (최대 %.3f%%)" % [MOON_DISTANCE_TOLERANCE * 100.0, moon_distance * 100.0])
	print("  측정: 행성 최대 %.4f° / %.4f%%, 달 최대 %.3f° / %.3f%%" % [worst_angle, worst_distance * 100.0, moon_angle, moon_distance * 100.0])

	t.suite("ephemeris — 거리·궤도·날짜")
	var jd := 2461406.5
	t.eq(ephemeris.position_km("sol", jd), PackedFloat64Array([0.0, 0.0, 0.0]), "태양은 원점")
	t.eq(ephemeris.position_km("proxima", jd), PackedFloat64Array([0.0, 0.0, 0.0]), "다른 별은 자기 계의 원점")
	t.near(ephemeris.distance_km("sol.earth", "sol.earth.moon", jd), 384400.0, 30000.0, "지구–달 거리 약 38만 km")
	var earth_sun: float = ephemeris.distance_km("sol", "sol.earth", jd)
	t.near(earth_sun / ephemeris.au_km(), 1.0, 0.02, "태양–지구 거리 약 1 au")
	t.eq(ephemeris.distance_km("sol.earth", "proxima.b", jd), -1.0, "다른 계 사이의 km 거리는 계산하지 않는다(-1)")
	var orbit: Array = ephemeris.orbit_points_km("sol.mars", jd, 64)
	t.eq(orbit.size(), 64, "궤도선 표본 64개")
	var min_radius := INF
	var max_radius := 0.0
	for point: PackedFloat64Array in orbit:
		var radius: float = sqrt(point[0] * point[0] + point[1] * point[1] + point[2] * point[2]) / ephemeris.au_km()
		min_radius = minf(min_radius, radius)
		max_radius = maxf(max_radius, radius)
	t.near(min_radius, 1.381, 0.01, "화성 근일점 약 1.38 au")
	t.near(max_radius, 1.666, 0.01, "화성 원일점 약 1.67 au")
	t.eq(Ephemeris.format_date(2451545.0), "2000-01-01 12:00", "J2000 날짜 변환")
	t.eq(Ephemeris.format_date(2461406.5), "2027-01-01 00:00", "게임 시작 날짜 변환")
	t.eq(Ephemeris.format_date(2461406.5 + 20.0 / 24.0), "2027-01-01 20:00", "20 tick 뒤 날짜")
	t.eq(Ephemeris.format_date(2461587.5), "2027-07-01 00:00", "2027-07-01 변환")


static func _moons_and_dwarfs(t: RefCounted, catalog: RefCounted) -> void:
	t.suite("ephemeris — 위성과 왜행성을 Horizons 와 비교")
	var ephemeris: RefCounted = Ephemeris.new(catalog)
	var fixture: Dictionary = JsonUtil.read("res://tests/fixtures/horizons_moons.json")
	if not t.ok(fixture["ok"], "위성 기준값 파일을 읽었다"):
		return
	var report: Array = []
	for id: String in fixture["data"]["moons"]:
		var worst := 0.0
		for row: Dictionary in fixture["data"]["moons"][id]:
			worst = maxf(worst, _angle_deg(ephemeris.relative_position_km(id, float(row["jd"])), row))
		var tolerance: float = FAR_MOON_TOLERANCE_DEG.get(id, FAR_MOON_DEFAULT_DEG)
		t.ok(worst <= tolerance, "%s 방향 오차 ≤ %.1f° (최대 %.2f°)" % [id, tolerance, worst])
		if worst > 1.0:
			report.append("%s %.2f°" % [id, worst])
	print("  측정: 1°를 넘는 위성 — %s" % ", ".join(report))
	var dwarf_worst := 0.0
	for id: String in fixture["data"]["dwarfs"]:
		for row: Dictionary in fixture["data"]["dwarfs"][id]:
			var angle := _angle_deg(ephemeris.position_km(id, float(row["jd"])), row)
			dwarf_worst = maxf(dwarf_worst, angle)
			t.ok(angle <= DWARF_TOLERANCE_DEG, "%s 방향 오차 ≤ %.1f° (%.3f°)" % [id, DWARF_TOLERANCE_DEG, angle])
	print("  측정: 왜행성 최대 %.3f°" % dwarf_worst)
	# 명왕성과 카론은 서로 같은 얼굴을 보며 돈다: 카론의 공전 주기 = 명왕성의 자전 주기.
	t.near(float(catalog.get_body("sol.pluto.charon")["orbital_period_days"]),
			absf(float(catalog.get_body("sol.pluto")["rotation_period_days"])), 0.001, "카론의 공전 = 명왕성의 자전")


static func _other_systems(t: RefCounted, catalog: RefCounted) -> void:
	t.suite("ephemeris — 다른 별까지의 방향과 거리")
	var ephemeris: RefCounted = Ephemeris.new(catalog)
	var jd := 2461406.5
	for id: String in ROOTS:
		if id == "sol":
			continue
		var direction: PackedFloat64Array = ephemeris.star_direction(id)
		var length := sqrt(direction[0] * direction[0] + direction[1] * direction[1] + direction[2] * direction[2])
		t.near(length, 1.0, 1.0e-9, "%s 방향은 단위 벡터" % id)
		t.near(ephemeris.distance_ly("sol.earth", id, jd) / float(catalog.get_body(id)["distance_ly"]), 1.0, 1.0e-9, "%s 거리 보존" % id)
	# 적도 좌표를 황도 좌표로 돌린 결과: 프록시마의 황위는 약 -44.8°, 은하 중심은 약 -5.6°.
	t.near(rad_to_deg(asin(ephemeris.star_direction("proxima")[2])), -44.8, 1.0, "프록시마 황위")
	t.near(rad_to_deg(asin(ephemeris.star_direction("sgra")[2])), -5.6, 0.3, "은하 중심 황위")
	t.eq(ephemeris.star_direction("sol.mars"), PackedFloat64Array(), "행성에는 항성 방향이 없다")
	var light_hours: float = ephemeris.distance_ly("sol", "sol.pluto", jd) * 365.25 * 24.0
	t.ok(light_hours > 4.0 and light_hours < 6.9, "명왕성까지 햇빛은 몇 시간 걸린다 (%.2f시간)" % light_hours)
	# TRAPPIST-1 이웃 행성의 주기 비 8:5, 5:3, 3:2, 3:2, 4:3, 3:2 (편지와 놀이에서 쓰는 값).
	var ratios: Array = [8.0 / 5.0, 5.0 / 3.0, 1.5, 1.5, 4.0 / 3.0, 1.5]
	var planets: Array = ["b", "c", "d", "e", "f", "g", "h"]
	for index: int in range(6):
		var inner := float(catalog.get_body("trappist1.%s" % planets[index])["orbital_period_days"])
		var outer := float(catalog.get_body("trappist1.%s" % planets[index + 1])["orbital_period_days"])
		t.near(outer / inner, ratios[index], 0.025, "TRAPPIST-1 %s:%s 주기 비" % [planets[index + 1], planets[index]])


static func _angle_deg(model: PackedFloat64Array, row: Dictionary) -> float:
	var rx := float(row["x_km"])
	var ry := float(row["y_km"])
	var rz := float(row["z_km"])
	var dot := model[0] * rx + model[1] * ry + model[2] * rz
	var lengths := sqrt(model[0] * model[0] + model[1] * model[1] + model[2] * model[2]) * sqrt(rx * rx + ry * ry + rz * rz)
	return rad_to_deg(acos(clampf(dot / lengths, -1.0, 1.0)))


static func _distance_error(model: PackedFloat64Array, row: Dictionary) -> float:
	var reference := sqrt(float(row["x_km"]) ** 2 + float(row["y_km"]) ** 2 + float(row["z_km"]) ** 2)
	var modelled := sqrt(model[0] * model[0] + model[1] * model[1] + model[2] * model[2])
	return absf(modelled - reference) / reference
