extends Node3D
## 태양 돛. 배 앞에 연처럼 펼쳐지는 은빛 네모 천. 가운데로 조금 부풀고, 네 귀퉁이에서 배까지 줄이 이어진다.
## 배의 자(키 5.3)로 짓는다. 배의 코(+Y) 쪽으로 AHEAD 만큼 앞에 뜬다.

const AHEAD := 9.4
const HALF := 6.6                 ## 가운데에서 귀퉁이까지
const NOSE := 5.2

var _cloth := Node3D.new()
var _lines: MeshInstance3D
var _open := 0.0
var _clock := 0.0


func _init() -> void:
	add_child(_cloth)
	_cloth.position.y = AHEAD
	for quarter: int in range(4):
		var panel := MeshInstance3D.new()
		panel.mesh = _panel()
		panel.rotation.y = quarter * PI * 0.5
		var paint := StandardMaterial3D.new()
		paint.albedo_color = Color("#f4ead0") if quarter % 2 == 0 else Color("#dfe7ee")
		paint.metallic = 0.35
		paint.roughness = 0.38
		paint.emission_enabled = true
		paint.emission = Color("#ffe6b4")
		paint.emission_energy_multiplier = 0.32
		paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		panel.material_override = paint
		panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_cloth.add_child(panel)
	for side: int in range(2):
		var boom := MeshInstance3D.new()
		var stick := CylinderMesh.new()
		stick.height = HALF * 2.0
		stick.top_radius = 0.07
		stick.bottom_radius = 0.07
		boom.mesh = stick
		boom.rotation = Vector3(0, side * PI * 0.5, PI * 0.5)
		boom.position.y = -0.1
		var wood := StandardMaterial3D.new()
		wood.albedo_color = Color("#cf3b2e")
		boom.material_override = wood
		_cloth.add_child(boom)
	_lines = MeshInstance3D.new()
	var string := StandardMaterial3D.new()
	string.albedo_color = Color("#f7efdc")
	string.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_lines.material_override = string
	add_child(_lines)
	_show(0.0)


## 한 조각: 가운데와 두 귀퉁이를 잇는 세모. 바깥 변은 안으로 조금 휘고, 가운데는 앞으로 부푼다.
static func _panel() -> ArrayMesh:
	var steps := 10
	var spots := PackedVector3Array()
	var order := PackedInt32Array()
	for ring: int in range(steps + 1):
		var out := ring / float(steps)
		for step: int in range(steps + 1):
			var turn := step / float(steps)
			var edge := Vector2(1, 0).lerp(Vector2(0, 1), turn)
			edge *= 1.0 - 0.16 * sin(PI * turn)
			var flat := edge * out * HALF * 0.985
			spots.append(Vector3(flat.x, 1.25 * sin(PI * minf(out * 0.92, 1.0)) * sin(PI * clampf(turn, 0.0, 1.0)), flat.y))
	for ring: int in range(steps):
		for step: int in range(steps):
			var a := ring * (steps + 1) + step
			var b := a + steps + 1
			order.append_array([a, b, a + 1, a + 1, b, b + 1])
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for spot: Vector3 in spots:
		tool.add_vertex(spot)
	for index: int in order:
		tool.add_index(index)
	tool.generate_normals()
	return tool.commit()


## 접힌 돛을 편다.
func unfold(calm: bool) -> void:
	if calm:
		_show(1.0)
		return
	create_tween().tween_method(_show, 0.0, 1.0, 1.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


func _show(open: float) -> void:
	_open = open
	_cloth.scale = Vector3(maxf(open, 0.02), 0.3 + 0.7 * clampf(open, 0.0, 1.0), maxf(open, 0.02))
	var made := ImmediateMesh.new()
	made.surface_begin(Mesh.PRIMITIVE_LINES)
	for corner: int in range(4):
		var way := Vector3.RIGHT.rotated(Vector3.UP, corner * PI * 0.5)
		made.surface_add_vertex(Vector3(0, NOSE - 0.6, 0) + way * 0.4)
		made.surface_add_vertex(Vector3(0, AHEAD, 0) + way * HALF * open)
	made.surface_end()
	_lines.mesh = made


func _process(delta: float) -> void:
	_clock += delta
	_cloth.rotation.x = 0.03 * sin(_clock * 1.1)
	_cloth.rotation.z = 0.03 * sin(_clock * 0.8 + 1.0)
