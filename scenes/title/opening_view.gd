extends Node3D
## 게임을 처음 켰을 때의 오프닝(38초). 별이 띄운 편지가 별빛 우체국에 닿고, 집배원이 답장을 싣고 이웃들을 만나러 간다.
## 동영상이 아니라 게임 안의 모형들이 움직이는 장면이다. 그래서 용량이 늘지 않고, 화면 말과 화면 크기를 가리지 않는다.
## 마지막에는 이 우주가 우표 한 장이 되고, 봉투에 적힌 이름이 첫 화면의 제목과 같은 자리에 온다.
## 모든 자리는 _time 하나로 정한다. 장면은 곡(opening_tune.gd)의 마디에 맞춰 바뀐다.

const Say := preload("res://src/core/say.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Settings := preload("res://src/ui/settings.gd")
const Touch := preload("res://src/ui/touch.gd")
const Finish := preload("res://src/ui/finish.gd")
const Dances := preload("res://src/content/dances.gd")
const Clay := preload("res://scenes/common/clay.gd")
const Puffs := preload("res://scenes/common/puffs.gd")
const Flame := preload("res://scenes/common/flame.gd")
const StarField := preload("res://scenes/common/star_field.gd")
const DomeShader := preload("res://scenes/common/shaders/dome.gdshader")
const Figure := preload("res://scenes/characters/figure.gd")
const Neighbours := preload("res://scenes/surface/neighbours.gd")
const PlanetMap := preload("res://scenes/surface/planet_projection.gd")
const SmallPlanet := preload("res://scenes/title/small_planet.gd")
const OpeningCover := preload("res://scenes/title/opening_cover.gd")

const LONG := 38.0                     ## 오프닝의 길이(초)
const FOV := 40.0
const CAPTION := 38                    ## 자막 글씨 크기
const CAPTION_WIDE := 1180.0           ## 자막 한 줄의 가장 긴 폭
const LETTER_IN := 8.75                ## 편지가 우체통에 들어가는 때
const WALK := [10.6, 13.0]             ## 집배원이 로켓까지 걷는 동안
const LIFT := 15.0
const MEET: Array = [17.9, 20.4, 22.9, 25.4, 27.9]     ## 이웃마다 편지를 던지는 때
const FALL := 0.75                     ## 던진 편지가 이웃에게 닿기까지
const GATHER := 32.0                   ## 온 우주가 한 화면에 모이는 때
const FOLD := 34.0                     ## 우표 한 장이 되는 때
const MARK := 35.0                     ## 소인을 찍는 때
const STAR := Vector3(-30, 23, -8)
const EMBLEM := Vector3(-0.5, 2.0, 0)  ## 다 모였을 때의 한가운데
const EMBLEM_HIGH := 56.0              ## 그때 담을 높이(m)

const EARTH := {"at": Vector3.ZERO, "size": 10.0, "inks": ["#88a95f", "#a3bd6e", "#6e8f55", "#e2cf9c"], "sea": ["#2f7596", "#7dbccb"]}
## at 자리, tall 편지가 뜰 높이(머리 위), people [[방향, 크기]…], house 집, things [[모형, 방향, 크기]…]
const WORLDS: Array = [
	{"id": "sol.earth.moon", "at": Vector3(21, 14, -2), "size": 4.2, "inks": ["#b4b8bd", "#d0d1cf", "#868c96", "#e2e1dc"], "bumps": 0.06,
			"house": ["moonhouse", Vector3(0.36, 1.0, -0.22), 0.62], "tall": 3.7, "people": [[Vector3(-0.24, 1.0, 0.40), 1.15], [Vector3(0.52, 1.0, 0.42), 0.86]],
			"things": [["laurel", Vector3(-0.72, 0.72, -0.25), 0.72], ["ricecakes", Vector3(0.12, 1.0, 0.66), 0.62], ["moonrock", Vector3(0.95, 0.35, 0.35), 0.8], ["moonrock", Vector3(-0.8, 0.1, 0.65), 0.7], ["laurel", Vector3(0.75, -0.6, 0.45), 0.6]]},
	{"id": "sol.mars", "at": Vector3(28, -5, 1), "size": 4.0, "inks": ["#bf6e47", "#d99263", "#8d4830", "#e7b48a"], "bumps": 0.07,
			"house": ["forgehut", Vector3(-0.42, 1.0, -0.25), 0.62], "tall": 2.95, "people": [[Vector3(0.20, 1.0, 0.36), 1.15], [Vector3(-0.50, 1.0, 0.46), 0.88]],
			"things": [["boltplant", Vector3(0.78, 0.75, 0.0), 0.72], ["redrock", Vector3(-0.95, 0.35, 0.3), 0.9], ["redrock", Vector3(0.6, 0.1, 0.85), 0.7], ["boltplant", Vector3(-0.5, -0.5, 0.75), 0.6]]},
	{"id": "sol.jupiter.io", "at": Vector3(12, -19, 2), "size": 4.2, "inks": ["#e3cb57", "#f1e49d", "#c5742a", "#4a3a31"], "bumps": 0.05,
			"house": ["caramelhouse", Vector3(0.40, 1.0, -0.22), 0.66], "tall": 2.75, "people": [[Vector3(-0.22, 1.0, 0.38), 1.15], [Vector3(0.46, 1.0, 0.46), 0.88]],
			"things": [["lollipop", Vector3(-0.70, 0.85, -0.05), 0.95], ["lollipop", Vector3(0.88, 0.62, 0.15), 0.8], ["sulfur", Vector3(-0.85, 0.2, 0.55), 0.8], ["sugarstone", Vector3(0.55, 0.0, 0.85), 0.8], ["lollipop", Vector3(-0.55, -0.45, 0.75), 0.7]]},
	{"id": "sol.saturn", "at": Vector3(-14, -18, 0), "size": 4.0, "inks": ["#e4c98f", "#f3e3b8", "#c79f63", "#f7ecd0"], "bumps": 0.02,
			"rings": [[5.4, 6.3, "#cdb588"], [6.45, 7.5, "#efe2c2"], [7.62, 8.1, "#b99f73"]], "tilt": Vector3(0.30, 0.0, -0.20),
			"house": ["saturnhouse", Vector3(-0.42, 1.0, -0.20), 0.62], "tall": 2.75, "people": [[Vector3(0.20, 1.0, 0.34), 1.15], [Vector3(-0.42, 1.0, 0.44), 0.88]],
			"things": [["hoopstand", Vector3(0.74, 0.85, -0.1), 0.8], ["moonsheep", Vector3(0.62, 0.9, 0.55), 0.6]]},
	{"id": "sol.pluto", "at": Vector3(-26, 1, -2), "size": 4.0, "inks": ["#d9c3a6", "#f3eee4", "#93543c", "#e6d6c2"], "bumps": 0.05,
			"house": ["snowhut", Vector3(0.42, 1.0, -0.24), 0.64], "tall": 2.85, "people": [[Vector3(-0.20, 1.0, 0.36), 1.15], [Vector3(0.48, 1.0, 0.42), 0.88]],
			"things": [["snowman", Vector3(-0.72, 0.85, -0.05), 0.8], ["tholin", Vector3(0.88, 0.45, 0.35), 0.8], ["snowman", Vector3(-0.55, -0.3, 0.8), 0.6], ["tholin", Vector3(-0.92, 0.15, 0.4), 0.7]]},
]
## 편지의 길 [때, 자리]. 마지막 자리(우체통)는 setup 이 붙인다
const LETTER_WAY: Array = [[3.0, STAR + Vector3(0, -0.2, 1.4)], [3.8, STAR + Vector3(1.6, 1.2, 2.6)], [4.6, STAR + Vector3(3.4, 0.4, 3.4)], [5.4, STAR + Vector3(5.6, 0.6, 4.6)],
		[6.4, Vector3(-17.0, 21.0, 9.0)], [7.5, Vector3(-9.5, 17.2, 10.5)], [8.2, Vector3(-6.0, 14.2, 8.4)]]
## 로켓의 길 [때, 자리]. 처음과 이웃 앞은 setup 이 셈한다
const HOME_AGAIN: Array = [[30.2, Vector3(-16.0, 16.5, 5.0)], [32.0, Vector3(-6.0, 22.5, 4.0)], [35.0, Vector3(1.5, 24.0, 3.0)], [40.0, Vector3(9.0, 23.6, 2.0)]]
## 카메라 [때, 눈, 보는 곳]. 이웃 앞의 자리는 setup 이 끼워 넣는다
const VIEWS: Array = [
	[0.0, STAR + Vector3(2.2, 0.1, 8.8), STAR + Vector3(1.5, -0.5, 0)],
	[2.8, STAR + Vector3(2.0, 0.2, 7.8), STAR + Vector3(1.4, -0.5, 0)],
	[4.4, STAR + Vector3(3.8, 0.5, 10.4), STAR + Vector3(3.0, -0.4, 1.0)],
	[5.5, STAR + Vector3(8.0, -0.8, 17.0), STAR + Vector3(6.4, -1.0, 4.0)],
	[6.6, Vector3(-11.5, 18.2, 27.0), Vector3(-13.0, 17.8, 5.0)],
	[7.6, Vector3(-4.6, 14.4, 23.5), Vector3(-5.0, 13.0, 2.0)],
	[8.6, Vector3(-1.4, 12.2, 20.5), Vector3(-1.2, 11.0, 0)],
	[10.4, Vector3(0.0, 11.8, 19.6), Vector3(0.4, 10.9, 0)],
	[12.6, Vector3(5.0, 11.2, 18.0), Vector3(5.4, 8.9, 0)],
	[14.8, Vector3(6.6, 10.6, 17.0), Vector3(7.0, 8.1, 0)],
	[15.6, Vector3(7.4, 11.0, 18.0), Vector3(7.8, 8.9, 0)],
	[16.5, Vector3(10.6, 13.6, 20.0), Vector3(11.4, 12.0, 0)],
]

var _main: Node
var _ui: Control
var _camera: Camera3D
var _far: Node3D                 ## 별과 은하수. 카메라를 따라다닌다
var _stars: ShaderMaterial
var _earth: Node3D
var _star: Node3D
var _halo: MeshInstance3D
var _letter: Node3D
var _postbox: Node3D
var _postbox_at := Transform3D.IDENTITY
var _heroes: Array = []          ## 우체국 앞에 선 이들
var _walker: Node3D              ## 로켓에 타는 집배원
var _walk_from := Vector3.ZERO
var _pad := Vector3.ZERO         ## 로켓이 선 쪽
var _ship := Node3D.new()
var _flame: MeshInstance3D
var _smoke: Node3D
var _sparks: Node3D
var _folk: Array = []            ## 이웃마다 {people, mail(날아가는 편지), to}
var _dashes: MultiMeshInstance3D
var _dash_times := PackedFloat32Array()
var _letter_way: Array = []
var _ship_way: Array = []
var _views: Array = []
var _cues: Array = []            ## [때, 할 일]
var _next := 0
var _time := 0.0
var _cover: Control
var _slip: Control               ## 지금 떠 있는 글
var _skip: Button
var _veil: ColorRect
var _seen := -1                  ## 움직임 줄이기에서 지금 보여 주는 장면
var _over := false
var _quiet := false              ## 건너뛰는 동안에는 소리를 내지 않는다
var _owed := 0.0
var _shake := 0.0


func setup(session: RefCounted, ui_parent: Control, main: Node) -> void:
	_main = main
	_ui = ui_parent
	_build_space()
	_build_earth(session.worlds.hero_ids())
	_build_worlds()
	_build_ship()
	_plan_views()
	_camera = Camera3D.new()
	_camera.fov = FOV
	_camera.near = 0.2
	_camera.far = 6000.0
	add_child(_camera)
	_camera.make_current()
	_build_paper()
	_write_cues()
	add_to_group(Touch.FITS)
	_show(0.0, 0.0)


func on_state(_state: Dictionary) -> void:
	pass


func refit() -> void:
	_cover.fit()
	_place_skip()


# ───────────────────────── 무대 ─────────────────────────

func _build_space() -> void:
	var air := Environment.new()
	air.background_mode = Environment.BG_COLOR
	air.background_color = Color.BLACK
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = Color("#a9bcd8")
	air.ambient_light_energy = 0.62
	air.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	air.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	Finish.glow(air)
	air.glow_intensity = 0.5
	air.glow_bloom = 0.0
	air.glow_hdr_threshold = 1.15
	var world := WorldEnvironment.new()
	world.environment = air
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("#fff0d2")
	sun.light_energy = 1.05
	sun.rotation_degrees = Vector3(-42, 34, 0)
	sun.shadow_enabled = true
	sun.shadow_blur = 1.4
	Finish.shade(sun, 58.0)
	add_child(sun)

	_far = Node3D.new()
	add_child(_far)
	var dome := MeshInstance3D.new()
	var shell := SphereMesh.new()
	shell.radius = 4000.0
	shell.height = 8000.0
	shell.radial_segments = 48
	shell.rings = 24
	dome.mesh = shell
	var paint := ShaderMaterial.new()
	paint.shader = DomeShader
	paint.render_priority = -120
	paint.set_shader_parameter("zenith", Color("#070d1c"))
	paint.set_shader_parameter("horizon", Color("#101a31"))
	paint.set_shader_parameter("below", Color("#091122"))
	paint.set_shader_parameter("band", 0.55)
	paint.set_shader_parameter("dust", 1.5)
	paint.set_shader_parameter("band_axis", Vector3(0.5, 0.84, 0.1))
	paint.set_shader_parameter("band_center", Vector3(-0.3, 0.1, -1.0))
	dome.material_override = paint
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_far.add_child(dome)
	var field := StarField.create(Vector3.ZERO, Basis.from_euler(Vector3(0.62, -0.5, 0.95)), 3000.0, {"faint": 6.2, "gain": 1.6})
	_stars = field.material_override
	_stars.set_shader_parameter("brightness", 1.0)
	_stars.set_shader_parameter("twinkle", 0.4)
	_far.add_child(field)

	_star = Clay.prop("starface")
	_star.position = STAR
	add_child(_star)
	_give_face()
	_halo = _glow(9.0, Color("#ffd87a"), 0.5)
	_halo.position = STAR + Vector3(0, 0, -0.6)
	add_child(_halo)
	_letter = Clay.prop("skyletter")
	_letter.visible = false
	for part: Node in _letter.find_children("*", "GeometryInstance3D", true, false) + ([_letter] if _letter is GeometryInstance3D else []):
		(part as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF     # 별의 얼굴에 그늘을 지우지 않는다
	add_child(_letter)
	_sparks = Puffs.new().setup(110, true)
	add_child(_sparks)
	_smoke = Puffs.new().setup(130)
	add_child(_smoke)


## 별에게도 얼굴이 있다. 인형들의 눈과 입을 앞면에 붙인다.
func _give_face() -> void:
	var face := Node3D.new()
	face.rotation.y = PI                       # 눈과 입은 -Z 를 보고 빚어 두었다
	_star.add_child(face)
	for part: Array in [["eye_joy", Vector3(-0.24, 0.10, -0.375), 0.125], ["eye_joy", Vector3(0.24, 0.10, -0.375), 0.125], ["smile", Vector3(0, -0.09, -0.40), 0.19]]:
		var bit := Clay.part("gear", part[0])
		bit.position = part[1]
		bit.scale = Vector3.ONE * float(part[2])
		bit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		face.add_child(bit)


## 가운데가 밝은 빛 덩이
func _glow(wide: float, ink: Color, much: float) -> MeshInstance3D:
	var fall := Gradient.new()
	# 가장자리에 테가 보이지 않게 멀어질수록 천천히 옅어진다
	fall.colors = PackedColorArray()
	fall.offsets = PackedFloat32Array()
	for step: int in range(12):
		var out := step / 11.0
		fall.add_point(out, Color(1, 1, 1, much * pow(1.0 - out, 2.6)))
	var dot := GradientTexture2D.new()
	dot.gradient = fall
	dot.use_hdr = true                    # 여덟 비트로는 옅은 쪽에 나이테 같은 층이 진다
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(1.0, 0.5)
	dot.width = 256
	dot.height = 256
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	paint.billboard_keep_scale = true
	paint.albedo_color = ink
	paint.albedo_texture = dot
	var card := QuadMesh.new()
	card.size = Vector2.ONE * wide
	var node := MeshInstance3D.new()
	node.mesh = card
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


func _build_earth(ids: Array) -> void:
	const FRONT := Vector3(0, 0, 1)
	_pad = Vector3(0.70, 0.70, 0.30).normalized()
	_earth = SmallPlanet.new()
	add_child(_earth)
	_earth.setup(EARTH["size"], EARTH["inks"], {"sea": EARTH["sea"], "flats": [[Vector3(0, 1, 0.08), 5.6], [_pad, 1.9]], "bumps": 0.03, "seed": 12})
	_earth.put("postoffice", _yard(0.6, -1.2), FRONT, 1.0)
	for tree: Array in [[-5.0, -2.0, 1.25], [5.2, -3.2, 1.1], [-6.6, 0.8, 0.95]]:
		_earth.put("tree", _yard(tree[0], tree[1]), FRONT + Vector3(tree[0] * 0.1, 0, 0), tree[2])
	for bit: Array in [["tree", Vector3(-0.95, 0.25, 0.35), 0.9], ["mailhouse", Vector3(-0.72, -0.35, 0.62), 0.55], ["tree", Vector3(-0.4, -0.55, 0.75), 0.8], ["mailhouse", Vector3(0.62, -0.42, 0.68), 0.5],
			["tree", Vector3(0.92, -0.1, 0.42), 0.8], ["tree", Vector3(0.25, -0.2, 0.96), 0.75], ["flowers", Vector3(-0.30, 0.55, 0.78), 0.9], ["flowers", Vector3(0.18, 0.5, 0.85), 0.8]]:
		_earth.put(bit[0], bit[1], FRONT, bit[2])
	_postbox = _earth.put("postbox", _yard(-4.7, 3.0), FRONT, 1.75)
	_postbox_at = _postbox.transform
	var chief := _figure("chief", {"seed": 0.4})
	_earth.stand(chief, _yard(-3.0, 3.7), FRONT, 1.12)
	_heroes = [chief]
	# 로켓에 탈 아이가 맨 오른쪽에 선다
	var line: Array = ids.slice(1) + [ids[0]]
	for index: int in range(line.size()):
		var figure := _figure(line[index], {"seed": index * 1.9})
		var way := _yard(-1.45 + index * 1.42, 4.3 - absf(index - 2.0) * 0.12)
		_earth.stand(figure, way, FRONT)
		if index == line.size() - 1:
			_walker = figure
			_walk_from = way
		else:
			_heroes.append(figure)


## 우체국 마당의 자리(가운데에서 오른쪽, 앞으로 몇 m) → 방향
func _yard(right: float, front: float) -> Vector3:
	return Vector3(right, float(EARTH["size"]) * 0.847, front).normalized()


func _figure(model: String, look: Dictionary) -> Node3D:
	var figure := Figure.new()
	add_child(figure)
	figure.setup(model, look)
	remove_child(figure)
	return figure


func _build_worlds() -> void:
	const FRONT := Vector3(0, 0, 1)
	for index: int in range(WORLDS.size()):
		var world: Dictionary = WORLDS[index]
		var ball := SmallPlanet.new()
		ball.position = world["at"]
		add_child(ball)
		var options := {"flats": [[world["house"][1], 1.55]], "bumps": world["bumps"], "seed": 20 + index}
		for key: String in ["rings", "tilt"]:
			if world.has(key):
				options[key] = world[key]
		ball.setup(world["size"], world["inks"], options)
		var house: Array = world["house"]
		ball.put(house[0], house[1], FRONT, house[2])
		for thing: Array in world["things"]:
			ball.put(thing[0], thing[1], FRONT, thing[2])
		var people: Array = []
		for number: int in range(world["people"].size()):
			var spot: Array = world["people"][number]
			var kind: Array = Neighbours.figure_of(world["id"], number, {})
			var look: Dictionary = kind[1]
			look.erase("size")
			var figure := _figure(kind[0], look)
			ball.stand(figure, spot[0], FRONT, spot[1])
			people.append(figure)
		var mail := Clay.prop("skyletter")
		mail.visible = false
		add_child(mail)
		var first: Vector3 = world["people"][0][0].normalized()
		_folk.append({"people": people, "mail": mail, "to": world["at"] + first * (float(world["size"]) + float(world["tall"]))})


func _build_ship() -> void:
	add_child(_ship)
	var hull := Clay.prop("ship")
	hull.scale = Vector3.ONE * 0.62
	_ship.add_child(hull)
	_flame = Flame.make(0.62, 2.9)
	_flame.position.y = 0.24
	_ship.add_child(_flame)
	var ground: float = _earth.high(_pad) - 0.06
	_ship_way = [[LIFT, _pad * ground], [LIFT + 0.7, _pad * (ground + 0.9)], [LIFT + 1.5, _pad * (ground + 5.0) + Vector3(0, 0.8, 0.4)]]
	for index: int in range(WORLDS.size()):
		var world: Dictionary = WORLDS[index]
		var over: Vector3 = world["at"] + Vector3(0, float(world["size"]) + 3.0, 2.8)
		# 오른쪽 위의 달에는 왼쪽에서 들어오고, 아래의 이웃들은 오른쪽에서 왼쪽으로 지난다
		var way := 1.0 if index < 1 else -1.0
		if index in [1, 2]:             # 위에서 내려올 때 지붕을 스치지 않게 바깥으로 돌아 들어온다
			_ship_way.append([float(MEET[index]) - 0.72, over + (Vector3(3.9, 3.0, 0.8) if index == 1 else Vector3(6.2, 4.6, 0.6))])
		_ship_way.append([float(MEET[index]) - 0.1, over + Vector3(-1.8 * way, [0.0, 0.7, 1.2, 0.0, 0.0][index], 0)])
		_ship_way.append([float(MEET[index]) + 0.9, over + Vector3(2.6 * way, -0.5 if index in [0, 1] else 0.3, 0.4)])
	_ship_way.append_array(HOME_AGAIN)
	_letter_way = LETTER_WAY.duplicate()
	_letter_way.append([LETTER_IN, _earth.transform * (_postbox_at * Vector3(0, 0.98, -0.5))])
	_lay_dashes()


## 로켓이 지나온 길에 남는 항공 우편 줄(빨강, 하양, 파랑)
func _lay_dashes() -> void:
	const STEP := 1.45
	var spots: Array = []
	var walked := 0.0
	var before := _along(_ship_way, LIFT + 0.9)
	var time := LIFT + 0.9
	while time < LONG + 1.0:
		time += 0.02
		var here := _along(_ship_way, time)
		walked += here.distance_to(before)
		if walked >= STEP:
			walked = 0.0
			spots.append([here, (here - before).normalized()])
			_dash_times.append(time)
		before = here
	var bar := BoxMesh.new()
	bar.size = Vector3(0.15, 0.82, 0.15)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = bar
	many.instance_count = spots.size()
	for index: int in range(spots.size()):
		many.set_instance_transform(index, Transform3D(Basis(Quaternion(Vector3.UP, spots[index][1])), spots[index][0]))
		many.set_instance_color(index, [Ui.POSTBOX, Ui.STAMP_PAPER, Ui.AIRBLUE.lightened(0.25)][index % 3])
	many.visible_instance_count = 0
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_dashes = MultiMeshInstance3D.new()
	_dashes.multimesh = many
	_dashes.material_override = paint
	_dashes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_dashes)


# ───────────────────────── 카메라 ─────────────────────────

func _plan_views() -> void:
	_views = VIEWS.duplicate()
	for index: int in range(WORLDS.size()):
		var world: Dictionary = WORLDS[index]
		var at: Vector3 = world["at"]
		var size: float = world["size"]
		var side := 1.0 if index % 2 == 0 else -1.0
		var look := at + Vector3(0, size * 0.66 + 1.5, 0)
		_views.append([float(MEET[index]) - 0.1, at + Vector3(-1.6 * side, size + 2.3, 15.4), look])
		_views.append([float(MEET[index]) + 1.3, at + Vector3(1.0 * side, size + 1.9, 14.2), look])


## [눈, 보는 곳]. 온 우주가 모인 뒤에는 봉투가 다가오는 만큼 물러난다.
func _view_at(time: float) -> Array:
	var room := get_viewport().get_visible_rect().size
	if time >= GATHER:
		return _emblem_view(room)
	var narrow := clampf(16.0 / 9.0 * room.y / maxf(room.x, 1.0), 1.0, 1.4)
	var eyes := _views.map(func(one: Array) -> Array: return [one[0], one[2] + (one[1] - one[2]) * narrow])
	var spots := _views.map(func(one: Array) -> Array: return [one[0], one[2]])
	var last := _emblem_view(room)
	eyes.append([GATHER, last[0]])
	spots.append([GATHER, last[1]])
	return [_along(eyes, time), _along(spots, time)]


func _emblem_view(room: Vector2) -> Array:
	var hole: Rect2 = _cover.hole()
	var away := EMBLEM_HIGH * room.y / (hole.size.y * 2.0 * tan(deg_to_rad(FOV) * 0.5))
	away = maxf(away, EMBLEM_HIGH * 1.22 * room.y / (hole.size.x * 2.0 * tan(deg_to_rad(FOV) * 0.5)))
	var each := 2.0 * away * tan(deg_to_rad(FOV) * 0.5) / room.y
	var off := hole.get_center() - room * 0.5
	var look := EMBLEM + Vector3(-off.x, off.y, 0) * each
	return [look + Vector3(0, 0, away), look]


## 때가 적힌 자리들을 부드럽게 잇는다
static func _along(knots: Array, time: float) -> Vector3:
	if time <= float(knots[0][0]):
		return knots[0][1]
	var last := knots.size() - 1
	if time >= float(knots[last][0]):
		return knots[last][1]
	var index := 0
	while float(knots[index + 1][0]) < time:
		index += 1
	var from: Array = knots[index]
	var to: Array = knots[index + 1]
	var before: Array = knots[maxi(index - 1, 0)]
	var after: Array = knots[mini(index + 2, last)]
	var long: float = to[0] - from[0]
	var early: float = float(before[0]) - float(from[0]) if index > 0 else -long
	var late: float = float(after[0]) - float(from[0]) if index + 2 <= last else long * 2.0
	return (from[1] as Vector3).cubic_interpolate_in_time(to[1], before[1] if index > 0 else from[1], after[1] if index + 2 <= last else to[1],
			(time - float(from[0])) / long, long, early, late)


func _aim(delta: float) -> void:
	var time := _time
	if Settings.value("calm"):
		# 카메라가 날아다니지 않는다. 장면마다 한 자리에서 보고, 넘어갈 때는 잠깐 어두워진다.
		var stills: Array = [[0.0, 2.6], [5.6, 9.0], [12.6, 14.9]]
		for index: int in range(WORLDS.size()):
			stills.append([float(MEET[index]) - 0.7, float(MEET[index]) + 0.4])
		stills.append([GATHER - 1.4, GATHER - 0.01])
		stills.append([GATHER, GATHER])
		var number := 0
		while number + 1 < stills.size() and float(stills[number + 1][0]) <= _time:
			number += 1
		if number != _seen:
			_seen = number
			if number > 0:
				_veil.color.a = 1.0
				_veil.create_tween().tween_property(_veil, "color:a", 0.0, 0.5).set_ease(Tween.EASE_OUT)
		time = maxf(float(stills[number][1]), _time if number == stills.size() - 1 else 0.0)
	var view := _view_at(time)
	_shake = move_toward(_shake, 0.0, delta * maxf(_shake * 3.0, 0.1))
	var jolt := Vector3(sin(_time * 61.0), sin(_time * 53.0 + 1.0), 0) * (0.0 if Settings.value("calm") else _shake)
	_camera.look_at_from_position(view[0] + jolt, view[1] + jolt * 0.6, Vector3.UP)
	# 휴대폰은 화면이 낮아 자막이 발밑을 가린다. 그만큼 무대를 올려 보여 준다.
	var lift := 0.055 * (1.0 - smoothstep(GATHER - 2.6, GATHER - 1.2, time)) if get_viewport().get_visible_rect().size.y < 1000.0 else 0.0
	_camera.v_offset = -lift * 2.0 * (view[0] as Vector3).distance_to(view[1]) * tan(deg_to_rad(FOV) * 0.5)
	_far.position = _camera.position


# ───────────────────────── 움직임 ─────────────────────────

func _process(delta: float) -> void:
	if _over:
		return
	delta = minf(delta, 0.1)
	_time += delta
	_main.music.perform("opening", _time)
	_run_cues()
	_show(_time, delta)
	if _time >= LONG:
		_finish()


func _show(time: float, delta: float) -> void:
	_skip.visible = time < FOLD
	_cover.show_at(_ease(_span(time, GATHER, FOLD)), _span(time, MARK - 0.10, MARK + 0.06), bool(Settings.value("calm")))
	_aim(delta)
	_show_star(time)
	_show_letter(time, delta)
	_show_walker(time)
	_show_ship(time, delta)
	_show_mail(time)


static func _span(time: float, from: float, to: float) -> float:
	return clampf((time - from) / (to - from), 0.0, 1.0)


static func _ease(share: float) -> float:
	return share * share * (3.0 - 2.0 * share)


func _show_star(time: float) -> void:
	# 편지를 띄우기 앞서 한 번 움츠렸다가 톡 편다
	var squeeze := sin(_span(time, 2.3, 3.0) * PI) * 0.16 - sin(_span(time, 3.0, 3.6) * PI) * 0.20
	var wide := 1.5 * (1.0 - squeeze)
	_star.basis = Basis(Vector3.BACK, sin(time * 0.9) * 0.10) * Basis(Vector3.UP, sin(time * 0.6) * 0.28) * Basis.from_scale(Vector3.ONE * wide)
	_star.position.y = STAR.y + sin(time * 1.1) * 0.12
	_halo.scale = Vector3.ONE * (1.0 + 0.07 * sin(time * 2.3) + 0.5 * sin(_span(time, 2.8, 3.8) * PI))


func _show_letter(time: float, delta: float) -> void:
	_letter.visible = time >= 3.0 and time < LETTER_IN
	if not _letter.visible:
		return
	var here := _along(_letter_way, time)
	var ahead := _along(_letter_way, time + 0.05) - here
	var size := 0.55 * smoothstep(0.0, 0.5, time - 3.0) * lerpf(1.0, 0.6, smoothstep(LETTER_IN - 0.35, LETTER_IN, time))
	var lean := clampf(-ahead.x * 1.6, -0.5, 0.5)
	var turn := Basis(Vector3.BACK, lean + sin(time * 3.1) * 0.14) * Basis(Vector3.UP, sin(time * 2.2) * 0.4)
	turn = turn * Basis(Vector3.UP, TAU * _ease(_span(time, 3.6, 4.8)))             # 한 바퀴 빙글 돌고 떠난다
	_letter.transform = Transform3D(turn.scaled(Vector3.ONE * maxf(size, 0.01)), here)
	_owed += delta * 34.0
	while _owed >= 1.0:
		_owed -= 1.0
		_sparks.puff(here + _scatter(0.5), _scatter(0.7) - ahead * 4.0, randf_range(0.03, 0.075), randf_range(0.7, 1.5), Color("#ffd982"), 1.2)


static func _scatter(wide: float) -> Vector3:
	return Vector3(randf_range(-wide, wide), randf_range(-wide, wide), randf_range(-wide, wide))


func _show_walker(time: float) -> void:
	var share := _span(time, WALK[0], WALK[1])
	_walker.visible = time < WALK[1] + 0.32
	_walker.walk_speed = 1.0 if share > 0.0 and share < 1.0 else 0.0
	if share <= 0.0:
		return
	var goal := _pad.slerp(_walk_from, 0.30)
	var way := _walk_from.slerp(goal, share)
	var ahead := _walk_from.slerp(goal, minf(share + 0.02, 1.02)) - _walk_from.slerp(goal, share - 0.02)
	_earth.stand(_walker, way, ahead + Vector3(0, 0, 0.012))
	var gone := _span(time, WALK[1] + 0.05, WALK[1] + 0.32)
	if gone > 0.0:             # 폴짝 뛰어 로켓에 탄다
		_walker.position += (_pad * (_earth.high(_pad) + 1.1) - _walker.position) * gone + _pad * sin(gone * PI) * 0.5
		_walker.scale = Vector3.ONE * (1.0 - gone * 0.7)


func _show_ship(time: float, delta: float) -> void:
	var here := _along(_ship_way, time)
	var ahead := _along(_ship_way, time + 0.12) - _along(_ship_way, time - 0.12)
	var nose := _pad
	if time > LIFT:
		nose = _pad.slerp(ahead.normalized(), smoothstep(LIFT + 0.4, LIFT + 1.8, time)) if ahead.length() > 0.001 else _pad
	var power := smoothstep(LIFT - 0.9, LIFT + 0.2, time) * lerpf(1.0, 0.62, smoothstep(LIFT + 1.5, LIFT + 2.6, time))
	power *= 1.0 + 0.10 * sin(time * 33.0)
	var rumble := smoothstep(LIFT - 1.2, LIFT, time) * (1.0 - smoothstep(LIFT, LIFT + 0.8, time)) * (0.0 if Settings.value("calm") else 0.045)
	var up := PlanetMap.basis_for(nose, Vector3(0.25, 0, 1))
	_ship.transform = Transform3D(up * Basis(Vector3.UP, smoothstep(LIFT + 1.0, LIFT + 14.0, time) * TAU), here + _scatter(rumble))
	Flame.burn(_flame, power)
	if delta > 0.0 and time > LIFT - 1.0 and time < LIFT + 1.1:
		for _one: int in range(3):
			var around := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
			var out := (PlanetMap.basis_for(_pad) * around).normalized()
			var foot: Vector3 = _pad * (_earth.high(_pad) + 0.15)
			_smoke.puff(foot + out * 0.5, out * randf_range(2.0, 4.4) + _pad * randf_range(0.1, 0.9), randf_range(0.26, 0.58), randf_range(0.7, 1.5), Color("#f3ede4"), 2.0)
	var shown := 0
	while shown < _dash_times.size() and _dash_times[shown] < time - 0.3:
		shown += 1
	_dashes.multimesh.visible_instance_count = shown


## 이웃에게 떨어지는 편지. 받은 다음에는 머리 위에서 살랑거린다.
func _show_mail(time: float) -> void:
	for index: int in range(_folk.size()):
		var one: Dictionary = _folk[index]
		var mail: Node3D = one["mail"]
		var since := time - float(MEET[index])
		mail.visible = since > 0.0
		if since <= 0.0:
			continue
		var share := minf(since / FALL, 1.0)
		var from := _along(_ship_way, MEET[index])
		var to: Vector3 = one["to"]
		var spot := from.lerp(to, share) + Vector3(0, sin(share * PI) * 0.9, 0)
		var float_ := maxf(since - FALL, 0.0)
		spot.y += sin(float_ * 2.6) * 0.10
		var turn := Basis(Vector3.UP, (1.0 - _ease(share)) * TAU) * Basis(Vector3.BACK, sin(time * 2.2 + index) * 0.12)
		mail.transform = Transform3D(turn.scaled(Vector3.ONE * lerpf(0.25, 0.46, share)), spot)


# ───────────────────────── 때맞춰 할 일 ─────────────────────────

func _write_cues() -> void:
	_cues = [
		[0.6, _say.bind(Say.t("별빛은 아주 오래된 편지예요. 오래전에 별을 떠나 이제야 닿았어요."))],
		[2.95, _sound.bind("star", 0.8)],
		[3.0, _sound.bind("letter", 0.8)],
		[6.7, _hush],
		[7.3, _say.bind(Say.t("그 편지를 받아 답장을 나르는 곳, 별빛 우체국이에요."))],
		[LETTER_IN, _letter_in],
		[10.0, _cheer],
		[12.0, _hush],
		[12.5, _say.bind(Say.t("집배원은 작은 로켓을 타고 별마다 사는 이웃을 찾아가요."))],
		[WALK[1] + 0.05, _sound.bind("hop", 0.8)],
		[WALK[1] + 0.3, _sound.bind("hatch", 0.8)],
		[LIFT - 1.0, _sound.bind("ignite", 0.8)],
		[LIFT, _lift_off],
		[17.5, _hush],
		[18.2, _say.bind(Say.t("말은 서로 달라도 괜찮아요. 먼저 손을 흔들면 돼요."))],
		[23.7, _hush],
		[24.3, _say.bind(Say.t("함께 놀다 보면, 온 우주에 친구가 생겨요."))],
		[30.2, _hush],
		[GATHER, func() -> void: _sound("unfurl", 0.8)],
		[MARK, _stamp],
	]
	for index: int in range(WORLDS.size()):
		_cues.append([float(MEET[index]), _sound.bind("whoosh", 0.45)])
		_cues.append([float(MEET[index]) + FALL, _greet.bind(index)])
	_cues.sort_custom(func(one: Array, other: Array) -> bool: return one[0] < other[0])


func _run_cues() -> void:
	while _next < _cues.size() and float(_cues[_next][0]) <= _time:
		(_cues[_next][1] as Callable).call()
		_next += 1


func _sound(name_: String, loud: float) -> void:
	if not _quiet:
		Sfx.play(name_, loud)


func _letter_in() -> void:
	_sound("pop", 0.9)
	_sound("good", 0.7)
	var tween := _postbox.create_tween()
	for step: Array in [[Vector3(1.16, 0.80, 1.16), 0.08], [Vector3(0.92, 1.12, 0.92), 0.12], [Vector3.ONE, 0.16]]:
		tween.tween_property(_postbox, "transform", _postbox_at * Transform3D(Basis.from_scale(step[0]), Vector3.ZERO), step[1])
	for index: int in range(9):
		_sparks.puff(_postbox.global_position + _postbox_at.basis.y * 1.3, _scatter(2.6), randf_range(0.04, 0.09), randf_range(0.5, 1.0), Color("#ffd982"), 2.0)
	_heroes[0].hop(0.5)
	_heroes[0].feel("surprise", 1.2)


func _cheer() -> void:
	for index: int in range(_heroes.size()):
		var figure: Node3D = _heroes[index]
		figure.create_tween().tween_callback(func() -> void:          # 인형에 매어 두면 건너뛸 때 함께 사라진다
			figure.cheer(1.8)
			figure.feel("happy", 4.0)
		).set_delay(index * 0.12)
	_walker.feel("happy", 4.0)
	_walker.wave(0.6)
	_sound("friend", 0.7)


func _lift_off() -> void:
	_sound("liftoff", 0.9)
	_shake = 0.16
	for figure: Node3D in _heroes:
		figure.wave(4.0)
		figure.feel("wow", 3.0)


func _greet(index: int) -> void:
	_sound("friend", 0.8)
	var people: Array = _folk[index]["people"]
	for number: int in range(people.size()):
		var figure: Node3D = people[number]
		figure.feel(["love", "happy", "wow", "love", "happy"][index] if number == 0 else "happy", 9.0)
		if number == 0:
			figure.hop(0.6)
		figure.dance(Dances.of_place(WORLDS[index]["id"]), 12.0)


func _stamp() -> void:
	_sound("stamp", 1.0)
	_sound("slam", 0.35)


# ───────────────────────── 종이 ─────────────────────────

func _build_paper() -> void:
	_cover = OpeningCover.new()
	_ui.add_child(_cover)
	_cover.setup()
	_skip = Ui.button(Say.t("바로 시작하기"), _finish)
	_ui.add_child(_skip)
	_place_skip()
	Ui.enter(_skip, 1.0, Vector2.ZERO)
	Ui.focus(_skip)
	_veil = ColorRect.new()
	_veil.color = Color(Ui.NIGHT, 0.0)
	Ui.full(_veil)
	_ui.add_child(_veil)


func _place_skip() -> void:
	_skip.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_skip.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_skip.offset_right = -48 - Touch.side
	_skip.offset_top = 40
	Ui.enlarge(_skip, Vector2(1, 0))


## 편지 한 줄을 아래쪽 종이에 적는다.
func _say(words: String) -> void:
	_hush()
	var paper := Ui.paper(34, 18)
	var lines := _two_lines(words, CAPTION, CAPTION_WIDE)
	var wide := 0.0
	for part: String in lines.split("\n"):
		wide = maxf(wide, _wide_of(part, CAPTION))
	var line := Ui.letter(lines, minf(wide, CAPTION_WIDE), CAPTION)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	paper.add_child(line)
	paper.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	paper.grow_horizontal = Control.GROW_DIRECTION_BOTH
	paper.grow_vertical = Control.GROW_DIRECTION_BEGIN
	paper.offset_bottom = -52
	Ui.enlarge(paper, Vector2(0.5, 1))
	_ui.add_child(paper)
	_ui.move_child(paper, _cover.get_index() + 1)
	Ui.enter(paper)
	_slip = paper


static func _wide_of(words: String, size: int) -> float:
	return ceilf(Ui.font("letter").get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x) + 4.0


## 한 줄에 다 못 적는 글은 문장이나 쉼표가 끝나는 곳에서 두 줄로 나눈다. 둘째 줄에 낱말 하나만 남지 않는다.
static func _two_lines(words: String, size: int, most: float) -> String:
	if _wide_of(words, size) <= most:
		return words
	var best := words
	var least := INF
	for index: int in range(words.length() - 1):
		var ends := words[index] in "。？！" or (words[index] in ".?!:" and words[index + 1] == " ")
		if not ends and not (words[index] in "，、" or (words[index] == "," and words[index + 1] == " ")):
			continue
		var first := words.substr(0, index + 1)
		var second := words.substr(index + 1).strip_edges()
		var wide := maxf(_wide_of(first, size), _wide_of(second, size))
		if wide > most:
			continue
		wide += 0.0 if ends else size * 5.0      # 되도록 문장이 끝나는 곳에서
		if wide < least:
			least = wide
			best = first + "\n" + second
	return best


func _hush() -> void:
	if _slip != null:
		Ui.leave(_slip)
		_slip = null


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_finish()


func _finish() -> void:
	if _over:
		return
	_over = true
	# 첫 화면을 짓는 동안 그림이 멈춰 있으므로(휴대 기기에서 처음에는 4초쯤) 눌린 것을 바로 알린다.
	# end_opening() 은 이 글이 한 장 그려진 다음에 짓기 시작한다
	if _skip.visible:
		_skip.text = Say.t("우체국 문을 여는 중이에요")
	_main.end_opening()


## 그림을 찍거나 검사할 때: 그때로 바로 간다.
func jump(time: float) -> void:
	_quiet = true
	_time = time
	_run_cues()
	_quiet = false
	_show(time, 0.0)


func at() -> float:
	return _time
