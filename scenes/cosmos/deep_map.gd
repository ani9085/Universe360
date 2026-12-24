extends Node3D
## 태양계 바깥 지도. 1광년에서 관측 가능한 우주 끝까지 하나로 이어진다.
## 가운데는 늘 태양이고, zoom 은 '화면 높이의 절반이 몇 광년인지'의 로그(밑 10)이다.
## 층마다 알맞은 크기에서 나타났다 사라진다. 우리 은하 원반과 우주배경복사 무늬만 모형이고 점은 모두 실제 자료이다.

const Cosmos := preload("res://src/catalog/cosmos.gd")
const StarField := preload("res://scenes/common/star_field.gd")
const Dots := preload("res://scenes/cosmos/dots.gd")
const Ribbon := preload("res://scenes/cosmos/ribbon.gd")
const BodyStyle := preload("res://scenes/space/body_style.gd")
const GalaxyShader := preload("res://scenes/common/shaders/galaxy.gdshader")
const RelicShader := preload("res://scenes/cosmos/shaders/relic.gdshader")

const HALF := 3.64              ## 화면 높이의 절반(장면 단위). 카메라는 10 떨어져 40도로 본다.
const LOWEST := 0.3
const HIGHEST := 10.95
const EDGE_LY := 4.65e10        ## 관측 가능한 우주의 반지름(광년)

var zoom := 1.75
var _layers: Array = []         ## [{node, unit(노드 1이 몇 광년), show: [나타나기 시작, 다 보임, 흐려지기 시작, 사라짐], paints, strong}]
var _discs: Array = []          ## 은하 원반 [{id, node, wide(지름, 광년), paint, least(가장 작을 때의 반지름 px)}]
var _rings: Array = []          ## [{node, ly}]
var _hosts: MultiMeshInstance3D
var _stars: MultiMeshInstance3D


## andromeda: 안드로메다 은하의 자리(광년, 은하 좌표)
func build(andromeda: Vector3) -> void:
	_stars = _add_dots(_star_values(), {"sizes": Vector2(2.2, 9.0), "tints": _star_tints(), "strength": 1.1}, 1.0, [-1.0, -0.5, 3.4, 4.1])
	_hosts = _add_dots(_host_values(), {"sizes": Vector2(8.0, 14.0), "ringed": true, "tints": _host_tints(), "strength": 0.95}, 1.0, [-1.0, -0.5, 4.5, 5.2])
	var groups := Cosmos.clusters()
	_add_dots(_cluster_values(groups.get("open", []), 0.35), {"sizes": Vector2(2.6, 6.0), "color": Color("#a9c8ff"), "strength": 0.6}, 1.0, [3.1, 3.8, 5.0, 5.6])
	_add_dots(_cluster_values(groups.get("globular", []), 0.8), {"sizes": Vector2(4.0, 9.0), "color": Color("#ffd9a0"), "strength": 1.1}, 1.0, [3.7, 4.3, 5.4, 6.0])
	_add_galaxy("milkyway", Vector3(26700.0, 0, 0), 112000.0, Basis.IDENTITY, [3.2, 4.5, 7.2, 7.9], 1.0)
	# 이웃 은하: 자리는 실제, 기운 모습은 그림
	_add_galaxy("andromeda", andromeda, 200000.0, Basis.from_euler(Vector3(1.2, 0.4, 0.5)), [5.5, 6.1, 7.2, 7.9], 1.25)
	for mark: Dictionary in Cosmos.landmarks("galaxies"):
		if mark["id"] in ["lmc", "smc", "m33"]:
			var wide: float = {"lmc": 34000.0, "smc": 19000.0, "m33": 62000.0}[mark["id"]]
			_add_galaxy(mark["id"], vector(mark["xyz"]) * 1.0e6, wide, Basis.from_euler(Vector3(0.7, 1.1, 0.2)), [4.7, 5.3, 7.1, 7.7], 1.1)
	_add_dots(Cosmos.galaxies(), {"sizes": Vector2(1.6, 5.2), "color": Color("#ffe2bd"), "weigh_far": true, "strength": 0.8}, 1.0e6, [5.9, 6.6, 10.2, 10.8])
	_add_wall()
	for power: int in range(0, 11):
		_add_ring(pow(10.0, power))
	apply()


