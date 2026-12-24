extends Node3D
## 우주선 모형. 기본 도형을 조합해 코드로 만든다(자체 제작, 외부 자산 없음). 앞은 -Z 방향.

const BodyStyle := preload("res://scenes/space/body_style.gd")

var _flames: Array = []
var _thrust := 0.0
var _time := 0.0


func _ready() -> void:
	var hull := _material(Color(0.82, 0.86, 0.92), 0.75, 0.32)
	var dark := _material(Color(0.18, 0.21, 0.28), 0.6, 0.45)
	var accent := _material(Color(0.95, 0.55, 0.16), 0.3, 0.5)
	var glass := _material(Color(0.12, 0.42, 0.72), 0.2, 0.08)
	glass.emission_enabled = true
	glass.emission = Color(0.1, 0.5, 0.9)
	glass.emission_energy_multiplier = 0.6

	var fuselage := CapsuleMesh.new()
	fuselage.radius = 0.12
	fuselage.height = 0.74
	fuselage.radial_segments = 20
	_add(fuselage, hull, Vector3(0, 0, 0), Vector3(90, 0, 0))

	var nose := CylinderMesh.new()
	nose.top_radius = 0.0
	nose.bottom_radius = 0.1
	nose.height = 0.26
	nose.radial_segments = 20
	_add(nose, accent, Vector3(0, 0, -0.46), Vector3(-90, 0, 0))

	var canopy := SphereMesh.new()
	canopy.radius = 0.085
	canopy.height = 0.17
	_add(canopy, glass, Vector3(0, 0.075, -0.2), Vector3.ZERO, Vector3(0.9, 0.7, 1.7))

	for side: float in [-1.0, 1.0]:
		var wing := PrismMesh.new()
		wing.size = Vector3(0.42, 0.34, 0.025)
		wing.left_to_right = 0.0 if side > 0.0 else 1.0
		_add(wing, hull, Vector3(side * 0.28, -0.02, 0.14), Vector3(-90, 0, 0))
		var tip := BoxMesh.new()
		tip.size = Vector3(0.03, 0.05, 0.3)
		_add(tip, accent, Vector3(side * 0.48, -0.02, 0.2))
		var engine := CylinderMesh.new()
		engine.top_radius = 0.05
		engine.bottom_radius = 0.065
		engine.height = 0.26
		_add(engine, dark, Vector3(side * 0.15, -0.03, 0.36), Vector3(90, 0, 0))
		var flame := BodyStyle.glow_quad(0.5, Color(0.35, 0.75, 1.0), 1.4, 2.0)
		flame.position = Vector3(side * 0.15, -0.03, 0.52)
		add_child(flame)
		_flames.append(flame)

	var fin := PrismMesh.new()
	fin.size = Vector3(0.025, 0.2, 0.26)
	fin.left_to_right = 0.0
	_add(fin, accent, Vector3(0, 0.17, 0.26), Vector3(0, 90, 0))

	var beacon := BodyStyle.glow_quad(0.16, Color(1.0, 0.3, 0.2), 1.2, 3.0)
	beacon.position = Vector3(0, 0.3, 0.3)
	beacon.name = "Beacon"
	add_child(beacon)


## 엔진 출력(0~1). 불꽃 크기에 반영한다.
func set_thrust(amount: float) -> void:
	_thrust = clampf(amount, 0.0, 1.0)


func _process(delta: float) -> void:
	_time += delta
	var flicker := 0.85 + 0.15 * sin(_time * 31.0)
	for flame: MeshInstance3D in _flames:
		flame.scale = Vector3.ONE * (0.35 + 1.5 * _thrust) * flicker
	var beacon := get_node_or_null("Beacon")
	if beacon != null:
		beacon.visible = fmod(_time, 1.4) < 0.25


func _add(mesh: Mesh, material: Material, at: Vector3, degrees: Vector3 = Vector3.ZERO,
		scaled: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	instance.rotation_degrees = degrees
	instance.scale = scaled
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	return instance


func _material(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	return material
