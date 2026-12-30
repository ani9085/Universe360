extends SceneTree
## 화면에 붙이는 물건 그림을 점토 모형 그대로 찍는다 → assets/things/<이름>.png (스티커처럼 흰 테를 두른다)
##   godot --path . --resolution 640x360 --script res://tools/models/things.gd [-- 이름 이름 …]     이름을 적으면 그것만 찍는다

const Clay := preload("res://scenes/common/clay.gd")
const HomeThings := preload("res://src/content/home_things.gd")
const OUT := "res://assets/things"
const SIDE := 512                 ## 크게 찍어 줄인다
const LAST := 176
const GONGGI := ["miranda", "ariel", "umbriel", "titania", "oberon"]
## 이름: [모형, 돌린 각(위아래, 좌우), 담는 너비(0 이면 모형에 맞춘다), 흰 테, 눕히는 각, 테가 없는 것의 높이(픽셀)]
const LIST := {
	"map": ["t_map", Vector2(16, -20), 2.7, true], "constellation": ["t_starbook", Vector2(10, -24), 2.6, true], "planet": ["t_planet", Vector2(8, 0), 2.8, true],
	"album": ["t_album", Vector2(10, -24), 2.6, true], "book": ["t_note", Vector2(10, -20), 2.7, true], "base": ["t_home", Vector2(14, -26), 3.0, true],
	"menu": ["t_bag", Vector2(10, -20), 2.55, true], "letter": ["skyletter", Vector2(8, -14), 2.5, true], "bond": ["t_heart", Vector2(4, -10), 2.35, true],
	"star": ["starface", Vector2(4, -10), 2.45, true], "fuel": ["t_fuel", Vector2(8, -8), 2.35, true], "clock": ["t_clock", Vector2(8, -16), 2.4, true],
	"lock": ["t_lock", Vector2(8, -16), 2.2, true], "nose": ["t_nose", Vector2(6, 0), 4.4, false], "tail": ["t_tail", Vector2(6, 0), 3.2, false],
	"gift": ["giftbox", Vector2(10, -20), 0.0, true], "rocket": ["ship", Vector2(8, 0), 0.0, true, 90.0],
	"box": ["t_crate", Vector2(16, -28), 2.8, true], "wheel": ["planetwheel", Vector2(4, 0), 0.0, true],
	"dance": ["t_dance", Vector2(8, -14), 2.6, true],
	"jegi": ["jegi", Vector2(14, -20), 0.0, true], "tops": ["+tops", Vector2(18, -20), 0.0, true], "gonggi": ["+gonggi", Vector2(34, -10), 0.0, true],
	"ddakji": ["+ddakji", Vector2(40, -14), 0.0, true], "bisa": ["+bisa", Vector2(14, -28), 0.0, true], "tuho": ["+tuho", Vector2(8, -10), 0.0, true],
	"bell": ["t_bell", Vector2(56, 0), 2.9, true], "knob": ["t_knob", Vector2(74, 0), 2.6, false], "inkpad": ["t_inkpad", Vector2(86, 0), 3.0, false, 0.0, 400],
	"puck": ["t_puck", Vector2(70, 0), 2.7, true],
	"neol": ["+neol", Vector2(12, -24), 0.0, true], "geune": ["+geune", Vector2(6, -24), 0.0, true], "bundle": ["yardmat", Vector2(24, -18), 0.0, true],
}

## 아직 비어 있는 모습도 쓰는 것
const HOLLOW := ["bond", "star"]


