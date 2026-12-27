extends RefCounted
## 오프닝의 곡. 한 마디는 8분음표 여덟이고 2.5초다. 장면이 마디에 맞춰 바뀐다.
## 숫자는 가온 도에서 잰 반음, 점은 쉼표.

const TEMPO := 96.0
const BAR := 240.0 / TEMPO           ## 한 마디의 길이(초)
const ROOT := 60

## 오르골이 부르는 가락
const MELODY: Array = [
	"12 . . . 19 . . .", "16 . . . 14 . 12 .", "9 . 12 . 14 . 19 .",          # 별이 편지를 띄운다
	"16 . 16 14 12 . 7 .", "9 . 12 14 16 . . .", "14 . 14 16 19 . 21 .",         # 우체국에 닿는다
	"24 . 19 . 21 19 16 .", "16 . 16 14 12 . 7 .", "9 . 12 14 16 14 12 .",       # 로켓이 떠난다
	"16 . 16 17 19 . 16 .", "21 . 19 17 16 . 12 .", "14 . 16 14 12 . 14 .",      # 이웃들을 만난다
	"16 . . . 19 . . .", "21 . 19 . 16 . 14 .", "12 . . . . . . .", ". . 19 . 24 . . .",      # 우표 한 장
]
## 마디마다의 화음 [밑음, 가운데, 위]
const CHORDS: Array = [
	[0, 4, 7], [-3, 0, 4], [-7, 0, 5],
	[0, 4, 7], [-7, 0, 5], [-5, 2, 7],
	[0, 4, 7], [-3, 0, 4], [-7, 0, 5],
	[0, 4, 7], [-7, 0, 5], [-5, 2, 7],
	[-3, 0, 4], [-7, 0, 5], [0, 4, 7], [0, 4, 7],
]
const ENTERS := 3                    ## 뜯는 줄이 들어오는 마디
const LEAVES := 12                   ## 빠지는 마디


## 8분음표마다 울릴 소리들 [[악기, 음(MIDI), 세기], …]
static func score() -> Array:
	var out: Array = []
	for bar: int in range(MELODY.size()):
		var tune: PackedStringArray = (MELODY[bar] as String).split(" ")
		var chord: Array = CHORDS[bar]
		var full := bar >= ENTERS and bar < LEAVES
		for step: int in range(8):
			var here: Array = []
			if tune[step] != ".":
				here.append(["musicbox", ROOT + int(tune[step]), 0.40 if step % 4 == 0 else 0.32])
			if step == 0:
				here.append(["bass", ROOT - 12 + int(chord[0]), 0.34 if full else 0.24])
			if full:
				if step == 4:
					here.append(["bass", ROOT - 12 + int(chord[2]), 0.22])
				if step % 2 == 1:
					here.append(["pluck", ROOT + int(chord[1 + (step >> 1) % 2]), 0.13])
			elif bar == MELODY.size() - 2 and step == 0:
				for note: int in chord:
					here.append(["bell", ROOT + note, 0.2])
			out.append(here)
	return out
