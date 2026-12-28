extends Control
## 첫 편지의 봉투가 할머니께 돌아간 날. 마지막 편지를 전하면 한 번 보고, 봉투를 꺼내 보는 종이에서 다시 볼 수 있다.
## 봉투 앞면 → 뒤집어서 이웃들의 그림이 하나씩 → 서윤이 검은 도화지에 그린 그날의 그림. 그림 속 하늘의 별은 이웃들의 그림이다.
## 화면을 누르거나 Space 를 누르면 다음 장면으로 넘어간다. 기다리면 저절로 흐른다.

signal closed

const Say := preload("res://src/core/say.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const FirstEnvelope := preload("res://scenes/ui/first_envelope.gd")
const MemoryEnvelope := preload("res://scenes/ui/memory_envelope.gd")
const Picture := preload("res://scenes/ui/homecoming_picture.gd")

const STAGE := Vector2(1920, 1080)
const TIMES := 2.9
const EACH := 0.46                       ## 이웃의 그림 하나를 그리는 시간
## 그림이 하나씩 보태질 때의 가락(반음). 새로 지은 자장가의 앞머리다
const TUNE := [0, 7, 4, 9, 7, 12, 11, 7, 5, 9, 12, 14, 12, 9, 7, 4, 5, 9, 7, 11, 12, 16, 14, 12, 19]
const ROOT := 261.63
const MEMORY := {
	"steps": "할머니는 발자국을 손가락으로 따라가 봤어요. '동생이랑 눈밭을 걷던 날이구나.'",
	"rabbits": "할머니는 토끼 두 마리를 보고 웃었어요. '동생이랑 나란히 달을 보던 밤이구나.'",
	"hands": "할머니는 손잡은 두 사람을 오래 들여다봤어요. '동생 손이 참 따뜻했지.'",
}

var closable := true
var stops_walk := true
var _session: RefCounted
var _names: Callable                     ## 곳의 id → 화면에 적는 이름
var _stage := Control.new()
var _turner := Control.new()             ## 봉투를 뒤집는 축
var _front: Control
var _back: Control
var _picture: Control
var _words: Label
var _place: Label
var _acts: CenterContainer
var _beats: Array = []                   ## [뒤에 쉬는 시간, 할 일]
var _wait := 0.0
var _over := false
var _pen: Tween                          ## 그림을 그리는 손. 빨리 넘기면 앞 그림은 그 자리에서 마저 그린 것이 된다


func setup_homecoming(session: RefCounted, names: Callable) -> Control:
	_session = session
	_names = names
	Ui.full(self, false)
	var shade := ColorRect.new()
	shade.color = Color(Ui.NIGHT, 0.88)
	Ui.full(shade)
	add_child(shade)
	_stage.size = STAGE
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	var card := FirstEnvelope.WIDE * TIMES
	_turner.size = card
	_turner.pivot_offset = card * 0.5
	_turner.position = Vector2((STAGE.x - card.x) * 0.5, 92)
	_turner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_turner)
	_front = FirstEnvelope.new()
	_front.scale = Vector2.ONE * TIMES
	_turner.add_child(_front)
	var mark: String = session.state()["mark"]
	_back = MemoryEnvelope.new().setup(session, TIMES, -1, mark if not mark.is_empty() else "hands")
	_back.shown = 0.0
	_back.visible = false
	_turner.add_child(_back)
	_picture = Picture.new().setup(_back.pictures)
	_picture.position = Vector2((STAGE.x - Picture.WIDE.x) * 0.5, 64)
	_picture.modulate.a = 0.0
	_stage.add_child(_picture)
	_place = _line(778, Ui.HEAD, "bold")
	_words = _line(776, 42, "letter")
	_acts = CenterContainer.new()
	_acts.position = Vector2(0, 948)
	_acts.size = Vector2(STAGE.x, 80)
	_stage.add_child(_acts)
	var shut := Ui.icon_button("close", Say.t("닫기 (Esc)"), close)
	shut.modulate = Color(1, 1, 1, 0.9)
	var tray := Ui.paper(8, 6)
	tray.add_child(shut)
	tray.position = Vector2(STAGE.x - 108, 40)
	_stage.add_child(tray)
	_plan()
	return self


func _line(top: float, size_: int, kind: String) -> Label:
	var label := Ui.text("", size_, Ui.PAPER)
	label.add_theme_font_override("font", Ui.font(kind))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.position = Vector2(240, top)
	label.size = Vector2(STAGE.x - 480, 160)
	_stage.add_child(label)
	return label


