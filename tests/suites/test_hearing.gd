extends RefCounted
## 번역기를 끄고 듣는 말: 마을마다 네 마디가 배운 낱말로만 되어 있고, 친해지는 차례대로 들리고, 헷갈리는 보기가 없다.

const Alien := preload("res://src/content/alien.gd")
const Hearing := preload("res://src/content/hearing.gd")
const Worlds := preload("res://src/content/worlds.gd")
const Exo := preload("res://src/catalog/exo_catalog.gd")
const Schema := preload("res://src/contracts/schema.gd")
const Say := preload("res://src/core/say.gd")
const Wire := preload("res://src/link/wire.gd")


static func run(t: RefCounted) -> void:
	t.suite("hearing — 배운 낱말만으로 된 네 마디")
	var worlds: RefCounted = Worlds.load_default()
	var places: Array = worlds.world_ids().filter(func(id: String) -> bool: return id != "sol.earth")
	t.eq(Hearing.lines("sol.earth"), [], "우리말이 통하는 우체국에는 없다")
	var kept := Say.tongue
	for tongue: String in Say.TONGUES:
		Say.use(tongue)
		var book: Array = Alien.lexicon("sol.mars", worlds_of(), range(5), 4)
		var glosses: Array = ["나", "너", "우리"].map(func(means: String) -> String: return Hearing.find(book, means)["gloss"])
		t.ok(glosses[0] != glosses[1] and glosses[1] != glosses[2] and glosses[0] != glosses[2] and (tongue != "en" or glosses == ["I", "you", "we"]), "%s: '나'와 '너'와 '우리'의 뜻이 서로 다르다 %s" % [tongue, glosses])
	Say.use(kept)
	t.ok(places.all(func(id: String) -> bool: return Hearing.LAST.has(id)) and Hearing.LAST.size() == places.size(), "손으로 지은 마을마다 마지막 한마디가 따로 있다")
	var kinds: Dictionary = {}
	for id: String in Exo.ids():
		if not kinds.has(Alien.key_of(id)):
			kinds[Alien.key_of(id)] = true
			places.append(id)
		if kinds.size() == 8:
			break
	for place: String in places:
		_check_lines(t, worlds, place)
	_check_rules(t)


static func worlds_of() -> Array:
	return Worlds.load_default().neighbours("sol.mars")


static func _check_lines(t: RefCounted, worlds: RefCounted, place: String) -> void:
	var people: Array = worlds.neighbours(place)
	var all: Array = Hearing.lines(place)
	t.eq(all.size(), Hearing.COUNT, "%s: 네 마디가 있다" % place)
	var everyone: Array = range(people.size())
	for step: int in range(Hearing.COUNT):
		var need: int = [1, 2, 3, 3][step]
		var book: Array = Alien.lexicon(place, people, everyone, need)
		t.eq(Hearing.waiting(place, step, book), step, "%s: 모두와 인사하고 %d단계면 %d번째 마디가 들린다" % [place, need, step + 1])
		var spoken: Dictionary = Hearing.told(place, all[step][0], book)
		var said: Array = spoken["words"].map(func(word: Dictionary) -> String: return word.get("means", ""))
		var right := true
		for means: String in all[step][0]:
			right = right and means in said
		t.ok(right and spoken["words"].all(func(word: Dictionary) -> bool: return word["known"] or word.get("habit", false)), "%s: 모르는 낱말이 섞이지 않는다 %s" % [place, all[step][0]])
		t.ok(Alien.seconds(spoken) > 0.3 and Alien.seconds(spoken) < 7.0, "%s: 한마디는 짧다(%.1f초)" % [place, Alien.seconds(spoken)])
		var offers: Array = Hearing.choices(place, step, book)
		t.ok(offers.size() == 3 and all[step][1] in offers and offers[0] != offers[1] and offers[1] != offers[2] and offers[0] != offers[2], "%s: 고를 말 셋에 맞는 것이 하나 있다 %s" % [place, offers])
	t.eq(Hearing.waiting(place, 0, Alien.lexicon(place, people, everyone, 0)), -1, "%s: 낯선 사이에는 아직 들리지 않는다" % place)
	t.eq(Hearing.waiting(place, Hearing.COUNT, Alien.lexicon(place, people, everyone, 4)), -1, "%s: 네 마디를 다 들으면 끝난다" % place)
	var fresh: Array = (all[-1][0] as Array).filter(func(means: String) -> bool: return means not in Hearing.ripe(place, 3))
	t.ok(fresh.size() <= 3 and fresh.size() < (all[-1][0] as Array).size(), "%s: 마지막 한마디에는 앞에서 알아들은 낱말이 들어 있다(처음 나오는 것 %s)" % [place, fresh])
	for said: Array in Hearing.REPLIES:
		t.ok(not Hearing.told(place, said[0], Alien.lexicon(place, people, everyone, 3))["words"].is_empty(), "%s: 내 대답도 배운 낱말로 한다" % place)


static func _check_rules(t: RefCounted) -> void:
	t.suite("hearing_rules")
	var game: RefCounted = t.session(360, true)
	t.teleport(game, "sol.earth.moon")
	var hear := func(step: Variant) -> Dictionary: return game.dispatch({"type": "HEAR", "place_id": "sol.earth.moon", "step": step})
	t.code(hear.call(0), "LOCKED", "인사도 하기 전에는 들리지 않는다")
	for index: int in range(5):
		game.dispatch({"type": "GREET", "place_id": "sol.earth.moon", "neighbour_id": index})
	t.code(hear.call(1), "LOCKED", "차례를 건너뛰지 못한다")
	t.code(hear.call(4), "INVALID_TARGET", "네 마디뿐이다")
	t.code(hear.call("0"), "INVALID_TARGET", "번호가 아니면 받지 않는다")
	var before: int = Schema.bond_of(game.state(), "sol.earth.moon")["points"]
	t.code(hear.call(0), "OK", "모두와 인사하면 첫 마디를 알아듣는다")
	t.eq(Schema.bond_of(game.state(), "sol.earth.moon")["points"], before + 4, "알아들은 만큼 친해진다")
	t.eq(Schema.bond_of(game.state(), "sol.earth.moon")["heard"], 1, "들은 마디를 적어 둔다")
	t.code(hear.call(0), "OK", "친구가 먼저 알아들은 마디를 또 알아들어도 틀리지 않는다")
	t.eq(Schema.bond_of(game.state(), "sol.earth.moon")["points"], before + 4, "그때는 점수가 더 오르지 않는다")
	t.ok(Wire.may_ask({"type": "HEAR", "place_id": "sol.earth.moon", "step": 0}), "함께 여행하는 친구도 듣는다")
	t.code(hear.call(1), "LOCKED", "아는 낱말이 모자라면 다음 마디는 기다린다")
	t.eq(Schema.validate_state(game.state()), "", "저장할 수 있는 상태다")
	var odd: Dictionary = game.state().duplicate(true)
	odd["bonds"]["sol.earth.moon"]["heard"] = 5
	t.ok(not Schema.validate_state(odd).is_empty(), "네 마디보다 많이 적힌 저장은 받지 않는다")
	var old: Dictionary = game.state().duplicate(true)
	old["bonds"]["sol.earth.moon"].erase("heard")
	t.eq(Schema.normalize(old)["bonds"]["sol.earth.moon"]["heard"], 0, "이 놀이가 생기기 전의 저장은 처음부터 듣는다")
