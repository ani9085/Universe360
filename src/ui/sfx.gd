extends RefCounted
## 효과음. 소리 파일 없이 synth.gd 로 지은 짧은 소리를 재생한다(자체 제작, 외부 자산 없음).
## Sfx.install(노드) 로 재생기를 붙인 뒤 Sfx.play("click") 처럼 쓴다. 헤드리스에서는 아무것도 하지 않는다.
##
## 소리가 나는 자리는 둘이다. 종이(화면 조작)는 Paper, 바깥(걸음·로켓·놀이)은 Field.
## 공기가 없는 곳에서는 바깥 소리가 먹먹해진다. 발소리가 옷과 몸을 타고 들리기 때문이다.

const Synth := preload("res://src/ui/synth.gd")
const Voices := preload("res://src/ui/voices.gd")

const PLAYERS := 18
const LOUD := 0.62
const BELL: Array = [[1.0, 1.0], [2.0, 0.34], [3.01, 0.13], [4.2, 0.07]]
const WOOD: Array = [[1.0, 1.0], [3.9, 0.22], [9.2, 0.05]]
const GLASS: Array = [[1.0, 1.0], [2.76, 0.34], [5.4, 0.12]]
const ROUND: Array = [[1.0, 1.0], [2.0, 0.16]]

const SOUNDS := {
	# 종이와 도장
	"click": [{"noise": "band", "from": 2300.0, "to": 900.0, "long": 0.03, "loud": 0.8, "fade": 5.0}, {"from": 430.0, "to": 250.0, "long": 0.05, "loud": 0.3, "fade": 5.0}],
	"open": [{"noise": "band", "from": 1300.0, "to": 3600.0, "long": 0.2, "loud": 0.5, "swell": true}, {"noise": "high", "from": 4200.0, "long": 0.1, "at": 0.05, "loud": 0.1, "swell": true}],
	"close": [{"noise": "band", "from": 3200.0, "to": 1000.0, "long": 0.15, "loud": 0.45, "swell": true}],
	"stamp": [{"from": 160.0, "to": 58.0, "long": 0.14, "loud": 0.95, "fade": 4.0}, {"noise": "low", "from": 1500.0, "to": 300.0, "long": 0.07, "loud": 0.8, "fade": 5.0}],
	"letter": [{"from": 1046.5, "long": 0.5, "loud": 0.26, "fade": 5.0, "tones": BELL}, {"from": 1318.5, "at": 0.09, "long": 0.5, "loud": 0.26, "fade": 5.0, "tones": BELL},
			{"from": 1568.0, "at": 0.18, "long": 0.7, "loud": 0.26, "fade": 5.0, "tones": BELL}, {"noise": "band", "from": 1500.0, "to": 3600.0, "long": 0.16, "loud": 0.35, "swell": true}],
	# 잘됐을 때와 아쉬울 때
	"build": [{"from": 392.0, "long": 0.3, "loud": 0.5, "fade": 6.0, "tones": WOOD}, {"from": 587.3, "at": 0.08, "long": 0.3, "loud": 0.5, "fade": 6.0, "tones": WOOD},
			{"from": 784.0, "at": 0.16, "long": 0.4, "loud": 0.5, "fade": 6.0, "tones": WOOD}, {"noise": "low", "from": 900.0, "long": 0.05, "loud": 0.5, "fade": 5.0}],
	"good": [{"from": 659.3, "long": 0.35, "loud": 0.4, "fade": 6.0, "tones": WOOD}, {"from": 880.0, "at": 0.08, "long": 0.45, "loud": 0.42, "fade": 6.0, "tones": WOOD}],
	"mission": [{"from": 523.3, "long": 0.7, "loud": 0.3, "fade": 5.0, "tones": BELL}, {"from": 659.3, "at": 0.09, "long": 0.7, "loud": 0.3, "fade": 5.0, "tones": BELL},
			{"from": 784.0, "at": 0.18, "long": 0.7, "loud": 0.3, "fade": 5.0, "tones": BELL}, {"from": 1046.5, "at": 0.27, "long": 1.0, "loud": 0.34, "fade": 5.0, "tones": BELL},
			{"from": 2093.0, "at": 0.36, "long": 0.8, "loud": 0.08, "fade": 5.0, "tones": GLASS}],
	"friend": [{"from": 700.0, "to": 880.0, "bend": 0.5, "long": 0.14, "loud": 0.34, "fade": 3.0, "tones": ROUND}, {"from": 940.0, "to": 1174.7, "bend": 0.5, "at": 0.1, "long": 0.14, "loud": 0.34, "fade": 3.0, "tones": ROUND},
			{"from": 1120.0, "to": 1396.9, "bend": 0.5, "at": 0.2, "long": 0.3, "loud": 0.34, "fade": 4.0, "tones": ROUND}],
	"error": [{"from": 233.1, "long": 0.12, "loud": 0.4, "fade": 3.0, "tones": WOOD}, {"from": 196.0, "to": 185.0, "at": 0.12, "long": 0.24, "loud": 0.4, "fade": 4.0, "tones": WOOD}],
	"miss": [{"from": 330.0, "to": 208.0, "long": 0.24, "loud": 0.34, "fade": 2.4, "tones": ROUND, "wobble": [9.0, 0.05]}],
	"found": [{"from": 987.8, "long": 0.3, "loud": 0.26, "fade": 5.0, "tones": GLASS}, {"from": 1318.5, "at": 0.06, "long": 0.3, "loud": 0.26, "fade": 5.0, "tones": GLASS},
			{"from": 1760.0, "at": 0.12, "long": 0.5, "loud": 0.26, "fade": 5.0, "tones": GLASS}, {"from": 2637.0, "at": 0.2, "long": 0.7, "loud": 0.1, "fade": 5.0, "tones": GLASS}],
	"star": [{"from": 1174.7, "long": 0.4, "loud": 0.3, "fade": 5.0, "tones": GLASS}, {"from": 1568.0, "at": 0.07, "long": 0.6, "loud": 0.32, "fade": 5.0, "tones": GLASS}],
	"arrive": [{"from": 784.0, "long": 0.5, "loud": 0.28, "fade": 5.0, "tones": BELL}, {"from": 987.8, "at": 0.1, "long": 0.5, "loud": 0.28, "fade": 5.0, "tones": BELL},
			{"from": 1174.7, "at": 0.2, "long": 0.8, "loud": 0.3, "fade": 5.0, "tones": BELL}],
	# 놀이
	"tick": [{"from": 1320.0, "long": 0.05, "loud": 0.4, "fade": 6.0, "tones": [[1.0, 1.0], [2.7, 0.3]]}],
	"tock": [{"from": 820.0, "long": 0.06, "loud": 0.46, "fade": 6.0, "tones": [[1.0, 1.0], [2.7, 0.3]]}],
	"thud": [{"from": 140.0, "to": 48.0, "long": 0.2, "loud": 0.95, "fade": 4.0}, {"noise": "low", "from": 500.0, "to": 160.0, "long": 0.12, "loud": 0.7, "fade": 4.0}],
	"pop": [{"from": 340.0, "to": 1080.0, "bend": 0.6, "long": 0.07, "loud": 0.5, "fade": 2.0, "tones": ROUND}],
	"slam": [{"from": 210.0, "to": 52.0, "long": 0.18, "loud": 1.0, "fade": 4.0}, {"noise": "band", "from": 1700.0, "to": 500.0, "long": 0.06, "loud": 0.9, "fade": 4.0}],
	"step": [{"from": 190.0, "to": 120.0, "long": 0.04, "loud": 0.3, "fade": 3.0}],
	"hop": [{"from": 360.0, "to": 1060.0, "bend": 0.55, "long": 0.15, "loud": 0.4, "fade": 1.6, "tones": ROUND}],
	"land": [{"from": 230.0, "to": 110.0, "long": 0.09, "loud": 0.55, "fade": 3.0, "tones": ROUND}, {"noise": "low", "from": 800.0, "to": 300.0, "long": 0.08, "loud": 0.5, "fade": 3.0}],
	"wade": [{"noise": "band", "from": 900.0, "to": 2400.0, "long": 0.13, "loud": 0.42, "fade": 2.6}, {"from": 420.0, "to": 760.0, "bend": 0.5, "long": 0.07, "loud": 0.22, "fade": 2.4, "tones": ROUND}],
	"drum": [{"from": 132.0, "to": 66.0, "long": 0.34, "loud": 1.0, "fade": 4.0, "tones": [[1.0, 1.0], [1.59, 0.35]]}, {"noise": "band", "from": 1500.0, "to": 500.0, "long": 0.035, "loud": 0.7, "fade": 4.0}],
	"rim": [{"from": 620.0, "to": 560.0, "long": 0.06, "loud": 0.4, "fade": 5.0, "tones": WOOD}, {"noise": "band", "from": 2600.0, "long": 0.02, "loud": 0.7, "fade": 4.0}],
	"wood": [{"from": 235.0, "to": 168.0, "long": 0.13, "loud": 0.8, "fade": 4.5, "tones": WOOD}, {"noise": "band", "from": 1900.0, "to": 700.0, "long": 0.03, "loud": 0.6, "fade": 4.0}],
	"glass": [{"from": 1046.0, "long": 0.26, "loud": 0.34, "fade": 6.0, "tones": [[1.0, 1.0], [1.86, 0.5], [3.12, 0.24]]}, {"from": 392.0, "to": 330.0, "long": 0.12, "loud": 0.34, "fade": 4.0, "tones": ROUND}, {"noise": "band", "from": 3200.0, "long": 0.015, "loud": 0.5, "fade": 4.0}],
	"stone": [{"noise": "band", "from": 620.0, "to": 420.0, "long": 0.34, "loud": 0.6, "swell": true}, {"from": 150.0, "to": 96.0, "at": 0.26, "long": 0.12, "loud": 0.5, "fade": 4.0}],
	"caw": [{"from": 1500.0, "to": 1250.0, "long": 0.09, "loud": 0.34, "tones": [[1.0, 1.0], [2.0, 0.6], [3.0, 0.4]], "wobble": [60.0, 0.12]}],
	"snooze": [{"from": 260.0, "to": 150.0, "long": 0.4, "loud": 0.34, "fade": 1.4, "tones": ROUND, "wobble": [7.0, 0.05]}],
	"puffing": [{"noise": "band", "from": 700.0, "to": 1500.0, "long": 0.34, "loud": 0.7, "swell": true}, {"from": 180.0, "to": 300.0, "long": 0.3, "loud": 0.16, "swell": true, "tones": ROUND}],
	"burst": [{"from": 160.0, "to": 40.0, "long": 0.5, "loud": 1.0, "fade": 4.0}, {"noise": "band", "from": 2600.0, "to": 400.0, "long": 0.5, "loud": 1.0, "fade": 4.0},
			{"from": 1568.0, "at": 0.12, "long": 0.6, "loud": 0.1, "fade": 5.0, "tones": GLASS}, {"from": 2093.0, "at": 0.22, "long": 0.6, "loud": 0.08, "fade": 5.0, "tones": GLASS}],
	"sticks": [{"from": 780.0, "long": 0.07, "loud": 0.42, "fade": 5.0, "tones": WOOD}, {"from": 640.0, "at": 0.06, "long": 0.07, "loud": 0.42, "fade": 5.0, "tones": WOOD},
			{"from": 860.0, "at": 0.11, "long": 0.07, "loud": 0.36, "fade": 5.0, "tones": WOOD}, {"from": 700.0, "at": 0.19, "long": 0.08, "loud": 0.32, "fade": 5.0, "tones": WOOD}],
	"shuttle": [{"noise": "band", "from": 900.0, "to": 1900.0, "long": 0.12, "loud": 0.4, "swell": true}, {"from": 420.0, "at": 0.1, "long": 0.07, "loud": 0.42, "fade": 5.0, "tones": WOOD}],
	"swap": [{"noise": "band", "from": 700.0, "to": 1700.0, "long": 0.16, "loud": 0.32, "swell": true}],
	# 로켓
	"count": [{"from": 659.3, "long": 0.18, "loud": 0.42, "fade": 3.4, "tones": WOOD}],
	"go": [{"from": 1318.5, "long": 0.55, "loud": 0.34, "fade": 3.6, "tones": BELL}, {"from": 1975.5, "at": 0.05, "long": 0.5, "loud": 0.12, "fade": 3.6, "tones": GLASS}],
	"launch": [{"noise": "low", "from": 260.0, "to": 2400.0, "long": 1.4, "loud": 0.9, "swell": true, "throb": [21.0, 0.3]}, {"from": 62.0, "to": 150.0, "long": 1.3, "loud": 0.4, "swell": true}],
	"sputter": [{"noise": "low", "from": 900.0, "to": 260.0, "long": 0.26, "loud": 0.9, "fade": 3.0, "throb": [26.0, 0.6]}, {"noise": "low", "from": 800.0, "to": 220.0, "at": 0.38, "long": 0.22, "loud": 0.7, "fade": 3.0, "throb": [24.0, 0.6]},
			{"noise": "low", "from": 640.0, "to": 180.0, "at": 0.78, "long": 0.2, "loud": 0.5, "fade": 3.0}, {"from": 300.0, "to": 96.0, "at": 0.96, "long": 0.5, "loud": 0.28, "fade": 1.6, "tones": ROUND, "wobble": [7.0, 0.06]}],
	"unfurl": [{"noise": "band", "from": 700.0, "to": 2900.0, "long": 0.55, "loud": 0.6, "swell": true}, {"noise": "band", "from": 1900.0, "to": 900.0, "at": 0.5, "long": 0.12, "loud": 0.8, "fade": 4.0},
			{"from": 1174.7, "at": 0.62, "long": 0.8, "loud": 0.16, "fade": 5.0, "tones": GLASS}, {"from": 1760.0, "at": 0.74, "long": 0.9, "loud": 0.12, "fade": 5.0, "tones": GLASS}],
	"ignite": [{"noise": "low", "from": 160.0, "to": 900.0, "long": 0.95, "loud": 1.0, "attack": 0.5, "fade": 0.4, "throb": [17.0, 0.5]}, {"from": 44.0, "to": 58.0, "long": 0.95, "loud": 0.5, "attack": 0.4, "fade": 0.3},
			{"noise": "band", "from": 2600.0, "to": 3600.0, "long": 0.4, "loud": 0.35, "throb": [38.0, 0.9], "fade": 3.0}],
	"liftoff": [{"noise": "low", "from": 1500.0, "to": 420.0, "long": 2.9, "loud": 1.0, "attack": 0.05, "fade": 1.9, "throb": [23.0, 0.35]}, {"noise": "band", "from": 3000.0, "to": 700.0, "long": 2.6, "loud": 0.5, "fade": 2.4, "throb": [31.0, 0.5]},
			{"from": 52.0, "to": 96.0, "long": 2.8, "loud": 0.6, "fade": 1.6}],
	"retro": [{"noise": "low", "from": 420.0, "to": 1300.0, "long": 2.7, "loud": 0.9, "attack": 1.3, "fade": 0.0, "throb": [23.0, 0.35]}, {"from": 96.0, "to": 50.0, "long": 2.7, "loud": 0.45, "attack": 1.2, "fade": 0.0}],
	"boom": [{"from": 100.0, "to": 36.0, "long": 0.5, "loud": 1.0, "fade": 4.0}, {"noise": "low", "from": 620.0, "to": 110.0, "long": 0.7, "loud": 0.9, "fade": 4.0}, {"noise": "high", "from": 2600.0, "long": 0.45, "at": 0.03, "loud": 0.12, "fade": 3.0}],
	"jingle": [{"noise": "high", "from": 5200.0, "long": 0.13, "loud": 0.26, "throb": [46.0, 0.8]}, {"from": 3136.0, "long": 0.16, "loud": 0.10, "fade": 5.0, "tones": GLASS}, {"from": 190.0, "to": 120.0, "long": 0.07, "loud": 0.55, "fade": 4.0}],
	"hatch": [{"noise": "high", "from": 3000.0, "long": 0.16, "loud": 0.22, "swell": true}, {"from": 300.0, "to": 820.0, "bend": 0.5, "at": 0.13, "long": 0.09, "loud": 0.45, "fade": 2.0, "tones": ROUND}],
	"whoosh": [{"noise": "band", "from": 500.0, "to": 2600.0, "bend": 0.7, "long": 0.42, "loud": 0.9, "swell": true}],
	"splash": [{"noise": "band", "from": 1800.0, "to": 700.0, "long": 0.3, "loud": 0.9, "fade": 4.0}, {"from": 420.0, "to": 1200.0, "bend": 0.5, "at": 0.05, "long": 0.07, "loud": 0.3, "tones": ROUND},
			{"from": 620.0, "to": 1500.0, "bend": 0.5, "at": 0.13, "long": 0.06, "loud": 0.24, "tones": ROUND}],
}
## 화면 조작 소리. 나머지는 모두 바깥에서 난다.
const PAPER: Array = ["click", "open", "close", "stamp", "letter", "mission", "error", "found", "friend", "count", "go"]

