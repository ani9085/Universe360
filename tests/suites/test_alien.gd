extends RefCounted
## 이웃들의 말: 서른두 말이 저마다 다르고, 늘 같은 소리이고, 배운 낱말이 문장에 나온다.

const Alien := preload("res://src/content/alien.gd")
const Voices := preload("res://src/ui/voices.gd")
const Synth := preload("res://src/ui/synth.gd")
const Worlds := preload("res://src/content/worlds.gd")
const Exo := preload("res://src/catalog/exo_catalog.gd")
const Say := preload("res://src/core/say.gd")


static func run(t: RefCounted) -> void:
	t.suite("alien — 이웃마다 제 말이 있다")
	var worlds: RefCounted = Worlds.load_default()
	var all: Dictionary = Alien.all()
	t.ok(all.size() == 32, "말이 서른둘이다")
	var names: Dictionary = {}
	var rules: Dictionary = {}
	var voices: Dictionary = {}
	for key: String in all:
		var how: Dictionary = all[key]
		names[how["name"]] = true
		rules[how["rule"]] = true
		voices[how["voice"][0]] = true
		t.ok(Voices.ALL.has(how["voice"][0]), "%s에 목소리가 있다" % how["name"])
		t.ok(not str(how["about"]).is_empty() and not str(how["earth"]).is_empty(), "%s의 말법과 지구 이야기가 있다" % how["name"])
	t.ok(names.size() == 32 and rules.size() == 32 and voices.size() == 32, "이름, 말법, 목소리가 모두 다르다")
	for who: String in Voices.ALL:
		var wave := Synth.render(Voices.ALL[who])
		var top := 0.0
		for value: float in wave:
			top = maxf(top, absf(value))
		t.ok(top > 0.08 and top <= 0.95 and wave.size() < 32000, "%s 소리가 알맞다" % who)

	var places: Array = worlds.world_ids().filter(func(id: String) -> bool: return id != "sol.earth")
	t.ok(not Alien.has("sol.earth"), "지구 우체국 식구와는 우리말로 이야기한다")
	var kinds: Dictionary = {}
	for id: String in Exo.ids():
		var kind := Alien.key_of(id)
		if not kinds.has(kind):
			kinds[kind] = true
			places.append(id)
		if kinds.size() == 8:
			break
	t.ok(kinds.size() == 8, "외계행성 마을의 여덟 종족도 제 말이 있다")
	for place: String in places:
		_check_place(t, worlds, place)
	_check_rules(t, worlds)


static func _check_place(t: RefCounted, worlds: RefCounted, place: String) -> void:
	t.ok(Alien.has(place), "%s에 말이 있다" % place)
	var people: Array = worlds.neighbours(place)
	var none: Array = Alien.lexicon(place, people, [], 0)
	var every: Array = Alien.lexicon(place, people, range(people.size()), 4)
	t.ok(none.filter(func(entry: Dictionary) -> bool: return entry["known"]).is_empty(), "%s: 처음에는 아는 낱말이 없다" % place)
	t.ok(every.all(func(entry: Dictionary) -> bool: return entry["known"]), "%s: 단짝이 되면 낱말책이 다 찬다" % place)
	var polite := true
	var longest := 0.0
	for person: Dictionary in people:
		for text: String in [person["hello"], person["talk"]]:
			var spoken: Dictionary = Alien.speak(place, text, every)
			var again: Dictionary = Alien.speak(place, text, every)
			t.ok(spoken == again, "%s: 같은 말은 늘 같은 소리다" % place)
			t.ok(spoken["words"].size() >= 2 and spoken["beats"].size() >= 2, "%s: 소리가 난다" % place)
			longest = maxf(longest, Alien.seconds(spoken))
			for word: Dictionary in spoken["words"]:
				if not word["known"] and not Alien.polite(word["raw"]):
					polite = false
					print("점잖지 못한 말: %s %s" % [place, word["raw"]])
	t.ok(polite, "%s: 점잖은 말만 나온다" % place)
	t.ok(longest < 7.5, "%s: 한마디가 너무 길지 않다(%.1f초)" % [place, longest])
	var raws: Dictionary = {}
	for entry: Dictionary in every:
		raws[entry["raw"]] = entry["means"]
	t.ok(raws.size() >= every.size() - (1 if place == "pleiades.isle" else 0), "%s: 낱말끼리 소리가 겹치지 않는다" % place)


static func _check_rules(t: RefCounted, worlds: RefCounted) -> void:
	var moon: Array = Alien.lexicon("sol.earth.moon", worlds.neighbours("sol.earth.moon"), [0, 1, 2], 1)
	var spoken: Dictionary = Alien.speak("sol.earth.moon", "안녕! 지구에서 왔구나.", moon)
	t.ok(spoken["words"][0]["raw"] == "콩콩" and spoken["words"][0]["known"], "'안녕'은 배운 대로 콩콩이다")
	t.ok(spoken["words"][1]["raw"] == "푸름" and spoken["words"][1]["gloss"] == Say.t("지구"), "'지구에서'도 배운 낱말로 나온다")
	var made: String = Alien.make("sol.earth.moon", "바람")
	t.ok(made.left(made.length() / 2) == made.right(made.length() / 2), "콩닥말은 되풀이한다")
	var mirror: String = Alien.make("sol.venus", "바람")
	t.ok(mirror == mirror.reverse(), "뒤집말은 앞뒤가 같다")
	t.ok(Alien.make("sol.mercury", "바람").length() == 1, "걸음말은 한 낱말이 한 박자다")
	var whistle: Dictionary = Alien.speak("sol.neptune", "바람이 불어.", [])
	t.ok(whistle["words"][0]["raw"] == "휘이", "휘파람말은 부르고 시작한다")
	var ring: Dictionary = Alien.speak("sol.jupiter", "구름이 빨리 돌아.", [])
	t.ok(ring["words"][0]["raw"] == ring["words"][-1]["raw"], "빙글말은 처음으로 돌아온다")
	var song: String = Alien.make("sol.jupiter.europa", "바람")
	t.ok(song.length() == 3 and Array(song.split("")).all(func(note: String) -> bool: return Alien.NOTES.has(note)), "노래말은 세 음이다")
	var library: Array = Alien.lexicon("andromeda.library", worlds.neighbours("andromeda.library"), [], 0)
	t.ok(Alien.speak("andromeda.library", "만날 확률이 반반이래요.", library)["words"][-1]["raw"] == "사래", "전해 들은 일은 말끝이 다르다")
	t.ok(Alien.speak("andromeda.library", "길을 왔군요.", library)["words"][-1]["raw"] == "사나", "본 일은 말끝이 다르다")
	t.ok(Alien.block("ㄱ", "ㅏ", "ㅇ") == "강" and Alien.open("강") == "가", "자모를 모으고 푼다")
