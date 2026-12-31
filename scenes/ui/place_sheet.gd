extends "res://scenes/ui/sheet.gd"
## '이곳은' 종이. 진짜 숫자(중력·거리·크기), 찾은 물건의 이야기, 그리고 상상으로 꾸민 것을 나누어 적는다.

const Schema := preload("res://src/contracts/schema.gd")
const Korean := preload("res://src/core/korean.gd")
const Exo := preload("res://src/catalog/exo_catalog.gd")
const Alien := preload("res://src/content/alien.gd")
const Land := preload("res://src/content/land.gd")
const Maker := preload("res://src/content/maker.gd")

var _main: Node


func setup_place(main: Node, place: String, sky_sentence: String) -> void:
	_main = main
	var session: RefCounted = main.session
	var name__: String = session.catalog.short_name(place)
	setup(session.worlds.title(place), 1120, {"subtitle": Say.t("%s. 천문학 자료에 적힌 이름은 %s") % [name__, Exo.official(place)] if Exo.has(place) else Say.after(name__, session.worlds.world(place).get("concept", ""))})
	body.add_child(Ui.para(session.worlds.arrive_text(place), 1020, Ui.HEAD))
	body.add_child(Ui.gap(6))
	var line := Ui.row(64)
	body.add_child(line)

	var left := Ui.column(14)
	left.custom_minimum_size.x = 470
	line.add_child(left)
	var beside_star := not _real_star(session, place).is_empty()
	left.add_child(Ui.text(Say.t("정거장은 상상이지만 별은 진짜예요") if beside_star else (Say.t("이곳은 상상으로 지은 곳이에요") if session.catalog.is_imagined(place) else Say.t("진짜 숫자")), Ui.BODY, Ui.INK, true))
	var told := facts(session, place)
	var names := Ui.widest(told.map(func(fact: Array) -> String: return fact[0]), Ui.BODY, 84.0)
	for fact: Array in told:
		var row_ := Ui.row(20)
		var name_ := Ui.text(fact[0], Ui.BODY, Ui.INK_SOFT)
		name_.custom_minimum_size.x = names
		name_.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row_.add_child(name_)
		row_.add_child(Ui.para(fact[1], 450.0 - names))
		left.add_child(row_)

	var right := Ui.column(12)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(right)
	var found: Dictionary = session.worlds.found(place)
	var got: Array = Schema.bond_of(session.state(), place)["found"]
	right.add_child(Ui.text("%s %d/%d" % [found["name"], got.size(), session.balance.found_count(place)], Ui.BODY, Ui.INK, true))
	for index: int in range(found["items"].size()):
		var item: Array = found["items"][index]
		if index in got:
			var entry := Ui.column(0)
			entry.add_child(Ui.text(item[0], Ui.BODY))
			entry.add_child(Ui.para(item[1], 470, Ui.SMALL, Ui.INK_SOFT))
			right.add_child(entry)
	if got.size() < found["items"].size():
		right.add_child(Ui.para(Say.t("아직 %d개가 숨어 있어요. 이웃에게 물어보면 어느 쪽인지 알려 줘요.") % (found["items"].size() - got.size()), 470, Ui.SMALL, Ui.INK_SOFT))

	if Land.has(place):
		var land := Ui.column(4)
		land.add_child(Ui.text(Say.t("진짜 산과 강"), Ui.BODY, Ui.INK, true))
		land.add_child(Ui.para(Land.words(place), 1020))
		body.add_child(Ui.gap(6))
		body.add_child(land)
	body.add_child(Ui.gap(6))
	var made_up := Say.t("%s 이웃, 땅 모양과 자원, %s 이야기로 꾸몄어요.") % ([Say.t("정거장과"), Say.t("이곳의 중력은")] if beside_star else [Say.t("마을과"), Say.t("행성의 크기는")])
	if not sky_sentence.is_empty():
		made_up += " " + sky_sentence
	body.add_child(Ui.para(made_up, 1020, Ui.SMALL, Ui.INK_SOFT))
	var more := Ui.link(Say.t("진짜 숫자가 적힌 카드 보기"), func() -> void: main.open_card(place), Ui.BODY)
	var links := Ui.row(32)
	if place != Maker.PLACE:                  # 상상으로 지은 행성에는 진짜 숫자가 없다
		links.add_child(more)
	if Alien.has(place):
		links.add_child(Ui.link(Say.t("이곳의 말 보기"), func() -> void: main.open_tongue(place), Ui.BODY))
	if session.worlds.allows_base(place) and main.view.has_method("toggle_base"):
		links.add_child(Ui.link(Say.t("이곳에 기지 짓기"), func() -> void: main.view.toggle_base(), Ui.BODY))
	if main.view.has_method("can_watch") and main.view.can_watch():
		links.add_child(Ui.link(Say.t("가만히 구경하기"), func() -> void: main.view.watch(), Ui.BODY))
	if Schema.bond_of(session.state(), place)["dug"]:
		links.add_child(Ui.link(Say.t("찾은 보물 다시 보기"), func() -> void: main.open_treasure(place), Ui.BODY))
	body.add_child(links)


