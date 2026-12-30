extends "res://scenes/ui/sheet.gd"
## 오늘 밤 진짜 하늘. 사는 곳과 가까운 도시를 고르면, 다녀온 이웃의 행성과 별이 오늘 밤 창밖 어디에 몇 시에 뜨는지 알려 준다.
## 왼쪽은 그 도시에서 올려다본 하늘(night_picture.gd), 오른쪽은 이웃들의 시간표(night_table.gd). 시각은 기기의 시계에서 읽고 아무 데도 보내지 않는다.

const Settings := preload("res://src/ui/settings.gd")
const Schema := preload("res://src/contracts/schema.gd")
const WallClock := preload("res://src/core/wall_clock.gd")
const Night := preload("res://src/catalog/night_sky.gd")
const Cities := preload("res://src/content/cities.gd")
const Countries := preload("res://src/content/countries.gd")
const Flags := preload("res://src/ui/flags.gd")
const Picture := preload("res://scenes/ui/night_picture.gd")
const Table := preload("res://scenes/ui/night_table.gd")
const LightSlip := preload("res://scenes/ui/light_slip.gd")

const GAP := 34.0
const COLUMNS := 4
const SKIES := ["북쪽 하늘", "북동쪽 하늘", "동쪽 하늘", "남동쪽 하늘", "남쪽 하늘", "남서쪽 하늘", "서쪽 하늘", "북서쪽 하늘"]
const SKY_NAMES := {"sirius.isle": "시리우스", "vega.isle": "직녀성", "betelgeuse.isle": "베텔게우스", "altair.isle": "견우성", "polaris.isle": "북극성", "pleiades.isle": "좀생이별", "tauceti.isle": "고래자리 타우", "andromeda.library": "안드로메다은하"}
## 알아보는 법
const SIGNS := {
	"sol.venus": "달 다음으로 밝아요. 별보다 덜 깜빡여요.",
	"sol.jupiter": "대개 금성 다음으로 밝은 행성이에요. 쌍안경으로 보면 곁에 달이 몇 개 보여요.",
	"sol.mars": "붉은빛이 도는 점을 찾아요.",
	"sol.saturn": "노르스름한 점이에요. 고리는 망원경이 있어야 보여요.",
	"sol.mercury": "해 가까이에 있어서 어스름할 때 잠깐만 보여요.",
	"sirius.isle": "밤하늘에서 가장 밝은 별이에요.",
	"vega.isle": "푸르스름한 흰빛으로 빛나는 밝은 별이에요.",
	"altair.isle": "양옆에 작은 별이 하나씩 있어요.",
	"betelgeuse.isle": "오리온의 어깨에 있는 붉은 별이에요.",
	"polaris.isle": "밤새 거의 같은 자리에 있어요. 이 별이 있는 쪽이 북쪽이에요.",
	"pleiades.isle": "작은 별 여럿이 옹기종기 모여 있어요.",
	"tauceti.isle": "흐린 별이라 불빛이 적은 곳에서 찾아요.",
	"andromeda.library": "아주 어두운 곳에서 뿌연 얼룩처럼 보여요. 맨눈으로 볼 수 있는 가장 먼 이웃 가운데 하나예요.",
}

var pick := ""                          ## 고른 이웃
var at := 0.0                           ## 보는 시각
var city: Dictionary = {}
var shows: Dictionary = {}              ## 이웃 → 오늘 밤 보이는 동안들
var night: Dictionary = {}
var _main: Node
var _sky: RefCounted
var _page: VBoxContainer
var _picture: Control
var _table: Control
var _tell: VBoxContainer
var _tabs: Array = []
var _tab := 0
var _small := Touch.on and Touch.grow > 1.1       ## 휴대폰: 창을 옆으로 넓히고 낮춰 한 장에 다 들어가게 한다
var _room := Vector2(750, 296) if _small else Vector2(660, 430)
var _right := 580.0 if _small else 520.0
var _grid: GridContainer


