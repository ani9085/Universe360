extends RefCounted
## 한국어 조사 고르기. 낱말의 마지막 소리에 받침이 있는지 보고 알맞은 조사를 붙인다.
##   Korean.josa("달", "을") → "달을",  Korean.josa("지구", "으로") → "지구로"

const Say := preload("res://src/core/say.gd")

const PAIRS := {
	"을": ["을", "를"], "이": ["이", "가"], "은": ["은", "는"], "과": ["과", "와"], "와": ["과", "와"], "으로": ["으로", "로"], "아": ["아", "야"],
	"이에요": ["이에요", "예요"], "이랑": ["이랑", "랑"],
}
# 숫자와 로마자를 읽었을 때의 받침: 0 없음, 1 있음, 2 ㄹ
const DIGIT_FINALS: Array = [1, 2, 0, 1, 0, 0, 1, 2, 2, 0]
const LATIN_FINALS := {"l": 2, "m": 1, "n": 1, "r": 2}


## 우리말로 볼 때만 붙인다. 다른 말로 볼 때는 낱말만 돌려준다.
static func josa(word: String, particle: String) -> String:
	if Say.tongue != "ko":
		return Say.named(word)
	var pair: Array = PAIRS.get(particle, [particle, particle])
	var final := _final(word)
	if particle == "으로" and final == 2:
		return word + pair[1]
	return word + (pair[0] if final > 0 else pair[1])


## 받침 종류: 0 없음, 1 있음, 2 ㄹ
static func _final(word: String) -> int:
	for index: int in range(word.length() - 1, -1, -1):
		var code := word.unicode_at(index)
		if code >= 0xAC00 and code <= 0xD7A3:
			var jong := (code - 0xAC00) % 28
			return 0 if jong == 0 else (2 if jong == 8 else 1)
		if code >= 48 and code <= 57:
			return DIGIT_FINALS[code - 48]
		if code == 42: # A*, M87* 는 '스타'로 읽는다
			return 0
		var letter := word.substr(index, 1).to_lower()
		if letter >= "a" and letter <= "z":
			return int(LATIN_FINALS.get(letter, 0))
	return 0
