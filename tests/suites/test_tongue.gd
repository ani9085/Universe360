extends RefCounted
## 다른 말로 볼 때: 옮긴 글의 값 자리, 남은 우리말, 우리말 조사와 큰 수.

const Say := preload("res://src/core/say.gd")
const Korean := preload("res://src/core/korean.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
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
	_numbers(t)
	Say.use("xx")
	t.eq(Say.tongue, "ko", "모르는 말이면 우리말로 둔다")
	t.eq(Say.t("달토끼"), "달토끼", "우리말은 그대로")
	t.eq(Korean.josa("화성", "으로"), "화성으로", "우리말에는 조사를 붙인다")
	Say.missed.clear()


## 큰 수, 소수점, 이름을 붙이는 차례는 말마다 다르다.
static func _numbers(t: RefCounted) -> void:
	var wanted := {
		"ja": ["38万", "250万", "1.5", "250万光年"], "zh": ["38万", "250万", "1.5", "250万光年"], "en": ["384,400", "2.5 million", "1.5", "2.5 million light-years"],
		"es": ["384 400", "2,5 millones", "1,5", "2,5 millones de años luz"], "fr": ["384 400", "2,5 millions", "1,5", "2,5 millions d'années-lumière"],
		"de": ["384 400", "2,5 Millionen", "1,5", "2,5 Millionen Lichtjahre"], "pt": ["384 400", "2,5 milhões", "1,5", "2,5 milhões de anos-luz"],
	}
	var far := {"ja": "%s光年", "zh": "%s光年", "en": "%s light-years", "es": "%s años luz", "fr": "%s années-lumière", "de": "%s Lichtjahre", "pt": "%s anos-luz"}
	for tongue: String in wanted:
		Say.use(tongue)
		t.eq([Ui.korean_number(384400.0), Ui.korean_number(2.5e6), Say.fit("%.1f" % 1.5), Say.fit(far[tongue] % Ui.korean_number(2.5e6))].map(func(words: String) -> String: return words.replace("\u00a0", " ")),
				wanted[tongue], "%s: 수" % Say.TONGUES[tongue])
	Say.use("fr")
	t.eq(Say.placed("aux deux soleils", "Plage de lave"), "Plage de lave aux deux soleils", "꾸미는 말이 뒤에 오는 말")
	t.eq(Say.fit(Say.fit("2,5 millions d'années")), "2,5 millions d'années", "두 번 맞춰도 그대로")
	# 관사가 붙은 이름은 앞의 짧은 말과 합친다
	for case: Array in [["es", "De el Sol a el Sol, cerca de la Luna", "Del Sol al Sol, cerca de la Luna"], ["fr", "De Io à le Soleil, près de le Soleil, de la Terre", "D'Io au Soleil, près du Soleil, de la Terre"],
			["pt", "De a Lua, em o Sol, por a Terra, de Marte, por o dia", "Da Lua, no Sol, pela Terra, de Marte, por o dia"], ["ja", "着きました。 次へ", "着きました。次へ"], ["en", "to the Moon. Next", "to the Moon. Next"]]:
		Say.use(case[0])
		t.eq(Say.tight(case[1]), case[2], "%s: 이어 붙인 자리" % Say.TONGUES[case[0]])
	Say.use("de")
	t.eq(Say.placed("Zwei-Sonnen-", "Lavaküste"), "Zwei-Sonnen-Lavaküste", "이어 붙이는 말")
	Say.use("ja")
	t.eq([Say.sound("타닥"), Say.sound("빙글"), Say.sound("여보세요")], ["タダク", "ビングル", "ヨボセヨ"], "일본말로는 가타카나로 적는다")


## 말은 켤 때 한 번 정하므로, 다른 말로 켠 게임은 따로 띄워서 본다.
static func _whole(t: RefCounted) -> void:
	for tongue: String in Say.TONGUES:
		if tongue == "ko":
			continue
		t.suite("tongue — %s 로 켠 게임" % Say.TONGUES[tongue])
		var code := OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", "res://tests/tongue_check.gd", "--", tongue])
		var lines: PackedStringArray = FileAccess.get_file_as_string(Check.REPORT).split("\n")
		t.ok(code == 0, "세계·이웃·외계행성·놀이·별자리의 글이 모두 옮겨졌다")
		if code != 0:
			for line: String in lines.slice(maxi(0, lines.size() - 40)):
				print("    ", line)
