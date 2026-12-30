extends RefCounted
## 지도의 종이에 적을 글을 자료에서 만든다. 자료에 없는 값은 적지 않고, 모형과 상상은 그렇다고 밝힌다.

const Say := preload("res://src/core/say.gd")
const Schema := preload("res://src/contracts/schema.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Korean := preload("res://src/core/korean.gd")
const JsonUtil := preload("res://src/core/json_util.gd")
const Cosmos := preload("res://src/catalog/cosmos.gd")
const Own := preload("res://src/content/own_world.gd")
const HomeSheet := preload("res://scenes/ui/home_sheet.gd")
const PlaceSheet := preload("res://scenes/ui/place_sheet.gd")

const PATH := "res://data/cosmos/sights.json"
const LIGHT_KMS := 299792.458
const YEAR := 365.25 * 86400.0
const SUN_K := 5772.0
const NOT_YET := "우체국 길이 아직 없는 곳이에요. 눈으로만 구경해요."

static var _sights: Dictionary = {}

var _session: RefCounted


func _init(session: RefCounted) -> void:
	_session = session
	if _sights.is_empty():
		var loaded: Dictionary = JsonUtil.read(PATH)
		if loaded["ok"]:
			_sights = loaded["data"]
		else:
			push_error("구경거리 글을 읽지 못했습니다: %s" % loaded["error"])


# ───────────────────────── 넓이마다의 설명 ─────────────────────────

func family_name(root: String) -> String:
	match root:
		"sol":
			return Say.t("태양계")
		"andromeda":
			return Say.t("맨뒷장 둘레")
	return Say.t("중계소 둘레") if _session.worlds.is_relay(root) else Say.t("별 식구")


## 가장 바깥 행성까지 빛이 가는 시간
func family_size(root: String) -> String:
	var far := 0.0
	for id: String in _session.catalog.system_bodies(root):
		var body: Dictionary = _session.catalog.get_body(id)
		if body.get("parent_id") == root and body["kind"] == "planet" and body.get("orbit_radius_km") != null:
			far = maxf(far, float(body["orbit_radius_km"]))
	return "" if far <= 0.0 else Say.t("빛으로 %s") % PlaceSheet.span_text(far / LIGHT_KMS)


func about(stop: String, root: String, id: String) -> String:
	match stop:
		"near":
			if _session.worlds.is_relay(root):
				return Say.t("블랙홀 둘레에서 빛이 휘는 길을 하나하나 셈해서 그렸어요. 수줍은 얼굴만 장난이에요.")
			if _session.catalog.is_imagined(id):
				match root:
					"andromeda":
						return Say.t("상상으로 지은 곳이에요. 안드로메다 은하는 정말 있어요.")
					"kepler16":
						return Say.t("상상으로 지은 곳이에요. 케플러-16b와 두 해는 정말 있어요.")
				return Say.t("별에는 내릴 수 없어서, 곁에 정거장을 상상으로 지었어요. 별빛이 지구의 햇빛만큼 비치는 자리예요.")
			return Say.t("가까이에서 본 모습이에요. 햇빛이 드는 쪽은 오늘의 진짜 방향이고, 무늬는 그림이에요.")
		"family":
			match root:
				"sol":
					return Say.t("행성 여덟, 왜행성 다섯, 달 스물하나를 그렸어요. 방향은 오늘의 진짜 방향이고, 거리와 크기는 보기 쉽게 줄였어요.")
				"gaiabh1":
					return Say.t("가스 원반이 없어서 캄캄해요. 곁의 별이 흔들리는 걸 보고 블랙홀이 있다는 걸 알아냈어요.")
				"cygx1":
					return Say.t("푸른 별에서 끌려온 가스가 원반이 되어 돌아요. 우리 쪽으로 다가오는 가스가 더 밝아요.")
				"sgra":
					return Say.t("우리 은하 한가운데예요. S2라는 별은 이 블랙홀을 16년에 한 바퀴 돌아요. 별들의 자리는 그림이에요.")
				"m87":
					return Say.t("가스 기둥이 빛에 가까운 빠르기로 뿜어 나와요. 눈에 보이는 부분만 5천 광년이나 돼요.")
				"andromeda":
					return Say.t("안드로메다 은하 끝자락의 상상 속 별이에요. 뒤에 펼쳐진 것은 안드로메다 은하의 모형이에요.")
				"sirius":
					return Say.t("밤하늘에서 가장 밝은 별과, 그 곁을 50년에 한 바퀴 도는 작은 별이에요. 작은 별은 지구만 한데 무게는 태양과 비슷해요.")
				"tauceti":
					return Say.t("태양을 닮은 이웃 별이에요. 1960년에 지구 사람들이 처음으로 귀를 기울여 본 별 둘 가운데 하나예요.")
				"altair":
					return Say.t("하루에 세 바퀴쯤 도는 별이에요. 너무 빨리 돌아서 허리가 불룩해요.")
				"vega":
					return Say.t("태양보다 47배 밝은 별이에요. 둘레에 먼지 원반이 넓게 퍼져 있어요.")
				"pleiades":
					return Say.t("좀생이별 가운데 가장 밝은 알키오네예요. 한 구름에서 함께 태어난 별이 둘레에 천 개도 넘게 있어요.")
				"polaris":
					return Say.t("지구의 축이 가리키는 별이에요. 크고 누런 별 곁을 작은 별이 29년에 한 바퀴 돌아요.")
				"betelgeuse":
					return Say.t("태양 자리에 놓으면 화성 길을 지나 소행성대까지 덮을 만큼 커다란 별이에요. 여기서는 크기를 많이 줄여서 그렸어요.")
			if root == "kepler16":
				return Say.t("별 두 개가 41일에 한 바퀴씩 서로를 돌고, 행성 하나가 그 둘을 한꺼번에 돌아요. 거리와 크기는 보기 쉽게 줄였어요.")
			var count: int = _session.catalog.system_bodies(root).filter(func(other: String) -> bool: return _session.catalog.get_body(other)["kind"] == "planet").size()
			return Say.t("행성 %d개가 도는 별이에요. 도는 빠르기의 비율은 진짜이고, 거리와 크기는 보기 쉽게 줄였어요.") % count
		"stars":
			return Say.t("맨눈에 보이는 별 %s개를 진짜 자리에 놓았어요. 고리를 두른 점은 행성을 거느린 별이에요. 하나씩 눌러 보세요.") % Ui.thousands(Cosmos.count("sky_stars"))
		"arm":
			return Say.t("지금까지 찾은 외계행성은 %s개예요. 거리를 아는 별 %s개에 고리를 둘렀어요. 한쪽으로 길게 뻗은 무리는 케플러 망원경이 오래 바라본 하늘이에요.") % [
					Ui.thousands(Cosmos.count("planets")), Ui.thousands(Cosmos.count("mapped_hosts"))]
		"galaxy":
			return Say.t("별이 천억에서 4천억 개 모인 우리 은하예요. 원반은 모형이고, 점으로 찍은 별무리 %s개는 진짜 자리예요.") % Ui.thousands(
					Cosmos.count("globular_clusters") + Cosmos.count("open_clusters"))
		"group":
			return Say.t("가장 가까운 큰 은하 안드로메다까지 빛으로 250만 년이 걸려요. 은하는 모양이 보이게 크기만 키웠고, 자리는 진짜예요.")
		"web":
			return Say.t("점 하나가 은하 하나예요. %s개를 진짜 자리에 놓았더니 그물처럼 이어져요. 텅 빈 띠는 우리 은하의 먼지에 가려 못 본 곳이에요.") % Ui.thousands(Cosmos.count("galaxies"))
	return Say.t("지금 볼 수 있는 우주의 끝이에요. 벽의 얼룩은 우주가 38만 살일 때 떠난 빛을 흉내 낸 모형이에요. 그 너머의 빛은 아직 오는 중이에요.")


# ───────────────────────── 고른 것 ─────────────────────────

func describe(pick: String, state: Dictionary) -> Dictionary:
	if pick.begins_with("host:"):
		return _host(Cosmos.hosts()[int(pick.get_slice(":", 1))])
	if pick == "mark:momz14":
		return {"title": "MoM-z14", "subtitle": Say.t("지금까지 확인한 가장 먼 은하"), "rows": [[Say.t("거리"), Say.t("지금은 339억 광년쯤 떨어져 있어요(셈한 값).")], [Say.t("기록"), Say.t("2026년 초까지 알려진 기록이에요.")]],
				"words": Say.t("빅뱅에서 2억 8천만 년이 지났을 무렵의 모습이에요. 그때 떠난 빛이 이제 도착했어요."), "note": Say.t(NOT_YET)}
	if pick.begins_with("mark:"):
		return _landmark(pick.get_slice(":", 1))
	if pick == "voyager1":
		return {"title": Say.t("보이저 1호"), "subtitle": Say.t("사람이 가장 멀리 보낸 물건"), "rows": [[Say.t("거리"), Say.t("지구에서 빛으로 하루가 걸리는 곳을 2026년 11월에 지났어요.")]],
				"words": Say.t("1977년에 떠나 지금도 가고 있어요. 안에 실린 금빛 음반에는 '안녕하세요'라는 우리말 인사도 담겨 있어요.")}
	return _body(pick, state)


func _body(id: String, state: Dictionary) -> Dictionary:
	var catalog: RefCounted = _session.catalog
	var worlds: RefCounted = _session.worlds
	var body: Dictionary = catalog.get_body(id)
	var here: String = state["ship"]["body_id"]
	var routed: bool = _session.balance.has_route(id)
	var data := {"title": catalog.short_name(id), "rows": []}
	if routed:
		data["words"] = worlds.arrive_text(id)
		var title: String = worlds.title(id)
		data["subtitle"] = title if title != data["title"] else _kind_name(body)
		var post: Dictionary = _session.bond.delivery(state)
		if not post.is_empty() and post["to"] == id:
			data["rows"].append([Say.t("편지"), (Say.t("%s에게 보여 줄 봉투가 있어요.") if post.get("shows", false) else Say.t("%s에게 전할 편지가 있어요.")) % post["to_name"]])
		if id == Own.PLANET and Own.settled():
			data["rows"].append([Say.t("한 해"), HomeSheet.year_text(Own.year_days(Own.now()))])
		if worlds.has_world(id):
			var known: bool = state["bonds"].has(id)
			var points: int = Schema.bond_of(state, id)["points"]
			data["rows"].append([Say.t("친밀도"), _session.balance.bond_level_name(_session.balance.bond_level(points)) if known else Say.t("아직 만나지 않았어요.")])
		elif worlds.is_relay(id):
			var best: int = int(state["relays"].get(id, {}).get("best", 0))
			data["rows"].append([Say.t("새총"), Say.t("별 %d개를 받았어요.") % best if best > 0 else Say.t("아직 쏘아 보지 않았어요.")])
			if body.get("solar_masses") != null:
				data["rows"].append([Say.t("무게"), Say.fit(Say.t("태양의 %s 배예요.") % Ui.korean_number(float(body["solar_masses"])))])
				data["subtitle"] = Say.t("블랙홀 중계소")
	else:
		data["words"] = str(_sights.get("bodies", {}).get(id, ""))
		if str(data["words"]).is_empty() and body["kind"] == "star":
			var around: int = catalog.system_bodies(id).filter(func(other: String) -> bool: return catalog.get_body(other)["kind"] == "planet").size()
			data["words"] = Say.t("행성 %d개가 이 별을 돌아요. 저마다 해가 뜨고 지는 곳이에요.") % around if around > 1 else Say.t("행성 하나가 이 별을 돌아요.")
		elif str(data["words"]).is_empty():
			data["words"] = Say.t("%s 안쪽에서 %s 행성이에요.") % [Say.named(catalog.short_name(str(body["parent_id"]))), _ordinal(id)]
		data["subtitle"] = _kind_name(body)
		for fact: Array in PlaceSheet.facts(_session, id):
			if fact[0] != Say.t("거리"):
				data["rows"].append(fact)
		if body["kind"] == "star" and body.get("temperature_k") != null and body.get("solar_radii") == null:
			data["rows"].append([Say.t("온도"), Say.t("겉이 %s도쯤 돼요.") % Ui.thousands(snappedf(float(body["temperature_k"]) - 273.0, 100.0))])
		data["note"] = Say.t(NOT_YET)
		if body["kind"] == "star" and _session.worlds.has_world(id + ".isle"):
			data["note"] = Say.t("별에는 내릴 수 없어요. 곁에 있는 정거장에서 올려다봐요.")
		elif body["kind"] in ["star", "pulsar"]:
			data["note"] = Say.t("별에는 내릴 수 없어요. 둘레를 도는 행성에 내려 봐요.")
	if id != here:
		var span := light_between(here, id)
		if not span.is_empty():
			data["rows"].append([Say.t("빛으로"), Say.t("여기서 %s 걸려요.") % span])
	return data


func _ordinal(id: String) -> String:
	var parent: String = str(_session.catalog.get_body(id)["parent_id"])
	var family: Array = _session.catalog.system_bodies(_session.catalog.system_of(id)).filter(func(other: String) -> bool: return _session.catalog.get_body(other).get("parent_id") == parent)
	family.sort_custom(func(a: String, b: String) -> bool: return float(_session.catalog.get_body(a)["orbit_radius_km"]) < float(_session.catalog.get_body(b)["orbit_radius_km"]))
	return [Say.t("첫 번째"), Say.t("두 번째"), Say.t("세 번째"), Say.t("네 번째"), Say.t("다섯 번째"), Say.t("여섯 번째"), Say.t("일곱 번째"), Say.t("여덟 번째")][clampi(family.find(id), 0, 7)]


func _kind_name(body: Dictionary) -> String:
	match str(body["kind"]):
		"star":
			return Say.t("우리의 별") if body["id"] == "sol" else Say.t("별")
		"moon":
			return Say.t("%s의 달") % Say.named(_session.catalog.short_name(str(body["parent_id"])))
		"dwarf":
			return Say.t("왜행성")
		"pulsar":
			return Say.t("등대처럼 깜빡이는 죽은 별(펄서)")
		"blackhole":
			return Say.t("블랙홀")
		"galaxy":
			return Say.t("은하")
		"planet":
			return Say.t("태양계의 행성") if str(body["id"]).begins_with("sol.") else Say.t("외계행성")
	return ""


## 두 곳 사이를 빛이 가는 시간. 셈할 수 없으면 빈 글.
func light_between(from: String, to: String) -> String:
	var years: float = _session.ephemeris.distance_ly(from, to, _session.current_jd())
	return "" if years <= 0.0 else PlaceSheet.span_text(years * YEAR)


func _landmark(id: String) -> Dictionary:
	for mark: Dictionary in Cosmos.facts().get("landmarks", []):
		if mark["id"] != id:
			continue
		var far: float = float(mark["distance"]) * (1.0e6 if mark["level"] == "galaxies" else 1.0)
		var words := Ui.korean_number(far) if far >= 100.0 else Say.fit("%.1f" % far)
		return {"title": mark["name"], "words": mark["note"], "note": Say.t(NOT_YET),
				"subtitle": {"near": Say.t("가까운 별"), "milkyway": Say.t("우리 은하 안"), "galaxies": Say.t("우리 은하 밖")}[mark["level"]],
				"rows": [[Say.t("거리"), Say.t("%s 광년이에요.") % words], [Say.t("별빛"), Say.t("지금 보이는 빛은 %s 년 전에 떠났어요.") % words]]}
	return {"title": id}


# ───────────────────────── 외계행성을 거느린 별 ─────────────────────────

func host_name(raw: String) -> String:
	return str(_sights.get("hosts", {}).get(raw, raw))


func _host(star: Array) -> Dictionary:
	var planets: Array = star[4]
	var far := Vector3(float(star[1][0]), float(star[1][1]), float(star[1][2])).length()
	var rows: Array = [[Say.t("거리"), Say.fit(Say.t("%s 광년. 지금 보이는 빛은 그만큼 오래전에 떠났어요.") % (Ui.korean_number(far) if far >= 100.0 else "%.1f" % far))]]
	if star[2] != null:
		var kelvin := float(star[2])
		var compare := Say.t("태양과 비슷해요.") if absf(kelvin - SUN_K) < 300.0 else (Say.t("태양보다 뜨거워요.") if kelvin > SUN_K else Say.t("태양보다 차가워요."))
		rows.append([Say.t("별"), Say.t("겉이 %s도쯤이에요. %s") % [Ui.thousands(snappedf(kelvin - 273.0, 100.0)), compare]])
	var sizes: Array = []
	var years: Array = []
	var days: Array = []
	for planet: Array in planets:
		if planet[2] != null:
			sizes.append(float(planet[2]))
		if planet[1] != null:
			days.append(float(planet[1]))
		if planet[4] != null:
			years.append(int(planet[4]))
	if not sizes.is_empty():
		rows.append([Say.t("크기"), Say.fit(Say.t("지구 지름의 %s배예요.") % _times(sizes.min())) if sizes.size() == 1 or is_equal_approx(sizes.min(), sizes.max())
				else Say.fit(Say.t("지구 지름의 %s배에서 %s배까지 있어요.") % [_times(sizes.min()), _times(sizes.max())])])
	if not days.is_empty():
		rows.append([Say.t("한 해"), Say.fit(Say.t("%s 지구 날로 %s일이에요.") % ["" if days.size() == 1 else Say.t("가장 짧은 곳은"), ("%.1f" % days.min()) if days.min() < 20.0 else Ui.korean_number(round(days.min()))])])
		rows[-1][1] = str(rows[-1][1]).strip_edges()
	if not years.is_empty():
		rows.append([Say.t("찾은 해"), Say.t("%d년에 찾았어요.") % years.min() if years.min() == years.max() else Say.t("%d년부터 하나씩 찾았어요.") % years.min()])
	return {"title": host_name(star[0]), "subtitle": Say.t("행성을 거느린 별") if int(star[3]) <= 1 else Say.t("별 %d개가 함께 있는 곳") % int(star[3]), "rows": rows,
			"words": Say.t("행성 %d개를 찾았어요. 크기 순서는 진짜이고, 색은 뜨거운 정도예요.") % planets.size() if planets.size() > 1 else Say.t("행성 하나를 찾았어요. 색은 뜨거운 정도예요."),
			"planets": [float(star[2]) if star[2] != null else SUN_K, planets], "note": Say.t(NOT_YET)}


static func _times(value: float) -> String:
	return Say.fit("%.1f" % value) if value < 10.0 else str(int(round(value)))


## 가장 먼 은하의 자리(광년, 은하 좌표). 방향은 논문에 적힌 자리이고 거리는 셈한 값이다.
func farthest_at() -> Vector3:
	var spot: Dictionary = _sights.get("farthest", {})
	var rows: Array = Cosmos.facts().get("icrs_to_galactic", [])
	if spot.is_empty() or rows.size() < 3:
		return Vector3.ZERO
	var ra := deg_to_rad(float(spot["ra_deg"]))
	var dec := deg_to_rad(float(spot["dec_deg"]))
	var way := [cos(dec) * cos(ra), cos(dec) * sin(ra), sin(dec)]
	var out := Vector3.ZERO
	for row: int in range(3):
		out[row] = float(rows[row][0]) * way[0] + float(rows[row][1]) * way[1] + float(rows[row][2]) * way[2]
	return out * float(spot["billion_ly"]) * 1.0e9


# ───────────────────────── 날아가는 동안의 편지 ─────────────────────────

## 떠다니는 편지 다섯 통. [[제목, 문장]…]
func journey(from: String, to: String, tunnel: bool) -> Array:
	var out: Array = []
	var pool: Array = (_sights.get("journey", []) as Array).duplicate(true)
	if tunnel:
		out.append(pool[0])
	pool.pop_front()
	var name_: String = _session.catalog.short_name(to)
	if to != Schema.EARTH:
		for fact: Array in PlaceSheet.facts(_session, to):
			if fact[0] != Say.t("거리"):
				out.append([name_ + (": %s" % fact[0]), fact[1]])
	if _session.worlds.is_relay(to):
		out.append([name_, about("family", to, to)])
	var turn: int = int(_session.state()["tick"]) + from.length()
	while out.size() < 5 and not pool.is_empty():
		out.append(pool.pop_at(posmod(turn, pool.size())))
	return out.slice(0, 5)
