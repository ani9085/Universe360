extends "res://scenes/ui/sheet.gd"
## 깃발 대결의 사이 종이. 방금 누가 깃발을 꽂았는지, 저마다 몇 개를 꽂았는지, 다음은 어느 행성인지 알려 준다.

signal go
signal leave

const Korean := preload("res://src/core/korean.gd")
const Duel := preload("res://src/content/duel.gd")
const Card := preload("res://src/content/planet_card.gd")
const Portrait := preload("res://scenes/ui/portrait.gd")
const Picture := preload("res://scenes/ui/planet_picture.gd")
const Crew := preload("res://scenes/surface/crew.gd")
const Strip := preload("res://scenes/together/duel_strip.gd")
const WIDTH := 1120.0

var quiet_toasts := true
var _main: Node
var _run: Node
var _wait: Label
var _button: Button


## planted: 방금 깃발을 꽂은 자리들. first: 이제 막 시작해서 첫 행성을 소개한다
func setup_duel(main: Node, run: Node, planted: Array, first: bool) -> void:
	_main = main
	_run = run
	var rules: RefCounted = run.rules
	var came: String = rules.place()
	var marks: Dictionary = rules.points.duplicate()
	if not first:
		run.go_on()
	var last: bool = rules.over()
	setup(_head_words(planted, came, first, last), WIDTH, {"closable": false})
	if not first:
		body.add_child(Ui.para(_told_words(planted, came), WIDTH - 80.0))
	body.add_child(_standing(marks if not first else {}, last))
	if last:
		_finish(planted)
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


func _told_words(planted: Array, came: String) -> String:
	var name_: String = _main.session.catalog.short_name(came)
	if planted.is_empty():
		return Say.t("%s의 이웃과는 다음에 더 친해져요.") % name_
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
	return line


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


func _foot(words: String) -> void:
	var line := Ui.row(16)
	_button = Ui.action(words, _press_go, 24)
	line.add_child(_button)
	line.add_child(Ui.button(Say.t("대결 그만두기"), func() -> void: leave.emit(), 24))
	_wait = Ui.text("", Ui.BODY, Ui.INK_SOFT)
	line.add_child(_wait)
	body.add_child(line)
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
	Ui.focus(line.get_child(0))
