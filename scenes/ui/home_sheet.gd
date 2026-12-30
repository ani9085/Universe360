extends "res://scenes/ui/sheet.gd"
## 내 별 만들기. 한 번에 한 가지만 묻는다: 별 → 거리 → 기울기 → 달 → 이름.
## 왼쪽 그림에서 고른 것이 바로 바뀐다. 이미 만든 별이면 지금 모습에서 시작해 다시 빚는다. 틀린 답은 없다.

signal made                    ## 별과 행성이 정해졌다
signal regather                ## 먼지부터 다시 모아 별을 켜고 싶다

const Settings := preload("res://src/ui/settings.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Own := preload("res://src/content/own_world.gd")
const Nicknames := preload("res://src/content/nicknames.gd")
const HomePicture := preload("res://scenes/ui/home_picture.gd")
const WordBand := preload("res://scenes/together/word_band.gd")
const StarBirth := preload("res://scenes/ui/star_birth.gd")
const BodyStyle := preload("res://scenes/space/body_style.gd")

const WIDE := 1240.0
const PICTURE := Vector2(470, 520)
const SIDE := WIDE - 80.0 - 470.0 - 40.0
const PAGES: Array = ["star", "reach", "tilt", "moons", "name"]

var page := ""
var draft: Dictionary = {}
var _main: Node
var _picture: Control
var _right: VBoxContainer
var _words: LineEdit
var _mood := 0
var _thing := 0
var _bands: Dictionary = {}
var _typing := false              ## 이름을 직접 적는 중


## star: 방금 먼지를 모아 켠 별. like: 회전대에서 고른 상상의 별의 모습
func setup_home(main: Node, from: String = "star", star: String = "", like: Dictionary = {}) -> void:
	_main = main
	var home: Dictionary = main.session.state()["home"]
	draft = (Own.FIRST if home.is_empty() else home).duplicate(true)
	if not star.is_empty():
		draft["star"] = star
	for key: String in ["star", "reach", "tilt", "moons", "words"]:
		draft[key] = like.get(key, draft[key])
	var words: int = int(draft["words"]) if Nicknames.known(int(draft["words"])) else Nicknames.any()
	_mood = words / Nicknames.STEP
	_thing = words % Nicknames.STEP
	_typing = not str(draft["name"]).is_empty()
	setup(Say.t("내 별 만들기") if home.is_empty() else Say.t("내 별 다시 빚기"), WIDE, {"whole": true})
	var line := Ui.row(40)
	body.add_child(line)
	_picture = HomePicture.new().setup(PICTURE)
	line.add_child(_picture)
	_right = Ui.column(16)
	_right.custom_minimum_size = Vector2(SIDE, PICTURE.y)
	line.add_child(_right)
	_picture.show_home(draft)
	turn_to(from)


## 이 별의 처지에서 물어볼 쪽들. 별에 바짝 붙은 행성에는 철도 달도 없어서 묻지 않는다
func pages() -> Array:
	return PAGES.filter(func(one: String) -> bool: return one not in ["tilt", "moons"] or not Own.facing(draft))


func turn_to(next: String) -> void:
	page = next
	Ui.clear(_right)
	_words = null
	_bands.clear()
	var all := pages()
	_right.add_child(Ui.text("%d / %d" % [all.find(page) + 1, all.size()], Ui.SMALL, Ui.INK_SOFT))
	match page:
		"star": _ask_star()
		"reach": _ask(Say.t("별에서 얼마나 떨어질까요?"), "reach", [Say.t("바짝"), Say.t("가까이"), Say.t("알맞게"), Say.t("멀리"), Say.t("아주 멀리")])
		"tilt": _ask(Say.t("행성을 얼마나 기울일까요?"), "tilt", [Say.t("곧게"), Say.t("지구처럼"), Say.t("많이"), Say.t("눕히기")])
		"moons": _ask(Say.t("달은 몇 개가 좋아요?"), "moons", [Say.t("없음"), "1", "2", "3"])
		"name": _ask_name()
	_right.add_child(Ui.spring())
	_right.add_child(_acts(all))


func _acts(all: Array) -> Control:
	var acts := Ui.row(14)
	var at := all.find(page)
	if at > 0:
		acts.add_child(Ui.button(Say.t("이전"), func() -> void: turn_to(all[at - 1]), 24))
	acts.add_child(Ui.spring())
	var last: bool = page == all[-1]
	var next := Ui.action((Say.t("이 이름으로 정하기") if last else Say.t("다음")), _settle_home if last else func() -> void: turn_to(pages()[pages().find(page) + 1]), 24)
	next.set_meta("next", true)
	acts.add_child(next)
	if _words == null:                # 이름을 적는 중이면 글자를 적는 칸이 글쇠를 받는다
		Ui.focus(next)
	return acts


func _pick(key: String, value: Variant) -> void:
	draft[key] = value
	Sfx.play("tick", 0.7)
	_picture.show_home(draft)
	turn_to(page)


# ── 별 ──

func _ask_star() -> void:
	_right.add_child(Ui.title(Say.t("어떤 별 곁에 살까요?"), 34))
	for star: String in Own.STAR_ORDER:
		var pick := Ui.choice(StarBirth.star_name(star), draft["star"] == star, _pick.bind("star", star), 26)
		pick.custom_minimum_size = Vector2(SIDE, 66)
		pick.alignment = HORIZONTAL_ALIGNMENT_LEFT
		pick.icon = _dot(BodyStyle.star_color(float(Own.STARS[star]["kelvin"])))
		pick.add_theme_constant_override("h_separation", 18)
		pick.set_meta("pick", star)
		_right.add_child(pick)
	_tell(star_words(draft["star"]))
	var again := Ui.link(Say.t("먼지를 모아 별 켜기"), func() -> void: regather.emit(), Ui.BODY)
	again.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_right.add_child(again)


## 별빛 색의 동그라미. 별이 뜨거울수록 푸르고 식을수록 붉다
static func _dot(color: Color) -> Texture2D:
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.84, 0.94])
	ramp.colors = PackedColorArray([color.lerp(Color.WHITE, 0.25), color, Color(color, 0.0)])
	var round_ := GradientTexture2D.new()
	round_.gradient = ramp
	round_.fill = GradientTexture2D.FILL_RADIAL
	round_.fill_from = Vector2(0.5, 0.5)
	round_.fill_to = Vector2(1.0, 0.5)
	round_.width = 34
	round_.height = 34
	return round_


static func star_words(star: String) -> Array:
	var facts: Dictionary = Own.STARS[star]
	var heat := Say.t("겉의 온도는 %s도쯤이에요.") % Ui.thousands(roundf((float(facts["kelvin"]) - 273.15) / 100.0) * 100.0)
	var light := float(facts["light"])
	if star == "yellow":
		return [heat, Say.t("우리 해와 같은 별이에요.")]
	return [heat, Say.t("해보다 %d배 어두워요. 행성이 더 가까이 있어야 따뜻해요.") % roundi(1.0 / light) if light < 1.0 else Say.t("해보다 %d배 밝아요. 행성이 더 멀리 있어야 알맞아요.") % roundi(light)]


# ── 거리, 기울기, 달 ──

func _ask(question: String, key: String, names: Array) -> void:
	_right.add_child(Ui.title(question, Ui.fitted(question, "title", 34, SIDE)))
	var line := HFlowContainer.new()
	line.custom_minimum_size.x = SIDE
	line.add_theme_constant_override("h_separation", 12)
	line.add_theme_constant_override("v_separation", 12)
	for index: int in range(names.size()):
		var pick := Ui.choice(names[index], int(draft[key]) == index, _pick.bind(key, index), 24)
		pick.custom_minimum_size = Vector2(108, 60)
		pick.set_meta("pick", index)
		line.add_child(pick)
	_right.add_child(line)
	match key:
		"reach": _tell(reach_words(draft))
		"tilt": _tell([tilt_words(int(draft["tilt"]))])
		"moons": _tell([moon_words(draft)])


static func reach_words(home: Dictionary) -> Array:
	var out: Array = [{"lava": Say.t("돌도 녹는 용암의 행성이 돼요."), "desert": Say.t("뜨거운 모래의 행성이 돼요."), "meadow": Say.t("물과 숲이 있는 행성이 돼요."),
			"frost": Say.t("눈이 덮인 행성이 돼요."), "ice": Say.t("꽁꽁 언 얼음의 행성이 돼요.")}[Own.climate(home)]]
	out.append(Say.t("한 해가 %s이에요.") % year_text(Own.year_days(home)))
	if Own.facing(home):
		out.append(Say.t("별에 아주 가까워서 늘 한쪽만 별을 봐요. 그래서 계절도 달도 없어요."))
	return out


## 한 해의 길이를 지구의 날과 해로
static func year_text(days: float) -> String:
	if days < 2.0:
		return Say.t("지구 시간으로 %d시간") % roundi(days * 24.0)
	if days < 700.0:
		return Say.t("지구의 %d일") % roundi(days)
	return Say.t("지구의 %s년") % Say.fit("%.1f" % (days / 365.25) if days < 3650.0 else str(roundi(days / 365.25)))


static func tilt_words(tilt: int) -> String:
	match tilt:
		0: return Say.t("축이 곧게 서면 일 년 내내 같은 철이에요.")
		1: return Say.t("지구처럼 23도쯤 기울어요. 봄, 여름, 가을, 겨울이 찾아와요.")
		2: return Say.t("50도 기울어요. 여름과 겨울의 해 높이가 크게 달라져요.")
	return Say.t("천왕성처럼 누워서 돌아요. 여름과 겨울이 가장 뚜렷해요.")


static func moon_words(home: Dictionary) -> String:
	var moons := int(home["moons"])
	if moons == 0:
		return Say.t("밤하늘에는 별만 떠요.")
	return Say.t("첫째 달은 %s에 한 바퀴 돌아요. 가까운 달일수록 빨리 돌아요.") % year_text(Own.moon_days(home, 0))


# ── 이름 ──

func _ask_name() -> void:
	_right.add_child(Ui.title(Say.t("행성의 이름을 지어요"), 34))
	var modes := Ui.row(10)
	for direct: bool in [false, true]:
		var mode := Ui.choice(Say.t("직접 적기") if direct else Say.t("띠를 돌려 짓기"), _typing == direct, func() -> void:
			_keep_words()
			_typing = direct
			Sfx.play("tick", 0.7)
			turn_to("name")
		, Ui.BODY)
		mode.set_meta("pick", "typed" if direct else "bands")
		modes.add_child(mode)
	_right.add_child(modes)
	if _typing:
		_words = LineEdit.new()
		_words.max_length = Own.LONGEST
		_words.text = draft["name"]
		_words.placeholder_text = Say.t("예) 수아별")
		_words.custom_minimum_size = Vector2(SIDE, 62)
		_words.text_submitted.connect(func(_now: String) -> void: _settle_home())
		_right.add_child(_words)
		_tell([Say.t("적은 이름은 이 기기에만 남아요."), Say.t("함께 여행하는 친구에게 보이는 이름: %s") % _band_name()])
		_words.grab_focus.call_deferred()
		return
	var belts := Ui.row(14)
	for part: String in (["thing", "mood"] if Say.tongue in Nicknames.THING_FIRST else ["mood", "thing"]):
		var mood: bool = part == "mood"
		var band: Control = WordBand.new().setup(Nicknames.moods() if mood else Nicknames.things(), _mood if mood else _thing, 262.0,
				func(index: int) -> String: return Nicknames.mood(index, _thing) if mood else Nicknames.thing(index))
		band.turned.connect(func(index: int) -> void:
			if mood:
				_mood = index
			else:
				_thing = index
				_bands["mood"].queue_redraw()
		)
		_bands[part] = band
		belts.add_child(band)
	_right.add_child(belts)
	var roll := Ui.link(Say.t("아무거나 돌리기"), _shuffle, Ui.BODY)
	roll.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_right.add_child(roll)


func _band_name() -> String:
	return Nicknames.read(Nicknames.make(_mood, _thing))


func _shuffle() -> void:
	var badge := Nicknames.any()
	_mood = badge / Nicknames.STEP
	_thing = badge % Nicknames.STEP
	_bands["mood"].roll_to(_mood, 9)
	_bands["thing"].roll_to(_thing, -11)
	Sfx.play("open", 0.6)


func _keep_words() -> void:
	if _words != null:
		draft["name"] = Own.tidy(_words.text)


func _settle_home() -> void:
	_keep_words()
	var session: RefCounted = _main.session
	var done: Dictionary = session.dispatch({"type": "HOME_MAKE", "star": draft["star"], "reach": int(draft["reach"]), "tilt": int(draft["tilt"]), "moons": int(draft["moons"]), "words": Nicknames.make(_mood, _thing)})
	if not done["ok"]:
		_main.toast(done["message"])
		return
	var typed: String = draft["name"] if _typing else ""
	if session.state()["home"]["name"] != typed:
		session.dispatch({"type": "HOME_SIGN", "name": typed})
	Sfx.play("stamp")
	made.emit()


func _tell(lines: Array) -> void:
	var told := Ui.para("\n".join(lines), SIDE, 24)
	told.custom_minimum_size.y = 110.0
	_right.add_child(told)
