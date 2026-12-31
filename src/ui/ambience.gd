extends Node
## 곳마다의 배경 소리. 바람·물결처럼 이어지는 소리 하나 위에, 새소리나 물방울 같은 짧은 소리가 가끔 얹힌다.
## 이어지는 소리는 뒤에서 짓고, 다 지어지면 천천히 커진다. 들릴 듯 말 듯 작게 깐다.
##
## 공기가 없는 곳(달, 수성, 유로파, 토성 고리)에는 바람이 없다. 헬멧 속 공기 소리와 무전만 들린다.

const Synth := preload("res://src/ui/synth.gd")
const Sfx := preload("res://src/ui/sfx.gd")

const Exo := preload("res://src/catalog/exo_catalog.gd")
const Own := preload("res://src/content/own_world.gd")
const BED_LONG := 9.0
const BED_BLEND := 1.5

const BEDS := {
	"breeze": [{"noise": "low", "from": 420.0, "loud": 0.9, "wobble": [0.11, 0.35], "throb": [0.23, 0.6]}, {"noise": "band", "from": 1300.0, "ring": 0.25, "loud": 0.18, "throb": [0.34, 0.9]}],
	"gale": [{"noise": "band", "from": 520.0, "ring": 0.8, "loud": 1.0, "wobble": [0.19, 0.45], "throb": [0.31, 0.6]}, {"noise": "low", "from": 260.0, "loud": 0.8, "throb": [0.21, 0.5]}],
	"snowwind": [{"noise": "band", "from": 760.0, "ring": 0.7, "loud": 0.7, "wobble": [0.12, 0.4], "throb": [0.17, 0.8]}, {"noise": "high", "from": 3200.0, "loud": 0.03, "throb": [0.27, 0.9]}],
	"waves": [{"noise": "low", "from": 720.0, "loud": 1.0, "wobble": [0.2222, 0.35], "throb": [0.2222, 0.92]}, {"noise": "high", "from": 2300.0, "loud": 0.05, "throb": [0.2222, 1.0]}, {"noise": "low", "from": 180.0, "loud": 0.5}],
	"leaves": [{"noise": "high", "from": 2600.0, "loud": 0.09, "throb": [0.33, 0.9]}, {"noise": "low", "from": 380.0, "loud": 0.5, "throb": [0.23, 0.6]}],
	"helmet": [{"noise": "band", "from": 900.0, "ring": 0.1, "loud": 0.34, "throb": [0.2222, 0.95]}, {"noise": "low", "from": 240.0, "loud": 0.35}, {"from": 118.0, "loud": 0.05, "tones": [[1.0, 1.0], [2.0, 0.5]]}],
	"cabin": [{"from": 58.0, "loud": 0.12, "tones": [[1.0, 1.0], [2.0, 0.6], [3.01, 0.25]], "throb": [0.2222, 0.4]}, {"noise": "low", "from": 320.0, "loud": 0.5}],
	"under": [{"noise": "low", "from": 170.0, "loud": 1.0, "throb": [0.1111, 0.6]}, {"from": 73.4, "loud": 0.1, "tones": [[1.0, 1.0], [1.5, 0.4]], "throb": [0.1111, 0.8]}],
	"lava": [{"noise": "low", "from": 150.0, "loud": 1.0, "throb": [0.44, 0.5]}, {"noise": "band", "from": 420.0, "ring": 0.4, "loud": 0.4, "throb": [1.7, 0.8]}],
	"static": [{"noise": "band", "from": 2600.0, "ring": 0.1, "loud": 0.22, "throb": [0.33, 0.7]}, {"noise": "low", "from": 360.0, "loud": 0.4}],
	"breath": [{"noise": "low", "from": 380.0, "loud": 1.0, "wobble": [0.1111, 0.5], "throb": [0.1111, 0.96]}, {"noise": "band", "from": 900.0, "ring": 0.2, "loud": 0.18, "throb": [0.1111, 0.98]}],
	"room": [{"noise": "low", "from": 260.0, "loud": 0.5}, {"from": 98.0, "loud": 0.03, "tones": [[1.0, 1.0], [2.0, 0.5]]}],
}

