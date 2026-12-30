extends RefCounted
## 주소가 지워진 편지: 글과 단서, 가방에 넣고 보여 주고 분류대에 꽂는 규칙.

const Schema := preload("res://src/contracts/schema.gd")
const Session := preload("res://src/core/session.gd")
const JsonUtil := preload("res://src/core/json_util.gd")
const LostMail := preload("res://src/content/lost_mail.gd")
const Doodles := preload("res://src/content/doodles.gd")
const Alien := preload("res://src/content/alien.gd")
const Wire := preload("res://src/link/wire.gd")
const LostRack := preload("res://scenes/surface/lost_rack.gd")
const SaveStore := preload("res://src/core/save_store.gd")

const MET: Array = ["sol.earth.moon", "sol.mars", "sol.venus", "sol.mercury"]


static func run(t: RefCounted) -> void:
	_words(t)
	_clues(t)
	_take(t)
	_show(t)
	_refund(t)
	_postage_note(t)
	_shelve(t)
	_saves(t)
	_playtest(t)


## 사람에게 해 보게 할 때 켜는 저장(tools/playtest.ps1 -Letter)이 지금 판에서도 열리고, 그 편지가 가방에 들어 있다
static func _playtest(t: RefCounted) -> void:
	for number: int in [5, 12]:
		var loaded: Dictionary = SaveStore.new("res://docs/playtest/letter%d.json" % number).load_state()
		t.ok(loaded["ok"], "시험용 저장이 열린다: 편지 %d %s" % [number, loaded["message"]])
		if loaded["ok"]:
			t.eq(loaded["state"]["lost"]["held"], "l%02d" % number, "그 편지를 들고 있다")
			t.ok(LostMail.of("l%02d" % number)["to"] in loaded["state"]["discovered"], "주인의 마을에 가 본 여행이다")
	var tool := FileAccess.get_file_as_bytes("res://tools/playtest.ps1")
	t.eq(tool.slice(0, 3), PackedByteArray([0xEF, 0xBB, 0xBF]), "켜 주는 도구의 맨 앞에 UTF-8 표시가 있다. 없으면 윈도우의 PowerShell 이 한글을 잘못 읽어 확인을 건너뛴다")


static func _session() -> RefCounted:
	var session: RefCounted = Session.new()
	session.autosave_enabled = false
	session.new_game(7)
	return session


## 이웃 넷을 만나고 편지 세 통을 전한 여행
static func _seasoned(places: Array = MET, mail: int = 3) -> RefCounted:
	var session := _session()
	var state: Dictionary = session.state()
	state["hero"] = "haru"
	state["first_letter"] = true
	state["mail"] = mail
	for place: String in places:
		var bond := Schema.new_bond()
		bond["greeted"] = [0]
		state["bonds"][place] = bond
		if place not in state["discovered"]:
			state["discovered"].append(place)
	session.router.restore(state)
	return session


static func _put(session: RefCounted, place: String, mode: String = Schema.SURFACE) -> void:
	var state: Dictionary = session.state()
	state["ship"].merge({"body_id": place, "mode": Schema.ORBIT, "destination_id": null, "origin_id": null, "target_id": null, "travel_ticks_remaining": 0, "travel_ticks_total": 0}, true)
	session.router.restore(state)
	if mode == Schema.SURFACE:
		session.dispatch({"type": "LAND", "body_id": place})


