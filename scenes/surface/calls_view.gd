extends Control
## 외계어 카드: 왼쪽 아래의 카드 여덟 장과, 건넨 말이 뜨는 말풍선. 말풍선에는 그 별의 글자와 뜻이 함께 나온다.

signal chosen(number: int)

const Say := preload("res://src/core/say.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Calls := preload("res://src/content/calls.gd")
const Alien := preload("res://src/content/alien.gd")
const Utter := preload("res://scenes/ui/utter.gd")
const Script_ := preload("res://scenes/ui/alien_script.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Touch := preload("res://src/ui/touch.gd")
const ThumbButton := preload("res://scenes/ui/thumb_button.gd")
const WalkPad := preload("res://scenes/ui/walk_pad.gd")
const STAY := 3.6                      ## 말풍선이 떠 있는 시간(초)

var _tray: PanelContainer
var _open: Control                     ## 손가락으로 노는 기기에서 카드를 펴는 단추. 걷는 막대 위에 있다
var _bubbles: Dictionary = {}          ## 자리 → {paper, left}
var _utter: Node
var _place := ""


func setup(place: String) -> Control:
	_place = place
	Ui.full(self)
	_utter = Utter.new()
	add_child(_utter)
	_tray = Ui.paper(14, 12)
	_tray.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_tray.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_tray.offset_left = 36
	_tray.offset_bottom = -36
	add_child(_tray)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 4)
	_tray.add_child(grid)
	for number: int in range(Calls.LIST.size()):
		var one := Ui.button("", _choose.bind(number), Ui.SMALL)
		one.focus_mode = Control.FOCUS_NONE
		for state: String in ["normal", "hover", "pressed"]:
			one.add_theme_stylebox_override(state, Ui.box({"normal": Ui.CLEAR, "hover": Ui.PAPER_SHADE, "pressed": Ui.PAPER_EDGE}[state], 8, 5))
		var line := Ui.row(8)
		Ui.full(line)
		line.add_child(Ui.gap(0))
		if not Touch.on:
			line.add_child(Ui.key(str(number + 1), 15))
		line.add_child(Ui.text(Calls.words(number), Ui.SMALL))
		one.add_child(line)
		var fit := func() -> void: one.custom_minimum_size = line.get_combined_minimum_size() + Vector2(18, 6)
		line.minimum_size_changed.connect(fit)
		fit.call()
		grid.add_child(one)
	if Touch.on:
		_tray.visible = false
		_open = ThumbButton.new().setup("puck", "talk", Say.t("말 건네기"), Touch.mm(11.0))
		_open.pushed.connect(func() -> void: _tray.visible = not _tray.visible)
		add_child(_open)
		resized.connect(_seat)
		add_to_group(Touch.FITS)
		_seat()
	return self


func refit() -> void:
	_seat()


## 걷는 막대 바로 위에 단추를, 그 오른쪽에 펼친 카드를 놓는다
func _seat() -> void:
	Ui.enlarge(_tray, Vector2(0, 1))
	_open.resize(Touch.mm(11.0))
	var foot := Touch.mm(WalkPad.PAD + 11.0)
	_open.position = Vector2(Touch.side + Touch.mm(5.0), size.y - foot - Touch.mm(11.0))
	_tray.offset_left = _open.position.x + Touch.mm(14.0)
	_tray.offset_bottom = -foot + Touch.mm(3.0)


func _choose(number: int) -> void:
	if Touch.on:
		_tray.visible = false
	chosen.emit(number)


func show_tray(on: bool) -> void:
	if Touch.on:
		_open.visible = on and Touch.fingers()
		_tray.visible = _tray.visible and on
	else:
		_tray.visible = on


## 말풍선을 띄우고 그 별의 말로 소리 낸다. near: 소리를 내도 될 만큼 가까운지
func call_out(seat: int, number: int, speaker: String, ink: Color, near: bool) -> void:
	if _bubbles.has(seat):
		_bubbles[seat]["paper"].queue_free()
	var paper := Ui.paper(18, 10)
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var words := Ui.column(4)
	paper.add_child(words)
	var spoken: Dictionary = Calls.spoken(number, _place)
	if not spoken["words"].is_empty():
		var letters := Ui.row(12)
		letters.alignment = BoxContainer.ALIGNMENT_CENTER
		for word: Dictionary in spoken["words"]:
			letters.add_child(Script_.new().setup(word["raw"], Alien.tongue(_place), 24.0, ink))
		words.add_child(letters)
	var told := Ui.text(Calls.words(number), Ui.HEAD, Ui.INK, true)
	told.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.add_child(told)
	add_child(paper)
	paper.visible = false
	_bubbles[seat] = {"paper": paper, "left": STAY}
	if not near:
		return
	if spoken["words"].is_empty():
		Sfx.voice(0.9 + fposmod(float(hash(speaker)) * 0.00137, 0.5))
	else:
		_utter.play(spoken, Alien.tongue(_place)["voice"], speaker)


## heads: 자리 → 머리 위 자리(Vector3). 화면 밖이면 가장자리에 붙는다.
func update(delta: float, heads: Dictionary, camera: Camera3D) -> void:
	for seat: int in _bubbles.keys():
		var bubble: Dictionary = _bubbles[seat]
		bubble["left"] -= delta
		var paper: PanelContainer = bubble["paper"]
		if bubble["left"] <= 0.0 or not heads.has(seat):
			paper.queue_free()
			_bubbles.erase(seat)
			continue
		var own := paper.get_combined_minimum_size()
		paper.size = own
		var at: Vector3 = heads[seat]
		var spot := camera.unproject_position(at)
		if camera.is_position_behind(at):
			spot = Vector2(size.x - spot.x, size.y)
		spot -= Vector2(own.x * 0.5, own.y + 34.0)
		paper.position = spot.clamp(Vector2(24, 120), size - own - Vector2(24, 120)).round()
		paper.visible = true
		paper.modulate.a = clampf(bubble["left"] / 0.3, 0.0, 1.0)
