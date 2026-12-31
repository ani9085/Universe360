extends RefCounted
## 숨은 행성, 만든이의 책상. 만든이의 이름은 The Prime Architect 이고 어느 말에서나 그대로 적는다. 블랙홀의 까만 원 너머로 끌려가야만 닿는다. 지도에도, 다니는 행성 스물다섯 곳에도 들어 있지 않다.
## 블랙홀 안쪽은 아무도 본 적이 없으므로, 여기서부터는 지어낸 이야기라고 화면에도 적는다.
##
## 아직 덜 만든 것들의 행성이라 할 일 열 가지가 있다. 하나에 100점, 모두 1,000점. 규칙은 src/bond/maker_desk.gd 에 있다.
##   state["maker"] = {} 또는 {"from": 들어온 블랙홀, "visits", "round": 판의 번호, "marks": {할 일: 별}, "letters": [번호], "heaps": [번호],
##                    "half": 가운데 선물을 받았는가, "wished": 이번 판의 소원을 빌었는가}
## 판이 바뀌면 놀이와 편지와 상자의 자리도 새로 뽑는다. 뽑는 일은 판의 번호로만 하므로 함께 여행하는 컴퓨터마다 똑같다.

const Say := preload("res://src/core/say.gd")

const PLACE := "maker.desk"
const RADIUS := 320.0              ## 다른 행성의 두 배
const WORTH := [0, 40, 70, 100]    ## 별의 수마다 점수
const HALF := 400                  ## 이만큼이면 연료 선물
const HALF_FUEL := 50
const GOAL := 800                  ## 이만큼이면 소원 하나
const ARMFUL := {"metal": 30, "ice": 30, "parts": 30, "silicon": 30}
const ARMFUL_STOCK := 6            ## 내 행성의 재료마다
const STATIONS := 6                ## 기송관 정거장. 0 은 마을, 1~4 는 놀이가 열리는 곳, 5 는 행성의 반대쪽 끝
const LETTERS := 12
const HEAPS := 9
const STARS := 5
const NEED := {"post": [4, 8, 12], "heap": [1, 2, 3]}      ## 별 하나, 둘, 셋에 드는 수. 상자는 셋이면 되고, 나머지 여섯은 열면 든 것이 덤이다
const KEYS := ["game0", "game1", "game2", "game3", "run", "seek", "post", "heap", "paint", "quiz"]
const WISHES := ["place", "fuel", "armful"]
const POOL := ["rps", "tops", "ddakji", "tug", "balloon", "yut", "lavafloor", "jegi", "tuho", "neol"]

const GOODS := [["metal", 10], ["ice", 10], ["silicon", 8], ["parts", 8], ["metal", 12], ["silicon", 10], ["ice", 12], ["parts", 10], ["metal", 10]]
const STUFF := ["clay", "quartz", "iron", "sand", "obsidian", "olivine", "ice", "quartz", "iron"]

## [물음, 답 셋(첫째가 맞는 답), 풀이]
const QUIZ := [
	["블랙홀 안으로 들어간 빛은 어떻게 될까요?", ["다시 나오지 못해요", "거울처럼 되돌아와요", "소리로 바뀌어요"], "안쪽에서는 빛보다 빨라야 빠져나올 수 있는데, 빛보다 빠른 것은 없어요."],
	["태양이 같은 무게의 블랙홀로 바뀐다면 지구는?", ["그대로 그 길을 돌아요", "곧장 빨려 들어가요", "멀리 튕겨 나가요"], "당기는 힘은 무게와 거리로 정해져요. 다만 햇빛이 없어서 아주 추워지겠지요."],
	["블랙홀 가까이에서 시계는 어떻게 될까요?", ["멀리 있는 시계보다 느리게 가요", "거꾸로 가요", "더 빨리 가요"], "무거운 것 곁일수록 시간이 느려요. 지구에서도 땅 위의 시계가 길 찾기 위성의 시계보다 조금 느려요."],
	["사람이 처음으로 사진을 찍은 블랙홀은?", ["M87 은하 한가운데의 블랙홀", "가이아 BH1", "백조자리 X-1"], "전파 망원경 여덟 곳을 이어서 찍었고, 2019년 4월에 사진을 처음 보여 줬어요."],
	["블랙홀은 빛을 내지 않는데 어떻게 찾을까요?", ["곁의 별이 흔들리는 걸 보고", "까만 점의 수를 세어서", "소리를 들어서"], "가이아 BH1은 곁의 별이 흔들리는 걸 보고 찾았어요."],
	["우리 은하 한가운데 블랙홀은 얼마나 무거울까요?", ["태양 430만 개만큼", "태양 하나만큼", "지구 열 개만큼"], "이름은 궁수자리 A*예요. 별들이 그 둘레를 도는 빠르기로 무게를 셈했어요."],
	["블랙홀에 발부터 떨어지면 몸이 길게 늘어나요. 왜일까요?", ["발 쪽을 머리 쪽보다 세게 당겨서", "안쪽이 뜨거워서", "안쪽이 미끄러워서"], "가까울수록 세게 당기기 때문이에요. 과학자들은 이걸 스파게티처럼 된다고 불러요."],
	["하얀 구멍은 정말로 있을까요?", ["셈으로만 있고 본 적은 없어요", "우리 은하에 열 개 있어요", "달 뒤쪽에 하나 있어요"], "들어갈 수는 없고 나오기만 하는 곳이에요. 아인슈타인의 식에는 나오지만 아무도 본 적은 없어요."],
	["처음으로 블랙홀이라고 인정받은 천체는?", ["백조자리 X-1", "북극성", "안드로메다은하"], "푸른 별에서 빨려 드는 가스가 엑스선을 내서 눈에 띄었어요."],
	["블랙홀 안쪽은 어떻게 생겼을까요?", ["아직 아무도 몰라요", "별이 가득해요", "텅 빈 방이에요"], "안에서는 빛도 소식도 나오지 못해요. 그래서 이 행성은 지어낸 이야기랍니다."],
]

