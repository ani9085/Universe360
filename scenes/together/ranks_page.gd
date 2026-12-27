extends VBoxContainer
## 온 세상 순위표. 우체국 장부처럼 줄을 그은 종이에 기록을 차례로 적는다. 왼쪽은 장부, 오른쪽은 내 기록.
## 펼치면 에픽에서 순위를 받아 오고, 내 기록은 '올리기'를 눌렀을 때만 나간다(src/link/epic_ranks.gd).

const Say := preload("res://src/core/say.gd")
const Ui := preload("res://src/ui/ui_kit.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Settings := preload("res://src/ui/settings.gd")
const Records := preload("res://src/ui/records.gd")
const Flags := preload("res://src/ui/flags.gd")
const Countries := preload("res://src/content/countries.gd")
const Nicknames := preload("res://src/content/nicknames.gd")
const EpicRanks := preload("res://src/link/epic_ranks.gd")
const NamePlate := preload("res://scenes/together/name_plate.gd")
const LandSheet := preload("res://scenes/together/land_sheet.gd")
const LINES := 8                          ## 장부 한 장에 적는 줄 수
const WAIT := 25.0                        ## 이만큼 기다려도 대답이 없으면 그만 기다린다(초)

static var _board := "jump"
static var _whole := true                 ## 온 세상을 보는가, 내 나라만 보는가

var _main: Node
var _hero := "haru"
var _rows: Array = []
var _page := 0
var _state := "wait"                      ## wait | ready | bad
var _why := ""
var _turn := 0
var _waited := 0.0
var _sending := false
var _boards: Dictionary = {}
var _scopes: Dictionary = {}
var _ledger: VBoxContainer
var _side: VBoxContainer
var _turns: Array = []
var _pager: Label


func setup(main: Node, hero: String) -> VBoxContainer:
	_main = main
	_hero = hero
	add_theme_constant_override("separation", 16)
	var top := Ui.row(12)
	for board: String in Records.BOARDS:
		var one := Ui.choice(name_of(board), board == _board, _choose_board.bind(board))
		_boards[board] = one
		top.add_child(one)
	top.add_child(Ui.spring())
	for whole: bool in [true, false]:
		var one := Ui.choice(Say.t("온 세상") if whole else Countries.name_of(land()), whole == _whole, _choose_scope.bind(whole))
		_scopes[whole] = one
		top.add_child(one)
	add_child(top)
	var line := Ui.row(36)
	add_child(line)
	var left := Ui.column(10)
	left.custom_minimum_size.x = 640.0
	line.add_child(left)
	_ledger = Ui.column(0)
	_ledger.custom_minimum_size.y = LINES * Line.HIGH
	left.add_child(_ledger)
	var foot := Ui.row(8)
	foot.custom_minimum_size.y = 44.0          # 한 장뿐이어도 종이의 높이가 바뀌지 않게
	for step: int in [-1, 1]:
		_turns.append(Ui.icon_button("back" if step < 0 else "forward", Say.t("앞 장") if step < 0 else Say.t("다음 장"), _turn_page.bind(step)))
	_pager = Ui.text("", Ui.BODY, Ui.INK_SOFT)
	_pager.custom_minimum_size.x = 84
	_pager.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.add_child(_turns[0])
	foot.add_child(_pager)
	foot.add_child(_turns[1])
	left.add_child(foot)
	_side = Ui.column(12)
	_side.custom_minimum_size.x = 340.0
	line.add_child(_side)
	_show_mine()
	fetch()
	return self


static func name_of(board: String) -> String:
	return Say.t("세 걸음 멀리뛰기") if board == "jump" else Say.t("우체통을 세운 곳")


static func value_words(board: String, value: int) -> String:
	return Say.metres("%.2f" % (value / 100.0)) if board == "jump" else Say.t("%d곳") % value


## 순위표에 적을 나라. 고른 적이 없으면 이 기기의 설정에서 짐작한다.
static func land() -> String:
	var chosen: String = Settings.value("land")
	return chosen if Countries.has(chosen) else Countries.guess()


# ───────────────────────── 받아 오고 올리기 ─────────────────────────

func fetch() -> void:
	_turn += 1
	var turn := _turn
	_state = "wait"
	_waited = 0.0
	_page = 0
	_show_ledger()
	var got: Dictionary = await _main.ranks.top(_board)
	if not is_inside_tree() or turn != _turn:
		return
	if got["code"] != EpicRanks.GOOD:
		_fail(got["code"])
		return
	_rows = got["rows"]
	_state = "ready"
	_place_mine()
	_open_mine()


func _process(delta: float) -> void:
	if _state != "wait" and not _sending:
		return
	_waited += delta
	if _waited > WAIT:
		_turn += 1
		if _sending:
			_sending = false
			_show_mine()
			_main.toast(_told(0), "error")
		if _state == "wait":
			_fail(0)


func _fail(code: int) -> void:
	_state = "bad"
	_why = _told(code)
	_show_ledger()


static func _told(code: int) -> String:
	if code in [1, 27]:
		return Say.t("인터넷에 이어지지 못했어요. 이 기기가 인터넷에 이어져 있는지 살펴보세요.")
	return Say.t("순위표와 이어지지 못했어요. 조금 뒤에 다시 해 보세요.")


func _send() -> void:
	if _sending or Records.best(_board) <= 0:
		return
	_sending = true
	_waited = 0.0
	_show_mine()
	var turn := _turn
	var board := _board
	var value := Records.best(board)
	var seal := EpicRanks.seal(land(), Settings.value("badge"))
	var code: int = await _main.ranks.post(board, value, land(), Settings.value("badge"))
	if code == EpicRanks.GOOD:                 # 종이를 접은 사이에 올라갔어도 올렸다고 적어 둔다
		Records.mark_sent(board, value)
		Settings.set_value("ranked", seal)
	if not is_inside_tree() or not _sending or (turn != _turn and board == _board):
		return
	_sending = false
	if code != EpicRanks.GOOD:
		_show_mine()
		_main.toast(_told(code), "error")
		return
	Sfx.play("stamp")
	_main.toast(Say.t("순위표에 올렸어요. 다른 집배원의 화면에는 조금 늦게 보일 수 있어요."))
	if _state == "ready" and board == _board:
		_place_mine()
		_open_mine()
	else:
		_show_mine()


## 방금 올린 내 기록을 받아 온 순위에 끼워 넣는다.
func _place_mine() -> void:
	if not str(Settings.value("ranked")).is_empty():
		var seal := EpicRanks.open_seal(Settings.value("ranked"))
		_rows = EpicRanks.with_mine(_rows, Records.sent(_board), seal["land"], seal["badge"])


func _placed() -> Array:
	return EpicRanks.placed(_rows, "" if _whole else land())


## 내가 있는 장을 펼친다.
func _open_mine() -> void:
	var list := _placed()
	_page = 0
	for number: int in range(list.size()):
		if list[number]["mine"]:
			_page = number / LINES
	_show_ledger()
	_show_mine()


# ───────────────────────── 장부 ─────────────────────────

func _show_ledger() -> void:
	Ui.clear(_ledger)
	var list := _placed() if _state == "ready" else []
	var pages := maxi(1, ceili(list.size() / float(LINES)))
	_page = clampi(_page, 0, pages - 1)
	_pager.text = "%d / %d" % [_page + 1, pages]
	_turns[0].disabled = _page == 0
	_turns[1].disabled = _page == pages - 1
	for one: Control in _turns + [_pager]:
		one.visible = pages > 1
	for number: int in range(LINES):
		var at := _page * LINES + number
		var row: Dictionary = list[at] if at < list.size() else {}
		_ledger.add_child(Line.new().setup(row, "" if row.is_empty() else called(row["badge"]), "" if row.is_empty() else value_words(_board, row["value"])))
	if not list.is_empty():
		return
	var words := {"wait": Say.t("순위표를 펼치고 있어요…"), "bad": _why}.get(_state, Say.t("아직 올라온 기록이 없어요. 첫 줄을 채워 보세요.")) as String
	if _state == "ready" and not _whole and not _rows.is_empty():
		words = Say.t("이 나라에서 올린 기록이 아직 없어요. 첫 줄을 채워 보세요.")
	var over := Ui.column(14)
	var label := Ui.para(words, 560.0, Ui.BODY, Ui.INK_SOFT)
	over.add_child(label)
	if _state == "bad":
		var again := Ui.button(Say.t("다시 펼치기"), fetch)
		again.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		over.add_child(again)
	# 빈 줄 위에 적는다: 첫 줄 자리에 겹쳐 놓는다
	var first: Control = _ledger.get_child(0)
	over.position = Vector2(20, 16)
	first.add_child(over)


func _turn_page(step: int) -> void:
	_page += step
	Sfx.play("open", 0.5)
	_show_ledger()


func _choose_board(board: String) -> void:
	if board == _board:
		return
	_board = board
	for id: String in _boards:
		Ui.mark_chosen(_boards[id], id == board)
	_rows = []
	_show_mine()
	fetch()


func _choose_scope(whole: bool) -> void:
	_whole = whole
	for id: bool in _scopes:
		Ui.mark_chosen(_scopes[id], id == whole)
	_open_mine()


# ───────────────────────── 내 기록 ─────────────────────────

func _show_mine() -> void:
	Ui.clear(_side)
	var best := Records.best(_board)
	_side.add_child(Ui.text(Say.t("내 기록"), Ui.HEAD, Ui.INK, true))
	if best <= 0:
		_side.add_child(Ui.para(Say.t("아직 기록이 없어요. 달에 가서 세 걸음 멀리뛰기를 혼자 해 보세요.") if _board == "jump" else Say.t("아직 세운 우체통이 없어요. 먼 별의 진짜 행성에서 이웃과 친해지면 우체통이 서요."), 340.0))
	else:
		_side.add_child(Ui.title(value_words(_board, best), 48))
		var rank := _my_rank()
		if rank > 0:
			_side.add_child(Ui.text((Say.t("온 세상에서 %d등이에요.") if _whole else Say.t("이 나라에서 %d등이에요.")) % rank, Ui.BODY, Ui.INK_SOFT))
	_side.add_child(Ui.gap(4))
	var badge: int = Settings.value("badge")
	var plate: Control = NamePlate.new().setup(called(badge), 330.0, 24)
	plate.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_side.add_child(plate)
	_side.add_child(Ui.link(Say.t("이름표 바꾸기") if Nicknames.known(badge) else Say.t("이름표 만들기"), func() -> void: _main.open_names(_hero, _main.open_together.bind("ranks"))))
	var from := Ui.row(12)
	from.add_child(Flag.new().setup(land(), 40.0))
	var name_ := Ui.para(Countries.name_of(land()), 270.0)
	name_.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	from.add_child(name_)
	_side.add_child(from)
	_side.add_child(Ui.link(Say.t("나라나 지역 바꾸기"), func() -> void:
		var made := LandSheet.new()
		made.setup_lands(land(), func(code: String) -> void: Settings.set_value("land", code), _main.open_together.bind("ranks"))
		_main.open_sheet(made)
	))
	if best <= 0:
		return
	var seal := EpicRanks.seal(land(), badge)
	if best <= Records.sent(_board) and seal == Settings.value("ranked"):
		_side.add_child(Ui.para(Say.t("이 기록은 순위표에 올렸어요."), 340.0, Ui.BODY, Ui.INK_SOFT))
		return
	var send := Ui.action(Say.t("올리고 있어요…") if _sending else Say.t("순위표에 올리기"), _send, 24)
	send.disabled = _sending
	send.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_side.add_child(send)
	_side.add_child(Ui.para(Say.t("기록과 이름표, 나라만 올라가요. 에픽 온라인 서비스에 남고, 게임에서 지울 수는 없어요."), 340.0, Ui.SMALL, Ui.INK_SOFT))


func _my_rank() -> int:
	if _state == "ready":
		for row: Dictionary in _placed():
			if row["mine"]:
				return row["rank"]
	return 0


static func called(badge: int) -> String:
	return Nicknames.read(badge) if Nicknames.known(badge) else Say.t("별빛 집배원")


## 작은 깃발. 흰 깃발도 종이 위에서 보이도록 가는 테를 두른다.
class Flag:
	extends Control
	var _face: Texture2D

	func setup(code: String, high: float) -> Control:
		_face = Flags.texture(code, high)
		custom_minimum_size = Vector2(high * 1.5, high)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		return self

	func _draw() -> void:
		draw_texture_rect(_face, Rect2(Vector2.ZERO, size), false)
		draw_rect(Rect2(Vector2.ZERO, size), Color(Ui.INK, 0.35), false, 1.0)


## 장부의 한 줄: 순위, 깃발, 이름, 기록. 세 번째까지는 순위에 소인을 찍는다.
class Line:
	extends Control
	const HIGH := 52.0
	var _row: Dictionary
	var _name := ""
	var _words := ""
	var _flag: Texture2D

	func setup(row: Dictionary, name_: String, words: String) -> Control:
		_row = row
		_name = name_
		_words = words
		custom_minimum_size = Vector2(0, HIGH)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if not row.is_empty():
			_flag = Flags.texture(row["land"], 26.0)
		return self

	func _draw() -> void:
		var middle := HIGH * 0.5
		if not _row.is_empty() and _row["mine"]:
			draw_rect(Rect2(0, 1, size.x, HIGH - 2), Ui.STAMP_PAPER)
			draw_rect(Rect2(0, 1, 6, HIGH - 2), Ui.AIRBLUE)
		draw_line(Vector2(0, HIGH - 0.5), Vector2(size.x, HIGH - 0.5), Ui.PAPER_EDGE, 1.0)
		if _row.is_empty():
			return
		var rank := int(_row["rank"])
		_write("title", str(rank), 26, 44.0, 72.0, Ui.AIRBLUE if rank <= 3 else Ui.INK_SOFT, 0.5)
		if rank <= 3:
			draw_arc(Vector2(44, middle), 20.0, 0, TAU, 32, Ui.AIRBLUE, 2.0, true)
			draw_arc(Vector2(44, middle), 16.5, 0, TAU, 32, Color(Ui.AIRBLUE, 0.5), 1.0, true)
		var flag := Rect2(88, middle - 13.0, 39, 26)
		draw_texture_rect(_flag, flag, false)
		draw_rect(flag, Color(Ui.INK, 0.35), false, 1.0)
		var width := Ui.font("bold").get_string_size(_words, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		_write("bold" if _row["mine"] else "text", _name, Ui.BODY, 144.0, size.x - 144.0 - width - 40.0, Ui.INK, 0.0)
		_write("bold", _words, 24, size.x - 16.0, width + 4.0, Ui.INK, 1.0)

	func _write(kind: String, words: String, high: int, x: float, most: float, ink: Color, align: float) -> void:
		var font := Ui.font(kind)
		var fit := Ui.fitted(words, kind, high, most)
		var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, fit).x
		draw_string(font, Vector2(x - wide * align, HIGH * 0.5 + (font.get_ascent(fit) - font.get_descent(fit)) * 0.5), words, HORIZONTAL_ALIGNMENT_LEFT, -1, fit, ink)
