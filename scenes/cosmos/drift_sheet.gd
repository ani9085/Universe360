extends "res://scenes/ui/sheet.gd"
## 가는 길에 연료가 떨어졌을 때 펴는 종이. 스윙바이, 태양 돛, 이웃의 구조 가운데 하나를 고른다. 셋 다 진짜로 쓰인 방법이다.

const Korean := preload("res://src/core/korean.gd")
const Stamp := preload("res://scenes/ui/stamp.gd")
const Games := preload("res://scenes/games/registry.gd")

const PICTURES := {"swingby": "swingby", "sail": "solar_sail", "friend": "rescue"}
const WIDE := 980.0

var _main: Node


func setup_drift(main: Node) -> Control:
	_main = main
	var session: RefCounted = main.session
	var to: String = session.catalog.short_name(session.state()["ship"]["destination_id"])
	setup(Say.t("연료가 떨어졌어요"), WIDE, {"subtitle": Say.t("%s 가는 길에 배가 힘을 잃었어요. 어떻게 갈까요? 모두 진짜 우주에서 쓰인 방법이에요.") % Korean.josa(to, "으로")})
	for way: Dictionary in session.navigation.drift.ways(session.state()):
		body.add_child(_row(way))
	body.add_child(Ui.gap(2))
	return self


func _row(way: Dictionary) -> Control:
	var drift: RefCounted = _main.session.navigation.drift
	var catalog: RefCounted = _main.session.catalog
	var name_ := ""
	var words := ""
	var button := ""
	var when := Say.t("%d초쯤 걸려요.") % int(way["ticks"])
	match str(way["id"]):
		"swingby":
			name_ = Say.t("스윙바이")
			button = Say.t("행성 스쳐 가기")
			words = Say.t("달리는 행성 뒤를 스쳐 지나가며 빨라져요. 보이저 2호가 이렇게 해왕성까지 갔어요.")
			when = Say.t("빠르면 %d초쯤 걸려요. 잘 스칠수록 빨리 닿아요.") % int(way["ticks"])
			if way["ok"]:
				words = Say.t("%s 뒤를 스쳐 지나가며 빨라져요. 보이저 2호가 이렇게 해왕성까지 갔어요.") % Say.named(catalog.short_name(way["passing"]))
		"sail":
			name_ = Say.t("태양 돛")
			button = Say.t("돛 펴기")
			words = Say.t("얇고 반짝이는 돛으로 별빛을 받아요. 2010년에 이카로스가 이 돛으로 금성 곁을 지나갔어요.")
			when = Say.t("%d초쯤 걸려요. 느리지만 꾸준히 가요.") % int(way["ticks"])
		"friend":
			var home: String = way["helper"]
			var person: String = drift.helper_name(home)
			name_ = Say.t("이웃의 구조")
			button = Say.t("도움 부르기")
			words = Say.t("%s 밧줄을 들고 와요. 어려움에 빠진 우주비행사를 돕는 약속은 1968년부터 있었어요.") % Korean.josa(person, "이")
			when = Say.t("%d초 뒤에 %s 도착해요. 연료도 나눠 줘요.") % [int(way["ticks"]), Say.named(catalog.short_name(home)) + Say.t("에")]
	var line := Ui.row(24)
	line.add_child(_picture(way["id"], way["ok"]))
	var middle := Ui.column(4)
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	middle.add_child(Ui.title(name_, 28, Ui.INK if way["ok"] else Ui.INK_SOFT))
	middle.add_child(Ui.para(words, 540, Ui.BODY, Ui.INK if way["ok"] else Ui.INK_SOFT))
	middle.add_child(Ui.para(when if way["ok"] else way["why"], 540, Ui.SMALL, Ui.INK_SOFT if way["ok"] else Ui.INK))
	line.add_child(middle)
	var act := Ui.button(button, func() -> void: _choose(way["id"]))
	act.custom_minimum_size.x = 190
	act.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	act.disabled = not way["ok"]
	line.add_child(act)
	return line


func _picture(id: String, on: bool) -> Control:
	var stamp := Stamp.new()
	stamp.setup(_main.session.letters.letter(PICTURES[id]), 118, {"owned": true, "marked": false, "number": 0})
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(118, 136)
	holder.add_child(stamp)
	holder.modulate.a = 1.0 if on else 0.45
	return holder


func _choose(id: String) -> void:
	var session: RefCounted = _main.session
	if id != "swingby":
		_main.close_sheet()
		session.dispatch({"type": "CHOOSE_WAY", "way": id})
		return
	play_swingby(_main)


## 스윙바이 놀이를 편다. 그만두면 배는 그대로 떠 있고, 날아가는 종이에서 다시 고를 수 있다.
static func play_swingby(main: Node, forced_tier: int = -1) -> void:
	var session: RefCounted = main.session
	var ship: Dictionary = session.state()["ship"]
	var tier: int = forced_tier if forced_tier >= 0 else clampi(int(session.state()["voyage"]["swingby"]), 0, 2)
	var game := Games.create("swingby")
	game.setup_game(main, {"place": ship["body_id"], "hero": session.hero_id(), "tier": tier, "first": session.navigation.drift.passing_body(ship)})
	game.finished.connect(func(stars: int) -> void:
		main.hush(false)
		main.close_sheet()
		if stars >= 1:
			session.dispatch({"type": "CHOOSE_WAY", "way": "swingby", "stars": stars})
	)
	game.wants_fresh.connect(func() -> void: main.blink(play_swingby.bind(main, forced_tier), true))
	main.open_sheet(game)
	main.hush(game.quiet_music)
