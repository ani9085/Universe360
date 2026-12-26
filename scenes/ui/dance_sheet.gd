extends "res://scenes/ui/sheet.gd"
## 춤판의 종이. 아래에 낮게 펼쳐 두고 추는 모습을 본다. 왼쪽은 춤의 이름과 까닭, 오른쪽은 주인공의 얼굴이 든 표정 우표 여섯 장이다.
## 이웃에게 배우는 동안에는 까닭 대신 발자국 그림이 한 박에 하나씩 찍힌다.

signal wants_next(step: int)
signal wants_face(number: int)
signal wants_beat

const Dances := preload("res://src/content/dances.gd")
const FaceButton := preload("res://scenes/ui/face_button.gd")
const Tambourine := preload("res://scenes/ui/tambourine.gd")
const WORDS := 520.0
const TALL := 104.0
const STEPS := 8

var stops_walk := false

var _main: Node
var _over: Label
var _name: Label
var _why: Label
var _count: Label
var _feet: Control
var _arrows: Array[Button] = []
var _faces: Array[Button] = []
var _done := 0
var _gold: Dictionary = {}     ## 탬버린을 딱 맞춰 친 걸음
var _drum: Button
var _landed := 0.0


## look: [집배원, 모습]
func setup_dance(main: Node, look: Array) -> void:
	_main = main
	setup("", 1500, {"side": "bottom", "shade": false, "head": false})
	var line := Ui.row(32)
	body.add_child(line)
	_drum = Tambourine.new().setup(Say.t("박자 치기"), "" if Touch.on else "Space", func() -> void: wants_beat.emit())
	line.add_child(_drum)
	var left := Ui.column(6)
	left.custom_minimum_size.x = WORDS
	line.add_child(left)
	var top := Ui.row(14)
	left.add_child(top)
	_over = Ui.text("", Ui.SMALL, Ui.AIRBLUE, true)
	_over.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_over)
	_count = Ui.text("", Ui.SMALL, Ui.INK_SOFT)
	top.add_child(_count)
	var middle := Ui.row(14)
	left.add_child(middle)
	_name = Ui.title("", 34)
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.add_child(_name)
	for step: int in [-1, 1]:
		var arrow := Ui.icon_button("back" if step < 0 else "forward", Say.t("앞의 춤") if step < 0 else Say.t("다음 춤 (G)"), func() -> void: wants_next.emit(step))
		arrow.focus_mode = Control.FOCUS_NONE
		_arrows.append(arrow)
		middle.add_child(arrow)
	var under := Control.new()
	under.custom_minimum_size = Vector2(WORDS, 76)
	left.add_child(under)
	_why = Ui.para("", WORDS, Ui.SMALL + 1, Ui.INK_SOFT)
	under.add_child(_why)
	_feet = Control.new()
	_feet.size = Vector2(WORDS, 72)
	_feet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feet.draw.connect(_draw_feet)
	_feet.visible = false
	under.add_child(_feet)
	var right := Ui.column(8)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL | Control.SIZE_SHRINK_END
	line.add_child(right)
	var ends := Ui.row(14)
	right.add_child(ends)
	var hint := Ui.text(Say.t("표정 짓기"), Ui.SMALL, Ui.AIRBLUE, true)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ends.add_child(hint)
	var quit := Ui.link(Say.t("그만 추기 (Esc)"), close, Ui.SMALL)
	quit.focus_mode = Control.FOCUS_NONE
	ends.add_child(quit)
	var row := Ui.row(10)
	right.add_child(row)
	for number: int in range(Dances.FACES.size()):
		var made: Button = FaceButton.new().setup(look[0], Dances.FACES[number], Say.t(Dances.FACE_NAMES[number]), "" if Touch.on else str(number + 1), func() -> void: wants_face.emit(number))
		_faces.append(made)
		row.add_child(made)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var number: int = event.physical_keycode - KEY_1
		if number >= 0 and number < _faces.size():
			wants_face.emit(number)
			get_viewport().set_input_as_handled()


