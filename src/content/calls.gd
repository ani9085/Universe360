extends RefCounted
## 외계어 카드: 멀리 있는 친구에게 건네는 짧은 말 여덟 가지. 지금 있는 별의 말로 소리 내고, 뜻은 저마다 제 말로 읽는다.
## 글을 직접 적는 대화는 두지 않는다. 누구와 이어져도 아이가 마음 놓고 쓸 수 있어야 한다.

const Alien := preload("res://src/content/alien.gd")
const Say := preload("res://src/core/say.gd")

const LIST: Array = [
	["안녕!", "wave"], ["이리 와!", "hop"], ["고마워!", "cheer"], ["같이 놀자!", "cheer"],
	["대단해!", "cheer"], ["미안해", "talk"], ["여기 봐!", "hop"], ["출발하자!", "wave"],
]


static func has(number: int) -> bool:
	return number >= 0 and number < LIST.size()


static func words(number: int) -> String:
	return Say.t(LIST[number][0])


static func gesture(number: int) -> String:
	return LIST[number][1]


## 그 별의 말로 옮긴 것. 지구에서는 빈 말이다(우리말로 바로 통한다).
static func spoken(number: int, place: String) -> Dictionary:
	return Alien.speak(place, LIST[number][0], [])
