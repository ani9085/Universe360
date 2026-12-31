extends RefCounted
## 이웃들의 말을 짓는 곳. 지구의 어느 말도 아니고, data/worlds/tongues.json 에 적은 규칙으로 지어낸다.
## 같은 낱말은 언제 들어도 같은 소리이고, 이웃이 가르쳐 준 낱말은 문장 속에서도 그 낱말로 나온다.
##
## 문장 하나를 짓는 차례: 우리말 원문을 낱말로 자른다 → 낱말마다 이곳 말을 붙인다 → 이곳의 말법(rule)대로 엮는다.
##   speak(곳, 글, 낱말책) → {words: [{raw, text, gloss, known}…], beats: [{word, note, long, loud, rest}…], joined}
## 낱말책(lexicon)은 이웃이 가르쳐 준 낱말과, 친해지면 저절로 알게 되는 쉬운 낱말로 되어 있다.

const JsonUtil := preload("res://src/core/json_util.gd")
const Say := preload("res://src/core/say.gd")
const Exo := preload("res://src/catalog/exo_catalog.gd")
const ExoWorlds := preload("res://src/content/exo_worlds.gd")

const PATH := "res://data/worlds/tongues.json"
const MOST := 7                       ## 한 문장에서 소리 내는 낱말 수
const PER_LEVEL := 4                  ## 친밀도가 한 단계 오를 때마다 더 알아듣는 쉬운 낱말 수
const ON := "ㄱㄲㄴㄷㄸㄹㅁㅂㅃㅅㅆㅇㅈㅉㅊㅋㅌㅍㅎ"
const MID := "ㅏㅐㅑㅒㅓㅔㅕㅖㅗㅘㅙㅚㅛㅜㅝㅞㅟㅠㅡㅢㅣ"
const TAIL := " ㄱㄲㄳㄴㄵㄶㄷㄹㄺㄻㄼㄽㄾㄿㅀㅁㅂㅄㅅㅆㅇㅈㅊㅋㅌㅍㅎ"
const NOTES := {"도": 0, "미": 1, "솔": 2, "라": 3}       ## 노래로 하는 말의 음

## 낱말 끝에 붙는 말. 떼어 내야 "별이"와 "별을"이 같은 낱말이 된다.
const PARTICLES: Array = ["이라고", "이라는", "에서는", "에서도", "이거든", "까지", "부터", "에서", "으로", "이랑", "처럼", "보다", "한테", "에게", "이야", "라고", "이나", "에는", "에도", "이라", "에요", "예요",
		"은", "는", "이", "가", "을", "를", "의", "에", "도", "로", "와", "과", "랑", "만", "야", "요"]
## 친해지면 저절로 알아듣게 되는 쉬운 낱말 [뜻, 문장에서 만나는 꼴…]
const EASY: Array = [
	["우리", "우리", "우린"], ["너", "너", "넌", "네", "네가", "너희", "당신"], ["별", "별", "별빛"], ["좋다", "좋아", "좋은", "좋지", "좋겠어"],
	["나", "나", "난", "내", "내가", "나도"], ["지구", "지구"], ["여기", "여기", "여긴", "이곳"], ["있다", "있어", "있대", "있는", "있지", "있거든", "있어요"],
	["해", "해"], ["작다", "작은", "작아", "작고", "작지만"], ["크다", "큰", "커", "커다란", "크게", "크기"], ["같이", "같이", "함께"],
	["늘", "늘", "언제나"], ["빛", "빛", "햇빛", "불빛"], ["하늘", "하늘", "밤하늘"], ["편지", "편지"],
]
## 뜻풀이로 적을 때 첫 글자를 크게 쓰는 이름들
const NAMES: Array = ["지구", "해", "태양", "달", "목성", "천왕성", "해왕성", "명왕성", "트리톤", "케플러-16b"]
## 독일말은 이름씨를 모두 크게 쓴다. 이름씨가 아닌 것만 작게
const NOT_NOUNS: Array = ["안녕", "여기", "늘", "같이", "좋다", "고마워", "괜찮아", "또 만나", "한 해", "하루", "한 달", "한 바퀴", "얇다",
		"작은 별", "좋은 대답", "숨 한 번", "차례", "올해 농사", "백만 년", "그이의 팔찌", "별의 마지막", "옛날", "음력 7월 7일"]
