extends "res://scenes/games/game_sheet.gd"
## 연날리기(해왕성). 연을 좋아하는 이웃이 스스로 연이 되어 준다. 줄이 너무 팽팽하면 풀고, 늘어지면 감는다.
## 바람에 흩어진 계산 종이 다섯 장을 찾으면, 망원경보다 계산이 먼저 찾아낸 해왕성 이야기가 이어진다.

const EYE := Vector3(4.0, 5.4, 21.0)      ## 카메라 자리
const PAGES := [
	"천왕성이 계산과 조금 다르게 움직여요.",
	"보이지 않는 행성이 끌어당기는 걸까요?",
	"르베리에가 그 자리를 종이 위에서 셈했어요.",
	"1846년 9월 23일 밤, 베를린의 갈레가 망원경을 돌렸어요.",
	"계산한 곳에서 1도도 벗어나지 않은 자리에 해왕성이 있었어요!",
]
const AT := [0.15, 0.33, 0.51, 0.69, 0.87] ## 종이가 떠 있는 높이
const LONGEST := 100.0

var _pull := 0.5                          ## 줄의 팽팽함 0 늘어짐 ~ 1 끊어질 듯
var _rate := 0.0
var _middle := 0.5                        ## 알맞은 칸의 한가운데
var _high := 0.0                          ## 연이 오른 높이 0~1
var _gust := 0.0
var _gust_goal := 0.0
var _gust_next := 0.0
var _strain := 0.0
var _slips := 0
var _found := 0
var _lift := 0.0
var _wound := 0.0
var _state := "fly"                       ## fly → home
var _clock := 0.0
var _sway := Vector2.ZERO
var _reel: Node3D
var _papers_up: Array = []
var _sheet: PanelContainer
var _rows: VBoxContainer
var _streaks: Array = []


func info() -> Dictionary:
	return {
		"style": "stage",
		"goal": Say.t("줄을 밀고 당겨 연을 높이 올려요."),
		"how": [[["Space"], Say.t("누르고 있으면 줄을 감아요. 손을 떼면 풀려요.")], Say.t("바늘이 노란 칸에 있으면 연이 쑥쑥 올라가요."), Say.t("돌풍이 불면 줄이 팽팽해져요. 얼른 풀어 줘요.")],
		"keys": [[["Space"], Say.t("누르면 감기, 떼면 풀기")]],
		"why_title": Say.t("해왕성은 누가 먼저 찾았을까요?"),
		"why": Say.t("망원경보다 연필이 먼저 찾았어요. 천왕성을 끌어당기는 행성이 있다고 보고 자리를 셈했더니, 정말 그 자리에 있었거든요. 바람도 태양계에서 가장 세요. 한 시간에 2,000킬로미터가 넘게 불어요."),
		"lines": {3: Say.t("연이 하늘 끝까지 올랐어요! 계산 종이도 다섯 장 모두 찾았어요."), 2: Say.t("밀고 당기는 손맛을 알게 됐어요. 연이 아주 높이 날았어요."), 1: Say.t("바람이 셌죠? 종이를 한 장이라도 찾으면 이야기가 이어져요.")},
	}


func prepare() -> void:
	if stage.crowd.is_empty():
		stage.gather(-14.0, 24.0)
	_pull = 0.5
	_rate = 0.0
	_high = 0.0
	_gust = 0.0
	_gust_goal = 0.0
	_gust_next = 2.4
	_strain = 0.0
	_slips = 0
	_found = 0
	_lift = 0.0
	_state = "fly"
	_clock = 0.0
	_sway = Vector2.ZERO
	stage.hero.look(0.0, 0.0)
	stage.put(stage.hero, -4.6, 2.4, 3.0, -16.0)
	stage.put(stage.guest, 5.0, -3.0, 1.5, 12.0)
	stage.view(EYE, Vector3(0.6, 6.4, -8.0), 0.0, 46.0)
	if _reel == null:
		_reel = Node3D.new()
		var spool := Clay.part("kiteset", "reel")
		spool.scale = Vector3.ONE * 0.62
		_reel.add_child(spool)
		stage.hero.wear(_reel, Vector3(0.10, 0.92, -0.66))
	_papers_up = []
	for number: int in range(PAGES.size()):
		var page := Clay.part("kiteset", "paper")
		page.scale = Vector3.ONE * 3.4
		stage.props.add_child(page)
		_papers_up.append(page)
	_place_pages()
	_build_sheet()


