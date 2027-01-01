extends "res://scenes/games/game_sheet.gd"
## 무궁화 꽃이 피었습니다(수성). 술래가 말하는 동안만 걷고, 돌아보면 멈춘다. 뒤에서는 해가 드는 금이 천천히 따라온다.
## 수성의 하루(해가 떴다 다시 뜨기까지)는 176일이라, 적도에서 그 금은 시속 3.6킬로미터쯤으로 움직인다.

const CHANT := ["무", "궁", "화", " ", "꽃", "이", " ", "피", "었", "습", "니", "다"]
const CHANT_ABROAD := ["Mu", "gung", "hwa", " ", "kko", "chi", " ", "pi", "eot", "seum", "ni", "da"]      ## 다른 말로 볼 때도 우리 놀이의 노래를 소리대로 적는다
const CHANT_CYRILLIC := ["Му", "гун", "хва", " ", "ко", "чи", " ", "пи", "от", "сым", "ни", "да"]
const CHANT_KANA := ["ム", "グン", "ファ", " ", "ッコ", "チ", " ", "ピ", "オッ", "スム", "ニ", "ダ"]
const START := 17.0                       ## 출발선의 z
const PlanetMap := preload("res://scenes/surface/planet_projection.gd")

var _long := 46.0
var _went := 0.0
var _speed := 0.0
var _state := "chant"                     ## chant → watch
var _clock := 0.0
var _beat := 0.24
var _said := 0
var _watch := 1.6
var _caught := 0
var _punished := 0.0
var _sun := 0.0                           ## 해가 드는 금이 온 거리(출발선 기준)
var _light: Node3D
var _others: Array = []                   ## 함께 걷는 이웃 [{node, x, went, speed, delay, back}]
var _marks_now: Array = []
var _won := false


func info() -> Dictionary:
	return {
		"style": "stage",
		"goal": Say.t("술래에게 닿을 때까지 걸어가요."),
		"how": [[["Space"], Say.t("누르고 있으면 걸어요. 떼면 멈춰요.")], Say.t("'무궁화 꽃이 피었습니다'가 끝나면 술래가 돌아봐요. 그때 움직이면 뒤로 돌아가요."), Say.t("뒤에서 해가 드는 금이 따라와요. 너무 오래 서 있지 말아요.")],
		"keys": [[["Space"], Say.t("누르는 동안 걷기")]],
		"why_title": Say.t("정말 해를 걸어서 따돌릴 수 있을까요?"),
		"why": _fact(),
		"lines": {3: Say.t("한 번도 안 걸렸어요! 술래가 깜짝 놀랐어요."), 2: Say.t("조마조마했지만 끝까지 갔어요."), 1: Say.t("해가 먼저 도착했어요. 그늘에서 잠깐 쉬었다 가요.")},
	}


## 수성의 크기와 하루 길이로 낮밤 금의 빠르기를 셈한다.
func _fact() -> String:
	var speed := 3.6
	if _main != null:
		var radius := float(_main.session.catalog.get_body("sol.mercury")["radius_km"])
		speed = TAU * radius / (175.94 * 24.0)
	return Say.fit(Say.t("수성은 아주 천천히 돌아서, 해가 떴다가 다시 뜨는 데 지구의 176일이 걸려요. 그래서 낮과 밤의 경계는 적도에서도 한 시간에 %.1f킬로미터쯤만 움직여요. 걸어서도 따돌릴 수 있어요.") % speed)


func prepare() -> void:
	_long = 46.0
	if stage.world.landmark != Vector2.INF:
		_long = clampf(stage.world.landmark.length() - 17.0 + START, 38.0, 56.0)
	stage.world.clear_band(Vector2.ZERO, stage.ahead * (_long - START + 8.0), 15.5)
	stage.put(stage.guest, 0.0, START - _long - 4.0, 0.0, -90.0)
	if stage.crowd.is_empty():
		stage.gather(START, 20.0)
	_others = []
	for slot: int in range(stage.crowd.size()):
		var lane: float = [-5.6, 5.6, -11.0, 11.0][slot % 4]
		_others.append({"node": stage.crowd[slot], "x": lane, "went": 0.0, "speed": rng.randf_range(3.6, 5.2), "delay": rng.randf_range(0.0, 0.45), "back": 0.0})
	_went = 0.0
	_sun = -11.0
	_light = _sunlight()
	stage.props.add_child(_light)
	_stand_all(0.0)
	_look_on(0.0)


