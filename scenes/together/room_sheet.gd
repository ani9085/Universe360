extends "res://scenes/ui/sheet.gd"
## 친구들이 모인 방. 자리마다 누가 앉았는지 보이고, 방을 연 선장이 무엇을 할지 고른다.

const Sfx := preload("res://src/ui/sfx.gd")
const Race := preload("res://src/content/race.gd")
const Games := preload("res://scenes/games/registry.gd")
const Crew := preload("res://scenes/surface/crew.gd")
const Portrait := preload("res://scenes/ui/portrait.gd")
const Nearby := preload("res://src/link/nearby.gd")
const Wire := preload("res://src/link/wire.gd")
const Duel := preload("res://src/content/duel.gd")
const NumberBoxes := preload("res://scenes/together/number_boxes.gd")
const NamePlate := preload("res://scenes/together/name_plate.gd")
const LENGTHS: Array = [3, 5, 7]
const PLANETS: Array = [1, 3, 5]

static var _rounds := 5
static var _planets := 3
static var _wheel := true            ## 깃발 대결에서 돌림판과 도전장을 쓰는가

var _main: Node
var _link: Node
var _seats: HBoxContainer
var _acts: VBoxContainer
var _rival := -1
var _lengths: Array = []
var _shown: Dictionary = {}


func setup_room(main: Node) -> void:
	_main = main
	_link = main.link
	setup(Say.t("우리 방"), 1120 if Touch.on else 1440, {"subtitle": _about(), "shade": true})
	_seats = Ui.row(18)
	body.add_child(_seats)
	_acts = Ui.column(16 if Touch.on else 12)
	body.add_child(_acts)
	_link.crew_changed.connect(_refresh)
	_refresh()
	if _link.leading() and _link.kind == "wifi" and not _link.alone:
		_main.nearby.announce(_link.hello)


func _about() -> String:
	if _link.kind == "net" and _link.leading():
		return Say.t("친구가 '같이 놀기'의 '인터넷으로'에서 이 방 번호를 적으면 들어와요. 한 방에는 네 사람까지 모여요.")
	if _link.kind == "steam":
		return Say.t("친구가 들어오면 자리에 앉아요. 한 방에는 네 사람까지 모여요.")
	if not _link.leading():
		return Say.t("방을 연 선장이 무엇을 할지 고르면 함께 시작해요.")
	var mine: String = Nearby.my_address()
	var words := Say.t("친구의 컴퓨터나 휴대폰에서 '같이 놀기'의 '같은 와이파이에서'를 열면 이 방이 보여요.")
	return words if mine.is_empty() else words + " " + Say.t("안 보이면 이 주소를 적으라고 알려 주세요: %s") % mine


func _refresh() -> void:
	if not _link.on():
		return
	var key := str(_link.crew) + str(_link.badges) + str(_link.mode)
	if key == str(_shown.get("key", "")):
		return
	_shown["key"] = key
	Ui.clear(_seats)
	for who: int in range(Wire.CROWD):
		_seats.add_child(_seat(who))
	var others: Array = _link.others()
	if _rival not in others:
		_rival = -1 if others.is_empty() else others[0]
	Ui.clear(_acts)
	if _link.leading():
		_captain_acts()
	else:
		_guest_acts()