## 우리말에 있는 짧은 낱말과 겹치면 헷갈리므로 다시 짓는다
const PLAIN: Array = ["나", "너", "저", "해", "달", "별", "빛", "땅", "물", "불", "산", "강", "돌", "눈", "비", "손", "발", "소", "개", "집", "문", "다", "늘", "낮", "밤", "안", "못", "네", "넌", "난"]
## 우연히 점잖지 못한 말이 되면 다시 짓는다(온 가족이 듣는 말이다)
const RUDE: Array = ["똥", "씨", "시바", "시발", "시파", "시팔", "시팍", "보지", "자지", "좆", "좃", "존나", "졸라", "지랄", "니미", "미친", "새끼", "년", "놈", "섹", "젖", "바보", "빠구", "또라", "죽", "망할", "애미", "애비", "간나", "후장", "자위", "염병", "등신"]
const RUDE_ABROAD: Array = ["fuck", "fuk", "shit", "sex", "kok", "cock", "dik", "dick", "cum", "kum", "tit", "puta", "puto", "kut", "nig", "nazi", "nasi", "pis", "caca", "kaka", "cul", "pipi", "popo", "poo", "musch", "fick", "arsch", "merd", "porn", "anal", "anus", "suck", "suk", "kik", "negr", "rap", "kill", "bunda", "hure", "chup", "chin", "manko", "baka", "shin", "unko",
	"kakk", "tett", "cazz", "kulo", "minch", "pizd", "kurw", "huj", "hui", "mud", "jeb", "duppa", "pipa", "srat"]
const RUDE_WHOLE: Array = ["ass", "die", "con", "cu", "pau", "pd", "tot", "cona", "ano", "bite", "rabo", "teta", "mona"]

static var _all: Dictionary = {}


# ───────────────────────── 어느 말인지 ─────────────────────────

static func all() -> Dictionary:
	if _all.is_empty():
		# 소리는 어느 말에서도 그대로여야 하므로, 사람이 읽는 글만 지금 쓰는 말로 바꾼다
		var loaded: Dictionary = JsonUtil.read_raw(PATH)
		if loaded["ok"]:
			_all = loaded["data"]["tongues"]
			for key: String in _all:
				for told: String in ["name", "about", "earth"]:
					_all[key][told] = Say.t(_all[key][told])
		else:
			push_error("이웃들의 말을 읽지 못했습니다: %s" % loaded["error"])
	return _all


## 그곳에서 쓰는 말의 이름표. 지구처럼 우리말이 통하는 곳은 빈 글자.
static func key_of(place: String) -> String:
	if Exo.has(place):
		return ExoWorlds.kind_of(place)
	return place if all().has(place) else ""


static func has(place: String) -> bool:
	return not key_of(place).is_empty()


static func tongue(place: String) -> Dictionary:
	return all().get(key_of(place), {})


# ───────────────────────── 낱말 ─────────────────────────

## 그곳에서 만날 수 있는 낱말 모두. people: 이웃들(means 우리말 뜻, song 우리말로 적은 소리, meaning·word 는 지금 쓰는 말)
## [{means, forms, raw, text, gloss, known, from}…] from: 가르쳐 준 이웃의 차례, 쉬운 낱말이면 -1
static func lexicon(place: String, people: Array, greeted: Array, level: int) -> Array:
	var out: Array = []
	var taught: Array = []
	var used: Array = []
	for index: int in range(people.size()):
		var person: Dictionary = people[index]
		var means: String = person.get("means", person["meaning"])
		taught.append(means)
		used.append(str(person.get("song", person["word"])))
		out.append({"means": means, "forms": [], "raw": str(person.get("song", person["word"])), "text": person["word"], "gloss": _gloss(person.get("means", person["meaning"]), person["meaning"]), "known": index in greeted, "from": index})
	var same: Dictionary = tongue(place).get("same", {})
	var turn := 0
	for easy: Array in EASY:
		if easy[0] in taught:
			continue
		var raw: String = same[easy[0]] if same.has(easy[0]) else make(place, easy[0], used)
		used.append(raw)
		out.append({"means": easy[0], "forms": easy.slice(1), "raw": raw, "text": Say.sound(raw), "gloss": _gloss(easy[0], Say.t("나는") if easy[0] == "나" and Say.tongue != "ko" else Say.t(easy[0])), "known": turn < level * PER_LEVEL, "from": -1})
		turn += 1
	return out


