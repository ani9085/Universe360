extends Control
## 메뉴(Esc)와 옵션 창. mode 가 "pause" 면 게임 메뉴, "options" 면 옵션만 보여 준다.

signal resume_requested
signal save_requested
signal load_requested
signal main_menu_requested
signal quit_requested
signal options_changed
signal closed

const Ui := preload("res://src/ui/ui_kit.gd")
const Settings := preload("res://src/ui/settings.gd")

const CONTROLS_TEXT := """[우주 지도]
마우스 왼쪽 드래그: 시점 회전   ·   휠: 확대/축소
천체나 이름 클릭: 선택   ·   F: 선택한 천체로 시점 이동
M: 태양계 ↔ 인근 항성 지도   ·   H: 도움말 접기/펴기
V: 수동 조종 켜기/끄기
W/S: 전진/후진   ·   A/D: 좌/우 회전   ·   Q/E: 하강/상승   ·   Space: 정지

[행성 표면]
W/A/S/D: 시점 이동   ·   휠: 확대/축소   ·   오른쪽 드래그 또는 Q/E: 회전
시설 버튼을 누르고 격자 칸을 클릭: 건설   ·   오른쪽 클릭: 건설 취소
Space: 착륙장으로 시점 이동

[공통]
1 / 2 / 3: 배속 1× / 10× / 60×   ·   P: 일시정지   ·   C: 문명 현황   ·   Esc: 메뉴"""

var _panel: PanelContainer
var _body: VBoxContainer
var _mode := "pause"
var _status: Label
var _return_to_pause := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var shade := ColorRect.new()
	shade.color = Color(0.0, 0.01, 0.03, 0.68)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_panel = Ui.panel(Ui.box(Ui.PANEL_SOLID, 12, 30, Ui.ACCENT))
	center.add_child(_panel)
	_body = Ui.vbox(12)
	_panel.add_child(_body)


func open(mode: String) -> void:
	_mode = mode
	visible = true
	_rebuild()


func close() -> void:
	if visible:
		visible = false
		closed.emit()


func mode() -> String:
	return _mode


func set_status(text: String, good: bool = true) -> void:
	if _status != null:
		_status.text = text
		_status.add_theme_color_override("font_color", Ui.GOOD if good else Ui.BAD)


func _rebuild() -> void:
	Ui.clear(_body)
	_status = null
	if _mode == "options":
		_build_options()
	else:
		_build_pause()


func _build_pause() -> void:
	_body.add_child(Ui.label("메뉴", 34, Color.WHITE))
	_body.add_child(Ui.label("게임이 일시정지되었습니다.", 18, Ui.DIM))
	var resume := Ui.primary_button("계속하기", func() -> void: resume_requested.emit(), 24)
	resume.custom_minimum_size = Vector2(380, 56)
	_body.add_child(resume)
	for entry: Array in [
		["저장하기", func() -> void: save_requested.emit()],
		["불러오기", func() -> void: load_requested.emit()],
		["옵션 · 조작법", func() -> void: open_options(true)],
		["시작 화면으로", func() -> void: main_menu_requested.emit()],
		["게임 종료", func() -> void: quit_requested.emit()],
	]:
		var item := Ui.button(entry[0], entry[1], 22)
		item.custom_minimum_size = Vector2(380, 50)
		_body.add_child(item)
	_status = Ui.paragraph("", 18, Ui.GOOD, 380)
	_body.add_child(_status)


func _build_options() -> void:
	_body.add_child(Ui.label("옵션 · 조작법", 34, Color.WHITE))
	for entry: Array in [
		["fullscreen", "전체 화면"],
		["vsync", "수직 동기화 (화면 주사율에 맞춤)"],
		["show_help", "조작 도움말 표시"],
		["sound", "효과음"],
	]:
		var key: String = entry[0]
		var toggle := CheckButton.new()
		toggle.text = entry[1]
		toggle.button_pressed = Settings.value(key)
		toggle.focus_mode = Control.FOCUS_NONE
		toggle.add_theme_font_size_override("font_size", 22)
		toggle.toggled.connect(func(pressed: bool) -> void:
			Settings.set_value(key, pressed)
			options_changed.emit()
		)
		_body.add_child(toggle)
	_body.add_child(Ui.separator())
	_body.add_child(Ui.paragraph(CONTROLS_TEXT, 18, Ui.TEXT, 760))
	var back := Ui.button("닫기", func() -> void: _on_options_back(), 22)
	back.custom_minimum_size = Vector2(200, 50)
	back.size_flags_horizontal = Control.SIZE_SHRINK_END
	_body.add_child(back)


func _on_options_back() -> void:
	if _return_to_pause:
		open("pause")
	else:
		close()


func open_options(from_pause: bool) -> void:
	_return_to_pause = from_pause
	open("options")