func _seat(who: int) -> Control:
	var there: bool = _link.crew.has(who)
	var card := PanelContainer.new()
	var style := Ui.outline(Crew.INKS[who] if there else Ui.PAPER_EDGE, 14, 12, 2, Ui.STAMP_PAPER if there else Ui.CLEAR)
	style.border_width_top = 8 if there else 2
	card.add_theme_stylebox_override("panel", style)
	card.custom_minimum_size = Vector2(246, 268 if Touch.on else 236)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var words := Ui.column(4)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(words)
	if not there:
		var empty := Ui.text(Say.t("빈자리"), Ui.BODY, Ui.INK_SOFT)
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		words.add_child(empty)
		return card
	var hero: String = _link.crew[who]
	var portrait := Portrait.new()
	portrait.setup(hero, {"size": Vector2(212, 172 if Touch.on else 146), "look": {"helmet": false}, "yaw": 8.0})
	portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	words.add_child(portrait)
	var line := Ui.row(4)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	var mine: bool = who == _link.seat
	if mine:
		line.add_child(Ui.icon_button("back", Say.t("앞 집배원"), _change.bind(-1), 20))
	line.add_child(Ui.title(_link.hero_name(who), 34))
	if mine:
		line.add_child(Ui.icon_button("forward", Say.t("다음 집배원"), _change.bind(1), 20))
	words.add_child(line)
	if _link.badges.has(who):
		var plate: Control = NamePlate.new().setup(_link.seat_name(who), 226.0, 24, Crew.INKS[who])
		plate.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		words.add_child(plate)
	var foot := Ui.row(14)
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	if who == 0 or mine:
		foot.add_child(Ui.text(Say.t("선장") if who == 0 else Say.t("나"), Ui.SMALL, Ui.INK_SOFT))
	if mine:
		foot.add_child(Ui.link(Say.t("이름표 바꾸기") if _link.badges.has(who) else Say.t("이름표 만들기"), func() -> void: _main.open_names(_link.crew[_link.seat], _main.open_room), Ui.SMALL))
	words.add_child(foot)
	return card


func _change(step: int) -> void:
	var taken: Array = _link.others().map(func(who: int) -> String: return _link.crew[who])
	var turn: int = _link.heroes.find(_link.crew[_link.seat])
	for _try: int in range(_link.heroes.size()):
		turn = posmod(turn + step, _link.heroes.size())
		if _link.heroes[turn] not in taken:
			break
	Sfx.play("hop")
	_link.choose_hero(_link.heroes[turn])


func _captain_acts() -> void:
	if _link.others().is_empty():
		if _link.kind == "net":
			_acts.add_child(_number_line())
		_acts.add_child(Ui.text(Say.t("친구를 기다려요. 들어오면 함께 떠날 수 있어요."), Ui.HEAD, Ui.INK, true))
		_acts.add_child(_last_line())
		return
	var saved: bool = _main.session.save_store.has_save()
	var trip := _line(Say.t("함께 여행하기"), Say.t("내가 하던 여행을 이어서, 같은 별을 함께 걸어요. 연료와 편지는 모두의 것이에요.") if saved else Say.t("지구에서 함께 떠나요. 연료와 편지는 모두의 것이에요."))
	var go := Ui.action(Say.t("함께 떠나기"), _travel, 24)
	go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	trip.add_child(go)
	_acts.add_child(trip)
	var duel := _line(Say.t("행성 깃발 대결"), Say.t("모두 같은 행성에 내려, 먼저 %d점을 모은 집배원이 깃발을 꽂아요.") % Duel.GOAL)
	duel.get_child(0).add_child(Ui.toggle(Say.t("돌림판으로 깃발 수 정하기"), _wheel, func(on: bool) -> void: _wheel = on))
	var stops: Array = []
	for count: int in PLANETS:
		var one := Ui.choice(Say.t("행성 %d곳") % count, count == _planets, func() -> void:
			_planets = count
			for slot: int in range(PLANETS.size()):
				Ui.mark_chosen(stops[slot], PLANETS[slot] == count)
		)
		one.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		stops.append(one)
		duel.add_child(one)
	var plant := Ui.button(Say.t("대결 시작하기"), func() -> void: _link.begin("duel", {"planets": _planets, "wheel": _wheel, "seats": _link.crew.keys(), "seed": randi() & 0x7FFFFFFF}), 24)
	plant.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	duel.add_child(plant)
	_acts.add_child(duel)
	if _link.others().size() > 1:
		var picks := Ui.row(10)
		picks.add_child(Ui.text(Say.t("둘이 겨룰 친구"), Ui.BODY, Ui.INK, true))
		for who: int in _link.others():
			picks.add_child(Ui.choice(_link.seat_name(who), who == _rival, func() -> void:
				_rival = who
				_shown = {}
				_refresh()
			))
		_acts.add_child(picks)
	var race := _line(Say.t("멀리 가기 시합"), Say.t("놀이를 할 때마다 로켓이 나아가요. 누가 더 멀리 갈까요?"))
	_lengths = []
	for count: int in LENGTHS:
		var one := Ui.choice(Say.t("%d판") % count, count == _rounds, _choose_length.bind(count))
		one.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_lengths.append(one)
		race.add_child(one)
	var start := Ui.button(Say.t("시합 시작하기"), func() -> void: _begin("race", {"rounds": _rounds}), 24)
	start.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	race.add_child(start)
	_acts.add_child(race)
	var games := HFlowContainer.new()
	games.add_theme_constant_override("h_separation", 12)
	games.add_theme_constant_override("v_separation", 10)
	var told := Ui.text(Say.t("놀이 하나만 하기"), Ui.BODY, Ui.INK, true)
	told.custom_minimum_size.x = 190.0
	games.add_child(told)
	for id: String in Race.SINGLES:
		games.add_child(Ui.button(Games.name_of(id), func() -> void: _begin("game", {"game": id})))
	_acts.add_child(games)
	_acts.add_child(_last_line())
	Ui.focus(go)


