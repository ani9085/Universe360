extends Node3D
## 아기자기한 캐릭터(꼬마 우주비행사·개척자·원주민). 기본 도형을 조합해 코드로 만든다.
## 모두 자체 제작한 상상 속 캐릭터다. 원주민은 실제 생명체가 아니라 게임 설정이다.
## 앞은 -Z, 발은 y = 0. 키는 대략 6 단위.

const BodyStyle := preload("res://scenes/space/body_style.gd")
const Merger := preload("res://scenes/common/mesh_merger.gd")

const SUIT_COLORS: Array = [
	Color(1.0, 0.62, 0.2), Color(1.0, 0.5, 0.65), Color(0.4, 0.85, 0.75), Color(0.45, 0.65, 1.0),
	Color(0.95, 0.85, 0.3), Color(0.72, 0.55, 0.95),
]
const NATIVE_LOOKS := {
	"sol.earth.moon": {"body": Color(0.96, 0.97, 1.0), "accent": Color(1.0, 0.72, 0.8), "feature": "ears"},
	"sol.mars": {"body": Color(1.0, 0.52, 0.32), "accent": Color(1.0, 0.86, 0.4), "feature": "antennae"},
	"sol.mercury": {"body": Color(0.62, 0.72, 0.8), "accent": Color(0.5, 0.95, 0.95), "feature": "crystals"},
	"sol.venus": {"body": Color(1.0, 0.88, 0.45), "accent": Color(0.55, 0.9, 0.5), "feature": "puffs"},
}
const DEFAULT_LOOK := {"body": Color(0.6, 0.9, 0.6), "accent": Color(0.95, 0.6, 0.9), "feature": "antennae"}

var _kind := "astronaut"
var _look: Dictionary = {}
var _body: Node3D
var _limbs: Array = []
var _heart: Node3D
var _time := 0.0
var _walking := false
var _hop := 0.0
var _phase := 0.0
var _jump_scale := 1.0


## kind: "astronaut"(플레이어), "pioneer"(개척자), "native"(원주민)
func configure(kind: String, look: Dictionary = {}) -> void:
	_kind = kind
	_look = look


func _ready() -> void:
	_body = Node3D.new()
	add_child(_body)
	_phase = randf() * TAU
	if _kind == "native":
		_build_native()
	else:
		_build_astronaut()
	# 몸통과 팔다리를 각각 한 덩어리로 합쳐 그리기 호출을 줄인다(움직이는 부분은 따로).
	var moving: Array = []
	for limb: Array in _limbs:
		moving.append(limb[0])
		Merger.merge(limb[0])
	if _heart != null:
		moving.append(_heart)
		Merger.merge(_heart)
	Merger.merge(_body, moving)


func set_walking(walking: bool) -> void:
	_walking = walking


## 점프 높이 배율. 중력이 약한 행성일수록 높이, 오래 뜬다.
func set_jump_scale(scale_factor: float) -> void:
	_jump_scale = clampf(scale_factor, 0.6, 3.0)


## 깡충 뛰기(인사·점프).
func hop() -> void:
	if _hop <= 0.0:
		_hop = 1.0


func is_hopping() -> bool:
	return _hop > 0.0


## 머리 위 하트 표시(친구가 된 원주민).
func show_heart(visible_now: bool) -> void:
	if _heart != null:
		_heart.visible = visible_now


func _process(delta: float) -> void:
	_time += delta
	var bounce := 0.0
	if _hop > 0.0:
		_hop = maxf(_hop - delta * 1.9 / sqrt(_jump_scale), 0.0)
		bounce = sin((1.0 - _hop) * PI) * 2.6 * _jump_scale
	var stride := _time * (11.0 if _walking else 2.4) + _phase
	_body.position.y = bounce + (absf(sin(stride)) * 0.35 if _walking else sin(stride) * 0.1)
	_body.rotation.z = sin(stride) * (0.09 if _walking else 0.03)
	for limb: Array in _limbs:
		var node: Node3D = limb[0]
		var swing: float = sin(stride + float(limb[1])) * (0.75 if _walking else 0.08)
		node.rotation.x = swing * float(limb[2])
	if _heart != null and _heart.visible:
		_heart.position.y = float(_heart.get_meta("base_y")) + sin(_time * 3.0) * 0.25
		_heart.rotation.y = _time * 1.5