func _plan() -> void:
	_beats = [
		[3.0, func() -> void:
			_tell(Say.t("기억나요? 서윤이 맡긴 첫 편지의 봉투예요."))
			Sfx.play("letter")],
		[1.0, func() -> void: _flip()],
		[2.4, func() -> void: _tell(Say.t("별을 다니는 동안 이웃들이 뒷면에 그림을 하나씩 남겼어요."))],
	]
	for number: int in range(_back.pictures.size()):
		_beats.append([1.9 if number == 0 else EACH + 0.10, _draw_one.bind(number, 1.5 if number == 0 else EACH)])
	_beats.append_array([
		[1.6, func() -> void: _place.text = ""],
		[4.2, func() -> void:
			_open_picture()
			_tell(Say.t("그리고 오늘, 봉투가 할머니께 돌아갔어요."))],
		[6.0, func() -> void:
			var mark: String = _session.state()["mark"]
			_tell(Say.t(MEMORY.get(mark, MEMORY["hands"])))
			_picture.show_mark()],
		[0.8, func() -> void: _tell("")],
		[1.0, func() -> void: _picture.light(1)],
		[1.0, func() -> void: _picture.light(2)],
		[1.4, func() -> void: _picture.light(3)],
	])
	for number: int in range(1, _back.pictures.size()):
		_beats.append([0.15, func() -> void:
			_picture.raise(number)
			_ring(number)])
	_beats.append([2.0, func() -> void:
		_words.add_theme_font_size_override("font_size", 50)
		_tell(Say.t("할머니가 잊어버린 소원을\n이렇게 많은 별이 기억하고 있었어요."))
		_picture.wave()
		Sfx.play("friend")])
	_beats.append([0.0, _finish])


func _process(delta: float) -> void:
	var room := size
	var fit := minf(room.x / STAGE.x, room.y / STAGE.y)
	_stage.scale = Vector2.ONE * fit
	_stage.position = (room - STAGE * fit) * 0.5
	if _over:
		return
	_wait -= delta
	if _wait <= 0.0 and not _beats.is_empty():
		var beat: Array = _beats.pop_front()
		_wait = beat[0]
		(beat[1] as Callable).call()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		hurry()
		accept_event()


func _unhandled_key_input(event: InputEvent) -> void:
	if not _over and event.is_action_pressed("ui_accept"):
		hurry()
		get_viewport().set_input_as_handled()


## 기다리지 않고 다음 장면으로
func hurry() -> void:
	_wait = minf(_wait, 0.0)


func close() -> void:
	closed.emit()


func done() -> bool:
	return _over


func _tell(words: String) -> void:
	_place.text = ""
	_words.text = Say.tight(words)
	_words.modulate.a = 0.0
	create_tween().tween_property(_words, "modulate:a", 1.0, 0.5)


func _flip() -> void:
	Sfx.play("letter")
	if Ui.Settings.value("calm"):
		_front.visible = false
		_back.visible = true
		return
	var tween := create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_property(_turner, "scale:x", 0.02, 0.30).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		_front.visible = false
		_back.visible = true
	)
	tween.tween_property(_turner, "scale:x", 1.0, 0.34).set_ease(Tween.EASE_OUT)


func _draw_one(number: int, seconds: float) -> void:
	var one: Dictionary = _back.pictures[number]
	_words.text = ""
	_place.text = "%s · %s" % [_names.call(one["place"]), one["name"]]
	if _pen != null:
		_pen.kill()
	_back.shown = number
	_pen = create_tween()
	_pen.tween_property(_back, "shown", number + 1.0, seconds)
	_ring(number)


func _ring(number: int) -> void:
	Sfx.note(ROOT * pow(2.0, TUNE[number % TUNE.size()] / 12.0), 0.9, 0.34)


func _open_picture() -> void:
	var tween := create_tween().set_parallel()
	tween.tween_property(_turner, "modulate:a", 0.0, 0.7)
	tween.tween_property(_picture, "modulate:a", 1.0, 1.4).set_delay(0.4)


## 손에 드는 작은 화면에서는 글과 단추를 키운다
static func _grown(size_: int) -> int:
	return roundi(size_ * clampf(Ui.Touch.grow, 1.0, 1.5)) if Ui.Touch.on else size_


func _finish() -> void:
	_over = true
	var go := Ui.action(Say.t("마음껏 여행하기"), close, _grown(Ui.BODY))
	_acts.add_child(go)
	Ui.enter(go)
	Ui.focus(go)
