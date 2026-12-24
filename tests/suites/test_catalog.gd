extends RefCounted
## 천체 카탈로그와 단순 궤도 모델. 궤도 모델은 JPL Horizons 기준값과 비교한다.

const Catalog := preload("res://src/catalog/catalog.gd")
const Ephemeris := preload("res://src/catalog/ephemeris.gd")
const JsonUtil := preload("res://src/core/json_util.gd")

const PLANETS: Array = ["sol.mercury", "sol.venus", "sol.earth", "sol.mars", "sol.jupiter", "sol.saturn",
		"sol.uranus", "sol.neptune"]
const STARS: Array = ["nearby.proxima-centauri", "nearby.barnards-star", "nearby.sirius"]
# JPL 이 밝힌 근사식 오차(1800–2050)는 경도 기준 최대 600각초(토성) 수준이다. 여유를 두고 0.25° 로 검사한다.
const PLANET_ANGLE_TOLERANCE_DEG := 0.25
const PLANET_DISTANCE_TOLERANCE := 0.005
# 달은 평균 요소만 쓰는 모델이라 출차·변동 등 섭동항(최대 수 도)이 빠져 있다.
const MOON_ANGLE_TOLERANCE_DEG := 6.0
const MOON_DISTANCE_TOLERANCE := 0.06


static func run(t: RefCounted) -> void:
	var catalog: RefCounted = Catalog.load_default()
	_contents(t, catalog)
	_provenance(t, catalog)
	_validation(t)
	_ephemeris(t, catalog)
	_stars(t, catalog)


static func _contents(t: RefCounted, catalog: RefCounted) -> void:
	t.suite("catalog — T02 태양·8행성·달·인근 항성 3개")
	t.eq(catalog.errors, [], "카탈로그 무결성 오류 없음")
	t.ok(catalog.has_body("sol"), "태양이 있다")
	for id: String in PLANETS:
		var body: Dictionary = catalog.get_body(id)
		t.ok(not body.is_empty() and body["kind"] == "planet" and body["parent_id"] == "sol", "%s 는 태양의 행성" % id)
	t.eq(catalog.list_bodies("sol").size(), 8, "태양 아래 행성 8개")
	var moon: Dictionary = catalog.get_body("sol.earth.moon")
	t.eq(moon.get("parent_id"), "sol.earth", "달의 부모는 지구")
	t.eq(moon.get("kind"), "moon", "달의 종류는 moon")
	for id: String in STARS:
		var star: Dictionary = catalog.get_body(id)
		t.ok(star.get("kind") == "star" and star.get("parent_id") == null, "%s 는 최상위 항성" % id)
		t.ok(star.get("distance_ly") != null and float(star["distance_ly"]) > 4.0, "%s 의 거리(광년)가 기록됨" % id)
	t.eq(catalog.list_bodies("").size(), 4, "최상위 천체는 태양과 인근 항성 3개")
	t.eq(catalog.get_body("sol.pluto"), {}, "없는 ID 는 빈 사전")

	t.suite("catalog — 계약 필드와 착륙 규칙")
	var landable: Array = []
	for id: String in catalog.ids():
		var body: Dictionary = catalog.get_body(id)
		for key: String in ["id", "parent_id", "name", "kind", "radius_km", "orbit_radius_km", "distance_ly",
				"landable", "provenance"]:
			if not body.has(key):
				t.ok(false, "%s 에 계약 필드 %s 가 없다" % [id, key])
		if body["landable"]:
			landable.append(id)
	landable.sort()
	t.eq(landable, ["sol.earth.moon", "sol.mars", "sol.mercury", "sol.venus"], "착륙 가능 천체는 지구를 뺀 암석 천체 (달·화성·수성·금성)")
	var copy: Dictionary = catalog.get_body("sol.earth")
	copy["radius_km"] = 1.0
	t.ok(float(catalog.get_body("sol.earth")["radius_km"]) > 6000.0, "get_body 는 사본을 돌려준다")
	t.near(float(catalog.get_body("sol.earth")["radius_km"]), 6371.0084, 0.001, "지구 평균 반지름 (JPL)")
	t.near(float(catalog.get_body("sol.earth.moon")["orbit_radius_km"]), 384400.0, 0.5, "달 궤도 긴반지름 (JPL)")
	t.near(float(catalog.get_body("sol.mars")["orbit_radius_km"]) / 149597870.7, 1.52371034, 1.0e-6, "화성 궤도 긴반지름 au (JPL)")
	t.near(float(catalog.get_body("nearby.proxima-centauri")["distance_ly"]), 4.2465, 0.001, "프록시마 거리 = 1/시차 (Gaia DR3)")
	t.eq(catalog.get_body("nearby.sirius")["radius_km"], null, "확인하지 않은 값은 null")


