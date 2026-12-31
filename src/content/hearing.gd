extends RefCounted
## 번역기를 끄고 듣는 말. 이웃이 아는 낱말만으로 짧게 말하면, 그 글자를 직접 읽고 무슨 뜻인지 고른다.
## 마을마다 네 마디. 앞에서 알아들은 낱말은 밑에 붙던 뜻이 걷히고, 마지막 한마디는 뜻이 하나도 없이 나온다.
## 낱말은 우리말 뜻으로 적는다. 그곳의 소리와 차례는 alien.gd 의 말법이 정한다.

const Alien := preload("res://src/content/alien.gd")
const Exo := preload("res://src/catalog/exo_catalog.gd")
const Say := preload("res://src/core/say.gd")

const COUNT := 4

## 첫 마디, 둘째, 셋째에 쓸 말. 마지막 한마디에 나올 낱말을 미리 만나게 해 주는 것을 고른다. [낱말들, 뜻]
const SHORT: Array = [
	[[["너", "좋다"], "네가 좋아."], [["우리", "별", "좋다"], "우리 별이 참 좋아."]],
	[[["너", "여기", "있다"], "네가 여기 있네."], [["나", "지구", "좋다"], "나는 지구가 좋아."], [["나", "여기", "좋다"], "나는 여기가 좋아."]],
	[[["우리", "같이", "있다"], "우리는 같이 있어."], [["지구", "작다", "좋다"], "지구는 작지만 좋은 곳이야."], [["해", "크다", "우리", "작다"], "해는 크고 우리는 작아."]],
]
## 마지막 한마디. 그 마을에서 배운 낱말이 들어 있다.
const LAST := {
	"sol.earth.moon": [["지구", "멀어지다", "우리", "같이", "있다"], "지구가 멀어져도 우리는 같이 있어."],
	"sol.mars": [["해넘이", "너", "같이", "좋다"], "해넘이는 너랑 같이 보는 게 좋아."],
	"sol.venus": [["지구", "샛별", "우리", "별"], "지구에서 보는 샛별이 바로 우리 별이야."],
	"sol.mercury": [["밤", "너", "같이", "걷기", "좋다"], "밤에도 너랑 같이 걸으면 좋아."],
	"sol.jupiter": [["바람", "크다", "우리", "같이", "있다"], "바람이 거세도 우리는 같이 있어."],
	"sol.jupiter.io": [["여기", "화산", "있다", "너", "있다"], "여기엔 화산도 있고 너도 있어."],
	"sol.jupiter.europa": [["얼음", "크다", "우리", "친구"], "얼음이 두꺼워도 우리는 친구야."],
	"sol.saturn": [["우리", "작다", "같이", "고리"], "우리는 작지만 같이 모이면 고리가 돼."],
	"sol.saturn.titan": [["비", "너", "여기", "있다", "좋다"], "비가 와도 네가 여기 있어서 좋아."],
	"sol.uranus": [["겨울", "너", "같이", "있다", "좋다"], "겨울에도 너랑 같이 있으면 좋아."],
	"sol.neptune": [["해왕성", "지구", "같이", "해", "있다"], "해왕성도 지구도 같은 해 곁에 있어."],
	"sol.pluto": [["명왕성", "작다", "괜찮아"], "명왕성은 작아도 괜찮아."],
	"proxima.b": [["너", "태양", "여기", "작다", "별"], "너희 태양은 여기서 작은 별이야."],
	"sirius.isle": [["작은 별", "같이", "있다", "좋다"], "작은 별이 같이 있어서 좋아."],
	"tauceti.isle": [["너", "여기", "있다", "좋은 대답"], "네가 여기 온 게 가장 좋은 대답이야."],
	"altair.isle": [["까치", "있다", "우리", "같이", "있다"], "까치가 있어서 우리가 같이 있어."],
	"vega.isle": [["음력 7월 7일", "우리", "같이", "있다"], "음력 7월 7일에는 우리가 같이 있어."],
	"trappist1.e": [["해", "작다", "이웃", "크다"], "해는 작지만 이웃은 커다랗게 보여."],
	"kepler16.moon": [["비밀", "나", "너", "좋다"], "비밀인데, 나는 네가 좋아."],
	"pleiades.isle": [["너", "우리", "식구"], "너도 우리 식구야."],
	"polaris.isle": [["너", "지구", "있다", "나", "여기", "있다"], "네가 지구에 있어도 나는 여기 있어."],
	"betelgeuse.isle": [["우리", "같이", "별", "먼지"], "우리는 모두 별에서 온 먼지야."],
	"psr1257.c": [["중성자별", "작다", "시계", "좋다"], "중성자별은 작지만 좋은 시계야."],
	"andromeda.library": [["끝", "있다", "만남", "있다"], "끝이 있으면 만남도 있어."],
}
## 우주지도의 다른 마을에서 듣는 마지막 한마디
const LAST_FAR: Array = [["너", "고마워", "우리", "또 만나"], "고마워. 우리 또 만나."]
## 마지막 한마디를 알아들은 다음 내가 하는 대답. 어느 것이나 통한다.
const REPLIES: Array = [
	[["나", "너", "좋다"], "나도 네가 좋아."],
	[["나", "여기", "좋다"], "나도 여기가 좋아."],
	[["우리", "같이", "좋다"], "우리가 같이라서 좋아."],
]