## 물감 넷. 넘으면 다음 물감이 되는 온도(K)
const PAINTS := ["red", "orange", "yellow", "blue"]
const HOTTER := [3900.0, 5200.0, 7000.0]
## 색을 칠할 별. 온도는 카탈로그의 값이다
const DRAWN := ["proxima", "betelgeuse", "trappist1", "kepler16.star-b", "kepler16", "tauceti", "sol", "polaris", "gaiabh1.star", "altair", "vega", "sirius", "pleiades", "sirius.b"]
const SUN_K := 5772.0


## 카탈로그의 꼴
static func body() -> Dictionary:
	var name_ := Say.t("The Prime Architect의 행성")
	return {
		"id": PLACE, "parent_id": null, "name": name_, "name_ko": name_, "name_en": name_, "kind": "imagined", "subtype": "imagined",
		"radius_km": null, "orbit_radius_km": null, "distance_ly": null, "landable": true, "mass_kg": null, "surface_gravity_ms2": 6.0,
		"notes": [Say.t("블랙홀 안쪽은 아직 아무도 몰라요. 이 행성은 게임을 만들며 지어낸 곳이에요.")],
		"provenance": {"landable": "game_rule", "surface_gravity_ms2": "game_rule"},
	}


static func blank(from: String) -> Dictionary:
	return {"from": from, "visits": 1, "round": 1, "marks": {}, "letters": [], "heaps": [], "half": false, "wished": false}


static func found(state: Dictionary) -> bool:
	return not state.get("maker", {}).is_empty()


## 지금 그 행성에 내려 있는가
static func here(state: Dictionary) -> bool:
	return found(state) and state["ship"]["body_id"] == PLACE and state["ship"]["mode"] == "SURFACE"


## 기송관 정거장의 이름
static func stop_name(index: int) -> String:
	return [Say.t("마을 정거장"), Say.t("연필 숲 정거장"), Say.t("물감 들 정거장"), Say.t("가위 언덕 정거장"), Say.t("빈칸 마당 정거장"), Say.t("책상 끝 정거장")][index]


# ── 할 일과 점수 ──

static func stars(maker: Dictionary, key: String) -> int:
	if NEED.has(key):
		var many: int = maker["letters" if key == "post" else "heaps"].size()
		return NEED[key].filter(func(need: int) -> bool: return many >= need).size()
	return int(maker["marks"].get(key, 0))


static func score(maker: Dictionary) -> int:
	var sum := 0
	for key: String in KEYS:
		sum += int(WORTH[stars(maker, key)])
	return sum


## 할 일의 이름. 정거장의 놀이는 놀이의 이름을 쓰므로 빈 글
static func name_of(key: String) -> String:
	match key:
		"run": return Say.t("마르기 전에!")
		"seek": return Say.t("별 떼어 붙이기")
		"post": return Say.t("삼켜진 편지 줍기")
		"heap": return Say.t("재료 상자 열기")
		"paint": return Say.t("별에 색칠하기")
		"quiz": return Say.t("블랙홀 다섯 고개")
	return ""


## 할 일을 한 줄로
static func about(key: String) -> String:
	match key:
		"run": return Say.t("정거장 넷 가운데 세 곳에 덜 마른 그림을 놓고 돌아와요. 빠를수록 별이 많아요.")
		"seek": return Say.t("책상에서 떨어진 별 다섯 개를 온도계를 보며 찾아요.")
		"post": return Say.t("블랙홀이 삼킨 편지가 행성 곳곳에 떨어져 있어요.")
		"heap": return Say.t("상자 셋을 열면 별 셋이에요. 더 열면 든 것이 덤이에요.")
		"paint": return Say.t("온도를 보고 별 다섯 개에 알맞은 색을 칠해요.")
		"quiz": return Say.t("다섯 문제 가운데 셋, 넷, 다섯을 맞히면 별이 하나씩 늘어요.")
	return Say.t("%d번 정거장에서 초벌이와 겨뤄요.") % (int(key.substr(4)) + 1)


