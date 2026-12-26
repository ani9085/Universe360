extends RefCounted
## 검사할 때 게임에 건네는 말(--smoke=… 같은 것). 가상 휴대폰에는 명령줄이 없으므로, 시험용 앱은 파일(user://dev_args.txt)에서도 읽는다.
## 사람에게 주는 앱에는 emulator 표시가 없어서 이 파일을 보지 않는다.

static var _list: PackedStringArray = []
static var _read := false


static func list() -> PackedStringArray:
	if not _read:
		_read = true
		_list = OS.get_cmdline_user_args()
		if OS.has_feature("emulator") and FileAccess.file_exists("user://dev_args.txt"):
			_list.append_array(FileAccess.get_file_as_string("user://dev_args.txt").strip_edges().split("\n", false))
	return _list
