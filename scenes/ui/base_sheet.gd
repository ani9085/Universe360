extends "res://scenes/ui/sheet.gd"
## 기지 종이. 오른쪽에 펼쳐 두고 걸어 다니며 쓴다. 짓기 / 창고 / 살림 세 쪽.

const Schema := preload("res://src/contracts/schema.gd")
const Colony := preload("res://src/colony/colony.gd")
const Gauge := preload("res://scenes/ui/gauge.gd")
const Korean := preload("res://src/core/korean.gd")
const TABS := {"build": "짓기", "store": "창고", "home": "살림"}
const WIDE := 420.0

var stops_walk := false

var _main: Node
var _where := ""
var _yard: Node3D
var _tab := "build"
var _tabs: Dictionary = {}
var _page: VBoxContainer
var _shape := ""                 ## 지금 그려진 쪽의 짜임새. 이것이 바뀔 때만 새로 그린다
var _live: Array[Callable] = []  ## 짜임새는 그대로이고 숫자만 바뀔 때 부르는 것들


func setup_base(main: Node, place: String, yard: Node3D) -> void:
	_main = main
	_where = place
	_yard = yard
	setup(Colony.base_title(main.session.catalog.short_name(place)), WIDE + 80.0, {"cover": "board", "side": "right", "shade": false, "top": 32.0, "roll": true})
	var tabs := Ui.row(8)
	for id: String in TABS:
		var tab := Ui.choice(Say.t(TABS[id]), id == _tab, func() -> void: _open(id), Ui.SMALL)
		tab.focus_mode = Control.FOCUS_NONE
		_tabs[id] = tab
		tabs.add_child(tab)
	body.add_child(tabs)
	_page = Ui.column(12)
	_page.custom_minimum_size = Vector2(WIDE, 0)
	body.add_child(_page)
	var land: Dictionary = yard.land()
	if land["buildings"].is_empty() and Schema.total(land["inventory"]) == 0:
		_tab = "store"
	_open(_tab)


func _open(tab: String) -> void:
	_tab = tab
	_shape = ""
	for id: String in _tabs:
		Ui.mark_chosen(_tabs[id], id == tab)
	if tab != "build" and not _yard.build_type.is_empty():
		_yard.choose("")
	on_state(_main.session.state())


## 시간을 60배로 돌리면 재고와 연구가 쉴 새 없이 바뀐다. 그때마다 새로 그리면 누르던 단추가 사라지므로,
## 줄의 짜임새가 바뀔 때만 새로 그리고 숫자는 제자리에서 고친다.
func on_state(state: Dictionary) -> void:
	var land: Dictionary = state["colonies"].get(_where, {})
	var now := str(_shape_of(state, land))
	if now == _shape:
		for update: Callable in _live:
			update.call()
		return
	_shape = now
	_live.clear()
	Ui.clear(_page)
	match _tab:
		"build": _show_build(state, land)
		"store": _show_store(state, land)
		"home": _show_home(state, land)


func _shape_of(state: Dictionary, land: Dictionary) -> Array:
	var session: RefCounted = _main.session
	match _tab:
		"build":
			var advice: Array = session.advisor.recommend(state, _where)
			var able: Array = session.balance.build_menu().map(func(type: String) -> bool: return session.colony.cost_shortage(land, type).is_empty())
			return [_tab, _yard.build_type, session.unlocked(), advice.slice(0, 1), able, not advice.is_empty() and _aboard(state, advice[0]["shortage"])]
		"store":
			var goods: Array = []
			for resource: String in Schema.CARGO_RESOURCES:
				goods.append([Schema.amount(state["ship"]["cargo"], resource) > 0, Schema.amount(land["inventory"], resource) > 0, _yard.report.get("rates", {}).has(resource)])
			return [_tab, goods, Schema.amount(land["inventory"], "fuel") > 0]
	var task: Dictionary = session.missions.current(state, "base")
	return [_tab, _yard.report.get("stage_name"), task, session.balance.next_upgrade(int(state["research"])).get("id"), _yard.report.get("stopped"),
			land["buildings"].is_empty(), session.governor.is_unlocked(state), land.get("autopilot"), state["speed"]]


