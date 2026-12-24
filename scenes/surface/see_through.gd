extends RefCounted
## 카메라와 인형 사이를 막는 큰 것(집, 상징물, 시설, 로켓)을 잠깐 비쳐 보이게 한다.
## 나무와 바위처럼 흩뿌린 것은 world_scene 의 part_view 가 맡는다.

const CLEAR := 0.84      ## 막고 있을 때의 투명함
const PACE := 4.0        ## 1초에 바뀌는 만큼
const REACH := 90.0

var _items: Array = []
var _wait := 0.0


## 크기는 모형의 상자에서 잰다. 땅에 세운 다음(커지는 연출을 시작하기 전)에 부른다.
func add(node: Node3D) -> void:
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
	var up := node.position.normalized()
	var high := box.end.y * node.scale.y
	var wide := maxf(box.size.x * node.scale.x, box.size.z * node.scale.z) * 0.42
	_items.append({
		"node": node, "wide": wide, "hides": false, "shown": 0.0,
		"foot": node.position + up * minf(wide * 0.6, high * 0.5), "top": node.position + up * maxf(high - wide * 0.6, high * 0.5),
	})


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
	var wide: float = item["wide"]
	for end: Vector3 in ends:
		var pair := Geometry3D.get_closest_points_between_segments(foot, item["top"], eye, end)
		# 인형 뒤에 있거나 바로 곁에 선 것은 그대로 둔다.
		if pair[0].distance_to(pair[1]) < wide and pair[1].distance_to(end) > wide * 0.5 + 1.2:
			return true
	return false


static func _paint(node: Node3D, amount: float) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).transparency = amount
	for child: Node in node.find_children("*", "GeometryInstance3D", true, false):
		(child as GeometryInstance3D).transparency = amount
