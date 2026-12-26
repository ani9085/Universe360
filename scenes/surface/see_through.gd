extends RefCounted
## 카메라와 인형 사이를 막는 큰 것(집, 상징물, 시설, 로켓)을 잠깐 비쳐 보이게 한다.
## 나무와 바위처럼 흩뿌린 것은 world_scene 의 part_view 가 맡는다.

const CLEAR := 0.84      ## 막고 있을 때의 투명함
const PACE := 4.0        ## 1초에 바뀌는 만큼
const REACH := 90.0

var _items: Array = []
var _wait := 0.0


## 크기와 가운데는 모형의 상자에서 잰다. 땅에 세운 다음(커지는 연출을 시작하기 전)에 부른다.
## 큰 모형의 한 조각만 따로 볼 때는 base 에 그 모형이 놓인 자리를 준다.
func add(node: Node3D, base: Transform3D = Transform3D.IDENTITY) -> void:
	var box := AABB()
	for child: Node in node.find_children("*", "MeshInstance3D", true, false):
		var skin: MeshInstance3D = child
		if skin.mesh == null:
			continue
		var place := Transform3D.IDENTITY
		var step: Node = skin
		while step != node:
			place = (step as Node3D).transform * place
			step = step.get_parent()
		var part := place * skin.get_aabb()
		box = part if box.size == Vector3.ZERO else box.merge(part)
	var at := base * node.transform
	var up := at.origin.normalized()
	var low := maxf(box.position.y, 0.0) if base == Transform3D.IDENTITY else box.position.y      # 땅에 묻힌 만큼은 빼고 잰다
	var heart := at * Vector3(box.get_center().x, (low + box.end.y) * 0.5, box.get_center().z)
	var wide := maxf(box.size.x * node.scale.x, box.size.z * node.scale.z) * 0.42
	var tall := maxf((box.end.y - low) * node.scale.y * 0.5 - wide * 0.6, 0.0)
	_items.append({"node": node, "wide": wide, "hides": false, "shown": 0.0, "foot": heart - up * tall, "top": heart + up * tall})


func update(eye: Vector3, ends: Array, delta: float) -> void:
	_wait -= delta
	var look := _wait <= 0.0
	if look:
		_wait = 0.1
	for index: int in range(_items.size() - 1, -1, -1):
		var item: Dictionary = _items[index]
		if not is_instance_valid(item["node"]):
			_items.remove_at(index)
			continue
		if look:
			item["hides"] = _hides(item, eye, ends)
		var goal := CLEAR if item["hides"] else 0.0
		if not is_equal_approx(float(item["shown"]), goal):
			item["shown"] = move_toward(float(item["shown"]), goal, delta * PACE)
			_paint(item["node"], item["shown"])


static func _hides(item: Dictionary, eye: Vector3, ends: Array) -> bool:
	var foot: Vector3 = item["foot"]
	if foot.distance_to(eye) > REACH:
		return false
	for end: Vector3 in ends:
		if between(foot, item["top"], eye, end, item["wide"]):
			return true
	return false


## foot 에서 top 까지 선, 반지름 wide 의 것이 카메라(eye)와 인형(end) 사이를 막는가.
## 인형 뒤에 있거나 옆에 나란히 선 것은 막는 것이 아니다. 바로 곁이라도 카메라 쪽으로 나와 있으면 막는다.
static func between(foot: Vector3, top: Vector3, eye: Vector3, end: Vector3, wide: float) -> bool:
	var pair := Geometry3D.get_closest_points_between_segments(foot, top, eye, end)
	return pair[0].distance_to(pair[1]) < wide and (pair[0] - end).dot((eye - end).normalized()) > minf(wide * 0.4, 1.6) + 0.4


static func _paint(node: Node3D, amount: float) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).transparency = amount
	for child: Node in node.find_children("*", "GeometryInstance3D", true, false):
		(child as GeometryInstance3D).transparency = amount
