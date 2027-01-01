extends RefCounted
## 종이와 쪽지: 읽는 종이가 펼쳐져 있는 동안에는 소식이 위를 덮지 않고, 덮은 다음에 한 번씩만 나온다.

const Main := preload("res://scenes/main/main.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Pins := preload("res://scenes/ui/pins.gd")
const Toasts := preload("res://scenes/ui/toasts.gd")
const SurfaceView := preload("res://scenes/surface/surface_view.gd")
const Walker := preload("res://scenes/surface/walker.gd")
const Neighbours := preload("res://scenes/surface/neighbours.gd")
const Figure := preload("res://scenes/characters/figure.gd")
const Greetings := preload("res://src/content/greetings.gd")
const HelloAct := preload("res://scenes/surface/hello_act.gd")
const Schema := preload("res://src/contracts/schema.gd")
const ChartLabels := preload("res://scenes/cosmos/chart_labels.gd")

const LENS := 44.0            ## 카메라의 화각(walker.gd)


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
	_uncovered(t)
	_under_title(t)
	_pointers(t)
	_slips(t)
	_fold_title(t)
	_score_sky(t)
	_narrow_again(t)
	_planet_names(t)
	_while_reading(t)
	_crowded(t)
	_once(t)
	_in_turn(t)
	_outside(t)
	_family_marks(t)
	_late_picture(t)
	_faces(t)
	_on_tiptoe(t)
	_pointing(t)
	_welcome(t)
	_closest(t)


## 첫 지도를 태양계 넓이로 돌려 놓은 두 시점. 칼리스토 자체는 목성에서 54px쯤 떨어져 있다.
static func _planet_names(t: RefCounted) -> void:
	t.suite("screens — 천체와 이름표를 따로 누르기")
	var port := SubViewport.new()
	port.size = Vector2i(1920, 1080)
	(Engine.get_main_loop() as SceneTree).root.add_child(port)
	var camera := Camera3D.new()
	camera.fov = 40.0
	port.add_child(camera)
	var labels := ChartLabels.new()
	port.add_child(labels)
	var planet := Vector2(768.2, 602.9)
	var per_pixel := 2.0 * tan(deg_to_rad(camera.fov) * 0.5) * 100.0 / port.size.y
	for moon: Vector2 in [Vector2(729.8, 565.1), Vector2(727.1, 566.6)]:
		labels.show_marks([
			{"key": "planet", "words": "목성", "kind": "stop", "rank": 3, "at": camera.project_position(planet, 100), "radius": 17 * per_pixel},
			{"key": "moon", "words": "칼리스토", "kind": "name", "rank": 8, "at": camera.project_position(moon, 100), "radius": 4.3 * per_pixel},
		], camera)
		t.eq(labels.pick(planet), "planet", "목성 한가운데를 누르면 목성")
		t.eq(labels.pick(planet + Vector2(-12, 0)), "planet", "목성 왼쪽도 목성")
		t.eq(labels.pick(moon), "moon", "달도 몸통을 눌러 고른다")
		for tag: Dictionary in labels._shown:
			t.ok(not tag["hidden"], "빈자리가 있으면 이름표를 숨기지 않는다")
			t.eq(labels.pick(tag["box"].get_center()), tag["key"], "옮긴 이름표도 누를 수 있다")
	# 달 이름표가 갈 수 있는 네 방향에 천체가 하나씩 있다. 목적지는 숨기지도, 다른 별 위에 덮지도 않는다.
	var mid := Vector2(950, 525)
	var marks := [{"key": "aim", "words": "달", "kind": "aim", "rank": 0, "at": camera.project_position(mid, 100), "radius": 6 * per_pixel}]
	for dir: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.RIGHT, Vector2.LEFT]:
		var at := mid + dir * 37.0
		marks.append({"key": str(dir), "words": "별", "kind": "name", "rank": 7, "at": camera.project_position(at, 100), "radius": 7 * per_pixel})
	labels.show_marks(marks, camera)
	for entry: Dictionary in labels._shown:
		t.eq(labels.pick(entry["at"]), entry["key"], "목적지 이름표가 다른 별을 가리지 않는다")
	t.eq(labels.pick(labels._shown[0]["box"].get_center()), "aim", "밀려난 목적지 이름표도 누를 수 있다")
	port.free()


## 물건 바로 앞에 서면 조금 떨어진 이웃보다 그 물건이 먼저다. 이웃과 마주 서면 이웃이 먼저다
static func _closest(t: RefCounted) -> void:
	t.suite("screens — 가까운 것 가운데 고르기")
	var picked := func(fars: Dictionary) -> String:
		return SurfaceView._pick(fars.keys().map(func(kind: String) -> Dictionary: return {"kind": kind, "far": fars[kind]})).get("kind", "")
	t.eq(picked.call({}), "", "아무것도 가깝지 않으면 고르지 않는다")
	t.eq(picked.call({"talk": 0.9, "rack": 0.4}), "rack", "분류대 바로 앞이면 떨어져 있는 이웃보다 분류대")
	t.eq(picked.call({"talk": 0.2, "rack": 0.8}), "talk", "이웃과 마주 서면 이웃")
	t.eq(picked.call({"talk": 0.2, "rack": -0.2}), "rack", "찾은 봉투를 꽂으러 왔으면 곁에 누가 있어도 분류대")
	t.eq(picked.call({"talk": -1.0, "bundle": 0.1}), "talk", "첫 편지를 받기 전에는 국장님")
	t.eq(picked.call({"ship": 2.0, "place": 3.0, "talk": 0.99}), "talk", "로켓과 이야기판은 다른 할 일이 없을 때만")
	t.eq(picked.call({"place": 3.0, "ship": 2.0}), "ship", "둘 가운데는 로켓이 먼저")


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


