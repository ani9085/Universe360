extends RefCounted
## 놀이의 규칙: 윷놀이의 길과 잡기·업기, 놀이마다 화면 설명이 갖추어졌는지.

const Say := preload("res://src/core/say.gd")
const Yut := preload("res://src/content/yut_rules.gd")
const Registry := preload("res://scenes/games/registry.gd")
const Worlds := preload("res://src/content/worlds.gd")
const Balloon := preload("res://scenes/games/balloon_game.gd")
const Loom := preload("res://scenes/games/loom_game.gd")
const Sisters := preload("res://scenes/games/sisters_game.gd")
const Starlight := preload("res://src/content/starlight.gd")


static func run(t: RefCounted) -> void:
	t.suite("games")
	_yut(t)
	_registry(t)
	_pressed(t)
	_thumbs(t)
	_odds(t)
	_threads(t)
	_swaps(t)
	_again(t)
	_kept_stars(t)
	_rope(t)
	_drum(t)
	_faces_beside_board(t)
	_bells(t)
	_mortar(t)
	_caps(t)


## 얼굴만 아니라 투구 가장자리까지 화면에 남는다. 몸 둘레는 걸을 때와 같은 크기로 잰다.
static func _caps(t: RefCounted) -> void:
	t.suite("games — 태블릿과 카메라 구멍을 비킨 투구")
	const Device := preload("res://src/ui/touch.gd")
	const Footprint := preload("res://scenes/common/footprint.gd")
	var before := [Device.on, Device.side]
	Device.on = true
	var game := preload("res://scenes/games/game_sheet.gd").new()
	game._by_board = true
	game.board = Control.new()
	game.add_child(game.board)
	game.board.size = game.board_size
	var radius: float = Footprint.BODY.max()
	for area: Vector2 in [Vector2(1920, 864), Vector2(1920, 960), Vector2(1920, 1080), Vector2(1920, 1200), Vector2(1920, 1440), Vector2(1920, 1728), Vector2(2560, 1080)]:
		game.size = area
		for side: float in [0.0, 82.0, 128.0]:
			Device.side = side
			var edge := game._beside_board()
			var eye := game._seated_eye(40.0)
			var view := Transform3D(Basis.IDENTITY, eye).looking_at(Vector3(0, 5.2, 0)).affine_inverse()
			var margin := INF
			for step: int in range(32):
				var ring := Vector2.from_angle(TAU * step / 32.0) * radius
				for high: float in [3.5, 4.7, 6.1]:
					var head := view * Vector3(game.SEAT_X + ring.x, high, -1.0 + ring.y)
					var x := area.x * 0.5 - head.x * area.y * 0.5 / (-head.z * tan(deg_to_rad(20.0)))
					margin = minf(margin, minf(x - side, edge - x))
			t.ok(margin > 0.0, "화면 %s 양옆 %.0f점씩 가려도 투구까지 보인다. 남은 폭 %.1f점" % [area, side, margin])
			game._fit_board()
			var paper := Rect2(game.board.position, game.board.size * game.board.scale).grow(30.0)
			t.ok(game.board.scale.x >= 0.9 and paper.position.x >= side and paper.end.x <= area.x - side and paper.position.y >= game.PIPS and paper.end.y <= area.y, "화면 %s 양옆 %.0f점씩 가려도 놀이판과 가장자리가 다 보이고 원래 크기의 90%% 이상이다" % [area, side])
	game.free()
	Device.on = before[0]
	Device.side = before[1]


static func _mortar(t: RefCounted) -> void:
	t.suite("games — 달방아의 금빛 고리는 찰떡일 때만 보여요")
	var mill := preload("res://scenes/games/mill_game.gd").new()
	mill._fall = 1.3
	for level: int in range(3):
		mill.tier = level
		for slow: bool in [false, true]:
			mill.easy = slow
			var window := mill._window(1)
			mill._hit = 0
			for state: String in ["fall", "rest"]:
				mill._state = state
				for gap: float in [0.0, 0.5 * window, window + 0.01, 0.25]:
					mill._clock = mill._fall - gap if state == "fall" else gap
					t.eq(mill._gold_ring(), gap <= window, "누르면 찰떡일 때만 빛난다 %s %.2f" % [state, gap])
			for mark: int in [-1, 1, 2]:
				mill._hit = mark
				for state: String in ["fall", "rest"]:
					mill._state = state
					mill._clock = mill._fall - 0.03 if state == "fall" else 0.03
					t.eq(mill._gold_ring(), mark == 2, "이미 끝난 박의 표시가 판정과 맞다 %d" % mark)
	mill.free()


