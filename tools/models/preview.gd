extends SceneTree
## 모형을 게임 재질로 그려 PNG 로 남긴다.
##   godot --path . --resolution 1800x900 --script res://tools/models/preview.gd -- <그림.png> figures|props <이름…>
## 이름 뒤에 @도 를 붙이면 그만큼 돌린다. 예: kkomul@40

const Clay := preload("res://scenes/common/clay.gd")
const Figure := preload("res://scenes/characters/figure.gd")

var _frame := 0
var _out := ""


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0]
	var mode := args[1]
	var names := args.slice(2)
	var world := Node3D.new()
	root.add_child(world)
	var environment := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#bcd6e6")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#cfdfee")
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled = false
	environment.environment = env
	world.add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 146, 0)
	sun.light_energy = 0.95
	sun.light_color = Color("#fff3df")
	sun.shadow_enabled = true
	sun.shadow_blur = 2.0
	world.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-15, -130, 0)
	fill.light_energy = 0.25
	fill.light_color = Color("#bcd9ff")
	world.add_child(fill)
	var floor_ := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(400, 400)
	floor_.mesh = plane
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("#8fb0c4")
	floor_.material_override = paint
	world.add_child(floor_)
	var spacing := float(OS.get_environment("GAP")) if OS.has_environment("GAP") else (1.75 if mode == "figures" else 3.0)
	var row_size := int(OS.get_environment("ROW")) if OS.has_environment("ROW") else names.size()
	for index: int in range(names.size()):
		var spec := names[index].split("@")
		var node: Node3D
		if mode == "figures":
			var figure := Figure.new()
			figure.setup(spec[0].trim_suffix("+"), {"helmet": spec[0].ends_with("+"), "seed": float(index)})
			figure.lively = false
			node = figure
		else:
			node = Clay.prop(spec[0])
		var column := index % row_size
		var line := int(index / float(row_size))
		node.position = Vector3((row_size - 1) * 0.5 * spacing - column * spacing, 0, line * spacing * 1.15)
		node.rotation_degrees.y = float(spec[1]) if spec.size() > 1 else 0.0
		world.add_child(node)
	var camera := Camera3D.new()
	var rows := ceilf(names.size() / float(row_size))
	var width := row_size * spacing
	camera.fov = 24.0
	var distance := maxf(width / 2.0 / tan(deg_to_rad(12.0)) / (1800.0 / 900.0), 5.5) * 1.02
	camera.position = Vector3(0, spacing * 0.55 + distance * (0.16 + 0.12 * (rows - 1)), -distance)
	world.add_child(camera)
	camera.look_at_from_position(camera.position, Vector3(0, spacing * (0.55 if mode == "figures" else 0.32), (rows - 1) * spacing * 0.5))
	camera.make_current()


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 12:
		root.get_texture().get_image().save_png(_out)
		return true
	return false
