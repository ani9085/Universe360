extends RefCounted
## 둘이서 한 통의 규칙: 단서 둘로 한 사람에게 좁혀지는지, 두 컴퓨터에서 말이 엇갈려 닿아도 같은 곳에 이르는지, 틀려도 막히지 않는지.

const Mail := preload("res://src/content/pairmail.gd")
const Art := preload("res://scenes/games/pairmail_art.gd")
const Registry := preload("res://scenes/games/registry.gd")
const Race := preload("res://src/content/race.gd")
const Wire := preload("res://src/link/wire.gd")

const Game := preload("res://scenes/games/pairmail_game.gd")
const Half := preload("res://scenes/games/pairmail_half.gd")
const Say := preload("res://src/core/say.gd")
const Ui := preload("res://src/ui/ui_kit.gd")

const SEEDS := 300


static func run(t: RefCounted) -> void:
	t.suite("pairmail")
	_puzzles(t)
	_turns(t)
	_stumbles(t)
	_crossed(t)
	_art(t)
	_stands(t)
	_shelf(t)
	_readable(t)
	_waiting(t)
	_page(t)
	_on_paper(t)


class Yard extends Node3D:
	func head_of(spot: Vector2) -> Vector2:
		return spot

	func shape_of(spot: Vector2) -> Rect2:
		return Rect2(spot - Vector2(78, 70), Vector2(156, 310))


static func _on_paper(t: RefCounted) -> void:
	var guide := Rect2(20, 20, 493, 142)
	var count := Rect2(790, 22, 339, 68)
	for area: Rect2 in [Rect2(738, 54, 256, 104), Rect2(921, 85, 256, 104), Rect2(859, 86, 66, 59), Rect2(391, 124, 66, 59)]:
		var clean := Game._below_papers(area, guide)
		t.ok(not clean.intersects(guide) and not clean.intersects(count), "안내지와 편지 수 아래로 표정과 단서가 다 보인다 " + str(area.position))
		t.eq([clean.position.x, clean.size], [area.position.x, area.size], "가리키는 이웃과 단서 크기가 그대로다")
	var clear := Rect2(950, 196, 256, 104)
	t.eq(Game._below_papers(clear, guide), clear, "처음부터 잘 보이면 그대로 둔다")
	var game := Game.new()
	game.stage = Yard.new()
	game.add_child(game.stage)
	game._folk = [Vector2(366, 310), Vector2(550, 333), Vector2(1551, 350)]
	game._bubbles = {0: Rect2(238, 186, 256, 104), 1: Rect2(516, 250, 66, 59), 2: Rect2(1437, 228, 228, 95)}
	game._prompt_box = Rect2(1401, 582, 286, 48)
	game._prompt_for = 2
	t.eq(game._target_at(Vector2(1645, 257)), 2, "우산 오른쪽 끝을 눌러도 봉투를 보여 준다")
	t.eq(game._target_at(Vector2(258, 231)), 0, "왼쪽에 뜬 잠든 얼굴 바깥쪽도 누른다")
	t.eq(game._target_at(Vector2(487, 267)), 0, "이웃 쪽지와 다른 사람 여백이 겹치면 쪽지를 고른다")
	t.eq(game._target_at(Vector2(1410, 614)), 2, "보여 주기 표지 끝을 눌러도 된다")
	game._clear_papers()
	t.eq(game._target_at(Vector2(1410, 614)), -1, "사라진 표지는 누를 수 없다")
	t.eq(game._target_at(Vector2(1645, 257)), -1, "다음 편지에 지난 표정이 남지 않는다")
	t.eq(game._target_at(Vector2(1551, 370)), 2, "표정이 없어도 이웃을 눌러 걸어간다")
	game.free()