## 트라피스트-1. 눌러도 되는 순간이라는 글은 실제로 점수를 얻을 때만 보여 준다.
static func _bells(t: RefCounted) -> void:
	t.suite("games — 일곱 행성 연주의 종과 열 칸")
	var game := preload("res://scenes/games/orbits_game.gd").new()
	game._pips = Control.new()
	game.add_child(game._pips)
	game.phase = "play"
	var p := {"start": 1.4, "period": 2.5, "rung": -9.0, "glow": 0.0, "judged": 0, "pitch": 0.0, "radius": 50.0, "reply": ""}
	game._planets = [p]
	for easy: bool in [false, true]:
		game.easy = easy
		for turn: int in [0, 4, 13]:
			p["judged"] = turn
			for offset: float in [-1.0, -0.3, -0.28, -0.2, -0.1, 0.0, 0.12, 0.21, 0.26, 0.32]:
				var hit := game._crossing(p, turn)
				game.time = hit + offset
				var valid := absf(game.time - hit) <= (0.21 * 1.4 if easy else 0.21)
				t.eq(game._bell_words(p) == Say.t("지금 울려요"), valid, "울리라는 글과 판정이 일치한다 %s %d %.2f" % [easy, turn, offset])
	p["judged"] = 14
	game.time = 34.0
	t.ok(game._bell_words(p) != Say.t("지금 울려요"), "마지막 종을 치고 나면 더 누르라고 하지 않는다")
	game._all = 14
	game._score = 14.0
	game._marks_now = [2, 2, 2, 2, 2, 2, 2, 2, 2]
	game.time = 34.45
	game.play(0.016)
	t.eq(game._marks_now, [2, 2, 2, 2, 2, 2, 2, 2, 2, 2], "34초 전에 마지막 종까지 맞혀도 열 번째 칸에 별을 찍는다")
	game._marks_now = []
	game.play(0.016)
	t.eq(game._marks_now, [2, 2, 2, 2, 2, 2, 2, 2, 2, 2], "늦게 한꺼번에 그려도 열 칸만 채운다")
	p["pitch"] = 220.0
	game.press("1")
	t.eq(game._score, 14.0, "그 행성의 마지막 종을 친 뒤 한 번 더 눌러도 뺏지 않는다")
	p["judged"] = 0
	game.time = 0.3
	game.press("1")
	t.eq(game._bell_words(p), Say.t("조금 일렀어요"), "처음 울릴 때를 잘못 짚으면 일렀다고 알려 준다")
	t.eq(game._score, 14.0, "끼어들기 전에는 점수를 빼지 않는다")
	game.free()


## 판을 넓힌 터치 기기와 가로로 긴 창에서도 양옆 인형의 머리를 덮지 않는다.
static func _faces_beside_board(t: RefCounted) -> void:
	t.suite("games — 판 양옆 얼굴과 화면 비율")
	var game := preload("res://scenes/games/game_sheet.gd").new()
	for area: Vector2 in [Vector2(1920, 864), Vector2(1920, 1080), Vector2(1920, 1200), Vector2(1920, 1440), Vector2(2560, 1080)]:
		game.size = area
		for edge: float in [game._beside_board(), (area.x - game.board_size.x - 60.0) * 0.5]:
			var eye := game._board_eye(area, edge, 40.0)
			var camera := Transform3D(Basis.IDENTITY, eye).looking_at(Vector3(0, 5.2, 0))
			for side: int in [-1, 1]:
				var shown := true
				for high: float in [2.5, 7.0]:
					var head := camera.affine_inverse() * Vector3(15.7 * side, high, -1.0)
					var dots := area.y * 0.5 / (-head.z * tan(deg_to_rad(20.0)))
					var x := area.x * 0.5 - absf(head.x) * dots
					shown = shown and x > dots * 1.8 and x + dots * 1.8 < edge
				t.ok(shown, "판 양옆에 얼굴이 다 보인다 %s, 여백 %.0f, 자리 %d" % [area, edge, side])
	game.free()