const CALLS := {
	"bird": [{"from": 2500.0, "to": 3500.0, "long": 0.07, "loud": 0.4, "tones": [[1.0, 1.0]], "fade": 1.0}, {"from": 3300.0, "to": 2600.0, "at": 0.11, "long": 0.08, "loud": 0.4, "tones": [[1.0, 1.0]], "fade": 1.0},
			{"from": 2700.0, "to": 3700.0, "at": 0.24, "long": 0.1, "loud": 0.36, "tones": [[1.0, 1.0]], "fade": 1.0}],
	"dove": [{"from": 520.0, "to": 590.0, "long": 0.22, "loud": 0.4, "swell": true, "tones": [[1.0, 1.0], [2.0, 0.1]]}, {"from": 600.0, "to": 520.0, "at": 0.3, "long": 0.5, "loud": 0.4, "swell": true, "tones": [[1.0, 1.0], [2.0, 0.1]]}],
	"backbird": [{"from": 3500.0, "to": 2400.0, "long": 0.18, "loud": 0.4, "attack": 0.15, "fade": 0.0, "tones": [[1.0, 1.0]]}, {"from": 2300.0, "to": 3100.0, "at": 0.22, "long": 0.16, "loud": 0.4, "attack": 0.14, "fade": 0.0, "tones": [[1.0, 1.0]]}],
	"magpie": [{"from": 1500.0, "to": 1250.0, "long": 0.09, "loud": 0.34, "tones": [[1.0, 1.0], [2.0, 0.6], [3.0, 0.4]], "wobble": [60.0, 0.12]}, {"from": 1500.0, "to": 1200.0, "at": 0.15, "long": 0.1, "loud": 0.34, "tones": [[1.0, 1.0], [2.0, 0.6], [3.0, 0.4]], "wobble": [60.0, 0.12]}],
	"cricket": [{"from": 4100.0, "long": 0.42, "loud": 0.3, "swell": true, "throb": [31.0, 1.0], "tones": [[1.0, 1.0]]}],
	"owl": [{"from": 392.0, "to": 370.0, "long": 0.2, "loud": 0.4, "swell": true, "tones": [[1.0, 1.0], [2.0, 0.12]]}, {"from": 392.0, "to": 360.0, "at": 0.4, "long": 0.55, "loud": 0.42, "swell": true, "tones": [[1.0, 1.0], [2.0, 0.12]]}],
	"frog": [{"from": 260.0, "to": 330.0, "long": 0.16, "loud": 0.5, "throb": [44.0, 0.8], "tones": [[1.0, 1.0], [2.0, 0.6], [3.0, 0.3]]}, {"from": 260.0, "to": 340.0, "at": 0.24, "long": 0.16, "loud": 0.5, "throb": [44.0, 0.8], "tones": [[1.0, 1.0], [2.0, 0.6], [3.0, 0.3]]}],
	"drip": [{"from": 720.0, "to": 1650.0, "bend": 0.5, "long": 0.06, "loud": 0.42, "tones": [[1.0, 1.0], [2.0, 0.16]]}],
	"bubble": [{"from": 260.0, "to": 760.0, "bend": 0.7, "long": 0.09, "loud": 0.5, "tones": [[1.0, 1.0], [2.0, 0.16]]}, {"from": 340.0, "to": 900.0, "bend": 0.7, "at": 0.12, "long": 0.07, "loud": 0.36, "tones": [[1.0, 1.0], [2.0, 0.16]]}],
	"plop": [{"from": 120.0, "to": 300.0, "bend": 0.6, "long": 0.16, "loud": 0.8, "tones": [[1.0, 1.0], [2.0, 0.3]]}],
	"whale": [{"from": 220.0, "to": 330.0, "bend": 1.6, "long": 1.6, "loud": 0.4, "swell": true, "tones": [[1.0, 1.0], [2.0, 0.2]], "wobble": [4.5, 0.02]}, {"from": 330.0, "to": 180.0, "at": 1.4, "long": 1.6, "loud": 0.36, "swell": true, "tones": [[1.0, 1.0], [2.0, 0.2]], "wobble": [4.5, 0.02]}],
	"glint": [{"from": 2637.0, "long": 0.9, "loud": 0.22, "fade": 5.0, "tones": [[1.0, 1.0], [2.76, 0.3]]}, {"from": 3322.0, "at": 0.12, "long": 0.9, "loud": 0.16, "fade": 5.0, "tones": [[1.0, 1.0], [2.76, 0.3]]}],
	"chime": [{"from": 1046.5, "long": 1.4, "loud": 0.24, "fade": 5.0, "tones": [[1.0, 1.0], [2.76, 0.3]]}, {"from": 1318.5, "at": 0.21, "long": 1.4, "loud": 0.22, "fade": 5.0, "tones": [[1.0, 1.0], [2.76, 0.3]]}, {"from": 1174.7, "at": 0.55, "long": 1.4, "loud": 0.2, "fade": 5.0, "tones": [[1.0, 1.0], [2.76, 0.3]]}],
	"clink": [{"from": 1700.0, "long": 0.3, "loud": 0.3, "fade": 6.0, "tones": [[1.0, 1.0], [1.51, 0.6], [2.7, 0.3]]}, {"from": 1700.0, "at": 0.28, "long": 0.3, "loud": 0.3, "fade": 6.0, "tones": [[1.0, 1.0], [1.51, 0.6], [2.7, 0.3]]}],
	"cowbell": [{"from": 560.0, "long": 0.4, "loud": 0.34, "fade": 5.0, "tones": [[1.0, 1.0], [1.48, 0.7], [2.7, 0.25]]}, {"from": 560.0, "at": 0.3, "long": 0.4, "loud": 0.24, "fade": 5.0, "tones": [[1.0, 1.0], [1.48, 0.7], [2.7, 0.25]]}],
	"drum": [{"from": 120.0, "to": 68.0, "long": 0.3, "loud": 0.9, "fade": 4.0}, {"from": 120.0, "to": 68.0, "at": 0.42, "long": 0.3, "loud": 0.9, "fade": 4.0}, {"from": 150.0, "to": 84.0, "at": 0.63, "long": 0.24, "loud": 0.7, "fade": 4.0}],
	"clack": [{"from": 300.0, "long": 0.07, "loud": 0.5, "fade": 5.0, "tones": [[1.0, 1.0], [3.9, 0.3]]}, {"noise": "band", "from": 1500.0, "to": 2600.0, "at": 0.12, "long": 0.3, "loud": 0.3, "swell": true}, {"from": 260.0, "at": 0.46, "long": 0.07, "loud": 0.5, "fade": 5.0, "tones": [[1.0, 1.0], [3.9, 0.3]]}],
	"horn": [{"from": 110.0, "to": 104.0, "long": 1.9, "loud": 0.5, "swell": true, "tones": [[1.0, 1.0], [2.0, 0.7], [3.0, 0.45], [4.0, 0.2]]}],
	"crackle": [{"noise": "band", "from": 2600.0, "long": 0.012, "loud": 1.0}, {"noise": "band", "from": 1700.0, "at": 0.07, "long": 0.016, "loud": 0.9}, {"noise": "band", "from": 3000.0, "at": 0.1, "long": 0.01, "loud": 0.8}, {"noise": "band", "from": 2000.0, "at": 0.24, "long": 0.014, "loud": 0.9}],
	"page": [{"noise": "band", "from": 1500.0, "to": 3600.0, "long": 0.34, "loud": 0.6, "swell": true}],
	"clock": [{"from": 1500.0, "long": 0.03, "loud": 0.4, "fade": 6.0, "tones": [[1.0, 1.0], [2.7, 0.3]]}, {"from": 1050.0, "at": 1.0, "long": 0.03, "loud": 0.4, "fade": 6.0, "tones": [[1.0, 1.0], [2.7, 0.3]]}],
	"radio": [{"noise": "band", "from": 2000.0, "long": 0.5, "loud": 0.3, "fade": 0.6}, {"from": 900.0, "at": 0.08, "long": 0.09, "loud": 0.2, "fade": 0.0, "tones": [[1.0, 1.0], [3.0, 0.2]]}, {"from": 1200.0, "at": 0.24, "long": 0.12, "loud": 0.2, "fade": 0.0, "tones": [[1.0, 1.0], [3.0, 0.2]]}],
	"signal": [{"from": 740.0, "long": 0.11, "loud": 0.3, "fade": 0.4, "tones": [[1.0, 1.0]]}, {"from": 740.0, "at": 0.2, "long": 0.11, "loud": 0.3, "fade": 0.4, "tones": [[1.0, 1.0]]}, {"from": 988.0, "at": 0.4, "long": 0.3, "loud": 0.3, "fade": 1.0, "tones": [[1.0, 1.0]]}],
	"snore": [{"noise": "low", "from": 240.0, "to": 520.0, "long": 0.9, "loud": 0.8, "swell": true, "throb": [27.0, 0.7]}, {"from": 900.0, "to": 620.0, "at": 1.1, "long": 0.7, "loud": 0.12, "swell": true, "tones": [[1.0, 1.0]]}],
	"whistle": [{"from": 880.0, "to": 1174.0, "long": 0.5, "loud": 0.22, "swell": true, "tones": [[1.0, 1.0], [2.0, 0.1]], "wobble": [6.0, 0.012]}, {"from": 1174.0, "to": 987.0, "at": 0.45, "long": 0.8, "loud": 0.22, "swell": true, "tones": [[1.0, 1.0], [2.0, 0.1]], "wobble": [6.0, 0.012]}],
	"howl": [{"from": 420.0, "to": 640.0, "bend": 0.5, "long": 1.1, "loud": 0.26, "swell": true, "tones": [[1.0, 1.0], [2.0, 0.24]], "wobble": [5.0, 0.012]}],
}

