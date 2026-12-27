extends RefCounted
## 보물 상자에 든 이야기. 태양계에는 사람이 정말로 남기거나 보낸 물건이 묻혀 있고,
## 먼 별에는 그곳에 지금 막 닿은 '지구의 옛 빛'이 떠나던 무렵의 지구 소식이 묻혀 있다.
## 글과 그림은 data/worlds/treasures.json 에 있고, 확인한 곳은 docs/data-sources.md '보물찾기' 절에 있다.

const Say := preload("res://src/core/say.gd")
const JsonUtil := preload("res://src/core/json_util.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Ephemeris := preload("res://src/catalog/ephemeris.gd")

const PATH := "res://data/worlds/treasures.json"
const EARTH := "sol.earth"

static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var loaded: Dictionary = JsonUtil.read(PATH)
		if loaded["ok"]:
			_data = loaded["data"]
		else:
			push_error("보물 이야기를 읽지 못했습니다: %s" % loaded["error"])
	return _data


## 진짜 물건이 남아 있거나 가 있는 곳인지. 아니면 옛 빛이 묻힌 곳이다.
static func is_thing(id: String) -> bool:
	return data()["places"].has(id)


## 그곳의 보물 {name, words: [문장…], where, art, inks}
static func of(session: RefCounted, id: String) -> Dictionary:
	if is_thing(id):
		return data()["places"][id]
	var years: float = session.ephemeris.distance_ly(EARTH, id, session.current_jd())
	if years <= 0.0:
		years = float(session.catalog.distance_ly(id))
	var row := news(id, years, session.current_jd())
	var kind: Dictionary = data()["kinds"][row["kind"]]
	var span := Ui.korean_number(roundf(years) if years < 1000.0 else snappedf(years, pow(10.0, floorf(log(years) / log(10.0)) - 1.0)))
	return {"name": Say.t("%s년 전 지구의 빛") % span, "art": kind["art"], "inks": kind["inks"],
			"words": [Say.t("지금 이곳에 닿는 지구의 빛은 %s년쯤 전에 지구를 떠났어요. 여기서 지구를 보면 그때의 지구가 보이는 셈이에요.") % span, row["words"]],
			"where": Say.t("빛은 한 해에 1광년을 가요. 그래서 먼 곳을 볼수록 더 옛날이 보여요.")}


## 빛이 지구를 떠난 해와 가장 가까운 소식 {year, kind, words}
static func news(id: String, years: float, jd: float) -> Dictionary:
	var left := float(Ephemeris.jd_to_calendar(jd)["year"]) - years
	var chosen: Variant = data()["seen"].get(id)
	var best: Dictionary = {}
	var closest := INF
	for row: Dictionary in data()["light"]:
		var gap := absf(float(row["year"]) - left)
		if chosen != null and int(row["year"]) == int(chosen):
			return row
		if gap < closest:
			closest = gap
			best = row
	return best
