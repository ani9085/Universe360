extends RefCounted
## 행성 깃발 대결의 규칙. 함께 같은 행성에 내려, 이웃과 먼저 친해진(친밀도를 GOAL 만큼 모은) 집배원이 깃발을 꽂는다.
## 모두 저마다의 새 여행으로 하므로 한 사람이 찾은 물건도 다른 사람에게는 그대로 남아 있다. 하던 여행의 저장은 건드리지 않는다.
## 화면도 연결도 모른다. 누가 몇 점인지 들으면 누가 깃발을 꽂는지 정한다.
##
## 한 행성에는 깃발이 하나 걸린다. 돌림판을 쓰기로 했으면(wheel) 도착할 때마다 돌림판이 깃발 수를 정하고, 뒤진 사람이 도전장을 보낼 수 있다.
## 도전장은 보낸 사람 깃발의 두 배까지 적는다. 받아들인 사람과 보낸 사람 가운데 이긴 쪽이 적힌 만큼 더 꽂고, 진 쪽은 아무것도 잃지 않는다.
## 아무도 받지 않으면 보낸 사람이 용기의 몫으로 깃발 하나를 받는다. 마지막 행성에는 언제나 맨 뒤도 따라잡을 만큼 걸린다.

const Schema := preload("res://src/contracts/schema.gd")

const GOAL := 60                 ## 깃발을 꽂는 친밀도
const LONG := 420.0              ## 함께 할 때 한 행성에서 쓰는 시간(초). 다 되면 더 친해진 쪽이 꽂는다
const TURN := 150.0              ## 한 컴퓨터에서 번갈아 할 때 한 사람이 쓰는 시간(초)
const STAY_HOME: Array = ["sol.earth", "andromeda.library"]      ## 지구는 이웃이 집배원들이라, 도서관은 이웃이 적어 뺀다
const PLAIN := "dalgrak"
const WHEEL: Array = [1, 2, 1, 3, 2, 1, 3, 2]                    ## 돌림판 여덟 칸의 깃발 수. 나올 가능성은 모두 같다
const LEAST_DARE := 2            ## 깃발이 없어도 이만큼은 적을 수 있다
const BRAVE := 1                 ## 아무도 받지 않은 도전장의 몫
const FEW := 4                   ## 이웃이 이보다 적은 곳에는 가지 않는다

var places: Array = []           ## 갈 행성들. 가까운 곳부터
var at := 0                      ## 지금 몇 번째 행성인가
var seats: Array = []
var points: Dictionary = {}      ## 자리 → 이 행성에서 모은 친밀도
var spent: Dictionary = {}       ## 자리 → 걸린 시간(번갈아 할 때)
var flags: Dictionary = {}       ## 자리 → 깃발을 꽂은 행성들
var score: Dictionary = {}       ## 자리 → 깃발 수
var told: Array = []              ## 지나온 행성마다 {place, who, got}
var wheel := false
var worth := 1                   ## 이 행성에 걸린 깃발
var extra := 0                   ## 도전장에 적힌 깃발. 0이면 아직 보내지 않았다
var asker := -1                  ## 이 행성에서 도전장을 보낼 수 있는 자리
var passed := false              ## 도전장 없이 하기로 했다
var answers: Dictionary = {}     ## 자리 → 도전장을 받았는가
var _seed := 0


func setup(who: Array, route: Array, with_wheel: bool = false, seed: int = 0) -> RefCounted:
	seats = who.duplicate()
	places = route.duplicate()
	wheel = with_wheel
	_seed = seed
	for seat: int in seats:
		flags[seat] = []
		score[seat] = 0
	fresh()
	return self


func fresh() -> void:
	points = {}
	spent = {}
	extra = 0
	passed = false
	answers = {}
	worth = _worth()
	asker = _behind() if wheel else -1
	for seat: int in seats:
		points[seat] = 0
		spent[seat] = 0.0


## 씨앗으로 갈 곳을 뽑아 가까운 곳부터 늘어놓는다. 모든 컴퓨터에서 같다.
static func route(session: RefCounted, count: int, seed: int) -> Array:
	var bag: Array = []
	for id: String in session.worlds.world_ids():
		if id not in STAY_HOME and session.worlds.neighbours(id).size() >= FEW:
			bag.append(id)
	bag.sort()
	var draw := RandomNumberGenerator.new()
	draw.seed = seed
	var out: Array = []
	while out.size() < count and not bag.is_empty():
		out.append(bag.pop_at(draw.randi() % bag.size()))
	out.sort_custom(func(a: String, b: String) -> bool: return far(session, a) < far(session, b))
	return out


## 지구에서의 거리(광년). 태양계 안은 떠나는 날에 따라 달라지므로 늘 같은 날로 잰다.
static func far(session: RefCounted, id: String) -> float:
	return session.ephemeris.distance_ly(Schema.EARTH, id, session.balance.epoch_jd())


func place() -> String:
	return places[at] if at < places.size() else ""


# ── 돌림판과 도전장 ──

