extends RefCounted
## 오늘 밤 진짜 하늘을 볼 도시. 목록(data/cities.json)에서 고르며, 기기의 위치는 묻지 않는다. 같은 나라 안이면 어느 도시를 골라도 하늘은 거의 같다.

const Say := preload("res://src/core/say.gd")
const Countries := preload("res://src/content/countries.gd")
const FILE := "res://data/cities.json"
const SUNDAY := 0

static var _all: Array = []


static func all() -> Array:
	if _all.is_empty():
		_all = JSON.parse_string(FileAccess.get_file_as_string(FILE))["cities"]
	return _all


static func of(id: String) -> Dictionary:
	for city: Dictionary in all():
		if city["id"] == id:
			return city
	return {}


static func name_of(city: Dictionary) -> String:
	return city["names"].get(Say.tongue, city["names"]["en"])


## 한 대륙(countries.gd 의 CONTINENTS)의 도시들. 적힌 차례대로
static func listed(continent: int) -> Array:
	return all().filter(func(city: Dictionary) -> bool: return Countries.continent_of(city["land"]) == continent)


## 그 도시의 시계가 세계시보다 앞선 만큼(분). 여름 시간을 쓰는 곳은 그때만 한 시간 더한다
static func minutes(city: Dictionary, unix: float) -> int:
	return int(city["minutes"]) + (60 if _summer(str(city["summer"]), int(city["minutes"]), unix) else 0)


## 그 도시의 날짜와 시각
static func local(city: Dictionary, unix: float) -> Dictionary:
	return Time.get_datetime_dict_from_unix_time(int(unix) + minutes(city, unix) * 60)


static func clock(city: Dictionary, unix: float) -> String:
	var date := local(city, unix)
	return "%02d:%02d" % [date["hour"], date["minute"]]


static func _summer(rule: String, standard: int, unix: float) -> bool:
	if rule.is_empty():
		return false
	var year: int = Time.get_datetime_dict_from_unix_time(int(unix) + standard * 60)["year"]
	match rule:
		"eu":          # 3월과 10월의 마지막 일요일, 세계시 1시
			return unix >= _sunday(year, 3, -1) + 3600 and unix < _sunday(year, 10, -1) + 3600
		"us":          # 3월 둘째 일요일 2시부터 11월 첫 일요일 2시(여름 시간)까지
			return unix >= _sunday(year, 3, 2) + 7200 - standard * 60 and unix < _sunday(year, 11, 1) + 3600 - standard * 60
		"au":          # 10월 첫 일요일 2시부터 4월 첫 일요일 3시(여름 시간)까지
			return unix >= _sunday(year, 10, 1) + 7200 - standard * 60 or unix < _sunday(year, 4, 1) + 7200 - standard * 60
		"nz":          # 9월 마지막 일요일 2시부터 4월 첫 일요일 3시(여름 시간)까지
			return unix >= _sunday(year, 9, -1) + 7200 - standard * 60 or unix < _sunday(year, 4, 1) + 7200 - standard * 60
	push_error("모르는 여름 시간 규칙: %s" % rule)
	return false


## 그 달의 count 째 일요일 0시(그곳의 날짜를 세계시처럼 센 것). -1 이면 마지막 일요일
static func _sunday(year: int, month: int, count: int) -> int:
	if count < 0:
		var next := int(Time.get_unix_time_from_datetime_dict({"year": year, "month": month + 1, "day": 1, "hour": 0, "minute": 0, "second": 0})) - 86400
		return next - posmod(int(Time.get_datetime_dict_from_unix_time(next)["weekday"]) - SUNDAY, 7) * 86400
	var first := int(Time.get_unix_time_from_datetime_dict({"year": year, "month": month, "day": 1, "hour": 0, "minute": 0, "second": 0}))
	return first + (posmod(SUNDAY - int(Time.get_datetime_dict_from_unix_time(first)["weekday"]), 7) + (count - 1) * 7) * 86400


## 기기의 나라와 시간대로 어림한 도시. 어림할 수 없으면 빈 것
static func guess(unix: float, land: String = Countries.guess(), here: int = int(Time.get_time_zone_from_system()["bias"])) -> Dictionary:
	for city: Dictionary in all():
		if city["land"] == land and minutes(city, unix) == here:
			return city
	return {}