## 갈 곳을 알려 주는 이름표가 단추와 종이 밑에 숨지 않는다
static func _uncovered(t: RefCounted) -> void:
	t.suite("screens — 갈 곳 이름표")
	var jump := Rect2(1700, 920, 180, 220)
	var tools := Rect2(1450, 1060, 440, 120)
	var card := Rect2(1390, 30, 490, 260)
	var covers := [card, tools, jump]
	for at: Vector2 in [Vector2(1730, 900), Vector2(1500, 1090), Vector2(1600, 100), Vector2(1760, 270), Vector2(900, 600)]:
		var tag := Rect2(at, Vector2(140, 36))
		var put := Rect2(Pins.clear_of(tag, covers, 1200.0), tag.size)
		t.ok(covers.all(func(cover: Rect2) -> bool: return not cover.intersects(put)), "이름표가 덮이지 않는다 %s" % at)
		t.ok(Rect2(0, 0, 1920, 1200).encloses(put), "이름표가 화면 안에 있다 %s" % at)
	t.ok(Pins.clear_of(Rect2(900, 600, 140, 36), covers, 1200.0) == Vector2(900, 600), "덮이지 않으면 그대로 둔다")
	var hull := Rect2(524, 400, 166, 370)
	var chief := Rect2(510, 486, 175, 37)
	var nearest := Pins.clear_of(chief, [hull], 1200.0)
	t.ok(nearest.y >= 14.0 and nearest.y + chief.size.y < hull.position.y, "로켓 뒤 국장님 이름표가 착륙장까지 내려가지 않는다")
	var above := Rect2(445, 0, 256, 400)
	t.ok(Pins.clear_of(chief, [hull, above], 1200.0).y > hull.end.y, "윗자리에 다른 종이가 있으면 아래로 비킨다")


## 긴 마을 소개가 별길 이름표와 만나는 휴대폰. 소개에 가려도 안내할 곳은 보인다.
## 보이지 않는 것의 이름표는 걸어갈 쪽을 가리킨다. 위가 앞, 오른쪽이 오른쪽, 아래가 뒤.
static func _pointers(t: RefCounted) -> void:
	t.suite("screens — 어느 쪽으로 걸을지 가리키는 화살표")
	var port := SubViewport.new()
	port.size = Vector2i(1920, 1080)
	(Engine.get_main_loop() as SceneTree).root.add_child(port)
	var camera := Camera3D.new()
	port.add_child(camera)
	var pins := Pins.new()
	port.add_child(pins)
	const BIG := 160.0
	# 행성 꼭대기에 서서 -Z 쪽을 조금 내려다본다
	camera.look_at_from_position(Vector3(0, BIG + 8.0, 0), Vector3(0, BIG, -20.0))
	var on := func(ahead: float, right: float) -> Vector3:
		return Vector3(sin(right / BIG), cos(right / BIG) * cos(ahead / BIG), -sin(ahead / BIG)).normalized() * BIG
	for case: Array in [["앞", on.call(200.0, 0.0), 0.0], ["오른쪽", on.call(0.0, 90.0), PI / 2], ["왼쪽", on.call(0.0, -90.0), -PI / 2]]:
		t.near(Pins.heading(camera.global_transform, case[1]), case[2], 0.02, "%s에 있는 것은 그쪽을 가리킨다" % case[0])
	t.near(absf(Pins.heading(camera.global_transform, on.call(-80.0, 0.0))), PI, 0.02, "뒤에 있는 것은 아래를 가리킨다")
	var shows := func(at: Vector3, extra: Dictionary = {}) -> Array:
		var pin := {"key": "p", "at": at, "words": "절구", "icon": "letter", "up": at.normalized(), "edge": true}
		pin.merge(extra, true)
		pins.show_pins([pin], camera)
		var tag: Control = pins._tags["p"]
		return [(tag.get_meta("turn") as Control).visible, (tag.get_meta("picture") as Control).visible]
	t.eq(shows.call(on.call(18.0, 0.0)), [false, true], "눈앞에 보이는 것은 그림으로 알린다")
	t.eq(shows.call(on.call(-60.0, 0.0)), [true, false], "등 뒤에 있는 것은 화살표로 알린다")
	t.eq(shows.call(on.call(190.0, 0.0)), [true, false], "지평선 너머에 있는 것도 화살표로 알린다")
	port.free()


static func _under_title(t: RefCounted) -> void:
	t.suite("screens — 도착한 곳의 소개와 이름표")
	var port := SubViewport.new()
	port.size = Vector2i(1920, 864)
	(Engine.get_main_loop() as SceneTree).root.add_child(port)
	var camera := Camera3D.new()
	port.add_child(camera)
	var pins := Pins.new()
	port.add_child(pins)
	t.eq(pins.size, Vector2(port.size), "화폭은 휴대폰의 가로세로를 따른다")
	var door := {"key": "road", "at": camera.project_position(Vector2(751, 245), 45), "words": "Sternenweg-Lauf"}
	var title := Rect2(696, 48, 470, 210)
	pins.show_pins([door], camera)
	var at: Vector2 = pins._tags["road"].get_global_rect().get_center()
	t.eq(pins.key_at(at), "road", "소개가 없으면 별길 이름표가 눌린다")
	pins.show_pins([door], camera, [title])
	t.eq(pins.key_at(at), "", "소개 중에는 가린 이름표가 눌리지 않는다")
	var small: Control = pins._tags["road"]
	t.ok(not small.visible or not title.intersects(small.get_global_rect()), "별길과 달 마을 소개 글자가 겹치지 않는다")
	var wheel := {"key": "wheel", "at": camera.project_position(Vector2(1060, 254), 45), "words": "행성 돌림판"}
	pins.show_pins([door, wheel], camera, [title])
	t.eq(pins.key_at(Vector2(1060, 232)), "", "금성 마을 소개 뒤의 돌림판도 눌리지 않는다")
	var far := {"key": "post", "at": door["at"], "words": "절구", "edge": true}
	for turn: Array in [[door, far], [far, door]]:
		pins.show_pins(turn, camera, [title])
		var aim: Control = pins._tags["post"]
		t.ok(aim.visible and not title.intersects(aim.get_global_rect()), "받는 이 이름은 소개 밑으로 비킨다")
		t.eq(pins.key_at(aim.get_global_rect().get_center()), "post", "다른 이름표가 먼저 생겨도 받는 이에게 간다")
		pins.show_pins(turn, camera)
		t.eq(pins.key_at(at), "post", "소개가 끝나도 받는 이와 겹치면 받는 이가 먼저다")
		t.ok(not small.visible or not small.get_global_rect().intersects(aim.get_global_rect()), "두 이름표가 한 줄로 포개지지 않는다")
	pins.show_pins([door], camera)
	t.eq(pins.key_at(at), "road", "가린 것이 없어지면 다시 보이고 눌린다")
	# 휴대폰에서 로켓을 가까이 보면 같은 세로줄에는 빈자리가 없을 때가 있다.
	var filled := [Rect2(559, 0, 339, 232), Rect2(660, 201, 165, 663)]
	pins.show_pins([far], camera, filled)
	var side: Rect2 = pins._tags["post"].get_global_rect()
	t.ok(Rect2(Vector2.ZERO, pins.size).grow(-13.0).encloses(side), "목적지를 위아래로 피할 수 없을 때도 화면 안으로 보낸다")
	t.ok(filled.all(func(r: Rect2) -> bool: return not side.intersects(r)), "목적지는 소개 글과 로켓 옆으로 비킨다")
	t.eq(pins.key_at(side.get_center()), "post", "옆으로 비킨 곳에서 목적지가 눌린다")
	port.free()


