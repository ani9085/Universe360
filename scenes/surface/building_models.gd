extends RefCounted
## 기지 시설·자원 더미·착륙장의 3D 모형. 기본 도형을 조합해 코드로 만든다(자체 제작, 외부 자산 없음).
## 시설은 장난감처럼 둥글고 파스텔 색이며 눈이 달려 있다.
## create(type) 이 돌려주는 노드에는 메타 정보가 붙는다:
##   "spinners": 가동 중일 때 돌릴 노드 목록 [[노드, 축, 속도], ...]
##   "status": 상태 표시등(MeshInstance3D)
## 움직이지 않는 부분은 한 덩어리로 합쳐 그리기 호출을 줄인다.

const BodyStyle := preload("res://scenes/space/body_style.gd")
const Merger := preload("res://scenes/common/mesh_merger.gd")

const CREAM := Color(0.99, 0.95, 0.86)
const INK := Color(0.16, 0.16, 0.24)
const BLUSH := Color(1.0, 0.6, 0.66)
const WARM := Color(1.0, 0.82, 0.45)
const COLORS := {
	"solar": Color(0.45, 0.72, 1.0), "miner": Color(1.0, 0.68, 0.38), "refiner": Color(1.0, 0.55, 0.5),
	"storage": Color(1.0, 0.86, 0.45), "lab": Color(0.76, 0.68, 1.0), "assembler": Color(0.55, 0.88, 0.76),
	"fuel_plant": Color(0.6, 0.92, 0.6),
}
const STATUS_COLORS := {
	"running": Color(0.3, 1.0, 0.45), "stopped": Color(1.0, 0.25, 0.2), "waiting": Color(1.0, 0.8, 0.25),
}
const DEPOSIT_COLORS := {
	"ore": Color(0.78, 0.42, 0.2), "ice": Color(0.72, 0.92, 1.0), "silicon": Color(0.6, 0.48, 0.82),
}


