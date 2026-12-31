extends "res://scenes/games/game_sheet.gd"
## 착륙장을 떠나 행성 위의 길을 따라가는 놀이의 뼈대.
## 길 좌표: s 착륙장에서 _heading 쪽으로 땅을 따라간 거리(m), side 길에서 오른쪽(m), high 기준면 위의 높이(m).

const PlanetMap := preload("res://scenes/surface/planet_projection.gd")

var _heading := Vector3.FORWARD
var _right := Vector3.RIGHT


func _take_way(way: Vector3) -> void:
	_heading = way
	_right = way.cross(Vector3.UP)


func _out(s: float, side: float = 0.0) -> Vector3:
	var along := s / PlanetMap.radius
	var up := Vector3.UP * cos(along) + _heading * sin(along)
	return up * cos(side / PlanetMap.radius) + _right * sin(side / PlanetMap.radius)


func _spot(s: float, side: float, high: float) -> Vector3:
	return _out(s, side) * (PlanetMap.radius + high)


## 앞(-Z)이 길을 따라가는 쪽, 위(Y)가 하늘
func _frame(s: float, side: float = 0.0) -> Basis:
	var along := s / PlanetMap.radius
	return PlanetMap.basis_for(_out(s, side), _heading * cos(along) - Vector3.UP * sin(along))


## 땅의 높이. 물과 용암 위에서는 그 겉면
func _ground(s: float, side: float) -> float:
	var flat := PlanetMap.from_sphere(_out(s, side))
	if flat.length() < 10.2:
		return 0.55
	return stage.world.foot_at(flat.x, flat.y)


## 인형을 길 위에 세운다. turn 은 길의 앞쪽에서 왼쪽으로 돌아선 만큼(라디안)
func _stand(node: Node3D, s: float, side: float, turn: float, up: float = 0.0) -> void:
	node.global_transform = Transform3D((_frame(s, side) * Basis(Vector3.UP, turn)).scaled(Vector3.ONE * node.scale.x), _spot(s, side, _ground(s, side) + up))


## 카메라와 marks 사이에 솟은 땅이 있을 때, 모두 보이려면 카메라를 들어 올려야 하는 높이(m). 카메라가 땅속에 들어도 그만큼 든다.
func _over_hills(eye: Vector3, marks: Array) -> float:
	const SPARE := 1.2        # 땅 위로 남기는 틈(m)
	const MOST := 60.0
	var need := 0.0
	for mark: Vector3 in marks:
		for step: int in range(12):
			var part := step / 12.0
			var at := eye.lerp(mark, part)
			var flat := PlanetMap.from_sphere(at.normalized())
			var deep: float = PlanetMap.radius + stage.world.foot_at(flat.x, flat.y) + SPARE - at.length()
			if deep > 0.0:
				need = maxf(need, deep / (1.0 - part))
	return minf(need, MOST)


## 카메라를 길 좌표로 놓는다.
func _look(eye: Vector3, aim: Vector3, focus: Vector3, fov: float) -> void:
	var up := focus.normalized()
	stage.camera.fov = fov
	stage.fly(Transform3D(Basis.looking_at((aim - eye).normalized(), up), eye), up, focus)


## 점토 조각 하나(색은 tint)
static func _clay(mesh: Mesh, color: Color, glow: float = 0.12) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = Clay.material("clay")
	node.set_instance_shader_parameter("tint", color)
	node.set_instance_shader_parameter("warm_glow", glow)
	return node


static func _box(size_: Vector3, color: Color, glow: float = 0.12) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size_
	return _clay(mesh, color, glow)


static func _rod(radius: float, tall: float, color: Color, glow: float = 0.12) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = tall
	mesh.radial_segments = 14
	mesh.rings = 1
	return _clay(mesh, color, glow)


## 바닥에 눕는 얇은 고리(반지름 1). 늘 밝게 보인다.
static func _flat_ring(color: Color, thick: float = 0.12) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = 1.0 - thick
	mesh.outer_radius = 1.0 + thick
	mesh.rings = 48
	mesh.ring_segments = 8
	node.mesh = mesh
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = color
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node