## 지금 이 기지의 상태(부를 때마다 새로 읽는다)
func _land() -> Dictionary:
	return _main.session.state()["colonies"][_where]


# ── 짓기 ──

func _show_build(state: Dictionary, land: Dictionary) -> void:
	var session: RefCounted = _main.session
	var advice: Array = session.advisor.recommend(state, _where)
	if not advice.is_empty():
		var top: Dictionary = advice[0]
		var advise := Ui.para(Say.t("%s 어때요? %s") % [Korean.josa(top["name"], "은"), top["reason"]], WIDE)
		advise.custom_minimum_size.y = 66      # 한 줄이어도 두 줄 자리를 둔다. 아래 단추가 오르내리면 연달아 누르다 헛누른다
		_page.add_child(advise)
		if top["affordable"]:
			var go := Ui.action(Say.t("추천한 자리에 짓기"), func() -> void:
				_yard.show_off = true
				_yard.show_off = session.dispatch(top["command"])["ok"]
			)
			go.focus_mode = Control.FOCUS_NONE
			_page.add_child(go)
		elif _aboard(state, top["shortage"]):
			_page.add_child(Ui.para(Say.t("기지 창고에 %s 모자라요. 우주선에서 내리면 바로 지을 수 있어요.") % Korean.josa(Colony.format_cost(top["shortage"]), "이"), WIDE, Ui.SMALL, Ui.INK_SOFT))
			var down := Ui.action(Say.t("금속과 부품 모두 내리기"), _unload)
			down.focus_mode = Control.FOCUS_NONE
			_page.add_child(down)
		else:
			_page.add_child(Ui.text(Say.t("%s 더 있어야 해요.") % Korean.josa(Colony.format_cost(top["shortage"]), "이"), Ui.SMALL, Ui.INK_SOFT))
	var unlocked: Array = session.unlocked()
	for type: String in session.balance.build_menu():
		var needs: String = session.balance.required_upgrade(type)
		var locked: bool = not needs.is_empty() and needs not in unlocked
		_page.add_child(_entry(type, locked, needs, land))
	_page.add_child(Ui.text(Say.t("시설을 고르고 땅을 눌러요. 오른쪽 단추를 누르면 그만둬요."), Ui.SMALL, Ui.INK_SOFT))


func _entry(type: String, locked: bool, needs: String, land: Dictionary) -> Button:
	var session: RefCounted = _main.session
	var chosen: bool = _yard.build_type == type
	var made := Ui.choice("", chosen, func() -> void:
		_yard.choose(type)
		on_state(session.state())
	)
	made.focus_mode = Control.FOCUS_NONE
	made.custom_minimum_size = Vector2(WIDE, 62)
	var ink := Ui.PAPER if chosen else (Ui.INK_SOFT if locked else Ui.INK)
	var line := Ui.row(12)
	Ui.full(line)
	line.offset_left = 16
	line.offset_right = -16
	var names := Ui.column(0)
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.add_child(Ui.text(session.balance.building_name(type), Ui.BODY, ink, true))
	var note := str(session.balance.building(type).get("summary", ""))
	if locked:
		note = Say.t("연구를 %d만큼 쌓으면 열려요.") % session.balance.upgrade_research(needs)
	names.add_child(Ui.text(note, 16, ink if chosen else Ui.INK_SOFT))
	line.add_child(names)
	if not locked:
		var short: Dictionary = session.colony.cost_shortage(land, type)
		var price := Ui.text(Colony.format_cost(session.balance.cost(type)), Ui.SMALL, ink if short.is_empty() or chosen else Ui.INK_SOFT, short.is_empty())
		price.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(price)
	made.add_child(line)
	made.disabled = locked
	return made


# ── 창고 ──