# ───────────────────────── 좌표 ─────────────────────────

static func vector(xyz: Array) -> Vector3:
	return Vector3(float(xyz[0]), float(xyz[1]), float(xyz[2]))


## 은하 좌표(광년) → 장면 방향(은하 북극이 위). 크기는 그대로.
static func lay(galactic: Vector3) -> Vector3:
	return Vector3(galactic.x, galactic.z, -galactic.y)


func per_ly() -> float:
	return HALF / pow(10.0, zoom)


## 은하 좌표(광년)의 지금 장면 속 자리
func at(galactic: Vector3) -> Vector3:
	return lay(galactic) * per_ly()


# ───────────────────────── 층 ─────────────────────────

func _add_dots(values: PackedFloat32Array, options: Dictionary, unit: float, show: Array) -> MultiMeshInstance3D:
	# 자료는 은하 좌표라 노드를 눕혀 장면에 맞춘다.
	var dots: MultiMeshInstance3D = Dots.new().setup(values, options)
	add_child(dots)
	_layers.append({"node": dots, "unit": unit, "show": show, "paints": [dots.paint], "strong": float(options.get("strength", 1.0)), "lay": true})
	return dots


func _add_galaxy(id: String, centre: Vector3, wide: float, lean: Basis, show: Array, strong: float) -> void:
	var holder := Node3D.new()
	add_child(holder)
	var plane := PlaneMesh.new()
	plane.size = Vector2(wide, wide) / 1000.0
	var disc := MeshInstance3D.new()
	disc.mesh = plane
	var paint := ShaderMaterial.new()
	paint.shader = GalaxyShader
	disc.material_override = paint
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	disc.basis = lean
	disc.position = lay(centre) / 1000.0
	holder.add_child(disc)
	_layers.append({"node": holder, "unit": 1000.0, "show": show, "paints": [paint], "strong": strong, "lay": false})
	_discs.append({"id": id, "node": disc, "wide": wide, "paint": paint, "least": 46.0 * sqrt(wide / 112000.0)})


func _add_wall() -> void:
	var ball := SphereMesh.new()
	ball.radius = EDGE_LY / 1.0e9
	ball.height = ball.radius * 2.0
	ball.radial_segments = 96
	ball.rings = 48
	var wall := MeshInstance3D.new()
	wall.mesh = ball
	var paint := ShaderMaterial.new()
	paint.shader = RelicShader
	wall.material_override = paint
	wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(wall)
	_layers.append({"node": wall, "unit": 1.0e9, "show": [9.7, 10.4, 20.0, 21.0], "paints": [paint], "strong": 1.0, "lay": false})


func _add_ring(ly: float) -> void:
	var ring: MeshInstance3D = Ribbon.new().setup(Color("#a3c3d7"), 1.5, 2)
	ring.draw_line(Ribbon.circle(1.0, 180), true)
	ring.paint.set_shader_parameter("dashes", 180.0)
	add_child(ring)
	_rings.append({"node": ring, "ly": ly})


