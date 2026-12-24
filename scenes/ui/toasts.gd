extends VBoxContainer
## 잠깐 나타나는 쪽지. 화면 위 가운데에 한 줄씩, 최대 세 장.
## kind: info, good, warm(별·친밀도), letter(편지), error(고치는 법)

const Ui := preload("res://src/ui/ui_kit.gd")
const Settings := preload("res://src/ui/settings.gd")
const LIMIT := 3
const MARKS := {
	"good": ["check", Ui.AIRBLUE], "warm": ["star", Ui.STAR], "letter": ["letter", Ui.AIRBLUE],
	"error": ["close", Ui.POSTBOX],
}

var _last_text := ""
var _last_time := -10.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 8)
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	offset_top = 34
	offset_left = -460
	offset_right = 460
	grow_horizontal = Control.GROW_DIRECTION_BOTH


func show_message(words: String, kind: String = "info") -> void:
	if words.is_empty():
		return
	var now := Time.get_ticks_msec() / 1000.0
	if words == _last_text and now - _last_time < 1.5:
		return
	_last_text = words
	_last_time = now
	var slip := Ui.paper(20, 11)
	slip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var line := Ui.row(12)
	if MARKS.has(kind):
		line.add_child(Ui.icon(MARKS[kind][0], 24, MARKS[kind][1]))
	var font: Font = Ui.font()
	var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.BODY).x
	var label := Ui.para(words) if wide > 820.0 else Ui.text(words)
	if wide > 820.0:
		label.custom_minimum_size.x = 820.0
	line.add_child(label)
	slip.add_child(line)
	add_child(slip)
	while get_child_count() > LIMIT:
		var oldest := get_child(0)
		remove_child(oldest)
		oldest.queue_free()
	slip.modulate.a = 0.0
	var tween := slip.create_tween()
	tween.tween_property(slip, "modulate:a", 1.0, 0.2)
	# 읽는 데 걸리는 시간만큼 둔다(글자 하나에 0.07초, 적어도 2.6초).
	tween.tween_interval(maxf(2.6, words.length() * 0.07 + 1.2))
	tween.tween_property(slip, "modulate:a", 0.0, 0.15)
	tween.tween_callback(slip.queue_free)