## 걸을 때 나는 "뿅". 끝나는 높이를 1000Hz 로 맞춰 두고, 그 행성 음악의 음으로 옮겨 낸다.
const FEET := {
	"haru": [{"from": 540.0, "to": 1000.0, "bend": 0.5, "long": 0.1, "loud": 0.5, "attack": 0.006, "fade": 3.0, "tones": ROUND}],
	"bori": [{"from": 270.0, "to": 500.0, "bend": 0.5, "long": 0.09, "loud": 0.6, "attack": 0.004, "fade": 3.0, "tones": [[1.0, 1.0], [2.0, 0.34], [3.0, 0.12]]}],
	"nabi": [{"from": 720.0, "to": 1000.0, "bend": 0.6, "long": 0.07, "loud": 0.34, "attack": 0.014, "fade": 2.4, "tones": [[1.0, 1.0]]}],
	"dalgrak": [{"from": 1000.0, "long": 0.06, "loud": 0.3, "attack": 0.002, "fade": 2.6, "tones": [[1.0, 1.0], [3.0, 0.28], [5.0, 0.12]]}, {"from": 3120.0, "long": 0.07, "loud": 0.09, "fade": 5.0, "tones": [[1.0, 1.0], [1.51, 0.6]]}],
	"kkomul": [{"from": 860.0, "to": 470.0, "long": 0.05, "loud": 0.4, "fade": 1.0, "tones": ROUND}, {"from": 470.0, "to": 1000.0, "bend": 0.6, "at": 0.045, "long": 0.09, "loud": 0.5, "fade": 2.6, "tones": ROUND}],
}
## 발밑에 따라 덧붙는 소리.
const GROUNDS := {
	"grass": [{"noise": "high", "from": 2600.0, "long": 0.07, "loud": 0.16, "fade": 3.0}, {"noise": "band", "from": 1900.0, "at": 0.025, "long": 0.05, "loud": 0.3, "fade": 3.0}],
	"sand": [{"noise": "band", "from": 1700.0, "to": 1100.0, "long": 0.1, "loud": 0.55, "fade": 3.0}],
	"snow": [{"noise": "band", "from": 850.0, "to": 1700.0, "long": 0.12, "loud": 0.9, "fade": 1.6, "throb": [74.0, 0.85]}],
	"dust": [{"noise": "low", "from": 760.0, "to": 320.0, "long": 0.09, "loud": 1.6, "fade": 3.0}],
	"stone": [{"from": 940.0, "long": 0.04, "loud": 0.2, "fade": 5.0, "tones": [[1.0, 1.0], [2.41, 0.5]]}, {"noise": "band", "from": 2400.0, "long": 0.02, "loud": 1.0}],
	"glass": [{"from": 2093.0, "long": 0.22, "loud": 0.14, "fade": 5.0, "tones": GLASS}, {"noise": "band", "from": 2600.0, "long": 0.04, "loud": 0.35, "throb": [90.0, 0.9]}],
	"cloth": [{"noise": "low", "from": 460.0, "to": 260.0, "long": 0.11, "loud": 1.9, "fade": 2.6}],
	"wood": [{"from": 330.0, "to": 300.0, "long": 0.08, "loud": 0.5, "fade": 4.0, "tones": WOOD}],
	"paper": [{"noise": "band", "from": 2600.0, "to": 3600.0, "long": 0.09, "loud": 0.5, "swell": true}],
	"water": [{"from": 460.0, "to": 1150.0, "bend": 0.5, "long": 0.06, "loud": 0.3, "tones": ROUND}, {"noise": "band", "from": 1500.0, "long": 0.09, "loud": 0.4, "fade": 3.0}],
	"jelly": [{"from": 150.0, "to": 270.0, "long": 0.15, "loud": 0.44, "fade": 2.0, "wobble": [21.0, 0.2], "tones": ROUND}],
	"crisp": [{"noise": "band", "from": 3300.0, "long": 0.08, "loud": 0.7, "fade": 2.0, "throb": [95.0, 0.9]}],
	"cloud": [{"noise": "low", "from": 1000.0, "to": 420.0, "long": 0.15, "loud": 1.1, "swell": true}],
}
## 걸을 때 음계를 오르내리는 모양. 왼발과 오른발이 번갈아 한 음씩 낸다.
const STROLL: Array = [0, 2, 1, 3, 2, 4, 3, 1, 0, 2, 4, 5, 4, 2, 3, 1]
const MUFFLE := 0

