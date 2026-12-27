extends RefCounted
## 이름표. 이름을 글로 적지 않고 정해진 낱말 둘을 골라 만든다: "졸린 별사탕".
## 친구와 순위표에는 낱말의 번호만 나가고, 받는 쪽이 제 화면 말로 읽는다. 그래서 나쁜 말이 오갈 수 없고, 서로 다른 말을 쓰는 친구도 읽는다.
## 낱말은 data/nicknames.json 에 있다. 번호가 곧 뜻이다: 차례를 바꾸거나 빼지 않고, 더할 때는 맨 뒤에 붙인다.
## 꾸미는 말은 "남성/여성/중성" 으로, 이름은 "m 이름" 처럼 성을 앞에 적는다(그런 구별이 없는 말은 그냥 적는다).

const Say := preload("res://src/core/say.gd")
const FILE := "res://data/nicknames.json"
const NONE := -1
const STEP := 100                        ## 한 번호에 두 낱말을 담는다: 꾸미는 말 × 100 + 이름
const THING_FIRST: Array = ["es", "fr", "pt", "it"]          ## 이름이 앞에 오는 말: "Caramelo dormilón"

static var _words: Dictionary = {}


static func words() -> Dictionary:
	if _words.is_empty():
		_words = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return _words[Say.tongue if _words.has(Say.tongue) else "en"]


static func moods() -> int:
	return words()["moods"].size()


static func things() -> int:
	return words()["things"].size()


static func make(mood_: int, thing_: int) -> int:
	return posmod(mood_, moods()) * STEP + posmod(thing_, things())


static func known(badge: int) -> bool:
	return badge >= 0 and badge / STEP < moods() and badge % STEP < things()


static func any() -> int:
	return make(randi() % moods(), randi() % things())


static func thing(index: int) -> String:
	var word: String = words()["things"][index]
	return word.substr(2) if word.length() > 2 and word[1] == " " else word


## 꾸미는 말. 뒤따르는 이름의 성에 맞춘 꼴로 준다.
static func mood(index: int, thing_: int) -> String:
	var forms: PackedStringArray = str(words()["moods"][index]).split("/")
	var kind := "mfn".find(str(words()["things"][thing_]).left(1)) if forms.size() > 1 else 0
	return forms[clampi(kind, 0, forms.size() - 1)]


## 화면에 적는 이름. 모르는 번호면 빈 글자
static func read(badge: int) -> String:
	if not known(badge):
		return ""
	var first := mood(badge / STEP, badge % STEP)
	var second := thing(badge % STEP)
	if Say.tongue in THING_FIRST:
		return _headed(second + " " + first)
	return _headed(first + ("" if Say.tongue in Say.SQUARE else " ") + second)


## 첫 글자만 크게(대문자가 있는 말에서)
static func _headed(name_: String) -> String:
	return name_.left(1).to_upper() + name_.substr(1)
