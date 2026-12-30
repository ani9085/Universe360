extends "res://scenes/games/game_sheet.gd"
## 뚝딱 공방(화성). 재료 둘을 모루에 올리면 뚝딱이가 두드린다. 만들어진 것도 다시 재료가 된다.
## 뚝딱이는 물건 이름이 아니라 하고 싶은 일을 부탁한다. 돕는 길은 여럿이고 모두 실제 원리를 따른다.
## 옆길로 새서 다른 것을 찾아내도 헛손질로 치지 않는다. 다 만들면 판을 걷고, 이웃이 그 자리에서 써 본다.

const Items := preload("res://scenes/games/workshop_items.gd")
const SHELF := Vector2(36, 128)
const SHELF_WIDE := 590.0
const SLOTS := [Rect2(664, 176, 140, 156), Rect2(888, 176, 140, 156)]

## 완성품을 들고 하는 말
const JOYS := {
	"scope": "보인다! 저 파란 점이 지구지?", "house": "두꺼운 벽 덕분에 하나도 안 추워!", "igloo": "얼음집인데 안은 포근해. 신기하다!", "warmbrick": "따끈따끈해. 밤새 껴안고 잘래!",
	"fuel": "부릉! 배달선이 다시 숨을 쉬어!", "lamp": "와, 동굴 벽이 반짝거려!", "torch": "활활 탄다! 그림자놀이도 할 수 있겠어.", "rocket": "잘 다녀와! 지구에 안부 전해 줘!",
	"greenhouse": "안이 따뜻해! 토마토도 심어야지.", "lettuce": "아삭! 화성에서 먹는 첫 상추야!",
}
const USE_LONG := 5.0                      ## 써 보는 시간(초)

var _shelf: Array = []
var _new: Dictionary = {}                ## 갓 만든 것 → 반짝임이 남은 시간
var _slots: Array = ["", ""]
var _wish: Dictionary = {}
static var _asked := {}                   ## 어려움마다 지난번에 들은 부탁. 다음에는 다른 부탁을 한다
var _target := ""                         ## 부탁을 들어준 완성품
var _done_thing: Node3D
var _flame: MeshInstance3D
var _cursor := 0
var _wasted := 0
var _streak := 0
var _tried: Array = []                  ## 이번 판에서 안 되었던 짝. 같은 짝을 또 올리면 다음에 올릴 것을 바로 귀띔한다
var _heard: Array = []                  ## 이번 판에서 이미 들은, 안 되는 까닭
var _state := "pick"                      ## pick → strike → show
var _clock := 0.0
var _made: Array = []
var _drag := ""
var _drag_at := Vector2.ZERO
var _drag_from := Vector2.ZERO
var _words: Label
var _title: Label


func info() -> Dictionary:
	return {
		"style": "board",
		"goal": Say.t("부탁을 듣고, 재료를 둘씩 두드려 도울 방법을 찾아요."),
		"how": [Say.t("선반의 재료 두 가지를 모루에 올리면 뚝딱이가 두드려요."), Say.t("새로 생긴 것도 다시 재료가 돼요. 같은 것 두 개를 올려도 돼요. 답은 하나가 아니에요."), [["←", "↑", "→"], Say.t("고르기")], [["Space"], Say.t("모루에 올리기")]],
		"keys": [[["Space"], Say.t("올리기")], [["Z"], Say.t("내려놓기")]],
		"why_title": Say.t("화성에서는 왜 만들어 써야 할까요?"),
		"why": Say.t("화성까지 짐을 나르는 데는 반년이 넘게 걸려요. 그래서 화성의 얼음과 공기, 흙으로 산소와 연료를 만드는 방법을 연구하고 있어요. 탐사차 퍼서비어런스는 화성 공기에서 산소를 만드는 데 열여섯 번 성공했어요."),
		"lines": {3: Say.t("헛손질이 거의 없었어요! 뚝딱이들이 조수로 삼고 싶대요."), 2: Say.t("두드리고 또 두드려서 해냈어요."), 1: Say.t("재료를 듬뿍 썼지만 끝까지 만들어 냈어요.")},
	}


func prepare() -> void:
	sit_beside_board()
	board.visible = true
	_target = ""
	if _words == null:
		_title = board_text(Rect2(36, 12, 760, 88), "", 34)
		_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_title.add_theme_font_override("font", Ui.font("title"))
		_words = board_text(Rect2(656, 552, 380, 130))


