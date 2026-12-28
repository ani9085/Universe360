extends RefCounted
## 둘이서 완성하는 한 통의 규칙. 봉투가 반으로 나뉘어 한 사람은 단서를 읽어 그림 우표를 붙이고(분류 담당),
## 다른 사람은 그 우표를 보고 받는 이를 찾아간다(배달 담당). 단서 셋 가운데 하나는 번져 있어서, 받는 이를 만나야 알 수 있다.
## 화면 없이 카드와 봉투만 셈한다. 운은 밖에서 받은 씨앗으로만 뽑으므로 두 컴퓨터에서 똑같이 굴러간다.

const LETTERS := 3
const PASTED := 2              ## 받는 이를 만나기 전에 붙일 우표
const FACES := ["teary", "sleep", "love", "surprise", "hum"]
const THINGS := ["umbrella", "lamp", "quilt", "fan", "scope", "sprout"]
const HOMES := ["sol.earth.moon", "sol.mercury", "sol.mars", "sol.jupiter", "sol.jupiter.io", "sol.jupiter.europa", "sol.saturn", "sol.saturn.titan", "sol.neptune", "sol.pluto"]
const SHOWN_HOMES := 5         ## 우표 서랍에 놓이는 고향의 수
const HINT_AFTER := 2          ## 이만큼 어긋나면 글로 적힌 단서에 그림도 함께 보인다

## 통마다 [처음에 아는 것 둘, 번진 것, 그림으로 보이는 단서]. 갈수록 읽고 생각해야 한다
const ROUNDS: Array = [
	{"known": ["face", "thing"], "gap": "home", "drawn": ["face", "thing"]},
	{"known": ["home", "face"], "gap": "thing", "drawn": ["home"]},
	{"known": ["home", "thing"], "gap": "face", "drawn": []},
]

const FACE_NAMES := {"teary": "글썽", "sleep": "쿨쿨", "love": "두근두근", "surprise": "깜짝", "hum": "흥얼흥얼"}
const FACE_WORDS := {
	"teary": "친구가 멀리 이사 가서 눈물이 글썽글썽하대요.",
	"sleep": "밤새 별을 보고 꾸벅꾸벅 존대요.",
	"love": "좋아하는 이가 생겨서 두근두근한대요.",
	"surprise": "깜짝 놀랄 소식을 들었대요.",
	"hum": "기분이 좋아서 흥얼흥얼 노래한대요.",
}
## 봉투를 열면 보이는 한 줄. 받는 이의 마음에 하는 말이다
const NOTES := {
	"teary": "멀리 있어도 나는 늘 네 편이야.",
	"sleep": "오늘은 푹 자. 별은 내일도 떠 있을 거야.",
	"love": "네가 웃으면 나도 웃게 돼.",
	"surprise": "놀랐지? 곧 너를 만나러 갈게!",
	"hum": "네 노래가 여기까지 들리는 것 같아.",
}
const THING_NAMES := {"umbrella": "우산", "lamp": "등불", "quilt": "이불", "fan": "부채", "scope": "망원경", "sprout": "새싹 화분"}
const THING_WORDS := {
	"umbrella": "비를 막아 주는 것이 필요하대요.",
	"lamp": "어두운 밤을 밝혀 주는 것이 필요하대요.",
	"quilt": "덮으면 포근한 것이 필요하대요.",
	"fan": "흔들면 시원해지는 것이 필요하대요.",
	"scope": "먼 별을 가까이 보여 주는 것이 필요하대요.",
	"sprout": "물을 주면 쑥쑥 자라는 것이 필요하대요.",
}
const HOME_WORDS := {
	"sol.earth.moon": "지구 말고 사람이 걸어 본 하나뿐인 곳에서 왔대요.",
	"sol.mercury": "태양에 가장 가까운 행성에서 왔대요.",
	"sol.mars": "녹슨 쇠 때문에 붉게 보이는 행성에서 왔대요.",
	"sol.jupiter": "태양계에서 가장 큰 행성에서 왔대요.",
	"sol.jupiter.io": "태양계에서 화산이 가장 많이 터지는 달에서 왔대요.",
	"sol.jupiter.europa": "얼음 껍질 밑에 바다가 숨은 달에서 왔대요.",
	"sol.saturn": "넓은 얼음 고리를 두른 행성에서 왔대요.",
	"sol.saturn.titan": "물 대신 메탄 비가 내리는 달에서 왔대요.",
	"sol.neptune": "태양에서 가장 먼 행성에서 왔대요.",
	"sol.pluto": "하트 모양 얼음 벌판이 있는 곳에서 왔대요.",
}

