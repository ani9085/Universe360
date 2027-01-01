extends "res://scenes/games/game_sheet.gd"
## 양산 씌우기(프록시마 b). 별이 불꽃을 뿜기 전에 그 화분으로 가서 양산을 씌운다. 평소에는 빛을 받아야 자란다.

const SPOTS := [-11.0, -5.5, 0.0, 5.5, 11.0]
const POT := 2.5
const LONG := 48.0

var _slot := 2
var _x := 0.0
var _plants: Array = []                    ## [{root, stages: [], grow, burn, bloomed}]
var _shade: Node3D
var _flares: Array = []                    ## [{slot, clock, warn, beam, struck}]
var _next := 2.0
var _blooms := 0                           ## 지금까지 핀 송이


func info() -> Dictionary:
	return {
		"style": "stage",
		"goal": Say.t("불꽃이 떨어질 화분에 양산을 씌워 꽃을 피워요."),
		"how": [[["←", "→"], Say.t("옆 화분으로 옮겨 가요.")], Say.t("하늘에서 빛기둥이 내려오면 곧 불꽃이 떨어져요. 그 화분 앞에 서요."), Say.t("양산 아래에서는 자라지 않아요. 불꽃이 없을 때는 빛을 쬐게 해 줘요.")],
		"keys": [[["←", "→"], Say.t("옮겨 가기")], [["1", "~", "5"], Say.t("바로 가기")]],
		"why_title": Say.t("프록시마는 정말 불꽃을 뿜을까요?"),
		"why": Say.t("프록시마 센타우리는 작고 붉은 별인데, 갑자기 불꽃을 뿜는 일이 잦아요. 2019년 5월에는 7초 만에 먼 자외선이 평소의 1만 4천 배까지 밝아졌어요. 이런 별 곁에서도 생명이 살 수 있을지 과학자들이 살펴보고 있어요."),
		"lines": {3: Say.t("다섯 송이가 모두 피었어요! 온실이 환해졌어요."), 2: Say.t("꽃이 피기 시작했어요. 까망잎이가 잎을 흔들어요."), 1: Say.t("잎이 조금 그을렸지만 금방 다시 자랄 거예요.")},
	}


func prepare() -> void:
	stage.view(Vector3(0, 11.0, 28.0), Vector3(0, 4.9, 0))
	stage.put(stage.guest, 15.4, -3.4, 0.0, 9.0)
	_plants = []
	for slot: int in range(5):
		var root := Node3D.new()
		root.position = Vector3(SPOTS[slot], stage.floor_at(SPOTS[slot], 2.2), 2.2)
		stage.props.add_child(root)
		var pot := Clay.part("garden", "pot")
		pot.scale = Vector3.ONE * POT
		pot.rotation.y = PI
		pot.rotation.y = 0.0
		root.add_child(pot)
		pot.rotation.y = PI
		var stages: Array = []
		for name_: String in ["sprout", "bush", "bloom"]:
			var part := Clay.part("garden", name_)
			part.position.y = 0.72 * POT
			part.rotation.y = PI
			part.visible = false
			root.add_child(part)
			stages.append(part)
		_plants.append({"root": root, "stages": stages, "grow": 0.0, "burn": 0.0, "bloomed": false})
	_shade = Clay.part("garden", "shade")
	_shade.scale = Vector3.ONE * 2.7
	stage.props.add_child(_shade)
	_slot = 2
	_x = SPOTS[2]
	_flares = []
	_place_hero(0.0)
	_show_plants()


func begin() -> void:
	_next = 1.6
	_blooms = 0
	for plant: Dictionary in _plants:
		plant["grow"] = 0.0
	pips(5, [])


func result_tip() -> String:
	return Say.t("%d송이 가운데 %d송이가 피었어요.") % [_plants.size(), _blooms] if _blooms > 0 and _blooms < _plants.size() else ""


func press(name_: String) -> void:
	match name_:
		"left": _go(_slot - 1)
		"right": _go(_slot + 1)
		"1", "2", "3", "4", "5": _go(int(name_) - 1)


func _go(slot: int) -> void:
	slot = clampi(slot, 0, 4)
	if slot != _slot:
		_slot = slot
		Sfx.play("hop")


func touch(at: Vector2, kind: String) -> void:
	if kind != "down":
		return
	var best := 0
	for slot: int in range(5):
		var here: Vector2 = stage.on_screen(_plants[slot]["root"].position + Vector3(0, 2, 0))
		var other: Vector2 = stage.on_screen(_plants[best]["root"].position + Vector3(0, 2, 0))
		if absf(here.x - at.x) < absf(other.x - at.x):
			best = slot
	_go(best)