func setup_night(main: Node) -> void:
	_main = main
	_sky = Night.new(main.session.catalog, main.session.ephemeris)
	setup(Say.t("오늘 밤 진짜 하늘"), _room.x + GAP + _right + 80.0, {"subtitle": ""})
	_page = Ui.column(14)
	body.add_child(_page)
	city = _chosen_city()
	if city.is_empty():
		show_cities()
	else:
		show_night()


## 적어 둔 도시. 없으면 기기의 나라와 시간대로 어림한다
static func _chosen_city() -> Dictionary:
	var kept := Cities.of(str(Settings.value("city")))
	return kept if not kept.is_empty() else Cities.guess(WallClock.sharp())


## 지금 창밖에 떠 있는, 다녀온 이웃들(쉬는 메뉴에서 알려 준다). 도시를 모르거나 아직 밝으면 빈 배열
static func out_now(session: RefCounted) -> Array:
	var here := _chosen_city()
	if here.is_empty():
		return []
	var sky := Night.new(session.catalog, session.ephemeris)
	var now := WallClock.sharp()
	var jd: float = Night.jd_of(now)
	var sun: float = Night.spot(sky.face("sol", jd, here))["alt"]
	return (Night.PLANETS.keys() + Night.STARS.keys()).filter(func(id: String) -> bool:
		return -sun >= Night.PLANETS.get(id, Night.STARS.get(id, 0.0)) and _been(session.state(), id) and Night.spot(sky.face(id, jd, here))["alt"] >= Night.LOW)


static func _been(state: Dictionary, place: String) -> bool:
	return not Schema.bond_of(state, place)["greeted"].is_empty()


## 진짜 하늘에서 부르는 이름. 별의 이웃들은 게임에서 정거장에 사니까 별 이름만 적는다
static func name_in_sky(session: RefCounted, place: String) -> String:
	return Say.t(SKY_NAMES[place]) if SKY_NAMES.has(place) else session.catalog.short_name(place)


func _name(place: String) -> String:
	return name_in_sky(_main.session, place)


# ── 하늘 ──

func show_night() -> void:
	Ui.clear(_page)
	let_go()
	_tabs = []
	var now := WallClock.sharp()
	night = _sky.night(city, now)
	heading.text = Say.t("오늘 밤 진짜 하늘")
	subheading.text = "%s, %s" % [Cities.name_of(city), LightSlip.day_words(Cities.local(city, night["noon"]))]
	shows = {}
	var names := {}
	for id: String in Night.PLANETS.keys() + Night.STARS.keys():
		shows[id] = _sky.shows(id, night, city)
		names[id] = _name(id)
	at = now if now > night["from"] and now < night["to"] else night["from"] + 3600.0
	var line := Ui.row(int(GAP))
	_page.add_child(line)
	var left := Ui.column(14)
	line.add_child(left)
	_picture = Picture.new().setup(_sky, names, _room)
	left.add_child(_picture)
	_picture.show_sky(city, at)
	_tell = Ui.column(6)
	_tell.custom_minimum_size = Vector2(_room.x, 118 if _small else 178)
	left.add_child(_tell)
	var right := Ui.column(12)
	right.custom_minimum_size.x = _right
	line.add_child(right)
	var top := Ui.row(10)
	right.add_child(top)
	for index: int in range(2):
		var made := Ui.choice(Say.t(["달과 행성", "별과 은하"][index]), index == _tab, show_tab.bind(index))
		_tabs.append(made)
		top.add_child(made)
	top.add_child(Ui.spring())
	var swap := Ui.link(Say.t("도시 바꾸기"), show_cities, Ui.SMALL)
	swap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(swap)
	_table = Table.new().setup(_right, Night.STARS.size(), 41.0 if _small else 44.0)
	_table.chosen.connect(choose)
	_table.moved.connect(move_to)
	right.add_child(_table)
	(left if _small else right).add_child(Ui.para(Say.t("노란 별은 가장 높이 뜨는 때예요. 맑은 밤에 어른과 함께 나가서 찾아봐요."), _room.x if _small else _right, Ui.SMALL, Ui.INK_SOFT))
	show_tab(_tab)
	Ui.focus(_table)