## 상상 정거장이 곁에 둔 진짜 별. 없으면 빈 것.
static func _real_star(session: RefCounted, place: String) -> Dictionary:
	var star: Dictionary = session.catalog.get_body(session.catalog.system_of(place))
	return star if session.catalog.is_imagined(place) and star.get("solar_radii") != null else {}


## 별을 태양과 견준 문장들
static func star_facts(star: Dictionary, beside: bool = false) -> Array:
	var out: Array = []
	var wide := float(star["solar_radii"])
	out.append([Say.t("별 크기") if beside else Say.t("크기"), Say.t("태양 지름의 %s배쯤이에요.") % _about(wide)])
	if star.get("solar_luminosities") != null:
		var light := float(star["solar_luminosities"])
		out.append([Say.t("별 밝기") if beside else Say.t("밝기"), Say.t("태양보다 %s배쯤 밝아요.") % _about(light) if light >= 1.0 else Say.t("태양의 %d%%쯤 돼요.") % int(round(light * 100.0))])
	if star.get("temperature_k") != null:
		var kelvin := float(star["temperature_k"])
		out.append([Say.t("별 온도") if beside else Say.t("온도"), Say.t("겉이 %s도쯤이에요. %s") % [Ui.thousands(snappedf(kelvin - 273.0, 100.0)),
				Say.t("태양과 비슷해요.") if absf(kelvin - 5772.0) < 300.0 else (Say.t("태양보다 뜨거워요.") if kelvin > 5772.0 else Say.t("태양보다 차가워요."))]])
	return out


static func _about(value: float) -> String:
	if value < 10.0:
		return Say.fit("%.1f" % value)
	return Ui.korean_number(snappedf(value, 1.0 if value < 100.0 else pow(10.0, floorf(log(value) / log(10.0)) - 1.0)))


## 자료에 있는 값만 문장으로. [[이름, 문장]…]
static func facts(session: RefCounted, place: String) -> Array:
	if Exo.has(place):
		return _exo_facts(session, place)
	var body_: Dictionary = session.catalog.get_body(place)
	var out: Array = []
	var gravity: Variant = body_.get("surface_gravity_ms2")
	var star := _real_star(session, place)
	if not star.is_empty():
		out.append_array(star_facts(star, true))
	elif not session.worlds.afloat(place).is_empty():
		out.append([Say.t("몸무게"), session.worlds.afloat(place)])
	elif gravity != null and place != Schema.EARTH:
		var weight: float = 30.0 * float(gravity) / 9.80665
		out.append([Say.t("몸무게"), Say.fit(Say.t("지구에서 30 kg인 아이가 %s kg쯤으로 느껴요.") % ("%.1f" % weight if weight < 10.0 else str(int(round(weight)))))])
	if place == Maker.PLACE:
		out.append([Say.t("거리"), Say.t("블랙홀 너머라 아무도 재지 못했어요.")])
		out.append([Say.t("크기"), Say.t("내려 볼 수 있는 다른 행성보다 두 배 커요. 걸어서 한 바퀴 돌면 1분이 넘게 걸려요.")])
		return out
	if place == Schema.EARTH:
		out.append([Say.t("햇빛"), Say.t("해를 떠난 빛은 8분 20초쯤 뒤에 이 마당에 닿아요.")])
	var distance := light_text(session, place)
	if not distance.is_empty():
		out.append([Say.t("거리"), distance])
	if body_.get("solar_radii") != null and float(body_["solar_radii"]) >= 0.1:
		out.append_array(star_facts(body_))
	elif body_.get("radius_km") != null and place != Schema.EARTH:
		var times: float = float(body_["radius_km"]) / 6371.0084
		out.append([Say.t("크기"), Say.fit(Say.t("지구 지름의 %s배예요.") % ("%.2f" % times if times < 1.0 else "%.1f" % times))])
	if body_.get("orbital_period_days") != null and body_["kind"] != "moon":
		var days: float = float(body_["orbital_period_days"])
		out.append([Say.t("한 해"), Say.t("해를 한 바퀴 도는 데 %s걸려요. 그사이 9억 4천만 km를 달려요.") % Say.t("365일이 조금 넘게 ") if place == Schema.EARTH
				else Say.fit(Say.t("별을 한 바퀴 도는 데 지구 날로 %s일이 걸려요.") % (Ui.korean_number(days) if days >= 20.0 else "%.1f" % days))])
	elif body_.get("orbital_period_days") != null:
		out.append([Say.t("한 바퀴"), Say.fit(Say.t("%s 한 바퀴 도는 데 지구 날로 %.1f일이 걸려요.") % [
				Korean.josa(session.catalog.short_name(body_["parent_id"]), "을"), float(body_["orbital_period_days"])])])
	if body_.get("equilibrium_temperature_k") != null:
		var warm := int(round(float(body_["equilibrium_temperature_k"]) - 273.15))
		out.append([Say.t("온도"), Say.t("공기가 없다고 셈하면 영하 %d도쯤이에요.") % -warm if warm < 0 else (Say.t("공기가 없다고 셈하면 영상 %d도쯤이에요.") % warm if warm < 100
				else Say.t("받는 별빛으로 셈하면 %s도쯤이에요.") % Ui.thousands(warm))])
	if body_.get("discovery_year") != null:
		out.append([Say.t("찾은 해"), Say.t("%d년에 찾았어요.") % int(body_["discovery_year"])])
	return out.map(func(row: Array) -> Array: return [row[0], Say.counted(row[1])])


