extends "res://scenes/ui/sheet.gd"
## '이곳은' 종이. 진짜 숫자(중력·거리·크기), 찾은 물건의 이야기, 그리고 상상으로 꾸민 것을 나누어 적는다.

const Schema := preload("res://src/contracts/schema.gd")
const Korean := preload("res://src/core/korean.gd")

var _main: Node


func setup_place(main: Node, place: String, sky_sentence: String) -> void:
	_main = main
	var session: RefCounted = main.session
	setup(session.worlds.title(place), 1120, {"subtitle": "%s. %s" % [session.catalog.short_name(place), session.worlds.world(place).get("concept", "")]})
	body.add_child(Ui.para(session.worlds.arrive_text(place), 1020, Ui.HEAD))
	body.add_child(Ui.gap(6))
	var line := Ui.row(64)
	body.add_child(line)

	var left := Ui.column(14)
	left.custom_minimum_size.x = 470
	line.add_child(left)
	var beside_star := not _real_star(session, place).is_empty()
	left.add_child(Ui.text("정거장은 상상이지만 별은 진짜예요" if beside_star else ("이곳은 상상으로 지은 곳이에요" if session.catalog.is_imagined(place) else "진짜 숫자"), Ui.BODY, Ui.INK, true))
	for fact: Array in facts(session, place):
		var row_ := Ui.row(20)
		var name_ := Ui.text(fact[0], Ui.BODY, Ui.INK_SOFT)
		name_.custom_minimum_size.x = 84
		name_.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row_.add_child(name_)
		row_.add_child(Ui.para(fact[1], 366))
		left.add_child(row_)

	var right := Ui.column(12)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(right)
	var found: Dictionary = session.worlds.found(place)
	var got: Array = Schema.bond_of(session.state(), place)["found"]
	right.add_child(Ui.text("%s %d/%d" % [found["name"], got.size(), session.balance.found_count()], Ui.BODY, Ui.INK, true))
	for index: int in range(found["items"].size()):
		var item: Array = found["items"][index]
		if index in got:
			var entry := Ui.column(0)
			entry.add_child(Ui.text(item[0], Ui.BODY))
			entry.add_child(Ui.para(item[1], 470, Ui.SMALL, Ui.INK_SOFT))
			right.add_child(entry)
	if got.size() < found["items"].size():
		right.add_child(Ui.para("아직 %d개가 숨어 있어요. 이웃에게 물어보면 어느 쪽인지 알려 줘요." % (found["items"].size() - got.size()), 470, Ui.SMALL, Ui.INK_SOFT))

	body.add_child(Ui.gap(6))
	var made_up := "%s 이웃, 땅 모양과 자원, %s 이야기로 꾸몄어요." % (["정거장과", "이곳의 중력은"] if beside_star else ["마을과", "행성의 크기는"])
	if not sky_sentence.is_empty():
		made_up += " " + sky_sentence
	body.add_child(Ui.para(made_up, 1020, Ui.SMALL, Ui.INK_SOFT))


## 상상 정거장이 곁에 둔 진짜 별. 없으면 빈 것.
static func _real_star(session: RefCounted, place: String) -> Dictionary:
	var star: Dictionary = session.catalog.get_body(session.catalog.system_of(place))
	return star if session.catalog.is_imagined(place) and star.get("solar_radii") != null else {}


## 별을 태양과 견준 문장들
static func star_facts(star: Dictionary, prefix: String = "") -> Array:
	var out: Array = []
	var wide := float(star["solar_radii"])
	out.append([prefix + "크기", "태양 지름의 %s배쯤이에요." % _about(wide)])
	if star.get("solar_luminosities") != null:
		var light := float(star["solar_luminosities"])
		out.append([prefix + "밝기", "태양보다 %s배쯤 밝아요." % _about(light) if light >= 1.0 else "태양의 %d%%쯤 돼요." % int(round(light * 100.0))])
	if star.get("temperature_k") != null:
		var kelvin := float(star["temperature_k"])
		out.append([prefix + "온도", "겉이 %s도쯤이에요. %s" % [Ui.thousands(snappedf(kelvin - 273.0, 100.0)),
				"태양과 비슷해요." if absf(kelvin - 5772.0) < 300.0 else ("태양보다 뜨거워요." if kelvin > 5772.0 else "태양보다 차가워요.")]])
	return out