static var enabled := true
static var _players: Array = []
static var _streams: Dictionary = {}
static var _lock := Mutex.new()
static var _next := 0
static var _root := 60
static var _scale: Array = [0, 2, 4, 7, 9]
static var _paces := 0


static func install(host: Node) -> void:
	_players.clear()
	if DisplayServer.get_name() == "headless":
		return
	_make_buses()
	for _index: int in range(PLAYERS):
		var player := AudioStreamPlayer.new()
		host.add_child(player)
		_players.append(player)
	WorkerThreadPool.add_task(_warm_up)


## 소리 길: Paper(종이), Field(바깥), Air(곳마다의 배경 소리), Music(음악). 크기는 설정이 정한다.
static func _make_buses() -> void:
	for name: String in ["Paper", "Field", "Air", "Music"]:
		if AudioServer.get_bus_index(name) >= 0:
			continue
		var at := AudioServer.bus_count
		AudioServer.add_bus(at)
		AudioServer.set_bus_name(at, name)
		AudioServer.set_bus_send(at, "Master")
		if name in ["Field", "Air"]:
			var muffle := AudioEffectLowPassFilter.new()
			muffle.cutoff_hz = 900.0
			muffle.resonance = 0.4
			AudioServer.add_bus_effect(at, muffle, MUFFLE)
			AudioServer.set_bus_effect_enabled(at, MUFFLE, false)
		if name in ["Paper", "Field"]:         # 음악은 연주회장의 울림까지 구워 두었다(tools/music)
			var room := AudioEffectReverb.new()
			room.room_size = {"Paper": 0.24, "Field": 0.42}[name]
			room.damping = 0.55
			room.hipass = 0.12
			room.wet = {"Paper": 0.07, "Field": 0.12}[name]
			AudioServer.add_bus_effect(at, room)
	if AudioServer.get_bus_effect_count(0) == 0:
		var guard := AudioEffectHardLimiter.new()
		guard.ceiling_db = -0.6
		AudioServer.add_bus_effect(0, guard)