## 마당 놀이는 도구를 노는 모양대로 늘어놓고 찍는다.
func _set_out(name_: String) -> Node3D:
	var all := Node3D.new()
	var put := func(model: String, part: String, at: Vector3, turn: Vector3 = Vector3.ZERO, size: float = 1.0) -> Node3D:
		var node := Clay.part(model, part)
		node.position = at
		node.rotation = turn
		node.scale = Vector3.ONE * size
		all.add_child(node)
		return node
	match name_:
		"tops":
			put.call("tops", "mine", Vector3(0, 0, 0), Vector3(0, 0, 0.12))
		"gonggi":
			for index: int in range(5):
				var angle := TAU * index / 5.0
				put.call("gonggi", GONGGI[index], Vector3(cos(angle) * 0.62, 0, sin(angle) * 0.62) if index > 0 else Vector3(0.62, 0, 0), Vector3(0, index * 1.3, 0))
		"ddakji":
			put.call("ddakji", "blue", Vector3(0.28, 0, 0.30), Vector3(0, 0.5, 0))
			put.call("ddakji", "red", Vector3(-0.28, 0.24, -0.26), Vector3(0.10, -0.2, 0.14))
		"bisa":
			put.call("bisa", "stand", Vector3(0.10, 0, 0.12))
			put.call("bisa", "mine", Vector3(-0.42, 0, -0.42), Vector3(0, 0.4, 0))
		"tuho":
			put.call("tuho", "jar", Vector3.ZERO)
			for row: Array in [["red", -0.10, 0.16], ["blue", 0.10, -0.10], ["red", 0.02, 0.02]]:
				put.call("tuho", row[0], Vector3(row[1], 1.78, 0.04), Vector3(-PI * 0.5, row[2], 0))
		"neol":
			put.call("neol", "bale", Vector3.ZERO)
			var board: Node3D = put.call("neol", "board", Vector3(0, 0.61, 0), Vector3(0, 0, 0.21))
			board.scale = Vector3(0.62, 1.4, 1.5)
		"geune":
			put.call("geune", "frame", Vector3.ZERO)
			put.call("geune", "seat", Vector3(0, 1.0, 0), Vector3.ZERO, 1.5)
			for side: float in [-1.0, 1.0]:
				var rope := MeshInstance3D.new()
				var tube := CylinderMesh.new()
				tube.top_radius = 0.06
				tube.bottom_radius = 0.06
				tube.height = 4.5
				rope.mesh = tube
				var paint := StandardMaterial3D.new()
				paint.albedo_color = Color("#c9a26a")
				rope.material_override = paint
				rope.position = Vector3(side * 0.54, 3.25, 0)
				all.add_child(rope)
	return all


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var view := SubViewport.new()
	view.size = Vector2i(SIDE, SIDE)
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_8X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var environment := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#dfe9f3")
	env.ambient_light_energy = 0.62
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.environment = env
	view.add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 150, 0)
	sun.light_energy = 0.95
	sun.light_color = Color("#fff3df")
	sun.shadow_enabled = true
	view.add_child(sun)
	var camera := Camera3D.new()
	camera.fov = 14.0
	view.add_child(camera)
	var only := OS.get_cmdline_user_args()
	var all := LIST.duplicate()
	for kind: String in HomeThings.THINGS:          # 내 행성에 놓는 물건 스물네 가지
		all["home_" + kind] = [HomeThings.THINGS[kind]["model"], Vector2(12, -24), 0.0, true]
	for name_: String in all:
		if not only.is_empty() and name_ not in only and not ("home" in only and name_.begins_with("home_")):
			continue
		var spec: Array = all[name_]
		var node: Node3D = _set_out(str(spec[0]).trim_prefix("+")) if str(spec[0]).begins_with("+") else Clay.prop(spec[0])
		view.add_child(node)
		var wide: float = spec[2]
		var way: Vector2 = spec[1]
		var turn := Basis(Vector3.RIGHT, deg_to_rad(-way.x)) * Basis(Vector3.BACK, deg_to_rad(float(spec[4]) if spec.size() > 4 else 0.0)) * Basis(Vector3.UP, deg_to_rad(way.y))
		if wide <= 0.0:
			var area := AABB()
			for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
				var own := node.global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb()
				area = own if area.size == Vector3.ZERO else area.merge(own)
			wide = area.size.length() * 1.12
			node.position = -(turn * (area.get_center() * node.scale))
		node.basis = turn * node.basis
		camera.look_at_from_position(Vector3(0, 0, -wide * 0.5 / tan(deg_to_rad(7.0))), Vector3.ZERO)
		for _n: int in range(4):
			await process_frame
		var image := view.get_texture().get_image()
		image.convert(Image.FORMAT_RGBA8)
		if spec[3]:
			image = _sticker(image)
		else:
			image = _crop(image, int(spec[5]) if spec.size() > 5 else 200)
			image.flip_x()              # 카메라가 앞(-Z)에서 보아서 오른쪽(+X)이 왼쪽에 찍힌다
		image.save_png("%s/%s.png" % [ProjectSettings.globalize_path(OUT), name_])
		if name_ in HOLLOW:
			_hollow(image).save_png("%s/%s_empty.png" % [ProjectSettings.globalize_path(OUT), name_])
		print(name_, " ", image.get_size())
		node.free()
	quit()