static func _drum(t: RefCounted) -> void:
	t.suite("games — 줄다리기의 북소리와 건너편 손")
	const Tug := preload("res://scenes/games/tug_game.gd")
	var game := Tug.new()
	game._state = "pull"
	game._clock = 200.0
	game._beat = 0.66
	game._write_notes()
	t.eq(game._bars, 18, "혼자 북에 맞춰 당기는 시간은 같다")
	game.duo = true
	game.here = [true, false]
	for tier: int in range(3):
		for easy: bool in [false, true]:
			game._bars = 0
			game._notes = []
			game._written = 0.0
			game.tier = tier
			game._beat = [0.66, 0.60, 0.54][tier] * (1.12 if easy else 1.0)
			game._write_notes()
			var last: float = game._notes.back()["at"] + Tug.LANE / Tug.SPEED + 0.2 + 0.9 + 1.9
			t.ok(last <= 24.0 and game._notes.size() >= 12, "팽팽한 두 사람도 북을 열두 번 이상 치고 24초 안에 한 판이 끝난다 %.1f초" % last)
	var good := {"pull": 0.10, "heave": 1.0, "round": 0, "beat": 0}
	game.do_deed(1, good)
	t.eq(game._notes[0]["state"], ["", "hit"], "오른쪽이 맞히면 왼쪽 화면에도 오른쪽 북만 사라진다")
	t.ok(is_equal_approx(game._pull, -0.10), "상대가 한 번 당긴 만큼 움직인다")
	game.do_deed(1, good)
	t.ok(is_equal_approx(game._pull, -0.10), "같은 손이 같은 북을 다시 맞혀도 한 번만 당긴다")
	game._notes[1]["state"][1] = "miss"
	game.do_deed(1, {"round": 0, "beat": 1, "pull": 0.05, "heave": 0.6})
	t.eq(game._notes[1]["state"], ["", "near"], "늦게 와도 원래 맞힌 북에 그린다")
	game._state = "over"
	var old: float = game._pull
	game.do_deed(1, {"round": 0, "beat": 2, "pull": 0.10, "heave": 1.0})
	t.eq(game._pull, old, "끝나서 인사할 때 줄을 다시 당기지 않는다")
	t.ok(not game.can_take(0, {"round": 1, "pull": 0.10, "heave": 1.0}), "다음 판의 첫 박은 인사가 끝나고 받는다")
	game._own = 1
	game._state = "pull"
	game._pull = 0.0
	game.do_deed(1, good)
	t.eq(game._pull, 0.0, "지난 판의 마지막 박이 새 판을 당기지 않는다")
	game.free()


static func _rope(t: RefCounted) -> void:
	t.suite("games — 줄다리기에서 손으로 당기기")
	const Figure := preload("res://scenes/characters/figure.gd")
	const Tug := preload("res://scenes/games/tug_game.gd")
	var root: Node = (Engine.get_main_loop() as SceneTree).root
	for look: Array in [["haru", 3.5], ["bori", 3.5], ["nabi", 3.5], ["kkomul", 3.5], ["dalgrak", 3.5], ["wolfpup", 3.5], ["wolfpup", 3.01], ["wolfpup", 3.71]]:
		var one: Node3D = Figure.new().setup(look[0], {"size": look[1], "seed": 0.3})
		root.add_child(one)
		var closest := INF
		var reach := INF
		var missed := 0.0
		for way: float in [-1.0, 1.0]:
			one.position = Vector3(4.6 * way, 0, Tug._lane(one))
			closest = minf(closest, absf(one.position.z))
			one.rotation.y = way * PI / 2.0
			for strain: float in [0.5, 0.62, 1.12]:
				for frame: int in range(30):
					Tug._lean(one, strain)
					one._process(1.0 / 60.0)
				var hand: Vector3 = one.hand_point(way < 0.0)
				reach = minf(reach, -way * (hand.x - one.position.x))
				missed = maxf(missed, Vector2(hand.y - Tug.ROPE, hand.z).length())
		t.ok(closest >= 1.2, "%s, 줄을 몸 옆에 둔다. %.2f m" % [look[0], closest])
		t.ok(reach >= 0.1, "%s, 손을 앞으로 뻗는다. %.2f m" % [look[0], reach])
		t.ok(missed <= 0.53, "%s의 손이 줄에 닿는다. 손과 줄 중심 %.2f m" % [look[0], missed])
		one.free()


## 다시 하기. 판을 차릴 때 벌써 어느 쪽부터 시작하는지 알아야 한다.
class Rematch extends "res://scenes/games/game_sheet.gd":
	var prepared: Array = []

	func prepare() -> void:
		prepared.append([_bout, first, _inbox.size()])

	func start_play() -> void:
		phase = "ready"


class SmallStage extends Node3D:
	const Figure := preload("res://scenes/characters/figure.gd")
	var hero := Figure.new().setup("haru")
	var guest := Figure.new().setup("kkomul")

	func _init() -> void:
		add_child(hero)
		add_child(guest)

	func seat_host(_at: Vector2) -> void:
		pass

	func reset() -> void:
		pass