## 낱말 하나를 짓는다. 같은 뿌리는 늘 같은 소리가 된다.
static func make(place: String, root: String, taken: Array = []) -> String:
	var how := tongue(place)
	for salt: int in range(60):
		var made := _roll(how, _mix(("%s|%s|%d" % [how["rule"], root, salt]).hash()))
		if made not in PLAIN and made not in taken and polite(made):
			return made
	return "아우"


## 비슷한 글자에서도 고르게 흩어지는 수
static func _mix(value: int) -> int:
	var mixed := (value ^ (value >> 15)) * 2246822519 & 0xFFFFFFFF
	mixed = (mixed ^ (mixed >> 13)) * 3266489917 & 0xFFFFFFFF
	return (mixed ^ (mixed >> 16)) & 0x7FFFFFFF


## 인사말이 높임말인 이웃인가. 우리말 원문으로 본다
static func formal(hello: String) -> bool:
	var end := hello.rstrip(" .!?…~'")
	return end.ends_with("요") or end.ends_with("니다")


static func polite(word: String) -> bool:
	for bad: String in RUDE:
		if word.contains(bad):
			return false
	var latin := _latin(word)
	for bad: String in RUDE_ABROAD:
		if latin.contains(bad):
			return false
	return latin not in RUDE_WHOLE


static func _latin(word: String) -> String:
	var kept := Say.tongue
	Say.tongue = "en"
	var out := Say.sound(word).to_lower()
	Say.tongue = kept
	return out


static func _roll(how: Dictionary, seed: int) -> String:
	var rule: String = how["rule"]
	var long: int = int(how["len"][0]) + (seed / 7) % (int(how["len"][1]) - int(how["len"][0]) + 1)
	if rule == "song":
		var song := ""
		for index: int in range(3):
			song += str(NOTES.keys()[(seed / [1, 5, 23][index]) % 4])
		return song
	var bits: Array = []
	var only: String = how["v"][(seed / 11) % str(how["v"]).length()]          # 한 낱말에 한 홀소리만 쓰는 말을 위해
	for index: int in range(long):
		var at := seed / int(pow(13.0, index + 1))
		var on: String = how["on"][at % str(how["on"]).length()]
		var mid: String = only if rule == "harmony" else how["v"][(at / 4) % str(how["v"]).length()]
		var tail := ""
		if not str(how["coda"]).is_empty() and (at / 3) % 3 == 0:
			tail = how["coda"][(at / 9) % str(how["coda"]).length()]
		bits.append(block(on, mid, tail))
	match rule:
		"mirror":
			bits = [bits[0], bits[1], bits[0]] if bits.size() == 3 else [bits[0], bits[1], bits[1], bits[0]]
		"double":
			bits = bits + bits
		"join":
			bits.append(how["parts"][(seed / 31) % (how["parts"] as Array).size()])
		"stutter":
			bits.push_front(open(bits[0]))
	return "".join(bits)


## 자모를 모아 한 글자로
static func block(on: String, mid: String, tail: String = "") -> String:
	return char(0xAC00 + (ON.find(on) * 21 + MID.find(mid)) * 28 + (TAIL.find(tail) if not tail.is_empty() else 0))


## 받침을 뗀 글자
static func open(letter: String) -> String:
	var code := letter.unicode_at(0) - 0xAC00
	return char(0xAC00 + code / 28 * 28) if code >= 0 and code < 11172 else letter


## [첫소리, 홀소리, 끝소리] 차례. 한글이 아니면 빈 것.
static func parts(letter: String) -> Array:
	var code := letter.unicode_at(0) - 0xAC00
	return [code / 588, (code % 588) / 28, code % 28] if code >= 0 and code < 11172 else []


# ───────────────────────── 문장 ─────────────────────────

## 우리말 원문을 낱말 뿌리로 자른다.
static func roots(source: String) -> Array:
	var out: Array = []
	var plain := source
	for mark: String in [".", ",", "!", "?", "…", "'", "\"", "(", ")", "·", "‘", "’", "“", "”", "。", "、", "！", "？", "「", "」", "¡", "¿", ":", ";", "%"]:
		plain = plain.replace(mark, " ")
	for word: String in plain.split(" ", false):
		if word.length() > 14:          # 띄어 쓰지 않는 말은 몇 글자씩 끊는다
			for at: int in range(0, word.length(), 4):
				out.append(word.substr(at, 4))
		else:
			out.append(word)
	for at: int in range(out.size() - 1, 0, -1):          # "한 해"는 해가 아니라 일 년이다
		if str(out[at]).begins_with("해") and (out[at - 1] == "한" or str(out[at - 1]).is_valid_int()):
			out[at - 1] = "한해"
			out.remove_at(at)
	return out