static func _provenance(t: RefCounted, catalog: RefCounted) -> void:
	t.suite("catalog — 출처(provenance)")
	var missing: Array = []
	for id: String in catalog.ids():
		var body: Dictionary = catalog.get_body(id)
		for field: String in ["radius_km", "orbit_radius_km", "distance_ly", "mass_kg"]:
			if body.get(field) == null:
				continue
			var record: Dictionary = catalog.provenance(id, field)
			if record.is_empty() or record.get("data_status") not in ["observed", "modelled"] \
					or not record.get("source_url") is String or not record.get("retrieved_at") is String:
				missing.append("%s.%s" % [id, field])
		if catalog.provenance(id, "landable").get("data_status") != "generated":
			missing.append("%s.landable" % id)
	t.eq(missing, [], "모든 수치에 출처·조회 시각·자료 상태가 있고 착륙 규칙은 게임 설정으로 표시")
	t.eq(catalog.provenance("sol.mars", "position").get("data_status"), "modelled", "행성 위치는 모델값으로 표시")
	t.eq(catalog.provenance("sol.mars", "radius_km").get("data_status"), "observed", "행성 반지름은 관측값으로 표시")
	t.ok(str(catalog.provenance("nearby.sirius", "distance_ly").get("license_note")).length() > 10, "이용 조건 메모가 있다")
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
	t.eq(ephemeris.position_km("nearby.sirius", jd), PackedFloat64Array(), "항성은 태양계 좌표가 없다")
	t.near(ephemeris.distance_km("sol.earth", "sol.earth.moon", jd), 384400.0, 30000.0, "지구–달 거리 약 38만 km")
	var earth_sun: float = ephemeris.distance_km("sol", "sol.earth", jd)
	t.near(earth_sun / ephemeris.au_km(), 1.0, 0.02, "태양–지구 거리 약 1 au")
	t.eq(ephemeris.distance_km("sol.earth", "nearby.sirius", jd), -1.0, "계산할 수 없는 거리는 -1")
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


static func _stars(t: RefCounted, catalog: RefCounted) -> void:
	t.suite("ephemeris — 인근 항성 방향")
	var ephemeris: RefCounted = Ephemeris.new(catalog)
	for id: String in STARS:
		var direction: PackedFloat64Array = ephemeris.star_direction(id)
		var length := sqrt(direction[0] * direction[0] + direction[1] * direction[1] + direction[2] * direction[2])
		t.near(length, 1.0, 1.0e-9, "%s 방향은 단위 벡터" % id)
		var position: PackedFloat64Array = ephemeris.star_position_ly(id)
		var distance := sqrt(position[0] * position[0] + position[1] * position[1] + position[2] * position[2])
		t.near(distance, float(catalog.get_body(id)["distance_ly"]), 1.0e-6, "%s 거리 보존" % id)
	# 프록시마는 황위 약 -44°, 바너드별은 약 +28°, 시리우스는 약 -40° (적도 좌표를 황도 좌표로 돌린 결과).
	t.near(rad_to_deg(asin(ephemeris.star_direction("nearby.proxima-centauri")[2])), -44.8, 1.0, "프록시마 황위")
	t.near(rad_to_deg(asin(ephemeris.star_direction("nearby.barnards-star")[2])), 28.1, 1.0, "바너드별 황위")
	t.near(rad_to_deg(asin(ephemeris.star_direction("nearby.sirius")[2])), -39.6, 1.0, "시리우스 황위")
	t.eq(ephemeris.star_direction("sol.mars"), PackedFloat64Array(), "행성에는 항성 방향이 없다")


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