func apply() -> void:
	var scale_ := per_ly()
	for layer: Dictionary in _layers:
		var show: Array = layer["show"]
		var seen: float = smoothstep(show[0], show[1], zoom) * (1.0 - smoothstep(show[2], show[3], zoom))
		var node: Node3D = layer["node"]
		node.visible = seen > 0.004
		if not node.visible:
			continue
		var size: float = scale_ * float(layer["unit"])
		if layer["lay"]:
			node.basis = Basis(Vector3(size, 0, 0), Vector3(0, 0, -size), Vector3(0, size, 0))
		else:
			node.basis = Basis.from_scale(Vector3.ONE * size)
		for paint: ShaderMaterial in layer["paints"]:
			paint.set_shader_parameter("strength", seen * float(layer["strong"]))
	# 은하는 멀리서도 소용돌이가 보이게, 작아지면 그만큼 키워 그린다
	for disc: Dictionary in _discs:
		var pixels: float = float(disc["wide"]) * 0.5 / pow(10.0, zoom) * 540.0
		(disc["node"] as Node3D).scale = Vector3.ONE * maxf(1.0, float(disc["least"]) / pixels)
		disc["paint"].set_shader_parameter("detail", smoothstep(3.9, 4.6, zoom))
	# 가까이 볼수록 별을 크게
	var near := 1.0 - smoothstep(1.2, 3.4, zoom)
	_stars.paint.set_shader_parameter("sizes", Vector2(lerpf(1.6, 3.4, near), lerpf(5.0, 13.0, near)))
	_hosts.paint.set_shader_parameter("sizes", Vector2(lerpf(4.6, 11.0, near), lerpf(6.4, 17.0, near)))
	for ring: Dictionary in _rings:
		var size: float = float(ring["ly"]) * scale_
		var seen := ring_shown(ring["ly"])
		var node: Node3D = ring["node"]
		node.visible = seen > 0.01
		if node.visible:
			node.scale = Vector3.ONE * size
			node.paint.set_shader_parameter("color", Color(Color("#a3c3d7"), 0.55 * seen))


## 은하 원반의 지금 반지름(장면 단위). 원반이 없는 곳은 0.
func disc_radius(id: String) -> float:
	for disc: Dictionary in _discs:
		if disc["id"] == id:
			return float(disc["wide"]) * 0.5 * (disc["node"] as Node3D).scale.x * per_ly()
	return 0.0


## 거리 눈금이 알맞은 크기로 보일 때만 1에 가깝다.
func ring_shown(ly: float) -> float:
	var part := ly / pow(10.0, zoom)
	return smoothstep(0.10, 0.22, part) * (1.0 - smoothstep(1.15, 1.7, part))


func rings() -> Array:
	return _rings.map(func(ring: Dictionary) -> float: return ring["ly"])


# ───────────────────────── 자료 → 점 ─────────────────────────

func _star_values() -> PackedFloat32Array:
	var sky := StarField.sky()
	var values := PackedFloat32Array()
	var count := int(sky.size() / 5)
	values.resize(count * 4)
	for index: int in range(count):
		var from := index * 5
		var x := sky[from]
		var y := sky[from + 1]
		var z := sky[from + 2]
		# 겉보기 등급과 거리에서 진짜 밝기(절대 등급)를 구해 점의 크기로 쓴다.
		var absolute := sky[from + 3] - 5.0 * log(maxf(sqrt(x * x + y * y + z * z), 1.0) / 32.6156) / log(10.0)
		var to := index * 4
		values[to] = x
		values[to + 1] = y
		values[to + 2] = z
		values[to + 3] = clampf((5.5 - absolute) / 13.0, 0.0, 1.0)
	return values


func _star_tints() -> PackedByteArray:
	var sky := StarField.sky()
	var tints := PackedByteArray()
	for index: int in range(int(sky.size() / 5)):
		var color := StarField.color_of(sky[index * 5 + 4])
		tints.append_array([color.r8, color.g8, color.b8])
	return tints


func _host_values() -> PackedFloat32Array:
	var values := PackedFloat32Array()
	for star: Array in Cosmos.hosts():
		var place: Array = star[1]
		values.append_array([float(place[0]), float(place[1]), float(place[2]), clampf((star[4].size() - 1) / 5.0, 0.0, 1.0)])
	return values


func _host_tints() -> PackedByteArray:
	var tints := PackedByteArray()
	for star: Array in Cosmos.hosts():
		var color := BodyStyle.star_color(float(star[2]) if star[2] != null else 5600.0).lerp(Color("#ffe9b8"), 0.35)
		tints.append_array([color.r8, color.g8, color.b8])
	return tints


func _cluster_values(groups: Array, weight: float) -> PackedFloat32Array:
	var values := PackedFloat32Array()
	for group: Array in groups:
		var place: Array = group[1]
		values.append_array([float(place[0]), float(place[1]), float(place[2]), weight])
	return values
