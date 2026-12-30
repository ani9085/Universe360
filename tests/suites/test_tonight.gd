extends RefCounted
## 오늘 밤 진짜 하늘: 해와 달과 행성의 자리를 JPL Horizons 가 준 값과 견주고, 도시의 시계와 시간표를 본다.

const Night := preload("res://src/catalog/night_sky.gd")
const Catalog := preload("res://src/catalog/catalog.gd")
const Ephemeris := preload("res://src/catalog/ephemeris.gd")
const Cosmos := preload("res://src/catalog/cosmos.gd")
const Cities := preload("res://src/content/cities.gd")
const Countries := preload("res://src/content/countries.gd")
const Say := preload("res://src/core/say.gd")
const Picture := preload("res://scenes/ui/night_picture.gd")
const Sheet := preload("res://scenes/ui/night_sheet.gd")

## JPL Horizons(ssd.jpl.nasa.gov/api/horizons.api, 2026-12-31 조회)의 방위와 고도. 대기 굴절 없이
const SEOUL_FROM := "2027-01-01T12:00:00"          ## 세계시. 세 시간마다 넷
const SEOUL := {
	"sol.earth.moon": [[46.571221, -62.335338], [88.645392, -31.050763], [114.809133, 2.048891], [149.218465, 27.529337]],
	"sol.mercury": [[269.545005, -42.796717], [326.535507, -75.074431], [77.646191, -56.957663], [105.171865, -21.714064]],
	"sol.mars": [[65.766941, -12.229656], [93.579199, 22.639096], [133.953196, 55.378879], [219.926492, 57.605531]],
	"sol.jupiter": [[72.539106, -0.277500], [100.237282, 35.083357], [155.248460, 64.181314], [241.071336, 51.236374]],
	"sol.saturn": [[234.148109, 38.682319], [267.407692, 5.100815], [297.536008, -29.531277], [351.414299, -51.066978]],
}
const SYDNEY_FROM := "2027-06-15T08:00:00"         ## 네 시간마다 넷
const SYDNEY_VENUS := [[278.735543, -25.947591], [222.865947, -73.217460], [94.283050, -46.086601], [62.801695, 2.074122]]


static func _unix(words: String) -> float:
	return Time.get_unix_time_from_datetime_string(words)


static func run(t) -> void:
	var catalog: RefCounted = Catalog.load_default()
	var sky := Night.new(catalog, Ephemeris.new(catalog))
	_places(t, sky)
	_clocks(t)
	_nights(t, sky)
	_cities(t)


static func _places(t, sky: RefCounted) -> void:
	t.suite("tonight_places")
	var here := {"lat": 37.55, "lon": 126.98}
	for id: String in SEOUL:
		for index: int in range(4):
			var want: Array = SEOUL[id][index]
			var off := rad_to_deg(sky.face(id, Night.jd_of(_unix(SEOUL_FROM) + index * 10800), here).angle_to(Night.toward(want[0], want[1])))
			t.ok(off < 0.1, "서울에서 본 %s 이 JPL 값과 0.1도 안쪽으로 맞는다(%.3f)" % [id, off])
	for index: int in range(4):
		var off := rad_to_deg(sky.face("sol.venus", Night.jd_of(_unix(SYDNEY_FROM) + index * 14400), {"lat": -33.87, "lon": 151.21}).angle_to(Night.toward(SYDNEY_VENUS[index][0], SYDNEY_VENUS[index][1])))
		t.ok(off < 0.1, "시드니에서 본 금성도 맞는다(%.3f)" % off)
	var jd: float = Night.jd_of(_unix("2026-12-31T10:00:00"))
	var pole: Dictionary = Night.spot(sky.face("polaris.isle", jd, here))
	t.ok(absf(pole["alt"] - 37.55) < 1.0 and (pole["az"] < 1.5 or pole["az"] > 358.5), "북극성은 북쪽에, 사는 곳의 위도만큼 높이 있다")
	# 창밖 그림에 그리는 별(은하 좌표를 돌린 것)과 이웃의 자리를 따로 셈한 것이 같은 곳을 가리킨다
	var dome: Basis = Night.dome(jd, here)
	var near := 0.0
	var bright := 0
	for index: int in range(Picture.stars()[0].size()):
		if Picture.stars()[1][index] < 0.2:
			bright += 1
		near = maxf(near, (dome * Picture.stars()[0][index]).dot(sky.face("sirius.isle", jd, here)))
	t.ok(near > cos(deg_to_rad(0.1)), "그림의 시리우스와 시간표의 시리우스가 같은 자리다")
	t.ok(Picture.stars()[0].size() > 700 and Picture.stars()[0].size() < 1200 and bright >= 7 and bright <= 11, "맨눈으로 보이는 별이 알맞게 있다: %d, 0.2등급보다 밝은 별 %d" % [Picture.stars()[0].size(), bright])
	var full: Dictionary = sky.phase(Night.jd_of(_unix("2026-12-24T01:28:00")))
	t.ok(full["lit"] > 0.995, "2026년 12월 24일은 보름이다(%.3f)" % full["lit"])


