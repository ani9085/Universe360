extends PanelContainer
## 빛 편지 보관증. 부치기 전에는 그림 우표를 붙이는 자리이고, 부치고 나면 부친 때와 답장이 오는 때가 적힌 종이가 된다.

const Say := preload("res://src/core/say.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Settings := preload("res://src/ui/settings.gd")
const PlaceSheet := preload("res://scenes/ui/place_sheet.gd")
const PostagePaid := preload("res://scenes/ui/postage_paid.gd")
const WallClock := preload("res://src/core/wall_clock.gd")
const LightMail := preload("res://src/content/light_mail.gd")
const LightArt := preload("res://scenes/ui/light_art.gd")

const SIDE := 26.0

var _wide := 0.0
var _holes: Array = []
var _rows: VBoxContainer
var _posted := false


func setup(session: RefCounted, place: String, wide: float) -> Control:
	_wide = wide
	custom_minimum_size.x = wide
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", Ui.outline(Ui.PAPER_EDGE, int(SIDE), 18, 2, Ui.PAPER_SHADE))
	var stack := Ui.column(12)
	add_child(stack)
	stack.add_child(Ui.text(Say.t("빛 편지 보관증"), Ui.SMALL, Ui.INK_SOFT, true))
	var to := Say.t("%s에 부치는 편지") % Say.named(session.catalog.short_name(place))
	stack.add_child(Ui.title(to, Ui.fitted(to, "title", 34, wide - SIDE * 2.0 - 96.0)))
	var line := Ui.row(14)
	stack.add_child(line)
	var each := floorf((wide - SIDE * 2.0 - 28.0) / 3.0)
	for number: int in range(3):
		var hole := Control.new()
		hole.custom_minimum_size = Vector2(each, round(each * 1.16))
		hole.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hole.draw.connect(_draw_hole.bind(hole))
		line.add_child(hole)
		_holes.append(hole)
	_rows = Ui.column(4)
	stack.add_child(_rows)
	return self


## number 번째 자리에 우표를 붙인다
func paste(number: int, id: String, lively: bool = true) -> void:
	var hole: Control = _holes[number]
	Ui.clear(hole)
	hole.set_meta("full", true)
	hole.queue_redraw()
	var made := LightArt.stamp(id, hole.custom_minimum_size.x)
	hole.add_child(made)
	if not lively or Settings.value("calm"):
		return
	made.pivot_offset = made.size * 0.5
	made.scale = Vector2.ONE * 1.25
	made.create_tween().tween_property(made, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## rows: [[이름, 값], …]
func tell(rows: Array) -> void:
	Ui.clear(_rows)
	var names := Ui.widest(rows.map(func(row: Array) -> String: return row[0]), Ui.SMALL, 90.0)
	for row: Array in rows:
		var line := Ui.row(16)
		var name_ := Ui.text(row[0], Ui.SMALL, Ui.INK_SOFT)
		name_.custom_minimum_size.x = names
		line.add_child(name_)
		var room := _wide - SIDE * 2.0 - names - 16.0
		line.add_child(Ui.text(row[1], Ui.fitted(row[1], "bold", Ui.BODY, room), Ui.INK, true))
		_rows.add_child(line)


## 부친 편지. 소인이 찍히고 때가 적힌다
func post(letter: Dictionary, km: float) -> void:
	_posted = true
	queue_redraw()
	for number: int in range(3):
		if not _holes[number].has_meta("full"):
			paste(number, letter["stamps"][number], false)
	var quick := int(letter["back"]) - int(letter["sent"]) < 60      # 달은 3초면 다녀온다
	tell([[Say.t("부친 때"), when(int(letter["sent"]), quick)], [Say.t("답장 오는 때"), when(int(letter["back"]), quick)], [Say.t("편도 거리"), far(km)]])


func _draw() -> void:
	if _posted:
		PostagePaid.draw_mark(self, Vector2(size.x - 92.0, 50.0), 30.0, Color(Ui.POSTBOX, 0.85), 44.0)


func _draw_hole(hole: Control) -> void:
	if hole.has_meta("full"):
		return
	var room := Rect2(Vector2(3, 3), hole.size - Vector2(6, 6))
	var corners := [room.position, Vector2(room.end.x, room.position.y), room.end, Vector2(room.position.x, room.end.y)]
	for side: int in range(4):
		hole.draw_dashed_line(corners[side], corners[(side + 1) % 4], Ui.PAPER_EDGE, 2.0, 7.0)


# ── 때와 거리를 적는 법 ──

## 오늘이면 "22:41"(quick 이면 초까지), 한 해 안이면 날짜와 시각, 더 멀면 날짜만
static func when(unix: int, quick: bool = false) -> String:
	var date := WallClock.local(unix)
	var today := WallClock.local(WallClock.now())
	var clock := "%02d:%02d" % [date["hour"], date["minute"]] + (":%02d" % date["second"] if quick else "")
	if date["year"] == today["year"] and date["month"] == today["month"] and date["day"] == today["day"]:
		return clock
	var day := day_words(date)
	return "%s %s" % [day, clock] if absi(unix - WallClock.now()) < 200 * LightMail.LONG else day


## 나라마다 해와 달과 날을 적는 차례가 다르다
static func day_words(date: Dictionary) -> String:
	return Say.t("{year}년 {month}월 {day}일").format({"year": date["year"], "month": date["month"], "day": date["day"], "mm": "%02d" % date["month"], "dd": "%02d" % date["day"]})


## 태양계 안은 km, 다른 별은 광년. 행성은 쉬지 않고 움직이고 위치 셈도 1km까지 맞지는 않으므로 앞의 세 자리만 적는다.
static func far(km: float) -> String:
	if km > 1.0e12:
		return Say.fit(Say.t("%s광년") % ("%.1f" % (km / 9.4607304725808e12)))
	return Say.kilometres(Ui.korean_number(snappedf(km, pow(10.0, floorf(log(maxf(km, 1.0)) / log(10.0)) - 2.0))))


## 남은 시간. 1분 안쪽은 초로 센다
static func left(seconds: float) -> String:
	return PlaceSheet.span_text(maxf(seconds, 0.0))
