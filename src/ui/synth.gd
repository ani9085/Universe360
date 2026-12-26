extends RefCounted
## 소리를 셈해서 만드는 곳. 층 몇 개를 포개 소리 하나를 짓는다. 소리 파일은 쓰지 않는다.
##
## 층 하나는 사전이다. 빠진 값은 기본값을 쓴다.
##   at 시작(초) · long 길이(초) · loud 크기 · attack 커지는 시간(초) · fade 사라지는 빠르기(0 = 그대로) · swell 가운데가 부푼다
##   음: from, to 높이(Hz) · bend 미끄러지는 모양(1 = 고르게, 0.4 = 빨리) · tones [[배음, 세기]…] · wobble [Hz, 깊이] · throb [Hz, 깊이]
##   바람 소리: noise "low|band|high" · from, to 거르는 높이(Hz) · ring 0(맹맹함)~1(또렷한 휘파람) · throb

const RATE := 32000
const PLAIN: Array = [[1.0, 1.0], [2.0, 0.26], [3.0, 0.08]]


## 층을 포갠 파형. seconds 를 주면 그 길이로 자르고, blend 를 주면 끝을 앞머리에 녹여 이음매 없이 되풀이되게 한다.
static func render(layers: Array, seconds: float = 0.0, blend: float = 0.0) -> PackedFloat32Array:
	var long := seconds + blend
	if seconds <= 0.0:
		for layer: Dictionary in layers:
			long = maxf(long, float(layer.get("at", 0.0)) + float(layer["long"]))
	var wave := PackedFloat32Array()
	wave.resize(int(long * RATE))
	for index: int in range(layers.size()):
		if layers[index].has("noise"):
			_blow(wave, layers[index], 7 + index * 13)
		else:
			_ring(wave, layers[index])
	if blend > 0.0:
		var size := int(seconds * RATE)
		var mix := wave.size() - size
		for index: int in range(mix):
			var t := float(index) / mix
			wave[index] = wave[index] * sqrt(t) + wave[size + index] * sqrt(1.0 - t)
		wave.resize(size)
	var top := 0.0
	for value: float in wave:
		top = maxf(top, absf(value))
	if top > 0.94:
		var down := 0.94 / top
		for index: int in range(wave.size()):
			wave[index] *= down
	return wave


static func stream(wave: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(wave.size() * 2)
	for index: int in range(wave.size()):
		bytes.encode_s16(index * 2, int(clampf(wave[index], -1.0, 1.0) * 32700.0))
	var made := AudioStreamWAV.new()
	made.format = AudioStreamWAV.FORMAT_16_BITS
	made.mix_rate = RATE
	made.stereo = false
	made.data = bytes
	if loop:
		made.loop_mode = AudioStreamWAV.LOOP_FORWARD
		made.loop_begin = 0
		made.loop_end = wave.size()
	return made


static func _ring(wave: PackedFloat32Array, layer: Dictionary) -> void:
	var start := int(float(layer.get("at", 0.0)) * RATE)
	var count := mini(int(float(layer["long"]) * RATE), wave.size() - start)
	var low: float = layer["from"]
	var high: float = layer.get("to", low)
	var bend: float = layer.get("bend", 1.0)
	var loud: float = layer.get("loud", 0.4)
	var attack := maxf(float(layer.get("attack", 0.004)) * RATE, 1.0)
	var fade: float = layer.get("fade", 3.2)
	var swell: bool = layer.get("swell", false)
	var tones: Array = layer.get("tones", PLAIN)
	var wobble: Array = layer.get("wobble", [0.0, 0.0])
	var throb: Array = layer.get("throb", [0.0, 0.0])
	var release := minf(0.012 * RATE, count * 0.25)
	var wobble_step := TAU * float(wobble[0]) / RATE
	var wobble_deep: float = wobble[1]
	var throb_step := TAU * float(throb[0]) / RATE
	var throb_deep: float = throb[1]
	var ratios := PackedFloat32Array()
	var levels := PackedFloat32Array()
	for tone: Array in tones:
		ratios.append(tone[0])
		levels.append(tone[1])
	var parts := ratios.size()
	var turn := 0.0
	var each := TAU / RATE
	var over := 1.0 / maxf(count, 1.0)
	for index: int in range(count):
		var t := index * over
		var pitch := lerpf(low, high, t if bend == 1.0 else pow(t, bend))
		if wobble_deep > 0.0:
			pitch *= 1.0 + wobble_deep * sin(wobble_step * index)
		turn += pitch * each
		var value := 0.0
		for part: int in range(parts):
			value += sin(turn * ratios[part]) * levels[part]
		var size := loud * minf(index / attack, 1.0) * minf((count - index) / release, 1.0)
		if swell:
			size *= sin(PI * t)
		elif fade > 0.0:
			size *= exp(-fade * t)
		if throb_deep > 0.0:
			size *= 1.0 - throb_deep * (0.5 + 0.5 * sin(throb_step * index))
		wave[start + index] += value * size


static func _blow(wave: PackedFloat32Array, layer: Dictionary, seed: int) -> void:
	var start := int(float(layer.get("at", 0.0)) * RATE)
	var count := mini(int(float(layer["long"]) * RATE), wave.size() - start)
	var kind: String = layer["noise"]
	var low: float = layer["from"]
	var high: float = layer.get("to", low)
	var bend: float = layer.get("bend", 1.0)
	var loud: float = layer.get("loud", 0.4)
	var attack := maxf(float(layer.get("attack", 0.003)) * RATE, 1.0)
	var fade: float = layer.get("fade", 3.2)
	var swell: bool = layer.get("swell", false)
	var dull := lerpf(1.3, 0.06, float(layer.get("ring", 0.2)))
	var throb: Array = layer.get("throb", [0.0, 0.0])
	var sway: Array = layer.get("wobble", [0.0, 0.0])
	var throb_step := TAU * float(throb[0]) / RATE
	var throb_deep: float = throb[1]
	var sway_step := TAU * float(sway[0]) / RATE
	var sway_deep: float = sway[1]
	var release := minf(0.012 * RATE, count * 0.25)
	var random := RandomNumberGenerator.new()
	random.seed = seed + int(layer.get("seed", 0))
	var a := 0.0
	var b := 0.0
	var gain := 1.0
	var over := 1.0 / maxf(count, 1.0)
	for index: int in range(count):
		var t := index * over
		if index % 32 == 0:
			var cut := lerpf(low, high, t if bend == 1.0 else pow(t, bend))
			if sway_deep > 0.0:
				cut *= 1.0 + sway_deep * sin(sway_step * index)
			gain = 2.0 * sin(PI * clampf(cut, 20.0, RATE / 6.2) / RATE)
		a += gain * b
		var rest := random.randf_range(-1.0, 1.0) - a - dull * b
		b += gain * rest
		var value := a if kind == "low" else (b * dull if kind == "band" else rest)
		var size := loud * minf(index / attack, 1.0) * minf((count - index) / release, 1.0)
		if swell:
			size *= sin(PI * t)
		elif fade > 0.0:
			size *= exp(-fade * t)
		if throb_deep > 0.0:
			size *= 1.0 - throb_deep * (0.5 + 0.5 * sin(throb_step * index))
		wave[start + index] += value * size