var cast: Array = []           ## 마당에 모인 여섯 [{home, index}]
var letters: Array = []        ## [{who, faces: [여섯], things: [여섯], homes: [서랍에 놓일 고향들]}]
var round := 0
var first := 0                 ## 첫 통의 분류 담당 자리
var pasted: Dictionary = {}    ## 붙인 우표 {face|thing|home: 고른 것}
var met := false               ## 받는 이를 만났는가
var halves: Array = [false, false]
var misses := 0                ## 이번 통에서 어긋난 횟수
var slips := 0                 ## 모두 합친 어긋남


func setup(seed_: int, first_: int = 0) -> RefCounted:
	first = first_
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var homes := _shuffled(HOMES, rng)
	# 같은 곳에서 온 이웃이 둘씩 두 짝. 고향만 보아서는 고를 수 없다
	for one: Array in [[0, 0], [0, 1], [1, 0], [1, 1], [2, 0], [3, 0]]:
		cast.append({"home": homes[one[0]], "index": one[1] * 2 + rng.randi() % 2})
	var order := _shuffled(range(6), rng)
	cast = order.map(func(slot: int) -> Dictionary: return cast[slot])
	var lone: Array = [homes[2], homes[3]]
	for number: int in range(LETTERS):
		var home: String = [lone[rng.randi() % 2], homes[0], homes[1]][number]
		var chosen: Array = range(6).filter(func(who: int) -> bool: return cast[who]["home"] == home)
		letters.append(_letter(ROUNDS[number], chosen[rng.randi() % chosen.size()], homes, rng))
	return self


## 받는 이와 하나씩만 같은 이웃을 섞어, 단서 둘을 다 보아야 한 사람으로 좁혀지게 한다.
func _letter(plan: Dictionary, who: int, homes: Array, rng: RandomNumberGenerator) -> Dictionary:
	var faces: Array = []
	var things: Array = []
	for _slot: int in range(6):
		faces.append(FACES[rng.randi() % FACES.size()])
		things.append(THINGS[rng.randi() % THINGS.size()])
	var made := {"who": who, "faces": faces, "things": things}
	var others := _shuffled(range(6).filter(func(slot: int) -> bool: return slot != who), rng)
	for slot: int in others:
		if _same(made, slot, plan["known"]):
			var key: String = "faces" if "face" in plan["known"] else "things"
			made[key][slot] = _other(made[key][who], FACES if key == "faces" else THINGS, rng)
	# 단서 하나는 같고 하나는 다른 이웃이 꼭 있다
	for number: int in range(2):
		var shared: String = plan["known"][number]
		var apart: String = plan["known"][1 - number]
		if shared == "home" or others.any(func(slot: int) -> bool: return _value(made, slot, shared) == _value(made, who, shared)):
			continue
		var pool: Array = others.filter(func(slot: int) -> bool: return _value(made, slot, apart) != _value(made, who, apart))
		var slot: int = pool[rng.randi() % pool.size()]
		made["faces" if shared == "face" else "things"][slot] = _value(made, who, shared)
	var drawer: Array = []
	for one: Dictionary in cast:
		if one["home"] not in drawer:
			drawer.append(one["home"])
	for home: String in homes:
		if drawer.size() < SHOWN_HOMES and home not in drawer:
			drawer.append(home)
	made["homes"] = _shuffled(drawer, rng)
	return made


func _same(made: Dictionary, slot: int, keys: Array) -> bool:
	return keys.all(func(key: String) -> bool: return _value(made, slot, key) == _value(made, made["who"], key))