class Waiting extends RefCounted:
	var ready_key := 1
	var sent: Array = []
	var begun: Array = []

	func tell_ready(number: int) -> void:
		sent.append(number)

	func turn_to(number: int) -> void:
		begun.append(number)


## 끝까지 한 판의 별은 다시 하기를 눌렀다가 그만두어도 남는다. 여러 판을 하면 가장 많이 딴 별을 가져간다.
static func _kept_stars(t: RefCounted) -> void:
	t.suite("games — 다시 하다 그만두어도 남는 별")
	for case: Array in [
		# [끝낸 판들의 별, 마지막에 그만둔 모양, 가져가는 별]
		[[], "quit", -1], [[2], "leave", 2], [[2], "shut", 2], [[1], "quit", 1],
		[[3, 1], "leave", 3], [[1, 3], "shut", 3], [[3, 1], "quit", 3], [[0], "quit", 0],
	]:
		var game := Rematch.new()
		game.stage = SmallStage.new()
		game.add_child(game.stage)
		game._pips = Control.new()
		game.add_child(game._pips)
		game.phase = "play"
		var told: Array = []
		game.finished.connect(func(stars: int) -> void: told.append(stars))
		var rounds: Array = case[0]
		for number: int in range(rounds.size()):
			game.phase = "result"
			game._earned = rounds[number]
			if number < rounds.size() - 1 or case[1] == "quit":
				game.restart()
		if case[1] == "leave":
			game.leave()
		else:
			game.close()
		t.eq(told, [case[2]], "%s 별을 딴 뒤 %s" % [rounds, {"quit": "새 판을 그만두면", "leave": "돌아가기를 누르면", "shut": "결과 종이를 닫으면"}[case[1]]])
		game.free()


static func _again(t: RefCounted) -> void:
	t.suite("games — 다시 하기")
	for linked: bool in [false, true]:
		var game := Rematch.new()
		game.duo = true
		game.stage = SmallStage.new()
		game.add_child(game.stage)
		game._pips = Control.new()
		game.add_child(game._pips)
		game._info = {"duo": {}}
		var pal := Waiting.new()
		if linked:
			game._pal = pal
		game.prepare()
		for number: int in [2, 3]:
			game.phase = "result"
			game.stage.hero.dance("haru")
			game.stage.guest.dance("kkomul")
			game.stage.hero.cheer()
			game.stage.guest.feel("wow", 2.6)
			if linked:
				game.hear(1, {"n": 2})     # 이미 끝난 판의 늦은 걸음
			game.restart()
			game.restart()              # 두 손으로 누른다
			if linked:
				t.eq(game.prepared.size(), number - 1, "친구를 기다리는 동안 다음 판은 아직 차리지 않는다")
				t.eq(pal.sent, range(2, number + 1), "다시 하기를 겹쳐 눌러도 같은 판을 기다린다")
				pal.ready_key = number
				game._on_friend_set()
				t.eq(pal.begun, pal.sent, "두 쪽이 같은 번호로 시작한다")
			t.eq(game.prepared.size(), number, "한꺼번에 눌러도 한 번만 시작한다")
			t.eq(game.prepared.back(), [number, (number + 1) % 2, 0], "새 판을 차리기 전에 순서와 번호가 바뀌고 지난 걸음을 버린다")
			t.eq([game.stage.hero.dancing(), game.stage.guest.dancing()], ["", ""], "앞 판의 춤이 새 판에 남지 않는다")
			t.ok(not game.stage.hero.is_hopping() and game.stage.guest.feeling().is_empty(), "지난 판의 뜀과 표정도 내려놓는다")
		game._pal = null
		game.free()


## 별빛 베 짜기의 본보기: 실이 하나씩, 왼쪽부터, 볼 시간 안에 당겨진다
static func _threads(t: RefCounted) -> void:
	for bolt: Array in Loom.BOLTS:
		for look: float in [3.0, 3.6, 4.2]:
			var beats := Starlight.beats(bolt[1], 0.35, look - 0.9)
			t.eq(beats.size(), (bolt[1] as Array).size(), "%s: 실마다 한 번씩 당긴다" % bolt[0])
			for index: int in range(1, beats.size()):
				t.ok(float(beats[index]) - float(beats[index - 1]) >= Starlight.PULL, "%s %d번 실: 앞의 실이 다 들어간 뒤에 당긴다" % [bolt[0], index])
			t.ok(float(beats[-1]) + Starlight.PULL * 0.5 <= look, "%s: 볼 시간 %.1f초 안에 마지막 실까지 나온다(%.2f초)" % [bolt[0], look, beats[-1]])
	t.eq(Loom.BOLTS[0][1], Starlight.HYDROGEN, "첫 천은 첫인사에서 본 천과 같은 네 줄이다")


