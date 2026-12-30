extends "res://scenes/ui/sheet.gd"
## 쉬어 가는 종이. 저장·나가기와 설정, 조작법, 글꼴과 자료의 출처.

const Settings := preload("res://src/ui/settings.gd")
const Wire := preload("res://src/link/wire.gd")
const NightSheet := preload("res://scenes/ui/night_sheet.gd")
const Demo := preload("res://src/core/demo.gd")

const OPTIONS: Array = [
	["fullscreen", "전체 화면으로 보기"],
	["calm", "움직임 줄이기"], ["light", "느린 컴퓨터에 맞춰 가볍게 그리기"], ["easy", "놀이를 느긋하게 하기"], ["show_help", "조작법 보여 주기"],
]
const LEVELS: Array = [["sound", "소리 크기"], ["music", "음악 크기"]]
const KEYS: Array = [
	[["W", "A", "S", "D"], "걷기"], [["Space"], "뛰기"], [["F"], "말 걸기, 줍기"], [["Q", "E"], "둘러보기"],
	[["M"], "지도"], [["B"], "우표첩"], [["C"], "기지"], [["Esc"], "메뉴"],
	[["K"], "별자리 책"], [["P"], "엽서 회전대"], [["T"], "탐험 수첩"], [["R"], "보물 지도"],
]
const FINGERS: Array = [["stick", "걷기"], ["tap", "그리로 가기"], ["drag", "둘러보기"], ["pinch", "가까이, 멀리"]]
const CREDITS: Array = [
	["글꼴", "배달의민족 을지로체와 연성체(우아한형제들), 노토 산스 KR(Adobe와 Google). 모두 SIL 오픈 폰트 라이선스 1.1로 쓰고 있어요."],
	["태양계", "행성과 달의 자리·크기: NASA JPL Horizons, NASA 행성 정보표."],
	["외계행성", "NASA Exoplanet Archive에 등록된 행성 %s개와 그 별들."],
	["별과 은하", "유럽우주국 히파르코스 별 목록, 해리스와 디아스의 성단 목록, 2MASS 적색편이 조사와 가까운 은하 목록의 은하 %s개. 먼 은하의 거리는 적색편이로 어림한 값이에요."],
	["사진", "행성 카드의 사진은 NASA, 허블 우주망원경(ESA/Hubble), 유럽남방천문대(ESO)에서 왔어요. 허블과 ESO 사진은 CC BY 4.0으로 쓰고, 칸에 맞게 줄이거나 잘랐어요."],
	["음악", "가락은 이 게임을 위해 새로 지었고, 소리는 진짜 악기를 한 음씩 녹음한 것을 다듬어 이었어요. 피아노: Alexander Holm의 Salamander Grand Piano V3(CC BY 3.0). 국악기: 국립국악원의 국악기 디지털 음원, 2018, www.gugak.go.kr(공공누리 제1유형). 연주회장의 울림: AudioLab, University of York의 OpenAIR(CC BY 4.0). 관현악기와 드럼: Versilian Studios, 기타와 베이스: FreePats(모두 CC0)."],
	["상상한 것", "이웃들과 마을, 땅 모양, 자원, 그리고 별 사이를 순식간에 잇는 우체국 길은 이야기예요."],
]

var _main: Node
var _in_game := false


func setup_menu(main: Node, in_game: bool) -> void:
	_main = main
	_in_game = in_game
	setup(Say.t("잠깐 쉬어요") if in_game else Say.t("설정"), 880, {"cover": "bag", "subtitle": _where() if in_game else Say.t("바꾸면 바로 저장돼요.")})
	_show_main()


func _where() -> String:
	var state: Dictionary = _main.session.state()
	return "%s, %s" % [_main.session.catalog.short_name(state["ship"]["body_id"]), _main.session.date_text()]


