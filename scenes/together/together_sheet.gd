extends "res://scenes/ui/sheet.gd"
## 같이 놀기. 한 컴퓨터에서는 나란히 앉을 두 집배원과 놀이를 고르고, 같은 와이파이에서는 방을 열거나 찾아 들어간다.
## 인터넷에서는 방 번호로 만난다(에픽 플러그인과 열쇠가 있을 때만 나온다).

const Settings := preload("res://src/ui/settings.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const GameShelf := preload("res://scenes/together/game_shelf.gd")
const HalfMail := preload("res://scenes/ui/half_mail.gd")
const Seats := preload("res://scenes/games/seats.gd")
const Portrait := preload("res://scenes/ui/portrait.gd")
const Nearby := preload("res://src/link/nearby.gd")
const Korean := preload("res://src/core/korean.gd")
const NumberBoxes := preload("res://scenes/together/number_boxes.gd")
const NamePlate := preload("res://scenes/together/name_plate.gd")
const Nicknames := preload("res://src/content/nicknames.gd")
const CardsPage := preload("res://scenes/together/cards_page.gd")
const RanksPage := preload("res://scenes/together/ranks_page.gd")
const Demo := preload("res://src/core/demo.gd")
const LENGTHS: Array = [3, 5, 7]
const PLANETS: Array = [1, 3, 5]

static var _heroes: Array = ["haru", "bori"]
static var _mode := "mail"           ## 한 화면에서 무엇을 할지: mail | duel | race | game
static var _rounds := 5
static var _planets := 3
static var _wheel := true            ## 깃발 대결에서 돌림판과 도전장을 쓰는가
static var _mine := "haru"
static var _tab := "here"

var _main: Node
var _names: Array = []
var _portraits: Array = []
var _hands: Array = []               ## 자리마다 무엇으로 하는지 적은 줄
var _modes: Dictionary = {}
var _what: VBoxContainer             ## 고른 것의 설명과 정할 것
var _tabs: Dictionary = {}
var _page: VBoxContainer
var _rooms: VBoxContainer


func setup_together(main: Node, tab: String = "") -> void:
	_main = main
	if not tab.is_empty():
		_tab = tab
	Seats.clear()                    # 자리는 여기서 새로 정한다
	add_to_group(Seats.PADS)
	setup(Say.t("같이 놀기"), 1120.0 if Touch.on else 1240.0)
	var tabs := Ui.row(12)
	for one: Array in _tab_names():
		var made := Ui.choice(one[1], one[0] == _tab, show_tab.bind(one[0]), 24)
		_tabs[one[0]] = made
		tabs.add_child(made)
	tabs.visible = _tabs.size() > 1
	body.add_child(tabs)
	_page = Ui.column(16)
	body.add_child(_page)
	show_tab(_tab if _tabs.has(_tab) else "here")
	main.nearby.changed.connect(_list_rooms)


## 다른 컴퓨터와 놀 때 고른 집배원
static func my_hero() -> String:
	return _mine


func _tab_names() -> Array:
	if Demo.on:
		return [["here", Say.t("한 화면에서")]]          # 다른 별로 떠나는 시합과 방, 엽서는 정식 게임에 있다
	var out: Array = [["here", Say.t("한 화면에서")], ["wifi", Say.t("같은 와이파이에서")]]
	if _main.net.awake():
		out.append(["net", Say.t("인터넷으로")])
	if _main.steam.awake():
		out.append(["steam", Say.t("스팀 친구와")])
	out.append(["cards", Say.t("엽서로")])
	if _main.net.awake():
		out.append(["ranks", Say.t("순위표")])
	return out


func show_tab(tab: String) -> void:
	_tab = tab
	for id: String in _tabs:
		Ui.mark_chosen(_tabs[id], id == tab)
	Ui.clear(_page)
	let_go()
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
		"cards": _page.add_child(CardsPage.new().setup(_main))
		_: _show_here()


func close() -> void:
	if _main.link.knocking():
		_main.link.leave()
	if _main.net.busy():
		_main.net.leave()
	_main.nearby.stop()
	super()


# ───────────────────────── 한 컴퓨터에서 ─────────────────────────

## 나란히 앉을 두 사람과, 무엇을 하고 놀지. 고른 것의 설명과 정할 것만 보인다.
func _show_here() -> void:
	_names = []
	_portraits = []
	_hands = []
	var small := Touch.on and Touch.grow > 1.1          # 휴대폰: 누가 어느 단추를 맡는지는 자리 칸이 말해 준다
	if not small:
		_page.add_child(Ui.para(Say.t("한 화면 앞에 둘이 나란히 앉아 놀아요. 게임패드를 이으면 그것으로도 할 수 있어요."), 1000.0))
	var seats := Ui.row(28)
	for who: int in range(2):
		seats.add_child(_seat(who))
	_page.add_child(seats)
	if not small:
		_page.add_child(Ui.gap(0))
	_modes = {}
	var names := [["mail", Say.t("둘이서 한 통")], ["duel", Say.t("행성 깃발 대결")], ["race", Say.t("멀리 가기 시합")], ["game", Say.t("놀이 하나만 하기")]]
	if Demo.on:
		names = names.slice(0, 1)
		_mode = "mail"
	var size_ := Ui.even(names.map(func(one: Array) -> String: return one[1]), 24, body.custom_minimum_size.x)
	var modes := Ui.row(12)
	for one: Array in names:
		_modes[one[0]] = Ui.choice(one[1], one[0] == _mode, _choose_mode.bind(one[0]), size_)
		modes.add_child(_modes[one[0]])
	modes.visible = names.size() > 1
	_page.add_child(modes)
	_what = Ui.column(16)
	_what.custom_minimum_size.y = 0.0 if Touch.on else 214.0          # 고른 것을 바꿔도 종이의 키가 흔들리지 않게
	_page.add_child(_what)
	_choose_mode(_mode)


func _choose_mode(mode: String) -> void:
	_mode = mode
	for one: String in _modes:
		Ui.mark_chosen(_modes[one], one == mode)
	Ui.clear(_what)
	let_go()
	match mode:
		"duel": _duel_page()
		"race": _race_page()
		"game": _what.add_child(GameShelf.new().setup(body.custom_minimum_size.x, func(id: String) -> void: _enter({"game": id})))
		_: _mail_page()


## 반으로 나뉜 봉투를 둘이 완성한다. 겨루지 않는 놀이라 맨 앞에 둔다.
func _mail_page() -> void:
	var line := Ui.row(32)
	line.add_child(HalfMail.new())
	var words := Ui.para(Say.t("봉투가 반으로 나뉘어 있어요. 한 사람은 단서를 읽어 그림 우표를 붙이고, 한 사람은 그 이웃을 찾아가요. 이기고 지는 것 없이 세 통을 함께 완성해요."), body.custom_minimum_size.x - HalfMail.wide().x - 60.0)
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(words)
	_what.add_child(line)
	_add_go([], Say.t("배달 시작하기"), func() -> void: _enter({"game": "pairmail"}))


func _race_page() -> void:
	_what.add_child(Ui.para(Say.t("놀이를 할 때마다 로켓이 나아가요. 달에서 아주 먼 은하까지, 누가 더 멀리 갈까요?"), 1000.0))
	_add_go(_picks(LENGTHS, "%d판", _rounds, func(count: int) -> void: _rounds = count), Say.t("시합 시작하기"), func() -> void: _enter({"rounds": _rounds}))


## 행성 깃발 대결. 한 컴퓨터에서는 번갈아 여행한다.
func _duel_page() -> void:
	_what.add_child(Ui.para(Say.t("같은 행성을 번갈아 여행해요. 이웃과 더 빨리 친해진 쪽이 깃발을 꽂아요."), 1000.0))
	_what.add_child(Ui.toggle(Say.t("돌림판으로 깃발 수 정하기"), _wheel, func(on: bool) -> void: _wheel = on))
	_add_go(_picks(PLANETS, "행성 %d곳", _planets, func(count: int) -> void: _planets = count), Say.t("대결 시작하기"),
			func() -> void: _main.start_duel({"planets": _planets, "wheel": _wheel, "seats": [0, 1], "heroes": _heroes.duplicate(), "seed": randi() & 0x7FFFFFFF}))


## 여럿 가운데 하나를 고르는 단추들. words 는 수가 하나 들어가는 글, choose 는 고른 수를 적어 둔다.
func _picks(counts: Array, words: String, now: int, choose: Callable) -> Array:
	var made: Array = []
	for count: int in counts:
		made.append(Ui.choice(Say.t(words) % count, count == now, func() -> void:
			choose.call(count)
			for slot: int in range(counts.size()):
				Ui.mark_chosen(made[slot], counts[slot] == count)
		))
	return made


## 정할 것들과 빨간 단추가 한 줄에 선다. 휴대폰에서는 굴리지 않아도 닿게 종이 아래에 붙박는다.
func _add_go(picks: Array, words: String, act: Callable) -> void:
	var line := Ui.row(12)
	for one: Button in picks:
		one.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(one)
	if not picks.is_empty():
		line.add_child(Ui.gap(0))
	var go := Ui.action(words, act, 24)
	line.add_child(go)
	_what.add_child(line)
	keep_in_reach(line)
	Ui.focus(go)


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
	portrait.setup(_heroes[who], {"size": Vector2(140, 136) if Touch.on and Touch.grow > 1.1 else Vector2(168, 178), "look": {"helmet": false}, "yaw": -12.0 if who == 0 else 12.0})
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
	var hand := Ui.row(6)
	hand.custom_minimum_size.y = 34.0
	_hands.append(hand)
	words.add_child(hand)
	_tell_hand(who)
	return card


## 그 자리의 사람이 무엇으로 하는지. 게임패드를 만지면 바로 바뀐다.
func _tell_hand(who: int) -> void:
	var hand: HBoxContainer = _hands[who]
	Ui.clear(hand)
	if Seats.by_pad(who):
		hand.add_child(Ui.icon("pad", 32, Seats.INKS[who]))
		hand.add_child(Ui.text(Say.t("게임패드"), Ui.SMALL, Seats.INKS[who], true))
	elif Touch.on:                     # 글쇠 대신 어느 쪽 단추를 맡는지 적는다
		var told := Say.t("왼쪽 단추") if who == 0 else Say.t("오른쪽 단추나 게임패드")
		if Seats.by_pad(1 - who):
			told = Say.t("화면의 단추")
		hand.add_child(Ui.text(told, Ui.SMALL, Seats.INKS[who], true))
	else:
		for name_: String in ["left", "right", "up", "down", "act"]:
			hand.add_child(Ui.key(Seats.cap(who, name_)))


func _input(event: InputEvent) -> void:
	if _tab == "here" and Seats.wakes(event) and not Seats.sits(event.device):
		Seats.take(event.device)
		pad_left(event.device, -1)
		Sfx.play("hop")
		get_viewport().set_input_as_handled()          # 처음 만진 것은 자리만 맡는다. 종이의 단추까지 눌리면 놀이가 바로 열린다


func pad_left(_device: int, _who: int) -> void:
	for who: int in range(_hands.size()):
		if is_instance_valid(_hands[who]):
			_tell_hand(who)


func _change(who: int, step: int) -> void:
	_heroes[who] = Seats.next_friend(_heroes[who], _heroes[1 - who], _main.session.worlds.hero_ids(), step)
	_names[who].text = _main.session.worlds.hero(_heroes[who])["name"]
	_portraits[who].show_figure(_heroes[who], {"helmet": false}, -12.0 if who == 0 else 12.0).wave(1.4)
	Sfx.play("hop")


func _enter(options: Dictionary) -> void:
	options["heroes"] = _heroes.duplicate()
	_main.enter_room(options)
