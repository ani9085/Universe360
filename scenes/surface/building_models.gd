extends RefCounted
## 기지 시설·착륙선·자원 노드의 3D 모형. 기본 도형을 조합해 코드로 만든다(자체 제작, 외부 자산 없음).
## create(type) 이 돌려주는 노드에는 메타 정보가 붙는다:
##   "spinners": 가동 중일 때 돌릴 노드 목록 [[노드, 축, 속도], ...]
##   "status": 상태 표시등(MeshInstance3D)

const BodyStyle := preload("res://scenes/space/body_style.gd")

const ACCENTS := {
	"solar": Color(0.2, 0.42, 0.9), "miner": Color(0.95, 0.55, 0.16), "refiner": Color(0.9, 0.3, 0.18),
	"storage": Color(0.92, 0.8, 0.3), "lab": Color(0.3, 0.85, 0.95), "assembler": Color(0.95, 0.8, 0.2),
	"fuel_plant": Color(0.35, 0.9, 0.55),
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
	var accent: Color = ACCENTS.get(type, Color(0.8, 0.8, 0.8))
	var concrete := _material(Color(0.5, 0.52, 0.56), 0.1, 0.9)
	var hull := _material(Color(0.78, 0.8, 0.84), 0.55, 0.45)
	var dark := _material(Color(0.2, 0.22, 0.27), 0.5, 0.6)
	var paint := _material(accent, 0.3, 0.5)
	_box(root, Vector3(13.0, 1.6, 13.0), Vector3(0, -0.5, 0), concrete)
	match type:
		"solar":
			var panel := _material(Color(0.05, 0.1, 0.32), 0.85, 0.18)
			panel.emission_enabled = true
			panel.emission = Color(0.1, 0.25, 0.7)
			panel.emission_energy_multiplier = 0.25
			for row: float in [-3.1, 3.1]:
				for column: float in [-3.1, 3.1]:
					_cylinder(root, 0.18, 0.18, 2.4, Vector3(column, 1.5, row), dark)
					var board := _box(root, Vector3(5.6, 0.18, 3.6), Vector3(column, 2.9, row), panel)
					board.rotation_degrees = Vector3(-26.0, 0.0, 0.0)
					var frame := _box(root, Vector3(5.8, 0.08, 3.8), Vector3(column, 2.82, row), hull)
					frame.rotation_degrees = Vector3(-26.0, 0.0, 0.0)
		"miner":
			_box(root, Vector3(7.0, 2.2, 7.0), Vector3(0, 1.4, 0), hull)
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				var leg := _cylinder(root, 0.22, 0.3, 9.5, Vector3(corner.x * 1.9, 6.6, corner.y * 1.9), paint)
				leg.rotation_degrees = Vector3(corner.y * 14.0, 0.0, -corner.x * 14.0)
			_box(root, Vector3(2.6, 0.8, 2.6), Vector3(0, 11.2, 0), dark)
			var drill := Node3D.new()
			drill.position = Vector3(0, 6.4, 0)
			root.add_child(drill)
			_cylinder(drill, 0.55, 0.55, 9.0, Vector3.ZERO, dark)
			for blade: int in range(5):
				var fin := _box(drill, Vector3(2.0, 0.25, 0.5), Vector3(0, -3.6 + blade * 1.6, 0), paint)
				fin.rotation_degrees = Vector3(0.0, blade * 36.0, 12.0)
			spinners.append([drill, Vector3.UP, 4.0])
			_box(root, Vector3(2.0, 1.4, 5.0), Vector3(4.2, 1.2, 0.0), paint)
		"refiner":
			_cylinder(root, 2.8, 2.8, 6.4, Vector3(-2.4, 3.5, -1.6), hull)
			_cylinder(root, 2.0, 2.0, 4.8, Vector3(3.0, 2.7, 2.4), paint)
			_cylinder(root, 0.65, 0.85, 10.5, Vector3(3.4, 5.5, -3.2), dark)
			var ember := _material(Color(1.0, 0.45, 0.1), 0.0, 0.5)
			ember.emission_enabled = true
			ember.emission = Color(1.0, 0.45, 0.1)
			ember.emission_energy_multiplier = 3.0
			_cylinder(root, 0.75, 0.75, 0.5, Vector3(3.4, 10.9, -3.2), ember)
			var pipe := _cylinder(root, 0.35, 0.35, 6.0, Vector3(0.4, 4.6, 0.4), dark)
			pipe.rotation_degrees = Vector3(0.0, 35.0, 90.0)
			_box(root, Vector3(4.5, 2.4, 3.2), Vector3(-2.4, 1.5, 3.6), dark)
		"storage":
			var stripes: Array = [accent, Color(0.3, 0.6, 0.9), Color(0.85, 0.35, 0.3), Color(0.4, 0.8, 0.5)]
			var index := 0
			for level: int in range(2):
				for side: float in [-2.9, 2.9]:
					var crate := _box(root, Vector3(10.5, 2.5, 5.0), Vector3(0.0, 1.55 + level * 2.6, side), hull)
					crate.scale = Vector3(1.0 - level * 0.12, 1.0, 1.0)
					_box(root, Vector3(1.4, 2.56, 5.06), Vector3(-3.2 + index * 1.1, 1.55 + level * 2.6, side),
							_material(stripes[index % stripes.size()], 0.2, 0.6))
					index += 1
		"lab":
			_cylinder(root, 4.8, 5.2, 2.2, Vector3(0, 1.4, 0), hull)
			var glass := _material(Color(0.35, 0.8, 0.95, 0.55), 0.1, 0.08)
			glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			glass.emission_enabled = true
			glass.emission = Color(0.2, 0.7, 0.9)
			glass.emission_energy_multiplier = 0.5
			var dome_mesh := SphereMesh.new()
			dome_mesh.radius = 4.2
			dome_mesh.height = 4.2
			dome_mesh.is_hemisphere = true
			var dome := MeshInstance3D.new()
			dome.mesh = dome_mesh
			dome.material_override = glass
			dome.position = Vector3(0, 2.5, 0)
			root.add_child(dome)
			_cylinder(root, 0.2, 0.2, 5.0, Vector3(4.6, 4.0, 4.6), dark)
			var dish := Node3D.new()
			dish.position = Vector3(4.6, 6.6, 4.6)
			root.add_child(dish)
			var bowl := _cylinder(dish, 1.9, 0.3, 0.8, Vector3(0, 0.3, 0), paint)
			bowl.rotation_degrees = Vector3(55.0, 0.0, 0.0)
			spinners.append([dish, Vector3.UP, 0.9])
		"assembler":
			_box(root, Vector3(11.0, 4.2, 8.0), Vector3(0, 2.4, -1.0), hull)
			for ridge: int in range(3):
				var roof := PrismMesh.new()
				roof.size = Vector3(3.6, 1.6, 8.0)
				roof.left_to_right = 0.0
				var roof_instance := MeshInstance3D.new()
				roof_instance.mesh = roof
				roof_instance.material_override = dark
				roof_instance.position = Vector3(-3.7 + ridge * 3.7, 5.3, -1.0)
				root.add_child(roof_instance)
			_box(root, Vector3(11.1, 0.5, 8.1), Vector3(0, 1.0, -1.0), paint)
			var arm := Node3D.new()
			arm.position = Vector3(-3.0, 0.9, 4.6)
			root.add_child(arm)
			_cylinder(arm, 0.5, 0.6, 1.2, Vector3(0, 0.3, 0), dark)
			var upper := _box(arm, Vector3(0.5, 0.5, 3.4), Vector3(0, 1.4, 1.2), paint)
			upper.rotation_degrees = Vector3(-28.0, 0.0, 0.0)
			spinners.append([arm, Vector3.UP, 1.6])
			_box(root, Vector3(3.2, 1.2, 2.4), Vector3(3.2, 0.9, 4.6), dark)
		"fuel_plant":
			for side: float in [-3.0, 3.0]:
				var tank_mesh := SphereMesh.new()
				tank_mesh.radius = 2.7
				tank_mesh.height = 5.4
				var tank := MeshInstance3D.new()
				tank.mesh = tank_mesh
				tank.material_override = hull
				tank.position = Vector3(side, 4.2, -2.0)
				root.add_child(tank)
				for foot: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
					_cylinder(root, 0.16, 0.16, 2.6, Vector3(side + foot.x * 1.6, 1.4, -2.0 + foot.y * 1.6), dark)
				_cylinder(root, 2.75, 2.75, 0.5, Vector3(side, 4.2, -2.0), paint)
			var long_tank := _cylinder(root, 1.5, 1.5, 9.0, Vector3(0, 1.9, 3.6), paint)
			long_tank.rotation_degrees = Vector3(0.0, 0.0, 90.0)
			var link := _cylinder(root, 0.3, 0.3, 5.0, Vector3(0, 3.0, 0.8), dark)
			link.rotation_degrees = Vector3(60.0, 0.0, 0.0)
		_:
			_box(root, Vector3(8.0, 4.0, 8.0), Vector3(0, 2.4, 0), hull)
	var porch := BodyStyle.glow_quad(6.0, Color(1.0, 0.78, 0.45), 0.7, 2.2)
	porch.position = Vector3(0, 2.2, 7.0)
	root.add_child(porch)
	_cylinder(root, 0.12, 0.12, 6.5, Vector3(-5.6, 3.5, -5.6), dark)
	var lamp_mesh := SphereMesh.new()
	lamp_mesh.radius = 0.55
	lamp_mesh.height = 1.1
	var lamp := MeshInstance3D.new()
	lamp.mesh = lamp_mesh
	lamp.position = Vector3(-5.6, 7.0, -5.6)
	lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(lamp)
	root.set_meta("status", lamp)
	root.set_meta("spinners", spinners)
	set_status(root, "running")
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
	var rock := _material(color, 0.55 if resource == "ore" else 0.15, 0.25 if resource == "ice" else 0.55)
	if resource == "ice":
		rock.emission_enabled = true
		rock.emission = Color(0.35, 0.7, 1.0)
		rock.emission_energy_multiplier = 0.35
	var ring := _material(Color(color.r, color.g, color.b, 0.35), 0.0, 1.0)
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
	return root


static func lander() -> Node3D:
	var root := Node3D.new()
	var foil := _material(Color(0.86, 0.68, 0.25), 0.85, 0.35)
	var hull := _material(Color(0.84, 0.86, 0.9), 0.6, 0.4)
	var dark := _material(Color(0.16, 0.17, 0.21), 0.6, 0.5)
	var body := _cylinder(root, 3.1, 3.4, 3.0, Vector3(0, 4.2, 0), foil)
	body.mesh.radial_segments = 8
	_cylinder(root, 2.0, 2.6, 2.4, Vector3(0, 6.9, 0), hull)
	var cabin_mesh := SphereMesh.new()
	cabin_mesh.radius = 2.0
	cabin_mesh.height = 2.2
	cabin_mesh.is_hemisphere = true
	var cabin := MeshInstance3D.new()
	cabin.mesh = cabin_mesh
	cabin.material_override = hull
	cabin.position = Vector3(0, 8.1, 0)
	root.add_child(cabin)
	_cylinder(root, 0.7, 1.6, 1.8, Vector3(0, 1.9, 0), dark)
	for index: int in range(4):
		var angle := TAU * index / 4.0 + PI * 0.25
		var direction := Vector3(cos(angle), 0, sin(angle))
		var leg := _cylinder(root, 0.16, 0.16, 5.6, direction * 3.6 + Vector3(0, 2.6, 0), dark)
		leg.rotation = Vector3(0, -angle, deg_to_rad(-34.0))
		_cylinder(root, 0.9, 0.9, 0.25, direction * 5.2 + Vector3(0, 0.25, 0), hull)
	_cylinder(root, 0.06, 0.06, 3.2, Vector3(1.2, 10.4, 0.6), dark)
	var dish := _cylinder(root, 1.0, 0.15, 0.5, Vector3(-1.4, 9.4, -0.8), hull)
	dish.rotation_degrees = Vector3(40.0, 30.0, 0.0)
	var flame := BodyStyle.glow_quad(9.0, Color(0.5, 0.8, 1.0), 2.2, 1.8)
	flame.position = Vector3(0, 0.6, 0)
	flame.name = "Flame"
	flame.visible = false
	root.add_child(flame)
	return root


static func landing_pad() -> Node3D:
	var root := Node3D.new()
	var slab := _material(Color(0.36, 0.38, 0.42), 0.2, 0.85)
	var mark := _material(Color(0.95, 0.85, 0.3), 0.0, 0.7)
	mark.emission_enabled = true
	mark.emission = Color(0.95, 0.85, 0.3)
	mark.emission_energy_multiplier = 0.5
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
	return root


static func _box(parent: Node3D, size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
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


static func _material(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	return material
