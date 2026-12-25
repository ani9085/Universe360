extends RefCounted
## 진짜 산과 강 이야기(data/worlds/land.json). 확인한 태양계 천체에만 있고, 나머지 곳의 산과 강은 상상이다.

const JsonUtil := preload("res://src/core/json_util.gd")

const PATH := "res://data/worlds/land.json"

static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var loaded: Dictionary = JsonUtil.read(PATH)
		if loaded["ok"]:
			_data = loaded["data"]
		else:
			push_error("산과 강 이야기를 읽지 못했습니다: %s" % loaded["error"])
	return _data


static func has(place: String) -> bool:
	return data()["places"].has(place)


## '이곳은' 종이에 적는 글
static func words(place: String) -> String:
	return data()["places"][place]["words"]


## 산꼭대기에서 들려주는 한 줄
static func top(place: String) -> String:
	return data()["places"][place]["top"]
