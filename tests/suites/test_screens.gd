extends RefCounted
## 종이와 쪽지: 읽는 종이가 펼쳐져 있는 동안에는 소식이 위를 덮지 않고, 덮은 다음에 한 번씩만 나온다.

const Main := preload("res://scenes/main/main.gd")
const Toasts := preload("res://scenes/ui/toasts.gd")


## 이름표가 하는 일 가운데 종이를 펼치고 접을 때 부르는 것만
class Tags extends Control:
	var reading := false

	func set_quiet(_level: int) -> void:
		pass

	func refresh(_state: Dictionary) -> void:
		pass


class Game extends Control:
	var quiet_toasts := true


static func run(t: RefCounted) -> void:
	_fresh(t)
	_while_reading(t)
	_crowded(t)
	_outside(t)


## 창을 띄우지 않고 종이와 쪽지만 세운 게임
static func _desk(t: RefCounted) -> Node:
	var main: Node = Main.new()
	main.session = t.session(360, false)
	main.hud = Tags.new()
	main._slow_told = true
	main._in_game = true
	main._sheet_layer = Control.new()
	main._toasts = Toasts.new()
	var root: Node = (Engine.get_main_loop() as SceneTree).root
	for part: Node in [main.hud, main._sheet_layer, main._toasts]:
		root.add_child(part)
	return main


static func _clear(main: Node) -> void:
	for part: Node in [main.hud, main._sheet_layer, main._toasts]:
		part.free()
	main.free()


static func _shown(main: Node) -> Array:
	return main._toasts.get_children().filter(func(slip: Node) -> bool: return not slip.get_meta("leaving", false)).map(func(slip: Node) -> String: return slip.get_meta("told")[0])


## 몇 초가 지난 것처럼. 다 읽을 만큼 뜬 쪽지는 사라진다
static func _pass(main: Node, seconds: float) -> void:
	main._toasts._process(seconds)
	for slip: Node in main._toasts.get_children():
		if slip.get_meta("leaving", false) or main._toasts._clock - float(slip.get_meta("since")) > Toasts.stay(slip.get_meta("told")[0]) + 0.35:
			slip.free()
	for _frame: int in range(4):
		main._process(0.0)


static func _fresh(t: RefCounted) -> void:
	t.suite("screens — 놀이 직후에 종이를 펼치면 쪽지가 비킨다")
	for after: float in [0.0, 0.4, 0.8, 1.2]:
		var main := _desk(t)
		var told: Array = ["별 3개! 친밀도 +30, 연료 +45.", "다음 편지는 화성에 사는 망치에게 가요."]
		main.toast(told[0], "good")
		main.toast(told[1], "letter")
		main._toasts._process(after)
		main.open_sheet(Control.new())
		t.eq(_shown(main), [], "%.1f초 뒤에 펼쳐도 종이 위에 남지 않는다" % after)
		_pass(main, 5.0)
		t.eq(_shown(main), [], "읽는 동안에도 나오지 않는다")
		main.close_sheet()
		_pass(main, 0.1)
		t.eq(_shown(main), told, "덮으면 못 읽은 쪽지가 차례대로 나온다")
		_pass(main, 6.0)
		_pass(main, 1.0)
		t.eq(_shown(main) + main._late_toasts, [], "두 번 나오지는 않는다")
		_clear(main)
	var desk := _desk(t)
	desk.toast("저장했어요.", "good")
	desk._toasts._process(2.0)
	desk.open_sheet(Control.new())
	desk.close_sheet()
	_pass(desk, 0.1)
	t.eq(_shown(desk), [], "이미 읽은 쪽지는 다시 나오지 않는다")
	_clear(desk)


static func _while_reading(t: RefCounted) -> void:
	t.suite("screens — 종이를 읽는 동안 온 쪽지")
	var main := _desk(t)
	main.open_sheet(Control.new())
	main.news("'시간의 화살' 편지가 도착했어요.", "letter")
	main.news("'시간의 화살' 편지가 도착했어요.", "letter")
	main.news("친구가 왔어요!", "good")
	t.eq(_shown(main), [], "저 혼자 온 소식은 기다린다")
	main.toast("이제 '별빛 탐험가'라고 불러요.", "good")
	main.toast("아직 찍을 수 없는 도장이에요.", "error")
	t.eq(_shown(main), ["이제 '별빛 탐험가'라고 불러요.", "아직 찍을 수 없는 도장이에요."], "종이에서 누른 것의 대답은 바로 나온다")
	main.news("방이 닫혔어요.", "error")
	t.ok("방이 닫혔어요." in _shown(main), "고쳐야 할 일은 소식이라도 바로 알린다")
	main.open_sheet(Control.new())
	t.eq(_shown(main), [], "다음 종이로 넘어가면 그 대답도 비킨다")
	main.close_sheet()
	_pass(main, 0.1)
	t.eq(_shown(main), ["이제 '별빛 탐험가'라고 불러요.", "아직 찍을 수 없는 도장이에요.", "방이 닫혔어요."], "먼저 뜬 것부터 세 장")
	_pass(main, 6.0)
	t.eq(_shown(main), ["'시간의 화살' 편지가 도착했어요.", "친구가 왔어요!"], "기다리던 소식이 한 번씩 이어진다")
	_pass(main, 6.0)
	main.news("친구가 돌아갔어요.")
	t.eq(_shown(main), ["친구가 돌아갔어요."], "펼친 종이가 없으면 바로 알린다")
	_clear(main)


static func _crowded(t: RefCounted) -> void:
	t.suite("screens — 쪽지가 한꺼번에 몰려도 잃지 않는다")
	var main := _desk(t)
	var all: Array = ["하나", "둘", "셋", "넷", "다섯"]
	for words: String in all:
		main.toast(words)
	t.eq(_shown(main), all.slice(0, 3), "먼저 온 세 장이 보인다")
	_pass(main, 3.2)
	t.eq(_shown(main), all.slice(3), "나머지는 자리가 나면 나온다")
	_pass(main, 3.2)
	for words: String in all.slice(0, 3):
		main.toast(words)
	main.toast("화물칸이 가득해요.", "error")
	t.eq(_shown(main), ["둘", "셋", "화물칸이 가득해요."], "고칠 일은 자리가 없어도 바로 나온다")
	_pass(main, 3.2)
	t.eq(_shown(main), ["하나"], "그때 밀려난 쪽지도 다시 나온다")
	main.open_sheet(Game.new())
	main.toast("별을 땄어요.")
	t.eq(_shown(main), [], "놀이하는 동안에는 누른 대답도 기다린다")
	main.close_sheet()
	_pass(main, 0.1)
	t.eq(_shown(main), ["하나", "별을 땄어요."], "놀이가 끝나면 모두 나온다")
	_clear(main)


static func _outside(t: RefCounted) -> void:
	t.suite("screens — 첫 화면과 방")
	var main := _desk(t)
	main._in_game = false
	main.toast("친구가 모두 돌아가서 대결을 마쳐요.")
	main.open_sheet(Control.new())
	t.eq(_shown(main), ["친구가 모두 돌아가서 대결을 마쳐요."], "이 종이가 펼쳐진 까닭은 남겨 둔다")
	main.news("친구가 왔어요!", "good")
	t.ok("친구가 왔어요!" in _shown(main), "방에서는 소식이 곧 방의 일이라 바로 알린다")
	_clear(main)