## 일곱 자매: 놓친 다음에 되감는 곳은 그 아이가 마지막으로 자리를 바꾼 때다
static func _swaps(t: RefCounted) -> void:
	t.eq(Sisters.last_move([[0, 1], [2, 3], [1, 2]], 2), 2, "마지막 자리바꿈에 있었다")
	t.eq(Sisters.last_move([[0, 1], [2, 3], [1, 2]], 3), 1, "그보다 앞에서 멈췄다")
	t.eq(Sisters.last_move([[0, 1], [2, 3]], 5), -1, "한 번도 안 움직였다")


## 운이 섞인 놀이의 난이도. 한 판으로는 알 수 없으므로 여러 판을 두어 이길 확률을 잰다.
static func _odds(t: RefCounted) -> void:
	for tier: int in range(3):
		print("  이길 확률 어려움 %d  윷놀이 맞춤 %.0f%% 안 맞춤 %.0f%%  별 부풀리기 조심 %.0f%% 버팀 %.0f%%" % [tier, _yut_wins(tier, true) * 100.0,
				_yut_wins(tier, false) * 100.0, _balloon_wins(tier, 0.12) * 100.0, _balloon_wins(tier, 0.45) * 100.0])
		var aimed := _yut_wins(tier, true)
		var loose := _yut_wins(tier, false)
		t.ok(aimed >= 0.60 and aimed <= 0.92, "윷놀이 어려움 %d: 바늘을 맞추면 이길 확률 %.0f%%" % [tier, aimed * 100.0])
		t.ok(aimed > loose + 0.08, "윷놀이 어려움 %d: 바늘을 안 맞추면 %.0f%%로 떨어진다" % [tier, loose * 100.0])
		var timid := _balloon_wins(tier, 0.12)
		var bold := _balloon_wins(tier, 0.45)
		t.ok(timid >= 0.50, "별 부풀리기 어려움 %d: 떨리자마자 묶어도 이길 확률 %.0f%%" % [tier, timid * 100.0])
		# 처음 만난 이웃(어려움 0)은 어린이도 이기게 두고, 친해진 뒤에는 질 수도 있어야 한다.
		t.ok(bold > timid and (tier == 0 or bold <= 0.97), "별 부풀리기 어려움 %d: 조금 더 버티면 %.0f%%" % [tier, bold * 100.0])


static func _yut_wins(tier: int, aimed: bool) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var roll := func() -> float: return rng.randf()
	var wins := 0
	for _game: int in range(300):
		var board := Yut.fresh(2)
		var side := 0
		while not Yut.won(board, 0) and not Yut.won(board, 1):
			var throws := 1
			var values: Array = []
			while throws > 0 or not values.is_empty():
				while throws > 0:
					throws -= 1
					var value := Yut.value_of(Yut.toss(roll, aimed and side == 0))
					values.append(value)
					throws += 1 if Yut.again(value) else 0
				var pick := Yut.choose(board, side, values, 1.0 if side == 0 else float(Yut.CARE[tier]), roll)
				if pick.is_empty():
					break
				var made := Yut.play(board, side, pick[1], values[pick[0]])
				values.remove_at(pick[0])
				board = made["board"]
				throws += 1 if made["caught"] > 0 else 0
				if Yut.won(board, side):
					break
			side = 1 - side
		wins += 1 if Yut.won(board, 0) else 0
	return wins / 300.0


## stop: 떨림이 이만큼 되면 묶는 사람. 세 판을 먼저 이기면 끝.
static func _balloon_wins(tier: int, stop: float) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var ratio := 0.0
	while smoothstep(Balloon.shake_from(tier, false), 1.0, ratio) < stop:
		ratio += 0.002
	var wins := 0
	for _game: int in range(600):
		var own := 0
		var other := 0
		while own < 3 and other < 3:
			var mine := ratio * rng.randf_range(0.97, 1.03)
			var limit := rng.randf_range(0.97, 1.03)
			var goal := limit * Balloon.rival_goal(rng, tier, false)
			var theirs := goal if goal < limit else 0.0
			if mine > theirs:
				own += 1
			else:
				other += 1
		wins += 1 if own == 3 else 0
	return wins / 600.0


static func _walk(steps: Array) -> Array:
	var path: Array = []
	for value: int in steps:
		path = Yut.moved(path, value)
	return path


