extends Node
## 모든 놀이를 어려움 세 단계로 끝까지 스스로 해 본다.  godot --path . -- --games[=<이름,이름…>]
## 이름 자리에 abroad 를 적으면 외계행성에서 하는 놀이를, 이름난 행성을 돌며 한 번씩 모두 해 본다.
## 이름 자리에 demo 를 적으면 놀이마다 시범을 보다가 돌아와 시작해 본다.
## 이름 자리에 pairmail 을 적으면 '둘이서 한 통'을 스스로 한 번, 마우스로 한 번 끝까지 해 본다.
## 이름 자리에 duo 를 적으면 둘이 할 수 있는 놀이를 두 자리 모두 스스로 해 본다. team 은 한 화면에서 둘이 힘을 모으는 놀이다.
## 놀이마다 별을 몇 개 받았는지, 놀이 속 시간으로 몇 초 걸렸는지 적는다. 다시 하기와 도중에 그만두기도 한 번씩 해 본다.
## 운이 섞인 놀이(LUCK)는 잘해도 질 수 있다. 진 판은 통과에 넣지 않고 '짐'으로 따로 세며, 난이도는 tests/suites/test_games.gd 가 이길 확률로 잰다.

const Schema := preload("res://src/contracts/schema.gd")
const Exo := preload("res://src/catalog/exo_catalog.gd")
const ExoWorlds := preload("res://src/content/exo_worlds.gd")
const Games := preload("res://scenes/games/registry.gd")
const Duel := preload("res://src/content/duel.gd")
const Yard := preload("res://src/content/yard.gd")
const DriftSheet := preload("res://scenes/cosmos/drift_sheet.gd")
const RELAYS := ["gaiabh1", "cygx1", "sgra"]
const Leftovers := preload("res://src/dev/leftovers.gd")
const PlanetMap := preload("res://scenes/surface/planet_projection.gd")
const Say := preload("res://src/core/say.gd")
const LUCK := ["yut", "balloon"]
const TEAMS := ["lavafloor", "neol"]                 ## 겨루지 않고 힘을 모을 수도 있는 놀이
const PAIRS := ["starroad", "rps", "ddakji", "yut", "tops", "tug", "balloon", "moonjump", "lavafloor", "jegi", "tuho", "neol"]      ## 둘이 할 수 있는 놀이
const UNSEEN := 0.3             ## 주인공이 땅에 이보다 오래(초) 가려 있으면 실패
const LIMIT := 260.0            ## 놀이 속 시간으로 이만큼 지나도 안 끝나면 실패

var _main: Node
var _only: PackedStringArray = []
var _failed := 0
var _passed := 0
var _lost := 0
var watch := Callable()         ## 놀이가 돌아가는 동안 몇 장마다 부른다(겹침 검사가 쓴다). 있으면 끝나도 게임을 닫지 않는다
var _unseen := 0.0              ## 이번 판에서 주인공이 땅에 가려 있던 시간(초)
var _wrong := {}                ## 다른 말로 볼 때 남은 우리말과 잘린 글
var _seed := 0                  ## --seed=<번호>. 없으면 켤 때마다 다른 세계다. 실패한 세계를 다시 부를 수 있게 늘 적어 둔다
var _tiers := 3                 ## --tiers=1 이면 쉬운 것만. 여러 세계를 빨리 훑을 때 쓴다
var _again := 1                 ## --again=<수>. 고른 놀이를 되풀이하며 판마다 메모리를 적는다. 새는 것을 찾을 때 쓴다
var _hero := ""                ## --hero=haru 처럼 실패한 판의 집배원도 그대로 고를 수 있다


func setup(main: Node, argument: String) -> void:
	_main = main
	if "=" in argument:
		_only = argument.get_slice("=", 1).split(",")
	for word: String in preload("res://src/dev/args.gd").list():
		if word.begins_with("--seed="):
			var number := word.trim_prefix("--seed=")
			_seed = int(number) if number.is_valid_int() and int(number) > 0 else -1
		elif word.begins_with("--tiers="):
			var tiers := word.trim_prefix("--tiers=")
			_tiers = int(tiers) if tiers.is_valid_int() else -1
		elif word.begins_with("--hero="):
			_hero = word.trim_prefix("--hero=")
		elif word.begins_with("--again="):
			_again = maxi(int(word.trim_prefix("--again=")), 1)


