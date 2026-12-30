extends RefCounted
## 검사할 때 게임에 건네는 말(--smoke=… 같은 것). 가상 휴대폰에는 명령줄이 없으므로, 시험용 앱은 파일(user://dev_args.txt)에서도 읽는다.
## 진짜 휴대폰이나 패드에서 재는 앱(bench 표시)은 앱의 바깥 폴더에서 읽는다. adb 로 넣을 수 있는 곳이 거기뿐이다.
## 사람에게 주는 앱에는 두 표시가 모두 없어서 이 파일들을 보지 않는다.

const BENCH := "/sdcard/Android/data/com.ani9085.dearuniverse/files/dev_args.txt"

const SAVE := "user://save_v3.json"
const DEV_SAVE := "user://dev_check/save_v3.json"

## 시험이나 촬영으로 켜는 길. 여기 있는 것으로 켜면 사람이 하던 저장은 읽지도 쓰지도 않는다(save_path).
## 새 길을 만들면 여기에만 적는다. 저장 자리를 따로 챙기다가 겹침 점검 하나를 빠뜨려, 사람의 저장 자리에 시험용 저장을 쓴 적이 있다.
const RUNS := {
	"--smoke": "res://src/dev/smoke_driver.gd", "--perf": "res://src/dev/smoke_driver.gd",
	"--shots": "res://src/dev/shots.gd", "--games": "res://src/dev/games_check.gd",
	"--film=": "res://src/dev/film_driver.gd", "--trailer=": "res://src/dev/trailer_driver.gd",
	"--hands=": "res://src/dev/hands.gd", "--link=": "res://src/dev/link_check.gd",
	"--overlap=": "res://src/dev/overlap_check.gd", "--epic=": "res://src/dev/epic_check.gd",
}

static var _list: PackedStringArray = []
static var _read := false


static func list() -> PackedStringArray:
	if not _read:
		_read = true
		_list = OS.get_cmdline_user_args()
		if OS.has_feature("emulator") and FileAccess.file_exists("user://dev_args.txt"):
			_list.append_array(FileAccess.get_file_as_string("user://dev_args.txt").strip_edges().split("\n", false))
		if OS.has_feature("bench") and FileAccess.file_exists(BENCH):
			_list.append_array(FileAccess.get_file_as_string(BENCH).strip_edges().split("\n", false))
	return _list


## 이 말로 켜는 시험의 스크립트. 시험이 아니면 빈 글.
static func run_of(argument: String) -> String:
	for start: String in RUNS:
		if argument.begins_with(start):
			return RUNS[start]
	return ""


## 창 검사와 이 컴퓨터의 연결 검사에서 고른 지형을 다시 본다. 평소 여행에는 --seed 만 줘도 영향을 주지 않는다.
static func smoke_seed(arguments: PackedStringArray, fallback: int) -> int:
	var smoke := false
	var chosen := fallback
	for word: String in arguments:
		if word.begins_with("--smoke=") or word == "--link=host+trip":
			smoke = true
		elif word.begins_with("--seed="):
			var value := word.trim_prefix("--seed=")
			if value.is_valid_int() and int(value) > 0:
				chosen = int(value)
	return chosen if smoke else fallback


## 저장할 자리. 나란히 도는 검사가 서로의 저장을 덮지 않도록 이름을 나눈다.
static func save_path(arguments: PackedStringArray) -> String:
	for argument: String in arguments:
		if run_of(argument).is_empty():
			continue
		var told := argument.get_slice("=", 1) if "=" in argument else ""
		match argument.get_slice("=", 0):
			"--smoke":
				return _named(told.get_file())
			"--shots":
				return _named(told.rsplit(":", true, 1)[0].get_file())
			"--hands":
				return "user://dev_hands/save.json"
			"--film":
				return "user://dev_film/save.json"
			"--link", "--epic":
				return "user://dev_link/%s.json" % told.left(12).validate_filename()
		return DEV_SAVE
	return SAVE


static func _named(who: String) -> String:
	return DEV_SAVE if who.is_empty() else DEV_SAVE.replace(".json", "_%s.json" % who.validate_filename())
