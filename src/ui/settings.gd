extends RefCounted
## 사용자 옵션(user://settings.cfg). 게임 상태와는 별개로 저장한다.

const Sfx := preload("res://src/ui/sfx.gd")
const PATH := "user://settings.cfg"
## calm: 움직임 줄이기, easy: 놀이를 느긋하게, music: 배경음악
const DEFAULTS := {"fullscreen": false, "vsync": true, "show_help": true, "sound": true, "music": true, "calm": false, "easy": false}

static var _values: Dictionary = {}
static var _loaded := false


static func value(key: String) -> Variant:
	_ensure()
	return _values.get(key, DEFAULTS.get(key))


static func set_value(key: String, new_value: Variant) -> void:
	_ensure()
	_values[key] = new_value
	var config := ConfigFile.new()
	for name: String in _values:
		config.set_value("options", name, _values[name])
	config.save(PATH)
	apply()


static func apply() -> void:
	_ensure()
	Sfx.enabled = _values["sound"]
	if DisplayServer.get_name() == "headless":
		return
	var wanted := DisplayServer.WINDOW_MODE_FULLSCREEN if _values["fullscreen"] else DisplayServer.WINDOW_MODE_WINDOWED
	var current := DisplayServer.window_get_mode()
	if _values["fullscreen"] != (current in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]):
		DisplayServer.window_set_mode(wanted)
	DisplayServer.window_set_vsync_mode(
			DisplayServer.VSYNC_ENABLED if _values["vsync"] else DisplayServer.VSYNC_DISABLED)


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
