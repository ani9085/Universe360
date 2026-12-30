extends Node
## 배경 음악. 진짜 악기를 녹음한 음들로 지어 구워 둔 곡(tools/music → assets/music)을 세계마다 하나씩 튼다.
## 곡의 박을 Beat 에 알려 주어 춤추는 이웃들이 발을 맞춘다. 소리를 꺼도 박은 흐른다.

const Settings := preload("res://src/ui/settings.gd")
const Looks := preload("res://scenes/surface/world_looks.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Beat := preload("res://src/ui/beat.gd")

const TABLE := "res://data/music.json"
const FOLDER := "res://assets/music/"
const SPACE := {"root": 48, "scale": [0, 2, 4, 6, 7, 11], "tempo": 52}
const TITLE := {"root": 60, "scale": [0, 2, 4, 7, 9], "tempo": 80}

const LEVEL := -4.0            ## 구운 곡을 얼마나 키워 트는지(dB)
const RISE := 0.9              ## 새 곡이 들어오는 빠르기(1초에)
const FALL := 0.7              ## 앞 곡이 물러나는 빠르기
const REST := 0.5              ## 세 바퀴마다 한 바퀴는 이만큼 여리게. 오래 들어도 지치지 않게
const SLIP := 0.15             ## 장면과 곡이 이만큼(초) 어긋나면 곡을 맞춘다

static var _songs: Dictionary = {}

var _player: AudioStreamPlayer       ## 지금 곡
var _leaving: AudioStreamPlayer      ## 물러나는 곡
var _key := ""
var _tune: Dictionary = {}
var _song: Dictionary = {}           ## data/music.json 의 한 줄
var _pitch := 1.0
var _waiting := ""                   ## 읽고 있는 곡
var _asked: Dictionary = {}
var _at := 0.0                       ## 이 곡에서 지금이 몇 번째 박인지(되풀이해도 이어서 센다)
var _volume := 0.0
var _wanted := 1.0
var _rise := 0.0
var _fall := 0.0
var _rest := 1.0


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	_player = _make_player()
	_leaving = _make_player()


## 급히 닫아도 읽어 달라고 한 곡은 모두 돌려받고, 새 곡을 시작하지 않는다.
func _exit_tree() -> void:
	_waiting = ""
	_collect(true)


func _make_player() -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = "Music"
	add_child(player)
	return player


## 구워 둔 곡들 {이름: {file, root, tempo, beats, seconds, loop, scale}}
static func songs() -> Dictionary:
	if _songs.is_empty():
		_songs = JSON.parse_string(FileAccess.get_file_as_string(TABLE))["songs"]
	return _songs


## 그곳의 음계와 빠르기. 외계행성은 날씨의 곡(song)을 반음 몇 개(lift) 옮겨 튼다.
static func tune_of(key: String) -> Dictionary:
	match key:
		"space": return SPACE
		"title": return TITLE
	return Looks.of(key)["tune"]


func play_world(key: String) -> void:
	if key == _key or _player == null:
		return
	_key = key
	_tune = tune_of(key)
	Sfx.set_scale(int(_tune["root"]), _tune["scale"])
	_leave()
	_song = songs()[_tune.get("song", key)]
	_pitch = pow(2.0, float(_tune.get("lift", 0)) / 12.0)
	_at = 0.0
	_waiting = FOLDER + str(_song["file"])
	if not _asked.has(_waiting):
		_asked[_waiting] = true
		ResourceLoader.load_threaded_request(_waiting)


## 장면이 이끄는 곡을 튼다. 장면마다 지금이 몇 초인지(at) 알려 주면 곡이 그 자리를 따라간다.
func perform(key: String, at: float) -> void:
	var song: Dictionary = songs()[key]
	Beat.set_now(maxf(at, 0.0) * float(song["tempo"]) / 60.0, float(song["tempo"]))
	if _player == null:
		return
	if key != _key:
		_key = key
		_tune = {}
		_waiting = ""
		_leave()
		_song = song
		_pitch = 1.0
		_rise = 1.0
		_rest = 1.0
		_volume = _goal()
		_begin(load(FOLDER + str(song["file"])), at)
	elif _player.playing and absf(_heard() - at) > SLIP and at < _player.stream.get_length() - 0.1:
		_player.seek(maxf(at, 0.0))
	_set_loudness()


## 박자를 듣는 놀이처럼 음악이 방해될 때 줄인다.
func hush(on: bool) -> void:
	_wanted = 0.0 if on else 1.0


func _goal() -> float:
	return _wanted if int(Settings.value("music")) > 0 else 0.0


## 지금 곡을 뒤로 물리고 자리를 비운다.
func _leave() -> void:
	var old := _leaving
	old.stop()
	old.stream = null
	_leaving = _player
	_player = old
	_fall = _rise
	_rise = 0.0


func _begin(stream: AudioStream, from: float) -> void:
	stream.set("loop", bool(_song["loop"]))
	_player.stream = stream
	_player.pitch_scale = _pitch
	_player.stream_paused = false
	_player.play(maxf(from, 0.0))


## 귀에 닿고 있는 곳이 곡의 몇 초째인지
func _heard() -> float:
	# 영상을 한 장씩 찍을 때는 섞은 지 오래된 것처럼 보이므로 한 번 섞는 길이까지만 더한다.
	return _player.get_playback_position() + (minf(AudioServer.get_time_since_last_mix(), 0.05) - AudioServer.get_output_latency()) * _pitch


func _process(delta: float) -> void:
	_collect()
	_volume = move_toward(_volume, _goal(), delta * 0.8)
	_fall = move_toward(_fall, 0.0, delta * FALL)
	if _player.stream != null:
		_rise = move_toward(_rise, 1.0, delta * RISE)
	if not _tune.is_empty():
		_at += delta * float(_tune["tempo"]) / 60.0
		_keep_time(delta)
		Beat.set_now(_at, float(_tune["tempo"]))
		var resting := int(_at / float(_song["beats"])) % 3 == 2
		_rest = move_toward(_rest, REST if resting else 1.0, delta * 0.25)
	_set_loudness()


## 다 읽은 곡을 거둔다. 그새 다른 곳으로 떠났으면 틀지 않고 버린다.
func _collect(closing: bool = false) -> void:
	for path: String in _asked.keys():
		var state := ResourceLoader.load_threaded_get_status(path)
		if not closing and state == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		_asked.erase(path)
		var stream := ResourceLoader.load_threaded_get(path) as AudioStream
		if path == _waiting and stream != null:
			_waiting = ""
			_at = 0.0
			_begin(stream, 0.0)


## 들리지 않을 때는 곡을 멈춰 두고 박만 센다. 다시 들릴 때는 박이 있던 자리부터 잇는다.
func _keep_time(delta: float) -> void:
	if _player.stream == null:
		return
	var long := float(_song["beats"])
	var beat := 60.0 / float(_song["tempo"])
	var quiet := _volume <= 0.001
	if quiet != _player.stream_paused:
		_player.stream_paused = quiet
		if not quiet:
			_player.seek(fposmod(_at, long) * beat)
		return
	if quiet:
		return
	var gap := wrapf(_heard() / beat - fposmod(_at, long), -long * 0.5, long * 0.5)
	_at += gap if absf(gap) > 1.0 else gap * minf(delta * 3.0, 1.0)


func _set_loudness() -> void:
	_player.volume_db = linear_to_db(maxf(_volume * _rest * smoothstep(0.0, 1.0, _rise), 0.00001)) + LEVEL
	if _leaving.playing:
		_leaving.volume_db = linear_to_db(maxf(_volume * _fall, 0.00001)) + LEVEL
		if _fall <= 0.0:
			_leaving.stop()
			_leaving.stream = null