func play(delta: float) -> void:
	_place_hero(delta)
	_next -= delta
	if _next <= 0.0 and time < LONG - 2.0:
		_next = lerpf([2.9, 2.4, 1.9][tier], [2.1, 1.7, 1.25][tier], time / LONG) * (1.4 if easy else 1.0)
		var busy: Array = _flares.map(func(flare: Dictionary) -> int: return flare["slot"])
		var slot := rng.randi() % 5
		for _try: int in range(6):
			if slot in busy or (slot == _slot and rng.randf() < 0.6):
				slot = rng.randi() % 5
		_flare(slot)
	for index_: int in range(_flares.size() - 1, -1, -1):
		var flare: Dictionary = _flares[index_]
		flare["clock"] += delta
		var beam: MeshInstance3D = flare["beam"]
		var paint: StandardMaterial3D = beam.material_override
		if not flare["struck"]:
			var t: float = flare["clock"] / flare["warn"]
			paint.albedo_color = Color(1.0, 0.45, 0.2, 0.10 + 0.22 * t + (0.08 * sin(flare["clock"] * 26.0) if not Settings.value("calm") else 0.0))
			beam.scale = Vector3(1.0 - 0.45 * t, 1.0, 1.0 - 0.45 * t)
			if t >= 1.0:
				_strike(flare)
		else:
			paint.albedo_color.a = maxf(paint.albedo_color.a - delta * 3.2, 0.0)
			if paint.albedo_color.a <= 0.01:
				beam.queue_free()
				_flares.remove_at(index_)
	var blooms := 0
	for slot: int in range(5):
		var plant: Dictionary = _plants[slot]
		plant["burn"] = maxf(plant["burn"] - delta, 0.0)
		var shaded := absf(_x - SPOTS[slot]) < 2.2
		if not shaded and plant["burn"] <= 0.0 and not plant["bloomed"]:
			plant["grow"] += delta / (23.0 if not easy else 19.0)
			if plant["grow"] >= 1.0:
				plant["bloomed"] = true
				pop(Say.t("활짝!"), stage.on_screen(plant["root"].position + Vector3(0, 6.5, 0)), Ui.STAR, 46)
				Sfx.play("star")
		if plant["bloomed"]:
			blooms += 1
	_show_plants()
	var marks: Array = []
	for _count: int in range(blooms):
		marks.append(2)
	pips(5, marks, Say.t("%d초") % int(ceil(maxf(LONG - time, 0.0))))
	_blooms = blooms
	if blooms == 5 or time >= LONG:
		finish_play(3 if blooms == 5 else (2 if blooms >= 3 else 1))


func _place_hero(delta: float) -> void:
	_x = lerpf(_x, SPOTS[_slot], 1.0 - exp(-delta * 16.0)) if delta > 0.0 else float(SPOTS[_slot])
	var moving := absf(_x - SPOTS[_slot]) > 0.25
	stage.put(stage.hero, _x, -2.6, _x * 0.7, 12.0)
	stage.hero.walk_speed = 1.4 if moving else 0.0
	_shade.position = Vector3(_x, 9.2, 1.2)
	_shade.rotation = Vector3(0.12, time * 0.6, 0.0)


func _flare(slot: int) -> void:
	var beam := MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.top_radius = 3.4
	tube.bottom_radius = 2.0
	tube.height = 46.0
	tube.cap_top = false
	tube.cap_bottom = false
	beam.mesh = tube
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.albedo_color = Color(1.0, 0.45, 0.2, 0.1)
	beam.material_override = paint
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.position = _plants[slot]["root"].position + Vector3(0, 23.0, 0)
	stage.props.add_child(beam)
	_flares.append({"slot": slot, "clock": 0.0, "warn": [1.45, 1.15, 0.9][tier] * (1.5 if easy else 1.0), "beam": beam, "struck": false})
	Sfx.play("tick")


func _strike(flare: Dictionary) -> void:
	flare["struck"] = true
	var slot: int = flare["slot"]
	var plant: Dictionary = _plants[slot]
	(flare["beam"].material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.86, 0.6, 0.85)
	stage.shake(0.12)
	var at: Vector2 = stage.on_screen(plant["root"].position + Vector3(0, 8.6, 0))
	if absf(_x - SPOTS[slot]) < 2.2:
		pop(Say.t("막았다!"), at, Ui.STAR, 44)
		Sfx.play("good")
	elif not plant["bloomed"]:
		plant["grow"] = maxf(plant["grow"] - 0.3, 0.0)
		plant["burn"] = 1.2
		pop(Say.t("앗, 뜨거워!"), at, Ui.PAPER, 40)
		Sfx.play("miss")
	else:
		plant["burn"] = 0.6


func _show_plants() -> void:
	for plant: Dictionary in _plants:
		var grow: float = plant["grow"]
		var stage_ := 2 if plant["bloomed"] else (0 if grow < 0.42 else 1)
		var parts: Array = plant["stages"]
		for number: int in range(3):
			parts[number].visible = number == stage_
			if number == stage_:
				var full: float = [lerpf(1.7, 3.0, grow / 0.42), lerpf(1.7, 2.7, (grow - 0.42) / 0.58), 2.7][stage_]
				parts[number].scale = Vector3.ONE * full
				parts[number].rotation.z = sin(time * 1.8 + parts[number].get_instance_id() % 7) * 0.05
				parts[number].set_instance_shader_parameter("tint", Color(1.0, 0.7, 0.5) if plant["burn"] > 0.0 else Color.WHITE)


func auto_play(_delta: float) -> void:
	var soonest := -1.0
	var target := -1
	for flare: Dictionary in _flares:
		if not flare["struck"] and flare["clock"] > soonest:
			soonest = flare["clock"]
			target = flare["slot"]
	if target >= 0:
		show_way(Vector2(target - _slot, 0))
		_go(target)
