extends RefCounted
## 춤의 이름과, 그 춤이 왜 그렇게 생겼는지 한 줄. 몸짓은 scenes/characters/dance_moves.gd 에 있다.
## 세계마다 춤이 하나씩 있고(진짜 외계행성은 사는 종족마다), 집배원 여섯은 저마다 제 춤을 안다.
## 차례가 곧 번호다. 다른 컴퓨터의 친구에게는 번호만 보내므로 중간에 끼워 넣지 말고 끝에 더한다.
## 적은 사실을 확인한 곳은 docs/data-sources.md 에 있다.

const Schema := preload("res://src/contracts/schema.gd")
const ExoWorlds := preload("res://src/content/exo_worlds.gd")
const Say := preload("res://src/core/say.gd")

const LYING := "sol.uranus"    ## 누워서 구르는 춤. 이 춤은 자리를 넓게 쓴다

## [이름표, 춤 이름, 까닭, 장단]. 장단은 반 박마다 한 글자: d 북, r 북 테, t 똑, k 딱, p 뽁, h 폴짝, s 조약돌, . 쉼
const LIST: Array = [
	["haru", "우표 붙이기 춤", "편지마다 우표를 꾹꾹 눌러 붙이다 보니 손이 먼저 춤을 춰요.", "d.r.d.rr"],
	["bori", "꼬리 잡기 춤", "아무리 빨리 돌아도 꼬리는 늘 한 걸음 앞에 있어요.", "d.rrd.rr"],
	["nabi", "사뿐사뿐 춤", "고양이는 발끝으로 걸어요. 그래서 춤을 춰도 조용해요.", "t...t.k."],
	["dalgrak", "삐걱삐걱 춤", "관절마다 기름 한 방울씩. 그다음에 한 군데씩 움직여요.", "t.k.t.kk"],
	["kkomul", "꼬물꼬물 춤", "물곰은 발이 여덟 개예요. 그래서 박자도 여덟까지 세요.", "p.p.p.pp"],
	["sol.earth", "둥근 하루 춤", "지구가 한 바퀴 도는 데는 24시간에서 4분쯤 모자라요. 그래서 별은 날마다 4분씩 일찍 떠요.", "d.r.d.r."],
	["sol.earth.moon", "둥실 방아춤", "달에서는 몸무게가 지구의 6분의 1이에요. 뛰어오르면 천천히 내려와요.", "d...r..."],
	["sol.mars", "한 박 더 춤", "화성의 하루는 지구보다 40분쯤 길어요. 그래서 한 박을 더 춰요.", "d.r.d.r.rr"],
	["sol.venus", "거꾸로 돌기 춤", "금성은 거의 모든 행성과 반대쪽으로 돌아요. 그래서 해가 서쪽에서 떠요.", "r.d.r.dd"],
	["sol.mercury", "긴 하루 춤", "수성에서는 해가 뜨고 다시 뜰 때까지 지구 날로 176일이 걸려요.", "d.......r......."],
	["sol.jupiter", "열 시간 팽이춤", "목성은 가장 큰 행성인데도 열 시간이 안 걸려 한 바퀴를 돌아요.", "drrrdrrr"],
	["sol.saturn", "고리 훌라춤", "토성의 고리는 얼음과 바위 조각이 저마다 토성을 돌며 만든 거예요.", "d.t.r.t."],
	["sol.uranus", "데굴 누운 춤", "천왕성은 옆으로 누운 채로 돌아요. 축이 98도나 기울었어요.", "d..kd..k"],
	["sol.neptune", "바람타기 춤", "해왕성의 바람은 태양계에서 가장 빨라요. 소리보다도 빨리 불어요.", "d.sss.ss"],
	["sol.jupiter.io", "밀물 기지개춤", "이오는 목성이 당겨서 땅이 100미터까지 부풀었다가 가라앉아요.", "d...d.r."],
	["sol.jupiter.europa", "얼음 밑 물결춤", "유로파의 얼음 밑에는 바다가 있을 거라고 해요.", "p..p..p."],
	["sol.saturn.titan", "날갯짓춤", "타이탄은 공기가 진하고 몸이 가벼워요. 팔에 날개를 달면 사람도 날 수 있을 거라고 해요.", "h...h.r."],
	["sol.pluto", "마주 보기 춤", "명왕성과 달 카론은 서로 같은 얼굴만 보여 주며 돌아요.", "d.k.d.k."],
	["proxima.b", "해바라기 춤", "프록시마 b는 늘 한쪽만 별을 보고 있을 거라고 해요.", "r.t.r.t."],
	["trappist1.e", "일곱 박자 춤", "일곱 행성이 박자를 맞춰 돌아요. e가 세 바퀴 도는 동안 f는 두 바퀴를 돌아요.", "d.r.d.r.d.r.pp"],
	["kepler16.moon", "두 그림자 춤", "해가 둘이면 그림자도 둘이에요. 케플러-16의 두 별은 41일마다 서로를 한 바퀴 돌아요.", "d.d.r.r."],
	["psr1257.c", "똑딱 춤", "이곳의 별은 1초에 161바퀴를 돌며 전파를 깜빡여요. 시계처럼 고르게요.", "t.k.t.k."],
	["andromeda.library", "한 박 늦은 인사 춤", "안드로메다에서 지금 보이는 빛은 250만 년 전에 떠났어요. 인사도 그만큼 늦게 닿아요.", "d..rd..r"],
	["sirius.isle", "둘이서 도는 춤", "시리우스는 별 둘이 서로를 돌아요. 한 바퀴에 50년이 걸려요.", "d.rrd.r."],
	["tauceti.isle", "귀 기울이는 춤", "1960년에 전파망원경이 고래자리 타우에 귀를 기울였어요. 다른 별의 신호를 찾은 첫 시도예요.", "t.....k."],
	["altair.isle", "핑글 납작 춤", "견우성은 하루에 세 바퀴쯤 돌아서 허리가 옆으로 퍼진 별이에요.", "drr.drr."],
	["vega.isle", "비틀비틀 팽이춤", "지구의 축은 팽이처럼 천천히 비틀거려요. 1만 2천 년쯤 뒤에는 직녀성이 북쪽을 알려 줘요.", "d.t.t.d."],
	["pleiades.isle", "올망졸망 춤", "이 별들은 한 구름에서 함께 태어났어요. 그래서 춤도 함께 춰요.", "p.p.d.pp"],
	["polaris.isle", "제자리 춤", "북극성은 밤새 거의 제자리에 있어요. 다른 별들이 그 둘레를 돌아요.", "d.t.t.t."],
	["betelgeuse.isle", "부풀부풀 춤", "베텔게우스는 400일쯤마다 부풀었다가 줄었다가 해요.", "d...p..."],
	["ember", "불똥 튀는 춤", "별에 바짝 붙어 도는 행성은 돌이 녹아 바다를 이룰 만큼 뜨거울 거라고 해요.", "d.s.d.ss"],
	["gecko", "한 발 들기 춤", "지구의 나미브 사막 도마뱀도 모래가 뜨거우면 발을 번갈아 들어요.", "t.k.t.k."],
	["pebble", "데구루루 춤", "달의 비탈에는 바위가 데굴데굴 굴러 내려간 자국이 남아 있어요.", "s..s..s."],
	["moss", "살랑 춤", "별에서 알맞게 떨어진 자리에서는 물이 얼지도 끓지도 않고 흐를 수 있어요.", "t...r..."],
	["owl", "갸웃 춤", "별에 가까이 도는 작은 행성은 늘 한쪽만 별을 볼 때가 많을 거라고 해요. 그러면 노을이 끝나지 않아요.", "k...k.t."],
	["hedgehog", "오들오들 춤", "추울 때 몸을 떨면 열이 나요. 별빛이 멀면 오들오들 춤이 딱이에요.", "ttttt.d."],
	["jelly", "출렁 춤", "온통 바다로 덮인 행성도 있을 거라고 해요. 과학자들이 찾고 있어요.", "p...p.p."],
	["ray", "구름 타기 춤", "목성 같은 가스 행성에는 디딜 땅이 없어요. 그래서 구름을 타요.", "h..rh..r"],
	["moa", "시치미 춤", "편지를 등 뒤에 감추고 모르는 척해요. 그러다 제일 먼저 웃는 건 늘 모아예요.", "t...k.k.d.hh"],
]
const HEROES: Array = ["haru", "bori", "nabi", "dalgrak", "kkomul", "moa"]      ## 집배원이 처음부터 아는 제 춤
const BEATS := {"d": ["drum", 0.42, 1.25], "r": ["rim", 0.4, 1.0], "t": ["tick", 0.5, 1.0], "k": ["tock", 0.5, 1.0], "p": ["pop", 0.4, 1.0], "h": ["hop", 0.34, 0.8], "s": ["sticks", 0.4, 1.2]}
const FACES: Array = ["happy", "love", "wow", "wink", "oops", "teary"]        ## 직접 지어 보이는 표정(숫자 키 1~6)
const FACE_NAMES: Array = ["방긋", "하트", "반짝", "찡긋", "아이코", "글썽"]