func _build_astronaut() -> void:
	var suit_color: Color = _look.get("suit", Color(1.0, 0.62, 0.2))
	var white := _material(Color(0.97, 0.97, 1.0), 0.05, 0.5)
	var suit := _material(suit_color, 0.1, 0.5)
	var dark := _material(Color(0.1, 0.13, 0.25), 0.3, 0.15)
	var torso := _capsule(_body, 1.25, 2.9, Vector3(0, 2.3, 0), white)
	torso.scale = Vector3(1.0, 1.0, 0.9)
	_box(_body, Vector3(2.0, 0.55, 2.2), Vector3(0, 2.1, 0), suit)
	_box(_body, Vector3(1.5, 1.9, 0.8), Vector3(0, 2.6, 1.15), suit)
	var helmet := _sphere(_body, 1.75, Vector3(0, 4.55, 0), white)
	helmet.scale = Vector3(1.0, 0.95, 1.0)
	var visor := _sphere(_body, 1.35, Vector3(0, 4.5, -0.55), dark)
	visor.scale = Vector3(1.0, 0.82, 0.8)
	var eye_white := _material(Color.WHITE, 0.0, 0.3)
	eye_white.emission_enabled = true
	eye_white.emission = Color.WHITE
	eye_white.emission_energy_multiplier = 0.9
	for side: float in [-1.0, 1.0]:
		_sphere(_body, 0.24, Vector3(side * 0.45, 4.6, -1.62), eye_white)
		var cheek := _sphere(_body, 0.2, Vector3(side * 0.85, 4.15, -1.48), _material(Color(1.0, 0.55, 0.6), 0.0, 0.6))
		cheek.scale = Vector3(1.0, 0.6, 0.4)
		var arm := Node3D.new()
		arm.position = Vector3(side * 1.45, 3.2, 0)
		_body.add_child(arm)
		_capsule(arm, 0.42, 1.7, Vector3(0, -0.6, 0), white)
		_sphere(arm, 0.48, Vector3(0, -1.45, 0), suit)
		_limbs.append([arm, 0.0 if side < 0.0 else PI, 1.0])
		var leg := Node3D.new()
		leg.position = Vector3(side * 0.6, 1.25, 0)
		_body.add_child(leg)
		_capsule(leg, 0.5, 1.5, Vector3(0, -0.55, 0), white)
		var boot := _sphere(leg, 0.62, Vector3(0, -1.1, -0.15), suit)
		boot.scale = Vector3(1.0, 0.7, 1.3)
		_limbs.append([leg, PI if side < 0.0 else 0.0, 1.0])
	_cylinder(_body, 0.07, 0.07, 1.2, Vector3(0.7, 6.4, 0.3), _material(Color(0.6, 0.62, 0.7), 0.5, 0.4))
	var bulb := BodyStyle.glow_quad(1.1, suit_color.lightened(0.3), 1.6, 2.4)
	bulb.position = Vector3(0.7, 7.1, 0.3)
	_body.add_child(bulb)
	_sphere(_body, 0.24, Vector3(0.7, 7.1, 0.3), suit)