static func _about(value: float) -> String:
	if value < 10.0:
		return "%.1f" % value
	return Ui.korean_number(snappedf(value, 1.0 if value < 100.0 else pow(10.0, floorf(log(value) / log(10.0)) - 1.0)))


## 자료에 있는 값만 문장으로. [[이름, 문장]…]
static func facts(session: RefCounted, place: String) -> Array:
	var body_: Dictionary = session.catalog.get_body(place)
	var out: Array = []
	var gravity: Variant = body_.get("surface_gravity_ms2")
	var star := _real_star(session, place)
	if not star.is_empty():
		out.append_array(star_facts(star, "별 "))
	elif not session.worlds.afloat(place).is_empty():
		out.append(["몸무게", session.worlds.afloat(place)])
	elif gravity != null and place != Schema.EARTH:
		var weight: float = 30.0 * float(gravity) / 9.80665
		out.append(["몸무게", "지구에서 30 kg인 아이가 %s kg쯤으로 느껴요." % ("%.1f" % weight if weight < 10.0 else str(int(round(weight))))])
	if place == Schema.EARTH:
		out.append(["햇빛", "해를 떠난 빛은 8분 20초쯤 뒤에 이 마당에 닿아요."])
	var distance := light_text(session, place)
	if not distance.is_empty():
		out.append(["거리", distance])
	if body_.get("solar_radii") != null and float(body_["solar_radii"]) >= 0.1:
		out.append_array(star_facts(body_))
	elif body_.get("radius_km") != null and place != Schema.EARTH:
		var times: float = float(body_["radius_km"]) / 6371.0084
		out.append(["크기", "지구 지름의 %s배예요." % ("%.2f" % times if times < 1.0 else "%.1f" % times)])
	if body_.get("orbital_period_days") != null and body_["kind"] != "moon":
		var days: float = float(body_["orbital_period_days"])
		out.append(["한 해", "해를 한 바퀴 도는 데 %s걸려요. 그사이 9억 4천만 km를 달려요." % "365일이 조금 넘게 " if place == Schema.EARTH
				else "별을 한 바퀴 도는 데 지구 날로 %s일이 걸려요." % (Ui.korean_number(days) if days >= 20.0 else "%.1f" % days)])
	elif body_.get("orbital_period_days") != null:
		out.append(["한 바퀴", "%s 한 바퀴 도는 데 지구 날로 %.1f일이 걸려요." % [
				Korean.josa(session.catalog.short_name(body_["parent_id"]), "을"), float(body_["orbital_period_days"])]])
	if body_.get("equilibrium_temperature_k") != null:
		out.append(["온도", "공기가 없다고 셈하면 영하 %d도쯤이에요." % int(round(273.15 - float(body_["equilibrium_temperature_k"])))
				if float(body_["equilibrium_temperature_k"]) < 273.15 else "공기가 없다고 셈하면 영상 %d도쯤이에요." % int(round(float(body_["equilibrium_temperature_k"]) - 273.15))])
	if body_.get("discovery_year") != null:
		out.append(["찾은 해", "%d년에 찾았어요." % int(body_["discovery_year"])])
	return out


## 지구에서 빛으로 얼마나 걸리는지.
static func light_text(session: RefCounted, place: String) -> String:
	if place == Schema.EARTH:
		return ""
	var years: float = session.ephemeris.distance_ly(Schema.EARTH, place, session.current_jd())
	if years <= 0.0:
		var far: Variant = session.catalog.distance_ly(place)
		if far == null:
			return ""
		years = float(far)
	return "지금 지구에서 출발한 빛이 %s 뒤에 닿아요." % span_text(years * 365.25 * 86400.0)


static func span_text(seconds: float) -> String:
	if seconds < 90.0:
		return "%.1f초" % seconds
	if seconds < 5400.0:
		return "%d분" % int(round(seconds / 60.0))
	if seconds < 172800.0:
		return "%.1f시간" % (seconds / 3600.0)
	var years := seconds / 86400.0 / 365.25
	if years < 1.0:
		return "%d일" % int(round(seconds / 86400.0))
	return "%s년" % (("%.1f" % years) if years < 20.0 else Ui.korean_number(years))
