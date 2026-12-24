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
	column.add_child(Ui.label("실제 태양계를 날아, 꼬마 행성에 스스로 자라는 기지를 세워요", 26, Ui.ACCENT))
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
			+ "꼬마 행성의 모양·자원·원주민과 이동 시간·연료는 상상으로 만든 게임 설정입니다.  ·  Godot Engine  ·  v%s" % ProjectSettings.get_setting("application/config/version", ""),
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
	draw_rect(Rect2(Vector2.ZERO, area), Color(0.03, 0.03, 0.09))
	draw_rect(Rect2(0, area.y * 0.55, area.x, area.y * 0.45), Color(0.09, 0.05, 0.18, 0.55))
	for star: Array in _stars:
		var twinkle := 0.55 + 0.45 * sin(_time * 0.9 + star[3])
		draw_circle(Vector2(star[0] * area.x, star[1] * area.y), star[2], Color(0.9, 0.92, 1.0, 0.8 * twinkle))
	# 오른쪽: 꼬마 행성과 우주비행사, 달토끼, 로켓 (자체 제작 도형).
	var center := Vector2(area.x * 0.72, area.y * 0.6)
	var radius := area.y * 0.29
	for ring: int in range(6, 0, -1):
		draw_circle(center, radius + ring * 9.0, Color(0.55, 0.7, 1.0, 0.035))
	draw_circle(center, radius, Color(0.56, 0.59, 0.82))
	draw_circle(center + Vector2(-radius, -radius) * 0.18, radius * 0.8, Color(0.7, 0.72, 0.92, 0.55))
	for crater: Array in [[-0.45, 0.2, 0.17], [0.3, 0.45, 0.13], [0.5, -0.05, 0.09], [-0.1, 0.6, 0.1], [-0.6, -0.25, 0.07]]:
		var at := center + Vector2(crater[0], crater[1]) * radius
		draw_circle(at, radius * crater[2], Color(0.42, 0.45, 0.68))
		draw_circle(at + Vector2(0, radius * crater[2] * 0.2), radius * crater[2] * 0.82, Color(0.5, 0.53, 0.76))
	var top := center + Vector2(0, -radius)
	var bob := sin(_time * 2.2) * 4.0
	# 깃발
	draw_line(top + Vector2(120, 6), top + Vector2(120, -92), Color(0.85, 0.87, 0.95), 5.0, true)
	draw_colored_polygon(PackedVector2Array([top + Vector2(122, -92), top + Vector2(178, -76), top + Vector2(122, -58)]), Color(1.0, 0.74, 0.22))
	# 꼬마 우주비행사
	var hero := top + Vector2(-20, -62 + bob)
	draw_circle(hero + Vector2(-17, 54), 13.0, Color(1.0, 0.62, 0.2))
	draw_circle(hero + Vector2(17, 54), 13.0, Color(1.0, 0.62, 0.2))
	draw_circle(hero + Vector2(0, 26), 34.0, Color(0.97, 0.97, 1.0))
	draw_rect(Rect2(hero + Vector2(-34, 22), Vector2(68, 14)), Color(1.0, 0.62, 0.2))
	draw_circle(hero + Vector2(-38, 22), 11.0, Color(0.97, 0.97, 1.0))
	draw_circle(hero + Vector2(38, 14 - bob), 11.0, Color(0.97, 0.97, 1.0))
	draw_circle(hero + Vector2(0, -26), 44.0, Color(0.97, 0.97, 1.0))
	draw_circle(hero + Vector2(0, -24), 33.0, Color(0.1, 0.13, 0.27))
	draw_circle(hero + Vector2(-12, -28), 6.0, Color.WHITE)
	draw_circle(hero + Vector2(12, -28), 6.0, Color.WHITE)
	draw_circle(hero + Vector2(-22, -14), 5.0, Color(1.0, 0.55, 0.62, 0.9))
	draw_circle(hero + Vector2(22, -14), 5.0, Color(1.0, 0.55, 0.62, 0.9))
	draw_line(hero + Vector2(22, -64), hero + Vector2(30, -90), Color(0.7, 0.72, 0.8), 4.0, true)
	draw_circle(hero + Vector2(30, -92), 7.0, Color(1.0, 0.8, 0.35))
	# 달토끼 친구
	var bunny := center + Vector2(radius * 0.62, -radius * 0.8 + sin(_time * 3.1) * 5.0)
	for side: float in [-1.0, 1.0]:
		draw_set_transform(bunny + Vector2(side * 13, -44), side * 0.2, Vector2(0.42, 1.25))
		draw_circle(Vector2.ZERO, 22.0, Color(0.98, 0.98, 1.0))
		draw_circle(Vector2.ZERO, 12.0, Color(1.0, 0.75, 0.82))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_circle(bunny, 32.0, Color(0.98, 0.98, 1.0))
	draw_circle(bunny + Vector2(-11, -5), 5.5, Color(0.1, 0.1, 0.16))
	draw_circle(bunny + Vector2(11, -5), 5.5, Color(0.1, 0.1, 0.16))
	draw_circle(bunny + Vector2(-19, 7), 5.0, Color(1.0, 0.55, 0.62, 0.85))
	draw_circle(bunny + Vector2(19, 7), 5.0, Color(1.0, 0.55, 0.62, 0.85))
	draw_arc(bunny + Vector2(0, 4), 6.0, 0.2, PI - 0.2, 12, Color(0.1, 0.1, 0.16), 2.5, true)
	# 궤도를 도는 꼬마 로켓
	var orbit := radius * 1.42
	draw_arc(center, orbit, 0.0, TAU, 160, Color(0.6, 0.75, 1.0, 0.16), 2.0, true)
	var angle := _time * 0.35
	var rocket := center + Vector2(cos(angle), sin(angle) * 0.42).rotated(-0.3) * orbit
	var heading := Vector2(-sin(angle), cos(angle) * 0.42).rotated(-0.3).angle()
	draw_set_transform(rocket, heading, Vector2.ONE)
	draw_circle(Vector2(-46, 0), 15.0 + sin(_time * 30.0) * 3.0, Color(1.0, 0.7, 0.25, 0.85))
	draw_circle(Vector2(-40, 0), 8.0, Color(1.0, 0.95, 0.75))
	draw_colored_polygon(PackedVector2Array([Vector2(-30, -14), Vector2(-48, -30), Vector2(-14, -18)]), Color(1.0, 0.36, 0.3))
	draw_colored_polygon(PackedVector2Array([Vector2(-30, 14), Vector2(-48, 30), Vector2(-14, 18)]), Color(1.0, 0.36, 0.3))
	draw_rect(Rect2(-30, -19, 44, 38), Color(0.97, 0.97, 1.0))
	draw_circle(Vector2(-30, 0), 19.0, Color(0.97, 0.97, 1.0))
	draw_circle(Vector2(14, 0), 19.0, Color(1.0, 0.36, 0.3))
	draw_colored_polygon(PackedVector2Array([Vector2(14, -19), Vector2(44, 0), Vector2(14, 19)]), Color(1.0, 0.36, 0.3))
	draw_circle(Vector2(-6, 0), 11.0, Color(1.0, 0.82, 0.3))
	draw_circle(Vector2(-6, 0), 7.5, Color(0.25, 0.6, 1.0))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