func _build_native() -> void:
	var body_color: Color = _look.get("body", Color(0.6, 0.9, 0.6))
	var accent_color: Color = _look.get("accent", Color(0.95, 0.6, 0.9))
	var feature: String = _look.get("feature", "antennae")
	var skin := _material(body_color, 0.0, 0.65)
	var accent := _material(accent_color, 0.0, 0.5)
	var blob := _sphere(_body, 2.0, Vector3(0, 2.0, 0), skin)
	blob.scale = Vector3(1.0, 0.92, 0.95)
	var belly := _sphere(_body, 1.25, Vector3(0, 1.6, -1.05), _material(body_color.lightened(0.35), 0.0, 0.7))
	belly.scale = Vector3(1.0, 0.9, 0.5)
	var white := _material(Color.WHITE, 0.0, 0.3)
	var pupil := _material(Color(0.08, 0.08, 0.14), 0.2, 0.2)
	for side: float in [-1.0, 1.0]:
		_sphere(_body, 0.5, Vector3(side * 0.72, 2.75, -1.55), white)
		_sphere(_body, 0.27, Vector3(side * 0.72, 2.72, -1.98), pupil)
		_sphere(_body, 0.09, Vector3(side * 0.62, 2.86, -2.2), white)
		var cheek := _sphere(_body, 0.3, Vector3(side * 1.3, 2.1, -1.5), _material(Color(1.0, 0.55, 0.62), 0.0, 0.7))
		cheek.scale = Vector3(1.0, 0.55, 0.4)
		var foot := Node3D.new()
		foot.position = Vector3(side * 0.85, 0.5, 0)
		_body.add_child(foot)
		var pad := _sphere(foot, 0.62, Vector3(0, -0.1, -0.2), accent)
		pad.scale = Vector3(1.0, 0.6, 1.3)
		_limbs.append([foot, 0.0 if side < 0.0 else PI, 0.6])
		var hand := Node3D.new()
		hand.position = Vector3(side * 1.9, 2.0, 0)
		_body.add_child(hand)
		_sphere(hand, 0.42, Vector3(side * 0.2, -0.3, -0.2), skin)
		_limbs.append([hand, PI if side < 0.0 else 0.0, 0.8])
	var smile := _box(_body, Vector3(0.7, 0.14, 0.14), Vector3(0, 2.05, -1.95), pupil)
	smile.rotation_degrees = Vector3(0, 0, 0)
	match feature:
		"ears":
			for side: float in [-1.0, 1.0]:
				var ear := _capsule(_body, 0.38, 2.6, Vector3(side * 0.7, 4.7, 0.1), skin)
				ear.rotation_degrees = Vector3(-8.0, 0.0, -side * 12.0)
				var inner := _capsule(_body, 0.2, 1.9, Vector3(side * 0.7, 4.7, -0.18), accent)
				inner.rotation_degrees = Vector3(-8.0, 0.0, -side * 12.0)
			_sphere(_body, 0.55, Vector3(0, 1.4, 1.85), _material(Color.WHITE, 0.0, 0.8))
		"antennae":
			for side: float in [-1.0, 1.0]:
				var stalk := _cylinder(_body, 0.09, 0.09, 1.7, Vector3(side * 0.7, 4.5, 0), skin)
				stalk.rotation_degrees = Vector3(0.0, 0.0, -side * 18.0)
				var tip := BodyStyle.glow_quad(1.2, accent_color, 1.5, 2.2)
				tip.position = Vector3(side * 0.97, 5.35, 0)
				_body.add_child(tip)
				_sphere(_body, 0.3, Vector3(side * 0.97, 5.35, 0), accent)
		"crystals":
			for index: int in range(3):
				var shard := PrismMesh.new()
				shard.size = Vector3(0.7, 1.5 - index * 0.25, 0.7)
				var crystal := MeshInstance3D.new()
				crystal.mesh = shard
				var gem := _material(accent_color, 0.3, 0.15)
				gem.emission_enabled = true
				gem.emission = accent_color
				gem.emission_energy_multiplier = 0.5
				crystal.material_override = gem
				crystal.position = Vector3(-0.8 + index * 0.8, 4.3 - absf(index - 1.0) * 0.3, 0.1)
				crystal.rotation_degrees = Vector3(0.0, index * 40.0, (index - 1) * -18.0)
				_body.add_child(crystal)
		"puffs":
			for index: int in range(5):
				var angle := TAU * index / 5.0
				_sphere(_body, 0.8, Vector3(cos(angle) * 1.5, 3.4, sin(angle) * 1.4), skin)
			_cylinder(_body, 0.08, 0.08, 1.0, Vector3(0, 4.4, 0), accent)
			var leaf := _sphere(_body, 0.5, Vector3(0.35, 5.0, 0), accent)
			leaf.scale = Vector3(1.4, 0.35, 0.8)
	_heart = Node3D.new()
	_heart.position = Vector3(0, 6.6, 0)
	_heart.set_meta("base_y", 6.6)
	_heart.visible = false
	_body.add_child(_heart)
	var red := _material(Color(1.0, 0.25, 0.4), 0.0, 0.4)
	red.emission_enabled = true
	red.emission = Color(1.0, 0.2, 0.35)
	red.emission_energy_multiplier = 1.2
	for side: float in [-1.0, 1.0]:
		_sphere(_heart, 0.42, Vector3(side * 0.33, 0.25, 0), red)
	var point := _box(_heart, Vector3(0.72, 0.72, 0.5), Vector3(0, -0.12, 0), red)
	point.rotation_degrees = Vector3(0, 0, 45.0)


func _sphere(parent: Node3D, radius: float, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 24
	mesh.rings = 12
	return _instance(parent, mesh, at, material)


func _capsule(parent: Node3D, radius: float, height: float, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = maxf(height, radius * 2.0)
	mesh.radial_segments = 20
	return _instance(parent, mesh, at, material)


func _cylinder(parent: Node3D, top: float, bottom: float, height: float, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 12
	return _instance(parent, mesh, at, material)


func _box(parent: Node3D, size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _instance(parent, mesh, at, material)


func _instance(parent: Node3D, mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	parent.add_child(instance)
	return instance


func _material(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	return material