func _show_store(state: Dictionary, land: Dictionary) -> void:
	var session: RefCounted = _main.session
	var ship: Dictionary = state["ship"]
	_page.add_child(_meter(Say.t("기지 창고"), func() -> Array: return [Schema.total(_land()["inventory"]), int(_land()["capacity"])]))
	_page.add_child(_meter(Say.t("우주선 가방"), func() -> Array: return [Schema.total(session.state()["ship"]["cargo"]), session.balance.cargo_capacity()]))
	var bulk: int = Schema.amount(ship["cargo"], "metal") + Schema.amount(ship["cargo"], "parts")
	var unload := Ui.action(Say.t("금속과 부품 모두 내리기"), _unload)
	unload.disabled = bulk == 0
	unload.focus_mode = Control.FOCUS_NONE
	_page.add_child(unload)
	_page.add_child(Ui.gap(2))
	var head := Ui.row(0)
	for column: Array in [["", 96], [Say.t("우주선"), 74], ["", 114], [Say.t("기지"), 74]]:
		var cell := Ui.text(column[0], Ui.SMALL, Ui.INK_SOFT)
		cell.custom_minimum_size.x = column[1]
		cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if column[1] != 96 else HORIZONTAL_ALIGNMENT_LEFT
		head.add_child(cell)
	_page.add_child(head)
	var rates: Dictionary = _yard.report.get("rates", {})
	var shown := 0
	for resource: String in Schema.CARGO_RESOURCES:
		var on_ship: int = Schema.amount(ship["cargo"], resource)
		var here: int = Schema.amount(land["inventory"], resource)
		if on_ship + here == 0 and int(rates.get(resource, 0)) == 0:
			continue
		shown += 1
		_page.add_child(_goods(resource))
	if shown == 0:
		_page.add_child(Ui.para(Say.t("옮길 짐이 없어요. 채굴기를 지으면 자원이 이곳에 쌓여요."), WIDE, Ui.SMALL, Ui.INK_SOFT))
	if Schema.amount(land["inventory"], "fuel") > 0:
		var fill := Ui.button("", func() -> void:
			var room: int = session.balance.fuel_capacity_for(session.state()) - int(session.state()["ship"]["fuel"])
			_move("fuel", mini(Schema.amount(_land()["inventory"], "fuel"), maxi(room, 1)), "colony_to_ship")
		)
		fill.focus_mode = Control.FOCUS_NONE
		_keep(func() -> void: fill.text = Say.t("만든 연료 %d 우주선에 넣기") % Schema.amount(_land()["inventory"], "fuel"))
		_page.add_child(fill)


## 지금 한 번 부르고, 숫자가 바뀔 때마다 다시 부른다.
func _keep(update: Callable) -> void:
	update.call()
	_live.append(update)


## read: 지금 값과 끝 값을 돌려주는 함수
func _meter(words: String, read: Callable) -> Control:
	var block := Ui.column(2)
	var line := Ui.row(8)
	line.add_child(Ui.text(words, Ui.BODY, Ui.INK, true))
	line.add_child(Ui.spring())
	var count := Ui.text("", Ui.BODY)
	line.add_child(count)
	block.add_child(line)
	var gauge := Gauge.new()
	gauge.setup(Ui.INK, 8)
	block.add_child(gauge)
	_keep(func() -> void:
		var now: Array = read.call()
		count.text = "%d / %d" % [now[0], now[1]]
		gauge.show_value(float(now[0]) / maxf(now[1], 1.0))
	)
	return block


func _goods(resource: String) -> Control:
	var on_ship: int = Schema.amount(_main.session.state()["ship"]["cargo"], resource)
	var here: int = Schema.amount(_land()["inventory"], resource)
	var line := Ui.row(0)
	var name_ := Ui.text(Schema.resource_name(resource), Ui.BODY, Ui.INK, true)
	name_.custom_minimum_size.x = 96
	line.add_child(name_)
	var left := Ui.text(str(on_ship), Ui.BODY)
	left.custom_minimum_size.x = 74
	left.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.add_child(left)
	var back := Ui.icon_button("back", Say.t("%s 우주선에 싣기") % Korean.josa(Schema.resource_name(resource), "을"), func() -> void: _move(resource, 10, "colony_to_ship"), 22)
	back.disabled = here == 0
	var down := Ui.icon_button("forward", Say.t("%s 기지에 내리기") % Korean.josa(Schema.resource_name(resource), "을"), func() -> void: _move(resource, 10, "ship_to_colony"), 22)
	down.disabled = on_ship == 0
	for button: Button in [back, down]:
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(57, 42)
		button.modulate.a = 0.35 if button.disabled else 1.0
		line.add_child(button)
	var right := Ui.text(str(here), Ui.BODY)
	right.custom_minimum_size.x = 74
	right.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.add_child(right)
	_live.append(func() -> void:
		left.text = str(Schema.amount(_main.session.state()["ship"]["cargo"], resource))
		right.text = str(Schema.amount(_land()["inventory"], resource))
	)
	return line


