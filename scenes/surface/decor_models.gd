extends RefCounted
## 꼬마 행성의 꾸밈 소품과 원주민 집. 행성마다 다른 풍경을 만든다.
## 모두 기본 도형을 조합해 코드로 만든 자체 제작 모형이며, 실제 지형이나 생물이 아니라 상상 속 풍경이다.

const BodyStyle := preload("res://scenes/space/body_style.gd")

# 행성별 소품 구성: [종류, 비중]. small 은 건설 구역 안에도 놓는 낮은 소품.
const SETS := {
	"sol.earth.moon": {"props": [["bulb", 4], ["mushroom", 4], ["pebbles", 3]], "small": ["mushroom", "pebbles", "bulb"],
			"accent": Color(0.55, 0.8, 1.0), "second": Color(1.0, 0.7, 0.85)},
	"sol.mars": {"props": [["spire", 4], ["cactus", 4], ["pebbles", 3]], "small": ["cactus", "pebbles"],
			"accent": Color(0.35, 0.8, 0.6), "second": Color(1.0, 0.82, 0.4)},
	"sol.mercury": {"props": [["crystal", 5], ["sunflower", 3], ["pebbles", 3]], "small": ["crystal", "pebbles", "sunflower"],
			"accent": Color(0.45, 1.0, 0.95), "second": Color(1.0, 0.85, 0.35)},
	"sol.venus": {"props": [["bush", 4], ["volcano", 2], ["cloud", 3], ["pebbles", 2]], "small": ["bush", "pebbles"],
			"accent": Color(1.0, 0.92, 0.6), "second": Color(1.0, 0.55, 0.3)},
}
const DEFAULT_SET := {"props": [["bulb", 3], ["pebbles", 3]], "small": ["pebbles"], "accent": Color(0.6, 0.9, 0.7), "second": Color(1.0, 0.8, 0.5)}


static func set_for(body_id: String) -> Dictionary:
	return SETS.get(body_id, DEFAULT_SET)


## 큰 소품 하나. 뜬 구름처럼 공중에 두어야 하는 것은 메타 "lift" 에 높이를 적는다.
static func prop(body_id: String, random: RandomNumberGenerator, rock: Color) -> Node3D:
	var look: Dictionary = set_for(body_id)
	var total := 0
	for entry: Array in look["props"]:
		total += int(entry[1])
	var pick := random.randi_range(1, total)
	var kind := "pebbles"
	for entry: Array in look["props"]:
		pick -= int(entry[1])
		if pick <= 0:
			kind = entry[0]
			break
	return _build(kind, random, look["accent"], look["second"], rock, 1.0)


## 건설 구역 안에 놓는 작은 소품.
static func small_prop(body_id: String, random: RandomNumberGenerator, rock: Color) -> Node3D:
	var look: Dictionary = set_for(body_id)
	var kinds: Array = look["small"]
	return _build(kinds[random.randi() % kinds.size()], random, look["accent"], look["second"], rock, 0.55)


## 하늘에 띄우는 구름 뭉치(금성).
static func cloud(random: RandomNumberGenerator) -> Node3D:
	return _build("cloud", random, Color.WHITE, Color.WHITE, Color.WHITE, 1.0)