static func create(type: String) -> Node3D:
	var root := Node3D.new()
	var spinners: Array = []
	var paint: Color = COLORS.get(type, Color(0.85, 0.85, 0.9))
	var body := _matte(paint)
	var cream := _matte(CREAM)
	var soft := _matte(paint.lightened(0.45))
	var dark := _matte(Color(0.42, 0.44, 0.55))
	_cylinder(root, 6.6, 6.9, 1.4, Vector3(0, -0.4, 0), soft)
	match type:
		"solar":
			# 해바라기 발전기: 줄기 끝의 둥근 판이 해를 본다.
			_dome(root, 2.4, 2.2, Vector3(0, 0.3, 0), cream)
			_face(root, Vector3(0, 1.3, 2.1), 0.75)
			for index: int in range(3):
				var angle := TAU * index / 3.0 + 0.5
				var foot := Vector3(cos(angle) * 3.6, 0, sin(angle) * 3.6)
				var stalk := _cylinder(root, 0.22, 0.3, 4.6 + index * 0.9, foot + Vector3(0, 2.3 + index * 0.45, 0), _matte(Color(0.5, 0.8, 0.55)))
				stalk.rotation_degrees = Vector3(0, 0, 0)
				var head := Node3D.new()
				head.position = foot + Vector3(0, 4.9 + index * 0.9, 0)
				head.rotation_degrees = Vector3(-38.0, -rad_to_deg(angle) + 90.0, 0)
				root.add_child(head)
				_cylinder(head, 2.7, 2.7, 0.22, Vector3(0, -0.12, 0), _glowing(WARM, 0.25))
				_cylinder(head, 2.2, 2.2, 0.3, Vector3.ZERO, _glowing(Color(0.2, 0.42, 0.95), 0.35))
		"miner":
			# 두더지 채굴기: 통통한 몸에 줄무늬 드릴 모자.
			_capsule(root, 3.3, 7.4, Vector3(0, 4.0, 0), body)
			_sphere(root, 2.5, Vector3(0, 3.0, 1.6), cream, Vector3(1.0, 1.0, 0.6))
			_face(root, Vector3(0, 5.2, 3.0), 1.0)
			for side: float in [-1.0, 1.0]:
				_sphere(root, 1.1, Vector3(side * 3.3, 2.6, 0.6), dark, Vector3(0.6, 1.0, 1.0))
			var drill := Node3D.new()
			drill.position = Vector3(0, 8.0, 0)
			root.add_child(drill)
			_cylinder(drill, 0.0, 2.5, 4.4, Vector3(0, 2.0, 0), _matte(Color(0.75, 0.78, 0.86)))
			for stripe: int in range(4):
				var band := _box(drill, Vector3(3.2 - stripe * 0.75, 0.3, 0.5), Vector3(0, 0.6 + stripe * 0.95, 0), _matte(Color(1.0, 0.45, 0.42)))
				band.rotation_degrees = Vector3(0, stripe * 45.0, 0)
			spinners.append([drill, Vector3.UP, 5.0])
		"refiner":
			# 주전자 정제기: 둥근 솥과 주둥이, 뚜껑 꼭지.
			_sphere(root, 4.3, Vector3(0, 4.0, 0), body, Vector3(1.0, 0.86, 1.0))
			_dome(root, 2.6, 1.6, Vector3(0, 7.3, 0), cream)
			_sphere(root, 0.7, Vector3(0, 8.9, 0), _matte(Color(1.0, 0.82, 0.45)))
			var spout := _cylinder(root, 0.7, 1.1, 4.2, Vector3(-4.6, 5.2, 0), body)
			spout.rotation_degrees = Vector3(0, 0, 52.0)
			_face(root, Vector3(0, 4.6, 4.0), 1.15)
			var steam := BodyStyle.glow_quad(5.0, Color(1.0, 0.7, 0.4), 1.0, 2.0)
			steam.position = Vector3(-6.4, 7.2, 0)
			root.add_child(steam)
			_sphere(root, 1.0, Vector3(4.6, 4.4, 0), cream, Vector3(0.5, 1.6, 0.6))
		"storage":
			# 바구니 창고: 띠를 두른 통과 둥근 뚜껑.
			_cylinder(root, 4.5, 4.8, 5.6, Vector3(0, 3.1, 0), body)
			for level: float in [1.3, 4.6]:
				_cylinder(root, 4.95, 4.95, 0.55, Vector3(0, level, 0), _matte(Color(0.78, 0.55, 0.36)))
			_dome(root, 4.9, 3.0, Vector3(0, 5.9, 0), _matte(COLORS["assembler"]))
			_sphere(root, 0.7, Vector3(0, 9.0, 0), cream)
			_sphere(root, 1.5, Vector3(0, 1.9, 4.5), _glowing(WARM, 0.9), Vector3(1.0, 1.3, 0.3))
			_face(root, Vector3(0, 7.2, 3.6), 0.95)
		"lab":
			# 유리구슬 연구소: 유리 돔 안의 반짝이는 생각 전구.
			_cylinder(root, 4.9, 5.3, 2.4, Vector3(0, 1.5, 0), body)
			_face(root, Vector3(0, 1.7, 5.1), 0.9)
			var glass := StandardMaterial3D.new()
			glass.albedo_color = Color(0.6, 0.88, 1.0, 0.42)
			glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			glass.roughness = 0.08
			var dome_mesh := SphereMesh.new()
			dome_mesh.radius = 4.3
			dome_mesh.height = 4.6
			dome_mesh.is_hemisphere = true
			var dome := MeshInstance3D.new()
			dome.mesh = dome_mesh
			dome.material_override = glass
			dome.position = Vector3(0, 2.7, 0)
			root.add_child(dome)
			_sphere(root, 1.3, Vector3(0, 4.4, 0), _glowing(WARM, 1.6))
			_cylinder(root, 0.5, 0.7, 1.0, Vector3(0, 3.1, 0), cream)
			var orbit := Node3D.new()
			orbit.position = Vector3(0, 8.4, 0)
			root.add_child(orbit)
			for index: int in range(3):
				var angle := TAU * index / 3.0
				_sphere(orbit, 0.55, Vector3(cos(angle) * 2.6, sin(angle * 2.0) * 0.5, sin(angle) * 2.6), _glowing(COLORS["solar"], 1.4))
			_sphere(orbit, 0.8, Vector3.ZERO, _glowing(Color(1.0, 0.7, 0.85), 1.2))
			spinners.append([orbit, Vector3.UP, 1.6])
		"assembler":
			# 장난감 공방: 둥근 지붕 집에 돌아가는 톱니.
			_box(root, Vector3(9.4, 4.6, 7.2), Vector3(0, 2.6, -0.6), body)
			var roof := _capsule(root, 3.9, 9.6, Vector3(0, 4.9, -0.6), _matte(Color(1.0, 0.62, 0.6)))
			roof.rotation_degrees = Vector3(0, 0, 90.0)
			for side: float in [-1.0, 1.0]:
				_sphere(root, 1.0, Vector3(side * 2.6, 3.6, 3.05), _glowing(WARM, 1.1), Vector3(1.0, 1.0, 0.3))
			_sphere(root, 0.45, Vector3(-3.6, 2.9, 3.1), _matte(BLUSH), Vector3(1.0, 0.6, 0.3))
			_sphere(root, 0.45, Vector3(3.6, 2.9, 3.1), _matte(BLUSH), Vector3(1.0, 0.6, 0.3))
			_sphere(root, 1.2, Vector3(0, 1.6, 3.05), dark, Vector3(1.0, 1.3, 0.3))
			var gear := Node3D.new()
			gear.position = Vector3(0, 8.6, 1.4)
			root.add_child(gear)
			var wheel := _cylinder(gear, 1.7, 1.7, 0.7, Vector3.ZERO, _matte(COLORS["storage"]))
			wheel.rotation_degrees = Vector3(90.0, 0, 0)
			for tooth: int in range(6):
				var angle := TAU * tooth / 6.0
				var cog := _box(gear, Vector3(0.8, 0.9, 0.7), Vector3(cos(angle) * 2.0, sin(angle) * 2.0, 0), _matte(COLORS["storage"]))
				cog.rotation = Vector3(0, 0, angle)
			spinners.append([gear, Vector3.BACK, 2.2])
		"fuel_plant":
			# 물약 연료 합성기: 초록 물약이 든 둥근 플라스크 두 개.
			for side: float in [-1.0, 1.0]:
				_sphere(root, 2.9, Vector3(side * 3.0, 3.6, 0), _glowing(paint, 0.45))
				_cylinder(root, 0.8, 1.1, 2.6, Vector3(side * 3.0, 6.9, 0), cream)
				_sphere(root, 0.9, Vector3(side * 3.0, 8.5, 0), _matte(Color(0.78, 0.55, 0.36)))
			var pipe := _cylinder(root, 0.4, 0.4, 5.4, Vector3(0, 5.4, 0), dark)
			pipe.rotation_degrees = Vector3(0, 0, 90.0)
			_face(root, Vector3(-3.0, 3.9, 2.7), 0.8)
			_face(root, Vector3(3.0, 3.9, 2.7), 0.8)
			var bubble := Node3D.new()
			bubble.position = Vector3(0, 6.6, 0)
			root.add_child(bubble)
			_sphere(bubble, 0.5, Vector3(0.9, 0.6, 0), _glowing(Color(0.75, 1.0, 0.7), 1.5))
			_sphere(bubble, 0.35, Vector3(-0.7, 1.3, 0.3), _glowing(Color(0.75, 1.0, 0.7), 1.5))
			spinners.append([bubble, Vector3.UP, 2.6])
		_:
			_capsule(root, 3.0, 6.0, Vector3(0, 3.4, 0), body)
			_face(root, Vector3(0, 4.4, 2.8), 1.0)
	var porch := BodyStyle.glow_quad(6.0, WARM, 0.7, 2.2)
	porch.position = Vector3(0, 2.2, 7.0)
	root.add_child(porch)
	_cylinder(root, 0.14, 0.14, 6.0, Vector3(-5.4, 3.2, -5.4), dark)
	var lamp_mesh := SphereMesh.new()
	lamp_mesh.radius = 0.6
	lamp_mesh.height = 1.2
	var lamp := MeshInstance3D.new()
	lamp.mesh = lamp_mesh
	lamp.position = Vector3(-5.4, 6.5, -5.4)
	lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(lamp)
	root.set_meta("status", lamp)
	root.set_meta("spinners", spinners)
	set_status(root, "running")
	var moving: Array = [lamp]
	for spinner: Array in spinners:
		moving.append(spinner[0])
		Merger.merge(spinner[0])
	Merger.merge(root, moving)
	return root


