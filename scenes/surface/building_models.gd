extends RefCounted
## 기지 시설과 자원 더미의 점토 모형. 앞은 -Z, 바닥은 y=0.
## 가동 중이면 숨쉬듯 움직이고 도는 조각이 돌며, 쉬면 머리 위에 Zz, 멈추면 ! 가 뜬다.

const Ui := preload("res://src/ui/ui_kit.gd")
const Clay := preload("res://scenes/common/clay.gd")

const SIZE := 3.5
const PILE_SIZE := 3.3
## 도는 조각의 축과 빠르기(라디안/초)
const SPIN := {"miner": [Vector3.UP, 5.0], "lab": [Vector3.UP, 0.28], "assembler": [Vector3.BACK, 1.6]}
const HEIGHT := {"solar": 4.0, "miner": 4.2, "refiner": 3.6, "storage": 3.2, "lab": 3.3, "assembler": 3.3, "fuel_plant": 3.4}
const MARKS := {"waiting": "Zz", "stopped": "!"}


static func create(type: String) -> Node3D:
	var root := Node3D.new()
	var body := Clay.prop(type)
	body.name = "Body"
	body.scale = Vector3.ONE * SIZE
	root.add_child(body)
	if SPIN.has(type) and body.has_node("spin"):
		root.set_meta("spinner", [body.get_node("spin"), SPIN[type][0], SPIN[type][1]])
	var mark := Label3D.new()
	mark.name = "Mark"
	mark.font = Ui.font("title")
	mark.font_size = 96
	mark.pixel_size = 0.045
	mark.outline_size = 22
	mark.outline_modulate = Ui.PAPER
	mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	mark.position.y = (float(HEIGHT.get(type, 3.4)) + 0.7) * SIZE
	mark.visible = false
	root.add_child(mark)
	root.set_meta("status", mark)
	root.set_meta("beat", float(absi(hash(type)) % 100) * 0.07)
	return root


## kind: running | waiting | stopped
static func set_status(building: Node3D, kind: String) -> void:
	var mark: Label3D = building.get_meta("status")
	mark.visible = false
	mark.text = str(MARKS.get(kind, ""))
	mark.modulate = Ui.POSTBOX if kind == "stopped" else Ui.INK
	building.set_meta("running", kind == "running")


static func show_mark(building: Node3D, shown: bool) -> void:
	var mark: Label3D = building.get_meta("status")
	mark.visible = shown and not mark.text.is_empty()


## 가동 중인 시설을 살아 있는 듯 움직인다.
static func animate(building: Node3D, time: float, delta: float, calm: bool) -> void:
	if not building.get_meta("running", false):
		return
	if building.has_meta("spinner"):
		var spinner: Array = building.get_meta("spinner")
		(spinner[0] as Node3D).rotate_object_local(spinner[1], float(spinner[2]) * delta)
	if not calm:
		var breath := sin(time * 3.1 + float(building.get_meta("beat"))) * 0.018
		(building.get_node("Body") as Node3D).scale = Vector3(1.0 - breath, 1.0 + breath * 1.6, 1.0 - breath) * SIZE


## 반투명 미리보기로 만든다.
static func make_ghost(building: Node3D, valid: bool) -> void:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(Ui.STAR, 0.62) if valid else Color(Ui.POSTBOX, 0.55)
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for child: Node in building.find_children("*", "MeshInstance3D", true, false):
		var instance: MeshInstance3D = child
		instance.material_override = paint
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## 자원 더미. resource: ore | ice | silicon
static func deposit(resource: String, seed_: int) -> Node3D:
	var root := Node3D.new()
	var pile := Clay.prop(resource)
	pile.scale = Vector3.ONE * PILE_SIZE
	pile.rotation.y = float(absi(seed_) % 628) * 0.01
	root.add_child(pile)
	return root