## 줄인 다음 둘레에 고른 흰 테를 두른다.
func _sticker(big: Image) -> Image:
	# 물건을 칸 가운데에 꽉 차게 놓는다(흰 테가 설 자리만 남기고)
	var used := big.get_used_rect()
	var wide := maxi(used.size.x, used.size.y)
	var square := Image.create_empty(wide, wide, false, Image.FORMAT_RGBA8)
	square.blit_rect(big, used, (Vector2i(wide, wide) - used.size) / 2)
	square.premultiply_alpha()
	square.resize(LAST - 18, LAST - 18, Image.INTERPOLATE_LANCZOS)
	big = Image.create_empty(LAST, LAST, false, Image.FORMAT_RGBA8)
	big.blit_rect(square, Rect2i(Vector2i.ZERO, square.get_size()), Vector2i(9, 9))
	var reach := 6.5
	var steps := int(ceil(reach + 1.0))
	var out := Image.create_empty(LAST, LAST, false, Image.FORMAT_RGBA8)
	var solid := PackedFloat32Array()
	solid.resize(LAST * LAST)
	for y: int in range(LAST):
		for x: int in range(LAST):
			solid[y * LAST + x] = big.get_pixel(x, y).a
	for y: int in range(LAST):
		for x: int in range(LAST):
			var own := solid[y * LAST + x]
			var edge := 0.0
			if own < 0.999:
				for dy: int in range(-steps, steps + 1):
					for dx: int in range(-steps, steps + 1):
						var u := x + dx
						var w := y + dy
						if u < 0 or w < 0 or u >= LAST or w >= LAST:
							continue
						var there := solid[w * LAST + u]
						if there > 0.05:
							edge = maxf(edge, there * clampf(reach + 0.5 - sqrt(dx * dx + dy * dy), 0.0, 1.0))
			var ink := big.get_pixel(x, y)
			var paper := Color("#f7fbfd")
			var cover := maxf(edge, own)
			# 미리 곱해 둔 색이라 그냥 얹는다
			var mixed := Color(ink.r + paper.r * (cover - own), ink.g + paper.g * (cover - own), ink.b + paper.b * (cover - own), cover)
			if cover > 0.0:
				mixed = Color(mixed.r / cover, mixed.g / cover, mixed.b / cover, cover)
			out.set_pixel(x, y, mixed)
	return out


## 아직 채우지 않은 자리: 같은 모양의 빈 종이 틀
func _hollow(full: Image) -> Image:
	var out := Image.create_empty(LAST, LAST, false, Image.FORMAT_RGBA8)
	for y: int in range(LAST):
		for x: int in range(LAST):
			var ink := full.get_pixel(x, y)
			var paper := minf(minf(ink.r, ink.g), ink.b)            # 흰 테는 1, 물건은 그보다 작다
			var inside := smoothstep(0.93, 0.80, paper)
			var tone := Color("#f7fbfd").lerp(Color("#b9cfdf"), inside * (0.72 + 0.28 * ink.get_luminance()))
			out.set_pixel(x, y, Color(tone, ink.a))
	return out


func _crop(big: Image, high: int) -> Image:
	var used := big.get_used_rect()
	var part := big.get_region(used)
	part.premultiply_alpha()
	part.resize(int(high * float(used.size.x) / used.size.y), high, Image.INTERPOLATE_LANCZOS)
	for y: int in range(part.get_height()):
		for x: int in range(part.get_width()):
			var ink := part.get_pixel(x, y)
			if ink.a > 0.0:
				part.set_pixel(x, y, Color(ink.r / ink.a, ink.g / ink.a, ink.b / ink.a, ink.a))
	return part