static func _clocks(t) -> void:
	t.suite("tonight_clocks")
	var at := func(city: String, words: String) -> String: return Cities.clock(Cities.of(city), _unix(words))
	t.eq(at.call("seoul", "2026-12-31T10:00:00"), "19:00", "서울은 아홉 시간 빠르다")
	t.eq(at.call("delhi", "2026-12-31T10:00:00"), "15:30", "뉴델리는 다섯 시간 반 빠르다")
	t.eq(at.call("london", "2027-03-28T00:59:00") + at.call("london", "2027-03-28T01:00:00"), "00:5902:00", "런던은 3월 마지막 일요일에 한 시간 당긴다")
	t.eq(at.call("paris", "2027-10-31T00:59:00") + at.call("paris", "2027-10-31T01:00:00"), "02:5902:00", "파리는 10월 마지막 일요일에 되돌린다")
	t.eq(at.call("newyork", "2027-03-14T06:59:00") + at.call("newyork", "2027-03-14T07:00:00"), "01:5903:00", "뉴욕은 3월 둘째 일요일 두 시에 당긴다")
	t.eq(at.call("newyork", "2027-11-07T05:59:00") + at.call("newyork", "2027-11-07T06:00:00"), "01:5901:00", "뉴욕은 11월 첫 일요일에 되돌린다")
	t.eq(at.call("sydney", "2027-04-03T15:59:00") + at.call("sydney", "2027-04-03T16:00:00"), "02:5902:00", "시드니는 4월 첫 일요일에 되돌린다")
	t.eq(at.call("sydney", "2027-10-02T15:59:00") + at.call("sydney", "2027-10-02T16:00:00"), "01:5903:00", "시드니는 10월 첫 일요일에 당긴다")
	t.eq(at.call("auckland", "2027-09-25T13:59:00") + at.call("auckland", "2027-09-25T14:00:00"), "01:5903:00", "오클랜드는 9월 마지막 일요일에 당긴다")
	t.eq(at.call("auckland", "2027-01-01T00:00:00"), "13:00", "오클랜드는 새해에 여름 시간이다")
	t.eq(at.call("vancouver", "2027-01-01T08:00:00") + at.call("vancouver", "2027-07-01T07:00:00"), "01:0000:00", "밴쿠버는 한 해 내내 같은 시각을 쓴다")