## 원주민의 집. 행성마다 모양이 다르고 문 앞에 따뜻한 등불이 있다.
static func house(body_id: String, random: RandomNumberGenerator) -> Node3D:
	var look: Dictionary = set_for(body_id)
	var root := Node3D.new()
	var accent: Color = look["accent"]
	var second: Color = look["second"]
	match body_id:
		"sol.mars":
			var clay := _material(Color(0.86, 0.5, 0.34), 0.9)
			_dome(root, 5.2, 4.0, Vector3.ZERO, clay)
			_dome(root, 3.0, 2.6, Vector3(4.2, 0, 1.0), clay)
			_cylinder(root, 0.12, 0.12, 4.0, Vector3(0, 5.6, 0), _material(Color(0.5, 0.3, 0.25), 0.8))
			_glow_ball(root, 0.5, second, Vector3(0, 7.8, 0))
		"sol.mercury":
			var gem := _glowing(accent, 0.55)
			for index: int in range(5):
				var shard := _prism(root, Vector3(3.4, 6.5 - index * 0.8, 3.4), Vector3(cos(index * 1.3) * 2.2, 3.0 - index * 0.3, sin(index * 1.3) * 2.2), gem)
				shard.rotation_degrees = Vector3(random.randf_range(-12, 12), index * 47.0, random.randf_range(-12, 12))
			_dome(root, 3.6, 2.4, Vector3(0, 0, 0), _material(Color(0.42, 0.5, 0.6), 0.7))
		"sol.venus":
			var puff := _material(Color(1.0, 0.95, 0.78), 1.0)
			for offset: Vector3 in [Vector3(0, 2.6, 0), Vector3(3.0, 2.2, 0.6), Vector3(-2.8, 2.4, -0.4), Vector3(0.6, 4.6, 0.2), Vector3(-0.4, 2.0, 2.6)]:
				_sphere(root, random.randf_range(2.6, 3.4), offset, puff)
			_cylinder(root, 0.1, 0.1, 3.0, Vector3(4.6, 1.5, 3.6), _material(Color(0.6, 0.45, 0.3), 0.8))
			_glow_ball(root, 0.7, second, Vector3(4.6, 3.3, 3.6))
		_:
			var shell := _material(Color(0.96, 0.96, 1.0), 0.8)
			_dome(root, 5.0, 4.4, Vector3.ZERO, shell)
			for side: float in [-1.0, 1.0]:
				var ear := _capsule(root, 0.7, 4.4, Vector3(side * 1.6, 5.8, 0), shell)
				ear.rotation_degrees = Vector3(0, 0, -side * 10.0)
				var inner := _capsule(root, 0.36, 3.2, Vector3(side * 1.6, 5.8, -0.42), _material(second, 0.8))
				inner.rotation_degrees = Vector3(0, 0, -side * 10.0)
	# 문과 등불: 어느 집이나 따뜻한 불빛이 새어 나온다.
	var door := _sphere(root, 1.5, Vector3(0, 1.3, -4.6), _glowing(Color(1.0, 0.8, 0.45), 1.2))
	door.scale = Vector3(1.0, 1.25, 0.35)
	var lamp := BodyStyle.glow_quad(9.0, Color(1.0, 0.75, 0.4), 0.9, 2.2)
	lamp.position = Vector3(0, 2.2, -5.4)
	root.add_child(lamp)
	root.rotation.y = random.randf() * TAU
	return root