## 자료에서 온 외계행성. 재지 못한 것은 재지 못했다고 적는다.
static func _exo_facts(session: RefCounted, place: String) -> Array:
	var made := Exo.traits(place)
	var out: Array = [[Say.t("거리"), light_text(session, place)]]
	out.append([Say.t("크기"), Say.fit(Say.t("지구 지름의 %s배예요.") % _times(float(made["radius"]))) if made["sized"] else Say.t("아직 재지 못했어요.")])
	out.append([Say.t("무게"), (Say.t("적어도 지구의 %s배예요.") if made["at_least"] else Say.t("지구의 %s배예요.")) % _times(float(made["mass"])) if made["weighed"] else Say.t("아직 재지 못했어요.")])
	if made["period"] != null:
		var days := float(made["period"])
		out.append([Say.t("한 해"), Say.fit(Say.t("지구의 %s년이에요.") % _times(days / 365.25)) if days >= 1000.0 else (Say.fit(Say.t("지구 날로 %s일이에요.") % (str(int(round(days))) if days >= 20.0 else "%.1f" % days))
				if days >= 1.0 else Say.t("%d시간이에요.") % int(round(days * 24.0)))])
	if made["warmth"] != null:
		var warm := int(round(float(made["warmth"]) - 273.15))
		out.append([Say.t("온도"), (Say.t("별빛으로 셈하면 영하 %s도쯤이에요.") if warm < 0 else Say.t("별빛으로 셈하면 영상 %s도쯤이에요.")) % Ui.thousands(absi(warm))])
	if made["doubted"]:
		out.append([Say.t("찾은 해"), Say.t("%d년에 발표됐어요. 정말 있는지는 과학자들이 아직 다투고 있어요.") % int(made["year"])])
	else:
		out.append([Say.t("찾은 해"), Say.t("%d년에 찾았어요.") % int(made["year"])])
	return out.map(func(row: Array) -> Array: return [row[0], Say.counted(row[1])])


static func _times(value: float) -> String:
	return Say.fit("%.2f" % value) if value < 1.0 else (Say.fit("%.1f" % value) if value < 10.0 else Ui.korean_number(round(value)))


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
	return Say.t("지금 지구에서 출발한 빛이 %s 뒤에 닿아요.") % span_text(years * 365.25 * 86400.0)


static func span_text(seconds: float) -> String:
	if seconds < 90.0:
		return Say.fit(Say.t("%.1f초") % seconds)
	if seconds < 5400.0:
		return Say.t("%d분") % int(round(seconds / 60.0))
	if seconds < 172800.0:
		return Say.fit(Say.t("%.1f시간") % (seconds / 3600.0))
	var years := seconds / 86400.0 / 365.25
	if years < 1.0:
		return Say.t("%d일") % int(round(seconds / 86400.0))
	return Say.fit(Say.t("%s년") % (("%.1f" % years) if years < 20.0 else Ui.korean_number(years)))