## 찾은 종이의 글이 한 줄씩 늘어나는 쪽지
func _build_sheet() -> void:
	if is_instance_valid(_sheet):
		_sheet.queue_free()
	_sheet = Ui.paper(24, 16)
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.position = Vector2(28, 148)
	_sheet.visible = false
	_rows = Ui.column(8)
	_sheet.add_child(_rows)
	_papers.add_child(_sheet)


func _write_sheet() -> void:
	Ui.clear(_rows)
	_rows.add_child(Ui.text(Say.t("계산 종이 %d / %d") % [_found, PAGES.size()], Ui.SMALL, Ui.AIRBLUE, true))
	for number: int in range(_found):
		_rows.add_child(Ui.para(Say.t(PAGES[number]), 360.0))
	_sheet.reset_size()
	_sheet.visible = _found > 0


func begin() -> void:
	_write_sheet()
	say(Say.t("내가 연이 되어 줄게. 줄을 꼭 잡아!"), 2.4)


# ───────────────────────── 바람과 줄 ─────────────────────────

func _half() -> float:
	return [0.20, 0.17, 0.14][tier] * (1.3 if easy else 1.0)


func play(delta: float) -> void:
	_clock += delta
	_lift = move_toward(_lift, 1.0, delta / 1.5)
	if _state == "home":
		_fly_kite(delta)
		if _clock > 1.6:
			finish_play(_stars())
		return
	_blow(delta)
	var winding: bool = held.has("act") or held.has("up") or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	_wound += delta * (5.0 if winding else -2.2)
	var force: float = (0.62 if winding else -0.50) + _gust * [0.24, 0.32, 0.40][tier]
	_rate = lerpf(_rate, force, 1.0 - exp(-delta * 4.6))
	_pull = clampf(_pull + _rate * delta, 0.0, 1.0)
	_middle = 0.5 + 0.13 * sin(time * 0.42) * tier
	var off := absf(_pull - _middle)
	if _lift < 1.0:
		pass
	elif off < 0.065:
		_high += delta / 26.0
	elif off < _half():
		_high += delta / [34.0, 38.0, 42.0][tier]
	else:
		_high = maxf(_high - delta / 70.0, 0.0)
	_check_strain(delta)
	_high = minf(_high, 1.0)
	while _found < PAGES.size() and _high >= AT[_found]:
		_take_page()
	_fly_kite(delta)
	if _high >= 1.0 or time > LONGEST:
		_state = "home"
		_clock = 0.0
		if _high >= 1.0:
			pop(Say.t("하늘 끝까지!"), stage.head_of(stage.guest) + Vector2(0, -20))
			Sfx.play("friend")
			stage.guest.cheer(1.6)
			stage.hero.cheer(1.4)
			stage.cheer_crowd()


func _blow(delta: float) -> void:
	_gust_next -= delta
	if _gust_next <= 0.0:
		var strong := rng.randf_range(0.55, 1.0)
		_gust_goal = 0.0 if absf(_gust_goal) > 0.3 and rng.randf() < 0.55 else strong * (1.0 if rng.randf() < 0.6 else -1.0)
		_gust_next = rng.randf_range(1.5, 2.8)
		if _gust_goal > 0.5:
			say([Say.t("돌풍이야! 풀어 줘!"), Say.t("으아, 바람이다! 살살!")][rng.randi() % 2], 1.4)
			Sfx.play("miss")
		elif _gust_goal < -0.5:
			say([Say.t("바람이 잦아들었어. 감아 줘!"), Say.t("축 처진다… 당겨 줘!")][rng.randi() % 2], 1.4)
	_gust = lerpf(_gust, _gust_goal, 1.0 - exp(-delta * 2.2))


