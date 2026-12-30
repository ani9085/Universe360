extends Node3D
## 직녀성의 실뭉이가 첫인사로 펴 보이는 무지개 천. 실 네 가닥을 차례로 당기면 그 자리에 검은 줄이 남는다.
## 베 짜기 놀이의 본보기와 같은 천, 같은 순서, 같은 가락이다(src/content/starlight.gd).

const Light := preload("res://src/content/starlight.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const WIDE := 2.2                         ## 천의 너비(m)
const TALL := 0.5
const OPEN := 0.35                        ## 천을 펴는 시간(초)
const STAY := 1.6                         ## 다 당긴 다음 펴 두는 시간(초)

static var _picture: ImageTexture

var _time := 0.0
var _beats: Array = []
var _lines: Array = []                    ## 줄마다 {mark, end, rest(실 끝의 제자리)}


## height 이웃의 키(m). 머리 위에 편다
func setup(height: float) -> Node3D:
	name = "light_cloth"
	position = Vector3(0, height + 0.62, 0)
	if _picture == null:
		_picture = Light.cloth(Vector2i(500, 100))
	_beats = Light.beats(Light.HYDROGEN, OPEN + 0.15, 1.6)
	_sheet(Vector2(WIDE + 0.09, TALL + 0.09), Vector3(0, 0, -0.02), Ui.INK)
	_sheet(Vector2(WIDE, TALL), Vector3.ZERO, Color.WHITE, _picture)
	for nm: float in Light.HYDROGEN:
		var x := (Light.along(nm) - 0.5) * WIDE
		var mark := _sheet(Vector2(0.05, TALL), Vector3(x, 0, 0.02), Ui.INK)
		mark.visible = false
		var end := Node3D.new()
		add_child(end)
		end.position = Vector3(x, -TALL * 0.5, 0.03)
		_sheet(Vector2(0.045, 0.34), Vector3(0, -0.02, 0), Ui.INK, null, end)
		(_ball(0.1, Vector3(0, -0.24, 0.04), Ui.INK, end).material_override as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_FRONT      # 뒷면만 그려 테두리로 쓴다
		_ball(0.075, Vector3(0, -0.24, 0.04), Light.hue(nm), end)
		_lines.append({"nm": nm, "mark": mark, "end": end, "rest": end.position.y})
	scale = Vector3(0.001, 1, 1)
	return self


func _paint(color: Color, picture: Texture2D = null) -> StandardMaterial3D:
	var made := StandardMaterial3D.new()
	made.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	made.albedo_color = color
	made.albedo_texture = picture
	return made


func _sheet(size: Vector2, at: Vector3, color: Color, picture: Texture2D = null, under: Node3D = self) -> MeshInstance3D:
	var mesh := QuadMesh.new()
	mesh.size = size
	return _put(mesh, at, _paint(color, picture), under)


func _ball(radius: float, at: Vector3, color: Color, under: Node3D) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 16
	mesh.rings = 8
	return _put(mesh, at, _paint(color), under)


func _put(mesh: Mesh, at: Vector3, paint: Material, under: Node3D) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = at
	under.add_child(node)
	return node


func _process(delta: float) -> void:
	var before := _time
	_time += delta
	var last: float = float(_beats[-1]) + Light.PULL + STAY
	if _time > last + OPEN:
		queue_free()
		return
	for index: int in range(_lines.size()):
		var line: Dictionary = _lines[index]
		var due: float = _beats[index]
		if _time >= due and before < due:
			Sfx.note(Light.pitch(line["nm"]), 0.3, 0.4)
			(line["mark"] as Node3D).visible = true
		(line["end"] as Node3D).position.y = float(line["rest"]) - 0.22 * Light.pull(_time - due)
	# 늘 카메라 쪽을 본다. 폈다가 접히는 것은 너비로 보인다
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var open := smoothstep(0.0, OPEN, _time) * (1.0 - smoothstep(last, last + OPEN, _time))
	var big := (get_parent() as Node3D).global_basis.get_scale().x
	global_basis = camera.global_basis.orthonormalized() * Basis.from_scale(Vector3(maxf(open, 0.001), 1, 1) * big)
