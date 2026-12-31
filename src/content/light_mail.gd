extends RefCounted
## 빛 편지. 진짜 지구에서 부치면, 그 순간의 진짜 거리를 빛이 다녀오는 만큼 뒤에 답장이 온다. 게임을 꺼 두어도 간다.
## 편지는 그림 우표 세 장(마음, 오늘 지구에서 있던 일, 만나면 할 일)으로 짓는다. 글을 적는 칸은 없다.
## 규칙은 src/bond/light_post.gd 에 있다.
##   state["light"] = {곳: {"stamps": [셋], "who": 받는 이웃의 번호, "sent": 부친 때, "back": 답장이 닿는 때, "read": 읽었는가, "trips": 읽은 답장의 수}}
##   때는 모두 진짜 시각(1970년부터 센 초)이고, 곳마다 마지막 한 통만 남는다.

const Say := preload("res://src/core/say.gd")
const Schema := preload("res://src/contracts/schema.gd")

const LIGHT_KMS := 299792.458
## 부칠 수 있는 곳. 답장이 빨리 오는 차례(수성과 금성, 화성은 날마다 자리가 바뀐다)
const PLACES: Array = ["sol.earth.moon", "sol.venus", "sol.mars", "sol.mercury", "sol.jupiter", "sol.jupiter.io", "sol.jupiter.europa",
		"sol.saturn", "sol.saturn.titan", "sol.uranus", "sol.neptune", "sol.pluto", "proxima.b"]
const MOODS: Array = ["hum", "love", "surprise", "sleep", "teary"]
const DAYS_: Array = ["umbrella", "scope", "sprout", "quilt", "fan"]
const WISHES: Array = ["dance", "kite", "cake", "ball", "hug"]
const PAGES: Array = [MOODS, DAYS_, WISHES]
const FROM_MAIL := 1             ## 달의 첫 답장을 받은 다음에 국장님이 알려 준다. 한 통마다 새 소식은 하나씩: 빛 편지 1, 지워진 편지 3, 내 별 4
const LONG := 86400              ## 이보다 오래 기다리는 편지에는 간직할 그림을 권한다

const NAMES := {"hum": "흥얼흥얼", "love": "두근두근", "surprise": "깜짝", "sleep": "쿨쿨", "teary": "글썽",
	"umbrella": "비가 왔어요", "scope": "별을 봤어요", "sprout": "새싹이 났어요", "quilt": "뒹굴었어요", "fan": "더웠어요",
	"dance": "춤추기", "kite": "연 띄우기", "cake": "떡 먹기", "ball": "공놀이", "hug": "안아 주기"}