func _value(made: Dictionary, slot: int, key: String) -> String:
	match key:
		"face": return made["faces"][slot]
		"thing": return made["things"][slot]
	return cast[slot]["home"]


static func _other(not_this: String, from: Array, rng: RandomNumberGenerator) -> String:
	var rest: Array = from.filter(func(one: String) -> bool: return one != not_this)
	return rest[rng.randi() % rest.size()]


static func _shuffled(given: Array, rng: RandomNumberGenerator) -> Array:
	var out := given.duplicate()
	for index: int in range(out.size() - 1, 0, -1):
		var with := rng.randi() % (index + 1)
		var kept: Variant = out[index]
		out[index] = out[with]
		out[with] = kept
	return out


# ───────────────────────── 지금 통 ─────────────────────────

func letter() -> Dictionary:
	return letters[mini(round, LETTERS - 1)]


func plan() -> Dictionary:
	return ROUNDS[mini(round, LETTERS - 1)]


## 분류 담당과 배달 담당의 자리. 통마다 바뀐다.
func sorter() -> int:
	return (round + first) % 2


func carrier() -> int:
	return 1 - sorter()


## 그 이웃의 얼굴·물건·고향
func has(who: int, key: String) -> String:
	return _value(letter(), who, key)


func answer(key: String) -> String:
	return has(letter()["who"], key)


## 서랍에 놓인 우표들
func drawer(key: String) -> Array:
	return {"face": FACES, "thing": THINGS, "home": letter()["homes"]}[key]


## 지금 분류 담당이 고를 줄들
func rows() -> Array:
	return [plan()["gap"]] if met else plan()["known"]


## 단서를 그림으로 보여 주는가
func drawn(key: String, easy: bool) -> bool:
	return easy or key in plan()["drawn"] or misses >= HINT_AFTER


func set_out() -> bool:
	return pasted.size() >= PASTED


func over() -> bool:
	return round >= LETTERS


func sealed() -> bool:
	return halves[0] and halves[1]


## 분류 담당이 우표를 붙인다. 만난 다음에는 번졌던 칸만 받는다. 맞았으면 "", 아니면 어긋난 칸
func paste(key: String, pick: String) -> String:
	if over() or key not in rows() or pick not in drawer(key) or (met and pasted.has(key)):
		return ""
	if met and pick != answer(key):
		_miss()
		return key
	pasted[key] = pick
	return ""


## 배달 담당이 그 이웃에게 봉투를 보인다. stamps 는 그때 봉투에 붙어 있던 우표들.
## 두 컴퓨터에서는 우표를 바꿔 붙이는 것과 봉투를 보이는 것이 엇갈려 닿을 수 있어서, 본 우표를 함께 보내고 그것으로 가린다.
## {"kind": "empty"} 우표가 모자란다, "wrong" 그 이웃이 아니다(key), "other" 우표와는 같지만 받는 이가 아니다(keys), "met" 찾았다
func ask(who: int, stamps: Dictionary) -> Dictionary:
	var known: Array = plan()["known"]
	if met or over() or who < 0 or who >= cast.size():
		return {}
	if not known.all(func(key: String) -> bool: return stamps.get(key) is String):
		return {"kind": "empty"}
	for key: String in known:
		if stamps[key] != has(who, key):
			_miss()
			return {"kind": "wrong", "key": key}
	if who != letter()["who"]:
		_miss()
		return {"kind": "other", "keys": known.filter(func(key: String) -> bool: return stamps[key] != answer(key))}
	met = true
	for key: String in known:
		pasted[key] = stamps[key]
	return {"kind": "met"}


## 도장 반쪽. 둘 다 찍히면 참
func press(who: int) -> bool:
	if not ready_to_seal() or halves[who]:
		return false
	halves[who] = true
	return sealed()


func ready_to_seal() -> bool:
	return met and pasted.has(plan()["gap"]) and not over()


func next() -> void:
	round += 1
	pasted = {}
	met = false
	halves = [false, false]
	misses = 0


func _miss() -> void:
	misses += 1
	slips += 1