func _check_strain(delta: float) -> void:
	if _pull > 0.965 or _pull < 0.035:
		_strain += delta
	else:
		_strain = maxf(_strain - delta * 1.5, 0.0)
	if _strain < 0.75:
		return
	_strain = 0.0
	_slips += 1
	_high = maxf(_high - 0.07, 0.0)
	pop(Say.t("줄이 주르륵!") if _pull > 0.5 else Say.t("연이 기우뚱!"), stage.head_of(stage.guest), Ui.PAPER, 48)
	Sfx.play("miss")
	_pull = 0.5
	_rate = 0.0


func _take_page() -> void:
	var page: Node3D = _papers_up[_found]
	_found += 1
	Sfx.play("letter")
	pop(Say.t("찾았다!"), stage.on_screen(page.position), Ui.STAR, 46)
	var tween := page.create_tween()
	tween.tween_property(page, "scale", Vector3.ONE * 0.05, 0.25).set_ease(Tween.EASE_IN)
	tween.tween_callback(page.hide)
	_write_sheet()


func _stars() -> int:
	if _high >= 1.0:
		return 3 if _slips <= 2 else 2
	return 2 if _found >= 3 else 1


# ───────────────────────── 연 ─────────────────────────

## 높이 h(0~1)에서 연이 떠 있는 자리(무대 좌표)
static func _seat(h: float) -> Vector3:
	var far := lerpf(36.0, 76.0, h)
	var rise := deg_to_rad(lerpf(9.0, 20.5, h))
	return EYE + Vector3(0.02 + 0.10 * sin(h * 7.0), sin(rise), -cos(rise)) * far


func _place_pages() -> void:
	for number: int in range(_papers_up.size()):
		var page: Node3D = _papers_up[number]
		if not page.visible:
			continue
		var sway := Vector3(sin(time * 0.9 + number * 2.0), cos(time * 1.3 + number), 0) * 0.8
		page.position = _seat(AT[number]) + Vector3(4.4 if number % 2 == 0 else -4.4, 1.2, 0) + sway
		page.rotation = Vector3(sin(time * 1.1 + number) * 0.3, PI + sin(time * 0.8 + number * 1.7) * 0.7, cos(time * 0.9 + number) * 0.25)


func _fly_kite(delta: float) -> void:
	_place_pages()
	var guest: Node3D = stage.guest
	var goal := _seat(_high)
	_sway = _sway.lerp(Vector2(sin(time * 0.9) * 2.0 + _gust * 5.0, cos(time * 1.4) * 0.8 - (0.5 - _pull) * 3.0), 1.0 - exp(-delta * 2.4))
	goal += Vector3(_sway.x, _sway.y, 0)
	var ground := Vector3(5.0, stage.floor_at(5.0, -3.0), -3.0)
	var t := smoothstep(0.0, 1.0, _lift)
	guest.flying = t
	guest.position = ground.lerp(goal, t) + Vector3(0, sin(t * PI) * 3.0, 0)
	guest.scale = Vector3.ONE * 3.5 * lerpf(1.0, lerpf(1.15, 1.75, _high), t)
	var size_ := guest.scale
	var face := EYE - guest.position
	guest.rotation = Vector3(-0.22 * t, atan2(-face.x, -face.z), (-_gust * 0.30 + sin(time * 1.7) * 0.10) * t)
	guest.scale = size_
	_reel.get_child(0).rotation.x = _wound
	stage.hero.look(0.0, 0.45 * t)
	# 연이 오를수록 고개를 든다
	stage.view(EYE, EYE + Vector3(-0.06, sin(deg_to_rad(lerpf(2.0, 11.0, smoothstep(0.0, 0.8, _high) * t))), -1.0) * 10.0)


# ───────────────────────── 화면 위 그림 ─────────────────────────