## 곳마다 [이어지는 소리, 크기], [[짧은 소리, 평균 몇 초마다, 크기], …], 발밑
const PLACES := {
	"sol.earth": ["breeze", 0.5, [["bird", 5.0, 0.34], ["dove", 13.0, 0.3]], "grass"],
	"sol.earth.moon": ["helmet", 0.5, [["radio", 17.0, 0.3]], "dust"],
	"sol.mars": ["gale", 0.4, [["clink", 7.0, 0.22]], "sand"],
	"sol.venus": ["breeze", 0.5, [["backbird", 5.0, 0.3]], "jelly"],
	"sol.mercury": ["helmet", 0.5, [["radio", 15.0, 0.3]], "stone"],
	"sol.jupiter": ["gale", 0.4, [["chime", 9.0, 0.3]], "cloud"],
	"sol.jupiter.io": ["lava", 0.6, [["plop", 2.6, 0.45], ["bubble", 4.0, 0.3]], "crisp"],
	"sol.jupiter.europa": ["under", 0.7, [["bubble", 3.4, 0.34], ["whale", 16.0, 0.34]], "glass"],
	"sol.saturn": ["helmet", 0.45, [["glint", 4.0, 0.34]], "glass"],
	"sol.saturn.titan": ["breeze", 0.6, [["drip", 1.8, 0.3]], "water"],
	"sol.uranus": ["breath", 0.45, [["snore", 9.0, 0.36]], "cloth"],
	"sol.neptune": ["gale", 0.7, [["whistle", 9.0, 0.3]], "wood"],
	"sol.pluto": ["snowwind", 0.35, [["glint", 7.0, 0.3]], "snow"],
	"proxima.b": ["leaves", 0.6, [["cricket", 4.0, 0.22], ["drip", 5.0, 0.26]], "grass"],
	"sirius.isle": ["breeze", 0.5, [["drum", 6.0, 0.4], ["howl", 17.0, 0.26]], "grass"],
	"tauceti.isle": ["static", 0.5, [["signal", 8.0, 0.3]], "sand"],
	"altair.isle": ["leaves", 0.6, [["cricket", 3.4, 0.2], ["cowbell", 7.0, 0.3], ["magpie", 11.0, 0.26]], "grass"],
	"vega.isle": ["breeze", 0.35, [["clack", 2.4, 0.26]], "cloth"],
	"trappist1.e": ["waves", 0.55, [["chime", 8.0, 0.3]], "wood"],
	"kepler16.moon": ["leaves", 0.3, [["cricket", 1.7, 0.2], ["owl", 14.0, 0.3]], "wood"],
	"pleiades.isle": ["breeze", 0.35, [["drip", 2.2, 0.28], ["frog", 6.0, 0.26]], "water"],
	"polaris.isle": ["snowwind", 0.5, [["crackle", 1.6, 0.24], ["chime", 15.0, 0.22]], "snow"],
	"betelgeuse.isle": ["breath", 0.6, [["crackle", 1.9, 0.22]], "cloud"],
	"psr1257.c": ["waves", 0.65, [["horn", 14.0, 0.34]], "stone"],
	"maker.desk": ["room", 0.4, [["clock", 2.4, 0.12], ["page", 5.0, 0.3]], "paper"],
	"andromeda.library": ["room", 0.4, [["clock", 2.0, 0.16], ["page", 7.0, 0.3]], "paper"],
	"space": ["cabin", 0.4, [["radio", 26.0, 0.14]], ""],
}
## 진짜 외계행성은 날씨마다
const FAR := {
	"lava": ["lava", 0.6, [["plop", 3.0, 0.4], ["crackle", 3.4, 0.2]], "stone"], "scorched": ["helmet", 0.45, [["crackle", 5.0, 0.18]], "stone"],
	"desert": ["gale", 0.4, [["whistle", 14.0, 0.2]], "sand"], "dry": ["breeze", 0.5, [["cricket", 5.0, 0.18]], "grass"], "meadow": ["leaves", 0.5, [["drip", 4.0, 0.24], ["frog", 9.0, 0.24]], "grass"],
	"eyeball": ["leaves", 0.45, [["owl", 12.0, 0.3], ["cricket", 3.4, 0.18]], "grass"], "frost": ["snowwind", 0.45, [["glint", 7.0, 0.28]], "snow"], "ice": ["helmet", 0.4, [["glint", 5.0, 0.3]], "glass"],
	"sea_ice": ["waves", 0.5, [["glint", 7.0, 0.26]], "wood"], "sea_steam": ["waves", 0.45, [["bubble", 3.0, 0.32]], "wood"], "sea_mist": ["waves", 0.5, [["drip", 3.0, 0.26], ["whale", 19.0, 0.26]], "wood"],
	"cloud_fire": ["gale", 0.55, [["crackle", 2.6, 0.2]], "cloud"], "cloud_ember": ["gale", 0.45, [["chime", 11.0, 0.26]], "cloud"], "cloud_dusk": ["breeze", 0.55, [["whistle", 12.0, 0.22]], "cloud"],
	"cloud_white": ["breeze", 0.5, [["chime", 8.0, 0.26]], "cloud"], "cloud_cream": ["breeze", 0.5, [["chime", 9.0, 0.28]], "cloud"], "cloud_blue": ["gale", 0.6, [["whistle", 9.0, 0.24]], "cloud"],
	"pebble": ["helmet", 0.45, [["clink", 8.0, 0.2]], "stone"], "ash": ["static", 0.4, [["signal", 9.0, 0.26]], "stone"],
}
const QUIET: Array = ["breeze", 0.4, [], "grass"]

