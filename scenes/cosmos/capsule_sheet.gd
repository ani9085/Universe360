extends "res://scenes/ui/sheet.gd"
## 시간 우체통. 블랙홀 곁에서는 시계가 천천히 간다는 것을, 나중의 나에게 보내는 편지로 겪어 본다.

const Schema := preload("res://src/contracts/schema.gd")
const Clay := preload("res://scenes/common/clay.gd")
const NEAR := 1.1               ## 우체통을 매다는 곳(지평선 반지름의 몇 배)

var _main: Node
var _where := ""
var _words: LineEdit
var _send: Button
var _count: Label


func setup_capsule(main: Node, place_id: String) -> void:
	_main = main
	_where = place_id
	setup(Say.t("시간 우체통"), 900, {"subtitle": Say.t("블랙홀 가까이에서는 시간이 천천히 흘러요.")})
	_fill()


func _fill() -> void:
	Ui.clear(body)
	var line := Ui.row(48)
	body.add_child(line)
	line.add_child(_picture())
	var right := Ui.column(16)
	right.custom_minimum_size.x = 520
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(right)
	var capsule: Variant = _main.session.state()["capsule"]
	if capsule == null:
		_fill_write(right)
	elif int(_main.session.state()["tick"]) >= int(capsule["due"]):
		_fill_open(right, capsule)
	else:
		var left: int = int(capsule["due"]) - int(_main.session.state()["tick"])
		right.add_child(Ui.para(Say.t("편지가 오고 있어요. 우체통의 시계가 천천히 가서 우리가 조금 더 기다려야 해요."), 520))
		right.add_child(Ui.text(Say.t("%d초쯤 뒤에 도착해요.") % left, Ui.BODY, Ui.INK, true))
		var shut := Ui.action(Say.t("다른 일 하기"), close)
		shut.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		right.add_child(shut)
		Ui.focus(shut)


func _fill_write(right: Control) -> void:
	var slow := 1.0 / sqrt(1.0 - 1.0 / NEAR)
	right.add_child(Ui.para(Say.fit(Say.t("우체통은 블랙홀 바로 곁에 매달아 둬요. 그곳에서 1분이 지나는 동안 여기서는 %.1f분이 지나요. 그래서 편지는 조금만 나이 든 채 나중의 나에게 도착해요.") % slow), 520))
	right.add_child(Ui.text(Say.t("나중의 나에게 하고 싶은 말"), Ui.BODY, Ui.INK, true))
	_words = LineEdit.new()
	_words.max_length = Schema.CAPSULE_LENGTH
	_words.placeholder_text = Say.t("예) 오늘 달에서 토끼와 떡을 찧었어.")
	_words.custom_minimum_size = Vector2(520, 58)
	_words.text_changed.connect(func(_now: String) -> void: _update())
	_words.text_submitted.connect(func(_now: String) -> void: _put())
	right.add_child(_words)
	_count = Ui.text("", Ui.SMALL, Ui.INK_SOFT)
	right.add_child(_count)
	_send = Ui.action(Say.t("우체통에 넣기"), _put)
	_send.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	right.add_child(_send)
	_update()
	_words.grab_focus.call_deferred()


func _update() -> void:
	var length := _words.text.strip_edges().length()
	_count.text = Say.t("%d / %d자") % [length, Schema.CAPSULE_LENGTH]
	_send.disabled = length == 0


func _put() -> void:
	if _words.text.strip_edges().is_empty():
		return
	var done: Dictionary = _main.session.dispatch({"type": "WRITE_CAPSULE", "place_id": _where, "text": _words.text})
	if done["ok"]:
		close()


func _fill_open(right: Control, capsule: Dictionary) -> void:
	right.add_child(Ui.text(Say.t("그때의 나에게서 편지가 왔어요."), Ui.BODY, Ui.INK, true))
	right.add_child(Ui.letter(str(capsule["text"]), 520, 34))
	right.add_child(Ui.para(Say.t("%s에서 보냈어요.") % _main.session.worlds.title(str(capsule["place_id"])), 520, Ui.SMALL, Ui.INK_SOFT))
	var fold := Ui.action(Say.t("편지 접기"), func() -> void:
		_main.session.dispatch({"type": "OPEN_CAPSULE"})
		close()
	)
	fold.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	right.add_child(fold)
	Ui.focus(fold)


## 우체통 모형을 작은 무대에 세워 보여 준다.
func _picture() -> Control:
	var frame := SubViewportContainer.new()
	frame.stretch = true
	frame.custom_minimum_size = Vector2(240, 330)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var view := SubViewport.new()
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.size = Vector2i(240, 330)
	frame.add_child(view)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Ui.NIGHT
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#a9c1de")
	environment.ambient_light_energy = 0.55
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world := WorldEnvironment.new()
	world.environment = environment
	view.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-36, 148, 0)
	sun.light_color = Color("#ffe6c0")
	view.add_child(sun)
	var box := Clay.prop("timebox")
	box.rotation_degrees = Vector3(0, 14, 0)
	view.add_child(box)
	var camera := Camera3D.new()
	camera.fov = 32.0
	camera.position = Vector3(0, 1.35, -5.4)
	camera.rotation_degrees = Vector3(-4, 180, 0)
	view.add_child(camera)
	camera.current = true
	return frame