## 먼저 찍은 반쪽 소인의 물결선이 다른 집배원을 기다리는 글을 긋지 않아야 한다.
static func _waiting(t: RefCounted) -> void:
	var half := Half.new()
	half.asks_seal = true
	half.stamped = true
	for who: int in [0, 1]:
		half.who = who
		for wide: int in [880, 924, 960]:
			half.size = Vector2(wide, Game.HIGH)
			for sorter: bool in [true, false]:
				var room := half.words_room(sorter)
				var edge := half.size.x - room.end.x if who == 0 else room.position.x
				t.ok(edge >= Half.SEAL + 100.0 and room.size.x > 0.0, "봉투 너비 %d, %d번 분류 %s, 물결선 밖에 안내 글" % [wide, who, sorter])
	half.free()


## 도장을 찍은 손이 곧바로 다음 편지를 넘기지 않는다. 잠시 뒤에는 어느 쪽이든 넘길 수 있다.
static func _page(t: RefCounted) -> void:
	var game := Game.new()
	game._step = "open"
	for easy: bool in [false, true]:
		game.easy = easy
		game._clock = 1.5
		game.press_by(0, "act")
		t.eq(game._clock, 1.5, "소인을 찍고 난 직후에는 편지를 보여 준다")
		for hand: int in [0, 1, 2]:
			game._clock = 2.0
			if hand == 2:
				game.touch(Vector2.ZERO, "down")
			else:
				game.press_by(hand, "act")
			t.ok(game._clock >= Game.OPEN_SECONDS * (1.4 if easy else 1.0), "더 기다리지 않고 다음 편지로 넘긴다(느긋하게 %s, 손 %d)" % [easy, hand])
	game.free()


## 봉투에 적히는 글은 어느 말에서나 읽을 만한 크기로 남는다(1920×1080 의 가장 좁은 칸)
static func _readable(t: RefCounted) -> void:
	const Worlds := preload("res://src/content/worlds.gd")
	var was: String = Say.tongue
	var half := Half.new()
	half.asks_seal = true
	half.stamped = true
	for tongue: String in Say.TONGUES:
		Say.use(tongue)
		var small: Array = []
		var places := Worlds.load_default()
		for id: String in places.hero_ids():
			var name_: String = places.hero(id)["name"]
			var line := Ui.keep(Say.t("%s 누르기를 기다려요.") % Game.Korean.josa(name_, "이"))
			for who: int in [0, 1]:
				half.who = who
				for size_: Vector2 in [Vector2(924, Game.HIGH), Vector2(880, Game.HIGH + 40.0), Vector2(960, Game.HIGH + 40.0)]:
					half.size = size_
					half.words = 18 if size_.y == Game.HIGH else 22
					for sorter: bool in [false, true]:
						if Ui.penned(line, half.words_room(sorter).size, 30) < 18:
							small.append([line, who, size_, sorter])
		for table: Dictionary in [Mail.FACE_WORDS, Mail.THING_WORDS, Mail.HOME_WORDS]:
			for id: String in table:
				var told: String = Ui.keep(Say.t(table[id]))
				if Ui.penned(told, Vector2(168, 102), 27) < 17:
					small.append(told)
		for table: Dictionary in [Mail.FACE_NAMES, Mail.THING_NAMES]:
			for id: String in table:
				var pair: Array = Half.halves(Say.t(table[id]))
				var two := mini(Ui.fitted(pair[0], "bold", 20, 104.0), Ui.fitted(pair[1], "bold", 20, 104.0)) if pair.size() == 2 else 0
				if maxi(Ui.fitted(Say.t(table[id]), "bold", 22, 104.0), two) < 18:
					small.append(Say.t(table[id]))
		t.eq(small, [], "%s: 단서와 우표 이름과 기다리는 사람 이름이 읽을 만한 크기" % Say.TONGUES[tongue])
	half.free()
	Say.use(was)


