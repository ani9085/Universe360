extends RefCounted
## 빛 편지: 진짜 거리를 빛이 다녀오는 때, 부치고 읽는 규칙, 저장과 함께 가는 여행에서의 비밀.

const Schema := preload("res://src/contracts/schema.gd")
const Session := preload("res://src/core/session.gd")
const Say := preload("res://src/core/say.gd")
const Korean := preload("res://src/core/korean.gd")
const LightMail := preload("res://src/content/light_mail.gd")
const WallClock := preload("res://src/core/wall_clock.gd")
const SaveStore := preload("res://src/core/save_store.gd")
const Wire := preload("res://src/link/wire.gd")
const LightArt := preload("res://scenes/ui/light_art.gd")
const LightSlip := preload("res://scenes/ui/light_slip.gd")
const PairArt := preload("res://scenes/games/pairmail_art.gd")
const Doodles := preload("res://src/content/doodles.gd")

const NOW := 1798635600             ## 2026-12-30 13:00 UTC
const STAMPS: Array = ["hum", "umbrella", "hug"]


static func run(t: RefCounted) -> void:
	_words(t)
	_trips(t)
	_rules(t)
	_clock(t)
	_first(t)
	_saves(t)
	_secret(t)
	_dates(t)


static func _session(places: Array = LightMail.PLACES) -> RefCounted:
	var session: RefCounted = Session.new()
	session.autosave_enabled = false
	session.new_game(7)
	var state: Dictionary = session.state()
	state["hero"] = "haru"
	state["first_letter"] = true
	state["mail"] = 3
	for place: String in places:
		var bond := Schema.new_bond()
		bond["greeted"] = [0]
		state["bonds"][place] = bond
	session.router.restore(state)
	return session


static func _send(session: RefCounted, place: String, now: Variant = NOW, stamps: Variant = STAMPS) -> Dictionary:
	return session.dispatch({"type": "LIGHT_SEND", "place_id": place, "stamps": stamps, "now": now})


static func _read(session: RefCounted, place: String, now: Variant) -> Dictionary:
	return session.dispatch({"type": "LIGHT_READ", "place_id": place, "now": now})


## 곳마다 우표 125벌 어느 것에도 네 줄이 온다. 같은 말이 겹치지 않는다
static func _words(t: RefCounted) -> void:
	var session := _session()
	t.eq(LightMail.PLACES.size(), 13, "부칠 수 있는 곳은 태양계 열둘과 프록시마")
	for place: String in LightMail.PLACES:
		t.ok(place in session.worlds.world_ids(), "%s 는 이웃이 사는 곳이다" % place)
		t.ok(LightMail.OPENS.has(place) and LightMail.OWN[place][0] in LightMail.DAYS_, "%s 의 답장에는 첫 줄과 그곳만의 말이 있다" % place)
		t.ok(not Doodles.of(place).get("lines", []).is_empty(), "%s 의 손그림이 있다" % place)
		var bad := 0
		for mood: String in LightMail.MOODS:
			for day: String in LightMail.DAYS_:
				for wish: String in LightMail.WISHES:
					var lines := LightMail.reply(place, [mood, day, wish])
					if lines.size() != 4 or lines.any(func(line: String) -> bool: return line.is_empty() or line.contains("요.")):
						bad += 1
		t.eq(bad, 0, "%s 의 답장은 어느 우표에도 네 줄이고 친구의 말투다" % place)
	for page: Array in LightMail.PAGES:
		t.eq(page.size(), 5, "우표는 한 줄에 다섯")
		for id: String in page:
			t.ok(LightMail.NAMES.has(id) and (LightArt.ART.has(id) or not PairArt.art(id).is_empty()), "%s 우표의 이름과 그림이 있다" % id)
	t.ok(LightMail.fits(STAMPS), "세 장이 제자리에 맞는다")
	for wrong: Variant in [[], ["hum", "umbrella"], ["umbrella", "hum", "hug"], ["hum", "umbrella", "없음"], ["hum", "umbrella", 3], "hum", null]:
		t.ok(not LightMail.fits(wrong), "맞지 않는 우표는 받지 않는다: %s" % [wrong])