static func _yut(t: RefCounted) -> void:
	t.ok(Yut.value_of([false, false, false, false]) == 5, "네 가락이 모두 엎어지면 모")
	t.ok(Yut.value_of([true, true, true, true]) == 4, "네 가락이 모두 젖혀지면 윷")
	t.ok(Yut.value_of([true, false, false, false]) == -1 and Yut.value_of([false, true, false, false]) == 1, "표시된 가락 하나만 젖혀지면 뒷도, 다른 가락이면 도")
	t.ok(Yut.again(4) and Yut.again(5) and not Yut.again(3), "윷과 모는 한 번 더")
	t.ok(Yut.spot(_walk([5])) == 5 and Yut.spot(_walk([5, 3])) == 22, "모에 딱 서면 지름길로 꺾어 세 칸 만에 방에 든다")
	t.ok(Yut.spot(_walk([4, 4])) == 8, "모를 지나치면 바깥 길로 간다")
	t.ok(Yut.spot(_walk([5, 5])) == 24 and Yut.spot(_walk([5, 5, 1])) == 15, "방을 지나치면 찌모 쪽으로 곧게 간다")
	t.ok(Yut.spot(_walk([5, 3, 3])) == 0 and Yut.is_done(_walk([5, 3, 3, 1])), "방에 딱 서면 나는 길로 꺾고, 참먹이를 지나야 난다")
	t.ok(Yut.spot(_walk([5, 5, 2])) == 16, "찌모를 지나 아랫변으로")
	t.ok(Yut.spot(_walk([4, 4, 2, 4])) == 27 and Yut.is_done(_walk([4, 4, 2, 5, 2])), "뒷모에서 꺾으면 방을 지나 나는 길로")
	t.ok(Yut.is_done(_walk([4, 4, 4, 4, 4, 1])) and not Yut.is_done(_walk([4, 4, 4, 4, 4])), "바깥으로만 돌면 스무 칸을 지나 난다")
	t.ok(Yut.spot(_walk([3, -1])) == 2 and Yut.spot(_walk([5, 1, -1])) == 5, "뒷도는 온 길을 한 칸 되짚는다")
	t.ok(Yut.spot(_walk([1, -1])) == 0 and Yut.is_done(_walk([1, -1, 1])), "도에서 뒷도면 참먹이에 서고, 다음 던지기로 난다")
	var board: Array = [[_walk([3]), []], [_walk([1]), _walk([1])]]
	t.ok(Yut.movable(board, 0, -1) == [0] and Yut.movable(board, 1, 2) == [0], "뒷도는 나간 말만, 업힌 말은 하나로 센다")
	var hit := Yut.play(board, 1, 0, 2)
	t.ok(hit["caught"] == 1 and hit["board"][0][0].is_empty() and hit["moved"] == [0, 1], "업은 말 둘이 함께 가서 잡는다")
	t.ok(Yut.spot(board[0][0]) == 3, "수를 셈해 보아도 원래 판은 바뀌지 않는다")
	var ride := Yut.play([[_walk([3]), []], [[], []]], 0, 1, 3)
	t.ok(ride["stacked"] and ride["caught"] == 0, "우리 말 자리에 서면 업는다")
	t.ok(Yut.left([]) == 21 and Yut.left(_walk([4, 4, 2])) == 7 and Yut.left(_walk([5, 3])) == 4 and Yut.left([Yut.DONE]) == 0, "남은 칸 셈")
	t.ok(Yut.choose([[[], []], [_walk([1]), _walk([3])]], 1, [2], 1.0, func() -> float: return 0.0).size() == 2, "이웃은 둘 수 있는 수를 고른다")
	# 두 편이 끝까지 두면 언제나 끝난다
	var rng := RandomNumberGenerator.new()
	var longest := 0
	for seed_: int in range(40):
		rng.seed = seed_
		var state := Yut.fresh(2)
		var side := 0
		var turns := 0
		while not Yut.won(state, 0) and not Yut.won(state, 1) and turns < 400:
			turns += 1
			var throws := 1
			var values: Array = []
			while throws > 0 or not values.is_empty():
				while throws > 0:
					throws -= 1
					var value := Yut.value_of([rng.randf() < 0.56, rng.randf() < 0.56, rng.randf() < 0.56, rng.randf() < 0.56])
					values.append(value)
					throws += 1 if Yut.again(value) else 0
				var pick := Yut.choose(state, side, values, 0.8, func() -> float: return rng.randf())
				if pick.is_empty():
					values = []
					break
				var made := Yut.play(state, side, pick[1], values[pick[0]])
				values.remove_at(pick[0])
				state = made["board"]
				throws += 1 if made["caught"] > 0 else 0
				if Yut.won(state, side):
					break
			if Yut.won(state, side):
				break
			side = 1 - side
		longest = maxi(longest, turns)
	t.ok(longest < 120, "마흔 판을 두어도 끝없이 이어지지 않는다(가장 긴 판 %d차례)" % longest)


