extends RefCounted
## 효과음. 가락이 있는 소리와 발소리는 진짜 악기 녹음으로 구운 것(assets/sfx, tools/music/steps.py)이고,
## 바람·물·불꽃·종이처럼 가락이 없는 소리는 synth.gd 로 지어 낸다.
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
	# 잘됐을 때와 아쉬울 때
	"error": [{"from": 233.1, "long": 0.12, "loud": 0.4, "fade": 3.0, "tones": WOOD}, {"from": 196.0, "to": 185.0, "at": 0.12, "long": 0.24, "loud": 0.4, "fade": 4.0, "tones": WOOD}],
	"miss": [{"from": 330.0, "to": 208.0, "long": 0.24, "loud": 0.34, "fade": 2.4, "tones": ROUND, "wobble": [9.0, 0.05]}],
	# 놀이
	"tick": [{"from": 1320.0, "long": 0.05, "loud": 0.4, "fade": 6.0, "tones": [[1.0, 1.0], [2.7, 0.3]]}],
	"tock": [{"from": 820.0, "long": 0.06, "loud": 0.46, "fade": 6.0, "tones": [[1.0, 1.0], [2.7, 0.3]]}],
	"thud": [{"from": 140.0, "to": 48.0, "long": 0.2, "loud": 0.95, "fade": 4.0}, {"noise": "low", "from": 500.0, "to": 160.0, "long": 0.12, "loud": 0.7, "fade": 4.0}],
	"pop": [{"from": 340.0, "to": 1080.0, "bend": 0.6, "long": 0.07, "loud": 0.5, "fade": 2.0, "tones": ROUND}],
	"slam": [{"from": 210.0, "to": 52.0, "long": 0.18, "loud": 1.0, "fade": 4.0}, {"noise": "band", "from": 1700.0, "to": 500.0, "long": 0.06, "loud": 0.9, "fade": 4.0}],
	"step": [{"from": 190.0, "to": 120.0, "long": 0.04, "loud": 0.3, "fade": 3.0}],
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

## 진짜 악기로 구운 짧은 소리들.
const FOLDER := "res://assets/sfx/"
const PLAYED: Array = ["hop", "land", "letter", "build", "good", "mission", "friend", "found", "star", "arrive", "go"]
## 걸을 때 나는 "뿅". 주인공마다 다른 악기를 다섯 높이(미디 번호)로 구워 두고, 그 행성 음악의 음에 가까운 것을 조금 옮겨 낸다.
const FEET: Array = ["haru", "bori", "nabi", "dalgrak", "kkomul", "moa"]
const STEPS: Array = [62, 68, 74, 80, 86]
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
static var _warming: Array[int] = []
static var _asked: Dictionary = {}


## 준비를 마친 효과음·환경음 작업을 거둔다.
static func finish_jobs(jobs: Array[int], leaving: bool = false) -> void:
	for index: int in range(jobs.size() - 1, -1, -1):
		if leaving or WorkerThreadPool.is_task_completed(jobs[index]):
			WorkerThreadPool.wait_for_task_completion(jobs[index])
			jobs.remove_at(index)


static func install(host: Node) -> void:
	_players.clear()
	if DisplayServer.get_name() == "headless":
		return
	_make_buses()
	for _index: int in range(PLAYERS):
		var player := AudioStreamPlayer.new()
		host.add_child(player)
		_players.append(player)
	_warming.append(WorkerThreadPool.add_task(_warm_up))
	host.tree_exiting.connect(_shut_down.bind(host.get_tree()), CONNECT_ONE_SHOT)
	_ask_files()
	host.get_tree().process_frame.connect(_collect)


static func _shut_down(tree: SceneTree) -> void:
	if tree.process_frame.is_connected(_collect):
		tree.process_frame.disconnect(_collect)
	_collect(true)
	_players.clear()
	_streams.clear()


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
	if not enabled or _players.is_empty() or not has(name):
		return
	_start(_recorded(name) if name in PLAYED else _stream(name, SOUNDS[name]), "Paper" if name in PAPER else "Field", loud, pitch)


static func has(name: String) -> bool:
	return SOUNDS.has(name) or name in PLAYED