## 해가 드는 땅: 행성을 덮는 따뜻한 빛 조각. 앞쪽 가장자리가 밝은 금이다.
func _sunlight() -> Node3D:
	var pivot := Node3D.new()
	pivot.position = Vector3(0, -stage.top, 0)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var radius: float = PlanetMap.radius + 0.75
	var columns := 24
	var rows: Array = [[0.0, 0.95], [0.6, 0.8], [1.0, 0.42], [6.0, 0.34], [20.0, 0.26], [46.0, 0.0]]
	for row: Array in rows:
		for column: int in range(columns + 1):
			var across := (column / float(columns) - 0.5) * 0.9
			var back := float(row[0]) / radius
			tool.set_color(Color(1.0, 0.72, 0.34, float(row[1])))
			tool.add_vertex(Vector3(sin(across), cos(across) * cos(back), cos(across) * sin(back)) * radius)
	for row: int in range(rows.size() - 1):
		for column: int in range(columns):
			var a := row * (columns + 1) + column
			for step: int in [a, a + 1, a + columns + 1, a + 1, a + columns + 2, a + columns + 1]:
				tool.add_index(step)
	var sheet := MeshInstance3D.new()
	sheet.mesh = tool.commit()
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.vertex_color_use_as_albedo = true
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	sheet.material_override = glow
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(sheet)
	return pivot


func begin() -> void:
	_speed = 0.0
	_caught = 0
	_punished = 0.0
	_marks_now = []
	_won = false
	_new_chant()


func _new_chant() -> void:
	_state = "chant"
	_clock = 0.0
	_said = 0
	_beat = rng.randf_range(0.2, 0.32) if tier == 0 else rng.randf_range(0.13, 0.32)
	if easy:
		_beat *= 1.35
	_watch = rng.randf_range(1.2, 2.0)
	stage.guest.rotation.y = 0.0


func play(delta: float) -> void:
	_clock += delta
	_sun += delta * [1.15, 1.35, 1.6][tier] * (0.6 if easy else 1.0)
	_punished = maxf(_punished - delta, 0.0)
	var wants := (held.has("act") or held.has("up")) and _punished <= 0.0
	_speed = move_toward(_speed, 6.2 if wants else 0.0, delta * (26.0 if wants else 42.0))
	_went += _speed * delta
	match _state:
		"chant":
			var now := mini(int(_clock / _beat) + 1, CHANT.size())
			if now != _said:
				_said = now
				if CHANT[_said - 1] != " ":
					Sfx.voice(1.0 + 0.15 * sin(_said * 1.7))
			if tier == 2 and _said == 5 and rng.randf() < 0.04:
				_clock += _beat * 3.0       # 갑자기 빨라지기도 한다
			if _clock > CHANT.size() * _beat + 0.12:
				_state = "watch"
				_clock = 0.0
				stage.guest.rotation.y = PI
				stage.guest.hop(0.3)
				Sfx.play("pop")
		"watch":
			var grace: float = [0.42, 0.32, 0.26][tier] * (1.5 if easy else 1.0)
			if _clock > grace and _speed > 0.4 and _punished <= 0.0:
				_get_caught()
			if _clock > _watch + grace:
				_new_chant()
	_walk_others(delta)
	_stand_all(delta)
	_look_on(delta)
	if _went >= _long:
		_won = true
		pop(Say.t("잡았다!"), stage.on_screen(Vector3(0, 10, START - _long)))
		Sfx.play("friend")
		finish_play(3 if _caught == 0 else 2)
	elif _sun > _went - 0.4:
		pop(Say.t("해가 따라잡았어요"), Vector2(size.x * 0.5, size.y * 0.42), Ui.PAPER, 48)
		Sfx.play("miss")
		finish_play(1 if _went < _long * 0.75 else 2)


func result_tip() -> String:
	return Say.t("길의 %d%%까지 갔어요.") % int(100.0 * _went / _long) if not _won else ""


func _get_caught() -> void:
	_caught += 1
	_punished = 0.8
	_speed = 0.0
	_went = maxf(_went - 7.0, maxf(_sun + 5.0, 0.0))
	stage.hero.hop(0.5)
	stage.hero.set_mood("oh")
	pop(Say.t("걸렸다! 7미터 뒤로"), Vector2(size.x * 0.5, size.y * 0.36), Ui.PAPER, 48)
	Sfx.play("error")
	stage.guest.cheer(0.8)


