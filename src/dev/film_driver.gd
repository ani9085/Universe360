extends "res://src/dev/smoke_driver.gd"
## 플레이 영상 찍기: 처음 켠 사람이 하듯이 오프닝을 보고, 집배원을 고르고, 지구에서 달까지 가서 첫 놀이를 한다.
##   tools/film.sh <이름>        소리까지 담아 build/film/<이름>.mp4 로 만든다(스피커로는 나지 않는다)
##   PART=story tools/film.sh <이름>   뒤에 나오는 이야기: 주소가 지워진 편지, 둘이서 한 통, 화성의 공방, 돌아온 봉투. 여기까지 온 것처럼 상태를 옮겨 놓고 찍는다
## 자동 검사와 같은 손을 쓰지만 사람의 빠르기로 움직이고, 마우스가 화면에 보이고, 글을 읽을 만큼 멈춘다. 상태는 손대지 않는다.

const READ := 0.075              ## 글자 하나를 읽는 데 쓰는 시간(초)

var _hand: Control
var _spot := Vector2(1240, 820)
var _ring := 1.0                 ## 누른 자리에 번지는 고리. 1 이면 없다
var _idle := 9.0
var _dice := RandomNumberGenerator.new()


func setup(main: Node, argument: String) -> void:
	super(main, argument)
	_mode = "film"


func _ready() -> void:
	WindowSize.hold(get_window())
	_dice.seed = 12
	_main._slow_told = true          # 녹화는 천천히 그려지므로 느린 컴퓨터로 여기고 안내를 띄운다. 영상에는 필요 없다
	_draw_hand()
	if "--only=story" in preload("res://src/dev/args.gd").list():
		await _story()
	else:
		await _play()
	_note("통과 %d, 실패 %d" % [_passed, _failures.size()])
	for failure: String in _failures:
		_note("실패: " + failure)
	get_tree().quit(0 if _failures.is_empty() else 1)


## 녹화는 한 장에 정해진 시간만 흐르므로 진짜 시계로 재지 않는다.
func _frame() -> float:
	await get_tree().process_frame
	return get_process_delta_time()


func _process(delta: float) -> void:
	_idle += delta
	_ring = minf(_ring + delta * 2.6, 1.0)
	if _hand != null:
		_hand.modulate.a = move_toward(_hand.modulate.a, 1.0 if _idle < 2.2 else 0.0, delta * 4.0)
		_hand.queue_redraw()


func _shot(_name: String) -> void:
	pass


# ───────────────────────── 보이는 손 ─────────────────────────

## 녹화에는 운영체제의 마우스가 담기지 않아서 따로 그린다.
func _draw_hand() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 120
	add_child(layer)
	_hand = Control.new()
	_hand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Ui.full(_hand)
	_hand.modulate.a = 0.0
	layer.add_child(_hand)
	_hand.draw.connect(func() -> void:
		if _ring < 1.0:
			_hand.draw_arc(_spot, lerpf(8.0, 44.0, _ring), 0.0, TAU, 40, Color(Ui.STAR, 1.0 - _ring), 5.0, true)
		var arrow := PackedVector2Array()
		for point: Vector2 in [Vector2(0, 0), Vector2(0, 33), Vector2(8, 26), Vector2(13.5, 38), Vector2(19.5, 35), Vector2(14, 24), Vector2(24.5, 24)]:
			arrow.append(_spot + point)
		_hand.draw_colored_polygon(arrow, Ui.STAMP_PAPER)
		arrow.append(arrow[0])
		_hand.draw_polyline(arrow, Ui.INK, 2.5, true)
	)


func _glide(at: Vector2) -> void:
	var from := _spot
	var seconds := clampf(from.distance_to(at) / 1500.0, 0.22, 0.75)
	var spent := 0.0
	while spent < seconds:
		_idle = 0.0
		var part := smoothstep(0.0, 1.0, spent / seconds)
		var next := from.lerp(at, part) + Vector2(0, -sin(part * PI) * from.distance_to(at) * 0.05)
		_mouse(next, MOUSE_BUTTON_NONE, false, next - _spot)
		_spot = next
		spent += await _frame()
	_spot = at
	_mouse(at)