static func _known(part: String) -> bool:
	if part in Games.GAMES or part in ["duo", "team", "demo", "pairmail", "race", "flag", "abroad"]:
		return true
	if part in ["duo1", "duo2", "duo3", "duo4", "demo1", "demo2", "demo3", "demo4", "demo5", "demo6"]:
		return true
	return (part.begins_with("demo_") and part.trim_prefix("demo_") in Games.GAMES) or (part.begins_with("duo_") and part.trim_prefix("duo_") in PAIRS)


func _ready() -> void:
	# 모니터가 꺼져 있으면 수직 동기가 초당 몇 장까지 느려져서, 검사할 때는 끄고 60장으로 묶는다
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 60
	await get_tree().create_timer(0.5).timeout
	for part: String in _only:
		if not _known(part):
			print("실패  모르는 놀이 '%s'" % part)
			_failed += 1
	if _seed < 0 or _tiers < 1 or _tiers > 3 or (_hero != "" and _hero not in _main.session.worlds.hero_ids()):
		print("실패  검사할 세계 번호나 집배원, 난이도가 잘못되었다")
		_failed += 1
	if _failed > 0:
		_done()
		return
	# 시험용 보관함이 지난 검사의 여행으로 차 있으면 새 여행이 열리지 않아, 멀쩡한 놀이가 모두 실패로 나온다
	_main.session.save_store.delete_all()
	Engine.time_scale = 4.0
	for id: String in Games.GAMES:
		if not _only.is_empty() and id not in _only:
			continue
		for tier: int in range(_tiers):
			for round_: int in range(_again):
				await _try(id, tier)
				if _again > 1:
					_weigh(id)
	for part: int in range(4):                                  # duo1 … duo4 로 나누어 함께 돌릴 수 있다
		if _only.is_empty() or "duo" in _only or "duo%d" % (part + 1) in _only:
			for number: int in range(part, PAIRS.size(), 4):
				for tier: int in range(3):
					await _try(PAIRS[number], tier, "", true)
	if _only.is_empty() or "team" in _only:
		for id: String in TEAMS:
			for tier: int in range(3):
				await _try(id, tier, "", true, true)
	for part: int in range(6):                                  # 시범은 오래 걸려서 demo1 … demo6 으로 나누어 함께 돌릴 수 있다
		if _only.is_empty() or "demo" in _only or "demo%d" % (part + 1) in _only:
			for number: int in range(part, Games.GAMES.size(), 6):
				await _demo(Games.GAMES.keys()[number])
	for id: String in Games.GAMES:                              # demo_jegi 처럼 하나만
		if "demo_" + id in _only:
			await _demo(id)
		if "duo_" + id in _only:                                # duo_jegi 도 마찬가지
			for tier: int in range(3):
				await _try(id, tier, "", true)
	if _only.is_empty() or "pairmail" in _only:                  # '같이 놀기'에만 있는, 둘이 한 통을 완성하는 놀이
		await _pairmail()
	if _only.is_empty() or "race" in _only:
		await _race()
	if _only.is_empty() or "flag" in _only:
		await _flag()
	if "abroad" in _only:
		var tried := {}
		for place: String in ExoWorlds.famous().keys() + Exo.ids().slice(0, 900):
			var id: String = _main.session.worlds.game(place)
			var key := "%s%s" % [id, Exo.traits(place)["method"] == 2 if id == "transit" else ""]
			if tried.has(key):
				continue
			tried[key] = true
			for tier: int in range(3):
				await _try(id, tier, place)
	Engine.time_scale = 1.0
	_done()