func begin() -> void:
	board_heed = (SLOTS[0] as Rect2).merge(SLOTS[1])   # 재료를 올리는 두 칸
	var asks: Array = Items.WISHES.filter(func(one: Dictionary) -> bool: return one["tier"] == tier)
	var pick := 0 if not _asked.has(tier) and tier == 0 else rng.randi() % asks.size()
	if _asked.has(tier) and pick == _asked[tier]:
		pick = (pick + 1) % asks.size()
	_asked[tier] = pick
	_wish = asks[pick]
	_target = ""
	_shelf = (_wish["shelf"] as Array).duplicate()
	_new = {}
	_slots = ["", ""]
	_cursor = 0
	_wasted = 0
	_streak = 0
	_heard = []
	_tried = []
	_state = "pick"
	_drag = ""
	write(_title, Say.t(_wish["words"]))
	write(_words, Say.t("무엇을 만들면 도울 수 있을까요? 재료를 모루에 올려 보세요."))


## 선반이 넉넉하면 한 줄에 다섯, 찾아낸 것이 많아지면 여섯이나 일곱
func _columns() -> int:
	return 5 if _shelf.size() <= 20 else (6 if _shelf.size() <= 30 else 7)


func _cell(slot: int) -> Rect2:
	var columns := _columns()
	var wide := SHELF_WIDE / columns - 6.0
	var high := Vector2(wide, minf(wide * 1.2, 134.0))
	return Rect2(SHELF + Vector2(slot % columns, slot / columns) * (high + Vector2(6, 6)), high)


func press(name_: String) -> void:
	if _state == "use" or not _target.is_empty():
		if _state == "use" and _clock > 1.6 and name_ == "act":
			_clock = USE_LONG
		return
	if _state == "show":
		_state = "pick"
	match name_:
		"left": _cursor = wrapi(_cursor - 1, 0, _shelf.size())
		"right": _cursor = wrapi(_cursor + 1, 0, _shelf.size())
		"up": _cursor = _cursor - _columns() if _cursor >= _columns() else _cursor
		"down": _cursor = mini(_cursor + _columns(), _shelf.size() - 1)
		"act": _put(_shelf[_cursor])
		"undo": _take()


func _put(item: String) -> void:
	if _state == "show":
		_state = "pick"
	if _state != "pick":
		return
	var slot := 0 if _slots[0].is_empty() else 1
	_slots[slot] = item
	Sfx.play("pop")
	if not _slots[0].is_empty() and not _slots[1].is_empty():
		_state = "strike"
		_clock = 0.0


func _take() -> void:
	if _state != "pick":
		return
	if not _slots[1].is_empty():
		_slots[1] = ""
	else:
		_slots[0] = ""
	Sfx.play("tick")


func touch(at: Vector2, kind: String) -> void:
	if not _target.is_empty():
		if kind == "down":
			press("act")
		return
	match kind:
		"down":
			for slot: int in range(2):
				if SLOTS[slot].has_point(at) and not _slots[slot].is_empty() and _state == "pick":
					_slots[slot] = ""
					Sfx.play("tick")
					return
			for slot: int in range(_shelf.size()):
				if _cell(slot).has_point(at):
					_cursor = slot
					_drag = _shelf[slot]
					_drag_at = at
					_drag_from = at
		"move":
			_drag_at = at
		"up":
			if not _drag.is_empty():
				# 제자리에서 놓으면 누른 것으로, 모루 근처에 놓으면 옮긴 것으로 본다
				if at.distance_to(_drag_from) < 24.0 or at.x > 600.0:
					_put(_drag)
				_drag = ""


func play(delta: float) -> void:
	_clock += delta
	for item: String in _new.keys():
		_new[item] -= delta
		if _new[item] <= 0.0:
			_new.erase(item)
	if _state == "strike":
		var before := _clock - delta
		for beat: float in [0.28, 0.62]:
			if before < beat and _clock >= beat:
				Sfx.play("thud")
				stage.guest.hop(0.25)
		if _clock > 0.85:
			_forge()
	elif _state == "show" and _clock > 2.2 and not _target.is_empty():
		if stage == null:
			_finish()
		else:
			_use()
	elif _state == "use":
		_using(delta)
		if _clock >= USE_LONG:
			_finish()


