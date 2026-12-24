extends VBoxContainer
## 화면 위쪽 가운데에 잠깐 떴다 사라지는 알림.

const Ui := preload("res://src/ui/ui_kit.gd")
const MAX_TOASTS := 3
const LIFETIME := 3.4

var _last_text := ""
var _last_time := -10.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	alignment = BoxContainer.ALIGNMENT_BEGIN
	add_theme_constant_override("separation", 6)
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	offset_top = 162
	offset_left = -430
	offset_right = 430
	grow_horizontal = Control.GROW_DIRECTION_BOTH


func show_message(text: String, kind: String = "info") -> void:
	if text.is_empty():
		return
	var now := Time.get_ticks_msec() / 1000.0
	if text == _last_text and now - _last_time < 1.5:
		return
	_last_text = text
	_last_time = now
	var color: Color = Ui.ACCENT
	if kind == "error":
		color = Ui.BAD
	elif kind == "good":
		color = Ui.GOOD
	elif kind == "warm":
		color = Ui.WARM
	var toast := Ui.panel(Ui.box(Ui.PANEL_SOLID, 8, 16, color, 9))
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var message := Ui.label(text, 20, Ui.TEXT)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.custom_minimum_size.x = minf(820.0, 60.0 + text.length() * 17.0)
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.add_child(message)
	add_child(toast)
	while get_child_count() > MAX_TOASTS:
		var oldest := get_child(0)
		remove_child(oldest)
		oldest.queue_free()
	var tween := toast.create_tween()
	toast.modulate.a = 0.0
	tween.tween_property(toast, "modulate:a", 1.0, 0.15)
	tween.tween_interval(LIFETIME)
	tween.tween_property(toast, "modulate:a", 0.0, 0.5)
	tween.tween_callback(toast.queue_free)
