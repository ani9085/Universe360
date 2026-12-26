extends Node
## 이웃의 말을 소리 내어 읽는다. alien.gd 가 지은 박자(beats)대로 글자마다 소리를 낸다.

signal reached(word: int)
signal over

const Sfx := preload("res://src/ui/sfx.gd")

var _beats: Array = []
var _voice := ""
var _base := 440.0
var _lift := 1.0
var _next := 0
var _left := 0.0


## voice: [목소리, 바탕 높이(Hz), 음계], speaker 마다 목소리 높이가 조금 다르다
func play(spoken: Dictionary, voice: Array, speaker: String = "", lift: float = 1.0) -> void:
	_beats = spoken["beats"]
	_voice = voice[0]
	_base = float(voice[1])
	_lift = lift * (0.9 + fposmod(float(hash(speaker)) * 0.00137, 0.24)) if not speaker.is_empty() else lift
	_next = 0
	_left = 0.0


func stop() -> void:
	_beats = []


func busy() -> bool:
	return _next < _beats.size()


func _process(delta: float) -> void:
	if not busy():
		return
	_left -= delta
	while _left <= 0.0 and busy():
		var beat: Dictionary = _beats[_next]
		Sfx.syllable(_voice, _base * _lift * pow(2.0, float(beat["note"]) / 12.0), float(beat["loud"]))
		reached.emit(int(beat["word"]))
		_left += float(beat["rest"])
		_next += 1
	if not busy():
		over.emit()