var _beds: Array = []          ## 번갈아 쓰는 재생기 둘
var _singer: Array = []
var _on := 0
var _key := ""
var _place: Array = QUIET
var _waits: Array = []
var _goal := 0.0
var _hushed := false
var _jobs: Array[int] = []


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	for _index: int in range(2):
		var player := AudioStreamPlayer.new()
		player.bus = "Air"
		player.volume_db = -60.0
		add_child(player)
		_beds.append(player)
	for _index: int in range(4):
		var player := AudioStreamPlayer.new()
		player.bus = "Air"
		add_child(player)
		_singer.append(player)


static func of(place: String) -> Array:
	if place == Own.PLANET:
		return FAR.get(Own.climate(Own.now()), QUIET)
	if Exo.has(place):
		return FAR.get(Exo.traits(place).get("climate", ""), QUIET)
	return PLACES.get(place, QUIET)


## 발밑의 결. 걸음 소리가 쓴다.
static func ground(place: String) -> String:
	return of(place)[3]


func play_place(place: String) -> void:
	if place == _key or _beds.is_empty():
		return
	_key = place
	_place = of(place)
	_on = 1 - _on
	_beds[_on].stop()
	_beds[_on].volume_db = -60.0
	_waits = []
	for call_: Array in _place[2]:
		_waits.append(randf_range(1.5, 2.0 + float(call_[1])))
	_jobs.append(WorkerThreadPool.add_task(_prepare.bind(place)))