## 상태 표시등 색을 바꾼다. kind: running / stopped / waiting
static func set_status(building: Node3D, kind: String) -> void:
	var lamp: MeshInstance3D = building.get_meta("status")
	var color: Color = STATUS_COLORS.get(kind, STATUS_COLORS["running"])
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 3.5
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lamp.material_override = material
	building.set_meta("running", kind == "running")


## 반투명 미리보기로 만든다.
static func make_ghost(building: Node3D, valid: bool) -> void:
	var tint := Color(0.35, 1.0, 0.55, 0.45) if valid else Color(1.0, 0.3, 0.25, 0.45)
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for child: Node in building.find_children("*", "MeshInstance3D", true, false):
		var instance: MeshInstance3D = child
		instance.material_override = material
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func deposit(resource: String, seed: int) -> Node3D:
	var root := Node3D.new()
	var color: Color = DEPOSIT_COLORS.get(resource, Color(0.7, 0.7, 0.7))
	var rock := _matte(color)
	if resource == "ice":
		rock = _glowing(Color(0.5, 0.8, 1.0), 0.35)
	var ring := StandardMaterial3D.new()
	ring.albedo_color = Color(color.r, color.g, color.b, 0.35)
	ring.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var disc := _cylinder(root, 7.4, 7.4, 0.12, Vector3(0, 0.2, 0), ring)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var random := RandomNumberGenerator.new()
	random.seed = seed
	for index: int in range(7):
		var angle := TAU * index / 7.0 + random.randf_range(-0.3, 0.3)
		var reach := random.randf_range(0.8, 4.6) if index > 0 else 0.0
		var height := random.randf_range(1.6, 4.4) if index > 0 else 5.4
		var shard := PrismMesh.new()
		shard.size = Vector3(random.randf_range(1.6, 3.0), height, random.randf_range(1.6, 3.0))
		shard.left_to_right = random.randf_range(0.2, 0.8)
		var instance := MeshInstance3D.new()
		instance.mesh = shard
		instance.material_override = rock
		instance.position = Vector3(cos(angle) * reach, height * 0.5 - 0.3, sin(angle) * reach)
		instance.rotation_degrees = Vector3(random.randf_range(-14, 14), random.randf_range(0, 360), random.randf_range(-14, 14))
		root.add_child(instance)
	Merger.merge(root)
	return root