## 정한 높이(Hz)의 맑은 음 하나. 노래를 듣고 따라 하는 놀이가 쓴다.
static func note(frequency: float, seconds: float = 0.42, loud: float = 0.42) -> void:
	if not enabled or _players.is_empty():
		return
	var key := "note|%.2f|%.2f|%.2f" % [frequency, seconds, loud]
	_start(_stream(key, [{"from": frequency, "long": seconds, "loud": loud, "fade": 3.2, "tones": [[1.0, 1.0], [2.0, 0.28], [3.0, 0.1]]}]), "Field", 1.0, 1.0)


## 행성 오르골의 한 음. voice: 물건의 악기(home_things.gd), degree: 그 행성의 으뜸음에서 다섯음계로 몇 칸 위인가
static func pluck(voice_: String, degree: int, loud: float = 1.0) -> void:
	if not enabled or _players.is_empty():
		return
	const FIVE: Array = [0, 2, 4, 7, 9]
	var midi := 48 + posmod(_root, 12) + int(FIVE[degree % 5]) + 12 * (degree / 5)
	var hertz := 440.0 * pow(2.0, (midi - 69) / 12.0)
	var made: Dictionary = {
		"bell": {"long": 1.3, "loud": 0.36, "fade": 3.4, "tones": BELL}, "wood": {"long": 0.42, "loud": 0.6, "fade": 5.0, "tones": WOOD},
		"glass": {"long": 0.9, "loud": 0.34, "fade": 4.4, "tones": GLASS}, "round": {"long": 0.7, "loud": 0.5, "attack": 0.02, "fade": 2.6, "tones": ROUND},
		"pluck": {"long": 0.6, "loud": 0.46, "fade": 4.8, "tones": [[1.0, 1.0], [2.0, 0.5], [3.0, 0.28], [4.0, 0.12]]},
		"drum": {"to": hertz * 0.25, "long": 0.3, "loud": 0.8, "fade": 4.0, "tones": [[1.0, 1.0], [1.59, 0.3]]},
	}[voice_]
	made["from"] = hertz * (0.5 if voice_ == "drum" else 1.0)
	_start(_stream("home|%s|%d" % [voice_, midi], [made]), "Field", loud, 1.0)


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
	var left := 1.0 if _paces % 2 == 0 else 0.84
	var near := step_near(pitch)
	_start(_recorded(foot_name(who, near)), "Field", 0.3 * loud * left, pow(2.0, (pitch - near) / 12.0))
	if GROUNDS.has(ground):
		_start(_stream("ground|%s" % ground, GROUNDS[ground]), "Field", 0.42 * loud * left, randf_range(0.92, 1.1))


## 구워 둔 다섯 높이 가운데 가장 가까운 것.
static func step_near(pitch: int) -> int:
	var best: int = STEPS[0]
	for step: int in STEPS:
		if absi(step - pitch) < absi(best - pitch):
			best = step
	return best


static func foot_name(who: String, step: int) -> String:
	return "foot_%s_%d" % [who if who in FEET else "haru", step]


static func _recorded(name: String) -> AudioStreamWAV:
	_lock.lock()
	var kept: AudioStreamWAV = _streams.get(name)
	_lock.unlock()
	if kept != null:
		return kept
	var path := FOLDER + name + ".wav"
	var read: AudioStreamWAV
	if _asked.has(name):
		_asked.erase(name)
		read = ResourceLoader.load_threaded_get(path)
	else:
		read = load(path)
	_lock.lock()
	_streams[name] = read
	_lock.unlock()
	return read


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
	for ground: String in GROUNDS:
		_stream("ground|%s" % ground, GROUNDS[ground])


## 소리 파일을 읽는 일은 엔진에 맡긴다. 직접 만든 일꾼은 합성만 한다.
static func _ask_files() -> void:
	var names := PLAYED.duplicate()
	for who: String in FEET:
		for step: int in STEPS:
			names.append(foot_name(who, step))
	for name: String in names:
		var path := FOLDER + name + ".wav"
		if not has_stream(name) and not _asked.has(name) and ResourceLoader.load_threaded_request(path) == OK:
			_asked[name] = path


## 먼저 쓰는 소리는 _recorded 에서 바로 받고 나머지는 다 읽었을 때만 거둔다.
static func _collect(leaving: bool = false) -> void:
	finish_jobs(_warming, leaving)
	for name: String in _asked.keys():
		if leaving or ResourceLoader.load_threaded_get_status(_asked[name]) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_recorded(name)
	if not leaving and _warming.is_empty() and _asked.is_empty():
		(Engine.get_main_loop() as SceneTree).process_frame.disconnect(_collect)