## how: "" 아는 춤, hint 아는 춤인데 이곳의 춤은 아직, watch 이웃이 보여 주는 중, learnt 방금 배움
func show_dance(id: String, how: String, hits: int = 0) -> void:
	var state: Dictionary = _main.session.state()
	var got: int = Dances.learnt(state).size()
	var watching := how == "watch"
	_over.text = {"": Say.t("지금 추는 춤"), "hint": Say.t("지금 추는 춤"), "watch": Say.t("이웃이 이곳의 춤을 보여 줘요"), "learnt": Say.t("새로 배운 춤")}[how]
	if how == "learnt" and hits > 0:
		_over.text = Say.t("새로 배운 춤 · 여덟 박 가운데 %d박을 딱 맞췄어요") % hits
	_name.text = Say.t("박자에 맞춰 따라 춰요") if watching else Dances.title(id)
	_why.text = Say.t("이곳의 춤은 아직 몰라요. 이웃 곁에서 추면 보여 줄 거예요.") if how == "hint" else Dances.why(id)
	_why.text = Ui.keep(_why.text)
	_why.visible = not watching
	_feet.visible = watching
	_count.text = Say.t("배운 춤 %d / %d") % [got, Dances.to_learn()]
	for arrow: Button in _arrows:
		arrow.modulate.a = 0.0 if watching or got == 0 else 1.0
		arrow.disabled = watching or got == 0
	if watching:
		_done = 0
		_gold.clear()
	if how == "learnt" and not Ui.Settings.value("calm"):
		_name.pivot_offset = Vector2(0, _name.size.y * 0.5)
		var tween := _name.create_tween()
		tween.tween_property(_name, "scale", Vector2.ONE, 0.3).from(Vector2.ONE * 1.14).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


## 여덟 박 가운데 몇 박을 함께 췄는지
func show_steps(count: int) -> void:
	if count != _done:
		_done = count
		_landed = 1.0
		_feet.queue_redraw()


## step: 배우는 동안 몇 번째 걸음에 맞춰 쳤는지. 배우는 중이 아니면 -1
func show_hit(good: bool, step: int) -> void:
	_drum.hit(good)
	if good and step >= 0 and step < STEPS:
		_gold[step] = true
		_feet.queue_redraw()


func mark_face(number: int) -> void:
	for index: int in range(_faces.size()):
		_faces[index].chosen = index == number


func _process(delta: float) -> void:
	if _landed > 0.0:
		_landed = maxf(_landed - delta * 5.0, 0.0)
		_feet.queue_redraw()


## 춤 배우는 책에 나오는 발자국 그림. 점선은 갈 길, 진한 발자국은 디딘 자리다.
func _draw_feet() -> void:
	var path := func(t: float) -> Vector2: return Vector2(30.0 + (WORDS - 70.0) * t, 38.0 - sin(t * TAU) * 13.0)
	for dash: int in range(44):
		_feet.draw_line(path.call(dash / 44.0), path.call((dash + 0.45) / 44.0), Color(Ui.INK_SOFT, 0.45), 1.6, true)
	for step: int in range(STEPS):
		var t := (step + 0.5) / STEPS
		var at: Vector2 = path.call(t)
		var way: Vector2 = (path.call(t + 0.02) - path.call(t - 0.02)).normalized()
		var side := way.orthogonal() * (11.0 if step % 2 == 0 else -11.0)
		var fresh := _landed if step == _done - 1 and not Ui.Settings.value("calm") else 0.0
		var ink := (Ui.STAR_DEEP if _gold.has(step) else Ui.AIRBLUE) if step < _done else Color(Ui.INK_SOFT, 0.34)
		# 장화 발자국: 앞바닥, 허리, 굽
		_feet.draw_set_transform(at + side + way * 5.0, way.angle(), Vector2(1.25, 0.8) * (1.0 + 0.45 * fresh))
		_feet.draw_circle(Vector2.ZERO, 9.0, ink, step < _done, -1.0 if step < _done else 1.6, true)
		_feet.draw_set_transform(at + side - way * 9.5, way.angle(), Vector2(1.0, 0.95) * (1.0 + 0.45 * fresh))
		_feet.draw_circle(Vector2.ZERO, 5.4, ink, step < _done, -1.0 if step < _done else 1.6, true)
	_feet.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