func paint(c: Control) -> void:
	if phase not in ["play", "result"] or _result != null or _reel == null:
		return
	_draw_wind(c)
	_draw_line(c)
	if phase != "play" or _state != "fly":
		return
	var area := Rect2((size.x - 560.0) * 0.5, size.y - 158.0, 560, 40)
	ruler(c, area, _pull, Vector2(maxf(_middle - _half(), 0.0), minf(_middle + _half(), 1.0)), Vector2(_middle - 0.065, _middle + 0.065))
	words_beside(c, Say.t("느슨"), Vector2(area.position.x - 18.0, area.get_center().y), -1, 24, Ui.PAPER, "bold", Ui.INK, 10)
	words_beside(c, Say.t("팽팽함"), Vector2(area.end.x + 18.0, area.get_center().y), 1, 24, Ui.PAPER, "bold", Ui.INK, 10)
	# 바람과 높이
	var wind := 1500.0 + 520.0 * _gust + 40.0 * sin(time * 5.0)
	var words := Say.t("바람 시속 %s km") % Ui.thousands(roundf(wind / 10.0) * 10.0)
	var wide := Ui.font("bold").get_string_size(Say.t("바람 시속 2,000 km"), HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	var paper := Rect2((size.x - wide - 300.0) * 0.5, 32, wide + 300.0, 58)
	c.draw_style_box(_pip_paper(), paper)
	words_at(c, words, Vector2(paper.position.x + 24.0 + wide * 0.5, paper.get_center().y), 24)
	var bar := Rect2(paper.position.x + wide + 52.0, paper.get_center().y - 6.0, 222, 12)
	c.draw_rect(bar, Ui.PAPER_SHADE)
	c.draw_rect(Rect2(bar.position, Vector2(bar.size.x * _high, bar.size.y)), Ui.AIRBLUE)
	for number: int in range(AT.size()):
		var at := Vector2(bar.position.x + bar.size.x * float(AT[number]), bar.get_center().y)
		c.draw_rect(Rect2(at - Vector2(6, 9), Vector2(12, 18)), Ui.STAMP_PAPER if number >= _found else Ui.STAR)
		c.draw_rect(Rect2(at - Vector2(6, 9), Vector2(12, 18)), Ui.INK, false, 2.0)


## 연줄: 팽팽하면 곧고, 늘어지면 처진다.
func _draw_line(c: Control) -> void:
	var from: Vector2 = stage.camera.unproject_position(_reel.global_position)
	var guest: Node3D = stage.guest
	var to: Vector2 = stage.camera.unproject_position(guest.global_transform * Vector3(0, 1.1, 0))
	if _lift < 0.05:
		return
	var sag := lerpf(150.0, 6.0, smoothstep(0.0, 0.75, _pull)) * _lift
	var shake := sin(time * 60.0) * 3.0 * smoothstep(0.85, 1.0, _pull) if not Settings.value("calm") else 0.0
	var middle := (from + to) * 0.5 + Vector2(shake, sag + shake)
	var points := PackedVector2Array()
	for step: int in range(33):
		var t := step / 32.0
		points.append(from.lerp(middle, t).lerp(middle.lerp(to, t), t))
	c.draw_polyline(points, Color(Ui.INK, 0.55), 5.0, true)
	c.draw_polyline(points, Ui.PAPER, 2.5, true)


## 바람결: 셀수록 길고 많다.
func _draw_wind(c: Control) -> void:
	if _streaks.is_empty():
		for _slot: int in range(26):
			_streaks.append([rng.randf(), rng.randf_range(0.06, 0.72), rng.randf_range(0.7, 1.3)])
	var strong := clampf(0.45 + _gust * 0.55, 0.0, 1.0)
	var moved := 0.0 if Settings.value("calm") else time
	for slot: int in range(int(6 + 20 * strong)):
		var streak: Array = _streaks[slot]
		var x := fposmod(float(streak[0]) + moved * float(streak[2]) * lerpf(0.10, 0.5, strong), 1.2) - 0.1
		var at := Vector2(x * size.x, float(streak[1]) * size.y + sin(x * 9.0 + slot) * 14.0)
		var long := lerpf(40.0, 210.0, strong) * float(streak[2])
		c.draw_polyline(PackedVector2Array([at, at + Vector2(long * 0.5, -5), at + Vector2(long, 0)]), Color(Ui.PAPER, lerpf(0.16, 0.5, strong)), 3.0, true)


func auto_play(_delta: float) -> void:
	held.clear()
	if _pull + _rate * 0.12 < _middle:
		held["act"] = true
