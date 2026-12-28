extends RefCounted
## 멀리 가기 시합의 규칙. 두 집배원이 지구에서 떠나 놀이를 할 때마다 진짜 거리 순서로 놓인 천체를 하나씩 지나간다.
## 화면 없이 자리와 봉투만 셈한다. 운은 밖에서 받은 씨앗으로만 뽑으므로 두 컴퓨터에서 똑같이 굴러간다.

const Say := preload("res://src/core/say.gd")

const EARTH := "sol.earth"
const GAMES := ["starroad", "rps", "tops", "ddakji", "tug", "balloon", "yut"]
## 시합에는 나오지 않고 하나만 골라서 하는 놀이까지 모두
const SINGLES := ["starroad", "rps", "tops", "ddakji", "tug", "balloon", "yut", "moonjump", "lavafloor", "jegi", "tuho", "neol"]
## 놀이를 고르는 자리에서 종류마다 한 줄씩 늘어놓는 차례
const KINDS := [
	["달리고 뛰기", ["starroad", "moonjump", "lavafloor", "neol"]],
	["솜씨 뽐내기", ["tops", "ddakji", "jegi", "tuho"]],
	["조마조마 겨루기", ["rps", "tug", "balloon", "yut"]],
]
## 놀이가 태어난 곳. 별길 달리기는 붕붕 뛰어지는 달에서 한다
const HOMES := {"starroad": "sol.earth.moon", "rps": "sol.earth", "tops": "sol.jupiter", "ddakji": "sol.pluto", "tug": "sirius.isle", "balloon": "betelgeuse.isle", "yut": "polaris.isle",
		"moonjump": "sol.earth.moon", "lavafloor": "sol.jupiter.io", "jegi": "sol.earth", "tuho": "sol.earth", "neol": "sol.earth.moon", "pairmail": "sol.earth"}
const PLACES := ["sol.earth.moon", "sol.mercury", "sol.venus", "sol.mars", "sol", "sol.ceres", "sol.jupiter", "sol.saturn", "sol.uranus", "sol.neptune",
		"sol.pluto", "sol.haumea", "sol.makemake", "sol.eris", "proxima", "sirius", "tauceti", "altair", "vega", "trappist1", "kepler16", "pleiades",
		"polaris", "betelgeuse", "gaiabh1", "psr1257", "cygx1", "sgra", "andromeda", "m87"]
const WIN := 3                 ## 이긴 쪽이 가는 칸
const LOSE := 1                ## 진 쪽이 가는 칸
const TIE := 2                 ## 비겼을 때 둘이 가는 칸
const CARDS := 3               ## 판마다 놓이는 봉투 수
## 봉투에 든 일. go 고른 사람이 가는 칸, other 친구가 가는 칸, join 뒤처졌으면 친구 쪽으로 많게는 이만큼
const EVENTS: Array = [
	{"id": "swingby", "name": "스윙바이", "words": "큰 행성 곁을 스치며 빨라졌어요. 보이저호도 이렇게 멀리 갔어요.", "go": 2},
	{"id": "sail", "name": "햇빛 돛", "words": "햇빛은 아주 살짝 밀어요. 2010년에 이카로스호가 정말로 햇빛을 받아 날았어요.", "go": 1},
	{"id": "wormhole", "name": "웜홀", "words": "두 곳을 잇는 지름길이에요. 이론에는 있지만 아직 아무도 본 적이 없어요.", "go": 3},
	{"id": "signal", "name": "친구의 신호", "words": "친구가 보낸 신호를 따라 날았어요. 친구보다 뒤에 있으면 세 칸까지 따라붙어요.", "go": 1, "join": 3},
	{"id": "slowtime", "name": "느린 시간", "words": "블랙홀 곁에서는 시간이 느리게 가요. 잠깐 구경한 사이에 친구가 한 칸 나아갔어요.", "go": 0, "other": 1},
	{"id": "gift", "name": "연료 선물", "words": "지나가던 이웃이 연료를 나눠 주었어요.", "go": 2},
	{"id": "meteor", "name": "별똥별", "words": "둘이 함께 소원을 빌었어요. 둘 다 한 칸씩 가요.", "go": 1, "other": 1},
	{"id": "dust", "name": "먼지구름", "words": "먼지구름 속 아기별을 구경하느라 제자리에 머물렀어요. 별은 이런 구름에서 태어나요.", "go": 0},
]