## 씨앗마다 세 통 모두 답이 하나이고, 단서 하나만으로는 고를 수 없다
static func _puzzles(t: RefCounted) -> void:
	var lone := 0
	var alone := 0
	var shown := 0
	var whole := 0
	var different := {}
	for seed_: int in range(SEEDS):
		var mail: RefCounted = Mail.new().setup(seed_)
		different[JSON.stringify([mail.cast, mail.letters])] = true
		if mail.cast.size() != 6 or mail.letters.size() != Mail.LETTERS:
			whole += 1
		var met := {}
		for one: Dictionary in mail.cast:
			met["%s %d" % [one["home"], one["index"]]] = true
		if met.size() != 6:
			whole += 1
		for number: int in range(Mail.LETTERS):
			mail.round = number
			var known: Array = mail.plan()["known"]
			var fits := range(6).filter(func(who: int) -> bool: return known.all(func(key: String) -> bool: return mail.has(who, key) == mail.answer(key)))
			if fits != [mail.letter()["who"]]:
				lone += 1
			for key: String in known:
				if range(6).filter(func(who: int) -> bool: return mail.has(who, key) == mail.answer(key)).size() < 2:
					alone += 1
			for key: String in ["face", "home", "thing"]:
				if mail.answer(key) not in mail.drawer(key) or mail.drawer(key).size() > 6:
					shown += 1
	t.eq(whole, 0, "여섯 이웃이 서로 다르고 편지는 세 통이다")
	t.eq(lone, 0, "단서 둘이면 받는 이는 늘 한 사람")
	t.eq(alone, 0, "단서 하나만으로는 고를 수 없다")
	t.eq(shown, 0, "답은 늘 서랍 안에 있다")
	t.ok(different.size() > SEEDS * 0.98, "씨앗마다 다른 판")
	t.eq(JSON.stringify(Mail.new().setup(77, 1).letters), JSON.stringify(Mail.new().setup(77, 1).letters), "같은 씨앗이면 두 컴퓨터가 똑같다")


## 통마다 맡은 일이 바뀐다
static func _turns(t: RefCounted) -> void:
	for first: int in range(2):
		var mail: RefCounted = Mail.new().setup(5, first)
		var jobs: Array = []
		while not mail.over():
			jobs.append(mail.sorter())
			t.ok(mail.sorter() != mail.carrier(), "맡은 일은 서로 다르다")
			_deliver(mail)
			t.ok(mail.ready_to_seal(), "세 칸이 붙으면 도장을 누를 수 있다")
			t.ok(not mail.press(0) and not mail.sealed(), "한 사람만 눌러서는 완성되지 않는다")
			t.ok(not mail.press(0), "같은 사람이 두 번 눌러도 마찬가지다")
			t.ok(mail.press(1) and mail.sealed(), "둘이 누르면 소인 하나가 된다")
			mail.next()
		t.eq(jobs, [first, 1 - first, first], "통마다 역할을 바꾼다")
		t.eq(mail.slips, 0, "한 번도 어긋나지 않았다")
		t.eq(mail.paste("face", "hum"), "", "다 끝난 뒤에는 아무 일도 없다")
		t.eq(mail.ask(0, {"face": "hum", "thing": "fan"}), {}, "다 끝난 뒤에는 물어도 아무 일이 없다")


static func _deliver(mail: RefCounted) -> void:
	for key: String in mail.plan()["known"]:
		mail.paste(key, mail.answer(key))
	mail.ask(mail.letter()["who"], mail.pasted)
	mail.paste(mail.plan()["gap"], mail.answer(mail.plan()["gap"]))


