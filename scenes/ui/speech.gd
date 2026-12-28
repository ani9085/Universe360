extends Label
## 이웃이 하는 말. 글자가 말하는 빠르기로 나타나고, 사람마다 다른 높이로 웅얼거린다.

signal spoke(seconds: float)

const Ui := preload("res://src/ui/ui_kit.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Settings := preload("res://src/ui/settings.gd")
const Alien := preload("res://src/content/alien.gd")
const Utter := preload("res://scenes/ui/utter.gd")
const PER_SECOND := 26.0
const SUBTITLE_AFTER := 0.45      ## 이웃의 말이 이만큼(초) 들린 뒤에 번역이 따라 나온다

var _voice := 1.0
var _shown := 0.0
var _pace := PER_SECOND
var _blip := 0
var _speaker := ""
var _utter: Node
var _wait := 0.0
var _foreign := false


## 화면 도우미 Ui.para 와 같은 모양에 목소리만 더한다.
func setup(speaker: String, width: float, size_: int = 26) -> Label:
	_speaker = speaker
	_voice = 0.82 + fposmod(float(hash(speaker)) * 0.00137, 0.55)
	add_theme_font_override("font", Ui.font())
	add_theme_font_size_override("font_size", size_)
	add_theme_color_override("font_color", Ui.INK)
	add_theme_constant_override("line_spacing", int(size_ * 0.28))
	autowrap_mode = TextServer.AUTOWRAP_WORD
	visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING      # 글자가 나오는 동안 낱말이 다음 줄로 튀거나 종이가 자라지 않는다
	custom_minimum_size.x = width
	return self


func say(words: String) -> void:
	text = Ui.keep(words)
	_pace = PER_SECOND * text.length() / maxf(words.length(), 1.0)
	_shown = 0.0
	_blip = 0
	_foreign = false
	_wait = 0.0
	visible_ratio = 1.0 if Settings.value("calm") else 0.0
	spoke.emit(words.length() * 0.045 + 0.3)


## 이웃의 말로 소리 내고, 번역을 자막으로 붙인다. spoken: alien.gd 가 지은 문장
func say_in(spoken: Dictionary, how: Dictionary, words: String) -> void:
	say(words)
	_foreign = true
	_wait = 0.0 if visible_ratio >= 1.0 else SUBTITLE_AFTER
	utterer().play(spoken, how["voice"], _speaker)
	spoke.emit(Alien.seconds(spoken) + 0.2)


func utterer() -> Node:
	if _utter == null:
		_utter = Utter.new()
		add_child(_utter)
	return _utter


## 아무 말도 하지 않는다.
func hush() -> void:
	if _utter != null:
		_utter.stop()
	text = ""
	visible_ratio = 1.0


func _process(delta: float) -> void:
	if visible_ratio >= 1.0:
		return
	if _wait > 0.0:
		_wait -= delta
		return
	_shown += delta * _pace
	var count := text.length()
	visible_characters = mini(int(_shown), count)
	if int(_shown) >= count:
		visible_ratio = 1.0
	if not _foreign and int(_shown / _pace * 10.0) > _blip:
		_blip = int(_shown / _pace * 10.0)
		var letter := text.unicode_at(clampi(int(_shown), 0, count - 1))
		if letter > 32:
			Sfx.voice(_voice * (1.0 + float(letter % 7) * 0.045))