func _finish() -> void:
	finish_play(3 if _wasted <= 1 else (2 if _wasted <= 4 else 1))


## 판을 걷고, 이웃이 완성품을 그 자리에서 써 본다.
func _use() -> void:
	_state = "use"
	_clock = 0.0
	board.visible = false
	_canvas.queue_redraw()
	_guide.visible = false
	stage.put(stage.guest, 5.4, -0.6, 1.0, 9.0)
	stage.put(stage.hero, -8.8, -1.6, -1.0, 7.0)
	_done_thing = Node3D.new()
	stage.props.add_child(_done_thing)
	var floor_: float = stage.floor_at(-2.4, -4.0)
	_done_thing.position = Vector3(-2.4, floor_, -4.0)
	var tall := 0.0
	match _target:
		"scope":
			_done_thing.position = Vector3(-0.6, stage.floor_at(-0.6, 0.6), 0.6)
			_build_scope()
			stage.put(stage.guest, 2.8, 2.2, -9.0, -8.0)
			tall = 5.0
		"house", "igloo":
			var prop := Clay.prop({"house": "forgehut", "igloo": "igloo"}[_target])
			tall = _fit(prop, 11.0)
			prop.rotation.y = PI
			_done_thing.position = Vector3(-2.0, stage.floor_at(-2.0, -5.0), -5.0)
		"greenhouse":
			_build_greenhouse()
			tall = 7.0
		"rocket", "fuel":
			var ship := Clay.prop("ship")
			tall = _fit(ship, 9.5)
			_flame = MeshInstance3D.new()
			var cone := CylinderMesh.new()
			cone.top_radius = 1.15
			cone.bottom_radius = 0.05
			cone.height = 4.2
			_flame.mesh = cone
			var paint_ := StandardMaterial3D.new()
			paint_.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			paint_.albedo_color = Ui.STAR
			_flame.material_override = paint_
			_flame.position.y = -1.4
			_flame.visible = false
			_done_thing.add_child(_flame)
		_:
			tall = _set_down()
	stage.view(Vector3(-1.0, 8.4 + tall * 0.1, 27.0), Vector3(-1.0, 4.4 + tall * 0.14, -1.5), 0.0)
	if not Settings.value("calm"):
		_done_thing.scale = Vector3.ONE * 0.2
		var tween := _done_thing.create_tween()
		tween.tween_property(_done_thing, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Sfx.play("unfurl", 0.8)
	stage.guest.feel("wow", 3.0)
	stage.hero.feel("happy", 3.0)
	stage.hero.cheer(1.2)


## 모형을 키 tall 로 맞추어 세우고 그 키를 돌려준다.
func _fit(prop: Node3D, tall: float) -> float:
	_done_thing.add_child(prop)
	var box := AABB()
	for node: Node in prop.get_children():
		if node is MeshInstance3D and node.mesh != null:
			var one: AABB = node.transform * node.mesh.get_aabb()
			box = one if box.size == Vector3.ZERO else box.merge(one)
	var times := tall / maxf(box.size.y, 0.01)
	prop.scale = Vector3.ONE * times
	prop.position.y = -box.position.y * times
	return tall


## 다리 셋에 얹은 망원경. 왼쪽 위 하늘을 겨눈다.
func _build_scope() -> void:
	for turn: int in range(3):
		var leg := _bar(0.13, 4.0, Ui.WOOD_DEEP)
		var way := Vector3(sin(TAU * turn / 3.0 + 0.4), 0, cos(TAU * turn / 3.0 + 0.4))
		leg.transform = Transform3D(Basis(way.cross(Vector3.UP).normalized(), 0.42), Vector3(0, 1.75, 0) + way * 0.8)
		_done_thing.add_child(leg)
	var tube_ := Node3D.new()
	tube_.position = Vector3(0, 3.8, 0)
	tube_.transform.basis = Basis(Quaternion(Vector3.UP, Vector3(-0.72, 0.52, -0.46).normalized()))
	for ring: Array in [[0.62, 2.6, 0.9, Ui.POSTBOX], [0.46, 2.0, -1.2, Ui.STAMP_PAPER], [0.76, 0.5, 2.3, Ui.STAR], [0.34, 0.5, -2.3, Ui.INK]]:
		var piece := _bar(ring[0], ring[1], ring[3])
		piece.position.y = ring[2]
		tube_.add_child(piece)
	_done_thing.add_child(tube_)


func _bar(radius: float, tall: float, color: Color, glow: float = 0.16) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = tall
	mesh.radial_segments = 20
	mesh.rings = 1
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = Clay.material("clay")
	node.set_instance_shader_parameter("tint", color)
	node.set_instance_shader_parameter("warm_glow", glow)
	return node


## 화성의 유리 온실: 흙판 위에 쇠 뼈대와 유리 지붕을 씌우고 상추를 줄지어 심는다.
func _build_greenhouse() -> void:
	var bed := _bar(6.0, 1.0, Color("#a4512f"))
	(bed.mesh as CylinderMesh).radial_segments = 48
	bed.position.y = 0.5
	_done_thing.add_child(bed)
	for spot: Vector2 in [Vector2(0, 2.6), Vector2(-3.0, 1.0), Vector2(3.0, 1.0), Vector2(-1.7, -2.2), Vector2(1.7, -2.2)]:
		var one := _lettuce(1.25)
		one.position = Vector3(spot.x, 1.0, spot.y)
		_done_thing.add_child(one)
	for turn: int in range(4):
		var hoop := MeshInstance3D.new()
		var ring := TorusMesh.new()
		ring.inner_radius = 5.72
		ring.outer_radius = 6.0
		ring.rings = 48
		ring.ring_segments = 8
		hoop.mesh = ring
		hoop.material_override = Clay.material("clay")
		hoop.set_instance_shader_parameter("tint", Ui.STAMP_PAPER)
		hoop.set_instance_shader_parameter("warm_glow", 0.2)
		hoop.transform = Transform3D(Basis(Vector3.UP, PI * turn / 4.0) * Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 1.0, 0))
		_done_thing.add_child(hoop)
	var roof := MeshInstance3D.new()
	var dome := SphereMesh.new()
	dome.radius = 5.8
	dome.height = 5.8
	dome.is_hemisphere = true
	roof.mesh = dome
	roof.position.y = 1.0
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.78, 0.93, 0.98, 0.24)
	glass.roughness = 0.1
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	roof.material_override = glass
	roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_done_thing.add_child(roof)


