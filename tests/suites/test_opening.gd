extends RefCounted
## 오프닝: 곡과 장면이 서로 맞고, 때맞춰 할 일이 빠짐없이 한 번씩 일어나고, 언제든 건너뛸 수 있는지.

const Say := preload("res://src/core/say.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Settings := preload("res://src/ui/settings.gd")
const Tune := preload("res://src/content/opening_tune.gd")
const Dances := preload("res://src/content/dances.gd")
const View := preload("res://scenes/title/opening_view.gd")


## 오프닝이 부르는 것만 있는 가짜 게임
class Stage extends Node:
	var music: RefCounted = Player.new()
	var ended := 0

	func end_opening() -> void:
		ended += 1


class Player extends RefCounted:
	var at := 0.0

	func perform(_key: String, _score: Array, _tempo: float, time: float) -> void:
		at = time


static func run(t: RefCounted) -> void:
	_tune(t)
	_sounds(t)
	_packed(t)
	_captions(t)
	_scene(t)


static func _tune(t: RefCounted) -> void:
	t.suite("opening — 곡")
	var score := Tune.score()
	t.eq(score.size(), 128, "열여섯 마디")
	t.ok(absf(Tune.BAR * 16.0 - 40.0) < 0.01 and View.LONG <= 40.0, "곡이 장면보다 먼저 끝나지 않는다: %.1f초" % View.LONG)
	var odd: Array = []
	var written := FileAccess.get_file_as_string("res://src/ui/music.gd")
	for step: Array in score:
		for sound: Array in step:
			var known: bool = sound[0] in ["bass", "pluck"] or '"%s": parts' % sound[0] in written
			if not known or sound[1] < 40 or sound[1] > 96 or sound[2] <= 0.0 or sound[2] > 0.6:
				odd.append(sound)
	t.eq(odd, [], "모르는 악기나 너무 높고 낮은 음이 없다")


static func _sounds(t: RefCounted) -> void:
	t.suite("opening — 소리")
	var lost: Array = []
	var many := 0
	var call_ := RegEx.create_from_string("_sound(?:\\.bind)?\\(\"([a-z]+)\"")
	for found: RegExMatch in call_.search_all(FileAccess.get_file_as_string("res://scenes/title/opening_view.gd")):
		many += 1
		if not Sfx.SOUNDS.has(found.get_string(1)):
			lost.append(found.get_string(1))
	t.eq(lost, [], "부르는 소리 %d가지가 모두 있다" % many)


## 자막은 어느 말로도 두 줄을 넘지 않고, 종이 밖으로 나가지 않는다.
static func _captions(t: RefCounted) -> void:
	t.suite("opening — 자막")
	var was: String = Say.tongue
	var texts: Array = []
	var call_ := RegEx.create_from_string("_say\\.bind\\(Say\\.t\\(\"([^\"]+)\"")
	for found: RegExMatch in call_.search_all(FileAccess.get_file_as_string("res://scenes/title/opening_view.gd")):
		texts.append(found.get_string(1))
	t.eq(texts.size(), 5, "자막 다섯")
	for tongue: String in Say.TONGUES:
		Say.use(tongue)
		var wide: Array = []
		for text: String in texts:
			var lines := View._two_lines(Say.t(text), View.CAPTION, View.CAPTION_WIDE).split("\n")
			for line: String in lines:
				if View._wide_of(line, View.CAPTION) > View.CAPTION_WIDE:
					wide.append(line)
			if lines.size() > 2:
				wide.append(text)
		t.eq(wide, [], "%s: 두 줄 안에 들어간다" % Say.TONGUES[tongue])
	Say.use(was)


static func _scene(t: RefCounted) -> void:
	t.suite("opening — 장면")
	var root: Node = (Engine.get_main_loop() as SceneTree).root
	var stage := Stage.new()
	var paper := Control.new()
	root.add_child(stage)
	root.add_child(paper)
	var calm: Variant = Settings.value("calm")
	for still: bool in [false, true]:
		Settings.set_value("calm", still)
		stage.ended = 0
		var view := View.new()
		stage.add_child(view)
		view.setup(t.session(), paper, stage)
		var cues: Array = view._cues
		var ordered := true
		for index: int in range(1, cues.size()):
			ordered = ordered and float(cues[index - 1][0]) <= float(cues[index][0])
		t.ok(ordered and float(cues[-1][0]) < View.LONG, "할 일 %d가지가 차례대로 있고 끝나기 전에 모두 일어난다" % cues.size())
		var lost: Array = []
		for step: int in range(int(View.LONG / 0.1) + 5):
			if stage.ended > 0:
				break
			view._process(0.1)
			for node: Node3D in [view._camera, view._ship, view._letter]:
				if not node.transform.is_finite():
					lost.append([view.at(), node.name])
		t.eq(lost, [], "카메라와 로켓과 편지가 제자리를 잃지 않는다")
		t.eq([view._next, stage.ended], [cues.size(), 1], "모두 한 번씩 하고 저절로 끝난다")
		t.ok(absf(stage.music.at - view.at()) < 0.01, "곡이 장면의 시간을 따라간다")
		stage.remove_child(view)
		view.queue_free()
		_clear(paper)
	Settings.set_value("calm", calm)
	var skipped := View.new()
	stage.add_child(skipped)
	stage.ended = 0
	skipped.setup(t.session(), paper, stage)
	skipped._process(0.1)
	t.ok(skipped._skip.visible, "건너뛰는 단추가 처음부터 있다")
	skipped._skip.pressed.emit()
	skipped._skip.pressed.emit()
	skipped._process(0.1)
	t.eq(stage.ended, 1, "두 번 눌러도 한 번만 끝난다")
	var here: Array = []
	for world: Dictionary in View.WORLDS:
		if not t.session().catalog.has_body(world["id"]) or Dances.of_place(world["id"]).is_empty():
			here.append(world["id"])
	t.eq(here, [], "찾아가는 다섯 곳이 모두 게임에 있는 세계다")
	stage.queue_free()
	paper.queue_free()


static func _clear(paper: Control) -> void:
	for child: Node in paper.get_children():
		paper.remove_child(child)
		child.queue_free()


## 앱에 담지 않는 자산(export_presets.cfg 의 exclude_filter)을 게임이 부르지 않는지. 별과 편지 모형이 빠져 내보낸 앱의 오프닝에 표정만 떠 있던 적이 있다.
static func _packed(t: RefCounted) -> void:
	t.suite("내보낸 앱 — 빠지는 자산을 부르지 않는다")
	var code := ""
	var folders: Array = ["res://scenes", "res://src"]
	while not folders.is_empty():
		var folder: String = folders.pop_back()
		for inner: String in DirAccess.get_directories_at(folder):
			folders.append(folder.path_join(inner))
		for file: String in DirAccess.get_files_at(folder):
			if file.ends_with(".gd"):
				code += FileAccess.get_file_as_string(folder.path_join(file))
	var presets := ConfigFile.new()
	presets.load("res://export_presets.cfg")
	var left_out := 0
	for section: String in presets.get_sections():
		for pattern: String in str(presets.get_value(section, "exclude_filter", "")).split(",", false):
			if not pattern.begins_with("assets/"):
				continue
			for file: String in DirAccess.get_files_at("res://" + pattern.get_base_dir()):
				if not (pattern.get_base_dir().path_join(file)).match(pattern):
					continue
				left_out += 1
				var name := file.get_basename()
				t.ok(not code.contains("\"%s\"" % name) and not code.contains(pattern.get_base_dir().path_join(file)), "%s 은 앱에 없으므로 부르지 않는다" % name)
	t.ok(left_out > 20 and code.length() > 100000, "빠지는 자산과 코드를 모두 훑었다")