static func _words(t: RefCounted) -> void:
	var session := _session()
	var all := LostMail.all()
	t.eq(all.size(), 12, "지워진 편지는 열두 통이다")
	var ids := {}
	var to := {}
	for letter: Dictionary in all:
		var tag := "지워진 편지 %s " % letter["id"]
		ids[letter["id"]] = true
		to[letter["to"]] = true
		t.ok(letter["to"] in session.worlds.world_ids() and letter["to"] != Schema.EARTH, tag + "받는 곳이 있다")
		t.ok(session.worlds.neighbour(letter["to"], int(letter["index"])).get("name", "") != "", tag + "받는 이가 있다")
		t.ok(letter["stain"] in LostMail.STAINS, tag + "얼룩의 종류를 안다")
		t.ok(int(letter["stars"]) in [1, 2, 3], tag + "별은 하나에서 셋이다")
		t.ok(not Doodles.of(letter["to"]).get("lines", []).is_empty() and not Alien.tongue(letter["to"]).is_empty(), tag + "견주어 볼 그림과 글자가 있다")
		var body: String = letter["body"]
		var blots := LostMail.blots(body)
		t.ok(blots.size() >= 1 and body.count("[[") == body.count("]]"), tag + "얼룩에 가린 말이 있다")
		var bare := LostMail.bare(body)
		t.ok(not bare.contains("[[") and not bare.contains("]]"), tag + "걷힌 글에는 표시가 없다")
		var from := 0
		for span: Array in blots:
			var open := body.find("[[", from)
			var close := body.find("]]", open)
			t.eq(bare.substr(span[0], span[1] - span[0]), body.substr(open + 2, close - open - 2), tag + "얼룩의 자리가 맞다")
			from = close
		# 받는 곳의 이름이 얼룩 밖에 그대로 적혀 있으면 찾을 것이 없다
		var seen := ""
		var parts: PackedStringArray = body.replace("]]", "[[").split("[[")
		for index: int in range(0, parts.size(), 2):
			seen += parts[index] + " "
		t.ok(not seen.contains(session.catalog.short_name(letter["to"])), tag + "받는 곳의 이름이 보이지 않는다")
		# 가린 말이 다른 줄에 그대로 적혀 있으면 얼룩이 단서를 숨기지 못한다. 열두 말 모두 본다
		for tongue: String in _tongues():
			var told: String = body if tongue == "ko" else str(_tongues()[tongue].get(body, ""))
			var bits: PackedStringArray = told.replace("]]", "[[").split("[[")
			var rest := ""
			for index: int in range(0, bits.size(), 2):
				rest += bits[index].to_lower() + " / "
			for index: int in range(1, bits.size(), 2):
				t.ok(not rest.contains(bits[index].to_lower()), tag + "%s: 가린 말이 다른 줄에 없다(%s)" % [tongue, bits[index]])
			t.ok(bits.size() >= 3, tag + "%s: 얼룩에 가린 말이 있다" % tongue)
		t.ok(not str(letter["reply"]).is_empty() and not str(letter["why"]).is_empty(), tag + "답장과 까닭이 있다")
	# 닮은 마을에 잘못 보여 주면 무엇이 다른지 짚어 준다. 어려운 편지는 모두 그런 마을이 하나씩 있다
	for letter: Dictionary in all:
		var one: Dictionary = letter.get("alike", {})
		var tag := "지워진 편지 %s " % letter["id"]
		t.ok(not one.is_empty() or int(letter["stars"]) == 1, tag + "받는 이와 닮은 마을이 있다")
		if one.is_empty():
			continue
		var from: String = str(letter["from"]).get_slice(",", 0)
		t.ok(one["place"] != letter["to"] and one["place"] in session.worlds.world_ids() and session.catalog.short_name(one["place"]) != from, tag + "닮은 마을은 받는 곳도 보낸 곳도 아니다")
		t.ok(not str(one["says"]).contains(session.catalog.short_name(letter["to"])), tag + "닮은 마을 이웃이 답을 그대로 말하지는 않는다")
		t.eq([LostMail.alike(letter, one["place"]), LostMail.alike(letter, letter["to"])], [one["says"], ""], tag + "그 마을에서만 그 말을 한다")
		t.eq([LostMail.more(letter, one["place"]), LostMail.more(letter, letter["to"])], [one.get("more", ""), ""], tag + "더 알려 주는 말도 그 마을에서만 한다")
	t.eq(ids.size(), 12, "편지의 이름이 모두 다르다")
	t.eq(to.size(), 12, "받는 곳이 모두 다르다")
	for stars: int in [1, 2, 3]:
		t.eq(all.filter(func(letter: Dictionary) -> bool: return int(letter["stars"]) == stars).size(), 4, "별 %d개짜리는 네 통이다" % stars)


static var _told := {}

static func _tongues() -> Dictionary:
	if _told.is_empty():
		_told["ko"] = {}
		for file: String in DirAccess.get_files_at("res://data/lang"):
			if file.ends_with(".json"):
				_told[file.get_basename()] = JSON.parse_string(FileAccess.get_file_as_string("res://data/lang/" + file))
	return _told