## 상추 한 포기: 겉잎 여섯 장이 벌어지고 속잎이 동그랗게 선다.
func _lettuce(big: float) -> Node3D:
	var root := Node3D.new()
	for leaf: int in range(9):
		var inner := leaf >= 6
		var way := Vector3(sin(TAU * leaf / 6.0 + (0.5 if inner else 0.0)), 0, cos(TAU * leaf / 6.0 + (0.5 if inner else 0.0)))
		var blade := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.5
		ball.height = 1.0
		ball.radial_segments = 14
		ball.rings = 7
		blade.mesh = ball
		blade.material_override = Clay.material("clay")
		blade.set_instance_shader_parameter("tint", Color("#a9d86a") if inner else Color("#5fae4a"))
		blade.set_instance_shader_parameter("warm_glow", 0.25)
		var lean := 0.35 if inner else 0.95
		blade.transform = Transform3D(Basis(Vector3.UP.cross(way).normalized(), lean) * Basis(Vector3.UP, atan2(way.x, way.z)), way * (0.25 if inner else 0.55) + Vector3(0, 0.62 if inner else 0.45, 0))
		blade.scale = Vector3(1.0, 1.35, 0.34)
		root.add_child(blade)
	root.scale = Vector3.ONE * big
	return root


## 손 닿는 곳에 놓고 쓰는 것: 전등, 횃불, 따끈한 벽돌, 상추 쟁반
func _set_down() -> float:
	_done_thing.position = Vector3(-1.4, stage.floor_at(-1.4, 0.4), 0.4)
	match _target:
		"lamp", "torch":
			var warm := Color("#fff0b0") if _target == "lamp" else Color("#ff9d4a")
			if _target == "lamp":
				_fit(Clay.prop("lamp"), 8.0)
			else:
				var pole := _bar(0.34, 5.0, Ui.WOOD_DEEP)
				pole.position.y = 2.5
				_done_thing.add_child(pole)
				var cup := _bar(0.72, 0.7, Ui.INK)
				cup.position.y = 5.0
				_done_thing.add_child(cup)
				# 불꽃 세 겹. 둥근 밑동 위에 뾰족한 끝을 얹는다
				for part: Array in [[1.05, 2.6, Color("#f0642c"), 0.0], [0.72, 1.7, Color("#ffb03a"), 0.45], [0.40, 0.9, Color("#fff0b0"), 0.85]]:
					var tongue := Node3D.new()
					tongue.name = "tongue%d" % _done_thing.get_child_count()
					tongue.position = Vector3(0, 5.3, part[3])
					var ball := SphereMesh.new()
					ball.radius = part[0]
					ball.height = part[0] * 2.0
					var tip := CylinderMesh.new()
					tip.top_radius = 0.0
					tip.bottom_radius = part[0] * 0.93
					tip.height = part[1]
					var paint_ := StandardMaterial3D.new()
					paint_.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
					paint_.albedo_color = part[2]
					for shape: Array in [[ball, part[0]], [tip, part[0] * 1.35 + part[1] * 0.5]]:
						var piece := MeshInstance3D.new()
						piece.mesh = shape[0]
						piece.material_override = paint_
						piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
						piece.position.y = shape[1]
						tongue.add_child(piece)
					_done_thing.add_child(tongue)
			var light := OmniLight3D.new()
			light.light_color = warm
			light.light_energy = 3.0
			light.omni_range = 26.0
			light.position = Vector3(0, 6.6, 2.4)
			_done_thing.add_child(light)
			return 7.0
		"lettuce":
			var tray := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(8.0, 1.1, 3.0)
			tray.mesh = box
			tray.material_override = Clay.material("clay")
			tray.set_instance_shader_parameter("tint", Ui.STAMP_PAPER)
			tray.set_instance_shader_parameter("warm_glow", 0.2)
			tray.position.y = 0.55
			_done_thing.add_child(tray)
			for number: int in range(3):
				var one := _lettuce(1.7)
				one.position = Vector3((number - 1) * 2.6, 1.0, 0)
				_done_thing.add_child(one)
			return 4.0
		_:
			for number: int in range(3):
				var brick := MeshInstance3D.new()
				var block := BoxMesh.new()
				block.size = Vector3(3.6, 1.5, 1.9)
				brick.mesh = block
				brick.material_override = Clay.material("clay")
				brick.set_instance_shader_parameter("tint", Color("#c4532c"))
				brick.set_instance_shader_parameter("warm_glow", 0.22)
				brick.position = Vector3([-1.95, 1.95, 0.0][number], [0.75, 0.75, 2.3][number], 0)
				_done_thing.add_child(brick)
				for hole: float in [-1.0, 0.0, 1.0]:
					var dent := _bar(0.3, 0.1, Color("#7a2c14"))
					dent.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), brick.position + Vector3(hole, 0, 0.94))
					_done_thing.add_child(dent)
			var ember := OmniLight3D.new()
			ember.light_color = Color("#ff8a3c")
			ember.light_energy = 1.3
			ember.omni_range = 16.0
			ember.position = Vector3(0, 3.4, 3.2)
			_done_thing.add_child(ember)
			return 3.0