## 0(끔)~4(크게)를 소리 길의 크기로 바꾼다.
static func set_level(names: Array, level: int) -> void:
	for name: String in names:
		var at := AudioServer.get_bus_index(name)
		if at < 0:
			continue
		AudioServer.set_bus_mute(at, level <= 0)
		AudioServer.set_bus_volume_db(at, [-60.0, -16.0, -8.0, -2.0, 3.0][clampi(level, 0, 4)])


## 공기가 있는 곳인지. 없으면 바깥 소리가 옷 속에서처럼 먹먹하게 들린다.
static func set_air(there: bool) -> void:
	for name: String in ["Field", "Air"]:
		var at := AudioServer.get_bus_index(name)
		if at >= 0 and AudioServer.get_bus_effect_count(at) > MUFFLE:
			AudioServer.set_bus_effect_enabled(at, MUFFLE, not there and name == "Field")


## 걸음이 배경 음악과 어울리도록 그 행성의 음계를 알려 준다.
static func set_scale(root: int, scale: Array) -> void:
	_root = root
	_scale = scale


static func play(name: String, loud: float = 1.0, pitch: float = 1.0) -> void:
	if not enabled or _players.is_empty() or not SOUNDS.has(name):
		return
	_start(_stream(name, SOUNDS[name]), "Paper" if name in PAPER else "Field", loud, pitch)