## 친구에게 불러 줄 방 번호
func _number_line() -> Control:
	var line := Ui.row(24)
	var told := Ui.text(Say.t("방 번호"), Ui.HEAD, Ui.INK, true)
	line.add_child(told)
	line.add_child(NumberBoxes.new().setup(66.0, _main.net.number))
	var copy := Ui.action(Say.t("번호 복사하기"), _copy_number, 24)
	copy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(copy)
	Ui.focus(copy)
	return line


func _copy_number() -> void:
	DisplayServer.clipboard_set(_main.net.spaced(_main.net.number))
	_main.toast(Say.t("방 번호를 복사했어요. 친구에게 보내 주세요."), "good")


func _line(head: String, words: String) -> HBoxContainer:
	var line := Ui.row(14)
	var about := Ui.column(2)
	about.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	about.add_child(Ui.text(head, Ui.HEAD, Ui.INK, true))
	about.add_child(Ui.para(words, 460.0))
	line.add_child(about)
	return line


func _guest_acts() -> void:
	var words := Say.t("선장이 고르고 있어요. 그동안 집배원을 바꿔도 돼요.")
	if _link.mode in ["race", "game", "duel"]:
		words = Say.t("친구들이 겨루고 있어요. 끝나면 함께해요.")
	_acts.add_child(Ui.text(words, Ui.HEAD, Ui.INK, true))
	_acts.add_child(_leave_button())


## 맨 아래 줄. 스팀으로 연 방에서는 친구를 부르는 단추가 앞에 오고, 인터넷으로 연 방에서는 자리가 남은 동안 번호가 보인다.
func _last_line() -> Control:
	var out := Ui.row(12)
	if _link.kind == "steam":
		if _link.others().is_empty():
			var call_ := Ui.action(Say.t("스팀 친구 부르기"), _main.steam.invite, 24)
			out.add_child(call_)
			Ui.focus(call_)
		elif _link.crew.size() < Wire.CROWD:
			out.add_child(Ui.button(Say.t("스팀 친구 부르기"), _main.steam.invite))
	out.add_child(_leave_button())
	if _link.kind == "net" and not _link.others().is_empty() and _link.crew.size() < Wire.CROWD:
		out.add_child(Ui.spring())
		out.add_child(Ui.text(Say.t("방 번호 %s") % _main.net.spaced(_main.net.number), Ui.BODY, Ui.INK, true))
		out.add_child(Ui.button(Say.t("번호 복사하기"), _copy_number))
	return out


func _leave_button() -> Button:
	var made := Ui.button(Say.t("방 닫기") if _link.leading() else Say.t("방에서 나가기"), close)
	made.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return made


func _choose_length(count: int) -> void:
	_rounds = count
	for slot: int in range(LENGTHS.size()):
		Ui.mark_chosen(_lengths[slot], LENGTHS[slot] == count)


func _begin(kind: String, options: Dictionary) -> void:
	if _rival < 0:
		return
	options["seats"] = [0, _rival]
	options["seed"] = randi() & 0x7FFFFFFF
	_link.begin(kind, options)


func _travel() -> void:
	_main.travel_together()


## 종이를 접으면 방에서 나온다. 방을 연 사람이 접으면 방이 닫힌다.
func close() -> void:
	var tab: String = _link.kind
	_link.leave()
	_main.nearby.stop()
	_main.open_together(tab)
