extends Node
## 행성 깃발 대결을 이끈다. 행성 소개 → 함께 내리기 → 점수 모으기 → 깃발 꽂기 → 다음 행성.
## 여러 컴퓨터로 하면 저마다 제 여행에서 점수를 모으고, 누가 깃발을 꽂았는지는 선장의 컴퓨터가 정한다.
## 한 컴퓨터로 하면 두 사람이 같은 행성을 같은 시간 동안 번갈아 여행한다.

const Say := preload("res://src/core/say.gd")
const Schema := preload("res://src/contracts/schema.gd")
const Korean := preload("res://src/core/korean.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Duel := preload("res://src/content/duel.gd")
const DuelSheet := preload("res://scenes/together/duel_sheet.gd")
const DuelStrip := preload("res://scenes/together/duel_strip.gd")
const KEY := 5000                  ## 대결의 말에 붙이는 번호. 놀이의 말과 섞이지 않는다

var rules: RefCounted
var heroes: Dictionary = {}        ## 자리 → 집배원
var me := 0                        ## 지금 이 컴퓨터에서 하는 사람의 자리
var together := false              ## 다른 컴퓨터와 이어져 있는가
var phase := "card"                ## card(소개를 읽는 중) → fly(화면이 넘어가는 중) → run → flag
var left := 0.0
var clock := false                 ## 시계가 가는 중. 로켓에서 내린 다음부터 센다

var _main: Node
var _session: RefCounted
var _seed := 0
var _strip: Control
var _ready_seats: Array = []
var _turn := 0                     ## 번갈아 할 때 몇 번째 사람인가
var _told := -1
var _over := false


## options: seats [자리…], heroes {자리: 집배원} 또는 [왼쪽, 오른쪽], planets(행성 수), seed
func setup(main: Node, options: Dictionary) -> Node:
	_main = main
	_session = main.session
	together = main.link.on()
	_seed = int(options.get("seed", 1))
	var seats: Array = options["seats"]
	for slot: int in range(seats.size()):
		heroes[seats[slot]] = str(main.link.crew[seats[slot]]) if together else str(options["heroes"][slot])
	me = main.link.seat if together else seats[0]
	rules = Duel.new().setup(seats, Duel.route(_session, int(options.get("planets", 3)), _seed), options.get("wheel", false) == true, _seed)
	if together:
		main.link.played.connect(_on_word)
		main.link.crew_changed.connect(_on_crew)
	_session.state_changed.connect(_on_state)
	return self


func start() -> void:
	_strip = DuelStrip.new()
	_strip.setup_strip(self)
	_main.hud.show_score(_strip)
	_show_card([], true)


func hero_name(seat: int) -> String:
	return str(_session.worlds.hero(heroes[seat])["name"])


func leads() -> bool:
	return not together or _main.link.leading()


## 대결을 끝낸다. 화면을 옮기는 일은 부른 쪽이 한다.
func stop() -> void:
	if _over:
		return
	_over = true
	if together:
		_main.link.played.disconnect(_on_word)
		_main.link.crew_changed.disconnect(_on_crew)
	_session.state_changed.disconnect(_on_state)
	if is_instance_valid(_strip):
		_strip.queue_free()
	queue_free()


# ───────────────────────── 행성 소개와 준비 ─────────────────────────

## planted: 방금 깃발을 꽂은 자리들. fresh: 이제 막 시작했다
func _show_card(planted: Array, fresh: bool = false) -> void:
	phase = "card"
	clock = false
	_ready_seats = []
	_turn = 0
	if not together:
		me = rules.seats[0]
	var sheet := DuelSheet.new()
	sheet.setup_duel(_main, self, planted, fresh)
	sheet.go.connect(set_out)
	sheet.leave.connect(_leave)
	_main.open_sheet(sheet)


## 도전장을 보내거나(["dare", 깃발 수]), 보내지 않거나(["skip", 0]), 받을지 정한다(["answer", 1 또는 0]).
## 여러 컴퓨터로 할 때는 선장의 컴퓨터가 차례를 정해 모두에게 알린다.
func choose(what: String, count: int, seat: int = me) -> void:
	if not together:
		_apply(seat, what, count)
	elif leads():
		if _apply(me, what, count):
			_say({"deed": [me, what, count]})
	else:
		_say({"choose": [what, count]})


func _apply(seat: int, what: String, count: int) -> bool:
	var done := false
	if phase == "card":
		match what:
			"dare": done = rules.dare(seat, count)
			"skip": done = rules.skip_dare(seat)
			"answer": done = rules.answer(seat, count > 0)
	if done:
		Sfx.play({"dare": "paper", "skip": "tick", "answer": "stamp"}[what])
		if _main.sheet() is DuelSheet:
			_main.sheet().tell_dare()
	return done


## 준비됐어요. 모두 누르면 함께 내린다.
func set_out() -> void:
	if not rules.settled():
		return
	if not together:
		_go()
	elif leads():
		_count_ready(me)
	else:
		_say({"ready": true})


func _count_ready(seat: int) -> void:
	if seat not in _ready_seats:
		_ready_seats.append(seat)
	_say({"count": _ready_seats.size()})
	_tell_wait(_ready_seats.size())
	if phase == "card" and rules.seats.all(func(one: int) -> bool: return one in _ready_seats):
		_say({"go": rules.at})
		_go()


func _tell_wait(count: int) -> void:
	var sheet: Control = _main.sheet()
	if sheet is DuelSheet:
		sheet.tell_ready(count, rules.seats.size())


func _go() -> void:
	phase = "fly"
	clock = false
	left = Duel.LONG if together else Duel.TURN
	_main.land_duel(rules.place(), _seed + rules.at * 101, heroes[me], _landed)


func _landed() -> void:
	if _over or phase != "fly":
		return
	phase = "run"
	_told = -1
	_on_state(_session.state())


# ───────────────────────── 점수 ─────────────────────────

func _process(delta: float) -> void:
	if phase != "run" or _over:
		return
	if not clock:
		clock = _main.on_foot()
		return
	left = maxf(left - delta, 0.0)
	if together:
		if left <= 0.0 and leads():
			_plant(rules.best())
	else:
		rules.spent[me] += delta
		if left <= 0.0 or rules.points[me] >= Duel.GOAL:
			_end_turn()


func _on_state(state: Dictionary) -> void:
	if phase != "run" or state["ship"]["body_id"] != rules.place():
		return
	var count: int = Schema.bond_of(state, rules.place())["points"]
	if count == _told:
		return
	_told = count
	rules.tell(me, count)
	if together:
		_say({"points": count})
		_judge()


func _judge() -> void:
	if leads() and phase in ["run", "fly"] and rules.first_home() >= 0:
		_plant([rules.first_home()])


func _plant(who: Array) -> void:
	var marks: Array = rules.seats.map(func(seat: int) -> int: return rules.points[seat])
	rules.plant(who)
	_say({"flag": who, "marks": marks, "seats": rules.seats.duplicate(), "scores": rules.seats.map(func(seat: int) -> int: return rules.score[seat])})
	_planted(who)


func _planted(who: Array) -> void:
	phase = "flag"
	clock = false
	Sfx.play("mission" if me in who or not together else "arrive")
	_main.clear_for_duel()
	_show_card(who)


## 번갈아 할 때: 첫 사람이 마치면 다음 사람에게 넘긴다.
func _end_turn() -> void:
	clock = false
	_turn += 1
	Sfx.play("arrive")
	_main.clear_for_duel()
	if _turn >= rules.seats.size():
		_plant(rules.best())
		return
	phase = "card"
	var done: int = me
	me = rules.seats[_turn]
	var sheet := DuelSheet.new()
	sheet.setup_turn(_main, self, done)
	sheet.go.connect(set_out)
	sheet.leave.connect(_leave)
	_main.open_sheet(sheet)


## 다음 행성으로 넘어간다. 소개 종이가 결과를 다 보여 준 다음에 부른다.
func go_on() -> void:
	rules.go_on()


# ───────────────────────── 다른 컴퓨터 ─────────────────────────

func _say(what: Dictionary) -> void:
	if together:
		_main.link.play(-1, KEY + rules.at, what)


func _on_word(seat: int, key: int, what: Dictionary) -> void:
	if key != KEY + rules.at or seat not in rules.seats:
		return
	if what.has("ready") and leads():
		_count_ready(seat)
	elif what.get("choose") is Array and leads():
		var asked: Array = what["choose"]
		if asked.size() == 2 and asked[0] is String and asked[1] is int and _apply(seat, asked[0], asked[1]):
			_say({"deed": [seat, asked[0], asked[1]]})
	elif what.get("points") is int:
		rules.tell(seat, clampi(what["points"], 0, 999))
		_judge()
	elif seat != 0:
		return                       # 아래는 선장만 정하는 일
	elif what.get("count") is int:
		_tell_wait(what["count"])
	elif what.get("deed") is Array:
		var deed: Array = what["deed"]
		if deed.size() == 3 and deed[0] is int and deed[1] is String and deed[2] is int:
			_apply(deed[0], deed[1], deed[2])
	elif what.has("go") and phase == "card":
		_go()
	elif what.get("flag") is Array and what.get("marks") is Array and what.get("seats") is Array and phase in ["run", "fly", "card"]:
		for slot: int in range(mini(what["seats"].size(), what["marks"].size())):
			if what["seats"][slot] is int and what["marks"][slot] is int:
				rules.tell(what["seats"][slot], what["marks"][slot])
		var who: Array = what["flag"].filter(func(one: Variant) -> bool: return one is int and one in rules.seats)
		rules.plant(who)
		if what.get("scores") is Array:
			for slot: int in range(mini(what["seats"].size(), what["scores"].size())):
				if what["scores"][slot] is int and rules.score.has(what["seats"][slot]):
					rules.score[what["seats"][slot]] = clampi(what["scores"][slot], 0, 9999)
		_planted(who)


func _on_crew() -> void:
	for seat: int in rules.seats.duplicate():
		if not _main.link.crew.has(seat):
			rules.drop(seat)
			_ready_seats.erase(seat)
	if rules.seats.size() < 2:
		_main.toast(Say.t("친구가 모두 돌아가서 대결을 마쳐요."), "info")
		_leave()
	elif phase == "card":
		if _main.sheet() is DuelSheet:
			_main.sheet().tell_dare()
		if leads() and not _ready_seats.is_empty():
			_count_ready(_ready_seats[0])


func _leave() -> void:
	_main.leave_duel()