func _done() -> void:
	if _passed + _lost + _failed == 0:
		print("실패  검사한 판이 없다")
		_failed += 1
	print("놀이 검사 끝: 통과 %d, 짐 %d, 실패 %d" % [_passed, _lost, _failed])
	if watch.is_valid():
		queue_free()
		return
	get_tree().quit(1 if _failed > 0 else 0)


## 지금 쥐고 있는 것. 판을 거듭해도 물건과 마디의 수는 그대로여야 한다. 메모리는 편집기판에서만 재어진다
func _weigh(id: String) -> void:
	var of := func(what: Performance.Monitor) -> float: return Performance.get_monitor(what)
	print("쥔 것  %-14s 메모리 %.1f MB  물건 %d  자원 %d  마디 %d  고아 %d  그림 %.0f MB" % [id, of.call(Performance.MEMORY_STATIC) / 1048576.0,
			of.call(Performance.OBJECT_COUNT), of.call(Performance.OBJECT_RESOURCE_COUNT), of.call(Performance.OBJECT_NODE_COUNT),
			of.call(Performance.OBJECT_ORPHAN_NODE_COUNT), of.call(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])


func _try(id: String, tier: int, place: String = "", pair: bool = false, team: bool = false) -> void:
	if place.is_empty():
		place = _place_of(id, tier)
	_put(place, id != "slingshot")
	await _frames(8)
	var game := _open(id, place, tier)
	await _frames(20)
	var input_note := ""
	if pair:
		game.set_duo(true)
		await _frames(6)
		if tier == 1:
			# 이웃과 하기로 되돌렸다가 다시, 친구도 한 번 바꿔 본다. 바꿀 때마다 무대가 새로 차려져야 한다.
			game.set_duo(false)
			await _frames(6)
			game.set_duo(true)
			game._change_friend(1)
			await _frames(6)
		game.set_team(not team)
		await _frames(4)
		game.set_team(team)
		await _frames(6)
		if game.team != team:
			input_note += " 힘 모으기 고르기가 듣지 않음"
		_read_screen(game)
	if pair and tier == 1:
		input_note += await _two_hands(game)
	elif tier == 1:
		input_note = await _by_hand(game)      # 진짜 글쇠와 마우스 사건으로 시작해 본다
	else:
		game.start_play()
	game.auto = true
	var mashing := tier == 2 and not pair
	var seconds := await _until_result(game, mashing)
	var stars: int = game._earned if is_instance_valid(game) and game.phase == "result" else -1
	if id == "swingby" and stars >= 0:
		var last: String = game._planets[-1]["name"]
		if game._round != game._planets.size() - 1 or not game._head.text.contains(last):
			input_note += " 결과 그림이 마지막 행성(%s)과 달라짐" % last
	var pair_note := "  %s : %s, %s" % [game.seat_name(0), game.seat_name(1), "힘 모으기" if team else "이긴 자리 %d" % game._winner] if pair else ""
	var lost := stars == 1 and id in LUCK
	var good := (stars >= 2 or lost) and input_note.is_empty()
	var note := input_note
	if _unseen > UNSEEN:
		note += "  주인공이 땅에 가린 시간 %.2f초" % _unseen
		good = false
	if good and tier == 0:
		# 다시 하기 → 도중에 그만두기
		# 별 도장이 아직 찍히는 동안 누른다. 사라진 종이에 도장을 찍으려다 오류가 난 적이 있다
		while game._result == null:
			await get_tree().process_frame
		game.restart()
		await _frames(40)
		if game.phase not in ["ready", "play"] or game.time > 20.0:
			good = false
			note = " 다시 하기가 되지 않음(%s)" % game.phase
		game.close()
	else:
		if mashing and stars < 0:
			good = false
			note += " 두드리던 스페이스가 결과 종이의 단추를 눌렀음"
		elif mashing:
			await _frames(30)                       # 손을 쉰 다음에는 스페이스 한 번이 바로 들어야 한다
			await _space()
			await _frames(20)
			if is_instance_valid(game) and game.phase == "result" and _main.sheet() == game:
				good = false
				note += " 손을 쉰 다음에도 스페이스가 듣지 않음"
		await _frames(30)
		if is_instance_valid(game) and _main.sheet() == game:
			game.leave()
	await _frames(30)
	if _main.sheet() != null:
		good = false
		note += " 종이가 닫히지 않음"
	if good and lost:
		_lost += 1
	elif good:
		_passed += 1
	else:
		_failed += 1
	if Exo.has(place):
		note += "  (%s)" % Exo.official(place)
	note = pair_note + note
	print("%s  %-14s 어려움 %d  별 %d  %5.1f초%s" % [("짐  " if lost else "통과") if good else "실패", id, tier, stars, seconds, note])


## 둘이서 한 통. 한 판은 두 자리 모두 스스로, 한 판은 마우스로 우표와 이웃을 눌러서 끝까지 해 본다.
func _pairmail() -> void:
	for turn: int in range(2):
		_main.show_title()
		await _frames(30)
		var options := {"heroes": ["haru", "kkomul"], "game": "pairmail", "seed": 21 + turn}
		if _seed > 0:
			options["seed"] = _seed
			options["test_world"] = _seed
		_main.enter_room(options)
		await _frames(90)
		var game: Control = _main.sheet()
		var note := ""
		if game == null or game._id() != "pairmail":
			_failed += 1
			print("실패  pairmail 이 열리지 않음")
			continue
		print("둘이서 한 통  지정 %d  편지 %d  땅 %d  봉투 %d" % [_seed, game._seed, hash(game.stage.world._heights), hash([game.mail.cast, game.mail.letters])])
		if int(game._seed) != int(options["seed"]):
			note += " 요청한 편지 번호와 다름"
		_read_screen(game)
		if not game.team:
			note += " 힘을 모으는 놀이가 아님"
		if turn == 0:
			note += await _two_hands(game)
			game.auto = true
		else:
			game.start_play()
		var seconds := 0.0
		var frame := 0
		var jobs := {}
		while game.phase != "result" and seconds < LIMIT:
			await get_tree().process_frame
			seconds += get_process_delta_time()
			frame += 1
			if game.phase == "play" and game._step == "work":
				jobs[game.mail.round] = game.mail.sorter()
			if turn == 1 and game.phase == "play" and frame % 12 == 0:
				await _tap_mail(game)
			if frame % 20 == 0:
				_read_screen(game)
				if watch.is_valid():
					watch.call(game)
		await _frames(40)
		_read_screen(game)
		if game.phase != "result" or game.mail.round != 3 or not jobs.has(0) or jobs != {0: jobs[0], 1: 1 - jobs[0], 2: jobs[0]}:
			note += " 세 통을 끝내지 못함(%s, %d통째)" % [game.phase, game.mail.round + 1]
		elif turn == 1 and game.mail.slips != 0:
			note += " 바르게 눌렀는데 어긋남 %d번" % game.mail.slips
		var stars: int = game._earned
		var slips: int = game.mail.slips
		if turn == 0 and game.phase == "result":
			var before: RefCounted = game.mail
			if game._result == null:
				note += " 다시 하기 종이가 나오지 않음"
			else:
				game.restart()
				await _frames(60)
				if game.phase not in ["ready", "play"] or game.mail.round != 0:
					note += " 다시 하기가 되지 않음"
				if game.mail.first == before.first:
					note += " 다시 해도 분류 담당이 같음"
				if game.mail.letters == before.letters or game.mail.cast == before.cast:
					note += " 지난 봉투나 여섯 이웃이 그대로임"
				if not game.stage.hero.dancing().is_empty() or not game.stage.guest.dancing().is_empty():
					note += " 두 번째 판에 첫 판 춤이 남음"
		_passed += 1 if note.is_empty() else 0
		_failed += 0 if note.is_empty() else 1
		print("%s  pairmail  %s  별 %d  %5.1f초  어긋남 %d번%s" % ["통과" if note.is_empty() else "실패", ["스스로", "마우스로"][turn], stars, seconds, slips, note])
		game.close()
		await _frames(90)


## 지금 할 일 하나를 마우스로 누른다.
func _tap_mail(game: Control) -> void:
	var mail: RefCounted = game.mail
	if game._step != "work":
		return
	var sorter: Control = game._halves[mail.sorter()]
	if mail.ready_to_seal():
		for who: int in range(2):
			if not mail.halves[who]:
				var half: Control = game._halves[who]
				await _click_at(half.position + half.size * 0.5)
		return
	for line: Dictionary in sorter.lines():
		var want: String = mail.answer(line["key"])
		if mail.pasted.get(line["key"], "") != want:
			await _click_at(sorter.position + sorter.pick_rect(line, mail.drawer(line["key"]).find(want)).get_center())
			return
	if not mail.met and mail.set_out() and game._goals[mail.carrier()] == Vector2.INF:
		var who: int = mail.letter()["who"]
		await _click_at(game._bubble_rect(who).get_center() + Vector2(0, 100))


func _click_at(at: Vector2) -> void:
	var spot: Vector2 = _main.get_viewport().get_screen_transform() * at
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = spot
		event.global_position = spot
		Input.parse_input_event(event)
		await get_tree().process_frame


## 멀리 가기 시합 한 번을 처음부터 끝까지 두 자리 모두 스스로 해 본다.
func _race() -> void:
	_main.enter_room({"heroes": ["nabi", "dalgrak"], "rounds": 7, "seed": 4})
	await _frames(120)
	var room: Node = _main.view
	room.auto = true
	_main.sheet().auto = true
	var seconds := 0.0
	var kinds := {}
	while seconds < 1200.0:
		await get_tree().process_frame
		seconds += get_process_delta_time()
		var sheet: Control = _main.sheet()
		if sheet == null:
			continue
		if sheet.get_script() == room.RaceSheet:
			if sheet.phase == "over":
				break
		elif sheet.phase == "result" and sheet._result != null and not sheet.has_meta("told"):
			sheet.set_meta("told", true)
			kinds[sheet._id()] = true
			_read_screen(sheet)
			sheet.leave()
	var good: bool = room.race.over() and _main.sheet().get("phase") == "over"
	_passed += 1 if good else 0
	_failed += 0 if good else 1
	_read_screen(_main.sheet())
	print("%s  멀리 가기 시합 %d판, 놀이 %d가지, 칸 %s, %5.1f초" % ["통과" if good else "실패", room.race.played, kinds.size(), room.race.at, seconds])
	_main.sheet().close()
	await _frames(120)
	if not (_main.view is Node3D) or _main.view == room:
		_failed += 1
		print("실패  시합을 마치고 첫 화면으로 돌아오지 않음")


## 시범을 보다가 아무 글쇠나 눌러 돌아온 다음, 처음부터 제대로 시작되는지 본다. 시범은 기록을 남기지 않아야 한다.
func _demo(id: String) -> void:
	var place := _place_of(id, 0)
	_put(place, id != "slingshot")
	await _frames(8)
	if id == "swingby":
		DriftSheet.play_swingby(_main, 0)                       # 떠돌 때 여는 진짜 길로 연다. 시범을 보고 돌아오는 것까지 이어져 있어야 한다
	var game: Control = _main.sheet() if id == "swingby" else _open(id, place, 0)
	await _frames(20)
	var before: String = JSON.stringify(_main.session.state()["bonds"])
	var note := ""
	for stop: float in [1.2, 5.0]:
		game.show_how()
		await get_tree().create_timer(stop).timeout
		_read_screen(game)
		if not game.demo or game.phase not in ["ready", "play", "result"]:
			note += " 시범이 돌아가지 않음(%s)" % game.phase
		_key(KEY_ENTER, true)
		await _frames(2)
		_key(KEY_ENTER, false)
		await get_tree().create_timer(1.6).timeout              # 가벼운 화면은 장면이 아주 빨리 지나가서 장면 수로는 셀 수 없다
		await _frames(20)
		var next: Control = _main.sheet()
		if next == null or next == game or next.get("phase") != "intro" or next.demo:
			note += " %.1f초 보고 돌아오지 않음(%s)" % [stop, "종이 없음" if next == null else "%s %s" % [next.get("phase"), next == game]]
			break
		game = next
	if note.is_empty():
		game.start_play()
		await get_tree().create_timer(0.8).timeout
		await _frames(20)
		if game.phase not in ["ready", "play"] or game.auto or game.demo:
			note += " 시범 다음에 시작되지 않음(%s)" % game.phase
	if JSON.stringify(_main.session.state()["bonds"]) != before:
		note += " 시범이 기록을 바꿈"
	if _main.sheet() != null and _main.sheet().has_method("leave"):
		_main.sheet().leave()
	await _frames(40)
	_passed += 1 if note.is_empty() else 0
	_failed += 0 if note.is_empty() else 1
	print("%s  %s 시범%s" % ["통과" if note.is_empty() else "실패", id, note])


## 한 컴퓨터에서 번갈아 하는 행성 깃발 대결. 왼쪽은 놀이를 이기고, 오른쪽은 인사만 한다.
func _flag() -> void:
	_main.show_title()
	await _frames(60)
	_main.start_duel({"planets": 2, "seats": [0, 1], "heroes": ["bori", "kkomul"], "seed": 5, "wheel": true})
	await _frames(60)
	var run: Node = _main.duel
	var good := true
	var least: Array = []
	for number: int in range(2):
		_read_screen(_main.sheet())
		_main.sheet()._arrive()
		await _frames(10)
		_read_screen(_main.sheet())
		_main.sheet()._wheel.spin()
		await get_tree().create_timer(3.8).timeout
		_read_screen(_main.sheet())
		var asker: int = run.rules.asker
		run.choose("dare", run.rules.most(), asker)
		await _frames(10)
		_read_screen(_main.sheet())
		run.choose("answer", 1 - number, 1 - asker)      # 첫 도전장은 받고, 다음 것은 받지 않는다
		await _frames(10)
		good = good and run.rules.settled() and run.rules.taken() == (number == 0)
		least.append(run.rules.gain(0))
		for who: int in range(2):
			_read_screen(_main.sheet())
			run.set_out()
			var place: String = run.rules.places[number]
			var waited := 0.0
			while waited < 60.0 and not run.clock:
				await get_tree().process_frame
				waited += get_process_delta_time()
			var view: Node = _main.view
			good = good and run.clock and run.me == who and _main.session.hero_id() == run.heroes[who] and run.rules.points[who] == 0
			for index: int in range(3):
				_main.session.dispatch({"type": "GREET", "place_id": place, "neighbour_id": index})
			if who == 0:
				view.play_game(0)
				var game: Control = _main.sheet()
				game.auto = true
				game.start_play()
				while waited < 300.0 and is_instance_valid(game) and game.phase != "result":
					await get_tree().process_frame
					waited += get_process_delta_time()
				await _frames(200)
				if is_instance_valid(game) and _main.sheet() == game:
					game.leave()
				await _frames(200)
				if run.phase == "run":
					for number_: int in range(3, 6):
						_main.session.dispatch({"type": "GREET", "place_id": place, "neighbour_id": number_})
			print("      깃발 대결 %d번째 행성 %s, %s %d점" % [number + 1, place, run.heroes[who], run.rules.points[who]])
			if run.phase == "run":
				run.left = 0.05
			await _frames(200)
	good = good and run.rules.over() and run.rules.winners() == [0] and run.rules.score[0] == least[0] + least[1] and run.rules.score[1] == Duel.BRAVE
	_read_screen(_main.sheet())
	_passed += 1 if good else 0
	_failed += 0 if good else 1
	print("%s  행성 깃발 대결 %s, 깃발 %s, 이긴 자리 %s" % ["통과" if good else "실패", run.rules.flags, run.rules.score, run.rules.winners()])
	_main.leave_duel()
	await _frames(200)
	if _main.duel != null:
		_failed += 1
		print("실패  대결을 마치고 첫 화면으로 돌아오지 않음")


func _place_of(id: String, tier: int) -> String:
	if id == "starroad":
		return ["sol.earth.moon", "sol.mars", "sol.jupiter"][tier]       # 가볍게, 조금 가볍게, 무겁게 뛰는 곳
	if id in Yard.LIST:
		return ["sol.earth", "sol.earth.moon", "sol.pluto"][tier]       # 보통, 약한 중력, 아주 약한 중력
	for place: String in _main.session.worlds.world_ids():
		if id in _main.session.worlds.games(place):
			return place
	for place: String in ExoWorlds.famous():
		if _main.session.worlds.game(place) == id:
			return place
	return ["sol.earth", "sol.saturn.titan", "trappist1.e"][tier] if id == "swingby" else RELAYS[tier]


func _open(id: String, place: String, tier: int) -> Control:
	if id in ["slingshot", "swingby"]:
		if id == "slingshot" and _main.view.has_method("play_slingshot"):
			_main.view.play_slingshot(tier)
		else:
			var made := Games.create(id)
			made.setup_game(_main, {"place": place, "hero": _main.session.hero_id(), "tier": tier})
			made.finished.connect(func(_stars: int) -> void: _main.close_sheet())
			_main.open_sheet(made)
	elif id == "starroad":
		_main.view.open_road(tier)
	elif id in Yard.LIST:
		_main.view.play_yard(id, tier)
	else:
		_main.view.play_game(tier % maxi(_main.session.worlds.neighbours(place, _main.session.hero_id()).size(), 1), tier, id)
	return _main.sheet()


## 시작 단추를 Enter 로 누르고, 놀이가 시작되면 화살표와 마우스가 놀이까지 닿는지 본다.
func _by_hand(game: Control) -> String:
	_key(KEY_ENTER, true)
	await _frames(2)
	_key(KEY_ENTER, false)
	var waited := 0
	while game.phase != "play" and waited < 240:
		await get_tree().process_frame
		waited += 1
	if game.phase != "play":
		return " Enter 로 시작되지 않음(%s)" % game.phase
	_key(KEY_A, true)
	await _frames(2)
	var heard: bool = game.held.has("left")
	_key(KEY_A, false)
	await _frames(2)
	if not heard or game.held.has("left"):
		return " 글쇠가 놀이에 닿지 않음"
	var seen := [0]
	var count := func(event: InputEvent) -> void:
		if event is InputEventMouseMotion:
			seen[0] += 1
	game.gui_input.connect(count)
	var move := InputEventMouseMotion.new()
	move.position = get_viewport().get_visible_rect().size * 0.5 * get_viewport().get_screen_transform().get_scale()
	move.global_position = move.position
	Input.parse_input_event(move)
	await _frames(3)
	game.gui_input.disconnect(count)
	return "" if seen[0] > 0 else " 마우스가 놀이에 닿지 않음"


## 두 자리의 글쇠가 저마다 제 자리에만 닿는지 본다.
func _two_hands(game: Control) -> String:
	game.start_play()
	var waited := 0
	while game.phase != "play" and waited < 240:
		await get_tree().process_frame
		waited += 1
	for pair: Array in [[KEY_A, 0, "left"], [KEY_LEFT, 1, "left"], [KEY_S, 0, "down"], [KEY_DOWN, 1, "down"]]:
		_key(pair[0], true)
		await _frames(2)
		var heard: bool = game.held_by[pair[1]].has(pair[2]) and not game.held_by[1 - int(pair[1])].has(pair[2])
		_key(pair[0], false)
		await _frames(2)
		if not heard or game.held_by[pair[1]].has(pair[2]):
			return " 글쇠 %d 이(가) 제 자리에 닿지 않음" % pair[0]
	return ""


static func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)