## 금성의 긴 이름 뒤에 수성으로 온 때. 전 마을 종이가 넓은 채로 남으면 첫 글자를 덮는다.
static func _narrow_again(t: RefCounted) -> void:
	t.suite("screens — 앞 마을 이름에 늘어난 종이")
	var hud := preload("res://scenes/ui/hud.gd").new()
	var port := SubViewport.new()
	port.size = Vector2i(1920, 864)
	(Engine.get_main_loop() as SceneTree).root.add_child(port)
	port.add_child(hud)
	hud.setup(t.session(755524, false), Main.new())
	hud._place.scale = Vector2.ONE * 1.3
	hud._task.scale = Vector2.ONE * 1.3
	hud._task.pivot_offset_ratio = Vector2(1, 0)
	for paper: Control in [hud._place, hud._task]:
		paper.size = paper.get_combined_minimum_size() + Vector2(80, 20)
	hud._task.position.x = hud.size.x - 36.0 - hud._task.size.x
	var sky := hud.sky()
	t.ok(sky.x >= hud._place.get_global_rect().end.x - 1.0, "이름표가 지금 덮는 자리부터 비운다")
	t.ok(sky.y <= hud._task.get_global_rect().position.x + 1.0, "할 일 종이 왼쪽까지 비운다")
	var right: float = hud._task.get_global_rect().end.x
	var papers := hud.papers()
	t.ok(papers.has(hud._task.get_global_rect()), "지도 이름표도 손가락에 맞춰 커진 종이를 피한다")
	for paper: Control in [hud._place, hud._task]:
		paper.minimum_size_changed.emit()
		t.ok(paper.size.is_equal_approx(paper.get_combined_minimum_size()), "짧은 이름에는 종이도 줄인다")
	t.ok(absf(hud._task.get_global_rect().end.x - right) <= 1.0, "짧은 할 일도 오른쪽 테두리에서 안쪽으로 줄인다")
	hud._main.free()
	port.free()


static func _score_sky(t: RefCounted) -> void:
	t.suite("screens — 깃발 점수판을 비킨 하늘과 이름표")
	var main := Main.new()
	main.view = Node3D.new()
	var hud := preload("res://scenes/ui/hud.gd").new()
	var port := SubViewport.new()
	port.size = Vector2i(1920, 864)
	(Engine.get_main_loop() as SceneTree).root.add_child(port)
	port.add_child(hud)
	hud._main = main
	hud.size = Vector2(1920, 864)
	hud._place = PanelContainer.new()
	hud._task = Control.new()
	hud._tools = HBoxContainer.new()
	hud._help = PanelContainer.new()
	hud._hunt = PanelContainer.new()
	hud._prompt = PanelContainer.new()
	for item: Control in [hud._place, hud._task, hud._tools, hud._help, hud._hunt, hud._prompt]:
		hud.add_child(item)
		item.hide()
	var score := Control.new()
	hud.show_score(score)
	score.position = Vector2(1360, 32)
	score.size = Vector2(524, 160)
	hud._place.show()
	hud._place.size = Vector2(536, 180)
	t.eq(hud.sky(), Vector2(536, 1360), "이오에 내리면 점수판 앞까지만 제목을 쓴다")
	t.ok(score.get_rect() in hud.covers(), "이웃의 이름도 점수를 비킨다")
	t.ok(hud._covered(Vector2(1400, 90)), "점수 위에서 걷기를 시작하지 않는다")
	score.hide()
	t.eq(hud.sky().y, 1920.0, "가린 점수판은 하늘 너비에서 빼지 않는다")
	for item: Control in [hud._task, hud._tools]:
		item.show()
	hud._task.size = Vector2(300, 90)
	hud._tools.size = Vector2(400, 120)
	t.eq(hud.papers().size(), 2, "할 일 종이와 단추는 이름표가 비킨다")
	hud._level = 1
	t.eq(hud.papers().size(), 1, "종이를 펼쳐 단추를 치우면 그 자리는 빈자리다")
	hud._level = 3
	t.eq(hud.papers().size(), 0, "꾸미는 동안에는 할 일 종이 자리도 빈자리다")
	hud._level = 0
	score.free()
	t.ok(not hud._covered(Vector2(1400, 90)), "대결이 끝나면 그 자리를 돌려준다")
	port.free()
	main.view.free()
	main.free()


class ArrivalSky extends Control:
	var space := Vector2(540, 1240)

	func sky() -> Vector2:
		return space


class ArrivalHost extends Node:
	var hud := ArrivalSky.new()

	func _init() -> void:
		add_child(hud)


class ArrivalWords extends RefCounted:
	var worlds: RefCounted:
		get:
			return self

	func title(_place: String) -> String:
		return "Poste Lumière d'Étoile"

	func is_exo(_place: String) -> bool:
		return false

	func arrive_text(_place: String) -> String:
		return "조금만 기다리면 보여요. 하늘에 담긴 편지예요."