func _show_main() -> void:
	Ui.clear(body)
	var line := Ui.row(56)
	body.add_child(line)
	if _in_game:
		var acts := Ui.column(14)
		acts.custom_minimum_size.x = 270
		var go := Ui.action(Say.t("이어서 하기"), close, Ui.HEAD)
		acts.add_child(go)
		if _main.duel == null and _main.view != null and _main.view.has_method("can_watch") and _main.view.can_watch():
			acts.add_child(Ui.button(Say.t("가만히 구경하기"), func() -> void: _main.view.watch()))
		if _main.duel != null:
			acts.add_child(Ui.button(Say.t("대결 그만두기"), func() -> void: _main.leave_duel()))
			acts.add_child(Ui.para(Say.t("대결은 저장하지 않아요. 하던 여행은 그대로 있어요."), 270.0, Ui.SMALL, Ui.INK_SOFT))
			line.add_child(acts)
			Ui.focus(go)
			line.add_child(_options())
			_show_keys()
			return
		if _main.session.calling():
			acts.add_child(Ui.button(Say.t("집으로 돌아가기"), func() -> void: _main.end_card()))
			acts.add_child(Ui.para(Say.t("엽서에 담긴 행성이에요. 하던 여행은 그대로 있어요."), 270.0, Ui.SMALL, Ui.INK_SOFT))
			line.add_child(acts)
			Ui.focus(go)
			line.add_child(_options())
			_show_keys()
			return
		acts.add_child(Ui.button(Say.t("오늘 밤 진짜 하늘"), func() -> void: _main.open_tonight()))
		var out: Array = NightSheet.out_now(_main.session)
		if not out.is_empty():
			acts.add_child(Ui.para(Say.t("지금 창밖에 보여요: %s") % Say.listed(out.slice(0, 3).map(func(place: String) -> String: return NightSheet.name_in_sky(_main.session, place))), 270.0, Ui.SMALL, Ui.INK_SOFT))
		var guest: bool = _main.session.visiting()
		if not guest:
			acts.add_child(Ui.button(Say.t("저장하기"), _save))
		acts.add_child(Ui.button(Say.t("방에서 나가기") if guest else Say.t("처음 화면으로 가기"), func() -> void:
			if not guest:
				_main.save_now()
			_main.show_title()
		))
		if guest:
			acts.add_child(Ui.para(Say.t("함께하는 여행은 방을 연 선장의 기기에 저장돼요."), 270.0, Ui.SMALL, Ui.INK_SOFT))
			line.add_child(acts)
			Ui.focus(go)
			line.add_child(_options())
			_show_keys()
			return
		if _main.link.leading() and _main.link.kind == "net" and _main.link.crew.size() < Wire.CROWD:
			acts.add_child(Ui.text(Say.t("방 번호 %s") % _main.net.spaced(_main.net.number), Ui.SMALL, Ui.INK_SOFT))
		acts.add_child(Ui.button(Say.t("저장하고 끝내기"), func() -> void:
			_main.save_now()
			get_tree().quit()
		))
		line.add_child(acts)
		Ui.focus(go)
	line.add_child(_options())
	_show_keys()


func _options() -> Control:
	var options := Ui.column(2)
	options.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for level: Array in LEVELS:
		options.add_child(_loudness(level[0], Say.t(level[1])))
	for option: Array in OPTIONS:
		if Touch.on and option[0] == "fullscreen":
			continue
		options.add_child(Ui.toggle(Say.t(option[1]), Settings.value(option[0]), func(on: bool) -> void: Settings.set_value(option[0], on)))
	options.add_child(_tongues())
	return options


func _show_keys() -> void:
	body.add_child(Ui.gap(6))
	var keys := GridContainer.new()
	keys.columns = 4
	keys.add_theme_constant_override("h_separation", 34)
	keys.add_theme_constant_override("v_separation", 14)
	for entry: Array in FINGERS if Touch.on else []:
		var group := Ui.row(8)
		group.add_child(Ui.finger(entry[0], Ui.HEAD))
		group.add_child(Ui.text(Say.t(entry[1]), Ui.SMALL))
		keys.add_child(group)
	for entry: Array in KEYS if not Touch.on else []:
		if Demo.on and entry[1] == "별자리 책":        # 체험판에서는 펼 수 없다
			continue
		var group := Ui.row(5)
		for key: String in entry[0]:
			group.add_child(Ui.key(Say.t(key), 16))
		group.add_child(Ui.gap(0))
		group.add_child(Ui.text(Say.t(entry[1]), Ui.SMALL))
		keys.add_child(group)
	body.add_child(keys)
	if not Touch.on:
		body.add_child(Ui.text(Say.t("마우스를 끌면 둘러보고, 휠을 굴리면 가까이 또는 멀리 봐요."), Ui.SMALL, Ui.INK_SOFT))
	var links := Ui.row(36)
	if not _in_game:
		links.add_child(Ui.link(Say.t("오늘 밤 진짜 하늘"), func() -> void: _main.open_tonight(), Ui.SMALL))
		links.add_child(Ui.link(Say.t("오프닝 다시 보기"), func() -> void: _main.show_opening(), Ui.SMALL))
	links.add_child(Ui.link(Say.t("글꼴과 자료를 만든 곳 보기"), _show_credits, Ui.SMALL))
	body.add_child(links)


## 화면에 쓰는 말 고르기
func _tongues() -> Control:
	var line := Ui.row(10)
	line.custom_minimum_size.y = 52
	var name_ := Ui.text(Say.t("언어"))
	name_.custom_minimum_size.x = 118
	line.add_child(name_)
	line.add_child(Ui.button(Say.TONGUES[Say.tongue], func() -> void: _main.open_tongues()))
	return line


## 크기를 다섯 칸으로 고르는 막대. 맨 왼쪽은 끄기.
func _loudness(key: String, words: String) -> Control:
	var line := Ui.row(18)
	line.custom_minimum_size.y = 44
	var name_ := Ui.text(words)
	name_.custom_minimum_size.x = 110
	line.add_child(name_)
	var bar := HSlider.new()
	bar.min_value = 0
	bar.max_value = 4
	bar.step = 1
	bar.tick_count = 5
	bar.ticks_on_borders = true
	bar.value = int(Settings.value(key))
	bar.custom_minimum_size.x = 210
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(bar)
	var told := Ui.text("", Ui.SMALL, Ui.INK_SOFT)
	var tell := func() -> void: told.text = [Say.t("꺼짐"), Say.t("아주 작게"), Say.t("작게"), Say.t("보통"), Say.t("크게")][int(bar.value)]
	tell.call()
	line.add_child(told)
	bar.value_changed.connect(func(value: float) -> void:
		Settings.set_value(key, int(value))
		tell.call()
		if key == "sound":
			Ui.Sfx.play("good")
	)
	return line


func _show_credits() -> void:
	Ui.clear(body)
	const Cosmos := preload("res://src/catalog/cosmos.gd")
	for credit: Array in CREDITS:
		var words := Say.t(credit[1])
		if credit[0] == "외계행성":
			words = words % Ui.thousands(Cosmos.count("planets"))
		elif credit[0] == "별과 은하":
			words = words % Ui.thousands(Cosmos.count("galaxies"))
		var line := Ui.row(24)
		var name_ := Ui.text(Say.t(credit[0]), Ui.BODY, Ui.INK, true)
		name_.custom_minimum_size.x = 120
		name_.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		line.add_child(name_)
		line.add_child(Ui.para(words, 640))
		body.add_child(line)
	var back := Ui.button(Say.t("설정으로 돌아가기"), _show_main)
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	body.add_child(Ui.gap(4))
	body.add_child(back)
	Ui.focus(back)


func _save() -> void:
	var result: Dictionary = _main.save_now()
	_main.toast(Say.t("저장했어요.") if result["ok"] else str(result["message"]), "good" if result["ok"] else "error")