## 돌림판이 멈출 칸. 씨앗으로 정해지므로 모든 컴퓨터에서 같다.
func slot() -> int:
	var draw := RandomNumberGenerator.new()
	draw.seed = _seed * 31 + at * 7919 + 5
	return draw.randi() % WHEEL.size()


func last() -> bool:
	return at == places.size() - 1


func _worth() -> int:
	if not wheel:
		return 1
	return maxi(WHEEL[slot()], gap() if last() else 0)


## 맨 앞과 맨 뒤의 차이
func gap() -> int:
	return (score.values().max() - score.values().min()) if not score.is_empty() else 0


## 깃발이 가장 적은 자리. 여럿이면 행성마다 돌아가며.
func _behind() -> int:
	var least: int = score.values().min()
	var tail: Array = seats.filter(func(seat: int) -> bool: return score[seat] == least)
	return tail[at % tail.size()]


## 도전장에 가장 많이 적을 수 있는 깃발
func most() -> int:
	return maxi(LEAST_DARE, 2 * int(score.get(asker, 0)))


## 도전장을 보낸다. count 는 1에서 most() 까지
func dare(seat: int, count: int) -> bool:
	if settled() or extra > 0 or seat != asker or count < 1 or count > most():
		return false
	extra = count
	return true


func skip_dare(seat: int) -> bool:
	if settled() or extra > 0 or seat != asker:
		return false
	passed = true
	return true


func answer(seat: int, yes: bool) -> bool:
	if extra <= 0 or seat == asker or seat not in seats or answers.has(seat):
		return false
	answers[seat] = yes
	if settled() and not taken():
		score[asker] += BRAVE
	return true


func waiting() -> Array:
	return seats.filter(func(seat: int) -> bool: return seat != asker and not answers.has(seat)) if extra > 0 else []


## 도전장을 보낼지, 받을지가 모두 정해졌는가
func settled() -> bool:
	return not wheel or passed or (extra > 0 and waiting().is_empty())


## 누군가 도전장을 받았는가
func taken() -> bool:
	return answers.values().has(true)


## 그 자리가 이 행성에서 이기면 받을 깃발
func gain(seat: int) -> int:
	var bound: bool = taken() and (seat == asker or answers.get(seat, false))
	return worth + (extra if bound else 0)


# ── 점수와 깃발 ──

func tell(seat: int, count: int) -> void:
	if points.has(seat):
		points[seat] = maxi(points[seat], count)


## 목표를 채운 자리. 없으면 -1
func first_home() -> int:
	for seat: int in seats:
		if points[seat] >= GOAL:
			return seat
	return -1


## 시간이 다 되었을 때 깃발을 꽂는 자리들. 가장 친해진 쪽, 둘 다 목표를 채웠으면 먼저 채운 쪽. 끝까지 같으면 모두 꽂는다.
func best() -> Array:
	var top: Array = [-1, 0.0]
	var out: Array = []
	for seat: int in seats:
		var mark: Array = [mini(points[seat], GOAL), -snappedf(spent[seat], 0.1) if points[seat] >= GOAL else 0.0]
		if out.is_empty() or mark[0] > top[0] or (mark[0] == top[0] and mark[1] > top[1]):
			top = mark
			out = [seat]
		elif mark == top:
			out.append(seat)
	return out if int(top[0]) > 0 else []


func plant(who: Array) -> void:
	told.append({"place": place(), "who": who.duplicate(), "got": gain(who[0]) if not who.is_empty() else 0})
	for seat: int in who:
		if flags.has(seat):
			flags[seat].append(place())
			score[seat] += gain(seat)


func go_on() -> void:
	at += 1
	fresh()


func over() -> bool:
	return at >= places.size()


## 깃발을 가장 많이 꽂은 자리들
func winners() -> Array:
	var top_score := 0
	for seat: int in seats:
		top_score = maxi(top_score, score[seat])
	return seats.filter(func(seat: int) -> bool: return score[seat] == top_score and top_score > 0)


## 누가 떠났다. 남은 사람끼리 이어 간다.
func drop(seat: int) -> void:
	seats.erase(seat)
	points.erase(seat)
	spent.erase(seat)
	flags.erase(seat)
	score.erase(seat)
	answers.erase(seat)
	if seat == asker and not seats.is_empty():
		extra = 0
		passed = true
		answers = {}


## 새 여행을 그 행성에 내려놓는다. 모두 같은 씨앗, 같은 이웃, 같은 숨은 물건으로 시작한다.
## 집배원마다 다른 재주가 유리하지 않도록 여행은 누구나 달그락의 것으로 하고(연료를 아끼는 재주라 대결에는 쓸 데가 없다), 걷는 모습만 저마다의 집배원으로 바꾼다.
static func land(session: RefCounted, id: String, seed: int) -> void:
	var router: RefCounted = session.router
	router.hold(true)
	session.new_game(seed)
	var state: Dictionary = router.snapshot()
	state["hero"] = PLAIN
	state["ship"]["mode"] = Schema.ORBIT
	state["ship"]["body_id"] = id
	state["first_letter"] = true
	if id not in state["discovered"]:
		state["discovered"].append(id)
	router.restore(state)
	router.dispatch({"type": "LAND", "body_id": id})
	router.hold(false)
