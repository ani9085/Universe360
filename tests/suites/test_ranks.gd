extends RefCounted
## 낱말로 만드는 이름표와 온 세상 순위표.

const Say := preload("res://src/core/say.gd")
const Link := preload("res://src/link/link.gd")
const Wire := preload("res://src/link/wire.gd")
const Nicknames := preload("res://src/content/nicknames.gd")
const Countries := preload("res://src/content/countries.gd")
const Flags := preload("res://src/ui/flags.gd")
const Records := preload("res://src/ui/records.gd")
const EpicRooms := preload("res://src/link/epic_rooms.gd")
const EpicRanks := preload("res://src/link/epic_ranks.gd")
const EpicDouble := preload("res://src/dev/epic_double.gd")
const PATH := "user://test_ranks.cfg"


static func run(t: RefCounted) -> void:
	_words(t)
	_plates(t)
	_lands(t)
	_records(t)
	_seals(t)
	_places(t)
	_epic(t)


static func _words(t: RefCounted) -> void:
	var was: String = Say.tongue
	var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Nicknames.FILE))
	for tongue: String in Say.TONGUES:
		t.ok(all.has(tongue), "%s 이름표 낱말이 있다" % tongue)
		if not all.has(tongue):
			continue
		var words: Dictionary = all[tongue]
		t.ok(words["moods"].size() == 24 and words["things"].size() == 24, "%s 낱말은 스물넷씩이다" % tongue)
		var most := 0
		for word: String in words["moods"]:
			most = maxi(most, word.split("/").size())
		for word: String in words["things"]:
			if most > 1:
				t.ok(word.left(2) in (["m ", "f ", "n "] if most == 3 else ["m ", "f "]), "%s: %s 의 성이 적혀 있다" % [tongue, word])
		Say.tongue = tongue
		var seen := {}
		for mood: int in range(24):
			for thing: int in range(24):
				var made := Nicknames.read(Nicknames.make(mood, thing))
				if made.contains("/") or made.is_empty() or made != made.strip_edges() or made.contains("  "):
					t.ok(false, "%s 이름표가 어긋났다: %s" % [tongue, made])
				seen[made] = true
		t.eq(seen.size(), 576, "%s 이름표는 모두 다르다" % tongue)
	for one: Array in [["ko", 0, "졸린 별사탕"], ["en", 103, "Brave Envelope"], ["ja", 1, "ねむい月うさぎ"], ["es", 6, "Estrella fugaz dormilona"], ["fr", 2, "Boîte aux lettres endormie"],
			["de", 8, "Schläfriges Teleskop"], ["de", 7, "Schläfrige Rakete"]]:
		Say.tongue = one[0]
		t.eq(Nicknames.read(one[1]), one[2], "%s 말의 차례와 꼴" % one[0])
	Say.tongue = was
	t.ok(Nicknames.known(2323) and not Nicknames.known(2324) and not Nicknames.known(2400) and not Nicknames.known(-1), "아는 번호만 읽는다")
	t.eq(Nicknames.read(99999), "", "모르는 번호는 빈 이름")


## 방에서 이름표가 오가는 모습(길 없이 규칙만)
static func _plates(t: RefCounted) -> void:
	t.eq(Wire.read(Wire.pack("hello", [Wire.NUMBER, "0.2.0", "haru", 512]), false), ["hello", Wire.NUMBER, "0.2.0", "haru", 512], "인사에 이름표 번호가 함께 간다")
	t.eq(Wire.read(var_to_bytes(["badge", "바보"]), false), [], "글로 적은 이름은 받지 않는다")
	t.eq(Wire.read(Wire.pack("badge", [3]), true), [], "이름표는 손님이 선장에게만 알린다")
	var link: Node = Link.new().setup(t.session(3))
	link.crew = {0: "haru", 1: "bori"}
	link._pin(0, 1801)
	link._pin(1, 990000)
	t.eq([link.seat_name(0), link.seat_name(1)], ["꿈꾸는 달토끼", link.hero_name(1)], "이름표가 있으면 이름표로, 없거나 모르는 번호면 집배원 이름으로 부른다")
	t.eq(link.hello(), ["haru", 2, 1801], "방 소식에는 집배원과 사람 수, 이름표 번호만 있다")
	link._pin(0, Nicknames.NONE)
	t.eq(link.hello(), ["haru", 2, -1], "이름표를 떼면 번호도 사라진다")
	link.free()