## 다녀오는 시간은 그날의 진짜 거리에서 나온다
static func _trips(t: RefCounted) -> void:
	var session := _session()
	var moon: float = session.bond.light_trip("sol.earth.moon", NOW)
	t.ok(moon > 2.36 and moon < 2.72, "달까지 다녀오는 데 2.4초에서 2.7초 (%.2f)" % moon)
	var mars_now: float = session.bond.light_trip("sol.mars", NOW)
	var mars_near: float = session.bond.light_trip("sol.mars", Time.get_unix_time_from_datetime_string("2027-02-20"))
	var mars_far: float = session.bond.light_trip("sol.mars", Time.get_unix_time_from_datetime_string("2028-05-20"))
	t.ok(mars_near < mars_now and mars_now < mars_far, "화성은 날마다 거리가 다르다 (%.1f, %.1f, %.1f분)" % [mars_near / 60.0, mars_now / 60.0, mars_far / 60.0])
	t.ok(absf(mars_near / 60.0 - 11.3) < 0.6 and absf(mars_far / 60.0 - 40.0) < 2.0, "가까울 때 11분, 멀 때 40분쯤이다")
	t.near(session.bond.light_trip("proxima.b", NOW) / 86400.0 / 365.25, 8.49, 0.02, "프록시마까지는 여덟 해 반")
	var last := 0.0
	for place: String in ["sol.earth.moon", "sol.venus", "sol.jupiter", "sol.saturn", "sol.uranus", "sol.neptune", "proxima.b"]:
		var trip: float = session.bond.light_trip(place, NOW)
		t.ok(trip > last, "%s 는 앞의 곳보다 멀다" % place)
		last = trip


static func _rules(t: RefCounted) -> void:
	var session := _session(["sol.earth.moon", "sol.mars"])
	t.ok(not _send(session, "sol.venus")["ok"], "만나지 않은 곳에는 부치지 못한다")
	t.ok(not _send(session, Schema.EARTH)["ok"] and not _send(session, "sirius")["ok"], "목록에 없는 곳에는 부치지 못한다")
	t.ok(not _send(session, "sol.mars", NOW, ["hum", "umbrella"])["ok"], "우표 두 장으로는 부치지 못한다")
	for wrong: Variant in [0, -5, 1.5, "어제", null, 9_000_000_000]:
		t.ok(not _send(session, "sol.mars", wrong)["ok"], "말이 안 되는 때는 받지 않는다: %s" % [wrong])
	var before: Dictionary = session.state()
	var done := _send(session, "sol.mars")
	t.ok(done["ok"], "부친다 %s" % done["message"])
	var letter: Dictionary = session.state()["light"]["sol.mars"]
	t.eq(int(letter["back"]) - NOW, int(session.bond.light_trip("sol.mars", NOW)), "답장이 오는 때는 빛이 다녀오는 시간 뒤다")
	t.eq(letter["who"], 0, "먼저 인사한 이웃이 받는다")
	var after: Dictionary = session.state()
	for key: String in after:
		if key not in ["light"]:
			t.eq(after[key], before[key], "빛 편지는 %s 를 건드리지 않는다" % key)
	t.eq(LightMail.step(after, "sol.mars", NOW + 5), "way", "빛이 가고 있다")
	t.ok(not _send(session, "sol.mars", NOW + 5)["ok"], "가고 있는 동안에는 또 부치지 못한다")
	t.ok(not _read(session, "sol.mars", int(letter["back"]) - 1)["ok"], "1초라도 이르면 읽지 못한다")
	t.eq(LightMail.waiting(session.state(), int(letter["back"])), ["sol.mars"], "답장이 와서 기다린다")
	t.ok(not _send(session, "sol.mars", int(letter["back"]))["ok"], "읽지 않은 답장을 새 편지로 덮지 않는다")
	t.ok(_read(session, "sol.mars", int(letter["back"]))["ok"], "답장을 읽는다")
	t.eq(LightMail.answered(session.state()), ["sol.mars"], "답장을 받은 곳에 든다")
	t.ok(not _read(session, "sol.mars", int(letter["back"]) + 9)["ok"], "읽은 답장은 다시 세지 않는다")
	t.ok(_send(session, "sol.mars", int(letter["back"]) + 9, ["teary", "fan", "cake"])["ok"], "읽고 나면 또 부친다")
	t.eq(session.state()["light"]["sol.mars"]["trips"], 1, "읽은 답장의 수는 이어진다")
	t.ok(_send(session, "sol.earth.moon")["ok"] and session.state()["light"].size() == 2, "두 곳의 편지가 함께 간다")
	t.eq(int(session.state()["light"]["sol.earth.moon"]["back"]) - NOW, 2, "달의 답장은 2초 뒤면 읽을 수 있다")


## 기기의 시계를 뒤로 돌려도 편지가 갇히지 않는다
static func _clock(t: RefCounted) -> void:
	var session := _session(["proxima.b"])
	t.ok(_send(session, "proxima.b", NOW + 400_000_000)["ok"], "시계를 앞당긴 채로 부친다")
	t.eq(LightMail.step(session.state(), "proxima.b", NOW), "", "시계를 되돌리면 없던 편지로 친다")
	t.ok(_send(session, "proxima.b", NOW)["ok"], "바른 시계로 다시 부친다")
	t.eq(session.state()["light"]["proxima.b"]["sent"], NOW, "새로 부친 때가 적힌다")