func _exit_tree() -> void:
	_key = ""
	Sfx.finish_jobs(_jobs, true)


## 소리를 귀 기울여 듣는 놀이와 별 보기에서는 낮춘다.
func hush(on: bool) -> void:
	_hushed = on


static func bed_layers(name: String) -> Array:
	var layers: Array = []
	for layer: Dictionary in BEDS[name]:
		var long := layer.duplicate()
		long["long"] = BED_LONG + BED_BLEND
		long["fade"] = 0.0
		long["attack"] = 0.001
		layers.append(long)
	return layers


func _prepare(place: String) -> void:
	var plan: Array = of(place)
	var bed := Sfx.stream_of("bed|%s" % plan[0], bed_layers(plan[0]), BED_LONG, BED_BLEND)
	for call_: Array in plan[2]:
		Sfx.stream_of("call|%s" % call_[0], CALLS[call_[0]])
	_start.call_deferred(place, bed)


func _start(place: String, bed: AudioStreamWAV) -> void:
	if place != _key:
		return
	_beds[_on].stream = bed
	_beds[_on].play()


func _process(delta: float) -> void:
	if not _jobs.is_empty():
		Sfx.finish_jobs(_jobs)
	if _key.is_empty():
		return
	var loud := float(_place[1]) * (0.25 if _hushed else 1.0) if Sfx.enabled else 0.0
	for index: int in range(2):
		var player: AudioStreamPlayer = _beds[index]
		var want := loud if index == _on else 0.0
		var now := db_to_linear(player.volume_db)
		now = move_toward(now, want * 0.3, delta * 0.16)
		player.volume_db = linear_to_db(maxf(now, 0.001))
		if index != _on and now <= 0.0011 and player.playing:
			player.stop()
	if loud <= 0.0 or not _beds[_on].playing or _hushed:
		return
	for index: int in range(_waits.size()):
		_waits[index] = float(_waits[index]) - delta
		if _waits[index] > 0.0:
			continue
		var call_: Array = _place[2][index]
		var gap: float = call_[1]
		# 시계처럼 고른 소리는 늘 같은 틈으로, 나머지는 들쭉날쭉하게
		_waits[index] = gap if call_[0] == "clock" else randf_range(gap * 0.5, gap * 1.6)
		_sing(str(call_[0]), float(call_[2]))


func _sing(name: String, loud: float) -> void:
	for player: AudioStreamPlayer in _singer:
		if player.playing:
			continue
		player.stream = Sfx.stream_of("call|%s" % name, CALLS[name])
		player.pitch_scale = 1.0 if name in ["clock", "horn"] else randf_range(0.9, 1.12)
		player.volume_db = linear_to_db(loud * randf_range(0.6, 1.0) * 0.6)
		player.play()
		return
