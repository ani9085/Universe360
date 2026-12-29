extends "res://scenes/ui/sheet.gd"
## 깃발 대결의 사이 종이. 방금 누가 깃발을 꽂았는지, 저마다 몇 개를 꽂았는지, 다음은 어느 행성인지 알려 준다.
## 돌림판을 쓰는 대결에서는 종이가 두 장이다. 결과를 본 다음 장에서, 도착한 행성에 걸릴 깃발 수를 돌림판으로 정하고 도전장을 주고받는다.

signal go
signal leave

const Korean := preload("res://src/core/korean.gd")
const Duel := preload("res://src/content/duel.gd")
const Card := preload("res://src/content/planet_card.gd")
const Portrait := preload("res://scenes/ui/portrait.gd")
const Picture := preload("res://scenes/ui/planet_picture.gd")
const Crew := preload("res://scenes/surface/crew.gd")
const Strip := preload("res://scenes/together/duel_strip.gd")
const FlagWheel := preload("res://scenes/together/flag_wheel.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const WheelSheet := preload("res://scenes/ui/wheel_sheet.gd")
const WIDTH := 1120.0

var quiet_toasts := true
var _main: Node
var _run: Node
var _wait: Label
var _button: Button
var _wheel: Control
var _spot: VBoxContainer          ## 돌림판 옆, 도전장을 쓰고 받는 자리
var _wish := 1                    ## 도전장에 적으려는 깃발 수
var _next_pick: Button
var _passing := 0.0


## 도전장을 보내고 나면 같은 자리에 친구의 수락 단추가 놓인다.
## 두 번 눌러도 다음 사람 몫까지 답하거나 대결을 끝내지 않도록 그 줄만 잠깐 쉰다.
func _pass_to(first: Button) -> void:
	_next_pick = first
	_passing = 0.35
	for child: Node in first.get_parent().get_children():
		if child is Button:
			child.disabled = true


func _process(delta: float) -> void:
	super(delta)
	if _passing <= 0.0:
		return
	_passing = maxf(0.0, _passing - delta)
	if _passing > 0.0 or not is_instance_valid(_next_pick) or not _spot.is_ancestor_of(_next_pick):
		return
	for child: Node in _next_pick.get_parent().get_children():
		if child is Button:
			child.disabled = false
	Ui.focus(_next_pick)


## planted: 방금 깃발을 꽂은 자리들. first: 이제 막 시작해서 첫 행성을 소개한다
func setup_duel(main: Node, run: Node, planted: Array, first: bool) -> void:
	_main = main
	_run = run
	var rules: RefCounted = run.rules
	var came: String = rules.place()
	var marks: Dictionary = rules.points.duplicate()
	var got: int = rules.gain(planted[0]) if not planted.is_empty() else 0
	if not first:
		run.go_on()
	var last: bool = rules.over()
	setup(_head_words(planted, came, first, last), WIDTH, {"closable": false, "whole": first and rules.wheel})
	if not first:
		body.add_child(Ui.para(_told_words(planted, came, got), WIDTH - 80.0))
	body.add_child(_standing(marks if not first else {}, last))
	if last:
		_finish(planted)
		return
	if rules.wheel:
		if first:
			for words: String in [
				Say.t("이웃에게 인사하고, 놀이를 하고, 숨은 물건을 찾으면 점수가 올라요. 먼저 %d점을 모으면 깃발을 꽂아요.") % Duel.GOAL,
				Say.t("행성에 도착할 때마다 돌림판을 돌려요. 깃발이 하나에서 셋까지 걸려요."),
				Say.t("뒤진 집배원은 도전장을 보낼 수 있어요. 받아들인 행성에서는 이긴 쪽이 깃발을 더 꽂고, 져도 잃는 것은 없어요."),
				Say.t("마지막 행성에는 뒤진 쪽도 따라잡을 만큼 걸려요. 끝까지 해 봐요!"),
			]:
				body.add_child(Ui.para(words, WIDTH - 80.0, Ui.BODY + 2))
		_button = Ui.action(Say.t("첫 행성으로") if first else Say.t("다음 행성으로"), _arrive, 24)
		var line := Ui.row(16)
		line.add_child(_button)
		line.add_child(Ui.button(Say.t("대결 그만두기"), func() -> void: leave.emit(), 24))
		body.add_child(line)
		keep_in_reach(line)
		Ui.focus(_button)
		return
	body.add_child(_next_planet(rules))
	_foot(Say.t("준비됐어요") if run.together else Say.t("%s 먼저 출발!") % Korean.josa(run.hero_name(run.me), "이"))


## 한 컴퓨터에서 번갈아 할 때, 첫 사람이 마치고 다음 사람에게 넘기는 종이
func setup_turn(main: Node, run: Node, done: int) -> void:
	_main = main
	_run = run
	setup(Say.t("이번에는 %s 차례!") % Say.named(run.hero_name(run.me)), 720, {"closable": false})
	var words := Say.t("%s %d점을 모았어요.") % [Korean.josa(run.hero_name(done), "은"), run.rules.points[done]]
	if run.rules.points[done] >= Duel.GOAL:
		words = Say.t("%s %s 만에 깃발에 닿았어요.") % [Korean.josa(run.hero_name(done), "은"), _span(run.rules.spent[done])]
	body.add_child(Ui.para(words, 640.0, Ui.HEAD))
	body.add_child(Ui.para(Say.t("같은 행성을 처음부터 여행해요. 이웃도 숨은 물건도 그대로 있어요."), 640.0))
	_foot(Say.t("출발하기"))


# ───────────────────────── 도착: 돌림판과 도전장 ─────────────────────────

func _arrive() -> void:
	let_go()
	_whole = true
	var rules: RefCounted = _run.rules
	var id: String = rules.place()
	var session: RefCounted = _main.session
	Ui.clear(body)
	heading.text = Say.t("%s에 도착했어요!") % session.catalog.short_name(id)
	Sfx.play("arrive")
	var line := Ui.row(44)
	body.add_child(line)
	_wheel = FlagWheel.new()
	_wheel.setup_flags(Duel.WHEEL, rules.slot(), 460.0, WheelSheet.spin_fact(session, id)["days"] < 0.0)
	_wheel.stopped.connect(tell_dare)
	line.add_child(_wheel)
	var side := Ui.column(14)
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(side)
	var top := Ui.row(20)
	side.add_child(top)
	var picture := Picture.new()
	picture.setup(session, id, Card.subject(session, id), Vector2(170, 126))
	top.add_child(picture)
	var words := Ui.column(4)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_child(words)
	words.add_child(Ui.text(Say.t("행성 %d / %d") % [rules.at + 1, rules.places.size()], Ui.BODY, Ui.INK_SOFT))
	var facts: Array = Card.words(session, id)
	words.add_child(Ui.para(str(facts[0]) if not facts.is_empty() else session.worlds.title(id), SIDE - 190.0))
	side.add_child(_tally())
	_spot = Ui.column(12)
	_spot.custom_minimum_size = Vector2(SIDE, 200)
	_spot.alignment = BoxContainer.ALIGNMENT_END
	_spot.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(_spot)
	tell_dare()


const SIDE := 536.0


## 저마다 지금까지 꽂은 깃발 수
func _tally() -> Control:
	var line := Ui.row(26)
	for seat: int in _run.rules.seats:
		var one := Ui.row(6)
		one.add_child(Ui.text(_run.hero_name(seat), Ui.BODY, Crew.INKS[seat], true))
		one.add_child(_flag_count(_run.rules.score[seat], 28.0))
		line.add_child(one)
	return line


static func _flag_count(count: int, tall: float) -> Control:
	var out := Ui.row(4)
	var flag := Control.new()
	flag.custom_minimum_size = Vector2(tall, tall + 4.0)
	flag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flag.draw.connect(func() -> void: Strip.draw_flag(flag, Vector2(3.0, tall + 2.0), tall, Ui.STAR if count > 0 else Ui.PAPER_EDGE))
	out.add_child(flag)
	out.add_child(Ui.text(str(count), int(tall * 0.86), Ui.INK, true))
	return out


## 돌림판이 멈추었거나 도전장의 형편이 바뀌었다. 지금 할 일을 다시 적는다.
func tell_dare() -> void:
	if _spot == null:
		return
	var rules: RefCounted = _run.rules
	Ui.clear(_spot)
	_wait = null
	if not _wheel.done:
		_spot.add_child(Ui.para(Say.t("돌림판을 돌려 이 행성에 깃발이 몇 개 걸릴지 정해요."), SIDE, Ui.HEAD))
		var turn := Ui.action(Say.t("돌리기"), _wheel.spin, 26)
		_row([turn])
		_pass_to(turn)
		_wheel.queue_redraw()
		return
	var asker: String = _run.hero_name(rules.asker)
	if rules.settled():
		_say_settled(asker)
	elif rules.extra > 0:
		_ask_answer(asker)
	elif _mine(rules.asker):
		_ask_dare(asker)
	else:
		_say_worth()
		_spot.add_child(Ui.para(Say.t("%s 도전장을 쓸지 고르고 있어요.") % Korean.josa(asker, "이"), SIDE))


## 그 자리의 일을 이 컴퓨터에서 고르는가
func _mine(seat: int) -> bool:
	return not _run.together or seat == _run.me


func _say_worth() -> void:
	var rules: RefCounted = _run.rules
	var spun: int = Duel.WHEEL[rules.slot()]
	if rules.worth > spun:
		_big(Say.t("돌림판은 %d개! 하지만 마지막 행성이라 깃발 %d개를 걸어요.") % [spun, rules.worth])
	else:
		_big(Say.t("이 행성에는 깃발 %d개가 걸렸어요.") % rules.worth)


func _big(words: String) -> void:
	var made := Ui.para(words, SIDE, Ui.HEAD)
	made.add_theme_font_override("font", Ui.font("bold"))
	_spot.add_child(made)


func _row(items: Array) -> void:
	var line := Ui.row(12)
	for item: Control in items:
		item.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(item)
	_spot.add_child(line)


func _ask_dare(asker: String) -> void:
	var rules: RefCounted = _run.rules
	_say_worth()
	_spot.add_child(Ui.para(Say.t("%s 도전장을 보낼 수 있어요. 받아들이면 이긴 쪽이 적힌 만큼 더 꽂아요.") % Korean.josa(asker, "은"), SIDE))
	_wish = clampi(_wish, 1, rules.most())
	var count := Ui.text(Say.t("깃발 %d개 더") % _wish, 24, Ui.INK, true)
	var change := func(step: int) -> void:
		_wish = clampi(_wish + step, 1, rules.most())
		count.text = Say.t("깃발 %d개 더") % _wish
		Sfx.play("tick")
	_row([Ui.button("−", change.bind(-1), 24), count, Ui.button("+", change.bind(1), 24)])
	var send := Ui.action(Say.t("도전장 보내기"), func() -> void: _run.choose("dare", _wish, rules.asker), 24)
	_row([send, Ui.button(Say.t("도전장 없이 하기"), func() -> void: _run.choose("skip", 0, rules.asker), 24)])
	_pass_to(send)


func _ask_answer(asker: String) -> void:
	var rules: RefCounted = _run.rules
	_big(Say.t("%s의 도전장: 이긴 쪽이 깃발 %d개 더!") % [asker, rules.extra])
	_spot.add_child(Ui.para(Say.t("져도 깃발을 잃지 않아요. 아무도 받지 않으면 %s 용기의 깃발 하나를 받아요.") % Korean.josa(asker, "이"), SIDE))
	var mine: Array = rules.waiting().filter(_mine)
	if mine.is_empty():
		_spot.add_child(Ui.text(Say.t("친구의 답을 기다려요."), Ui.BODY, Ui.INK_SOFT))
		return
	var seat: int = mine[0]
	_spot.add_child(Ui.text(Say.t("%s, 받을래요?") % _run.hero_name(seat), Ui.BODY + 2, Crew.INKS[seat], true))
	var yes := Ui.action(Say.t("받을게요!"), func() -> void: _run.choose("answer", 1, seat), 24)
	_row([yes, Ui.button(Say.t("이번에는 안 받을래요"), func() -> void: _run.choose("answer", 0, seat), 24)])
	_pass_to(yes)


func _say_settled(asker: String) -> void:
	var rules: RefCounted = _run.rules
	if rules.taken():
		_big(Say.t("도전장을 받았어요! 이기면 깃발 %d개를 꽂아요.") % (rules.worth + rules.extra))
		var out: Array = rules.seats.filter(func(seat: int) -> bool: return seat != rules.asker and not rules.answers.get(seat, false))
		if not out.is_empty():
			_spot.add_child(Ui.para(Say.t("도전장을 받지 않은 집배원은 이기면 %d개를 꽂아요.") % rules.worth, SIDE))
	elif rules.extra > 0:
		_say_worth()
		_spot.add_child(Ui.para(Say.t("아무도 도전장을 받지 않아서 %s 용기의 깃발 하나를 받았어요.") % Korean.josa(asker, "이"), SIDE))
	else:
		_say_worth()
	_foot(Say.t("준비됐어요") if _run.together else Say.t("%s 먼저 출발!") % Korean.josa(_run.hero_name(_run.me), "이"), _spot)


static func _span(seconds: float) -> String:
	return Say.t("%d분 %d초") % [int(seconds) / 60, int(seconds) % 60]


func _head_words(planted: Array, came: String, first: bool, last: bool) -> String:
	if first:
		return Say.t("행성 깃발 대결")
	if last:
		var best: Array = _run.rules.winners()
		if best.size() == 1:
			return Say.t("%s 이겼어요!") % Korean.josa(_run.hero_name(best[0]), "이")
		return Say.t("나란히 이겼어요!")
	if planted.is_empty():
		return Say.t("아무도 꽂지 못했어요")
	if planted.size() > 1:
		return Say.t("깃발을 함께 꽂았어요!")
	return Say.t("%s 깃발을 꽂았어요!") % Korean.josa(_run.hero_name(planted[0]), "이")


func _told_words(planted: Array, came: String, got: int) -> String:
	var name_: String = _main.session.catalog.short_name(came)
	if planted.is_empty():
		return Say.t("%s의 이웃과는 다음에 더 친해져요.") % name_
	if got > 1:
		return Say.t("%s의 이웃과 가장 먼저 친해져서 깃발 %d개를 꽂았어요.") % [name_, got]
	return Say.t("%s의 이웃과 가장 먼저 친해졌어요.") % name_


## 저마다의 모습과 꽂은 깃발. 방금 모은 점수는 이름 옆에 적는다.
func _standing(marks: Dictionary, last: bool) -> Control:
	var line := Ui.row(18)
	var best: Array = _run.rules.winners() if last else []
	for seat: int in _run.rules.seats:
		var card := PanelContainer.new()
		var style := Ui.outline(Crew.INKS[seat], 16, 12, 2, Ui.STAMP_PAPER)
		style.border_width_top = 8
		card.add_theme_stylebox_override("panel", style)
		card.custom_minimum_size.x = 236.0
		var stack := Ui.column(4)
		card.add_child(stack)
		var portrait := Portrait.new()
		portrait.setup(_run.heroes[seat], {"size": Vector2(200, 158), "look": {"helmet": false}, "yaw": 8.0})
		portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		stack.add_child(portrait)
		if seat in best:
			portrait.ready.connect(func() -> void: portrait.figure.cheer(4.0))
		var names := Ui.row(8)
		names.add_child(Ui.title(_run.hero_name(seat), 30))
		names.add_child(Ui.spring())
		if marks.has(seat):
			names.add_child(Ui.text(Say.t("%d점") % marks[seat], Ui.BODY, Ui.INK_SOFT))
		stack.add_child(names)
		if _run.rules.wheel:
			stack.add_child(_flag_count(_run.rules.score[seat], 38.0))
			line.add_child(card)
			continue
		var flags := Control.new()
		flags.custom_minimum_size = Vector2(200, 40)
		flags.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var count: int = _run.rules.flags[seat].size()
		var total: int = _run.rules.places.size()
		flags.draw.connect(func() -> void:
			for slot: int in range(total):
				Strip.draw_flag(flags, Vector2(6.0 + slot * 38.0, 38.0), 34.0, Ui.STAR if slot < count else Ui.PAPER_EDGE)
		)
		stack.add_child(flags)
		line.add_child(card)
	if _run.rules.wheel and not _run.rules.told.is_empty():
		line.add_child(_story())
	return line


## 지나온 행성마다 누가 몇 개를 꽂았는지, 앞으로 몇 곳이 남았는지
func _story() -> Control:
	var rules: RefCounted = _run.rules
	var out := Ui.column(10)
	out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	out.alignment = BoxContainer.ALIGNMENT_CENTER
	for number: int in range(rules.places.size()):
		var line := Ui.row(12)
		out.add_child(line)
		var known: bool = number < rules.told.size()
		var place_ := Ui.text(_main.session.catalog.short_name(rules.places[number]) if known else Say.t("행성 %d / %d") % [number + 1, rules.places.size()], Ui.BODY, Ui.INK if known else Ui.INK_SOFT, known)
		place_.custom_minimum_size.x = 190.0
		line.add_child(place_)
		if not known:
			continue
		var entry: Dictionary = rules.told[number]
		for seat: int in entry["who"]:
			if _run.heroes.has(seat):
				line.add_child(Ui.text(_run.hero_name(seat), Ui.BODY, Crew.INKS[seat], true))
		if not entry["who"].is_empty():
			line.add_child(_flag_count(entry["got"], 24.0))
	var room := MarginContainer.new()
	room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	room.add_theme_constant_override("margin_left", 28)
	room.add_child(out)
	return room


func _next_planet(rules: RefCounted) -> Control:
	var id: String = rules.place()
	var session: RefCounted = _main.session
	var line := Ui.row(28)
	var picture := Picture.new()
	picture.setup(session, id, Card.subject(session, id), Vector2(300, 220))
	line.add_child(picture)
	var words := Ui.column(6)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_child(words)
	words.add_child(Ui.text(Say.t("행성 %d / %d") % [rules.at + 1, rules.places.size()], Ui.BODY, Ui.INK_SOFT))
	words.add_child(Ui.title(session.catalog.short_name(id), 48))
	var facts: Array = Card.words(session, id)
	words.add_child(Ui.para(str(facts[0]) if not facts.is_empty() else session.worlds.title(id), 680.0))
	words.add_child(Ui.para(Say.t("이웃에게 인사하고, 놀이를 하고, 숨은 물건을 찾으면 점수가 올라요. 먼저 %d점을 모으면 깃발을 꽂아요.") % Duel.GOAL, 680.0, Ui.BODY, Ui.INK_SOFT))
	return line


func _foot(words: String, into: Container = body) -> void:
	var line := Ui.row(16)
	_button = Ui.action(words, _press_go, 24)
	line.add_child(_button)
	line.add_child(Ui.button(Say.t("대결 그만두기"), func() -> void: leave.emit(), 24))
	_wait = Ui.text("", Ui.BODY, Ui.INK_SOFT)
	line.add_child(_wait)
	into.add_child(line)
	if into == _spot:
		_pass_to(_button)
	else:
		keep_in_reach(line)
		Ui.focus(_button)


func _press_go() -> void:
	_button.disabled = true
	_button.text = Say.t("친구를 기다려요") if _run.together else _button.text
	go.emit()


func tell_ready(count: int, total: int) -> void:
	if _wait != null:
		_wait.text = Say.t("%d / %d명 준비") % [count, total]


func _finish(_planted: Array) -> void:
	var line := Ui.row(16)
	if _run.leads():
		line.add_child(Ui.action(Say.t("한 번 더 하기"), func() -> void: _main.again_duel(), 24))
	line.add_child(Ui.button(Say.t("방으로 돌아가기") if _run.together else Say.t("같이 놀기로 돌아가기"), func() -> void: leave.emit(), 24))
	body.add_child(line)
	keep_in_reach(line)
	Ui.focus(line.get_child(0))