static func _nights(t, sky: RefCounted) -> void:
	t.suite("tonight_nights")
	var seoul: Dictionary = Cities.of("seoul")
	var night: Dictionary = sky.night(seoul, _unix("2026-12-31T10:00:00"))
	t.eq(Cities.clock(seoul, night["from"]).left(4) + Cities.clock(seoul, night["to"]).left(4), "17:307:3", "서울의 한겨울 밤은 다섯 시 반 넘어 어두워져 일곱 시 반에 밝는다")
	t.eq(sky.night(seoul, _unix("2026-12-31T19:00:00"))["noon"], night["noon"], "새벽 네 시에도 같은 밤이다")
	t.ok(sky.night(seoul, _unix("2027-01-01T00:00:00"))["noon"] > night["noon"], "아침이 되면 다음 밤을 보여 준다")
	t.ok(sky.shows("sol.venus", night, seoul)[0]["from"] > night["to"] - 4 * 3600.0, "이 무렵 금성은 새벽에만 뜬다")
	t.eq(sky.shows("vega.isle", night, seoul).size(), 2, "겨울의 직녀성은 초저녁과 새벽에 두 번 보인다")
	for day: int in range(0, 365, 30):
		for id: String in ["seoul", "sydney", "stockholm", "singapore", "honolulu"]:
			var city: Dictionary = Cities.of(id)
			var made: Dictionary = sky.night(city, _unix("2027-01-05T03:00:00") + day * 86400.0)
			var good := true
			var count := 0
			for neighbour: String in Night.PLANETS.keys() + Night.STARS.keys():
				var before := 0.0
				for one: Dictionary in sky.shows(neighbour, made, city):
					count += 1
					var middle: Dictionary = Night.spot(sky.face(neighbour, Night.jd_of((one["from"] + one["to"]) * 0.5), city))
					good = good and one["from"] >= made["from"] - 1.0 and one["to"] <= made["to"] + 1.0 and one["from"] > before and one["best"] >= one["from"] - 1.0 and one["best"] <= one["to"] + 1.0
					good = good and middle["alt"] >= Night.LOW - 0.5 and one["alt"] >= middle["alt"] - 0.5
					before = one["to"]
			t.ok(good, "%s, %d일째: 보인다고 한 동안은 어둡고 하늘에 떠 있다(%d)" % [id, day, count])
	var sydney: Dictionary = Cities.of("sydney")
	t.ok(sky.shows("polaris.isle", sky.night(sydney, _unix("2027-06-20T10:00:00")), sydney).is_empty(), "시드니에서는 북극성이 보이지 않는다")
	var stockholm: Dictionary = Cities.of("stockholm")
	t.ok(sky.shows("andromeda.library", sky.night(stockholm, _unix("2027-06-21T20:00:00")), stockholm).is_empty(), "스톡홀름의 한여름 밤은 은하가 보일 만큼 어두워지지 않는다")


static func _cities(t) -> void:
	t.suite("tonight_cities")
	var seen := {}
	var good := true
	for city: Dictionary in Cities.all():
		good = good and not seen.has(city["id"]) and Countries.has(city["land"]) and absf(city["lat"]) < 66.0 and absf(city["lon"]) <= 180.0
		good = good and absf(city["minutes"] / 4.0 - city["lon"]) < 45.0          # 시계가 해에서 세 시간 넘게 벗어나지 않는다
		for tongue: String in Say.TONGUES:
			good = good and not str(city["names"].get(tongue, "")).is_empty()
		seen[city["id"]] = true
	t.ok(good, "도시 %d곳의 자리와 시계와 열두 말 이름이 모두 있다" % seen.size())
	for index: int in range(Countries.CONTINENTS.size()):
		t.ok(Cities.listed(index).size() in range(1, 21), "%s 에서 고를 도시가 있고 한 장에 다 들어간다" % Countries.CONTINENTS[index][0])
	var now := _unix("2026-12-31T10:00:00")
	t.eq(Cities.guess(now, "KR", 540).get("id"), "seoul", "한국 시각의 한국말 기기는 서울로 어림한다")
	t.eq(Cities.guess(now, "US", -480).get("id"), "losangeles", "미국은 시간대로 가른다")
	t.eq(Cities.guess(_unix("2027-07-01T00:00:00"), "US", -420).get("id"), "losangeles", "여름 시간에도 맞다")
	t.ok(Cities.guess(now, "US", 540).is_empty() and Cities.guess(now, "EARTH", 0).is_empty(), "나라와 시간대가 어긋나면 묻는다")
	for id: String in Night.PLANETS.keys() + Night.STARS.keys():
		t.ok(id == Night.MOON or Sheet.SIGNS.has(id), "%s 을 알아보는 법이 있다" % id)
	for id: String in Night.STARS:
		t.ok(Sheet.SKY_NAMES.has(id), "%s 은 별 이름으로 부른다" % id)