func _rows() -> Array:
	var out: Array = []
	for id: String in (Night.PLANETS if _tab == 0 else Night.STARS):
		if not shows[id].is_empty():
			out.append({"id": id, "name": _name(id), "shows": shows[id], "been": _been(_main.session.state(), id)})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["shows"][0]["from"] < b["shows"][0]["from"])
	return out


func show_tab(index: int) -> void:
	_tab = index
	for slot: int in range(_tabs.size()):
		Ui.mark_chosen(_tabs[slot], slot == index)
	var rows := _rows()
	_table.show_rows(rows, night, city, WallClock.sharp())
	if rows.is_empty():
		pick = ""
		_table.mark("", at)
		_picture.chosen = ""
		_picture.show_sky(city, at)
		_describe()
		return
	# 밤에 펼쳤으면 지금 떠 있는 것부터, 낮에 펼쳤으면 다녀온 이웃부터 고른다. 같으면 먼저 뜨는 것
	var best: String = rows[0]["id"]
	var score := -1
	for row: Dictionary in rows:
		var worth := (2 if _dark() else 1) * int(_up(row["id"], at)) + (1 if _dark() else 2) * int(row["been"])
		if _dark() and _best(row["id"])["to"] < at:
			worth = 0                    # 오늘 밤에는 벌써 졌다
		if worth > score:
			score = worth
			best = row["id"]
	choose(best)


func _up(id: String, unix: float) -> bool:
	return shows[id].any(func(one: Dictionary) -> bool: return unix >= one["from"] and unix <= one["to"])


## 이웃을 고른다. 보는 시각에 떠 있지 않으면 가장 높이 뜨는 때로 바늘을 옮긴다
func choose(id: String) -> void:
	pick = id
	if not _up(id, at):
		var show_ := _best(id)
		at = maxf(show_["best"], WallClock.sharp()) if _dark() and show_["to"] > WallClock.sharp() else show_["best"]
	_table.mark(pick, at)
	_picture.look_at_one(pick, at)
	_describe()


## 가장 높이 뜨는 동안. 밤에 펼쳤으면 아직 남은 것 가운데서 고르고, 다 졌으면 지난 것에서 고른다
func _best(id: String) -> Dictionary:
	var left: Array = shows[id].filter(func(one: Dictionary) -> bool: return not _dark() or one["to"] > WallClock.sharp())
	var from: Array = left if not left.is_empty() else shows[id]
	return from.reduce(func(best: Dictionary, one: Dictionary) -> Dictionary: return one if one["alt"] > best["alt"] else best)


func _dark() -> bool:
	var now := WallClock.sharp()
	return now > night["from"] and now < night["to"]


func move_to(unix: float) -> void:
	at = clampf(roundf(unix / 300.0) * 300.0, night["from"], night["to"])
	_table.mark(pick, at)
	if not pick.is_empty():
		_picture.look_at_one(pick, at)
	_describe()


func _describe() -> void:
	Ui.clear(_tell)
	if pick.is_empty():
		_tell.add_child(Ui.para(Say.t("오늘 밤은 하늘이 다 어두워지지 않아요.") if night["to"] <= night["from"] else Say.t("오늘 밤에는 볼 수 있는 이웃이 없어요."), _room.x))
		return
	var head := Ui.row(14)
	head.add_child(Ui.text(_name(pick), Ui.HEAD, Ui.INK, true))
	var been := _been(_main.session.state(), pick)
	var tag := Ui.row(6)
	if been:
		var mark := Control.new()
		mark.custom_minimum_size = Vector2(22, 22)
		mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mark.draw.connect(func() -> void: Table.postmark(mark, Vector2(11, 11), 10.0))
		tag.add_child(mark)
	tag.add_child(Ui.text(Say.t("다녀온 곳이에요") if been else Say.t("아직 안 가 본 곳이에요"), Ui.SMALL, Ui.INK_SOFT))
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(tag)
	_tell.add_child(head)
	var place: Dictionary = Night.spot(_sky.face(pick, Night.jd_of(at), city))
	var words := ""
	if _up(pick, at):
		words = Say.t("{time}에는 {sky}에 있어요.").format({"time": Cities.clock(city, at), "sky": Say.t(SKIES[Night.quarter(place["az"])])}) + (" " if _small else "\n")
		words = words if place["alt"] < 80.0 else Say.t("{time}에는 머리 바로 위에 있어요.").format({"time": Cities.clock(city, at)})
		if place["alt"] < 80.0:
			words += Say.t("팔을 뻗어 지평선에서 주먹 {n}개 높이예요.").format({"n": roundi(place["alt"] / 10.0)})
	else:
		words = Say.t("{time}에는 안 보여요.").format({"time": Cities.clock(city, at)})
	_tell.add_child(Ui.para(words, _room.x))
	_tell.add_child(Ui.para(_sign(), _room.x, Ui.BODY, Ui.INK_SOFT))


