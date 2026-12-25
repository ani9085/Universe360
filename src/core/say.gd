extends RefCounted
## 화면에 나오는 글을 고른 말로 바꾼다. 우리말이 원문이고, 다른 말은 data/lang/<말>.json 에서 찾는다(우리말 → 그 말).
## 없는 글은 우리말 그대로 나온다. 값이 들어가는 문장은 "%s" 가 든 원문을 먼저 바꾼 다음 값을 넣는다.
##   Say.t("한 해가 %d일이에요.") % days
## 말은 게임을 켤 때 한 번 정한다. 바꾸면 게임을 다시 연다(글을 담아 둔 곳이 많아서 새로 읽는 편이 확실하다).

const FOLDER := "res://data/lang/"
const TONGUES := {"ko": "한국어", "en": "English"}       ## 저마다 제 말로 적는다

const NAMED := {"en": {"Moon": "the Moon", "Sun": "the Sun", "Star with no name": "a star with no name"}}

static var tongue := "ko"
static var missed: Dictionary = {}        ## 옮긴 글이 없어 우리말 그대로 나간 것(검사할 때 본다)
static var _book: Dictionary = {}


## 쓸 말을 고른다. 모르는 말이면 우리말로 둔다.
static func use(wanted: String) -> void:
	tongue = wanted if wanted in TONGUES else "ko"
	_book = {}
	if tongue == "ko":
		return
	var file := FileAccess.open(FOLDER + tongue + ".json", FileAccess.READ)
	var parsed: Variant = JSON.parse_string(file.get_as_text()) if file != null else null
	if parsed is Dictionary:
		_book = parsed
	else:
		push_error("다른 말로 옮긴 글을 읽지 못했습니다: %s" % tongue)
		tongue = "ko"


static func t(words: String) -> String:
	if tongue == "ko":
		return words
	if not _book.has(words):
		if missed.size() < 4000:
			missed[words] = true
		return words
	return _book[words]


## 문장 속에 넣을 이름. 영어로는 달과 해 앞에 the 를 붙이고(Fly to the Moon), 이름 앞의 The 는 작게 쓴다
static func named(name: String) -> String:
	if tongue == "en" and name.begins_with("The "):
		return "the " + name.substr(4)
	return NAMED.get(tongue, {}).get(name, name)


## 표나 자료에 든 글을 모두 바꾼 사본. 우리말이면 그대로 돌려준다.
static func over(value: Variant) -> Variant:
	if tongue == "ko":
		return value.duplicate(true) if value is Dictionary or value is Array else value
	if value is String:
		return str(_book.get(value, value))
	if value is Array:
		return (value as Array).map(over)
	if value is Dictionary:
		var out := {}
		for key: Variant in value:
			out[key] = over(value[key])
		return out
	return value


## 종이에 바로 그리는 글도 옮긴 것인지 본다(개발판에서만). 남은 우리말은 missed 에 적힌다.
static func drawn(words: String) -> void:
	if tongue == "ko" or not OS.is_debug_build():
		return
	for index: int in range(words.length()):
		var code := words.unicode_at(index)
		if code >= 0xAC00 and code < 0xD7A4:
			missed[words] = true
			return


## 지어낸 별나라 말의 소리. 다른 말로 볼 때는 로마자로 적는다: "타닥타닥" → "tadaktadak"
static func sound(words: String) -> String:
	if tongue == "ko":
		return words
	const FIRST := ["g", "kk", "n", "d", "tt", "r", "m", "b", "pp", "s", "ss", "", "j", "jj", "ch", "k", "t", "p", "h"]
	const MIDDLE := ["a", "ae", "ya", "yae", "eo", "e", "yeo", "ye", "o", "wa", "wae", "oe", "yo", "u", "wo", "we", "wi", "yu", "eu", "ui", "i"]
	const LAST := ["", "k", "k", "k", "n", "n", "n", "t", "l", "k", "m", "l", "l", "l", "p", "l", "m", "p", "p", "t", "t", "ng", "t", "t", "k", "t", "p", "t"]
	var out := ""
	for index: int in range(words.length()):
		var code := words.unicode_at(index) - 0xAC00
		if code < 0 or code >= 11172:
			out += words[index]
		else:
			out += FIRST[code / 588] + MIDDLE[(code % 588) / 28] + LAST[code % 28]
	return out.left(1).to_upper() + out.substr(1)


## 큰 수를 짧게. 1.23e8 → "123 million"
static func large(value: float) -> String:
	for unit: Array in [[1.0e12, "%s trillion"], [1.0e9, "%s billion"], [1.0e6, "%s million"]]:
		if absf(value) >= unit[0] * 0.9995:
			var count: float = value / unit[0]
			return unit[1] % (number(count) if absf(count) >= 99.95 else str(snappedf(count, 0.1)).trim_suffix(".0"))
	return number(value)


## 1234 → "1,234"
static func number(value: float) -> String:
	var whole := str(int(round(absf(value))))
	var out := ""
	while whole.length() > 3:
		out = "," + whole.right(3) + out
		whole = whole.left(whole.length() - 3)
	return ("-" if value < 0.0 and int(round(value)) != 0 else "") + whole + out


## 2.0 → "2", 2.37 → "2.4", 0.043 → "0.04", 37.2 → "37"
static func amount(value: float) -> String:
	if absf(value) >= 10.0:
		return number(value)
	var step := 0.1 if absf(value) >= 1.0 else 0.01
	var near := snappedf(value, step)
	if is_equal_approx(near, roundf(near)):
		return str(int(roundf(near)))
	return "%.1f" % near if step == 0.1 or is_equal_approx(near, snappedf(near, 0.1)) else "%.2f" % near