static func _lands(t: RefCounted) -> void:
	var names: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Countries.FILE))
	t.eq(names.size(), Countries.FLAGS.size(), "깃발마다 이름이 있다")
	var was: String = Say.tongue
	for tongue: String in Say.TONGUES:
		Say.tongue = tongue
		var list: Array = [Countries.EARTH]
		for continent: int in range(Countries.CONTINENTS.size()):
			list.append_array(Countries.listed(continent))
		var seen := {}
		for code: String in list:
			seen[Countries.name_of(code)] = true
		t.ok(list.size() == Countries.FLAGS.size() + 1 and seen.size() == list.size() and not seen.has(""), "%s 나라 이름이 빠지거나 겹치지 않는다" % tongue)
	Say.tongue = was
	t.eq([Countries.continent_of("KR"), Countries.continent_of("RU"), Countries.continent_of("EG"), Countries.continent_of("MX"), Countries.continent_of("CL"), Countries.continent_of("NZ"), Countries.continent_of("ZZ")],
			[0, 1, 2, 3, 4, 5, -1], "나라마다 제 대륙에 있고, 지구는 어느 대륙도 아니다")
	for code: String in Countries.FLAGS.keys() + [Countries.EARTH]:
		var image := Image.new()
		if image.load_svg_from_string(Flags.svg(code)) != OK or image.get_width() != 3:
			t.ok(false, "%s 깃발을 그리지 못한다" % code)
	t.ok(true, "깃발을 모두 그릴 수 있다")
	t.eq([Countries.guess("ko_KR"), Countries.guess("zh_Hant_TW"), Countries.guess("pt-BR"), Countries.guess("en"), Countries.guess("fr_XX")], ["KR", "TW", "BR", "ZZ", "ZZ"], "기기의 설정에서 나라를 짐작한다")


static func _records(t: RefCounted) -> void:
	var was: String = Records.path
	DirAccess.remove_absolute(PATH)
	Records.use(PATH)
	t.eq(Records.best("jump"), 0, "처음에는 기록이 없다")
	t.ok(Records.keep("jump", 1820) and not Records.keep("jump", 1500) and not Records.keep("nothing", 5), "더 좋은 기록만 적는다")
	Records.mark_sent("jump", 1820)
	Records.use(PATH)
	t.eq([Records.best("jump"), Records.sent("jump"), Records.best("boxes")], [1820, 1820, 0], "게임을 껐다 켜도 남는다")
	DirAccess.remove_absolute(PATH)
	Records.use(was)


static func _seals(t: RefCounted) -> void:
	t.eq(EpicRanks.seal("KR", 1203), "KR01204", "나라와 이름표를 일곱 글자로 적는다")
	t.eq(EpicRanks.open_seal("KR01204"), {"land": "KR", "badge": 1203}, "적은 대로 읽는다")
	t.eq(EpicRanks.open_seal(EpicRanks.seal("??", -1)), {"land": "ZZ", "badge": -1}, "모르는 나라는 지구로, 이름표가 없으면 없는 대로 적는다")
	for bad: String in ["", "KR", "KR-0001", "KR+0001", "KR9999999", "나쁜말나쁜말!", "kr01204", "KR09999"]:
		t.eq(EpicRanks.open_seal(bad)["badge"], -1 if bad != "kr01204" else 1203, "남이 적은 이름은 그대로 보여 주지 않는다: %s" % bad)


static func _row(value: int, land: String, mine: bool = false) -> Dictionary:
	return {"value": value, "land": land, "badge": -1, "mine": mine}


