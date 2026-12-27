extends Node
## 배경 음악. 소리 파일 없이, 세계마다 다른 음계·빠르기·악기 소리로 그 자리에서 짓는다.
## 악기 소리는 한 번 셈해 두고 음높이만 바꿔 쓴다. 곡은 세계 이름에서 정해지므로 언제 가도 같은 곡이다.

const Settings := preload("res://src/ui/settings.gd")
const Looks := preload("res://scenes/surface/world_looks.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Beat := preload("res://src/ui/beat.gd")

const RATE := 22050
const PLAYERS := 14
const BASE_NOTE := 60          ## 악기 소리를 만들어 두는 음(가온 도)
const SPACE := {"root": 48, "scale": [0, 2, 4, 6, 7, 11], "tempo": 52, "voice": "glass"}

var _players: Array = []
var _samples: Dictionary = {}
var _next := 0
var _tune: Dictionary = {}
var _melody: Array = []        ## 32칸(8분음표). [음계 번호, 세기] 또는 빈 배열
var _bass: Array = []
var _clock := 0.0
var _step := 0
var _loops := 0
var _volume := 0.0
var _wanted := 1.0
var _key := ""
var _score: Array = []         ## 장면에 맞춰 적어 둔 곡(perform)


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	for _index: int in range(PLAYERS):
		var player := AudioStreamPlayer.new()
		player.bus = "Music"
		add_child(player)
		_players.append(player)


func play_world(key: String) -> void:
	if key == _key or _players.is_empty():
		return
	_key = key
	_tune = SPACE if key == "space" else Looks.of(key)["tune"]
	_compose(hash(key))
	Sfx.set_scale(int(_tune["root"]), _tune["scale"])
	_step = 0
	_loops = 0
	_clock = -1.2
	_ready_voices([_tune["voice"], "bass"])


func _ready_voices(voices: Array) -> void:
	for voice: String in voices:
		if not _samples.has(voice):
			_samples[voice] = null
			WorkerThreadPool.add_task(_render_voice.bind(voice))


## 장면이 이끄는 곡을 적어 둔 대로 친다. 장면마다 지금이 몇 초인지(at) 알려 주면 그때까지의 음을 울린다.
## score: 8분음표마다 [[악기, 음(MIDI), 세기], …]
func perform(key: String, score: Array, tempo: float, at: float) -> void:
	if key != _key:
		_key = key
		_tune = {}
		_score = score
		_step = 0
		var voices: Dictionary = {}
		for step: Array in score:
			for sound: Array in step:
				voices[sound[0]] = true
		_ready_voices(voices.keys())
	var beat := 30.0 / tempo
	Beat.set_now(maxf(at, 0.0) / beat * 0.5, tempo)
	while _step < _score.size() and _step * beat <= at:
		if at - _step * beat < beat:           # 건너뛴 음은 몰아서 치지 않는다
			for sound: Array in _score[_step]:
				_sound(sound[0], sound[1], sound[2])
		_step += 1


## 박자를 듣는 놀이처럼 음악이 방해될 때 줄인다.
func hush(on: bool) -> void:
	_wanted = 0.0 if on else 1.0


## 네 마디 가락 둘(가·나)을 만들고 가-가′-나-가 로 엮는다.
func _compose(seed: int) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = seed
	var count: int = (_tune["scale"] as Array).size()
	var chords: Array = [0, [3, 4, 5][random.randi() % 3] % count, [1, 2][random.randi() % 2], [4, 3][random.randi() % 2] % count]
	var make := func(chord: int, start: int) -> Array:
		var bar: Array = []
		var at := chord + start
		for index: int in range(8):
			var strong := index % 4 == 0
			var chance := 0.92 if strong else (0.55 if index % 2 == 0 else 0.26)
			if random.randf() < chance:
				at = clampi(at + [-2, -1, -1, 1, 1, 2][random.randi() % 6], 0, count * 2 - 1)
				if strong and random.randf() < 0.6:
					at = chord + (count if random.randf() < 0.4 else 0)
				bar.append([at, 1.0 if strong else 0.72])
			else:
				bar.append([])
		return bar
	var first: Array = make.call(chords[0], 2)
	var second: Array = make.call(chords[2], 3)
	var turn: Array = make.call(chords[3], 1)
	var varied: Array = first.duplicate(true)
	varied[6] = [chords[1] + 1, 0.7]
	varied[7] = []
	_melody = first + varied + second + turn
	_bass = []
	for bar: int in range(4):
		for index: int in range(8):
			_bass.append([chords[bar], 0.9] if index == 0 else ([chords[bar] + 2, 0.5] if index == 4 else []))


func _process(delta: float) -> void:
	var goal := _wanted if int(Settings.value("music")) > 0 else 0.0
	_volume = move_toward(_volume, goal, delta * 0.8)
	if _tune.is_empty():
		return
	# 소리를 꺼도 박자는 흐른다. 춤추는 이웃들이 이 박에 맞춘다.
	_clock += delta
	var beat := 30.0 / float(_tune["tempo"])
	Beat.set_now((_loops * _melody.size() + _step - 1 + _clock / beat) * 0.5, float(_tune["tempo"]))
	if _clock < beat:
		return
	_clock = minf(_clock - beat, beat * 0.5)
	# 네 번 되풀이한 뒤에는 한 바퀴 쉰다. 오래 들어도 지치지 않게.
	var resting := _loops % 5 == 4
	if not resting and _volume > 0.001:
		var tune: Array = _melody[_step]
		if not tune.is_empty() and not (_loops % 5 == 2 and _step % 8 > 4):
			_sound(_tune["voice"], _pitch(tune[0]) + (12 if _loops % 5 == 3 and _step >= 16 else 0), float(tune[1]) * 0.34)
	var low: Array = _bass[_step]
	if not low.is_empty() and _volume > 0.001:
		_sound("bass", _pitch(low[0]) - 12, float(low[1]) * (0.30 if not resting else 0.2))
	_step += 1
	if _step >= _melody.size():
		_step = 0
		_loops += 1


func _pitch(degree: int) -> int:
	var scale: Array = _tune["scale"]
	return int(_tune["root"]) + int(scale[degree % scale.size()]) + 12 * int(degree / scale.size())


func _sound(voice: String, note: int, loud: float) -> void:
	var sample: Variant = _samples.get(voice)
	if sample == null:
		return
	var player: AudioStreamPlayer = _players[_next % _players.size()]
	_next += 1
	player.stream = sample
	player.pitch_scale = pow(2.0, (note - BASE_NOTE) / 12.0)
	player.volume_db = linear_to_db(maxf(loud * _volume * 0.5, 0.0001))
	player.play()


# ───────────────────────── 악기 소리 ─────────────────────────

func _render_voice(voice: String) -> void:
	_keep_voice.call_deferred(voice, voice_bytes(voice))


static func voice_bytes(voice: String) -> PackedByteArray:
	var seconds := {"bass": 1.6, "glass": 2.6, "flute": 1.3, "bubble": 0.5, "anvil": 1.4}.get(voice, 1.9) as float
	var count := int(seconds * RATE)
	var tone := 440.0 * pow(2.0, (BASE_NOTE - 69) / 12.0)
	var wave := PackedFloat32Array()
	wave.resize(count)
	var random := RandomNumberGenerator.new()
	random.seed = 11
	if voice == "pluck" or voice == "reverse":
		# 뜯는 줄: 잡음 한 토막을 돌리며 조금씩 무디게 한다.
		var length := int(RATE / tone)
		var ring := PackedFloat32Array()
		ring.resize(length)
		for index: int in range(length):
			ring[index] = random.randf_range(-1.0, 1.0)
		for _pass: int in range(3):
			for index: int in range(length):
				ring[index] = (ring[index] + ring[(index + 1) % length]) * 0.5
		var at := 0
		for index: int in range(count):
			var value := ring[at]
			wave[index] = value * 1.8
			ring[at] = (value + ring[(at + 1) % length]) * 0.4985
			at = (at + 1) % length
		if voice == "reverse":
			wave.reverse()
	else:
		var parts: Array = []      # [배음, 세기, 사라지는 빠르기]
		var attack := 0.004
		match voice:
			"bell": parts = [[1.0, 1.0, 2.6], [2.0, 0.42, 3.8], [3.01, 0.2, 5.5], [5.4, 0.12, 9.0]]
			"musicbox": parts = [[1.0, 0.9, 3.0], [2.0, 0.2, 4.5], [4.0, 0.36, 6.0], [6.8, 0.14, 12.0]]
			"glass":
				parts = [[1.0, 1.0, 1.1], [2.0, 0.16, 1.6], [2.99, 0.1, 2.4]]
				attack = 0.16
			"flute":
				parts = [[1.0, 1.0, 1.4], [2.0, 0.28, 2.0], [3.0, 0.09, 2.6]]
				attack = 0.07
			"anvil": parts = [[1.0, 0.8, 4.0], [2.76, 0.5, 6.0], [5.4, 0.3, 9.0], [8.9, 0.16, 14.0]]
			"bubble": parts = [[1.0, 1.0, 7.0], [2.0, 0.15, 10.0]]
			_:
				parts = [[1.0, 1.0, 2.4], [2.0, 0.3, 3.4], [3.0, 0.08, 5.0]]
				attack = 0.012
		for part: Array in parts:
			var turn := 0.0
			for index: int in range(count):
				var time := float(index) / RATE
				var bend := 1.0
				if voice == "bubble":
					bend = 0.72 + 0.28 * minf(time / 0.07, 1.0)
				elif voice == "flute":
					bend = 1.0 + 0.004 * sin(TAU * 5.0 * time) * minf(time * 3.0, 1.0)
				turn += TAU * tone * float(part[0]) * bend / RATE
				wave[index] += sin(turn) * float(part[1]) * exp(-time * float(part[2])) * minf(time / attack, 1.0)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for index: int in range(count):
		var tail := minf(float(count - index) / (0.05 * RATE), 1.0)
		bytes.encode_s16(index * 2, int(clampf(wave[index] * 0.55 * tail, -1.0, 1.0) * 32000.0))
	return bytes


func _keep_voice(voice: String, bytes: PackedByteArray) -> void:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = bytes
	_samples[voice] = stream
