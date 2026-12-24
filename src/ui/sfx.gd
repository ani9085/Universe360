extends RefCounted
## 효과음. 소리 파일 없이 코드로 만든 짧은 음을 재생한다(자체 제작, 외부 자산 없음).
## Sfx.install(노드) 로 재생기를 붙인 뒤 Sfx.play("click") 처럼 쓴다. 헤드리스에서는 아무것도 하지 않는다.

const RATE := 22050
const PLAYERS := 6
# 음표 목록: [시작 주파수, 끝 주파수, 길이(초), 크기]. 주파수가 변하면 미끄러지는 소리가 난다.
const SOUNDS := {
	"click": [[740.0, 740.0, 0.045, 0.3]],
	"build": [[392.0, 392.0, 0.07, 0.45], [587.0, 587.0, 0.07, 0.45], [784.0, 784.0, 0.14, 0.45]],
	"good": [[659.0, 659.0, 0.08, 0.35], [880.0, 880.0, 0.14, 0.35]],
	"mission": [[523.0, 523.0, 0.09, 0.4], [659.0, 659.0, 0.09, 0.4], [784.0, 784.0, 0.09, 0.4], [1047.0, 1047.0, 0.24, 0.4]],
	"friend": [[880.0, 880.0, 0.09, 0.38], [1175.0, 1175.0, 0.09, 0.38], [1397.0, 1397.0, 0.2, 0.38]],
	"error": [[196.0, 150.0, 0.18, 0.4]],
	"launch": [[80.0, 340.0, 1.1, 0.45]],
	"arrive": [[784.0, 784.0, 0.1, 0.35], [988.0, 988.0, 0.1, 0.35], [1175.0, 1175.0, 0.26, 0.35]],
	"hop": [[420.0, 780.0, 0.1, 0.28]],
}

static var enabled := true
static var _players: Array = []
static var _streams: Dictionary = {}
static var _next := 0


static func install(host: Node) -> void:
	_players.clear()
	if DisplayServer.get_name() == "headless":
		return
	for _index: int in range(PLAYERS):
		var player := AudioStreamPlayer.new()
		player.volume_db = -11.0
		host.add_child(player)
		_players.append(player)


static func play(name: String) -> void:
	if not enabled or _players.is_empty() or not SOUNDS.has(name):
		return
	var player: AudioStreamPlayer = _players[_next % _players.size()]
	if not is_instance_valid(player):
		return
	_next += 1
	player.stream = _stream(name)
	player.play()


static func _stream(name: String) -> AudioStreamWAV:
	if _streams.has(name):
		return _streams[name]
	var samples := PackedFloat32Array()
	var rumble: bool = name == "launch"
	var noise := RandomNumberGenerator.new()
	noise.seed = 7
	for note: Array in SOUNDS[name]:
		var count := int(float(note[2]) * RATE)
		var phase := 0.0
		for index: int in range(count):
			var progress := float(index) / maxf(count, 1.0)
			var frequency := lerpf(float(note[0]), float(note[1]), progress)
			phase += TAU * frequency / RATE
			var attack := minf(float(index) / (0.004 * RATE), 1.0)
			var release := minf(float(count - index) / (0.012 * RATE), 1.0)
			var envelope := attack * release * (exp(-3.2 * progress) if not rumble else sin(PI * progress))
			var wave := sin(phase) + 0.28 * sin(phase * 2.0) + 0.1 * sin(phase * 3.0)
			if rumble:
				wave = wave * 0.5 + noise.randf_range(-1.0, 1.0) * 0.6
			samples.append(wave * envelope * float(note[3]))
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for index: int in range(samples.size()):
		bytes.encode_s16(index * 2, int(clampf(samples[index], -1.0, 1.0) * 32000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	stream.data = bytes
	_streams[name] = stream
	return stream