func _sign() -> String:
	if pick != Night.MOON:
		return Say.t(SIGNS[pick])
	var apart: float = _sky.phase(Night.jd_of(at))["apart"]
	if apart < 65.0:
		return Say.t("초승달이에요. 날마다 조금씩 커져요.")
	if apart < 150.0:
		return Say.t("보름달을 향해 커지고 있는 달이에요.")
	if apart < 210.0:
		return Say.t("보름달에 가까운 둥근 달이에요.")
	if apart < 295.0:
		return Say.t("날마다 조금씩 작아지는 달이에요.")
	return Say.t("그믐달이에요. 며칠 뒤면 새 달이 시작돼요.")


# ── 도시 고르기 ──

func show_cities() -> void:
	Ui.clear(_page)
	let_go()
	_tabs = []
	heading.text = Say.t("어느 도시의 하늘을 볼까요?")
	subheading.text = Say.t("사는 곳과 가까운 도시를 골라요. 위치는 묻지 않아요. 고른 도시는 이 기기에만 적어 둬요.")
	var tabs := Ui.row(12)
	_page.add_child(tabs)
	_grid = GridContainer.new()
	_grid.columns = COLUMNS
	_grid.add_theme_constant_override("h_separation", 14)
	_grid.add_theme_constant_override("v_separation", 10)
	_grid.custom_minimum_size.y = 5 * 63.0
	var names := Countries.CONTINENTS.map(func(one: Array) -> String: return Say.t(one[0]))
	var high := Ui.even(names, 24, _room.x + GAP + _right)
	for index: int in range(names.size()):
		var made := Ui.choice(names[index], false, show_land.bind(index), high)
		_tabs.append(made)
		tabs.add_child(made)
	_page.add_child(_grid)
	var first := maxi(Countries.continent_of(str(city.get("land", Countries.guess()))), 0)
	show_land(first)
	Ui.focus(_tabs[first])


func show_land(index: int) -> void:
	for slot: int in range(_tabs.size()):
		Ui.mark_chosen(_tabs[slot], slot == index)
	Ui.clear(_grid)
	for one: Dictionary in Cities.listed(index):
		_grid.add_child(_city(one))


func _card() -> float:
	return floorf((_room.x + GAP + _right - 14.0 * (COLUMNS - 1)) / COLUMNS)


func _city(one: Dictionary) -> Button:
	var words := Cities.name_of(one)
	var made := Ui.choice(words, one["id"] == city.get("id", ""), func() -> void:
		city = one
		Settings.set_value("city", one["id"])
		show_night()
	, Ui.fitted(words, "bold", Ui.BODY, _card() - 104.0))
	made.icon = Flags.texture(one["land"], 24.0)
	made.add_theme_constant_override("icon_max_width", 36)
	made.add_theme_constant_override("h_separation", 12)
	for state: String in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
		made.add_theme_color_override(state, Color.WHITE)
	made.alignment = HORIZONTAL_ALIGNMENT_LEFT
	made.custom_minimum_size.x = _card()
	made.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	return made