static func _build(kind: String, random: RandomNumberGenerator, accent: Color, second: Color, rock: Color, size: float) -> Node3D:
	var root := Node3D.new()
	match kind:
		"bulb":
			var stem := _material(accent.darkened(0.4), 0.8)
			for _stalk: int in range(random.randi_range(1, 3)):
				var height := random.randf_range(2.4, 5.2) * size
				var offset := Vector3(random.randf_range(-1.6, 1.6), 0, random.randf_range(-1.6, 1.6)) * size
				_cylinder(root, 0.14 * size, 0.2 * size, height, offset + Vector3(0, height * 0.5, 0), stem)
				_glow_ball(root, random.randf_range(0.6, 1.0) * size, accent if random.randf() < 0.6 else second, offset + Vector3(0, height + 0.3, 0))
		"mushroom":
			for _cap: int in range(random.randi_range(1, 3)):
				var height := random.randf_range(1.6, 3.6) * size
				var offset := Vector3(random.randf_range(-1.8, 1.8), 0, random.randf_range(-1.8, 1.8)) * size
				_cylinder(root, 0.3 * size, 0.42 * size, height, offset + Vector3(0, height * 0.5, 0), _material(Color(0.95, 0.94, 0.9), 0.9))
				var cap_color: Color = second if random.randf() < 0.5 else accent
				_dome(root, random.randf_range(1.3, 2.2) * size, 1.3 * size, offset + Vector3(0, height, 0), _glowing(cap_color, 0.35))
		"spire":
			var stone := _material(rock.lerp(Color(0.95, 0.55, 0.38), 0.5), 0.95)
			var height := random.randf_range(7.0, 15.0) * size
			_cylinder(root, 1.0 * size, 2.6 * size, height, Vector3(0, height * 0.5, 0), stone)
			_cylinder(root, 1.9 * size, 1.5 * size, 1.4 * size, Vector3(0, height + 0.4, 0), stone)
			if random.randf() < 0.5:
				_cylinder(root, 0.7 * size, 1.6 * size, height * 0.55, Vector3(3.2 * size, height * 0.27, 0.8), stone)
		"cactus":
			var green := _material(accent.darkened(0.15), 0.8)
			var height := random.randf_range(3.0, 6.5) * size
			_capsule(root, 0.8 * size, height, Vector3(0, height * 0.5, 0), green)
			for side: float in [-1.0, 1.0]:
				if random.randf() < 0.75:
					var arm := _capsule(root, 0.5 * size, height * 0.45, Vector3(side * 1.3 * size, height * 0.55, 0), green)
					arm.rotation_degrees = Vector3(0, 0, side * 35.0)
			_glow_ball(root, 0.5 * size, second, Vector3(0, height + 0.3, 0))
		"crystal":
			var gem := _glowing(accent if random.randf() < 0.7 else second, 0.7)
			for index: int in range(random.randi_range(2, 5)):
				var shard := _prism(root, Vector3(1.4, random.randf_range(2.5, 7.0), 1.4) * size,
						Vector3(random.randf_range(-2.0, 2.0), 1.2, random.randf_range(-2.0, 2.0)) * size, gem)
				shard.rotation_degrees = Vector3(random.randf_range(-22, 22), index * 63.0, random.randf_range(-22, 22))
		"sunflower":
			var height := random.randf_range(3.0, 5.5) * size
			_cylinder(root, 0.16 * size, 0.2 * size, height, Vector3(0, height * 0.5, 0), _material(accent.darkened(0.45), 0.8))
			var face := _cylinder(root, 1.6 * size, 1.6 * size, 0.3 * size, Vector3(0, height + 0.6, 0), _glowing(second, 0.6))
			face.rotation_degrees = Vector3(55.0, 0, 0)
			var heart := _cylinder(root, 0.7 * size, 0.7 * size, 0.4 * size, Vector3(0, height + 0.66, -0.08), _material(Color(0.5, 0.3, 0.15), 0.8))
			heart.rotation_degrees = Vector3(55.0, 0, 0)
		"bush":
			var leaf := _material(accent, 1.0)
			for _puff: int in range(random.randi_range(3, 5)):
				_sphere(root, random.randf_range(1.0, 2.0) * size,
						Vector3(random.randf_range(-1.8, 1.8), random.randf_range(0.8, 1.8), random.randf_range(-1.8, 1.8)) * size, leaf)
			_glow_ball(root, 0.4 * size, second, Vector3(0, 2.6 * size, 0))
		"volcano":
			var cone := _material(rock.darkened(0.25), 0.95)
			var height := random.randf_range(6.0, 10.0) * size
			_cylinder(root, 1.6 * size, 6.5 * size, height, Vector3(0, height * 0.5, 0), cone)
			_cylinder(root, 1.5 * size, 1.5 * size, 0.5, Vector3(0, height + 0.1, 0), _glowing(second, 2.4))
			var glow := BodyStyle.glow_quad(10.0 * size, second, 0.8, 2.0)
			glow.position = Vector3(0, height + 2.0, 0)
			root.add_child(glow)
		"cloud":
			var puff := _material(Color(1.0, 0.97, 0.86), 1.0)
			for _blob: int in range(random.randi_range(3, 5)):
				_sphere(root, random.randf_range(2.2, 4.0),
						Vector3(random.randf_range(-4.5, 4.5), random.randf_range(-0.8, 0.8), random.randf_range(-2.0, 2.0)), puff)
			root.set_meta("lift", random.randf_range(16.0, 30.0))
		_:
			var stone := _material(rock.lightened(random.randf_range(0.0, 0.25)), 0.9)
			for _pebble: int in range(random.randi_range(1, 3)):
				var radius := random.randf_range(0.9, 2.4) * size
				var pebble := _sphere(root, radius, Vector3(random.randf_range(-2.2, 2.2) * size, radius * 0.35, random.randf_range(-2.2, 2.2) * size), stone)
				pebble.scale = Vector3(1.0, random.randf_range(0.55, 0.85), 1.0)
	return root


static func _glow_ball(parent: Node3D, radius: float, color: Color, at: Vector3) -> void:
	var ball := _sphere(parent, radius, at, _glowing(color, 1.1))
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _sphere(parent: Node3D, radius: float, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 16
	mesh.rings = 8
	return _instance(parent, mesh, at, material)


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
	mesh.radial_segments = 12
	return _instance(parent, mesh, at, material)


static func _cylinder(parent: Node3D, top: float, bottom: float, height: float, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 12
	return _instance(parent, mesh, at, material)


static func _prism(parent: Node3D, size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := PrismMesh.new()
	mesh.size = size
	return _instance(parent, mesh, at, material)


static func _instance(parent: Node3D, mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	parent.add_child(instance)
	return instance


static func _material(color: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	return material


static func _glowing(color: Color, energy: float) -> StandardMaterial3D:
	var material := _material(color, 0.5)
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	return material