static func _thumbs(t: RefCounted) -> void:
	t.suite("games — 엄지 단추의 긴 이름")
	const Thumbs := preload("res://scenes/games/thumbs.gd")
	const Touch := preload("res://src/ui/touch.gd")
	var keep := [Say.tongue, Say.swaps, Touch.on, Touch.side, Touch.dots, Touch.bells]
	Touch.on = true
	Say.swaps = Thumbs.Words.SWAP
	var root: Node = (Engine.get_main_loop() as SceneTree).root
	var tray := Control.new()
	root.add_child(tray)
	var total := 0
	for language: String in Say.TONGUES:
		Say.use(language)
		for both: bool in [false, true]:
			var clipped := {}
			var covered := {}
			var loose := {}
			var small := {}
			for id: String in (Thumbs.PLAN_DUO if both else Thumbs.PLAN):
				if Thumbs.plan(id, both, both).is_empty():
					continue
				var game: Control = Registry.create(id)
				game.duo = both
				var info: Dictionary = game.info()
				var moves: Array = info["duo"]["moves"] if both else []
				if not both:
					for entry: Array in info.get("keys", []):
						moves.append([(entry[0] as Array).map(func(key_: String) -> String: return Thumbs.NAMES.get(key_, key_)), entry[1]])
				for model: Array in [[12.8, 864, 0.0], [8.1, 1200, 0.0], [14.0, 900, 82.0]]:
					Touch.dots = model[0]
					Touch.side = model[2]
					tray.size = Vector2(1920.0, model[1])
					var keys := Thumbs.new()
					tray.add_child(keys)
					keys.set_out(id, both, both, moves)
					var used: Array[Rect2] = []
					for name_: Dictionary in keys._letters:
						total += 1
						var area: Rect2 = name_["area"]
						if area.position.x < Touch.side or area.end.x > keys.size.x - Touch.side or area.end.y > keys.size.y:
							clipped[id] = name_["words"]
						if area.get_center().x < keys.size.x * 0.5 and area.end.x > keys.left_room() + 0.01:
							covered[id] = name_["words"]
						for other: Rect2 in used:
							if area.intersects(other):
								covered[id] = name_["words"]
						used.append(area)
						if name_["high"] < floori(Touch.mm(1.2)):
							small[id] = name_["words"]
						var button: Control = name_["button"]
						if button != null:
							for part: float in [0.04, 0.96]:
								var at := area.position + area.size * Vector2(part, 0.57)
								if not button.finger_down(48, keys.get_global_transform() * at):
									loose[id] = name_["words"]
								button.finger_up(48)
					keys.free()
				game.free()
			t.ok(clipped.is_empty(), "%s 둘이 %s 잘린 이름 %s" % [language, both, clipped])
			t.ok(covered.is_empty(), "%s 둘이 %s 이웃 이름과 거리표를 비킨다 %s" % [language, both, covered])
			t.ok(loose.is_empty(), "%s 둘이 %s 이름 양쪽 끝도 눌린다 %s" % [language, both, loose])
			t.ok(small.is_empty(), "%s 둘이 %s 글을 지나치게 줄이지 않는다 %s" % [language, both, small])
	tray.free()
	Say.use(keep[0])
	Say.swaps = keep[1]
	Touch.on = keep[2]
	Touch.side = keep[3]
	Touch.dots = keep[4]
	Touch.bells = keep[5]
	t.ok(total >= Say.TONGUES.size() * 3 * 20, "열두 말과 세 화면에서 실제 이름을 잰다 %d개" % total)


static func _registry(t: RefCounted) -> void:
	var missing: Array = []
	var worlds := Worlds.load_default()
	for id: String in worlds.world_ids():
		for game: String in worlds.games(id):
			if not Registry.has(game):
				missing.append(id)
	t.ok(worlds.world_ids().size() >= 25 and missing.is_empty(), "모든 세계(%d곳)에 할 수 있는 놀이가 있다 %s" % [worlds.world_ids().size(), missing])
	t.ok(Registry.GAMES.size() == 38, "놀이는 서른여덟 가지")
	for id: String in Registry.GAMES:
		var game: Control = Registry.create(id)
		var info: Dictionary = game.info()
		var whole := true
		for key: String in ["style", "goal", "how", "why_title", "why", "lines"]:
			whole = whole and info.has(key)
		t.ok(whole and info["lines"].size() == 3, "%s: 설명과 맺음말이 있다" % id)
		game.free()


