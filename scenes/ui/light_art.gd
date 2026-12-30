extends RefCounted
## 빛 편지의 그림 우표. 마음과 오늘 있던 일은 '둘이서 한 통'의 그림을 함께 쓰고, 만나면 할 일 다섯은 여기서 찍는다.
## 도형 목록을 읽는 법은 stamp.gd 의 paint 에 있다. 잉크 번호: 0 종이, 1 진한 잉크, 2 밝은 잉크, 3 겹친 색

const Say := preload("res://src/core/say.gd")
const Stamp := preload("res://scenes/ui/stamp.gd")
const PairArt := preload("res://scenes/games/pairmail_art.gd")
const LightMail := preload("res://src/content/light_mail.gd")

const INKS := {
	"dance": ["#8c3a5a", "#f2b7c4"], "kite": ["#24518c", "#e8695b"], "cake": ["#2c6148", "#f0a9b8"], "ball": ["#a92f28", "#f6d567"], "hug": ["#8a5510", "#f6c08a"],
}
const ART := {
	"dance": [["oval", 26, 74, 13, 10, -18, 1], ["line", 37, 71, 37, 27, 5, 1], ["oval", 66, 66, 13, 10, -18, 1], ["line", 77, 63, 77, 19, 5, 1], ["poly", [35, 25, 79, 16, 79, 29, 35, 38], 1],
			["disc", 53, 86, 4, 2], ["disc", 14, 44, 5, 2], ["star", 56, 50, 8, 2], ["star", 91, 48, 6, 2]],
	"kite": [["poly", [58, 6, 84, 38, 50, 66, 24, 30], 2], ["line", 58, 6, 50, 66, 3, 1], ["line", 24, 30, 84, 38, 3, 1], ["disc", 54, 34, 7, 0], ["arc", 41, 73, 11, -40, 110, 3.5, 1],
			["arc", 32, 91, 11, 180, 300, 3.5, 1], ["poly", [44, 78, 58, 74, 55, 86], 1], ["poly", [30, 90, 16, 84, 18, 96], 1]],
	"cake": [["disc", 50, 32, 16, 2], ["disc", 33, 55, 17, 0], ["ring", 33, 55, 16, 2.5, 2], ["disc", 67, 55, 17, 1], ["oval", 45, 26, 5, 3, -25, 0], ["oval", 28, 49, 5, 3, -25, 2], ["oval", 62, 49, 5, 3, -25, 0],
			["poly", [8, 72, 92, 72, 80, 86, 20, 86], 3], ["line", 8, 72, 92, 72, 4, 1]],
	"ball": [["disc", 52, 44, 34, 2], ["star", 52, 44, 19, 1], ["ring", 52, 44, 33, 3.5, 1], ["oval", 50, 91, 25, 4, 0, 3], ["arc", 12, 72, 9, 190, 300, 3.5, 1], ["arc", 9, 58, 7, 190, 300, 3, 1]],
	"hug": [["disc", 33, 55, 21, 2], ["disc", 67, 55, 21, 1], ["disc", 27, 52, 2.8, 1], ["disc", 39, 52, 2.8, 1], ["arc", 33, 58, 6, 20, 160, 2.8, 1], ["disc", 61, 52, 2.8, 0], ["disc", 73, 52, 2.8, 0],
			["arc", 67, 58, 6, 20, 160, 2.8, 0], ["line", 20, 80, 50, 86, 8, 2], ["line", 80, 80, 50, 86, 8, 1], ["disc", 45.5, 17, 6, 3], ["disc", 54.5, 17, 6, 3], ["poly", [40, 20, 60, 20, 50, 32], 3]],
}


## 우표 한 장
static func stamp(id: String, wide: float) -> Control:
	var inks: Array = INKS[id] if INKS.has(id) else PairArt.INKS[id]
	return Stamp.new().setup({"stamp": {"inks": inks, "art": ART[id] if ART.has(id) else PairArt.art(id)}, "label": Say.t(LightMail.NAMES[id])}, wide)