static var _index: Dictionary = {}


static func index_of(id: String) -> int:
	if _index.is_empty():
		for number: int in range(LIST.size()):
			_index[LIST[number][0]] = number
	return _index.get(id, -1)


static func has(number: int) -> bool:
	return number >= 0 and number < LIST.size()


static func id_at(number: int) -> String:
	return LIST[number][0]


static func title(id: String) -> String:
	return Say.t(LIST[index_of(id)][1])


static func why(id: String) -> String:
	return Say.t(LIST[index_of(id)][2])


## b 박에 시작하는 반 박의 소리 [이름, 크기, 높이]. 쉬는 자리면 빈 배열
static func sound_at(id: String, half: int) -> Array:
	var beat: String = LIST[index_of(id)][3]
	return BEATS.get(beat[posmod(half, beat.length())], [])


## 그곳의 춤. 이웃이 없는 곳이면 빈 글
static func of_place(place: String) -> String:
	if index_of(place) >= 0 and place not in HEROES:
		return place
	var kind := ExoWorlds.kind_of(place)
	return kind if index_of(kind) >= 0 and kind not in HEROES else ""


## 이웃에게 배운 춤들. 처음 배운 차례가 아니라 정해진 차례대로 준다.
static func learnt(state: Dictionary) -> Array:
	var got := {}
	for place: String in state["bonds"]:
		if state["bonds"][place].get("danced", false):
			got[of_place(place)] = true
	return LIST.map(func(row: Array) -> String: return row[0]).filter(func(id: String) -> bool: return got.has(id))


static func to_learn() -> int:
	return LIST.size() - HEROES.size()
