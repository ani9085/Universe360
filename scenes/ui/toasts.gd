extends VBoxContainer
## 잠깐 나타나는 쪽지. 화면 위 가운데에 한 줄씩, 최대 세 장.
## kind: info, good, warm(별·친밀도), letter(편지), error(고치는 법)

const Ui := preload("res://src/ui/ui_kit.gd")
const Settings := preload("res://src/ui/settings.gd")
const Touch := preload("res://src/ui/touch.gd")
const LIMIT := 3
const READ := 0.6                  ## 떠 있을 시간의 이만큼을 보였으면 읽은 쪽지로 친다
const MARKS := {
	"good": ["check", Ui.AIRBLUE], "warm": ["star", Ui.STAR], "letter": ["letter", Ui.AIRBLUE],
	"error": ["close", Ui.POSTBOX],
}

var sky := Callable()              ## () → Vector2(왼쪽 끝, 오른쪽 끝). 작은 화면에서 이름표와 할 일 종이 사이의 빈 하늘
var _clock := 0.0                  ## 게임 속 시간(초). 쪽지의 나이는 이것으로 잰다
var _last_text := ""
var _last_time := -10.0
var _times: Dictionary = {}        ## 말 → 몇 번 떴는가. 새로 온 소식은 처음부터 센다


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 8)
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	offset_top = 34
	offset_left = -460
	offset_right = 460
	grow_horizontal = Control.GROW_DIRECTION_BOTH


func _process(delta: float) -> void:
	_clock += delta


## 쪽지 한 장을 떠 있게 하는 시간. 글자 하나에 0.07초, 적어도 2.6초
static func stay(words: String) -> float:
	return maxf(2.6, words.length() * 0.07 + 1.2)


## 더 띄우면 가장 먼저 뜬 쪽지를 밀어내는가
func full() -> bool:
	return get_children().filter(func(slip: Node) -> bool: return not slip.get_meta("leaving", false)).size() >= LIMIT


## 떠 있는 쪽지를 아직 읽는 중인가. 그동안에는 다음 소식을 내지 않는다(글을 천천히 읽는 어린이도 한 장씩 따라오게)
func reading() -> bool:
	return get_children().any(_unread)


## 아직 다 읽지 못했을 쪽지인가
func _unread(slip: Control) -> bool:
	return not slip.get_meta("leaving", false) and _clock - float(slip.get_meta("since")) < stay(slip.get_meta("told")[0]) * READ


## 이 소식이 온 뒤로 몇 번 떴는가
func times(words: String) -> int:
	return _times.get(words, 0)


## 같은 말의 새 소식이 왔다. 앞서 뜬 것은 세지 않는다
func anew(words: String) -> void:
	_times.erase(words)


## late: 놀이나 편지가 끝나기를 기다렸다가 보여 주는 쪽지. 자리가 없어 밀려난, 아직 못 읽은 쪽지를 돌려준다
func show_message(words: String, kind: String = "info", late: bool = false) -> Array:
	var pushed: Array = []
	if words.is_empty() or (words == _last_text and _clock - _last_time < 1.5):
		return pushed
	_last_text = words
	_last_time = _clock
	_times[words] = times(words) + 1 if late else 1
	var slip := Ui.paper(20, 11)
	slip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var line := Ui.row(12)
	if MARKS.has(kind):
		line.add_child(Ui.icon(MARKS[kind][0], 24, MARKS[kind][1]))
	var most := 820.0
	if sky.is_valid():
		var free: Vector2 = sky.call()
		var middle := get_viewport_rect().size.x * 0.5
		if Touch.on and Touch.grow > 1.1:
			most = clampf(free.y - free.x - 130.0, 380.0, 820.0)
			var aside: float = (free.x + free.y) * 0.5 - middle
			offset_left = aside - 460.0
			offset_right = aside + 460.0
		else:
			most = clampf(minf(free.y - middle, middle - free.x) * 2.0 - 100.0, 380.0, 820.0)          # 한가운데에 둔 채로 두 종이 사이에 든다
	var font: Font = Ui.font()
	var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.BODY).x
	var label := Ui.para(words) if wide > most else Ui.text(words)
	if wide > most:
		label.custom_minimum_size.x = most
	line.add_child(label)
	slip.add_child(line)
	slip.set_meta("since", _clock)
	slip.set_meta("told", [words, kind])
	slip.set_meta("late", late)
	add_child(slip)
	while get_child_count() > LIMIT:
		var oldest: Control = get_child(0)
		if _unread(oldest):
			pushed.append(oldest.get_meta("told"))
		remove_child(oldest)
		oldest.queue_free()
	slip.modulate.a = 0.0
	var tween := slip.create_tween()
	tween.tween_property(slip, "modulate:a", 1.0, 0.2)
	tween.tween_interval(stay(words))
	tween.tween_property(slip, "modulate:a", 0.0, 0.15)
	tween.tween_callback(slip.queue_free)
	return pushed


## 다음 화면에서 사실과 달라진 쪽지만 거둔다. 다른 소식은 끝까지 읽을 수 있게 둔다.
func retract(words: String) -> void:
	for slip: Control in get_children():
		if slip.get_meta("told")[0] == words:
			remove_child(slip)
			slip.queue_free()
	if _last_text == words:
		_last_text = ""


## 종이를 펼치면 앞서 뜬 쪽지를 거둔다(제목을 가리지 않게). 거둔 것 가운데 아직 못 읽었을 것을 돌려준다 [[말, 종류], …]
## all: 방금 뜬 것까지 모두 거둔다. 여행하는 동안 펼치는 종이는 늘 이렇게 한다.
## 아니면 방금 뜬 것은 둔다. 여행 밖(첫 화면과 방)에서는 방금 뜬 쪽지가 곧 그 종이가 펼쳐진 까닭이다(친구가 돌아갔다, 방에 들어가고 있다).
func sweep(all: bool = false) -> Array:
	var unread: Array = []
	for slip: Control in get_children():
		var age := _clock - float(slip.get_meta("since", 0.0))
		var late: bool = all or slip.get_meta("late", false)
		if slip.get_meta("leaving", false) or (not late and age <= 0.6):
			continue
		if late and _unread(slip):
			unread.append(slip.get_meta("told"))
			_last_text = ""
		slip.set_meta("leaving", true)
		slip.create_tween().tween_property(slip, "modulate:a", 0.0, 0.15).finished.connect(slip.queue_free)
	return unread