func _click(at: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	await _glide(at)
	await _wait(0.18)
	_ring = 0.0
	_idle = 0.0
	await super(at, button)


func _drag(from: Vector2, by: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	await _glide(from)
	_mouse(from, button, true)
	var spent := 0.0
	var seconds := clampf(by.length() / 420.0, 0.5, 1.8)
	while spent < seconds:
		var next := from + by * smoothstep(0.0, 1.0, minf(spent / seconds, 1.0))
		_mouse(next, MOUSE_BUTTON_NONE, false, next - _spot, 1 << (button - 1))
		_spot = next
		_idle = 0.0
		spent += await _frame()
	_mouse(from + by, button, false)
	_spot = from + by
	await get_tree().process_frame


## 펼쳐진 종이의 글을 읽을 만큼 기다린다.
func _read_page(least: float = 1.6, most: float = 7.0) -> void:
	var sheet: Node = _main.sheet()
	var letters := 0
	if sheet != null:
		for label: Node in sheet.find_children("*", "Label", true, false):
			if (label as Label).is_visible_in_tree():
				letters += (label as Label).text.length()
	await _wait(clampf(letters * READ, least, most))


# ───────────────────────── 이야기 ─────────────────────────

func _play() -> void:
	_session().save_store.delete_all()
	_main.show_opening()
	if "--only=play" in preload("res://src/dev/args.gd").list():       # 놀이 쪽만 고칠 때는 오프닝을 건너뛴다
		_main.view.jump(37.0)
	await _until(func() -> bool: return not _main.view.has_method("jump"), 60.0)
	await _wait(3.2)
	await _pick_hero()
	await _look_around()
	await _meet_chief()
	await _open_map()
	await _to_moon()
	await _on_the_moon()


# ───────────────────────── 뒤에 나오는 이야기 ─────────────────────────

func _story() -> void:
	_session().save_store.delete_all()
	_main.show_title()
	await _wait(0.6)
	await _begin()
	await _landed()
	await _lost_letter()
	await _chapter("둘이서 한 통", "한 사람은 단서만, 한 사람은 이웃만 봐요. 서로 말로 알려 줘요.")
	_main.enter_room({"heroes": ["haru", "kkomul"], "game": "pairmail", "seed": 21})
	await _wait(2.4)
	await _by_itself(62.0)
	await _chapter("화성의 뚝딱 공방", "부탁마다 푸는 길이 여럿이에요.")
	await _main_game("sol.mars", "workshop", 34.0)
	await _chapter("첫 편지가 돌아오는 날", "스물다섯 통을 모두 전한 뒤예요.")
	_main.show_title()
	await _wait(0.4)
	await _press("이어서 배달하기")
	await _until(func() -> bool: return _main._in_game and str(_main._view_kind).begins_with("surface"), 8.0)
	_move(Schema.EARTH, true, func(state: Dictionary) -> void:
		state["mail"] = _session().worlds.delivery_count()
		state["mark"] = "hands")
	await _landed()
	_main.open_homecoming()
	_lift()
	var story: Control = _main.sheet()
	_check(await _until(func() -> bool: return story.done(), 150.0), "봉투가 돌아오는 이야기가 끝까지 흐른다")
	await _wait(4.0)


## 검은 종이에 다음에 볼 것을 적는다. 그 뒤에서 장면을 바꾼다
var _black: ColorRect

func _chapter(title: String, words: String) -> void:
	if _black == null:
		var layer := CanvasLayer.new()
		layer.layer = 119
		add_child(layer)
		_black = Ui.full(ColorRect.new())
		_black.color = Ui.INK
		layer.add_child(_black)
	for child: Node in _black.get_children():
		child.queue_free()
	var middle := Ui.full(CenterContainer.new())
	_black.add_child(middle)
	var both := Ui.column(14)
	middle.add_child(both)
	for line: Label in [Ui.title(title, 72, Ui.PAPER), Ui.text(words, Ui.HEAD, Ui.PAPER)]:
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		both.add_child(line)
	_black.visible = true
	_main.close_sheet()
	await _wait(2.2)


func _lift() -> void:
	if _black != null:
		_black.visible = false


## 놀이를 스스로 하게 두고 본다
func _by_itself(seconds: float) -> void:
	var game: Control = _main.sheet()
	if not _check(game != null and game.has_method("start_play"), "놀이가 열린다"):
		return
	_lift()
	await _wait(5.0)
	game.auto = true
	game.start_play()
	await _until(func() -> bool: return game.phase == "result", seconds)
	await _wait(6.0 if game.phase == "result" else 0.5)


func _main_game(place: String, id: String, seconds: float) -> void:
	_main.show_title()
	await _wait(0.4)
	await _press("이어서 배달하기")
	await _until(func() -> bool: return _main._in_game and str(_main._view_kind).begins_with("surface"), 8.0)
	_move(place, true)
	await _landed()
	_main.view.play_game(1, 1, id)
	await _wait(1.4)
	await _by_itself(seconds)


## 편지에 남은 그림과 이야기로 받는 이를 짐작하고, 한 번 틀린 다음 제 주인을 찾는다
func _lost_letter() -> void:
	const HELD := "l07"
	var to: String = LostMail.of(HELD)["to"]
	await _chapter("주소가 지워진 편지", "남은 그림과 편지 속 이야기로 받는 이를 찾아요.")
	_move(Schema.EARTH, true, func(state: Dictionary) -> void:
		for place: String in ["sol.earth.moon", "sol.mars", "sol.venus", "sol.mercury", "sol.jupiter", "sol.jupiter.europa", "sol.saturn", "sol.saturn.titan", to]:
			var bond := Schema.new_bond()
			bond.merge({"greeted": range(_session().balance.native_count(place)), "plays": 1}, true)
			state["bonds"][place] = bond
			if place not in state["discovered"]:
				state["discovered"].append(place)
		state["mail"] = 8
		state["slips"] = ["neighbour", "lost"]
		state["lost"] = Schema.new_lost()
		state["lost"].merge({"held": HELD, "done": ["l01", "l02", "l03"], "shelf": 3}, true))
	await _landed()
	_main.open_lost("letter")
	await _wait(0.6)
	print("컷 %d" % (Engine.get_process_frames() - 60))          # 앞의 준비는 잘라 낸다(tools/film.sh)
	_lift()
	await _wait(8.0)
	await _tap_cell(_main.sheet()._cards["sol.saturn"])
	await _wait(3.0)
	await _tap_cell(_main.sheet()._cards[to])
	await _wait(3.4)
	await _press("지도에서 찾아가기")
	await _wait(2.6)
	for place: String in ["sol.saturn", to]:
		_move(place, true)
		await _landed()
		await _wait(1.0)
		_check(await _walk_to(_main.view.folk.way_of(0), 11.0, 30.0), "이웃 앞까지 걸어간다")
		await _wait(0.6)
		_main.view.talk_to(0)
		await _wait(1.4)
		await _press("지워진 봉투 보여 주기")
		await _wait(2.0)
		await _read_page(4.0, 6.0)
		if place == to:
			await _press("편지 읽어 주기")
			await _wait(1.0)
			await _read_page(5.0, 8.0)
			await _press("답장 받기")
			await _wait(1.0)
			await _read_page(5.0, 8.0)
			await _press("답장 챙기기")
			await _wait(1.0)
		_main.close_sheet()
		await _wait(0.6)
	_move(Schema.EARTH, true)
	await _landed()
	_check(await _walk_to(_main.view.world.rack_at.origin.normalized(), 8.0, 40.0), "우체국 옆 분류대까지 걸어간다")
	await _wait(0.4)
	await _key(KEY_F)
	await _wait(4.0)


func _pick_hero() -> void:
	await _press("집배원 고르기")
	await _wait(2.6)
	for _turn: int in range(4):
		await _key(KEY_RIGHT)
		await _wait(1.5)
	await _key(KEY_RIGHT)
	await _wait(2.0)
	var hero: String = _main.view._heroes[_main.view._index]["id"]
	await _press(Say.t("%s 함께 떠나기") % Korean.josa(_session().worlds.hero(hero)["name"], "와"))
	_check(await _until(func() -> bool: return _main._in_game and str(_main._view_kind).begins_with("surface"), 8.0), "지구에 내려선다")


func _look_around() -> void:
	var view: Node = _main.view
	await _until(func() -> bool: return not view._landing, 15.0)
	await _wait(3.6)
	await _hold(KEY_W, 1.3)
	await _key(KEY_SPACE)
	await _wait(1.0)
	await _drag(Vector2(980, 430), Vector2(330, 20), MOUSE_BUTTON_RIGHT)
	await _wait(0.6)
	await _drag(Vector2(1240, 440), Vector2(-330, -20), MOUSE_BUTTON_RIGHT)
	await _wait(0.6)
	await _click(_bare_ground(view))
	await _wait(1.6)


func _meet_chief() -> void:
	var view: Node = _main.view
	_check(await _walk_to(view.folk.way_of(0), 11.0, 24.0), "국장님 앞까지 간다")
	await _wait(1.4)
	await _key(KEY_F)
	await _wait(1.0)
	await _read_page(3.0, 6.0)
	# 국장님이 첫 편지를 건넨다. 지구의 놀이는 하지 않고 바로 떠난다
	await _press("첫 편지 받기")
	await _wait(1.4)
	await _read_page(5.0, 8.0)
	await _press("가방에 넣기")
	await _wait(1.2)
	await _read_page(2.4, 4.5)
	await _press("지도 펴고 떠나기")
	await _wait(2.8)


func _open_game() -> void:
	for child: Node in _main.sheet()._acts.get_children():
		if child is Button and child.has_meta("wait"):
			await _press((child as Button).text)
			await _wait(1.2)
			break
	if _check(_main.sheet() != null and _main.sheet().has_method("start_play"), "놀이가 열린다"):
		await _read_page(4.0, 6.5)
		await _press("시작하기")
		var game: Control = _main.sheet()
		_check(await _until(func() -> bool: return game.phase == "play", 5.0), "놀이가 시작된다")


## 떡방아: 고리가 겹치는 때에 Space. 사람처럼 조금씩 어긋난다.
func _mill_game() -> void:
	var game: Control = _main.sheet()
	var number := -1
	var off := 0.0
	while is_instance_valid(game) and game.phase == "play":
		if game._number != number:
			number = game._number
			off = absf(_dice.randfn(0.0, 0.035)) + (0.10 if number == 1 else 0.0)
		if game._hit == 0 and ((game._state == "fall" and game._fall - game._clock <= off) or game._state == "rest"):
			await _key(KEY_SPACE)
			continue
		await _frame()
	_check(is_instance_valid(game) and game._earned >= 1, "떡방아를 마친다")


func _after_game() -> void:
	var game: Control = _main.sheet()
	_check(await _until(func() -> bool: return game.phase == "result" and _find(game._home_words()) != null, 12.0), "결과가 나온다")
	await _wait(1.8)
	await _read_page(4.0, 6.5)
	await _press(game._home_words())
	await _wait(2.2)


## 지도를 펴고 우주 끝까지 멀어졌다가 돌아온다.
func _open_map() -> void:
	var view: Node = _main.view
	if not _check(_main._view_kind == "cosmos", "지도를 편다"):
		return
	for stop: int in range(1, 8):
		await _click(view.ruler._rows[stop].get_global_rect().get_center())
		await _wait(2.4)
	await _click(view.ruler._rows[0].get_global_rect().get_center())
	await _wait(2.6)


func _to_moon() -> void:
	const MOON := "sol.earth.moon"
	if _main.view.pick != MOON:
		await _click(_main.view.labels.screen_of(MOON))
		await _wait(1.0)
	await _press(_go_to(MOON))
	await _wait(1.0)
	var card: Control = _main.sheet()
	if _check(card != null and card.has_method("setup_card"), "행성 카드가 펼쳐진다"):
		await _read_page(5.0, 7.0)
		await _press(_go_to(MOON), card)
	_check(await _until(func() -> bool: return _state()["ship"]["mode"] == Schema.FLIGHT, 6.0), "달로 떠난다")
	await _wait(2.4)
	var flight: Node = _main.view.flight
	if flight != null:
		await _catch_letters(flight)
	_check(await _until(func() -> bool: return _state()["ship"]["mode"] == Schema.ORBIT, 90.0), "달에 닿는다")
	await _wait(2.4)
	await _hold(KEY_D, 1.0)
	await _wait(0.8)
	await _press(Say.t("%s에 내리기") % Say.named(_session().catalog.short_name(MOON)))


func _on_the_moon() -> void:
	_check(await _until(func() -> bool: return _main._view_kind == "surface:sol.earth.moon", 6.0), "달에 내린다")
	var view: Node = _main.view
	await _until(func() -> bool: return not view._landing, 15.0)
	await _wait(3.0)
	await _hold(KEY_W, 0.8)
	await _key(KEY_SPACE)
	await _wait(1.8)
	var post: Dictionary = _session().bond.delivery(_state())
	var who: int = view.folk.find(post["to_name"])
	_check(await _walk_to(view.folk.way_of(who), 11.0, 30.0), "받는 이 앞까지 걸어간다")
	await _wait(1.4)
	await _key(KEY_F)
	await _wait(1.2)
	var talk: Control = _main.sheet()
	await _read_page(3.4, 5.0)
	await _press("그림 그려 보이기", talk)
	await _wait(1.0)
	await _read_page(5.0, 7.5)
	await _press("이야기 나누기", talk)
	await _wait(1.0)
	await _read_page(3.0, 5.5)
	await _press("편지 건네기")
	await _wait(1.0)
	await _read_page(3.6, 7.0)
	await _press("답장 받기")
	await _wait(1.0)
	await _read_page(3.6, 7.0)
	await _press("답장 챙기기")
	await _wait(1.2)
	await _read_page(3.0, 5.0)
	await _press("토끼 두 마리")
	await _wait(1.0)
	await _read_page(3.0, 4.5)
	await _press("봉투 챙기기")
	await _wait(1.2)
	await _read_page(2.4, 4.5)
	await _open_game()
	await _mill_game()
	await _after_game()
	# 마을로 돌아와 이웃과 춤춘다
	await _walk_to(view.folk.way_of(who), 11.0, 12.0)
	await _wait(0.6)
	await _key(KEY_G)
	_check(await _until(func() -> bool: return view.floor_.lesson == "follow", 12.0), "이웃이 이곳의 춤을 보여 준다")
	await _wait(9.0)
	await _hold(KEY_S, 0.5)
	await _wait(3.0)