static func _clues(t: RefCounted) -> void:
	t.eq(LostMail.clues({"stars": 1}, 0), {"doodle": 1.0, "word": true}, "쉬운 편지는 그림과 글자가 다 보인다")
	t.eq(LostMail.clues({"stars": 2}, 0), {"doodle": 0.5, "word": false}, "그다음 편지는 그림이 반쪽이다")
	t.eq(LostMail.clues({"stars": 3}, 0), {"doodle": 0.0, "word": false}, "어려운 편지는 글만 남는다")
	for stars: int in [1, 2, 3]:
		var before := LostMail.clues({"stars": stars}, 0)
		for wrong: int in range(1, 4):
			var after := LostMail.clues({"stars": stars}, wrong)
			t.ok(after["doodle"] >= before["doodle"] and (after["word"] or not before["word"]), "보여 줄수록 단서가 줄지 않는다")
			before = after
		t.eq(before, {"doodle": 1.0, "word": true}, "세 번 보여 주면 별 %d개짜리도 다 보인다" % stars)


static func _take(t: RefCounted) -> void:
	var early := _seasoned(MET, 1)
	t.ok(not early.dispatch({"type": "LOST_TAKE", "letter": "l01"})["ok"], "편지를 세 통 전하기 전에는 맡지 않는다")
	var alone := _seasoned(["sol.earth.moon"])
	t.ok(not alone.dispatch({"type": "LOST_TAKE", "letter": "l01"})["ok"], "견주어 볼 이웃이 적으면 맡지 않는다")
	var session := _seasoned()
	t.eq(LostMail.first(session.state(), session.worlds.world_ids()).get("id", ""), "l01", "국장님이 처음 맡기는 편지는 쉬운 것이다")
	t.ok(not session.dispatch({"type": "LOST_TAKE", "letter": "l03"})["ok"], "만난 적 없는 곳의 편지는 꺼내지 못한다")
	t.ok(not session.dispatch({"type": "LOST_TAKE", "letter": "없는 편지"})["ok"], "없는 편지는 꺼내지 못한다")
	t.ok(not session.dispatch({"type": "LOST_TAKE"})["ok"], "편지를 적지 않은 명령은 받지 않는다")
	t.ok(session.dispatch({"type": "LOST_TAKE", "letter": "l01"})["ok"], "만난 이웃에게 가는 편지를 꺼낸다")
	t.eq(LostMail.held(session.state())["id"], "l01", "꺼낸 편지를 들고 있다")
	t.ok(session.dispatch({"type": "LOST_TAKE", "letter": "l02"})["ok"], "다른 편지로 바꾸어 든다")
	t.eq(LostMail.held(session.state())["id"], "l02", "한 번에 한 통만 든다")
	t.ok(LostMail.first(session.state(), session.worlds.world_ids()).is_empty(), "들고 있으면 국장님이 또 맡기지 않는다")
	_put(session, "sol.earth.moon")
	var here: Dictionary = session.state()
	here["lost"]["held"] = ""
	t.eq(LostMail.first(here, session.worlds.world_ids()).get("id", ""), "l02", "지금 서 있는 곳의 편지는 처음에 맡기지 않는다")