## 써 보는 동안의 움직임
func _using(delta: float) -> void:
	var before := _clock - delta
	match _target:
		"scope":
			stage.guest.look(0.0, 0.42)
		"rocket":
			if before < 1.5 and _clock >= 1.5:
				_flame.visible = true
				Sfx.play("launch", 0.8)
				stage.shake(0.25)
			if _clock > 1.9:
				var up := _clock - 1.9
				_done_thing.position.y += delta * up * 15.0
				_flame.scale = Vector3(1.0, 1.0 + 0.25 * sin(_clock * 40.0), 1.0)
				for doll: Node3D in [stage.guest, stage.hero]:
					doll.look(0.0, 0.45)
		"fuel":
			if before < 1.3 and _clock >= 1.3:
				_flame.visible = true
				Sfx.play("launch", 0.6)
			_flame.scale = Vector3(1.0, 0.6 + 0.2 * sin(_clock * 40.0), 1.0)
			_done_thing.position.y = stage.floor_at(-2.4, -4.0) + (0.0 if _clock < 1.3 else 2.4 * smoothstep(1.3, 2.4, _clock) + 0.25 * sin(_clock * 5.0))
		"torch":
			for node: Node in _done_thing.get_children():
				if node.name.begins_with("tongue"):
					(node as Node3D).scale = Vector3(1.0 + 0.10 * sin(_clock * 17.0), 1.0 + 0.16 * sin(_clock * 23.0 + 1.0), 1.0)
	if before < 1.5 and _clock >= 1.5:
		say(Say.t(JOYS[_target]), USE_LONG - 1.5)
		Sfx.play("friend")


