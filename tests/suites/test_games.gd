extends RefCounted
## 놀이의 규칙: 윷놀이의 길과 잡기·업기, 놀이마다 화면 설명이 갖추어졌는지.

const Yut := preload("res://src/content/yut_rules.gd")
const Registry := preload("res://scenes/games/registry.gd")
const Worlds := preload("res://src/content/worlds.gd")


static func run(t: RefCounted) -> void:
	t.suite("games")
	_yut(t)
	_registry(t)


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


static func _registry(t: RefCounted) -> void:
	var missing: Array = []
	var worlds := Worlds.new()
	for id: String in worlds.world_ids():
		if not Registry.has(worlds.game(id)):
			missing.append(id)
	t.ok(missing.is_empty(), "모든 세계에 할 수 있는 놀이가 있다 %s" % [missing])
	t.ok(Registry.GAMES.size() == 26, "놀이는 스물여섯 가지")
	for id: String in Registry.GAMES:
		var game: Control = Registry.create(id)
		var info: Dictionary = game.info()
		var whole := true
		for key: String in ["style", "goal", "how", "why_title", "why", "lines"]:
			whole = whole and info.has(key)
		t.ok(whole and info["lines"].size() == 3, "%s: 설명과 맺음말이 있다" % id)
		game.free()