static func _show(t: RefCounted) -> void:
	var session := _seasoned()
	t.ok(not session.dispatch({"type": "LOST_SHOW", "place_id": Schema.EARTH})["ok"], "들고 있지 않으면 보여 줄 수 없다")
	session.dispatch({"type": "LOST_TAKE", "letter": "l01"})
	t.ok(not session.dispatch({"type": "LOST_SHOW", "place_id": "sol.mars"})["ok"], "가 있지 않은 곳에는 보여 줄 수 없다")
	_put(session, "sol.mars")
	var before: Dictionary = session.state()
	t.ok(session.dispatch({"type": "LOST_SHOW", "place_id": "sol.mars"})["ok"], "다른 이웃에게도 보여 줄 수 있다")
	var after: Dictionary = session.state()
	t.eq(LostMail.asked(after, "l01"), ["sol.mars"], "보여 준 곳을 적어 둔다")
	t.eq(LostMail.held(after)["id"], "l01", "편지는 그대로 들고 있다")
	t.eq(Schema.bond_of(after, "sol.mars")["points"], Schema.bond_of(before, "sol.mars")["points"], "받는 이가 아니면 친밀도는 그대로다")
	t.ok(not session.dispatch({"type": "LOST_SHOW", "place_id": "sol.mars"})["ok"], "같은 곳에 두 번 보여 주지 않는다")
	session.dispatch({"type": "LOST_TAKE", "letter": "l02"})
	session.dispatch({"type": "LOST_TAKE", "letter": "l01"})
	t.eq(LostMail.asked(session.state(), "l01"), ["sol.mars"], "바꾸어 들었다 다시 들어도 보여 준 곳은 남는다")
	_put(session, "sol.jupiter")
	t.ok(not session.dispatch({"type": "LOST_SHOW", "place_id": "sol.jupiter"})["ok"], "인사하지 않은 이웃에게는 보여 줄 수 없다")
	_put(session, "sol.earth.moon")
	before = session.state()
	t.ok(session.dispatch({"type": "LOST_SHOW", "place_id": "sol.earth.moon"})["ok"], "받는 이에게 보여 준다")
	after = session.state()
	t.ok("l01" in after["lost"]["done"] and after["lost"]["held"] == "" and not after["lost"]["asked"].has("l01"), "주인을 찾은 편지로 적는다")
	t.ok(int(Schema.bond_of(after, "sol.earth.moon")["points"]) > int(Schema.bond_of(before, "sol.earth.moon")["points"]), "받는 이와 더 친해진다")
	t.ok(not session.dispatch({"type": "LOST_TAKE", "letter": "l01"})["ok"], "주인을 찾은 편지는 다시 꺼내지 않는다")
	for type: String in ["LOST_TAKE", "LOST_SHOW", "LOST_SHELVE"]:
		t.ok(type in Wire.GUEST_COMMANDS, "함께 하는 친구도 %s 를 한다" % type)