static func _places(t: RefCounted) -> void:
	var rows: Array = [_row(500, "KR"), _row(400, "JP"), _row(400, "KR"), _row(100, "KR")]
	t.eq(EpicRanks.placed(rows).map(func(row: Dictionary) -> int: return row["rank"]), [1, 2, 2, 4], "기록이 같으면 같은 순위다")
	t.eq(EpicRanks.placed(rows, "KR").map(func(row: Dictionary) -> int: return row["rank"]), [1, 2, 3], "나라끼리 다시 매긴다")
	t.eq(EpicRanks.placed(rows, "BR"), [], "그 나라 기록이 없으면 비어 있다")
	var with := EpicRanks.with_mine(rows, 450, "BR", 7)
	t.ok(with.size() == 5 and EpicRanks.placed(with)[1]["mine"] and EpicRanks.placed(with, "BR")[0]["rank"] == 1, "막 올린 기록을 끼워 넣는다")
	t.eq(EpicRanks.with_mine([_row(300, "KR", true)], 450, "KR", 7), [{"value": 450, "land": "KR", "badge": 7, "mine": true}], "옛 기록이 남아 있으면 새 기록으로 바꾼다")
	t.eq(EpicRanks.with_mine(rows, 0, "KR", 7).size(), 4, "올린 적이 없으면 넣지 않는다")
	var many: Array = range(EpicRanks.LONG).map(func(number: int) -> Dictionary: return _row(1000 - number, "KR"))
	t.eq(EpicRanks.with_mine(many, 5, "KR", 7).size(), EpicRanks.LONG, "긴 순위표의 끝보다 낮으면 몇 등인지 알 수 없어 넣지 않는다")
	t.eq(EpicRanks.with_mine(many, 950, "KR", 7).size(), EpicRanks.LONG + 1, "그 안에 들면 넣는다")


static func _epic(t: RefCounted) -> void:
	var world := EpicDouble.World.new()
	var nets: Array = []
	var ranks: Array = []
	var apis: Array = []
	var links: Array = []
	for who: int in range(2):
		links.append(Link.new().setup(t.session(3)))
		apis.append(EpicDouble.Epic.new().setup(world, "device%d" % who))
		nets.append(EpicRooms.new())
		nets[who].setup(links[who], apis[who], Callable(), {"product_id": "p"})
		ranks.append(EpicRanks.new().setup(nets[who]))
	t.ok(ranks[0].awake() and apis[0].did.is_empty(), "순위표를 펼치기 전에는 에픽에 아무것도 보내지 않는다")
	var got := {}
	var run := func(id: String, work: Callable) -> void:
		got.erase(id)
		var act := func() -> void: got[id] = await work.call()
		act.call()
		for _step: int in range(40):
			if got.has(id):
				return
			for net: Node in nets:
				net._tick()
	run.call("top", func() -> Dictionary: return await ranks[0].top("jump"))
	t.eq(got.get("top"), {"code": 0, "rows": []}, "아직 아무도 올리지 않은 순위표는 비어 있다")
	run.call("a", func() -> int: return await ranks[0].post("jump", 2874, "KR", 1801))
	run.call("b", func() -> int: return await ranks[1].post("jump", 3010, "JP", -1))
	t.eq([got.get("a"), got.get("b")], [0, 0], "기록을 올린다")
	t.eq(world.people, {"device0": "KR01802", "device1": "JP00000"}, "에픽에는 나라와 낱말 번호만 적힌다")
	t.eq(world.boards, {"jump_cm": {"device0": 2874, "device1": 3010}}, "기록은 그 놀이의 순위표에만 올라간다")
	run.call("top", func() -> Dictionary: return await ranks[0].top("jump"))
	t.eq(got["top"]["rows"], [{"land": "JP", "badge": -1, "value": 3010, "mine": false}, {"land": "KR", "badge": 1801, "value": 2874, "mine": true}], "좋은 기록부터 받아 온다")
	run.call("a", func() -> int: return await ranks[0].post("jump", 2000, "BR", 1801))
	t.ok(world.boards["jump_cm"]["device0"] == 2874 and world.people["device0"] == "BR01802", "더 낮은 기록은 순위를 내리지 않고, 나라는 바뀐다")
	apis[0].bad["ranks"] = [1]
	run.call("top", func() -> Dictionary: return await ranks[0].top("jump"))
	t.eq(got["top"], {"code": 1, "rows": []}, "이어지지 못하면 그 까닭을 돌려준다")
	apis[1].bad["login"] = [5]
	nets[1]._me = ""
	run.call("b", func() -> int: return await ranks[1].post("jump", 4000, "JP", -1))
	t.ok(got.get("b") == 5 and world.boards["jump_cm"]["device1"] == 3010, "들어가지 못하면 올리지 않는다")
	for who: int in range(2):
		nets[who].free()
		links[who].free()