var spots: Array = []          ## [{id, name, ly}] 지구가 0번. 가까운 곳부터
var at: Array = [0, 0]         ## 두 자리의 지금 칸
var wins: Array = [0, 0]
var rounds := 5
var played := 0
var order: Array = []          ## 이번 시합에서 할 놀이들
var cards: Array = []          ## 지금 놓인 봉투(EVENTS 번호)
var opened: Array = []         ## 그 가운데 이미 연 자리
var _deal := RandomNumberGenerator.new()


## places: [{id, name, ly}] 지구를 뺀 곳들(차례는 상관없다)
func setup(places: Array, count: int, seed: int) -> RefCounted:
	_deal.seed = seed
	rounds = count
	spots = places.duplicate()
	spots.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["ly"] < b["ly"])
	spots.push_front({"id": EARTH, "name": "", "ly": 0.0})
	while order.size() < rounds:
		var bag: Array = GAMES.duplicate()
		while not bag.is_empty() and order.size() < rounds:
			var pick: String = bag.pop_at(_deal.randi() % bag.size())
			if order.is_empty() or order[-1] != pick:
				order.append(pick)
	return self


## 오늘의 진짜 거리로 자리를 매긴다.
static func places_of(session: RefCounted) -> Array:
	var out: Array = []
	for id: String in PLACES:
		out.append({"id": id, "name": session.catalog.short_name(id), "ly": session.ephemeris.distance_ly(EARTH, id, session.current_jd())})
	return out


func next_game() -> String:
	return order[played] if played < order.size() else ""


func last() -> int:
	return spots.size() - 1


## 한 판이 끝났다. winner: 0, 1, 비겼으면 -1. 두 자리가 갈 칸을 돌려주고 새 봉투를 놓는다.
func settle(winner: int) -> Array:
	var steps: Array = [TIE, TIE] if winner < 0 else ([WIN, LOSE] if winner == 0 else [LOSE, WIN])
	if winner >= 0:
		wins[winner] += 1
	played += 1
	cards = []
	opened = []
	var bag: Array = range(EVENTS.size())
	for _card: int in range(CARDS):
		cards.append(bag.pop_at(_deal.randi() % bag.size()))
	return [move(0, steps[0]), move(1, steps[1])]


## 나아간다. 실제로 간 칸 수를 돌려준다.
func move(who: int, steps: int) -> int:
	var before: int = at[who]
	at[who] = clampi(before + steps, 0, last())
	return at[who] - before


## 봉투는 뒤에 있는 사람이 먼저 고른다. 같은 칸이면 판을 덜 이긴 사람, 그것도 같으면 번갈아.
func first_picker() -> int:
	if at[0] != at[1]:
		return 0 if at[0] < at[1] else 1
	if wins[0] != wins[1]:
		return 0 if wins[0] < wins[1] else 1
	return played % 2


## 봉투를 연다. [고른 사람이 간 칸, 친구가 간 칸]
func open(who: int, card: int) -> Array:
	opened.append(card)
	var event: Dictionary = EVENTS[cards[card]]
	var go := int(event["go"])
	go = maxi(go, mini(int(event.get("join", 0)), at[1 - who] - at[who]))
	return [move(who, go), move(1 - who, int(event.get("other", 0)))]


## 정한 판을 다 했거나 누가 끝에 닿았다.
func over() -> bool:
	return played >= rounds or maxi(at[0], at[1]) >= last()


## 더 멀리 간 자리. 같으면 -1
func leader() -> int:
	return -1 if at[0] == at[1] else (0 if at[0] > at[1] else 1)