## 정한 높이(Hz)의 맑은 음 하나. 노래를 듣고 따라 하는 놀이가 쓴다.
static func note(frequency: float, seconds: float = 0.42, loud: float = 0.42) -> void:
	if not enabled or _players.is_empty():
		return
	var key := "note|%.2f|%.2f|%.2f" % [frequency, seconds, loud]
	_start(_stream(key, [{"from": frequency, "long": seconds, "loud": loud, "fade": 3.2, "tones": [[1.0, 1.0], [2.0, 0.28], [3.0, 0.1]]}]), "Field", 1.0, 1.0)


## 이웃이 말할 때의 웅얼거림 한 토막. height: 목소리 높이(1 = 보통)
static func voice(height: float) -> void:
	if not enabled or _players.is_empty():
		return
	var step := clampi(int(round(height * 12.0)), 7, 26)
	var base := 30.0 * step
	_start(_stream("voice|%d" % step, [{"from": base * 0.92, "to": base * 1.12, "long": 0.07, "loud": 0.3, "attack": 0.008, "fade": 1.6, "tones": [[1.0, 1.0], [2.0, 0.4], [3.0, 0.16]]}]), "Field", 0.8, 1.0)


## 이웃 말의 글자 하나. who: 종족의 목소리(voices.gd), hertz: 높이
static func syllable(who: String, hertz: float, loud: float = 1.0) -> void:
	if not enabled or _players.is_empty() or not Voices.ALL.has(who):
		return
	_start(_stream("say|%s" % who, Voices.ALL[who]), "Field", 0.78 * loud, hertz / 440.0)