func result_tip() -> String:
	if _wish.is_empty() or _target.is_empty():
		return ""
	for way: Array in _wish["ways"]:
		if way[0] not in _shelf:
			return Say.t("다른 길도 있어요.") + " " + Say.t(way[1])
	return Say.t("이 부탁을 돕는 길을 모두 찾았어요!")


func _forge() -> void:
	_state = "show"
	_clock = 0.0
	_made = []
	var recipe := Items.mix(_slots[0], _slots[1])
	var near := Items.near(_slots[0], _slots[1])
	var pair := _slots.duplicate()
	pair.sort()
	var twice: bool = recipe.is_empty() and pair in _tried
	if recipe.is_empty() and not twice:
		_tried.append(pair)
	if recipe.is_empty() and not near.is_empty() and near not in _heard:
		_heard.append(near)          # 처음 듣는 까닭은 헛손질이 아니다
		write(_words, Say.t(near))
		Sfx.play("pop")
	elif recipe.is_empty():
		_wasted += 1
		_streak += 1
		var both: String = Say.both(Korean.josa(Say.t(Items.NAMES[_slots[0]]), "와"), Say.t(Items.NAMES[_slots[1]])) if _slots[0] != _slots[1] else Say.t("%s 두 개") % Say.t(Items.NAMES[_slots[0]])
		write(_words, Say.t("%s만으로는 아무 일도 일어나지 않아요.") % both if near.is_empty() else Say.t(near))
		Sfx.play("miss")
		if _streak >= 2 or twice:
			_hint()
	else:
		_streak = 0
		_made = (recipe[2] as Array).duplicate()
		var fresh := false
		for item: String in _made:
			if item not in _shelf:
				_shelf.append(item)
				fresh = true
			_new[item] = 2.4
		write(_words, Say.t(recipe[3]))
		for item: String in _made:
			if _target.is_empty() and item in _wish["answers"]:
				_target = item
		if not _target.is_empty():
			Sfx.play("mission")
			stage.guest.cheer(1.6)
			stage.hero.cheer(1.4)
		else:
			Sfx.play("found" if fresh else "good")
	_slots = ["", ""]


## 다음에 올릴 두 가지를 귀띔한다. 지금 가진 것으로 도울 수 있는 가장 짧은 길의 첫 단계다.
func _hint() -> void:
	var step := _next_step()
	if not step.is_empty():
		var both: String = Say.t("%s 두 개") % Say.t(Items.NAMES[step[0]]) if step[0] == step[1] else Say.both(Korean.josa(Say.t(Items.NAMES[step[0]]), "와"), Say.t(Items.NAMES[step[1]]))
		say(Say.t("%s, 같이 두드려 볼까?") % both, 4.0)


func _next_step() -> Array:
	var way := Items.way_for(_wish, _shelf)
	return [] if way.is_empty() else way[0]


