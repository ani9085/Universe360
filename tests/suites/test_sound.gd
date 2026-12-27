extends RefCounted
## 소리는 귀로 들어야 좋은지 알 수 있지만, 정말 나는지와 찢어지거나 뚝 끊기지 않는지는 셈으로 볼 수 있다.

const Synth := preload("res://src/ui/synth.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Ambience := preload("res://src/ui/ambience.gd")
const Music := preload("res://src/ui/music.gd")
const Looks := preload("res://scenes/surface/world_looks.gd")
const Exo := preload("res://src/catalog/exo_catalog.gd")

const FOLDERS: Array = ["scenes/main", "scenes/title", "scenes/ui", "scenes/cosmos", "scenes/surface", "scenes/games", "scenes/common", "src/ui"]
const FAINT := 0.02            ## 이보다 작으면 들리지 않는다
const TOP := 0.95              ## 이보다 크면 찢어진다


static func run(t: RefCounted) -> void:
	_names(t)
	_short(t)
	_places(t)
	_beds(t)
	_songs(t)


## 이름이 틀리면 오류 없이 조용하기만 하므로, 부르는 이름이 모두 있는지 본다.
static func _names(t: RefCounted) -> void:
	t.suite("sound — 부르는 소리는 모두 있다")
	var call_ := RegEx.create_from_string("Sfx\\.play\\(\"([a-z]+)\"(?: if [^\"]+ else \"([a-z]+)\")?")
	var lost: Array = []
	var called := {}
	for folder: String in FOLDERS:
		for file: String in DirAccess.get_files_at("res://" + folder):
			if not file.ends_with(".gd"):
				continue
			for found: RegExMatch in call_.search_all(FileAccess.get_file_as_string("res://%s/%s" % [folder, file])):
				for at: int in [1, 2]:
					var name := found.get_string(at)
					if name.is_empty():
						continue
					called[name] = true
					if not Sfx.has(name):
						lost.append("%s: %s" % [file, name])
	t.eq(lost, [], "부르는 이름이 모두 소리 목록에 있다")
	t.ok(called.size() > 35, "여러 소리를 쓴다(%d가지)" % called.size())


static func _short(t: RefCounted) -> void:
	t.suite("sound — 짧은 소리")
	for group: Array in [["효과음", Sfx.SOUNDS], ["발밑", Sfx.GROUNDS], ["곳마다의 소리", Ambience.CALLS]]:
		var bad: Array = []
		for name: String in group[1]:
			var why := _fault(Synth.render(group[1][name]))
			if not why.is_empty():
				bad.append("%s %s" % [name, why])
		t.eq(bad, [], "%s %d개가 모두 나고, 찢어지지 않고, 끝이 뚝 끊기지 않는다" % [group[0], group[1].size()])
	t.suite("sound — 진짜 악기로 구운 짧은 소리")
	var files: Array = Sfx.PLAYED.duplicate()
	for who: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/heroes.json"))["heroes"]:
		t.ok(who["id"] in Sfx.FEET, "%s의 발소리가 있다" % who["name"])
	for who: String in Sfx.FEET:
		for step: int in Sfx.STEPS:
			files.append(Sfx.foot_name(who, step))
	var odd: Array = []
	for name: String in files:
		var sound: AudioStreamWAV = load(Sfx.FOLDER + name + ".wav") if ResourceLoader.exists(Sfx.FOLDER + name + ".wav") else null
		if sound == null:
			odd.append("%s 없음" % name)
		elif sound.get_length() < 0.08 or sound.get_length() > 1.6 or sound.loop_mode != AudioStreamWAV.LOOP_DISABLED:
			odd.append("%s %.2f초" % [name, sound.get_length()])
	t.eq(odd, [], "%d개가 모두 담겨 있고 길이가 알맞다" % files.size())
	var far := 0
	for pitch: int in range(62, 90):
		far = maxi(far, absi(Sfx.step_near(pitch) - pitch))
	t.ok(far <= 3, "걸음의 음은 구워 둔 높이에서 세 반음 안쪽만 옮긴다(%d)" % far)


static func _places(t: RefCounted) -> void:
	t.suite("sound — 곳마다 다른 소리")
	var game: RefCounted = t.session()
	var kinds := {}
	for id: String in game.worlds.world_ids():
		var plan: Array = Ambience.PLACES.get(id, [])
		t.ok(not plan.is_empty(), "%s 의 소리가 있다" % id)
		if not plan.is_empty():
			kinds[str([plan[0], plan[2].map(func(call_: Array) -> String: return call_[0]), plan[3]])] = true
	t.ok(kinds.size() >= game.worlds.world_ids().size() - 1, "곳마다 소리가 다르다(%d가지)" % kinds.size())
	var climates := {}
	for id: String in Exo.ids():
		climates[Exo.traits(id).get("climate", "")] = true
	t.eq(climates.keys().filter(func(name: String) -> bool: return not Ambience.FAR.has(name)), [], "외계행성의 날씨마다 소리가 있다(%d가지)" % climates.size())
	for plan: Array in Ambience.PLACES.values() + Ambience.FAR.values():
		var whole: bool = Ambience.BEDS.has(plan[0]) and (plan[3] == "" or Sfx.GROUNDS.has(plan[3]))
		for call_: Array in plan[2]:
			whole = whole and Ambience.CALLS.has(call_[0])
		if not whole:
			t.ok(false, "없는 소리를 부른다: %s" % str(plan))


## 이어지는 바람과 물소리는 끝과 처음이 맞물려야 되풀이될 때 "딱" 소리가 나지 않는다.
static func _beds(t: RefCounted) -> void:
	t.suite("sound — 이어지는 소리")
	for name: String in Ambience.BEDS:
		var wave := Synth.render(Ambience.bed_layers(name), Ambience.BED_LONG, Ambience.BED_BLEND)
		var top := 0.0
		var step := 0.0
		for index: int in range(1, wave.size()):
			top = maxf(top, absf(wave[index]))
			step = maxf(step, absf(wave[index] - wave[index - 1]))
		var seam := absf(wave[0] - wave[wave.size() - 1])
		t.ok(top > FAINT and top < TOP and seam <= step, "%s: 크기 %.2f, 이음매 %.3f(소리 안의 가장 큰 걸음 %.3f)" % [name, top, seam, step])


## 곡은 미리 구워 두었으므로, 세계의 설정(으뜸음, 음계, 빠르기)과 어긋나면 발소리와 춤이 음악과 따로 논다.
static func _songs(t: RefCounted) -> void:
	t.suite("sound — 음악")
	var table := Music.songs()
	var bad: Array = []
	for name: String in table:
		var song: Dictionary = table[name]
		var path := Music.FOLDER + str(song["file"])
		if not ResourceLoader.exists(path):
			bad.append("%s 파일이 없다" % name)
			continue
		var long := (load(path) as AudioStream).get_length()
		if absf(float(song["beats"]) * 60.0 / float(song["tempo"]) - float(song["seconds"])) > 0.002:
			bad.append("%s 박의 수와 길이가 다르다" % name)
		# 길이가 박과 어긋나면 되풀이할 때마다 춤이 밀린다.
		if bool(song["loop"]) and absf(long - float(song["seconds"])) > 0.002:
			bad.append("%s 길이 %.3f초, 적힌 것 %.3f초" % [name, long, song["seconds"]])
	t.eq(bad, [], "구워 둔 %d곡이 모두 있고 길이가 박과 맞는다" % table.size())
	var used := {"opening": true}
	var odd: Array = []
	var places: Array = ["space", "title"] + t.session().worlds.world_ids() + Exo.ids()
	for place: String in places:
		var tune := Music.tune_of(place)
		var name := str(tune.get("song", place))
		used[name] = true
		if not table.has(name):
			odd.append("%s 의 곡 %s 이 없다" % [place, name])
			continue
		var song: Dictionary = table[name]
		var lift := int(tune.get("lift", 0))
		if int(tune["root"]) != int(song["root"]) + lift or absf(float(tune["tempo"]) - float(song["tempo"]) * pow(2.0, lift / 12.0)) > 0.01:
			odd.append("%s 의 으뜸음이나 빠르기가 곡과 다르다" % place)
		# 재즈의 파란 음(내린 5음) 하나는 음계 밖에서 온다.
		for step: int in tune["scale"]:
			if not (float(step) in (song["scale"] as Array)) and not (place == "proxima.b" and step == 6):
				odd.append("%s 의 발소리 음 %d 이 곡에 없다" % [place, step])
	t.eq(odd, [], "%d곳의 으뜸음, 음계, 빠르기가 곡과 맞는다" % places.size())
	t.eq(table.keys().filter(func(name: String) -> bool: return not used.has(name)), [], "틀지 않는 곡이 없다")
	t.ok(DirAccess.get_files_at(Music.FOLDER.trim_suffix("/")).size() > 0, "곡이 담겨 있다")


static func _fault(wave: PackedFloat32Array, most: float = TOP) -> String:
	var top := 0.0
	for value: float in wave:
		if not is_finite(value):
			return "셈이 깨졌다"
		top = maxf(top, absf(value))
	if top < FAINT:
		return "너무 작다(%.3f)" % top
	if top > most:
		return "찢어진다(%.2f)" % top
	if absf(wave[wave.size() - 1]) > 0.03:
		return "끝이 끊긴다(%.3f)" % wave[wave.size() - 1]
	return ""
