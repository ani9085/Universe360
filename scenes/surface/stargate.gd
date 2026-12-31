extends RefCounted
## 별문의 모습. 모형은 테와 돌계단뿐이고, 안쪽의 일렁이는 문은 웜홀 우편로(flight.gd)와 같은 것을 붙인다.
## 짝문이 하나도 없는 문은 비어 있어서 건너편 풍경이 그대로 보인다.

const Clay := preload("res://scenes/common/clay.gd")
const Portal := preload("res://scenes/cosmos/shaders/portal.gdshader")

const MODEL := "stargate"
const SIZE := 3.1
const HEART := Vector3(0.0, 1.72, 0.0)      ## 테의 한가운데(모형 단위)
const INNER := 1.45                         ## 테 안쪽의 반지름
const STEP := 0.29                          ## 돌계단 윗면의 높이
const OUT := 2.25                           ## 문을 나와 서는 자리까지의 거리
const TALL := 3.75


static func make(open: bool) -> Node3D:
	var node := Clay.prop(MODEL)
	light(node, open)
	return node


## 안쪽의 문을 켜고 끈다
static func light(node: Node3D, open: bool) -> void:
	var disc: MeshInstance3D = node.get_node_or_null("disc")
	if disc == null:
		var plate := QuadMesh.new()
		plate.size = Vector2.ONE * INNER * 2.0 / 0.98
		var paint := ShaderMaterial.new()
		paint.shader = Portal
		disc = MeshInstance3D.new()
		disc.name = "disc"
		disc.mesh = plate
		disc.material_override = paint
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		disc.position = HEART
		node.add_child(disc)
	disc.visible = open


## 문을 드나드는 길의 한 점. at 이 문이 선 자리, side 는 앞(-1)이나 뒤(1), part 0 은 문 밖, 1 은 문 한가운데. aside 는 옆으로 비켜 선 만큼(m)
static func on_way(at: Transform3D, side: float, part: float, aside: float = 0.0) -> Vector3:
	var hop := sin(PI * part) * 0.22
	return at * Vector3(aside / SIZE * (1.0 - part), STEP * smoothstep(0.35, 0.75, part) + hop, side * OUT * (1.0 - part))