## 한 걸음. who: 주인공(발소리의 목소리), ground: 발밑
static func pace(who: String, ground: String, loud: float = 1.0) -> void:
	if not enabled or _players.is_empty():
		return
	var degree: int = STROLL[_paces % STROLL.size()]
	_paces += 1
	var size := _scale.size()
	var pitch := _root + 12 + int(_scale[degree % size]) + 12 * int(degree / float(size))
	var hertz := 440.0 * pow(2.0, (pitch - 69) / 12.0)
	var left := 1.0 if _paces % 2 == 0 else 0.84
	_start(_stream("foot|%s" % who, FEET.get(who, FEET["haru"])), "Field", 0.3 * loud * left, hertz / 1000.0)
	if GROUNDS.has(ground):
		_start(_stream("ground|%s" % ground, GROUNDS[ground]), "Field", 0.42 * loud * left, randf_range(0.92, 1.1))


## 다른 재생기(배경 소리)도 같은 창고를 쓴다.
static func stream_of(key: String, layers: Array, seconds: float = 0.0, blend: float = 0.0) -> AudioStreamWAV:
	return _stream(key, layers, seconds, blend)


static func has_stream(key: String) -> bool:
	_lock.lock()
	var there := _streams.has(key)
	_lock.unlock()
	return there