func _until_result(game: Control, mashing: bool = false) -> float:
	var seconds := 0.0
	var frame := 0
	_unseen = 0.0
	while game.phase != "result" and seconds < LIMIT:
		await get_tree().process_frame
		seconds += get_process_delta_time()
		frame += 1
		if game.phase == "play" and _behind_ground(game):
			_unseen += get_process_delta_time()
		if frame % 20 == 0:
			_read_screen(game)
			if watch.is_valid():
				watch.call(game)
	if mashing:
		await _mash(game)
		if not is_instance_valid(game) or game.phase != "result":
			return seconds
	await _frames(30)
	_read_screen(game)
	return seconds


## 놀이하던 빠르기로 스페이스를 계속 두드린다. 결과 종이가 나온 다음에도 2초쯤 더 두드린다.
func _mash(game: Control) -> void:
	var fast := Engine.time_scale
	Engine.time_scale = 1.0                         # 손이 쉬는 시간을 재는 일이라 제 빠르기로 본다
	var after := 0
	while after < 16 and is_instance_valid(game) and game.phase == "result":
		await _space()
		after += int(is_instance_valid(game) and game._result != null)
	Engine.time_scale = fast


func _space() -> void:
	for down: bool in [true, false]:
		var key := InputEventKey.new()
		key.keycode = KEY_SPACE
		key.physical_keycode = KEY_SPACE
		key.pressed = down
		Input.parse_input_event(key)
		await get_tree().create_timer(0.06).timeout