## 잘못 찾아가도 거기까지 온 연료는 돌아온다. 같은 여행으로 두 번 받을 수는 없다
static func _refund(t: RefCounted) -> void:
	var session := _seasoned()
	_put(session, "sol.earth.moon", Schema.ORBIT)
	session.dispatch({"type": "LOST_TAKE", "letter": "l02"})
	var full: int = int(session.state()["ship"]["fuel"])
	t.ok(session.dispatch({"type": "TRAVEL", "body_id": "sol.mars"})["ok"], "화성으로 떠난다")
	var left: int = int(session.state()["ship"]["fuel"])
	t.ok(left < full, "가는 데 연료를 쓴다")
	t.eq(int(session.state()["lost"]["spent"]), full - left, "들고 온 여행의 연료를 적어 둔다")
	t.ok(not session.dispatch({"type": "LOST_SHOW", "place_id": "sol.mars"})["ok"], "날아가는 동안에는 보여 줄 수 없다")
	_put(session, "sol.mars")
	session.dispatch({"type": "LOST_SHOW", "place_id": "sol.mars"})
	t.eq(int(session.state()["ship"]["fuel"]), full, "받는 이가 아니면 쓴 연료를 채워 준다")
	t.eq(int(session.state()["lost"]["spent"]), 0, "채워 준 연료는 지운다")
	session.dispatch({"type": "LOST_TAKE", "letter": "l01"})
	session.dispatch({"type": "LOST_SHOW", "place_id": "sol.mars"})
	t.eq(int(session.state()["ship"]["fuel"]), full, "다른 편지로 바꾸어 들어도 같은 여행의 연료를 두 번 받지 않는다")
	# 처음 가는 마을에는 편지의 주인이 있을 수 없다. 이야기 길의 우표값을 일부러 틀려서 돌려받지 못하게 한다
	var fresh := _seasoned()
	_put(fresh, "sol.earth.moon", Schema.ORBIT)
	t.patch(fresh, func(state: Dictionary) -> void:
		state["bonds"].erase("sol.mars")
		state["ship"]["fuel"] = 60)
	fresh.dispatch({"type": "LOST_TAKE", "letter": "l02"})
	t.ok(not LostMail.refunds(fresh.state(), "sol.mars") and LostMail.refunds(fresh.state(), "sol.venus"), "떠나기 전에 알던 마을만 우표값을 돌려준다")
	fresh.dispatch({"type": "TRAVEL", "body_id": "sol.mars"})
	var after: int = int(fresh.state()["ship"]["fuel"])
	_put(fresh, "sol.mars")
	fresh.dispatch({"type": "GREET", "place_id": "sol.mars", "neighbour_id": 0})
	var met: int = int(fresh.state()["ship"]["fuel"])
	t.ok(fresh.dispatch({"type": "LOST_SHOW", "place_id": "sol.mars"})["ok"], "처음 간 마을에서도 편지는 보여 줄 수 있다")
	t.eq(int(fresh.state()["ship"]["fuel"]), met, "다만 거기까지 온 우표값은 돌려받지 않는다(떠난 뒤 %d)" % after)
	t.ok("sol.mars" in LostMail.asked(fresh.state(), "l02"), "얼룩은 닦아 준다")
	# 가는 길에 구조되어 연료를 받았으면, 받은 만큼을 뺀 나머지만 돌려받는다
	for one: Array in [[50, 60, 60], [90, 20, 90], [50, 0, 50]]:       # [떠날 때 쓴 연료, 구조로 받은 연료, 다 끝난 뒤]
		var drifted := _seasoned()
		_put(drifted, "sol.earth.moon", Schema.ORBIT)
		t.ok(drifted.dispatch({"type": "LOST_TAKE", "letter": "l02"})["ok"], "편지를 들고 떠난다")
		t.patch(drifted, func(state: Dictionary) -> void:
			for id: String in state["bonds"]:              # 탱크가 넉넉해야 받은 만큼이 그대로 보인다
				state["bonds"][id]["points"] = 200
			state["ship"]["fuel"] = 0
			state["lost"]["spent"] = one[0]
			state["voyage"]["helpers"] = ["sol.mars"] if one[1] == 20 else []
			state["ship"]["way"] = "friend" if one[1] > 0 else "sail"
			state["ship"]["helper"] = "sol.mars" if one[1] > 0 else null)
		t.patch(drifted, func(state: Dictionary) -> void: drifted.navigation.drift.arrived(state))
		t.eq(int(drifted.state()["ship"]["fuel"]), one[1], "구조로 %d 을 받는다" % one[1])
		_put(drifted, "sol.mars")
		drifted.dispatch({"type": "LOST_SHOW", "place_id": "sol.mars"})
		t.eq(int(drifted.state()["ship"]["fuel"]), one[2], "%d 을 쓰고 %d 을 받았으면 모두 합쳐 %d 이다" % one)
	t.ok(LostMail.only_clue(fresh.state(), "sol.pluto") == Schema.bond_of(fresh.state(), "sol.pluto")["greeted"].is_empty(), "처음 가는 곳은 단서만 받는다고 알린다")
	var empty := _seasoned()
	_put(empty, "sol.earth.moon", Schema.ORBIT)
	empty.dispatch({"type": "TRAVEL", "body_id": "sol.mars"})
	t.eq(int(empty.state()["lost"]["spent"]), 0, "편지를 들지 않은 여행은 적지 않는다")