func paint(c: Control) -> void:
	# 부탁받은 것
	c.draw_rect(Rect2(0, 0, board_size.x, 108), Color(ink_b, 0.16))
	words_beside(c, Say.t("헛손질 %d번") % _wasted, Vector2(board_size.x - 28, 54), -1, Ui.BODY, Ui.INK, "bold")
	# 선반
	for slot: int in range(_shelf.size()):
		_card(c, _shelf[slot], _cell(slot), slot == _cursor, _new.has(_shelf[slot]))
	# 모루와 망치
	_anvil(c)
	for slot: int in range(2):
		var area: Rect2 = SLOTS[slot]
		if _slots[slot].is_empty():
			for side: Array in [[area.position, Vector2(area.end.x, area.position.y)], [Vector2(area.end.x, area.position.y), area.end], [area.end, Vector2(area.position.x, area.end.y)], [Vector2(area.position.x, area.end.y), area.position]]:
				c.draw_dashed_line(side[0], side[1], Color(ink_a, 0.6), 3.0, 9.0)
		else:
			var shift := Vector2.ZERO
			if _state == "strike":
				shift = Vector2(lerpf(0.0, 100.0 if slot == 0 else -100.0, smoothstep(0.0, 0.25, _clock)), 0)
			_card(c, _slots[slot], Rect2(area.position + shift, area.size), false, false)
	if _state != "strike" and not (_state == "show" and not _made.is_empty()):
		words_at(c, "+", Vector2(846, 254), 60, ink_a, "title")
	if _state == "strike":
		_hammer(c, Vector2(846, 246), -1.1 + 1.15 * absf(sin(_clock * PI / 0.34 - 0.6)))
	elif _state == "show":
		for number: int in range(_made.size()):
			var grow := 1.0 if Settings.value("calm") else minf(_clock / 0.18, 1.0)
			var spot := Vector2(846.0 + (number - (_made.size() - 1) * 0.5) * 180.0, 244.0)
			var high := Vector2(168, 190) * lerpf(0.6, 1.0, grow)
			c.draw_circle(spot, 116.0 * grow, Color(Ui.STAR, 0.35), true, -1.0, true)
			_card(c, _made[number], Rect2(spot - high * 0.5, high), false, true)
	if not _drag.is_empty() and _drag_at.distance_to(_drag_from) > 10.0:
		_card(c, _drag, Rect2(_drag_at - Vector2(56, 67), Vector2(112, 134)), true, false)


func _card(c: Control, item: String, area: Rect2, chosen: bool, shining: bool) -> void:
	c.draw_rect(Rect2(area.position + Vector2(0, 4), area.size), Color(Ui.NIGHT, 0.18))
	paper_box(c, area, Ui.STAMP_PAPER, Ui.AIRBLUE if chosen else ink_a, 5 if chosen else 2)
	var side := minf(area.size.x - 22.0, area.size.y - 44.0)
	_item(c, item, Rect2(area.position + Vector2((area.size.x - side) * 0.5, 9), Vector2(side, side)), 1.0)
	var called := Say.t(Items.NAMES[item])
	words_folded(c, called, Vector2(area.get_center().x, area.end.y - 18), 20 if called.length() < 5 else 18, area.size.x - 14.0)
	if shining:
		c.draw_colored_polygon(Stamp.star_points(area.position + Vector2(area.size.x - 4, 4), 15.0), Ui.STAR)


func _item(c: Control, item: String, area: Rect2, _strength: float) -> void:
	Stamp.paint(c, Items.ART[item], ink, area.size.x / 100.0, area.position)


func _anvil(c: Control) -> void:
	var base := Vector2(846, 344)
	var dark := ink(3)
	# 통나무 받침 위의 모루: 뿔, 얼굴, 허리, 발
	c.draw_rect(Rect2(base + Vector2(-104, 128), Vector2(208, 62)), Color(ink_a, 0.55))
	for ring: float in [-70.0, -28.0, 14.0, 56.0]:
		c.draw_line(base + Vector2(ring, 134), base + Vector2(ring + 6.0, 184), Color(ink_a, 0.9), 3.0, true)
	c.draw_colored_polygon(PackedVector2Array([base + Vector2(-150, 0), base + Vector2(132, 0), base + Vector2(204, 12), base + Vector2(126, 46), base + Vector2(66, 52), base + Vector2(52, 92),
			base + Vector2(104, 112), base + Vector2(104, 130), base + Vector2(-104, 130), base + Vector2(-104, 112), base + Vector2(-52, 92), base + Vector2(-66, 52), base + Vector2(-150, 46)]), dark)
	c.draw_line(base + Vector2(-144, 7), base + Vector2(130, 7), Color(Ui.STAMP_PAPER, 0.5), 4.0, true)


func _hammer(c: Control, at: Vector2, angle: float) -> void:
	c.draw_set_transform(at + Vector2(120, -90), angle, Vector2.ONE)
	c.draw_line(Vector2(0, 0), Vector2(-120, 0), ink_b, 15.0, true)
	c.draw_rect(Rect2(-168, -52, 56, 104), ink_a)
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func auto_play(_delta: float) -> void:
	if _state in ["strike", "use"] or _clock < 0.4 or not _target.is_empty():
		return
	var step := _next_step()
	if step.is_empty():
		return
	show_key("act")
	_put(step[0] if _slots[0].is_empty() else step[1])
	_clock = 0.0