## 그 마을에서 듣는 네 마디 [[낱말들, 뜻(우리말)]…]. 우리말이 통하는 곳이면 비어 있다.
static func lines(place: String) -> Array:
	if not Alien.has(place):
		return []
	var last: Array = LAST_FAR if Exo.has(place) else LAST[place]
	var out: Array = []
	var met: Array = []
	for step: int in range(SHORT.size()):
		var best: Array = []
		var most := -1
		for index: int in range((SHORT[step] as Array).size()):
			var line: Array = SHORT[step][index]
			var ready := (line[0] as Array).filter(func(means: String) -> bool: return means in last[0] and means not in met).size()
			var worth := ready * 10 + (index * 5 + absi(place.hash()) / 7) % 9
			if worth > most:
				most = worth
				best = line
		out.append(best)
		met.append_array(best[0])
	out.append(last)
	return out


## 지금 들을 수 있는 마디의 번호. 아직 모르는 낱말이 있거나 다 들었으면 -1
static func waiting(place: String, heard: int, book: Array) -> int:
	var all := lines(place)
	if heard >= all.size():
		return -1
	return heard if (all[heard][0] as Array).all(func(means: String) -> bool: return not find(book, means).is_empty()) else -1


## 낱말책에서 아는 낱말 찾기. 모르면 빈 것
static func find(book: Array, means: String) -> Dictionary:
	for entry: Dictionary in book:
		if entry["means"] == means and entry["known"]:
			return entry
	return {}


## 뜻으로 적은 낱말들을 이곳의 말로
static func told(place: String, words: Array, book: Array) -> Dictionary:
	return Alien.weave(place, words.map(func(means: String) -> Dictionary: return find(book, means)))


## 이미 알아들은 낱말의 뜻들. 이 낱말은 뜻을 붙이지 않아도 읽는다.
static func ripe(place: String, heard: int) -> Array:
	var out: Array = []
	for line: Array in lines(place).slice(0, heard):
		for means: String in line[0]:
			if means not in out:
				out.append(means)
	return out


## 고를 수 있는 세 가지 뜻(우리말). 맞는 것 하나와, 낱말이 가장 많이 겹치면서 뜻이 다른 것 둘.
static func choices(place: String, step: int, book: Array) -> Array:
	var all := lines(place)
	var right: Array = all[step]
	var pool: Array = []
	if step < COUNT - 1:
		for row: Array in SHORT:
			pool.append_array(row)
	else:
		pool = LAST.values()
		pool.append(LAST_FAR)
	var sounds := _sounds(right[0], book)
	var near: Array = []
	for index: int in range(pool.size()):
		var other: Array = pool[index]
		if other[1] == right[1]:
			continue
		var theirs := _sounds(other[0], book)
		var shared := theirs.filter(func(raw: String) -> bool: return raw in sounds).size()
		if shared == theirs.size() or shared == sounds.size():
			continue          # 한쪽이 다른 쪽에 통째로 들어 있으면 둘 다 맞는 말처럼 들린다
		near.append([shared * 100 - absi(theirs.size() - sounds.size()) * 10 - (index * 7 + absi(place.hash())) % 9, other[1]])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var out: Array = [near[0][1], near[1][1]]
	out.insert(absi((place + str(step)).hash()) % 3, right[1])
	return out


## 낱말의 소리. 같은 소리로 말하는 낱말(모모말의 '나'와 '우리')은 하나로 친다. 책에 없는 낱말은 뜻으로 견준다.
static func _sounds(words: Array, book: Array) -> Array:
	var out: Array = []
	for means: String in words:
		var sound := means
		for entry: Dictionary in book:
			if entry["means"] == means:
				sound = entry["raw"]
		if sound not in out:
			out.append(sound)
	return out
