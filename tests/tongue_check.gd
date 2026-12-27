extends SceneTree
## 다른 말로 켰을 때 모든 글이 옮겨져 있는지 본다. 말은 켤 때 한 번 정하므로 따로 띄운 엔진에서 돌린다.
##   godot --headless --path . --script res://tests/tongue_check.gd -- en
## 마지막 줄에 "통과 n · 실패 n" 을 적고, 실패가 있으면 1 로 끝난다.

const Say := preload("res://src/core/say.gd")
const Harness := preload("res://tests/harness.gd")

const REPORT := "user://tongue_check_%s.txt"            ## 말마다 따로 적는다. 여럿을 나란히 띄운다

var _lines: PackedStringArray = []
var _passed := 0
var _failed := 0
var _hangul := RegEx.create_from_string("[가-힣ㄱ-ㅎㅏ-ㅣ]")
var _hole := RegEx.create_from_string("%[sdf]|%\\.|<null>|<EMPTY>|\\bnan\\b|\\binf\\b|  | ,| \\.(?!\\d)")
## 관사가 붙은 이름이나 수를 끼워 넣었을 때 어긋나는 꼴: "de el Sol", "2 millones años", "1.5 años"
var _clash := {
	"es": RegEx.create_from_string("\\b(?:de|a) el (?:Sol|sol)\\b|mill(?:ón|ones) (?!de |y |en )\\p{L}|\\d\\.\\d (?!b|c|d)\\p{L}{3,}"),
	"fr": RegEx.create_from_string("\\b(?:de|à) le Soleil\\b|\\bde (?:Io|Europe|Uranus|Encelade|Orion|Altaïr)\\b|millions? (?!de |d'|et |en )\\p{L}|\\d\\.\\d \\p{L}{3,}"),
	"pt": RegEx.create_from_string("\\b(?:de|em|por) (?:o Sol|a Lua|a Terra)\\b|milh(?:ão|ões) (?!de |e |em )\\p{L}|\\d\\.\\d \\p{L}{3,}"),
	"de": RegEx.create_from_string("\\d\\.\\d (?!Uhr)\\p{L}{3,}"),
	"it": RegEx.create_from_string("\\b(?:di|a|da|su|in) (?:il Sole|la Luna|la Terra)\\b|(?:milion[ei]|miliard[oi]) (?!di |e |in )\\p{L}|\\d\\.\\d \\p{L}{3,}"),
	"pl": RegEx.create_from_string("\\d\\.\\d \\p{L}{3,}"),
	"ru": RegEx.create_from_string("\\d\\.\\d \\p{L}{3,}|[А-Яа-яЁё][A-Za-z]|[A-Za-z][А-Яа-яЁё]"),
}


func _init() -> void:
	var wanted: PackedStringArray = OS.get_cmdline_user_args()
	Say.use(wanted[0] if not wanted.is_empty() else "en")
	# 글을 담아 두는 스크립트들은 말을 정한 다음에 읽는다
	var harness: RefCounted = Harness.new()
	var game: RefCounted = harness.session()
	_ok(Say.tongue != "ko", "%s 로 켠다" % Say.TONGUES[Say.tongue])
	for id: String in game.worlds.world_ids():
		var world: Dictionary = game.worlds.world(id)
		_clean(world.get("title", ""), id + " 이름")
		for key: String in ["concept", "arrive", "species", "found", "wish"]:
			_clean(world.get(key, ""), "%s %s" % [id, key])
		for one: Dictionary in game.worlds.neighbours(id, "haru"):
			for key: String in ["name", "word", "meaning", "hello", "talk"]:
				_clean(one[key], "%s 이웃 %s" % [id, key])
	_villages(game)
	_names(game)
	_say("통과 %d · 실패 %d" % [_passed, _failed])
	var report := FileAccess.open(REPORT % Say.tongue, FileAccess.WRITE)
	report.store_string("\n".join(_lines))
	report.close()
	quit(0 if _failed == 0 else 1)


func _villages(game: RefCounted) -> void:
	var Exo: GDScript = load("res://src/catalog/exo_catalog.gd")
	var PlaceSheet: GDScript = load("res://scenes/ui/place_sheet.gd")
	var bad := {}
	var count := 0
	for id: String in Exo.ids():
		count += 1
		var texts: Array = [game.worlds.world(id), game.worlds.neighbours(id, "haru"), Exo.traits(id)["name"], Exo.traits(id)["star_name"], game.catalog.short_name(id)]
		if count % 20 == 0:
			texts.append(PlaceSheet.facts(game, id))
		for words: String in _all(texts):
			var fault := _fault(words)
			if not fault.is_empty() and not bad.has(words):
				bad[words] = "%s %s" % [id, fault]
	_ok(bad.is_empty(), "외계행성 %d곳의 글" % count)
	for words: String in bad.keys().slice(0, 40):
		_say("    %s: %s" % [bad[words], words.left(200)])


func _names(game: RefCounted) -> void:
	var Registry: GDScript = load("res://scenes/games/registry.gd")
	var Trips: GDScript = load("res://src/content/star_trips.gd")
	for id: String in Registry.GAMES:
		_clean(Registry.name_of(id), "놀이 " + id)
		_clean(Registry.verb(id), "놀이 " + id)
	for body: String in game.catalog.ids():
		_clean(game.catalog.short_name(body), "천체 " + body)
	for made: Dictionary in Trips.all():
		_clean(Trips.called(made), "별자리")
		_clean(made, "별자리 " + str(made["id"]))


func _clean(value: Variant, what: String) -> void:
	for words: String in _all(value):
		var fault := _fault(words)
		_ok(fault.is_empty(), "%s %s: %s" % [what, fault, words.left(120)])


func _all(value: Variant) -> Array:
	if value is String:
		return [value]
	var out: Array = []
	if value is Array:
		for item: Variant in value:
			out.append_array(_all(item))
	elif value is Dictionary:
		for key: Variant in value:
			if str(key) not in ["song", "means", "notes", "sources"]:      # 이웃의 말을 짓는 우리말 원문은 화면에 나오지 않는다
				out.append_array(_all(value[key]))
	return out


func _fault(words: String) -> String:
	if _hangul.search(words) != null:
		return "우리말 남음"
	if _hole.search(words) != null:
		return "빈자리"
	if Say.counted(words) != words:          # 수 뒤의 이름이 수에 맞지 않는다: "3 лет"
		return "수 뒤의 꼴"
	return "말본" if _clash.has(Say.tongue) and _clash[Say.tongue].search(words) != null else ""


func _ok(good: bool, what: String) -> void:
	if good:
		_passed += 1
	else:
		_failed += 1
		_say("  실패  " + what)


func _say(words: String) -> void:
	_lines.append(words)
	print(words)