## 지워진 편지와 이야기 편지를 한꺼번에 든 채, 연료가 넉넉할 때와 모자란 때의 지도를 함께 본다.
static func _postage_note(t: RefCounted) -> void:
	const Map := preload("res://scenes/cosmos/cosmos_view.gd")
	t.suite("lost — 지워진 편지와 여행하는 값")
	var state: Dictionary = SaveStore.new("res://docs/playtest/letter12.json").load_state()["state"]
	# 이 파일은 지워진 편지가 열두 번째다. 본편도 열두 통째로 맞춰야 명왕성의 도움이 열린다.
	state["mail"] = 12
	state["lost"]["held"] = "l07"
	var game := _seasoned()
	for place: String in ["proxima.b", "sol.neptune", "sol.mercury"]:
		state["bonds"].erase(place)
		state["colonies"].erase(place)
		state["discovered"].erase(place)
		for fuel: int in [50, 160]:
			state["ship"]["fuel"] = fuel
			var quote: Dictionary = game.navigation.quote(state, place)
			t.ok(quote["short"] or quote["ok"], "%s로 떠날 수 있다(%d)" % [place, fuel])
			t.eq(quote["help"] > 0, place == "proxima.b" and fuel == 50, "%s 우체국에서 모자란 만큼 보탠다(%d)" % [place, fuel])
			t.eq(quote["short"], place == "sol.neptune" and fuel == 50, "%s로 연료가 모자란 채 떠날 수 있다(%d)" % [place, fuel])
			var note := Map._postage_note(state, place, quote, true)
			t.ok("단서만" in note and "돌려받지 않아요" in note, "%s 첫 방문에 우표값 안내가 있다(%d)" % [place, fuel])
			if fuel == 50 and place != "sol.mercury":
				t.ok(not str(quote["message"]).is_empty() and note.contains(quote["message"]), "모자란 우표값과 도움말도 지운 곳이 없다")
			t.ok("단서만" not in Map._postage_note(state, place, quote, false), "마을이 없는 곳에는 편지를 보여 주라고 하지 않는다")
			var empty: Dictionary = state.duplicate(true)
			empty["lost"]["held"] = ""
			t.ok("단서만" not in Map._postage_note(empty, place, quote, true), "지워진 편지를 들지 않았을 때는 안내가 없다")


static func _shelve(t: RefCounted) -> void:
	var session := _seasoned()
	_put(session, "sol.earth.moon")
	session.dispatch({"type": "LOST_TAKE", "letter": "l01"})
	session.dispatch({"type": "LOST_SHOW", "place_id": "sol.earth.moon"})
	t.ok(not session.dispatch({"type": "LOST_SHELVE"})["ok"], "지구 밖에서는 분류대에 꽂지 못한다")
	_put(session, Schema.EARTH)
	var rack := LostRack.new()
	rack.fill(session.state(), session.worlds.world_ids())
	t.eq(rack._mails.size(), 0, "꽂기 전에는 비어 있다")
	t.ok(rack._pile.visible, "주인을 못 찾은 편지가 앞턱에 쌓여 있다")
	t.ok(session.dispatch({"type": "LOST_SHELVE"})["ok"], "지구의 분류대에 꽂는다")
	t.eq(int(session.state()["lost"]["shelf"]), 1, "꽂은 수를 적는다")
	rack.fill(session.state(), session.worlds.world_ids())
	t.eq(rack._mails.size(), 1, "봉투가 한 장 보인다")
	rack.free()
	var spots := {}
	for number: int in range(LostMail.all().size()):
		var at := LostRack.hole(number)
		spots[at] = true
		t.ok(absf(at.x) < LostRack.WIDE * 0.5 and at.y > LostRack.FLOOR and at.y < LostRack.FLOOR + LostRack.HIGH, "%d번 봉투가 분류대 안에 있다" % number)
	t.eq(spots.size(), 12, "봉투마다 칸이 다르다")


static func _saves(t: RefCounted) -> void:
	var state := Schema.new_state(3)
	t.eq(state["lost"], Schema.new_lost(), "새 여행에는 지워진 편지가 없다")
	t.eq(Schema.validate_state(state), "", "새 상태가 올바르다")
	var old := state.duplicate(true)
	old.erase("lost")
	t.eq(Schema.validate_state(Schema.normalize(old)), "", "지워진 편지가 생기기 전의 저장도 이어진다")
	for bad: Variant in [null, {}, {"held": 3}, {"held": "", "asked": [], "spent": 0, "done": [], "shelf": 0}, {"held": "", "asked": {"l01": "달"}, "spent": 0, "done": [], "shelf": 0}, {"held": "", "asked": {}, "spent": -1, "done": [], "shelf": 0}, {"held": "", "asked": {}, "spent": 0, "done": [4], "shelf": 0}]:
		var broken := state.duplicate(true)
		broken["lost"] = bad
		t.ok(not Schema.validate_state(broken).is_empty(), "망가진 기록을 알아챈다: %s" % str(bad))
	var text := JSON.stringify(state)
	t.eq(Schema.validate_state(Schema.normalize(JsonUtil.parse(text)["data"])), "", "저장했다가 읽어도 올바르다")
