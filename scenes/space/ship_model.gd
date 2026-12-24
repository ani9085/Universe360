extends Node3D
## 통통한 꼬마 로켓. 기본 도형을 조합해 코드로 만든다(자체 제작, 외부 자산 없음).
## 앞(코)은 -Z 방향, 길이는 약 1.2 단위. 우주 지도에서는 날아다니고, 표면에서는 세워서 착륙선으로 쓴다.

const BodyStyle := preload("res://scenes/space/body_style.gd")
const Merger := preload("res://scenes/common/mesh_merger.gd")

var _flames: Array = []
var _thrust := 0.0
var _time := 0.0


func _ready() -> void:
	var white := _material(Color(0.97, 0.97, 1.0), 0.15, 0.4)
	var red := _material(Color(1.0, 0.36, 0.3), 0.1, 0.45)
	var blue := _material(Color(0.25, 0.6, 1.0), 0.2, 0.1)
	blue.emission_enabled = true
	blue.emission = Color(0.2, 0.55, 1.0)
	blue.emission_energy_multiplier = 0.7
	var yellow := _material(Color(1.0, 0.82, 0.3), 0.1, 0.5)
	var dark := _material(Color(0.25, 0.27, 0.34), 0.5, 0.5)

	var hull := CapsuleMesh.new()
	hull.radius = 0.26
	hull.height = 0.86
	hull.radial_segments = 28
	_add(hull, white, Vector3(0, 0, 0.02), Vector3(90, 0, 0))

	var nose := SphereMesh.new()
	nose.radius = 0.262
	nose.height = 0.6
	nose.is_hemisphere = true
	_add(nose, red, Vector3(0, 0, -0.2), Vector3(-90, 0, 0), Vector3(1.0, 1.0, 1.0))

	var band := CylinderMesh.new()
	band.top_radius = 0.268
	band.bottom_radius = 0.268
	band.height = 0.07
	_add(band, yellow, Vector3(0, 0, 0.2), Vector3(90, 0, 0))

	var ring := CylinderMesh.new()
	ring.top_radius = 0.13
	ring.bottom_radius = 0.13
	ring.height = 0.05
	_add(ring, yellow, Vector3(0, 0.235, -0.04), Vector3.ZERO)
	var window := SphereMesh.new()
	window.radius = 0.1
	window.height = 0.2
	_add(window, blue, Vector3(0, 0.235, -0.04), Vector3.ZERO, Vector3(1.0, 0.45, 1.0))
	for side: float in [-1.0, 1.0]:
		_add(ring, yellow, Vector3(side * 0.235, 0, -0.04), Vector3(0, 0, 90))
		_add(window, blue, Vector3(side * 0.235, 0, -0.04), Vector3(0, 0, 90), Vector3(1.0, 0.45, 1.0))

	for index: int in range(3):
		var angle := TAU * index / 3.0 + PI
		var fin_pivot := Node3D.new()
		fin_pivot.rotation = Vector3(0, 0, angle)
		add_child(fin_pivot)
		var fin := PrismMesh.new()
		fin.size = Vector3(0.3, 0.38, 0.06)
		fin.left_to_right = 0.0
		var fin_instance := MeshInstance3D.new()
		fin_instance.mesh = fin
		fin_instance.material_override = red
		fin_instance.position = Vector3(0, 0.36, 0.34)
		fin_instance.rotation_degrees = Vector3(-90.0, 90.0, 0.0)
		fin_pivot.add_child(fin_instance)

	var nozzle := CylinderMesh.new()
	nozzle.top_radius = 0.13
	nozzle.bottom_radius = 0.2
	nozzle.height = 0.16
	_add(nozzle, dark, Vector3(0, 0, 0.5), Vector3(90, 0, 0))
	var flame := BodyStyle.glow_quad(0.9, Color(1.0, 0.7, 0.3), 1.5, 1.9)
	flame.position = Vector3(0, 0, 0.72)
	add_child(flame)
	_flames.append(flame)
	var core := BodyStyle.glow_quad(0.45, Color(1.0, 0.95, 0.8), 2.0, 1.5)
	core.position = Vector3(0, 0, 0.64)
	add_child(core)
	_flames.append(core)
	Merger.merge(self)


## 엔진 출력(0~1). 불꽃 크기에 반영한다.
func set_thrust(amount: float) -> void:
	_thrust = clampf(amount, 0.0, 1.0)


func _process(delta: float) -> void:
	_time += delta
	var flicker := 0.85 + 0.15 * sin(_time * 31.0)
	for flame: MeshInstance3D in _flames:
		flame.scale = Vector3.ONE * (0.25 + 1.3 * _thrust) * flicker
		flame.visible = _thrust > 0.01


func _add(mesh: Mesh, material: Material, at: Vector3, degrees: Vector3 = Vector3.ZERO,
		scaled: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	instance.rotation_degrees = degrees
	instance.scale = scaled
	add_child(instance)
	return instance


func _material(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	return material
