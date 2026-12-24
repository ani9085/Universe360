extends Control
## 시작 화면: 새 게임, 이어하기, 옵션, 종료.

signal new_game_requested
signal continue_requested
signal options_requested
signal quit_requested
signal backup_requested

const Ui := preload("res://src/ui/ui_kit.gd")

var _continue: Button
var _status: Label
var _backup: Button
var _stars: Array = []
var _time := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var random := RandomNumberGenerator.new()
	random.seed = 360
	for _index: int in range(260):
		_stars.append([random.randf(), random.randf(), random.randf_range(0.6, 2.2), random.randf() * TAU])

	var column := Ui.vbox(14)
	column.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	column.offset_left = 150
	column.offset_right = 780
	column.offset_top = -330
	column.offset_bottom = 330
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(column)

	var title := Ui.label("UNIVERSE 360", 92, Color.WHITE)
	column.add_child(title)
	column.add_child(Ui.label("실제 하늘을 날아, 달과 화성에 스스로 자라는 기지를 세우세요", 26, Ui.ACCENT))
	var gap := Control.new()
	gap.custom_minimum_size.y = 26
	column.add_child(gap)

	var new_game := Ui.primary_button("새 게임", func() -> void: new_game_requested.emit(), 28)
	new_game.custom_minimum_size = Vector2(380, 64)
	new_game.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_child(new_game)
	_continue = Ui.button("이어하기", func() -> void: continue_requested.emit(), 26)
	_continue.custom_minimum_size = Vector2(380, 58)
	_continue.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_child(_continue)
	var options := Ui.button("옵션", func() -> void: options_requested.emit(), 26)
	options.custom_minimum_size = Vector2(380, 58)
	options.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_child(options)
	var quit := Ui.button("종료", func() -> void: quit_requested.emit(), 26)
	quit.custom_minimum_size = Vector2(380, 58)
	quit.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_child(quit)

	_status = Ui.paragraph("", 20, Ui.WARM, 620)
	column.add_child(_status)
	_backup = Ui.button("백업에서 복구", func() -> void: backup_requested.emit(), 22)
	_backup.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_backup.visible = false
	column.add_child(_backup)

	var footer := Ui.paragraph(
			"천체의 크기·거리·궤도는 NASA/JPL, ESA Gaia·Hipparcos 공개 자료를 사용합니다. "
			+ "지형·자원·이동 시간·연료는 게임 설정입니다.  ·  Godot Engine  ·  v%s" % ProjectSettings.get_setting("application/config/version", ""),
			17, Ui.DIM)
	footer.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	footer.offset_left = 150
	footer.offset_right = -150
	footer.offset_top = -70
	footer.offset_bottom = -30
	add_child(footer)


func configure(has_save: bool) -> void:
	_continue.disabled = not has_save
	_continue.tooltip_text = "" if has_save else "저장한 게임이 없습니다."
	set_status("")


func set_status(text: String, offer_backup: bool = false) -> void:
	_status.text = text
	_backup.visible = offer_backup


func _process(delta: float) -> void:
	if visible:
		_time += delta
		queue_redraw()


func _draw() -> void:
	var area := get_size()
	draw_rect(Rect2(Vector2.ZERO, area), Color(0.012, 0.016, 0.035))
	for star: Array in _stars:
		var twinkle := 0.55 + 0.45 * sin(_time * 0.9 + star[3])
		draw_circle(Vector2(star[0] * area.x, star[1] * area.y), star[2], Color(0.85, 0.9, 1.0, 0.75 * twinkle))
	# 오른쪽에 행성과 궤도를 그린다(자체 제작 도형).
	var center := Vector2(area.x * 0.72, area.y * 0.52)
	var radius := area.y * 0.27
	for ring: int in range(3):
		var orbit := radius * (1.45 + ring * 0.42)
		draw_arc(center, orbit, 0.0, TAU, 160, Color(0.37, 0.83, 1.0, 0.2 - ring * 0.05), 1.5, true)
		var angle := _time * (0.22 - ring * 0.06) + ring * 2.1
		var moon := center + Vector2(cos(angle), sin(angle) * 0.36).rotated(-0.35) * orbit
		draw_circle(moon, 9.0 - ring * 2.0, [Color(0.86, 0.87, 0.9), Color(0.88, 0.5, 0.33), Color(1.0, 0.82, 0.5)][ring])
	for step: int in range(40, 0, -1):
		var t := step / 40.0
		draw_circle(center + Vector2(-radius, -radius) * 0.28 * (1.0 - t), radius * t,
				Color(0.05, 0.12, 0.3).lerp(Color(0.25, 0.6, 0.95), pow(1.0 - t, 1.6)))
	draw_arc(center, radius + 3.0, 0.0, TAU, 160, Color(0.45, 0.75, 1.0, 0.35), 5.0, true)