func _move(resource: String, amount: int, direction: String) -> void:
	var state: Dictionary = _main.session.state()
	var land: Dictionary = state["colonies"][_where]
	var have: int = Schema.amount(state["ship"]["cargo"] if direction == "ship_to_colony" else land["inventory"], resource)
	var room: int = int(land["capacity"]) - Schema.total(land["inventory"]) if direction == "ship_to_colony" \
			else (_main.session.balance.cargo_capacity() - Schema.total(state["ship"]["cargo"]) if resource != "fuel" else amount)
	_main.session.dispatch({"type": "TRANSFER", "colony_id": _where, "resource": resource, "amount": maxi(mini(mini(amount, have), room), 1), "direction": direction})


## 모자란 것이 모두 우주선 가방에 들어 있는가. 금속 50을 싣고 와서 '금속 10이 더 있어야 해요'를 읽었다(2027-01-01, 아홉 번째 심사)
func _aboard(state: Dictionary, shortage: Dictionary) -> bool:
	return not shortage.is_empty() and shortage.keys().all(func(resource: String) -> bool:
		return resource in ["metal", "parts"] and Schema.amount(state["ship"]["cargo"], resource) >= int(shortage[resource]))


func _unload() -> void:
	for resource: String in ["parts", "metal"]:
		var have: int = Schema.amount(_main.session.state()["ship"]["cargo"], resource)
		if have > 0:
			_move(resource, have, "ship_to_colony")


# ── 살림 ──

func _show_home(state: Dictionary, land: Dictionary) -> void:
	var session: RefCounted = _main.session
	var report: Dictionary = _yard.report
	_page.add_child(Ui.text(str(report.get("stage_name", "")), Ui.HEAD, Ui.INK, true))
	var task: Dictionary = session.missions.current(state, "base")
	if not task.is_empty():
		_page.add_child(Ui.para(Say.after(task["title"], task["hint"]), WIDE))
	_page.add_child(_meter(Say.t("전기"), func() -> Array: return [int(_yard.report.get("power_used", 0)), int(_yard.report.get("power_supply", 0))]))
	var next: Dictionary = session.balance.next_upgrade(int(state["research"]))
	if next.is_empty():
		_page.add_child(Ui.text(Say.t("연구를 모두 마쳤어요."), Ui.BODY))
	else:
		_page.add_child(_meter(Say.t("다음 기술 '%s'") % next["name"], func() -> Array: return [int(session.state()["research"]), int(next["research"])]))
	var stopped: Dictionary = report.get("stopped", {})
	if not stopped.is_empty():
		for reason: String in stopped:
			_page.add_child(Ui.text(Say.t("시설 %d곳: %s") % [int(stopped[reason]), Colony.reason_text(reason)], Ui.SMALL, Ui.INK_SOFT))
	elif not land["buildings"].is_empty():
		_page.add_child(Ui.text(Say.t("시설이 모두 일하고 있어요."), Ui.SMALL, Ui.INK_SOFT))
	if session.governor.is_unlocked(state):
		_page.add_child(Ui.toggle(Say.t("기지가 스스로 자라게 두기"), land.get("autopilot", false), func(on: bool) -> void:
			session.dispatch({"type": "SET_AUTOPILOT", "colony_id": _where, "enabled": on})
		))
	_page.add_child(Ui.gap(4))
	_page.add_child(Ui.text(Say.t("시간 빠르기"), Ui.BODY, Ui.INK, true))
	var speeds := Ui.row(8)
	for speed: int in Schema.SPEEDS:
		var pick := Ui.choice(Say.t("%d배") % speed, int(state["speed"]) == speed, func() -> void: session.dispatch({"type": "SET_SPEED", "speed": speed}), Ui.SMALL)
		pick.focus_mode = Control.FOCUS_NONE
		speeds.add_child(pick)
	_page.add_child(speeds)
	_page.add_child(Ui.text(Say.t("다른 별에 가 있어도 기지는 계속 일해요."), Ui.SMALL, Ui.INK_SOFT))