## 틀려도 잃는 것이 없고, 자꾸 틀리면 그림이 함께 보인다
static func _stumbles(t: RefCounted) -> void:
	var mail: RefCounted = Mail.new().setup(11)
	var who: int = mail.letter()["who"]
	t.eq(mail.ask(who, {})["kind"], "empty", "우표 없이는 보일 것이 없다")
	t.eq(mail.paste("home", mail.answer("home")), "", "번진 칸은 아직 붙일 수 없다")
	t.ok(not mail.pasted.has("home"), "번진 칸은 비어 있다")
	t.eq(mail.paste("face", "없는 얼굴"), "", "서랍에 없는 우표는 붙지 않는다")
	t.ok(mail.pasted.is_empty(), "아무것도 붙지 않았다")
	mail.paste("face", mail.answer("face"))
	mail.paste("thing", Mail.THINGS.filter(func(one: String) -> bool: return one != mail.answer("thing"))[0])
	var told: Dictionary = mail.ask(who, mail.pasted)
	t.eq([told["kind"], told["key"]], ["wrong", "thing"], "어느 우표가 다른지 알려 준다")
	t.eq(mail.pasted.size(), 2, "붙인 우표는 그대로 있다")
	mail.paste("thing", mail.answer("thing"))
	for slot: int in range(6):
		if slot != who:
			t.eq(mail.ask(slot, mail.pasted)["kind"], "wrong", "다른 이웃은 제 편지가 아니라고 한다")
	t.eq(mail.ask(who, mail.pasted), {"kind": "met"}, "받는 이를 만났다")
	t.eq(mail.ask(who, mail.pasted), {}, "만난 다음에는 다시 묻지 않는다")
	t.eq(mail.rows(), ["home"], "이제 번졌던 칸만 고른다")
	var wrong: String = mail.drawer("home").filter(func(one: String) -> bool: return one != mail.answer("home"))[0]
	t.eq(mail.paste("home", wrong), "home", "번졌던 칸은 맞는 것만 붙는다")
	t.ok(not mail.ready_to_seal(), "아직 도장을 누를 수 없다")
	mail.paste("home", mail.answer("home"))
	t.ok(mail.ready_to_seal(), "이제 누를 수 있다")
	t.ok(mail.slips >= 6 and mail.misses == mail.slips, "어긋난 만큼 센다")
	mail.next()
	t.eq([mail.misses, mail.pasted.size(), mail.met], [0, 0, false], "다음 통은 새로 시작한다")
	mail.round = 2
	t.ok(not mail.drawn("home", false) and mail.drawn("home", true), "셋째 통은 글로만 적혀 있고, 느긋하게 하면 그림이 있다")
	mail.misses = Mail.HINT_AFTER
	t.ok(mail.drawn("home", false), "두 번 어긋나면 그림도 보인다")


## 우표를 바꿔 붙이는 말과 봉투를 보이는 말이 엇갈려 닿는다
static func _crossed(t: RefCounted) -> void:
	var apart := 0
	for seed_: int in range(60):
		var here: RefCounted = Mail.new().setup(seed_)
		var there: RefCounted = Mail.new().setup(seed_)
		for mail: RefCounted in [here, there]:
			for key: String in mail.plan()["known"]:
				mail.paste(key, mail.answer(key))
		var stamps: Dictionary = there.pasted.duplicate()
		var other: String = Mail.FACES.filter(func(one: String) -> bool: return one != here.answer("face"))[seed_ % 4]
		# 분류 담당의 기기에서는 바꿔 붙인 것이 먼저, 배달 담당의 기기에서는 봉투를 보인 것이 먼저다
		here.paste("face", other)
		here.ask(here.letter()["who"], stamps)
		there.ask(there.letter()["who"], stamps)
		there.paste("face", other)
		if here.met != there.met or here.pasted != there.pasted or here.misses != there.misses:
			apart += 1
	t.eq(apart, 0, "말이 엇갈려 닿아도 두 컴퓨터의 봉투가 같다")
	t.ok(Wire.plain({"who": 1, "do": {"ask": 5, "with": ["surprise", "sol.jupiter.europa"], "n": 2}}), "봉투를 보이는 말은 줄로 보낼 수 있다")
	t.ok(Wire.plain({"who": 0, "do": {"paste": ["home", "sol.jupiter.europa"], "n": 2}}) and Wire.plain({"who": 0, "do": {"walk": Vector2(1.25, -3.5), "n": 0}}), "우표와 걸음도 줄로 보낼 수 있다")


