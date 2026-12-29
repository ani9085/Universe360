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


## 봉투에 적히는 글은 어느 말에서나 읽을 만한 크기로 남는다(1920×1080 의 가장 좁은 칸)
static func _readable(t: RefCounted) -> void:
	var was: String = Say.tongue
	for tongue: String in Say.TONGUES:
		Say.use(tongue)
		var small: Array = []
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
		t.eq(small, [], "%s: 단서와 우표 이름이 읽을 만한 크기" % Say.TONGUES[tongue])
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
		for other: int in range(Game.SPOTS.size()):
			if at.distance_to(Game._spot(other)) < Game.ROOM:
				tight += 1
		t.ok(at.distance_to(Game._spot(slot)) < Game.NEAR, "%d번째 이웃 앞에서는 말을 걸 수 있다" % (slot + 1))
	t.eq(tight, 0, "이웃마다 그 앞에 설 자리가 있다")


static func _shelf(t: RefCounted) -> void:
	t.ok(Registry.has("pairmail") and not Registry.GAMES.has("pairmail"), "둘이서 한 통은 같이 놀기에만 있다")
	t.ok("pairmail" not in Race.GAMES and "pairmail" not in Race.SINGLES and Race.HOMES.has("pairmail"), "시합에는 나오지 않고, 할 곳은 정해져 있다")