## 카메라와 주인공(굴렁쇠도) 사이를 솟은 땅이 가로막고 있는지. 내리막에서 길 너머로 사람이 숨은 적이 있다.
func _behind_ground(game: Control) -> bool:
	if game.stage == null or not is_instance_valid(game.stage.hero) or game.stage.world == null:
		return false
	var world: Node3D = game.stage.world
	var eye := world.to_local(game.stage.camera.global_position)
	var marks: Array = [game.stage.hero.global_transform * Vector3(0, 0.9, 0)]
	if "_hoop" in game and is_instance_valid(game._hoop):
		marks.append(game._hoop.global_transform * Vector3(0, game.WHEEL, 0))
	for mark: Vector3 in marks:
		if not game.stage.camera.is_position_in_frustum(mark):
			continue                                # 차례를 마치고 카메라 뒤에서 기다리는 사람은 세지 않는다
		var spot := world.to_local(mark)
		for step: int in range(1, 8):
			var at := eye.lerp(spot, step / 8.0)
			var flat := PlanetMap.from_sphere(at.normalized())
			if at.length() < PlanetMap.radius + world.foot_at(flat.x, flat.y):
				return true
	return false


## 우리말이 아닌 말로 돌릴 때: 화면에 남은 우리말과 잘린 글을 놀이마다 한 번씩 적는다.
func _read_screen(game: Control) -> void:
	if Say.tongue == "ko":
		return
	for words: String in Leftovers.find(_main) + Leftovers.spilled(game):
		if not _wrong.has(words):
			_wrong[words] = true
			_failed += 1
			print("실패  글: %s" % words)