## 국장님의 쪽지는 달의 이웃을 만나고 편지 두 통을 전한 다음에 한 번만 온다
static func _first(t: RefCounted) -> void:
	var state: Dictionary = _session(["sol.earth.moon"]).state()
	t.ok(LightMail.first(state), "알려 줄 때다")
	for change: Callable in [func(one: Dictionary) -> void: one["mail"] = 1, func(one: Dictionary) -> void: one["slips"] = ["light"],
			func(one: Dictionary) -> void: one["bonds"].erase("sol.earth.moon"), func(one: Dictionary) -> void: one["light"] = {"sol.mars": {}}]:
		var other := state.duplicate(true)
		change.call(other)
		t.ok(not LightMail.first(other), "아직이거나 이미 알려 주었다")


static func _saves(t: RefCounted) -> void:
	var session := _session(["sol.mars"])
	_send(session, "sol.mars")
	var state: Dictionary = session.state()
	t.eq(Schema.validate_state(state), "", "부친 편지가 든 상태가 규칙에 맞는다")
	var path := "user://test_light.json"
	var store := SaveStore.new(path)
	t.ok(store.save(state)["ok"], "저장한다")
	var loaded: Dictionary = store.load_state()
	t.ok(loaded["ok"] and loaded["state"]["light"] == state["light"], "읽어도 때가 그대로다")
	for end: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(path + end):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path + end))
	var old := state.duplicate(true)
	old.erase("light")
	t.eq(Schema.normalize(old)["light"], {}, "빛 편지가 없던 저장도 열린다")
	for wrong: Variant in [[], {"sol.mars": 3}, {"sol.mars": {"stamps": ["hum"], "who": 0, "sent": 1, "back": 2, "read": false, "trips": 0}},
			{"sol.mars": {"stamps": STAMPS, "who": 0, "sent": -1, "back": 2, "read": false, "trips": 0}}, {"sol.mars": {"stamps": STAMPS, "who": 0, "sent": 1, "back": 2, "read": 1, "trips": 0}}]:
		var broken := state.duplicate(true)
		broken["light"] = wrong
		t.ok(Schema.validate_state(broken) != "", "망가진 빛 편지는 알아챈다")


## 진짜 날짜가 적힌 것이라 친구에게 보내지 않는다
static func _secret(t: RefCounted) -> void:
	var session := _session(["sol.mars"])
	var before := Wire.digest(session.state())
	_send(session, "sol.mars")
	t.eq(Wire.digest(session.state()), before, "빛 편지를 부쳐도 친구와 견주는 값은 그대로다")
	var packed: Array = Wire.pack_state(session.state())
	t.eq(Wire.open_state(packed[0], packed[1])["light"], {}, "친구에게 가는 여행에는 빛 편지가 없다")
	for type: String in Schema.OWN_COMMANDS:
		t.ok(type not in Wire.GUEST_COMMANDS and type in Schema.BOND_COMMANDS + Schema.HOME_COMMANDS, "%s 는 친구가 부탁할 수 없는 일이다" % type)


static func _dates(t: RefCounted) -> void:
	var day := {"year": 2035, "month": 6, "day": 5}
	for tongue: String in Say.TONGUES:
		Say.use(tongue)
		var words := LightSlip.day_words(day)
		t.ok(words.contains("2035") and words.contains("6") and words.contains("5") and not words.contains("{"), "%s 로 적은 날짜: %s" % [tongue, words])
		# 달은 몇 초 사이에도 1km쯤 움직인다. 1km까지 적으면 부치기 전과 후의 보관증이 달라 보인다(2026-12-31, 독일어)
		t.eq(LightSlip.far(382842.4), LightSlip.far(382843.6), "%s 로 적은 달까지의 거리: %s" % [tongue, LightSlip.far(382842.4)])
	Say.use("ko")
	t.eq(LightSlip.day_words(day), "2035년 6월 5일", "우리말 날짜")
	t.eq(LightSlip.far(384400.0), "38만 km", "달까지의 거리")
	t.eq(LightSlip.far(4.246 * 9.4607304725808e12), "4.2광년", "프록시마까지의 거리")
	t.near(WallClock.jd(946728000.0), 2451545.0, 1e-6, "2000년 1월 1일 12시의 율리우스일")
	WallClock.shift = 3600.0
	t.ok(absf(WallClock.sharp() - Time.get_unix_time_from_system() - 3600.0) < 1.0, "시험에서는 시계를 앞당겨 본다")
	WallClock.shift = 0.0