static func strip(word: String) -> String:
	for tail: String in PARTICLES:
		if word.length() > tail.length() and word.ends_with(tail):
			return word.left(-tail.length())
	return word


## 글 한 도막을 이곳 말로. source: 우리말 원문(찾지 못하면 화면에 나오는 글 그대로)
static func speak(place: String, source: String, book: Array) -> Dictionary:
	var how := tongue(place)
	if how.is_empty() or source.is_empty():
		return {"words": [], "beats": [], "joined": false}
	var picked: Array = []
	for root: String in roots(source):
		picked.append(_word(place, root, book))
	picked = _shorten(picked)
	var words := _weave(how, picked, source)
	return {"words": words, "beats": beats(how, words), "joined": how["rule"] == "merge"}


## 낱말 몇 개만 소리 낸다(번역 자막을 붙이면 된다)
static func phrase(place: String, words: Array) -> Dictionary:
	var how := tongue(place)
	return {"words": words, "beats": beats(how, words), "joined": false}


## 아는 낱말(낱말책의 것)만으로 지은 문장. 이곳의 말법대로 엮는다.
static func weave(place: String, entries: Array) -> Dictionary:
	var how := tongue(place)
	var picked: Array = []
	for entry: Dictionary in entries:
		picked.append(_taken(entry))
	var words := _weave(how, picked, "")
	for word: Dictionary in words:
		if not word["known"]:
			word["habit"] = true          # 이곳에서는 말할 때마다 붙는 말
	return {"words": words, "beats": beats(how, words), "joined": how["rule"] == "merge"}


## 낱말 밑에 붙는 뜻. 문장 가운데에 놓이므로 이름이 아니면 작은 글자로 시작한다.
static func _gloss(means: String, words: String) -> String:
	if means in NAMES or words == "I" or (Say.tongue == "de" and means not in NOT_NOUNS):
		return words
	return words.left(1).to_lower() + words.substr(1)


static func _word(place: String, root: String, book: Array) -> Dictionary:
	var bare := strip(root)
	for entry: Dictionary in book:
		if root == entry["raw"] or bare == entry["raw"] or root in entry["forms"] or bare in entry["forms"] or root == entry["means"] or bare == entry["means"]:
			return _taken(entry)
	for entry: Dictionary in book:          # 움직임을 뜻하는 낱말은 끝이 바뀐다: 뛰다 → 뛰면
		var means: String = entry["means"]
		if entry["from"] >= 0 and means.ends_with("다") and means.length() >= 2 and root.begins_with(means.left(-1)):
			return _taken(entry)
	var raw := make(place, bare)
	return {"raw": raw, "text": Say.sound(raw), "gloss": "", "known": false}


static func _taken(entry: Dictionary) -> Dictionary:
	return {"raw": entry["raw"], "text": entry["text"], "gloss": entry["gloss"] if entry["known"] else "", "known": entry["known"], "means": entry["means"]}


## 긴 말은 아는 낱말을 남기고 줄인다.
static func _shorten(words: Array) -> Array:
	var room := MOST - words.filter(func(word: Dictionary) -> bool: return word["known"]).size()
	var out: Array = []
	for word: Dictionary in words:
		if out.size() >= MOST:
			break
		if not out.is_empty() and out[-1]["raw"] == word["raw"]:
			continue
		if word["known"]:
			out.append(word)
		elif room > 0:
			room -= 1
			out.append(word)
	return out


static func _plain(raw: String) -> Dictionary:
	return {"raw": raw, "text": Say.sound(raw), "gloss": "", "known": false}