## 답장의 첫 줄. 곳마다 편지를 받은 모습이 다르다
const OPENS := {
	"sol.earth.moon": "눈 깜짝할 새에 왔네! 방금 부친 거 맞지?",
	"sol.venus": "두꺼운 구름 사이로 뭐가 반짝하더니, 네 편지였어.",
	"sol.mars": "모래바람이 멎은 사이에 편지가 왔어. 얼른 창문을 닫고 읽었지.",
	"sol.mercury": "해가 너무 가까워서 눈이 부셔. 실눈을 뜨고 읽었어.",
	"sol.jupiter": "둥둥 떠다니다가 편지를 놓칠 뻔했어. 휴, 잡았다!",
	"sol.jupiter.io": "화산이 또 터졌는데, 편지는 무사해!",
	"sol.jupiter.europa": "얼음 위에 빛이 어른거려서 금방 알아봤어.",
	"sol.saturn": "고리 사이로 반짝! 네 편지가 들어왔어.",
	"sol.saturn.titan": "주황색 안개 너머로 편지가 조그맣게 반짝였어.",
	"sol.uranus": "하암, 누운 채로 읽었어. 우리 행성도 누워서 돌거든.",
	"sol.neptune": "바람이 하도 세서 편지를 두 손으로 꼭 잡고 읽었어.",
	"sol.pluto": "하트 벌판에 앉아서 읽었어. 이렇게 멀리까지 와 줘서 고마워.",
	"proxima.b": "빛이 네 해 넘게 달려왔어. 이 답장이 닿을 때쯤이면 너는 얼마나 컸을까?",
}
const FEELS := {
	"hum": "흥얼흥얼 신이 난 얼굴이네. 무슨 노래인지 알려 줘.",
	"love": "두근두근한 얼굴이다! 누구 이야기인지 다음에 꼭 들려줘.",
	"surprise": "뭐에 그렇게 놀랐어? 나도 덩달아 깜짝 놀랐잖아.",
	"sleep": "졸린 얼굴이네. 답장은 자고 나서 읽어도 돼.",
	"teary": "글썽이는 얼굴을 보고 나도 코가 찡했어. 나는 네 편이야.",
}
const TODAY := {
	"umbrella": "비 냄새가 궁금해. 다음에는 빗방울도 그려 줘.",
	"scope": "네가 본 별 가운데 하나는 우리 동네였을지도 몰라.",
	"sprout": "새싹한테 인사 전해 줘. 꽃이 피면 꼭 알려 줘.",
	"quilt": "이불 속이 제일이지! 나도 조금만 더 누워 있을래.",
	"fan": "더웠구나. 시원한 그림을 하나 붙여 보낼게.",
}
## 그곳에서만 할 수 있는 말 {곳: [무슨 일에, 말]}
const OWN := {
	"sol.earth.moon": ["umbrella", "비가 왔다고? 여기는 구름도 바람도 없어. 빗소리를 들려줘!"],
	"sol.venus": ["scope", "별을 봤다고? 부럽다! 여기는 구름이 하늘을 다 덮어서 별이 안 보여."],
	"sol.mars": ["scope", "여기서는 해가 질 때 해 둘레가 파랗게 물들어. 별 보기 전에 꼭 봐야 해."],
	"sol.mercury": ["fan", "더웠다고? 여기 낮은 430도야! 그런데 밤에는 영하 180도까지 떨어져."],
	"sol.jupiter": ["quilt", "좋겠다! 여기 밤은 다섯 시간이면 끝나. 뒹굴 새가 없어."],
	"sol.jupiter.io": ["fan", "화산 옆은 우리도 더워! 그런데 조금만 떨어지면 영하 145도야."],
	"sol.jupiter.europa": ["sprout", "얼음 밑 바다에도 뭐가 돋았을까? 아직 아무도 몰라."],
	"sol.saturn": ["scope", "여기서는 별이 깜빡이지 않아. 고리 위에는 공기가 없거든."],
	"sol.saturn.titan": ["umbrella", "여기도 비가 와! 물이 아니라 메탄이고, 아주 천천히 떨어져."],
	"sol.uranus": ["quilt", "우리 겨울밤은 21년이야. 뒹굴기라면 자신 있어."],
	"sol.neptune": ["fan", "더웠다고? 여기는 영하 200도야. 조금만 나눠 줘!"],
	"sol.pluto": ["quilt", "여기 하루는 엿새가 넘어. 놀러 오면 실컷 뒹굴 수 있어."],
	"proxima.b": ["scope", "우리 하늘에서 유난히 밝은 별이 하나 있어. 그게 바로 너희 해야!"],
}
const MEETS := {
	"dance": "만나면 춤부터 추자. 벌써 발이 까딱거려.",
	"kite": "연은 네가 가져와. 줄은 내가 잡을게.",
	"cake": "떡 좋아! 제일 큰 접시를 닦아 놓고 기다릴게.",
	"ball": "공놀이 좋아! 여기서는 공이 지구랑 다르게 튀어. 각오해!",
	"hug": "만나면 꼭 안아 줄게. 그때까지는 이 편지를 안고 있을게.",
}


static func of(state: Dictionary, place: String) -> Dictionary:
	return state["light"].get(place, {})


## 만나 인사한 이웃이 있어 부칠 수 있는 곳인가
static func met(state: Dictionary, place: String) -> bool:
	return place in PLACES and not Schema.bond_of(state, place)["greeted"].is_empty()


## "" 부친 적이 없거나 다 읽었다, "way" 빛이 가고 있다, "here" 답장이 와서 기다린다.
## 부친 때가 지금보다 뒤면 기기의 시계가 바뀐 것이다. 언제 올지 믿을 수 없으니 없던 편지로 치고 다시 부치게 한다.
static func step(state: Dictionary, place: String, now: int) -> String:
	var letter := of(state, place)
	if letter.is_empty() or letter["read"] or now < int(letter["sent"]):
		return ""
	return "here" if now >= int(letter["back"]) else "way"


## 읽고 간직한 답장이 있는가
static func kept(state: Dictionary, place: String) -> bool:
	return of(state, place).get("read", false)


## 답장이 와서 기다리는 곳들
static func waiting(state: Dictionary, now: int) -> Array:
	return PLACES.filter(func(place: String) -> bool: return step(state, place, now) == "here")


## 답장을 한 번이라도 읽은 곳들
static func answered(state: Dictionary) -> Array:
	return PLACES.filter(func(place: String) -> bool: return int(of(state, place).get("trips", 0)) > 0)


static func fits(stamps: Variant) -> bool:
	return stamps is Array and stamps.size() == PAGES.size() and range(PAGES.size()).all(func(page: int) -> bool: return stamps[page] is String and stamps[page] in PAGES[page])


## 답장의 네 줄(우리말). 마음, 오늘 있던 일, 만나면 할 일에 하나씩 대답한다
static func reply(place: String, stamps: Array) -> Array:
	var own: Array = OWN[place]
	return [OPENS[place], FEELS[stamps[0]], own[1] if own[0] == stamps[1] else TODAY[stamps[1]], MEETS[stamps[2]]]


## 국장님이 빛 우체통을 알려 줄 때인가. 달까지는 눈앞에서 다녀오므로 달의 이웃을 만난 다음이어야 한다
static func first(state: Dictionary) -> bool:
	return int(state["mail"]) >= FROM_MAIL and "light" not in state["slips"] and state["light"].is_empty() and met(state, Schema.MOON)