static func _start(stream: AudioStreamWAV, bus: String, loud: float, pitch: float) -> void:
	var player: AudioStreamPlayer = null
	for _try: int in range(_players.size()):
		var candidate: AudioStreamPlayer = _players[_next % _players.size()]
		_next += 1
		if not is_instance_valid(candidate):
			return
		player = candidate
		if not candidate.playing:
			break
	player.stream = stream
	player.bus = bus
	player.pitch_scale = clampf(pitch, 0.1, 4.0)
	player.volume_db = linear_to_db(maxf(loud * LOUD, 0.0001))
	player.play()


static func _stream(key: String, layers: Array, seconds: float = 0.0, blend: float = 0.0) -> AudioStreamWAV:
	_lock.lock()
	var kept: AudioStreamWAV = _streams.get(key)
	_lock.unlock()
	if kept != null:
		return kept
	var made := Synth.stream(Synth.render(layers, seconds, blend), blend > 0.0)
	_lock.lock()
	_streams[key] = made
	_lock.unlock()
	return made


## 자주 쓰는 소리를 뒤에서 미리 지어 둔다. 처음 날 때 화면이 멈칫하지 않게.
static func _warm_up() -> void:
	for name: String in SOUNDS:
		_stream(name, SOUNDS[name])
	for who: String in FEET:
		_stream("foot|%s" % who, FEET[who])
	for ground: String in GROUNDS:
		_stream("ground|%s" % ground, GROUNDS[ground])
