extends RefCounted
## 다른 말로 볼 때: 옮긴 글의 값 자리, 남은 우리말, 우리말 조사와 큰 수.

const Say := preload("res://src/core/say.gd")
const Korean := preload("res://src/core/korean.gd")
const Check := preload("res://tests/tongue_check.gd")


static func run(t: RefCounted) -> void:
	_pages(t)
	_words(t)
	_whole(t)


static func _pages(t: RefCounted) -> void:
	t.suite("tongue — 옮긴 글")
	var hole := RegEx.create_from_string("%(?:%|[-+ 0]*\\d*(?:\\.\\d+)?[sdfc*])")
	var hangul := RegEx.create_from_string("[가-힣ㄱ-ㅎㅏ-ㅣ]")
	for tongue: String in Say.TONGUES:
		if tongue == "ko":
			continue
		var book: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Say.FOLDER + tongue + ".json"))
		t.ok(book.size() > 4000, "%s: 글 %d개" % [Say.TONGUES[tongue], book.size()])
		var holes: Array = []
		var left: Array = []
		for words: String in book:
			var ours := hole.search_all(words).map(func(found: RegExMatch) -> String: return found.get_string())
			var theirs := hole.search_all(book[words]).map(func(found: RegExMatch) -> String: return found.get_string())
			if ours != theirs:
				holes.append(words)
			if hangul.search(book[words]) != null:
				left.append(words)
		t.eq(holes, [], "값이 들어가는 자리가 원문과 같은 차례이다")
		t.eq(left, [], "우리말이 남아 있지 않다")


static func _words(t: RefCounted) -> void:
	t.suite("tongue — 말마다 다른 것")
	Say.use("en")
	t.eq(Say.tongue, "en", "영어를 쓴다")
	t.eq(Say.t("달토끼"), "Moon Rabbits", "표에 있는 말로 바꾼다")
	t.eq(Say.over({"a": ["달토끼", 3]}), {"a": ["Moon Rabbits", 3]}, "자료 속의 글도 바꾼다")
	t.eq(Korean.josa("Mars", "으로"), "Mars", "조사를 붙이지 않는다")
	t.eq(Say.sound("타닥"), "Tadak", "별나라 말은 소리대로 적는다")
	t.eq(Say.large(4.65e10), "46.5 billion", "큰 수")
	Say.use("xx")
	t.eq(Say.tongue, "ko", "모르는 말이면 우리말로 둔다")
	t.eq(Say.t("달토끼"), "달토끼", "우리말은 그대로")
	t.eq(Korean.josa("화성", "으로"), "화성으로", "우리말에는 조사를 붙인다")
	Say.missed.clear()


## 말은 켤 때 한 번 정하므로, 영어로 켠 게임은 따로 띄워서 본다.
static func _whole(t: RefCounted) -> void:
	t.suite("tongue — 영어로 켠 게임")
	var code := OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", "res://tests/tongue_check.gd", "--", "en"])
	var lines: PackedStringArray = FileAccess.get_file_as_string(Check.REPORT).split("\n")
	t.ok(code == 0, "세계·이웃·외계행성·놀이·별자리의 글이 모두 옮겨졌다")
	if code != 0:
		for line: String in lines.slice(maxi(0, lines.size() - 40)):
			print("    ", line)
