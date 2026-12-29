extends RefCounted
## 같이 놀기: 두 자리의 글쇠, 멀리 가기 시합의 규칙과 진짜 거리.

const Seats := preload("res://scenes/games/seats.gd")
const Race := preload("res://src/content/race.gd")
const Board := preload("res://scenes/together/race_board.gd")
const Games := preload("res://scenes/games/registry.gd")
const Calls := preload("res://src/content/calls.gd")
const CallsView := preload("res://scenes/surface/calls_view.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Touch := preload("res://src/ui/touch.gd")


static func run(t: RefCounted) -> void:
	t.suite("together")
	_seats(t)
	_race(t)
	_luck(t)
	_calls(t)
	_singles(t)


## 외계어 카드를 건네면 말풍선이 뜬다. 같은 자리에서 다시 말하면 새 말로 바뀐다.
static func _calls(t: RefCounted) -> void:
	for place: String in ["sol.earth", "sol.earth.moon"]:
		var view: Control = CallsView.new().setup(place)
		for number: int in range(Calls.LIST.size()):
			view.call_out(1, number, "bori", Ui.AIRBLUE, false)
		view.call_out(2, 0, "nabi", Ui.AIRBLUE, false)
		t.eq(view._bubbles.keys(), [1, 2], "%s: 말한 자리마다 말풍선이 하나씩 있다" % place)
		view.free()


## 하나만 골라서 하는 놀이는 모두 둘이 할 수 있고, 놀 곳이 있다.
static func _singles(t: RefCounted) -> void:
	for id: String in Race.SINGLES:
		var game: Control = Games.create(id)
		t.ok(game.info().has("duo") and Race.HOMES.has(id), "%s: 둘이 하는 판과 놀 곳이 있다" % id)
		game.free()
	var shelved: Array = []
	for kind: Array in Race.KINDS:
		shelved.append_array(kind[1])
	shelved.sort()
	var singles: Array = Race.SINGLES.duplicate()
	singles.sort()
	t.eq(shelved, singles, "고르는 자리의 세 줄에 놀이가 하나씩 빠짐없이 있다")
	t.ok(Race.GAMES.all(func(id: String) -> bool: return id in Race.SINGLES), "시합의 놀이는 모두 하나만 골라서도 할 수 있다")


static func _seats(t: RefCounted) -> void:
	var names := {}
	for code: int in Seats.KEYS:
		var found: Array = Seats.of_key(code)
		names["%d%s" % [found[0], found[1]]] = true
	for who: int in range(2):
		for name_: String in ["left", "right", "up", "down", "act"]:
			t.ok(names.has("%d%s" % [who, name_]), "자리 %d 의 %s 글쇠가 있다" % [who, name_])
			t.ok(not Seats.cap(who, name_).is_empty(), "자리 %d 의 %s 글쇠 이름이 있다" % [who, name_])
	t.eq(Seats.of_key(KEY_A), [0, "left"], "A 는 왼쪽 자리")
	t.eq(Seats.of_key(KEY_LEFT), [1, "left"], "← 는 오른쪽 자리")
	t.eq(Seats.of_key(KEY_Q), [], "쓰지 않는 글쇠는 아무 자리도 아니다")
	t.eq(Seats.of_pad(0, [0]), 1, "게임패드가 하나면 오른쪽 자리")
	t.eq([Seats.of_pad(3, [3, 7]), Seats.of_pad(7, [3, 7])], [0, 1], "게임패드가 둘이면 하나씩")
	# 막대는 한 번 기울이면 한 번 눌리고, 놓으면 한 번 떨어진다
	var held := {}
	t.eq(Seats.of_stick(JOY_AXIS_LEFT_X, 0.9, held), [["right", true]], "막대를 오른쪽으로 기울였다")
	t.eq(Seats.of_stick(JOY_AXIS_LEFT_X, 0.8, held), [], "기울인 채로는 다시 눌리지 않는다")
	t.eq(Seats.of_stick(JOY_AXIS_LEFT_X, -0.9, held), [["left", true], ["right", false]], "반대로 기울이면 바뀐다")
	t.eq(Seats.of_stick(JOY_AXIS_LEFT_X, 0.0, held), [["left", false]], "놓으면 떨어진다")
	_hands(t)
	var ids: Array = ["haru", "bori", "nabi", "dalgrak", "kkomul"]
	for hero: String in ids:
		t.ok(Seats.friend_for(hero, hero, ids) != hero, "%s 와 다른 친구를 권한다" % hero)
		var friend := Seats.friend_for(hero, "", ids)
		var seen := {}
		for _turn: int in range(4):
			seen[friend] = true
			friend = Seats.next_friend(friend, hero, ids, 1)
		t.ok(seen.size() == 4 and not seen.has(hero), "%s 는 다른 넷을 모두 친구로 고를 수 있다" % hero)


## 한 기기에 둘이 앉았을 때 게임패드가 맡는 자리
static func _hands(t: RefCounted) -> void:
	var was := Touch.on
	for touch: bool in [false, true]:
		Touch.on = touch
		Seats.clear()
		var kind := "손가락으로 노는 기기" if touch else "컴퓨터"
		t.ok(not Seats.by_pad(0) and not Seats.by_pad(1), "%s: 만지기 전에는 아무 자리도 맡지 않는다" % kind)
		t.eq(Seats.take(4), 1, "%s: 먼저 만진 게임패드가 오른쪽 자리" % kind)
		t.eq(Seats.take(2), 0, "%s: 다음 게임패드는 남은 자리" % kind)
		t.eq([Seats.take(4), Seats.seat_of(4)], [1, 1], "%s: 앉은 자리는 바뀌지 않는다" % kind)
		t.eq([Seats.leave(4), Seats.by_pad(1), Seats.by_pad(0)], [1, false, true], "%s: 끊기면 그 자리만 빈다" % kind)
		t.eq(Seats.leave(9), -1, "%s: 앉은 적 없는 게임패드가 끊겨도 그대로" % kind)
		t.eq(Seats.take(7), 1, "%s: 새 게임패드가 빈자리를 맡는다" % kind)
	Seats.clear()
	Touch.on = was
	var tilt := InputEventJoypadMotion.new()
	tilt.axis = JOY_AXIS_LEFT_X
	tilt.axis_value = 0.2
	t.ok(not Seats.wakes(tilt), "가만히 둔 막대의 떨림은 만진 것이 아니다")
	tilt.axis_value = -0.9
	t.ok(Seats.wakes(tilt), "막대를 기울이면 만진 것이다")


static func _race(t: RefCounted) -> void:
	var session: RefCounted = t.session(5)
	var places: Array = Race.places_of(session)
	t.eq(places.size(), Race.PLACES.size(), "시합에서 지나는 곳을 모두 안다")
	for spot: Dictionary in places:
		t.ok(float(spot["ly"]) > 0.0, "%s 까지의 거리를 안다" % spot["id"])
		t.ok(Board.LOOKS.has(spot["id"]), "%s 의 그림이 있다" % spot["id"])
	var race: RefCounted = Race.new().setup(places, 7, 42)
	t.eq(race.order.size(), 7, "일곱 판을 정한다")
	for number: int in range(race.order.size()):
		t.ok(Games.has(race.order[number]) and Race.HOMES.has(race.order[number]), "%s 놀이와 그 고향이 있다" % race.order[number])
		t.ok(number == 0 or race.order[number] != race.order[number - 1], "같은 놀이를 잇달아 하지 않는다")
	for number: int in range(1, race.spots.size()):
		t.ok(race.spots[number]["ly"] > race.spots[number - 1]["ly"], "%s 는 앞 칸보다 멀다" % race.spots[number]["id"])
	t.eq(race.spots[1]["id"], "sol.earth.moon", "가장 가까운 곳은 달")
	t.eq(race.spots[-1]["id"], "m87", "가장 먼 곳은 M87")
	t.eq(race.settle(0), [Race.WIN, Race.LOSE], "이긴 쪽이 더 간다")
	t.eq(race.first_picker(), 1, "뒤에 있는 사람이 봉투를 먼저 고른다")
	t.eq(race.settle(1), [Race.LOSE, Race.WIN], "오른쪽이 이기면 오른쪽이 더 간다")
	t.eq(race.settle(-1), [Race.TIE, Race.TIE], "비기면 똑같이 간다")
	# 친구의 신호: 뒤처졌으면 친구 쪽으로 세 칸까지, 앞서 있으면 한 칸만
	var signal_at := -1
	for number: int in range(Race.EVENTS.size()):
		if Race.EVENTS[number].has("join"):
			signal_at = number
	race.at = [2, 9]
	race.cards = [signal_at, 0, 1]
	race.opened = []
	t.eq(race.open(0, 0), [3, 0], "친구의 신호를 따라 세 칸 따라붙는다")
	race.at = [7, 9]
	t.eq(race.open(0, 0), [2, 0], "친구 곁까지만 간다")
	t.eq(race.open(0, 0), [1, 0], "나란하면 한 칸만 간다")
	race.at = [race.last() - 1, 0]
	t.eq(race.move(0, 5), 1, "끝을 넘어가지 않는다")
	t.ok(race.over(), "끝에 닿으면 시합이 끝난다")
	# 같은 씨앗이면 놀이 차례와 봉투가 같다(다른 컴퓨터의 친구와 똑같이 굴러가야 한다)
	var pair: Array = [Race.new().setup(places, 5, 9), Race.new().setup(places, 5, 9)]
	for _round: int in range(5):
		for one: RefCounted in pair:
			one.settle(_round % 2)
		t.eq(pair[0].cards, pair[1].cards, "같은 씨앗이면 봉투도 같다")
		t.ok(pair[0].cards[0] != pair[0].cards[1] and pair[0].cards[1] != pair[0].cards[2] and pair[0].cards[0] != pair[0].cards[2], "세 봉투는 서로 다르다")
	t.eq(pair[0].order, pair[1].order, "같은 씨앗이면 놀이 차례도 같다")


## 실력과 운의 섞임. 잘하는 쪽이 대체로 이기되, 진 사람에게도 끝까지 기회가 있어야 한다.
static func _luck(t: RefCounted) -> void:
	var places: Array = Race.places_of(t.session(5))
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for count: int in [3, 5, 7]:
		var better := 0
		var reached := 0.0
		var ended := 0
		var games := 400
		for number: int in range(games):
			var race: RefCounted = Race.new().setup(places, count, number)
			while not race.over():
				race.settle(0 if rng.randf() < 0.65 else 1)
				if race.over() and maxi(race.at[0], race.at[1]) >= race.last():
					break
				var who: int = race.first_picker()
				race.open(who, 0)
				race.open(1 - who, 1)
			better += 1 if race.leader() == 0 else 0
			reached += maxi(race.at[0], race.at[1])
			ended += 1 if race.played < count else 0
		var share := better / float(games)
		print("  %d판: 세 판에 두 판쯤 이기는 사람이 더 멀리 갈 확률 %.0f%%, 앞선 사람은 평균 %.1f번째 칸, 먼저 끝에 닿은 시합 %.0f%%" % [count, share * 100.0, reached / games, ended * 100.0 / games])
		t.ok(share >= 0.55 and share <= 0.8, "%d판: 잘하는 쪽이 이길 확률 %.0f%%" % [count, share * 100.0])
		t.ok(ended <= games * 0.25, "%d판: 너무 일찍 끝나지 않는다" % count)