static func _fold_title(t: RefCounted) -> void:
	t.suite("screens — 도착한 뒤 화면을 접거나 펴기")
	const Device := preload("res://src/ui/touch.gd")
	var old := [Device.on, Device.grow, Device.side]
	var scene := SurfaceView.new()
	var host := ArrivalHost.new()
	var window := SubViewport.new()
	window.size = Vector2i(1920, 864)
	(Engine.get_main_loop() as SceneTree).root.add_child(window)
	window.add_child(host)
	scene._main = host
	scene._session = ArrivalWords.new()
	host.hud.size = Vector2(1920, 864)
	Device.on = true
	Device.side = 0.0
	var title := VBoxContainer.new()
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.grow_horizontal = Control.GROW_DIRECTION_BOTH
	host.hud.add_child(title)
	scene._title = title
	for zoom: float in [1.0, 1.3, 1.0, 1.3, 1.3]:
		Device.grow = zoom
		scene._fill_title(true, title)
		t.eq(title.get_child_count(), 2, "한 번만 붙은 이름과 소개")
		t.ok(title.size.x > 0.0 and title.size == title.get_combined_minimum_size(), "글 크기가 바뀌지 않아도 이름을 담은 만큼 자리를 차지한다")
		var center := 960.0 + (title.offset_left + title.offset_right) * 0.5
		t.ok(absf(center - (890.0 if zoom > 1.1 else 960.0)) < 1.0, "바뀐 하늘의 가운데에 다시 붙인다")
	Device.grow = 1.0
	Device.side = 82.0
	scene._fill_title(false, title)
	t.eq(title.get_child_count(), 1, "다시 찾아온 곳은 이름만 보인다")
	t.ok(absf(960.0 + (title.offset_left + title.offset_right) * 0.5 - 890.0) < 1.0, "카메라 구멍이 있으면 이름도 하늘에 맞춰 옮긴다")
	var next := Label.new()
	scene._title = next
	scene._fill_title(true, title)
	t.eq(next.get_child_count(), 0, "늦게 온 크기 소식은 다음 인사를 덮지 않는다")
	next.free()
	title.free()
	host.free()
	window.free()
	scene.free()
	Device.on = old[0]
	Device.grow = old[1]
	Device.side = old[2]


static func _slips(t: RefCounted) -> void:
	t.suite("screens — 도착 소개와 행성 카드의 긴 문장")
	const Card := preload("res://scenes/ui/planet_card_sheet.gd")
	var card := Card.new()
	var short := "타이탄"
	var long := "Der orange Dunst ist dick wie eine Decke.\n" + "구름 아래로 내려와요. ".repeat(6)
	for words: String in [short, long]:
		var before := Node.get_orphan_node_ids().size()
		var note := SurfaceView._arrival_line(words, 420)
		t.eq(note.autowrap_mode != TextServer.AUTOWRAP_OFF, words == long, "긴 소개만 줄을 바꾼다")
		note.free()
		t.eq(Node.get_orphan_node_ids().size(), before, "소개를 접으면 첫 줄도 남지 않는다")
		for more: String in ["", "하루"]:
			before = Node.get_orphan_node_ids().size()
			var slip: Control = card._value(words, more, 310)
			var value: Label = slip if more.is_empty() else slip.get_child(0)
			t.eq(value.autowrap_mode != TextServer.AUTOWRAP_OFF, words == long, "긴 값만 줄을 바꾼다")
			slip.free()
			t.eq(Node.get_orphan_node_ids().size(), before, "행성 카드를 접으면 덧붙임이 있어도 첫 줄이 남지 않는다")
	card.free()
	# 글자를 아주 크게 재기만 해도 엔진은 그 크기의 그림을 글자마다 만들어 쥔다. 세계를 돌수록 메모리가 수백 MB씩 늘었다.
	SurfaceView._arrival_line(long + "\n두꺼운 얼음 밑에 바다가 있어요.", 420).free()
	var biggest := 0
	for kind: String in Ui._fonts:
		biggest = maxi(biggest, _biggest(Ui._fonts[kind]))
	t.ok(biggest > 0 and biggest <= 200, "글자를 200보다 크게 그려 쥐고 있지 않다(가장 큰 것 %d)" % biggest)


## 글꼴과 그 뒤를 받치는 글꼴이 지금까지 그려 둔 글자 가운데 가장 큰 크기
static func _biggest(face: Font) -> int:
	var out := 0
	if face is FontVariation and face.base_font != null:
		out = _biggest(face.base_font)
	elif face is FontFile:
		for slot: int in range(face.get_cache_count()):
			for size: Vector2i in face.get_size_cache_list(slot):
				out = maxi(out, size.x)
	for more: Font in face.fallbacks:
		out = maxi(out, _biggest(more))
	return out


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
		t.eq(_shown(main), told.slice(0, 1), "덮으면 못 읽은 쪽지가 한 장 나온다")
		_pass(main, 1.0)
		t.eq(_shown(main), told.slice(0, 1), "읽는 동안에는 다음 것이 기다린다")
		_pass(main, 1.2)
		t.eq(_shown(main), told, "읽을 만큼 지나면 다음 것이 이어진다")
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
	for words: String in ["이제 '별빛 탐험가'라고 불러요.", "아직 찍을 수 없는 도장이에요.", "방이 닫혔어요.", "'시간의 화살' 편지가 도착했어요.", "친구가 왔어요!"]:
		t.eq(_shown(main), [words], "기다리던 소식이 한 장씩 이어진다")
		_pass(main, 6.0)
	t.eq(_shown(main) + main._late_toasts, [], "모두 한 번씩만 나온다")
	main.news("친구가 돌아갔어요.")
	t.eq(_shown(main), ["친구가 돌아갔어요."], "펼친 종이가 없으면 바로 알린다")
	_clear(main)