## 이곳의 말법. 뜻이 있는 낱말은 그대로 두고, 자리와 붙는 말만 바꾼다.
static func _weave(how: Dictionary, words: Array, source: String) -> Array:
	var out := words.duplicate(true)
	if out.is_empty():
		return out
	match str(how["rule"]):
		"mirror":
			out.reverse()
		"front":
			out.push_front(out.pop_back())
		"ring", "echo":
			var again: Dictionary = (out[0] if how["rule"] == "ring" else out[-1]).duplicate()
			out.append(again)
		"swell":
			for index: int in range(out.size()):
				if not out[index]["known"] and index % 3 == 2:
					var last: Array = parts(out[index]["raw"].right(1))
					var grown: String = out[index]["raw"] + char(0xAC00 + (11 * 21 + int(last[1])) * 28).repeat(2)
					if polite(grown):
						out[index] = _plain(grown)
		"chain":
			for index: int in range(1, out.size()):
				var before: String = open(str(out[index - 1]["raw"]).right(1))
				if out[index]["gloss"].is_empty() and not str(out[index]["raw"]).begins_with(before) and polite(before + out[index]["raw"]):
					out[index] = _plain(before + out[index]["raw"])
		"shadow":
			for index: int in range(out.size()):
				if out[index]["gloss"].is_empty() and index % 2 == 0:
					var cast := _shade(out[index]["raw"])
					if polite(out[index]["raw"] + cast):
						out[index] = _plain(out[index]["raw"] + cast)
		"bell":
			for index: int in range(1, out.size(), 2):
				if out[index]["gloss"].is_empty():
					out[index] = _plain(out[index]["raw"] + how["tail"])
	if how.has("start") and out[0]["raw"] != how["start"][0]:
		out.push_front(_plain(how["start"][0]))
	if how.has("end"):
		var tails: Array = how["end"]
		var which := absi(source.hash()) % tails.size()
		if how["rule"] == "witness":
			which = 1 if source.contains("대요") or source.contains("대.") or source.contains("래요") or source.contains("몰라") else 0
		out.append(_plain(tails[which]))
	return out


## 낱말의 그림자: 홀소리만 바꾼 소리
static func _shade(word: String) -> String:
	const TURN := {0: 4, 4: 0, 8: 20, 20: 8}
	var out := ""
	for letter: String in word:
		var bits := parts(letter)
		out += letter if bits.is_empty() else char(0xAC00 + (int(bits[0]) * 21 + int(TURN.get(int(bits[1]), 0))) * 28 + int(bits[2]))
	return out


# ───────────────────────── 소리 ─────────────────────────

## 글자마다 언제 어떤 높이로 소리 낼지. note: 바탕 높이에서 몇 반음 위인지, rest: 다음 소리까지(초)
static func beats(how: Dictionary, words: Array) -> Array:
	var out: Array = []
	var rule: String = how["rule"]
	var scale: Array = how["voice"][2]
	var total := 0
	for word: Dictionary in words:
		total += str(word["raw"]).length()
	var pace := {"morse": 0.1, "step": 0.16, "echo": 0.18, "merge": 0.15, "song": 0.2, "call": 0.13, "breath": 0.15}.get(rule, 0.12) as float
	var count := 0
	for index: int in range(words.size()):
		var letters: String = words[index]["raw"]
		for at: int in range(letters.length()):
			var bits := parts(letters[at])
			if bits.is_empty():
				continue
			var note := int(scale[(int(bits[0]) * 5 + int(bits[1]) * 3) % scale.size()])
			if NOTES.has(letters[at]) and rule == "song":
				note = int(scale[NOTES[letters[at]]])
			elif rule == "wing" or rule == "tone":
				note += 7 if count % 2 == 0 else -3
			elif rule == "shadow" and at * 2 >= letters.length() and letters.length() > 2:
				note -= 5
			var long := pace
			if rule == "morse":
				long = pace * (2.2 if int(bits[1]) == 0 else 0.8)
			var loud := 1.0
			if rule == "grow":
				loud = lerpf(0.45, 1.25, float(count) / maxf(total - 1, 1.0))
			elif rule == "echo" and index == words.size() - 1 and words.size() > 1:
				loud = 0.55
			var rest := long
			if at == letters.length() - 1 and rule != "merge":
				rest += 0.26 if rule == "pause" else (0.06 if rule != "step" else 0.0)
			out.append({"word": index, "note": note, "long": long, "loud": loud, "rest": rest})
			count += 1
	return out


static func seconds(spoken: Dictionary) -> float:
	var out := 0.0
	for beat: Dictionary in spoken["beats"]:
		out += float(beat["rest"])
	return out