static func landing_pad() -> Node3D:
	var root := Node3D.new()
	var slab := _matte(Color(0.5, 0.52, 0.62))
	var mark := _glowing(Color(1.0, 0.86, 0.35), 0.5)
	_cylinder(root, 15.0, 15.4, 0.7, Vector3(0, 0.0, 0), slab)
	for index: int in range(24):
		var angle := TAU * index / 24.0
		if index % 2 == 0:
			var dash := _box(root, Vector3(2.4, 0.08, 0.6), Vector3(cos(angle) * 13.0, 0.38, sin(angle) * 13.0), mark)
			dash.rotation = Vector3(0, -angle + PI * 0.5, 0)
	_box(root, Vector3(9.0, 0.08, 0.9), Vector3(0, 0.38, 0), mark)
	_box(root, Vector3(0.9, 0.08, 9.0), Vector3(0, 0.38, 0), mark)
	for index: int in range(4):
		var angle := TAU * index / 4.0
		var lamp := BodyStyle.glow_quad(3.0, Color(0.3, 0.9, 1.0), 1.6, 2.2)
		lamp.position = Vector3(cos(angle) * 14.6, 1.2, sin(angle) * 14.6)
		root.add_child(lamp)
	Merger.merge(root)
	return root


## 눈 두 개와 볼터치. 앞(+Z)을 본다.
static func _face(parent: Node3D, at: Vector3, size: float) -> void:
	for side: float in [-1.0, 1.0]:
		_sphere(parent, 0.55 * size, at + Vector3(side * 0.95 * size, 0, 0), _matte(Color.WHITE), Vector3(1.0, 1.0, 0.55))
		_sphere(parent, 0.3 * size, at + Vector3(side * 0.95 * size, -0.03, 0.3 * size), _matte(INK), Vector3(1.0, 1.0, 0.5))
		_sphere(parent, 0.36 * size, at + Vector3(side * 1.75 * size, -0.75 * size, -0.1), _matte(BLUSH), Vector3(1.0, 0.6, 0.4))


static func _box(parent: Node3D, size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _instance(parent, mesh, at, material)


static func _sphere(parent: Node3D, radius: float, at: Vector3, material: Material, squash: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 20
	mesh.rings = 10
	var instance := _instance(parent, mesh, at, material)
	instance.scale = squash
	return instance


static func _dome(parent: Node3D, radius: float, height: float, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.is_hemisphere = true
	mesh.radial_segments = 20
	mesh.rings = 8
	return _instance(parent, mesh, at, material)


static func _capsule(parent: Node3D, radius: float, height: float, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = maxf(height, radius * 2.0)
	mesh.radial_segments = 20
	return _instance(parent, mesh, at, material)


static func _cylinder(parent: Node3D, top: float, bottom: float, height: float, at: Vector3,
		material: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 20
	return _instance(parent, mesh, at, material)


static func _instance(parent: Node3D, mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	parent.add_child(instance)
	return instance


static func _matte(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.75
	return material


static func _glowing(color: Color, energy: float) -> StandardMaterial3D:
	var material := _matte(color)
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	return material