# ── 판마다 뽑는 것 ──

static func _dice(round_: int, salt: int) -> RandomNumberGenerator:
	var dice := RandomNumberGenerator.new()
	dice.seed = round_ * 7919 + salt * 104729
	return dice


static func _draw(count: int, many: int, round_: int, salt: int) -> Array:
	var dice := _dice(round_, salt)
	var left: Array = range(many)
	var out: Array = []
	for _index: int in range(count):
		out.append(left.pop_at(dice.randi() % left.size()))
	return out


## 1~4번 정거장의 놀이
static func games(round_: int) -> Array:
	return _draw(4, POOL.size(), round_, 1).map(func(index: int) -> String: return POOL[index])


## 이번 판의 물음 다섯. [{"ask", "answers": [글…], "right": 맞는 자리, "why"}]
static func quiz(round_: int) -> Array:
	return _draw(5, QUIZ.size(), round_, 2).map(func(index: int) -> Dictionary:
		var order := _draw(3, 3, round_ * 31 + index, 3)
		return {"ask": Say.t(QUIZ[index][0]), "answers": order.map(func(at: int) -> String: return Say.t(QUIZ[index][1][at])), "right": order.find(0), "why": Say.t(QUIZ[index][2])})


static func paint_name(paint: String) -> String:
	return {"red": Say.t("빨간 물감"), "orange": Say.t("주황 물감"), "yellow": Say.t("노란 물감"), "blue": Say.t("파란 물감")}[paint]


## 맞힌 수로 받는 별. 셋부터 하나
static func right_stars(right: int) -> int:
	return clampi(right - 2, 0, 3)


static func paint_for(kelvin: float) -> String:
	return PAINTS[HOTTER.filter(func(edge: float) -> bool: return kelvin >= edge).size()]


## 별의 온도(K). 태양의 온도만 카탈로그에 없어서 여기에 적는다
static func kelvins(catalog: RefCounted) -> Dictionary:
	var out := {}
	for id: String in DRAWN:
		out[id] = SUN_K if id == "sol" else float(catalog.get_body(id)["temperature_k"])
	return out


## 이번 판에 색칠할 별 다섯. 물감 넷이 한 번씩은 쓰인다
static func drawn(round_: int, kelvins: Dictionary) -> Array:
	var dice := _dice(round_, 4)
	var out: Array = []
	for paint: String in PAINTS:
		var fits: Array = DRAWN.filter(func(id: String) -> bool: return paint_for(float(kelvins[id])) == paint)
		out.append(fits[dice.randi() % fits.size()])
	var rest: Array = DRAWN.filter(func(id: String) -> bool: return id not in out)
	out.append(rest[dice.randi() % rest.size()])
	for index: int in range(out.size() - 1, 0, -1):
		var other := dice.randi() % (index + 1)
		var kept: String = out[index]
		out[index] = out[other]
		out[other] = kept
	return out


## 상자에 든 것 {"cargo": [자원, 수], "stock": 내 행성의 재료}
static func heap(round_: int, index: int) -> Dictionary:
	return {"cargo": GOODS[(index + round_ * 2) % GOODS.size()], "stock": STUFF[(index + round_ * 4) % STUFF.size()]}


## 삼켜진 편지에 적힌 말
static func letter(index: int) -> String:
	return [
		Say.t("받는 이가 '어딘가'라고만 적혀 있어요. 여기도 어딘가이기는 하지요."),
		Say.t("새총으로 너무 세게 쏘았어요. 미안해, 편지야."),
		Say.t("이 편지를 줍는 분께. 안쪽은 어떤가요? 추우면 목도리를 보낼게요."),
		Say.t("종이 가장자리가 국수처럼 길게 늘어나 있어요. 글씨는 말짱해요."),
		Say.t("보낸 지 1년 된 편지인데 잉크가 아직 덜 말랐어요. 이쪽 시계가 느렸나 봐요."),
		Say.t("답장은 안 주셔도 돼요. 나올 수 있으면 놀러 오세요."),
		Say.t("우표가 두 장 붙어 있어요. 돌아오는 값까지 낸 모양이에요."),
		Say.t("달방아가 보낸 떡 만드는 법이에요. 마지막 줄이 지워졌어요."),
		Say.t("봉투 안에 모래 한 줌과 '우리 바다예요'라는 쪽지가 들었어요."),
		Say.t("별 그림이에요. 뾰족한 데가 여섯 개라고 두 번 고쳤어요."),
		Say.t("'잃어버린 편지는 어디로 가나요?'라고 물어보는 편지예요. 여기로 와요."),
		Say.t("The Prime Architect에게. 다음에는 고래도 만들어 주세요."),
	][index]
