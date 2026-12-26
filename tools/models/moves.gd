extends SceneTree
## 표정과 춤을 줄지어 그려 PNG 로 남긴다.
##   godot --path . --resolution 1800x1000 --script res://tools/models/moves.gd -- <그림.png> faces <모형…>          한 줄에 한 모형, 칸마다 표정
##   godot … -- <그림.png> dances <춤>:<모형> …                                                                    한 줄에 한 춤, 칸마다 한 박(STEP 으로 바꾼다)

const Figure := preload("res://scenes/characters/figure.gd")

var _frame := 0
var _out := ""


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0]
	var faces := args[1] == "faces"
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
	environment.environment = env
	world.add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 146, 0)
	sun.light_energy = 0.95
	sun.light_color = Color("#fff3df")
	sun.shadow_enabled = true
	world.add_child(sun)
	var columns := Figure.FACES.size() + 1 if faces else 8
	if OS.has_environment("COLS"):
		columns = int(OS.get_environment("COLS"))
	var wide := 1.5 if faces else 2.1
	var high := 2.35 if faces else 2.75
	var step := float(OS.get_environment("STEP")) if OS.has_environment("STEP") else 0.5
	for row: int in range(names.size()):
		var spec := names[row].split(":")
		var shelf := MeshInstance3D.new()
		var plank := BoxMesh.new()
		plank.size = Vector3(columns * wide, 0.05, 1.6)
		shelf.mesh = plank
		shelf.position = Vector3(0, -row * high - 0.025, 0)
		world.add_child(shelf)
		for column: int in range(columns):
			var figure := Figure.new()
			figure.setup(spec[spec.size() - 1].trim_suffix("+"), {"helmet": spec[spec.size() - 1].ends_with("+"), "seed": float(column)})
			figure.position = Vector3((columns - 1) * 0.5 * wide - column * wide, -row * high, 0)
			world.add_child(figure)
			if faces and column > 0:
				figure.feel(Figure.FACES.keys()[column - 1], 60.0)
			elif not faces:
				figure.beat_shift = column * step
				figure.dance(spec[0])
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	var shape := Vector2(root.size)
	camera.size = maxf(names.size() * high, columns * wide * shape.y / shape.x)
	world.add_child(camera)
	var middle := Vector3(0, -(names.size() - 1) * high * 0.5 + high * 0.42, 0)
	camera.look_at_from_position(middle + Vector3(0, 3.0, -30.0), middle)
	camera.make_current()


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 40:
		root.get_texture().get_image().save_png(_out)
		return true
	return false
