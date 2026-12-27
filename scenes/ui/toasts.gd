extends VBoxContainer
## 잠깐 나타나는 쪽지. 화면 위 가운데에 한 줄씩, 최대 세 장.
## kind: info, good, warm(별·친밀도), letter(편지), error(고치는 법)

const Ui := preload("res://src/ui/ui_kit.gd")
const Settings := preload("res://src/ui/settings.gd")
const Touch := preload("res://src/ui/touch.gd")
const LIMIT := 3
const MARKS := {
	"good": ["check", Ui.AIRBLUE], "warm": ["star", Ui.STAR], "letter": ["letter", Ui.AIRBLUE],
	"error": ["close", Ui.POSTBOX],
}

var sky := Callable()              ## () → Vector2(왼쪽 끝, 오른쪽 끝). 작은 화면에서 이름표와 할 일 종이 사이의 빈 하늘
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


## late: 놀이나 편지가 끝나기를 기다렸다가 보여 주는 쪽지
func show_message(words: String, kind: String = "info", late: bool = false) -> void:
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
	var most := 820.0
	if sky.is_valid() and Touch.on and Touch.grow > 1.1:
		var free: Vector2 = sky.call()
		most = clampf(free.y - free.x - 130.0, 380.0, 820.0)
		var aside: float = (free.x + free.y - get_viewport_rect().size.x) * 0.5
		offset_left = aside - 460.0
		offset_right = aside + 460.0
	var font: Font = Ui.font()
	var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.BODY).x
	var label := Ui.para(words) if wide > most else Ui.text(words)
	if wide > most:
		label.custom_minimum_size.x = most
	line.add_child(label)
	slip.add_child(line)
	slip.set_meta("since", now)
	slip.set_meta("told", [words, kind])
	slip.set_meta("late", late)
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


## 읽을 종이를 펼치면 앞서 뜬 쪽지를 거둔다(제목을 가리지 않게). 종이를 펼친 일 때문에 방금 뜬 것은 둔다.
## 미뤄 두었던 쪽지는 방금 뜬 것도 거두고, 아직 못 읽었을 것을 돌려준다 [[말, 종류], …]
## all: 방금 뜬 것까지 모두 거두고 돌려준다. 이웃과 편지만 남겨야 할 때 쓴다.
func sweep(all: bool = false) -> Array:
	var now := Time.get_ticks_msec() / 1000.0
	var unread: Array = []
	for slip: Control in get_children():
		var age := now - float(slip.get_meta("since", 0.0))
		var late: bool = all or slip.get_meta("late", false)
		if slip.get_meta("leaving", false) or (not late and age <= 0.6):
			continue
		if late and age < 1.5:
			unread.append(slip.get_meta("told"))
			_last_text = ""
		slip.set_meta("leaving", true)
		slip.create_tween().tween_property(slip, "modulate:a", 0.0, 0.15).finished.connect(slip.queue_free)
	return unread