static func _art(t: RefCounted) -> void:
	for id: String in Mail.FACES + Mail.THINGS:
		t.ok(not Art.art(id).is_empty() and Art.INKS.has(id), "%s 우표에 그림과 잉크가 있다" % id)
	for home: String in Mail.HOMES:
		t.ok(Art.photo(home) != null and Mail.HOME_WORDS.has(home), "%s 우표에 사진과 단서가 있다" % home)
	for id: String in Mail.FACES:
		t.ok(Mail.FACE_NAMES.has(id) and Mail.FACE_WORDS.has(id) and Mail.NOTES.has(id), "%s 표정의 글" % id)
	for id: String in Mail.THINGS:
		t.ok(Mail.THING_NAMES.has(id) and Mail.THING_WORDS.has(id), "%s 의 글" % id)


## 말을 걸러 서는 자리가 모두 비어 있다. 다른 이웃과 겹치면 배달 담당이 영영 닿지 못한다
static func _stands(t: RefCounted) -> void:
	var tight := 0
	for slot: int in range(Game.SPOTS.size()):
		var at: Vector2 = Game._beside(slot)
		if slot == 0 or slot == Game.SPOTS.size() - 1:
			var edge := Game._inside_yard(Game._spot(slot))
			t.ok(absf(edge.x - Game._spot(slot).x) >= 4.6 and absf(at.x - Game._spot(slot).x) >= 4.6, "끝까지 걷거나 눌러도 양 끝 이웃의 얼굴을 비킨다")
		t.ok(Game._inside_yard(at).is_equal_approx(at), "걷는 쪽과 다른 기기에 보낸 %d번 자리도 같다" % (slot + 1))
		var clear := INF
		for other: int in range(Game.SPOTS.size()):
			clear = minf(clear, at.distance_to(Game._spot(other)))
			if other != slot:
				t.ok(at.distance_to(Game._spot(other)) > at.distance_to(Game._spot(slot)), "%d번에게 걸어간 뒤에도 그 이웃이 제일 가깝다" % (slot + 1))
			if at.distance_to(Game._spot(other)) < Game.ROOM:
				tight += 1
		t.ok(clear >= 5.75, "%d번과 두 팔을 벌리고 기뻐할 자리 %.2f m" % [slot + 1, clear])
		t.ok(at.distance_to(Game._spot(slot)) < Game.NEAR, "%d번째 이웃 앞에서는 말을 걸 수 있다" % (slot + 1))
	t.eq(tight, 0, "이웃마다 그 앞에 설 자리가 있다")
	var least := INF
	var bias := 0.0
	var drift := 0.0
	for x: int in range(-86, 87):
		for y: int in range(-16, 29):
			var aim := Vector2(x, y) / 4.0
			var stop := Game._off_folk(aim)
			bias = maxf(bias, stop.distance_to(Game._off_folk(aim * Vector2(-1, 1)) * Vector2(-1, 1)))
			drift = maxf(drift, stop.distance_to(Game._off_folk(stop)))
			for other: int in range(Game.SPOTS.size()):
				least = minf(least, stop.distance_to(Game._spot(other)))
	t.ok(least >= Game.ROOM - 0.001 and least >= 5.749, "가장 좁은 틈에서도 두 이웃 몫을 함께 비운다. %.2f m" % least)
	t.ok(bias < 0.001, "왼쪽과 오른쪽을 같은 거리만큼 비킨다. 차이 %.2f m" % bias)
	t.ok(drift < 0.001, "멈추고 나서 또 밀리지 않는다. 차이 %.2f m" % drift)
	for sorter: int in range(2):
		var desk: Vector2 = Game._desk(sorter)
		var reached: Vector2 = Game._off_folk(Game._inside_yard(desk))
		t.ok(reached.distance_to(desk) >= 5.75, "분류하는 %d번 집배원을 향해 계속 걸어도 부딪치지 않는다" % sorter)


static func _shelf(t: RefCounted) -> void:
	t.ok(Registry.has("pairmail") and not Registry.GAMES.has("pairmail"), "둘이서 한 통은 같이 놀기에만 있다")
	t.ok("pairmail" not in Race.GAMES and "pairmail" not in Race.SINGLES and Race.HOMES.has("pairmail"), "시합에는 나오지 않고, 할 곳은 정해져 있다")