func _walk_others(delta: float) -> void:
	for other: Dictionary in _others:
		var going: bool = (_state == "chant" and _clock > other["delay"]) or (_state == "watch" and _clock < other["delay"] * 1.1)
		var speed: float = other["speed"] if going else 0.0
		if _state == "watch" and speed > 0.0 and _clock > 0.4:
			# 이웃도 가끔 걸린다
			other["went"] = maxf(other["went"] - 6.0, _sun + 4.0)
			other["delay"] = rng.randf_range(0.0, 0.3)
			(other["node"] as Node3D).hop(0.6)
			speed = 0.0
		other["went"] = clampf(maxf(other["went"] + speed * delta, _sun + 2.5), _went - 6.0, _long - 3.0)
		(other["node"] as Node3D).walk_speed = 1.0 if speed > 0.0 else 0.0


func _stand_all(_delta: float) -> void:
	stage.put(stage.hero, 0.0, START - _went, 0.0, START - _went - 10.0)
	stage.hero.walk_speed = clampf(_speed / 5.0, 0.0, 1.3)
	for other: Dictionary in _others:
		stage.put(other["node"], other["x"], START - other["went"], other["x"] * 0.6, START - other["went"] - 10.0)
	if is_instance_valid(_light):
		_light.rotation.x = (START - _sun) / PlanetMap.radius


func _look_on(_delta: float) -> void:
	var z := START - _went
	# 뒤에서 따라가며, 갈수록 술래에게 가까워진다. 행성이 둥글어 앞쪽은 조금 낮게 본다.
	var ground: float = stage.floor_at(0.0, z)
	stage.view(Vector3(6.5, ground + 14.0, z + 24.0), Vector3(0, ground + 2.0, z - 14.0), 0.0 if phase == "intro" else 0.5)


func paint(c: Control) -> void:
	if phase != "play":
		return
	var watching := _state == "watch"
	var area := Rect2((size.x - 620.0) * 0.5, 30, 620, 92)
	c.draw_style_box(_pip_paper(), area)
	if watching:
		c.draw_rect(area.grow(-8), Ui.POSTBOX)
		words_at(c, Say.t("멈춰요!"), area.get_center(), 50, Ui.PAPER, "title")
	else:
		var font := Ui.font("title")
		var song: Array = CHANT if Say.tongue == "ko" else {"ja": CHANT_KANA, "ru": CHANT_CYRILLIC}.get(Say.tongue, CHANT_ABROAD)
		var high := 46 if Say.tongue == "ko" else Ui.fitted("".join(PackedStringArray(song)), "title", 40, area.size.x - 130.0)
		var x := area.position.x + 48.0
		for slot: int in range(CHANT.size()):
			var piece: String = song[slot]
			var wide := 48.0 if Say.tongue == "ko" else font.get_string_size(piece, HORIZONTAL_ALIGNMENT_LEFT, -1, high).x + 3.0
			if piece == " ":
				wide = 20.0 if Say.tongue == "ko" else 13.0
			c.draw_string(font, Vector2(x, area.get_center().y + 17.0), piece, HORIZONTAL_ALIGNMENT_LEFT, -1, high, Ui.INK if slot < _said else Color(Ui.INK_SOFT, 0.35))
			x += wide
	# 술래까지 남은 길과 해의 자리
	var bar := Rect2((size.x - 620.0) * 0.5, 140, 620, 34)
	c.draw_style_box(_pip_paper(), bar)
	var from := Vector2(bar.position.x + 24.0, bar.get_center().y)
	var to := Vector2(bar.end.x - 24.0, bar.get_center().y)
	c.draw_line(from, to, Ui.PAPER_EDGE, 3.0)
	var light := from.lerp(to, clampf(_sun / _long, 0.0, 1.0))
	c.draw_line(from, light, Ui.STAR, 9.0)
	c.draw_circle(from.lerp(to, clampf(_went / _long, 0.0, 1.0)), 9.0, Ui.AIRBLUE, true, -1.0, true)
	c.draw_colored_polygon(PackedVector2Array([to + Vector2(-5, -13), to + Vector2(13, -7), to + Vector2(-5, 0)]), Ui.POSTBOX)
	c.draw_line(to + Vector2(-5, -13), to + Vector2(-5, 13), Ui.INK, 3.0)


func touch(_at: Vector2, kind: String) -> void:
	if kind == "down":
		held["act"] = true
	elif kind == "up":
		held.erase("act")


func auto_play(_delta: float) -> void:
	if _state == "chant" and _clock > 0.1 and _clock < CHANT.size() * _beat - 0.1:
		held["act"] = true
	else:
		held.erase("act")