static func _crowded(t: RefCounted) -> void:
	t.suite("screens — 쪽지가 한꺼번에 몰려도 잃지 않는다")
	var main := _desk(t)
	var all: Array = ["하나", "둘", "셋", "넷", "다섯"]
	for words: String in all:
		main.toast(words)
	for words: String in all:
		t.eq(_shown(main), [words], "여행하는 동안에는 한 장씩 차례대로 나온다")
		_pass(main, 3.2)
	main.toast("하나")
	main.toast("화물칸이 가득해요.", "error")
	t.eq(_shown(main), ["하나", "화물칸이 가득해요."], "고칠 일은 앞 쪽지를 기다리지 않는다")
	_pass(main, 6.0)
	main.open_sheet(Control.new())
	for words: String in all.slice(0, 3):
		main.toast(words)
	t.eq(_shown(main), all.slice(0, 3), "종이에서 누른 것의 대답은 세 장까지 함께 보인다")
	main.toast("화물칸이 가득해요.", "error")
	t.eq(_shown(main), ["둘", "셋", "화물칸이 가득해요."], "고칠 일은 자리가 없어도 바로 나온다")
	_pass(main, 6.0)
	main.close_sheet()
	_pass(main, 0.1)
	t.eq(_shown(main), ["하나"], "그때 밀려난 쪽지도 다시 나온다")
	main.open_sheet(Game.new())
	main.toast("별을 땄어요.")
	t.eq(_shown(main), [], "놀이하는 동안에는 누른 대답도 기다린다")
	main.close_sheet()
	_pass(main, 0.1)
	t.eq(_shown(main) + main._late_toasts.map(func(slip: Array) -> String: return slip[0]), ["별을 땄어요."], "놀이가 끝나면 그동안 온 것만 나온다. 놀이 앞에 떴던 것은 두고 온다")
	_clear(main)


## 앞 놀이에서 뜬 탱크 소식이 다음 놀이를 마친 지도에 다시 떴다(2027-01-01, 여덟 번째 심사)
static func _once(t: RefCounted) -> void:
	t.suite("screens — 한 번 뜬 소식은 다음 놀이 뒤에 되풀이하지 않는다")
	var main := _desk(t)
	main.news("이제 단짝이에요. 연료 탱크가 170으로 커졌어요.", "warm")
	main.news("'시간의 화살' 편지가 도착했어요.", "letter")
	main.news("아직 뜨지 않은 소식", "warm")
	_pass(main, 0.3)
	t.eq(_shown(main).size(), 1, "한 장씩 뜬다")
	main.open_sheet(Game.new())
	main.close_sheet()
	_pass(main, 0.1)
	t.eq(_shown(main) + main._late_toasts.map(func(slip: Array) -> String: return slip[0]), ["'시간의 화살' 편지가 도착했어요.", "아직 뜨지 않은 소식"], "짧게라도 뜬 소식은 두고, 아직 못 뜬 것과 편지만 남는다")
	main.news("이제 단짝이에요. 연료 탱크가 170으로 커졌어요.", "warm")
	t.ok(main._toasts.times("이제 단짝이에요. 연료 탱크가 170으로 커졌어요.") == 0 and main._late_toasts.size() == 2, "새로 온 소식이면 같은 말이라도 다시 알린다")
	_clear(main)
	# 종이를 여러 번 폈다 접어도 같은 말은 두 번까지만 뜬다
	var again := _desk(t)
	again.toast("다음 편지는 화성에 사는 망치에게 가요.", "letter")
	var seen := 0
	for _turn: int in range(4):
		_pass(again, 0.3)
		seen += _shown(again).size()
		again.open_sheet(Control.new())
		again.close_sheet()
	t.eq([seen, _shown(again) + again._late_toasts], [2, []], "읽다 만 쪽지도 두 번까지만 뜬다")
	_clear(again)


## 첫 편지를 전하고 첫 놀이까지 하고 나오면 그동안의 소식이 한꺼번에 밀려 있다
static func _in_turn(t: RefCounted) -> void:
	t.suite("screens — 밀린 소식은 온 차례대로, 낡은 것은 빼고")
	var main := _desk(t)
	var state: Dictionary = main.session.state().duplicate(true)
	var level := func(words: String) -> void:
		Schema.add_log(state, "LEVEL", words, "sol.earth.moon")
		main._tell_log(state)
		main._last_log_seq = int(state["log_seq"])
	main.open_sheet(Game.new())                                    # 답장을 읽는 동안
	level.call("이제 아는 사이예요. 연료 탱크가 50으로 커졌어요.")
	main._on_notice("절구에게 편지를 전했어요.", "good")
	main._on_command_done("DELIVER", true)
	main.news("'시간의 화살' 편지가 도착했어요.", "letter")
	main.open_sheet(Game.new())                                    # 이어서 한 놀이
	main.close_sheet()
	level.call("이제 친구예요. 연료 탱크가 60으로 커졌어요.")
	main._on_notice("별 3개!", "good")
	main.toast("다음 편지는 화성에 사는 망치에게 가요.", "letter")
	_pass(main, 0.1)
	for words: String in ["'시간의 화살' 편지가 도착했어요.", "이제 친구예요. 연료 탱크가 60으로 커졌어요.", "별 3개!", "다음 편지는 화성에 사는 망치에게 가요."]:
		t.eq(_shown(main), [words], "온 차례대로 한 장씩 나온다")
		_pass(main, 6.0)
	t.eq(_shown(main) + main._late_toasts, [], "낡은 소식은 나오지 않는다")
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
	# 출발할 수 없던 까닭은 다시 떠난 뒤까지 남으면 안 된다. 다른 소식의 시간은 그대로다.
	var again := _desk(t)
	again._in_game = false
	again._view_ui = Control.new()
	again.toast("친구가 왔어요!", "good")
	t.ok(not again.start_new("missing") and _shown(again).size() == 2, "출발할 수 없으면 그 자리에서 알린다")
	again._enter_game()
	t.eq(_shown(again) + again._late_toasts, ["친구가 왔어요!"], "출발하면 지난 출발의 실패만 거둔다")
	again._in_game = false
	t.ok(not again.start_new("missing"), "같은 실수면 한 번 더 알려 준다")
	for line: String in ["가", "나", "다"]:
		again.toast(line, "error")
	t.ok(again._late_toasts.size() == 2, "못 읽은 출발 안내가 뒤로 밀렸다")
	again._enter_game()
	t.eq(again._late_toasts, [["친구가 왔어요!", "good"]], "기다리는 쪽지도 지난 출발의 실패만 거둔다")
	again._view_ui.free()
	_clear(again)


## 그림을 미뤘다가 나중에 고른 순간. 닫았다가 다시 편 봉투와 같은 수, 같은 그림이어야 한다.
static func _late_picture(t: RefCounted) -> void:
	const Say := preload("res://src/core/say.gd")
	const Paper := preload("res://scenes/ui/envelope_sheet.gd")
	t.suite("screens — 미룬 그림을 보태면 장수도 함께 바뀐다")
	var saved: String = Say.tongue
	var main := _desk(t)
	for language: String in Say.TONGUES:
		Say.use(language)
		for mail: int in [1, 2, 3]:
			t.patch(main.session, func(state: Dictionary) -> void:
				state["mail"] = mail
				state["mark"] = "")
			var paper := Paper.new()
			paper.setup_envelope(main)
			var count := paper.subheading
			var before := count.text
			var pick: Node = paper._acts.get_child(0)
			var mark: String = Schema.MARKS[mail - 1]
			pick.picked.emit(mark)
			t.eq(main.session.state()["mark"], mark, "그림이 남는다(%s)" % language)
			var again := Paper.new()
			again.setup_envelope(main)
			var now := again.subheading
			t.ok(before != now.text and count.text == now.text, "고른 직후와 다시 열었을 때 장수가 같다(%s %d)" % [language, mail])
			paper._show(false)
			paper._show(true)
			t.eq(count.text, now.text, "앞뒤를 바꾸어도 장수가 맞다(%s %d)" % [language, mail])
			again.free()
			paper.free()
	Say.use(saved)
	t.patch(main.session, func(state: Dictionary) -> void: state["mark"] = "")
	var waiting := Paper.new()
	waiting.setup_envelope(main)
	var old := waiting.subheading.text
	t.ok(main.session.dispatch({"type": "MARK", "mark": "hands"})["ok"], "다른 자리에서 먼저 고른다")
	t.ok(waiting.subheading.text != old and waiting._acts.get_child(0) is Button, "이미 뜬 고르기도 접고 같은 그림을 내놓는다")
	waiting._show(false)
	t.patch(main.session, func(state: Dictionary) -> void: state["mail"] = 4)
	t.ok(not waiting._back and waiting.subheading.text.contains("4"), "다른 자리에서 전해도 앞면을 유지하고 그림 수만 올린다")
	var still := waiting._face
	t.fuel(main.session, 50)
	t.ok(waiting._face == still, "봉투가 같으면 다시 만들지 않는다")
	t.patch(main.session, func(state: Dictionary) -> void: state["mark"] = "")
	t.ok(waiting._back and waiting._acts.get_child_count() == 1 and waiting._acts.get_child(0) is Paper.MarkPick, "아직 고르지 않았던 여행을 받으면 처음 한 줄만 남긴다")
	waiting.free()
	var ending := Paper.new()
	var chosen := []
	ending.setup_envelope(main, func() -> void: chosen.append(main.session.state()["mark"]))
	var last: Node = ending._acts.get_child(0)
	last.picked.emit("bad")
	t.ok(chosen.is_empty() and main.session.state()["mark"] == "", "선택이 받아들여지기 전에는 끝 장면으로 넘어가지 않는다")
	last.picked.emit("rabbits")
	t.eq(chosen, ["rabbits"], "끝 장면에는 방금 고른 그림이 한 번만 간다")
	ending.free()
	_clear(main)


static func _family_marks(t: RefCounted) -> void:
	const Kept := preload("res://scenes/title/kept_sheet.gd")
	const Say := preload("res://src/core/say.gd")
	t.suite("screens — 가족이 같은 집배원으로 같은 곳까지 왔다")
	var one := Schema.new_state(654321)
	one["hero"] = "haru"
	one["mail"] = 3
	var two := one.duplicate(true)
	two["world_seed"] = 241387
	var family := [{"state": one}, {"state": two}, {"state": {}}]
	t.eq(Kept.number_for({}, family), "", "읽을 수 없는 여행에 없는 그림이나 번호를 만들지 않는다")
	for mark: String in ["", "rabbits"]:
		one["mark"] = mark
		two["mark"] = mark
		t.ok("654321" in Kept.number_for(one, family) and "241387" in Kept.number_for(two, family), "그림을 모두 미루거나 같은 그림을 고르면 번호로 가른다")
		family.reverse()
		t.ok("241387" in Kept.number_for(two, family), "자리 순서가 바뀌어도 제 번호가 남는다")
	for field: String in ["mail", "hero", "mark"]:
		var old: Variant = two[field]
		two[field] = {"mail": 2, "hero": "bori", "mark": "hands"}[field]
		t.eq(Kept.number_for(one, family), "", "집배원, 통수, 그림으로 알아볼 수 있을 때는 더 쓰지 않는다(%s)" % field)
		two[field] = old
	two["ship"]["destination_id"] = "sol.mars"
	t.eq(Kept.number_for(one, family), "", "가는 곳이 다르면 다르게 보인다")
	var was: String = Say.tongue
	const Title := preload("res://scenes/title/title_view.gd")
	var title := Title.new()
	var far := Schema.new_state(952807)
	far["hero"] = "dalgrak"
	far["mark"] = "rabbits"
	far["mail"] = 12
	far["ship"]["body_id"] = "exo:WISEP J121756.91+162640.2 A b"
	var twin := far.duplicate(true)
	twin["world_seed"] = 241387
	for language: String in Say.TONGUES:
		Say.use(language)
		title._session = t.session(360, false)
		var fresh := Schema.new_state(31)
		fresh["first_letter"] = true
		var words := [Kept._met(fresh)]
		fresh["first_letter"] = false
		fresh["letters"]["read"] = ["a"]
		words.append(Kept._met(fresh))
		fresh["letters"]["right"] = ["a"]
		words.append(Kept._met(fresh))
		t.ok(words[0] != words[1] and words[1] != words[2] and words[2] != words[0], "첫 봉투, 우주 편지, 맞힌 편지의 소인은 서로 다르다(%s)" % language)
		# 첫 단추에서 384만큼 떨어진 곳에 건다. 그 자리에서 300을 넘기면 꼬물의 모자에 닿는다.
		var tag: Control = title._trip_tag(far, true, [{"state": twin}])
		(Engine.get_main_loop() as SceneTree).root.add_child(tag)
		t.ok(tag.get_combined_minimum_size().x <= 300.0, "긴 별 이름과 그림이 있는 꼬리표도 꼬물을 덮지 않는다(%s, %.0f)" % [language, tag.get_combined_minimum_size().x])
		var labels: Array = tag.find_children("*", "Label", true, false)
		var title_words: String = labels[0].text.replace(String.chr(0x2060), "")
		t.ok(title_words.replace("\n", " ") == title._session.trip_name(far) and title_words.ends_with("\n" + Say.t("편지 %d통") % 12), "긴 이름도 끝까지 쓰고 편지 수는 한 줄에 모은다(%s)" % language)
		tag.free()
		var near := far.duplicate(true)
		near["mark"] = ""
		near["ship"]["body_id"] = Schema.MOON
		var paper: Control = title._trip_tag(near, false, [])
		(Engine.get_main_loop() as SceneTree).root.add_child(paper)
		var name_: Label = paper.find_children("*", "Label", true, false)[0]
		name_.size = name_.get_combined_minimum_size()
		t.ok(name_.get_line_count() <= 2, "가까운 달 이름에서 가운뎃점만 한 줄을 차지하지 않는다(%s, %d줄)" % [language, name_.get_line_count()])
		paper.free()
	title.free()
	Say.use(was)


## 긴 편지가 화면을 많이 덮어도 둘의 얼굴이 종이 위에 다 보이는가. 모든 별의 이웃과 주인공을 짝지어 잰다.
static func _faces(t: RefCounted) -> void:
	t.suite("screens — 긴 편지 위로 두 얼굴이 보인다")
	var game: RefCounted = t.session(360, false)
	var measure := func(made: Array) -> Vector2:
		var doll: Node3D = Figure.new().setup(made[0], made[1])
		var both := Vector2(doll.chin(), doll.crown()) * doll.scale.x
		doll.free()
		return both
	var heroes: Array = game.worlds.hero_ids().map(func(id: String) -> Vector2: return measure.call([id, {"size": Walker.SIZE, "helmet": id not in ["dalgrak", "kkomul"]}]))
	var odd: Array = []
	var hidden: Array = []
	var cut: Array = []
	var farthest := 0.0
	for place: String in game.worlds.world_ids():
		var people: Array = game.worlds.neighbours(place, "haru")
		for index: int in range(people.size()):
			var guest: Vector2 = measure.call(Neighbours.figure_of(place, index, people[index]))
			if guest.x < 0.4 or guest.y - guest.x < 1.0 or guest.y > 13.0:
				odd.append("%s %s %s" % [place, people[index]["name"], guest])
			for hero: Vector2 in heroes:
				var low := minf(hero.x, guest.x)
				var high := maxf(hero.y, guest.y)
				for edge: float in [0.24, 0.28, 0.36, 0.45, 0.55]:
					var seen := Walker.talk_view(edge, low, high, LENS)
					farthest = maxf(farthest, seen.x)
					if Walker.talk_row(low, seen.x, seen.y, LENS) > edge - Walker.TALK_HEM + 0.002:
						hidden.append([place, index, edge])
					if edge >= 0.28 and Walker.talk_row(high, seen.x, seen.y, LENS) < 0.0:
						cut.append([place, index, edge])
	t.eq(odd, [], "턱과 정수리의 높이를 모형에서 바르게 잰다")
	t.eq(hidden, [], "종이가 화면의 4분의 3을 덮어도 턱이 종이에 가리지 않는다")
	t.eq(cut, [], "가장 긴 편지(위에 28%%가 남는다)에서도 정수리가 화면 안에 있다")
	t.ok(farthest <= Walker.TALK_FAR, "카메라는 %.0f m 까지만 물러난다(가장 멀리 %.1f m)" % [Walker.TALK_FAR, farthest])
	t.eq(Walker.talk_view(0.62, 3.3, 7.6, LENS), Vector2(Walker.TALK_NEAR, Walker.TALK_LOOK), "종이가 짧으면 늘 보던 자리 그대로다")
	t.eq(Walker.talk_view(1.0, 3.3, 7.6, LENS), Vector2(Walker.TALK_NEAR, Walker.TALK_LOOK), "종이가 없을 때도 그대로다")
	# 비탈에서 하나는 높이, 하나는 낮게 서 있을 때
	var slopes: Array = []
	for rise: float in [1.0, 2.0, 3.0, 4.0]:
		for edge: float in [0.45, 0.55, 0.62, 1.0]:
			var seen := Walker.talk_view(edge, 3.3 - rise, 7.9 + rise, LENS)
			if Walker.talk_row(7.9 + rise, seen.x, seen.y, LENS) < 0.02 or Walker.talk_row(3.3 - rise, seen.x, seen.y, LENS) > edge:
				slopes.append([rise, edge])
	# 몸이 가벼운 별에서 폴짝 뛰었을 때(정수리에서 4 m 위). 너무 물러나 얼굴이 작아지지도 않는다
	var leaps: Array = []
	for rise: float in [0.0, 1.0, 2.0]:
		for edge: float in [0.5, 0.55, 0.62, 1.0]:
			var seen := Walker.talk_room(edge, 3.3 - rise, 7.6 + rise, 11.6 + rise, LENS)
			# 얼굴(정수리에서 3.5 m 아래까지)의 반은 보여야 한다
			if Walker.talk_row(9.8 + rise, seen.x, seen.y, LENS) < 0.0 or Walker.talk_row(3.3 - rise, seen.x, seen.y, LENS) > edge or seen.x > Walker.TALK_NEAR * Walker.TALK_BACK + 0.5:
				leaps.append([rise, edge, seen])
	t.eq(leaps, [], "가벼운 별에서 뛰어올라도 얼굴이 화면 밖으로 나가지 않는다")
	t.eq(Walker.talk_room(0.3, 3.3, 7.6, 11.6, LENS), Walker.talk_view(0.3, 3.3, 7.6, LENS), "긴 편지를 읽을 때는 뛸 자리를 비워 두지 않는다")
	t.eq(slopes, [], "비탈에서 높이 선 이의 헬멧도 잘리지 않고, 낮게 선 이의 턱도 종이에 가리지 않는다")


## 6번 봉투를 찾아 반길 때 헬멧까지 화면에 담기는가. 키를 짐작하지 않고, 실제로 뛴 인형에서 유리의 맨 위를 잰다.
static func _on_tiptoe(t: RefCounted) -> void:
	t.suite("screens — 소인 찍고 반가워 뛰어도 유리 헬멧이 보인다")
	var root := (Engine.get_main_loop() as SceneTree).root
	for id: String in ["haru", "bori", "nabi"]:
		var walker := Walker.new()
		root.add_child(walker)
		walker.setup(null, id, {"helmet": true, "gravity": 0.135})
		var doll := walker.hero
		doll.position = Vector3(-6, 0.6, 0)
		var guest := Figure.new().setup("haru", {"size": Walker.SIZE, "helmet": true})
		walker.add_child(guest)
		guest.position = Vector3(6, -0.6, 0)
		walker._guest = guest
		var faces := walker._faces(Vector3.ZERO, Vector3.UP)
		doll.cheer()
		doll._process(0.5 * doll._hop_seconds)
		var glass: MeshInstance3D = doll._bubble[0]
		var top := glass.global_transform * (Vector3.UP * glass.mesh.get_aabb().end.y)
		t.ok(faces.z >= top.y - 0.01, "뛰는 높이를 미리 비운다(%s 예상 %.2f, 유리 %.2f)" % [id, faces.z, top.y])
		for edge: float in [0.44, 0.55, 0.6, 0.7]:
			var seen := Walker.talk_room(edge, faces.x, faces.y, faces.z, LENS)
			var row := Walker.talk_row(top.y, seen.x, seen.y, LENS)
			t.ok(row >= 0.01, "%s, 종이 %.2f 위로 뛴 유리 %.3f" % [id, edge, row])
			t.ok(Walker.talk_row(faces.x, seen.x, seen.y, LENS) < edge, "%s 이야기를 듣는 턱도 보여야 한다" % id)
		# 가로로 긴 화면에서 종이 위로 남은 곳이 좁고 한 사람이 2 m 더 가까울 때
		var camera: Camera3D = walker.camera
		for near: float in [Walker.TALK_NEAR, Walker.TALK_NEAR * 0.8]:
			doll.end_cheer()
			doll.position.z = 2.0
			var seen := Walker.talk_room(0.408, faces.x, faces.y, faces.z, LENS, near)
			camera.look_at_from_position(Vector3(0, Walker.TALK_EYE, seen.x), Vector3.UP * seen.y, Vector3.UP)
			walker.cheer_in_view(doll, 1.2)
			doll._process(0.5 * doll._hop_seconds)
			var tip := camera.to_local(glass.global_transform * (Vector3.UP * glass.mesh.get_aabb().end.y))
			var where := 0.5 + 0.5 * tip.y / tip.z / tan(deg_to_rad(LENS * 0.5))
			t.ok(where >= 0.01 and doll.is_hopping(), "%s 가까이서 폴짝 뛸 때도 유리가 보인다(%.1f m, 위 %.1f%%)" % [id, near, where * 100.0])
		walker.free()


static func _pointing(t: RefCounted) -> void:
	t.suite("screens — 산이라는 말을 가르치며 진짜 산을 가리킨다")
	var root: Node = (Engine.get_main_loop() as SceneTree).root
	var made: Array = Neighbours.figure_of("sol.mars", 4, {})
	var doll: Node3D = Figure.new().setup(made[0], made[1])
	root.add_child(doll)
	doll.rotation.y = 0.7
	for turn: int in range(12):
		var way := Vector3(sin(turn * TAU / 12.0 + 0.1), 0, cos(turn * TAU / 12.0 + 0.1))
		doll.point(way, 1.0)
		var best := -1.0
		for side: int in range(2):
			best = maxf(best, (doll.global_basis.orthonormalized() * Basis.from_euler(doll.arm_pose[side]) * Vector3.DOWN).dot(way))
		t.ok(best > 0.98, "%d도 쪽을 팔이 가리킨다(%.3f)" % [turn * 30, best])
	doll.free()
	var people: Array = t.session(360, false).worlds.neighbours("sol.mars", "haru")
	t.eq(people.filter(func(one: Dictionary) -> bool: return one["means"] == "산").size(), 1, "화성에 '산'을 가르쳐 주는 이웃이 한 명 있다")


static func _welcome(t: RefCounted) -> void:
	t.suite("screens — 첫인사 기록이 없는 옛 저장의 이웃도 반겨 준다")
	var bond := Schema.new_bond()
	t.eq(Greetings.on_return(bond, 0, true), "", "처음 만나는 이웃은 첫인사부터 한다")
	bond["greeted"] = [0, 2]
	t.eq(Greetings.on_return(bond, 0, true), Greetings.WELCOME, "기록이 없으면 함께 쓰는 반김")
	t.eq(Greetings.on_return(bond, 2, true), Greetings.WELCOME, "만난 이웃이면 누구라도")
	t.eq(Greetings.on_return(bond, 1, true), "", "아직 못 만난 이웃은 반기지 않는다")
	t.eq(Greetings.on_return(bond, 0, false), "", "말이 통하는 지구에서는 하지 않는다")
	bond["hello"] = {"kind": "draw", "who": 2}
	t.eq(Greetings.on_return(bond, 2, true), "draw", "기록이 있으면 그날의 몸짓")
	t.eq(Greetings.on_return(bond, 0, true), "", "그때 곁에 없던 이웃은 따라 하지 않는다")
	t.eq(Greetings.again(Greetings.WELCOME).count("%s"), 1, "글에 이웃 이름이 한 번 들어간다")
	t.ok(Greetings.WELCOME not in Greetings.KINDS and Greetings.WELCOME not in Schema.HELLOS, "고르는 몸짓에는 끼지 않는다")
	var root: Node = (Engine.get_main_loop() as SceneTree).root
	var hero: Node3D = Figure.new().setup("haru", {"size": 3.6})
	var node: Node3D = Figure.new().setup("rabbit", {"size": 3.6})
	for one: Node3D in [hero, node]:
		root.add_child(one)
	t.eq(HelloAct.play(Greetings.WELCOME, {"place": Schema.MOON, "hero": hero, "node": node}, true), null, "땅에 그림을 남기지 않는다")
	t.eq(node.feeling(), "surprise", "이웃이 먼저 알아본다")
	hero.free()
	node.free()