## 그려진 번호를 누르면 그 번호가 골라져야 한다(번호 동그라미가 눌리는 자리 밖에 있던 적이 있다).
static func _pressed(t: RefCounted) -> void:
	t.suite("games — 보이는 자리를 누르면 그것이 골라진다")
	var pulse: Control = Registry.create("pulse")
	pulse._moments = []
	for beat: int in range(pulse.BEATS):
		pulse._moments.append((beat + 0.5) / pulse.BEATS)
	var picked: Array = []
	var under: Array = []
	for beat: int in range(pulse.BEATS):
		picked.append(pulse.beat_under(pulse._dot_at(beat)))
		under.append(pulse.beat_under(pulse._dot_at(beat) + Vector2(0, 19)))
	t.eq(picked, range(pulse.BEATS), "등대 박자 듣기: 번호 동그라미의 한가운데")
	t.eq(under, range(pulse.BEATS), "등대 박자 듣기: 번호 동그라미의 아래 끝")
	t.eq([pulse.beat_under(pulse._beat_at(3)), pulse.beat_under(Vector2(-200, 300)), pulse.beat_under(pulse._dot_at(3) + Vector2(0, 120))], [3, -1, -1], "등대 박자 듣기: 물결을 눌러도 되고, 멀리 벗어나면 고르지 않는다")
	pulse.free()
	var upside: Control = Registry.create("reverse")
	upside._missed = ["lose", 1]
	t.ok(upside.result_tip().contains(Say.t("가위")) and upside.result_tip().contains(Say.t("바위")), "금성 거꾸로 놀이: 바위에 지려면 가위라고 알려 준다")
	upside._missed = []
	t.eq(upside.result_tip(), "", "금성 거꾸로 놀이: 모두 맞히면 덧붙이는 말이 없다")
	upside.free()
	_reached(t)


## 별 수가 같아도 나아진 것이 보이고, 다음에 바꿔 볼 것은 하나만 말한다(2027-01-01, 아홉 번째 심사: 공기놀이 첫 판과 네 알 집기까지 간 판의 결과가 같았다)
static func _reached(t: RefCounted) -> void:
	t.suite("games — 결과에 어디까지 갔는지 적힌다")
	var gonggi: Control = Registry.create("gonggi")
	gonggi._earned = 1
	gonggi._level = 0
	gonggi._hasty = 5
	gonggi._fumbled = 4
	var first: String = gonggi.result_tip()
	gonggi._level = 3
	gonggi._hasty = 2
	gonggi._fumbled = 7
	var later: String = gonggi.result_tip()
	t.ok(first.contains(Say.t("이번에는 %d단까지 갔어요.") % 1) and first.contains(Say.t("다음에는 힘을 더 모아 높이 던져 봐요.")), "공기놀이: 다 집기 전에 떨어뜨렸으면 더 높이 던지라고 한다: %s" % first)
	t.ok(later.contains(Say.t("이번에는 %d단까지 갔어요.") % 4) and later.contains(Say.t("다음에는 돌이 손에 닿는 순간에 눌러 봐요.")), "공기놀이: 받는 때를 놓쳤으면 누르는 때를 말한다: %s" % later)
	gonggi._level = 4
	gonggi._earned = 2
	gonggi._years = 5
	gonggi._misses = 4
	t.ok(gonggi.result_tip().contains(Say.t("꺾기에서 %d년을 얻었어요.") % 5) and gonggi.result_tip().contains(Say.t("두 번까지만 놓치면 별 셋이에요.")), "공기놀이: 꺾기까지 갔으면 별 셋까지 모자란 것을 말한다")
	gonggi._misses = 1
	gonggi._years = 3
	t.ok(gonggi.result_tip().contains(Say.t("꺾기에서 네 알을 받으면 별 셋이에요.")), "공기놀이: 덜 받았으면 받을 수를 말한다")
	gonggi._earned = 3
	gonggi._years = 5
	t.eq(gonggi.result_tip(), Say.t("꺾기에서 %d년을 얻었어요.") % 5, "공기놀이: 별 셋이면 잔소리가 없다")
	gonggi.free()
	var plain: Control = Registry.create("pulse")
	plain._earned = 1
	plain._pip_total = 5
	plain._marks = [2, -1, 2, 1, -1]
	t.eq(plain.result_tip(), Say.t("%d번 가운데 %d번은 꼭 맞았어요.") % [5, 2], "따로 정하지 않은 놀이는 꼭 맞힌 횟수를 적는다")
	plain._earned = 3
	t.eq(plain.result_tip(), "", "별 셋이면 덧붙이지 않는다")
	plain.free()
