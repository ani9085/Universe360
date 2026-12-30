extends RefCounted
## 사용자 옵션(user://settings.cfg). 게임 상태와는 별개로 저장한다.

const Sfx := preload("res://src/ui/sfx.gd")
const Say := preload("res://src/core/say.gd")
const Finish := preload("res://src/ui/finish.gd")
const PATH := "user://settings.cfg"
## calm: 움직임 줄이기, easy: 놀이를 느긋하게, light: 느린 컴퓨터에서 3D 그림을 가볍게
## tongue: 화면에 쓰는 말. 비어 있으면 컴퓨터의 말을 따른다
## step, step_best: 휴대폰과 태블릿이 스스로 찾은 그리기 단계와, 버겁지 않다고 알려진 가장 고운 단계(scenes/main/pace.gd)
## badge: 이름표 번호(src/content/nicknames.gd), land: 순위표에 적을 나라, ranked: 순위표에 마지막으로 올린 나라와 이름표(src/link/epic_ranks.gd 의 seal). 올린 적이 없으면 빈 글자
## city: 오늘 밤 하늘을 볼 도시(src/content/cities.gd). 이 기기에만 적어 둔다
## opened: 오프닝을 보았는가. 처음 켰을 때 한 번만 보여 주고, 다시 보는 단추는 설정에 있다
## sound, music: 소리와 음악의 크기. 0(끔)부터 4(크게)까지
const DEFAULTS := {"fullscreen": false, "vsync": true, "show_help": true, "sound": 3, "music": 3, "calm": false, "easy": false, "light": false, "tongue": "", "step": Finish.START, "step_best": 0, "badge": -1, "land": "", "ranked": "", "opened": false, "city": ""}

static var saving := true                 ## 자동 검사는 사용자의 설정 파일을 바꾸지 않는다
static var _values: Dictionary = {}
static var _loaded := false


static func value(key: String) -> Variant:
	_ensure()
	return _values.get(key, DEFAULTS.get(key))


static func set_value(key: String, new_value: Variant) -> void:
	_ensure()
	_values[key] = new_value
	_save()
	apply()


## 자동 검사가 쓰는 설정: 저장하지 않고, 이름표와 나라는 고르지 않은 채로 시작한다.
static func set_aside() -> void:
	_ensure()
	saving = false
	for key: String in ["badge", "land", "ranked", "city"]:
		_values[key] = DEFAULTS[key]


## 휴대폰이 스스로 찾은 그리기 단계. 컴퓨터에서 흉내 낼 때는 설정 파일에 남기지 않는다.
static func found_step(step: int, best: int) -> void:
	_ensure()
	_values["step"] = step
	_values["step_best"] = best
	if OS.has_feature("mobile"):
		_save()
	_apply_light(_values["light"])


static func _save() -> void:
	if not saving:
		return
	var config := ConfigFile.new()
	for name: String in _values:
		config.set_value("options", name, _values[name])
	config.save(PATH)


static func apply() -> void:
	_ensure()
	Sfx.enabled = int(_values["sound"]) > 0
	if DisplayServer.get_name() == "headless":
		return
	apply_sound()
	if OS.has_feature("mobile"):
		_apply_light(_values["light"])          # 휴대폰과 태블릿의 창은 늘 화면 전체이고, 화면 갱신에 맞추는 것도 기기가 정한다
		return
	var wanted := DisplayServer.WINDOW_MODE_FULLSCREEN if _values["fullscreen"] else DisplayServer.WINDOW_MODE_WINDOWED
	var current := DisplayServer.window_get_mode()
	if _values["fullscreen"] != (current in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]):
		DisplayServer.window_set_mode(wanted)
	DisplayServer.window_set_vsync_mode(
			DisplayServer.VSYNC_ENABLED if _values["vsync"] else DisplayServer.VSYNC_DISABLED)
	_apply_light(_values["light"])


## 화면에 쓸 말. 고른 적이 없으면 그 컴퓨터의 말로, 옮긴 글이 없는 말이면 영어로 시작한다.
static func tongue() -> String:
	var chosen: String = value("tongue")
	return chosen if not chosen.is_empty() else tongue_of(OS.get_locale())


## 기기에 정해 둔 말("zh_Hant_TW", "pt_BR")에서 화면 말을 고른다. 한자말은 번체를 쓰는 곳을 가린다. 모르는 말이면 영어로 연다.
static func tongue_of(locale: String) -> String:
	var parts := locale.replace("-", "_").get_slice("@", 0).get_slice(".", 0).split("_")
	if parts[0] == "zh":
		if "Hans" in parts:
			return "zh"
		return "tw" if ["Hant", "TW", "HK", "MO"].any(func(mark: String) -> bool: return mark in parts) else "zh"
	return parts[0] if Say.TONGUES.has(parts[0]) and parts[0] != "tw" else "en"


## 소리 길이 생긴 뒤에도 한 번 더 불러 크기를 맞춘다.
static func apply_sound() -> void:
	_ensure()
	Sfx.set_level(["Paper", "Field", "Air"], int(_values["sound"]))
	Sfx.set_level(["Music"], int(_values["music"]))


## 저장하지 않고 이번만 바꿔 본다(빠르기를 잴 때).
static func preview_light(on: bool) -> void:
	_ensure()
	_values["light"] = on
	_apply_light(on)


## 3D 화면의 배율. 화면마다 배율을 만질 때는 이 값에서 시작한다.
static func sharpness() -> float:
	return Finish.sharpness()


static func _apply_light(light: bool) -> void:
	Finish.use(light, int(_values["step"]))


static func _ensure() -> void:
	if _loaded:
		return
	_loaded = true
	_values = DEFAULTS.duplicate()
	var config := ConfigFile.new()
	if config.load(PATH) == OK:
		for name: String in DEFAULTS:
			var stored: Variant = config.get_value("options", name, DEFAULTS[name])
			if typeof(stored) == typeof(DEFAULTS[name]):
				_values[name] = stored
	# 아직 고른 적이 없으면, 내장 그래픽을 쓰는 컴퓨터에서는 가볍게 그리는 쪽으로 시작한다. 휴대폰은 스스로 단계를 찾는다.
	if not Finish.handheld() and not config.has_section_key("options", "light") and DisplayServer.get_name() != "headless":
		_values["light"] = RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU
