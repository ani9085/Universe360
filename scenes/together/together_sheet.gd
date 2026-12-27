extends "res://scenes/ui/sheet.gd"
## 같이 놀기. 한 컴퓨터에서는 나란히 앉을 두 집배원과 놀이를 고르고, 같은 와이파이에서는 방을 열거나 찾아 들어간다.
## 인터넷에서는 방 번호로 만난다(에픽 플러그인과 열쇠가 있을 때만 나온다).

const Settings := preload("res://src/ui/settings.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Race := preload("res://src/content/race.gd")
const Games := preload("res://scenes/games/registry.gd")
const Seats := preload("res://scenes/games/seats.gd")
const Portrait := preload("res://scenes/ui/portrait.gd")
const Nearby := preload("res://src/link/nearby.gd")
const Korean := preload("res://src/core/korean.gd")
const NumberBoxes := preload("res://scenes/together/number_boxes.gd")
const NamePlate := preload("res://scenes/together/name_plate.gd")
const Nicknames := preload("res://src/content/nicknames.gd")
const RanksPage := preload("res://scenes/together/ranks_page.gd")
const LENGTHS: Array = [3, 5, 7]
const PLANETS: Array = [1, 3, 5]

static var _heroes: Array = ["haru", "bori"]
static var _rounds := 5
static var _planets := 3
static var _wheel := true            ## 깃발 대결에서 돌림판과 도전장을 쓰는가
static var _mine := "haru"
static var _tab := "here"

var _main: Node
var _names: Array = []
var _portraits: Array = []
var _lengths: Array = []
var _tabs: Dictionary = {}
var _page: VBoxContainer
var _rooms: VBoxContainer


func setup_together(main: Node, tab: String = "") -> void:
	_main = main
	if not tab.is_empty():
		_tab = tab
	setup(Say.t("같이 놀기"), 1120)
	var tabs := Ui.row(12)
	for one: Array in _tab_names():
		var made := Ui.choice(one[1], one[0] == _tab, show_tab.bind(one[0]), 24)
		_tabs[one[0]] = made
		tabs.add_child(made)
	body.add_child(tabs)
	_page = Ui.column(16)
	body.add_child(_page)
	show_tab(_tab if _tabs.has(_tab) else "here")
	main.nearby.changed.connect(_list_rooms)


## 다른 컴퓨터와 놀 때 고른 집배원
static func my_hero() -> String:
	return _mine


func _tab_names() -> Array:
	var out: Array = [["here", Say.t("한 화면에서")], ["wifi", Say.t("같은 와이파이에서")]]
	if _main.net.awake():
		out.append(["net", Say.t("인터넷으로")])
	if _main.steam.awake():
		out.append(["steam", Say.t("스팀 친구와")])
	if _main.net.awake():
		out.append(["ranks", Say.t("순위표")])
	return out


func show_tab(tab: String) -> void:
	_tab = tab
	for id: String in _tabs:
		Ui.mark_chosen(_tabs[id], id == tab)
	Ui.clear(_page)
	_rooms = null
	if tab != "wifi":
		_main.nearby.stop()
	if tab != "net" and _main.net.busy():
		_main.net.leave()
	match tab:
		"wifi": _show_wifi()
		"net": _show_net()
		"steam": _show_steam()
		"ranks": _page.add_child(RanksPage.new().setup(_main, _mine))
		_: _show_here()


func close() -> void:
	if _main.link.knocking():
		_main.link.leave()
	if _main.net.busy():
		_main.net.leave()
	_main.nearby.stop()
	super()


# ───────────────────────── 한 컴퓨터에서 ─────────────────────────

func _show_here() -> void:
	_names = []
	_portraits = []
	_lengths = []
	_page.add_child(Ui.para(Say.t("한 화면 앞에 둘이 나란히 앉아 놀아요. 게임패드를 이으면 그것으로도 할 수 있어요."), 1000.0))
	var seats := Ui.row(28)
	for who: int in range(2):
		seats.add_child(_seat(who))
	_page.add_child(seats)
	_page.add_child(Ui.gap(0))
	var race := Ui.row(28)
	var about := Ui.column(4)
	about.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	about.add_child(Ui.text(Say.t("멀리 가기 시합"), Ui.HEAD, Ui.INK, true))
	about.add_child(Ui.para(Say.t("놀이를 할 때마다 로켓이 나아가요. 달에서 아주 먼 은하까지, 누가 더 멀리 갈까요?"), 480.0))
	race.add_child(about)
	var picks := Ui.row(10)
	picks.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for count: int in LENGTHS:
		var one := Ui.choice(Say.t("%d판") % count, count == _rounds, _choose_length.bind(count))
		_lengths.append(one)
		picks.add_child(one)
	race.add_child(picks)
	var go := Ui.action(Say.t("시합 시작하기"), func() -> void: _enter({"rounds": _rounds}), 24)
	go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	race.add_child(go)
	_page.add_child(race)
	_page.add_child(_duel_line())
	_page.add_child(Ui.text(Say.t("놀이 하나만 하기"), Ui.HEAD, Ui.INK, true))
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 12)
	for id: String in Race.SINGLES:
		var one := Ui.button(Games.name_of(id), func() -> void: _enter({"game": id}))
		one.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(one)
	_page.add_child(grid)
	Ui.focus(go)


## 행성 깃발 대결. 한 컴퓨터에서는 번갈아 여행한다.
func _duel_line() -> Control:
	var line := Ui.row(28)
	var about := Ui.column(4)
	about.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	about.add_child(Ui.text(Say.t("행성 깃발 대결"), Ui.HEAD, Ui.INK, true))
	about.add_child(Ui.para(Say.t("같은 행성을 번갈아 여행해요. 이웃과 더 빨리 친해진 쪽이 깃발을 꽂아요."), 480.0))
	about.add_child(Ui.toggle(Say.t("돌림판으로 깃발 수 정하기"), _wheel, func(on: bool) -> void: _wheel = on))
	line.add_child(about)
	var picks := Ui.row(10)
	picks.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var stops: Array = []
	for count: int in PLANETS:
		var one := Ui.choice(Say.t("행성 %d곳") % count, count == _planets, func() -> void:
			_planets = count
			for slot: int in range(PLANETS.size()):
				Ui.mark_chosen(stops[slot], PLANETS[slot] == count)
		)
		stops.append(one)
		picks.add_child(one)
	line.add_child(picks)
	var go := Ui.button(Say.t("대결 시작하기"), func() -> void: _main.start_duel({"planets": _planets, "wheel": _wheel, "seats": [0, 1], "heroes": _heroes.duplicate(), "seed": randi() & 0x7FFFFFFF}), 24)
	go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(go)
	return line


# ───────────────────────── 같은 와이파이에서 ─────────────────────────

func _show_wifi() -> void:
	_page.add_child(Ui.para(Say.t("한 사람이 방을 열면 친구들이 들어와요. 컴퓨터와 휴대폰, 태블릿이 서로 이어져요. 네 사람까지 모여 같은 별을 걷거나 겨룰 수 있어요."), 1000.0))
	var both := Ui.row(40)
	_page.add_child(both)
	var open := _host_side(both, _open_room, Say.t("윈도우가 '네트워크 액세스'를 물으면 '허용'을 눌러 주세요."))
	var right := Ui.column(14)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	both.add_child(right)
	right.add_child(Ui.text(Say.t("열린 방에 들어가기"), Ui.HEAD, Ui.INK, true))
	_rooms = Ui.column(10)
	_rooms.custom_minimum_size.y = 118.0
	right.add_child(_rooms)
	var by_hand := Ui.row(12)
	var typed := LineEdit.new()
	typed.placeholder_text = "192.168.0.12"
	typed.max_length = 20
	typed.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_URL          # 점과 숫자가 가까운 글자판
	typed.custom_minimum_size = Vector2(240, 52)
	typed.text_submitted.connect(func(_text: String) -> void: _knock(typed.text))
	by_hand.add_child(typed)
	by_hand.add_child(Ui.button(Say.t("이 주소로 들어가기"), func() -> void: _knock(typed.text)))
	right.add_child(by_hand)
	right.add_child(Ui.para(Say.t("방이 보이지 않으면, 방을 연 화면에 적힌 주소를 여기에 적어 주세요."), 520.0, Ui.SMALL, Ui.INK_SOFT))
	_main.nearby.search()
	_list_rooms()
	Ui.focus(open)


## 왼쪽: 집배원을 고르고 방을 연다. 방 여는 단추를 돌려준다.
func _host_side(both: HBoxContainer, act: Callable, note: String) -> Button:
	var left := Ui.column(14)
	left.custom_minimum_size.x = 400.0
	both.add_child(left)
	left.add_child(Ui.text(Say.t("방 열기"), Ui.HEAD, Ui.INK, true))
	var line := Ui.row(14)
	var portrait := Portrait.new()
	portrait.setup(_mine, {"size": Vector2(168, 178), "look": {"helmet": false}, "yaw": 10.0})
	line.add_child(portrait)
	var words := Ui.column(12)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	var top := Ui.row(4)
	var name_ := Ui.title(_main.session.worlds.hero(_mine)["name"], 38)
	name_.custom_minimum_size.x = 120.0
	top.add_child(name_)
	var change := func(step: int) -> void:
		var ids: Array = _main.session.worlds.hero_ids()
		_mine = ids[posmod(ids.find(_mine) + step, ids.size())]
		name_.text = _main.session.worlds.hero(_mine)["name"]
		portrait.show_figure(_mine, {"helmet": false}, 10.0).wave(1.4)
		Sfx.play("hop")
	top.add_child(Ui.icon_button("back", Say.t("앞 집배원"), change.bind(-1), 20))
	top.add_child(Ui.icon_button("forward", Say.t("다음 집배원"), change.bind(1), 20))
	words.add_child(top)
	var open := Ui.action(Say.t("방 열기"), act, 24)
	words.add_child(open)
	line.add_child(words)
	left.add_child(line)
	left.add_child(_plate_line())
	if not note.is_empty():
		left.add_child(Ui.para(note, 400.0, Ui.SMALL, Ui.INK_SOFT))
	return open


## 친구에게 보일 이름표와, 만들거나 바꾸는 단추
func _plate_line() -> Control:
	var out := Ui.row(16)
	var badge: int = Settings.value("badge")
	if Nicknames.known(badge):
		out.add_child(NamePlate.new().setup(Nicknames.read(badge), 260.0, 26))
	var make := Ui.link(Say.t("이름표 바꾸기") if Nicknames.known(badge) else Say.t("이름표 만들기"), func() -> void: _main.open_names(_mine, _main.open_together.bind(_tab)))
	make.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	out.add_child(make)
	return out


# ───────────────────────── 인터넷으로 ─────────────────────────

## 한 사람이 방을 열어 번호를 받고, 친구가 그 번호를 적는다.
func _show_net() -> void:
	_page.add_child(Ui.para(Say.t("멀리 있는 친구와 방 번호로 만나요. 컴퓨터와 휴대폰, 태블릿이 서로 이어져요. 네 사람까지 모여 같은 별을 걷거나 겨룰 수 있어요."), 1000.0))
	var both := Ui.row(40)
	_page.add_child(both)
	var open := _host_side(both, func() -> void:
		if _main.net.busy() or _main.link.knocking():
			return
		_main.net.open(_mine)
		_main.toast(Say.t("방을 열고 있어요…"))
	, Say.t("가입하지 않아도 돼요. 친구에게는 집배원과 이름표만 보여요."))
	var right := Ui.column(16)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	both.add_child(right)
	right.add_child(Ui.text(Say.t("친구 방에 들어가기"), Ui.HEAD, Ui.INK, true))
	right.add_child(Ui.para(Say.t("친구의 화면에 적힌 방 번호 여덟 자리를 적어 주세요."), 560.0))
	var boxes: Control = NumberBoxes.new().setup(56.0, "", true)
	boxes.sent.connect(func() -> void: _follow_number(boxes.digits))
	right.add_child(boxes)
	var go := Ui.button(Say.t("이 번호로 들어가기"), func() -> void: _follow_number(boxes.digits), 24)
	go.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	right.add_child(go)
	Ui.focus(open)


func _follow_number(digits: String) -> void:
	if digits.length() < _main.net.DIGITS:
		_main.toast(Say.t("방 번호는 숫자 여덟 자리예요. 빈칸을 마저 채워 주세요."), "error")
		return
	if _main.net.busy() or _main.link.knocking():
		return
	_main.net.join(digits, _mine)
	_main.toast(Say.t("방에 들어가고 있어요…"))


## 스팀 친구 목록으로 초대한다. 멀리 떨어져 있어도 된다.
func _show_steam() -> void:
	_page.add_child(Ui.para(Say.t("멀리 있는 스팀 친구를 불러요. 네 사람까지 모여 같은 별을 걷거나 겨룰 수 있어요."), 1000.0))
	var both := Ui.row(40)
	_page.add_child(both)
	var open := _host_side(both, func() -> void:
		_main.steam.open(_mine)
		_main.toast(Say.t("방을 열고 있어요…"))
	, Say.t("친구에게는 집배원과 이름표만 보여요. 스팀 이름은 게임에 나오지 않아요."))
	var right := Ui.column(14)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	both.add_child(right)
	right.add_child(Ui.text(Say.t("친구 방에 들어가기"), Ui.HEAD, Ui.INK, true))
	right.add_child(Ui.para(Say.t("친구가 보낸 초대를 스팀에서 받으면 바로 그 방으로 들어가요. 게임이 꺼져 있어도 돼요."), 560.0))
	Ui.focus(open)


func _open_room() -> void:
	if _main.link.host(_mine) != OK:
		_main.toast(Say.t("방을 열지 못했어요. 이 기기에서 다른 방이 이미 열려 있는지 살펴보세요."), "error")
		return
	_main.open_room()


func _knock(typed: String) -> void:
	var address: String = Nearby.tidy(typed)
	if address.is_empty():
		_main.toast(Say.t("방을 연 화면에 적힌 주소를 그대로 적어 주세요. 192.168.0.12 같은 모양이에요."), "error")
		return
	if _main.link.knocking():
		return
	if _main.link.join(address, _mine) == OK:
		_main.toast(Say.t("방에 들어가고 있어요…"))


func _list_rooms() -> void:
	if _rooms == null or not is_instance_valid(_rooms):
		return
	Ui.clear(_rooms)
	var found: Dictionary = _main.nearby.rooms
	if found.is_empty():
		_rooms.add_child(Ui.para(Say.t("아직 열린 방이 안 보여요. 친구가 방을 열면 여기에 나타나요."), 560.0, Ui.BODY, Ui.INK_SOFT))
		return
	for address: String in found.keys().slice(0, 4):
		var room: Dictionary = found[address]
		var hero: Dictionary = _main.session.worlds.hero(room["hero"])
		if hero.is_empty():
			continue
		var line := Ui.row(16)
		var called := Nicknames.read(room["badge"])
		var told := Ui.text(Say.t("%s 연 방") % Korean.josa(called if not called.is_empty() else str(hero["name"]), "이"), Ui.BODY, Ui.INK, true)
		told.custom_minimum_size.x = 220.0
		line.add_child(told)
		line.add_child(Ui.text(Say.t("%d명") % int(room["count"]), Ui.BODY, Ui.INK_SOFT))
		line.add_child(Ui.button(Say.t("들어가기"), _knock.bind(address)))
		_rooms.add_child(line)


# ───────────────────────── 자리 ─────────────────────────

func _seat(who: int) -> Control:
	var card := PanelContainer.new()
	var style := Ui.outline(Seats.INKS[who], 18, 12, 2, Ui.STAMP_PAPER)
	style.border_width_top = 8
	card.add_theme_stylebox_override("panel", style)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var line := Ui.row(14)
	card.add_child(line)
	var portrait := Portrait.new()
	portrait.setup(_heroes[who], {"size": Vector2(168, 178), "look": {"helmet": false}, "yaw": -12.0 if who == 0 else 12.0})
	_portraits.append(portrait)
	line.add_child(portrait)
	var words := Ui.column(10)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(words)
	var top := Ui.row(4)
	var name_ := Ui.title(_main.session.worlds.hero(_heroes[who])["name"], 38)
	name_.custom_minimum_size.x = 132.0
	_names.append(name_)
	top.add_child(name_)
	top.add_child(Ui.icon_button("back", Say.t("앞 집배원"), _change.bind(who, -1), 20))
	top.add_child(Ui.icon_button("forward", Say.t("다음 집배원"), _change.bind(who, 1), 20))
	words.add_child(top)
	if Touch.on:                       # 글쇠 대신 어느 쪽 단추를 맡는지 적는다
		words.add_child(Ui.text(Say.t("왼쪽 단추") if who == 0 else Say.t("오른쪽 단추"), Ui.SMALL, Seats.INKS[who], true))
		return card
	var keys := Ui.row(6)
	for name__: String in ["left", "right", "up", "down"]:
		keys.add_child(Ui.key(Seats.cap(who, name__)))
	keys.add_child(Ui.key(Seats.cap(who, "act")))
	words.add_child(keys)
	return card


func _change(who: int, step: int) -> void:
	_heroes[who] = Seats.next_friend(_heroes[who], _heroes[1 - who], _main.session.worlds.hero_ids(), step)
	_names[who].text = _main.session.worlds.hero(_heroes[who])["name"]
	_portraits[who].show_figure(_heroes[who], {"helmet": false}, -12.0 if who == 0 else 12.0).wave(1.4)
	Sfx.play("hop")


func _choose_length(count: int) -> void:
	_rounds = count
	for slot: int in range(LENGTHS.size()):
		Ui.mark_chosen(_lengths[slot], LENGTHS[slot] == count)


func _enter(options: Dictionary) -> void:
	options["heroes"] = _heroes.duplicate()
	_main.enter_room(options)
