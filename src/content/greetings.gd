extends RefCounted
## 말이 통하지 않을 때 마음을 전하는 몸짓. 어떤 몸짓이든 통하고, 대답은 행성마다 다르다.
## 처음 고른 몸짓은 사이 기록(hello)에 남아서, 다시 찾아가면 이번에는 이웃이 그 인사를 먼저 건넨다.

const MOON := "sol.earth.moon"
const MARS := "sol.mars"
const VENUS := "sol.venus"

## 몸짓 → [단추, 어디서나 통하는 대답, 다시 만났을 때]
const KINDS := {
	"wave": ["손 흔들기", "손을 크게 흔들었어요. %s 똑같이 흔들어요.", "%s 처음 만난 날처럼 손을 크게 흔들어요. 그날의 인사를 기억하고 있었어요."],
	"echo": ["들은 말 따라 하기", "들은 소리를 따라 했어요. %s 깜짝 놀라 다시 말해 줘요.", "%s 처음 만난 날 내가 따라 했던 말을 먼저 건네요. 내 목소리까지 흉내 내요."],
	"draw": ["그림 그려 보이기", "땅에 지구와 우체통을 그렸어요. %s 그 옆에 자기 집을 그려요.", "%s 처음 만난 날의 우체통을 땅에 다시 그려 보여요. 그 그림을 잊지 않았대요."],
	"dance": ["춤춰 보이기", "내가 좋아하는 춤을 췄어요. %s 신이 나서 자기 춤을 보여 줘요.", "%s 처음 만난 날 내가 췄던 춤을 그대로 춰 보여요. 혼자서 연습했대요."],
}

## 첫인사를 적어 두기 전에 만난 이웃이 다시 만났을 때 하는 인사. 고를 수 있는 몸짓이 아니라서 KINDS 와 따로 둔다
const WELCOME := "welcome"
const WELCOMED := "%s 나를 알아보고 폴짝폴짝 뛰며 반겨요. 다시 와 줘서 기쁘대요."

## 그곳에서만 볼 수 있는 대답
const HERE := {
	MOON: {
		"wave": "손을 크게 흔들었어요. %s 두 손을 흔들며 둥실 떠올랐다가 천천히 내려와요.",
		"echo": "들은 소리를 따라 했어요. %s 신이 나서 발을 두 번 굴러 대답해요.",
		"draw": "땅에 우체통을 그렸어요. %s 그 옆에 발자국 두 개를 꾹꾹 찍어요. 여기서는 그게 '안녕'이래요.",
		"dance": "내가 좋아하는 춤을 췄어요. %s 떡방아를 찧듯 천천히 따라 춰요.",
	},
	MARS: {
		"wave": "손을 크게 흔들었어요. %s 망치질하듯 통통 뛰면서 손을 흔들어요.",
		"echo": "들은 소리를 따라 했어요. %s 귀를 기울이더니 고개를 끄덕여요. 소리가 나사처럼 딱 들어맞았대요.",
		"draw": "땅에 우체통을 그렸어요. %s 빠진 나사 하나를 그려 넣고는 꼭 조이는 시늉을 해요.",
		"dance": "내가 좋아하는 춤을 췄어요. %s 삐걱삐걱 태엽 소리를 내며 따라 춰요.",
	},
	VENUS: {
		"wave": "손을 크게 흔들었어요. %s 휙 돌아서서 등을 보이며 흔들어요. 여기서는 그게 반갑다는 뜻이래요.",
		"echo": "들은 인사를 따라 했어요. %s 한 번 더 뒤집어서 돌려줘요. 어, 이번에는 우리말이에요!",
		"draw": "땅에 우체통을 그렸어요. %s 그림을 거꾸로 돌려 놓고 활짝 웃어요.",
		"dance": "내가 좋아하는 춤을 췄어요. %s 똑같은 춤을 반대쪽으로 돌면서 춰요.",
	},
}


static func button(kind: String) -> String:
	return KINDS[kind][0]


static func answer(place: String, kind: String) -> String:
	return HERE.get(place, {}).get(kind, KINDS[kind][1])


static func again(kind: String) -> String:
	return WELCOMED if kind == WELCOME else KINDS[kind][2]


## 다시 만난 이웃이 먼저 할 인사. 할 것이 없으면 "". bond 는 그곳과의 사이, index 는 이웃 번호
static func on_return(bond: Dictionary, index: int, has_tongue: bool) -> String:
	var hello: Dictionary = bond["hello"]
	if not hello.is_empty():
		return hello["kind"] if int(hello["who"]) == index else ""
	return WELCOME if has_tongue and index in bond["greeted"] else ""