func _frames(count: int) -> void:
	for _number: int in range(count):
		await get_tree().process_frame


## 규칙을 건너뛰고 그 자리에 세운다(검사 전용).
func _put(place: String, on_ground: bool) -> void:
	if not _main._in_game:
		if not _main.start_new(_main.session.worlds.hero_ids().pick_random() if _hero.is_empty() else _hero):
			print("실패  검사할 여행을 열지 못함")
			_failed += 1
		if _seed > 0:
			_main.session.begin(_seed, _main.session.hero_id())
		print("세계 번호 %d  집배원 %s" % [int(_main.session.state()["world_seed"]), _main.session.hero_id()])
	var state: Dictionary = _main.session.state()
	if state["ship"]["body_id"] == place and (state["ship"]["mode"] == Schema.SURFACE) == on_ground:
		return
	state["ship"]["body_id"] = place
	state["ship"]["mode"] = Schema.ORBIT
	state["ship"]["destination_id"] = null
	state["ship"]["origin_id"] = null
	state["ship"]["travel_ticks_remaining"] = 0
	state["ship"]["travel_ticks_total"] = 0
	if place not in state["discovered"]:
		state["discovered"].append(place)
	if not _main.session.router.restore(state):
		push_error("검사용 상태가 올바르지 않습니다: %s" % _main.session.game.last_error)
	if on_ground:
		_main.session.dispatch({"type": "LAND", "body_id": place})
